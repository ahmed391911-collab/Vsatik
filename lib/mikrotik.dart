import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

class MtException implements Exception {
  final String message;
  const MtException(this.message);
  @override
  String toString() => message;
}

class MtResult {
  final bool ok;
  final String message;
  const MtResult(this.ok, this.message);
}

class MtSnapshot {
  final int users;
  final int profiles;
  final int active;
  const MtSnapshot({
    required this.users,
    required this.profiles,
    required this.active,
  });
}

class _SentenceRead {
  final List<String> words;
  final int newOffset;
  const _SentenceRead(this.words, this.newOffset);
}

class MtApi {
  static final MtApi instance = MtApi._();
  MtApi._();

  Socket? _socket;
  StreamSubscription? _sub;
  Timer? _heartbeat;
  final List<int> _buffer = [];
  bool connected = false;

  // Tag-based concurrency for commands AFTER login
  int _nextTag = 1;
  final Map<int, Completer<List<Map<String, String>>>> _completersByTag = {};
  final Map<int, List<Map<String, String>>> _rowsByTag = {};

  // Special login path (no tag)
  bool _inLogin = false;
  Completer<List<String>>? _loginCompleter;
  final List<String> _loginReply = [];

  // Duplicate prevention
  final Set<String> _knownCodes = {};

  List<int> _encodeWord(String word) {
    final bytes = utf8.encode(word);
    final len = bytes.length;
    if (len < 0x80) return [len, ...bytes];
    if (len < 0x4000) return [0x80 | (len >> 8), len & 0xFF, ...bytes];
    if (len < 0x200000) {
      return [0xC0 | (len >> 16), (len >> 8) & 0xFF, len & 0xFF, ...bytes];
    }
    return [
      0xE0 | (len >> 24),
      (len >> 16) & 0xFF,
      (len >> 8) & 0xFF,
      len & 0xFF,
      ...bytes,
    ];
  }

  // ==========================================
  // Buffer / sentence parser
  // ==========================================
  void _onData(Uint8List data) {
    _buffer.addAll(data);
    int offset = 0;
    while (true) {
      final result = _tryReadSentence(offset);
      if (result == null) break;
      offset = result.newOffset;
      if (result.words.isNotEmpty) {
        _handleSentence(result.words);
      }
    }
    if (offset > 0) _buffer.removeRange(0, offset);
  }

  _SentenceRead? _tryReadSentence(int startOffset) {
    int offset = startOffset;
    final words = <String>[];
    while (true) {
      if (offset >= _buffer.length) return null;
      int len = _buffer[offset];
      int bytesRead = 1;
      if ((len & 0x80) != 0) {
        if ((len & 0xC0) == 0x80) {
          if (offset + 1 >= _buffer.length) return null;
          len = ((len & 0x3F) << 8) | _buffer[offset + 1];
          bytesRead = 2;
        } else if ((len & 0xE0) == 0xC0) {
          if (offset + 2 >= _buffer.length) return null;
          len = ((len & 0x1F) << 16) |
              (_buffer[offset + 1] << 8) |
              _buffer[offset + 2];
          bytesRead = 3;
        } else if ((len & 0xF0) == 0xE0) {
          if (offset + 3 >= _buffer.length) return null;
          len = ((len & 0x0F) << 24) |
              (_buffer[offset + 1] << 16) |
              (_buffer[offset + 2] << 8) |
              _buffer[offset + 3];
          bytesRead = 4;
        }
      }
      if (len == 0) return _SentenceRead(words, offset + bytesRead);
      if (offset + bytesRead + len > _buffer.length) return null;
      final word = utf8.decode(
        _buffer.sublist(offset + bytesRead, offset + bytesRead + len),
        allowMalformed: true,
      );
      words.add(word);
      offset += bytesRead + len;
    }
  }

