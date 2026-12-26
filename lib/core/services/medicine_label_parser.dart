import 'dart:typed_data';
import '../../features/medicines/domain/scanned_medicine_data.dart';

class OcrLineInput {
  final String text;
  final double left;
  final double top;
  final double width;
  final double height;
  final double angle;

  const OcrLineInput({
    required this.text,
    this.left = 0,
    this.top = 0,
    this.width = 0,
    this.height = 0,
    this.angle = 0,
  });
}

class _ScoredCandidate {
  final String cleanedText;
  final String originalLine;
  final double score;
  final String reason;

  const _ScoredCandidate({
    required this.cleanedText,
    required this.originalLine,
    required this.score,
    required this.reason,
  });
}

class MedicineLabelParser {
  MedicineLabelParser._();

  static const List<String> _knownGenerics = [
    'Paracetamol',
    'Acetaminophen',
    'Ibuprofen',
    'Metformin',
    'Amoxicillin',
    'Clavulanate',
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

  // Lines that are purely boilerplate/storage/warning/legal metadata and should
  // NOT be selected as a medicine brand name.
  static final RegExp _boilerplateLineRegex = RegExp(
    r'^(?:batch|b\.?\s*no|lot|exp(?:iry)?|mfg|mfd|mrp|rs\.?|price|keep\s+out|store\s+in|cool|dry|protect\s+from|warning|caution|schedule\s+[a-z0-9]+|prescription|to\s+be\s+sold|registered|regd\.?\s*off|lic\.?\s*no|mfg\.?\s*lic|fssai|marketed\s+by|manufactured\s+by|mfd\.?\s*by|composition|dosage\s*:|directions|not\s+for\s+sale|for\s+external|incl\.?\s*of\s*all\s*taxes|per\s+\d+\s*(?:tabs?|caps?|strip))',
    caseSensitive: false,
  );

  // Suffix tokens that commonly appear right next to a brand name on strips
  // (e.g. "Dolo 650 Tablets", "Azithral 500 mg Tablet IP"). We strip them ONLY
  // from the brand candidate string instead of throwing away the whole line.
  static final RegExp _trailingDosageOrStdRegex = RegExp(
    r'\s+\b(?:tablets?|tabs?|capsules?|caps?|syrup|suspension|injection|inj\.?|ointment|cream|gel|drops|inhaler|solution|powder|spray|ip|bp|usp|ph\.?\s*eur\.?|film[- ]coated|extended[- ]release|sustained[- ]release|sr|er|xr|cr|mr|dr)\b\.?$',
    caseSensitive: false,
  );

  static final RegExp _pureDosageFormRegex = RegExp(
    r'^(?:tablets?|tabs?|capsules?|caps?|syrup|suspension|injection|ointment|cream|gel|drops|inhaler|solution|powder|spray|ip|bp|usp|rx)$',
    caseSensitive: false,
  );

  static ScannedMedicineData parse(
    String rawText, {
    Uint8List? imageBytes,
    Uint8List? enhancedImageBytes,
    DateTime? now,
  }) {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      return ScannedMedicineData(
        rawOcrText: '',
        imageBytes: imageBytes,
        enhancedImageBytes: enhancedImageBytes,
        extractionReason: 'OCR returned no readable text.',
      );
    }

    final lines = trimmed
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .map((l) => OcrLineInput(text: l))
        .toList();

    return parseWithLines(
      lines,
      rawText: trimmed,
      imageBytes: imageBytes,
      enhancedImageBytes: enhancedImageBytes,
      now: now,
    );
  }

