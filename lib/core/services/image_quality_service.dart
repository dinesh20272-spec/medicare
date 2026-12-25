import 'dart:typed_data';
import 'package:image/image.dart' as img;

class ImageQualityResult {
  final bool isAcceptable;
  final List<String> issues;
  final String? warningMessage;
  final int width;
  final int height;
  final double meanBrightness;
  final double glareRatio;
  final double sharpnessScore;

  const ImageQualityResult({
    required this.isAcceptable,
    required this.issues,
    this.warningMessage,
    required this.width,
    required this.height,
    required this.meanBrightness,
    required this.glareRatio,
    required this.sharpnessScore,
  });
}

class ImageQualityService {
  ImageQualityService._();
  static final ImageQualityService instance = ImageQualityService._();

  static const String insufficientQualityMessage =
      'Image quality is insufficient. Please capture a clearer image with the medicine name fully visible.';

  ImageQualityResult evaluate(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      return const ImageQualityResult(
        isAcceptable: false,
        issues: ['Could not decode image'],
        warningMessage: insufficientQualityMessage,
        width: 0,
        height: 0,
        meanBrightness: 0,
        glareRatio: 0,
        sharpnessScore: 0,
      );
    }

    final oriented = img.bakeOrientation(decoded);
    final width = oriented.width;
    final height = oriented.height;
    final issues = <String>[];

    if (width < 320 || height < 240) {
      issues.add('Low resolution (${width}x$height)');
    }

    final sample = width > 320 ? img.copyResize(oriented, width: 320) : oriented;
    final sw = sample.width;
    final sh = sample.height;
    final totalPixels = sw * sh;

    final gray = List<double>.filled(totalPixels, 0);
    double sumLum = 0;
    int glarePixels = 0;

    for (var y = 0; y < sh; y++) {
      for (var x = 0; x < sw; x++) {
        final p = sample.getPixel(x, y);
        final lum = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
        gray[y * sw + x] = lum;
        sumLum += lum;
        if (lum >= 248) {
          glarePixels++;
        }
      }
    }

    final meanBrightness = sumLum / totalPixels;
    final glareRatio = glarePixels / totalPixels;

    if (meanBrightness < 38) {
      issues.add('Poor lighting (image is too dark)');
    } else if (meanBrightness > 242) {
      issues.add('Overexposed (image is too bright / washed out)');
    }

    if (glareRatio > 0.28) {
      issues.add('Heavy glare detected (tilt foil strip slightly away from light)');
    }

    double lapSum = 0;
    double lapSqSum = 0;
    var count = 0;
    for (var y = 1; y < sh - 1; y++) {
      for (var x = 1; x < sw - 1; x++) {
        final center = gray[y * sw + x];
        final lap = (gray[(y - 1) * sw + x] +
                gray[(y + 1) * sw + x] +
                gray[y * sw + (x - 1)] +
                gray[y * sw + (x + 1)] -
                4 * center)
            .toDouble();
        lapSum += lap;
        lapSqSum += lap * lap;
        count++;
      }
    }

    final lapMean = count > 0 ? lapSum / count : 0.0;
    final sharpnessScore =
        count > 0 ? (lapSqSum / count) - (lapMean * lapMean) : 0.0;

    if (sharpnessScore < 65) {
      issues.add('Blurry image (text edges are not sharp)');
    }

    final isAcceptable = issues.isEmpty;
    return ImageQualityResult(
      isAcceptable: isAcceptable,
      issues: issues,
      warningMessage: isAcceptable ? null : insufficientQualityMessage,
      width: width,
      height: height,
      meanBrightness: meanBrightness,
      glareRatio: glareRatio,
      sharpnessScore: sharpnessScore,
    );
  }
}
