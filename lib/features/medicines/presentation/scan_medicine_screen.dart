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
              'Camera permission was denied. Enable camera access in Android Settings or select from Gallery.';
        });
      }
      return;
    }
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: preferred,
      imageQuality: 92,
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
      imageQuality: 92,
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
      backgroundColor: AppTheme.darkBackground,
      body: SafeArea(
        child: Column(
          children: [
            // Dark top bar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: Colors.white),
                    tooltip: 'Cancel',
                    onPressed: () {
                      _webCam.stop();
                      context.pop();
                    },
                  ),
                  const Expanded(
                    child: Text(
                      'Scan Your Medicine',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (kIsWeb && _webCam.torchSupported)
                    IconButton(
                      icon: Icon(
                        _webCam.torchEnabled
                            ? Icons.flash_on_rounded
                            : Icons.flash_off_rounded,
                        color: _webCam.torchEnabled
                            ? AppTheme.secondaryEmerald
                            : Colors.white,
                      ),
                      tooltip: 'Toggle Flash',
                      onPressed: () async {
                        await _webCam.toggleTorch();
                        setState(() {});
                      },
                    )
                  else
                    const SizedBox(width: 48),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Text(
                _capturedBytes != null
                    ? 'Review your photo before analysing the medicine label.'
                    : 'Place the back of the medicine strip or package inside the teal frame.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.78),
                  fontSize: 13.5,
                ),
              ),
            ),
            const SizedBox(height: 14),
            // Main preview area
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: _capturedBytes != null
                    ? _buildPostCaptureView()
                    : kIsWeb
                        ? _buildWebCameraView()
                        : _buildNativeCameraView(),
              ),
            ),
            // Bottom control bar
            _buildBottomControls(),
          ],
        ),
      ),
    );
  }

  Widget _buildWebCameraView() {
    return Column(
      children: [
        if (_webCam.devices.length > 1) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white10,
              borderRadius: BorderRadius.circular(12),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                isExpanded: true,
                dropdownColor: AppTheme.darkSurface,
                value: _selectedDeviceId,
                style: const TextStyle(color: Colors.white),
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
            ),
          ),
          const SizedBox(height: 10),
        ],
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (_cameraError == null)
                  HtmlElementView(viewType: _webCam.viewType)
                else
                  Container(
                    color: Colors.black54,
                    padding: const EdgeInsets.all(24),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.videocam_off_outlined,
                            color: Colors.white70, size: 48),
                        const SizedBox(height: 12),
                        Text(
                          _cameraError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white),
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white54),
                          ),
                          onPressed: () =>
                              _initWebCamera(deviceId: _selectedDeviceId),
                          icon: const Icon(Icons.refresh_rounded),
                          label: const Text('Retry Camera'),
                        ),
                      ],
                    ),
                  ),
                if (_cameraReady) const _TealScannerFrame(),
                if (_initializing)
                  Container(
                    color: Colors.black54,
                    alignment: Alignment.center,
                    child: const CircularProgressIndicator(
                      color: AppTheme.secondaryEmerald,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNativeCameraView() {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          const _TealScannerFrame(),
          Center(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryTeal.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.document_scanner_rounded,
                      color: AppTheme.secondaryEmerald,
                      size: 38,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Rear Camera Ready',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Hold steady in good light so the brand name and strength are sharp.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.72),
                      fontSize: 13.5,
                    ),
                  ),
                  if (_cameraError != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      _cameraError!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppTheme.dangerRed),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPostCaptureView() {
    return Column(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Container(
              color: Colors.black,
              width: double.infinity,
              child: Image.memory(
                _capturedBytes!,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
        if (_qualityFailure != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.warningAmber.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.warningAmber),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _qualityFailure!.errorMessage ?? '',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                for (final issue in _qualityFailure!.quality.issues)
                  Text(
                    '• $issue',
                    style: const TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => _analyseImage(bypassQuality: true),
                  child: const Text(
                    'Analyse Image Anyway',
                    style: TextStyle(color: AppTheme.secondaryEmerald),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_analyzing) ...[
          const SizedBox(height: 16),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  color: AppTheme.secondaryEmerald,
                  strokeWidth: 2.5,
                ),
              ),
              SizedBox(width: 12),
              Text(
                'Analysing medicine label locally...',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildBottomControls() {
    if (_capturedBytes != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _analyzing ? null : _retake,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: Colors.white54),
                ),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retake'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppTheme.brandGradient,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: FilledButton.icon(
                  onPressed: _analyzing ? null : () => _analyseImage(),
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                  ),
                  icon: const Icon(Icons.document_scanner_rounded),
                  label: const Text('Analyse Image'),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 26),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // Gallery picker
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton.filledTonal(
                onPressed: _uploadImage,
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white12,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(52, 52),
                ),
                icon: const Icon(Icons.photo_library_outlined),
              ),
              const SizedBox(height: 6),
              const Text(
                'Gallery',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
          // Prominent teal capture button
          GestureDetector(
            onTap: kIsWeb
                ? (_cameraReady ? _captureWeb : null)
                : () => _pickNativeCamera(preferred: CameraDevice.rear),
            child: Container(
              width: 78,
              height: 78,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppTheme.secondaryEmerald, width: 3),
              ),
              child: Container(
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppTheme.brandGradient,
                ),
                child: const Icon(
                  Icons.camera_alt_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
            ),
          ),
          // Switch camera
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton.filledTonal(
                onPressed: kIsWeb
                    ? (_webCam.devices.length > 1
                        ? () {
                            final nextIdx = (_webCam.currentDeviceIndex + 1) %
                                _webCam.devices.length;
                            _webCam.currentDeviceIndex = nextIdx;
                            final nextId = _webCam.devices[nextIdx].deviceId;
                            setState(() => _selectedDeviceId = nextId);
                            _initWebCamera(deviceId: nextId);
                          }
                        : null)
                    : () => _pickNativeCamera(preferred: CameraDevice.front),
                style: IconButton.styleFrom(
                  backgroundColor: Colors.white12,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(52, 52),
                ),
                icon: const Icon(Icons.cameraswitch_outlined),
              ),
              const SizedBox(height: 6),
              const Text(
                'Flip',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TealScannerFrame extends StatelessWidget {
  const _TealScannerFrame();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Center(
        child: Container(
          width: double.infinity,
          height: 250,
          margin: const EdgeInsets.symmetric(horizontal: 22),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppTheme.secondaryEmerald.withValues(alpha: 0.9),
              width: 3,
            ),
          ),
        ),
      ),
    );
  }
}
