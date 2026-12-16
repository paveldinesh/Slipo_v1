import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/constants/spacing.dart';
import '../../../theme/app_colors.dart';
import '../domain/scan_models.dart';

class ScanSessionArgs {
  final List<ScanResult> pages;
  const ScanSessionArgs({this.pages = const []});
}

class ScanCameraScreen extends StatefulWidget {
  final bool startInGallery;
  final List<ScanResult> initialPages;
  final Future<String?> Function()? onCaptureOverride;
  final Future<String?> Function()? onGalleryOverride;
  final bool disableLiveCamera;

  const ScanCameraScreen({
    super.key,
    this.startInGallery = false,
    this.initialPages = const [],
    this.onCaptureOverride,
    this.onGalleryOverride,
    this.disableLiveCamera = false,
  });

  @override
  State<ScanCameraScreen> createState() => _ScanCameraScreenState();
}

class _ScanCameraScreenState extends State<ScanCameraScreen> with WidgetsBindingObserver {
  final ImagePicker _picker = ImagePicker();
  CameraController? _cameraController;
  bool _isCameraInitialized = false;
  bool _isCapturing = false;
  bool _isFlashOn = false;
  bool _showCaptureFlash = false;
  String? _liveHint;
  late List<ScanResult> _pages;

  @override
  void initState() {
    super.initState();
    _pages = List<ScanResult>.from(widget.initialPages);
    WidgetsBinding.instance.addObserver(this);
    if (!widget.disableLiveCamera) {
      _initializeCamera();
    }
    if (widget.startInGallery) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _pickFromGallery());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.disableLiveCamera) return;
    if (state == AppLifecycleState.inactive || state == AppLifecycleState.paused) {
      _cameraController?.dispose();
      _cameraController = null;
      if (mounted) setState(() => _isCameraInitialized = false);
    } else if (state == AppLifecycleState.resumed) {
      if (_cameraController == null || !_cameraController!.value.isInitialized) {
        _initializeCamera();
      }
    }
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;
      final controller = CameraController(
        cameras.first,
        ResolutionPreset.high,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _cameraController = controller;
        _isCameraInitialized = true;
      });
    } catch (_) {
      // Fallback handled at capture time.
    }
  }

  Future<void> _toggleFlash() async {
    if (_cameraController == null || !_isCameraInitialized) return;
    try {
      await _cameraController!.setFlashMode(_isFlashOn ? FlashMode.off : FlashMode.torch);
      if (mounted) setState(() => _isFlashOn = !_isFlashOn);
    } catch (_) {}
  }

  Future<String?> _tryDocumentScanner() async {
    if (!Platform.isAndroid) return null;
    try {
      final scanner = DocumentScanner(
        options: DocumentScannerOptions(
          documentFormat: DocumentFormat.jpeg,
          mode: ScannerMode.filter,
          pageLimit: 1,
          isGalleryImport: false,
        ),
      );
      final result = await scanner.scanDocument();
      await scanner.close();
      if (result.images.isNotEmpty) {
        return result.images.first;
      }
    } catch (_) {
      // Fall back to camera.
    }
    return null;
  }

  Future<void> _capturePhoto() async {
    if (_isCapturing) return;
    setState(() {
      _isCapturing = true;
      _showCaptureFlash = true;
    });
    Future.delayed(const Duration(milliseconds: 120), () {
      if (mounted) setState(() => _showCaptureFlash = false);
    });
    try {
      String? path;
      if (widget.onCaptureOverride != null) {
        path = await widget.onCaptureOverride!();
      } else {
        path = await _tryDocumentScanner();
        if (path == null) {
          if (_cameraController == null || !_cameraController!.value.isInitialized) {
            await _initializeCamera();
          }
          if (_cameraController != null && _cameraController!.value.isInitialized) {
            final shot = await _cameraController!.takePicture();
            path = shot.path;
          }
        }
      }
      if (!mounted || path == null) return;
      await _goToReview(path);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not capture photo: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  Future<void> _pickFromGallery() async {
    if (_isCapturing) return;
    setState(() => _isCapturing = true);
    try {
      String? path;
      if (widget.onGalleryOverride != null) {
        path = await widget.onGalleryOverride!();
      } else {
        final picked = await _picker.pickImage(source: ImageSource.gallery);
        path = picked?.path;
      }
      if (!mounted || path == null) return;
      await _goToReview(path);
    } finally {
      if (mounted) setState(() => _isCapturing = false);
    }
  }

  Future<void> _goToReview(String imagePath) async {
    final result = await context.push<List<ScanResult>>(
      '/scan/review',
      extra: {
        'imagePath': imagePath,
        'pages': _pages,
      },
    );
    if (mounted && result != null) {
      setState(() => _pages = result);
    }
  }

  Future<void> _handleBackOrClose() async {
    if (_pages.isEmpty) {
      if (mounted) context.pop();
      return;
    }
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Discard ${_pages.length} ${_pages.length == 1 ? 'page' : 'pages'}?'),
        content: const Text('Your captured pages will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) {
      context.pop();
    }
  }

  void _openPageList() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(spaceMd),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pages (${_pages.length}) — tap to view, long-press to remove',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: spaceMd),
                SizedBox(
                  height: 120,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _pages.length,
                    separatorBuilder: (_, __) => const SizedBox(width: spaceSm),
                    itemBuilder: (_, idx) {
                      final page = _pages[idx];
                      final imgPath = page.imagePaths.isNotEmpty ? page.imagePaths.first : null;
                      return GestureDetector(
                        onTap: () {
                          if (imgPath == null) return;
                          Navigator.of(ctx).push(
                            MaterialPageRoute<void>(
                              builder: (vCtx) => Scaffold(
                                backgroundColor: Colors.black,
                                appBar: AppBar(
                                  backgroundColor: Colors.black,
                                  foregroundColor: Colors.white,
                                  title: Text('Page ${idx + 1}'),
                                ),
                                body: InteractiveViewer(
                                  child: Center(child: Image.file(File(imgPath))),
                                ),
                              ),
                            ),
                          );
                        },
                        onLongPress: () {
                          final removed = _pages[idx];
                          setState(() => _pages.removeAt(idx));
                          setSheetState(() {});
                          if (_pages.isEmpty) Navigator.of(ctx).pop();
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Page ${idx + 1} removed'),
                              action: SnackBarAction(
                                label: 'UNDO',
                                onPressed: () {
                                  if (!mounted) return;
                                  setState(() => _pages.insert(idx.clamp(0, _pages.length), removed));
                                },
                              ),
                            ),
                          );
                        },
                        child: Container(
                          width: 90,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.outlineLight),
                            color: AppColors.surfaceVariantLight,
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(9),
                            child: imgPath != null
                                ? Image.file(File(imgPath), fit: BoxFit.cover)
                                : Center(child: Text('P${idx + 1}')),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _pages.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBackOrClose();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Stack(
            children: [
              // ── Camera Preview ─────────────────────────────────────────
              Positioned.fill(
                child: _isCameraInitialized && _cameraController != null
                    ? CameraPreview(_cameraController!)
                    : const ColoredBox(color: Colors.black),
              ),

              // ── Centred Rounded Bill Guide Frame + Corner Marks ────────
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Fit the whole bill in the frame',
                        style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(height: spaceMd),
                    Container(
                      key: const Key('camera-guide-frame'),
                      width: MediaQuery.of(context).size.width * 0.88,
                      height: 400,
                      padding: const EdgeInsets.all(16),
                      child: CustomPaint(
                        painter: _GuideFramePainter(),
                      ),
                    ),
                  ],
                ),
              ),

              // ── Live Hint Pill Above Bottom Bar ────────────────────────
              if (_liveHint != null)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 112,
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black87,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _liveHint!,
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ),

              // ── White Flash Overlay on Capture ─────────────────────────
              if (_showCaptureFlash)
                const Positioned.fill(
                  child: IgnorePointer(
                    child: ColoredBox(color: Colors.white54),
                  ),
                ),

              // ── Top Bar: Back (left), Pages chip, Flash (right) ───────
              Positioned(
                top: spaceMd,
                left: spaceMd,
                right: spaceMd,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      key: const Key('camera-back'),
                      onPressed: _handleBackOrClose,
                      style: IconButton.styleFrom(backgroundColor: Colors.black54),
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                    ),
                    if (_pages.isNotEmpty)
                      ActionChip(
                        key: const Key('pages-chip'),
                        backgroundColor: AppColors.primary,
                        label: Text(
                          'Pages: ${_pages.length}',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                        onPressed: _openPageList,
                      )
                    else
                      const SizedBox.shrink(),
                    IconButton(
                      key: const Key('camera-flash'),
                      onPressed: _toggleFlash,
                      style: IconButton.styleFrom(backgroundColor: Colors.black54),
                      icon: Icon(
                        _isFlashOn ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                        color: _isFlashOn ? AppColors.warning : Colors.white,
                      ),
                    ),
                  ],
                ),
              ),

              // ── Bottom Bar: Gallery (left), Shutter (centre), Close (right)
              Positioned(
                left: 0,
                right: 0,
                bottom: spaceLg,
                child: Row(
                  children: [
                    Expanded(
                      child: Center(
                        child: IconButton(
                          key: const Key('camera-gallery'),
                          onPressed: _isCapturing ? null : _pickFromGallery,
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black54,
                            minimumSize: const Size(52, 52),
                          ),
                          icon: const Icon(Icons.photo_library_outlined, color: Colors.white),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: SizedBox(
                          width: 72,
                          height: 72,
                          child: ElevatedButton(
                            key: const Key('camera-shutter'),
                            onPressed: _isCapturing ? null : _capturePhoto,
                            style: ElevatedButton.styleFrom(
                              shape: const CircleBorder(),
                              backgroundColor: Colors.white,
                              disabledBackgroundColor: Colors.white38,
                              padding: EdgeInsets.zero,
                            ),
                            child: _isCapturing
                                ? const SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(strokeWidth: 2.5),
                                  )
                                : const Icon(Icons.camera_alt_rounded, color: Colors.black, size: 32),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: IconButton(
                          key: const Key('camera-close'),
                          onPressed: _handleBackOrClose,
                          style: IconButton.styleFrom(
                            backgroundColor: Colors.black54,
                            minimumSize: const Size(52, 52),
                          ),
                          icon: const Icon(Icons.close_rounded, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuideFramePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(20));
    final borderPaint = Paint()
      ..color = Colors.white54
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRRect(rrect, borderPaint);

    final cornerPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    const len = 24.0;
    // Top-left
    canvas.drawLine(const Offset(0, len), Offset.zero, cornerPaint);
    canvas.drawLine(Offset.zero, const Offset(len, 0), cornerPaint);
    // Top-right
    canvas.drawLine(Offset(size.width - len, 0), Offset(size.width, 0), cornerPaint);
    canvas.drawLine(Offset(size.width, 0), Offset(size.width, len), cornerPaint);
    // Bottom-left
    canvas.drawLine(Offset(0, size.height - len), Offset(0, size.height), cornerPaint);
    canvas.drawLine(Offset(0, size.height), Offset(len, size.height), cornerPaint);
    // Bottom-right
    canvas.drawLine(Offset(size.width - len, size.height), Offset(size.width, size.height), cornerPaint);
    canvas.drawLine(Offset(size.width, size.height - len), Offset(size.width, size.height), cornerPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

