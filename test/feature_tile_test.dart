import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/widgets/feature_tile.dart';
import 'package:sts_kehadiran/widgets/gradient_button.dart';

import 'helpers/admin_test_app.dart';
import 'helpers/test_app.dart';

const _label = 'Transfer Student Record';

Future<void> _pump(
  WidgetTester tester, {
  VoidCallback? onPressed,
  AppThemeMode mode = AppThemeMode.light,
  double width = 180,
  double minHeight = 150,
}) async {
  addTearDown(() => AppPalette.current = AppPalette.light);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.forMode(mode),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: FeatureTile(
              key: const Key('tile'),
              icon: Icons.swap_horiz_rounded,
              label: _label,
              minHeight: minHeight,
              onPressed: onPressed ?? () {},
            ),
          ),
        ),
      ),
    ),
  );
}

final _tile = find.byKey(const Key('tile'));

void main() {
  setUpAll(loadTestFont);

  testWidgets('shows the label and the icon; a tap calls onPressed', (
    tester,
  ) async {
    var taps = 0;
    await _pump(tester, onPressed: () => taps++);
    expect(find.text(_label), findsOneWidget);
    expect(find.byIcon(Icons.swap_horiz_rounded), findsOneWidget);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.swap_horiz_rounded)).size,
      FeatureTile.iconSize,
    );
    expect(tester.getSize(_tile).height, greaterThanOrEqualTo(150));
    await tester.tap(_tile);
    expect(taps, 1);
  });

  testWidgets('is one button labelled with the title; the icon is '
      'decorative', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel(_label)),
      isSemantics(label: _label, isButton: true, hasTapAction: true),
    );
    expect(
      find.ancestor(
        of: find.byIcon(Icons.swap_horiz_rounded),
        matching: find.byType(ExcludeSemantics),
      ),
      findsWidgets,
    );
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    semantics.dispose();
  });

  for (final mode in AppThemeMode.values) {
    testWidgets('${mode.label}: primary gradient, readable title', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _pump(tester, mode: mode);
      expect(find.byType(GradientButton), findsOneWidget);
      final box = tester.widget<DecoratedBox>(
        find
            .ancestor(
              of: find.byType(FilledButton),
              matching: find.byType(DecoratedBox),
            )
            .first,
      );
      expect(
        (box.decoration as BoxDecoration).gradient,
        AppGradients.gradientButton,
      );
      expect(
        tester.widget<Text>(find.text(_label)).style?.color,
        AppColors.onBlue,
      );
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    });
  }

  testWidgets('grows to fit a long title at text x2.0 instead of cutting '
      'it off', (tester) async {
    setScreen(tester, const Size(360, 640), textScale: 2);
    await _pump(tester, width: 150, minHeight: 0);
    expect(tester.takeException(), isNull);
    final tile = tester.getRect(_tile);
    final title = tester.getRect(find.text(_label));
    final icon = tester.getRect(find.byIcon(Icons.swap_horiz_rounded));
    expect(title.top, greaterThanOrEqualTo(tile.top));
    expect(icon.top, greaterThanOrEqualTo(title.bottom));
    expect(icon.bottom, lessThanOrEqualTo(tile.bottom));
    // heightFor measures what the tile needs.
    final context = tester.element(_tile);
    expect(
      FeatureTile.heightFor(context, _label, 150),
      greaterThanOrEqualTo(tile.height - 1),
    );
  });
}
