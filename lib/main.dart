import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'mikrotik.dart';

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
      home: const LoginScreen(),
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
    final newRouter = SavedRouter(name: nameController.text, ip: ipController.text, user: userController.text, pass: passController.text);
    final prefs = await SharedPreferences.getInstance();
    savedRouters.add(newRouter);
    await prefs.setString('saved_routers', jsonEncode(savedRouters.map((e) => e.toJson()).toList()));
    setState(() {});
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم الحفظ بنجاح')));
  }

  Future<void> connect() async {
    if (ipController.text.isEmpty) return setState(() => status = 'اكتب IP الراوتر');
    setState(() { busy = true; status = 'جاري الاتصال...'; });

    final result = await MtApi.instance.login(ipController.text.trim(), userController.text.trim(), passController.text.trim());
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
                Text('Nyala - أحمد - V12.7', style: TextStyle(fontSize: 14, color: Colors.white70)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(12.0),
              child: Row(children: [
                _topButton('Login 🔐', true, () {}),
                const SizedBox(width: 8),
                _topButton('المحفوظة 📡', false, () { showModalBottomSheet(context: context, builder: (ctx) => _buildSavedList(ctx)); }),
                const SizedBox(width: 8),
                _topButton('سكان 🔍', false, () { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('قيد التطوير'))); }),
              ]),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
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
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2e9e5b), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                          child: busy ? const CircularProgressIndicator(color: Colors.white) : const Text('اتصال', style: TextStyle(fontSize: 18, color: Colors.white)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(child: Text(status, style: const TextStyle(color: Colors.orange))),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity, height: 50,
                        child: ElevatedButton(
                          onPressed: saveRouter,
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF6A4C93), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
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

  Widget _buildSavedList(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16), height: 400, color: const Color(0xFFF5F5F0),
      child: Column(children: [
        const Text('الراوترات المحفوظة', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.black87)),
        const SizedBox(height: 10),
        Expanded(child: savedRouters.isEmpty ? const Center(child: Text('لا توجد راوترات محفوظة')) : ListView.builder(
          itemCount: savedRouters.length,
          itemBuilder: (context, index) {
            final r = savedRouters[index];
            return Card(
              color: Colors.white,
              child: ListTile(
                title: Text(r.name.isEmpty ? r.ip : r.name, style: const TextStyle(color: Colors.black87)),
                subtitle: Text(r.ip, style: const TextStyle(color: Colors.black54)),
                trailing: IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () async {
                  final prefs = await SharedPreferences.getInstance();
                  savedRouters.removeAt(index);
                  await prefs.setString('saved_routers', jsonEncode(savedRouters.map((e) => e.toJson()).toList()));
                  setState(() {}); Navigator.pop(context);
                }),
                onTap: () {
                  ipController.text = r.ip; userController.text = r.user; passController.text = r.pass; nameController.text = r.name;
                  Navigator.pop(context);
                },
              ),
            );
          },
        )),
      ]),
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
                width: double.infinity, padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: [Color(0xFF6A4C93), Color(0xFF8E44AD)], begin: Alignment.topCenter, end: Alignment.bottomCenter),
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
                          const SizedBox(height: 20),
                          const Text('📡 البند 2 - هوسبوت', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
                          const SizedBox(height: 10),
                          _menuItem('👥 المشتركين والباقات', 'المشتركين = الكروت - الباقات = البروفايلات', onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const SubscribersScreen()));
                          }),
                          _menuItem('🎫 بطاقة واحدة', 'إنشاء كرت واحد'),
                          _menuItem('⚡ طباعة سريعة', 'إنشاء كروت سريعة (تزامن)', onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const BulkCreateScreen()));
                          }),
                          _menuItem('✨ طباعة متقدمة', 'المعاينة فوق أفقي - الطباعة تحت طولي - زر الحقن برة', isSpecial: true, onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (_) => const AdvancedPrintScreen()));
                          }),
                          _menuItem('🔐 الصلاحيات', 'تفعيل المراقبة وتنزيل السكربتات'),
                          const SizedBox(height: 20),
                          SizedBox(
                            width: double.infinity, height: 50,
                            child: ElevatedButton(
                              onPressed: () {
                                MtApi.instance.disconnect();
                                Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
                              },
                              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFC0392B), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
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
        color: Colors.white, borderRadius: BorderRadius.circular(12),
        border: isSpecial ? Border.all(color: const Color(0xFFFFD700), width: 1.5) : null,
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        title: Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: Colors.black54)),
        trailing: const Icon(Icons.arrow_back_ios, size: 16, color: Colors.black38),
        onTap: onTap ?? () { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('قيد التطوير'))); },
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

class _SubscribersScreenState extends State<SubscribersScreen> with SingleTickerProviderStateMixin {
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

    try { u = await MtApi.instance.getUsers(); } catch (e) { print('Users error: $e'); }
    try { p = await MtApi.instance.getProfiles(); } catch (e) { print('Profiles error: $e'); }
    try { a = await MtApi.instance.getActiveUsers(); } catch (e) { print('Active error: $e'); }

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

  int get totalCount => users.length;
  int get expiredCount => users.where((u) => u['disabled'] == 'true' && (u['comment'] ?? '').contains('exp=')).length;
  int get usedCount => users.where((u) {
        final bIn = int.tryParse(u['bytes-in'] ?? '0') ?? 0;
        final bOut = int.tryParse(u['bytes-out'] ?? '0') ?? 0;
        return bIn > 0 || bOut > 0;
      }).length;
  int get disabledCount => users.where((u) => u['disabled'] == 'true').length;
  int get openCount => users.where((u) => (u['limit-uptime'] == '0s' || u['limit-uptime'] == '')).length;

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
      final hasExpired = (u['comment'] ?? '').contains('exp=');
      final bIn = int.tryParse(u['bytes-in'] ?? '0') ?? 0;
      final bOut = int.tryParse(u['bytes-out'] ?? '0') ?? 0;
      final hasUsage = isOnline || bIn > 0 || bOut > 0;
      final isOpen = (u['limit-uptime'] == '0s' || u['limit-uptime'] == '');

