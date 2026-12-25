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
      List<OcrLineInput> pass1Lines = const [];
      List<OcrLineInput> pass2Lines = const [];
      final detectedBlocks = <OcrTextBlockInfo>[];

      if (kIsWeb) {
        pass1Text = (await runWebOcr(preprocessed.orientedFullBytes)).trim();
        pass2Text = (await runWebOcr(preprocessed.enhancedForOcrBytes)).trim();
        pass1Lines = pass1Text
            .split(RegExp(r'\r?\n'))
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty)
            .map((l) => OcrLineInput(text: l))
            .toList();
        pass2Lines = pass2Text
            .split(RegExp(r'\r?\n'))
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty)
            .map((l) => OcrLineInput(text: l))
            .toList();

        for (final l in pass1Lines) {
          detectedBlocks.add(
            OcrTextBlockInfo(text: l.text, passLabel: 'Pass 1 (Web)'),
          );
        }
        for (final l in pass2Lines) {
          detectedBlocks.add(
            OcrTextBlockInfo(text: l.text, passLabel: 'Pass 2 (Enhanced)'),
          );
        }
      } else {
        final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
        File? temp1;
        File? temp2;
        try {
          final ts = DateTime.now().microsecondsSinceEpoch;
          temp1 = File('${Directory.systemTemp.path}/medicare_p1_$ts.png');
          temp2 = File('${Directory.systemTemp.path}/medicare_p2_$ts.png');
          await temp1.writeAsBytes(preprocessed.orientedFullBytes);
          await temp2.writeAsBytes(preprocessed.enhancedForOcrBytes);

          final res1 =
              await recognizer.processImage(InputImage.fromFilePath(temp1.path));
          pass1Text = res1.text.trim();
          pass1Lines = _extractMlKitLines(res1, 'Pass 1', detectedBlocks);

          final res2 =
              await recognizer.processImage(InputImage.fromFilePath(temp2.path));
          pass2Text = res2.text.trim();
          pass2Lines = _extractMlKitLines(res2, 'Pass 2', detectedBlocks);
        } finally {
          await recognizer.close();
          await _deleteTempFile(temp1?.path);
          await _deleteTempFile(temp2?.path);
          await _deleteTempFile(nativeFilePath);
        }
      }

      final merged = MedicineLabelParser.mergePassResults(
        pass1Text: pass1Text,
        pass1Lines: pass1Lines,
        pass2Text: pass2Text,
        pass2Lines: pass2Lines,
        imageBytes: preprocessed.orientedFullBytes,
        enhancedImageBytes: preprocessed.enhancedForOcrBytes,
        detectedBlocks: detectedBlocks,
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

  List<OcrLineInput> _extractMlKitLines(
    RecognizedText recognized,
    String passLabel,
    List<OcrTextBlockInfo> blockCollector,
  ) {
    final result = <OcrLineInput>[];
    for (final block in recognized.blocks) {
      for (final line in block.lines) {
        final text = line.text.trim();
        if (text.isEmpty) continue;
        final rect = line.boundingBox;
        final angle = line.angle ?? 0.0;
        result.add(OcrLineInput(
          text: text,
          left: rect.left,
          top: rect.top,
          width: rect.width,
          height: rect.height,
          angle: angle,
        ));
        blockCollector.add(OcrTextBlockInfo(
          text: text,
          passLabel: passLabel,
          left: rect.left,
          top: rect.top,
          width: rect.width,
          height: rect.height,
          angle: angle,
        ));
      }
    }
    return result;
  }

  Future<void> _deleteTempFile(String? path) async {
    if (path == null || path.isEmpty) return;
    try {
      final f = File(path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}
