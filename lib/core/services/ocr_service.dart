import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../../features/medicines/domain/scanned_medicine_data.dart';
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
      return OcrAnalysisResult(
        quality: quality,
        errorMessage: quality.warningMessage,
      );
    }

    try {
      String rawText = '';
      if (kIsWeb) {
        rawText = (await runWebOcr(bytes)).trim();
      } else if (nativeFilePath != null) {
        final inputImage = InputImage.fromFilePath(nativeFilePath);
        final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
        try {
          final recognized = await recognizer.processImage(inputImage);
          rawText = recognized.text.trim();
        } finally {
          await recognizer.close();
        }
        // Delete temporary file after processing for privacy
        try {
          final f = File(nativeFilePath);
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }

      final parsed = MedicineLabelParser.parse(rawText, imageBytes: bytes);
      return OcrAnalysisResult(
        quality: quality,
        data: parsed,
      );
    } catch (e) {
      return OcrAnalysisResult(
        quality: quality,
        errorMessage:
            'Text recognition could not complete ($e). You can retake or enter the medicine details manually.',
      );
    }
  }
}
