import 'dart:typed_data';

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
    this.isUserVerified = false,
    this.uncertainFields = const {},
  });

  bool get hasConfidentBrandName =>
      brandName != null &&
      brandName!.trim().length >= 3 &&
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
      isUserVerified: isUserVerified ?? this.isUserVerified,
      uncertainFields: uncertainFields ?? this.uncertainFields,
    );
  }
}
