import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

class MtException implements Exception {
  final String message;
  const MtException(this.message);
  @override String toString() => message;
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
  const MtSnapshot({required this.users, required this.profiles, required this.active});
}

class MtApi {
  static final MtApi instance = MtApi._();
  MtApi._();

  Socket? _socket;
  StreamSubscription? _sub;
  Timer? _heartbeat;
  final List<int> _buffer = [];
  Completer<List<Map<String, String>>>? _completer;
  final List<Map<String, String>> _rows = [];
  bool connected = false;

  List<int> _encodeWord(String word) {
    final bytes = utf8.encode(word);
    final len = bytes.length;
    if (len < 0x80) return [len, ...bytes];
    if (len < 0x4000) return [0x80 | (len >> 8), len & 0xFF, ...bytes];
    if (len < 0x200000) return [0xC0 | (len >> 16), (len >> 8) & 0xFF, len & 0xFF, ...bytes];
    return [0xE0 | (len >> 24), (len >> 16) & 0xFF, (len >> 8) & 0xFF, len & 0xFF, ...bytes];
  }

  void _onData(Uint8List data) {
    _buffer.addAll(data);
    int offset = 0;
    while (offset < _buffer.length) {
      int len = _buffer[offset];
      int bytesRead = 1;
      if ((len & 0x80) != 0) {
        if ((len & 0xC0) == 0x80) {
          if (offset + 1 >= _buffer.length) break;
          len = ((len & 0x3F) << 8) | _buffer[offset + 1];
          bytesRead = 2;
        } else if ((len & 0xE0) == 0xC0) {
          if (offset + 2 >= _buffer.length) break;
          len = ((len & 0x1F) << 16) | (_buffer[offset + 1] << 8) | _buffer[offset + 2];
          bytesRead = 3;
        } else if ((len & 0xF0) == 0xE0) {
          if (offset + 3 >= _buffer.length) break;
          len = ((len & 0x0F) << 24) | (_buffer[offset + 1] << 16) | (_buffer[offset + 2] << 8) | _buffer[offset + 3];
          bytesRead = 4;
        }
      }
      if (offset + bytesRead + len > _buffer.length) break;
      if (len == 0) { offset += bytesRead; continue; }
      
      final word = utf8.decode(_buffer.sublist(offset + bytesRead, offset + bytesRead + len), allowMalformed: true);
      
      if (word == '!re') {
        _rows.add({});
      } else if (word.startsWith('=')) {
        if (_rows.isNotEmpty) {
          final parts = word.substring(1).split('=');
          if (parts.length >= 2) _rows.last[parts[0]] = parts.sublist(1).join('=');
        } else {
          final parts = word.substring(1).split('=');
          if (parts.length >= 2) _rows.add({parts[0]: parts.sublist(1).join('=')});
        }
      } else if (word == '!done') {
        if (_completer != null && !_completer!.isCompleted) {
          _completer!.complete(List.from(_rows));
          _completer = null;
        }
      } else if (word == '!trap' || word == '!fatal') {
        if (_completer != null && !_completer!.isCompleted) {
          _completer!.completeError(const MtException('Router rejected operation'));
          _completer = null;
        }
      }
      offset += bytesRead + len;
    }
    if (offset > 0) _buffer.removeRange(0, offset);
  }

  Future<List<Map<String, String>>> _sendCommand(String path, {Map<String, String>? args}) async {
    if (_socket == null) throw const MtException('Not connected');
    final words = <String>[path];
    if (args != null) {
      for (final e in args.entries) words.add('=${e.key}=${e.value}');
    }
    final buffer = <int>[];
    for (final w in words) buffer.addAll(_encodeWord(w));
    buffer.add(0);
    _rows.clear();
    _completer = Completer();
    _socket!.add(buffer);
    await _socket!.flush();
    // زودنا الوقت لـ 60 ثانية عشان الراوتر يستحمل
    return _completer!.future.timeout(const Duration(seconds: 60)); 
  }

