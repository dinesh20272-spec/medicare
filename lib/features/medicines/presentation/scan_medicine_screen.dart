import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/services/ocr_service.dart';
import '../../../core/services/web_camera_ocr.dart';
import '../domain/scanned_medicine_data.dart';

class ScanMedicineScreen extends StatefulWidget {
  const ScanMedicineScreen({super.key});

  @override
  State<ScanMedicineScreen> createState() => _ScanMedicineScreenState();
}

class _ScanMedicineScreenState extends State<ScanMedicineScreen> {
  final WebCameraController _webCam = WebCameraController();
  final ImagePicker _picker = ImagePicker();

  bool _initializing = false;
  bool _cameraReady = false;
  String? _cameraError;
  String? _selectedDeviceId;

  Uint8List? _capturedBytes;
  String? _nativeFilePath;

  bool _analyzing = false;
  OcrAnalysisResult? _qualityFailure;

  @override
  void initState() {
    super.initState();
    if (kIsWeb) {
      _initWebCamera();
    }
  }

  Future<void> _initWebCamera({String? deviceId}) async {
    setState(() {
      _initializing = true;
      _cameraError = null;
      _cameraReady = false;
    });
    final err = await _webCam.initialize(preferredDeviceId: deviceId);
    if (!mounted) {
      _webCam.stop();
      return;
    }
    setState(() {
      _initializing = false;
      _cameraError = err;
      _cameraReady = err == null;
      if (_webCam.devices.isNotEmpty && _selectedDeviceId == null) {
        _selectedDeviceId = _webCam.devices.first.deviceId;
      }
    });
  }

  @override
  void dispose() {
    _webCam.stop();
    super.dispose();
  }

  Future<void> _captureWeb() async {
    final bytes = _webCam.captureFrame();
    if (bytes == null) return;
    _webCam.stop();
    setState(() {
      _capturedBytes = bytes;
      _cameraReady = false;
      _qualityFailure = null;
    });
  }

  Future<void> _pickNativeCamera({required CameraDevice preferred}) async {
    final status = await Permission.camera.request();
    if (!status.isGranted) {
      if (mounted) {
        setState(() {
          _cameraError =
              'Camera permission was denied. Please enable camera access in Android Settings or use Upload Image.';
        });
      }
      return;
    }
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: preferred,
      imageQuality: 90,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    setState(() {
      _capturedBytes = bytes;
      _nativeFilePath = picked.path;
      _qualityFailure = null;
      _cameraError = null;
    });
  }

