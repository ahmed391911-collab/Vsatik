import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'mikrotik.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VISATIK',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF5F5F0),
        primaryColor: const Color(0xFF6A4C93),
        fontFamily: 'Cairo',
      ),
      home: const ActivationGate(),
    );
  }
}

class SavedRouter {
  final String name, ip, user, pass;
  SavedRouter({required this.name, required this.ip, required this.user, required this.pass});
  Map<String, dynamic> toJson() => {'name': name, 'ip': ip, 'user': user, 'pass': pass};
  factory SavedRouter.fromJson(Map<String, dynamic> json) => SavedRouter(
        name: json['name'] ?? '',
        ip: json['ip'] ?? '',
        user: json['user'] ?? '',
        pass: json['pass'] ?? '',
      );
}

// ==========================================
// شاشة تسجيل الدخول
// ==========================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final nameController = TextEditingController();
  final ipController = TextEditingController(text: '192.168.88.1');
  final userController = TextEditingController(text: 'admin');
  final passController = TextEditingController();

  List<SavedRouter> savedRouters = [];
  String status = '';
  bool busy = false;

  @override
  void initState() { super.initState(); loadRouters(); }

  Future<void> loadRouters() async {
    final prefs = await SharedPreferences.getInstance();
    final String? routersJson = prefs.getString('saved_routers');
    if (routersJson != null) {
      final List<dynamic> decoded = jsonDecode(routersJson);
      setState(() { savedRouters = decoded.map((e) => SavedRouter.fromJson(e)).toList(); });
    }
  }

  Future<void> saveRouter() async {
    if (ipController.text.isEmpty) return;
    final newRouter = SavedRouter(
      name: nameController.text,
      ip: ipController.text,
      user: userController.text,
      pass: passController.text,
    );
    final prefs = await SharedPreferences.getInstance();
    savedRouters.add(newRouter);
    await prefs.setString('saved_routers', jsonEncode(savedRouters.map((e) => e.toJson()).toList()));
    setState(() {});
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم الحفظ بنجاح')));
  }

  Future<void> connect() async {
    if (ipController.text.isEmpty) return setState(() => status = 'اكتب IP الراوتر');
    setState(() { busy = true; status = 'جاري الاتصال...'; });
    final result = await MtApi.instance.login(
      ipController.text.trim(),
      userController.text.trim(),
      passController.text.trim(),
    );
    if (!mounted) return;
    setState(() { busy = false; status = result.message; });
    if (result.ok) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => DashboardScreen(
        ip: ipController.text.trim(),
        name: nameController.text.trim().isEmpty ? 'الراوتر' : nameController.text.trim(),
      )));
    }
  }

  @override
  void dispose() {
    nameController.dispose(); ipController.dispose(); userController.dispose(); passController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F5F0),
        body: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              color: const Color(0xFF6A4C93),
              child: const Column(children: [
                Text('VISATIK - فيساتيك', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                SizedBox(height: 8),
                Text(' أحمد باده - V12.7', style: TextStyle(fontSize: 14, color: Colors.white70)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Row(children: [
                _topButton('Login 🔐', true, () {}),
                const SizedBox(width: 8),
                _topButton('المحفوظة 📡', false, () {
                  showModalBottomSheet(
                    context: context,
                    builder: (ctx) => StatefulBuilder(
                      builder: (ctx, setSheetState) => _buildSavedList(ctx, setSheetState),
                    ),
                  );
                }),
                const SizedBox(width: 8),
                _topButton('scan 🔍', false, () {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('قيد التطوير')));
                }),
              ]),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(12, 0, 12, 16 + MediaQuery.of(context).padding.bottom),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Login 🔐', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87)),
                      const SizedBox(height: 16),
                      _inputField(nameController, 'اسم الراوتر'),
                      _inputField(ipController, '192.168.88.1', keyboard: TextInputType.number),
                      _inputField(userController, 'admin'),
                      _inputField(passController, 'كلمة السر', obscure: true),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity, height: 50,
                        child: ElevatedButton(
                          onPressed: busy ? null : connect,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF2e9e5b),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: busy
                              ? const CircularProgressIndicator(color: Colors.white)
                              : const Text('اتصال', style: TextStyle(fontSize: 18, color: Colors.white)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(child: Text(status, style: const TextStyle(color: Colors.orange))),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity, height: 50,
                        child: ElevatedButton(
                          onPressed: saveRouter,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF6A4C93),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('+ حفظ في المحفوظة', style: TextStyle(fontSize: 18, color: Colors.white)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSavedList(BuildContext context, [StateSetter? setSheetState]) {
    return Container(
      padding: const EdgeInsets.all(16),
      height: 400,
      color: const Color(0xFFF5F5F0),
      child: Column(children: [
        const Text('الراوترات المحفوظة', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87)),
        const SizedBox(height: 10),
        Expanded(
          child: savedRouters.isEmpty
              ? const Center(child: Text('لا توجد راوترات محفوظة'))
              : ListView.builder(
                  itemCount: savedRouters.length,
                  itemBuilder: (context, index) {
                    final r = savedRouters[index];
                    return Card(
                      color: Colors.white,
                      child: ListTile(
                        title: Text(r.name.isEmpty ? r.ip : r.name, style: const TextStyle(color: Colors.black87)),
                        subtitle: Text(r.ip, style: const TextStyle(color: Colors.black54)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, color: Colors.blue),
                              onPressed: () => _editRouterDialog(index, setSheetState),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () async {
                                final prefs = await SharedPreferences.getInstance();
                                savedRouters.removeAt(index);
                                await prefs.setString('saved_routers',
                                    jsonEncode(savedRouters.map((e) => e.toJson()).toList()));
                                if (mounted) setState(() {});
                                if (setSheetState != null) setSheetState(() {});
                              },
                            ),
                          ],
                        ),
                        onTap: () {
                          ipController.text = r.ip;
                          userController.text = r.user;
                          passController.text = r.pass;
                          nameController.text = r.name;
                          Navigator.pop(context);
                        },
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }

  Future<void> _editRouterDialog(int index, StateSetter? setSheetState) async {
    final r = savedRouters[index];
    final editNameCtrl = TextEditingController(text: r.name);
    final editIpCtrl = TextEditingController(text: r.ip);
    final editUserCtrl = TextEditingController(text: r.user);
    final editPassCtrl = TextEditingController(text: r.pass);

    await showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('تعديل الراوتر', style: TextStyle(color: Colors.black87)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: editNameCtrl,
                  decoration: const InputDecoration(labelText: 'اسم الراوتر'),
                  style: const TextStyle(color: Colors.black87),
                ),
                TextField(
                  controller: editIpCtrl,
                  decoration: const InputDecoration(labelText: 'IP الراوتر'),
                  keyboardType: TextInputType.number,
                  style: const TextStyle(color: Colors.black87),
                ),
                TextField(
                  controller: editUserCtrl,
                  decoration: const InputDecoration(labelText: 'المستخدم'),
                  style: const TextStyle(color: Colors.black87),
                ),
                TextField(
                  controller: editPassCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(labelText: 'كلمة السر'),
                  style: const TextStyle(color: Colors.black87),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                final newIp = editIpCtrl.text.trim();
                if (newIp.isEmpty) return;
                final updated = SavedRouter(
                  name: editNameCtrl.text.trim(),
                  ip: newIp,
                  user: editUserCtrl.text.trim(),
                  pass: editPassCtrl.text,
                );
                final prefs = await SharedPreferences.getInstance();
                savedRouters[index] = updated;
                await prefs.setString('saved_routers',
                    jsonEncode(savedRouters.map((e) => e.toJson()).toList()));
                if (mounted) setState(() {});
                if (setSheetState != null) setSheetState(() {});
                if (mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('تم تعديل الراوتر'), backgroundColor: Colors.green),
                  );
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topButton(String text, bool isActive, VoidCallback onPressed) {
    return Expanded(child: GestureDetector(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xFF6A4C93) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: isActive ? Border.all(color: Colors.white, width: 2) : Border.all(color: Colors.grey.shade300),
        ),
        child: Center(child: Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: isActive ? Colors.white : Colors.black87))),
      ),
    ));
  }

  Widget _inputField(TextEditingController controller, String hint, {bool obscure = false, TextInputType keyboard = TextInputType.text}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller, obscureText: obscure, keyboardType: keyboard,
        style: const TextStyle(color: Colors.black87),
        decoration: InputDecoration(
          hintText: hint, hintStyle: const TextStyle(color: Colors.grey), filled: true, fillColor: const Color(0xFFF5F5F0),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: Colors.grey.shade300)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide(color: Colors.grey.shade300)),
          focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFF6A4C93))),
        ),
      ),
    );
  }
}

// ==========================================
// لوحة التحكم
// ==========================================
class DashboardScreen extends StatefulWidget {
  final String ip, name;
  const DashboardScreen({super.key, required this.ip, required this.name});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  MtSnapshot? snapshot;
  bool loading = true;
  String error = '';
  int _selectedTab = 0;

  String _routerDate = '';
  String _routerTime = '';
  String _routerTz = '';
  String _phoneTz = '';
  bool _tzMismatch = false;
  bool _clockLoaded = false;
  bool _fixingTime = false;

  @override
  void initState() { super.initState(); fetchData(); }

  Future<void> fetchData() async {
    setState(() { loading = true; error = ''; });
    try {
      final data = await MtApi.instance.getSnapshot();
      if (mounted) setState(() { snapshot = data; loading = false; });
    } catch (e) {
      if (mounted) setState(() { error = e.toString(); loading = false; });
    }
    _loadClock();
  }

  Future<void> _loadClock() async {
    try {
      final clock = await MtApi.instance.getClock();
      String phoneTz = '';
      try {
        final dynamic tz = await FlutterTimezone.getLocalTimezone();
        if (tz is String) {
          phoneTz = tz;
        } else {
          phoneTz = (tz.identifier ?? tz.toString()).toString();
        }
      } catch (_) {}
      if (!mounted) return;
      if (clock.isNotEmpty) {
        final c = clock.first;
        final rTz = (c['time-zone-name'] ?? '').trim();
        setState(() {
          _routerDate = (c['date'] ?? '').trim();
          _routerTime = (c['time'] ?? '').trim();
          _routerTz = rTz;
          _phoneTz = phoneTz;
          _tzMismatch = phoneTz.isNotEmpty && rTz.isNotEmpty && rTz.toLowerCase() != phoneTz.toLowerCase();
          _clockLoaded = true;
        });
      }
    } catch (_) {}
  }

  Future<void> _fixTimezone() async {
    if (_fixingTime || _phoneTz.isEmpty) return;
    setState(() => _fixingTime = true);
    try {
      await MtApi.instance.setTimezone(_phoneTz);
      await _loadClock();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم ضبط المنطقة الزمنية إلى $_phoneTz'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل ضبط المنطقة: $e'), backgroundColor: Colors.red),
        );
      }
    }
    if (mounted) setState(() => _fixingTime = false);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F5F0),
        body: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF6A4C93), Color(0xFF8E44AD)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: const Column(children: [
                  Text('VISATIK - فيساتيك', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white)),
                  SizedBox(height: 8),
                  Text('تم الاتصال بالراوتر', style: TextStyle(fontSize: 14, color: Colors.white70)),
                ]),
              ),
              Expanded(
                child: loading
                    ? const Center(child: CircularProgressIndicator())
                    : error.isNotEmpty
                        ? Center(child: Text(error, style: const TextStyle(color: Colors.red)))
                        : ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              const Center(child: Text('لوحة التحكم - الراوتر', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87))),
                              const SizedBox(height: 16),
                              Row(children: [
                                _statCard('الكروت', '${snapshot?.users ?? 0}'),
                                const SizedBox(width: 8),
                                _statCard('المتصلين', '${snapshot?.active ?? 0}'),
                                const SizedBox(width: 8),
                                _statCard('الراوتر', widget.ip),
                              ]),
                              const SizedBox(height: 12),
                              if (_clockLoaded) _buildClockStrip(),
                              const SizedBox(height: 12),
                              _buildActiveTile(),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: _sectionTab(
                                      'هوت سبوت',
                                      Icons.wifi,
                                      _selectedTab == 0,
                                      () => setState(() => _selectedTab = 0),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: _sectionTab(
                                      'يوزر مانيجر',
                                      Icons.manage_accounts,
                                      _selectedTab == 1,
                                      () => setState(() => _selectedTab = 1),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              if (_selectedTab == 0) ...[
                                _menuItem('👥 المشتركين والباقات', 'إدارة الكروت والباقات', onTap: () {
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SubscribersScreen()));
                                }),
                                _menuItem('🎫 بطاقة واحدة', 'كرت واحد', onTap: () {
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => const SingleCardScreen()));
                                }),
                                _menuItem('⚡ طباعة سريعة', 'طباعة كروت PDF', onTap: () {
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => const BulkCreateScreen()));
                                }),
                                _menuItem('✨ طباعة متقدمة', 'طباعة احترافية بقوالب', isSpecial: true, onTap: () {
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => const AdvancedPrintScreen()));
                                }),
                                _menuItem('🔐 الصلاحيات', 'تفعيل الصلاحيات', onTap: () {
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => const PermissionsScreen()));
                                }),
                              ] else ...[
                                _menuItem('👥 الباقات والمشتركين', 'إدارة باقات ومشتركي RADIUS', onTap: () {
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => const UserManagerScreen()));
                                }),
                                _menuItem('✨ الطباعة المتقدمة', 'طباعة احترافية بقوالب', isSpecial: true, onTap: () {
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => const UmAdvancedPrintScreen()));
                                }),
                                _menuItem('🧹 مسح جلسات اليوزر مانيجر', 'مسح الجلسات المنتهية بس', onTap: () {
                                  _clearExpiredWithProgress(context);
                                }),
                              ],
                              const SizedBox(height: 20),
                              SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: ElevatedButton(
                                  onPressed: () {
                                    MtApi.instance.disconnect();
                                    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFC0392B),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  child: const Text('⬅ رجوع للراوترات', style: TextStyle(fontSize: 18, color: Colors.white)),
                                ),
                              ),
                            ],
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildClockStrip() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _tzMismatch ? const Color(0xFFFFF8E1) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: _tzMismatch ? const Color(0xFFE6B800) : Colors.grey.shade300,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.access_time, size: 16, color: _tzMismatch ? Colors.orange.shade800 : Colors.black54),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '$_routerDate   $_routerTime',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87, letterSpacing: 0.5),
            ),
          ),
          if (_tzMismatch)
            GestureDetector(
              onTap: _fixingTime ? null : _fixTimezone,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFA726),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: _fixingTime
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('إصلاح', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            )
          else
            const Icon(Icons.check_circle, size: 16, color: Colors.green),
        ],
      ),
    );
  }

  // ===== شريط المتصلين الآن =====
  Widget _buildActiveTile() {
    return GestureDetector(
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const ActiveUsersScreen()));
        if (mounted) fetchData();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade300, width: 1),
        ),
        child: Row(children: [
          const Icon(Icons.wifi, color: Color(0xFF6A4C93), size: 20),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'المتصلين الآن — Active',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.black87),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0xFF6A4C93),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '${snapshot?.active ?? 0}',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
          const SizedBox(width: 6),
          const Icon(Icons.arrow_back_ios, size: 14, color: Colors.black38),
        ]),
      ),
    );
  }

  Widget _sectionTab(String title, IconData icon, bool isSelected, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF6A4C93) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFF6A4C93) : Colors.grey.shade300,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            if (isSelected)
              BoxShadow(color: const Color(0xFF6A4C93).withOpacity(0.25), blurRadius: 6, offset: const Offset(0, 2)),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: isSelected ? Colors.white : Colors.black54, size: 20),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: isSelected ? Colors.white : Colors.black54),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statCard(String title, String value) {
    return Expanded(child: Container(
      padding: const EdgeInsets.symmetric(vertical: 16),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)]),
      child: Column(children: [
        Text(title, style: const TextStyle(fontSize: 14, color: Colors.black54)),
        const SizedBox(height: 8),
        Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
      ]),
    ));
  }

  Widget _menuItem(String title, String subtitle, {bool isSpecial = false, VoidCallback? onTap}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: isSpecial ? Border.all(color: const Color(0xFFFFD700), width: 1.5) : null,
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.black54)),
        trailing: const Icon(Icons.arrow_back_ios, size: 16, color: Colors.black38),
        onTap: onTap ?? () {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('قيد التطوير')));
        },
      ),
    );
  }
}
// ==========================================
// شاشة المشتركين والباقات
// ==========================================
class SubscribersScreen extends StatefulWidget {
  const SubscribersScreen({super.key});
  @override
  State<SubscribersScreen> createState() => _SubscribersScreenState();
}

class _SubscribersScreenState extends State<SubscribersScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  List<Map<String, String>> users = [];
  List<Map<String, String>> profiles = [];
  List<Map<String, String>> activeUsers = [];
  bool loading = true;
  bool isProcessing = false;
  String processMessage = '';

  String searchQuery = '';
  String searchField = 'name';
  String currentFilter = 'all';
  Set<String> selectedUserIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) setState(() {});
    });
    fetchData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> fetchData() async {
    setState(() => loading = true);
    List<Map<String, String>> u = [];
    List<Map<String, String>> p = [];
    List<Map<String, String>> a = [];

    try { u = await MtApi.instance.getUsers(); } catch (_) {}
    try { p = await MtApi.instance.getProfiles(); } catch (_) {}
    try { a = await MtApi.instance.getActiveUsers(); } catch (_) {}

    if (mounted) {
      setState(() {
        users = u.where((user) {
          final name = (user['name'] ?? '').toLowerCase();
          return !name.contains('trial') && !name.contains('default');
        }).toList();
        profiles = {for (var x in p) x['name']: x}.values.toList();
        activeUsers = a;
        loading = false;
      });
    }
  }

  // ✅ تصنيف "المنتهي": معطّل OR حجم مستهلك OR زمن منتهى
  bool _isExpired(Map<String, String> u) {
    final isDisabled = u['disabled'] == 'true';

    final bytesIn = int.tryParse(u['bytes-in'] ?? '0') ?? 0;
    final bytesOut = int.tryParse(u['bytes-out'] ?? '0') ?? 0;
    final totalBytes = bytesIn + bytesOut;
    final limitBytes = int.tryParse(u['limit-bytes-total'] ?? '0') ?? 0;
    final isSizeExpired = limitBytes > 0 && totalBytes >= limitBytes;

    bool isTimeExpired = false;
    final comment = u['comment'] ?? '';
    final expIdx = comment.indexOf('exp=');
    if (expIdx >= 0) {
      try {
        final endIdx = comment.indexOf(' |', expIdx);
        final expStr = comment
            .substring(expIdx + 4, endIdx > 0 ? endIdx : comment.length)
            .trim();
        final expDate = DateTime.tryParse(expStr);
        if (expDate != null && DateTime.now().isAfter(expDate)) {
          isTimeExpired = true;
        }
      } catch (_) {}
    }

    return isDisabled || isSizeExpired || isTimeExpired;
  }

  int get totalCount => users.length;
  int get expiredCount => users.where((u) => _isExpired(u)).length;
  int get usedCount => users.where((u) {
        final bIn = int.tryParse(u['bytes-in'] ?? '0') ?? 0;
        final bOut = int.tryParse(u['bytes-out'] ?? '0') ?? 0;
        return bIn > 0 || bOut > 0;
      }).length;
  int get disabledCount => users.where((u) => u['disabled'] == 'true').length;
  int get openCount => users
      .where((u) => (u['limit-uptime'] == '0s' || u['limit-uptime'] == ''))
      .length;

  List<Map<String, String>> get filteredUsers {
    return users.where((u) {
      final name = (u['name'] ?? '').trim().toLowerCase();
      final profile = (u['profile'] ?? '').trim().toLowerCase();
      final comment = (u['comment'] ?? '').trim().toLowerCase();
      final query = searchQuery.trim().toLowerCase();

      bool matchesSearch = false;
      if (query.isEmpty) matchesSearch = true;
      else {
        if (searchField == 'name') matchesSearch = name.contains(query);
        else if (searchField == 'profile') matchesSearch = profile.contains(query);
        else if (searchField == 'comment') matchesSearch = comment.contains(query);
        else matchesSearch = name.contains(query) || profile.contains(query) || comment.contains(query);
      }
      if (!matchesSearch) return false;

      final isDisabled = u['disabled'] == 'true';
      final isOnline = activeUsers.any((a) => (a['user'] ?? '').trim().toLowerCase() == name);
      final bIn = int.tryParse(u['bytes-in'] ?? '0') ?? 0;
      final bOut = int.tryParse(u['bytes-out'] ?? '0') ?? 0;
      final hasUsage = isOnline || bIn > 0 || bOut > 0;
      final isOpen = (u['limit-uptime'] == '0s' || u['limit-uptime'] == '');

      if (currentFilter == 'active') return isOnline;
      if (currentFilter == 'expired') return _isExpired(u);
      if (currentFilter == 'disabled') return isDisabled;
      if (currentFilter == 'used') return hasUsage;
      if (currentFilter == 'unused') return !hasUsage;
      if (currentFilter == 'open') return isOpen;

      return true;
    }).toList();
  }

  Future<void> executeAction(String action, List<String> ids) async {
    if (ids.isEmpty) return;
    setState(() {
      isProcessing = true;
      processMessage = 'جاري تنفيذ العملية...';
    });

    int completed = 0;
    int failed = 0;
    int total = ids.length;

    for (var id in ids) {
      try {
        if (action == 'delete') await MtApi.instance.deleteUser(id);
        if (action == 'reset') await MtApi.instance.resetUserCounters(id);
        if (action == 'disable') await MtApi.instance.setUserDisabled(id, true);
        completed++;
      } catch (e) {
        failed++;
      }

      if (mounted) setState(() => processMessage = 'تمت $completed من $total...');
      await Future.delayed(const Duration(milliseconds: 100));
    }

    if (mounted) {
      setState(() => isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('النتيجة: تم $completed، فشل $failed'),
        backgroundColor: failed > 0 ? Colors.orange : Colors.green,
      ));
      selectedUserIds.clear();
      await fetchData();
    }
  }

  void _showPackageDialog([Map<String, String>? profile]) {
    final isEdit = profile != null;
    final nameCtrl = TextEditingController(text: isEdit ? profile['name'] : '');
    final rateCtrl = TextEditingController(text: isEdit ? profile['rate-limit'] : '5M/10M');
    final usersCtrl = TextEditingController(text: isEdit ? profile['shared-users'] : '1');

    showDialog(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: Colors.white,
          title: Text(isEdit ? 'تعديل الباقة' : 'إضافة باقة جديدة',
              style: const TextStyle(color: Colors.black87)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'اسم الباقة'),
                style: const TextStyle(color: Colors.black87),
              ),
              TextField(
                controller: rateCtrl,
                decoration: const InputDecoration(labelText: 'السرعة (رفع/تنزيل)'),
                style: const TextStyle(color: Colors.black87),
                textDirection: TextDirection.ltr,
              ),
              TextField(
                controller: usersCtrl,
                decoration: const InputDecoration(labelText: 'عدد الأجهزة'),
                style: const TextStyle(color: Colors.black87),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                Navigator.pop(context);
                setState(() => loading = true);
                try {
                  if (isEdit) {
                    await MtApi.instance.updateProfile(
                        profile['.id']!, name, rateCtrl.text.trim(), usersCtrl.text.trim());
                  } else {
                    await MtApi.instance.addProfile(
                        name, rateCtrl.text.trim(), usersCtrl.text.trim());
                  }
                  fetchData();
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text('خطأ: $e')));
                    setState(() => loading = false);
                  }
                }
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEditUserDialog(Map<String, String> user) {
    final passwordCtrl = TextEditingController(text: user['password']);
    final commentCtrl = TextEditingController(text: user['comment']);
    String? selectedProfile = user['profile'];
    if (!profiles.any((p) => p['name'] == selectedProfile)) {
      selectedProfile = null;
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: Colors.white,
            title: Text('تعديل: ${user['name']}',
                style: const TextStyle(color: Colors.black87)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: selectedProfile,
                    decoration: const InputDecoration(labelText: 'الباقة'),
                    dropdownColor: Colors.white,
                    items: profiles
                        .map((p) => DropdownMenuItem(
                              value: p['name'],
                              child: Text(p['name'] ?? ''),
                            ))
                        .toList(),
                    onChanged: (val) {
                      setDialogState(() => selectedProfile = val);
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: passwordCtrl,
                    decoration: const InputDecoration(labelText: 'كلمة السر'),
                    style: const TextStyle(color: Colors.black87),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: commentCtrl,
                    decoration: const InputDecoration(labelText: 'الملاحظات'),
                    style: const TextStyle(color: Colors.black87),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('إلغاء'),
              ),
              ElevatedButton(
                onPressed: () async {
                  if (selectedProfile == null || selectedProfile!.isEmpty) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('اختر باقة أولاً'),
                          backgroundColor: Colors.orange,
                        ),
                      );
                    }
                    return;
                  }
                  Navigator.pop(ctx);
                  setState(() => loading = true);
                  try {
                    await MtApi.instance.updateUser(
                      user['.id']!,
                      selectedProfile!,
                      passwordCtrl.text,
                      commentCtrl.text,
                    );
                    await fetchData();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('تم التعديل بنجاح'),
                          backgroundColor: Colors.green,
                        ),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('خطأ: $e'), backgroundColor: Colors.red),
                      );
                    }
                    if (mounted) setState(() => loading = false);
                  }
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = filteredUsers;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F5F0),
        appBar: AppBar(
          title: const Text('المشتركين والباقات', style: TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF6A4C93),
          iconTheme: const IconThemeData(color: Colors.white),
          bottom: TabBar(
            controller: _tabController,
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            tabs: const [
              Tab(text: 'المشتركين (الكروت)'),
              Tab(text: 'الباقات (البروفايلات)')
            ],
          ),
        ),
        floatingActionButton: _tabController.index == 1
            ? FloatingActionButton(
                backgroundColor: const Color(0xFF2e9e5b),
                onPressed: () => _showPackageDialog(),
                child: const Icon(Icons.add, color: Colors.white),
              )
            : null,
        bottomNavigationBar: selectedUserIds.isNotEmpty && !isProcessing
            ? BottomAppBar(
                color: Colors.white,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Text('تم تحديد ${selectedUserIds.length}',
                        style: const TextStyle(
                            color: Colors.black87, fontWeight: FontWeight.bold)),
                    IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () =>
                            executeAction('delete', selectedUserIds.toList())),
                    IconButton(
                        icon: const Icon(Icons.refresh, color: Colors.green),
                        onPressed: () =>
                            executeAction('reset', selectedUserIds.toList())),
                    IconButton(
                        icon: const Icon(Icons.block, color: Colors.orange),
                        onPressed: () =>
                            executeAction('disable', selectedUserIds.toList())),
                  ],
                ),
              )
            : null,
        body: isProcessing
            ? Center(
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 20),
                    Text(processMessage,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                  ]))
            : TabBarView(
                controller: _tabController,
                children: [
                  // ===== تاب المشتركين =====
                  Column(
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.all(8),
                        child: Row(children: [
                          _buildStatBox('الكل', totalCount, Colors.grey, 'all'),
                          const SizedBox(width: 8),
                          _buildStatBox('منتهي', expiredCount, Colors.redAccent, 'expired'),
                          const SizedBox(width: 8),
                          _buildStatBox('مستخدم', usedCount, Colors.teal, 'used'),
                          const SizedBox(width: 8),
                          _buildStatBox('معطل', disabledCount, Colors.blueGrey, 'disabled'),
                          const SizedBox(width: 8),
                          _buildStatBox('مفتوح', openCount, Colors.orange, 'open'),
                        ]),
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(children: [
                          _filterChip('الكل', 'all'),
                          _filterChip('متصل الآن', 'active'),
                          _filterChip('غير مستخدم', 'unused'),
                        ]),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Row(children: [
                          Expanded(
                              child: TextField(
                            style: const TextStyle(color: Colors.black87),
                            decoration: InputDecoration(
                              hintText: 'بحث...',
                              prefixIcon:
                                  const Icon(Icons.search, color: Colors.black54),
                              filled: true,
                              fillColor: Colors.white,
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            onChanged: (val) => setState(() => searchQuery = val),
                          )),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10)),
                            child: DropdownButton<String>(
                              value: searchField,
                              underline: const SizedBox(),
                              dropdownColor: Colors.white,
                              icon: const Icon(Icons.filter_list,
                                  color: Colors.black54),
                              items: const [
                                DropdownMenuItem(
                                    value: 'name',
                                    child: Text('بالاسم',
                                        style: TextStyle(color: Colors.black87))),
                                DropdownMenuItem(
                                    value: 'profile',
                                    child: Text('بالباقة',
                                        style: TextStyle(color: Colors.black87))),
                                DropdownMenuItem(
                                    value: 'comment',
                                    child: Text('بالملاحظات',
                                        style: TextStyle(color: Colors.black87))),
                                DropdownMenuItem(
                                    value: 'all',
                                    child: Text('الكل',
                                        style: TextStyle(color: Colors.black87))),
                              ],
                              onChanged: (val) =>
                                  setState(() => searchField = val ?? 'name'),
                            ),
                          ),
                        ]),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: CheckboxListTile(
                          title: const Text('تحديد الكل (الظاهر فقط)',
                              style: TextStyle(color: Colors.black87)),
                          value: filtered.isNotEmpty &&
                              selectedUserIds
                                  .containsAll(filtered.map((u) => u['.id'])),
                          onChanged: (val) {
                            if (val == true)
                              setState(() => selectedUserIds.addAll(
                                  filtered.map((u) => u['.id']!).toList()));
                            else
                              setState(() => selectedUserIds.clear());
                          },
                          controlAffinity: ListTileControlAffinity.leading,
                          dense: true,
                        ),
                      ),
                      Expanded(
                        child: loading
                            ? const Center(child: CircularProgressIndicator())
                            : filtered.isEmpty
                                ? const Center(
                                    child: Text('لا يوجد مشتركين مطابقين للبحث'))
                                : ListView.builder(
                                    padding: EdgeInsets.fromLTRB(8, 0, 8,
                                        8 + MediaQuery.of(context).padding.bottom),
                                    itemCount: filtered.length,
                                    itemBuilder: (context, index) {
                                      final user = filtered[index];
                                      final isSelected = selectedUserIds.contains(user['.id']);
                                      final isDisabled = user['disabled'] == 'true';
                                      final name = (user['name'] ?? '')
                                          .trim()
                                          .toLowerCase();
                                      final isOnline = activeUsers.any((a) =>
                                          (a['user'] ?? '').trim().toLowerCase() ==
                                          name);

                                      final bytesIn =
                                          int.tryParse(user['bytes-in'] ?? '0') ?? 0;
                                      final bytesOut =
                                          int.tryParse(user['bytes-out'] ?? '0') ?? 0;
                                      final totalBytes = bytesIn + bytesOut;
                                      final limitBytes = int.tryParse(
                                              user['limit-bytes-total'] ?? '0') ??
                                          0;
                                      final remainingBytes = limitBytes > totalBytes
                                          ? limitBytes - totalBytes
                                          : 0;

                                      String fmt(int bytes) =>
                                          '${(bytes / 1048576).toStringAsFixed(1)} ميجا';

                                      final comment = user['comment'] ?? '';
                                      final expIdx = comment.indexOf('exp=');
                                      String expTime = 'غير محدد';
                                      if (expIdx >= 0) {
                                        final endIdx = comment.indexOf(' |', expIdx);
                                        expTime = comment.substring(
                                            expIdx + 4,
                                            endIdx > 0
                                                ? endIdx
                                                : comment.length);
                                      }

                                      return Card(
                                        color: Colors.white,
                                        margin: const EdgeInsets.only(bottom: 8),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10),
                                          side: BorderSide(
                                              color: isSelected
                                                  ? const Color(0xFF6A4C93)
                                                  : Colors.transparent,
                                              width: 2),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(children: [
                                                Checkbox(
                                                  value: isSelected,
                                                  onChanged: (val) {
                                                    setState(() {
                                                      if (val == true)
                                                        selectedUserIds.add(user['.id']!);
                                                      else
                                                        selectedUserIds.remove(user['.id']);
                                                    });
                                                  },
                                                ),
                                                Text(
                                                    user['name'] ?? 'بدون اسم',
                                                    style: const TextStyle(
                                                        fontSize: 18,
                                                        fontWeight: FontWeight.bold,
                                                        color: Colors.black87)),
                                                const Spacer(),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                          horizontal: 8,
                                                          vertical: 4),
                                                  decoration: BoxDecoration(
                                                    color: isDisabled
                                                        ? Colors.grey
                                                        : (isOnline
                                                            ? Colors.green
                                                            : Colors.blue),
                                                    borderRadius:
                                                        BorderRadius.circular(20),
                                                  ),
                                                  child: Text(
                                                    isDisabled
                                                        ? 'معطل'
                                                        : (isOnline
                                                            ? 'متصل'
                                                            : 'يعمل'),
                                                    style: const TextStyle(
                                                        color: Colors.white,
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.bold),
                                                  ),
                                                ),
                                              ]),
                                              const Divider(),
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text(
                                                      'الباقة: ${user['profile']}',
                                                      style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: Colors.black87)),
                                                  const Icon(Icons.vpn_key,
                                                      color: Colors.orange, size: 18),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text(
                                                      'المتبقي: ${limitBytes > 0 ? fmt(remainingBytes) : 'مفتوح'}',
                                                      style: const TextStyle(
                                                          color: Colors.blue)),
                                                  Text('المستهلك: ${fmt(totalBytes)}',
                                                      style: const TextStyle(
                                                          color: Colors.blueGrey)),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text(
                                                      'الصلاحية: ${user['limit-uptime'] ?? 'مفتوح'}',
                                                      style: const TextStyle(
                                                          color: Colors.green,
                                                          fontSize: 12)),
                                                  Text('الانتهاء: $expTime',
                                                      style: const TextStyle(
                                                          color: Colors.red,
                                                          fontSize: 12)),
                                                ],
                                              ),
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.end,
                                                children: [
                                                  IconButton(
                                                      icon: const Icon(Icons.edit,
                                                          color: Colors.blue,
                                                          size: 20),
                                                      onPressed: () =>
                                                          _showEditUserDialog(user)),
                                                  IconButton(
                                                      icon: const Icon(
                                                          Icons.refresh,
                                                          color: Colors.green,
                                                          size: 20),
                                                      onPressed: () =>
                                                          executeAction('reset',
                                                              [user['.id']!])),
                                                  IconButton(
                                                      icon: const Icon(Icons.delete,
                                                          color: Colors.red,
                                                          size: 20),
                                                      onPressed: () =>
                                                          executeAction('delete',
                                                              [user['.id']!])),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                      ),
                    ],
                  ),

                  // ===== تاب الباقات =====
                  Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: TextField(
                          style: const TextStyle(color: Colors.black87),
                          decoration: InputDecoration(
                            hintText: 'بحث في الباقات...',
                            prefixIcon:
                                const Icon(Icons.search, color: Colors.black54),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          onChanged: (val) => setState(() => searchQuery = val),
                        ),
                      ),
                      Expanded(
                        child: loading
                            ? const Center(child: CircularProgressIndicator())
                            : profiles.isEmpty
                                ? const Center(child: Text('لا توجد باقات'))
                                : ListView.builder(
                                    padding: EdgeInsets.fromLTRB(8, 0, 8,
                                        8 + MediaQuery.of(context).padding.bottom),
                                    itemCount: profiles.length,
                                    itemBuilder: (context, index) {
                                      final profile = profiles[index];
                                      return Card(
                                        color: Colors.white,
                                        margin: const EdgeInsets.only(bottom: 8),
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text(
                                                      profile['name'] ?? 'بدون اسم',
                                                      style: const TextStyle(
                                                          fontSize: 18,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          color: Colors.black87)),
                                                  ElevatedButton(
                                                    onPressed: () =>
                                                        _showPackageDialog(profile),
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor:
                                                          const Color(0xFFD1A3FF),
                                                      foregroundColor: Colors.black,
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                              horizontal: 12),
                                                      minimumSize:
                                                          const Size(0, 30),
                                                    ),
                                                    child: const Text('تعديل'),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              Row(
                                                mainAxisAlignment:
                                                    MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text(
                                                      'السرعة: ${profile['rate-limit'] ?? 'مفتوح'}',
                                                      style: const TextStyle(
                                                          color: Colors.black54)),
                                                  Text(
                                                      'المتشاركون: ${profile['shared-users'] ?? '1'}',
                                                      style: const TextStyle(
                                                          color: Colors.black54)),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              const Text(' : 0',
                                                  style: TextStyle(
                                                      color: Colors.green,
                                                      fontSize: 12)),
                                            ],
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildStatBox(String title, int count, Color color, String filterValue) {
    final isSelected = currentFilter == filterValue;
    return InkWell(
      onTap: () => setState(() => currentFilter = filterValue),
      child: Container(
        width: 90,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.2) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: isSelected ? color : Colors.grey.shade300, width: 2),
        ),
        child: Column(children: [
          Text(title, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
          const SizedBox(height: 4),
          Text('$count',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.bold, color: color)),
        ]),
      ),
    );
  }

  Widget _filterChip(String label, String value) {
    final isSelected = currentFilter == value;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        onSelected: (val) => setState(() => currentFilter = value),
        backgroundColor: Colors.white,
        selectedColor: const Color(0xFF6A4C93),
        labelStyle:
            TextStyle(color: isSelected ? Colors.white : Colors.black54),
      ),
    );
  }
}

  // ==========================================
