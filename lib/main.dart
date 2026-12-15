import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';

enum MikroTikProtocol { api, apiSsl, restHttp, restHttps }

enum AuthMode { voucher, usernameOnly, userpass }

enum CharsetMode { numbers, upperSafe, lowerSafe, alphanumeric }

enum PaperFormat { a4, a5, thermal80, thermal58 }

class Voucher {
  final String id;
  final String username;
  final String password;
  final String profile;
  final String timeLimit;
  final String dataLimit;
  final String speedLimit;
  final String price;
  final String comment;
  final String server;
  bool synced;

  Voucher({
    required this.id,
    required this.username,
    required this.password,
    required this.profile,
    required this.timeLimit,
    required this.dataLimit,
    required this.speedLimit,
    required this.price,
    required this.comment,
    this.server = 'all',
    this.synced = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'password': password,
        'profile': profile,
        'timeLimit': timeLimit,
        'dataLimit': dataLimit,
        'speedLimit': speedLimit,
        'price': price,
        'comment': comment,
        'server': server,
        'synced': synced,
      };

  factory Voucher.fromJson(Map<String, dynamic> json) => Voucher(
        id: (json['id'] ?? '').toString(),
        username: (json['username'] ?? '').toString(),
        password: (json['password'] ?? '').toString(),
        profile: (json['profile'] ?? 'default').toString(),
        timeLimit: (json['timeLimit'] ?? '').toString(),
        dataLimit: (json['dataLimit'] ?? '').toString(),
        speedLimit: (json['speedLimit'] ?? '').toString(),
        price: (json['price'] ?? '').toString(),
        comment: (json['comment'] ?? '').toString(),
        server: (json['server'] ?? 'all').toString(),
        synced: json['synced'] == true,
      );
}

class GeneratorSettings {
  int quantity;
  AuthMode authMode;
  String prefix;
  int codeLength;
  int passwordLength;
  CharsetMode charset;
  String profile;
  String timeLimit;
  String dataLimit;
  String speedLimit;
  String price;
  String server;
  String batchComment;

  GeneratorSettings({
    this.quantity = 40,
    this.authMode = AuthMode.voucher,
    this.prefix = '',
    this.codeLength = 6,
    this.passwordLength = 4,
    this.charset = CharsetMode.numbers,
    this.profile = '1Day-3GB',
    this.timeLimit = '1d',
    this.dataLimit = '3G',
    this.speedLimit = '6M/2M',
    this.price = '5',
    this.server = 'all',
    this.batchComment = 'hotspot-batch',
  });
}

class StudioConfig {
  String networkName;
  String loginUrl;
  String currency;
  String supportPhone;
  String footerNote;
  PaperFormat paperFormat;
  int columns;
  int rows;
  bool showQr;
  bool showSpeed;
  bool showCutGuides;

  StudioConfig({
    this.networkName = 'شبكة الواي فاي السريعة',
    this.loginUrl = 'http://wifi.net/login',
    this.currency = 'ر.س',
    this.supportPhone = '0500000000',
    this.footerNote = 'صالح لجهاز واحد · حافظ على سرية الكود',
    this.paperFormat = PaperFormat.a4,
    this.columns = 4,
    this.rows = 10,
    this.showQr = true,
    this.showSpeed = true,
    this.showCutGuides = true,
  });
}

class MikroTikConfig {
  String host;
  int port;
  String username;
  String password;
  MikroTikProtocol protocol;
  bool ignoreTlsErrors;

  MikroTikConfig({
    this.host = '192.168.88.1',
    this.port = 8728,
    this.username = 'admin',
    this.password = '',
    this.protocol = MikroTikProtocol.api,
    this.ignoreTlsErrors = true,
  });

  Map<String, dynamic> toJson() => {
        'host': host,
        'port': port,
        'username': username,
        'password': password,
        'protocol': protocol.name,
        'ignoreTlsErrors': ignoreTlsErrors,
      };