  void _handleSentence(List<String> words) {
    if (words.isEmpty) return;
    final type = words.first;

    // ===== Special login path (no tag) =====
    if (_inLogin) {
      if (type == '!done') {
        final completer = _loginCompleter;
        if (completer != null && !completer.isCompleted) {
          completer.complete(List<String>.from(_loginReply));
        }
      } else if (type == '!trap' || type == '!fatal') {
        String msg = 'Login failed';
        for (final w in words) {
          if (w.startsWith('=message=')) msg = w.substring(9);
        }
        final completer = _loginCompleter;
        if (completer != null && !completer.isCompleted) {
          completer.completeError(MtException(msg));
        }
      } else {
        _loginReply.addAll(words);
      }
      return;
    }

    // ===== Tag-based path =====
    int? tag;
    final row = <String, String>{};
    for (var i = 1; i < words.length; i++) {
      final w = words[i];
      if (!w.startsWith('=')) continue;
      final eq = w.indexOf('=', 1);
      if (eq < 0) continue;
      final key = w.substring(1, eq);
      final value = w.substring(eq + 1);
      if (key == '.tag' || key == 'tag') {
        tag = int.tryParse(value);
      } else {
        row[key] = value;
      }
    }
    if (tag == null) return;

    if (type == '!re') {
      _rowsByTag.putIfAbsent(tag, () => []).add(row);
    } else if (type == '!done') {
      final completer = _completersByTag.remove(tag);
      final rows = _rowsByTag.remove(tag) ?? [];
      if (completer != null && !completer.isCompleted) completer.complete(rows);
    } else if (type == '!trap') {
      final completer = _completersByTag.remove(tag);
      _rowsByTag.remove(tag);
      if (completer != null && !completer.isCompleted) {
        completer.completeError(MtException(row['message'] ?? 'Router trap'));
      }
    } else if (type == '!fatal') {
      final completer = _completersByTag.remove(tag);
      _rowsByTag.remove(tag);
      if (completer != null && !completer.isCompleted) {
        completer.completeError(const MtException('Fatal error'));
      }
      close();
    }
  }

  // ==========================================
  // Send raw login command (NO tag)
  // ==========================================
  Future<List<String>> _sendLoginCommand(
    String path, {
    Map<String, String>? args,
  }) async {
    if (_socket == null) throw const MtException('Not connected');

    final completer = Completer<List<String>>();
    _loginCompleter = completer;
    _loginReply.clear();
    _inLogin = true;

    final words = <String>[path];
    if (args != null) {
      for (final e in args.entries) {
        words.add('=${e.key}=${e.value}');
      }
    }

    final buffer = <int>[];
    for (final w in words) buffer.addAll(_encodeWord(w));
    buffer.add(0);
    _socket!.add(buffer);
    await _socket!.flush();

    try {
      return await completer.future.timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const MtException(
        'Login timeout - router did not respond. Check API on port 8728.',
      );
    } finally {
      _inLogin = false;
      _loginCompleter = null;
    }
  }

  // ==========================================
  // Send tagged command (AFTER login)
  // ==========================================
  Future<List<Map<String, String>>> _sendCommand(
    String path, {
    Map<String, String>? args,
    List<String> queries = const [],
  }) async {
    if (_socket == null) throw const MtException('Not connected');
    final tag = _nextTag++;
    final completer = Completer<List<Map<String, String>>>();
    _completersByTag[tag] = completer;
    _rowsByTag[tag] = [];

    final words = <String>[path, '=.tag=$tag'];
    if (args != null) {
      for (final e in args.entries) words.add('=${e.key}=${e.value}');
    }
    for (final q in queries) words.add(q);

    final buffer = <int>[];
    for (final w in words) buffer.addAll(_encodeWord(w));
    buffer.add(0);
    _socket!.add(buffer);
    await _socket!.flush();

    return completer.future.timeout(
      const Duration(seconds: 60),
      onTimeout: () {
        _completersByTag.remove(tag);
        _rowsByTag.remove(tag);
        throw const MtException('Command timeout');
      },
    );
  }