// شاشة إنشاء كروت جماعي (سريعة) - مع إعدادات القالب
// ==========================================
class BulkCreateScreen extends StatefulWidget {
  const BulkCreateScreen({super.key});
  @override
  State<BulkCreateScreen> createState() => _BulkCreateScreenState();
}

class _BulkCreateScreenState extends State<BulkCreateScreen> {
  final countCtrl = TextEditingController(text: '100');
  final codeLenCtrl = TextEditingController(text: '8');
  final passLenCtrl = TextEditingController(text: '6');
  final durationCtrl = TextEditingController(text: '5');
  final validityCtrl = TextEditingController(text: '30');
  final sizeCtrl = TextEditingController(text: '2');
  final batchCtrl = TextEditingController(text: '1');
  final networkCtrl = TextEditingController(text: 'VISATIK NET');
  String profile = '';
  String durationUnit = 'h';
  String validityUnit = 'd';
  String sizeUnit = 'G';
  String passwordMode = 'same';
  bool bindMac = false;
  List<Map<String, String>> profiles = [];
  List<Map<String, String>> createdCards = [];
  bool loading = true;
  bool generating = false;
  String status = '';
  int completed = 0;
  int total = 0;
  static const _cardsKey = 'bulk_created_cards_v1';
  static const _prefTplType = 'qp_tpl_type';
  static const _prefBuiltinIdx = 'qp_builtin_idx';
  static const _prefCustomSlot = 'qp_custom_slot';
  static const _prefCustomSlots = 'qp_custom_slots';
  static const _prefCols = 'qp_cols';
  static const _prefRows = 'qp_rows';
  static const _prefCodeFont = 'qp_code_font';
  static const _prefNetFont = 'qp_net_font';
  String selectedTemplateType = 'builtin';
  int selectedBuiltinIndex = 0;
  int selectedCustomSlot = -1;
  List<String?> customTemplatePaths = List<String?>.filled(12, null);
  int gridCols = 4;
  int gridRows = 30;
  double codeFontSize = 9.0;
  double networkFontSize = 5.0;
  final List<BuiltInTemplate> builtInTemplates = const [
    BuiltInTemplate(id: 't1', name: 'أبيض وردي نضيف', c1: Color(0xFFFFFFFF), c2: Color(0xFFF6ECF9), border: Color(0xFF6A4C93), pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF6ECF9), pdfBorder: PdfColor.fromInt(0xFF6A4C93)),
    BuiltInTemplate(id: 't2', name: 'ملكي بنفسجي ذهبي', c1: Color(0xFFF3E5F5), c2: Color(0xFFFFF8E1), border: Color(0xFFD4AF37), pdfC1: PdfColor.fromInt(0xFFF3E5F5), pdfC2: PdfColor.fromInt(0xFFFFF8E1), pdfBorder: PdfColor.fromInt(0xFFD4AF37)),
    BuiltInTemplate(id: 't3', name: 'أخضر زمردي فاتح', c1: Color(0xFFE8F5E9), c2: Color(0xFFFFFFFF), border: Color(0xFF2E9E5B), pdfC1: PdfColor.fromInt(0xFFE8F5E9), pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFF2E9E5B)),
    BuiltInTemplate(id: 't4', name: 'أزرق سماوي صافي', c1: Color(0xFFE3F2FD), c2: Color(0xFFFFFFFF), border: Color(0xFF1565C0), pdfC1: PdfColor.fromInt(0xFFE3F2FD), pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFF1565C0)),
    BuiltInTemplate(id: 't5', name: 'ذهبي فاخر', c1: Color(0xFFFFFDE7), c2: Color(0xFFFFECB3), border: Color(0xFFB7950B), pdfC1: PdfColor.fromInt(0xFFFFFDE7), pdfC2: PdfColor.fromInt(0xFFFFECB3), pdfBorder: PdfColor.fromInt(0xFFB7950B)),
    BuiltInTemplate(id: 't6', name: 'فيروزي حديث', c1: Color(0xFFE0F7FA), c2: Color(0xFFF1F8E9), border: Color(0xFF00838F), pdfC1: PdfColor.fromInt(0xFFE0F7FA), pdfC2: PdfColor.fromInt(0xFFF1F8E9), pdfBorder: PdfColor.fromInt(0xFF00838F)),
    BuiltInTemplate(id: 't7', name: 'برتقالي دافئ', c1: Color(0xFFFFF3E0), c2: Color(0xFFFFFFFF), border: Color(0xFFEF6C00), pdfC1: PdfColor.fromInt(0xFFFFF3E0), pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFFEF6C00)),
    BuiltInTemplate(id: 't8', name: 'كلاسيك أبيض سادة', c1: Color(0xFFFFFFFF), c2: Color(0xFFF8F9FA), border: Color(0xFF424242), pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF8F9FA), pdfBorder: PdfColor.fromInt(0xFF424242)),
  ];
  String get _currentTemplateName {
    if (selectedTemplateType == 'custom' && selectedCustomSlot >= 0) return 'قالب خاص #${selectedCustomSlot + 1}';
    return builtInTemplates[selectedBuiltinIndex.clamp(0, builtInTemplates.length - 1)].name;
  }
  @override
  void initState() {
    super.initState();
    _loadFormSettings();
    _loadProfiles();
    _loadCards();
    _loadQuickSettings();
    for (final c in [countCtrl, codeLenCtrl, passLenCtrl, durationCtrl, validityCtrl, sizeCtrl, networkCtrl]) {
      c.addListener(_saveFormSettings);
    }
  }
  Future<void> _loadFormSettings() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      countCtrl.text = prefs.getString('qp_f_count') ?? countCtrl.text;
      codeLenCtrl.text = prefs.getString('qp_f_codeLen') ?? codeLenCtrl.text;
      passLenCtrl.text = prefs.getString('qp_f_passLen') ?? passLenCtrl.text;
      durationCtrl.text = prefs.getString('qp_f_duration') ?? durationCtrl.text;
      validityCtrl.text = prefs.getString('qp_f_validity') ?? validityCtrl.text;
      sizeCtrl.text = prefs.getString('qp_f_size') ?? sizeCtrl.text;
      networkCtrl.text = prefs.getString('qp_f_network') ?? networkCtrl.text;
      durationUnit = prefs.getString('qp_f_durationUnit') ?? durationUnit;
      validityUnit = prefs.getString('qp_f_validityUnit') ?? validityUnit;
      sizeUnit = prefs.getString('qp_f_sizeUnit') ?? sizeUnit;
      passwordMode = prefs.getString('qp_f_passwordMode') ?? passwordMode;
      bindMac = prefs.getBool('qp_f_bindMac') ?? bindMac;
      final savedProfile = prefs.getString('qp_f_profile') ?? '';
      if (savedProfile.isNotEmpty) profile = savedProfile;
    });
  }
  Future<void> _saveFormSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('qp_f_count', countCtrl.text);
    await prefs.setString('qp_f_codeLen', codeLenCtrl.text);
    await prefs.setString('qp_f_passLen', passLenCtrl.text);
    await prefs.setString('qp_f_duration', durationCtrl.text);
    await prefs.setString('qp_f_validity', validityCtrl.text);
    await prefs.setString('qp_f_size', sizeCtrl.text);
    await prefs.setString('qp_f_network', networkCtrl.text);
    await prefs.setString('qp_f_durationUnit', durationUnit);
    await prefs.setString('qp_f_validityUnit', validityUnit);
    await prefs.setString('qp_f_sizeUnit', sizeUnit);
    await prefs.setString('qp_f_passwordMode', passwordMode);
    await prefs.setBool('qp_f_bindMac', bindMac);
    await prefs.setString('qp_f_profile', profile);
  }
  Future<void> _loadQuickSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final slots = prefs.getStringList(_prefCustomSlots);
    final paths = List<String?>.filled(12, null);
    if (slots != null && slots.length == 12) {
      for (int i = 0; i < 12; i++) { if (slots[i].isNotEmpty && File(slots[i]).existsSync()) paths[i] = slots[i]; }
    }
    if (mounted) setState(() {
      customTemplatePaths = paths;
      selectedTemplateType = prefs.getString(_prefTplType) ?? 'builtin';
      selectedBuiltinIndex = (prefs.getInt(_prefBuiltinIdx) ?? 0).clamp(0, builtInTemplates.length - 1);
      selectedCustomSlot = prefs.getInt(_prefCustomSlot) ?? -1;
      gridCols = (prefs.getInt(_prefCols) ?? 4).clamp(1, 10);
      gridRows = (prefs.getInt(_prefRows) ?? 30).clamp(1, 40);
      codeFontSize = (prefs.getDouble(_prefCodeFont) ?? 9.0).clamp(4.0, 18.0);
      networkFontSize = (prefs.getDouble(_prefNetFont) ?? 5.0).clamp(3.0, 10.0);
    });
  }
  Future<void> _saveQuickSettings() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefTplType, selectedTemplateType);
    await prefs.setInt(_prefBuiltinIdx, selectedBuiltinIndex);
    await prefs.setInt(_prefCustomSlot, selectedCustomSlot);
    await prefs.setStringList(_prefCustomSlots, customTemplatePaths.map((e) => e ?? '').toList());
    await prefs.setInt(_prefCols, gridCols);
    await prefs.setInt(_prefRows, gridRows);
    await prefs.setDouble(_prefCodeFont, codeFontSize);
    await prefs.setDouble(_prefNetFont, networkFontSize);
  }
  Future<void> _uploadCustomSlot(int slotIndex) async {
    final img = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1600);
    if (img == null) return;
    final permDir = Directory('${Directory.systemTemp.parent.path}/visatik_templates');
    if (!permDir.existsSync()) permDir.createSync(recursive: true);
    final destPath = '${permDir.path}/qp_slot_$slotIndex.jpg';
    await File(img.path).copy(destPath);
    setState(() { customTemplatePaths[slotIndex] = destPath; selectedTemplateType = 'custom'; selectedCustomSlot = slotIndex; });
    await _saveQuickSettings();
  }
  Future<void> _loadCards() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_cardsKey);
      if (raw == null) return;
      final data = jsonDecode(raw) as List;
      if (mounted) setState(() => createdCards = data.map((e) => Map<String, String>.from(e as Map)).toList());
    } catch (_) {}
  }
  Future<void> _saveCards() async {
    try { await (await SharedPreferences.getInstance()).setString(_cardsKey, jsonEncode(createdCards)); } catch (_) {}
  }
  Future<void> _loadProfiles() async {
    try {
      final p = await MtApi.instance.getProfiles();
      if (mounted) setState(() {
        profiles = p;
        if (p.isNotEmpty && !p.any((e) => e['name'] == profile)) profile = p.first['name'] ?? '';
        loading = false;
      });
    } catch (e) { if (mounted) setState(() { loading = false; status = 'فشل: $e'; }); }
  }
  Future<void> _create() async {
    if (generating) return;
    if (profile.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اختر باقة'))); return; }
    final count = int.tryParse(countCtrl.text.trim()) ?? 0;
    if (count < 1 || count > 10000) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('العدد بين 1 و 10000'))); return; }
    final networkName = networkCtrl.text.trim();
    if (networkName.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اكتب اسم الشبكة'))); return; }
    await _saveFormSettings();
    final codeLen = int.tryParse(codeLenCtrl.text.trim()) ?? 8;
    final passLen = int.tryParse(passLenCtrl.text.trim()) ?? 6;
    final durVal = int.tryParse(durationCtrl.text.trim()) ?? 0;
    final validityVal = int.tryParse(validityCtrl.text.trim()) ?? 0;
    final sizeVal = int.tryParse(sizeCtrl.text.trim()) ?? 0;
    setState(() { generating = true; status = 'جاري تجهيز الأكواد...'; completed = 0; total = count; });
    try {
      await MtApi.instance.refreshKnownCodes();
      final codes = MtApi.instance.generateUniqueCodes(count, codeLen);
      final sizeBytes = sizeUnit == 'G' ? sizeVal * 1073741824 : sizeVal * 1048576;
      final uptimeStr = '${durVal}${durationUnit}';
      final validityDays = validityUnit == 'M' ? validityVal * 30 : validityVal;
      final validityStr = '${validityDays}d';
      final macDomain = bindMac ? 'bind.vst' : 'nobind.vst';
      final emailStr = '$validityStr.${sizeVal}${sizeUnit}@$macDomain';
      final commentBase = 'B:${batchCtrl.text}';
      final vouchers = <Map<String, String>>[];
      final pendingCards = <Map<String, String>>[];
      for (final code in codes) {
        final pass = passwordMode == 'same' ? code : passwordMode == 'random' ? MtApi.instance.generateUniqueCodes(1, passLen).first : '';
        vouchers.add({'name': code, 'password': pass, 'profile': profile, 'email': emailStr, 'comment': commentBase, 'limit-uptime': uptimeStr, if (sizeBytes > 0) 'limit-bytes-total': sizeBytes.toString()});
        pendingCards.add({'code': code, 'password': pass, 'network': networkName, 'duration': uptimeStr, 'validity': validityStr, 'size': '${sizeVal}${sizeUnit}', 'profile': profile});
      }
      setState(() => status = 'جاري الإرسال (0/$count)...');
      final created = await MtApi.instance.createVouchersBulk(vouchers, (c, t, f) {
        if (mounted) setState(() { completed = c; status = 'جاري الإرسال ($c / $t)...'; });
      });
      createdCards.addAll(pendingCards.take(created));
      await _saveCards();
      if (mounted) {
        setState(() { generating = false; status = 'تم إنشاء $created من $count'; });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم إنشاء $created كرت. اضغط "تصدير PDF"'), backgroundColor: created == count ? Colors.green : Colors.orange));
      }
    } catch (e) { if (mounted) setState(() { generating = false; status = 'خطأ: $e'; }); }
  }
  Future<void> _exportPdf() async {
    if (createdCards.isEmpty) return;
    setState(() => status = 'جاري تجهيز PDF...');
    try {
      final bytes = await _buildPdf(createdCards);
      await Printing.layoutPdf(onLayout: (_) async => bytes);
      setState(() => status = 'تم إرسال PDF');
    } catch (e) { setState(() => status = 'فشل PDF: $e'); }
  }
  Future<void> _clearCards() async {
    await (await SharedPreferences.getInstance()).remove(_cardsKey);
    setState(() => createdCards.clear());
  }
  Future<Uint8List> _buildPdf(List<Map<String, String>> cards) async {
    pw.Font arabic;
  try { final fontData = await rootBundle.load('assets/fonts/Cairo-Bold.ttf'); arabic = pw.Font.ttf(fontData); } catch (_) { arabic = pw.Font.helvetica(); }
    final pdf = pw.Document(theme: pw.ThemeData.withFont(base: arabic, bold: arabic));
    final int cols = gridCols.clamp(1, 10);
    final int rows = gridRows.clamp(1, 40);
    final int perPage = cols * rows;
    const double margin = 6.0;
    final double cellW = (PdfPageFormat.a4.width - margin * 2 - 0.5) / cols;
    final double cellH = (PdfPageFormat.a4.height - margin * 2 - 0.5) / rows;
    pw.MemoryImage? customBg;
    if (selectedTemplateType == 'custom' && selectedCustomSlot >= 0 && customTemplatePaths[selectedCustomSlot] != null) {
      final f = File(customTemplatePaths[selectedCustomSlot]!);
      if (f.existsSync()) customBg = pw.MemoryImage(await f.readAsBytes());
    }
    final activeTpl = builtInTemplates[selectedBuiltinIndex.clamp(0, builtInTemplates.length - 1)];
    final pages = (cards.length / perPage).ceil();
    for (int p = 0; p < pages; p++) {
      final part = cards.skip(p * perPage).take(perPage).toList();
      final actualRows = (part.length / cols).ceil();
      pdf.addPage(pw.Page(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.all(margin), build: (_) => pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        for (int r = 0; r < actualRows; r++) pw.SizedBox(height: cellH, child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          for (int c = 0; c < cols; c++) pw.SizedBox(width: cellW, child: (r * cols + c) < part.length ? _cardWidget(part[r * cols + c], arabic, activeTpl, customBg) : pw.SizedBox()),
        ])),
      ])));
    }
    return pdf.save();
  }
  pw.Widget _cardWidget(Map<String, String> card, pw.Font font, BuiltInTemplate tpl, pw.MemoryImage? customBg) {
    final code = card['code'] ?? '';
    final password = card['password'] ?? '';
    final showPass = password.isNotEmpty && password != code;
    return pw.Container(margin: const pw.EdgeInsets.all(0.4), padding: const pw.EdgeInsets.all(1),
      decoration: pw.BoxDecoration(color: tpl.pdfC1, image: customBg != null ? pw.DecorationImage(image: customBg, fit: pw.BoxFit.cover) : null, border: pw.Border.all(color: tpl.pdfBorder, width: 0.6), borderRadius: pw.BorderRadius.circular(1.5)),
      child: pw.Column(mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly, children: [
        pw.FittedBox(child: pw.Directionality(textDirection: pw.TextDirection.rtl, child: pw.Text('${card['network'] ?? ''} • ${card['duration'] ?? ''} • ${card['size'] ?? ''}', style: pw.TextStyle(fontSize: networkFontSize)))),
        pw.Expanded(child: pw.Center(child: pw.FittedBox(child: pw.Text(code, textDirection: pw.TextDirection.ltr, style: pw.TextStyle(font: font, fontSize: codeFontSize, fontWeight: pw.FontWeight.bold))))),
        if (showPass) pw.FittedBox(child: pw.Text('PW: $password', textDirection: pw.TextDirection.ltr, style: pw.TextStyle(fontSize: networkFontSize))),
      ]));
  }
  void _openTemplateSettings() {
    showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: const Color(0xFFF3F2F7),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, setModalState) => Directionality(textDirection: TextDirection.rtl,
        child: SizedBox(height: MediaQuery.of(context).size.height * 0.85, child: Column(children: [
          Container(padding: const EdgeInsets.all(16), decoration: const BoxDecoration(color: Color(0xFF6A4C93), borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Expanded(child: Text('🎨 إعدادات القالب - الطباعة السريعة', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold))),
              IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.pop(ctx)),
            ])),
          Expanded(child: ListView(padding: EdgeInsets.fromLTRB(12, 12, 12, 24 + MediaQuery.of(context).padding.bottom), children: [
            const Text('1. قوالب جاهزة (8 تصاميم):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF6A4C93))),
            const SizedBox(height: 8),
            GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 2.1, crossAxisSpacing: 8, mainAxisSpacing: 8),
              itemCount: builtInTemplates.length, itemBuilder: (_, i) {
                final t = builtInTemplates[i];
                final isSel = selectedTemplateType == 'builtin' && selectedBuiltinIndex == i;
                return GestureDetector(onTap: () async { setState(() { selectedTemplateType = 'builtin'; selectedBuiltinIndex = i; }); setModalState(() {}); await _saveQuickSettings(); },
                  child: Container(decoration: BoxDecoration(gradient: LinearGradient(colors: [t.c1, t.c2]), borderRadius: BorderRadius.circular(12), border: Border.all(color: isSel ? const Color(0xFF2E9E5B) : t.border, width: isSel ? 3 : 1.5)),
                    child: Stack(children: [
                      Center(child: Text(t.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87))),
                      if (isSel) const Positioned(top: 6, left: 6, child: CircleAvatar(radius: 11, backgroundColor: Color(0xFF2E9E5B), child: Icon(Icons.check, size: 14, color: Colors.white))),
                    ])));
              }),
            const SizedBox(height: 18),
            const Text('2. قوالبك الخاصة (12 خانة دائمة):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF6A4C93))),
            const SizedBox(height: 4),
            const Text('اضغط على أي خانة فاضية لرفع صورة، أو اضغط مطولًا لتغييرها', style: TextStyle(fontSize: 12, color: Colors.black54)),
            const SizedBox(height: 8),
            GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, childAspectRatio: 1.4, crossAxisSpacing: 8, mainAxisSpacing: 8),
              itemCount: 12, itemBuilder: (_, i) {
                final path = customTemplatePaths[i];
                final hasImg = path != null && File(path).existsSync();
                final isSel = selectedTemplateType == 'custom' && selectedCustomSlot == i;
                return GestureDetector(
                  onTap: () async { if (!hasImg) { await _uploadCustomSlot(i); setModalState(() {}); } else { setState(() { selectedTemplateType = 'custom'; selectedCustomSlot = i; }); setModalState(() {}); await _saveQuickSettings(); } },
                  onLongPress: () async { await _uploadCustomSlot(i); setModalState(() {}); },
                  child: Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: isSel ? const Color(0xFF2E9E5B) : Colors.grey.shade400, width: isSel ? 3 : 1.2)),
                    child: ClipRRect(borderRadius: BorderRadius.circular(10), child: hasImg
                      ? Stack(fit: StackFit.expand, children: [Image.file(File(path), fit: BoxFit.cover), if (isSel) const Positioned(top: 4, left: 4, child: CircleAvatar(radius: 11, backgroundColor: Color(0xFF2E9E5B), child: Icon(Icons.check, size: 14, color: Colors.white)))])
                      : Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.add_photo_alternate_outlined, color: Colors.grey.shade600, size: 26), const SizedBox(height: 2), Text('خانة ${i + 1}', style: TextStyle(fontSize: 11, color: Colors.grey.shade700))]))));
              }),
            const SizedBox(height: 18),
            const Text('3. أبعاد الشبكة على A4:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF6A4C93))),
            const SizedBox(height: 8),
            _stepperRow(label: 'الأعمدة (1-10)', value: '$gridCols', onMinus: () async { setState(() => gridCols = (gridCols - 1).clamp(1, 10)); setModalState(() {}); await _saveQuickSettings(); }, onPlus: () async { setState(() => gridCols = (gridCols + 1).clamp(1, 10)); setModalState(() {}); await _saveQuickSettings(); }),
            _stepperRow(label: 'الصفوف (1-40)', value: '$gridRows', onMinus: () async { setState(() => gridRows = (gridRows - 1).clamp(1, 40)); setModalState(() {}); await _saveQuickSettings(); }, onPlus: () async { setState(() => gridRows = (gridRows + 1).clamp(1, 40)); setModalState(() {}); await _saveQuickSettings(); }),
            const SizedBox(height: 18),
            const Text('4. حجم الخط:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF6A4C93))),
            const SizedBox(height: 8),
            _stepperRow(label: 'حجم خط الكود', value: codeFontSize.toStringAsFixed(1), onMinus: () async { setState(() => codeFontSize = (codeFontSize - 0.5).clamp(4.0, 18.0)); setModalState(() {}); await _saveQuickSettings(); }, onPlus: () async { setState(() => codeFontSize = (codeFontSize + 0.5).clamp(4.0, 18.0)); setModalState(() {}); await _saveQuickSettings(); }),
            _stepperRow(label: 'حجم خط اسم الشبكة', value: networkFontSize.toStringAsFixed(1), onMinus: () async { setState(() => networkFontSize = (networkFontSize - 0.5).clamp(3.0, 10.0)); setModalState(() {}); await _saveQuickSettings(); }, onPlus: () async { setState(() => networkFontSize = (networkFontSize + 0.5).clamp(3.0, 10.0)); setModalState(() {}); await _saveQuickSettings(); }),
            const SizedBox(height: 14),
            Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: const Color(0xFFE8F5E9), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.green.shade300)),
              child: const Text('✅ كل تغيير هنا يُحفظ تلقائيًا ويُطبَّق فورًا على تصدير PDF', style: TextStyle(fontSize: 12, color: Colors.black87, fontWeight: FontWeight.w600))),
          ])),
        ])))));
  }
  Widget _stepperRow({required String label, required String value, required Future<void> Function() onMinus, required Future<void> Function() onPlus}) {
    return Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade300)),
      child: Row(children: [
        Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87))),
        IconButton(icon: const Icon(Icons.remove_circle_outline, color: Colors.black87), constraints: const BoxConstraints(), padding: EdgeInsets.zero, onPressed: onMinus),
        Container(width: 60, alignment: Alignment.center, child: Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))),
        IconButton(icon: const Icon(Icons.add_circle_outline, color: Colors.black87), constraints: const BoxConstraints(), padding: EdgeInsets.zero, onPressed: onPlus),
      ]));
  }
  Widget _buildSettingsCard() {
    return Container(padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFFFF8E1), borderRadius: BorderRadius.circular(14), border: Border.all(color: const Color(0xFFE6B800), width: 1.2)),
      child: Column(children: [
        Row(children: const [Icon(Icons.palette, color: Color(0xFF6A4C93)), SizedBox(width: 8), Expanded(child: Text('إعدادات القالب والأبعاد وحجم الخط', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Colors.black87)))]),
        const SizedBox(height: 6),
        Text('القالب: $_currentTemplateName • الشبكة: $gridCols×$gridRows • خط الكود: ${codeFontSize.toStringAsFixed(1)}', style: const TextStyle(fontSize: 12, color: Colors.black54), textAlign: TextAlign.center),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, height: 48, child: ElevatedButton.icon(onPressed: generating ? null : _openTemplateSettings, icon: const Icon(Icons.settings),
          label: const Text('فتح إعدادات القالب', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6A4C93), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))))),
      ]));
  }
  @override
  void dispose() {
    for (final c in [countCtrl, codeLenCtrl, passLenCtrl, durationCtrl, validityCtrl, sizeCtrl, networkCtrl]) {
      c.removeListener(_saveFormSettings);
      c.dispose();
    }
    batchCtrl.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: const Color(0xFFF5F5F0),
      appBar: AppBar(title: const Text('إنشاء كروت جماعي', style: TextStyle(color: Colors.white)), backgroundColor: const Color(0xFF6A4C93), iconTheme: const IconThemeData(color: Colors.white)),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).padding.bottom), children: [
        if (profiles.isEmpty) const Text('لا توجد باقات', style: TextStyle(color: Colors.red)) else ...[
          TextField(controller: networkCtrl, decoration: const InputDecoration(labelText: 'اسم الشبكة', filled: true, fillColor: Colors.white), enabled: !generating),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(value: profile.isEmpty ? null : profile, decoration: const InputDecoration(labelText: 'الباقة', filled: true, fillColor: Colors.white),
            items: profiles.map((p) => DropdownMenuItem(value: p['name'], child: Text(p['name'] ?? ''))).toList(),
            onChanged: generating ? null : (v) { setState(() => profile = v ?? ''); _saveFormSettings(); }),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: countCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'العدد', filled: true, fillColor: Colors.white), enabled: !generating)),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: batchCtrl, decoration: const InputDecoration(labelText: 'رقم الطبعة', filled: true, fillColor: Colors.white), enabled: !generating)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: codeLenCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'طول الكود', filled: true, fillColor: Colors.white), enabled: !generating)),
            const SizedBox(width: 8),
            Expanded(child: TextField(controller: passLenCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'طول الباسورد', filled: true, fillColor: Colors.white), enabled: !generating)),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: durationCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المدة', filled: true, fillColor: Colors.white), enabled: !generating)),
            const SizedBox(width: 8),
            Expanded(child: DropdownButtonFormField<String>(value: durationUnit, decoration: const InputDecoration(labelText: 'الوحدة', filled: true, fillColor: Colors.white),
              items: const [DropdownMenuItem(value: 'h', child: Text('ساعة')), DropdownMenuItem(value: 'd', child: Text('يوم'))],
              onChanged: generating ? null : (v) { setState(() => durationUnit = v ?? 'h'); _saveFormSettings(); })),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: validityCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الصلاحية', filled: true, fillColor: Colors.white), enabled: !generating)),
            const SizedBox(width: 8),
            Expanded(child: DropdownButtonFormField<String>(value: validityUnit, decoration: const InputDecoration(labelText: 'وحدة الصلاحية', filled: true, fillColor: Colors.white),
              items: const [DropdownMenuItem(value: 'd', child: Text('يوم')), DropdownMenuItem(value: 'M', child: Text('شهر'))],
              onChanged: generating ? null : (v) { setState(() => validityUnit = v ?? 'd'); _saveFormSettings(); })),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: TextField(controller: sizeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الحجم', filled: true, fillColor: Colors.white), enabled: !generating)),
            const SizedBox(width: 8),
            Expanded(child: DropdownButtonFormField<String>(value: sizeUnit, decoration: const InputDecoration(labelText: 'الوحدة', filled: true, fillColor: Colors.white),
              items: const [DropdownMenuItem(value: 'G', child: Text('جيجا')), DropdownMenuItem(value: 'M', child: Text('ميجا'))],
              onChanged: generating ? null : (v) { setState(() => sizeUnit = v ?? 'G'); _saveFormSettings(); })),
          ]),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(value: passwordMode, decoration: const InputDecoration(labelText: 'كلمة المرور', filled: true, fillColor: Colors.white),
            items: const [DropdownMenuItem(value: 'same', child: Text('نفس الكود')), DropdownMenuItem(value: 'random', child: Text('عشوائية')), DropdownMenuItem(value: 'empty', child: Text('فارغة'))],
            onChanged: generating ? null : (v) { setState(() => passwordMode = v ?? 'same'); _saveFormSettings(); }),
          const SizedBox(height: 10),
          GestureDetector(onTap: generating ? null : () { setState(() => bindMac = !bindMac); _saveFormSettings(); },
            child: Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(color: bindMac ? const Color(0xFFE8F5E9) : const Color(0xFFFFF8E1), borderRadius: BorderRadius.circular(14), border: Border.all(color: bindMac ? const Color(0xFF2E9E5B) : const Color(0xFFE6B800), width: 1.5)),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Row(children: [
                  Icon(bindMac ? Icons.lock : Icons.lock_open, color: bindMac ? const Color(0xFF2E9E5B) : Colors.orange.shade800),
                  const SizedBox(width: 8),
                  Text(bindMac ? 'ربط بأول ماك - مفعل (bind.vst)' : 'ربط بأول ماك - عدم الربط (nobind.vst)', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                ]),
                Container(width: 28, height: 28, decoration: BoxDecoration(color: bindMac ? const Color(0xFF2E9E5B) : Colors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.grey.shade400)),
                  child: Icon(Icons.check, size: 18, color: bindMac ? Colors.white : Colors.transparent)),
              ]))),
          const SizedBox(height: 12),
          if (generating) ...[
            LinearProgressIndicator(value: total > 0 ? completed / total : null),
            const SizedBox(height: 10),
            Center(child: Text(status, style: const TextStyle(fontWeight: FontWeight.bold))),
          ] else ...[
            ElevatedButton(onPressed: _create, style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2e9e5b), foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 55)), child: const Text('إنشاء الكروت', style: TextStyle(fontSize: 18))),
            if (status.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Center(child: Text(status, style: const TextStyle(color: Colors.orange)))),
          ],
          if (createdCards.isNotEmpty) ...[
            const Divider(height: 30),
            Text('لديك ${createdCards.length} كرت محفوظ', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
            ElevatedButton.icon(onPressed: generating ? null : _exportPdf, icon: const Icon(Icons.picture_as_pdf), label: const Text('تصدير PDF'),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700, foregroundColor: Colors.white, minimumSize: const Size(double.infinity, 55))),
            const SizedBox(height: 8),
            OutlinedButton.icon(onPressed: generating ? null : _clearCards, icon: const Icon(Icons.delete_outline), label: const Text('مسح السجل المحلي')),
          ],
        ],
        const SizedBox(height: 14),
        _buildSettingsCard(),
      ]),
    ));
  }
}