  factory MikroTikConfig.fromJson(Map<String, dynamic> json) => MikroTikConfig(
        host: (json['host'] ?? '192.168.88.1').toString(),
        port: (json['port'] is int)
            ? json['port'] as int
            : int.tryParse((json['port'] ?? '8728').toString()) ?? 8728,
        username: (json['username'] ?? 'admin').toString(),
        password: (json['password'] ?? '').toString(),
        protocol: MikroTikProtocol.values.firstWhere(
          (e) => e.name == json['protocol'],
          orElse: () => MikroTikProtocol.api,
        ),
        ignoreTlsErrors: json['ignoreTlsErrors'] != false,
      );
}

class MikroTikProfileInfo {
  final String name;
  final String rateLimit;
  final String sharedUsers;
  final String sessionTimeout;

  MikroTikProfileInfo({
    required this.name,
    this.rateLimit = '',
    this.sharedUsers = '1',
    this.sessionTimeout = '',
  });
}

class RouterTestResult {
  final String identity;
  final String version;
  final String boardName;
  final String uptime;
  final List<MikroTikProfileInfo> profiles;

  RouterTestResult({
    required this.identity,
    required this.version,
    required this.boardName,
    required this.uptime,
    required this.profiles,
  });
}

class SyncResult {
  int total;
  int added;
  int skipped;
  int failed;
  List<String> errors;

  SyncResult({
    required this.total,
    this.added = 0,
    this.skipped = 0,
    this.failed = 0,
    List<String>? errors,
  }) : errors = errors ?? [];
}

class SavedBatch {
  final String id;
  final String name;
  final String createdAt;
  final String profile;
  final int count;
  final String price;
  final String currency;
  final List<Voucher> vouchers;

