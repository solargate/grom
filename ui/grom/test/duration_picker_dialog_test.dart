import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grom/app_theme.dart';
import 'package:grom/l10n/app_localizations.dart';
import 'package:grom/widgets/manual_workout_form.dart';

Finder _field(String label) => find.byWidgetPredicate(
      (widget) => widget is TextField && widget.decoration?.labelText == label,
    );

String _fieldText(WidgetTester tester, String label) =>
    tester.widget<TextField>(_field(label)).controller!.text;

bool _hasFocus(WidgetTester tester, String label) => tester
    .widget<EditableText>(find.descendant(
      of: _field(label),
      matching: find.byType(EditableText),
    ))
    .focusNode
    .hasFocus;

Future<void> _openDurationDialog(
  WidgetTester tester, {
  required int initialSeconds,
  required ValueChanged<int?> onResult,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              onResult(await showDurationPickerDialog(
                context,
                initialSeconds: initialSeconds,
              ));
            },
            child: const Text('Open duration'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open duration'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('empty duration opens blank and accepts minutes directly',
      (tester) async {
    int? result;
    await _openDurationDialog(
      tester,
      initialSeconds: 0,
      onResult: (value) => result = value,
    );

    for (final label in ['Hours', 'Minutes', 'Seconds']) {
      final field = tester.widget<TextField>(_field(label));
      expect(field.controller!.text, isEmpty);
      expect(field.decoration!.floatingLabelBehavior,
          FloatingLabelBehavior.always);
    }
    expect(_hasFocus(tester, 'Minutes'), isTrue);
    expect(tester.getTopLeft(_field('Hours')).dy,
        tester.getTopLeft(_field('Seconds')).dy);

    tester.testTextInput.enterText('45');
    await tester.pump();
    expect(_fieldText(tester, 'Minutes'), '45');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(result, 2700);
  });

  testWidgets('three blank fields save a zero duration', (tester) async {
    int? result;
    await _openDurationDialog(
      tester,
      initialSeconds: 0,
      onResult: (value) => result = value,
    );

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(result, 0);
  });

  testWidgets('an existing duration fills only its nonzero parts',
      (tester) async {
    int? result;
    await _openDurationDialog(
      tester,
      initialSeconds: 3615,
      onResult: (value) => result = value,
    );

    expect(_fieldText(tester, 'Hours'), '1');
    expect(_fieldText(tester, 'Minutes'), isEmpty);
    expect(_fieldText(tester, 'Seconds'), '15');
    expect(_hasFocus(tester, 'Hours'), isTrue);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(result, 3615);
  });

  testWidgets('keyboard reaches all fields and cancel discards changes',
      (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    int? result = 0;
    await _openDurationDialog(
      tester,
      initialSeconds: 0,
      onResult: (value) => result = value,
    );

    expect(tester.getTopLeft(_field('Minutes')).dy,
        greaterThan(tester.getTopLeft(_field('Hours')).dy));
    expect(tester.getTopLeft(_field('Seconds')).dy,
        greaterThan(tester.getTopLeft(_field('Minutes')).dy));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(_hasFocus(tester, 'Hours'), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(_hasFocus(tester, 'Minutes'), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(_hasFocus(tester, 'Seconds'), isTrue);
    tester.testTextInput.enterText('20');
    await tester.pump();
    expect(_fieldText(tester, 'Seconds'), '20');

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });
}