// ==========================================
// نماذج القوالب والملفات
// ==========================================
class BuiltInTemplate {
  final String id;
  final String name;
  final Color c1;
  final Color c2;
  final Color border;
  final PdfColor pdfC1;
  final PdfColor pdfC2;
  final PdfColor pdfBorder;
  final String? assetPath;

  const BuiltInTemplate({
    required this.id,
    required this.name,
    required this.c1,
    required this.c2,
    required this.border,
    required this.pdfC1,
    required this.pdfC2,
    required this.pdfBorder,
    this.assetPath,
  });
}

class SavedPdfBatch {
  final String id;
  final String title;
  final String filePath;
  final String dateStr;
  final List<String> codes;

  SavedPdfBatch({
    required this.id,
    required this.title,
    required this.filePath,
    required this.dateStr,
    required this.codes,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'filePath': filePath,
        'dateStr': dateStr,
        'codes': codes,
      };

  factory SavedPdfBatch.fromJson(Map<String, dynamic> j) => SavedPdfBatch(
        id: j['id'] ?? '',
        title: j['title'] ?? '',
        filePath: j['filePath'] ?? '',
        dateStr: j['dateStr'] ?? '',
        codes: List<String>.from(j['codes'] ?? []),
      );
}

// ==========================================
// شاشة الطباعة المتقدمة
// ==========================================
class AdvancedPrintScreen extends StatefulWidget {
  const AdvancedPrintScreen({super.key});
  @override
  State<AdvancedPrintScreen> createState() => _AdvancedPrintScreenState();
}

class _AdvancedPrintScreenState extends State<AdvancedPrintScreen> {
  final networkCtrl = TextEditingController(text: 'VISATIK NET');
  final countCtrl = TextEditingController(text: '20');
  final codeLenCtrl = TextEditingController(text: '8');
  final passLenCtrl = TextEditingController(text: '6');
  final durationCtrl = TextEditingController(text: '8');
  final validityCtrl = TextEditingController(text: '1');
  final sizeCtrl = TextEditingController(text: '2');
  final batchCtrl = TextEditingController(text: '1');
  final prefixCtrl = TextEditingController(text: '');
  final colsCtrl = TextEditingController(text: '4');
  final rowsCtrl = TextEditingController(text: '10');

  final pdfDurationCtrl = TextEditingController();
  final pdfSizeCtrl = TextEditingController();
  final priceCtrl = TextEditingController(text: '');
  final noteCtrl = TextEditingController(text: '');

  String profile = '';
  String durationUnit = 'h';
  String validityUnit = 'd';
  String sizeUnit = 'G';
  String passwordMode = 'none';
  bool bindMac = false;

  String selectedTemplateType = 'builtin';
  int selectedBuiltinIndex = 0;
  int selectedCustomSlot = -1;
  List<String?> customTemplatePaths = List<String?>.filled(12, null);