  SavedBatch({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.profile,
    required this.count,
    required this.price,
    required this.currency,
    required this.vouchers,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt,
        'profile': profile,
        'count': count,
        'price': price,
        'currency': currency,
        'vouchers': vouchers.map((v) => v.toJson()).toList(),
      };

  factory SavedBatch.fromJson(Map<String, dynamic> json) => SavedBatch(
        id: (json['id'] ?? '').toString(),
        name: (json['name'] ?? '').toString(),
        createdAt: (json['createdAt'] ?? '').toString(),
        profile: (json['profile'] ?? '').toString(),
        count: (json['count'] is int) ? json['count'] as int : 0,
        price: (json['price'] ?? '').toString(),
        currency: (json['currency'] ?? '').toString(),
        vouchers: (json['vouchers'] as List<dynamic>? ?? [])
            .map((e) => Voucher.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class VoucherToolbox {
  static const Map<CharsetMode, String> _charsets = {
    CharsetMode.numbers: '0123456789',
    CharsetMode.upperSafe: '23456789ABCDEFGHJKMNPQRSTUVWXYZ',
    CharsetMode.lowerSafe: '23456789abcdefghjkmnpqrstuvwxyz',
    CharsetMode.alphanumeric:
        '23456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz',
  };

  static final Random _rng = Random.secure();

  static String _randomString(int length, String chars) {
    final buf = StringBuffer();
    for (var i = 0; i < length; i++) {
      buf.write(chars[_rng.nextInt(chars.length)]);
    }
    return buf.toString();
  }

  static List<Voucher> generateBatch(GeneratorSettings settings) {
    final count = settings.quantity.clamp(1, 5000);
    final chars = _charsets[settings.charset]!;
    final used = <String>{};
    final list = <Voucher>[];
    final now = DateTime.now().millisecondsSinceEpoch;

    for (var i = 0; i < count; i++) {
      var username = '';
      var attempts = 0;
      do {
        username =
            '${settings.prefix.trim()}${_randomString(settings.codeLength, chars)}';
        attempts++;
      } while (used.contains(username) && attempts < 200);
      used.add(username);

      final password = switch (settings.authMode) {
        AuthMode.usernameOnly => '',
        AuthMode.voucher => username,
        AuthMode.userpass => _randomString(settings.passwordLength, chars),
      };

      list.add(Voucher(
        id: '$now-$i',
        username: username,
        password: password,
        profile: settings.profile.trim().isEmpty
            ? 'default'
            : settings.profile.trim(),
        timeLimit: settings.timeLimit.trim(),
        dataLimit: settings.dataLimit.trim(),
        speedLimit: settings.speedLimit.trim(),
        price: settings.price.trim(),
        comment: settings.batchComment.trim().isEmpty
            ? 'hotspot-batch'
            : settings.batchComment.trim(),
        server: settings.server.trim().isEmpty ? 'all' : settings.server.trim(),
      ));
    }
    return list;
  }

  static String buildQrPayload(String loginUrl, Voucher v) {
    final base = (loginUrl.trim().isEmpty ? 'http://wifi.net/login' : loginUrl)
        .trim()
        .replaceAll(RegExp(r'/+$'), '');
    final sep = base.contains('?') ? '&' : '?';
    final u = Uri.encodeQueryComponent(v.username);
    if (v.password.isEmpty) return '$base${sep}username=$u';
    final p = Uri.encodeQueryComponent(v.password);
    return '$base${sep}username=$u&password=$p';
  }

  static int? parseDataLimitToBytes(String? val) {
    if (val == null) return null;
    final clean = val.trim().toUpperCase();
    if (clean.isEmpty ||
        clean == 'مفتوح' ||
        clean == 'UNLIMITED' ||
        clean == '0') {
      return null;
    }
    final m =
        RegExp(r'^(\d+(?:\.\d+)?)\s*(K|KB|M|MB|G|GB|T|TB)?$').firstMatch(clean);
    if (m == null) return null;
    final numVal = double.tryParse(m.group(1)!) ?? 0;
    final unit = m.group(2) ?? 'M';
    if (unit.startsWith('K')) return (numVal * 1024).round();
    if (unit.startsWith('M')) return (numVal * 1024 * 1024).round();
    if (unit.startsWith('G')) return (numVal * 1024 * 1024 * 1024).round();
    if (unit.startsWith('T')) {
      return (numVal * 1024 * 1024 * 1024 * 1024).round();
    }
    return null;
  }

  static String formatBytesToLimit(String? bytesStr) {
    if (bytesStr == null || bytesStr.isEmpty) return 'مفتوح';
    final bytes = double.tryParse(bytesStr);
    if (bytes == null || bytes <= 0) return 'مفتوح';
    if (bytes >= 1024 * 1024 * 1024) {
      final g = ((bytes / (1024 * 1024 * 1024)) * 10).round() / 10;
      return '${g}G';
    }
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).round()}M';
    }
    return '${(bytes / 1024).round()}K';
  }

  static String generateRouterOsScript(List<Voucher> vouchers, String batch) {
    final lines = <String>[
      '# MikroTik RouterOS Hotspot Vouchers Script',
      '# Batch: $batch | Count: ${vouchers.length}',
      '/ip hotspot user',
    ];
    for (final v in vouchers) {
      final parts = <String>[
        'add name="${_esc(v.username)}"',
        'password="${_esc(v.password)}"',
        'profile="${_esc(v.profile)}"',
      ];
      if (v.server.isNotEmpty && v.server != 'all') {
        parts.add('server="${_esc(v.server)}"');
      }
      if (v.timeLimit.isNotEmpty && v.timeLimit != 'مفتوح') {
        parts.add('limit-uptime="${_esc(v.timeLimit)}"');
      }
      final bytes = parseDataLimitToBytes(v.dataLimit);
      if (bytes != null && bytes > 0) {
        parts.add('limit-bytes-total=$bytes');
      }
      if (v.comment.isNotEmpty) {
        parts.add('comment="${_esc(v.comment)}"');
      }
      lines.add(parts.join(' '));
    }
    return lines.join('\n');
  }

  static String _esc(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
}

class _PendingCommand {
  final Completer<({List<Map<String, String>> rows, Map<String, String> done})>
      completer = Completer();
  final List<Map<String, String>> rows = [];
  String? trapMessage;
}

class RouterOsApiSession {
  final MikroTikConfig config;
  Socket? _socket;
  final BytesBuilder _buffer = BytesBuilder(copy: false);
  final List<String> _currentSentence = [];
  final List<_PendingCommand> _pending = [];

  RouterOsApiSession(this.config);

  static Uint8List _encodeWord(String word) {
    final data = utf8.encode(word);
    final len = data.length;
    late Uint8List lenBytes;
    if (len < 0x80) {
      lenBytes = Uint8List.fromList([len]);
    } else if (len < 0x4000) {
      final val = len | 0x8000;
      lenBytes = Uint8List.fromList([(val >> 8) & 0xff, val & 0xff]);
    } else if (len < 0x200000) {
      final val = len | 0xc00000;
      lenBytes = Uint8List.fromList([
        (val >> 16) & 0xff,
        (val >> 8) & 0xff,
        val & 0xff,
      ]);
    } else if (len < 0x10000000) {
      final val = len | 0xe0000000;
      lenBytes = Uint8List.fromList([
        (val >> 24) & 0xff,
        (val >> 16) & 0xff,
        (val >> 8) & 0xff,
        val & 0xff,
      ]);
    } else {
      lenBytes = Uint8List.fromList([
        0xf0,
        (len >> 24) & 0xff,
        (len >> 16) & 0xff,
        (len >> 8) & 0xff,
        len & 0xff,
      ]);
    }
    final out = BytesBuilder(copy: false);
    out.add(lenBytes);
    out.add(data);
    return out.toBytes();
  }

  static ({int length, int bytesRead})? _decodeLength(Uint8List buf) {
    if (buf.isEmpty) return null;
    final b0 = buf[0];
    if ((b0 & 0x80) == 0) {
      return (length: b0, bytesRead: 1);
    }
    if ((b0 & 0xc0) == 0x80) {
      if (buf.length < 2) return null;
      return (length: ((b0 & 0x3f) << 8) | buf[1], bytesRead: 2);
    }
    if ((b0 & 0xe0) == 0xc0) {
      if (buf.length < 3) return null;
      return (
        length: ((b0 & 0x1f) << 16) | (buf[1] << 8) | buf[2],
        bytesRead: 3
      );
    }
    if ((b0 & 0xf0) == 0xe0) {
      if (buf.length < 4) return null;
      return (
        length: ((b0 & 0x0f) << 24) |
            (buf[1] << 16) |
            (buf[2] << 8) |
            buf[3],
        bytesRead: 4
      );
    }
    if (buf.length < 5) return null;
    return (
      length:
          (buf[1] << 24) | (buf[2] << 16) | (buf[3] << 8) | buf[4],
      bytesRead: 5
    );
  }

  Future<void> connect() async {
    try {
      if (config.protocol == MikroTikProtocol.apiSsl) {
        _socket = await SecureSocket.connect(
          config.host,
          config.port,
          timeout: const Duration(seconds: 8),
          onBadCertificate: (_) => config.ignoreTlsErrors,
        );
      } else {
        _socket = await Socket.connect(
          config.host,
          config.port,
          timeout: const Duration(seconds: 8),
        );
      }
    } catch (e) {
      throw Exception(
          'تعذر الاتصال بالراوتر (${config.host}:${config.port}): $e');
    }

    _socket!.listen(
      _onData,
      onError: (Object err) {
        for (final p in _pending) {
          if (!p.completer.isCompleted) {
            p.completer.completeError(err);
          }
        }
        _pending.clear();
      },
      onDone: () {
        for (final p in _pending) {
          if (!p.completer.isCompleted) {
            p.completer
                .completeError(Exception('تم إغلاق الاتصال من طرف الميكروتك'));
          }
        }
        _pending.clear();
      },
    );

    await _login();
  }

  void _onData(Uint8List chunk) {
    _buffer.add(chunk);
    var data = _buffer.takeBytes();

    var offset = 0;
    while (offset < data.length) {
      final slice = Uint8List.sublistView(data, offset);
      final dec = _decodeLength(slice);
      if (dec == null) break;
      if (slice.length < dec.bytesRead + dec.length) break;

      final wordBytes = Uint8List.sublistView(
          slice, dec.bytesRead, dec.bytesRead + dec.length);
      offset += dec.bytesRead + dec.length;

      if (dec.length == 0) {
        final sentence = List<String>.from(_currentSentence);
        _currentSentence.clear();
        _dispatchSentence(sentence);
      } else {
        _currentSentence.add(utf8.decode(wordBytes, allowMalformed: true));
      }
    }

    if (offset < data.length) {
      _buffer.add(Uint8List.sublistView(data, offset));
    }
  }

  void _dispatchSentence(List<String> words) {
    if (_pending.isEmpty || words.isEmpty) return;
    final type = words[0];
    final attrs = <String, String>{};
    for (var i = 1; i < words.length; i++) {
      final w = words[i];
      if (w.startsWith('=')) {
        final eq = w.indexOf('=', 1);
        if (eq != -1) {
          attrs[w.substring(1, eq)] = w.substring(eq + 1);
        }
      }
    }

    final active = _pending.first;
    if (type == '!re') {
      active.rows.add(attrs);
    } else if (type == '!trap' || type == '!fatal') {
      active.trapMessage = attrs['message'] ?? 'خطأ من RouterOS';
      if (type == '!fatal') {
        _pending.removeAt(0);
        if (!active.completer.isCompleted) {
          active.completer.completeError(Exception(active.trapMessage));
        }
      }
    } else if (type == '!done') {
      _pending.removeAt(0);
      if (!active.completer.isCompleted) {
        if (active.trapMessage != null) {
          active.completer.completeError(Exception(active.trapMessage));
        } else {
          active.completer.complete((rows: active.rows, done: attrs));
        }
      }
    }
  }

  Future<({List<Map<String, String>> rows, Map<String, String> done})> send(
      List<String> words) {
    if (_socket == null) {
      return Future.error(Exception('الاتصال بالراوتر غير نشط'));
    }
    final cmd = _PendingCommand();
    _pending.add(cmd);

    final out = BytesBuilder(copy: false);
    for (final w in words) {
      out.add(_encodeWord(w));
    }
    out.addByte(0);
    _socket!.add(out.toBytes());
    return cmd.completer.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () => throw TimeoutException('انتهت مهلة الرد من الراوتر'),
    );
  }

  Future<void> _login() async {
    final first = await send([
      '/login',
      '=name=${config.username}',
      '=password=${config.password}',
    ]);
    final challengeHex = first.done['ret'];
    if (challengeHex != null && challengeHex.isNotEmpty) {
      final challenge = <int>[];
      for (var i = 0; i + 1 < challengeHex.length; i += 2) {
        challenge.add(int.parse(challengeHex.substring(i, i + 2), radix: 16));
      }
      final payload = <int>[0, ...utf8.encode(config.password), ...challenge];
      final digest = md5.convert(payload).toString();
      await send([
        '/login',
        '=name=${config.username}',
        '=response=00$digest',
      ]);
    }
  }

  void close() {
    try {
      _socket?.destroy();
    } catch (_) {}
    _socket = null;
  }
}

class MikroTikClient {
  static Future<dynamic> _restRequest(
    MikroTikConfig cfg,
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    if (cfg.ignoreTlsErrors) {
      client.badCertificateCallback = (_, __, ___) => true;
    }
    try {
      final scheme =
          cfg.protocol == MikroTikProtocol.restHttps ? 'https' : 'http';
      final uri = Uri.parse('$scheme://${cfg.host}:${cfg.port}/rest$path');
      final req = await client.openUrl(method, uri);
      final auth = base64Encode(utf8.encode('${cfg.username}:${cfg.password}'));
      req.headers.set('Authorization', 'Basic $auth');
      req.headers.set('Content-Type', 'application/json');
      if (body != null) {
        req.add(utf8.encode(jsonEncode(body)));
      }
      final res = await req.close();
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return text.isEmpty ? {} : jsonDecode(text);
      }
      throw Exception('HTTP ${res.statusCode}: $text');
    } finally {
      client.close();
    }
  }

