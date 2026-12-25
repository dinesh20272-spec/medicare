import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;

@JS('medicareRunOcr')
external JSPromise<JSString> _medicareRunOcr(JSString dataUrl);

Future<String> runWebOcr(Uint8List imageBytes) async {
  final b64 = base64Encode(imageBytes);
  final dataUrl = 'data:image/png;base64,$b64';
  final jsText = await _medicareRunOcr(dataUrl.toJS).toDart;
  return jsText.toDart;
}

Future<Uint8List?> showWebCameraCaptureDialog(BuildContext context) {
  return showDialog<Uint8List?>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => const _WebCameraDialog(),
  );
}

class _WebCameraDialog extends StatefulWidget {
  const _WebCameraDialog();

  @override
  State<_WebCameraDialog> createState() => _WebCameraDialogState();
}

class _WebCameraDialogState extends State<_WebCameraDialog> {
  static int _viewCounter = 0;
  late final String _viewType;
  late final web.HTMLVideoElement _videoElement;
  web.MediaStream? _stream;
  String? _error;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _viewCounter++;
    _viewType = 'medicare-web-camera-$_viewCounter';
    _videoElement = web.HTMLVideoElement()
      ..autoplay = true
      ..muted = true
      ..setAttribute('playsinline', 'true')
      ..style.width = '100%'
      ..style.height = '100%'
      ..style.objectFit = 'cover'
      ..style.borderRadius = '12px';

    ui_web.platformViewRegistry.registerViewFactory(
      _viewType,
      (int viewId) => _videoElement,
    );
    _startCamera();
  }

  Future<void> _startCamera() async {
    try {
      final mediaDevices = web.window.navigator.mediaDevices;
      final videoConstraints = <String, Object>{
        'facingMode': 'environment',
        'width': {'ideal': 1280},
        'height': {'ideal': 720},
      }.jsify();

      final constraints = web.MediaStreamConstraints(
        video: videoConstraints ?? true.toJS,
        audio: false.toJS,
      );
      final stream = await mediaDevices.getUserMedia(constraints).toDart;
      if (!mounted) {
        _stopStream(stream);
        return;
      }
      _stream = stream;
      _videoElement.srcObject = stream;
      await _videoElement.play().toDart;
      if (mounted) {
        setState(() => _ready = true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error =
              'Could not open camera. Please allow camera permission in your browser address bar, ensure a webcam is connected, or use "Choose Photo". ($e)';
        });
      }
    }
  }

  void _stopStream(web.MediaStream? stream) {
    if (stream == null) return;
    final tracks = stream.getTracks().toDart;
    for (final track in tracks) {
      track.stop();
    }
  }

  @override
  void dispose() {
    _stopStream(_stream);
    _videoElement.srcObject = null;
    super.dispose();
  }

  void _capture() {
    final w = _videoElement.videoWidth;
    final h = _videoElement.videoHeight;
    if (w == 0 || h == 0) return;

    final canvas = web.HTMLCanvasElement()
      ..width = w
      ..height = h;
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
    if (ctx == null) return;
    ctx.drawImage(_videoElement, 0, 0, w.toDouble(), h.toDouble());
    final dataUrl = canvas.toDataURL('image/png');
    final commaIdx = dataUrl.indexOf(',');
    if (commaIdx == -1) return;
    final bytes = base64Decode(dataUrl.substring(commaIdx + 1));
    Navigator.of(context).pop(bytes);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Scan Medicine Label'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Hold the medicine package label steady and well-lit inside the frame.',
            ),
            const SizedBox(height: 12),
            if (_error != null)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(_error!),
              )
            else
              AspectRatio(
                aspectRatio: 4 / 3,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    HtmlElementView(viewType: _viewType),
                    if (!_ready) const CircularProgressIndicator(),
                  ],
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _ready && _error == null ? _capture : null,
          icon: const Icon(Icons.camera_alt_rounded),
          label: const Text('Capture & Analyze'),
        ),
      ],
    );
  }
}