  static ScannedMedicineData parseWithLines(
    List<OcrLineInput> lineInputs, {
    required String rawText,
    Uint8List? imageBytes,
    Uint8List? enhancedImageBytes,
    DateTime? now,
  }) {
    final trimmed = rawText.trim();
    final nonEmptyInputs =
        lineInputs.where((l) => l.text.trim().isNotEmpty).toList();
    if (trimmed.isEmpty && nonEmptyInputs.isEmpty) {
      return ScannedMedicineData(
        rawOcrText: '',
        imageBytes: imageBytes,
        enhancedImageBytes: enhancedImageBytes,
        extractionReason: 'OCR returned no readable text.',
      );
    }

    final lines = nonEmptyInputs.map((l) => l.text.trim()).toList();
    final fullText = trimmed.isNotEmpty ? trimmed : lines.join('\n');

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
    final strength = _extractStrength(fullText);
    final dosageForm = _extractDosageForm(fullText);
    final manufacturer = _extractManufacturer(lines);
    final genericName = _extractGenericName(lines, fullText);

    final scored = _scoreBrandCandidates(
      nonEmptyInputs,
      batchNumber: batchNumber,
      expiryDate: expiryDate,
      mfgDate: mfgDate,
      manufacturer: manufacturer,
      genericName: genericName,
      strength: strength,
    );

    final candidateNames = scored.map((c) => c.cleanedText).toList();
    String? brandName;
    double brandConfidence = 0.0;
    final uncertain = <String>{};
    String reason;

    if (scored.isEmpty) {
      reason =
          'OCR read ${lines.length} line(s), but all lines looked like metadata, warnings, dates, or batch codes. Please select the medicine name from the detected text below or enter it manually.';
      uncertain.add('brandName');
    } else if (scored.length == 1) {
      brandName = scored.first.cleanedText;
      brandConfidence = (scored.first.score / 100).clamp(0.45, 0.92);
      reason = 'Single brand candidate selected (${scored.first.reason}).';
    } else {
      final top = scored.first;
      final second = scored[1];
      final gap = top.score - second.score;
      brandName = top.cleanedText;
      if (gap >= 16) {
        brandConfidence = (0.65 + (gap / 100)).clamp(0.65, 0.94);
        reason =
            'Top candidate "${top.cleanedText}" outranked alternatives by ${gap.toStringAsFixed(0)} pts (${top.reason}).';
      } else {
        brandConfidence = 0.45;
        uncertain.add('brandName');
        reason =
            'Multiple close candidates found ("${top.cleanedText}" vs "${second.cleanedText}"). Marked uncertain for user selection.';
      }
    }

    return ScannedMedicineData(
      brandName: brandName,
      possibleBrandNames: candidateNames.take(8).toList(),
      genericName: genericName,
      strength: strength,
      dosageForm: dosageForm,
      manufacturer: manufacturer,
      expiryDate: expiryDate,
      isExpired: isExpired,
      batchNumber: batchNumber,
      mfgDate: mfgDate,
      otherVisibleText: fullText,
      rawOcrText: fullText,
      imageBytes: imageBytes,
      enhancedImageBytes: enhancedImageBytes,
      allReadableLines: lines,
      brandConfidence: brandConfidence,
      extractionReason: reason,
      uncertainFields: uncertain,
    );
  }

  static ScannedMedicineData mergePasses(
    String pass1Text,
    String pass2Text, {
    Uint8List? imageBytes,
    Uint8List? enhancedImageBytes,
    DateTime? now,
  }) {
    final p1Lines = pass1Text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .map((l) => OcrLineInput(text: l))
        .toList();
    final p2Lines = pass2Text
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .map((l) => OcrLineInput(text: l))
        .toList();

    return mergePassResults(
      pass1Text: pass1Text,
      pass1Lines: p1Lines,
      pass2Text: pass2Text,
      pass2Lines: p2Lines,
      imageBytes: imageBytes,
      enhancedImageBytes: enhancedImageBytes,
      now: now,
    );
  }