  final List<BuiltInTemplate> builtInTemplates = const [
    BuiltInTemplate(
      id: 't1', name: 'أبيض وردي نضيف',
      c1: Color(0xFFFFFFFF), c2: Color(0xFFF6ECF9), border: Color(0xFF6A4C93),
      pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF6ECF9), pdfBorder: PdfColor.fromInt(0xFF6A4C93),
    ),
    BuiltInTemplate(
      id: 't2', name: 'ملكي بنفسجي ذهبي',
      c1: Color(0xFFF3E5F5), c2: Color(0xFFFFF8E1), border: Color(0xFFD4AF37),
      pdfC1: PdfColor.fromInt(0xFFF3E5F5), pdfC2: PdfColor.fromInt(0xFFFFF8E1), pdfBorder: PdfColor.fromInt(0xFFD4AF37),
    ),
    BuiltInTemplate(
      id: 't3', name: 'أخضر زمردي فاتح',
      c1: Color(0xFFE8F5E9), c2: Color(0xFFFFFFFF), border: Color(0xFF2E9E5B),
      pdfC1: PdfColor.fromInt(0xFFE8F5E9), pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFF2E9E5B),
    ),
    BuiltInTemplate(
      id: 't4', name: 'أزرق سماوي صافي',
      c1: Color(0xFFE3F2FD), c2: Color(0xFFFFFFFF), border: Color(0xFF1565C0),
      pdfC1: PdfColor.fromInt(0xFFE3F2FD), pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFF1565C0),
    ),
    BuiltInTemplate(
      id: 't5', name: 'ذهبي فاخر',
      c1: Color(0xFFFFFDE7), c2: Color(0xFFFFECB3), border: Color(0xFFB7950B),
      pdfC1: PdfColor.fromInt(0xFFFFFDE7), pdfC2: PdfColor.fromInt(0xFFFFECB3), pdfBorder: PdfColor.fromInt(0xFFB7950B),
    ),
    BuiltInTemplate(
      id: 't6', name: 'فيروزي حديث',
      c1: Color(0xFFE0F7FA), c2: Color(0xFFF1F8E9), border: Color(0xFF00838F),
      pdfC1: PdfColor.fromInt(0xFFE0F7FA), pdfC2: PdfColor.fromInt(0xFFF1F8E9), pdfBorder: PdfColor.fromInt(0xFF00838F),
    ),
    BuiltInTemplate(
      id: 't7', name: 'برتقالي دافئ',
      c1: Color(0xFFFFF3E0), c2: Color(0xFFFFFFFF), border: Color(0xFFEF6C00),
      pdfC1: PdfColor.fromInt(0xFFFFF3E0), pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFFEF6C00),
    ),
    BuiltInTemplate(
      id: 't8', name: 'كلاسيك أبيض سادة',
      c1: Color(0xFFFFFFFF), c2: Color(0xFFF8F9FA), border: Color(0xFF424242),
      pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF8F9FA), pdfBorder: PdfColor.fromInt(0xFF424242),
    ),
    BuiltInTemplate(
      id: 't9', name: '2 GB',
      c1: Color(0xFFFFFFFF), c2: Color(0xFFF5F9FF), border: Color(0xFF1565C0),
      pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF5F9FF), pdfBorder: PdfColor.fromInt(0xFF1565C0),
      assetPath: 'assets/templates/tpl_1.png',
    ),
    BuiltInTemplate(
      id: 't10', name: '10 GB',
      c1: Color(0xFFFFFFFF), c2: Color(0xFFF5F9FF), border: Color(0xFF1565C0),
      pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF5F9FF), pdfBorder: PdfColor.fromInt(0xFF1565C0),
      assetPath: 'assets/templates/tpl_2.png',
    ),
    BuiltInTemplate(
      id: 't11', name: '30 GB',
      c1: Color(0xFFFFFFFF), c2: Color(0xFFF5F9FF), border: Color(0xFF1565C0),
      pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF5F9FF), pdfBorder: PdfColor.fromInt(0xFF1565C0),
      assetPath: 'assets/templates/tpl_3.png',
    ),
    BuiltInTemplate(
      id: 't12', name: '1 GB',
      c1: Color(0xFFFFFFFF), c2: Color(0xFFF5F9FF), border: Color(0xFF1565C0),
      pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF5F9FF), pdfBorder: PdfColor.fromInt(0xFF1565C0),
      assetPath: 'assets/templates/tpl_4.png',
    ),
    BuiltInTemplate(
      id: 't13', name: 'سهم أزرق',
      c1: Color(0xFFFFFFFF), c2: Color(0xFFF5F9FF), border: Color(0xFF1565C0),
      pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF5F9FF), pdfBorder: PdfColor.fromInt(0xFF1565C0),
      assetPath: 'assets/templates/tpl_5.png',
    ),
    BuiltInTemplate(
      id: 't14', name: 'سهم يمين',
      c1: Color(0xFFFFFFFF), c2: Color(0xFFF5F9FF), border: Color(0xFF1565C0),
      pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF5F9FF), pdfBorder: PdfColor.fromInt(0xFF1565C0),
      assetPath: 'assets/templates/tpl_6.png',
    ),
    BuiltInTemplate(
      id: 't15', name: 'WiFi يسار',
      c1: Color(0xFFFFFFFF), c2: Color(0xFFFFFFFF), border: Color(0xFF424242),
      pdfC1: PdfColors.white, pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFF424242),
      assetPath: 'assets/templates/tpl_7.png',
    ),
    BuiltInTemplate(
      id: 't16', name: 'WiFi موجة',
      c1: Color(0xFFFFFFFF), c2: Color(0xFFFFFFFF), border: Color(0xFF212121),
      pdfC1: PdfColors.white, pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFF212121),
      assetPath: 'assets/templates/tpl_8.png',
    ),
    BuiltInTemplate(
      id: 't17', name: 'إطار أزرق',
      c1: Color(0xFFFFFFFF), c2: Color(0xFFF5F9FF), border: Color(0xFF1565C0),
      pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF5F9FF), pdfBorder: PdfColor.fromInt(0xFF1565C0),
      assetPath: 'assets/templates/tpl_9.png',
    ),
    BuiltInTemplate(
      id: 't18', name: 'WiFi يمين',
      c1: Color(0xFFFFFFFF), c2: Color(0xFFFFFFFF), border: Color(0xFF424242),
      pdfC1: PdfColors.white, pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFF424242),
      assetPath: 'assets/templates/tpl_10.png',
    ),
  ];

  bool generating = false;
  String status = '';
  int completed = 0;
  int total = 0;
  List<Map<String, String>> profiles = [];
  bool loading = true;

  double nameX = 0.28, nameY = 0.08;
  double codeX = 0.25, codeY = 0.36;
  double passX = 0.28, passY = 0.58;
  double timeX = 0.08, timeY = 0.78;
  double dataX = 0.58, dataY = 0.78;
  double priceX = 0.08, priceY = 0.85;
  double noteX = 0.05, noteY = 0.92;

  bool showName = true;
  bool showCode = true;
  bool showPass = false;
  bool showTime = true;
  bool showData = true;
  bool showPrice = false;
  bool showNote = false;

  String selectedElement = 'code';

  Map<String, double> fontSizes = {
    'name': 13.0, 'code': 18.0, 'pass': 12.0, 'time': 11.0, 'data': 11.0,
    'price': 12.0, 'note': 10.0,
  };

  Map<String, Color> fontColors = {
    'name': const Color(0xFF6A4C93),
    'code': Colors.black,
    'pass': Colors.red.shade800,
    'time': Colors.black87,
    'data': Colors.green.shade900,
    'price': Colors.deepOrange,
    'note': Colors.black54,
  };

  double previewW = 0, previewH = 0;

  static const _stateKey = 'hotspot_advanced_state_v1';

  @override
  void initState() { super.initState(); _initAll(); }

  Future<void> _initAll() async {
    await _loadSavedTemplates();
    await _loadProfiles();
    await _loadState();
    _syncPdfDuration();
    _syncPdfSize();
    _loadNextBatch();
  }

  void _syncPdfDuration() {
    final dv = durationCtrl.text.trim().isEmpty ? '0' : durationCtrl.text.trim();
    final dl = durationUnit == 'h' ? 'ساعة' : 'يوم';
    pdfDurationCtrl.text = '$dv $dl';
  }

  void _syncPdfSize() {
    final sv = sizeCtrl.text.trim().isEmpty ? '0' : sizeCtrl.text.trim();
    final sl = sizeUnit == 'G' ? 'جيجا' : 'ميجا';
    pdfSizeCtrl.text = '$sv $sl';
  }

  Future<void> _loadNextBatch() async {
    try {
      final routerKey = MtApi.instance.lastHost ?? 'unknown';
      final next = await BatchCounterService.nextBatch(routerKey);
      if (mounted) setState(() => batchCtrl.text = next.toString());
    } catch (_) {}
  }

  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_stateKey);
      if (raw == null) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        nameX = (data['nameX'] as num?)?.toDouble() ?? nameX;
        nameY = (data['nameY'] as num?)?.toDouble() ?? nameY;
        codeX = (data['codeX'] as num?)?.toDouble() ?? codeX;
        codeY = (data['codeY'] as num?)?.toDouble() ?? codeY;
        passX = (data['passX'] as num?)?.toDouble() ?? passX;
        passY = (data['passY'] as num?)?.toDouble() ?? passY;
        timeX = (data['timeX'] as num?)?.toDouble() ?? timeX;
        timeY = (data['timeY'] as num?)?.toDouble() ?? timeY;
        dataX = (data['dataX'] as num?)?.toDouble() ?? dataX;
        dataY = (data['dataY'] as num?)?.toDouble() ?? dataY;
        priceX = (data['priceX'] as num?)?.toDouble() ?? priceX;
        priceY = (data['priceY'] as num?)?.toDouble() ?? priceY;
        noteX = (data['noteX'] as num?)?.toDouble() ?? noteX;
        noteY = (data['noteY'] as num?)?.toDouble() ?? noteY;
        showName = (data['showName'] as bool?) ?? showName;
        showCode = (data['showCode'] as bool?) ?? showCode;
        showPass = (data['showPass'] as bool?) ?? showPass;
        showTime = (data['showTime'] as bool?) ?? showTime;
        showData = (data['showData'] as bool?) ?? showData;
        showPrice = (data['showPrice'] as bool?) ?? showPrice;
        showNote = (data['showNote'] as bool?) ?? showNote;
        selectedElement = (data['selectedElement'] ?? selectedElement).toString();
        if (data['fontSizes'] is Map) {
          final fs = data['fontSizes'] as Map;
          for (final e in fs.entries) {
            final k = e.key.toString();
            if (fontSizes.containsKey(k)) fontSizes[k] = (e.value as num).toDouble();
          }
        }
        if (data['fontColors'] is Map) {
          final fc = data['fontColors'] as Map;
          for (final e in fc.entries) {
            final k = e.key.toString();
            if (fontColors.containsKey(k)) fontColors[k] = Color((e.value as num).toInt());
          }
        }
        if (data['network'] != null) networkCtrl.text = data['network'].toString();
        if (data['count'] != null) countCtrl.text = data['count'].toString();
        if (data['codeLen'] != null) codeLenCtrl.text = data['codeLen'].toString();
        if (data['passLen'] != null) passLenCtrl.text = data['passLen'].toString();
        if (data['duration'] != null) durationCtrl.text = data['duration'].toString();
        if (data['validity'] != null) validityCtrl.text = data['validity'].toString();
        if (data['size'] != null) sizeCtrl.text = data['size'].toString();
        if (data['prefix'] != null) prefixCtrl.text = data['prefix'].toString();
        if (data['cols'] != null) colsCtrl.text = data['cols'].toString();
        if (data['rows'] != null) rowsCtrl.text = data['rows'].toString();
        if (data['pdfDuration'] != null) pdfDurationCtrl.text = data['pdfDuration'].toString();
        if (data['pdfSize'] != null) pdfSizeCtrl.text = data['pdfSize'].toString();
        if (data['price'] != null) priceCtrl.text = data['price'].toString();
        if (data['note'] != null) noteCtrl.text = data['note'].toString();
        if (data['profile'] != null) {
          final saved = data['profile'].toString();
          if (profiles.any((p) => p['name'] == saved)) profile = saved;
        }
        if (data['durationUnit'] != null) durationUnit = data['durationUnit'].toString();
        if (data['validityUnit'] != null) validityUnit = data['validityUnit'].toString();
        if (data['sizeUnit'] != null) sizeUnit = data['sizeUnit'].toString();
        if (data['passwordMode'] != null) passwordMode = data['passwordMode'].toString();
        if (data['bindMac'] != null) bindMac = data['bindMac'] == true;
      });
    } catch (_) {}
  }

  Future<void> _saveState() async {
    final colorMap = <String, int>{};
    fontColors.forEach((k, v) => colorMap[k] = v.value);
    final data = <String, dynamic>{
      'nameX': nameX, 'nameY': nameY,
      'codeX': codeX, 'codeY': codeY,
      'passX': passX, 'passY': passY,
      'timeX': timeX, 'timeY': timeY,
      'dataX': dataX, 'dataY': dataY,
      'priceX': priceX, 'priceY': priceY,
      'noteX': noteX, 'noteY': noteY,
      'showName': showName, 'showCode': showCode, 'showPass': showPass,
      'showTime': showTime, 'showData': showData,
      'showPrice': showPrice, 'showNote': showNote,
      'selectedElement': selectedElement,
      'fontSizes': fontSizes,
      'fontColors': colorMap,
      'network': networkCtrl.text,
      'count': countCtrl.text,
      'codeLen': codeLenCtrl.text,
      'passLen': passLenCtrl.text,
      'duration': durationCtrl.text,
      'validity': validityCtrl.text,
      'size': sizeCtrl.text,
      'prefix': prefixCtrl.text,
      'cols': colsCtrl.text,
      'rows': rowsCtrl.text,
      'pdfDuration': pdfDurationCtrl.text,
      'pdfSize': pdfSizeCtrl.text,
      'price': priceCtrl.text,
      'note': noteCtrl.text,
      'profile': profile,
      'durationUnit': durationUnit,
      'validityUnit': validityUnit,
      'sizeUnit': sizeUnit,
      'passwordMode': passwordMode,
      'bindMac': bindMac,
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_stateKey, jsonEncode(data));
    } catch (_) {}
  }

  Future<void> _loadSavedTemplates() async {
    final prefs = await SharedPreferences.getInstance();
    final savedList = prefs.getStringList('custom_template_slots');
    if (savedList != null && savedList.length == 12) {
      for (int i = 0; i < 12; i++) {
        final p = savedList[i];
        if (p.isNotEmpty && File(p).existsSync()) customTemplatePaths[i] = p;
      }
    }
    final tType = prefs.getString('sel_tpl_type') ?? 'builtin';
    final bIdx = prefs.getInt('sel_builtin_idx') ?? 0;
    final cSlot = prefs.getInt('sel_custom_slot') ?? -1;
    if (mounted) {
      setState(() {
        selectedTemplateType = tType;
        selectedBuiltinIndex = bIdx.clamp(0, builtInTemplates.length - 1);
        selectedCustomSlot = cSlot;
      });
    }
  }

  Future<void> _saveTemplateSelection() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('sel_tpl_type', selectedTemplateType);
    await prefs.setInt('sel_builtin_idx', selectedBuiltinIndex);
    await prefs.setInt('sel_custom_slot', selectedCustomSlot);
    await prefs.setStringList('custom_template_slots',
        customTemplatePaths.map((e) => e ?? '').toList());
  }

  Future<void> _uploadCustomSlot(int slotIndex) async {
    final picker = ImagePicker();
    final img = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1600);
    if (img == null) return;
    final permDir = Directory('${Directory.systemTemp.parent.path}/visatik_templates');
    if (!permDir.existsSync()) permDir.createSync(recursive: true);
    final destPath = '${permDir.path}/tpl_slot_$slotIndex.jpg';
    await File(img.path).copy(destPath);
    setState(() {
      customTemplatePaths[slotIndex] = destPath;
      selectedTemplateType = 'custom';
      selectedCustomSlot = slotIndex;
    });
    await _saveTemplateSelection();
  }

  Future<void> _loadProfiles() async {
    try {
      final p = await MtApi.instance.getProfiles();
      if (mounted) {
        setState(() {
          profiles = p;
          if (p.isNotEmpty) profile = p.first['name'] ?? '';
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { loading = false; status = 'فشل جلب الباقات: $e'; });
    }
  }

  PdfColor _toPdfColor(Color c) {
    if (c == Colors.blue.shade800) return PdfColors.blue800;
    if (c == Colors.red.shade800) return PdfColors.red800;
    if (c == Colors.green.shade900 || c == Colors.green.shade800) return PdfColors.green900;
    if (c == const Color(0xFF6A4C93)) return PdfColors.purple800;
    if (c == Colors.deepOrange) return PdfColors.orange900;
    if (c == Colors.black54) return PdfColors.grey700;
    return PdfColors.black;
  }

  String _randomDigits(int len) {
    final rnd = Random.secure();
    String s = '';
    for (int i = 0; i < len; i++) { s += rnd.nextInt(10).toString(); }
    return s;
  }

  Future<void> _createAndPrint() async {
    if (generating) return;
    if (profile.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اختر باقة هوتسبوت أولاً')));
      return;
    }

    await _saveState();

    final count = (int.tryParse(countCtrl.text.trim()) ?? 1).clamp(1, 10000);

    setState(() {
      generating = true;
      status = 'جاري إنشاء الكروت وإرسالها للراوتر...';
      completed = 0;
      total = count;
    });

    try {
      await MtApi.instance.refreshKnownCodes();
      final codeLen = (int.tryParse(codeLenCtrl.text.trim()) ?? 8).clamp(4, 20);
      final passLen = (int.tryParse(passLenCtrl.text.trim()) ?? 6).clamp(4, 20);
      final prefix = prefixCtrl.text.trim();

      final rawCodes = MtApi.instance.generateUniqueCodes(count, codeLen);
      final List<Map<String, String>> generatedCards = [];

     final valVal = int.tryParse(durationCtrl.text.trim()) ?? 0;
        final durVal = int.tryParse(validityCtrl.text.trim()) ?? 0;
        final sizeVal = int.tryParse(sizeCtrl.text.trim()) ?? 0;
        final sizeBytes = sizeUnit == 'G' ? sizeVal * 1073741824 : sizeVal * 1048576;
        final validityStr = valVal > 0 ? '$valVal$durationUnit' : '0s';
        final uptime = durVal > 0 ? '$durVal$validityUnit' : '0s';
      final macDomain = bindMac ? 'bind.vst' : 'nobind.vst';
      final email = '$validityStr.${sizeVal}${sizeUnit}@$macDomain';

      final vouchers = <Map<String, String>>[];
      for (final raw in rawCodes) {
        final fullCode = '$prefix$raw';
        String pass = '';
        if (passwordMode == 'same') {
          pass = fullCode;
        } else if (passwordMode == 'different') {
          pass = _randomDigits(passLen);
        }
        generatedCards.add({'code': fullCode, 'pass': pass});
        vouchers.add({
          'name': fullCode,
          'password': pass,
          'profile': profile,
          'email': email,
          'comment': 'B:${batchCtrl.text}',
          if (durVal > 0) 'limit-uptime': uptime,
          if (sizeBytes > 0) 'limit-bytes-total': sizeBytes.toString(),
        });
      }

      await MtApi.instance.createVouchersBulk(vouchers, (c, t, f) {
        if (mounted) {
          setState(() {
            completed = c;
            total = t;
            status = 'جاري الإضافة للراوتر: $c / $t';
          });
        }
      });

      if (mounted) {
        setState(() {
          completed = total;
          status = 'جاري تجهيز الكروت إلى PDF...';
        });
      }

      pw.Font? arabicFont;
     try { final fontData = await rootBundle.load('assets/fonts/Cairo-Bold.ttf'); arabicFont = pw.Font.ttf(fontData); } catch (_) {}

      final pdf = pw.Document(
        theme: arabicFont != null
            ? pw.ThemeData.withFont(base: arabicFont, bold: arabicFont)
            : null,
      );

      final activeBuiltIn = builtInTemplates[selectedBuiltinIndex];

      pw.MemoryImage? customBgImage;
      if (selectedTemplateType == 'custom' &&
          selectedCustomSlot >= 0 &&
          customTemplatePaths[selectedCustomSlot] != null) {
        final f = File(customTemplatePaths[selectedCustomSlot]!);
        if (f.existsSync()) {
          customBgImage = pw.MemoryImage(await f.readAsBytes());
        }
      } else if (selectedTemplateType == 'builtin' && activeBuiltIn.assetPath != null) {
        try {
          final data = await rootBundle.load(activeBuiltIn.assetPath!);
          customBgImage = pw.MemoryImage(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
        } catch (_) {}
      }

      const double pdfW = 595.28;
      const double pdfH = 841.89;
      final int cols = (int.tryParse(colsCtrl.text.trim()) ?? 4).clamp(1, 10);
      final int rows = (int.tryParse(rowsCtrl.text.trim()) ?? 10).clamp(1, 30);
      final int perPage = cols * rows;

      const double pageMargin = 14.0;
      const double cellGap = 4.0;
      const double safety = 1.0;
      final double usableW = pdfW - (pageMargin * 2) - safety;
      final double usableH = pdfH - (pageMargin * 2) - safety;
      final double cardW = (usableW - (cellGap * (cols - 1))) / cols;
      final double cardH = (usableH - (cellGap * (rows - 1))) / rows;

      final double scaleFactor = (cardW / (previewW > 0 ? previewW : 320.0)).clamp(0.32, 1.2);

      final durLabel = durationUnit == 'h' ? 'ساعة' : 'يوم';
      final sizeLabel = sizeUnit == 'G' ? 'جيجا' : 'ميجا';

      final String pdfDurDisplay = pdfDurationCtrl.text.trim();
      final String pdfSizeDisplay = pdfSizeCtrl.text.trim();
      final String priceDisplay = priceCtrl.text.trim();
      final String noteDisplay = noteCtrl.text.trim();

      for (int pageStart = 0; pageStart < generatedCards.length; pageStart += perPage) {
        final pageSlice = generatedCards.sublist(
          pageStart,
          (pageStart + perPage > generatedCards.length) ? generatedCards.length : pageStart + perPage,
        );

        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(pageMargin),
            build: (_) {
              return pw.Column(
                children: List.generate(rows, (r) {
                  return pw.Padding(
                    padding: pw.EdgeInsets.only(bottom: r == rows - 1 ? 0 : cellGap),
                    child: pw.Row(
                      children: List.generate(cols, (c) {
                        final idx = r * cols + c;
                        if (idx >= pageSlice.length) {
                          return pw.Container(
                            width: cardW, height: cardH,
                            margin: pw.EdgeInsets.only(right: c == cols - 1 ? 0 : cellGap),
                          );
                        }
                        final item = pageSlice[idx];
                        final code = item['code']!;
                        final pass = item['pass']!;

                        return pw.Container(
                          width: cardW, height: cardH,
                          margin: pw.EdgeInsets.only(right: c == cols - 1 ? 0 : cellGap),
                          decoration: pw.BoxDecoration(
                            color: customBgImage == null ? activeBuiltIn.pdfC1 : null,
                            border: pw.Border.all(color: activeBuiltIn.pdfBorder, width: 0.8),
                            borderRadius: pw.BorderRadius.circular(3),
                          ),
                          child: pw.Stack(
                            children: [
                              if (customBgImage != null)
                                pw.Positioned.fill(
                                  child: pw.Image(customBgImage, fit: pw.BoxFit.cover),
                                ),
                              if (showName)
                                pw.Positioned(
                                  left: nameX * cardW, top: nameY * cardH,
                                  child: pw.Directionality(
                                    textDirection: pw.TextDirection.rtl,
                                    child: pw.Text(
                                      networkCtrl.text,
                                      style: pw.TextStyle(
                                        fontSize: (fontSizes['name']! * scaleFactor).clamp(5.0, 22.0),
                                        fontWeight: pw.FontWeight.bold,
                                        color: _toPdfColor(fontColors['name']!),
                                      ),
                                    ),
                                  ),
                                ),
                              if (showCode)
                                pw.Positioned(
                                  left: codeX * cardW, top: codeY * cardH,
                                  child: pw.Text(
                                    code,
                                    style: pw.TextStyle(
                                      fontSize: (fontSizes['code']! * scaleFactor).clamp(6.5, 26.0),
                                      fontWeight: pw.FontWeight.bold,
                                      color: _toPdfColor(fontColors['code']!),
                                    ),
                                  ),
                                ),
                              if (showPass && passwordMode == 'different' && pass.isNotEmpty && pass != code)
                                pw.Positioned(
                                  left: passX * cardW, top: passY * cardH,
                                  child: pw.Text(
                                    'Pass: $pass',
                                    style: pw.TextStyle(
                                      fontSize: (fontSizes['pass']! * scaleFactor).clamp(5.0, 20.0),
                                      fontWeight: pw.FontWeight.bold,
                                      color: _toPdfColor(fontColors['pass']!),
                                    ),
                                  ),
                                ),
                              if (showTime && pdfDurDisplay.isNotEmpty)
                                pw.Positioned(
                                  left: timeX * cardW, top: timeY * cardH,
                                  child: pw.Directionality(
                                    textDirection: pw.TextDirection.rtl,
                                    child: pw.Text(
                                      pdfDurDisplay,
                                      style: pw.TextStyle(
                                        fontSize: (fontSizes['time']! * scaleFactor).clamp(5.0, 18.0),
                                        fontWeight: pw.FontWeight.bold,
                                        color: _toPdfColor(fontColors['time']!),
                                      ),
                                    ),
                                  ),
                                ),
                              if (showData && pdfSizeDisplay.isNotEmpty)
                                pw.Positioned(
                                  left: dataX * cardW, top: dataY * cardH,
                                  child: pw.Directionality(
                                    textDirection: pw.TextDirection.rtl,
                                    child: pw.Text(
                                      pdfSizeDisplay,
                                      style: pw.TextStyle(
                                        fontSize: (fontSizes['data']! * scaleFactor).clamp(5.0, 18.0),
                                        fontWeight: pw.FontWeight.bold,
                                        color: _toPdfColor(fontColors['data']!),
                                      ),
                                    ),
                                  ),
                                ),
                              if (showPrice && priceDisplay.isNotEmpty)
                                pw.Positioned(
                                  left: priceX * cardW, top: priceY * cardH,
                                  child: pw.Directionality(
                                    textDirection: pw.TextDirection.rtl,
                                    child: pw.Text(
                                      priceDisplay,
                                      style: pw.TextStyle(
                                        fontSize: (fontSizes['price']! * scaleFactor).clamp(5.0, 18.0),
                                        fontWeight: pw.FontWeight.bold,
                                        color: _toPdfColor(fontColors['price']!),
                                      ),
                                    ),
                                  ),
                                ),
                              if (showNote && noteDisplay.isNotEmpty)
                                pw.Positioned(
                                  left: noteX * cardW, top: noteY * cardH,
                                  child: pw.Directionality(
                                    textDirection: pw.TextDirection.rtl,
                                    child: pw.Text(
                                      noteDisplay,
                                      style: pw.TextStyle(
                                        fontSize: (fontSizes['note']! * scaleFactor).clamp(5.0, 18.0),
                                        fontWeight: pw.FontWeight.bold,
                                        color: _toPdfColor(fontColors['note']!),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),
                    ),
                  );
                }),
              );
            },
          ),
        );
      }

    
      final bytes = await pdf.save();
      final codes = generatedCards.map((e) => e['code']!).toList();

      final savedBatch = await _savePdfToHistory(
        bytes: bytes,
        codes: codes,
        durVal: durVal, durLabel: durLabel,
        sizeVal: sizeVal, sizeLabel: sizeLabel,
      );

      try {
        final usedBatch = int.tryParse(batchCtrl.text.trim()) ?? 1;
        final routerKey = MtApi.instance.lastHost ?? 'unknown';
        await BatchCounterService.setUsedBatch(routerKey, usedBatch);
        final next = await BatchCounterService.nextBatch(routerKey);
        if (mounted) setState(() => batchCtrl.text = next.toString());
      } catch (_) {}

      if (mounted) {
        setState(() {
          generating = false;
          status = 'تم إنشاء وحفظ $count كرت بنجاح';
        });
        _showResultSheet(bytes: bytes, codes: codes, batch: savedBatch);
      }
    } catch (e) {
      if (mounted) setState(() { generating = false; status = 'خطأ: $e'; });
    }
  }

  Future<SavedPdfBatch> _savePdfToHistory({
    required Uint8List bytes,
    required List<String> codes,
    required int durVal, required String durLabel,
    required int sizeVal, required String sizeLabel,
  }) async {
    final now = DateTime.now();
    final dateStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final netName = networkCtrl.text.trim().isEmpty ? 'VISATIK' : networkCtrl.text.trim();
    final title = '$netName | ${sizeVal}$sizeLabel | ${durVal}$durLabel (${codes.length} كرت)';

    final histDir = Directory('${Directory.systemTemp.parent.path}/visatik_pdfs');
    if (!histDir.existsSync()) histDir.createSync(recursive: true);

    final id = now.millisecondsSinceEpoch.toString();
    final filePath = '${histDir.path}/batch_$id.pdf';
    await File(filePath).writeAsBytes(bytes);

    final batch = SavedPdfBatch(
      id: id, title: title, filePath: filePath, dateStr: dateStr, codes: codes,
    );

    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getStringList('saved_pdf_batches') ?? [];
    existing.insert(0, jsonEncode(batch.toJson()));
    await prefs.setStringList('saved_pdf_batches', existing);
    return batch;
  }

  void _showResultSheet({
    required Uint8List bytes,
    required List<String> codes,
    required SavedPdfBatch batch,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).padding.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('تم إنشاء الكروت بنجاح ✅',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Colors.black87)),
              const SizedBox(height: 4),
              Text('${codes.length} كرت', style: const TextStyle(fontSize: 13, color: Colors.black54)),
              const Divider(height: 24),
              ListTile(
                leading: const Icon(Icons.share, color: Color(0xFF6A4C93)),
                title: const Text('مشاركة (واتساب / ماسنجر / ...)',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Printing.sharePdf(bytes: bytes, filename: '${batch.title}.pdf');
                },
              ),
              ListTile(
                leading: const Icon(Icons.open_in_new, color: Color(0xFF2E9E5B)),
                title: const Text('فتح PDF', style: TextStyle(fontWeight: FontWeight.bold)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await Printing.layoutPdf(onLayout: (_) async => bytes);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('حذف', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _askDeleteBatch(codes: codes, batch: batch);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _removeBatchFromHistory(SavedPdfBatch batch) async {
    final f = File(batch.filePath);
    if (f.existsSync()) {
      try { await f.delete(); } catch (_) {}
    }
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('saved_pdf_batches') ?? [];
    list.removeWhere((e) {
      try {
        final j = jsonDecode(e);
        return j['id'] == batch.id;
      } catch (_) { return false; }
    });
    await prefs.setStringList('saved_pdf_batches', list);
  }

  Future<void> _askDeleteBatch({
    required List<String> codes,
    required SavedPdfBatch batch,
  }) async {
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('تأكيد الحذف', style: TextStyle(color: Colors.black87)),
          content: const Text(
              'اختر طريقة الحذف:\n• من الراوتر + السجل: يحذف الكروت من الراوتر + ملف PDF\n• من السجل فقط: يحذف ملف PDF فقط (الكروت تبقى في الراوتر)',
              style: TextStyle(color: Colors.black87)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'history'),
              child: const Text('من السجل فقط',
                  style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'router'),
              child: const Text('من الراوتر + السجل',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );

    if (result == 'router') {
      try {
        await MtApi.instance.deleteUsersByNames(codes);
        await _removeBatchFromHistory(batch);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('تم حذف الكروت من الراوتر والسجل'), backgroundColor: Colors.green),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('خطأ أثناء الحذف: $e'), backgroundColor: Colors.red),
          );
        }
      }
    } else if (result == 'history') {
      await _removeBatchFromHistory(batch);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حذف الملف من السجل فقط'), backgroundColor: Colors.orange),
        );
      }
    }
  }

  void _openTemplateStore() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF3F2F7),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: SizedBox(
                height: MediaQuery.of(context).size.height * 0.78,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: const BoxDecoration(
                        color: Color(0xFF6A4C93),
                        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('🛒 متجر القوالب والخلفيات',
                              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.white),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + MediaQuery.of(context).padding.bottom),
                        children: [
                          Text('1. قوالب جاهزة مدمجة (${builtInTemplates.length} تصاميم):',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF6A4C93))),
                          const SizedBox(height: 8),
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2, childAspectRatio: 2.1,
                              crossAxisSpacing: 8, mainAxisSpacing: 8,
                            ),
                            itemCount: builtInTemplates.length,
                            itemBuilder: (_, i) {
                              final t = builtInTemplates[i];
                              final isSel = selectedTemplateType == 'builtin' && selectedBuiltinIndex == i;
                              final hasAsset = t.assetPath != null;
                              return GestureDetector(
                                onTap: () async {
                                  setState(() {
                                    selectedTemplateType = 'builtin';
                                    selectedBuiltinIndex = i;
                                  });
                                  setModalState(() {});
                                  await _saveTemplateSelection();
                                  await _saveState();
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: hasAsset ? Colors.white : null,
                                    gradient: !hasAsset ? LinearGradient(colors: [t.c1, t.c2]) : null,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isSel ? const Color(0xFF2E9E5B) : t.border,
                                      width: isSel ? 3 : 1.5,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        if (hasAsset)
                                          Image.asset(t.assetPath!, fit: BoxFit.cover)
                                        else
                                          Center(
                                            child: Text(t.name,
                                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87)),
                                          ),
                                        if (hasAsset)
                                          Positioned(
                                            bottom: 4, right: 4,
                                            child: Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.black54,
                                                borderRadius: BorderRadius.circular(6),
                                              ),
                                              child: Text(t.name,
                                                  style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                                            ),
                                          ),
                                        if (isSel)
                                          const Positioned(
                                            top: 6, left: 6,
                                            child: CircleAvatar(
                                              radius: 11,
                                              backgroundColor: Color(0xFF2E9E5B),
                                              child: Icon(Icons.check, size: 14, color: Colors.white),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 18),
                          const Text('2. قوالبك الخاصة من الاستوديو (12 خانة دائمة):',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF6A4C93))),
                          const SizedBox(height: 4),
                          const Text('اضغط على أي مربع فاضي لرفع صورة وحفظها ثابتة في التطبيق، أو اضغط مطولاً لتغييرها',
                              style: TextStyle(fontSize: 12, color: Colors.black54)),
                          const SizedBox(height: 8),
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3, childAspectRatio: 1.4,
                              crossAxisSpacing: 8, mainAxisSpacing: 8,
                            ),
                            itemCount: 12,
                            itemBuilder: (_, i) {
                              final path = customTemplatePaths[i];
                              final hasImg = path != null && File(path).existsSync();
                              final isSel = selectedTemplateType == 'custom' && selectedCustomSlot == i;
                              return GestureDetector(
                                onTap: () async {
                                  if (!hasImg) {
                                    await _uploadCustomSlot(i);
                                    setModalState(() {});
                                  } else {
                                    setState(() {
                                      selectedTemplateType = 'custom';
                                      selectedCustomSlot = i;
                                    });
                                    setModalState(() {});
                                    await _saveTemplateSelection();
                                    await _saveState();
                                  }
                                },
                                onLongPress: () async {
                                  await _uploadCustomSlot(i);
                                  setModalState(() {});
                                },
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isSel ? const Color(0xFF2E9E5B) : Colors.grey.shade400,
                                      width: isSel ? 3 : 1.2,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: hasImg
                                        ? Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              Image.file(File(path), fit: BoxFit.cover),
                                              if (isSel)
                                                const Positioned(
                                                  top: 4, left: 4,
                                                  child: CircleAvatar(
                                                    radius: 11,
                                                    backgroundColor: Color(0xFF2E9E5B),
                                                    child: Icon(Icons.check, size: 14, color: Colors.white),
                                                  ),
                                                ),
                                            ],
                                          )
                                        : Column(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(Icons.add_photo_alternate_outlined,
                                                  color: Colors.grey.shade600, size: 26),
                                              const SizedBox(height: 2),
                                              Text('خانة ${i + 1}',
                                                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
                                            ],
                                          ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _saveState();
    networkCtrl.dispose(); countCtrl.dispose(); codeLenCtrl.dispose();
    passLenCtrl.dispose(); durationCtrl.dispose(); validityCtrl.dispose();
    sizeCtrl.dispose();
    batchCtrl.dispose(); prefixCtrl.dispose(); colsCtrl.dispose(); rowsCtrl.dispose();
    pdfDurationCtrl.dispose(); pdfSizeCtrl.dispose(); priceCtrl.dispose(); noteCtrl.dispose();
    super.dispose();
  }

  String _elementTitle(String key) {
    switch (key) {
      case 'name': return 'اسم الشبكة';
      case 'code': return 'الكود';
      case 'pass': return 'كلمة السر';
      case 'time': return 'مدة الكرت';
      case 'data': return 'الحجم (الجيجات)';
      case 'price': return 'السعر';
      case 'note': return 'ملاحظة';
      default: return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final durLabel = validityUnit == 'h' ? 'ساعة' : 'يوم';
    final valLabel = durationUnit == 'h' ? 'ساعة' : 'يوم';
    final sizeLabel = sizeUnit == 'G' ? 'جيجا' : 'ميجا';

    final int cols = (int.tryParse(colsCtrl.text.trim()) ?? 4).clamp(1, 10);
    final int rows = (int.tryParse(rowsCtrl.text.trim()) ?? 10).clamp(1, 30);
    const double usableW = 595.28 - 28.0 - 1.0;
    const double usableH = 841.89 - 28.0 - 1.0;
    final double cardW = (usableW - (4.0 * (cols - 1))) / cols;
    final double cardH = (usableH - (4.0 * (rows - 1))) / rows;
    final double exactAspectRatio = (cardW / cardH).clamp(0.8, 3.2);

    final activeBuiltIn = builtInTemplates[selectedBuiltinIndex];
    final String? activeCustomPath = (selectedTemplateType == 'custom' && selectedCustomSlot >= 0)
        ? customTemplatePaths[selectedCustomSlot]
        : null;
    final String currentTplName = activeCustomPath != null
        ? 'قالب خاص #${selectedCustomSlot + 1}'
        : activeBuiltIn.name;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF3F2F7),
        appBar: AppBar(
          title: const Text('VISATIK - الطباعة المتقدمة',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          centerTitle: true,
          backgroundColor: const Color(0xFF6A4C93),
          iconTheme: const IconThemeData(color: Colors.white),
          elevation: 0,
        ),
        body: ListView(
          padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + MediaQuery.of(context).padding.bottom),
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: exactAspectRatio,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: activeBuiltIn.border, width: 1.8),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 8, offset: const Offset(0, 3))],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        previewW = constraints.maxWidth;
                        previewH = constraints.maxHeight;
                        return Stack(
                          children: [
                            Positioned.fill(
                              child: activeCustomPath != null && File(activeCustomPath).existsSync()
                                  ? Image.file(File(activeCustomPath), fit: BoxFit.cover)
                                  : (activeBuiltIn.assetPath != null
                                      ? Image.asset(activeBuiltIn.assetPath!, fit: BoxFit.cover)
                                      : Container(
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: [activeBuiltIn.c1, activeBuiltIn.c2],
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                            ),
                                          ),
                                        )),
                            ),
                            if (showName)
                              _draggable('name', networkCtrl.text, nameX, nameY, (x, y) => setState(() { nameX = x; nameY = y; })),
                            if (showCode)
                              _draggable('code', '${prefixCtrl.text}33703722', codeX, codeY, (x, y) => setState(() { codeX = x; codeY = y; })),
                            if (showPass && passwordMode == 'different')
                              _draggable(
                                'pass',
                                'Pass: 849201',
                                passX, passY,
                                (x, y) => setState(() { passX = x; passY = y; }),
                              ),
                            if (showTime)
                              _draggable('time', pdfDurationCtrl.text.trim(), timeX, timeY, (x, y) => setState(() { timeX = x; timeY = y; })),
                            if (showData)
                              _draggable('data', pdfSizeCtrl.text.trim(), dataX, dataY, (x, y) => setState(() { dataX = x; dataY = y; })),
                            if (showPrice && priceCtrl.text.trim().isNotEmpty)
                              _draggable('price', priceCtrl.text.trim(), priceX, priceY, (x, y) => setState(() { priceX = x; priceY = y; })),
                            if (showNote && noteCtrl.text.trim().isNotEmpty)
                              _draggable('note', noteCtrl.text.trim(), noteX, noteY, (x, y) => setState(() { noteX = x; noteY = y; })),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Center(
              child: Text('اضغط أي كلمة وحركها بصبعك لتعديل مكانها',
                  style: TextStyle(color: Colors.black54, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: _openTemplateStore,
              icon: const Icon(Icons.storefront, size: 22),
              label: Text('متجر القوالب (الحالي: $currentTplName)',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF7B5EA7),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE6B800), width: 1.2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('المختار للتعديل: ${_elementTitle(selectedElement)}',
                          style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87)),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline, color: Colors.black87),
                            constraints: const BoxConstraints(),
                            padding: EdgeInsets.zero,
                            onPressed: () {
                              setState(() {
                                fontSizes[selectedElement] = (fontSizes[selectedElement]! - 1).clamp(7.0, 32.0);
                              });
                              _saveState();
                            },
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Text('${fontSizes[selectedElement]!.toInt()}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline, color: Colors.black87),
                            constraints: const BoxConstraints(),
                            padding: EdgeInsets.zero,
                            onPressed: () {
                              setState(() {
                                fontSizes[selectedElement] = (fontSizes[selectedElement]! + 1).clamp(7.0, 32.0);
                              });
                              _saveState();
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _colorDot(Colors.black),
                      _colorDot(Colors.blue.shade800),
                      _colorDot(Colors.red.shade800),
                      _colorDot(Colors.green.shade900),
                      _colorDot(const Color(0xFF6A4C93)),
                      _colorDot(Colors.deepOrange),
                      _colorDot(Colors.black54),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _visatikRow(
              label: 'باقة هوتسبوت',
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: profile.isEmpty ? null : profile,
                  isExpanded: true,
                  items: profiles.map((p) => DropdownMenuItem(
                    value: p['name'],
                    child: Center(child: Text(p['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold))),
                  )).toList(),
                  onChanged: (v) {
                    setState(() => profile = v ?? '');
                    _saveState();
                  },
                ),
              ),
            ),
            _visatikRow(
              label: 'عدد أرقام اسم المستخدم',
              child: TextField(
                controller: codeLenCtrl,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            _visatikRow(
              label: 'نظام كلمة السر',
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: passwordMode,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(value: 'none', child: Center(child: Text('بدون باسورد', style: TextStyle(fontWeight: FontWeight.bold)))),
                    DropdownMenuItem(value: 'same', child: Center(child: Text('اسم المستخدم وكلمة المرور متساويات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)))),
                    DropdownMenuItem(value: 'different', child: Center(child: Text('بباسورد مختلف', style: TextStyle(fontWeight: FontWeight.bold)))),
                  ],
                  onChanged: (v) {
                    setState(() {
                      passwordMode = v ?? 'none';
                      showPass = passwordMode == 'different';
                    });
                    _saveState();
                  },
                ),
              ),
            ),
            if (passwordMode == 'different')
              _visatikRow(
                label: 'عدد أرقام كلمة السر',
                child: TextField(
                  controller: passLenCtrl,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            _visatikRow(
              label: 'عدد الكروت',
              child: TextField(
                controller: countCtrl,
                textAlign: TextAlign.center,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            // ===== الصلاحية (existing — goes to email) =====
            _visatikRow(
              label: 'الصلاحية (exp - email)',
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: durationCtrl,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Container(width: 1, height: 24, color: Colors.grey.shade300),
                  Expanded(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: durationUnit,
                        isExpanded: true,
                        items: const [
                          DropdownMenuItem(value: 'h', child: Center(child: Text('ساعة', style: TextStyle(fontWeight: FontWeight.bold)))),
                          DropdownMenuItem(value: 'd', child: Center(child: Text('يوم', style: TextStyle(fontWeight: FontWeight.bold)))),
                        ],
                        onChanged: (v) {
                          setState(() => durationUnit = v ?? 'd');
                          _saveState();
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // ===== المدة (new — goes to limit-uptime) =====
            _visatikRow(
              label: 'المدة (limit-uptime)',
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: validityCtrl,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() { _syncPdfDuration(); }),
                      decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Container(width: 1, height: 24, color: Colors.grey.shade300),
                  Expanded(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: validityUnit,
                        isExpanded: true,
                        items: const [
                          DropdownMenuItem(value: 'h', child: Center(child: Text('ساعة', style: TextStyle(fontWeight: FontWeight.bold)))),
                          DropdownMenuItem(value: 'd', child: Center(child: Text('يوم', style: TextStyle(fontWeight: FontWeight.bold)))),
                        ],
                        onChanged: (v) {
                          setState(() {
                            validityUnit = v ?? 'h';
                            _syncPdfDuration();
                          });
                          _saveState();
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _visatikRow(
              label: 'الحجم',
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: sizeCtrl,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() { _syncPdfSize(); }),
                      decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  Container(width: 1, height: 24, color: Colors.grey.shade300),
                  Expanded(
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: sizeUnit,
                        isExpanded: true,
                        items: const [
                          DropdownMenuItem(value: 'G', child: Center(child: Text('جيجا', style: TextStyle(fontWeight: FontWeight.bold)))),
                          DropdownMenuItem(value: 'M', child: Center(child: Text('ميجا', style: TextStyle(fontWeight: FontWeight.bold)))),
                        ],
                        onChanged: (v) {
                          setState(() {
                            sizeUnit = v ?? 'G';
                            _syncPdfSize();
                          });
                          _saveState();
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _visatikRow(
              label: 'بادئة الكرت',
              child: TextField(
                controller: prefixCtrl,
                textAlign: TextAlign.center,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(hintText: 'لا يوجد', border: InputBorder.none, isDense: true),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            _visatikRow(
              label: 'رقم الطبعة (تلقائي)',
              child: TextField(
                controller: batchCtrl,
                textAlign: TextAlign.center,
                decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            GestureDetector(
              onTap: () {
                setState(() => bindMac = !bindMac);
                _saveState();
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: bindMac ? const Color(0xFFE8F5E9) : const Color(0xFFFFF8E1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: bindMac ? const Color(0xFF2E9E5B) : const Color(0xFFE6B800),
                    width: 1.5,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(bindMac ? Icons.lock : Icons.lock_open,
                            color: bindMac ? const Color(0xFF2E9E5B) : Colors.orange.shade800),
                        const SizedBox(width: 8),
                        Text(
                          bindMac ? 'ربط بأول ماك - مفعل (bind.vst)' : 'ربط بأول ماك - عدم الربط (nobind.vst)',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ],
                    ),
                    Container(
                      width: 28, height: 28,
                      decoration: BoxDecoration(
                        color: bindMac ? const Color(0xFF2E9E5B) : Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.grey.shade400),
                      ),
                      child: Icon(Icons.check, size: 18, color: bindMac ? Colors.white : Colors.transparent),
                    ),
                  ],
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text('بيانات الصفحة (توزيع A4 - يدعم حتى 5×20 وأكثر):',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF6A4C93))),
            ),
            Row(
              children: [
                Expanded(
                  child: _visatikRow(
                    label: 'الأعمدة',
                    child: TextField(
                      controller: colsCtrl,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _visatikRow(
                    label: 'الصفوف',
                    child: TextField(
                      controller: rowsCtrl,
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text('عناصر الكرت الظاهرة:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF6A4C93))),
            ),
            _toggleRow(
              label: 'اسم الشبكة',
              value: showName,
              onChanged: (v) => setState(() => showName = v),
              child: TextField(
                controller: networkCtrl,
                textAlign: TextAlign.center,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            _toggleRow(
              label: 'كلمة السر',
              value: showPass,
              onChanged: (v) => setState(() => showPass = v),
              child: Center(
                child: Text(
                  passwordMode == 'different' ? 'Pass: *****' : '—',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: passwordMode == 'different' ? Colors.black87 : Colors.black38,
                  ),
                ),
              ),
            ),
            _toggleRow(
              label: 'مدة الكرت',
              value: showTime,
              onChanged: (v) => setState(() => showTime = v),
              child: TextField(
                controller: pdfDurationCtrl,
                textAlign: TextAlign.center,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            _toggleRow(
              label: 'الحجم (الجيجا)',
              value: showData,
              onChanged: (v) => setState(() => showData = v),
              child: TextField(
                controller: pdfSizeCtrl,
                textAlign: TextAlign.center,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(border: InputBorder.none, isDense: true),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            _toggleRow(
              label: 'السعر',
              value: showPrice,
              onChanged: (v) => setState(() => showPrice = v),
              child: TextField(
                controller: priceCtrl,
                textAlign: TextAlign.center,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(hintText: 'فارغ', border: InputBorder.none, isDense: true),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            _toggleRow(
              label: 'ملاحظة',
              value: showNote,
              onChanged: (v) => setState(() => showNote = v),
              child: TextField(
                controller: noteCtrl,
                textAlign: TextAlign.center,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(hintText: 'فارغ', border: InputBorder.none, isDense: true),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            _toggleRow(
              label: 'الكود',
              value: showCode,
              onChanged: (v) => setState(() => showCode = v),
              child: const Center(child: Text('يظهر في القالب',
                  style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black54))),
            ),
            const SizedBox(height: 16),
            if (generating) ...[
              LinearProgressIndicator(value: total > 0 ? completed / total : null),
              const SizedBox(height: 10),
              Center(
                child: Text(status,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: ElevatedButton.icon(
                      onPressed: _createAndPrint,
                      icon: const Icon(Icons.print),
                      label: const Text('إنشاء الكروت',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E9E5B),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 54),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.push(context,
                            MaterialPageRoute(builder: (_) => const PreviousFilesScreen()));
                      },
                      icon: const Icon(Icons.folder_copy),
                      label: const Text('الملفات السابقة',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF6A4C93),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 54),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                    ),
                  ),
                ],
              ),
              if (status.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Center(
                    child: Text(status,
                        style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                  ),
                ),
            ],
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _colorDot(Color color) {
    final bool isSelected = fontColors[selectedElement] == color;
    return GestureDetector(
      onTap: () {
        setState(() => fontColors[selectedElement] = color);
        _saveState();
      },
      child: Container(
        width: 28, height: 28,
        decoration: BoxDecoration(
          color: color, shape: BoxShape.circle,
          border: Border.all(
            color: isSelected ? const Color(0xFFE6B800) : Colors.white,
            width: isSelected ? 3 : 1.5,
          ),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.15), blurRadius: 3)],
        ),
      ),
    );
  }

  Widget _visatikRow({required String label, required Widget child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87)),
          ),
          Expanded(
            flex: 3,
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF9F9FB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Center(child: child),
            ),
          ),
        ],
      ),
    );
  }

  Widget _toggleRow({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
    required Widget child,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87)),
          ),
          Expanded(
            flex: 3,
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color: const Color(0xFFF9F9FB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: child,
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () {
              onChanged(!value);
              _saveState();
            },
            child: Container(
              width: 32, height: 32,
              decoration: BoxDecoration(
                color: value ? const Color(0xFF2E9E5B) : Colors.grey.shade300,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.check, color: value ? Colors.white : Colors.transparent, size: 20),
            ),
          ),
        ],
      ),
    );
  }

  Widget _draggable(String key, String text, double x, double y, Function(double, double) onUpdate) {
    final bool isSelected = selectedElement == key;
    return Positioned(
      left: x * previewW,
      top: y * previewH,
      child: GestureDetector(
        onTap: () => setState(() => selectedElement = key),
        onPanUpdate: (details) {
          setState(() => selectedElement = key);
          double nx = x + details.delta.dx / previewW;
          double ny = y + details.delta.dy / previewH;
          onUpdate(nx.clamp(0.0, 0.85), ny.clamp(0.0, 0.85));
        },
        onPanEnd: (_) => _saveState(),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFFFF8E1).withOpacity(0.85) : Colors.transparent,
            border: isSelected ? Border.all(color: const Color(0xFFE6B800), width: 1.5) : null,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: fontSizes[key],
              fontWeight: FontWeight.bold,
              color: fontColors[key],
            ),
          ),
        ),
      ),
    );
  }
}
// ==========================================
// شاشة الملفات السابقة (PDF) — أزرار مباشرة
// ==========================================
class PreviousFilesScreen extends StatefulWidget {
  const PreviousFilesScreen({super.key});
  @override
  State<PreviousFilesScreen> createState() => _PreviousFilesScreenState();
}

class _PreviousFilesScreenState extends State<PreviousFilesScreen> {
  List<SavedPdfBatch> batches = [];
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _loadBatches();
  }

  Future<void> _loadBatches() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('saved_pdf_batches') ?? [];
    if (mounted) {
      setState(() {
        batches = list.map((e) => SavedPdfBatch.fromJson(jsonDecode(e))).toList();
      });
    }
  }

  Future<void> _openPdf(SavedPdfBatch batch) async {
    final f = File(batch.filePath);
    if (!f.existsSync()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ملف PDF غير موجود'), backgroundColor: Colors.red),
        );
      }
      return;
    }
    final bytes = await f.readAsBytes();
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  Future<void> _sharePdf(SavedPdfBatch batch) async {
    final f = File(batch.filePath);
    if (!f.existsSync()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('ملف PDF غير موجود'), backgroundColor: Colors.red),
        );
      }
      return;
    }
    final bytes = await f.readAsBytes();
    await Printing.sharePdf(bytes: bytes, filename: '${batch.title}.pdf');
  }

  Future<void> _deleteFromHistoryOnly(int index) async {
    final item = batches[index];
    final f = File(item.filePath);
    if (f.existsSync()) {
      try { await f.delete(); } catch (_) {}
    }
    batches.removeAt(index);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'saved_pdf_batches',
      batches.map((e) => jsonEncode(e.toJson())).toList(),
    );
    if (mounted) setState(() {});
  }

  Future<void> _deleteFromRouterAndHistory(int index) async {
    final item = batches[index];
    setState(() => busy = true);
    try {
      final deletedCount = await MtApi.instance.deleteUsersByNames(item.codes);
      await _deleteFromHistoryOnly(index);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم مسح $deletedCount كرت من الراوتر ومن السجل'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ أثناء الحذف من الراوتر: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _confirmDelete(int index) async {
    final item = batches[index];
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('تأكيد الحذف', style: TextStyle(color: Colors.black87)),
          content: Text('اختر طريقة الحذف لـ "${item.title}":',
              style: const TextStyle(color: Colors.black87)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'history'),
              child: const Text('من السجل فقط',
                  style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'router'),
              child: const Text('من الراوتر والسجل',
                  style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
    if (result == 'history') {
      await _deleteFromHistoryOnly(index);
    } else if (result == 'router') {
      await _deleteFromRouterAndHistory(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF3F2F7),
        appBar: AppBar(
          title: const Text('الملفات السابقة (PDF)',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          backgroundColor: const Color(0xFF6A4C93),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: busy
            ? const Center(child: CircularProgressIndicator())
            : batches.isEmpty
                ? const Center(
                    child: Text('لا توجد ملفات مطبوعة سابقة بعد',
                        style: TextStyle(fontSize: 16, color: Colors.black54)),
                  )
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(
                        12, 6, 12, 6 + MediaQuery.of(context).padding.bottom),
                    itemCount: batches.length,
                    itemBuilder: (context, index) {
                      final batch = batches[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        color: Colors.white,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(Icons.picture_as_pdf,
                                      color: Color(0xFF6A4C93), size: 28),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(batch.title,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: Colors.black87)),
                                        const SizedBox(height: 2),
                                        Text(batch.dateStr,
                                            style: const TextStyle(
                                                fontSize: 12, color: Colors.black54)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () => _openPdf(batch),
                                      icon: const Icon(Icons.open_in_new, size: 18),
                                      label: const Text('فتح',
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold, fontSize: 13)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF2E9E5B),
                                        foregroundColor: Colors.white,
                                        minimumSize: const Size(0, 44),
                                        shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: ElevatedButton.icon(
                                      onPressed: () => _sharePdf(batch),
                                      icon: const Icon(Icons.share, size: 18),
                                      label: const Text('مشاركة',
                                          style: TextStyle(
                                              fontWeight: FontWeight.bold, fontSize: 13)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF6A4C93),
                                        foregroundColor: Colors.white,
                                        minimumSize: const Size(0, 44),
                                        shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(10)),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: const Icon(Icons.delete, color: Colors.red),
                                    onPressed: () => _confirmDelete(index),
                                    tooltip: 'حذف',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}

// ==========================================
// شاشة الصلاحيات (خفيفة + تدعم v6/v7 + ربط مرن بالأنتينات)
// ==========================================
class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});
  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  static const _masterScriptName = 'vt_master';
  static const _masterSchedulerName = 'vt_sched';
  static const _masterInterval = '20m';
  static const _masterScriptComment = 'VISATIK Smart Expiry Script';
  static const _masterSchedulerComment = 'VISATIK Smart Scheduler (20min)';
  static const _masterScriptSource = r'''
:do {
 :local curDate [/system clock get date]
 :if ($curDate ~ "1970") do={ :return 0 }
 :local curTime [/system clock get time]
 :local y 2026
 :local mon 1
 :local day 1
 :if ([:find $curDate "-"] = 4) do={
   :set y [:tonum [:pick $curDate 0 4]]
   :set mon [:tonum [:pick $curDate 5 7]]
   :set day [:tonum [:pick $curDate 8 10]]
 } else={
   :local mStr [:pick $curDate 0 3]
   :local months [:toarray "jan,feb,mar,apr,may,jun,jul,aug,sep,oct,nov,dec"]
   :for mIdx from=0 to=11 do={ :if (($months->$mIdx) = $mStr) do={ :set mon ($mIdx + 1) } }
   :set day [:tonum [:pick $curDate 4 6]]
   :set y [:tonum [:pick $curDate 7 11]]
 }
 :local nowNum (((((($y * 100 + $mon) * 100 + $day) * 100 + [:tonum [:pick $curTime 0 2]]) * 100 + [:tonum [:pick $curTime 3 5]]) * 100) + [:tonum [:pick $curTime 6 8]])
 :foreach uid in=[/ip hotspot user find where disabled=no comment~"exp="] do={
  :local c [/ip hotspot user get $uid comment]
  :local pos [:find $c "exp="]
  :if ([:typeof $pos] = "num") do={
   :local e [:pick $c ($pos + 4) ($pos + 23)]
   :if ([:len $e] = 19) do={
    :local expNum (((((([:tonum [:pick $e 0 4]] * 100 + [:tonum [:pick $e 5 7]]) * 100 + [:tonum [:pick $e 8 10]]) * 100 + [:tonum [:pick $e 11 13]]) * 100 + [:tonum [:pick $e 14 16]]) * 100) + [:tonum [:pick $e 17 19]])
    :if ($nowNum >= $expNum) do={
     :local uname [/ip hotspot user get $uid name]
     /ip hotspot active remove [find user=$uname]
     /ip hotspot user set $uid disabled=yes
    }
   }
  }
 }
} on-error={}
''';
  static const _profileScriptSource = r'''
:do {
 :local curDate [/system clock get date]
 :if ($curDate ~ "1970") do={ /log warning "EXP-STOP clock is 1970" } else={
  :local u $user
  :local ids [/ip hotspot user find name=$u]
  :if ([:len $ids] > 0) do={
   :local userId [:pick $ids 0]
   :local c [/ip hotspot user get $userId comment]
   :local mail [/ip hotspot user get $userId email]
   :if ($mail ~ "@bind\\.vst") do={
    :local aids [/ip hotspot active find user=$u]
    :if ([:len $aids] > 0) do={
     :local activeMac [/ip hotspot active get [:pick $aids 0] mac-address]
     :if ([:len $activeMac] >= 17) do={
      :local tailMac [:pick $activeMac 9 17]
      :local hostName ""
      :local lids [/ip dhcp-server lease find mac-address=$activeMac]
      :if ([:len $lids] > 0) do={ :set hostName [/ip dhcp-server lease get [:pick $lids 0] host-name] }
      :if (!($c ~ "dev=")) do={
       :set c ($c . " dev=" . $tailMac . "|" . $hostName)
       /ip hotspot user set $userId comment=$c
      } else={
       :local devPos [:find $c "dev="]
       :local savedDev [:pick $c ($devPos + 4) [:len $c]]
       :local pipePos [:find $savedDev "|"]
       :if ([:typeof $pipePos] = "num") do={
        :local savedTail [:pick $savedDev 0 $pipePos]
        :local savedHost ""
        :local spPos [:find $savedDev " "]
        :if ([:typeof $spPos] = "num") do={ :set savedHost [:pick $savedDev ($pipePos + 1) $spPos] } else={ :set savedHost [:pick $savedDev ($pipePos + 1) [:len $savedDev]] }
        :local isSame false
        :if ($tailMac = $savedTail) do={ :set isSame true }
        :if (([:len $hostName] > 2) && ($hostName = $savedHost)) do={ :set isSame true }
        :if (!$isSame) do={ /ip hotspot active remove [find user=$u]; /log warning ("BIND-BLOCK user=" . $u); :return 0 }
       }
      }
     }
    }
   }
   :if (!($c ~ "exp=")) do={
    :local durPart $mail
    :local at [:find $durPart "@"]
    :if ([:typeof $at] = "num") do={ :set durPart [:pick $durPart 0 $at] }
    :local dot [:find $durPart "."]
    :if ([:typeof $dot] = "num") do={ :set durPart [:pick $durPart 0 $dot] }
    :local addDays 0
    :local addHours 0
    :local addMins 0
    :local rest $durPart
    :local p [:find $rest "d"]
    :if ([:typeof $p] = "num") do={ :set addDays [:tonum [:pick $rest 0 $p]]; :set rest [:pick $rest ($p + 1) [:len $rest]] }
    :set p [:find $rest "h"]
    :if ([:typeof $p] = "num") do={ :set addHours [:tonum [:pick $rest 0 $p]]; :set rest [:pick $rest ($p + 1) [:len $rest]] }
    :set p [:find $rest "m"]
    :if ([:typeof $p] = "num") do={ :set addMins [:tonum [:pick $rest 0 $p]] }
    :if (($addDays = 0) && ($addHours = 0) && ($addMins = 0)) do={ :set addHours 8 }
    :local curTime [/system clock get time]
    :local curSec (([:tonum [:pick $curTime 0 2]] * 3600) + ([:tonum [:pick $curTime 3 5]] * 60) + [:tonum [:pick $curTime 6 8]])
    :local totalSec ($curSec + ($addDays * 86400) + ($addHours * 3600) + ($addMins * 60))
    :local carryDays ($totalSec / 86400)
    :local expSec ($totalSec % 86400)
    :local expH ($expSec / 3600)
    :local expM (($expSec % 3600) / 60)
    :local expS ($expSec % 60)
    :local expHStr $expH
    :if ($expH < 10) do={ :set expHStr ("0" . $expH) }
    :local expMStr $expM
    :if ($expM < 10) do={ :set expMStr ("0" . $expM) }
    :local expSStr $expS
    :if ($expS < 10) do={ :set expSStr ("0" . $expS) }
    :local year 2026
    :local mon 1
    :local day 1
    :if ([:find $curDate "-"] = 4) do={
     :set year [:tonum [:pick $curDate 0 4]]
     :set mon [:tonum [:pick $curDate 5 7]]
     :set day ([:tonum [:pick $curDate 8 10]] + $carryDays)
    } else={
     :local mStr [:pick $curDate 0 3]
     :local months [:toarray "jan,feb,mar,apr,may,jun,jul,aug,sep,oct,nov,dec"]
     :for mIdx from=0 to=11 do={ :if (($months->$mIdx) = $mStr) do={ :set mon ($mIdx + 1) } }
     :set day ([:tonum [:pick $curDate 4 6]] + $carryDays)
     :set year [:tonum [:pick $curDate 7 11]]
    }
    :for i from=1 to=24 do={
     :local daysInMon 31
     :if ($mon = 2) do={ :set daysInMon 28 }
     :if (($mon = 4) || ($mon = 6) || ($mon = 9) || ($mon = 11)) do={ :set daysInMon 30 }
     :if ($day > $daysInMon) do={ :set day ($day - $daysInMon); :set mon ($mon + 1); :if ($mon > 12) do={ :set mon 1; :set year ($year + 1) } }
    }
    :local dayStr $day
    :if ($day < 10) do={ :set dayStr ("0" . $day) }
    :local monStr $mon
    :if ($mon < 10) do={ :set monStr ("0" . $mon) }
    :local expStr ($year . "-" . $monStr . "-" . $dayStr . " " . $expHStr . ":" . $expMStr . ":" . $expSStr)
    /ip hotspot user set $userId comment=($c . " exp=" . $expStr)
   }
  }
 }
} on-error={ /log warning "EXP-ERROR profile script failed" }
''';
  List<Map<String, String>> profiles = [];
  bool masterInstalled = false;
  bool loading = true;
  bool busy = false;
  String status = '';
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() { loading = true; status = ''; });
    try {
      final p = await MtApi.instance.getProfilesWithOnLogin();
      final scriptId = await MtApi.instance.getScriptIdByName(_masterScriptName);
      final schedId = await MtApi.instance.getSchedulerIdByName(_masterSchedulerName);
      if (mounted) setState(() { profiles = p; masterInstalled = scriptId != null && schedId != null; loading = false; });
    } catch (e) { if (mounted) setState(() { loading = false; status = 'فشل: $e'; }); }
  }
  bool _profileHasScript(Map<String, String> p) {
    final ol = p['on-login'] ?? '';
    return ol.contains('exp=') || ol.contains('@bind') || ol.contains('vt_profile');
  }
  Future<void> _toggleMaster() async {
    if (busy) return;
    setState(() { busy = true; status = ''; });
    try {
      if (masterInstalled) {
        await MtApi.instance.removeSchedulerByName(_masterSchedulerName);
        await MtApi.instance.removeScriptByName(_masterScriptName);
        if (mounted) setState(() { masterInstalled = false; busy = false; status = 'تم إيقاف صلاحيات الجدول'; });
      } else {
        await MtApi.instance.addOrUpdateScript(_masterScriptName, _masterScriptSource.trim(), comment: _masterScriptComment);
        await MtApi.instance.addOrUpdateScheduler(_masterSchedulerName, _masterInterval, '/system script run $_masterScriptName', startTime: 'startup', comment: _masterSchedulerComment);
        if (mounted) setState(() { masterInstalled = true; busy = false; status = 'تم تفعيل المراقبة الذكية كل 20 دقيقة'; });
      }
    } catch (e) { if (mounted) setState(() { busy = false; status = 'فشل: $e'; }); }
  }
  Future<void> _toggleProfile(Map<String, String> p) async {
    if (busy) return;
    final has = _profileHasScript(p);
    setState(() { busy = true; status = ''; });
    try {
      if (has) {
        await MtApi.instance.setProfileOnLogin(p['.id']!, '');
        await _load();
        if (mounted) setState(() { busy = false; status = 'تم إيقاف ${p['name']}'; });
      } else {
        await MtApi.instance.setProfileOnLogin(p['.id']!, _profileScriptSource.trim());
        await _load();
        if (mounted) setState(() { busy = false; status = 'تم تفعيل ${p['name']} (صلاحية + ربط مرن)'; });
      }
    } catch (e) { if (mounted) setState(() { busy = false; status = 'فشل: $e'; }); }
  }
  @override
  Widget build(BuildContext context) {
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: const Color(0xFFF5F5F0),
      appBar: AppBar(title: const Text('الصلاحيات والربط الذكي', style: TextStyle(color: Colors.white)), backgroundColor: const Color(0xFF6A4C93), iconTheme: const IconThemeData(color: Colors.white)),
      body: loading ? const Center(child: CircularProgressIndicator()) : Column(children: [
        Padding(padding: const EdgeInsets.all(12), child: SizedBox(width: double.infinity, height: 60,
          child: ElevatedButton.icon(onPressed: busy ? null : _toggleMaster,
            icon: Icon(masterInstalled ? Icons.check_circle : Icons.power_settings_new, color: Colors.white),
            label: Text(masterInstalled ? 'إيقاف الصلاحيات (الجدول)' : 'فتح الصلاحيات (الجدول الذكي)', style: const TextStyle(fontSize: 17, color: Colors.white, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(backgroundColor: masterInstalled ? Colors.green : const Color(0xFF6A4C93), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))))),
        if (status.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(status, style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold))),
        const Divider(),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Align(alignment: Alignment.centerRight, child: Text('الباقات - حقن الصلاحية والربط المرن لكل بروفايل', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.black87)))),
        Expanded(child: profiles.isEmpty ? const Center(child: Text('لا توجد باقات')) : ListView.builder(
          padding: EdgeInsets.fromLTRB(8, 0, 8, 8 + MediaQuery.of(context).padding.bottom),
          itemCount: profiles.length,
          itemBuilder: (context, index) {
            final p = profiles[index];
            final has = _profileHasScript(p);
            return Card(margin: const EdgeInsets.only(bottom: 8), color: has ? const Color(0xFFE8F5E9) : Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: has ? Colors.green : Colors.grey.shade300, width: has ? 2 : 1)),
              child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(p['name'] ?? 'بدون اسم', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87))),
                  Switch(value: has, onChanged: busy ? null : (_) => _toggleProfile(p), activeColor: Colors.green),
                ]),
                const SizedBox(height: 4),
                Row(children: [
                  Icon(has ? Icons.timer : Icons.timer_off, size: 16, color: has ? Colors.green : Colors.grey),
                  const SizedBox(width: 4),
                  Expanded(child: Text(has ? 'مفعّل: حساب المدة + ربط مرن بالأنتينات (@bind.vst)' : 'غير مفعّل',
                    style: TextStyle(color: has ? Colors.green.shade700 : Colors.grey, fontWeight: FontWeight.bold, fontSize: 12))),
                ]),
                const SizedBox(height: 2),
                Text('السرعة: ${p['rate-limit'] ?? 'مفتوح'}', style: const TextStyle(fontSize: 12, color: Colors.black54)),
              ])));
          })),
      ]),
    ));
  }
}
// ==========================================
// شاشة إنشاء كرت واحد
// ==========================================
class SingleCardScreen extends StatefulWidget {
  const SingleCardScreen({super.key});
  @override
  State<SingleCardScreen> createState() => _SingleCardScreenState();
}

