import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../../features/medicines/domain/scanned_medicine_data.dart';
import 'image_preprocessor.dart';
import 'image_quality_service.dart';
import 'medicine_label_parser.dart';
import 'web_camera_ocr.dart';

class OcrAnalysisResult {
  final ImageQualityResult quality;
  final ScannedMedicineData? data;
  final String? errorMessage;

  const OcrAnalysisResult({
    required this.quality,
    this.data,
    this.errorMessage,
  });
}

class OcrService {
  OcrService._();
  static final OcrService instance = OcrService._();

  Future<OcrAnalysisResult> analyzeCapturedImage(
    Uint8List bytes, {
    String? nativeFilePath,
    bool bypassQualityWarning = false,
  }) async {
    final quality = ImageQualityService.instance.evaluate(bytes);
    if (!quality.isAcceptable && !bypassQualityWarning) {
      await _deleteTempFile(nativeFilePath);
      return OcrAnalysisResult(
        quality: quality,
        errorMessage: quality.warningMessage,
      );
    }

    final preprocessed = ImagePreprocessor.process(bytes);

    try {
      String pass1Text = '';
      String pass2Text = '';

      if (kIsWeb) {
        pass1Text = (await runWebOcr(preprocessed.orientedCroppedBytes)).trim();
        pass2Text = (await runWebOcr(preprocessed.enhancedForOcrBytes)).trim();
      } else {
        final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
        File? temp1;
        File? temp2;
        try {
          final ts = DateTime.now().microsecondsSinceEpoch;
          temp1 = File('${Directory.systemTemp.path}/medicare_p1_$ts.png');
          temp2 = File('${Directory.systemTemp.path}/medicare_p2_$ts.png');
          await temp1.writeAsBytes(preprocessed.orientedCroppedBytes);
          await temp2.writeAsBytes(preprocessed.enhancedForOcrBytes);

          final res1 =
              await recognizer.processImage(InputImage.fromFilePath(temp1.path));
          pass1Text = res1.text.trim();

          final res2 =
              await recognizer.processImage(InputImage.fromFilePath(temp2.path));
          pass2Text = res2.text.trim();
        } finally {
          await recognizer.close();
          await _deleteTempFile(temp1?.path);
          await _deleteTempFile(temp2?.path);
          await _deleteTempFile(nativeFilePath);
        }
      }

      final merged = MedicineLabelParser.mergePasses(
        pass1Text,
        pass2Text,
        imageBytes: preprocessed.orientedCroppedBytes,
      );
      return OcrAnalysisResult(
        quality: quality,
        data: merged,
      );
    } catch (e) {
      await _deleteTempFile(nativeFilePath);
      return OcrAnalysisResult(
        quality: quality,
        errorMessage:
            'Text recognition could not complete ($e). You can retake or enter the medicine details manually.',
      );
    }
  }

  Future<void> _deleteTempFile(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}