  Future<MtResult> login(String host, String user, String pass) async {
    try {
      disconnect();
      _socket = await Socket.connect(host, 8728, timeout: const Duration(seconds: 5));
      _buffer.clear();
      _rows.clear();
      _sub = _socket!.listen(_onData, onError: (e) { connected = false; }, onDone: () { connected = false; });

      final firstLogin = await _sendCommand('/login', args: {'name': user, 'password': pass});
      String? challenge;
      for (var row in firstLogin) {
        if (row.containsKey('ret')) challenge = row['ret'];
      }
      if (challenge != null) {
        final challengeBytes = <int>[];
        for (var i = 0; i < challenge.length; i += 2) {
          challengeBytes.add(int.parse(challenge.substring(i, i + 2), radix: 16));
        }
        final input = <int>[0, ...utf8.encode(pass), ...challengeBytes];
        final digest = md5.convert(input);
        await _sendCommand('/login', args: {'name': user, 'response': '00$digest'});
      }
      connected = true;
      
      _heartbeat?.cancel();
      _heartbeat = Timer.periodic(const Duration(minutes: 2), (timer) async {
        if (!connected) return;
        try {
          await _sendCommand('/system/clock/print');
        } catch (_) {
          connected = false;
          timer.cancel();
        }
      });

      return const MtResult(true, 'Connected successfully!');
    } on TimeoutException {
      return const MtResult(false, 'Connection timeout.');
    } on SocketException {
      return const MtResult(false, 'Router unreachable. Check API and IP.');
    } catch (e) {
      if (e is MtException) return MtResult(false, e.message);
      return MtResult(false, 'Failed: $e');
    }
  }

  Future<List<Map<String, String>>> getProfiles() async {
    if (!connected) throw const MtException('Not connected');
    // بنجيب الحاجات المهمة بس
    return _sendCommand('/ip/hotspot/user/profile/print', args: {
      '.proplist': 'name,rate-limit,shared-users'
    });
  }

  Future<List<Map<String, String>>> getUsers() async {
    if (!connected) throw const MtException('Not connected');
    // بنجيب الحاجات المهمة بس
    return _sendCommand('/ip/hotspot/user/print', args: {
      '.proplist': 'name,password,profile,comment,disabled,bytes-in,bytes-out,limit-bytes-total,limit-uptime'
    });
  }
  
  Future<List<Map<String, String>>> getActiveUsers() async {
    if (!connected) throw const MtException('Not connected');
    // بنجيب الحاجات المهمة بس
    return _sendCommand('/ip/hotspot/active/print', args: {
      '.proplist': 'user'
    });
  }

  Future<MtSnapshot> getSnapshot() async {
    if (!connected) throw const MtException('Not connected');
    try {
      final users = await getUsers();
      final profiles = await getProfiles();
      final active = await getActiveUsers();
      return MtSnapshot(users: users.length, profiles: profiles.length, active: active.length);
    } catch (e) {
      throw MtException('Failed to read data: $e');
    }
  }

  Future<void> deleteUser(String id) async {
    await _sendCommand('/ip/hotspot/user/remove', args: {'.id': id});
  }

  Future<void> resetUserCounters(String id) async {
    await _sendCommand('/ip/hotspot/user/reset-counters', args: {'.id': id});
  }

  Future<void> setUserDisabled(String id, bool disabled) async {
    await _sendCommand('/ip/hotspot/user/set', args: {'.id': id, 'disabled': disabled ? 'yes' : 'no'});
  }
  
  Future<void> updateUser(String id, String profile, String password, String comment) async {
    await _sendCommand('/ip/hotspot/user/set', args: {
      '.id': id,
      'profile': profile,
      'password': password,
      'comment': comment,
    });
  }

  Future<void> deleteProfile(String id) async {
    await _sendCommand('/ip/hotspot/user/profile/remove', args: {'.id': id});
  }

  Future<void> addProfile(String name, String rateLimit, String sharedUsers) async {
    await _sendCommand('/ip/hotspot/user/profile/add', args: {
      'name': name,
      'rate-limit': rateLimit,
      'shared-users': sharedUsers,
    });
  }

  Future<void> updateProfile(String id, String name, String rateLimit, String sharedUsers) async {
    await _sendCommand('/ip/hotspot/user/profile/set', args: {
      '.id': id,
      'name': name,
      'rate-limit': rateLimit,
      'shared-users': sharedUsers,
    });
  }

  void disconnect() {
    _heartbeat?.cancel();
    _heartbeat = null;
    _sub?.cancel();
    _socket?.destroy();
    _socket = null;
    _sub = null;
    connected = false;
    if (_completer != null && !_completer!.isCompleted) {
      _completer!.completeError(const MtException('Disconnected'));
    }
    _completer = null;
  }
}
