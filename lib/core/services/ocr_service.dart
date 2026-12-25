import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';

class OcrScanResult {
  final String rawText;
  final List<String> candidateNames;
  final Uint8List? imageBytes;
  final String? errorMessage;

  const OcrScanResult({
    required this.rawText,
    required this.candidateNames,
    this.imageBytes,
    this.errorMessage,
  });

  bool get hasResults => rawText.trim().isNotEmpty;
}

class OcrService {
  OcrService._();
  static final OcrService instance = OcrService._();

  final ImagePicker _picker = ImagePicker();

  bool get isNativeOcrSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<OcrScanResult> scanMedicineLabel({
    ImageSource source = ImageSource.camera,
  }) async {
    try {
      if (!kIsWeb && source == ImageSource.camera) {
        final status = await Permission.camera.request();
        if (!status.isGranted) {
          return const OcrScanResult(
            rawText: '',
            candidateNames: [],
            errorMessage:
                'Camera permission was denied. Please allow camera access in settings or enter the medicine name manually.',
          );
        }
      }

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

      final bytes = await picked.readAsBytes();

      if (!isNativeOcrSupported) {
        return OcrScanResult(
          rawText: '',
          candidateNames: const [],
          imageBytes: bytes,
          errorMessage:
              'Photo captured! Automatic OCR text extraction runs on the Android app—please read your label photo below and type the medicine name to confirm.',
        );
      }

      final inputImage = InputImage.fromFilePath(picked.path);
      final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
      try {
        final recognized = await recognizer.processImage(inputImage);
        final rawText = recognized.text.trim();
        if (rawText.isEmpty) {
          return OcrScanResult(
            rawText: '',
            candidateNames: const [],
            imageBytes: bytes,
            errorMessage:
                'No printed text could be recognized. Please try again in good lighting or enter manually.',
          );
        }
        final candidates = _extractCandidates(rawText);
        return OcrScanResult(
          rawText: rawText,
          candidateNames: candidates,
          imageBytes: bytes,
        );
      } finally {
        await recognizer.close();
      }
    } catch (e) {
      return OcrScanResult(
        rawText: '',
        candidateNames: const [],
        errorMessage: 'Unable to access camera or image: $e',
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
