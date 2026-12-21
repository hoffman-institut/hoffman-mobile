import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hoffman/core/theme/index.dart';
import 'package:hoffman/core/widgets/index.dart';

import 'pump_themed.dart';

InputDecoration _decorationOf(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).decoration!;

BorderSide _side(InputBorder? border) =>
    (border! as OutlineInputBorder).borderSide;

/// The border InputDecorator currently paints.
BorderSide _paintedSide(WidgetTester tester) {
  final decorator = tester.widget<InputDecorator>(find.byType(InputDecorator));
  final decoration = decorator.decoration;
  final InputBorder? border;
  if (!decoration.enabled) {
    border = decoration.disabledBorder;
  } else if (decorator.isFocused) {
    border = decoration.focusedBorder;
  } else {
    border = decoration.enabledBorder;
  }
  return _side(border);
}

void main() {
  testWidgets('idle: blueTint fill, 3px radius, no outline', (tester) async {
    await pumpThemed(tester, const AppTextField(label: 'Пароль'), width: 361);

    final decoration = _decorationOf(tester);
    expect(decoration.filled, isTrue);
    expect(decoration.fillColor, AppColors.blueTint);
    expect(
      (decoration.enabledBorder! as OutlineInputBorder).borderRadius,
      BorderRadius.circular(3),
    );
    expect(_paintedSide(tester), BorderSide.none);
    expect(find.byType(AppCard), findsNothing);
  });

  testWidgets('field box is 34px tall like in Figma', (tester) async {
    await pumpThemed(tester, const AppTextField(label: 'Пароль'), width: 361);

    expect(tester.getSize(find.byType(TextField)).height, closeTo(34, 0.5));
  });

  testWidgets('focused: same fill with a 0.5px black outline', (tester) async {
    await pumpThemed(tester, const AppTextField(label: 'Email'), width: 361);

    await tester.tap(find.byType(TextField));
    await tester.pump();

    expect(_decorationOf(tester).fillColor, AppColors.blueTint);
    final side = _paintedSide(tester);
    expect(side.color, AppColors.basicBlack);
    expect(side.width, 0.5);
  });

  testWidgets('error: fireRed 0.5px outline and message below', (tester) async {
    await pumpThemed(
      tester,
      const AppTextField(label: 'Email', errorText: 'Неверный формат email'),
      width: 361,
    );

    expect(_decorationOf(tester).fillColor, AppColors.blueTint);
    expect(_paintedSide(tester).color, AppColors.fireRed);
    expect(_paintedSide(tester).width, 0.5);

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(_paintedSide(tester).color, AppColors.fireRed);

    final error = tester.widget<Text>(find.text('Неверный формат email'));
    expect(error.style?.color, AppColors.fireRed);
    expect(error.style?.fontSize, 12);
    expect(error.style?.fontWeight, FontWeight.w400);
    expect(
      tester.getTopLeft(find.text('Неверный формат email')).dy,
      greaterThan(tester.getBottomLeft(find.byType(TextField)).dy),
    );
  });

  testWidgets('disabled: grey fill, no outline', (tester) async {
    await pumpThemed(
      tester,
      const AppTextField(label: 'Пароль', enabled: false),
      width: 361,
    );

    expect(_decorationOf(tester).fillColor, AppColors.grey);
    expect(_paintedSide(tester), BorderSide.none);
  });

  testWidgets('helperText: black bodySmall below the field', (tester) async {
    await pumpThemed(
      tester,
      const AppTextField(
        label: 'Номер телефона',
        helperText: 'Введите номер телефона',
      ),
      width: 361,
    );

    final helper = tester.widget<Text>(find.text('Введите номер телефона'));
    expect(helper.style?.color, AppColors.basicBlack);
    expect(helper.style?.fontSize, 12);
    expect(
      tester.getTopLeft(find.text('Введите номер телефона')).dy,
      greaterThan(tester.getBottomLeft(find.byType(TextField)).dy),
    );
  });

  testWidgets('errorText replaces helperText', (tester) async {
    await pumpThemed(
      tester,
      const AppTextField(
        label: 'Номер телефона',
        helperText: 'Подсказка',
        errorText: 'Ошибка',
      ),
      width: 361,
    );

    expect(find.text('Подсказка'), findsNothing);
    expect(find.text('Ошибка'), findsOneWidget);
  });

  testWidgets('isRequired shows an asterisk after the label', (tester) async {
    await pumpThemed(
      tester,
      const AppTextField(label: 'Email', isRequired: true),
      width: 361,
    );

    expect(find.text('Email'), findsOneWidget);
    expect(find.text('*'), findsOneWidget);
  });

  testWidgets('no asterisk by default', (tester) async {
    await pumpThemed(tester, const AppTextField(label: 'Email'), width: 361);

    expect(find.text('*'), findsNothing);
  });

  testWidgets('forwards input to controller and onChanged', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    String? changed;
    await pumpThemed(
      tester,
      AppTextField(
        label: 'Имя',
        controller: controller,
        onChanged: (value) => changed = value,
      ),
      width: 361,
    );

    await tester.enterText(find.byType(TextField), 'Анна');
    expect(controller.text, 'Анна');
    expect(changed, 'Анна');
  });

  testWidgets('passes keyboardType, obscureText and enabled through', (
    tester,
  ) async {
    await pumpThemed(
      tester,
      const AppTextField(
        label: 'Пароль',
        keyboardType: TextInputType.visiblePassword,
        obscureText: true,
        enabled: false,
      ),
      width: 361,
    );

    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.keyboardType, TextInputType.visiblePassword);
    expect(field.obscureText, isTrue);
    expect(field.enabled, isFalse);
  });

  testWidgets('fillColor overrides the blueTint fill', (tester) async {
    await pumpThemed(
      tester,
      const AppTextField(label: 'Email', fillColor: AppColors.lightBlueTint),
      width: 361,
    );

    expect(_decorationOf(tester).fillColor, AppColors.lightBlueTint);
  });

  testWidgets('hintText is shown in softBlack while empty', (tester) async {
    await pumpThemed(
      tester,
      const AppTextField(label: 'Email', hintText: 'example@gmail.com'),
      width: 361,
    );

    final decoration = _decorationOf(tester);
    expect(decoration.hintText, 'example@gmail.com');
    expect(decoration.hintStyle?.color, AppColors.softBlack);
    expect(find.text('example@gmail.com'), findsOneWidget);
  });

  testWidgets('without a label only the input box is laid out', (tester) async {
    await pumpThemed(tester, const AppTextField(), width: 361);

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('*'), findsNothing);
  });

  testWidgets('inputFormatters are applied', (tester) async {
    await pumpThemed(
      tester,
      AppTextField(
        label: 'Код',
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      ),
      width: 361,
    );

    await tester.enterText(find.byType(TextField), '12a3');

    expect(find.text('123'), findsOneWidget);
  });

  testWidgets('multi-line (the diary answer): grows from minLines, keeps '
      'line breaks', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await pumpThemed(
      tester,
      AppTextField(
        controller: controller,
        minLines: 3,
        maxLines: null,
        keyboardType: TextInputType.multiline,
      ),
      width: 361,
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect((field.minLines, field.maxLines), (3, null));
    final threeLines = tester.getSize(find.byType(TextField)).height;

    await tester.enterText(find.byType(TextField), '1\n2\n3\n4\n5\n6');
    await tester.pump();

    expect(controller.text, '1\n2\n3\n4\n5\n6');
    expect(
      tester.getSize(find.byType(TextField)).height,
      greaterThan(threeLines),
    );
  });

  testWidgets('single-line by default', (tester) async {
    await pumpThemed(tester, const AppTextField(label: 'Email'), width: 361);

    final field = tester.widget<TextField>(find.byType(TextField));
    expect((field.minLines, field.maxLines), (null, 1));
  });
}