  static Future<RouterTestResult> testConnection(MikroTikConfig cfg) async {
    if (cfg.protocol == MikroTikProtocol.restHttp ||
        cfg.protocol == MikroTikProtocol.restHttps) {
      final id =
          await _restRequest(cfg, 'GET', '/system/identity') as Map? ?? {};
      final res =
          await _restRequest(cfg, 'GET', '/system/resource') as Map? ?? {};
      final profs =
          await _restRequest(cfg, 'GET', '/ip/hotspot/user/profile') as List? ??
              [];
      return RouterTestResult(
        identity: (id['name'] ?? 'MikroTik').toString(),
        version: (res['version'] ?? '7.x').toString(),
        boardName: (res['board-name'] ?? 'RouterBOARD').toString(),
        uptime: (res['uptime'] ?? '').toString(),
        profiles: profs
            .map((p) => MikroTikProfileInfo(
                  name: (p['name'] ?? 'default').toString(),
                  rateLimit: (p['rate-limit'] ?? '').toString(),
                  sharedUsers: (p['shared-users'] ?? '1').toString(),
                  sessionTimeout: (p['session-timeout'] ?? '').toString(),
                ))
            .toList(),
      );
    }

    final session = RouterOsApiSession(cfg);
    try {
      await session.connect();
      final idRes = await session.send(['/system/identity/print']);
      final resRes = await session.send(['/system/resource/print']);
      final profRes = await session.send(['/ip/hotspot/user/profile/print']);
      return RouterTestResult(
        identity: idRes.rows.isNotEmpty
            ? (idRes.rows.first['name'] ?? 'MikroTik')
            : 'MikroTik',
        version: resRes.rows.isNotEmpty
            ? (resRes.rows.first['version'] ?? 'RouterOS')
            : 'RouterOS',
        boardName: resRes.rows.isNotEmpty
            ? (resRes.rows.first['board-name'] ?? 'RouterBOARD')
            : 'RouterBOARD',
        uptime:
            resRes.rows.isNotEmpty ? (resRes.rows.first['uptime'] ?? '') : '',
        profiles: profRes.rows
            .map((p) => MikroTikProfileInfo(
                  name: p['name'] ?? 'default',
                  rateLimit: p['rate-limit'] ?? '',
                  sharedUsers: p['shared-users'] ?? '1',
                  sessionTimeout: p['session-timeout'] ?? '',
                ))
            .toList(),
      );
    } finally {
      session.close();
    }
  }