      if (currentFilter == 'active') return isOnline;
      if (currentFilter == 'expired') return isDisabled && hasExpired;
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
        print('Failed to $action user $id: $e');
      }

      if (mounted) {
        setState(() {
          processMessage = 'تمت $completed من $total...';
        });
      }

      await Future.delayed(const Duration(milliseconds: 100));
    }

    if (mounted) {
      setState(() => isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('النتيجة: تم $completed، فشل $failed'),
          backgroundColor: failed > 0 ? Colors.orange : Colors.green,
        ),
      );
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
      builder: (context) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: Colors.white,
            title: Text(isEdit ? 'تعديل الباقة' : 'إضافة باقة جديدة', style: const TextStyle(color: Colors.black87)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'اسم الباقة', labelStyle: TextStyle(color: Colors.black54)), style: const TextStyle(color: Colors.black87)),
                TextField(controller: rateCtrl, decoration: const InputDecoration(labelText: 'السرعة (رفع/تنزيل)', labelStyle: TextStyle(color: Colors.black54)), style: const TextStyle(color: Colors.black87), textDirection: TextDirection.ltr),
                TextField(controller: usersCtrl, decoration: const InputDecoration(labelText: 'عدد الأجهزة', labelStyle: TextStyle(color: Colors.black54)), style: const TextStyle(color: Colors.black87), keyboardType: TextInputType.number),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
              ElevatedButton(
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) return;
                  Navigator.pop(context);
                  setState(() => loading = true);
                  try {
                    if (isEdit) await MtApi.instance.updateProfile(profile['.id']!, name, rateCtrl.text.trim(), usersCtrl.text.trim());
                    else await MtApi.instance.addProfile(name, rateCtrl.text.trim(), usersCtrl.text.trim());
                    fetchData();
                  } catch (e) {
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e')));
                      setState(() => loading = false);
                    }
                  }
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showEditUserDialog(Map<String, String> user) {
    final profileCtrl = TextEditingController(text: user['profile']);
    final passwordCtrl = TextEditingController(text: user['password']);
    final commentCtrl = TextEditingController(text: user['comment']);

    showDialog(
      context: context,
      builder: (context) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: AlertDialog(
            backgroundColor: Colors.white,
            title: Text('تعديل: ${user['name']}', style: const TextStyle(color: Colors.black87)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: profiles.any((p) => p['name'] == profileCtrl.text) ? profileCtrl.text : null,
                    decoration: const InputDecoration(labelText: 'الباقة', labelStyle: TextStyle(color: Colors.black54)),
                    dropdownColor: Colors.white,
                    items: profiles.map((p) => DropdownMenuItem(value: p['name'], child: Text(p['name'] ?? '', style: const TextStyle(color: Colors.black87)))).toList(),
                    onChanged: (val) => profileCtrl.text = val ?? '',
                  ),
                  const SizedBox(height: 10),
                  TextField(controller: passwordCtrl, decoration: const InputDecoration(labelText: 'كلمة السر', labelStyle: TextStyle(color: Colors.black54)), style: const TextStyle(color: Colors.black87)),
                  const SizedBox(height: 10),
                  TextField(controller: commentCtrl, decoration: const InputDecoration(labelText: 'الملاحظات', labelStyle: TextStyle(color: Colors.black54)), style: const TextStyle(color: Colors.black87)),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء', style: TextStyle(color: Colors.grey))),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context);
                  setState(() => loading = true);
                  try {
                    await MtApi.instance.updateUser(user['.id']!, profileCtrl.text, passwordCtrl.text, commentCtrl.text);
                    fetchData();
                  } catch (e) {
                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ: $e')));
                    setState(() => loading = false);
                  }
                },
                child: const Text('حفظ'),
              ),
            ],
          ),
        );
      },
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
              Tab(text: 'الباقات (البروفايلات)'),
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
                    Text('تم تحديد ${selectedUserIds.length}', style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.bold)),
                    IconButton(
                      icon: const Icon(Icons.delete, color: Colors.red),
                      onPressed: () => executeAction('delete', selectedUserIds.toList()),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh, color: Colors.green),
                      onPressed: () => executeAction('reset', selectedUserIds.toList()),
                    ),
                    IconButton(
                      icon: const Icon(Icons.block, color: Colors.orange),
                      onPressed: () => executeAction('disable', selectedUserIds.toList()),
                    ),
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
                    Text(processMessage, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ],
                ),
              )
            : TabBarView(
                controller: _tabController,
                children: [
                  // ===== تاب المشتركين =====
                  Column(
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.all(8),
                        child: Row(
                          children: [
                            _buildStatBox('الكل', totalCount, Colors.grey, 'all'),
                            const SizedBox(width: 8),
                            _buildStatBox('منتهي', expiredCount, Colors.redAccent, 'expired'),
                            const SizedBox(width: 8),
                            _buildStatBox('مستخدم', usedCount, Colors.teal, 'used'),
                            const SizedBox(width: 8),
                            _buildStatBox('معطل', disabledCount, Colors.blueGrey, 'disabled'),
                            const SizedBox(width: 8),
                            _buildStatBox('مفتوح', openCount, Colors.orange, 'open'),
                          ],
                        ),
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          children: [
                            _filterChip('الكل', 'all'),
                            _filterChip('متصل الآن', 'active'),
                            _filterChip('غير مستخدم', 'unused'),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                style: const TextStyle(color: Colors.black87),
                                decoration: InputDecoration(
                                  hintText: 'بحث...',
                                  prefixIcon: const Icon(Icons.search, color: Colors.black54),
                                  filled: true,
                                  fillColor: Colors.white,
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onChanged: (val) => setState(() => searchQuery = val),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10)),
                              child: DropdownButton<String>(
                                value: searchField,
                                underline: const SizedBox(),
                                dropdownColor: Colors.white,
                                icon: const Icon(Icons.filter_list, color: Colors.black54),
                                items: const [
                                  DropdownMenuItem(value: 'name', child: Text('بالاسم', style: TextStyle(color: Colors.black87))),
                                  DropdownMenuItem(value: 'profile', child: Text('بالباقة', style: TextStyle(color: Colors.black87))),
                                  DropdownMenuItem(value: 'comment', child: Text('بالملاحظات', style: TextStyle(color: Colors.black87))),
                                  DropdownMenuItem(value: 'all', child: Text('الكل', style: TextStyle(color: Colors.black87))),
                                ],
                                onChanged: (val) => setState(() => searchField = val ?? 'name'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: CheckboxListTile(
                          title: const Text('تحديد الكل (الظاهر فقط)', style: TextStyle(color: Colors.black87)),
                          value: filtered.isNotEmpty && selectedUserIds.containsAll(filtered.map((u) => u['.id'])),
                          onChanged: (val) {
                            if (val == true) {
                              setState(() {
                                selectedUserIds.addAll(filtered.map((u) => u['.id']!).toList());
                              });
                            } else {
                              setState(() {
                                selectedUserIds.clear();
                              });
                            }
                          },
                          controlAffinity: ListTileControlAffinity.leading,
                          dense: true,
                        ),
                      ),
                      Expanded(
                        child: loading
                            ? const Center(child: CircularProgressIndicator())
                            : filtered.isEmpty
                                ? const Center(child: Text('لا يوجد مشتركين مطابقين للبحث'))
                                : ListView.builder(
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    itemCount: filtered.length,
                                    itemBuilder: (context, index) {
                                      final user = filtered[index];
                                      final isSelected = selectedUserIds.contains(user['.id']);
                                      final isDisabled = user['disabled'] == 'true';

                                      final name = (user['name'] ?? '').trim().toLowerCase();
                                      final isOnline = activeUsers.any((a) {
                                        final activeName = (a['user'] ?? '').trim().toLowerCase();
                                        return activeName == name;
                                      });

                                      final bytesIn = int.tryParse(user['bytes-in'] ?? '0') ?? 0;
                                      final bytesOut = int.tryParse(user['bytes-out'] ?? '0') ?? 0;
                                      final totalBytes = bytesIn + bytesOut;

                                      final limitBytes = int.tryParse(user['limit-bytes-total'] ?? '0') ?? 0;
                                      final remainingBytes = limitBytes > totalBytes ? limitBytes - totalBytes : 0;

                                      String formatMB(int bytes) => '${(bytes / 1048576).toStringAsFixed(1)} ميجا';

                                      final comment = user['comment'] ?? '';
                                      final expIndex = comment.indexOf('exp=');
                                      String expTime = 'غير محدد';
                                      if (expIndex >= 0) {
                                        final endIdx = comment.indexOf(' |', expIndex);
                                        expTime = comment.substring(expIndex + 4, endIdx > 0 ? endIdx : comment.length);
                                      }

                                      return Card(
                                        color: Colors.white,
                                        margin: const EdgeInsets.only(bottom: 8),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(10),
                                          side: BorderSide(
                                            color: isSelected ? const Color(0xFF6A4C93) : Colors.transparent,
                                            width: 2,
                                          ),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Checkbox(
                                                    value: isSelected,
                                                    onChanged: (val) {
                                                      setState(() {
                                                        if (val == true) selectedUserIds.add(user['.id']!);
                                                        else selectedUserIds.remove(user['.id']);
                                                      });
                                                    },
                                                  ),
                                                  Text(user['name'] ?? 'بدون اسم', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
                                                  const Spacer(),
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                    decoration: BoxDecoration(
                                                      color: isDisabled ? Colors.grey : (isOnline ? Colors.green : Colors.blue),
                                                      borderRadius: BorderRadius.circular(20),
                                                    ),
                                                    child: Text(
                                                      isDisabled ? 'معطل' : (isOnline ? 'متصل' : 'يعمل'),
                                                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const Divider(),
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text('الباقة: ${user['profile']}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.black87)),
                                                  const Icon(Icons.vpn_key, color: Colors.orange, size: 18),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text('المتبقي: ${limitBytes > 0 ? formatMB(remainingBytes) : 'مفتوح'}', style: const TextStyle(color: Colors.blue)),
                                                  Text('المستهلك: ${formatMB(totalBytes)}', style: const TextStyle(color: Colors.blueGrey)),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text('الصلاحية: ${user['limit-uptime'] ?? 'مفتوح'}', style: const TextStyle(color: Colors.green, fontSize: 12)),
                                                  Text('الانتهاء: $expTime', style: const TextStyle(color: Colors.red, fontSize: 12)),
                                                ],
                                              ),
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.end,
                                                children: [
                                                  IconButton(
                                                    icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                                                    onPressed: () => _showEditUserDialog(user),
                                                  ),
                                                  IconButton(
                                                    icon: const Icon(Icons.refresh, color: Colors.green, size: 20),
                                                    onPressed: () => executeAction('reset', [user['.id']!]),
                                                  ),
                                                  IconButton(
                                                    icon: const Icon(Icons.delete, color: Colors.red, size: 20),
                                                    onPressed: () => executeAction('delete', [user['.id']!]),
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
                            prefixIcon: const Icon(Icons.search, color: Colors.black54),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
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
                                    padding: const EdgeInsets.symmetric(horizontal: 8),
                                    itemCount: profiles.length,
                                    itemBuilder: (context, index) {
                                      final profile = profiles[index];
                                      return Card(
                                        color: Colors.white,
                                        margin: const EdgeInsets.only(bottom: 8),
                                        child: Padding(
                                          padding: const EdgeInsets.all(12),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text(profile['name'] ?? 'بدون اسم', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87)),
                                                  ElevatedButton(
                                                    onPressed: () => _showPackageDialog(profile),
                                                    style: ElevatedButton.styleFrom(
                                                      backgroundColor: const Color(0xFFD1A3FF),
                                                      foregroundColor: Colors.black,
                                                      padding: const EdgeInsets.symmetric(horizontal: 12),
                                                      minimumSize: const Size(0, 30),
                                                    ),
                                                    child: const Text('تعديل'),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 8),
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Text('السرعة: ${profile['rate-limit'] ?? 'مفتوح'}', style: const TextStyle(color: Colors.black54)),
                                                  Text('المتشاركون: ${profile['shared-users'] ?? '1'}', style: const TextStyle(color: Colors.black54)),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              const Text('نظام الصلاحية: مفعل', style: const TextStyle(color: Colors.green, fontSize: 12)),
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
      onTap: () {
        setState(() {
          currentFilter = filterValue;
        });
      },
      child: Container(
        width: 90,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.2) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isSelected ? color : Colors.grey.shade300, width: 2),
        ),
        child: Column(
          children: [
            Text(title, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
            const SizedBox(height: 4),
            Text('$count', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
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
        labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.black54),
      ),
    );
  }
}

// ==========================================
// شاشة إنشاء كروت جماعي (سريعة - تزامن)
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
  final sizeCtrl = TextEditingController(text: '2');
  final batchCtrl = TextEditingController(text: '1');

  String profile = '';
  String durationUnit = 'h';
  String sizeUnit = 'G';
  String passwordMode = 'same';

  List<Map<String, String>> profiles = [];
  bool loading = true;
  bool generating = false;
  String status = '';
  int completed = 0;
  int failed = 0;
  int total = 0;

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
      if (mounted) setState(() { loading = false; status = 'فشل تحميل الباقات: $e'; });
    }
  }

  Future<void> _create() async {
    if (generating) return;
    if (profile.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اختر باقة')));
      return;
    }

    final count = int.tryParse(countCtrl.text.trim()) ?? 0;
    if (count < 1 || count > 10000) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('العدد يجب أن يكون بين 1 و 10000')));
      return;
    }

    final codeLen = int.tryParse(codeLenCtrl.text.trim()) ?? 8;
    final passLen = int.tryParse(passLenCtrl.text.trim()) ?? 6;
    final durVal = int.tryParse(durationCtrl.text.trim()) ?? 0;
    final sizeVal = int.tryParse(sizeCtrl.text.trim()) ?? 0;

    setState(() {
      generating = true;
      status = 'جاري تجهيز الأكواد...';
      completed = 0;
      failed = 0;
      total = count;
    });

    try {
      await MtApi.instance.refreshKnownCodes();
      final codes = MtApi.instance.generateUniqueCodes(count, codeLen);

      final sizeBytes = sizeUnit == 'G' ? sizeVal * 1073741824 : sizeVal * 1048576;
      final uptimeStr = '${durVal}${durationUnit}';
      final emailStr = '$uptimeStr.${sizeVal}${sizeUnit}@nobind.vst';
      final commentBase = 'B:${batchCtrl.text}';

      final vouchers = <Map<String, String>>[];
      for (final code in codes) {
        final pass = switch (passwordMode) {
          'random' => MtApi.instance.generateUniqueCodes(1, passLen).first,
          'empty' => '',
          _ => code,
        };
        vouchers.add({
          'name': code,
          'password': pass,
          'profile': profile,
          'email': emailStr,
          'comment': commentBase,
          'limit-uptime': uptimeStr,
          if (sizeBytes > 0) 'limit-bytes-total': sizeBytes.toString(),
        });
      }

      setState(() => status = 'جاري الإرسال للراوتر (0/$count)...');
      final created = await MtApi.instance.createVouchersBulk(
        vouchers,
        (c, t, f) {
          if (mounted) {
            setState(() {
              completed = c;
              failed = f;
              status = 'جاري الإرسال ($c / $t)...';
            });
          }
        },
        batchSize: 50,
      );

      if (mounted) {
        setState(() {
          generating = false;
          status = 'تم: نجح $created كرت، فشل ${count - created} كرت.';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم إنشاء $created كرت من أصل $count'),
            backgroundColor: created == count ? Colors.green : Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          generating = false;
          status = 'خطأ: $e';
        });
      }
    }
  }

  @override
  void dispose() {
    countCtrl.dispose();
    codeLenCtrl.dispose();
    passLenCtrl.dispose();
    durationCtrl.dispose();
    sizeCtrl.dispose();
    batchCtrl.dispose();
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
          title: const Text('إنشاء كروت جماعي', style: TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF6A4C93),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (profiles.isEmpty)
              const Text('لا توجد باقات. أضف باقة أولاً.', style: TextStyle(color: Colors.red))
            else ...[
              DropdownButtonFormField<String>(
                value: profile.isEmpty ? null : profile,
                decoration: const InputDecoration(labelText: 'الباقة', filled: true, fillColor: Colors.white),
                items: profiles.map((p) => DropdownMenuItem(value: p['name'], child: Text(p['name'] ?? ''))).toList(),
                onChanged: generating ? null : (v) => setState(() => profile = v ?? ''),
              ),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: countCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'عدد الكروت', filled: true, fillColor: Colors.white), enabled: !generating)),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: batchCtrl, decoration: const InputDecoration(labelText: 'رقم الطبعة', filled: true, fillColor: Colors.white), enabled: !generating)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: codeLenCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'طول الكود', filled: true, fillColor: Colors.white), enabled: !generating)),
                const SizedBox(width: 8),
                Expanded(child: TextField(controller: passLenCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'طول الباسورد', filled: true, fillColor: Colors.white), enabled: !generating)),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: durationCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المدة', filled: true, fillColor: Colors.white), enabled: !generating)),
                const SizedBox(width: 8),
                Expanded(child: DropdownButtonFormField<String>(
                  value: durationUnit,
                  decoration: const InputDecoration(labelText: 'الوحدة', filled: true, fillColor: Colors.white),
                  items: const [DropdownMenuItem(value: 'h', child: Text('ساعة')), DropdownMenuItem(value: 'd', child: Text('يوم'))],
                  onChanged: generating ? null : (v) => setState(() => durationUnit = v ?? 'h'),
                )),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: sizeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الحجم', filled: true, fillColor: Colors.white), enabled: !generating)),
                const SizedBox(width: 8),
                Expanded(child: DropdownButtonFormField<String>(
                  value: sizeUnit,
                  
// ==========================================
// شاشة إنشاء كروت جماعي + تصدير PDF (شريط طويل)
// ==========================================
class BulkCreateScreen extends StatefulWidget {
  const BulkCreateScreen({super.key});
  @override
  State<BulkCreateScreen> createState() => _BulkCreateScreenState();
}

class _BulkCreateScreenState extends State<BulkCreateScreen> {
  final countCtrl = TextEditingController(text: '120');
  final codeLenCtrl = TextEditingController(text: '10');
  final passLenCtrl = TextEditingController(text: '6');
  final durationCtrl = TextEditingController(text: '5');
  final sizeCtrl = TextEditingController(text: '2');
  final batchCtrl = TextEditingController(text: '1');
  final networkCtrl = TextEditingController(text: 'VISATIK NET');

  String profile = '';
  String durationUnit = 'h';
  String sizeUnit = 'G';
  String passwordMode = 'same';

  int columns = 4;
  int rows = 30;

  List<Map<String, String>> profiles = [];
  List<Map<String, String>> createdCards = [];
  bool loading = true;
  bool generating = false;
  String status = '';
  int completed = 0;
  int failed = 0;
  int total = 0;

  static const _cardsStorageKey = 'bulk_created_cards_v1';

  @override
  void initState() {
    super.initState();
    _loadProfiles();
    _loadCards();
  }

  Future<void> _loadCards() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cardsStorageKey);
      if (raw == null) return;
      final data = jsonDecode(raw) as List;
      if (mounted) {
        setState(() {
          createdCards =
              data.map((e) => Map<String, String>.from(e as Map)).toList();
        });
      }
    } catch (_) {}
  }

  Future<void> _saveCards() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cardsStorageKey, jsonEncode(createdCards));
    } catch (_) {}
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
      if (mounted) {
        setState(() {
          loading = false;
          status = 'فشل تحميل الباقات: $e';
        });
      }
    }
  }

  Future<void> _create() async {
    if (generating) return;
    if (profile.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('اختر باقة')));
      return;
    }

    final count = int.tryParse(countCtrl.text.trim()) ?? 0;
    if (count < 1 || count > 10000) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('العدد يجب أن يكون بين 1 و 10000')));
      return;
    }

    final networkName = networkCtrl.text.trim();
    if (networkName.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('اكتب اسم الشبكة')));
      return;
    }

    final codeLen = int.tryParse(codeLenCtrl.text.trim()) ?? 10;
    final passLen = int.tryParse(passLenCtrl.text.trim()) ?? 6;
    final durVal = int.tryParse(durationCtrl.text.trim()) ?? 0;
    final sizeVal = int.tryParse(sizeCtrl.text.trim()) ?? 0;

    setState(() {
      generating = true;
      status = 'جاري تجهيز الأكواد...';
      completed = 0;
      failed = 0;
      total = count;
    });

    try {
      await MtApi.instance.refreshKnownCodes();
      final codes = MtApi.instance.generateUniqueCodes(count, codeLen);

      final sizeBytes =
          sizeUnit == 'G' ? sizeVal * 1073741824 : sizeVal * 1048576;
      final uptimeStr = '${durVal}${durationUnit}';
      final emailStr = '$uptimeStr.${sizeVal}${sizeUnit}@nobind.vst';
      final commentBase = 'B:${batchCtrl.text}';

      final vouchers = <Map<String, String>>[];
      final pendingCards = <Map<String, String>>[];

      for (final code in codes) {
        final pass = switch (passwordMode) {
          'random' => MtApi.instance.generateUniqueCodes(1, passLen).first,
          'empty' => '',
          _ => code,
        };
        vouchers.add({
          'name': code,
          'password': pass,
          'profile': profile,
          'email': emailStr,
          'comment': commentBase,
          'limit-uptime': uptimeStr,
          if (sizeBytes > 0) 'limit-bytes-total': sizeBytes.toString(),
        });
        pendingCards.add({
          'code': code,
          'password': pass,
          'network': networkName,
          'duration': uptimeStr,
          'size': '${sizeVal}${sizeUnit}',
          'profile': profile,
        });
      }

      setState(() => status = 'جاري الإرسال للراوتر (0/$count)...');
      final created = await MtApi.instance.createVouchersBulk(
        vouchers,
        (c, t, f) {
          if (mounted) {
            setState(() {
              completed = c;
              failed = f;
              status = 'جاري الإرسال ($c / $t)...';
            });
          }
        },
        batchSize: 50,
      );

      final successfulCards = pendingCards.take(created).toList();
      createdCards.addAll(successfulCards);
      await _saveCards();

      if (mounted) {
        setState(() {
          generating = false;
          status =
              'تم: نجح $created / $count. المجموع المحفوظ: ${createdCards.length}';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم إنشاء $created كرت. اضغط "تصدير PDF"'),
            backgroundColor: created == count ? Colors.green : Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          generating = false;
          status = 'خطأ: $e';
        });
      }
    }
  }

  Future<void> _exportPdf() async {
    if (createdCards.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('لا توجد كروت محفوظة')));
      return;
    }
    setState(() => status = 'جاري تجهيز PDF...');
    try {
      final bytes = await _buildPdf(createdCards);
      await Printing.layoutPdf(onLayout: (_) async => bytes);
      setState(() => status = 'تم إرسال PDF للطباعة');
    } catch (e) {
      setState(() => status = 'فشل PDF: $e');
    }
  }

  Future<void> _clearCards() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('مسح الكروت المحفوظة'),
        content: const Text(
            'هذا يمسح السجل المحلي فقط. الكروت تبقى في الراوتر. هل تريد المتابعة؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('مسح')),
        ],
      ),
    );
    if (ok != true) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_cardsStorageKey);
    setState(() => createdCards.clear());
  }

  Future<Uint8List> _buildPdf(List<Map<String, String>> cards) async {
    pw.Font arabicFont;
    pw.Font latinFont;
    try {
      final aData = await rootBundle.load('assets/fonts/Arabic.ttf');
      final lData = await rootBundle.load('assets/fonts/Latin.ttf');
      arabicFont = pw.Font.ttf(aData);
      latinFont = pw.Font.ttf(lData);
    } catch (_) {
      arabicFont = pw.Font.helvetica();
      latinFont = pw.Font.helvetica();
    }

    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(
        base: arabicFont,
        bold: arabicFont,
        fontFallback: [latinFont],
      ),
    );

    final perPage = columns * rows;
    final pages = (cards.length / perPage).ceil();

    const margin = 6.0 * PdfPageFormat.mm;
    final pageH = PdfPageFormat.a4.height - margin * 2;
    final cardH = pageH / rows;

    for (int p = 0; p < pages; p++) {
      final part = cards.skip(p * perPage).take(perPage).toList();
      final actualRows = (part.length / columns).ceil();

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(margin),
          build: (_) => pw.Column(
            children: [
              for (int r = 0; r < actualRows; r++)
                pw.Expanded(
                  child: pw.Row(
                    children: [
                      for (int c = 0; c < columns; c++)
                        pw.Expanded(
                          child: (r * columns + c) < part.length
                              ? _cardWidget(
                                  part[r * columns + c], latinFont, cardH)
                              : pw.SizedBox(),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return pdf.save();
  }

  pw.Widget _cardWidget(
      Map<String, String> card, pw.Font latinFont, double cardH) {
    final code = card['code'] ?? '';
    final password = card['password'] ?? '';
    final network = card['network'] ?? '';
    final duration = card['duration'] ?? '';
    final size = card['size'] ?? '';
    final showPassword = password.isNotEmpty && password != code;

    final baseFont = cardH < 15
        ? 7.0
        : cardH < 20
            ? 9.0
            : cardH < 30
                ? 11.0
                : cardH < 50
                    ? 14.0
                    : 18.0;
    final smallFont = baseFont * 0.45;

    final infoParts = <String>[];
    if (network.isNotEmpty) infoParts.add(network);
    if (duration.isNotEmpty) infoParts.add(duration);
    if (size.isNotEmpty) infoParts.add(size);
    final infoText = infoParts.join('  •  ');

    return pw.Container(
      margin: const pw.EdgeInsets.all(0.4),
      padding: const pw.EdgeInsets.symmetric(horizontal: 2, vertical: 0.5),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(width: 0.4),
        borderRadius: pw.BorderRadius.circular(1),
      ),
      child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly,
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          if (infoText.isNotEmpty)
            pw.Expanded(
              flex: 1,
              child: pw.Center(
                child: pw.FittedBox(
                  child: pw.Text(
                    infoText,
                    style: pw.TextStyle(fontSize: smallFont),
                  ),
                ),
              ),
            ),
          pw.Expanded(
            flex: 4,
            child: pw.Center(
              child: pw.FittedBox(
                child: pw.Text(
                  code,
                  textDirection: pw.TextDirection.ltr,
                  style: pw.TextStyle(
                    font: latinFont,
                    fontSize: baseFont,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
          if (showPassword)
            pw.Expanded(
              flex: 1,
              child: pw.Center(
                child: pw.FittedBox(
                  child: pw.Text(
                    'PW: $password',
                    textDirection: pw.TextDirection.ltr,
                    style:
                        pw.TextStyle(font: latinFont, fontSize: smallFont),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    countCtrl.dispose();
    codeLenCtrl.dispose();
    passLenCtrl.dispose();
    durationCtrl.dispose();
    sizeCtrl.dispose();
    batchCtrl.dispose();
    networkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final cardsPerPage = columns * rows;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F5F0),
        appBar: AppBar(
          title: const Text('إنشاء كروت جماعي',
              style: TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF6A4C93),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (profiles.isEmpty)
              const Text('لا توجد باقات. أضف باقة أولاً.',
                  style: TextStyle(color: Colors.red))
            else ...[
              TextField(
                controller: networkCtrl,
                decoration: const InputDecoration(
                    labelText: 'اسم الشبكة',
                    filled: true,
                    fillColor: Colors.white),
                enabled: !generating,
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: profile.isEmpty ? null : profile,
                decoration: const InputDecoration(
                    labelText: 'الباقة',
                    filled: true,
                    fillColor: Colors.white),
                items: profiles
                    .map((p) => DropdownMenuItem(
                        value: p['name'], child: Text(p['name'] ?? '')))
                    .toList(),
                onChanged: generating
                    ? null
                    : (v) => setState(() => profile = v ?? ''),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                    child: TextField(
                  controller: countCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'عدد الكروت',
                      filled: true,
                      fillColor: Colors.white),
                  enabled: !generating,
                )),
                const SizedBox(width: 8),
                Expanded(
                    child: TextField(
                  controller: batchCtrl,
                  decoration: const InputDecoration(
                      labelText: 'رقم الطبعة',
                      filled: true,
                      fillColor: Colors.white),
                  enabled: !generating,
                )),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                    child: TextField(
                  controller: codeLenCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'طول الكود',
                      filled: true,
                      fillColor: Colors.white),
                  enabled: !generating,
                )),
                const SizedBox(width: 8),
                Expanded(
                    child: TextField(
                  controller: passLenCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'طول الباسورد',
                      filled: true,
                      fillColor: Colors.white),
                  enabled: !generating,
                )),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                    child: TextField(
                  controller: durationCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'المدة',
                      filled: true,
                      fillColor: Colors.white),
                  enabled: !generating,
                )),
                const SizedBox(width: 8),
                Expanded(
                    child: DropdownButtonFormField<String>(
                  value: durationUnit,
                  decoration: const InputDecoration(
                      labelText: 'الوحدة',
                      filled: true,
                      fillColor: Colors.white),
                  items: const [
                    DropdownMenuItem(value: 'h', child: Text('ساعة')),
                    DropdownMenuItem(value: 'd', child: Text('يوم')),
                  ],
                  onChanged: generating
                      ? null
                      : (v) => setState(() => durationUnit = v ?? 'h'),
                )),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                    child: TextField(
                  controller: sizeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                      labelText: 'الحجم',
                      filled: true,
                      fillColor: Colors.white),
                  enabled: !generating,
                )),
                const SizedBox(width: 8),
                Expanded(
                    child: DropdownButtonFormField<String>(
                  value: sizeUnit,
                  decoration: const InputDecoration(
                      labelText: 'الوحدة',
                      filled: true,
                      fillColor: Colors.white),
                  items: const [
                    DropdownMenuItem(value: 'G', child: Text('جيجا')),
                    DropdownMenuItem(value: 'M', child: Text('ميجا')),
                  ],
                  onChanged: generating
                      ? null
                      : (v) => setState(() => sizeUnit = v ?? 'G'),
                )),
              ]),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: passwordMode,
                decoration: const InputDecoration(
                    labelText: 'كلمة المرور',
                    filled: true,
                    fillColor: Colors.white),
                items: const [
                  DropdownMenuItem(value: 'same', child: Text('نفس الكود')),
                  DropdownMenuItem(value: 'random', child: Text('عشوائية')),
                  DropdownMenuItem(value: 'empty', child: Text('فارغة')),
                ],
                onChanged: generating
                    ? null
                    : (v) => setState(() => passwordMode = v ?? 'same'),
              ),

              const Divider(height: 30),
              const Text('إعدادات شبكة الطباعة (A4 طولي)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: columns,
                    decoration: const InputDecoration(
                        labelText: 'الأعمدة (1-6)',
                        filled: true,
                        fillColor: Colors.white),
                    items: List.generate(
                        6,
                        (i) => DropdownMenuItem(
                            value: i + 1, child: Text('${i + 1}'))),
                    onChanged: generating
                        ? null
                        : (v) => setState(() => columns = v ?? 4),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: rows,
                    decoration: const InputDecoration(
                        labelText: 'الصفوف (1-40)',
                        filled: true,
                        fillColor: Colors.white),
                    items: List.generate(
                        40,
                        (i) => DropdownMenuItem(
                            value: i + 1, child: Text('${i + 1}'))),
                    onChanged: generating
                        ? null
                        : (v) => setState(() => rows = v ?? 30),
                  ),
                ),
              ]),
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'النتيجة: $cardsPerPage كرت في الصفحة ($columns × $rows)',
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, color: Colors.black54),
                ),
              ),

              const SizedBox(height: 20),
              if (generating) ...[
                LinearProgressIndicator(
                    value: total > 0 ? completed / total : null),
                const SizedBox(height: 10),
                Center(
                    child: Text(status,
                        style: const TextStyle(fontWeight: FontWeight.bold))),
              ] else ...[
                ElevatedButton(
                  onPressed: _create,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2e9e5b),
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 55),
                  ),
                  child:
                      const Text('إنشاء الكروت', style: TextStyle(fontSize: 18)),
                ),
                if (status.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Center(
                        child: Text(status,
                            style: const TextStyle(color: Colors.orange))),
                  ),
              ],
              const SizedBox(height: 16),
              if (createdCards.isNotEmpty) ...[
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'لديك ${createdCards.length} كرت محفوظ للتصدير',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15),
                    textAlign: TextAlign.center,
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: generating ? null : _exportPdf,
                  icon: const Icon(Icons.picture_as_pdf),
                  label: const Text('تصدير PDF',
                      style: TextStyle(fontSize: 17)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade700,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 55),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: generating ? null : _clearCards,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('مسح الكروت المحفوظة'),
                  style: OutlinedButton.styleFrom(
                      minimumSize: const Size(double.infinity, 50)),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
