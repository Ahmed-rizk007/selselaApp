import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// تخزين بسيط لملف JSON داخل مجلد بيانات التطبيق.
///
/// بدل ما نجرّب قاعدة بيانات كاملة على مشروع صغير، بنستفيد من إن بيانات
/// التطبيق عبارة عن قائمة صغيرة، فملف JSON واحد كفاية — وبيشتغل أوفلاين
/// ١٠٠٪ وبدون أي خدمة خارجية.
class JsonFileStorage {
  JsonFileStorage(this.fileName);

  final String fileName;
  File? _cachedFile;

  Future<File> _resolveFile() async {
    if (_cachedFile != null) return _cachedFile!;
    final directory = await getApplicationDocumentsDirectory();
    _cachedFile = File('${directory.path}${Platform.pathSeparator}$fileName');
    return _cachedFile!;
  }

  /// بيرجّع المحتوى مفكوك، أو `null` لو الملف مش موجود أو بايظ.
  Future<Object?> read() async {
    try {
      final file = await _resolveFile();
      if (!await file.exists()) return null;
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) return null;
      return jsonDecode(raw);
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  /// كتابة المحتوى بشكل آمن (بنكتب في ملف مؤقت ثم نستبدل).
  Future<void> write(Object? data) async {
    final file = await _resolveFile();
    await file.parent.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(jsonEncode(data), flush: true);
    await temp.rename(file.path);
  }

  /// هل الملف موجود بالفعل على الجهاز؟
  Future<bool> exists() async {
    final file = await _resolveFile();
    return file.exists();
  }

  Future<void> clear() async {
    try {
      final file = await _resolveFile();
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // تجاهل: الملف أصلاً مش موجود.
    }
  }
}
