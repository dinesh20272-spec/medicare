import 'dart:typed_data';
import '../../features/medicines/domain/scanned_medicine_data.dart';

class MedicineLabelParser {
  MedicineLabelParser._();

  static const List<String> _knownGenerics = [
    'Paracetamol',
    'Acetaminophen',
    'Ibuprofen',
    'Metformin',
    'Amoxicillin',
    'Azithromycin',
    'Omeprazole',
    'Pantoprazole',
    'Rabeprazole',
    'Esomeprazole',
    'Atorvastatin',
    'Rosuvastatin',
    'Amlodipine',
    'Telmisartan',
    'Losartan',
    'Glimepiride',
    'Cetirizine',
    'Levocetirizine',
    'Aspirin',
    'Clopidogrel',
    'Diclofenac',
    'Montelukast',
    'Ciprofloxacin',
    'Levofloxacin',
    'Doxycycline',
    'Domperidone',
    'Ondansetron',
    'Cholecalciferol',
    'Vitamin D3',
    'Cyanocobalamin',
    'Ascorbic Acid',
    'Folic Acid',
  ];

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
    final genericName = _extractGenericName(lines, trimmed);

    final candidateNames = _extractBrandCandidates(
      lines,
      batchNumber: batchNumber,
      expiryDate: expiryDate,
      mfgDate: mfgDate,
      manufacturer: manufacturer,
      genericName: genericName,
      strength: strength,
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

  /// Compares two OCR passes (Pass 1: original-cropped, Pass 2: enhanced)
  /// and marks fields that disagree or appear in only one pass as uncertain.
  static ScannedMedicineData mergePasses(
    String pass1Text,
    String pass2Text, {
    Uint8List? imageBytes,
    DateTime? now,
  }) {
    final p1 = parse(pass1Text, imageBytes: imageBytes, now: now);
    final p2 = parse(pass2Text, imageBytes: imageBytes, now: now);

    if (pass2Text.trim().isEmpty) return p1;
    if (pass1Text.trim().isEmpty) {
      return p2.copyWith(uncertainFields: {'brandName'});
    }

    final uncertain = <String>{};

    T? pick<T>(T? a, T? b, String field) {
      if (a == null && b == null) return null;
      if (a != null && b != null) {
        if (a.toString().toLowerCase() == b.toString().toLowerCase()) {
          return a;
        }
        uncertain.add(field);
        return a;
      }
      uncertain.add(field);
      return a ?? b;
    }

    final mergedCandidates = <String>[];
    // Prioritize candidates appearing in both passes
    for (final c in p1.possibleBrandNames) {
      if (p2.possibleBrandNames
          .any((c2) => c2.toLowerCase() == c.toLowerCase())) {
        mergedCandidates.add(c);
      }
    }
    for (final c in [...p1.possibleBrandNames, ...p2.possibleBrandNames]) {
      if (!mergedCandidates.any((m) => m.toLowerCase() == c.toLowerCase())) {
        mergedCandidates.add(c);
      }
    }

    final brand = pick(p1.brandName, p2.brandName, 'brandName') ??
        (mergedCandidates.length == 1 ? mergedCandidates.first : null);
    final generic = pick(p1.genericName, p2.genericName, 'genericName');
    final strength = pick(p1.strength, p2.strength, 'strength');
    final form = pick(p1.dosageForm, p2.dosageForm, 'dosageForm');
    final mfg = pick(p1.manufacturer, p2.manufacturer, 'manufacturer');
    final exp = pick(p1.expiryDate, p2.expiryDate, 'expiryDate');
    final batch = pick(p1.batchNumber, p2.batchNumber, 'batchNumber');

    final combinedRaw = pass1Text.trim() == pass2Text.trim()
        ? pass1Text.trim()
        : '--- Pass 1 (Original) ---\n${pass1Text.trim()}\n\n--- Pass 2 (Enhanced) ---\n${pass2Text.trim()}';

    return ScannedMedicineData(
      brandName: brand,
      possibleBrandNames: mergedCandidates.take(6).toList(),
      genericName: generic,
      strength: strength,
      dosageForm: form,
      manufacturer: mfg,
      expiryDate: exp,
      isExpired: p1.isExpired || p2.isExpired,
      batchNumber: batch,
      mfgDate: p1.mfgDate ?? p2.mfgDate,
      otherVisibleText: combinedRaw,
      rawOcrText: combinedRaw,
      imageBytes: imageBytes,
      uncertainFields: uncertain,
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

    final dmy = RegExp(r'^(\d{1,2})[/\-.](\d{1,2})[/\-.](\d{2,4})$')
        .firstMatch(expiryStr);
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

  static String? _extractGenericName(List<String> lines, String fullText) {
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

    for (final generic in _knownGenerics) {
      if (RegExp('\\b${RegExp.escape(generic)}\\b', caseSensitive: false)
          .hasMatch(fullText)) {
        return generic;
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
    String? strength,
  }) {
    final noiseRegex = RegExp(
      r'\b(batch|b\.?\s*no|lot|exp|expiry|mfg|mfd|mrp|rs\.?|price|keep\s+out|children|store\s+in|cool|dry|protect|moisture|warning|caution|schedule|prescription|physician|dosage|composition|contains|each|manufactured|marketed|india|ltd|pvt|tablets?|capsules?|syrup|suspension|injection|ointment|cream|gel|drops|inhaler|solution|powder|spray)\b',
      caseSensitive: false,
    );

    final candidates = <String>[];
    for (var line in lines) {
      if (noiseRegex.hasMatch(line)) continue;
      if (batchNumber != null && line.contains(batchNumber)) continue;
      if (expiryDate != null && line.contains(expiryDate)) continue;
      if (mfgDate != null && line.contains(mfgDate)) continue;
      if (manufacturer != null && line == manufacturer) continue;

      // Handle combined lines like "DOLO 650 PARACETAMOL 650 mg"
      if (genericName != null) {
        final genIdx =
            line.toLowerCase().indexOf(genericName.toLowerCase());
        if (genIdx > 0) {
          line = line.substring(0, genIdx).trim();
        } else if (line.toLowerCase() == genericName.toLowerCase()) {
          continue;
        }
      }
      if (strength != null) {
        if (line.toLowerCase() == strength.toLowerCase()) continue;
        if (line.toLowerCase().endsWith(strength.toLowerCase())) {
          final withoutStrength =
              line.substring(0, line.length - strength.length).trim();
          if (withoutStrength.length >= 3) {
            line = withoutStrength;
          }
        }
      }

      if (line.length < 3 || line.length > 55) continue;
      if (RegExp(r'^[\d\W]+$').hasMatch(line)) continue;

      if (!candidates.contains(line)) {
        candidates.add(line);
      }
      if (candidates.length >= 6) break;
    }
    return candidates;
  }
}
