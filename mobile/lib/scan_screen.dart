import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'result_screen.dart';
import 'user_store.dart';

const Color green = Color(0xFF064E36);

class ScanScreen extends StatefulWidget {
  final String cropName;
  final String cropImage;

  const ScanScreen({super.key, required this.cropName, required this.cropImage});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> with SingleTickerProviderStateMixin {
late final AnimationController _laser;
final ImagePicker _picker = ImagePicker();
static const _api = 'http://10.0.2.2:5053/api';
static const _maxUploadSize = 10 * 1024 * 1024;
final _dio = Dio(
BaseOptions(
connectTimeout: const Duration(seconds: 10),
receiveTimeout: const Duration(seconds: 60),
sendTimeout: const Duration(seconds: 60),
),
);
Uint8List? _image;
String? _fileName;
String? _subtype;
bool _picking = false;
bool _loading = false;

@override
void initState() {
super.initState();
_laser = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800))
..repeat(reverse: true);
}

@override
void dispose() {
_dio.close(force: true);
_laser.dispose();
super.dispose();
}

void _message(String message) {
if (!mounted) return;
final messenger = ScaffoldMessenger.of(context);
messenger.hideCurrentSnackBar();
messenger.showSnackBar(SnackBar(content: Text(message)));
}

String? _detectSubtype(Uint8List bytes) {
if (bytes.length < 12) return null;
if (bytes[0] == 0xff && bytes[1] == 0xd8 && bytes[2] == 0xff) {
return 'jpeg';
}
const pngHeader = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
if (List.generate(
pngHeader.length,
(i) => bytes[i] == pngHeader[i],
).every((matches) => matches)) {
return 'png';
}
if (String.fromCharCodes(bytes.take(4)) == 'RIFF' &&
String.fromCharCodes(bytes.skip(8).take(4)) == 'WEBP') {
return 'webp';
}
return null;
}

Future<void> _pickImage(ImageSource source) async {
if (_picking || _loading) return;
setState(() => _picking = true);
try {
final picked = await _picker.pickImage(source: source, imageQuality: 85);
if (picked == null || !mounted) return;
setState(() {
_image = null;
_fileName = null;
_subtype = null;
});
if (await picked.length() >= _maxUploadSize) {
_message('اختار صورة حجمها أقل من 10 ميجابايت');
return;
}
final bytes = await picked.readAsBytes();
final subtype = _detectSubtype(bytes);
if (subtype == null) {
_message('اختار صورة سليمة بصيغة JPG أو PNG أو WEBP');
return;
}
if (!mounted) return;
setState(() {
_image = bytes;
_fileName = picked.name;
_subtype = subtype;
});
} catch (_) {
_message('تعذر فتح الكاميرا أو المعرض');
} finally {
if (mounted) setState(() => _picking = false);
}
}

Future<int?> _resolveCropId() async {
final cropName = widget.cropName.trim().toLowerCase();
const names = {
'قمح': 'wheat',
'القمح': 'wheat',
'أرز': 'rice',
'الأرز': 'rice',
'ارز': 'rice',
'الارز': 'rice',
'طماطم': 'tomato',
'الطماطم': 'tomato',
};
final cropKey = names[cropName] ?? cropName;
final response = await _dio.get<List<dynamic>>('$_api/Crops');
for (final crop in response.data ?? const []) {
if (crop is! Map) continue;
final english = crop['nameEn'];
final arabic = crop['nameAr'];
final id = crop['id'];
if (id is int &&
id > 0 &&
((english is String && english.trim().toLowerCase() == cropKey) ||
(arabic is String && arabic.trim() == cropName))) {
return id;
}
}
return null;
}

String _filename(String subtype) {
final name = _fileName ?? '';
final extension = name.split('.').last.toLowerCase();
if (name.contains('.') && (extension == subtype || (subtype == 'jpeg' && extension == 'jpg'))) {
return name;
}
return 'plant.$subtype';
}

