import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'user_store.dart';
import 'inspection_details_screen.dart';
const Color _green = Color(0xFF064E36);
const Color _agri = Color(0xFF087B55);
const Color _mint = Color(0xFFEAF6F0);

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
static const _server = 'http://localhost:5053';
final _dio = Dio(
BaseOptions(
connectTimeout: const Duration(seconds: 10),
receiveTimeout: const Duration(seconds: 30),
),
);
final _items = <Map<String, dynamic>>[];
String _filter = 'all';
String _query = '';
String? _error;
int _page = 0;
int _pages = 0;
int? _total;
bool _loading = false;
bool _reloadOnRetry = true;

@override
void initState() {
super.initState();
_load(reset: true);
}

@override
void dispose() {
_dio.close(force: true);
super.dispose();
}

Future<void> _load({bool reset = false}) async {
if (_loading || (!reset && _page >= _pages)) return;
final page = reset ? 1 : _page + 1;
setState(() {
_loading = true;
_reloadOnRetry = reset;
_error = null;
});
try {
final user = await UserStore.currentUser();
final token = user?['token'];
if (!mounted) return;
if (token is! String || token.trim().isEmpty) {
setState(() => _error = 'سجّل الدخول من جديد عشان تفتح سجل الفحوصات');
return;
}
final response = await _dio.get<Map<String, dynamic>>(
'$_server/api/Diagnoses',
queryParameters: {'Page': page, 'PageSize': 20},
options: Options(headers: {'Authorization': 'Bearer ${token.trim()}'}),
);
if (!mounted) return;
final data = response.data;
final rows = data?['items'];
final total = data?['totalCount'];
final pages = data?['totalPages'];
if (rows is! List || total is! int || pages is! int) {
throw const FormatException();
}
final items = rows.cast<Map<String, dynamic>>().toList();
if (items.any((item) => item['id'] is! int)) {
throw const FormatException();
}
setState(() {
if (reset) _items.clear();
final ids = _items.map((item) => item['id']).toSet();
_items.addAll(items.where((item) => ids.add(item['id'])));
_page = page;
_pages = pages;
_total = total;
});
} on DioException catch (error) {
if (!mounted) return;
final status = error.response?.statusCode;
setState(() {
_error = status == 401 || status == 403
? 'سجّل الدخول من جديد عشان تفتح سجل الفحوصات'
: 'تعذر تحميل السجل. اتأكد إن السيرفر شغال وحاول تاني';
});
} catch (_) {
if (mounted) setState(() => _error = 'تعذر قراءة بيانات السجل. حاول تاني');
} finally {
if (mounted) setState(() => _loading = false);
}
}

String _text(Object? value) => value is String ? value.trim() : '';
String _cropKey(Map<String, dynamic> item) => _text(item['cropNameEn']).toLowerCase();
bool _isMock(Map<String, dynamic> item) => _text(item['modelVersion']).startsWith('mock-');
DateTime? _date(Map<String, dynamic> item) =>
DateTime.tryParse(_text(item['diagnosedAt']))?.toLocal();

String _time(Map<String, dynamic> item) {
final date = _date(item);
if (date == null) return 'الوقت غير متاح';
String pad(int n) => n.toString().padLeft(2, '0');
return '${pad(date.day)}/${pad(date.month)}/${date.year}  ${pad(date.hour)}:${pad(date.minute)}';
}

String _confidence(Map<String, dynamic> item) {
  final score = item['confidence'];
  return score is num && score.isFinite && score >= 0 && score <= 1
      ? '${_isMock(item) ? 'درجة تجريبية' : 'ثقة'} ${String.fromCharCode(0x2066)}${(score * 100).round()}%${String.fromCharCode(0x2069)}'
      : 'الثقة غير متاحة';
}

String _status(Map<String, dynamic> item) {
if (_isMock(item)) return 'نتيجة تجريبية';
if (item['status'] == 'uncertain') return 'نتيجة غير مؤكدة';
if (item['isHealthy'] == true) return 'سليم حسب الفحص';
if (item['isHealthy'] == false) return 'إصابة محتملة';
return 'الحالة غير متاحة';
}