  static ScannedMedicineData mergePassResults({
    required String pass1Text,
    required List<OcrLineInput> pass1Lines,
    required String pass2Text,
    required List<OcrLineInput> pass2Lines,
    Uint8List? imageBytes,
    Uint8List? enhancedImageBytes,
    List<OcrTextBlockInfo> detectedBlocks = const [],
    DateTime? now,
  }) {
    final p1 = parseWithLines(
      pass1Lines,
      rawText: pass1Text,
      imageBytes: imageBytes,
      enhancedImageBytes: enhancedImageBytes,
      now: now,
    );
    final p2 = parseWithLines(
      pass2Lines,
      rawText: pass2Text,
      imageBytes: imageBytes,
      enhancedImageBytes: enhancedImageBytes,
      now: now,
    );

    final readableSet = <String>{};
    for (final l in [...p1.allReadableLines, ...p2.allReadableLines]) {
      final t = l.trim();
      if (t.isNotEmpty) readableSet.add(t);
    }

    if (pass2Text.trim().isEmpty && pass2Lines.isEmpty) {
      return p1.copyWith(
        detectedBlocks: detectedBlocks,
        allReadableLines: readableSet.toList(),
        enhancedImageBytes: enhancedImageBytes,
      );
    }
    if (pass1Text.trim().isEmpty && pass1Lines.isEmpty) {
      final u = Set<String>.from(p2.uncertainFields)..add('brandName');
      return p2.copyWith(
        detectedBlocks: detectedBlocks,
        allReadableLines: readableSet.toList(),
        enhancedImageBytes: enhancedImageBytes,
        uncertainFields: u,
        extractionReason:
            'Only enhanced Pass 2 found text. ${p2.extractionReason}',
      );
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
    // Prioritize candidates agreed upon by both OCR passes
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

    String? brand;
    double brandConfidence;
    String reason;

    if (p1.brandName != null &&
        p2.brandName != null &&
        p1.brandName!.toLowerCase() == p2.brandName!.toLowerCase()) {
      brand = p1.brandName;
      brandConfidence = ((p1.brandConfidence + p2.brandConfidence) / 2 + 0.1)
          .clamp(0.55, 0.96);
      reason =
          'Both OCR passes agreed on "$brand". (${p1.extractionReason})';
    } else if (mergedCandidates.isNotEmpty) {
      brand = p1.brandName ?? p2.brandName ?? mergedCandidates.first;
      brandConfidence = 0.5;
      uncertain.add('brandName');
      reason =
          'OCR passes differed ("${p1.brandName ?? 'none'}" vs "${p2.brandName ?? 'none'}"). Selected "$brand" as top candidate for verification.';
    } else {
      brand = null;
      brandConfidence = 0.0;
      uncertain.add('brandName');
      reason =
          'OCR read ${readableSet.length} line(s), but none matched a clear brand pattern. Please tap the right line from the detected text below.';
    }

    final generic = pick(p1.genericName, p2.genericName, 'genericName');
    final strength = pick(p1.strength, p2.strength, 'strength');
    final form = pick(p1.dosageForm, p2.dosageForm, 'dosageForm');
    final mfg = pick(p1.manufacturer, p2.manufacturer, 'manufacturer');
    final exp = pick(p1.expiryDate, p2.expiryDate, 'expiryDate');
    final batch = pick(p1.batchNumber, p2.batchNumber, 'batchNumber');

    final combinedRaw = pass1Text.trim() == pass2Text.trim()
        ? pass1Text.trim()
        : '--- Pass 1 (Original) ---\n${pass1Text.trim()}\n\n--- Pass 2 (Enhanced) ---\n${pass2Text.trim()}';

    // Annotate detected blocks that match the extracted brand candidate
    final annotatedBlocks = detectedBlocks.map((b) {
      final matchesBrand = brand != null &&
          b.text.toLowerCase().contains(brand.toLowerCase());
      return matchesBrand
          ? OcrTextBlockInfo(
              text: b.text,
              passLabel: b.passLabel,
              left: b.left,
              top: b.top,
              width: b.width,
              height: b.height,
              angle: b.angle,
              isLikelyBrand: true,
              note: 'Matches extracted brand candidate',
            )
          : b;
    }).toList();

    return ScannedMedicineData(
      brandName: brand,
      possibleBrandNames: mergedCandidates.take(8).toList(),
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
      enhancedImageBytes: enhancedImageBytes,
      detectedBlocks: annotatedBlocks,
      allReadableLines: readableSet.toList(),
      brandConfidence: brandConfidence,
      extractionReason: reason,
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

  static String _cleanBrandLine(
    String raw, {
    String? genericName,
    String? strength,
  }) {
    var line = raw.trim();

    // Strip leading "Rx" mark if attached
    line = line.replaceFirst(RegExp(r'^Rx\s+', caseSensitive: false), '');

    // Handle combined lines like "DOLO 650 PARACETAMOL 650 mg"
    if (genericName != null && genericName.length >= 3) {
      final genIdx = line.toLowerCase().indexOf(genericName.toLowerCase());
      if (genIdx > 1) {
        line = line.substring(0, genIdx).trim();
      }
    }

    // Iteratively strip trailing dosage form / pharmacopeia tokens
    for (var i = 0; i < 3; i++) {
      final updated = line.replaceFirst(_trailingDosageOrStdRegex, '').trim();
      if (updated == line) break;
      line = updated;
    }

    // Strip trailing strength unit if preceded by brand name
    if (strength != null) {
      final lower = line.toLowerCase();
      final strLower = strength.toLowerCase();
      if (lower.endsWith(strLower)) {
        final prefix = line.substring(0, line.length - strength.length).trim();
        if (prefix.length >= 2) {
          line = prefix;
        }
      }
    }

    // Strip trailing separators
    line = line.replaceFirst(RegExp(r'[\-:,\|/]+$'), '').trim();
    return line;
  }

  static List<_ScoredCandidate> _scoreBrandCandidates(
    List<OcrLineInput> inputs, {
    String? batchNumber,
    String? expiryDate,
    String? mfgDate,
    String? manufacturer,
    String? genericName,
    String? strength,
  }) {
    double maxHeight = 0;
    double maxTop = 0;
    for (final item in inputs) {
      if (item.height > maxHeight) maxHeight = item.height;
      if (item.top > maxTop) maxTop = item.top;
    }

    final scored = <_ScoredCandidate>[];
    final seen = <String>{};

    for (var idx = 0; idx < inputs.length; idx++) {
      final item = inputs[idx];
      final rawLine = item.text.trim();
      if (rawLine.isEmpty) continue;
      if (_boilerplateLineRegex.hasMatch(rawLine)) continue;
      if (_pureDosageFormRegex.hasMatch(rawLine)) continue;
      if (RegExp(r'^[\d\W]+$').hasMatch(rawLine)) continue;
      if (batchNumber != null && rawLine.contains(batchNumber)) continue;
      if (expiryDate != null && rawLine.contains(expiryDate)) continue;
      if (mfgDate != null && rawLine.contains(mfgDate)) continue;
      if (manufacturer != null && rawLine == manufacturer) continue;
      if (genericName != null &&
          rawLine.toLowerCase() == genericName.toLowerCase()) {
        continue;
      }
      if (strength != null && rawLine.toLowerCase() == strength.toLowerCase()) {
        continue;
      }
      if (RegExp(r'\b(pvt\.?\s*ltd|private\s+limited|road|street|plot|pincode|www\.|\.com)\b',
              caseSensitive: false)
          .hasMatch(rawLine)) {
        continue;
      }

      final cleaned = _cleanBrandLine(
        rawLine,
        genericName: genericName,
        strength: strength,
      );
      if (cleaned.length < 3 || cleaned.length > 48) continue;
      if (_pureDosageFormRegex.hasMatch(cleaned)) continue;
      if (RegExp(r'^[\d\W]+$').hasMatch(cleaned)) continue;
      // Reject short random OCR fragments such as "Sm", "Sr", "Lm", "No", "Mg"
      final alphaCount =
          RegExp(r'[A-Za-z]').allMatches(cleaned).length;
      if (alphaCount < 3) continue;
      if (RegExp(r'^(?:sm|sr|ir|dr|mr|no|ok|na|tm|ltd|inc|pvt|ph|pp|ss)$',
              caseSensitive: false)
          .hasMatch(cleaned)) {
        continue;
      }

      final key = cleaned.toLowerCase();
      if (seen.contains(key)) continue;
      seen.add(key);

      double score = 30;
      final reasons = <String>[];

      // 1. Font height prominence (strongest visual signal from ML Kit)
      if (maxHeight > 0 && item.height > 0) {
        final ratio = (item.height / maxHeight).clamp(0.0, 1.0);
        score += ratio * 35;
        if (ratio >= 0.8) reasons.add('large print');
      }

      // 2. Vertical position (upper portion of label)
      if (maxTop > 0 && item.top >= 0) {
        final topRatio = 1.0 - (item.top / maxTop).clamp(0.0, 1.0);
        score += topRatio * 12;
      } else if (idx == 0) {
        score += 18;
        reasons.add('first line');
      } else if (idx == 1) {
        score += 10;
      }

      // 3. Concise brand-like word count (1-3 words)
      final wordCount = cleaned.split(RegExp(r'\s+')).length;
      if (wordCount <= 3) {
        score += 10;
        reasons.add('concise');
      } else if (wordCount > 5) {
        score -= 15;
      }

      // 4. Alphanumeric brand pattern (e.g. "Dolo 650", "Pan-40", "Azee 500")
      if (RegExp(r'^[A-Za-z][A-Za-z0-9\-\s]{1,30}$').hasMatch(cleaned)) {
        score += 8;
      }

      // 5. Line originally included strength right after the brand name
      if (strength != null &&
          rawLine.toLowerCase().contains(strength.toLowerCase())) {
        score += 10;
        reasons.add('near strength');
      }

      // 6. Penalize long sentence-like descriptions
      if (cleaned.length > 32) {
        score -= 12;
      }

      scored.add(_ScoredCandidate(
        cleanedText: cleaned,
        originalLine: rawLine,
        score: score,
        reason: reasons.isEmpty ? 'text line' : reasons.join(', '),
      ));
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored;
  }
}