Future<void> _openResult() async {
if (_loading || _picking) return;
final bytes = _image;
final subtype = _subtype;
if (bytes == null || subtype == null) {
_message('يرجى اختيار صورة للنبات أولاً');
return;
}
setState(() => _loading = true);
try {
final user = await UserStore.currentUser();
if (!mounted) return;
final token = user?['token'];
if (token is! String || token.trim().isEmpty) {
_message('سجّل الدخول من جديد عشان تقدر تعمل التشخيص');
return;
}
final cropId = await _resolveCropId();
if (!mounted) return;
if (cropId == null) {
_message('المحصول ده مش موجود على السيرفر');
return;
}
final form = FormData.fromMap({
'CropId': cropId,
'Image': MultipartFile.fromBytes(
bytes,
filename: _filename(subtype),
contentType: DioMediaType('image', subtype),
),
});
if (form.length > _maxUploadSize) {
_message('اختار صورة أصغر عشان الطلب مايزيدش عن 10 ميجابايت');
return;
}
final response = await _dio.post<Map<String, dynamic>>(
'$_api/Diagnoses',
data: form,
options: Options(headers: {'Authorization': 'Bearer ${token.trim()}'}),
);
if (!mounted) return;
final diagnosis = response.data;
if (diagnosis == null ||
diagnosis['id'] is! int ||
diagnosis['cropId'] != cropId ||
diagnosis['diseaseNameAr'] is! String ||
diagnosis['isMockPrediction'] is! bool) {
_message('السيرفر رد ببيانات ناقصة. ممكن يكون سجّل الفحص من غير ما يبعث النتيجة');
return;
}
Navigator.push<void>(
context,
MaterialPageRoute<void>(
builder: (_) => ResultScreen(
cropName: widget.cropName,
cropImage: widget.cropImage,
diagnosis: diagnosis,
imageBytes: bytes,
),
),
);
} on DioException catch (error) {
final status = error.response?.statusCode;
if (status == 401 || status == 403) {
_message('سجّل الدخول من جديد وحاول تاني');
} else if (status == 413) {
_message('الصورة كبيرة، اختار صورة أصغر من 10 ميجابايت');
} else if (status == 400 || status == 415) {
_message('السيرفر رفض الصورة أو بيانات المحصول. جرّب صورة تانية');
} else if (error.type == DioExceptionType.receiveTimeout &&
error.requestOptions.method == 'POST') {
_message('السيرفر اتأخر في الرد. ممكن يكون سجّل الفحص، فماتعيدوش فوراً');
} else if (status == null) {
_message('مش قادر أوصل للسيرفر. اتأكد إنه شغال وحاول تاني');
} else {
_message('تعذر إكمال التشخيص، حاول مرة أخرى');
}
} catch (_) {
_message('تعذر إكمال التشخيص، حاول مرة أخرى');
} finally {
if (mounted) setState(() => _loading = false);
}
}

