import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;
import 'package:web/web.dart' as web;

@JS('medicareRunOcr')
external JSPromise<JSString> _medicareRunOcr(JSString dataUrl);

Future<String> runWebOcr(Uint8List imageBytes) async {
  final b64 = base64Encode(imageBytes);
  final dataUrl = 'data:image/png;base64,$b64';
  final jsText = await _medicareRunOcr(dataUrl.toJS).toDart;
  return jsText.toDart;
}

class WebCameraDevice {
  final String deviceId;
  final String label;

  const WebCameraDevice({required this.deviceId, required this.label});
}

class WebCameraController {
  static int _counter = 0;
  late final String viewType;
  late final web.HTMLVideoElement videoElement;
  web.MediaStream? _stream;
  List<WebCameraDevice> devices = [];
  int currentDeviceIndex = 0;
  bool torchSupported = false;
  bool torchEnabled = false;

  WebCameraController() {
    _counter++;
    viewType = 'medicare-scanner-video-$_counter';
    videoElement = web.HTMLVideoElement()
      ..autoplay = true
      ..muted = true
      ..setAttribute('playsinline', 'true')
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'cover';

    ui_web.platformViewRegistry.registerViewFactory(
      viewType,
      (int viewId) => videoElement,
    );
  }

  Future<String?> initialize({String? preferredDeviceId}) async {
    stop();
    try {
      final mediaDevices = web.window.navigator.mediaDevices;
      web.MediaStream? stream;

      if (preferredDeviceId != null && preferredDeviceId.isNotEmpty) {
        final constraints = web.MediaStreamConstraints(
          video: <String, Object>{
            'deviceId': {'exact': preferredDeviceId},
            'width': {'ideal': 1280},
            'height': {'ideal': 720},
          }.jsify()!,
          audio: false.toJS,
        );
        stream = await mediaDevices.getUserMedia(constraints).toDart;
      } else {
        // Attempt 1: prefer rear/environment camera on phones/tablets with HD ideal
        try {
          final constraints = web.MediaStreamConstraints(
            video: <String, Object>{
              'facingMode': {'ideal': 'environment'},
              'width': {'ideal': 1280},
              'height': {'ideal': 720},
            }.jsify()!,
            audio: false.toJS,
          );
          stream = await mediaDevices.getUserMedia(constraints).toDart;
        } catch (_) {
          // Attempt 2: broad fallback { video: true } for laptops & older webcams
          final fallback = web.MediaStreamConstraints(
            video: true.toJS,
            audio: false.toJS,
          );
          stream = await mediaDevices.getUserMedia(fallback).toDart;
        }
      }

      _stream = stream;
      videoElement.srcObject = stream;
      await videoElement.play().toDart;

      await _refreshDevices();
      _checkTorchSupport();
      return null;
    } catch (e) {
      return _mapCameraError(e);
    }
  }

  Future<void> _refreshDevices() async {
    try {
      final raw = await web.window.navigator.mediaDevices.enumerateDevices().toDart;
      final list = raw.toDart;
      final cams = <WebCameraDevice>[];
      var idx = 1;
      for (final d in list) {
        if (d.kind == 'videoinput') {
          cams.add(WebCameraDevice(
            deviceId: d.deviceId,
            label: d.label.isNotEmpty ? d.label : 'Camera $idx',
          ));
          idx++;
        }
      }
      devices = cams;
    } catch (_) {}
  }

  void _checkTorchSupport() {
    torchSupported = false;
    torchEnabled = false;
    final stream = _stream;
    if (stream == null) return;
    try {
      final tracks = stream.getVideoTracks().toDart;
      if (tracks.isEmpty) return;
      final caps = tracks.first.getCapabilities();
      final map = caps.dartify();
      if (map is Map && map['torch'] == true) {
        torchSupported = true;
      }
    } catch (_) {}
  }

  Future<bool> toggleTorch() async {
    final stream = _stream;
    if (stream == null || !torchSupported) return false;
    try {
      final tracks = stream.getVideoTracks().toDart;
      if (tracks.isEmpty) return false;
      final next = !torchEnabled;
      final constraints = <String, Object>{
        'advanced': [
          {'torch': next}
        ],
      }.jsify() as web.MediaTrackConstraints;
      await tracks.first.applyConstraints(constraints).toDart;
      torchEnabled = next;
      return torchEnabled;
    } catch (_) {
      return torchEnabled;
    }
  }

  Uint8List? captureFrame() {
    final w = videoElement.videoWidth;
    final h = videoElement.videoHeight;
    if (w == 0 || h == 0) return null;

    final canvas = web.HTMLCanvasElement()
      ..width = w
      ..height = h;
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
    if (ctx == null) return null;
    ctx.drawImage(videoElement, 0, 0, w.toDouble(), h.toDouble());
    final dataUrl = canvas.toDataURL('image/png');
    final commaIdx = dataUrl.indexOf(',');
    if (commaIdx == -1) return null;
    return base64Decode(dataUrl.substring(commaIdx + 1));
  }

  void stop() {
    final stream = _stream;
    if (stream != null) {
      final tracks = stream.getTracks().toDart;
      for (final track in tracks) {
        track.stop();
      }
      _stream = null;
    }
    videoElement.srcObject = null;
    torchEnabled = false;
  }

  String _mapCameraError(Object error) {
    final msg = error.toString();
    final lower = msg.toLowerCase();
    if (lower.contains('notallowed') || lower.contains('permission')) {
      return 'Camera permission was denied. Please click the camera/lock icon in your browser address bar to allow camera access, or use Upload Image below.';
    }
    if (lower.contains('notreadable') || lower.contains('trackstart')) {
      return 'Your camera is currently being used by another application (such as Zoom, Teams, or Meet). Close that app and retry, or use Upload Image.';
    }
    if (lower.contains('notfound') || lower.contains('devicesnotfound')) {
      return 'No camera device was detected on this device. Please connect a webcam or use Upload Image.';
    }
    if (lower.contains('insecure') || lower.contains('https')) {
      return 'Browser camera access requires HTTPS. Please ensure you are visiting the secure https:// link.';
    }
    return 'Could not start camera in this browser ($msg). You can retry or use Upload Image.';
  }
}
