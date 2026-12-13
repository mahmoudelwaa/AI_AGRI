import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'disease_info_screen.dart';
import 'scan_screen.dart';
import 'user_store.dart';

class InspectionDetailsScreen extends StatefulWidget {
  final int? diagnosisId;
  final String? cropImage;

  const InspectionDetailsScreen({
    super.key,
    this.diagnosisId,
    this.cropImage,
    // Kept so the previous history file still compiles during the update.
    String? cropName,
    String? diseaseName,
    String? diseaseEnglish,
    int? confidence,
    String? severity,
    String? inspectionDate,
    String? location,
  });

  @override
  State<InspectionDetailsScreen> createState() => _InspectionDetailsScreenState();
}

class _InspectionDetailsScreenState extends State<InspectionDetailsScreen> {
static const _server = 'http://10.0.2.2:5053';
static const _forest = Color(0xFF064E36);
static const _green = Color(0xFF087B55);
static const _mint = Color(0xFFEAF6F0);
final _dio = Dio(
BaseOptions(
connectTimeout: const Duration(seconds: 10),
receiveTimeout: const Duration(seconds: 30),
),
);
Map<String, dynamic>? _diagnosis;
String? _error;
bool _loading = false;

@override
void initState() {
super.initState();
if (widget.diagnosisId != null) _load();
}

@override
void dispose() {
_dio.close(force: true);
super.dispose();
}

Future<void> _load() async {
if (_loading) return;
setState(() {
_loading = true;
_error = null;
});
try {
final user = await UserStore.currentUser();
if (!mounted) return;
final token = user?['token'];
if (token is! String || token.trim().isEmpty) {
setState(() => _error = 'سجّل الدخول من جديد لعرض تفاصيل الفحص');
return;
}
final response = await _dio.get<Map<String, dynamic>>(
'$_server/api/Diagnoses/${widget.diagnosisId}',
options: Options(headers: {'Authorization': 'Bearer ${token.trim()}'}),
);
if (!mounted) return;
final data = response.data;
if (data == null || data['id'] != widget.diagnosisId || data['isMockPrediction'] is! bool) {
throw const FormatException();
}
setState(() => _diagnosis = data);
} on DioException catch (error) {
if (!mounted) return;
final status = error.response?.statusCode;
setState(
() => _error = switch (status) {
401 || 403 => 'سجّل الدخول من جديد لعرض تفاصيل الفحص',
404 => 'الفحص مش موجود أو مش متاح للحساب ده',
_ => 'تعذر تحميل تفاصيل الفحص. اتأكد إن السيرفر شغال',
},
);
} catch (_) {
if (mounted) setState(() => _error = 'تعذر قراءة بيانات الفحص');
} finally {
if (mounted) setState(() => _loading = false);
}
}

String _text(Object? raw, [String fallback = '']) =>
raw is String && raw.trim().isNotEmpty ? raw.trim() : fallback;

String _confidence(Object? score) => score is num && score.isFinite && score >= 0 && score <= 1
? '${String.fromCharCode(0x2066)}${(score * 100).round()}%${String.fromCharCode(0x2069)}'
: 'غير متاحة';

String _date(Object? raw) {
final date = DateTime.tryParse(_text(raw))?.toLocal();
if (date == null) return 'غير متاح';
String pad(int n) => n.toString().padLeft(2, '0');
return '${pad(date.day)}/${pad(date.month)}/${date.year}  ${pad(date.hour)}:${pad(date.minute)}';
}

String? _asset(Map<String, dynamic> data) =>
widget.cropImage ??
{
'tomato': 'assets/tomato.jpeg',
'rice': 'assets/rice.jpg',
'wheat': 'assets/wheat.jpeg',
}[_text(data['cropNameEn']).toLowerCase()];

Widget _photo(Map<String, dynamic> data) {
final path = _text(data['imageUrl']);
final asset = _asset(data);
const placeholder = SizedBox(
height: 210,
child: ColoredBox(
color: _mint,
child: Center(child: Icon(Icons.eco, size: 70, color: _green)),
),
);
final fallback = asset == null
? placeholder
: Image.asset(
asset,
height: 210,
width: double.infinity,
fit: BoxFit.cover,
errorBuilder: (_, error, stack) => placeholder,
);
return ClipRRect(
borderRadius: BorderRadius.circular(20),
child: path.startsWith('/uploads/')
? Image.network(
'$_server$path',
height: 210,
width: double.infinity,
fit: BoxFit.cover,
webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
errorBuilder: (_, error, stack) => fallback,
)
: fallback,
);
}

@override
Widget build(BuildContext context) {
final data = _diagnosis;
return Scaffold(
backgroundColor: const Color(0xFFF7FAF8),
appBar: AppBar(
backgroundColor: _forest,
foregroundColor: Colors.white,
title: const Text('تفاصيل الفحص', style: TextStyle(fontWeight: FontWeight.bold)),
),
body: _loading
? const Center(child: CircularProgressIndicator(color: _green))
: widget.diagnosisId == null
? const Center(child: Text('افتح الفحص من السجل بعد تحديث شاشة السجل'))
: data == null
? Center(
child: Column(
mainAxisSize: MainAxisSize.min,
children: [
Text(_error ?? 'تعذر تحميل تفاصيل الفحص', textAlign: TextAlign.center),
TextButton(onPressed: _load, child: const Text('حاول تاني')),
],
),
)
: _details(data),
);
}

Widget _details(Map<String, dynamic> data) {
final mock = data['isMockPrediction'] == true;
final uncertain = data['status'] == 'uncertain';
final healthy = data['isHealthy'] == true;
final status = mock
? 'نتيجة تجريبية، ليست تشخيصاً للصورة'
: uncertain
? 'نتيجة غير مؤكدة'
: healthy
? 'النبات سليم حسب الفحص'
: 'إصابة محتملة';
final version = _text(data['modelVersion']);
final english = _text(data['diseaseNameEn']);
final cropName = _text(data['cropNameAr'], _text(data['cropNameEn'], 'المحصول'));
final field = _text(data['fieldName']);
final diseaseId = data['diseaseId'];
final asset = _asset(data);
return ListView(
padding: const EdgeInsets.all(16),
children: [
_card(
Row(
children: [
Icon(mock ? Icons.science_outlined : Icons.info_outline, color: _green),
const SizedBox(width: 8),
Expanded(
child: Text(
status,
style: const TextStyle(color: _forest, fontWeight: FontWeight.bold),
),
),
if (version.isNotEmpty) Text(version),
],
),
color: _mint,
),
const SizedBox(height: 16),
_photo(data),
const SizedBox(height: 16),
_card(
Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Wrap(
spacing: 8,
runSpacing: 8,
children: [
_tag(cropName),
_tag('${mock ? 'درجة تجريبية' : 'الثقة'}: ${_confidence(data['confidence'])}'),
],
),
const SizedBox(height: 16),
Text(
_text(data['diseaseNameAr'], 'اسم المرض غير متاح'),
style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: _forest),
),
if (english.isNotEmpty) ...[
const SizedBox(height: 6),
  Text(english, style: const TextStyle(color: Colors.black54, fontSize: 13)),
],
],
),
),
  const SizedBox(height: 16),
  _card(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'بيانات الفحص والتسجيل',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: _forest),
        ),
        const SizedBox(height: 18),
        _info(Icons.calendar_month, 'التاريخ والوقت', _date(data['diagnosedAt'])),
        const Divider(height: 24),
        _info(Icons.location_on_outlined, 'الحقل', field.isEmpty ? 'لم يُحدّد' : field),
        const Divider(height: 24),
        _info(
          Icons.image_outlined,
          'اسم الصورة المرفوعة',
          _text(data['imageFileName'], 'غير متاح'),
        ),
      ],
    ),
  ),
  const SizedBox(height: 16),
  _card(
    Text(
      mock
          ? 'النتيجة تجريبية ولا تعتمد على الصورة. لا تستخدمها لاختيار العلاج.'
          : 'تحقّق من نتيجة الفحص ميدانياً واستشر مختصاً زراعياً قبل اختيار العلاج.',
    ),
    color: _mint,
  ),
  const SizedBox(height: 20),
  if (!mock && !uncertain && !healthy && diseaseId is int && diseaseId > 0)
    SizedBox(
      height: 54,
      child: ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: _forest,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        onPressed: () => Navigator.push<void>(
          context,
          MaterialPageRoute<void>(builder: (_) => DiseaseInfoScreen(diseaseId: diseaseId)),
        ),
        icon: const Icon(Icons.info_outline),
        label: const Text('عرض معلومات المرض'),
      ),
    ),
  if (asset != null) ...[
    const SizedBox(height: 10),
    OutlinedButton.icon(
      onPressed: () => Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ScanScreen(cropName: cropName, cropImage: asset),
        ),
      ),
      icon: const Icon(Icons.camera_alt),
      label: const Text('فحص نبات جديد'),
    ),
  ],
  const SizedBox(height: 20),
],
);
}

Widget _card(Widget child, {Color color = Colors.white}) => Container(
  width: double.infinity,
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(16)),
  child: child,
);

Widget _tag(String text) => Container(
  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
  decoration: BoxDecoration(color: _mint, borderRadius: BorderRadius.circular(12)),
  child: Text(
    text,
    style: const TextStyle(color: _forest, fontWeight: FontWeight.w700),
  ),
);

Widget _info(IconData icon, String label, String value) => Row(
  children: [
    Icon(icon, color: _green),
    const SizedBox(width: 8),
    Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.black54)),
          Text(value),
        ],
      ),
    ),
  ],
);
}