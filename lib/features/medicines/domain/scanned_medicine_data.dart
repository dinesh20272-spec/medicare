import 'dart:typed_data';

class OcrTextBlockInfo {
  final String text;
  final String passLabel; // 'Pass 1' or 'Pass 2'
  final double left;
  final double top;
  final double width;
  final double height;
  final double angle;
  final bool isLikelyBrand;
  final String? note;

  const OcrTextBlockInfo({
    required this.text,
    required this.passLabel,
    this.left = 0,
    this.top = 0,
    this.width = 0,
    this.height = 0,
    this.angle = 0,
    this.isLikelyBrand = false,
    this.note,
  });
}

class ScannedMedicineData {
  final String? brandName;
  final List<String> possibleBrandNames;
  final String? genericName;
  final String? strength;
  final String? dosageForm;
  final String? manufacturer;
  final String? expiryDate;
  final bool isExpired;
  final String? batchNumber;
  final String? mfgDate;
  final String otherVisibleText;
  final String rawOcrText;
  final Uint8List? imageBytes;
  final Uint8List? enhancedImageBytes;
  final List<OcrTextBlockInfo> detectedBlocks;
  final List<String> allReadableLines;
  final double brandConfidence;
  final String extractionReason;
  final bool isUserVerified;
  final Set<String> uncertainFields;

  const ScannedMedicineData({
    this.brandName,
    this.possibleBrandNames = const [],
    this.genericName,
    this.strength,
    this.dosageForm,
    this.manufacturer,
    this.expiryDate,
    this.isExpired = false,
    this.batchNumber,
    this.mfgDate,
    this.otherVisibleText = '',
    this.rawOcrText = '',
    this.imageBytes,
    this.enhancedImageBytes,
    this.detectedBlocks = const [],
    this.allReadableLines = const [],
    this.brandConfidence = 0.0,
    this.extractionReason = '',
    this.isUserVerified = false,
    this.uncertainFields = const {},
  });

  bool get hasReadableText =>
      rawOcrText.trim().isNotEmpty || allReadableLines.isNotEmpty;

  bool get hasConfidentBrandName =>
      brandName != null &&
      brandName!.trim().length >= 2 &&
      !uncertainFields.contains('brandName');

  ScannedMedicineData copyWith({
    String? brandName,
    List<String>? possibleBrandNames,
    String? genericName,
    String? strength,
    String? dosageForm,
    String? manufacturer,
    String? expiryDate,
    bool? isExpired,
    String? batchNumber,
    String? mfgDate,
    String? otherVisibleText,
    String? rawOcrText,
    Uint8List? imageBytes,
    Uint8List? enhancedImageBytes,
    List<OcrTextBlockInfo>? detectedBlocks,
    List<String>? allReadableLines,
    double? brandConfidence,
    String? extractionReason,
    bool? isUserVerified,
    Set<String>? uncertainFields,
  }) {
    return ScannedMedicineData(
      brandName: brandName ?? this.brandName,
      possibleBrandNames: possibleBrandNames ?? this.possibleBrandNames,
      genericName: genericName ?? this.genericName,
      strength: strength ?? this.strength,
      dosageForm: dosageForm ?? this.dosageForm,
      manufacturer: manufacturer ?? this.manufacturer,
      expiryDate: expiryDate ?? this.expiryDate,
      isExpired: isExpired ?? this.isExpired,
      batchNumber: batchNumber ?? this.batchNumber,
      mfgDate: mfgDate ?? this.mfgDate,
      otherVisibleText: otherVisibleText ?? this.otherVisibleText,
      rawOcrText: rawOcrText ?? this.rawOcrText,
      imageBytes: imageBytes ?? this.imageBytes,
      enhancedImageBytes: enhancedImageBytes ?? this.enhancedImageBytes,
      detectedBlocks: detectedBlocks ?? this.detectedBlocks,
      allReadableLines: allReadableLines ?? this.allReadableLines,
      brandConfidence: brandConfidence ?? this.brandConfidence,
      extractionReason: extractionReason ?? this.extractionReason,
      isUserVerified: isUserVerified ?? this.isUserVerified,
      uncertainFields: uncertainFields ?? this.uncertainFields,
    );
  }
}