class _SingleCardScreenState extends State<SingleCardScreen> {
  final networkCtrl = TextEditingController(text: 'VISATIK NET');
  final codeLenCtrl = TextEditingController(text: '8');
  final passLenCtrl = TextEditingController(text: '6');
  final durationCtrl = TextEditingController(text: '8');
  final validityCtrl = TextEditingController(text: '1');
  final sizeCtrl = TextEditingController(text: '2');
  final batchCtrl = TextEditingController(text: '1');
  final prefixCtrl = TextEditingController(text: '');

  String profile = '';
  String durationUnit = 'h';
  String validityUnit = 'd';
  String sizeUnit = 'G';
  String passwordMode = 'same';
  bool bindMac = false;

  List<Map<String, String>> profiles = [];
  bool loading = true;
  bool busy = false;
  String status = '';

  @override
  void initState() {
    super.initState();
    _loadProfiles();
  }

  Future<void> _loadProfiles() async {
    try {
      final p = await MtApi.instance.getProfiles();
      if (mounted) {
        setState(() {
          profiles = p;
          if (p.isNotEmpty) profile = p.first['name'] ?? '';
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { loading = false; status = 'فشل: $e'; });
    }
  }

  String _randomDigits(int len) {
    final rnd = Random.secure();
    String s = '';
    for (int i = 0; i < len; i++) { s += rnd.nextInt(10).toString(); }
    return s;
  }

  Future<void> _create() async {
    if (busy) return;
    if (profile.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اختر باقة')));
      return;
    }
    final networkName = networkCtrl.text.trim();
    if (networkName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اكتب اسم الشبكة')));
      return;
    }
    final codeLen = (int.tryParse(codeLenCtrl.text.trim()) ?? 8).clamp(4, 24);
    final passLen = (int.tryParse(passLenCtrl.text.trim()) ?? 6).clamp(4, 24);
    final durVal = int.tryParse(durationCtrl.text.trim()) ?? 0;
    final valVal = int.tryParse(validityCtrl.text.trim()) ?? 0;
    final sizeVal = int.tryParse(sizeCtrl.text.trim()) ?? 0;
    final prefix = prefixCtrl.text.trim();

    setState(() { busy = true; status = 'جاري إنشاء الكرت...'; });

    try {
      await MtApi.instance.refreshKnownCodes();
      final raw = MtApi.instance.generateUniqueCodes(1, codeLen).first;
      final code = '$prefix$raw';

      String pass = '';
      if (passwordMode == 'same') pass = code;
      else if (passwordMode == 'different') pass = _randomDigits(passLen);

      final sizeBytes = sizeUnit == 'G' ? sizeVal * 1073741824 : sizeVal * 1048576;
      final uptime = durVal > 0 ? '$durVal$durationUnit' : '0s';
      final validityStr = valVal > 0 ? '$valVal$validityUnit' : uptime;
      final macDomain = bindMac ? 'bind.vst' : 'nobind.vst';
      final email = '$validityStr.${sizeVal}${sizeUnit}@$macDomain';

      final voucher = <String, String>{
        'name': code,
        'password': pass,
        'profile': profile,
        'email': email,
        'comment': 'B:${batchCtrl.text}',
        if (durVal > 0) 'limit-uptime': uptime,
        if (sizeBytes > 0) 'limit-bytes-total': sizeBytes.toString(),
      };

      final created = await MtApi.instance.createVouchersBulk([voucher], (c, t, f) {});
      if (created < 1) {
        throw const MtException('فشل إنشاء الكرت في الراوتر');
      }

      if (!mounted) return;
      setState(() { busy = false; status = ''; });

      final cardData = <String, String>{
        'code': code,
        'password': pass,
        'network': networkName,
        'duration': durVal > 0 ? '$durVal $durationUnit' : 'مفتوح',
        'validity': valVal > 0 ? '$valVal $validityUnit' : 'مفتوح',
        'size': sizeVal > 0 ? '$sizeVal $sizeUnit' : 'مفتوح',
        'profile': profile,
        'bindMac': bindMac ? '1' : '0',
      };

      Navigator.push(context, MaterialPageRoute(
        builder: (_) => SingleCardViewScreen(card: cardData),
      ));
    } catch (e) {
      if (mounted) setState(() { busy = false; status = 'خطأ: $e'; });
    }
  }

  @override
  void dispose() {
    networkCtrl.dispose();
    codeLenCtrl.dispose();
    passLenCtrl.dispose();
    durationCtrl.dispose();
    validityCtrl.dispose();
    sizeCtrl.dispose();
    batchCtrl.dispose();
    prefixCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F5F0),
        appBar: AppBar(
          title: const Text('إنشاء كرت واحد', style: TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF6A4C93),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: ListView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).padding.bottom),
          children: [
            if (profiles.isEmpty)
              const Text('لا توجد باقات', style: TextStyle(color: Colors.red))
            else ...[
              TextField(
                controller: networkCtrl,
                decoration: const InputDecoration(labelText: 'اسم الشبكة', filled: true, fillColor: Colors.white),
                enabled: !busy,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: profile.isEmpty ? null : profile,
                decoration: const InputDecoration(labelText: 'الباقة', filled: true, fillColor: Colors.white),
                items: profiles.map((p) => DropdownMenuItem(value: p['name'], child: Text(p['name'] ?? ''))).toList(),
                onChanged: busy ? null : (v) => setState(() => profile = v ?? ''),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: TextField(controller: codeLenCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'طول الكود', filled: true, fillColor: Colors.white), enabled: !busy)),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: prefixCtrl, decoration: const InputDecoration(labelText: 'بادئة الكرت', filled: true, fillColor: Colors.white), enabled: !busy)),
              ]),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: passwordMode,
                decoration: const InputDecoration(labelText: 'كلمة المرور', filled: true, fillColor: Colors.white),
                items: const [
                  DropdownMenuItem(value: 'same', child: Text('نفس الكود')),
                  DropdownMenuItem(value: 'different', child: Text('عشوائية (مختلفة)')),
                  DropdownMenuItem(value: 'none', child: Text('بدون كلمة مرور')),
                ],
                onChanged: busy ? null : (v) => setState(() => passwordMode = v ?? 'same'),
              ),
              if (passwordMode == 'different') ...[
                const SizedBox(height: 8),
                TextField(controller: passLenCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'طول كلمة المرور', filled: true, fillColor: Colors.white), enabled: !busy),
              ],
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: TextField(controller: durationCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المدة (limit-uptime)', filled: true, fillColor: Colors.white), enabled: !busy)),
                const SizedBox(width: 8),
                Expanded(child: DropdownButtonFormField<String>(
                  value: durationUnit,
                  decoration: const InputDecoration(labelText: 'الوحدة', filled: true, fillColor: Colors.white),
                  items: const [DropdownMenuItem(value: 'h', child: Text('ساعة')), DropdownMenuItem(value: 'd', child: Text('يوم'))],
                  onChanged: busy ? null : (v) => setState(() => durationUnit = v ?? 'h'),
                )),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: TextField(controller: validityCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الصلاحية (exp - email)', filled: true, fillColor: Colors.white), enabled: !busy)),
                const SizedBox(width: 8),
                Expanded(child: DropdownButtonFormField<String>(
                  value: validityUnit,
                  decoration: const InputDecoration(labelText: 'وحدة الصلاحية', filled: true, fillColor: Colors.white),
                  items: const [DropdownMenuItem(value: 'h', child: Text('ساعة')), DropdownMenuItem(value: 'd', child: Text('يوم'))],
                  onChanged: busy ? null : (v) => setState(() => validityUnit = v ?? 'd'),
                )),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(child: TextField(controller: sizeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الحجم', filled: true, fillColor: Colors.white), enabled: !busy)),
                const SizedBox(width: 8),
                Expanded(child: DropdownButtonFormField<String>(
                  value: sizeUnit,
                  decoration: const InputDecoration(labelText: 'الوحدة', filled: true, fillColor: Colors.white),
                  items: const [DropdownMenuItem(value: 'G', child: Text('جيجا')), DropdownMenuItem(value: 'M', child: Text('ميجا'))],
                  onChanged: busy ? null : (v) => setState(() => sizeUnit = v ?? 'G'),
                )),
              ]),
              const SizedBox(height: 8),
              TextField(controller: batchCtrl, decoration: const InputDecoration(labelText: 'رقم الطبعة', filled: true, fillColor: Colors.white), enabled: !busy),
              const SizedBox(height: 10),
              GestureDetector(
                onTap: busy ? null : () => setState(() => bindMac = !bindMac),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: bindMac ? const Color(0xFFE8F5E9) : const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: bindMac ? const Color(0xFF2E9E5B) : const Color(0xFFE6B800),
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(bindMac ? Icons.lock : Icons.lock_open,
                              color: bindMac ? const Color(0xFF2E9E5B) : Colors.orange.shade800),
                          const SizedBox(width: 8),
                          Text(
                            bindMac ? 'ربط بأول ماك - مفعل (bind.vst)' : 'ربط بأول ماك - عدم الربط (nobind.vst)',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ],
                      ),
                      Container(
                        width: 28, height: 28,
                        decoration: BoxDecoration(
                          color: bindMac ? const Color(0xFF2E9E5B) : Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.grey.shade400),
                        ),
                        child: Icon(Icons.check, size: 18, color: bindMac ? Colors.white : Colors.transparent),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: busy ? null : _create,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2e9e5b),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 55),
                ),
                child: busy
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('إنشاء الكرت', style: TextStyle(fontSize: 18)),
              ),
              if (status.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Center(child: Text(status, style: const TextStyle(color: Colors.orange))),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
// ==========================================
// شاشة عرض الكرت الطولي + مشاركة كصورة
// ==========================================
class SingleCardViewScreen extends StatefulWidget {
  final Map<String, String> card;
  const SingleCardViewScreen({super.key, required this.card});
  @override
  State<SingleCardViewScreen> createState() => _SingleCardViewScreenState();
}

class _SingleCardViewScreenState extends State<SingleCardViewScreen> {
  bool busy = false;
  final GlobalKey _cardKey = GlobalKey();

  String get _code => widget.card['code'] ?? '';
  String get _password => widget.card['password'] ?? '';
  String get _network => widget.card['network'] ?? '';
  String get _duration => widget.card['duration'] ?? '';
  String get _size => widget.card['size'] ?? '';

  Future<void> _shareImage() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final boundary = _cardKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format:ui.ImageByteFormat.png);
      final bytes = byteData!.buffer.asUint8List();

      final dir = Directory.systemTemp;
      final file = File('${dir.path}/visatik_card_$_code.png');
      await file.writeAsBytes(bytes);

      final showPass = _password.isNotEmpty && _password != _code;
      final caption = showPass ? '$_code\n$_password' : _code;

      await Share.shareXFiles([XFile(file.path)], text: caption);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('فشل المشاركة: $e'), backgroundColor: Colors.red),
        );
      }
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _copyCode() async {
    await Clipboard.setData(ClipboardData(text: _code));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم نسخ الكود'), backgroundColor: Colors.green),
      );
    }
  }

  Future<void> _copyFullInfo() async {
    final showPass = _password.isNotEmpty && _password != _code;
    final text = StringBuffer()
      ..writeln('🌐 $_network')
      ..writeln('🔑 الكود: $_code');
    if (showPass) text.writeln('🔒 كلمة السر: $_password');
    text.writeln('⏱️ المدة: $_duration');
    text.writeln('📦 الحجم: $_size');
    await Clipboard.setData(ClipboardData(text: text.toString()));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تم نسخ كل التفاصيل'), backgroundColor: Colors.green),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final digits = _code.split('');

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF3F2F7),
        appBar: AppBar(
          title: const Text('الكرت', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          backgroundColor: const Color(0xFF6A4C93),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(context).padding.bottom),
          child: Column(
            children: [
              Center(
                child: RepaintBoundary(
                  key: _cardKey,
                  child: Container(
                    width: 190,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.grey.shade300, width: 1.5),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withOpacity(0.10), blurRadius: 12, offset: const Offset(0, 4)),
                      ],
                    ),
                    child: Column(
                      children: [
                        Text(
                          _network,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _size,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.black54,
                          ),
                        ),
                        const SizedBox(height: 14),
                        for (final d in digits)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 1),
                            child: Text(
                              d,
                              textDirection: TextDirection.ltr,
                              style: const TextStyle(
                                fontSize: 48,
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                                height: 1.1,
                              ),
                            ),
                          ),
                        const SizedBox(height: 10),
                        Container(height: 1.5, color: Colors.black87),
                        const SizedBox(height: 10),
                        Text(
                          _duration,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: busy ? null : _shareImage,
                icon: const Icon(Icons.share),
                label: const Text('مشاركة الكرت كصورة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF6A4C93),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 54),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _copyCode,
                icon: const Icon(Icons.copy),
                label: const Text('نسخ الكود فقط'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF6A4C93),
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _copyFullInfo,
                icon: const Icon(Icons.content_copy),
                label: const Text('نسخ كل التفاصيل'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF6A4C93),
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.arrow_back),
                label: const Text('العودة'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.black87,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
// ==========================================
// التفعيل عبر Cloudflare
// ==========================================
const String kActivationWorkerUrl = 'https://visatik-auth.ahmed-3919.workers.dev';
const Duration kActivationCacheDays = Duration(days: 1);

class ActivationService {
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'visatik_activation_token';
  static const _lastCheckKey = 'visatik_activation_last_check';
  static const _uniqueDeviceIdKey = 'visatik_unique_device_id';
  static const _platformChannel = MethodChannel('com.visatik/device_info');

  static String? _cachedDeviceId;

  static Future<String> getDeviceId() async {
    if (_cachedDeviceId != null && _cachedDeviceId!.isNotEmpty) {
      return _cachedDeviceId!;
    }
    try {
      String uniqueAndroidId = '';
      String model = 'DEV';

      try {
        final plugin = DeviceInfoPlugin();
        final android = await plugin.androidInfo;
        model = android.model.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
        if (model.length > 8) model = model.substring(0, 8);
      } catch (_) {}

      // جلب ANDROID_ID الحقيقي مباشرة من نظام أندرويد الأصلي
      try {
        final String? id = await _platformChannel.invokeMethod<String>('getAndroidId');
        if (id != null && id.isNotEmpty) {
          uniqueAndroidId = id.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '').toUpperCase();
        }
      } catch (_) {}

      // Fallback نادر جداً
      if (uniqueAndroidId.isEmpty) {
        final savedId = await _storage.read(key: _uniqueDeviceIdKey);
        if (savedId != null && savedId.isNotEmpty) {
          _cachedDeviceId = savedId;
          return savedId;
        }
        final rand = Random.secure();
        uniqueAndroidId = List.generate(8, (_) => rand.nextInt(16).toRadixString(16)).join().toUpperCase();
      }

      final newId = '$model-$uniqueAndroidId';
      await _storage.write(key: _uniqueDeviceIdKey, value: newId);
      _cachedDeviceId = newId;
      return newId;
    } catch (_) {
      return 'unknown-device';
    }
  }

  static Future<Map<String, dynamic>> activate() async {
    final deviceId = await getDeviceId();
    try {
      final resp = await http
          .post(
            Uri.parse('$kActivationWorkerUrl/activate'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'deviceId': deviceId, 'version': '1.0.0'}),
          )
          .timeout(const Duration(seconds: 15));
      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        if (data['allowed'] == true) {
          await _storage.write(key: _tokenKey, value: deviceId);
          await _storage.write(
            key: _lastCheckKey,
            value: DateTime.now().millisecondsSinceEpoch.toString(),
          );
        } else {
          await _storage.delete(key: _tokenKey);
        }
        return data;
      }
      return {'allowed': false, 'reason': 'server_error_${resp.statusCode}'};
    } catch (e) {
      return {'allowed': false, 'reason': 'network_error', 'message': '$e'};
    }
  }

  static Future<bool> isActivatedLocally() async {
    try {
      final token = await _storage.read(key: _tokenKey);
      if (token == null || token.isEmpty) return false;

      final currentId = await getDeviceId();
      if (token != currentId) return false;

      final lastStr = await _storage.read(key: _lastCheckKey);
      if (lastStr == null) return false;
      final last = int.tryParse(lastStr) ?? 0;
      final age = DateTime.now().millisecondsSinceEpoch - last;

      return age >= 0 && age < kActivationCacheDays.inMilliseconds;
    } catch (_) {
      return false;
    }
  }
}

