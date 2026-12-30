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

  // حفظ بيانات الاتصال لإعادة الاتصال التلقائي في أي وقت
  String? _lastHost;
  String? _lastUser;
  String? _lastPass;
  bool _manualDisconnect = false;

  // Single-completer approach (proven working)
  Completer<List<Map<String, String>>>? _completer;
  final List<Map<String, String>> _rows = [];
  Future<void> _queue = Future<void>.value();

  final Set<String> _knownCodes = {};

  // ===== حالة الدفعات (Pipelining) =====
  Completer<void>? _batchCompleter;
  int _batchRemaining = 0;
  int _batchSuccessCount = 0;
  int _batchFailedCount = 0;

  String? get lastHost => _lastHost;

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

    if (type == '!re') {
      final row = <String, String>{};
      for (var i = 1; i < words.length; i++) {
        final w = words[i];
        if (!w.startsWith('=')) continue;
        final eq = w.indexOf('=', 1);
        if (eq < 0) continue;
        row[w.substring(1, eq)] = w.substring(eq + 1);
      }
      _rows.add(row);
    } else if (type == '!done') {
      // وضع الدفعة
      if (_batchCompleter != null) {
        _batchSuccessCount++;
        _batchRemaining--;
        if (_batchRemaining <= 0) {
          final c = _batchCompleter;
          _batchCompleter = null;
          if (c != null && !c.isCompleted) c.complete();
        }
        return;
      }
      // وضع الأمر المفرد
      final c = _completer;
      _completer = null;
      if (c != null && !c.isCompleted) {
        c.complete(List<Map<String, String>>.from(_rows));
      }
    } else if (type == '!trap') {
      // وضع الدفعة
      if (_batchCompleter != null) {
        _batchFailedCount++;
        _batchRemaining--;
        if (_batchRemaining <= 0) {
          final c = _batchCompleter;
          _batchCompleter = null;
          if (c != null && !c.isCompleted) c.complete();
        }
        return;
      }
      // وضع الأمر المفرد
      String msg = 'Router trap';
      for (var i = 1; i < words.length; i++) {
        final w = words[i];
        if (w.startsWith('=message=')) msg = w.substring(9);
      }
      final c = _completer;
      _completer = null;
      if (c != null && !c.isCompleted) {
        c.completeError(MtException(msg));
      }
    } else if (type == '!fatal') {
      // وضع الدفعة
      if (_batchCompleter != null) {
        final c = _batchCompleter;
        _batchCompleter = null;
        _batchRemaining = 0;
        if (c != null && !c.isCompleted) {
          c.completeError(const MtException('Fatal error from router'));
        }
      }
      // وضع الأمر المفرد
      final c = _completer;
      _completer = null;
      if (c != null && !c.isCompleted) {
        c.completeError(const MtException('Fatal error from router'));
      }
      _dropSocketOnly();
    }
  }

  void _dropSocketOnly() {
    // الدفعة
    final bc = _batchCompleter;
    _batchCompleter = null;
    _batchRemaining = 0;
    if (bc != null && !bc.isCompleted) {
      bc.completeError(const MtException('Socket dropped'));
    }

    // الأمر المفرد
    final c = _completer;
    _completer = null;
    if (c != null && !c.isCompleted) {
      c.completeError(const MtException('Socket dropped'));
    }

    _sub?.cancel();
    _sub = null;
    try {
      _socket?.destroy();
    } catch (_) {}
    _socket = null;
    connected = false;
  }

  Future<void> _connectAndAuth(String host, String user, String pass) async {
    _dropSocketOnly();
    String cleanHost = host.trim();
    int port = 8728;
    if (cleanHost.contains(':')) {
      final parts = cleanHost.split(':');
      cleanHost = parts[0].trim();
      port = int.tryParse(parts[1].trim()) ?? 8728;
    }

    _socket = await Socket.connect(
      cleanHost,
      port,
      timeout: const Duration(seconds: 7),
    );
    _socket!.setOption(SocketOption.tcpNoDelay, true);
    _buffer.clear();
    _rows.clear();
    _sub = _socket!.listen(
      _onData,
      onError: (e) => _dropSocketOnly(),
      onDone: () => _dropSocketOnly(),
    );
    connected = true;

    final firstReply = await _rawWriteAndWait(
      '/login',
      args: {'name': user, 'password': pass},
    );

    String? challenge;
    for (final row in firstReply) {
      if (row.containsKey('ret')) {
        challenge = row['ret'];
        break;
      }
    }

    if (challenge != null && challenge.isNotEmpty) {
      final challengeBytes = <int>[];
      for (var i = 0; i < challenge.length; i += 2) {
        challengeBytes.add(
          int.parse(challenge.substring(i, i + 2), radix: 16),
        );
      }
      final input = <int>[0, ...utf8.encode(pass), ...challengeBytes];
      final digest = md5.convert(input);
      await _rawWriteAndWait('/login', args: {
        'name': user,
        'response': '00$digest',
      });
    }
  }

  Future<List<Map<String, String>>> _rawWriteAndWait(
    String path, {
    Map<String, String>? args,
    List<String> queries = const [],
  }) async {
    if (_socket == null || !connected) {
      throw const MtException('Not connected');
    }

    final words = <String>[path];
    if (args != null) {
      for (final e in args.entries) {
        words.add('=${e.key}=${e.value}');
      }
    }
    for (final q in queries) {
      words.add(q);
    }

    final buffer = <int>[];
    for (final w in words) buffer.addAll(_encodeWord(w));
    buffer.add(0);

    _rows.clear();
    final completer = Completer<List<Map<String, String>>>();
    _completer = completer;

    _socket!.add(buffer);
    await _socket!.flush();

    return completer.future.timeout(
      const Duration(seconds: 30),
      onTimeout: () {
        _completer = null;
        _dropSocketOnly();
        throw const MtException('Command timeout');
      },
    );
  }

  Future<List<Map<String, String>>> _sendCommand(
    String path, {
    Map<String, String>? args,
    List<String> queries = const [],
  }) {
    final job = _queue.then((_) async {
      if ((_socket == null || !connected) &&
          !_manualDisconnect &&
          _lastHost != null &&
          _lastUser != null &&
          _lastPass != null) {
        await _connectAndAuth(_lastHost!, _lastUser!, _lastPass!);
      }

      if (_socket == null || !connected) {
        throw const MtException('Not connected');
      }

      try {
        return await _rawWriteAndWait(path, args: args, queries: queries);
      } catch (e) {
        if (!_manualDisconnect &&
            _lastHost != null &&
            _lastUser != null &&
            _lastPass != null &&
            e is! MtException) {
          await _connectAndAuth(_lastHost!, _lastUser!, _lastPass!);
          return await _rawWriteAndWait(path, args: args, queries: queries);
        }
        rethrow;
      }
    });

    _queue = job.then<void>((_) {}, onError: (Object e, StackTrace s) {});
    return job;
  }

  Future<MtResult> login(String host, String user, String pass) async {
    try {
      _manualDisconnect = false;
      _lastHost = host;
      _lastUser = user;
      _lastPass = pass;

      await _connectAndAuth(host, user, pass);

      _heartbeat?.cancel();
      _heartbeat = Timer.periodic(const Duration(seconds: 15), (timer) async {
        if (_manualDisconnect) return;
        try {
          await _sendCommand('/system/identity/print');
        } catch (_) {}
      });

      return const MtResult(true, 'Connected successfully!');
    } on TimeoutException {
      connected = false;
      return const MtResult(false, 'Connection timeout (5s).');
    } on SocketException {
      connected = false;
      return const MtResult(false, 'Router unreachable. Check IP & API port.');
    } catch (e) {
      connected = false;
      if (e is MtException) return MtResult(false, e.message);
      return MtResult(false, 'Failed: $e');
    }
  }

  Future<List<Map<String, String>>> getProfiles() async {
    return _sendCommand('/ip/hotspot/user/profile/print', args: {
      '.proplist': '.id,name,rate-limit,shared-users',
    });
  }

  Future<List<Map<String, String>>> getUsers() async {
    return _sendCommand('/ip/hotspot/user/print', args: {
      '.proplist':
          '.id,name,password,profile,email,comment,disabled,bytes-in,bytes-out,limit-bytes-total,limit-uptime',
    });
  }

  Future<List<Map<String, String>>> getActiveUsers() async {
    return _sendCommand('/ip/hotspot/active/print', args: {
      '.proplist': '.id,user',
    });
  }

  // ✅ [جديد] نسخة موسعة — للمتصلين الآن (ActiveUsersScreen)
  Future<List<Map<String, String>>> getActiveUsersFull() async {
    return _sendCommand('/ip/hotspot/active/print', args: {
      '.proplist': '.id,user,address,mac-address,uptime,bytes-in,bytes-out,radius',
    });
  }

  Future<MtSnapshot> getSnapshot() async {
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
Future<void> kickActiveUser(String id) async {
  await _sendCommand('/ip/hotspot/active/remove', args: {'.id': id});
}
Future<void> kickUMSession(String id) async {
  await _sendCommand('$_umBase/session/remove', args: {'.id': id});
}
  Future<void> deleteUser(String id) async {
    if (id.isEmpty) throw const MtException('Invalid user ID');
    await _sendCommand('/ip/hotspot/user/remove', args: {'.id': id});
  }

  Future<int> deleteUsersBulk(
    List<String> ids, {
    void Function(int completed, int total)? onProgress,
  }) async {
    int completed = 0;
    final validIds = ids.where((id) => id.isNotEmpty).toList();
    for (int i = 0; i < validIds.length; i++) {
      try {
        await _sendCommand('/ip/hotspot/user/remove', args: {'.id': validIds[i]});
        completed++;
      } catch (_) {}
      if ((i + 1) % 20 == 0) {
        onProgress?.call(completed, validIds.length);
        await Future.delayed(const Duration(milliseconds: 15));
      }
    }
    onProgress?.call(completed, validIds.length);
    return completed;
  }

  Future<int> deleteUsersByNames(List<String> names) async {
    if (names.isEmpty) return 0;
    final targetSet = names.toSet();
    final allUsers = await getUsers();
    final idsToDelete = <String>[];
    for (final u in allUsers) {
      final name = u['name'];
      final id = u['.id'];
      if (name != null && id != null && targetSet.contains(name)) {
        idsToDelete.add(id);
      }
    }
    return deleteUsersBulk(idsToDelete);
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

  // تعديل مستخدم كامل (اسم/باقة/باسورد/ملاحظة)
  Future<void> updateUserFull(
    String id, {
    String? name,
    String? profile,
    String? password,
    String? comment,
  }) async {
    final args = <String, String>{'.id': id};
    if (name != null && name.trim().isNotEmpty) args['name'] = name.trim();
    if (profile != null && profile.trim().isNotEmpty) {
      args['profile'] = profile.trim();
    }
    if (password != null && password.isNotEmpty) args['password'] = password;
    if (comment != null) args['comment'] = comment;
    await _sendCommand('/ip/hotspot/user/set', args: args);
  }

  // إضافة مستخدم واحد (للإضافة / النسخ)
  Future<void> addUserSingle({
    required String name,
    required String password,
    required String profile,
    required String comment,
    String? limitUptime,
    String? limitBytesTotal,
  }) async {
    final args = <String, String>{
      'name': name.trim(),
      'profile': profile,
    };
    if (password.isNotEmpty) args['password'] = password;
    if (comment.isNotEmpty) args['comment'] = comment;
    if (limitUptime != null && limitUptime.isNotEmpty) {
      args['limit-uptime'] = limitUptime;
    }
    if (limitBytesTotal != null && limitBytesTotal.isNotEmpty) {
      args['limit-bytes-total'] = limitBytesTotal;
    }
    await _sendCommand('/ip/hotspot/user/add', args: args);
  }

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

  // إنشاء كروت جماعي — Pipelining (سريع جدًا: 5000 كرت ~3 ثواني)
  Future<int> createVouchersBulk(
    List<Map<String, String>> vouchers,
    void Function(int completed, int total, int failed)? onProgress, {
    int batchSize = 50,
  }) async {
    if (vouchers.isEmpty) return 0;
    if (batchSize < 1) batchSize = 50;

    final job = _queue.then((_) async {
      if ((_socket == null || !connected) &&
          !_manualDisconnect &&
          _lastHost != null &&
          _lastUser != null &&
          _lastPass != null) {
        await _connectAndAuth(_lastHost!, _lastUser!, _lastPass!);
      }
      if (_socket == null || !connected) {
        throw const MtException('Not connected');
      }

      int totalSuccess = 0;
      int totalFailed = 0;
      final total = vouchers.length;

      for (int start = 0; start < total; start += batchSize) {
        final end = (start + batchSize).clamp(0, total);
        final batch = vouchers.sublist(start, end);

        _batchSuccessCount = 0;
        _batchFailedCount = 0;
        _batchRemaining = batch.length;
        _batchCompleter = Completer<void>();

        for (final v in batch) {
          final words = <String>['/ip/hotspot/user/add'];
          for (final e in v.entries) {
            words.add('=${e.key}=${e.value}');
          }
          final buffer = <int>[];
          for (final w in words) buffer.addAll(_encodeWord(w));
          buffer.add(0);
          _socket!.add(buffer);
        }
        await _socket!.flush();

        try {
          await _batchCompleter!.future.timeout(const Duration(seconds: 120));
        } on TimeoutException {
          _batchCompleter = null;
          _batchRemaining = 0;
          _dropSocketOnly();
          throw const MtException('Batch timeout');
        } catch (e) {
          _batchCompleter = null;
          _batchRemaining = 0;
          if (e is MtException) rethrow;
          throw MtException('Batch failed: $e');
        }

        totalSuccess += _batchSuccessCount;
        totalFailed += _batchFailedCount;

        onProgress?.call(totalSuccess, total, totalFailed);

        if (end < total) {
          await Future.delayed(const Duration(milliseconds: 5));
        }
      }

      return totalSuccess;
    });

    _queue = job.then<void>((_) {}, onError: (Object e, StackTrace s) {});
    return job;
  }

  Future<void> refreshKnownCodes() async {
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

  void close() {
    _manualDisconnect = true;
    _heartbeat?.cancel();
    _heartbeat = null;
    _dropSocketOnly();
  }

  void disconnect() => close();

  // الصلاحيات: Profiles On-Login + Scripts + Schedulers

  Future<List<Map<String, String>>> getProfilesWithOnLogin() async {
    return _sendCommand('/ip/hotspot/user/profile/print', args: {
      '.proplist': '.id,name,rate-limit,shared-users,on-login',
    });
  }

  Future<void> setProfileOnLogin(String id, String onLogin) async {
    await _sendCommand('/ip/hotspot/user/profile/set', args: {
      '.id': id,
      'on-login': onLogin,
    });
  }

  Future<List<Map<String, String>>> getScripts() async {
    return _sendCommand('/system/script/print', args: {
      '.proplist': '.id,name,source',
    });
  }

  Future<String?> getScriptIdByName(String name) async {
    final scripts = await getScripts();
    for (final s in scripts) {
      if (s['name'] == name) return s['.id'];
    }
    return null;
  }

  Future<void> addOrUpdateScript(
    String name,
    String source, {
    String? comment,
  }) async {
    final existing = await getScriptIdByName(name);
    if (existing != null) {
      await _sendCommand('/system/script/remove', args: {'.id': existing});
    }
    final args = <String, String>{
      'name': name,
      'source': source,
      'policy': 'read,write,test',
    };
    if (comment != null && comment.isNotEmpty) {
      args['comment'] = comment;
    }
    await _sendCommand('/system/script/add', args: args);
  }

  Future<void> removeScriptByName(String name) async {
    final id = await getScriptIdByName(name);
    if (id != null) {
      await _sendCommand('/system/script/remove', args: {'.id': id});
    }
  }

  Future<List<Map<String, String>>> getSchedulers() async {
    return _sendCommand('/system/scheduler/print', args: {
      '.proplist': '.id,name,interval,on-event',
    });
  }

  Future<String?> getSchedulerIdByName(String name) async {
    final list = await getSchedulers();
    for (final s in list) {
      if (s['name'] == name) return s['.id'];
    }
    return null;
  }

  Future<void> addOrUpdateScheduler(
    String name,
    String interval,
    String onEvent, {
    String? startTime,
    String? comment,
  }) async {
    final existing = await getSchedulerIdByName(name);
    if (existing != null) {
      await _sendCommand('/system/scheduler/remove', args: {'.id': existing});
    }
    final args = <String, String>{
      'name': name,
      'interval': interval,
      'on-event': onEvent,
    };
    if (startTime != null && startTime.isNotEmpty) {
      args['start-time'] = startTime;
    }
    if (comment != null && comment.isNotEmpty) {
      args['comment'] = comment;
    }
    await _sendCommand('/system/scheduler/add', args: args);
  }

  Future<void> removeSchedulerByName(String name) async {
    final id = await getSchedulerIdByName(name);
    if (id != null) {
      await _sendCommand('/system/scheduler/remove', args: {'.id': id});
    }
  }

  // الزمن والمنطقة الزمنية
  Future<List<Map<String, String>>> getClock() async {
    return _sendCommand('/system/clock/print', args: {
      '.proplist': 'time,date,time-zone-name,gmt-offset,time-zone-autodetect',
    });
  }

  Future<void> setTimezone(String timeZoneName) async {
    await _sendCommand('/system/clock/set', args: {
      'time-zone-autodetect': 'no',
      'time-zone-name': timeZoneName,
    });
  }

  // ==========================================
// User Manager (RADIUS) — v6/v7
// ==========================================
String? _routerVersion;
Future<void>? _detecting;
Future<void> _detectVersion() {
  return _detecting ??= () async {
    try {
      final res = await _sendCommand('/system/resource/print', args: {'.proplist': 'version'});
      if (res.isNotEmpty) {
        final v = (res.first['version'] ?? '').toString();
        _routerVersion = v.startsWith('6.') ? 'v6' : 'v7';
      }
    } catch (_) { _routerVersion = 'v7'; }
  }();
}
String get _umBase => _routerVersion == 'v6' ? '/tool/user-manager' : '/user-manager';
Future<List<Map<String, String>>> getUMProfiles() async {
  if (_routerVersion == null) await _detectVersion();
  return _sendCommand('$_umBase/profile/print');
}
Future<List<Map<String, String>>> getUMUsers() async {
  if (_routerVersion == null) await _detectVersion();
  final rows = await _sendCommand('$_umBase/user/print');
  for (final r in rows) {
    r['name'] ??= r['username'] ?? '';
  }
  return rows;
}
Future<List<Map<String, String>>> getUMSessions() async {
  if (_routerVersion == null) await _detectVersion();
  final rows = await _sendCommand('$_umBase/session/print', args: {
    '?active': 'yes',
    '.proplist': '.id,user,username,active,uptime,address,calling-station-id,bytes-in,bytes-out,profile',
  });
  return rows.map((r) {
    r['user'] ??= r['username'] ?? '';
    return r;
  }).toList();
}
Future<List<String>> getUMExpiredSessionIds() async {
  if (_routerVersion == null) await _detectVersion();
  final rows = await _sendCommand('$_umBase/session/print', args: {
    '?active': 'no',
    '.proplist': '.id,active',
  });
  return rows.map((r) => r['.id'] ?? '').where((e) => e.isNotEmpty).toList();
}
Future<void> removeUMSessionsFast(List<String> ids) async {
  if (_routerVersion == null) await _detectVersion();
  await _sendCommand('$_umBase/session/remove', args: {
    'numbers': ids.join(','),
  });
}
Future<void> addUMProfile(String name, String validity, String price) async {
  if (_routerVersion == null) await _detectVersion();
  await _sendCommand('$_umBase/profile/add', args: {
    'name': name,
    'validity': validity,
    'price': price,
  });
}
Future<void> setUMProfile(String id, String validity, String price) async {
  if (_routerVersion == null) await _detectVersion();
  await _sendCommand('$_umBase/profile/set', args: {
    '.id': id,
    'validity': validity,
    'price': price,
  });
}
Future<void> removeUMProfile(String id) async {
  if (_routerVersion == null) await _detectVersion();
  await _sendCommand('$_umBase/profile/remove', args: {'.id': id});
}
Future<void> removeUMUser(String id) async {
  if (_routerVersion == null) await _detectVersion();
  await _sendCommand('$_umBase/user/remove', args: {'.id': id});
}
Future<void> setUMUserDisabled(String id, bool disabled) async {
  if (_routerVersion == null) await _detectVersion();
  await _sendCommand('$_umBase/user/set', args: {
    '.id': id,
    'disabled': disabled ? 'yes' : 'no',
  });
}
Future<void> setUMUser(String id, String password, String comment) async {
  if (_routerVersion == null) await _detectVersion();
  await _sendCommand('$_umBase/user/set', args: {
    '.id': id,
    'password': password,
    'comment': comment,
  });
}
Future<List<Map<String, String>>> getUMLimitations() async {
  if (_routerVersion == null) await _detectVersion();
  return _sendCommand('$_umBase/limitation/print');
}
Future<List<Map<String, String>>> getUMProfilesWithLimitations() async {
  final profiles = await getUMProfiles();
  final limitations = await getUMLimitations();
  final limByName = <String, Map<String, String>>{};
  for (final l in limitations) {
    final nm = l['name'] ?? '';
    if (nm.isNotEmpty) limByName[nm] = l;
  }
  final result = <Map<String, String>>[];
  for (final p in profiles) {
    final merged = Map<String, String>.from(p);
    final limName = p['limitation'] ?? '';
    if (limName.isNotEmpty) {
      final lim = limByName[limName];
      if (lim != null) {
        merged['transfer-limit'] = lim['transfer-limit'] ?? '';
        merged['uptime-limit'] = lim['uptime-limit'] ?? '';
        merged['rate-limit'] = lim['rate-limit'] ?? '';
      }
    }
    result.add(merged);
  }
  return result;
}
Future<int> createUMUsersBulk(
  List<Map<String, String>> users,
  void Function(int completed, int total, int failed)? onProgress, {
  int batchSize = 50,
}) async {
  if (users.isEmpty) return 0;
  if (batchSize < 1) batchSize = 50;
  if (_routerVersion == null) await _detectVersion();
  final job = _queue.then((_) async {
    if ((_socket == null || !connected) && !_manualDisconnect && _lastHost != null && _lastUser != null && _lastPass != null) {
      await _connectAndAuth(_lastHost!, _lastUser!, _lastPass!);
    }
    if (_socket == null || !connected) {
      throw const MtException('Not connected');
    }
    int totalSuccess = 0;
    int totalFailed = 0;
    final total = users.length;
    for (int start = 0; start < total; start += batchSize) {
      final end = (start + batchSize).clamp(0, total);
      final batch = users.sublist(start, end);
      _batchSuccessCount = 0;
      _batchFailedCount = 0;
      _batchRemaining = batch.length * 2;
      _batchCompleter = Completer<void>();
      for (final u in batch) {
        final profile = u['_profile'] ?? '';
        final name = u['name'] ?? u['username'] ?? '';
        final wordsAdd = <String>['$_umBase/user/add'];
        for (final e in u.entries) {
          if (e.key.startsWith('_')) continue;
          var key = e.key;
          if (_routerVersion == 'v6' && key == 'name') key = 'username';
          wordsAdd.add('=$key=${e.value}');
        }
        final bufAdd = <int>[];
        for (final w in wordsAdd) bufAdd.addAll(_encodeWord(w));
        bufAdd.add(0);
        _socket!.add(bufAdd);
        if (profile.isNotEmpty && name.isNotEmpty) {
          final wordsProf = <String>['$_umBase/user-profile/add'];
          wordsProf.add('=user=$name');
          wordsProf.add('=profile=$profile');
          final bufProf = <int>[];
          for (final w in wordsProf) bufProf.addAll(_encodeWord(w));
          bufProf.add(0);
          _socket!.add(bufProf);
        } else {
          _batchRemaining--;
          _batchSuccessCount++;
          if (_batchRemaining <= 0) {
            final c = _batchCompleter;
            _batchCompleter = null;
            if (c != null && !c.isCompleted) c.complete();
          }
        }
      }
      await _socket!.flush();
      try {
        await _batchCompleter!.future.timeout(const Duration(seconds: 120));
      } on TimeoutException {
        _batchCompleter = null;
        _batchRemaining = 0;
        _dropSocketOnly();
        throw const MtException('Batch timeout');
      } catch (e) {
        _batchCompleter = null;
        _batchRemaining = 0;
        if (e is MtException) rethrow;
        throw MtException('Batch failed: $e');
      }
      totalSuccess += _batchSuccessCount ~/ 2;
      totalFailed += _batchFailedCount;
      onProgress?.call(totalSuccess, total, totalFailed);
      if (end < total) {
        await Future.delayed(const Duration(milliseconds: 5));
      }
    }
    return totalSuccess;
  });
  _queue = job.then<void>((_) {}, onError: (Object e, StackTrace s) {});
  return job;
}
  // حذف مستخدمي UM بالأسماء (للسجل عند الحذف من الراوتر)
  Future<int> deleteUMUsersByNames(List<String> usernames) async {
    if (usernames.isEmpty) return 0;
    final targetSet = usernames.toSet();
    final allUsers = await getUMUsers();
    final idsToDelete = <String>[];
    for (final u in allUsers) {
      final nm = u['username'] ?? u['name'] ?? '';
      final id = u['.id'];
      if (nm.isNotEmpty && id != null && targetSet.contains(nm)) {
        idsToDelete.add(id);
      }
    }
    int completed = 0;
    for (final id in idsToDelete) {
      try {
        await _sendCommand('/user-manager/user/remove', args: {'.id': id});
        completed++;
      } catch (_) {}
    }
    return completed;
  }
}