  // ==========================================
  // Login flow
  // ==========================================
  Future<MtResult> login(String host, String user, String pass) async {
    try {
      disconnect();

      _socket = await Socket.connect(
        host,
        8728,
        timeout: const Duration(seconds: 5),
      );
      _buffer.clear();
      _rowsByTag.clear();
      _completersByTag.clear();

      _sub = _socket!.listen(
        _onData,
        onError: (e) => connected = false,
        onDone: () => connected = false,
      );

      // --- Step 1: /login without tag ---
      final firstReply = await _sendLoginCommand(
        '/login',
        args: {'name': user, 'password': pass},
      );

      String? challenge;
      for (final w in firstReply) {
        if (w.startsWith('=ret=')) {
          challenge = w.substring(5);
        }
      }

      // --- Step 2: If challenge, respond with MD5 ---
      if (challenge != null && challenge.isNotEmpty) {
        final challengeBytes = <int>[];
        for (var i = 0; i < challenge.length; i += 2) {
          challengeBytes.add(
            int.parse(challenge.substring(i, i + 2), radix: 16),
          );
        }
        final input = <int>[0, ...utf8.encode(pass), ...challengeBytes];
        final digest = md5.convert(input);
        await _sendLoginCommand('/login', args: {
          'name': user,
          'response': '00$digest',
        });
      }

      connected = true;

      // Heartbeat to keep the API session alive
      _heartbeat?.cancel();
      _heartbeat = Timer.periodic(const Duration(minutes: 2), (timer) async {
        if (!connected) return;
        try {
          await _sendCommand('/system/clock/print');
        } catch (_) {}
      });

      return const MtResult(true, 'Connected successfully!');
    } on TimeoutException {
      return const MtResult(false, 'Connection timeout (5s).');
    } on SocketException {
      return const MtResult(false, 'Router unreachable. Check IP & API port.');
    } catch (e) {
      if (e is MtException) return MtResult(false, e.message);
      return MtResult(false, 'Failed: $e');
    }
  }

  // ==========================================
  // Read data
  // ==========================================
  Future<List<Map<String, String>>> getProfiles() async {
    if (!connected) throw const MtException('Not connected');
    return _sendCommand('/ip/hotspot/user/profile/print', args: {
      '.proplist': 'name,rate-limit,shared-users',
    });
  }

  Future<List<Map<String, String>>> getUsers() async {
    if (!connected) throw const MtException('Not connected');
    return _sendCommand('/ip/hotspot/user/print', args: {
      '.proplist':
          'name,password,profile,comment,disabled,bytes-in,bytes-out,limit-bytes-total,limit-uptime',
    });
  }

  Future<List<Map<String, String>>> getActiveUsers() async {
    if (!connected) throw const MtException('Not connected');
    return _sendCommand('/ip/hotspot/active/print', args: {
      '.proplist': 'user',
    });
  }

  Future<MtSnapshot> getSnapshot() async {
    if (!connected) throw const MtException('Not connected');
    try {
      final users = await getUsers();
      final profiles = await getProfiles();
      final active = await getActiveUsers();
      return MtSnapshot(
        users: users.length,
        profiles: profiles.length,
        active: active.length,
      );
    } catch (e) {
      throw MtException('Failed to read data: $e');
    }
  }

  // ==========================================
  // User actions
  // ==========================================
  Future<void> deleteUser(String id) async {
    await _sendCommand('/ip/hotspot/user/remove', args: {'.id': id});
  }

  Future<void> resetUserCounters(String id) async {
    await _sendCommand('/ip/hotspot/user/reset-counters', args: {'.id': id});
  }

  Future<void> setUserDisabled(String id, bool disabled) async {
    await _sendCommand('/ip/hotspot/user/set', args: {
      '.id': id,
      'disabled': disabled ? 'yes' : 'no',
    });
  }

  Future<void> updateUser(
    String id,
    String profile,
    String password,
    String comment,
  ) async {
    await _sendCommand('/ip/hotspot/user/set', args: {
      '.id': id,
      'profile': profile,
      'password': password,
      'comment': comment,
    });
  }