class ActivationGate extends StatefulWidget {
  const ActivationGate({super.key});
  @override
  State<ActivationGate> createState() => _ActivationGateState();
}

class _ActivationGateState extends State<ActivationGate> {
  bool _checking = true;
  bool _activated = false;
  String? _denialReason;

  @override
  void initState() {
    super.initState();
    _checkActivation();
  }

  Future<void> _checkActivation() async {
    setState(() {
      _checking = true;
      _denialReason = null;
    });
    final local = await ActivationService.isActivatedLocally();
    if (local) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _activated = true;
      });
      return;
    }
    final result = await ActivationService.activate();
    if (!mounted) return;
    setState(() {
      _checking = false;
      _activated = result['allowed'] == true;
      _denialReason = result['reason']?.toString();
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checking) {
      return const Scaffold(
        backgroundColor: Color(0xFFF5F5F0),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text('جاري التحقق من التفعيل...',
                  style: TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ),
      );
    }
    if (_activated) return const LoginScreen();
    return ActivationScreen(reason: _denialReason, onRetry: _checkActivation);
  }
}

class ActivationScreen extends StatefulWidget {
  final String? reason;
  final VoidCallback onRetry;
  const ActivationScreen({super.key, this.reason, required this.onRetry});
  @override
  State<ActivationScreen> createState() => _ActivationScreenState();
}

class _ActivationScreenState extends State<ActivationScreen> {
  String _deviceId = '...';

  @override
  void initState() {
    super.initState();
    ActivationService.getDeviceId().then((id) {
      if (mounted) setState(() => _deviceId = id);
    });
  }

  String _reasonLabel(String? reason) {
    switch (reason) {
      case 'not_registered':
        return 'هذا الجهاز غير مسجّل — أرسل المعرّف للمطوّر للتفعيل';
      case 'expired':
        return 'انتهت مدة الاشتراك — تواصل مع المطوّر للتجديد';
      case 'inactive':
        return 'الحساب معطّل';
      case 'missing_device_id':
        return 'خطأ في قراءة معرّف الجهاز';
      case 'network_error':
        return 'لا يوجد إنترنت — تحقق من الاتصال ثم أعد المحاولة';
      default:
        return reason ?? 'التفعيل مطلوب';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F5F0),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 20),
              const Icon(Icons.lock, size: 72, color: Color(0xFF6A4C93)),
              const SizedBox(height: 16),
              const Text('التفعيل مطلوب',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87)),
              const SizedBox(height: 8),
              Text(
                _reasonLabel(widget.reason),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('معرّف الجهاز (Device ID):',
                        style: TextStyle(fontSize: 13, color: Colors.black54)),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F5F0),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SelectableText(
                        _deviceId,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          fontFamily: 'monospace',
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        icon: const Icon(Icons.copy),
                        label: const Text('نسخ المعرّف'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6A4C93),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () async {
                          await Clipboard.setData(ClipboardData(text: _deviceId));
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('تم نسخ المعرّف')),
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'أرسل المعرّف أعلاه للمطوّر لتفعيل الجهاز، ثم اضغط إعادة المحاولة.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.refresh),
                  label: const Text('إعادة المحاولة',
                      style: TextStyle(fontSize: 16)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2E9E5B),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: widget.onRetry,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ==========================================
// عدّاد رقم الطبعة (لكل راوتر)
// ==========================================
class BatchCounterService {
  static Future<int> nextBatch(String routerKey) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'batch_counter_$routerKey';
    final stored = prefs.getInt(key);
    if (stored != null) return stored + 1;
    final maxB = await _readMaxFromRouter();
    await prefs.setInt(key, maxB);
    return maxB + 1;
  }

  static Future<void> setUsedBatch(String routerKey, int used) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('batch_counter_$routerKey', used);
  }

  static Future<int> _readMaxFromRouter() async {
    try {
      final users = await MtApi.instance.getUsers();
      int maxB = 0;
      final reg = RegExp(r'B:(\d+)');
      for (final u in users) {
        final c = u['comment'] ?? '';
        final m = reg.firstMatch(c);
        if (m != null) {
          final n = int.tryParse(m.group(1)!) ?? 0;
          if (n > maxB) maxB = n;
        }
      }
      return maxB;
    } catch (_) {
      return 0;
    }
  }
}
// =====================================================
// يوزر مانيجر كامل: قائمة + باقات/مشتركين + كارت واحد
// + طباعة متقدمة + مسح جلسات منتهية سريع
// =====================================================

// ---------- 1) قائمة يوزر مانيجر ----------
class UserManagerScreen extends StatefulWidget {
  const UserManagerScreen({super.key});
  @override State<UserManagerScreen> createState() => _UserManagerScreenState();
}

class _UserManagerScreenState extends State<UserManagerScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<Map<String, String>> umProfiles = [], umUsers = [];
  bool loadingProfiles = true, loadingUsers = true;
  String errorProfiles = '', errorUsers = '', search = '';

  // ===== حالة التحديد والإجراءات الجماعية =====
  Set<String> selectedUserIds = {};
  bool isProcessing = false;
  String processMessage = '';

  @override void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() { if (mounted) setState(() {}); });
    _loadSequential();
  }
  @override void dispose() { _tabController.dispose(); super.dispose(); }

  Future<void> _loadSequential() async {
    selectedUserIds.clear();
    await _loadProfiles();
    await _loadUsers();
  }

  Future<void> _loadProfiles() async {
    setState(() { loadingProfiles = true; errorProfiles = ''; });
    try {
      final d = await MtApi.instance.getUMProfiles();
      if (mounted) setState(() { umProfiles = d; loadingProfiles = false; });
    } catch (e) { if (mounted) setState(() { errorProfiles = '$e'; loadingProfiles = false; }); }
  }

  Future<void> _loadUsers() async {
    setState(() { loadingUsers = true; errorUsers = ''; });
    try {
      final d = await MtApi.instance.getUMUsers();
      if (mounted) setState(() { umUsers = d; loadingUsers = false; });
    } catch (e) { if (mounted) setState(() { errorUsers = '$e'; loadingUsers = false; }); }
  }

  List<Map<String, String>> get filteredProfiles => search.isEmpty ? umProfiles
      : umProfiles.where((p) => (p['name'] ?? '').toLowerCase().contains(search.toLowerCase())).toList();

  List<Map<String, String>> get filteredUsers => search.isEmpty ? umUsers
      : umUsers.where((u) => '${u['username'] ?? u['name'] ?? ''} ${u['comment'] ?? ''}'
          .toLowerCase().contains(search.toLowerCase())).toList();

  void _msg(String t) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t)));
  }

  Future<bool> _confirm(String title, String body) async {
    return await showDialog<bool>(
      context: context,
      builder: (_) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(
        title: Text(title), content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
              child: const Text('أيوا')),
        ],
      )),
    ) ?? false;
  }

  // ===== التحديد الجماعي =====
  void _toggleUserSelection(String? id) {
    if (id == null || id.isEmpty) return;
    setState(() {
      if (selectedUserIds.contains(id)) selectedUserIds.remove(id);
      else selectedUserIds.add(id);
    });
  }

  bool _isAllVisibleSelected() {
    final list = filteredUsers;
    if (list.isEmpty) return false;
    final ids = list.map((u) => u['.id'] ?? '').where((e) => e.isNotEmpty).toSet();
    return ids.isNotEmpty && selectedUserIds.containsAll(ids);
  }

  void _toggleSelectAll() {
    final list = filteredUsers;
    final ids = list.map((u) => u['.id'] ?? '').where((e) => e.isNotEmpty).toSet();
    setState(() {
      if (_isAllVisibleSelected()) {
        selectedUserIds.removeAll(ids);
      } else {
        selectedUserIds.addAll(ids);
      }
    });
  }

  // ===== تنفيذ الإجراء الجماعي =====
  Future<void> _executeBulkAction(String action, List<String> ids) async {
    if (ids.isEmpty) return;
    if (action == 'delete') {
      if (!await _confirm('حذف متعدد', 'تحذف ${ids.length} مستخدم من يوزر مانيجر؟')) return;
    }
    setState(() {
      isProcessing = true;
      processMessage = 'جاري تنفيذ العملية...';
    });

    int completed = 0;
    int failed = 0;
    final total = ids.length;

    for (final id in ids) {
      try {
        if (action == 'delete') {
          await MtApi.instance.removeUMUser(id);
        } else if (action == 'disable') {
          await MtApi.instance.setUMUserDisabled(id, true);
        } else if (action == 'enable') {
          await MtApi.instance.setUMUserDisabled(id, false);
        }
        completed++;
      } catch (_) {
        failed++;
      }
      if (mounted && (completed + failed) % 5 == 0) {
        setState(() => processMessage = 'تمت $completed من $total...');
      }
      await Future.delayed(const Duration(milliseconds: 50));
    }

    if (mounted) {
      setState(() {
        isProcessing = false;
        selectedUserIds.clear();
      });
      _msg('النتيجة: تم $completed، فشل $failed');
      await _loadUsers();
    }
  }

  // ===== حوارات الباقة والمستخدم (كما هي) =====
  Future<void> _profileDialog([Map<String, String>? p]) async {
    final name = TextEditingController(text: p?['name'] ?? '');
    final validity = TextEditingController(text: p?['validity'] ?? '');
    final price = TextEditingController(text: p?['price'] ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(
        title: Text(p == null ? 'إضافة باقة' : 'تعديل باقة'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, enabled: p == null,
              decoration: const InputDecoration(labelText: 'اسم الباقة')),
          TextField(controller: validity,
              decoration: const InputDecoration(labelText: 'الصلاحية مثال 1d أو 7d أو 30d')),
          TextField(controller: price, keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'السعر')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('حفظ')),
        ],
      )),
    );
    if (ok != true) return;
    try {
      if (p == null) {
        await MtApi.instance.addUMProfile(name.text.trim(), validity.text.trim(), price.text.trim());
        _msg('اتضافت الباقة');
      } else {
        await MtApi.instance.setUMProfile(p['.id'] ?? '', validity.text.trim(), price.text.trim());
        _msg('اتعدلت الباقة');
      }
      await _loadProfiles();
    } catch (e) { _msg('فشل: $e'); }
  }

  Future<void> _userDialog(Map<String, String> u) async {
    final pass = TextEditingController(text: u['password'] ?? '');
    final comment = TextEditingController(text: u['comment'] ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => Directionality(textDirection: TextDirection.rtl, child: AlertDialog(
        title: Text('تعديل ${u['username'] ?? u['name'] ?? ''}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: pass, decoration: const InputDecoration(labelText: 'كلمة السر')),
          TextField(controller: comment, decoration: const InputDecoration(labelText: 'ملاحظات')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('حفظ')),
        ],
      )),
    );
    if (ok != true) return;
    try {
      await MtApi.instance.setUMUser(u['.id'] ?? '', pass.text.trim(), comment.text.trim());
      _msg('اتعدل المشترك');
      await _loadUsers();
    } catch (e) { _msg('فشل: $e'); }
  }

  @override Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F5F0),
        appBar: AppBar(
          title: const Text('الباقات والمشتركين', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          backgroundColor: const Color(0xFF6A4C93),
          iconTheme: const IconThemeData(color: Colors.white),
          actions: [IconButton(icon: const Icon(Icons.refresh, color: Colors.white), onPressed: isProcessing ? null : _loadSequential)],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(110),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: TextField(
                  onChanged: (v) => setState(() => search = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'ابحث عن مشترك أو باقة...', prefixIcon: const Icon(Icons.search),
                    filled: true, fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
              ),
              TabBar(controller: _tabController, indicatorColor: Colors.white,
                  labelColor: Colors.white, unselectedLabelColor: Colors.white70,
                  tabs: [
                    Tab(text: 'الباقات (${filteredProfiles.length})'),
                    Tab(text: 'المشتركين (${filteredUsers.length})'),
                  ]),
            ]),
          ),
        ),
        floatingActionButton: _tabController.index == 0 && !isProcessing
            ? FloatingActionButton(
                onPressed: () => _profileDialog(),
                backgroundColor: const Color(0xFF6A4C93),
                child: const Icon(Icons.add, color: Colors.white),
              )
            : null,
        bottomNavigationBar: _tabController.index == 1 && selectedUserIds.isNotEmpty && !isProcessing
            ? BottomAppBar(
                color: Colors.white,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text('تم تحديد ${selectedUserIds.length}',
                          style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      tooltip: 'حذف المحدد',
                      onPressed: () => _executeBulkAction('delete', selectedUserIds.toList()),
                    ),
                    IconButton(
                      icon: const Icon(Icons.block, color: Colors.orange),
                      tooltip: 'تعطيل المحدد',
                      onPressed: () => _executeBulkAction('disable', selectedUserIds.toList()),
                    ),
                    IconButton(
                      icon: const Icon(Icons.check_circle, color: Colors.green),
                      tooltip: 'تفعيل المحدد',
                      onPressed: () => _executeBulkAction('enable', selectedUserIds.toList()),
                    ),
                  ],
                ),
              )
            : null,
        body: isProcessing
            ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 20),
                Text(processMessage, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ]))
            : TabBarView(controller: _tabController, children: [_profilesTab(), _usersTab()]),
      ),
    );
  }

  Widget _profilesTab() {
    if (loadingProfiles) return const Center(child: CircularProgressIndicator());
    if (errorProfiles.isNotEmpty) return Center(child: Text('فشل الباقات: $errorProfiles'));
    final list = filteredProfiles;
    if (list.isEmpty) return const Center(child: Text('لا توجد باقات، دوس + للإضافة'));
    return RefreshIndicator(onRefresh: _loadProfiles, child: ListView.builder(
      padding: const EdgeInsets.all(8), itemCount: list.length,
      itemBuilder: (_, i) {
        final p = list[i];
        return Card(color: Colors.white, margin: const EdgeInsets.only(bottom: 8),
          child: Padding(padding: const EdgeInsets.all(12), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const Icon(Icons.card_membership, color: Color(0xFF6A4C93), size: 22),
                const SizedBox(width: 8),
                Expanded(child: Text(p['name'] ?? 'بدون اسم',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'edit') await _profileDialog(p);
                    if (v == 'delete' && await _confirm('حذف باقة', 'تحذف ${p['name']}؟')) {
                      try {
                        await MtApi.instance.removeUMProfile(p['.id'] ?? '');
                        _msg('اتحذفت الباقة'); await _loadProfiles();
                      } catch (e) { _msg('فشل الحذف: $e'); }
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('✏️ تعديل')),
                    PopupMenuItem(value: 'delete', child: Text('🗑️ حذف')),
                  ],
                ),
              ]),
              const Divider(height: 16),
              _row('الصلاحية', p['validity'] ?? '—'),
              _row('السعر', p['price'] ?? '—'),
            ])));
      },
    ));
  }

  Widget _usersTab() {
    if (loadingUsers) return const Center(child: Column(mainAxisAlignment: MainAxisAlignment.center,
        children: [CircularProgressIndicator(), SizedBox(height: 12), Text('جاري جلب المشتركين...')]));
    if (errorUsers.isNotEmpty) return Center(child: Text('فشل المشتركين: $errorUsers'));
    final list = filteredUsers;
    if (list.isEmpty) return const Center(child: Text('لا يوجد مشتركين'));

    return Column(children: [
      // ===== تحديد الكل =====
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.0),
        child: CheckboxListTile(
          title: const Text('تحديد الكل (الظاهر فقط)', style: TextStyle(color: Colors.black87)),
          value: _isAllVisibleSelected(),
          onChanged: (_) => _toggleSelectAll(),
          controlAffinity: ListTileControlAffinity.leading,
          dense: true,
        ),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _loadUsers,
          child: ListView.builder(
            padding: const EdgeInsets.all(8), itemCount: list.length,
            itemBuilder: (_, i) {
              final u = list[i];
              final disabled = (u['disabled'] ?? 'no') == 'yes';
              final id = u['.id'] ?? '';
              final isSelected = selectedUserIds.contains(id);
              return Card(
                color: Colors.white,
                margin: const EdgeInsets.only(bottom: 8),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: isSelected ? const Color(0xFF6A4C93) : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: Padding(padding: const EdgeInsets.all(12), child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Checkbox(
                        value: isSelected,
                        onChanged: (_) => _toggleUserSelection(id),
                      ),
                      Icon(Icons.person, color: disabled ? Colors.red : const Color(0xFF6A4C93), size: 22),
                      const SizedBox(width: 8),
                      Expanded(child: Text(u['username'] ?? u['name'] ?? 'بدون اسم',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold,
                              color: disabled ? Colors.red : Colors.black))),
                      if (disabled)
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Text('معطل', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                        ),
                      PopupMenuButton<String>(
                        onSelected: (v) async {
                          try {
                            if (v == 'edit') await _userDialog(u);
                            if (v == 'toggle') {
                              await MtApi.instance.setUMUserDisabled(id, !disabled);
                              _msg(disabled ? 'اتفعّل' : 'اتعطّل');
                              await _loadUsers();
                            }
                            if (v == 'delete' && await _confirm('حذف مشترك', 'تحذف ${u['username'] ?? u['name']}؟')) {
                              await MtApi.instance.removeUMUser(id);
                              _msg('اتحذف المشترك');
                              await _loadUsers();
                            }
                          } catch (e) { _msg('فشل: $e'); }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'edit', child: Text('✏️ تعديل')),
                          PopupMenuItem(value: 'toggle', child: Text(disabled ? '✅ تفعيل' : '⛔ تعطيل')),
                          const PopupMenuItem(value: 'delete', child: Text('🗑️ حذف')),
                        ],
                      ),
                    ]),
                    const Divider(height: 16),
                    _row('كلمة السر', u['password'] ?? '—'),
                    if ((u['comment'] ?? '').isNotEmpty) _row('ملاحظات', u['comment']!),
                  ])));
            },
          ),
        ),
      ),
    ]);
  }
}
// ==========================================
// شاشة الطباعة المتقدمة — User Manager
// ==========================================
class UmAdvancedPrintScreen extends StatefulWidget {
  const UmAdvancedPrintScreen({super.key});
  @override
  State<UmAdvancedPrintScreen> createState() => _UmAdvancedPrintScreenState();
}

class _UmAdvancedPrintScreenState extends State<UmAdvancedPrintScreen> {
  final networkCtrl = TextEditingController(text: 'VISATIK NET');
  final countCtrl = TextEditingController(text: '10');
  final codeLenCtrl = TextEditingController(text: '8');
  final passLenCtrl = TextEditingController(text: '6');
  final prefixCtrl = TextEditingController(text: '');
  final noteCtrl = TextEditingController(text: '');
  final colsCtrl = TextEditingController(text: '4');
  final rowsCtrl = TextEditingController(text: '10');

  String profileName = '';
  String codeMode = 'numbers';
  String passwordMode = 'same';
  int _currentBatch = 1;

  String selectedTemplateType = 'builtin';
  int selectedBuiltinIndex = 0;
  int selectedCustomSlot = -1;
  List<String?> customTemplatePaths = List<String?>.filled(12, null);