// ==========================================
// شاشة الطباعة المتقدمة (السحب والإفلات + PDF بالصناديق)
// ==========================================
class AdvancedPrintScreen extends StatefulWidget {
  const AdvancedPrintScreen({super.key});
  @override
  State<AdvancedPrintScreen> createState() => _AdvancedPrintScreenState();
}

class _AdvancedPrintScreenState extends State<AdvancedPrintScreen> {
  Offset namePos = const Offset(30, 30);
  Offset codePos = const Offset(30, 90);
  Offset passPos = const Offset(30, 130);
  Offset timePos = const Offset(30, 170);
  Offset dataPos = const Offset(30, 210);

  String? backgroundPath;
  bool isGenerating = false;

  double previewWidth = 0;
  double previewHeight = 0;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F5F0),
        appBar: AppBar(
          title: const Text('الطباعة المتقدمة', style: TextStyle(color: Colors.white, fontSize: 22)),
          backgroundColor: const Color(0xFF6A4C93),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: Column(
          children: [
            Expanded(
              child: Container(
                margin: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1 / 1.414,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        previewWidth = constraints.maxWidth;
                        previewHeight = constraints.maxHeight;

                        return Stack(
                          clipBehavior: Clip.hardEdge,
                          children: [
                            Positioned.fill(
                              child: backgroundPath == null
                                  ? Center(
                                      child: Text(
                                        'خلفية القالب\n(اختر صورة)',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(color: Colors.grey.shade400, fontSize: 24),
                                      ),
                                    )
                                  : Image.file(File(backgroundPath!), fit: BoxFit.cover),
                            ),
                            _draggableItem('VISATIK NET', namePos, Colors.blue, (v) => setState(() => namePos = v), constraints),
                            _draggableItem('Code: 12345', codePos, Colors.green, (v) => setState(() => codePos = v), constraints),
                            _draggableItem('Pass: 67890', passPos, Colors.red, (v) => setState(() => passPos = v), constraints),
                            _draggableItem('Time: 5H', timePos, Colors.orange, (v) => setState(() => timePos = v), constraints),
                            _draggableItem('Data: 1GB', dataPos, Colors.purple, (v) => setState(() => dataPos = v), constraints),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _pickTemplateImage,
                      icon: const Icon(Icons.image, color: Colors.white),
                      label: const Text('الخلفية', style: TextStyle(color: Colors.white, fontSize: 17)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.grey.shade700,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: isGenerating ? null : _printPdf,
                      icon: isGenerating
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : const Icon(Icons.print, color: Colors.white),
                      label: Text(
                        isGenerating ? 'جاري...' : 'طباعة PDF',
                        style: const TextStyle(color: Colors.white, fontSize: 17),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2E9E5B),
                        padding: const EdgeInsets.symmetric(vertical: 15),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _draggableItem(
    String text,
    Offset position,
    Color borderColor,
    ValueChanged<Offset> onChanged,
    BoxConstraints constraints,
  ) {
    return Positioned(
      left: position.dx,
      top: position.dy,
      child: GestureDetector(
        onPanUpdate: (details) {
          final next = position + details.delta;
          final maxX = constraints.maxWidth - 130;
          final maxY = constraints.maxHeight - 45;
          onChanged(
            Offset(
              next.dx.clamp(0.0, maxX < 0 ? 0 : maxX),
              next.dy.clamp(0.0, maxY < 0 ? 0 : maxY),
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.85),
            border: Border.all(color: borderColor, width: 1.5),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            text,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.black87),
          ),
        ),
      ),
    );
  }

  Future<void> _pickTemplateImage() async {
    try {
      final picker = ImagePicker();
      final image = await picker.pickImage(source: ImageSource.gallery, maxWidth: 2000);
      if (image == null) return;
      setState(() {
        backgroundPath = image.path;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم تغيير خلفية القالب')));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('خطأ في اختيار الصورة: $e')));
    }
  }

  // تحويل اللون من Flutter إلى PdfColor
  PdfColor _toPdfColor(Color c) {
    return PdfColor(
      c.red / 255.0,
      c.green / 255.0,
      c.blue / 255.0,
    );
  }

  // بناء صندوق PDF بنفس شكل المعاينة (حد ملون + خلفية بيضاء شفافة)
  pw.Widget _pdfBox(String text, Color borderColor, double fontSize) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: _toPdfColor(borderColor), width: 1.5),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: fontSize,
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.black,
        ),
      ),
    );
  }

  Future<void> _printPdf() async {
    setState(() => isGenerating = true);

    try {
      final pdf = pw.Document();
      pw.MemoryImage? backgroundImage;

      if (backgroundPath != null) {
        final bytes = await File(backgroundPath!).readAsBytes();
        backgroundImage = pw.MemoryImage(bytes);
      }

      // أبعاد A4 بالبوينت
      const double pdfWidth = 595.28;
// ==========================================
// شاشة الطباعة المتقدمة (كاملة)
// ==========================================
class AdvancedPrintScreen extends StatefulWidget {
  const AdvancedPrintScreen({super.key});
  @override
  State<AdvancedPrintScreen> createState() => _AdvancedPrintScreenState();
}

class _AdvancedPrintScreenState extends State<AdvancedPrintScreen> {
  // مواضع العناصر (نسبة من 0 لـ 1) - الوسط أفقياً
  double nameX = 0.5, nameY = 0.15;
  double codeX = 0.5, codeY = 0.40;
  double passX = 0.5, passY = 0.55;
  double timeX = 0.5, timeY = 0.70;
  double dataX = 0.5, dataY = 0.85;

  // أبعاد المعاينة
  double previewWidth = 0;
  double previewHeight = 0;

  // القالب والخلفية
  String? backgroundPath;
  int selectedTemplateIndex = 0;

  // الإعدادات
  final networkCtrl = TextEditingController(text: 'VISATIK NET');
  final countCtrl = TextEditingController(text: '1');
  final durationCtrl = TextEditingController(text: '5');
  final sizeCtrl = TextEditingController(text: '2');
  final codeLenCtrl = TextEditingController(text: '10');
  final passLenCtrl = TextEditingController(text: '6');
  final batchCtrl = TextEditingController(text: '1');

  String profile = '';
  String durationUnit = 'h';
  String sizeUnit = 'G';
  String passwordMode = 'same';
  bool bindMac = false;

  // إظهار/إخفاء العناصر
  bool showNet = true, showCode = true, showPass = true, showTime = true, showData = true;

  // أحجام الخطوط
  double netSize = 22, codeSize = 26, passSize = 18, timeSize = 16, dataSize = 16;

  // الحالة
  List<Map<String, String>> profiles = [];
  bool loading = true;
  bool generating = false;
  String status = '';
  int completed = 0;
  int total = 0;

  final List<Map<String, dynamic>> builtInTemplates = [
    {'name': 'كلاسيكي', 'bg': Colors.white, 'border': Colors.blue},
    {'name': 'داكن', 'bg': Color(0xFF2A2A35), 'border': Color(0xFF6A4C93)},
    {'name': 'أزرق', 'bg': Color(0xFF1E3A5F), 'border': Color(0xFF4A90D9)},
    {'name': 'أخضر', 'bg': Color(0xFF1E4D2B), 'border': Color(0xFF4CAF50)},
    {'name': 'بنفسجي', 'bg': Color(0xFF4A148C), 'border': Color(0xFF9C27B0)},
    {'name': 'برتقالي', 'bg': Color(0xFFE65100), 'border': Color(0xFFFF9800)},
    {'name': 'رمادي', 'bg': Color(0xFFECEFF1), 'border': Color(0xFF607D8B)},
  ];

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
      if (mounted) setState(() {
        loading = false;
        status = 'فشل تحميل الباقات: $e';
      });
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final img = await picker.pickImage(source: ImageSource.gallery, maxWidth: 2000);
    if (img != null) {
      setState(() {
        backgroundPath = img.path;
        selectedTemplateIndex = -1;
      });
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _createAndPrint() async {
    if (generating) return;
    if (profile.isEmpty) return _snack('اختر باقة أولاً');

    final count = int.tryParse(countCtrl.text.trim()) ?? 1;
    if (count < 1 || count > 500) return _snack('العدد بين 1 و 500');

    final networkName = networkCtrl.text.trim();
    if (networkName.isEmpty) return _snack('اكتب اسم الشبكة');

    setState(() {
      generating = true;
      status = 'جاري تجهيز الأكواد...';
      completed = 0;
      total = count;
    });

    try {
      await MtApi.instance.refreshKnownCodes();
      final codeLen = int.tryParse(codeLenCtrl.text.trim()) ?? 10;
      final passLen = int.tryParse(passLenCtrl.text.trim()) ?? 6;
      final codes = MtApi.instance.generateUniqueCodes(count, codeLen);

      final durVal = int.tryParse(durationCtrl.text.trim()) ?? 0;
      final sizeVal = int.tryParse(sizeCtrl.text.trim()) ?? 0;
      final sizeBytes = sizeUnit == 'G' ? sizeVal * 1073741824 : sizeVal * 1048576;
      final uptimeStr = '$durVal$durationUnit';
      final emailStr = '$uptimeStr.${sizeVal}${sizeUnit}@${bindMac ? 'bind' : 'nobind'}.vst';
      final commentBase = 'B:${batchCtrl.text.trim()}';

      final vouchers = <Map<String, String>>[];
      final cards = <Map<String, String>>[];

      for (final code in codes) {
        String pass;
        if (passwordMode == 'same') pass = code;
        else if (passwordMode == 'random') pass = MtApi.instance.generateUniqueCodes(1, passLen).first;
        else pass = '';

        vouchers.add({
          'name': code,
          'password': pass,
          'profile': profile,
          'email': emailStr,
          'comment': commentBase,
          'limit-uptime': uptimeStr,
          if (sizeBytes > 0) 'limit-bytes-total': sizeBytes.toString(),
        });
        cards.add({
          'code': code,
          'password': pass,
          'network': networkName,
          'duration': uptimeStr,
          'size': '${sizeVal}${sizeUnit}',
        });
      }

      setState(() => status = 'جاري الإرسال (0/$count)...');
      final created = await MtApi.instance.createVouchersBulk(
        vouchers,
        (c, t, f) {
          if (mounted) setState(() {
            completed = c;
            status = 'جاري الإرسال ($c / $t)...';
          });
        },
      );

      final successCards = cards.take(created).toList();

      setState(() => status = 'جاري تجهيز PDF...');
      final bytes = await _buildPdf(successCards);
      await Printing.layoutPdf(onLayout: (_) async => bytes);

      setState(() {
        generating = false;
        status = 'تم إنشاء $created كرت وطباعتها PDF';
      });
      _snack('تم إنشاء $created كرت');
    } catch (e) {
      setState(() {
        generating = false;
        status = 'خطأ: $e';
      });
    }
  }

  Future<Uint8List> _buildPdf(List<Map<String, String>> cards) async {
    pw.Font arabic, latin;
    try {
      arabic = pw.Font.ttf(await rootBundle.load('assets/fonts/Arabic.ttf'));
      latin = pw.Font.ttf(await rootBundle.load('assets/fonts/Latin.ttf'));
    } catch (_) {
      arabic = pw.Font.helvetica();
      latin = pw.Font.helvetica();
    }

    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(
        base: arabic,
        bold: arabic,
        fontFallback: [latin],
      ),
    );

    pw.MemoryImage? bgImg;
    if (backgroundPath != null) {
      bgImg = pw.MemoryImage(await File(backgroundPath!).readAsBytes());
    }

    final template = (selectedTemplateIndex >= 0 && selectedTemplateIndex < builtInTemplates.length)
        ? builtInTemplates[selectedTemplateIndex]
        : builtInTemplates[0];
    final borderColor = template['border'] as Color;
    final bgColor = template['bg'] as Color;

    const double pdfW = 595.28;
    const double pdfH = 841.89;

    for (final card in cards) {
      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Stack(
            children: [
              pw.Positioned.fill(
                child: bgImg != null
                    ? pw.Image(bgImg, fit: pw.BoxFit.cover)
                    : pw.Container(color: _toPdfColor(bgColor)),
              ),
              if (showNet)
                pw.Positioned(
                  left: nameX * pdfW,
                  top: nameY * pdfH,
                  child: _pdfBox(card['network'] ?? '', borderColor, netSize, latin),
                ),
              if (showCode)
                pw.Positioned(
                  left: codeX * pdfW,
                  top: codeY * pdfH,
                  child: _pdfBox(card['code'] ?? '', borderColor, codeSize, latin),
                ),
              if (showPass && (card['password'] ?? '').isNotEmpty)
                pw.Positioned(
                  left: passX * pdfW,
                  top: passY * pdfH,
                  child: _pdfBox(card['password']!, borderColor, passSize, latin),
                ),
              if (showTime)
                pw.Positioned(
                  left: timeX * pdfW,
                  top: timeY * pdfH,
                  child: _pdfBox(card['duration'] ?? '', borderColor, timeSize, latin),
                ),
              if (showData)
                pw.Positioned(
                  left: dataX * pdfW,
                  top: dataY * pdfH,
                  child: _pdfBox(card['size'] ?? '', borderColor, dataSize, latin),
                ),
            ],
          ),
        ),
      );
    }

    return pdf.save();
  }

  PdfColor _toPdfColor(Color c) => PdfColor(c.red / 255.0, c.green / 255.0, c.blue / 255.0);

  pw.Widget _pdfBox(String text, Color borderColor, double fontSize, pw.Font latin) {
    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        border: pw.Border.all(color: _toPdfColor(borderColor), width: 1.5),
        borderRadius: pw.BorderRadius.circular(4),
      ),
      child: pw.Text(
        text,
        textDirection: pw.TextDirection.ltr,
        style: pw.TextStyle(font: latin, fontSize: fontSize, fontWeight: pw.FontWeight.bold, color: PdfColors.black),
      ),
    );
  }

  void _showTemplateStore() {
    showModalBottomSheet(
      context: context,
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          padding: const EdgeInsets.all(16),
          color: const Color(0xFFF5F5F0),
          child: Column(
            children: [
              const Text('متجر القوالب', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Expanded(
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: builtInTemplates.length,
                  itemBuilder: (context, i) {
                    final t = builtInTemplates[i];
                    final isSelected = selectedTemplateIndex == i && backgroundPath == null;
                    return InkWell(
                      onTap: () {
                        setState(() {
                          selectedTemplateIndex = i;
                          backgroundPath = null;
                        });
                        Navigator.pop(context);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: t['bg'] as Color,
                          border: Border.all(
                            color: isSelected ? Colors.black : Colors.grey.shade300,
                            width: isSelected ? 3 : 1,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Text(
                            t['name'] as String,
                            style: TextStyle(
                              color: _isLightColor(t['bg'] as Color) ? Colors.black : Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isLightColor(Color c) => (c.computeLuminance() > 0.5);

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F5F0),
        appBar: AppBar(
          title: const Text('الطباعة المتقدمة', style: TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF6A4C93),
          iconTheme: const IconThemeData(color: Colors.white),
        ),
        body: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            // ========= المعاينة =========
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                children: [
                  const Text('اسحب العناصر لتغيير مكانها', style: TextStyle(fontSize: 12, color: Colors.grey)),
                  const SizedBox(height: 8),
                  AspectRatio(
                    aspectRatio: 1 / 1.414,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        previewWidth = constraints.maxWidth;
                        previewHeight = constraints.maxHeight;
                        final template = (selectedTemplateIndex >= 0 && selectedTemplateIndex < builtInTemplates.length)
                            ? builtInTemplates[selectedTemplateIndex]
                            : builtInTemplates[0];
                        final bgColor = template['bg'] as Color;
                        final borderColor = template['border'] as Color;

                        return ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: backgroundPath == null
                                    ? Container(color: bgColor)
                                    : Image.file(File(backgroundPath!), fit: BoxFit.cover),
                              ),
                              if (showNet)
                                _draggable(networkCtrl.text, nameX, nameY, borderColor, netSize, (x, y) {
                                  setState(() { nameX = x; nameY = y; });
                                }),
                              if (showCode)
                                _draggable('1234567890', codeX, codeY, borderColor, codeSize, (x, y) {
                                  setState(() { codeX = x; codeY = y; });
                                }),
                              if (showPass)
                                _draggable('123456', passX, passY, borderColor, passSize, (x, y) {
                                  setState(() { passX = x; passY = y; });
                                }),
                              if (showTime)
                                _draggable('${durationCtrl.text}$durationUnit', timeX, timeY, borderColor, timeSize, (x, y) {
                                  setState(() { timeX = x; timeY = y; });
                                }),
                              if (showData)
                                _draggable('${sizeCtrl.text}$sizeUnit', dataX, dataY, borderColor, dataSize, (x, y) {
                                  setState(() { dataX = x; dataY = y; });
                                }),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ========= أزرار القوالب والخلفية =========
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _showTemplateStore,
                    icon: const Icon(Icons.shopping_cart),
                    label: const Text('القوالب'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF6A4C93),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _pickImage,
                    icon: const Icon(Icons.image),
                    label: const Text('خلفية'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey.shade700,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),

            const Divider(height: 30),
            const Text('الإعدادات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),

            TextField(controller: networkCtrl, decoration: const InputDecoration(labelText: 'اسم الشبكة', filled: true, fillColor: Colors.white), onChanged: (_) => setState(() {})),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: profile.isEmpty ? null : profile,
              decoration: const InputDecoration(labelText: 'الباقة', filled: true, fillColor: Colors.white),
              items: profiles.map((p) => DropdownMenuItem(value: p['name'], child: Text(p['name'] ?? ''))).toList(),
              onChanged: (v) => setState(() => profile = v ?? ''),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextField(controller: countCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'عدد الكروت', filled: true, fillColor: Colors.white))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: batchCtrl, decoration: const InputDecoration(labelText: 'رقم الطبعة', filled: true, fillColor: Colors.white))),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextField(controller: codeLenCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'طول الكود', filled: true, fillColor: Colors.white))),
              const SizedBox(width: 8),
              Expanded(child: TextField(controller: passLenCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'طول الباسورد', filled: true, fillColor: Colors.white))),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextField(controller: durationCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المدة', filled: true, fillColor: Colors.white), onChanged: (_) => setState(() {}))),
              const SizedBox(width: 8),
              Expanded(child: DropdownButtonFormField<String>(
                value: durationUnit,
                decoration: const InputDecoration(labelText: 'الوحدة', filled: true, fillColor: Colors.white),
                items: const [
                  DropdownMenuItem(value: 'h', child: Text('ساعة')),
                  DropdownMenuItem(value: 'd', child: Text('يوم')),
                ],
                onChanged: (v) => setState(() => durationUnit = v ?? 'h'),
              )),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextField(controller: sizeCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الحجم', filled: true, fillColor: Colors.white), onChanged: (_) => setState(() {}))),
              const SizedBox(width: 8),
              Expanded(child: DropdownButtonFormField<String>(
                value: sizeUnit,
                decoration: const InputDecoration(labelText: 'الوحدة', filled: true, fillColor: Colors.white),
                items: const [
                  DropdownMenuItem(value: 'G', child: Text('جيجا')),
                  DropdownMenuItem(value: 'M', child: Text('ميجا')),
                ],
                onChanged: (v) => setState(() => sizeUnit = v ?? 'G'),
              )),
            ]),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: passwordMode,
              decoration: const InputDecoration(labelText: 'كلمة المرور', filled: true, fillColor: Colors.white),
              items: const [
                DropdownMenuItem(value: 'same', child: Text('نفس الكود')),
                DropdownMenuItem(value: 'random', child: Text('عشوائية')),
                DropdownMenuItem(value: 'empty', child: Text('فارغة')),
              ],
              onChanged: (v) => setState(() => passwordMode = v ?? 'same'),
            ),
            SwitchListTile(
              title: const Text('ربط بالماك'),
              value: bindMac,
              onChanged: (v) => setState(() => bindMac = v),
            ),

            const Divider(height: 30),
            const Text('إظهار/إخفاء العناصر', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              FilterChip(label: const Text('الشبكة'), selected: showNet, onSelected: (v) => setState(() => showNet = v)),
              FilterChip(label: const Text('الكود'), selected: showCode, onSelected: (v) => setState(() => showCode = v)),
              FilterChip(label: const Text('الباسورد'), selected: showPass, onSelected: (v) => setState(() => showPass = v)),
              FilterChip(label: const Text('المدة'), selected: showTime, onSelected: (v) => setState(() => showTime = v)),
              FilterChip(label: const Text('الحجم'), selected: showData, onSelected: (v) => setState(() => showData = v)),
            ]),

            const Divider(height: 30),
            const Text('أحجام الخطوط', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            _sizeDropdown('خط الشبكة', netSize, (v) => setState(() => netSize = v)),
            _sizeDropdown('خط الكود', codeSize, (v) => setState(() => codeSize = v)),
            _sizeDropdown('خط الباسورد', passSize, (v) => setState(() => passSize = v)),
            _sizeDropdown('خط المدة', timeSize, (v) => setState(() => timeSize = v)),
            _sizeDropdown('خط الحجم', dataSize, (v) => setState(() => dataSize = v)),

            const SizedBox(height: 20),
            if (generating) ...[
              LinearProgressIndicator(value: total > 0 ? completed / total : null),
              const SizedBox(height: 8),
              Center(child: Text(status, style: const TextStyle(fontWeight: FontWeight.bold))),
            ] else ...[
              ElevatedButton.icon(
                onPressed: _createAndPrint,
                icon: const Icon(Icons.print),
                label: const Text('إنشاء وطباعة PDF', style: TextStyle(fontSize: 18)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2E9E5B),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 55),
                ),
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

  Widget _draggable(String text, double x, double y, Color borderColor, double fontSize, Function(double, double) onUpdate) {
    return Positioned(
      left: x * previewWidth,
      top: y * previewHeight,
      child: GestureDetector(
        onPanUpdate: (details) {
          double nx = x + details.delta.dx / previewWidth;
          double ny = y + details.delta.dy / previewHeight;
          onUpdate(nx.clamp(0.0, 0.85), ny.clamp(0.0, 0.92));
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.9),
            border: Border.all(color: borderColor, width: 1.5),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Text(
            text,
            style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.bold, color: Colors.black87),
          ),
        ),
      ),
    );
  }

  Widget _sizeDropdown(String label, double value, ValueChanged<double> onChanged) {
    final items = <double>[10, 12, 14, 16, 18, 20, 22, 24, 26, 28, 32, 36];
    final normalized = items.contains(value) ? value : items.reduce((a, b) => (a - value).abs() < (b - value).abs() ? a : b);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: DropdownButtonFormField<double>(
        value: normalized,
        decoration: InputDecoration(labelText: label, filled: true, fillColor: Colors.white),
        items: items.map((s) => DropdownMenuItem(value: s, child: Text('$s'))).toList(),
        onChanged: (v) => onChanged(v ?? value),
      ),
    );
  }

  @override
  void dispose() {
    networkCtrl.dispose();
    countCtrl.dispose();
    durationCtrl.dispose();
    sizeCtrl.dispose();
    codeLenCtrl.dispose();
    passLenCtrl.dispose();
    batchCtrl.dispose();
    super.dispose();
  }
}
