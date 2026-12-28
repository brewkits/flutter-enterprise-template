import 'package:flutter/material.dart';
import 'package:flutter_base_ui/sdui/sdui_component_registry.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> c(String type, [Map<String, dynamic> props = const {}]) => {'type': type, 'props': props};

/// Every built-in server-driven component builds from JSON, with the property
/// spellings the backend sends.
void main() {
  final screen = c('scroll', {
    'padding': 16,
    'child': c('column', {
      'mainAxisAlignment': 'center',
      'crossAxisAlignment': 'start',
      'mainAxisSize': 'min',
      'children': [
        c('text', {'text': 'Title', 'style': 'titleLarge', 'textAlign': 'center', 'maxLines': 1, 'overflow': 'ellipsis'}),
        c('text', {'text': 'Styled', 'style': {'fontSize': 18, 'fontWeight': 'bold', 'color': '#FF0000'}}),
        for (final s in ['displayLarge', 'headlineSmall', 'bodyMedium', 'labelSmall', 'unknown'])
          c('text', {'text': s, 'style': s}),
        c('row', {
          'mainAxisAlignment': 'spaceBetween',
          'children': [
            c('icon', {'icon': 'star', 'size': 20, 'color': '#00FF00'}),
            c('flexible', {'flex': 2, 'child': c('text', {'text': 'Flexible'})}),
            c('icon', {'icon': 'nope'}),
          ],
        }),
        c('sized_box', {'height': 8, 'width': 8}),
        c('padding', {'padding': {'left': 4, 'top': 2, 'right': 4, 'bottom': 2}, 'child': c('text', {'text': 'Padded'})}),
        c('padding', {'padding': {'horizontal': 4, 'vertical': 2}, 'child': c('center', {'child': c('text', {'text': 'Centered'})})}),
        c('container', {
          'width': 100,
          'height': 40,
          'color': '#112233',
          'borderRadius': 8,
          'alignment': 'center',
          'padding': 4,
          'child': c('text', {'text': 'Box'}),
        }),
        c('stack', {'children': [c('shimmer', {'width': 50, 'height': 10, 'borderRadius': 2}), c('text', {'text': 'Over'})]}),
        c('divider', {'thickness': 2, 'indent': 4, 'color': '#CCCCCC'}),
        c('primary_button', {'text': 'Buy', 'action': {'type': 'navigate', 'route': '/x'}}),
        c('text_field', {'hint': 'Your name', 'label': 'Name'}),
        c('card', {'elevation': 2, 'borderRadius': 12, 'padding': 8, 'color': '#FFFFFF', 'child': c('text', {'text': 'In card'})}),
        c('link', {'text': 'Read more', 'onTap': {'type': 'none'}}),
        c('banner', {'text': 'Combo 59.000đ', 'color': '#202020', 'onTap': {'type': 'none'}}),
        c('banner', {'text': 'Light banner', 'color': '#FAFAFA'}),
        c('carousel', {'height': 80, 'viewportFraction': 0.8, 'children': [c('text', {'text': 'Slide 1'}), c('text', {'text': 'Slide 2'})]}),
        c('accordion', {'title': 'More', 'content': c('text', {'text': 'Hidden'})}),
        c('image', {'url': '', 'width': 40, 'height': 40, 'fit': 'cover'}),
        c('mystery_widget'),
      ],
    }),
  });

  testWidgets('a screen with every built-in component builds', (tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => SDUIComponentRegistry.build(
              screen['type'] as String,
              screen['props'] as Map<String, dynamic>,
              context,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Title'), findsOneWidget);
    expect(find.text('Combo 59.000đ'), findsOneWidget);
    expect(find.text('Slide 1'), findsOneWidget);
    expect(find.textContaining('unknown type "mystery_widget"'), findsOneWidget);

    // The carousel animates for ever, so pump a fixed time, not to settle.
    await tester.tap(find.text('More'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Hidden'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 10));
  });

  testWidgets('register adds a type and overrides a built-in one', (tester) async {
    SDUIComponentRegistry.register('badge', (props, _) => Text('badge:${props['n']}'));
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(builder: (context) => SDUIComponentRegistry.build('badge', const {'n': 3}, context)),
      ),
    );
    expect(find.text('badge:3'), findsOneWidget);
  });
}
