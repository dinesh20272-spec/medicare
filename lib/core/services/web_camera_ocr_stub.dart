import 'dart:typed_data';

Future<String> runWebOcr(Uint8List imageBytes) async => '';

class WebCameraDevice {
  final String deviceId;
  final String label;
  const WebCameraDevice({required this.deviceId, required this.label});
}

class WebCameraController {
  final String viewType = '';
  List<WebCameraDevice> devices = [];
  int currentDeviceIndex = 0;
  bool torchSupported = false;
  bool torchEnabled = false;

  Future<String?> initialize({String? preferredDeviceId}) async =>
      'Native camera used on mobile.';
  Future<bool> toggleTorch() async => false;
  Uint8List? captureFrame() => null;
  void stop() {}
}
