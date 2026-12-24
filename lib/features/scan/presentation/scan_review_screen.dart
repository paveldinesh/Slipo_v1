import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/spacing.dart';
import '../../../theme/app_colors.dart';
import '../data/scan_image_service.dart';
import '../domain/scan_models.dart';

class ScanReviewPhotoScreen extends StatefulWidget {
  final String imagePath;
  final List<ScanResult> existingPages;
  final Future<ImageQualityResult> Function(File file)? qualityCheckerOverride;

  const ScanReviewPhotoScreen({
    super.key,
    required this.imagePath,
    this.existingPages = const [],
    this.qualityCheckerOverride,
  });

  @override
  State<ScanReviewPhotoScreen> createState() => _ScanReviewPhotoScreenState();
}

class _ScanReviewPhotoScreenState extends State<ScanReviewPhotoScreen> {
  ImageQualityResult? _quality;
  bool _checking = true;

  @override
  void initState() {
    super.initState();
    _runQualityCheck();
  }

  Future<void> _runQualityCheck() async {
    final checker = widget.qualityCheckerOverride ?? ScanImageService.checkQuality;
    final res = await checker(File(widget.imagePath));
    if (mounted) {
      setState(() {
        _quality = res;
        _checking = false;
      });
    }
  }

  Future<void> _usePhoto() async {
    final pages = await context.push<List<ScanResult>>(
      '/scan/reading',
      extra: {
        'imagePath': widget.imagePath,
        'pages': widget.existingPages,
      },
    );
    if (mounted) {
      context.pop(pages);
    }
  }

  @override
  Widget build(BuildContext context) {
    final failed = _quality != null && !_quality!.isReadable;
    final hint = _quality?.failureHint;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: Image.file(
                  File(widget.imagePath),
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(
                    Icons.receipt_long_outlined,
                    color: Colors.white54,
                    size: 64,
                  ),
                ),
              ),
            ),
            if (_checking)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: spaceSm),
                child: Text(
                  'Checking photo quality…',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              )
            else if (failed && hint != null)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: spaceLg, vertical: spaceSm),
                padding: const EdgeInsets.symmetric(horizontal: spaceMd, vertical: spaceSm),
                decoration: BoxDecoration(
                  color: AppColors.warningLight,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.warningBorder),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 18),
                    const SizedBox(width: spaceSm),
                    Expanded(
                      child: Text(
                        hint,
                        style: const TextStyle(color: AppColors.warning, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(spaceLg),
              child: Row(
                children: [
                  Expanded(
                    child: failed
                        ? FilledButton(
                            key: const Key('review-retake'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.warning,
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: () => context.pop(),
                            child: const Text('Retake'),
                          )
                        : OutlinedButton(
                            key: const Key('review-retake'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white54),
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: () => context.pop(),
                            child: const Text('Retake'),
                          ),
                  ),
                  const SizedBox(width: spaceMd),
                  Expanded(
                    child: failed
                        ? OutlinedButton(
                            key: const Key('review-use-photo'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white54),
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: _checking ? null : _usePhoto,
                            child: const Text('Use photo'),
                          )
                        : FilledButton(
                            key: const Key('review-use-photo'),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(48),
                            ),
                            onPressed: _checking ? null : _usePhoto,
                            child: const Text('Use photo'),
                          ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