  Future<void> _uploadImage() async {
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 90,
      maxWidth: 1600,
    );
    if (picked == null || !mounted) return;
    final bytes = await picked.readAsBytes();
    _webCam.stop();
    setState(() {
      _capturedBytes = bytes;
      _nativeFilePath = kIsWeb ? null : picked.path;
      _cameraReady = false;
      _qualityFailure = null;
      _cameraError = null;
    });
  }

  void _retake() {
    setState(() {
      _capturedBytes = null;
      _nativeFilePath = null;
      _qualityFailure = null;
    });
    if (kIsWeb) {
      _initWebCamera(deviceId: _selectedDeviceId);
    }
  }

  Future<void> _analyseImage({bool bypassQuality = false}) async {
    final bytes = _capturedBytes;
    if (bytes == null) return;
    setState(() {
      _analyzing = true;
      _qualityFailure = null;
    });

    final result = await OcrService.instance.analyzeCapturedImage(
      bytes,
      nativeFilePath: _nativeFilePath,
      bypassQualityWarning: bypassQuality,
    );
    if (!mounted) return;

    setState(() => _analyzing = false);

    if (!result.quality.isAcceptable && !bypassQuality) {
      setState(() => _qualityFailure = result);
      return;
    }

    if (result.data == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(result.errorMessage ?? 'Unable to analyze image.'),
        ),
      );
      return;
    }

    final verified = await context.push<ScannedMedicineData>(
      '/medicines/verify',
      extra: result.data,
    );
    if (verified != null && mounted) {
      context.pop(verified);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Your Medicine'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Cancel',
          onPressed: () {
            _webCam.stop();
            context.pop();
          },
        ),
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Place the medicine packaging inside the scanning frame.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                if (_capturedBytes != null)
                  _buildPostCapturePreview()
                else if (kIsWeb)
                  _buildWebCameraView()
                else
                  _buildMobileCameraLauncher(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWebCameraView() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_webCam.devices.length > 1) ...[
              DropdownButtonFormField<String>(
                initialValue: _selectedDeviceId,
                decoration: const InputDecoration(
                  labelText: 'Select Camera',
                  prefixIcon: Icon(Icons.videocam_outlined),
                ),
                items: _webCam.devices
                    .map((d) => DropdownMenuItem(
                          value: d.deviceId,
                          child: Text(d.label),
                        ))
                    .toList(),
                onChanged: (id) {
                  if (id != null) {
                    setState(() => _selectedDeviceId = id);
                    _initWebCamera(deviceId: id);
                  }
                },
              ),
              const SizedBox(height: 12),
            ],
            AspectRatio(
              aspectRatio: 4 / 3,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_cameraError == null)
                      HtmlElementView(viewType: _webCam.viewType)
                    else
                      Container(
                        color: Colors.black87,
                        padding: const EdgeInsets.all(20),
                        alignment: Alignment.center,
                        child: Text(
                          _cameraError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                    if (_cameraReady)
                      IgnorePointer(
                        child: Container(
                          margin: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: AppTheme.primaryTeal,
                              width: 3,
                            ),
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    if (_initializing)
                      Container(
                        color: Colors.black45,
                        alignment: Alignment.center,
                        child: const CircularProgressIndicator(
                          color: Colors.white,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _cameraReady ? _captureWeb : null,
                  icon: const Icon(Icons.camera_alt_rounded),
                  label: const Text('Capture Image'),
                ),
                if (_webCam.devices.length > 1)
                  OutlinedButton.icon(
                    onPressed: () {
                      final nextIdx =
                          (_webCam.currentDeviceIndex + 1) %
                              _webCam.devices.length;
                      _webCam.currentDeviceIndex = nextIdx;
                      final nextId = _webCam.devices[nextIdx].deviceId;
                      setState(() => _selectedDeviceId = nextId);
                      _initWebCamera(deviceId: nextId);
                    },
                    icon: const Icon(Icons.cameraswitch_outlined),
                    label: const Text('Switch Camera'),
                  ),
                if (_webCam.torchSupported)
                  OutlinedButton.icon(
                    onPressed: () async {
                      await _webCam.toggleTorch();
                      setState(() {});
                    },
                    icon: Icon(_webCam.torchEnabled
                        ? Icons.flash_on_rounded
                        : Icons.flash_off_rounded),
                    label: Text(_webCam.torchEnabled ? 'Flash On' : 'Flash Off'),
                  ),
                OutlinedButton.icon(
                  onPressed: _uploadImage,
                  icon: const Icon(Icons.upload_file_outlined),
                  label: const Text('Upload Image'),
                ),
                if (_cameraError != null)
                  OutlinedButton.icon(
                    onPressed: () => _initWebCamera(deviceId: _selectedDeviceId),
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retry Camera'),
                  ),
                TextButton(
                  onPressed: () {
                    _webCam.stop();
                    context.pop();
                  },
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileCameraLauncher() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 200,
              decoration: BoxDecoration(
                color: AppTheme.primaryTeal.withValues(alpha: 0.07),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppTheme.primaryTeal,
                  width: 2,
                ),
              ),
              child: const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.document_scanner_outlined,
                      size: 56, color: AppTheme.primaryTeal),
                  SizedBox(height: 10),
                  Text('Ready to scan medicine packaging'),
                ],
              ),
            ),
            if (_cameraError != null) ...[
              const SizedBox(height: 12),
              Text(
                _cameraError!,
                style: const TextStyle(color: AppTheme.dangerRed),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () =>
                  _pickNativeCamera(preferred: CameraDevice.rear),
              icon: const Icon(Icons.camera_alt_rounded),
              label: const Text('Open Rear Camera'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () =>
                  _pickNativeCamera(preferred: CameraDevice.front),
              icon: const Icon(Icons.camera_front_outlined),
              label: const Text('Use Front Camera'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _uploadImage,
              icon: const Icon(Icons.upload_file_outlined),
              label: const Text('Upload Image'),
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => context.pop(),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPostCapturePreview() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.memory(
                _capturedBytes!,
                height: 300,
                width: double.infinity,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 14),
            if (_qualityFailure != null) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.warningAmber.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.warningAmber.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _qualityFailure!.errorMessage ?? '',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    for (final issue in _qualityFailure!.quality.issues)
                      Text('• $issue'),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => _analyseImage(bypassQuality: true),
                      child: const Text('Analyse Image Anyway'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
            if (_analyzing)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 10),
                    Text('Analyzing medicine label locally...'),
                  ],
                ),
              )
            else
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton.icon(
                    onPressed: () => _analyseImage(),
                    icon: const Icon(Icons.document_scanner_rounded),
                    label: const Text('Analyse Image'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _retake,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Retake'),
                  ),
                  TextButton(
                    onPressed: () {
                      _webCam.stop();
                      context.pop();
                    },
                    child: const Text('Cancel'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