@override
Widget build(BuildContext context) {
return Scaffold(
backgroundColor: const Color(0xFF022117),
body: Container(
color: green,
child: SafeArea(
child: Column(
children: [
Padding(
padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
child: Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
_circleBtn(Icons.arrow_forward_ios, () => Navigator.pop(context)),
const Text(
'تشخيص المرض',
style: TextStyle(
fontSize: 20,
fontWeight: FontWeight.w700,
color: Colors.white,
),
),
Container(
padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
decoration: BoxDecoration(
color: Colors.black38,
borderRadius: BorderRadius.circular(20),
border: Border.all(color: const Color(0x6634D399)),
),
child: Row(
mainAxisSize: MainAxisSize.min,
children: [
const Icon(Icons.grass, size: 16, color: Color(0xFF6EE7B7)),
const SizedBox(width: 6),
Text(
widget.cropName,
style: const TextStyle(fontSize: 12, color: Color(0xFFD1FAE5)),
),
],
),
),
],
),
),
const Padding(
padding: EdgeInsets.only(bottom: 8),
child: Text(
'ضع ورقة النبات المصابة داخل الإطار المخصص',
style: TextStyle(fontSize: 12, color: Colors.white70),
),
),
Expanded(
child: Container(
margin: const EdgeInsets.symmetric(horizontal: 16),
decoration: BoxDecoration(
color: Colors.black,
borderRadius: BorderRadius.circular(24),
border: Border.all(color: Colors.white24),
),
clipBehavior: Clip.antiAlias,
child: Stack(
alignment: Alignment.center,
children: [
if (_image != null)
Positioned.fill(child: Image.memory(_image!, fit: BoxFit.cover)),
SizedBox(
width: 260,
height: 280,
child: CustomPaint(painter: _CornerPainter()),
),
AnimatedBuilder(
animation: _laser,
builder: (context, _) {
return Positioned(
top: 40 + (_laser.value * 200),
left: 40,
right: 40,
child: Container(
height: 2,
decoration: const BoxDecoration(
gradient: LinearGradient(
colors: [
Colors.transparent,
Color(0xFF22C55E),
Colors.transparent,
],
),
boxShadow: [BoxShadow(color: Color(0xAA22C55E), blurRadius: 10)],
),
),
);
},
),
Positioned(
bottom: 90,
child: Container(
padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
decoration: BoxDecoration(
color: green.withValues(alpha: 0.9),
borderRadius: BorderRadius.circular(20),
border: Border.all(color: const Color(0x8034D399)),
),
child: Text(
_image == null
? 'لم يتم اختيار صورة بعد'
: 'تم اختيار الصورة، اضغط تحليل',
style: const TextStyle(
fontSize: 12,
fontWeight: FontWeight.w600,
color: Colors.white,
),
),
),
),
Positioned(
bottom: 16,
left: 24,
right: 24,
child: Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
_smallBtn(
Icons.photo_library_outlined,
onTap: () => _pickImage(ImageSource.gallery),
),
_shutter(),
_smallBtn(Icons.flash_on, color: const Color(0xFFFCD34D)),
],
),
),
],
),
),
),
Container(
width: double.infinity,
margin: const EdgeInsets.only(top: 12),
padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
decoration: const BoxDecoration(
color: Colors.white,
borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
),
child: Column(
mainAxisSize: MainAxisSize.min,
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Center(
child: Container(
width: 48,
height: 6,
decoration: BoxDecoration(
color: Colors.grey.shade300,
borderRadius: BorderRadius.circular(3),
),
),
),
const SizedBox(height: 14),
const Text(
'اختر طريقة الإدخال',
style: TextStyle(color: green, fontSize: 16, fontWeight: FontWeight.w700),
),
const SizedBox(height: 2),
const Text(
'التقط صورة جديدة أو ارفع صورة محفوظة لتحليلها',
style: TextStyle(color: Color(0xFF6B7280), fontSize: 11),
),
const SizedBox(height: 14),
Row(
children: [
Expanded(
child: GestureDetector(
onTap: () => _pickImage(ImageSource.gallery),
child: _optionCard(
Icons.photo_library,
'رفع من المعرض',
'ملف صورة أو لقطة',
false,
),
),
),
const SizedBox(width: 12),
Expanded(
child: GestureDetector(
onTap: () => _pickImage(ImageSource.camera),
child: _optionCard(
Icons.camera_alt,
'التقاط صورة جديدة',
'عبر الكاميرا الآن',
true,
),
),
),
],
),
const SizedBox(height: 14),
SizedBox(
width: double.infinity,
height: 48,
child: ElevatedButton(
style: ElevatedButton.styleFrom(
backgroundColor: green,
foregroundColor: Colors.white,
shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
),
onPressed: _loading || _picking ? null : _openResult,
child: _loading
? const SizedBox(
width: 20,
height: 20,
child: CircularProgressIndicator(strokeWidth: 2),
)
: const Text(
'تحليل الصورة',
style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
),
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

Widget _circleBtn(IconData icon, VoidCallback onTap) {
return GestureDetector(
onTap: onTap,
child: Container(
width: 40,
height: 40,
decoration: BoxDecoration(
color: Colors.black38,
shape: BoxShape.circle,
border: Border.all(color: Colors.white12),
),
child: Icon(icon, color: Colors.white, size: 18),
),
);
}

Widget _smallBtn(IconData icon, {Color color = Colors.white, VoidCallback? onTap}) {
return GestureDetector(
onTap: onTap,
child: Container(
width: 44,
height: 44,
decoration: BoxDecoration(
color: Colors.black54,
shape: BoxShape.circle,
border: Border.all(color: Colors.white24),
),
child: Icon(icon, color: color, size: 20),
),
);
}

Widget _shutter() {
return GestureDetector(
onTap: () => _pickImage(ImageSource.camera),
child: Container(
width: 72,
height: 72,
padding: const EdgeInsets.all(4),
decoration: BoxDecoration(
shape: BoxShape.circle,
border: Border.all(color: Colors.white70, width: 3.5),
),
child: Container(
decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
child: const Icon(Icons.camera_alt_outlined, color: green, size: 26),
),
),
);
}

Widget _optionCard(IconData icon, String title, String subtitle, bool active) {
return Container(
padding: const EdgeInsets.all(14),
decoration: BoxDecoration(
color: active ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
borderRadius: BorderRadius.circular(16),
border: Border.all(color: active ? green : const Color(0xFFE2E8F0), width: 2),
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Container(
width: 40,
height: 40,
decoration: BoxDecoration(
color: active ? green : const Color(0xFFD1FAE5),
borderRadius: BorderRadius.circular(12),
),
child: Icon(icon, color: active ? Colors.white : green, size: 20),
),
const SizedBox(height: 10),
Text(
title,
style: TextStyle(
fontSize: 12,
fontWeight: FontWeight.w700,
  color: active ? green : const Color(0xFF1E293B),
),
),
  const SizedBox(height: 2),
  Text(subtitle, style: const TextStyle(fontSize: 10, color: Color(0xFF64748B))),
],
),
);
}
}

class _CornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    const len = 28.0;

    canvas.drawLine(const Offset(0, len), const Offset(0, 0), paint);
    canvas.drawLine(const Offset(0, 0), const Offset(len, 0), paint);
    canvas.drawLine(Offset(size.width - len, 0), Offset(size.width, 0), paint);
    canvas.drawLine(Offset(size.width, 0), Offset(size.width, len), paint);
    canvas.drawLine(Offset(0, size.height - len), Offset(0, size.height), paint);
    canvas.drawLine(Offset(0, size.height), Offset(len, size.height), paint);
    canvas.drawLine(Offset(size.width - len, size.height), Offset(size.width, size.height), paint);
    canvas.drawLine(Offset(size.width, size.height - len), Offset(size.width, size.height), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}