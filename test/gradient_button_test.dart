import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sts_kehadiran/core/theme.dart';
import 'package:sts_kehadiran/widgets/gradient_button.dart';

Future<void> _pump(WidgetTester tester, Widget button) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light(),
    home: Scaffold(body: Center(child: button)),
  ),
);

BoxDecoration _decoration(WidgetTester tester) =>
    tester
            .widget<DecoratedBox>(
              find
                  .ancestor(
                    of: find.byType(FilledButton),
                    matching: find.byType(DecoratedBox),
                  )
                  .first,
            )
            .decoration
        as BoxDecoration;

FilledButton _button(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byType(FilledButton));

void main() {
  testWidgets('by default it is the login button: pill-shaped gradient', (
    tester,
  ) async {
    await _pump(tester, GradientButton(label: 'Log In', onPressed: () {}));
    expect(_decoration(tester), AppTheme.gradientButtonDecoration);
    expect(_button(tester).style, AppTheme.gradientButton);
  });

  testWidgets('takes custom content, corners and size', (tester) async {
    await _pump(
      tester,
      GradientButton(
        onPressed: () {},
        borderRadius: 16,
        minimumSize: const Size(200, 72),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [Text('Go'), Icon(Icons.north_east)],
        ),
      ),
    );
    expect(find.text('Go'), findsOneWidget);
    expect(find.byIcon(Icons.north_east), findsOneWidget);
    expect(_decoration(tester).gradient, AppGradients.gradientButton);
    expect(_decoration(tester).borderRadius, BorderRadius.circular(16));
    expect(tester.getSize(find.byType(FilledButton)).height, 72);
    expect(
      _button(tester).style?.shape?.resolve({}),
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    );
  });

  testWidgets('looks disabled, not blue, when it cannot be pressed', (
    tester,
  ) async {
    await _pump(tester, const GradientButton(label: 'Assign', onPressed: null));
    final scheme = AppTheme.light().colorScheme;
    expect(_decoration(tester).gradient, isNull);
    expect(_decoration(tester).boxShadow, isNull);
    expect(_decoration(tester).color, scheme.onSurface.withValues(alpha: 0.12));
    expect(
      _button(tester).style?.foregroundColor?.resolve({WidgetState.disabled}),
      scheme.onSurface.withValues(alpha: 0.38),
    );
  });

  testWidgets('while busy it keeps the gradient and names its spinner', (
    tester,
  ) async {
    await _pump(
      tester,
      GradientButton(
        label: 'Done',
        busy: true,
        busyLabel: 'Saving',
        onPressed: () {},
      ),
    );
    expect(_decoration(tester), AppTheme.gradientButtonDecoration);
    expect(_button(tester).onPressed, isNull);
    expect(find.bySemanticsLabel('Saving'), findsOneWidget);
    expect(find.text('Done'), findsNothing);
  });
}
