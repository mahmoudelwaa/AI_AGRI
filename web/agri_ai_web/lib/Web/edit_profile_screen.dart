import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'user_store.dart';

const Color _green = Color(0xFF064E36);
const Color _agri = Color(0xFF087B55);

class EditProfileScreen extends StatefulWidget {
  final Map<String, dynamic> user;
  const EditProfileScreen({super.key, required this.user});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
static const _url = 'http://localhost:5053/api/Auth/me';
final _dio = Dio(
BaseOptions(
connectTimeout: const Duration(seconds: 10),
receiveTimeout: const Duration(seconds: 20),
sendTimeout: const Duration(seconds: 20),
),
);
late final TextEditingController _name;
late final TextEditingController _email;
late final TextEditingController _phone;
late final TextEditingController _governorate;
String? _loadError;
String? _loadedToken;
int? _userId;
bool _loading = true;
bool _saving = false;

@override
void initState() {
super.initState();
_name = TextEditingController(text: _text(widget.user['name']));
_email = TextEditingController(text: _text(widget.user['email']));
_phone = TextEditingController(text: _text(widget.user['phone']));
_governorate = TextEditingController(text: _text(widget.user['governorate']));
_load();
}

@override
void dispose() {
_dio.close(force: true);
_name.dispose();
_email.dispose();
_phone.dispose();
_governorate.dispose();
super.dispose();
}

String _text(Object? value) => value is String ? value.trim() : '';

Options _auth(String token) => Options(headers: {'Authorization': 'Bearer $token'});

void _showError(String msg) {
if (!mounted) return;
ScaffoldMessenger.of(context)
..hideCurrentSnackBar()
..showSnackBar(SnackBar(content: Text(msg)));
}

String _httpError(DioException error, {required bool saving}) {
final status = error.response?.statusCode;
if (status == 401 || status == 403) return 'سجّل الدخول من جديد وحاول تاني';
if (status == 404) return 'الحساب مش موجود على السيرفر';
if (status == 400) return 'راجع الاسم ورقم الهاتف والمحافظة وحاول تاني';
if (saving && error.type == DioExceptionType.receiveTimeout) {
return 'السيرفر اتأخر في الرد. افتح تعديل البيانات من جديد واتأكد إذا كانت اتحدثت';
}
return saving ? 'تعذر حفظ البيانات على السيرفر' : 'تعذر تحميل بيانات الحساب من السيرفر';
}

Map<String, dynamic> _profile(Response<Map<String, dynamic>> response) {
final data = response.data;
if (data == null ||
data['userId'] is! int ||
_text(data['fullName']).isEmpty ||
_text(data['email']).isEmpty) {
throw const FormatException();
}
return data;
}

Future<void> _load() async {
setState(() {
_loading = true;
_loadError = null;
_loadedToken = null;
});
try {
final user = await UserStore.currentUser();
if (!mounted) return;
final token = _text(user?['token']);
if (token.isEmpty) {
setState(() => _loadError = 'سجّل الدخول من جديد عشان تعدّل بياناتك');
return;
}
final profile = _profile(await _dio.get<Map<String, dynamic>>(_url, options: _auth(token)));
if (!mounted) return;
_name.text = _text(profile['fullName']);
_email.text = _text(profile['email']);
_phone.text = _text(profile['phone']);
_governorate.text = _text(profile['governorate']);
_userId = profile['userId'] as int;
_loadedToken = token;
} on DioException catch (error) {
if (mounted) setState(() => _loadError = _httpError(error, saving: false));
} catch (_) {
if (mounted) setState(() => _loadError = 'تعذر قراءة بيانات الحساب');
} finally {
if (mounted) setState(() => _loading = false);
}
}

Future<void> _confirm() async {
final token = _loadedToken;
if (_saving || _loading || token == null) return;
final name = _name.text.trim();
final phone = _phone.text.trim();
final governorate = _governorate.text.trim();
if (name.length < 2 || name.length > 150) {
_showError('الاسم لازم يكون من حرفين لـ 150 حرف');
return;
}
if (phone.length > 20 || governorate.length > 100) {
_showError('رقم الهاتف أقصاه 20 حرف والمحافظة أقصاها 100 حرف');
return;
}

setState(() => _saving = true);
bool serverSaved = false;
try {
final before = await UserStore.currentUser();
if (!mounted) return;
if (_text(before?['token']) != token) {
_showError('الجلسة اتغيّرت. اقفل الشاشة وافتحها من جديد');
return;
}
final response = await _dio.put<Map<String, dynamic>>(
_url,
data: {
'fullName': name,
'phone': phone.isEmpty ? null : phone,
'governorate': governorate.isEmpty ? null : governorate,
},
options: _auth(token),
);
serverSaved = true;
final profile = _profile(response);
if (profile['userId'] != _userId) throw const FormatException();
final latest = await UserStore.currentUser();
if (!mounted) return;
if (latest == null || _text(latest['token']) != token) {
_showError('البيانات اتحفظت على السيرفر، لكن الجلسة اتغيّرت');
return;
}
final prefs = await SharedPreferences.getInstance();
final saved = await prefs.setString(
'current_user',
jsonEncode({
...latest,
'name': _text(profile['fullName']),
'email': _text(profile['email']),
'phone': _text(profile['phone']),
'governorate': _text(profile['governorate']),
}),
);
if (!saved) throw StateError('Could not save profile locally');
if (!mounted) return;
Navigator.pop(context, true);
} on DioException catch (error) {
_showError(_httpError(error, saving: true));
} catch (_) {
_showError(
serverSaved
? 'السيرفر حفظ التعديل لكن التطبيق ماحدّثش البيانات. افتح الشاشة من جديد'
: 'تعذر حفظ البيانات. حاول تاني',
);
} finally {
if (mounted) setState(() => _saving = false);
}
}

Widget _field(
String label,
TextEditingController c, {
TextInputType? type,
bool readOnly = false,
}) {
return Padding(
padding: const EdgeInsets.only(bottom: 14),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
const SizedBox(height: 6),
TextField(
controller: c,
readOnly: readOnly || _saving,
keyboardType: type,
decoration: InputDecoration(
filled: true,
fillColor: Colors.white,
border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
),
),
],
),
);
}

