import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'disease_api_screen.dart';
class CropDiseasesScreen extends StatefulWidget {
  final int cropId;
  final String cropName;
  const CropDiseasesScreen({super.key, required this.cropId, required this.cropName});

  @override
  State<CropDiseasesScreen> createState() => _CropDiseasesScreenState();
}

class _CropDiseasesScreenState extends State<CropDiseasesScreen> {
  List<dynamic> _diseases = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await Dio().get('http://localhost:5053/api/Crops/${widget.cropId}/diseases');
      setState(() {
        _diseases = res.data;
        _loading = false;
      });
    } catch (e) {
      debugPrint('diseases error: $e');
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
        title: Text('أمراض ${widget.cropName}'),
        centerTitle: true,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _diseases.length,
        itemBuilder: (context, i) {
          final d = _diseases[i];
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ListTile(
              title: Text(d['nameAr'].toString(),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(d['nameEn'].toString()),
              trailing: const Icon(Icons.arrow_back_ios, size: 16),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DiseaseApiScreen(diseaseId: d['id'] as int),
                    ),
                  );
                },
            ),
          );
        },
      ),
    );
  }
}