import 'dart:typed_data';
import 'package:image/image.dart' as img;

class PreprocessedImages {
  final Uint8List orientedFullBytes;
  final Uint8List enhancedForOcrBytes;

  const PreprocessedImages({
    required this.orientedFullBytes,
    required this.enhancedForOcrBytes,
  });
}

class ImagePreprocessor {
  ImagePreprocessor._();

  /// Prepares two versions of the captured medicine packaging image:
  /// 1) Orientation-corrected FULL image (no blind margin cropping that could
  ///    clip medicine names printed near the edge of a strip).
  /// 2) Grayscale, denoised, normalized, contrast-boosted, and sharpened image
  ///    for Pass 2 OCR (helpful on small print and reflective foil packaging).
  static PreprocessedImages process(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      return PreprocessedImages(
        orientedFullBytes: rawBytes,
        enhancedForOcrBytes: rawBytes,
      );
    }

    // 1. Correct EXIF rotation without discarding edge text.
    final oriented = img.bakeOrientation(decoded);
    final orientedFullBytes = Uint8List.fromList(img.encodePng(oriented));

    // 2. Build enhanced Pass 2 image for small print & reflective foil.
    var enhanced = img.grayscale(oriented.clone());
    enhanced = img.normalize(enhanced, min: 8, max: 248);
    enhanced = img.contrast(enhanced, contrast: 132);
    enhanced = img.convolution(
      enhanced,
      filter: [
        0, -1, 0,
        -1, 5, -1,
        0, -1, 0,
      ],
      div: 1,
    );

    final enhancedBytes = Uint8List.fromList(img.encodePng(enhanced));
    return PreprocessedImages(
      orientedFullBytes: orientedFullBytes,
      enhancedForOcrBytes: enhancedBytes,
    );
  }
}