  static Future<List<Voucher>> fetchUsers(MikroTikConfig cfg) async {
    if (cfg.protocol == MikroTikProtocol.restHttp ||
        cfg.protocol == MikroTikProtocol.restHttps) {
      final rows =
          await _restRequest(cfg, 'GET', '/ip/hotspot/user') as List? ?? [];
      return _mapUsers(rows
          .map((e) => Map<String, String>.from(
              (e as Map).map((k, v) => MapEntry(k.toString(), '$v'))))
          .toList());
    }

    final session = RouterOsApiSession(cfg);
    try {
      await session.connect();
      final res = await session.send(['/ip/hotspot/user/print']);
      return _mapUsers(res.rows);
    } finally {
      session.close();
    }
  }

  static List<Voucher> _mapUsers(List<Map<String, String>> rows) {
    final now = DateTime.now().millisecondsSinceEpoch;
    var i = 0;
    return rows
        .where((u) => (u['name'] ?? '').isNotEmpty && u['name'] != 'default-trial')
        .map((u) => Voucher(
              id: 'mt-$now-${i++}',
              username: u['name'] ?? '',
              password: u['password'] ?? '',
              profile: u['profile'] ?? 'default',
              timeLimit: u['limit-uptime'] ?? '',
              dataLimit:
                  VoucherToolbox.formatBytesToLimit(u['limit-bytes-total']),
              speedLimit: '',
              price: '',
              comment: u['comment'] ?? 'router',
              server: u['server'] ?? 'all',
              synced: true,
            ))
        .toList();
  }

