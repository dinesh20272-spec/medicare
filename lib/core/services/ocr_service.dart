import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

class OcrScanResult {
  final String rawText;
  final List<String> candidateNames;
  final String? errorMessage;

  const OcrScanResult({
    required this.rawText,
    required this.candidateNames,
    this.errorMessage,
  });

  bool get hasResults => rawText.trim().isNotEmpty;
}

class OcrService {
  OcrService._();
  static final OcrService instance = OcrService._();

  final ImagePicker _picker = ImagePicker();

  bool get isSupported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<OcrScanResult> scanMedicineLabel({
    ImageSource source = ImageSource.camera,
  }) async {
    if (!isSupported) {
      return const OcrScanResult(
        rawText: '',
        candidateNames: [],
        errorMessage:
            'Camera OCR scanning is available on the Android app. Please enter the medicine name manually.',
      );
    }

    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (picked == null) {
        return const OcrScanResult(
          rawText: '',
          candidateNames: [],
          errorMessage: 'No image was captured.',
        );
      }

      final inputImage = InputImage.fromFilePath(picked.path);
      final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
      try {
        final recognized = await recognizer.processImage(inputImage);
        final rawText = recognized.text.trim();
        if (rawText.isEmpty) {
          return const OcrScanResult(
            rawText: '',
            candidateNames: [],
            errorMessage:
                'No printed text could be recognized. Please try again in good lighting or enter manually.',
          );
        }
        final candidates = _extractCandidates(rawText);
        return OcrScanResult(
          rawText: rawText,
          candidateNames: candidates,
        );
      } finally {
        await recognizer.close();
      }
    } catch (e) {
      return OcrScanResult(
        rawText: '',
        candidateNames: const [],
        errorMessage: 'Unable to scan label: $e',
      );
    }
  }

  List<String> _extractCandidates(String rawText) {
    final noiseWords = {
      'batch',
      'exp',
      'expiry',
      'mfg',
      'manufactured',
      'keep',
      'store',
      'children',
      'reach',
      'composition',
      'each',
      'contains',
      'tablet',
      'tablets',
      'capsule',
      'capsules',
      'dosage',
      'schedule',
      'warning',
      'caution',
      'rx',
      'mrp',
      'price',
      'india',
      'ltd',
      'pvt',
    };

    final lines = rawText
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.length >= 3 && l.length <= 60)
        .toList();

    final candidates = <String>[];
    for (final line in lines) {
      final lower = line.toLowerCase();
      if (RegExp(r'^[\d\W]+$').hasMatch(line)) continue;
      final words = lower.split(RegExp(r'\s+'));
      final isMostlyNoise =
          words.isNotEmpty && words.every((w) => noiseWords.contains(w));
      if (isMostlyNoise) continue;
      if (!candidates.contains(line)) {
        candidates.add(line);
      }
      if (candidates.length >= 8) break;
    }
    return candidates;
  }
}
