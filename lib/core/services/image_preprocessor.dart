import 'dart:typed_data';
import 'package:image/image.dart' as img;

class PreprocessedImages {
  final Uint8List orientedCroppedBytes;
  final Uint8List enhancedForOcrBytes;

  const PreprocessedImages({
    required this.orientedCroppedBytes,
    required this.enhancedForOcrBytes,
  });
}

class ImagePreprocessor {
  ImagePreprocessor._();

  /// Prepares two versions of the captured medicine packaging image:
  /// 1) Orientation-corrected & center-cropped to the scanning frame.
  /// 2) Grayscale, denoised, contrast-stretched, and sharpened for Pass 2 OCR
  ///    (especially helpful on reflective aluminium foil strips).
  static PreprocessedImages process(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      return PreprocessedImages(
        orientedCroppedBytes: rawBytes,
        enhancedForOcrBytes: rawBytes,
      );
    }

    // 1. Correct EXIF rotation
    final oriented = img.bakeOrientation(decoded);

    // 2. Crop to central scanning-frame region (trim outer 8% margin noise)
    final marginX = (oriented.width * 0.06).round();
    final marginY = (oriented.height * 0.08).round();
    final cropW = (oriented.width - marginX * 2).clamp(1, oriented.width);
    final cropH = (oriented.height - marginY * 2).clamp(1, oriented.height);
    final cropped = img.copyCrop(
      oriented,
      x: marginX,
      y: marginY,
      width: cropW,
      height: cropH,
    );

    final orientedCroppedBytes = Uint8List.fromList(img.encodePng(cropped));

    // 3. Build enhanced Pass 2 image:
    //    - Grayscale
    //    - 3x3 light noise reduction (Gaussian blur radius 1)
    //    - Percentile contrast normalization (handles glare & low light)
    //    - Unsharp/edge boost for crisp printed text
    var enhanced = img.grayscale(cropped.clone());
    enhanced = img.gaussianBlur(enhanced, radius: 1);
    enhanced = img.normalize(enhanced, min: 10, max: 245);
    enhanced = img.contrast(enhanced, contrast: 135);

    // Light 3x3 sharpen kernel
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
      orientedCroppedBytes: orientedCroppedBytes,
      enhancedForOcrBytes: enhancedBytes,
    );
  }
}