List<Map<String, dynamic>> get _visible => _items.where((item) {
final q = _query.trim().toLowerCase();
final crop = _cropKey(item);
final cropAlias = {'wheat': 'القمح', 'rice': 'الأرز', 'tomato': 'الطماطم'}[crop] ?? '';
final matchCrop = _filter == 'all' || crop == _filter;
return matchCrop &&
(q.isEmpty ||
[
item['diseaseNameAr'],
item['diseaseNameEn'],
item['cropNameAr'],
item['cropNameEn'],
cropAlias,
].any((value) => _text(value).toLowerCase().contains(q)));
}).toList();

@override
Widget build(BuildContext context) {
final list = _visible;
return Scaffold(
backgroundColor: const Color(0xFFF9FBFA),
body: SafeArea(
child: Column(
children: [
Container(
color: _green,
padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
child: Row(
children: [
_circleIcon(Icons.arrow_forward_ios, () => Navigator.pop(context)),
const Expanded(
child: Text(
'سجل الفحوصات',
textAlign: TextAlign.center,
style: TextStyle(
color: Colors.white,
fontSize: 18,
fontWeight: FontWeight.w700,
),
),
),
_circleIcon(Icons.refresh, () => _load(reset: true)),
],
),
),
Expanded(
child: SingleChildScrollView(
padding: const EdgeInsets.all(16),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
children: [
Container(
padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
decoration: BoxDecoration(
color: const Color(0xFFD5EDDF),
borderRadius: BorderRadius.circular(20),
),
child: Row(
mainAxisSize: MainAxisSize.min,
children: [
const CircleAvatar(radius: 4, backgroundColor: _agri),
const SizedBox(width: 6),
Text(
_total == null
? 'إجمالي الفحوصات: غير متاح'
: 'إجمالي الفحوصات: $_total',
style: const TextStyle(
fontSize: 12,
fontWeight: FontWeight.w700,
color: _green,
),
),
],
),
),
const Spacer(),
const Text(
'مُصنّف حسب الأحدث',
style: TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
),
],
),
const SizedBox(height: 12),
TextField(
onChanged: (v) => setState(() => _query = v),
decoration: InputDecoration(
hintText: 'ابحث في الفحوصات المحمّلة...',
hintStyle: const TextStyle(fontSize: 13, color: Color(0xFF9CA3AF)),
prefixIcon: const Icon(Icons.search, color: Color(0xFF9CA3AF)),
filled: true,
fillColor: Colors.white,
contentPadding: const EdgeInsets.symmetric(vertical: 12),
border: OutlineInputBorder(
borderRadius: BorderRadius.circular(14),
borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
),
enabledBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(14),
borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
),
),
),
const SizedBox(height: 12),
SingleChildScrollView(
scrollDirection: Axis.horizontal,
child: Row(
children: [
_chip('all', 'الكل', Icons.apps),
_chip('wheat', 'القمح', Icons.grain),
_chip('rice', 'الأرز', Icons.grass),
_chip('tomato', 'الطماطم', Icons.eco),
],
),
),
const SizedBox(height: 14),
if (_loading) const LinearProgressIndicator(color: _agri),
if (list.isEmpty && !_loading && _error == null)
Container(
width: double.infinity,
padding: const EdgeInsets.all(24),
child: const Column(
children: [
Icon(Icons.filter_list_off, size: 40, color: Color(0xFF9CA3AF)),
SizedBox(height: 8),
Text(
'مفيش نتائج في الفحوصات المحمّلة',
style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
),
],
),
)
else
...list.map(_card),
if (_error != null)
Center(
child: Column(
children: [
Text(_error!, textAlign: TextAlign.center),
TextButton(
onPressed: () => _load(reset: _reloadOnRetry),
child: const Text('حاول تاني'),
),
],
),
)
else if (!_loading && _page < _pages)
Center(
child: TextButton(onPressed: _load, child: const Text('تحميل فحوصات أقدم')),
),
if (_items.isNotEmpty) ...[
const SizedBox(height: 16),
_weeklyChart(),
const SizedBox(height: 16),
],
],
),
),
),
],
),
),
);
}
Widget _chip(String key, String label, IconData icon) {
  final count = key == 'all'
      ? _items.length
      : _items.where((item) => _cropKey(item) == key).length;
  final active = _filter == key;
  return Padding(
    padding: const EdgeInsets.only(left: 8),
    child: GestureDetector(
      onTap: () => setState(() => _filter = key),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: active ? _green : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: active ? Colors.white : _agri),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: active ? Colors.white : const Color(0xFF374151),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 10,
                color: active ? Colors.white70 : const Color(0xFF6B7280),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _photo(Map<String, dynamic> item) {
  final asset = {
    'wheat': 'assets/wheat.jpeg',
    'rice': 'assets/rice.jpg',
    'tomato': 'assets/tomato.jpeg',
  }[_cropKey(item)];
  final fallback = asset == null
      ? const SizedBox(width: 80, height: 80, child: Icon(Icons.eco, color: _agri))
      : Image.asset(asset, width: 80, height: 80, fit: BoxFit.cover);
  final path = _text(item['imageUrl']);
  if (!path.startsWith('/uploads/')) return fallback;
  return Image.network(
    '$_server$path',
    width: 80,
    height: 80,
    fit: BoxFit.cover,
    webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
    errorBuilder: (_, error, stack) => fallback,
  );
}

void _openDetails(Map<String, dynamic> item) {
  final id = item['id'];
  if (id is! int || id <= 0) return;
  Navigator.push<void>(
    context,
    MaterialPageRoute<void>(builder: (_) => InspectionDetailsScreen(diagnosisId: id)),
  );
}

Widget _card(Map<String, dynamic> e) {
  final mock = _isMock(e);
  final isHealthy = e['isHealthy'] == true && !mock;
  final accColor = mock || e['status'] == 'uncertain'
      ? const Color(0xFF9A5807)
      : isHealthy
      ? _agri
      : const Color(0xFFDC2626);
  final cropAr = _text(e['cropNameAr']);
  final cropEn = _text(e['cropNameEn']);
  return GestureDetector(
    onTap: () => _openDetails(e),
    child: Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(borderRadius: BorderRadius.circular(12), child: _photo(e)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        cropEn.isEmpty ? cropAr : '$cropAr | $cropEn',
                        style: const TextStyle(
                          fontSize: 11,
                          color: _agri,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      _time(e),
                      style: const TextStyle(fontSize: 10, color: Color(0xFF6B7280)),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _text(e['diseaseNameAr']),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: isHealthy ? _agri : const Color(0xFF18241D),
                  ),
                ),
                Text(
                  _text(e['diseaseNameEn']),
                  style: const TextStyle(
                    fontSize: 10,
                    fontStyle: FontStyle.italic,
                    color: Color(0xFF6B7280),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: accColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _confidence(e),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: accColor,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _status(e),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: accColor,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _weeklyChart() {
  final days = ['السبت', 'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', 'الخميس', 'الجمعة'];
  final now = DateTime.now();
  final saturday = DateTime(now.year, now.month, now.day - (now.weekday + 1) % 7);
  final counts = List<int>.filled(7, 0);
  for (final item in _items) {
    final date = _date(item);
    if (date == null || date.isBefore(saturday) || date.isAfter(now)) continue;
    counts[(date.weekday + 1) % 7]++;
  }
  final max = counts.fold(1, (int a, int b) => a > b ? a : b);
  final values = counts.map((count) => count / max).toList();
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: const Color(0xFFF1F5F9)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'الفحوصات المحمّلة',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: _mint, borderRadius: BorderRadius.circular(10)),
              child: const Text(
                'هذا الأسبوع',
                style: TextStyle(fontSize: 10, color: _green, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 98,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(days.length, (i) {
              return Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Container(
                      height: 70 * values[i],
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        color: values[i] > 0.6
                            ? _green
                            : (values[i] > 0.2 ? const Color(0xFF6EE7B7) : _mint),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text('${counts[i]}', style: const TextStyle(fontSize: 9, color: _green)),
                    Text(days[i], style: const TextStyle(fontSize: 9, color: Color(0xFF6B7280))),
                  ],
                ),
              );
            }),
          ),
        ),
      ],
    ),
  );
}

Widget _circleIcon(IconData icon, VoidCallback onTap) {
  return GestureDetector(
    onTap: onTap,
    child: Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(color: Colors.white24, shape: BoxShape.circle),
      child: Icon(icon, color: Colors.white, size: 18),
    ),
  );
}
}