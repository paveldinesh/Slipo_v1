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
  final Duration timeoutDuration;

  const ScanReadingScreen({
    super.key,
    required this.imagePath,
    this.parserOverride,
    this.timeoutDuration = const Duration(seconds: 15),
  });

  @override
  State<ScanReadingScreen> createState() => _ScanReadingScreenState();
}

class _ScanReadingScreenState extends State<ScanReadingScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _steps = [
    'Finding the total…',
    'Reading the store…',
    'Checking the date…',
  ];

  late final AnimationController _scanAnim;
  Timer? _stepTimer;
  int _stepIndex = 0;
  bool _timedOutOrFailed = false;
  bool _cancelled = false;

  @override
  void initState() {
    super.initState();
    _scanAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..repeat(reverse: true);

    _stepTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (mounted && !_timedOutOrFailed) {
        setState(() => _stepIndex = (_stepIndex + 1) % _steps.length);
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _startReading());
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    _scanAnim.dispose();
    super.dispose();
  }

  Future<void> _startReading() async {
    if (!mounted) return;
    setState(() {
      _timedOutOrFailed = false;
      _cancelled = false;
      _stepIndex = 0;
    });

    try {
      final parse = widget.parserOverride ?? ScanImageService.recognizeAndParse;
      final bill = await parse(File(widget.imagePath)).timeout(widget.timeoutDuration);
      if (!mounted || _cancelled) return;
      context.pushReplacement(
        '/scan/result',
        extra: {
          'imagePath': widget.imagePath,
          'parsedBill': bill,
          'isManualEntry': false,
        },
      );
    } catch (_) {
      if (!mounted || _cancelled) return;
      setState(() => _timedOutOrFailed = true);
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

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(spaceLg),
          child: Column(
            children: [
              const Spacer(),
              // ── Photo at centre with moving scan line ──────────────────
              SizedBox(
                width: 220,
                height: 280,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.file(
                        File(widget.imagePath),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          color: isDark ? AppColors.surfaceDark : AppColors.surfaceVariantLight,
                          child: const Icon(Icons.receipt_long_outlined, size: 56),
                        ),
                      ),
                      if (!_timedOutOrFailed)
                        AnimatedBuilder(
                          animation: _scanAnim,
                          builder: (_, __) {
                            return Align(
                              alignment: Alignment(0, _scanAnim.value * 2 - 1),
                              child: Container(
                                height: 3,
                                width: double.infinity,
                                color: AppColors.primary,
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: spaceLg),
              if (!_timedOutOrFailed)
                Text(
                  _steps[_stepIndex],
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                )
              else ...[
                Text(
                  "Couldn't read the bill",
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: spaceLg),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    key: const Key('reading-retake'),
                    onPressed: () => context.pop(),
                    child: const Text('Retake'),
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
