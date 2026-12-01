import 'package:bmp_app/core/theme/app_colors.dart';
import 'package:bmp_app/core/widgets/fieldset.dart';
import 'package:bmp_app/core/widgets/form_fields.dart';
import 'package:bmp_app/core/widgets/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../helpers/harness.dart';

void main() {
  setUpAll(setUpHarness);

  group('form_fields', () {
    testWidgets('LabeledField stacks label (+ trailing span) over the control', (tester) async {
      await pumpWidget(tester, const LabeledField(label: 'Name', trailingLabel: TextSpan(text: '*'), child: Text('control')));
      expect(find.text('Name*'), findsOneWidget);
      expect(tester.getTopLeft(find.text('control')).dy, greaterThan(tester.getTopLeft(find.text('Name*')).dy));
    });

    testWidgets('AppTextField types, reports changes and filters input', (tester) async {
      final c = TextEditingController();
      final changes = <String>[];
      await pumpWidget(tester, AppTextField(controller: c, hint: 'Phone', onChanged: changes.add, inputFormatters: [digitsOnly], maxLength: 4));
      expect(find.text('Phone'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'a12345');
      expect(c.text, '1234');
      expect(changes.last, '1234');
    });

    testWidgets('AppTextField disabled is muted; highlight uses the primary border', (tester) async {
      await pumpWidget(tester, const Column(children: [AppTextField(enabled: false), AppTextField(highlight: true, obscure: true)]));
      final fields = tester.widgetList<TextField>(find.byType(TextField)).toList();
      expect(fields[0].decoration!.fillColor, AppColors.muted);
      expect(fields[0].enabled, isFalse);
      expect((fields[1].decoration!.enabledBorder! as OutlineInputBorder).borderSide.width, 2);
      expect(fields[1].obscureText, isTrue);
    });

    testWidgets('AppSelectField shows placeholder, picks from the sheet', (tester) async {
      String? value;
      await pumpWidget(
        tester,
        StatefulBuilder(
          builder: (context, set) => AppSelectField<String>(
            value: value,
            options: const ['Hindi', 'Tamil'],
            labelOf: (s) => s,
            placeholder: 'Language',
            leading: const Icon(Icons.language),
            onChanged: (v) => set(() => value = v),
          ),
        ),
      );
      expect(find.text('Language'), findsOneWidget);
      await tester.tap(find.text('Language'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tamil'));
      await tester.pumpAndSettle();
      expect(value, 'Tamil');
      expect(find.text('Tamil'), findsOneWidget);
    });

    testWidgets('AppSelectField dismissed sheet changes nothing', (tester) async {
      var calls = 0;
      await pumpWidget(tester, AppSelectField<String>(value: null, options: const ['a'], labelOf: (s) => s, onChanged: (_) => calls++));
      await tester.tap(find.text('Select'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(calls, 0);
    });

    testWidgets('AppDateButton picks a date via the Material picker', (tester) async {
      DateTime? picked;
      await pumpWidget(tester, AppDateButton(value: null, onChanged: (d) => picked = d));
      expect(find.text('Pick a date'), findsOneWidget);
      await tester.tap(find.text('Pick a date'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      final now = DateTime.now();
      expect(picked, DateTime(now.year, now.month, now.day));
    });

    testWidgets('AppDateButton shows the formatted value', (tester) async {
      await pumpWidget(tester, AppDateButton(value: DateTime(2026, 1, 22), onChanged: (_) {}));
      expect(find.text('January 22nd, 2026'), findsOneWidget);
      await pumpWidget(tester, AppDateButton(value: DateTime(2026, 1, 22), format: 'dd/MM/yyyy', onChanged: (_) {}));
      expect(find.text('22/01/2026'), findsOneWidget);
    });

    test('ordinalDate', () {
      expect(ordinalDate(DateTime(2026, 1, 1)), 'January 1st, 2026');
      expect(ordinalDate(DateTime(2026, 1, 2)), 'January 2nd, 2026');
      expect(ordinalDate(DateTime(2026, 1, 3)), 'January 3rd, 2026');
      expect(ordinalDate(DateTime(2026, 1, 11)), 'January 11th, 2026');
      expect(ordinalDate(DateTime(2026, 1, 12)), 'January 12th, 2026');
      expect(ordinalDate(DateTime(2026, 1, 13)), 'January 13th, 2026');
      expect(ordinalDate(DateTime(2026, 1, 23)), 'January 23rd, 2026');
      expect(ordinalDate(DateTime(2026, 1, 5), 'yyyy'), '2026');
    });

    testWidgets('RadioRow marks the selected value and reports taps', (tester) async {
      String? tapped;
      await pumpWidget(
        tester,
        Column(children: [
          RadioRow<String>(value: 'a', groupValue: 'a', label: 'A', onChanged: (v) => tapped = v),
          RadioRow<String>(value: 'b', groupValue: 'a', label: 'B', onChanged: (v) => tapped = v),
        ]),
      );
      // The selected row draws an inner dot (one more Container).
      final dotsA = find.descendant(of: find.byType(RadioRow<String>).first, matching: find.byType(Container));
      final dotsB = find.descendant(of: find.byType(RadioRow<String>).last, matching: find.byType(Container));
      expect(dotsA.evaluate().length, dotsB.evaluate().length + 1);
      await tester.tap(find.text('B'));
      expect(tapped, 'b');
    });

    testWidgets('AppCheckbox toggles', (tester) async {
      bool? got;
      await pumpWidget(tester, Center(child: AppCheckbox(value: false, onChanged: (v) => got = v)));
      expect(find.byIcon(LucideIcons.check), findsNothing);
      await tester.tap(find.byType(AppCheckbox));
      expect(got, isTrue);
      await pumpWidget(tester, Center(child: AppCheckbox(value: true, onChanged: (v) => got = v)));
      expect(find.byIcon(LucideIcons.check), findsOneWidget);
      await tester.tap(find.byType(AppCheckbox));
      expect(got, isFalse);
    });
  });

  group('fieldset', () {
    test('fieldsetDecoration notches the label and marks required', () {
      final d = fieldsetDecoration('Name', required: true, hint: 'Enter');
      expect(d.labelText, 'Name*');
      expect(d.hintText, 'Enter');
      expect(d.floatingLabelBehavior, FloatingLabelBehavior.always);
      expect((d.enabledBorder! as OutlineInputBorder).borderSide.color, AppColors.lightGrey);
      expect((d.focusedBorder! as OutlineInputBorder).borderSide.color, AppColors.defaultText);
      expect(fieldsetDecoration('Name').labelText, 'Name');
    });

    test('transformFields maps CMS field types', () {
      final out = transformFields([
        {'fieldName': 'Full Name', 'fieldType': 'input', 'fieldLabel': 'Full name', 'isRequired': true},
        {'fieldName': 'city', 'fieldType': 'dropdown', 'fieldLabel': 'City', 'options': ['Pune', 'Delhi']},
        {'fieldName': 'mode', 'fieldType': 'radio', 'fieldLabel': 'Mode', 'options': ['Online']},
        {'fieldName': 'dob', 'fieldType': 'date', 'fieldLabel': 'DOB', 'placeholder': 'When?'},
        {'fieldName': 'n', 'fieldType': 'number'},
        {'fieldName': 'b', 'fieldType': 'toggle'},
        {'fieldName': 't', 'fieldType': 'textarea'},
        {'fieldName': 'dt', 'fieldType': 'datetime'},
        {'fieldName': 'u', 'fieldType': 'weird'},
      ]);
      expect(out.keys, ['FullName', 'city', 'mode', 'dob', 'n', 'b', 't', 'dt', 'u']);
      expect(out['FullName'], {
        'type': 'text',
        'placeholder': 'Enter Full name',
        'required': true,
        'label': 'Full name',
        'priority': 1,
        'inputKey': 'FullName',
      });
      expect(out['city']!['type'], 'select');
      expect(out['city']!['options'], [
        {'value': 'Pune', 'label': 'Pune'},
        {'value': 'Delhi', 'label': 'Delhi'},
      ]);
      expect(out['mode']!['type'], 'select');
      expect(out['dob']!['placeholder'], 'When?');
      expect([for (final k in ['n', 'b', 't', 'dt', 'u']) out[k]!['type']], ['number', 'boolean', 'textarea', 'datetime', 'text']);
      expect(out['u']!['priority'], 9);
      expect(out['n']!.containsKey('options'), isFalse);
    });

    testWidgets('DynamicFormField text / number / textarea', (tester) async {
      final values = <String>[];
      await pumpWidget(
        tester,
        Column(children: [
          DynamicFormField(spec: const {'type': 'text', 'label': 'Name', 'required': true, 'placeholder': 'Your name'}, value: '', onChanged: values.add),
          DynamicFormField(spec: const {'type': 'number', 'label': 'Age'}, value: '3', onChanged: values.add),
          DynamicFormField(spec: const {'type': 'textarea', 'label': 'Notes'}, value: 'hi', onChanged: values.add),
        ]),
      );
      expect(find.text('Name*'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('hi'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, 'Asha');
      expect(values.last, 'Asha');
      final number = tester.widget<TextField>(find.descendant(of: find.byType(TextFormField).at(1), matching: find.byType(TextField)));
      expect(number.keyboardType, TextInputType.number);
      final area = tester.widget<TextField>(find.descendant(of: find.byType(TextFormField).at(2), matching: find.byType(TextField)));
      expect(area.maxLines, 3);
    });

    testWidgets('DynamicFormField select opens a picker', (tester) async {
      String? got;
      await pumpWidget(
        tester,
        DynamicFormField(
          spec: const {
            'type': 'select',
            'label': 'City',
            'options': [
              {'value': 'pune', 'label': 'Pune'},
              {'value': 'delhi', 'label': 'Delhi'},
            ],
          },
          value: '',
          onChanged: (v) => got = v,
        ),
      );
      await tester.tap(find.text('Select City'));
      await tester.pumpAndSettle();
      expect(find.text('Pune'), findsOneWidget);
      await tester.tap(find.text('Delhi'));
      await tester.pumpAndSettle();
      expect(got, 'delhi');
    });

    testWidgets('DynamicFormField date opens a date picker and formats ISO', (tester) async {
      String? got;
      await pumpWidget(tester, DynamicFormField(spec: const {'type': 'date', 'label': 'DOB'}, value: '', onChanged: (v) => got = v));
      expect(find.text('Date of birth'), findsOneWidget);
      await tester.tap(find.text('Date of birth'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(got, matches(RegExp(r'^\d{4}-\d{2}-\d{2}$')));
    });

    testWidgets('fieldsetIcon renders a small image', (tester) async {
      await pumpWidget(tester, Row(children: [fieldsetIcon(null), fieldsetIcon('/icons/tick.svg')]));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('native pickers', () {
    Future<BuildContext> host(WidgetTester tester, TargetPlatform platform) async {
      late BuildContext ctx;
      await pumpWidget(tester, Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }), platform: platform);
      return ctx;
    }

    testWidgets('useCupertino follows the platform', (tester) async {
      expect(useCupertino(await host(tester, TargetPlatform.iOS)), isTrue);
      expect(useCupertino(await host(tester, TargetPlatform.macOS)), isTrue);
      expect(useCupertino(await host(tester, TargetPlatform.android)), isFalse);
    });

    testWidgets('iOS picker is an action sheet with Cancel', (tester) async {
      final ctx = await host(tester, TargetPlatform.iOS);
      final r = showNativePicker<String>(ctx, title: 'Pick', message: 'One only', options: ['x', 'y'], labelOf: (s) => s.toUpperCase(), selected: 'x');
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoActionSheet), findsOneWidget);
      expect(find.text('One only'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.checkmark_alt), findsOneWidget);
      await tester.tap(find.text('Y'));
      await tester.pumpAndSettle();
      expect(await r, 'y');

      final r2 = showNativePicker<String>(ctx, title: 'Pick', options: ['x'], labelOf: (s) => s);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await r2, isNull);
    });

    testWidgets('Android picker shows the message', (tester) async {
      final ctx = await host(tester, TargetPlatform.android);
      showNativePicker<String>(ctx, title: 'Pick', message: 'Choose', options: ['x'], labelOf: (s) => s);
      await tester.pumpAndSettle();
      expect(find.text('Choose'), findsOneWidget);
    });

    testWidgets('date picker clamps the initial date and skips unselectable days', (tester) async {
      final ctx = await host(tester, TargetPlatform.android);
      final first = DateTime(2030, 1, 1);
      final r = showNativeDatePicker(
        ctx,
        initialDate: DateTime(2020),
        firstDate: first,
        lastDate: DateTime(2030, 12, 31),
        selectableDayPredicate: (d) => d.day != 1,
        title: 'When',
      );
      await tester.pumpAndSettle();
      expect(find.text('When'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(await r, DateTime(2030, 1, 2));
    });

    testWidgets('date picker clamps a late initial date to lastDate', (tester) async {
      final ctx = await host(tester, TargetPlatform.android);
      final r = showNativeDatePicker(ctx, initialDate: DateTime(2040), firstDate: DateTime(2030), lastDate: DateTime(2030, 6, 1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(await r, DateTime(2030, 6, 1));
    });

    testWidgets('iOS date wheel: Done returns the day, Cancel returns null', (tester) async {
      final ctx = await host(tester, TargetPlatform.iOS);
      final r = showNativeDatePicker(ctx, initialDate: DateTime(2030, 3, 4, 15), firstDate: DateTime(2030), lastDate: DateTime(2031));
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoDatePicker), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(await r, DateTime(2030, 3, 4));

      final r2 = showNativeDatePicker(ctx, firstDate: DateTime(2020), lastDate: DateTime(2040));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await r2, isNull);
    });

    testWidgets('iOS date wheel rejects an unselectable day', (tester) async {
      final ctx = await host(tester, TargetPlatform.iOS);
      // Every day is rejected, so even the clamped initial day comes back null.
      final r = showNativeDatePicker(ctx, initialDate: DateTime(2030, 3, 4), firstDate: DateTime(2030), lastDate: DateTime(2030, 3, 10), selectableDayPredicate: (_) => false);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(await r, isNull);
    });
  });
}
