import 'package:flutter/material.dart';
import 'package:dio/dio.dart';

class DiseaseApiScreen extends StatefulWidget {
  final int diseaseId;
  const DiseaseApiScreen({super.key, required this.diseaseId});
  @override
  State<DiseaseApiScreen> createState() => _DiseaseApiScreenState();
}

class _DiseaseApiScreenState extends State<DiseaseApiScreen> {
  Map<String, dynamic>? d;
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await Dio().get('http://localhost:5053/api/Diseases/${widget.diseaseId}');
      setState(() { d = res.data; loading = false; });
    } catch (e) {
      debugPrint('disease error: $e');
      setState(() => loading = false);
    }
  }

  Widget _box(String title, dynamic text) {
    if (text == null || text.toString().isEmpty) return const SizedBox();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE5EFE9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF064E36))),
          const SizedBox(height: 8),
          Text(text.toString(), style: const TextStyle(fontSize: 13, height: 1.7)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9FBFA),
      appBar: AppBar(
        backgroundColor: const Color(0xFF064E36),
        foregroundColor: Colors.white,
        centerTitle: true,
        title: Text(d == null ? 'تفاصيل المرض' : d!['nameAr'].toString()),
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : d == null
          ? const Center(child: Text('مش قادر يجيب بيانات المرض'))
          : ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(d!['nameEn'].toString(), style: const TextStyle(fontSize: 13, color: Colors.black54)),
          const SizedBox(height: 12),
          _box('الأعراض', d!['symptoms']),
          _box('الأسباب', d!['causes']),
          _box('الوقاية', d!['prevention']),
          _box('العلاج', d!['treatment']),
        ],
      ),
    );
  }
}