import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'result_screen.dart';
import 'user_store.dart';

const Color green = Color(0xFF064E36);

/// Web version: image upload instead of camera scan.
class ScanScreen extends StatefulWidget {
  final String cropName;
  final String cropImage;

  const ScanScreen({super.key, required this.cropName, required this.cropImage});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  static const _api = 'http://localhost:5053/api';
  static const _maxUploadSize = 10 * 1024 * 1024;
  static const _crops = [
    {'ar': 'القمح', 'en': 'wheat', 'img': 'assets/wheat.jpeg'},
    {'ar': 'الأرز', 'en': 'rice', 'img': 'assets/rice.jpg'},
    {'ar': 'الطماطم', 'en': 'tomato', 'img': 'assets/tomato.jpeg'},
  ];

  final ImagePicker _picker = ImagePicker();
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 60),
      sendTimeout: const Duration(seconds: 60),
    ),
  );
  Uint8List? _bytes;
  String? _name;
  String? _imageSubtype;
  bool _picking = false;
  bool _loading = false;
  late String _crop = widget.cropName;
  late String _cropImage = widget.cropImage;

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

  Future<void> _pick() async {
    if (_picking || _loading) return;
    setState(() => _picking = true);
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (picked == null || !mounted) return;
      setState(() {
        _bytes = null;
        _name = null;
        _imageSubtype = null;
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
        _bytes = bytes;
        _name = picked.name;
        _imageSubtype = subtype;
      });
    } catch (_) {
      _message('تعذر رفع الصورة، حاول مرة أخرى');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<int?> _resolveCropId(String image) async {
    String? cropKey;
    for (final crop in _crops) {
      if (crop['img'] == image) {
        cropKey = crop['en'];
        break;
      }
    }
    if (cropKey == null) return null;
    final response = await _dio.get<List<dynamic>>('$_api/Crops');
    for (final crop in response.data ?? const []) {
      if (crop is! Map) continue;
      final name = crop['nameEn'];
      final id = crop['id'];
      if (name is String && name.trim().toLowerCase() == cropKey && id is int && id > 0) {
        return id;
      }
    }
    return null;
  }

  String _filename(String subtype) {
    final name = _name ?? '';
    final extension = name.split('.').last.toLowerCase();
    if (name.contains('.') && (extension == subtype || (subtype == 'jpeg' && extension == 'jpg'))) {
      return name;
    }
    return 'plant.$subtype';
  }

  Future<void> _start() async {
    if (_loading || _picking) return;
    final bytes = _bytes;
    final subtype = _imageSubtype;
    if (bytes == null || subtype == null) {
      _message('يرجى رفع صورة للنبات أولاً');
      return;
    }
    final cropName = _crop;
    final cropImage = _cropImage;
    setState(() => _loading = true);
    try {
      final user = await UserStore.currentUser();
      final token = user?['token'];
      if (token is! String || token.trim().isEmpty) {
        _message('سجل الدخول من جديد عشان تقدر تعمل التشخيص');
        return;
      }
      if (!mounted) return;
      final cropId = await _resolveCropId(cropImage);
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
            cropName: cropName,
            cropImage: cropImage,
            diagnosis: diagnosis,
            imageBytes: bytes,
          ),
        ),
      );
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 401 || status == 403) {
        _message('سجل الدخول من جديد وحاول تاني');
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
      appBar: AppBar(
        backgroundColor: green,
        foregroundColor: Colors.white,
        title: const Text('تشخيص المرض', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth > 760;
            final left = _uploadCard();
            final right = Column(children: [_cropCard(), const SizedBox(height: 20), _tipsCard()]);
            return Column(
              children: [
                wide
                    ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 3, child: left),
                    const SizedBox(width: 24),
                    Expanded(flex: 2, child: right),
                  ],
                )
                    : Column(children: [left, const SizedBox(height: 20), right]),
                const SizedBox(height: 28),
                SizedBox(
                  width: 360,
                  height: 52,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: green,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: green,
                      disabledForegroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: _loading || _picking ? null : _start,
                    icon: _loading
                        ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                        : const Icon(Icons.biotech),
                    label: Text(
                      _loading ? 'جاري التشخيص...' : 'بدء التشخيص',
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  BoxDecoration get _card => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(20),
    border: Border.all(color: const Color(0xFFECF5F0)),
  );

  Widget _uploadCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: _card,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ارفع صورة النبات',
            style: TextStyle(color: green, fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'صورة واضحة لورقة النبات المصابة (JPG أو PNG أو WEBP)',
            style: TextStyle(color: Color(0xFF6B7280), fontSize: 12),
          ),
          const SizedBox(height: 16),
          InkWell(
            onTap: _loading || _picking ? null : _pick,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              height: 320,
              width: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFF3FAF6),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF087B55), width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: _bytes != null
                  ? Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(_bytes!, fit: BoxFit.cover),
                  Positioned(
                    bottom: 12,
                    right: 12,
                    child: Chip(
                      backgroundColor: Colors.white,
                      label: Text(_name ?? 'تغيير الصورة'),
                      avatar: const Icon(Icons.swap_horiz, size: 16),
                    ),
                  ),
                ],
              )
                  : const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.cloud_upload_outlined, size: 56, color: Color(0xFF087B55)),
                  SizedBox(height: 12),
                  Text(
                    'اضغط لاختيار صورة من جهازك',
                    style: TextStyle(color: green, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _loading || _picking ? null : _pick,
            icon: const Icon(Icons.upload_file),
            label: Text(_bytes == null ? 'اختيار صورة' : 'تغيير الصورة'),
            style: OutlinedButton.styleFrom(foregroundColor: green),
          ),
        ],
      ),
    );
  }

  Widget _cropCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: _card,
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'نوع المحصول',
            style: TextStyle(color: green, fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            children: [
              for (final c in _crops)
                ChoiceChip(
                  label: Text(c['ar']!),
                  selected: _cropImage == c['img'],
                  selectedColor: const Color(0xFFD1FAE5),
                  onSelected: _loading || _picking
                      ? null
                      : (_) => setState(() {
                    _crop = c['ar']!;
                    _cropImage = c['img']!;
                  }),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tipsCard() {
    const tips = [
      'صوّر الورقة المصابة في إضاءة جيدة',
      'اجعل الورقة تملأ معظم الصورة',
      'تجنب الصور المهزوزة أو المظلمة',
      'ورقة واحدة في كل صورة أفضل',
    ];
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(20),
      ),
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'نصائح للحصول على نتيجة دقيقة',
            style: TextStyle(color: green, fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          for (final t in tips)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const Icon(Icons.check_circle, size: 18, color: Color(0xFF087B55)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(t, style: const TextStyle(fontSize: 13))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}