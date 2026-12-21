import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:receiptvault_flutter/core/theme/colors.dart' as core_colors;
import 'package:receiptvault_flutter/core/widgets/bottom_nav_bar.dart';
import 'package:receiptvault_flutter/theme/app_colors.dart' as app_colors;

double _linearize(int channel) {
  final c = channel / 255.0;
  return c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
}

double _relativeLuminance(Color color) {
  final r = _linearize((color.r * 255.0).round());
  final g = _linearize((color.g * 255.0).round());
  final b = _linearize((color.b * 255.0).round());
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

double _contrastRatio(Color a, Color b) {
  final l1 = _relativeLuminance(a);
  final l2 = _relativeLuminance(b);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test('Theme tokens: accent is obsidian and scanAccent is #0ECEB5', () {
    expect(app_colors.AppColors.accent, app_colors.AppColors.obsidianBlack);
    expect(app_colors.AppColors.onAccent, Colors.white);
    expect(app_colors.AppColors.scanAccent, const Color(0xFF0ECEB5));
    expect(core_colors.AppColors.accent, core_colors.AppColors.obsidianBlack);
    expect(core_colors.AppColors.onAccent, Colors.white);
    expect(core_colors.AppColors.scanAccent, const Color(0xFF0ECEB5));
  });

  test('Contrast: obsidian on cyan is at least 4.5:1', () {
    final ratio = _contrastRatio(
      app_colors.AppColors.onAccent,
      app_colors.AppColors.accent,
    );
    expect(ratio, greaterThanOrEqualTo(4.5));
  });

  test('Grep check: no hard-coded lime or dotYellow anywhere in lib/', () {
    final libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue);

    final forbidden = RegExp(r'CCFF00|CDFF00|dotYellow', caseSensitive: false);
    final offenders = <String>[];

    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        final content = entity.readAsStringSync();
        if (forbidden.hasMatch(content)) {
          offenders.add(entity.path);
        }
      }
    }

    expect(offenders, isEmpty, reason: 'Found forbidden lime/dotYellow in: $offenders');
  });

  testWidgets('Nav bar: selected pill uses cyan accent and icon positions stay fixed across tabs', (tester) async {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        ShellRoute(
          builder: (context, state, child) => MainShell(child: child),
          routes: [
            GoRoute(path: '/home', builder: (_, __) => const SizedBox.shrink()),
            GoRoute(path: '/stats', builder: (_, __) => const SizedBox.shrink()),
            GoRoute(path: '/search', builder: (_, __) => const SizedBox.shrink()),
            GoRoute(path: '/warranty', builder: (_, __) => const SizedBox.shrink()),
          ],
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    final icons = [
      Icons.home_rounded,
      Icons.bar_chart_rounded,
      Icons.add_rounded,
      Icons.search_rounded,
      Icons.shield_rounded,
    ];

    final initialCenters = icons.map((ic) => tester.getCenter(find.byIcon(ic))).toList();

    // Home pill should be white on dark capsule with obsidian icon
    final homePill = tester.widget<AnimatedContainer>(
      find.ancestor(of: find.byIcon(Icons.home_rounded), matching: find.byType(AnimatedContainer)),
    );
    expect((homePill.decoration as BoxDecoration).color, Colors.white);
    expect(tester.widget<Icon>(find.byIcon(Icons.home_rounded)).color, core_colors.AppColors.obsidianBlack);

    // Tap Stats tab
    await tester.tap(find.byIcon(Icons.bar_chart_rounded));
    await tester.pumpAndSettle();

    final afterCenters = icons.map((ic) => tester.getCenter(find.byIcon(ic))).toList();
    for (int i = 0; i < icons.length; i++) {
      expect(afterCenters[i], initialCenters[i], reason: 'Icon $i shifted position between tabs');
    }

    // Stats pill should now be white on dark capsule with obsidian icon
    final statsPill = tester.widget<AnimatedContainer>(
      find.ancestor(of: find.byIcon(Icons.bar_chart_rounded), matching: find.byType(AnimatedContainer)),
    );
    expect((statsPill.decoration as BoxDecoration).color, Colors.white);
    expect(tester.widget<Icon>(find.byIcon(Icons.bar_chart_rounded)).color, core_colors.AppColors.obsidianBlack);
  });
}