  static Future<SyncResult> syncVouchers(
    MikroTikConfig cfg,
    List<Voucher> vouchers, {
    bool skipExisting = true,
  }) async {
    final result = SyncResult(total: vouchers.length);
    if (vouchers.isEmpty) return result;

    if (cfg.protocol == MikroTikProtocol.restHttp ||
        cfg.protocol == MikroTikProtocol.restHttps) {
      final existing = <String>{};
      if (skipExisting) {
        try {
          final rows = await _restRequest(
                  cfg, 'GET', '/ip/hotspot/user?.proplist=name') as List? ??
              [];
          for (final r in rows) {
            final name = (r as Map)['name']?.toString();
            if (name != null) existing.add(name);
          }
        } catch (_) {}
      }
      for (final v in vouchers) {
        if (skipExisting && existing.contains(v.username)) {
          result.skipped++;
          continue;
        }
        final body = <String, dynamic>{
          'name': v.username,
          'password': v.password,
          'profile': v.profile,
        };
        if (v.server.isNotEmpty && v.server != 'all') body['server'] = v.server;
        if (v.timeLimit.isNotEmpty && v.timeLimit != 'مفتوح') {
          body['limit-uptime'] = v.timeLimit;
        }
        final bytes = VoucherToolbox.parseDataLimitToBytes(v.dataLimit);
        if (bytes != null && bytes > 0) body['limit-bytes-total'] = bytes;
        if (v.comment.isNotEmpty) body['comment'] = v.comment;
        try {
          await _restRequest(cfg, 'PUT', '/ip/hotspot/user', body);
          result.added++;
          v.synced = true;
        } catch (e) {
          if (e.toString().toLowerCase().contains('already')) {
            result.skipped++;
          } else {
            result.failed++;
            if (result.errors.length < 10) result.errors.add('${v.username}: $e');
          }
        }
      }
      return result;
    }

    final session = RouterOsApiSession(cfg);
    try {
      await session.connect();
      final existing = <String>{};
      if (skipExisting) {
        final ex =
            await session.send(['/ip/hotspot/user/print', '=.proplist=name']);
        for (final r in ex.rows) {
          final name = r['name'];
          if (name != null) existing.add(name);
        }
      }

      for (final v in vouchers) {
        if (skipExisting && existing.contains(v.username)) {
          result.skipped++;
          continue;
        }
        final words = <String>[
          '/ip/hotspot/user/add',
          '=name=${v.username}',
          '=password=${v.password}',
          '=profile=${v.profile}',
        ];
        if (v.server.isNotEmpty && v.server != 'all') {
          words.add('=server=${v.server}');
        }
        if (v.timeLimit.isNotEmpty && v.timeLimit != 'مفتوح') {
          words.add('=limit-uptime=${v.timeLimit}');
        }
        final bytes = VoucherToolbox.parseDataLimitToBytes(v.dataLimit);
        if (bytes != null && bytes > 0) {
          words.add('=limit-bytes-total=$bytes');
        }
        if (v.comment.isNotEmpty) {
          words.add('=comment=${v.comment}');
        }
        try {
          await session.send(words);
          result.added++;
          v.synced = true;
        } catch (e) {
          if (e.toString().toLowerCase().contains('already')) {
            result.skipped++;
          } else {
            result.failed++;
            if (result.errors.length < 10) result.errors.add('${v.username}: $e');
          }
        }
      }
      return result;
    } finally {
      session.close();
    }
  }
}