  final List<BuiltInTemplate> builtInTemplates = const [
    BuiltInTemplate(id: 't1', name: 'أبيض وردي نضيف', c1: Color(0xFFFFFFFF), c2: Color(0xFFF6ECF9), border: Color(0xFF6A4C93), pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF6ECF9), pdfBorder: PdfColor.fromInt(0xFF6A4C93)),
    BuiltInTemplate(id: 't2', name: 'ملكي بنفسجي ذهبي', c1: Color(0xFFF3E5F5), c2: Color(0xFFFFF8E1), border: Color(0xFFD4AF37), pdfC1: PdfColor.fromInt(0xFFF3E5F5), pdfC2: PdfColor.fromInt(0xFFFFF8E1), pdfBorder: PdfColor.fromInt(0xFFD4AF37)),
    BuiltInTemplate(id: 't3', name: 'أخضر زمردي فاتح', c1: Color(0xFFE8F5E9), c2: Color(0xFFFFFFFF), border: Color(0xFF2E9E5B), pdfC1: PdfColor.fromInt(0xFFE8F5E9), pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFF2E9E5B)),
    BuiltInTemplate(id: 't4', name: 'أزرق سماوي صافي', c1: Color(0xFFE3F2FD), c2: Color(0xFFFFFFFF), border: Color(0xFF1565C0), pdfC1: PdfColor.fromInt(0xFFE3F2FD), pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFF1565C0)),
    BuiltInTemplate(id: 't5', name: 'ذهبي فاخر', c1: Color(0xFFFFFDE7), c2: Color(0xFFFFECB3), border: Color(0xFFB7950B), pdfC1: PdfColor.fromInt(0xFFFFFDE7), pdfC2: PdfColor.fromInt(0xFFFFECB3), pdfBorder: PdfColor.fromInt(0xFFB7950B)),
    BuiltInTemplate(id: 't6', name: 'فيروزي حديث', c1: Color(0xFFE0F7FA), c2: Color(0xFFF1F8E9), border: Color(0xFF00838F), pdfC1: PdfColor.fromInt(0xFFE0F7FA), pdfC2: PdfColor.fromInt(0xFFF1F8E9), pdfBorder: PdfColor.fromInt(0xFF00838F)),
    BuiltInTemplate(id: 't7', name: 'برتقالي دافئ', c1: Color(0xFFFFF3E0), c2: Color(0xFFFFFFFF), border: Color(0xFFEF6C00), pdfC1: PdfColor.fromInt(0xFFFFF3E0), pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFFEF6C00)),
    BuiltInTemplate(id: 't8', name: 'كلاسيك أبيض سادة', c1: Color(0xFFFFFFFF), c2: Color(0xFFF8F9FA), border: Color(0xFF424242), pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF8F9FA), pdfBorder: PdfColor.fromInt(0xFF424242)),
    BuiltInTemplate(id: 't9', name: '2 GB', c1: Color(0xFFFFFFFF), c2: Color(0xFFF5F9FF), border: Color(0xFF1565C0), pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF5F9FF), pdfBorder: PdfColor.fromInt(0xFF1565C0), assetPath: 'assets/templates/tpl_1.png'),
    BuiltInTemplate(id: 't10', name: '10 GB', c1: Color(0xFFFFFFFF), c2: Color(0xFFF5F9FF), border: Color(0xFF1565C0), pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF5F9FF), pdfBorder: PdfColor.fromInt(0xFF1565C0), assetPath: 'assets/templates/tpl_2.png'),
    BuiltInTemplate(id: 't11', name: '30 GB', c1: Color(0xFFFFFFFF), c2: Color(0xFFF5F9FF), border: Color(0xFF1565C0), pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF5F9FF), pdfBorder: PdfColor.fromInt(0xFF1565C0), assetPath: 'assets/templates/tpl_3.png'),
    BuiltInTemplate(id: 't12', name: '1 GB', c1: Color(0xFFFFFFFF), c2: Color(0xFFF5F9FF), border: Color(0xFF1565C0), pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF5F9FF), pdfBorder: PdfColor.fromInt(0xFF1565C0), assetPath: 'assets/templates/tpl_4.png'),
    BuiltInTemplate(id: 't13', name: 'سهم أزرق', c1: Color(0xFFFFFFFF), c2: Color(0xFFF5F9FF), border: Color(0xFF1565C0), pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF5F9FF), pdfBorder: PdfColor.fromInt(0xFF1565C0), assetPath: 'assets/templates/tpl_5.png'),
    BuiltInTemplate(id: 't14', name: 'سهم يمين', c1: Color(0xFFFFFFFF), c2: Color(0xFFF5F9FF), border: Color(0xFF1565C0), pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF5F9FF), pdfBorder: PdfColor.fromInt(0xFF1565C0), assetPath: 'assets/templates/tpl_6.png'),
    BuiltInTemplate(id: 't15', name: 'WiFi يسار', c1: Color(0xFFFFFFFF), c2: Color(0xFFFFFFFF), border: Color(0xFF424242), pdfC1: PdfColors.white, pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFF424242), assetPath: 'assets/templates/tpl_7.png'),
    BuiltInTemplate(id: 't16', name: 'WiFi موجة', c1: Color(0xFFFFFFFF), c2: Color(0xFFFFFFFF), border: Color(0xFF212121), pdfC1: PdfColors.white, pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFF212121), assetPath: 'assets/templates/tpl_8.png'),
    BuiltInTemplate(id: 't17', name: 'إطار أزرق', c1: Color(0xFFFFFFFF), c2: Color(0xFFF5F9FF), border: Color(0xFF1565C0), pdfC1: PdfColors.white, pdfC2: PdfColor.fromInt(0xFFF5F9FF), pdfBorder: PdfColor.fromInt(0xFF1565C0), assetPath: 'assets/templates/tpl_9.png'),
    BuiltInTemplate(id: 't18', name: 'WiFi يمين', c1: Color(0xFFFFFFFF), c2: Color(0xFFFFFFFF), border: Color(0xFF424242), pdfC1: PdfColors.white, pdfC2: PdfColors.white, pdfBorder: PdfColor.fromInt(0xFF424242), assetPath: 'assets/templates/tpl_10.png'),
  ];

  bool loading = true;
  bool generating = false;
  String status = '';
  int completed = 0;
  int total = 0;
  List<Map<String, String>> profiles = [];

  double nameX = 0.28, nameY = 0.08;
  double userX = 0.25, userY = 0.36;
  double passX = 0.28, passY = 0.50;
  double profileX = 0.10, profileY = 0.60;
  double validityX = 0.10, validityY = 0.70;
  double uptimeX = 0.55, uptimeY = 0.70;
  double transferX = 0.10, transferY = 0.80;
  double priceX = 0.55, priceY = 0.80;
  double noteX = 0.05, noteY = 0.92;

  bool showName = true;
  bool showUser = true;
  bool showPass = true;
  bool showProfile = true;
  bool showValidity = true;
  bool showUptime = true;
  bool showTransfer = true;
  bool showPrice = true;
  bool showNote = true;

  String selectedElement = 'user';

  Map<String, double> fontSizes = {
    'name': 13.0, 'user': 16.0, 'pass': 11.0,
    'profile': 11.0, 'validity': 10.0, 'uptime': 10.0,
    'transfer': 10.0, 'price': 11.0, 'note': 9.0,
  };

  Map<String, Color> fontColors = {
    'name': const Color(0xFF6A4C93),
    'user': Colors.black,
    'pass': Colors.red.shade800,
    'profile': Colors.black87,
    'validity': Colors.black87,
    'uptime': Colors.green.shade900,
    'transfer': Colors.blue.shade800,
    'price': Colors.deepOrange,
    'note': Colors.black54,
  };

  double previewW = 0, previewH = 0;

  static const _prefTplType = 'um_tpl_type';
  static const _prefBuiltinIdx = 'um_builtin_idx';
  static const _prefCustomSlot = 'um_custom_slot';
  static const _stateKey = 'um_advanced_state_v1';

  @override
  void initState() { super.initState(); _initAll(); }

  Future<void> _initAll() async {
    await _loadSavedTemplates();
    await _loadProfiles();
    await _loadState();
    await _loadNextBatch();
  }

  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_stateKey);
      if (raw == null) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        nameX = (data['nameX'] as num?)?.toDouble() ?? nameX;
        nameY = (data['nameY'] as num?)?.toDouble() ?? nameY;
        userX = (data['userX'] as num?)?.toDouble() ?? userX;
        userY = (data['userY'] as num?)?.toDouble() ?? userY;
        passX = (data['passX'] as num?)?.toDouble() ?? passX;
        passY = (data['passY'] as num?)?.toDouble() ?? passY;
        profileX = (data['profileX'] as num?)?.toDouble() ?? profileX;
        profileY = (data['profileY'] as num?)?.toDouble() ?? profileY;
        validityX = (data['validityX'] as num?)?.toDouble() ?? validityX;
        validityY = (data['validityY'] as num?)?.toDouble() ?? validityY;
        uptimeX = (data['uptimeX'] as num?)?.toDouble() ?? uptimeX;
        uptimeY = (data['uptimeY'] as num?)?.toDouble() ?? uptimeY;
        transferX = (data['transferX'] as num?)?.toDouble() ?? transferX;
        transferY = (data['transferY'] as num?)?.toDouble() ?? transferY;
        priceX = (data['priceX'] as num?)?.toDouble() ?? priceX;
        priceY = (data['priceY'] as num?)?.toDouble() ?? priceY;
        noteX = (data['noteX'] as num?)?.toDouble() ?? noteX;
        noteY = (data['noteY'] as num?)?.toDouble() ?? noteY;
        showName = (data['showName'] as bool?) ?? showName;
        showUser = (data['showUser'] as bool?) ?? showUser;
        showPass = (data['showPass'] as bool?) ?? showPass;
        showProfile = (data['showProfile'] as bool?) ?? showProfile;
        showValidity = (data['showValidity'] as bool?) ?? showValidity;
        showUptime = (data['showUptime'] as bool?) ?? showUptime;
        showTransfer = (data['showTransfer'] as bool?) ?? showTransfer;
        showPrice = (data['showPrice'] as bool?) ?? showPrice;
        showNote = (data['showNote'] as bool?) ?? showNote;
        selectedElement = (data['selectedElement'] ?? selectedElement).toString();
        if (data['fontSizes'] is Map) {
          final fs = data['fontSizes'] as Map;
          for (final e in fs.entries) {
            final k = e.key.toString();
            if (fontSizes.containsKey(k)) fontSizes[k] = (e.value as num).toDouble();
          }
        }
        if (data['fontColors'] is Map) {
          final fc = data['fontColors'] as Map;
          for (final e in fc.entries) {
            final k = e.key.toString();
            if (fontColors.containsKey(k)) fontColors[k] = Color((e.value as num).toInt());
          }
        }
        if (data['network'] != null) networkCtrl.text = data['network'].toString();
        if (data['count'] != null) countCtrl.text = data['count'].toString();
        if (data['codeLen'] != null) codeLenCtrl.text = data['codeLen'].toString();
        if (data['passLen'] != null) passLenCtrl.text = data['passLen'].toString();
        if (data['prefix'] != null) prefixCtrl.text = data['prefix'].toString();
        if (data['cols'] != null) colsCtrl.text = data['cols'].toString();
        if (data['rows'] != null) rowsCtrl.text = data['rows'].toString();
        if (data['profileName'] != null) {
          final saved = data['profileName'].toString();
          if (profiles.any((p) => p['name'] == saved)) profileName = saved;
        }
        if (data['codeMode'] != null) codeMode = data['codeMode'].toString();
        if (data['passwordMode'] != null) passwordMode = data['passwordMode'].toString();
      });
    } catch (_) {}
  }

  Future<void> _saveState() async {
    final colorMap = <String, int>{};
    fontColors.forEach((k, v) => colorMap[k] = v.value);
    final data = <String, dynamic>{
      'nameX': nameX, 'nameY': nameY,
      'userX': userX, 'userY': userY,
      'passX': passX, 'passY': passY,
      'profileX': profileX, 'profileY': profileY,
      'validityX': validityX, 'validityY': validityY,
      'uptimeX': uptimeX, 'uptimeY': uptimeY,
      'transferX': transferX, 'transferY': transferY,
      'priceX': priceX, 'priceY': priceY,
      'noteX': noteX, 'noteY': noteY,
      'showName': showName, 'showUser': showUser, 'showPass': showPass,
      'showProfile': showProfile, 'showValidity': showValidity,
      'showUptime': showUptime, 'showTransfer': showTransfer,
      'showPrice': showPrice, 'showNote': showNote,
      'selectedElement': selectedElement,
      'fontSizes': fontSizes,
      'fontColors': colorMap,
      'network': networkCtrl.text,
      'count': countCtrl.text,
      'codeLen': codeLenCtrl.text,
      'passLen': passLenCtrl.text,
      'prefix': prefixCtrl.text,
      'cols': colsCtrl.text,
      'rows': rowsCtrl.text,
      'profileName': profileName,
      'codeMode': codeMode,
      'passwordMode': passwordMode,
    };
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_stateKey, jsonEncode(data));
    } catch (_) {}
  }

  Future<void> _loadSavedTemplates() async {
    final prefs = await SharedPreferences.getInstance();
    final savedList = prefs.getStringList('custom_template_slots');
    if (savedList != null && savedList.length == 12) {
      for (int i = 0; i < 12; i++) {
        final p = savedList[i];
        if (p.isNotEmpty && File(p).existsSync()) customTemplatePaths[i] = p;
      }
    }
    final tType = prefs.getString(_prefTplType) ?? 'builtin';
    final bIdx = prefs.getInt(_prefBuiltinIdx) ?? 0;
    final cSlot = prefs.getInt(_prefCustomSlot) ?? -1;
    if (mounted) {
      setState(() {
        selectedTemplateType = tType;
        selectedBuiltinIndex = bIdx.clamp(0, builtInTemplates.length - 1);
        selectedCustomSlot = cSlot;
      });
    }
  }

  Future<void> _saveTemplateSelection() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefTplType, selectedTemplateType);
    await prefs.setInt(_prefBuiltinIdx, selectedBuiltinIndex);
    await prefs.setInt(_prefCustomSlot, selectedCustomSlot);
  }

  Future<void> _loadProfiles() async {
    try {
      final p = await MtApi.instance.getUMProfilesWithLimitations();
      if (mounted) {
        setState(() {
          profiles = p;
          if (p.isNotEmpty) profileName = p.first['name'] ?? '';
          loading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() { loading = false; status = 'فشل: $e'; });
    }
  }

  Future<void> _loadNextBatch() async {
    try {
      final routerKey = MtApi.instance.lastHost ?? 'unknown';
      final next = await UmBatchCounterService.nextBatch(routerKey);
      if (mounted) {
        setState(() {
          _currentBatch = next;
          final today = DateTime.now();
          final dateStr = '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
          noteCtrl.text = 'B:$next $dateStr';
        });
      }
    } catch (_) {}
  }

  int _effectiveBatch() {
    final m = RegExp(r'B:(\d+)').firstMatch(noteCtrl.text);
    return m != null ? (int.tryParse(m.group(1)!) ?? _currentBatch) : _currentBatch;
  }

  String _randomPass(int len) {
    const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
    final rnd = Random.secure();
    return List.generate(len, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  PdfColor _toPdfColor(Color c) {
    if (c == Colors.blue.shade800) return PdfColors.blue800;
    if (c == Colors.red.shade800) return PdfColors.red800;
    if (c == Colors.green.shade900 || c == Colors.green.shade800) return PdfColors.green900;
    if (c == const Color(0xFF6A4C93)) return PdfColors.purple800;
    if (c == Colors.deepOrange) return PdfColors.orange900;
    if (c == Colors.black54) return PdfColors.grey700;
    return PdfColors.black;
  }

  String _elementTitle(String key) {
    switch (key) {
      case 'name': return 'اسم الشبكة';
      case 'user': return 'اسم المستخدم';
      case 'pass': return 'كلمة السر';
      case 'profile': return 'اسم الباقة';
      case 'validity': return 'الصلاحية';
      case 'uptime': return 'الزمن';
      case 'transfer': return 'الحجم';
      case 'price': return 'السعر';
      case 'note': return 'ملاحظة';
      default: return '';
    }
  }

  Map<String, String>? get _selectedProfileObj {
    for (final p in profiles) {
      if ((p['name'] ?? '') == profileName) return p;
    }
    return null;
  }

  String _profileField(String field) {
    final p = _selectedProfileObj;
    if (p == null) return '—';
    final v = (p[field] ?? '').toString().trim();
    return v.isEmpty ? '—' : v;
  }

  @override
  void dispose() {
    _saveState();
    networkCtrl.dispose(); countCtrl.dispose(); codeLenCtrl.dispose();
    passLenCtrl.dispose(); prefixCtrl.dispose(); noteCtrl.dispose();
    colsCtrl.dispose(); rowsCtrl.dispose();
    super.dispose();
  }

  void _openTemplateStore() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFF3F2F7),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setModalState) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: SizedBox(
              height: MediaQuery.of(context).size.height * 0.78,
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: const BoxDecoration(color: Color(0xFF6A4C93), borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Text('🛒 متجر القوالب', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                    IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.pop(ctx)),
                  ]),
                ),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + MediaQuery.of(context).padding.bottom),
                    children: [
                      Text('1. قوالب جاهزة (${builtInTemplates.length}):', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF6A4C93))),
                      const SizedBox(height: 8),
                      GridView.builder(
                        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 2.1, crossAxisSpacing: 8, mainAxisSpacing: 8),
                        itemCount: builtInTemplates.length,
                        itemBuilder: (_, i) {
                          final t = builtInTemplates[i];
                          final isSel = selectedTemplateType == 'builtin' && selectedBuiltinIndex == i;
                          final hasAsset = t.assetPath != null;
                          return GestureDetector(
                            onTap: () async {
                              setState(() { selectedTemplateType = 'builtin'; selectedBuiltinIndex = i; });
                              setModalState(() {});
                              await _saveTemplateSelection();
                              await _saveState();
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: hasAsset ? Colors.white : null,
                                gradient: !hasAsset ? LinearGradient(colors: [t.c1, t.c2]) : null,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: isSel ? const Color(0xFF2E9E5B) : t.border, width: isSel ? 3 : 1.5),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Stack(fit: StackFit.expand, children: [
                                  if (hasAsset) Image.asset(t.assetPath!, fit: BoxFit.cover)
                                  else Center(child: Text(t.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87))),
                                  if (hasAsset) Positioned(bottom: 4, right: 4, child: Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)), child: Text(t.name, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)))),
                                  if (isSel) const Positioned(top: 6, left: 6, child: CircleAvatar(radius: 11, backgroundColor: Color(0xFF2E9E5B), child: Icon(Icons.check, size: 14, color: Colors.white))),
                                ]),
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 18),
                      const Text('2. قوالبك الخاصة (12 خانة مشتركة مع الهوتسبوت):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF6A4C93))),
                      const SizedBox(height: 8),
                      GridView.builder(
                        shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, childAspectRatio: 1.4, crossAxisSpacing: 8, mainAxisSpacing: 8),
                        itemCount: 12,
                        itemBuilder: (_, i) {
                          final path = customTemplatePaths[i];
                          final hasImg = path != null && File(path).existsSync();
                          final isSel = selectedTemplateType == 'custom' && selectedCustomSlot == i;
                          return GestureDetector(
                            onTap: () async {
                              if (!hasImg) return;
                              setState(() { selectedTemplateType = 'custom'; selectedCustomSlot = i; });
                              setModalState(() {});
                              await _saveTemplateSelection();
                              await _saveState();
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: isSel ? const Color(0xFF2E9E5B) : Colors.grey.shade400, width: isSel ? 3 : 1.2),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: hasImg
                                  ? Stack(fit: StackFit.expand, children: [
                                      Image.file(File(path), fit: BoxFit.cover),
                                      if (isSel) const Positioned(top: 4, left: 4, child: CircleAvatar(radius: 11, backgroundColor: Color(0xFF2E9E5B), child: Icon(Icons.check, size: 14, color: Colors.white))),
                                    ])
                                  : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                                      Icon(Icons.add_photo_alternate_outlined, color: Colors.grey.shade600, size: 26),
                                      const SizedBox(height: 2),
                                      Text('خانة ${i + 1}', style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
                                    ]),
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ]),
            ),
          );
        });
      },
    );
  }

  Future<void> _createAndPrint() async {
    if (generating) return;
    if (profileName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اختر باقة أولاً')));
      return;
    }
    final prof = _selectedProfileObj;
    if (prof == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('الباقة المختارة غير موجودة')));
      return;
    }

    await _saveState();

    final count = (int.tryParse(countCtrl.text.trim()) ?? 1).clamp(1, 10000);
    final codeLen = (int.tryParse(codeLenCtrl.text.trim()) ?? 8).clamp(4, 24);
    final passLen = (int.tryParse(passLenCtrl.text.trim()) ?? 6).clamp(4, 24);
    final prefix = prefixCtrl.text.trim();

    setState(() {
      generating = true;
      status = 'جاري تجهيز الأكواد...';
      completed = 0;
      total = count;
    });

    try {
      final rawCodes = await generateUMUniqueCodes(count, codeLen, mode: codeMode);
      final List<UmCardData> cards = [];
      final List<Map<String, String>> umUsers = [];

      for (final raw in rawCodes) {
        final fullCode = '$prefix$raw';
        String pass = '';
        if (passwordMode == 'same') pass = fullCode;
        else if (passwordMode == 'random') pass = _randomPass(passLen);

        cards.add(UmCardData(
          username: fullCode,
          password: pass,
          network: networkCtrl.text.trim(),
          profileName: profileName,
          validity: (prof['validity'] ?? '').toString(),
          price: (prof['price'] ?? '').toString(),
          uptimeLimit: (prof['uptime-limit'] ?? '').toString(),
          transferLimit: (prof['transfer-limit'] ?? '').toString(),
          rateLimit: (prof['rate-limit'] ?? '').toString(),
          note: noteCtrl.text.trim(),
        ));

        umUsers.add({
          'name': fullCode,
          if (pass.isNotEmpty) 'password': pass,
          if (noteCtrl.text.trim().isNotEmpty) 'comment': noteCtrl.text.trim(),
          '_profile': profileName,
        });
      }

      setState(() => status = 'جاري الإرسال (0/$count)...');
      final created = await MtApi.instance.createUMUsersBulk(umUsers, (c, t, f) {
        if (mounted) setState(() { completed = c; total = t; status = 'جاري الإضافة للراوتر: $c / $t'; });
      });

      if (mounted) setState(() { completed = total; status = 'جاري تجهيز PDF...'; });

      pw.Font? arabicFont;
     try { final fontData = await rootBundle.load('assets/fonts/Cairo-Bold.ttf'); arabicFont = pw.Font.ttf(fontData); } catch (_) {}
      final pdf = pw.Document(theme: arabicFont != null ? pw.ThemeData.withFont(base: arabicFont, bold: arabicFont) : null);

      final activeBuiltIn = builtInTemplates[selectedBuiltinIndex];

      pw.MemoryImage? customBgImage;
      if (selectedTemplateType == 'custom' && selectedCustomSlot >= 0 && customTemplatePaths[selectedCustomSlot] != null) {
        final f = File(customTemplatePaths[selectedCustomSlot]!);
        if (f.existsSync()) customBgImage = pw.MemoryImage(await f.readAsBytes());
      } else if (selectedTemplateType == 'builtin' && activeBuiltIn.assetPath != null) {
        try {
          final data = await rootBundle.load(activeBuiltIn.assetPath!);
          customBgImage = pw.MemoryImage(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
        } catch (_) {}
      }

      const double pdfW = 595.28, pdfH = 841.89;
      final int cols = (int.tryParse(colsCtrl.text.trim()) ?? 4).clamp(1, 10);
      final int rows = (int.tryParse(rowsCtrl.text.trim()) ?? 10).clamp(1, 30);
      final int perPage = cols * rows;
      const double pageMargin = 14.0, cellGap = 4.0, safety = 1.0;
      final double usableW = pdfW - (pageMargin * 2) - safety;
      final double usableH = pdfH - (pageMargin * 2) - safety;
      final double cardW = (usableW - (cellGap * (cols - 1))) / cols;
      final double cardH = (usableH - (cellGap * (rows - 1))) / rows;
      final double scaleFactor = (cardW / (previewW > 0 ? previewW : 320.0)).clamp(0.32, 1.2);

      for (int pageStart = 0; pageStart < cards.length; pageStart += perPage) {
        final pageSlice = cards.sublist(pageStart, (pageStart + perPage > cards.length) ? cards.length : pageStart + perPage);
        pdf.addPage(pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(pageMargin),
          build: (_) => pw.Column(children: List.generate(rows, (r) {
            return pw.Padding(
              padding: pw.EdgeInsets.only(bottom: r == rows - 1 ? 0 : cellGap),
              child: pw.Row(children: List.generate(cols, (c) {
                final idx = r * cols + c;
                if (idx >= pageSlice.length) {
                  return pw.Container(width: cardW, height: cardH, margin: pw.EdgeInsets.only(right: c == cols - 1 ? 0 : cellGap));
                }
                final card = pageSlice[idx];
                final showPassPdf = showPass && passwordMode == 'random' && card.password.isNotEmpty && card.password != card.username;
                return pw.Container(
                  width: cardW, height: cardH,
                  margin: pw.EdgeInsets.only(right: c == cols - 1 ? 0 : cellGap),
                  decoration: pw.BoxDecoration(
                    color: customBgImage == null ? activeBuiltIn.pdfC1 : null,
                    border: pw.Border.all(color: activeBuiltIn.pdfBorder, width: 0.8),
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Stack(children: [
                    if (customBgImage != null) pw.Positioned.fill(child: pw.Image(customBgImage, fit: pw.BoxFit.cover)),
                    if (showName) _pdfText(card.network, 'name', nameX, nameY, cardW, cardH, scaleFactor, rtl: true),
                    if (showUser) _pdfText(card.username, 'user', userX, userY, cardW, cardH, scaleFactor, ltr: true),
                    if (showPassPdf) _pdfText('Pass: ${card.password}', 'pass', passX, passY, cardW, cardH, scaleFactor, ltr: true),
                    if (showProfile) _pdfText(card.profileName, 'profile', profileX, profileY, cardW, cardH, scaleFactor, rtl: true),
                    if (showValidity && card.validity.isNotEmpty) _pdfText('${card.validity}', 'validity', validityX, validityY, cardW, cardH, scaleFactor, rtl: true),
                    if (showUptime && card.uptimeLimit.isNotEmpty) _pdfText('${card.uptimeLimit}', 'uptime', uptimeX, uptimeY, cardW, cardH, scaleFactor, rtl: true),
                    if (showTransfer && card.transferLimit.isNotEmpty) _pdfText('${card.transferLimit}', 'transfer', transferX, transferY, cardW, cardH, scaleFactor, rtl: true),
                    if (showPrice && card.price.isNotEmpty) _pdfText('${card.price}', 'price', priceX, priceY, cardW, cardH, scaleFactor, rtl: true),
                    if (showNote && card.note.isNotEmpty) _pdfText(card.note, 'note', noteX, noteY, cardW, cardH, scaleFactor, rtl: true),
                  ]),
                );
              })),
            );
          })),
        ));
      }

      final bytes = await pdf.save();
      final usernames = cards.map((e) => e.username).toList();
      final savedBatch = await _savePdfToHistory(
        bytes: bytes, usernames: usernames,
        profileLabel: profileName,
      );

      try {
        final usedBatch = _effectiveBatch();
        final routerKey = MtApi.instance.lastHost ?? 'unknown';
        await UmBatchCounterService.setUsedBatch(routerKey, usedBatch);
        final next = await UmBatchCounterService.nextBatch(routerKey);
        if (mounted) {
          setState(() {
            _currentBatch = next;
            final today = DateTime.now();
            final dateStr = '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
            noteCtrl.text = 'B:$next $dateStr';
          });
        }
      } catch (_) {}

      if (mounted) {
        setState(() { generating = false; status = 'تم إنشاء وحفظ $created كرت'; });
        _showResultSheet(bytes: bytes, usernames: usernames, batch: savedBatch);
      }
    } catch (e) {
      if (mounted) setState(() { generating = false; status = 'خطأ: $e'; });
    }
  }

  pw.Widget _pdfText(String text, String key, double x, double y, double cardW, double cardH, double scaleFactor, {bool rtl = false, bool ltr = false}) {
    return pw.Positioned(
      left: x * cardW, top: y * cardH,
      child: pw.Directionality(
        textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        child: pw.Text(text, style: pw.TextStyle(
          fontSize: (fontSizes[key]! * scaleFactor).clamp(5.0, 22.0),
          fontWeight: pw.FontWeight.bold,
          color: _toPdfColor(fontColors[key]!),
        )),
      ),
    );
  }

  Future<SavedPdfBatch> _savePdfToHistory({
    required Uint8List bytes,
    required List<String> usernames,
    required String profileLabel,
  }) async {
    final now = DateTime.now();
    final dateStr = '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    final netName = networkCtrl.text.trim().isEmpty ? 'VISATIK' : networkCtrl.text.trim();
    final title = '$netName | $profileLabel (${usernames.length} كرت)';

    final histDir = Directory('${Directory.systemTemp.parent.path}/visatik_pdfs');
    if (!histDir.existsSync()) histDir.createSync(recursive: true);

    final id = 'um_${now.millisecondsSinceEpoch}';
    final filePath = '${histDir.path}/$id.pdf';
    await File(filePath).writeAsBytes(bytes);

    final batch = SavedPdfBatch(id: id, title: title, filePath: filePath, dateStr: dateStr, codes: usernames);
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getStringList('saved_um_pdf_batches') ?? [];
    existing.insert(0, jsonEncode(batch.toJson()));
    await prefs.setStringList('saved_um_pdf_batches', existing);
    return batch;
  }

  void _showResultSheet({required Uint8List bytes, required List<String> usernames, required SavedPdfBatch batch}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.of(ctx).padding.bottom),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('تم إنشاء الكروت بنجاح ✅', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
            const SizedBox(height: 4),
            Text('${usernames.length} كرت', style: const TextStyle(fontSize: 13, color: Colors.black54)),
            const Divider(height: 24),
            ListTile(
              leading: const Icon(Icons.share, color: Color(0xFF6A4C93)),
              title: const Text('مشاركة (واتساب / ماسنجر)', style: TextStyle(fontWeight: FontWeight.bold)),
              onTap: () async {
                Navigator.pop(ctx);
                await Printing.sharePdf(bytes: bytes, filename: '${batch.title}.pdf');
              },
            ),
            ListTile(
              leading: const Icon(Icons.open_in_new, color: Color(0xFF2E9E5B)),
              title: const Text('فتح PDF', style: TextStyle(fontWeight: FontWeight.bold)),
              onTap: () async {
                Navigator.pop(ctx);
                await Printing.layoutPdf(onLayout: (_) async => bytes);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('حذف', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red)),
              onTap: () async {
                Navigator.pop(ctx);
                await _askDeleteBatch(usernames: usernames, batch: batch);
              },
            ),
          ]),
        ),
      ),
    );
  }

  Future<void> _removeBatchFromHistory(SavedPdfBatch batch) async {
    final f = File(batch.filePath);
    if (f.existsSync()) { try { await f.delete(); } catch (_) {} }
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('saved_um_pdf_batches') ?? [];
    list.removeWhere((e) {
      try { return jsonDecode(e)['id'] == batch.id; } catch (_) { return false; }
    });
    await prefs.setStringList('saved_um_pdf_batches', list);
  }

  Future<void> _askDeleteBatch({required List<String> usernames, required SavedPdfBatch batch}) async {
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('تأكيد الحذف', style: TextStyle(color: Colors.black87)),
          content: const Text('اختر طريقة الحذف:\n• من الراوتر + السجل: يحذف الكروت من الراوتر + PDF\n• من السجل فقط: يحذف PDF فقط', style: TextStyle(color: Colors.black87)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            TextButton(onPressed: () => Navigator.pop(ctx, 'history'), child: const Text('من السجل فقط', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold))),
            TextButton(onPressed: () => Navigator.pop(ctx, 'router'), child: const Text('من الراوتر + السجل', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))),
          ],
        ),
      ),
    );
    if (result == 'router') {
      try {
        await MtApi.instance.deleteUMUsersByNames(usernames);
        await _removeBatchFromHistory(batch);
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حذف الكروت من الراوتر والسجل'), backgroundColor: Colors.green));
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e'), backgroundColor: Colors.red));
      }
    } else if (result == 'history') {
      await _removeBatchFromHistory(batch);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حذف الملف من السجل فقط'), backgroundColor: Colors.orange));
    }
  }

  Widget _colorDot(Color color) {
    final isSelected = fontColors[selectedElement] == color;
    return GestureDetector(
      onTap: () {
        setState(() => fontColors[selectedElement] = color);
        _saveState();
      },
      child: Container(
        width: 28, height: 28,
        decoration: BoxDecoration(
          color: color, shape: BoxShape.circle,
          border: Border.all(color: isSelected ? const Color(0xFFE6B800) : Colors.white, width: isSelected ? 3 : 1.5),
        ),
      ),
    );
  }

  Widget _visatikRow({required String label, required Widget child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.grey.shade300)),
      child: Row(children: [
        Expanded(flex: 2, child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87))),
        Expanded(flex: 3, child: Container(height: 38, padding: const EdgeInsets.symmetric(horizontal: 8), decoration: BoxDecoration(color: const Color(0xFFF9F9FB), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.grey.shade300)), child: Center(child: child))),
      ]),
    );
  }

  Widget _toggleRow({required String label, required bool value, required ValueChanged<bool> onChanged, required Widget child}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.grey.shade300)),
      child: Row(children: [
        Expanded(flex: 2, child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.black87))),
        Expanded(flex: 3, child: Container(height: 38, padding: const EdgeInsets.symmetric(horizontal: 8), decoration: BoxDecoration(color: const Color(0xFFF9F9FB), borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.grey.shade300)), child: child)),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () {
            onChanged(!value);
            _saveState();
          },
          child: Container(
            width: 32, height: 32,
            decoration: BoxDecoration(color: value ? const Color(0xFF2E9E5B) : Colors.grey.shade300, borderRadius: BorderRadius.circular(8)),
            child: Icon(Icons.check, color: value ? Colors.white : Colors.transparent, size: 20),
          ),
        ),
      ]),
    );
  }

  Widget _draggable(String key, String text, double x, double y, Function(double, double) onUpdate) {
    final isSelected = selectedElement == key;
    return Positioned(
      left: x * previewW, top: y * previewH,
      child: GestureDetector(
        onTap: () => setState(() => selectedElement = key),
        onPanUpdate: (details) {
          setState(() => selectedElement = key);
          double nx = x + details.delta.dx / previewW;
          double ny = y + details.delta.dy / previewH;
          onUpdate(nx.clamp(0.0, 0.85), ny.clamp(0.0, 0.85));
        },
        onPanEnd: (_) => _saveState(),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFFFF8E1).withOpacity(0.85) : Colors.transparent,
            border: isSelected ? Border.all(color: const Color(0xFFE6B800), width: 1.5) : null,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(text, style: TextStyle(fontSize: fontSizes[key], fontWeight: FontWeight.bold, color: fontColors[key])),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final int cols = (int.tryParse(colsCtrl.text.trim()) ?? 4).clamp(1, 10);
    final int rows = (int.tryParse(rowsCtrl.text.trim()) ?? 10).clamp(1, 30);
    const double usableW = 595.28 - 28.0 - 1.0;
    const double usableH = 841.89 - 28.0 - 1.0;
    final double cardW = (usableW - (4.0 * (cols - 1))) / cols;
    final double cardH = (usableH - (4.0 * (rows - 1))) / rows;
    final double exactAspectRatio = (cardW / cardH).clamp(0.8, 3.2);

    final activeBuiltIn = builtInTemplates[selectedBuiltinIndex];
    final String? activeCustomPath = (selectedTemplateType == 'custom' && selectedCustomSlot >= 0) ? customTemplatePaths[selectedCustomSlot] : null;
    final String currentTplName = activeCustomPath != null ? 'قالب خاص #${selectedCustomSlot + 1}' : activeBuiltIn.name;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF3F2F7),
        appBar: AppBar(
          title: const Text('الطباعة المتقدمة - UM', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          centerTitle: true,
          backgroundColor: const Color(0xFF6A4C93),
          iconTheme: const IconThemeData(color: Colors.white),
          elevation: 0,
        ),
        body: ListView(
          padding: EdgeInsets.fromLTRB(12, 12, 12, 12 + MediaQuery.of(context).padding.bottom),
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: exactAspectRatio,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: activeBuiltIn.border, width: 1.8),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        previewW = constraints.maxWidth;
                        previewH = constraints.maxHeight;
                        return Stack(children: [
                          Positioned.fill(
                            child: activeCustomPath != null && File(activeCustomPath).existsSync()
                                ? Image.file(File(activeCustomPath), fit: BoxFit.cover)
                                : (activeBuiltIn.assetPath != null
                                    ? Image.asset(activeBuiltIn.assetPath!, fit: BoxFit.cover)
                                    : Container(decoration: BoxDecoration(gradient: LinearGradient(colors: [activeBuiltIn.c1, activeBuiltIn.c2], begin: Alignment.topCenter, end: Alignment.bottomCenter)))),
                          ),
                          if (showName) _draggable('name', networkCtrl.text, nameX, nameY, (x, y) => setState(() { nameX = x; nameY = y; })),
                          if (showUser) _draggable('user', '${prefixCtrl.text}12345678', userX, userY, (x, y) => setState(() { userX = x; userY = y; })),
                          if (showPass && passwordMode == 'random') _draggable('pass', 'Pass: ${_randomPass(6)}', passX, passY, (x, y) => setState(() { passX = x; passY = y; })),
                          if (showProfile) _draggable('profile', _profileField('name'), profileX, profileY, (x, y) => setState(() { profileX = x; profileY = y; })),
                          if (showValidity) _draggable('validity', _profileField('validity'), validityX, validityY, (x, y) => setState(() { validityX = x; validityY = y; })),
                          if (showUptime) _draggable('uptime', _profileField('uptime-limit'), uptimeX, uptimeY, (x, y) => setState(() { uptimeX = x; uptimeY = y; })),
                          if (showTransfer) _draggable('transfer', _profileField('transfer-limit'), transferX, transferY, (x, y) => setState(() { transferX = x; transferY = y; })),
                          if (showPrice) _draggable('price', _profileField('price'), priceX, priceY, (x, y) => setState(() { priceX = x; priceY = y; })),
                          if (showNote) _draggable('note', noteCtrl.text.isEmpty ? 'ملاحظة' : noteCtrl.text, noteX, noteY, (x, y) => setState(() { noteX = x; noteY = y; })),
                        ]);
                      },
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Center(child: Text('اضغط أي كلمة وحركها لتعديل مكانها', style: TextStyle(color: Colors.black54, fontSize: 12, fontWeight: FontWeight.w600))),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: _openTemplateStore,
              icon: const Icon(Icons.storefront),
              label: Text('متجر القوالب (الحالي: $currentTplName)', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF7B5EA7), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 13), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: const Color(0xFFFFF8E1), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE6B800), width: 1.2)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text('المختار: ${_elementTitle(selectedElement)}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87)),
                  Row(children: [
                    IconButton(icon: const Icon(Icons.remove_circle_outline, color: Colors.black87), constraints: const BoxConstraints(), padding: EdgeInsets.zero, onPressed: () {
                      setState(() { fontSizes[selectedElement] = (fontSizes[selectedElement]! - 1).clamp(7.0, 32.0); });
                      _saveState();
                    }),
                    Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text('${fontSizes[selectedElement]!.toInt()}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15))),
                    IconButton(icon: const Icon(Icons.add_circle_outline, color: Colors.black87), constraints: const BoxConstraints(), padding: EdgeInsets.zero, onPressed: () {
                      setState(() { fontSizes[selectedElement] = (fontSizes[selectedElement]! + 1).clamp(7.0, 32.0); });
                      _saveState();
                    }),
                  ]),
                ]),
                const SizedBox(height: 6),
                Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                  _colorDot(Colors.black), _colorDot(Colors.blue.shade800), _colorDot(Colors.red.shade800),
                  _colorDot(Colors.green.shade900), _colorDot(const Color(0xFF6A4C93)), _colorDot(Colors.deepOrange), _colorDot(Colors.black54),
                ]),
              ]),
            ),
            const SizedBox(height: 14),
            _visatikRow(label: 'باقة UM', child: DropdownButtonHideUnderline(child: DropdownButton<String>(
              value: profileName.isEmpty ? null : profileName, isExpanded: true,
              items: profiles.map((p) => DropdownMenuItem(value: p['name'], child: Center(child: Text(p['name'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold))))).toList(),
              onChanged: (v) {
                setState(() => profileName = v ?? '');
                _saveState();
              },
            ))),
            _visatikRow(label: 'طول المستخدم', child: TextField(controller: codeLenCtrl, textAlign: TextAlign.center, keyboardType: TextInputType.number, decoration: const InputDecoration(border: InputBorder.none, isDense: true), style: const TextStyle(fontWeight: FontWeight.bold))),
            _visatikRow(label: 'نمط الكود', child: DropdownButtonHideUnderline(child: DropdownButton<String>(
              value: codeMode, isExpanded: true,
              items: const [
                DropdownMenuItem(value: 'numbers', child: Center(child: Text('أرقام فقط', style: TextStyle(fontWeight: FontWeight.bold)))),
                DropdownMenuItem(value: 'letters', child: Center(child: Text('حروف فقط', style: TextStyle(fontWeight: FontWeight.bold)))),
                DropdownMenuItem(value: 'alphanumeric', child: Center(child: Text('أرقام + حروف', style: TextStyle(fontWeight: FontWeight.bold)))),
              ],
              onChanged: (v) {
                setState(() => codeMode = v ?? 'numbers');
                _saveState();
              },
            ))),
            _visatikRow(label: 'نمط كلمة السر', child: DropdownButtonHideUnderline(child: DropdownButton<String>(
              value: passwordMode, isExpanded: true,
              items: const [
                DropdownMenuItem(value: 'same', child: Center(child: Text('نفس المستخدم', style: TextStyle(fontWeight: FontWeight.bold)))),
                DropdownMenuItem(value: 'random', child: Center(child: Text('عشوائية', style: TextStyle(fontWeight: FontWeight.bold)))),
                DropdownMenuItem(value: 'empty', child: Center(child: Text('بدون كلمة سر', style: TextStyle(fontWeight: FontWeight.bold)))),
              ],
              onChanged: (v) {
                setState(() => passwordMode = v ?? 'same');
                _saveState();
              },
            ))),
            if (passwordMode == 'random') _visatikRow(label: 'طول كلمة السر', child: TextField(controller: passLenCtrl, textAlign: TextAlign.center, keyboardType: TextInputType.number, decoration: const InputDecoration(border: InputBorder.none, isDense: true), style: const TextStyle(fontWeight: FontWeight.bold))),
            _visatikRow(label: 'عدد الكروت', child: TextField(controller: countCtrl, textAlign: TextAlign.center, keyboardType: TextInputType.number, decoration: const InputDecoration(border: InputBorder.none, isDense: true), style: const TextStyle(fontWeight: FontWeight.bold))),
            _visatikRow(label: 'بادئة الكرت', child: TextField(controller: prefixCtrl, textAlign: TextAlign.center, decoration: const InputDecoration(hintText: 'لا يوجد', border: InputBorder.none, isDense: true), style: const TextStyle(fontWeight: FontWeight.bold))),
            _visatikRow(label: 'ملاحظة (تلقائي)', child: TextField(controller: noteCtrl, textAlign: TextAlign.center, onChanged: (_) => setState(() {}), decoration: const InputDecoration(border: InputBorder.none, isDense: true), style: const TextStyle(fontWeight: FontWeight.bold))),
            const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('بيانات الصفحة:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF6A4C93)))),
            Row(children: [
              Expanded(child: _visatikRow(label: 'أعمدة', child: TextField(controller: colsCtrl, textAlign: TextAlign.center, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(border: InputBorder.none, isDense: true), style: const TextStyle(fontWeight: FontWeight.bold)))),
              const SizedBox(width: 8),
              Expanded(child: _visatikRow(label: 'صفوف', child: TextField(controller: rowsCtrl, textAlign: TextAlign.center, keyboardType: TextInputType.number, onChanged: (_) => setState(() {}), decoration: const InputDecoration(border: InputBorder.none, isDense: true), style: const TextStyle(fontWeight: FontWeight.bold)))),
            ]),
            const Padding(padding: EdgeInsets.symmetric(vertical: 6), child: Text('عناصر الكرت الظاهرة:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF6A4C93)))),
            _toggleRow(label: 'اسم الشبكة', value: showName, onChanged: (v) => setState(() => showName = v), child: TextField(controller: networkCtrl, textAlign: TextAlign.center, onChanged: (_) => setState(() {}), decoration: const InputDecoration(border: InputBorder.none, isDense: true), style: const TextStyle(fontWeight: FontWeight.bold))),
            _toggleRow(label: 'اسم المستخدم', value: showUser, onChanged: (v) => setState(() => showUser = v), child: const Center(child: Text('تلقائي', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black54)))),
            _toggleRow(label: 'كلمة السر', value: showPass, onChanged: (v) => setState(() => showPass = v), child: Center(child: Text(passwordMode == 'random' ? 'Pass: *****' : '—', style: TextStyle(fontWeight: FontWeight.bold, color: passwordMode == 'random' ? Colors.black87 : Colors.black38)))),
            _toggleRow(label: 'اسم الباقة', value: showProfile, onChanged: (v) => setState(() => showProfile = v), child: Center(child: Text(profileName.isEmpty ? '—' : profileName, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black54)))),
            _toggleRow(label: 'الصلاحية', value: showValidity, onChanged: (v) => setState(() => showValidity = v), child: Center(child: Text(_profileField('validity'), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black54)))),
            _toggleRow(label: 'الزمن', value: showUptime, onChanged: (v) => setState(() => showUptime = v), child: Center(child: Text(_profileField('uptime-limit'), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black54)))),
            _toggleRow(label: 'الحجم', value: showTransfer, onChanged: (v) => setState(() => showTransfer = v), child: Center(child: Text(_profileField('transfer-limit'), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black54)))),
            _toggleRow(label: 'السعر', value: showPrice, onChanged: (v) => setState(() => showPrice = v), child: Center(child: Text(_profileField('price'), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black54)))),
            _toggleRow(label: 'ملاحظة', value: showNote, onChanged: (v) => setState(() => showNote = v), child: const Center(child: Text('يظهر في القالب', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black54)))),
            const SizedBox(height: 16),
            if (generating) ...[
              LinearProgressIndicator(value: total > 0 ? completed / total : null),
              const SizedBox(height: 10),
              Center(child: Text(status, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14))),
            ] else ...[
              Row(children: [
                Expanded(
                  flex: 3,
                  child: ElevatedButton.icon(
                    onPressed: _createAndPrint,
                    icon: const Icon(Icons.print),
                    label: const Text('إنشاء الكروت', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2E9E5B), foregroundColor: Colors.white, minimumSize: const Size(0, 54), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(context, MaterialPageRoute(builder: (_) => const UmPreviousFilesScreen()));
                    },
                    icon: const Icon(Icons.folder_copy),
                    label: const Text('الملفات', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6A4C93), foregroundColor: Colors.white, minimumSize: const Size(0, 54), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
                  ),
                ),
              ]),
              if (status.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 12), child: Center(child: Text(status, style: const TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)))),
            ],
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
          
  // ===== صف معلومة =====
  Widget _infoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
              width: 80,
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 12,
                      color: Colors.black54,
                      fontWeight: FontWeight.w600))),
          Expanded(
              child: Text(value,
                  style: const TextStyle(
                      fontSize: 13,
                      color: Colors.black87,
                      fontWeight: FontWeight.bold))),
        ],
      ),
    );
  }
