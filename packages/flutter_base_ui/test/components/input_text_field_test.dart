import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/debounce_throttle/debounce_throttle_widgets.dart';
import 'package:flutter_base_ui/components/input_text_field.dart';
import 'package:flutter_test/flutter_test.dart';

// context.theme falls back to LightTheme.self() when no AppThemeData
// extension is registered, so a plain MaterialApp is enough here.
Widget _wrap(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  late TextEditingController controller;

  setUp(() => controller = TextEditingController());
  tearDown(() => controller.dispose());

  group('rendering', () {
    testWidgets('shows the title when one is given', (tester) async {
      await tester.pumpWidget(
        _wrap(InputTextField(controller: controller, title: 'Email')),
      );

      expect(find.text('Email'), findsOneWidget);
    });

    testWidgets('renders no title widget when the title is null or empty', (
      tester,
    ) async {
      await tester.pumpWidget(_wrap(InputTextField(controller: controller)));
      expect(find.byType(Text), findsNothing);

      await tester.pumpWidget(
        _wrap(InputTextField(controller: controller, title: '')),
      );
      expect(find.byType(Text), findsNothing);
    });

    testWidgets('shows the hint text', (tester) async {
      await tester.pumpWidget(
        _wrap(
          InputTextField(controller: controller, hintText: 'you@example.com'),
        ),
      );

      expect(find.text('you@example.com'), findsOneWidget);
    });

    testWidgets(
      'the title reaches the semantics tree exactly once — the field carries '
      'it as its accessible name, so leaving the visible Text in the tree too '
      'made a screen reader read the title twice before the field itself',
      (tester) async {
        await tester.pumpWidget(
          _wrap(InputTextField(controller: controller, title: 'Password')),
        );

        expect(find.bySemanticsLabel('Password'), findsOneWidget);
        // Still drawn for sighted users.
        expect(find.text('Password'), findsOneWidget);
      },
    );

    testWidgets(
      'a validator message reaches the semantics tree exactly once — the '
      'validator also returns it to TextFormField, so InputDecoration emits '
      'its own errorText node and the visible copy would announce it twice',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            Form(
              child: InputTextField(
                controller: controller,
                autovalidateMode: AutovalidateMode.always,
                validator: (_) => 'Required field',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.bySemanticsLabel('Required field'), findsOneWidget);
        // Both Text widgets remain; only one is announced.
        expect(find.text('Required field'), findsNWidgets(2));
      },
    );

    testWidgets(
      'a hint-only field is named once, matching a plain TextField — Flutter '
      'already surfaces InputDecoration.hintText as the accessible name, so '
      'also wrapping it in Semantics(label: hintText) produced a second, '
      'identical text-field node',
      (tester) async {
        await tester.pumpWidget(
          _wrap(InputTextField(controller: controller, hintText: 'Search')),
        );

        expect(find.bySemanticsLabel('Search'), findsOneWidget);
      },
    );

    testWidgets('a titled field is still named by its title', (tester) async {
      await tester.pumpWidget(
        _wrap(
          InputTextField(
            controller: controller,
            title: 'Email',
            hintText: 'you@example.com',
          ),
        ),
      );

      // The title wins as the accessible name; the hint stays a hint.
      expect(find.bySemanticsLabel('Email'), findsOneWidget);
    });
  });

  group('text entry', () {
    testWidgets('writes through to the controller and fires onChanged', (
      tester,
    ) async {
      String? changed;
      await tester.pumpWidget(
        _wrap(
          InputTextField(
            controller: controller,
            onChanged: (v) => changed = v,
          ),
        ),
      );

      await tester.enterText(find.byType(TextFormField), 'hello');

      expect(controller.text, 'hello');
      expect(changed, 'hello');
    });

    testWidgets('fires onFieldSubmitted on submit', (tester) async {
      String? submitted;
      await tester.pumpWidget(
        _wrap(
          InputTextField(
            controller: controller,
            onFieldSubmitted: (v) => submitted = v,
          ),
        ),
      );

      await tester.enterText(find.byType(TextFormField), 'done');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(submitted, 'done');
    });
  });

  group('obscure toggle', () {
    testWidgets('starts obscured and shows the reveal icon', (tester) async {
      await tester.pumpWidget(
        _wrap(InputTextField(controller: controller, obscureText: true)),
      );

      expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.obscureText, isTrue);
    });

    testWidgets('tapping the icon reveals the text and swaps the icon', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(InputTextField(controller: controller, obscureText: true)),
      );

      await tester.tap(find.byIcon(Icons.visibility_off_outlined));
      await tester.pump();

      expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField)).obscureText,
        isFalse,
      );
    });

    testWidgets(
      'a custom suffixIcon is ignored while obscureText is on — the reveal '
      'control owns that slot, so rendering both would leave the user unable '
      'to unmask the field',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            InputTextField(
              controller: controller,
              obscureText: true,
              suffixIcon: const Icon(Icons.star),
            ),
          ),
        );

        expect(find.byIcon(Icons.star), findsNothing);
        expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);
      },
    );

    testWidgets('the custom suffixIcon shows when not obscured', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          InputTextField(
            controller: controller,
            suffixIcon: const Icon(Icons.star),
          ),
        ),
      );

      expect(find.byIcon(Icons.star), findsOneWidget);
    });
  });

  group('validation', () {
    testWidgets('renders the validator message below the field', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          Form(
            child: InputTextField(
              controller: controller,
              autovalidateMode: AutovalidateMode.always,
              validator: (_) => 'Required field',
            ),
          ),
        ),
      );
      // The error notifier is updated in a post-frame callback.
      await tester.pumpAndSettle();

      // Two nodes carry the text: the widget's own error line, plus
      // InputDecoration's built-in errorText, which is kept in the tree and
      // merely styled to zero height/size rather than suppressed.
      expect(find.text('Required field'), findsNWidgets(2));
    });

    testWidgets('renders no message while the validator passes', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          Form(
            child: InputTextField(
              controller: controller,
              autovalidateMode: AutovalidateMode.always,
              validator: (_) => null,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(Text), findsNothing);
    });

    testWidgets(
      'the post-frame notifier update does not fire after dispose — it is '
      'scheduled from validate(), so a field removed in the same frame would '
      'otherwise touch a disposed State',
      (tester) async {
        await tester.pumpWidget(
          _wrap(
            Form(
              child: InputTextField(
                controller: controller,
                autovalidateMode: AutovalidateMode.always,
                validator: (_) => 'boom',
              ),
            ),
          ),
        );

        await tester.pumpWidget(_wrap(const SizedBox()));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('reports whether the validator icon was shown', (tester) async {
      bool? shown;
      await tester.pumpWidget(
        _wrap(
          Form(
            child: InputTextField(
              controller: controller,
              autovalidateMode: AutovalidateMode.always,
              showValidatorIcon: true,
              validator: (_) => null,
              onValidatorIconShowed: (v) => shown = v,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(shown, isTrue);
    });
  });

  group('the keyboard does not learn a password', () {
    EditableText editable(WidgetTester tester) => tester.widget<EditableText>(find.byType(EditableText));

    testWidgets('InputTextField, also while the password is visible', (tester) async {
      await tester.pumpWidget(_wrap(InputTextField(controller: controller, obscureText: true)));
      expect(editable(tester).enableSuggestions, isFalse);
      expect(editable(tester).autocorrect, isFalse);

      await tester.tap(find.byIcon(Icons.visibility_off_outlined));
      await tester.pump();
      expect(editable(tester).obscureText, isFalse);
      expect(editable(tester).enableSuggestions, isFalse);
      expect(editable(tester).autocorrect, isFalse);
    });

    testWidgets('DebouncedTextField', (tester) async {
      await tester.pumpWidget(_wrap(const DebouncedTextField(obscureText: true)));
      expect(editable(tester).enableSuggestions, isFalse);
      expect(editable(tester).autocorrect, isFalse);
    });

    testWidgets('an ordinary field keeps suggestions', (tester) async {
      await tester.pumpWidget(_wrap(InputTextField(controller: controller)));
      expect(editable(tester).enableSuggestions, isTrue);
      expect(editable(tester).autocorrect, isTrue);
    });
  });
}
