import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'disease_api_screen.dart';

const Color _green = Color(0xFF064E36);
const Color _agri = Color(0xFF087B55);
const Color _mint = Color(0xFFEAF6F0);

class ResultScreen extends StatelessWidget {
  final String cropName;
  final String cropImage;

  final Map<String, dynamic>? diagnosis;
  final Uint8List? imageBytes;

  const ResultScreen({
    super.key,
    required this.cropName,
    required this.cropImage,
    this.diagnosis,
    this.imageBytes,
  });

  bool get _isMock => diagnosis?['isMockPrediction'] == true;

  double? _confidence(Object? raw) {
    if (raw is! num || !raw.isFinite || raw < 0 || raw > 1) return null;
    return raw.toDouble();
  }

  String _text(Object? raw, [String fallback = '']) =>
      raw is String && raw.trim().isNotEmpty ? raw.trim() : fallback;

  @override
  Widget build(BuildContext context) {
    final rawDiseaseId = diagnosis?['diseaseId'];
    final diseaseId = rawDiseaseId is int && rawDiseaseId > 0 ? rawDiseaseId : null;
    final subtitle = diagnosis == null
        ? 'لم تصل بيانات التشخيص بعد'
        : _isMock
        ? 'نتيجة تجريبية، ليست تشخيصاً للصورة'
        : 'اكتمل الفحص بواسطة الذكاء الاصطناعي';
    return Scaffold(
      backgroundColor: const Color(0xFFF9FBFA),
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: _green,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Row(
                children: [
                  _circleIcon(Icons.arrow_forward_ios, () => Navigator.pop(context)),
                  Expanded(
                    child: Column(
                      children: [
                        const Text(
                          'نتيجة التشخيص',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          style: const TextStyle(color: Color(0xFFA7F3D0), fontSize: 10),
                        ),
                      ],
                    ),
                  ),
                  _circleIcon(Icons.share, () {}),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _resultCard(),
                    const SizedBox(height: 14),
                    _alternatives(),
                    const SizedBox(height: 14),
                    _disclaimer(),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              color: Colors.white,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: diseaseId == null || _isMock || diagnosis?['isHealthy'] == true
                          ? null
                          : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DiseaseApiScreen(diseaseId: diseaseId),
                        ),
                      ),
                      icon: const Icon(Icons.info_outline, size: 18),
                      label: const Text(
                        'عرض معلومات المرض',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton.icon(
                    onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
                    icon: const Icon(Icons.refresh, size: 16, color: _agri),
                    label: const Text(
                      'إجراء فحص نبات جديد',
                      style: TextStyle(color: _agri, fontSize: 12, fontWeight: FontWeight.w700),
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

  Widget _resultCard() {
    final confidence = _confidence(diagnosis?['confidence']);
    final percent = confidence == null ? 'غير متاحة' : '${String.fromCharCode(0x2066)}${(confidence * 100).round()}%${String.fromCharCode(0x2069)}';

    final labelAr = _text(diagnosis?['cropNameAr'], cropName);
    final labelEn = _text(diagnosis?['cropNameEn'], _englishName(cropName));
    final status = diagnosis == null
        ? 'في انتظار الربط بشاشة الفحص'
        : _isMock
        ? 'بيانات تجريبية من السيرفر'
        : diagnosis?['isHealthy'] == true
        ? 'النبات سليم حسب الفحص'
        : 'تم رصد إصابة محتملة';
    final fallbackPhoto = Image.asset(cropImage, width: 90, height: 90, fit: BoxFit.cover);
    final bytes = imageBytes;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _mint,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: const Color(0xFFD5EDDF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: bytes == null
                    ? fallbackPhoto
                    : Image.memory(
                  bytes,
                  width: 90,
                  height: 90,
                  fit: BoxFit.cover,
                  errorBuilder: (_, error, stack) => fallbackPhoto,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        labelEn.isEmpty ? labelAr : '$labelAr | $labelEn',
                        style: const TextStyle(
                          fontSize: 11,
                          color: _green,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _text(diagnosis?['diseaseNameAr'], 'لا توجد نتيجة بعد'),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _green,
                      ),
                    ),
                    Text(
                      _text(diagnosis?['diseaseNameEn']),
                      style: const TextStyle(
                        fontSize: 12,
                        color: _agri,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(status, style: const TextStyle(fontSize: 11, color: Color(0xFFD97706))),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 52,
                  height: 52,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: confidence ?? 0,
                        strokeWidth: 5,
                        color: _green,
                        backgroundColor: Color(0xFFD5EDDF),
                      ),
                      Text(
                        confidence == null ? '–' : percent,
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: _green,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _isMock ? 'درجة الثقة (تجريبية)' : 'درجة الثقة (تقديرية)',
                        style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        percent,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: _green,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _englishName(String ar) {
    switch (ar) {
      case 'أرز':
      case 'الأرز':
        return 'Rice';
      case 'طماطم':
      case 'الطماطم':
        return 'Tomato';
      case 'قمح':
      case 'القمح':
        return 'Wheat';
      default:
        return '';
    }
  }

  Widget _alternatives() {
    final predictions = diagnosis?['predictions'];
    final items = <Map<String, dynamic>>[];
    if (predictions is List) {
      items.addAll(
        predictions.whereType<Map<String, dynamic>>().where(
              (item) =>
          item['diseaseId'] != diagnosis?['diseaseId'] &&
              _confidence(item['confidence']) != null,
        ),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFF1F5F9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'الاحتمالات الأخرى',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              if (items.isNotEmpty)
                Text(
                  'عدد البدائل: ${items.length}',
                  style: const TextStyle(fontSize: 11, color: Color(0xFF94A3B8)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (items.isEmpty)
            const Text(
              'لا توجد نتائج بديلة',
              style: TextStyle(fontSize: 12, color: Color(0xFF6B7280)),
            ),
          ...items.map((e) {
            final p = _confidence(e['confidence'])!;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFF1F5F9)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Text(
                        '${(p * 100).round()}%',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                      const Spacer(),
                      Flexible(
                        child: Text(
                          _text(e['nameAr']),
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          _text(e['nameEn']),
                          style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: p,
                      minHeight: 8,
                      color: _agri,
                      backgroundColor: const Color(0xFFE2E8F0),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _disclaimer() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF4FAF7),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, color: _green, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _isMock
                  ? 'هذه البيانات لا تعتمد على الصورة المرفوعة. لا تستخدمها لاتخاذ قرار بشأن المعالجة.'
                  : 'تنويه إرشادي: النتائج المعروضة تقديرية. تحقّق منها ميدانياً واستشر خبيراً زراعياً قبل المعالجة.',
              style: const TextStyle(fontSize: 11, height: 1.6, color: Color(0xFF475569)),
            ),
          ),
        ],
      ),
    );
  }
}