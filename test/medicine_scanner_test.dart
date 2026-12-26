import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:medicare/core/services/image_preprocessor.dart';
import 'package:medicare/core/services/image_quality_service.dart';
import 'package:medicare/core/services/medicine_label_parser.dart';

void main() {
  group('MedicineLabelParser safety, geometry & unfamiliar brands', () {
    test('extracts structured fields from clear medicine packaging', () {
      const sampleOcr = '''
Dolo-650
Composition: Paracetamol IP 650 mg
Tablets
Mfd. by Micro Labs Ltd
Batch No: ML2409A
Mfg: 01/2026
Exp: 12/2028
''';
      final data = MedicineLabelParser.parse(
        sampleOcr,
        now: DateTime(2026, 12, 25),
      );
      expect(data.brandName, 'Dolo-650');
      expect(data.genericName, 'Paracetamol IP 650 mg');
      expect(data.strength, '650 mg');
      expect(data.dosageForm, 'Tablet');
      expect(data.manufacturer, 'Micro Labs Ltd');
      expect(data.batchNumber, 'ML2409A');
      expect(data.mfgDate, '01/2026');
      expect(data.expiryDate, '12/2028');
      expect(data.isExpired, isFalse);
    });

    test('recognizes unfamiliar brand name with trailing Tablets IP', () {
      const unfamiliarOcr = '''
QuraNex-500 Tablets IP
Composition: Levofloxacin 500 mg
Keep out of reach of children
Batch No: QN8812
Exp: 09/2029
''';
      final data = MedicineLabelParser.parse(
        unfamiliarOcr,
        now: DateTime(2026, 12, 25),
      );
      expect(data.brandName, 'QuraNex-500');
      expect(data.strength, '500 mg');
      expect(data.dosageForm, 'Tablet');
      expect(data.batchNumber, 'QN8812');
    });

    test('uses ML Kit bounding-box height to rank real brand above small print', () {
      final lines = [
        const OcrLineInput(
          text: 'For Oral Use Only',
          top: 20,
          left: 20,
          width: 180,
          height: 16,
        ),
        const OcrLineInput(
          text: 'Zolvit-250 Capsules',
          top: 60,
          left: 20,
          width: 320,
          height: 58,
        ),
        const OcrLineInput(
          text: 'Each capsule contains 250 mg',
          top: 130,
          left: 20,
          width: 260,
          height: 18,
        ),
      ];
      final data = MedicineLabelParser.parseWithLines(
        lines,
        rawText: lines.map((l) => l.text).join('\n'),
      );
      expect(data.brandName, 'Zolvit-250');
      expect(data.strength, '250 mg');
      expect(data.dosageForm, 'Capsule');
      expect(data.extractionReason, contains('large print'));
    });

    test('splits single-line DOLO 650 PARACETAMOL 650 mg accurately', () {
      const lineOcr = 'DOLO 650 PARACETAMOL 650 mg\nTablets';
      final data = MedicineLabelParser.parse(lineOcr);
      expect(data.brandName, 'DOLO 650');
      expect(data.genericName, 'Paracetamol');
      expect(data.strength, '650 mg');
      expect(data.dosageForm, 'Tablet');
    });

    test('mergePasses marks disagreeing fields as uncertain', () {
      const pass1 = 'DOLO 650\nParacetamol\n650 mg\nExp: 12/2028';
      const pass2 = 'DOLO 650\nParacetamol\n500 mg\nExp: 12/2028';
      final merged = MedicineLabelParser.mergePasses(
        pass1,
        pass2,
        now: DateTime(2026, 12, 25),
      );
      expect(merged.brandName, 'DOLO 650');
      expect(merged.uncertainFields, contains('strength'));
      expect(merged.uncertainFields, isNot(contains('brandName')));
    });

    test('never invents missing expiry date and exposes readable lines', () {
      const ocrNoExpiry = '''
Batch No: B99812
Keep out of reach of children
Store in a cool dry place
''';
      final data = MedicineLabelParser.parse(ocrNoExpiry);
      expect(data.expiryDate, isNull);
      expect(data.batchNumber, 'B99812');
      expect(data.brandName, isNull);
      expect(data.hasReadableText, isTrue);
      expect(data.allReadableLines.length, 3);
      expect(data.extractionReason, isNotEmpty);
    });

    test('flags expired medicine date in the past', () {
      const expiredOcr = '''
Amoxil 500 mg
Capsule
Exp: 05/2024
''';
      final data = MedicineLabelParser.parse(
        expiredOcr,
        now: DateTime(2026, 12, 25),
      );
      expect(data.expiryDate, '05/2024');
      expect(data.isExpired, isTrue);
    });

    test('picks top candidate and flags uncertain when two brands tie', () {
      const multiOcr = '''
Glucophage
Augmentin
500 mg
''';
      final data = MedicineLabelParser.parse(multiOcr);
      expect(data.possibleBrandNames.length, greaterThan(1));
      expect(data.strength, '500 mg');
      expect(data.extractionReason, isNotEmpty);
    });

    test('rejects short OCR fragment Sm as medicine brand name', () {
      const noisyOcr = '''
Sm
QuraNex-500 Tablets
500 mg
''';
      final data = MedicineLabelParser.parse(noisyOcr);
      expect(data.brandName, isNot('Sm'));
      expect(data.brandName, 'QuraNex-500');
      expect(data.strength, '500 mg');
    });

    test('returns empty unverified fields for unreadable text', () {
      final data = MedicineLabelParser.parse('');
      expect(data.brandName, isNull);
      expect(data.genericName, isNull);
      expect(data.strength, isNull);
      expect(data.expiryDate, isNull);
      expect(data.batchNumber, isNull);
      expect(data.hasReadableText, isFalse);
    });
  });

  group('ImageQualityService & ImagePreprocessor', () {
    test('rejects low resolution image', () {
      final small = img.Image(width: 100, height: 100);
      final bytes = Uint8List.fromList(img.encodePng(small));
      final res = ImageQualityService.instance.evaluate(bytes);
      expect(res.isAcceptable, isFalse);
      expect(res.warningMessage,
          ImageQualityService.insufficientQualityMessage);
    });

    test('rejects dark / blurry uniform image', () {
      final dark = img.Image(width: 640, height: 480);
      img.fill(dark, color: img.ColorRgb8(10, 10, 10));
      final bytes = Uint8List.fromList(img.encodePng(dark));
      final res = ImageQualityService.instance.evaluate(bytes);
      expect(res.isAcceptable, isFalse);
      expect(res.issues, contains('Poor lighting (image is too dark)'));
      expect(res.issues, contains('Blurry image (text edges are not sharp)'));
    });

    test('detects heavy glare on reflective aluminium foil', () {
      final foil = img.Image(width: 640, height: 480);
      img.fill(foil, color: img.ColorRgb8(255, 255, 255));
      img.fillRect(
        foil,
        x1: 20,
        y1: 20,
        x2: 200,
        y2: 200,
        color: img.ColorRgb8(80, 80, 80),
      );
      final bytes = Uint8List.fromList(img.encodePng(foil));
      final res = ImageQualityService.instance.evaluate(bytes);
      expect(res.isAcceptable, isFalse);
      expect(res.glareRatio, greaterThan(0.28));
    });

    test('preserves full dimensions without clipping edge medicine names', () {
      final sharp = img.Image(width: 640, height: 480);
      img.fill(sharp, color: img.ColorRgb8(220, 220, 220));
      for (var y = 100; y < 300; y += 20) {
        img.fillRect(
          sharp,
          x1: 80,
          y1: y,
          x2: 560,
          y2: y + 8,
          color: img.ColorRgb8(20, 20, 20),
        );
      }
      final bytes = Uint8List.fromList(img.encodePng(sharp));
      final res = ImageQualityService.instance.evaluate(bytes);
      expect(res.isAcceptable, isTrue);

      final pre = ImagePreprocessor.process(bytes);
      final decodedFull = img.decodeImage(pre.orientedFullBytes);
      expect(decodedFull?.width, 640);
      expect(decodedFull?.height, 480);
      expect(pre.enhancedForOcrBytes, isNotEmpty);
    });
  });
}