// ==========================================
// نموذج بيانات كرت User Manager
// ==========================================
class UmCardData {
  final String username;
  final String password;
  final String network;
  final String profileName;
  final String validity;
  final String price;
  final String uptimeLimit;
  final String transferLimit;
  final String rateLimit;
  final String note;

  const UmCardData({
    required this.username,
    required this.password,
    required this.network,
    required this.profileName,
    required this.validity,
    required this.price,
    required this.uptimeLimit,
    required this.transferLimit,
    required this.rateLimit,
    required this.note,
  });
}
// ==========================================
// عدّاد رقم الطبعة — User Manager (منفصل)
// ==========================================
class UmBatchCounterService {
  static Future<int> nextBatch(String routerKey) async {
    final prefs = await SharedPreferences.getInstance();
    final key = 'um_batch_counter_$routerKey';
    final stored = prefs.getInt(key);
    if (stored != null) return stored + 1;
    final maxB = await _readMaxFromRouter();
    await prefs.setInt(key, maxB);
    return maxB + 1;
  }

  static Future<void> setUsedBatch(String routerKey, int used) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('um_batch_counter_$routerKey', used);
  }

  static Future<int> _readMaxFromRouter() async {
    try {
      final users = await MtApi.instance.getUMUsers();
      int maxB = 0;
      final reg = RegExp(r'B:(\d+)');
      for (final u in users) {
        final c = u['comment'] ?? '';
        final m = reg.firstMatch(c);
        if (m != null) {
          final n = int.tryParse(m.group(1)!) ?? 0;
          if (n > maxB) maxB = n;
        }
      }
      return maxB;
    } catch (_) {
      return 0;
    }
  }
}
// ==========================================
// مولّد أكواد UM الفريدة — مع تنويع
// ==========================================
Future<List<String>> generateUMUniqueCodes(
  int count,
  int length, {
  String mode = 'numbers',
}) async {
  if (length < 4) length = 4;
  if (length > 24) length = 24;

  String charset;
  switch (mode) {
    case 'letters':
      charset = 'abcdefghjkmnpqrstuvwxyz';
      break;
    case 'alphanumeric':
      charset = 'abcdefghjkmnpqrstuvwxyz23456789';
      break;
    case 'numbers':
    default:
      charset = '0123456789';
  }

  final existing = <String>{};
  try {
    final users = await MtApi.instance.getUMUsers();
    for (final u in users) {
      final nm = (u['username'] ?? u['name'] ?? '').toString();
      if (nm.isNotEmpty) existing.add(nm);
    }
  } catch (_) {}

  final rnd = Random.secure();
  final codes = <String>[];
  final localUsed = <String>{};
  int attempts = 0;
  final maxAttempts = count * 100;

  while (codes.length < count && attempts < maxAttempts) {
    attempts++;
    String code = '';
    for (int j = 0; j < length; j++) {
      code += charset[rnd.nextInt(charset.length)];
    }
    if (existing.contains(code)) continue;
    if (localUsed.contains(code)) continue;
    localUsed.add(code);
    codes.add(code);
  }

  if (codes.length < count) {
    throw MtException('Could not generate $count unique UM codes');
  }
  return codes;
}
// ==========================================
// شاشة ملفات UM السابقة (PDF)
// ==========================================
class UmPreviousFilesScreen extends StatefulWidget {
  const UmPreviousFilesScreen({super.key});
  @override
  State<UmPreviousFilesScreen> createState() => _UmPreviousFilesScreenState();
}

class _UmPreviousFilesScreenState extends State<UmPreviousFilesScreen> {
  List<SavedPdfBatch> batches = [];
  bool busy = false;

  @override
  void initState() {
    super.initState();
    _loadBatches();
  }

  Future<void> _loadBatches() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList('saved_um_pdf_batches') ?? [];
    if (mounted) {
      setState(() {
        batches = list.map((e) => SavedPdfBatch.fromJson(jsonDecode(e))).toList();
      });
    }
  }

  Future<void> _openPdf(SavedPdfBatch batch) async {
    final f = File(batch.filePath);
    if (!f.existsSync()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ملف PDF غير موجود'), backgroundColor: Colors.red));
      }
      return;
    }
    final bytes = await f.readAsBytes();
    await Printing.layoutPdf(onLayout: (_) async => bytes);
  }

  Future<void> _sharePdf(SavedPdfBatch batch) async {
    final f = File(batch.filePath);
    if (!f.existsSync()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ملف PDF غير موجود'), backgroundColor: Colors.red));
      }
      return;
    }
    final bytes = await f.readAsBytes();
    await Printing.sharePdf(bytes: bytes, filename: '${batch.title}.pdf');
  }

  Future<void> _deleteFromHistoryOnly(int index) async {
    final item = batches[index];
    final f = File(item.filePath);
    if (f.existsSync()) { try { await f.delete(); } catch (_) {} }
    batches.removeAt(index);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('saved_um_pdf_batches', batches.map((e) => jsonEncode(e.toJson())).toList());
    if (mounted) setState(() {});
  }

  Future<void> _deleteFromRouterAndHistory(int index) async {
    final item = batches[index];
    setState(() => busy = true);
    try {
      final deletedCount = await MtApi.instance.deleteUMUsersByNames(item.codes);
      await _deleteFromHistoryOnly(index);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('تم مسح $deletedCount كرت من الراوتر ومن السجل'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('خطأ أثناء الحذف: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> _confirmDelete(int index) async {
    final item = batches[index];
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          backgroundColor: Colors.white,
          title: const Text('تأكيد الحذف', style: TextStyle(color: Colors.black87)),
          content: Text('اختر طريقة الحذف لـ "${item.title}":', style: const TextStyle(color: Colors.black87)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'history'),
              child: const Text('من السجل فقط', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, 'router'),
              child: const Text('من الراوتر والسجل', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
    if (result == 'history') {
      await _deleteFromHistoryOnly(index);
    } else if (result == 'router') {
      await _deleteFromRouterAndHistory(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF3F2F7),
        appBar: AppBar(
          title: const Text('ملفات UM السابقة (PDF)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          backgroundColor: const Color(0xFF6A4C93),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: busy
            ? const Center(child: CircularProgressIndicator())
            : batches.isEmpty
                ? const Center(child: Text('لا توجد ملفات محفوظة بعد', style: TextStyle(fontSize: 16, color: Colors.black54)))
                : ListView.builder(
                    padding: EdgeInsets.fromLTRB(12, 6, 12, 6 + MediaQuery.of(context).padding.bottom),
                    itemCount: batches.length,
                    itemBuilder: (context, index) {
                      final batch = batches[index];
                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        color: Colors.white,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                const Icon(Icons.picture_as_pdf, color: Color(0xFF6A4C93), size: 28),
                                const SizedBox(width: 10),
                                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(batch.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87)),
                                  const SizedBox(height: 2),
                                  Text(batch.dateStr, style: const TextStyle(fontSize: 12, color: Colors.black54)),
                                ])),
                              ]),
                              const SizedBox(height: 12),
                              Row(children: [
                                Expanded(child: ElevatedButton.icon(
                                  onPressed: () => _openPdf(batch),
                                  icon: const Icon(Icons.open_in_new, size: 18),
                                  label: const Text('فتح', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2E9E5B), foregroundColor: Colors.white, minimumSize: const Size(0, 44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                                )),
                                const SizedBox(width: 8),
                                Expanded(child: ElevatedButton.icon(
                                  onPressed: () => _sharePdf(batch),
                                  icon: const Icon(Icons.share, size: 18),
                                  label: const Text('مشاركة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6A4C93), foregroundColor: Colors.white, minimumSize: const Size(0, 44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                                )),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.red),
                                  onPressed: () => _confirmDelete(index),
                                  tooltip: 'حذف',
                                ),
                              ]),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
    );
  }
}
Widget _row(String label, String value) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 2),
  child: Row(children: [
    SizedBox(
      width: 80,
      child: Text(label,
          style: const TextStyle(fontSize: 12, color: Colors.black54, fontWeight: FontWeight.w600)),
    ),
    Expanded(
      child: Text(value,
          style: const TextStyle(fontSize: 13, color: Colors.black87, fontWeight: FontWeight.bold)),
    ),
  ]),
);
Future<void> _clearExpiredWithProgress(BuildContext context) async {
  List<String> ids = [];
  int done = 0;
  int failed = 0;
  bool loading = true;
  bool deleting = false;
  bool finished = false;
  String error = '';
  bool started = false;

  await showDialog(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDlg) {
        if (!started) {
          started = true;
          Future.microtask(() async {
            try {
              ids = await MtApi.instance.getUMExpiredSessionIds();
            } catch (e) {
              error = '$e';
            }
            if (ctx.mounted) setDlg(() => loading = false);
          });
        }

        Future<void> startDelete() async {
          setDlg(() => deleting = true);
          const chunk = 100;
          for (int i = 0; i < ids.length; i += chunk) {
            final end = (i + chunk).clamp(0, ids.length);
            final part = ids.sublist(i, end);
            try {
              await MtApi.instance.removeUMSessionsFast(part);
              done += part.length;
            } catch (e) {
              failed += part.length;
              await Future.delayed(const Duration(seconds: 2));
            }
            if (ctx.mounted) setDlg(() {});
          }
          if (ctx.mounted) {
            setDlg(() {
              deleting = false;
              finished = true;
            });
          }
        }

        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            title: const Text('مسح جلسات اليوزر مانيجر'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (loading) ...[
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  const Text('جاري حساب الجلسات المنتهية...'),
                ] else if (error.isNotEmpty)
                  Text('فشل: $error', style: const TextStyle(color: Colors.red))
                else if (finished) ...[
                  const Icon(Icons.check_circle, color: Colors.green, size: 48),
                  const SizedBox(height: 12),
                  Text('خلص، اتمسحت $done جلسة',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  if (failed > 0)
                    Text('فشلت $failed، حاول تاني',
                        style: const TextStyle(color: Colors.red)),
                ] else if (deleting) ...[
                  LinearProgressIndicator(value: ids.isEmpty ? null : done / ids.length),
                  const SizedBox(height: 16),
                  Text('$done من ${ids.length}',
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('جاري المسح، ما تقفل التطبيق...'),
                  if (failed > 0)
                    Text('فشلت $failed', style: const TextStyle(color: Colors.red)),
                ] else ...[
                  Text('${ids.length}',
                      style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  const Text('جلسة منتهية'),
                  const SizedBox(height: 8),
                  const Text('الجلسات الشغالة ما بتتمسح',
                      style: TextStyle(color: Colors.black54)),
                ],
              ],
            ),
            actions: [
              if (!loading && !deleting && !finished && error.isEmpty) ...[
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('إلغاء'),
                ),
                ElevatedButton(
                  onPressed: ids.isEmpty ? null : startDelete,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red, foregroundColor: Colors.white),
                  child: const Text('مسح الجلسات'),
                ),
              ],
              if (finished || error.isNotEmpty)
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('أوكي'),
                ),
            ],
          ),
        );
      },
    ),
  );
}
// ==========================================
// شاشة المتصلين الآن (Hotspot + UM) + طرد
// ==========================================
class ActiveUsersScreen extends StatefulWidget {
  const ActiveUsersScreen({super.key});
  @override
  State<ActiveUsersScreen> createState() => _ActiveUsersScreenState();
}

class _ActiveUsersScreenState extends State<ActiveUsersScreen> {
  List<Map<String, String>> activeHotspot = [];
  List<Map<String, String>> activeUM = [];
  Map<String, Map<String, String>> hotspotUsersMap = {};
  bool loading = true;
  String error = '';
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async {
    setState(() { loading = true; error = ''; });
    try {
      final active = await MtApi.instance.getActiveUsersFull();
      final users = await MtApi.instance.getUsers();
      List<Map<String, String>> um = [];
      try { um = await MtApi.instance.getUMSessions(); } catch (_) {}
      final map = <String, Map<String, String>>{};
      for (final u in users) {
        final nm = (u['name'] ?? '').toLowerCase();
        if (nm.isNotEmpty) map[nm] = u;
      }
      if (mounted) setState(() { activeHotspot = active; hotspotUsersMap = map; activeUM = um; loading = false; });
    } catch (e) {
      if (mounted) setState(() { error = '$e'; loading = false; });
    }
  }
  Future<void> _kick(Map<String, String> a, {required bool isUM}) async {
    final user = a['user'] ?? a['username'] ?? '';
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      title: const Text('طرد المتصل'),
      content: Text('تطرد $user هسي؟'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('طرد', style: TextStyle(color: Colors.red))),
      ],
    ));
    if (ok != true) return;
    try {
      if (isUM) { await MtApi.instance.kickUMSession(a['.id'] ?? ''); }
      else { await MtApi.instance.kickActiveUser(a['.id'] ?? ''); }
      _load();
    } catch (e) { setState(() => error = '$e'); }
  }
  String _formatRemaining(Map<String, String> a, {required bool isUM}) {
    if (isUM) return a['uptime'] ?? '—';
    final nm = (a['user'] ?? '').toLowerCase();
    final u = hotspotUsersMap[nm];
    if (u == null) return '—';
    final c = u['comment'] ?? '';
    final idx = c.indexOf('exp=');
    if (idx >= 0) {
      final endIdx = c.indexOf(' |', idx);
      final s = c.substring(idx + 4, endIdx > 0 ? endIdx : c.length).trim();
      try {
        final exp = DateTime.parse(s);
        final diff = exp.difference(DateTime.now());
        if (diff.isNegative) return 'انتهى';
        if (diff.inDays > 0) return '${diff.inDays} يوم ${diff.inHours % 24} ساعة';
        if (diff.inHours > 0) return '${diff.inHours} ساعة ${diff.inMinutes % 60} د';
        return '${diff.inMinutes} دقيقة';
      } catch (_) {}
    }
    final lu = u['limit-uptime'] ?? '';
    if (lu.isEmpty || lu == '0s') return 'مفتوح';
    return lu;
  }
  @override
  Widget build(BuildContext context) {
    final total = activeHotspot.length + activeUM.length;
    return Directionality(textDirection: TextDirection.rtl, child: Scaffold(
      backgroundColor: const Color(0xFFF5F5F0),
      appBar: AppBar(
        title: Text('المتصلين الآن ($total)', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF6A4C93),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [IconButton(icon: const Icon(Icons.refresh, color: Colors.white), onPressed: loading ? null : _load)],
      ),
      body: loading ? const Center(child: CircularProgressIndicator())
        : error.isNotEmpty ? Center(child: Text('فشل: $error', style: const TextStyle(color: Colors.red)))
        : ListView(
            padding: EdgeInsets.fromLTRB(8, 8, 8, 8 + MediaQuery.of(context).padding.bottom),
            children: [
              if (activeHotspot.isNotEmpty) ...[
                _sectionTitle('Hotspot', activeHotspot.length, Colors.blue),
                ...activeHotspot.map((a) => _card(a, isUM: false)),
              ],
              if (activeUM.isNotEmpty) ...[
                _sectionTitle('User Manager', activeUM.length, Colors.purple),
                ...activeUM.map((a) => _card(a, isUM: true)),
              ],
              if (activeHotspot.isEmpty && activeUM.isEmpty)
                const Padding(padding: EdgeInsets.all(40), child: Center(child: Text('لا يوجد متصلين', style: TextStyle(color: Colors.black54)))),
            ],
          ),
    ));
  }
  Widget _sectionTitle(String title, int count, Color color) {
    return Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(children: [
      Container(width: 4, height: 18, color: color),
      const SizedBox(width: 8),
      Text('$title ($count)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: color)),
    ]));
  }
  Widget _card(Map<String, String> a, {required bool isUM}) {
    final user = isUM ? (a['user'] ?? a['username'] ?? '—') : (a['user'] ?? '—');
    final addr = a['address'] ?? '—';
    final uptime = a['uptime'] ?? '—';
    final bIn = int.tryParse(a['bytes-in'] ?? '0') ?? 0;
    final bOut = int.tryParse(a['bytes-out'] ?? '0') ?? 0;
    final used = '${((bIn + bOut) / 1048576).toStringAsFixed(1)} ميجا';
    final nm = user.toLowerCase();
    final profile = isUM ? (a['profile'] ?? '—') : (hotspotUsersMap[nm]?['profile'] ?? '—');
    final remaining = _formatRemaining(a, isUM: isUM);
    return Card(color: Colors.white, margin: const EdgeInsets.only(bottom: 8), child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.wifi, color: isUM ? Colors.purple : Colors.green, size: 22),
          const SizedBox(width: 8),
          Expanded(child: Text(user, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: isUM ? Colors.purple : Colors.blue, borderRadius: BorderRadius.circular(8)),
            child: Text(isUM ? 'UM' : 'Hotspot', style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.red),
            tooltip: 'طرد المتصل',
            onPressed: () => _kick(a, isUM: isUM),
          ),
        ]),
        const Divider(height: 16),
        _infoRow('IP', addr),
        _infoRow('الباقة', profile),
        _infoRow('متصل منذ', uptime),
        _infoRow('متبقٍ', remaining),
        _infoRow('مستهلك', used),
      ]),
    ));
  }
  Widget _infoRow(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(children: [
      SizedBox(width: 80, child: Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54, fontWeight: FontWeight.w600))),
      Expanded(child: Text(value, style: const TextStyle(fontSize: 13, color: Colors.black87, fontWeight: FontWeight.bold))),
    ]),
  );
}
