import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/colors.dart';

class MainShell extends StatelessWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final loc = GoRouterState.of(context).uri.path;
    Widget item(IconData icon, String label, String path) {
      final active = loc.startsWith(path);
      return Tooltip(
        message: label,
        child: SizedBox(
          width: 48,
          height: 48,
          child: InkWell(
            borderRadius: BorderRadius.circular(24),
            onTap: () => context.go(path),
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 48,
                height: 40,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: active ? Colors.white.withValues(alpha: 0.14) : Colors.transparent,
                ),
                child: Icon(
                  icon,
                  size: 24,
                  color: active ? Colors.white : AppColors.navBarInactiveIcon,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      extendBody: true,
      body: child,
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            decoration: BoxDecoration(
              color: AppColors.navBarBackground,
              borderRadius: BorderRadius.circular(32),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.22),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                item(Icons.home_rounded, 'Home', '/home'),
                const SizedBox(width: 24),
                item(Icons.bar_chart_rounded, 'Stats', '/analytics'),
                const SizedBox(width: 24),
                Tooltip(
                  message: 'Scan receipt',
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: () => context.push('/scan'),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.dotYellow,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.18),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.add_rounded, color: AppColors.primary, size: 24),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                item(Icons.search_rounded, 'Search', '/search'),
                const SizedBox(width: 24),
                item(Icons.shield_rounded, 'Warranty', '/warranty'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
