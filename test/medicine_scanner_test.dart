import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:medicare/core/services/image_quality_service.dart';
import 'package:medicare/core/services/medicine_label_parser.dart';

void main() {
  group('MedicineLabelParser safety & accuracy', () {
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

    test('never invents missing expiry date and never treats batch as name', () {
      const ocrNoExpiry = '''
Batch No: B99812
Keep out of reach of children
Store in a cool dry place
''';
      final data = MedicineLabelParser.parse(ocrNoExpiry);
      expect(data.expiryDate, isNull);
      expect(data.batchNumber, 'B99812');
      expect(data.brandName, isNull);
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

    test('asks user to select when multiple candidate names appear', () {
      const multiOcr = '''
Glucophage
Metformin Hydrochloride
500 mg
''';
      final data = MedicineLabelParser.parse(multiOcr);
      expect(data.brandName, isNull);
      expect(data.possibleBrandNames.length, greaterThan(1));
      expect(data.strength, '500 mg');
    });

    test('returns empty unverified fields for unreadable text', () {
      final data = MedicineLabelParser.parse('');
      expect(data.brandName, isNull);
      expect(data.genericName, isNull);
      expect(data.strength, isNull);
      expect(data.expiryDate, isNull);
      expect(data.batchNumber, isNull);
    });
  });

  group('ImageQualityService checks', () {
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

    test('accepts well-lit sharp high-resolution image', () {
      final sharp = img.Image(width: 640, height: 480);
      img.fill(sharp, color: img.ColorRgb8(220, 220, 220));
      // Draw high-contrast label text bars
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
    });
  });
}
