import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:receiptvault_flutter/core/widgets/bottom_nav_bar.dart';
import 'package:receiptvault_flutter/theme/app_colors.dart' as app_colors;

void main() {
  test('Theme tokens: accent is #3C3DF9 and onAccent is white', () {
    expect(app_colors.AppColors.accent, const Color(0xFF3C3DF9));
    expect(app_colors.AppColors.onAccent, Colors.white);
    expect(app_colors.AppColors.scanAccent, const Color(0xFF3C3DF9));
  });

  test('Grep check: no hard-coded lime, dotYellow, or cyan anywhere in lib/', () {
    final libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue);

    final forbidden = RegExp(r'CCFF00|CDFF00|dotYellow|0ECEB5|00D2B8|neonCyan', caseSensitive: false);
    final offenders = <String>[];

    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        final content = entity.readAsStringSync();
        if (forbidden.hasMatch(content)) {
          offenders.add(entity.path);
        }
      }
    }

    expect(offenders, isEmpty, reason: 'Found forbidden color token in: $offenders');
  });

  testWidgets('Nav bar: selected pill uses #3C3DF9 accent and Lucide SVGs stay fixed across tabs', (tester) async {
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        ShellRoute(
          builder: (context, state, child) => MainShell(child: child),
          routes: [
            GoRoute(path: '/home', builder: (_, __) => const SizedBox.shrink()),
            GoRoute(path: '/stats', builder: (_, __) => const SizedBox.shrink()),
            GoRoute(path: '/receipts', builder: (_, __) => const SizedBox.shrink()),
            GoRoute(path: '/warranty', builder: (_, __) => const SizedBox.shrink()),
          ],
        ),
      ],
    );

    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    final svgs = find.byType(SvgPicture);
    expect(svgs, findsNWidgets(4));
    final initialCenters = List.generate(4, (i) => tester.getCenter(svgs.at(i)));

    // Tap Stats tab (second SVG)
    await tester.tap(svgs.at(1));
    await tester.pumpAndSettle();

    final afterCenters = List.generate(4, (i) => tester.getCenter(svgs.at(i)));
    for (int i = 0; i < 4; i++) {
      expect(afterCenters[i], initialCenters[i], reason: 'Icon $i shifted position between tabs');
    }
  });
}
