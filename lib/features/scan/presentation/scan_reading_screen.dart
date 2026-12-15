import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/spacing.dart';
import '../../../theme/app_colors.dart';
import '../data/scan_image_service.dart';
import '../parsing/total_parser.dart';

class ScanReadingScreen extends StatefulWidget {
  final String imagePath;
  final Future<ParsedBill> Function(File file)? parserOverride;

  const ScanReadingScreen({
    super.key,
    required this.imagePath,
    this.parserOverride,
  });

  @override
  State<ScanReadingScreen> createState() => _ScanReadingScreenState();
}

class _ScanReadingScreenState extends State<ScanReadingScreen> {
  bool _failed = false;
  bool _cancelled = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startReading());
  }

  Future<void> _startReading() async {
    if (!mounted) return;
    setState(() {
      _failed = false;
      _cancelled = false;
      _errorMessage = null;
    });

    try {
      final parse = widget.parserOverride ?? ScanImageService.recognizeAndParse;
      final bill = await parse(File(widget.imagePath));
      if (!mounted || _cancelled) return;
      context.pushReplacement(
        '/scan/result',
        extra: {
          'imagePath': widget.imagePath,
          'parsedBill': bill,
          'isManualEntry': false,
        },
      );
    } catch (e) {
      if (!mounted || _cancelled) return;
      setState(() {
        _failed = true;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  void _enterManually() {
    context.pushReplacement(
      '/scan/result',
      extra: {
        'imagePath': widget.imagePath,
        'isManualEntry': true,
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.bgDark : AppColors.bgLight;
    final textPrimary = isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight;
    final textSec = isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(spaceLg),
          child: Column(
            children: [
              const SizedBox(height: spaceMd),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 120,
                  width: 90,
                  child: Image.file(
                    File(widget.imagePath),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(
                      color: isDark ? AppColors.surfaceDark : AppColors.surfaceVariantLight,
                      child: const Icon(Icons.receipt_long_outlined),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              if (!_failed) ...[
                const CircularProgressIndicator(color: AppColors.primary),
                const SizedBox(height: spaceLg),
                Text(
                  'Reading your bill…',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ] else ...[
                const Icon(Icons.warning_amber_rounded, size: 40, color: AppColors.warning),
                const SizedBox(height: spaceMd),
                Text(
                  _errorMessage ?? 'Could not read bill on device.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: spaceSm),
                Text(
                  'You can try again or enter the details manually.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: textSec),
                ),
                const SizedBox(height: spaceLg),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    onPressed: _startReading,
                    child: const Text('Try again'),
                  ),
                ),
                const SizedBox(height: spaceSm),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton(
                    key: const Key('reading-enter-manually'),
                    onPressed: _enterManually,
                    child: const Text('Enter manually'),
                  ),
                ),
              ],
              const Spacer(),
              TextButton(
                key: const Key('reading-cancel'),
                onPressed: () {
                  _cancelled = true;
                  context.pop();
                },
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
