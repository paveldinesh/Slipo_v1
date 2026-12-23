import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../theme/app_colors.dart';

/// Single first-launch onboarding screen.
/// Subsequent launches skip straight to sign-in (or Home via router redirect).
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  bool _checking = true;
  late final AnimationController _animCtrl;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    _fadeAnim = CurvedAnimation(parent: _animCtrl, curve: Curves.easeOut);
    _scaleAnim = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _animCtrl, curve: Curves.easeOutBack),
    );
    _animCtrl.forward();
    _checkFirstLaunch();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  Future<void> _checkFirstLaunch() async {
    final prefs = await SharedPreferences.getInstance();
    final onboarded = prefs.getBool('onboarded') ?? false;
    if (!mounted) return;
    if (onboarded) {
      context.go('/login');
      return;
    }
    setState(() => _checking = false);
  }

  Future<void> _completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarded', true);
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final screenH = MediaQuery.of(context).size.height;

    if (_checking) {
      return Scaffold(
        backgroundColor: AppColors.bgLight,
        body: Center(
          child: FadeTransition(
            opacity: _fadeAnim,
            child: ScaleTransition(
              scale: _scaleAnim,
              child: SvgPicture.asset(
                'assets/svg/slipo_mark.svg',
                width: 84,
                height: 84,
                fit: BoxFit.contain,
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.bgLight,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: Column(
            children: [
              // Brand mark at top
              Align(
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      'assets/svg/slipo_mark.svg',
                      width: 28,
                      height: 28,
                      fit: BoxFit.contain,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Slipo',
                      style: t.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimaryLight,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),

              // Illustration (max height 40% of screen)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: screenH * 0.40),
                child: Image.asset(
                  'assets/images/onboarding_illustration.png',
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => SvgPicture.asset(
                    'assets/icons/android/lucide/receipt-text.svg',
                    width: 96,
                    height: 96,
                    colorFilter: const ColorFilter.mode(AppColors.accent, BlendMode.srcIn),
                  ),
                ),
              ),
              const Spacer(),

              // Headline & Subtitle
              Text(
                'Keep every bill\nin one place',
                textAlign: TextAlign.center,
                style: t.headlineLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimaryLight,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Scan receipts, track spending and never miss a warranty expiry.',
                textAlign: TextAlign.center,
                style: t.bodyMedium?.copyWith(
                  color: AppColors.textSecondaryLight,
                ),
              ),
              const SizedBox(height: 24),

              // Single dot indicator
              Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: AppColors.accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(height: 24),

              // Full-width Get started button
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: Colors.white,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _completeOnboarding,
                  child: const Text(
                    'Get started',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
