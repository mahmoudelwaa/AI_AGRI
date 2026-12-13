import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

class DiseaseInfoScreen extends StatefulWidget {
  final int diseaseId;
  const DiseaseInfoScreen({super.key, required this.diseaseId});

  @override
  State<DiseaseInfoScreen> createState() => _DiseaseInfoScreenState();
}

class _DiseaseInfoScreenState extends State<DiseaseInfoScreen> {
  Map<String, dynamic>? _d;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await Dio().get('http://10.0.2.2:5053/api/Diseases/${widget.diseaseId}');
      setState(() {
        _d = res.data;
        _loading = false;
      });
    } catch (e) {
      debugPrint('disease error: $e');
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FBFA),
      appBar: AppBar(
        backgroundColor: const Color(0xFF064E36),
        foregroundColor: Colors.white,
        title: const Text('معلومات المرض'),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _d == null
          ? const Center(child: Text('مش قادر أجيب البيانات'))
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_d!['nameAr'].toString(),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF064E36))),
            const SizedBox(height: 4),
            Text(_d!['nameEn'].toString(),
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
            const SizedBox(height: 16),
            _card('الأعراض', _d!['symptoms']),
            _card('الأسباب', _d!['causes']),
            _card('الوقاية', _d!['prevention']),
            _card('العلاج', _d!['treatment']),
          ],
        ),
      ),
    );
  }

  Widget _card(String title, dynamic value) {
    final text = (value ?? '').toString();
    if (text.isEmpty || text == 'null') return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: Color(0xFF087B55))),
          const SizedBox(height: 8),
          Text(text, style: const TextStyle(fontSize: 13, height: 1.7, color: Color(0xFF18241D))),
        ],
      ),
    );
  }
}