@override
Widget build(BuildContext context) {
return Scaffold(
backgroundColor: const Color(0xFFF4F7F5),
body: SafeArea(
child: Column(
children: [
Container(
color: _green,
padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
child: Row(
children: [
IconButton(
onPressed: _saving ? null : () => Navigator.pop(context),
icon: const Icon(Icons.arrow_forward, color: Colors.white),
),
const Expanded(
child: Text(
'تعديل البيانات',
  textAlign: TextAlign.center,
  style: TextStyle(
    color: Colors.white,
    fontSize: 18,
    fontWeight: FontWeight.w700,
  ),
),
),
  const SizedBox(width: 48),
],
),
),
  Expanded(
    child: _loading
        ? const Center(child: CircularProgressIndicator(color: _agri))
        : _loadError != null
        ? Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(_loadError!, textAlign: TextAlign.center),
          TextButton(onPressed: _load, child: const Text('حاول تاني')),
        ],
      ),
    )
        : SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _field('الاسم بالكامل', _name),
          _field(
            'البريد الإلكتروني (للعرض فقط)',
            _email,
            type: TextInputType.emailAddress,
            readOnly: true,
          ),
          _field('رقم الهاتف (اختياري)', _phone, type: TextInputType.phone),
          _field('المحافظة (اختياري)', _governorate),
        ],
      ),
    ),
  ),
  Padding(
    padding: const EdgeInsets.all(16),
    child: SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: _agri,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        onPressed: _saving || _loading || _loadedToken == null ? null : _confirm,
        child: Text(
          _saving ? 'جاري الحفظ...' : 'تأكيد التعديل',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
    ),
  ),
],
),
),
);
}
}