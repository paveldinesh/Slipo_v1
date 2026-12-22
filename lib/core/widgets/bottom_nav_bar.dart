import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';
import '../../theme/app_colors.dart';

class MainShell extends StatelessWidget {
  final Widget child;
  const MainShell({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final loc = GoRouterState.of(context).uri.path;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barBg = isDark ? AppColors.surfaceDark : Colors.white;
    final inactiveColor = isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight;

    Widget item(String svgAsset, String label, String path) {
      final active = loc.startsWith(path);
      final color = active ? AppColors.accent : inactiveColor;
      return Expanded(
        child: InkWell(
          onTap: () => context.go(path),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SvgPicture.asset(
                  svgAsset,
                  width: 24,
                  height: 24,
                  colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: color,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      extendBody: true,
      body: child,
      bottomNavigationBar: SafeArea(
        top: false,
        child: SizedBox(
          height: 84,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Container(
                height: 72,
                decoration: BoxDecoration(
                  color: barBg,
                  border: Border(
                    top: BorderSide(
                      color: isDark ? AppColors.outlineDark : AppColors.outlineLight,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    item('assets/icons/android/lucide/layout-dashboard.svg', 'Home', '/home'),
                    item('assets/icons/android/lucide/chart-column.svg', 'Stats', '/stats'),
                    const SizedBox(width: 64),
                    item('assets/icons/android/lucide/receipt-text.svg', 'Receipts', '/receipts'),
                    item('assets/icons/android/lucide/certificate.svg', 'Warranty', '/warranty'),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                child: Tooltip(
                  message: 'Scan receipt',
                  child: Material(
                    color: AppColors.accent,
                    shape: const CircleBorder(),
                    elevation: 6,
                    shadowColor: AppColors.accent.withValues(alpha: 0.35),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => context.push('/scan'),
                      child: const SizedBox(
                        width: 56,
                        height: 56,
                        child: Icon(Icons.add_rounded, color: Colors.white, size: 28),
                      ),
                    ),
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
