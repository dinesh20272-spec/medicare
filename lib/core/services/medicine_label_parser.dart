import 'dart:typed_data';
import '../../features/medicines/domain/scanned_medicine_data.dart';

class MedicineLabelParser {
  MedicineLabelParser._();

  static ScannedMedicineData parse(
    String rawText, {
    Uint8List? imageBytes,
    DateTime? now,
  }) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      return ScannedMedicineData(
        rawOcrText: '',
        imageBytes: imageBytes,
      );
    }

    final lines = trimmed
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final batchNumber = _extractBatch(lines);
    final expiryDate = _extractDateField(
      lines,
      RegExp(r'\b(?:exp(?:iry)?|use\s*before|best\s*before)\b',
          caseSensitive: false),
    );
    final mfgDate = _extractDateField(
      lines,
      RegExp(r'\b(?:mfg|mfd|manufactured\s*(?:on|date)?)\b',
          caseSensitive: false),
    );
    final isExpired = _checkIfExpired(expiryDate, now ?? DateTime.now());
    final strength = _extractStrength(trimmed);
    final dosageForm = _extractDosageForm(trimmed);
    final manufacturer = _extractManufacturer(lines);
    final genericName = _extractGenericName(lines);

    final candidateNames = _extractBrandCandidates(
      lines,
      batchNumber: batchNumber,
      expiryDate: expiryDate,
      mfgDate: mfgDate,
      manufacturer: manufacturer,
      genericName: genericName,
    );

    final brandName = candidateNames.length == 1 ? candidateNames.first : null;

    return ScannedMedicineData(
      brandName: brandName,
      possibleBrandNames: candidateNames,
      genericName: genericName,
      strength: strength,
      dosageForm: dosageForm,
      manufacturer: manufacturer,
      expiryDate: expiryDate,
      isExpired: isExpired,
      batchNumber: batchNumber,
      mfgDate: mfgDate,
      otherVisibleText: trimmed,
      rawOcrText: trimmed,
      imageBytes: imageBytes,
    );
  }

  static String? _extractStrength(String text) {
    final match = RegExp(
      r'\b(\d+(?:\.\d+)?\s*(?:mg|mcg|ug|g|ml|iu|%|mg/\d+\s*ml))\b',
      caseSensitive: false,
    ).firstMatch(text);
    return match?.group(1)?.trim();
  }

  static String? _extractDosageForm(String text) {
    final forms = [
      'Tablet',
      'Tablets',
      'Capsule',
      'Capsules',
      'Syrup',
      'Suspension',
      'Injection',
      'Cream',
      'Ointment',
      'Gel',
      'Drops',
      'Inhaler',
      'Solution',
      'Powder',
      'Spray',
    ];
    for (final form in forms) {
      if (RegExp('\\b$form\\b', caseSensitive: false).hasMatch(text)) {
        if (form.endsWith('s') && form != 'Drops') {
          return form.substring(0, form.length - 1);
        }
        return form;
      }
    }
    return null;
  }

  static String? _extractBatch(List<String> lines) {
    final pattern = RegExp(
      r'(?:batch\s*(?:no\.?|#)?|b\.?\s*no\.?|lot\s*(?:no\.?)?)\s*[:.\-]?\s*([A-Za-z0-9\-/]{3,20})',
      caseSensitive: false,
    );
    for (final line in lines) {
      final m = pattern.firstMatch(line);
      if (m != null) {
        return m.group(1)?.trim();
      }
    }
    return null;
  }

  static String? _extractDateField(List<String> lines, RegExp labelRegex) {
    final datePattern = RegExp(
      r'(\d{1,2}[/\-.]\d{2,4}(?:[/\-.]\d{2,4})?|(?:jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*[\s\-,/]+\d{2,4})',
      caseSensitive: false,
    );
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (!labelRegex.hasMatch(line)) continue;
      final sameLine = datePattern.firstMatch(line);
      if (sameLine != null) return sameLine.group(1)?.trim();
      if (i + 1 < lines.length) {
        final nextLine = datePattern.firstMatch(lines[i + 1]);
        if (nextLine != null) return nextLine.group(1)?.trim();
      }
    }
    return null;
  }

  static bool _checkIfExpired(String? expiryStr, DateTime now) {
    if (expiryStr == null || expiryStr.isEmpty) return false;
    final numeric = RegExp(r'^(\d{1,2})[/\-.](\d{2,4})$').firstMatch(expiryStr);
    if (numeric != null) {
      final month = int.tryParse(numeric.group(1)!);
      var year = int.tryParse(numeric.group(2)!);
      if (month == null || year == null || month < 1 || month > 12) {
        return false;
      }
      if (year < 100) year += 2000;
      final expEndOfMonth = DateTime(year, month + 1, 0, 23, 59, 59);
      return expEndOfMonth.isBefore(now);
    }

    final dmy =
        RegExp(r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})$').firstMatch(expiryStr);
    if (dmy != null) {
      final day = int.tryParse(dmy.group(1)!);
      final month = int.tryParse(dmy.group(2)!);
      var year = int.tryParse(dmy.group(3)!);
      if (day == null || month == null || year == null) return false;
      if (year < 100) year += 2000;
      if (month < 1 || month > 12 || day < 1 || day > 31) return false;
      final expDate = DateTime(year, month, day, 23, 59, 59);
      return expDate.isBefore(now);
    }
    return false;
  }

  static String? _extractManufacturer(List<String> lines) {
    final mfgPrefix = RegExp(
      r'^(?:mfd\.?\s*by|manufactured\s*by|marketed\s*by|mfg\.?\s*by)\s*[:.\-]?\s*(.+)$',
      caseSensitive: false,
    );
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      final m = mfgPrefix.firstMatch(line);
      if (m != null) {
        final rest = m.group(1)?.trim() ?? '';
        if (rest.isNotEmpty) return rest;
        if (i + 1 < lines.length) return lines[i + 1];
      }
    }
    for (final line in lines) {
      if (RegExp(r'\b(pharma|pharmaceuticals|laboratories|labs|healthcare)\b',
              caseSensitive: false)
          .hasMatch(line)) {
        return line;
      }
    }
    return null;
  }

  static String? _extractGenericName(List<String> lines) {
    final compPrefix = RegExp(
      r'^(?:composition|active\s*ingredient|generic(?:\s*name)?|each\s*(?:tablet|capsule|ml)\s*contains)\s*[:.\-]?\s*(.*)$',
      caseSensitive: false,
    );
    for (var i = 0; i < lines.length; i++) {
      final m = compPrefix.firstMatch(lines[i]);
      if (m != null) {
        final rest = m.group(1)?.trim() ?? '';
        if (rest.length >= 3) return rest;
        if (i + 1 < lines.length) return lines[i + 1];
      }
    }
    return null;
  }

  static List<String> _extractBrandCandidates(
    List<String> lines, {
    String? batchNumber,
    String? expiryDate,
    String? mfgDate,
    String? manufacturer,
    String? genericName,
  }) {
    final noiseRegex = RegExp(
      r'\b(batch|b\.?\s*no|lot|exp|expiry|mfg|mfd|mrp|rs\.?|price|keep\s+out|children|store\s+in|cool|dry|protect|moisture|warning|caution|schedule|prescription|physician|dosage|composition|contains|each|manufactured|marketed|india|ltd|pvt|tablets?|capsules?|syrup|suspension|injection|ointment|cream|gel|drops|inhaler|solution|powder|spray)\b',
      caseSensitive: false,
    );

    final candidates = <String>[];
    for (final line in lines) {
      if (line.length < 3 || line.length > 55) continue;
      if (RegExp(r'^[\d\W]+$').hasMatch(line)) continue;
      if (noiseRegex.hasMatch(line)) continue;
      if (batchNumber != null && line.contains(batchNumber)) continue;
      if (expiryDate != null && line.contains(expiryDate)) continue;
      if (mfgDate != null && line.contains(mfgDate)) continue;
      if (manufacturer != null && line == manufacturer) continue;
      if (genericName != null && line == genericName) continue;

      if (!candidates.contains(line)) {
        candidates.add(line);
      }
      if (candidates.length >= 6) break;
    }
    return candidates;
  }
}