  // ==========================================
  // Profile actions
  // ==========================================
  Future<void> deleteProfile(String id) async {
    await _sendCommand('/ip/hotspot/user/profile/remove', args: {'.id': id});
  }

  Future<void> addProfile(
    String name,
    String rateLimit,
    String sharedUsers,
  ) async {
    await _sendCommand('/ip/hotspot/user/profile/add', args: {
      'name': name,
      'rate-limit': rateLimit,
      'shared-users': sharedUsers,
    });
  }

  Future<void> updateProfile(
    String id,
    String name,
    String rateLimit,
    String sharedUsers,
  ) async {
    await _sendCommand('/ip/hotspot/user/profile/set', args: {
      '.id': id,
      'name': name,
      'rate-limit': rateLimit,
      'shared-users': sharedUsers,
    });
  }

  // ==========================================
  // Concurrent bulk voucher creation
  // ==========================================
  Future<int> createVouchersBulk(
    List<Map<String, String>> vouchers,
    void Function(int completed, int total, int failed)? onProgress, {
    int batchSize = 50,
  }) async {
    if (!connected) throw const MtException('Not connected');
    if (vouchers.isEmpty) return 0;

    int completed = 0;
    int failed = 0;
    final total = vouchers.length;

    for (int i = 0; i < total; i += batchSize) {
      final batch = vouchers.skip(i).take(batchSize).toList();
      final futures = <Future>[];
      for (final v in batch) {
        futures.add(
          _sendCommand('/ip/hotspot/user/add', args: v).then((_) {
            completed++;
          }).catchError((e) {
            failed++;
          }),
        );
      }
      await Future.wait(futures);
      onProgress?.call(completed, total, failed);
      if (i + batchSize < total) {
        await Future.delayed(const Duration(milliseconds: 20));
      }
    }
    return completed;
  }

  // ==========================================
  // Duplicate prevention
  // ==========================================
  Future<void> refreshKnownCodes() async {
    if (!connected) throw const MtException('Not connected');
    try {
      final users = await _sendCommand('/ip/hotspot/user/print', args: {
        '.proplist': 'name',
      });
      _knownCodes.clear();
      for (final u in users) {
        final name = u['name'];
        if (name != null && name.isNotEmpty) _knownCodes.add(name);
      }
    } catch (_) {}
  }

  List<String> generateUniqueCodes(int count, int length) {
    if (length < 4) length = 4;
    if (length > 24) length = 24;
    final rnd = Random.secure();
    final codes = <String>[];
    final localUsed = <String>{};
    int attempts = 0;
    final maxAttempts = count * 100;
    while (codes.length < count && attempts < maxAttempts) {
      attempts++;
      String code = '';
      for (int j = 0; j < length; j++) {
        code += rnd.nextInt(10).toString();
      }
      if (_knownCodes.contains(code)) continue;
      if (localUsed.contains(code)) continue;
      localUsed.add(code);
      codes.add(code);
    }
    _knownCodes.addAll(codes);
    if (codes.length < count) {
      throw MtException('Could not generate $count unique codes');
    }
    return codes;
  }

  // ==========================================
  // Connection management
  // ==========================================
  void close() {
    _heartbeat?.cancel();
    _heartbeat = null;

    // Fail any pending login
    if (_loginCompleter != null && !_loginCompleter!.isCompleted) {
      _loginCompleter!.completeError(const MtException('Disconnected'));
    }
    _loginCompleter = null;
    _inLogin = false;
    _loginReply.clear();

    // Fail any pending tagged commands
    final completers = List<Completer>.from(_completersByTag.values);
    _completersByTag.clear();
    _rowsByTag.clear();
    for (final c in completers) {
      if (!c.isCompleted) {
        c.completeError(const MtException('Disconnected'));
      }
    }

    _sub?.cancel();
    _sub = null;
    _socket?.destroy();
    _socket = null;
    connected = false;
  }

  void disconnect() => close();
}
