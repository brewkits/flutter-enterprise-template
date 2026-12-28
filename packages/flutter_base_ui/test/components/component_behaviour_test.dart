import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons, CupertinoPicker;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/infrastructure/media/media_repository.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/utils/date_time_utils.dart';
import 'package:flutter_base_ui/components/app_bar/app_app_bars.dart';
import 'package:flutter_base_ui/components/app_bar/title_action_appbar.dart';
import 'package:flutter_base_ui/components/attach/attach_file_widget.dart';
import 'package:flutter_base_ui/components/avatar/avatar_widget.dart';
import 'package:flutter_base_ui/components/bottom_bar/base_bottom_nav_bar.dart';
import 'package:flutter_base_ui/components/bottom_bar/bottom_nav_item.dart';
import 'package:flutter_base_ui/components/calendar/custom_calendar_picker.dart';
import 'package:flutter_base_ui/components/debounce_throttle/debounce_throttle_widgets.dart';
import 'package:flutter_base_ui/components/deferred_widget.dart';
import 'package:flutter_base_ui/components/dialog/bottom_dialog.dart';
import 'package:flutter_base_ui/components/dialog/error_dialog.dart';
import 'package:flutter_base_ui/components/dialog/ios_confirmation_dialog.dart';
import 'package:flutter_base_ui/components/dialog/one_button_dialog.dart';
import 'package:flutter_base_ui/components/dialog/two_button_dialog.dart';
import 'package:flutter_base_ui/components/highlight/highlight_text.dart';
import 'package:flutter_base_ui/components/loading_dialog.dart';
import 'package:flutter_base_ui/components/offline_banner_wrapper.dart';
import 'package:flutter_base_ui/components/shimmer/shimmer_placeholder.dart';
import 'package:flutter_base_ui/components/tab/chip_tab_item.dart';
import 'package:flutter_base_ui/components/tab/multi_select_chip_group.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/sdui/sdui_action_handler.dart';
import 'package:flutter_base_ui/utils/file_util.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';

class _Media extends Mock implements MediaRepository {}

class _Files extends Mock implements FileUtil {}

Widget _app(Widget home, {Locale? locale}) => MaterialApp(
  navigatorKey: rootNavigatorKey,
  locale: locale,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
}

void main() {
  const later = Duration(milliseconds: 600);

  tearDown(di.reset);

  group('HighlightText', () {
    Future<List<String>> parts(WidgetTester tester, String text, String keyword) async {
      await tester.pumpWidget(_app(HighlightText(text: text, keyword: keyword, textStyle: const TextStyle())));
      final marked = <String>[];
      tester.widget<RichText>(find.byType(RichText)).text.visitChildren((span) {
        if (span is TextSpan && span.style?.backgroundColor != null) marked.add(span.text!);
        return true;
      });
      expect(find.text(text, findRichText: true), findsOneWidget);
      return marked;
    }

    testWidgets('marks every match, whatever its case, and keeps the text', (tester) async {
      expect(await parts(tester, 'Phở bò, PHỞ gà', 'phở'), ['Phở', 'PHỞ']);
      expect(await parts(tester, 'Phở bò', 'cơm'), isEmpty);
      expect(await parts(tester, 'Phở bò', ''), isEmpty);
      expect(await parts(tester, 'a.b axb', 'a.b'), ['a.b']);
    });

    testWidgets('a letter whose lower case is longer does not break it', (tester) async {
      expect(await parts(tester, 'İİİ abc', 'abc'), ['abc']);
    });

    testWidgets("follows the user's text size", (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(child: HighlightText(text: 'abc', keyword: 'b', textStyle: TextStyle(fontSize: 10), highlightBackgroundColor: Colors.yellow)),
          ),
        ),
      );
      expect(tester.getSize(find.byType(RichText)).height, 20);
    });
  });

  group('one tap at a time', () {
    testWidgets('a second tap within the pause does nothing', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(
          Material(
            child: Column(
              children: [
                ThrottledButton(onTap: () => taps++, child: const Text('ink')),
                ThrottledGestureDetector(onTap: () => taps++, child: const Text('gesture')),
                ThrottledWidget(
                  onPressed: () => taps++,
                  builder: (_, onPressed) => TextButton(onPressed: onPressed, child: const Text('built')),
                ),
              ],
            ),
          ),
        ),
      );
      for (final label in ['ink', 'gesture', 'built']) {
        taps = 0;
        await tester.tap(find.text(label));
        await tester.tap(find.text(label));
        expect(taps, 1, reason: label);
        await tester.pump(later);
        await tester.tap(find.text(label));
        expect(taps, 2, reason: label);
        await tester.pump(later);
      }
    });

    testWidgets('a running action blocks its button; a failure is reported and frees it', (tester) async {
      final work = Completer<void>();
      Object? failed;
      var done = 0;
      Future<void> Function()? action = () => work.future;
      late StateSetter update;
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (_, setState) {
              update = setState;
              return AsyncThrottledBuilder(
                onPressed: action,
                onError: (e, _) => failed = e,
                onSuccess: () => done++,
                builder: (_, press, busy) => TextButton(onPressed: press, child: Text(busy ? 'busy' : 'go')),
              );
            },
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      expect(find.text('busy'), findsOneWidget);
      work.completeError(Exception('no'));
      await tester.pump();
      await tester.pump();
      expect((failed.toString(), done), ('Exception: no', 0));

      update(() => action = () async {});
      await tester.pump();
      await tester.tap(find.text('go'));
      await tester.pump();
      expect(done, 1);

      update(() => action = null);
      await tester.pump();
      expect(tester.widget<TextButton>(find.byType(TextButton)).onPressed, isNull);
    });
  });

  group('typing', () {
    testWidgets('is reported once it stops, and not when it ends where it began', (tester) async {
      final heard = <String>[];
      await tester.pumpWidget(_app(Material(child: DebouncedTextField(onChanged: heard.add, initialValue: 'a'))));
      await tester.enterText(find.byType(TextField), 'ab');
      await tester.enterText(find.byType(TextField), 'abc');
      await tester.pump(later);
      expect(heard, ['abc']);
      await tester.enterText(find.byType(TextField), 'abcd');
      await tester.enterText(find.byType(TextField), 'abc');
      await tester.pump(later);
      expect(heard, ['abc']);
    });

    testWidgets("a closed field no longer listens to its caller's controller", (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      final heard = <String>[];
      await tester.pumpWidget(_app(Material(child: DebouncedTextField(onChanged: heard.add, controller: controller))));
      await tester.pumpWidget(const SizedBox());
      controller.text = 'later';
      await tester.pump(later);
      expect(heard, isEmpty);
    });

    testWidgets('DebouncedWidget and DebouncedTextController wait as well', (tester) async {
      final heard = <String>[];
      await tester.pumpWidget(
        _app(Material(child: DebouncedWidget(onChanged: heard.add, builder: (_, changed) => TextField(onChanged: changed)))),
      );
      await tester.enterText(find.byType(TextField), 'x');
      expect(heard, isEmpty);
      await tester.pump(later);
      expect(heard, ['x']);

      heard.clear();
      final controller = DebouncedTextController(onChanged: heard.add, initialValue: 'a');
      controller.textController.text = 'b';
      controller.textController.text = 'a';
      await tester.pump(later);
      expect(heard, isEmpty);
      controller.textController.text = 'b';
      await tester.pump(later);
      controller
        ..setText('silent')
        ..clear();
      expect(controller.text, isEmpty);
      controller.textController.text = 'dropped';
      controller.cancel();
      await tester.pump(later);
      expect(heard, ['b', '']);
      controller.dispose();
    });
  });

  testWidgets('a feature that fails to load can be tried again', (tester) async {
    var works = false;
    await tester.pumpWidget(
      _app(
        DeferredWidget(
          loader: () async => works ? null : throw Exception('no network'),
          builder: () => const Text('the feature'),
        ),
      ),
    );
    expect(find.byType(ShimmerPlaceholder), findsOneWidget);
    await tester.pump();
    works = true;
    await tester.tap(find.byType(TextButton));
    await tester.pump();
    expect(find.text('the feature'), findsOneWidget);
  });

  testWidgets('going offline shows a banner in the language of the user', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    late MockStreamHandlerEventSink network;
    messenger
      ..setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'),
        (_) async => <String>['wifi'],
      )
      ..setMockStreamHandler(
        const EventChannel('dev.fluttercommunity.plus/connectivity_status'),
        MockStreamHandler.inline(
          onListen: (_, sink) {
            network = sink;
          },
        ),
      );
    await tester.pumpWidget(_app(const OfflineBannerWrapper(child: Text('page')), locale: const Locale('vi')));
    await tester.pumpAndSettle();
    final banner = find.textContaining('Không có kết nối internet');
    expect(banner, findsNothing);
    network.success(<String>['none']);
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    expect(find.text('page'), findsOneWidget);
    network.success(<String>['mobile']);
    await tester.pumpAndSettle();
    expect(banner, findsNothing);
  });

  testWidgets('the bottom bar reports taps, shows badges and can hide', (tester) async {
    _phone(tester);
    var index = 0;
    Widget bar({bool visible = true}) => _app(
      Scaffold(
        bottomNavigationBar: BaseBottomNavBar(
          currentIndex: index,
          isVisible: visible,
          onTap: (i) => index = i,
          items: [
            BottomNavItem(selectedIconPath: AppIcons.search, unselectedIconPath: AppIcons.back, label: 'Home'),
            BottomNavItem(selectedIconPath: AppIcons.search, unselectedIconPath: AppIcons.back, label: 'Inbox', badgeCount: 7),
          ],
        ),
      ),
    );
    await tester.pumpWidget(bar());
    expect(find.text('7'), findsOneWidget);
    await tester.tap(find.text('Inbox'));
    expect(index, 1);
    await tester.pumpWidget(bar());
    await tester.pumpWidget(bar(visible: false));
    expect(find.text('Inbox'), findsNothing);
  });

  testWidgets('every app bar style draws, and its buttons work', (tester) async {
    _phone(tester);
    var pressed = 0;
    void press() => pressed++;
    final bars = <PreferredSizeWidget>[
      BaseAppBarStyles.style1(title: 'Title', actionButtonText: 'Act', onActionButtonPressed: press, actionButtonIcon: Icons.add),
      BaseAppBarStyles.style2(avatarUrl: '', name: 'An', actionButtonText: 'Act', onActionButtonPressed: press, actionButtonIcon: Icons.add),
      BaseAppBarStyles.style3(searchView: const Text('Act'), onBackButtonPressed: press),
      BaseAppBarStyles.style4(title: 'Title', onTitlePressed: press),
      BaseAppBarStyles.style5(onBackButtonPressed: press),
      BaseAppBarStyles.style6(title: 'Title'),
      BaseAppBarStyles.style7(title: 'Title', onBackButtonPressed: press),
      BaseAppBarStyles.style8(actionButtonText: 'Act', onActionButtonPressed: press, actionButtonIcon: Icons.add),
      TitleActionAppbar(title: 'Title', hint: 'Act', onActionPressed: press),
    ];
    for (final (i, bar) in bars.indexed) {
      pressed = 0;
      await tester.pumpWidget(_app(Scaffold(key: ValueKey(i), appBar: bar)));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'bar ${i + 1}');
      final buttons = find.byWidgetPredicate((w) => w is ButtonStyleButton || (w is InkWell && w.onTap != null));
      for (final button in buttons.evaluate().toList()) {
        await tester.tap(find.byWidget(button.widget), warnIfMissed: false);
        await tester.pump(later);
      }
      if (i != 5) expect(pressed, greaterThan(0), reason: 'bar ${i + 1}');
    }
  });

  testWidgets('an icon button can be pressed through a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    var pressed = 0;
    await tester.pumpWidget(
      _app(Scaffold(appBar: BaseAppBarStyles.style5(onBackButtonPressed: () => pressed++))),
    );
    tester.semantics.tap(find.semantics.byLabel('Back'));
    expect(pressed, 1);
    await tester.pump(later);
    semantics.dispose();
  });

  testWidgets('chips are chosen and dropped, with their data', (tester) async {
    _phone(tester);
    List<String?>? chosen;
    await tester.pumpWidget(
      _app(
        Material(
          child: MultiSelectChipGroup<String>(
            items: const [ChipTabItem(label: 'One', data: '1'), ChipTabItem(label: 'Two', data: '2')],
            selectedIndices: const [0],
            onChanged: (_, items) => chosen = items,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Two'));
    await tester.pump(later);
    expect(chosen, ['1', '2']);
    await tester.tap(find.text('One'));
    await tester.pump(later);
    expect(chosen, ['2']);
  });

  group('dialogs', () {
    Future<Future<Object?>> open(WidgetTester tester, Future<Object?> Function(BuildContext) show) async {
      _phone(tester);
      await tester.pumpWidget(_app(const Scaffold()));
      final answer = show(rootNavigatorKey.currentContext!);
      await tester.pumpAndSettle();
      return answer;
    }

    testWidgets('BottomDialog answers with the value picked, or null', (tester) async {
      Future<int?> show(BuildContext context) => BottomDialog.show<int>(
        context: context,
        message: 'Which?',
        cancelText: 'Cancel',
        actions: const [
          BottomDialogActionItem(text: 'First', value: 1),
          BottomDialogActionItem(text: 'Delete', value: 2, isDestructive: true),
        ],
      );
      var answer = await open(tester, show);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(await answer, 2);
      answer = await open(tester, show);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(await answer, isNull);
    });

    testWidgets('IosConfirmationDialog answers yes or no', (tester) async {
      for (final (button, expected) in [('Yes', true), ('No', false)]) {
        final answer = await open(
          tester,
          (c) => IosConfirmationDialog.show(context: c, message: 'Sure?', confirmText: 'Yes', cancelText: 'No'),
        );
        await tester.tap(find.text(button));
        await tester.pumpAndSettle();
        expect(await answer, expected);
      }
    });

    testWidgets('the message dialogs close by themselves or run what they are given', (tester) async {
      await open(tester, (c) => showDialog(context: c, builder: (_) => const ErrorDialog(content: 'Oops')));
      await tester.tap(find.byType(TextButton));
      await tester.pumpAndSettle();
      expect(find.text('Oops'), findsNothing);

      await open(tester, (c) => showDialog(context: c, builder: (_) => const OneButtonDialog(title: 'T', content: 'One')));
      await tester.tap(find.byType(TextButton));
      await tester.pumpAndSettle();
      expect(find.text('One'), findsNothing);

      var right = 0;
      await open(
        tester,
        (c) => showDialog(
          context: c,
          builder: (_) => TwoButtonDialog(title: 'T', content: 'Two', onRightButtonPressed: () => right++),
        ),
      );
      await tester.tap(find.byType(TextButton).last);
      expect(right, 1);
      await tester.tap(find.byType(TextButton).first);
      await tester.pumpAndSettle();
      expect(find.text('Two'), findsNothing);
    });

    testWidgets('the loading sign says so to a screen reader', (tester) async {
      await tester.pumpWidget(_app(const LoadingDialog(), locale: const Locale('vi')));
      await tester.pump(const Duration(seconds: 1));
      expect(find.bySemanticsLabel('Đang tải'), findsOneWidget);
    });
  });

  group('pictures', () {
    testWidgets('an avatar shows its name and can be tapped', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _app(Center(child: Avatar(imageLoader: const ColoredBox(color: Colors.red), name: 'An', onPressed: () => taps++))),
      );
      await tester.tap(find.byType(Avatar));
      expect((taps, find.text('An').evaluate().length), (1, 1));
    });

    testWidgets('a remote picture is decoded for its box without being stretched', (tester) async {
      CachedNetworkImage image(double? width, double? height) =>
          ImageLoader.fromRemote('https://cdn.test/a.png', width: width, height: height) as CachedNetworkImage;
      (int?, int?) cache(CachedNetworkImage i) => (i.memCacheWidth, i.memCacheHeight);
      expect(cache(image(100, 40)), (200, null));
      expect(cache(image(40, 100)), (200, null));
      expect(cache(image(null, 40)), (null, 80));
      expect(cache(image(double.infinity, 40)), (null, null));
      expect(cache(image(null, null)), (null, null));
    });

    testWidgets("a stored picture's address is asked for once; without one the error shows", (tester) async {
      final media = _Media();
      di.registerSingleton<MediaRepository>(media);
      when(() => media.getImageUrl('a')).thenAnswer((_) async => '');
      when(() => media.getImageUrl('b')).thenThrow(Exception('no'));
      Widget image(String path) => _app(
        ImageLoader.fromS3Path(
          path,
          placeholder: (_, _) => const Text('wait'),
          errorWidget: (_, _, _) => const Text('broken'),
        ),
      );
      await tester.pumpWidget(image('a'));
      expect(find.text('wait'), findsOneWidget);
      await tester.pumpWidget(image('a'));
      await tester.pump();
      expect(find.text('broken'), findsOneWidget);
      verify(() => media.getImageUrl('a')).called(1);
    });
  });

  group('server-driven actions', () {
    late GoRouter router;
    late BuildContext context;

    Future<void> pump(WidgetTester tester) async {
      Widget page(String name) => Builder(builder: (c) {
        context = c;
        return Text(name);
      });
      router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => page('root')),
          GoRoute(path: '/home', builder: (_, _) => page('home')),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      await tester.pumpAndSettle();
    }

    testWidgets('open allowed pages, go back, and leave the rest alone', (tester) async {
      await pump(tester);
      Future<void> run(Object? action) async {
        SDUIActionHandler.handle(action, context);
        await tester.pumpAndSettle();
      }

      await run({'type': 'push', 'props': {'path': '/home'}});
      expect(find.text('home'), findsOneWidget);
      await run({'type': 'back'});
      expect(find.text('root'), findsOneWidget);
      await run({'type': 'navigate', 'props': {'path': '/debug-override'}});
      expect(find.text('root'), findsOneWidget);
      await run({'type': 'navigate', 'props': {'path': '/home'}});
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('wrong shapes from the server and unknown hosts do nothing', (tester) async {
      await pump(tester);
      for (final action in <Object?>[
        null,
        'text',
        {'type': 5},
        {'type': 'navigate', 'props': 'x'},
        {'type': 'navigate', 'props': {'path': 7}},
        {'type': 'toast', 'props': <String, dynamic>{}},
        {'type': 'url', 'props': {'url': 'https://evil.example/x'}},
        {'type': 'url', 'props': {'url': 'javascript:alert(1)'}},
      ]) {
        SDUIActionHandler.handle(action, context);
      }
      await tester.pumpAndSettle();
      expect(find.text('root'), findsOneWidget);
    });
  });

  group('calendar', () {
    Future<Future<DateTime?>> open(WidgetTester tester) async {
      _phone(tester);
      if (!di.isRegistered<LocalizedDateTimeUtils>()) di.registerSingleton(LocalizedDateTimeUtils());
      await tester.pumpWidget(_app(const Scaffold(), locale: const Locale('en')));
      final answer = CustomCalendarPicker.show(
        rootNavigatorKey.currentContext!,
        initialDateTime: DateTime(2026, 5, 10, 9, 30),
        firstDate: DateTime(2026, 3, 5),
        lastDate: DateTime(2026, 6, 20),
      );
      await tester.pumpAndSettle();
      return answer;
    }

    Future<void> confirm(WidgetTester tester) async {
      await tester.tap(find.text('Confirm').last);
      await tester.pumpAndSettle();
    }

    testWidgets('moves by month inside the range, and answers with day and time', (tester) async {
      final answer = await open(tester);
      await tester.tap(find.byIcon(CupertinoIcons.chevron_right));
      await tester.pump();
      await tester.tap(find.byIcon(CupertinoIcons.chevron_right)); // July is out of range
      await tester.pump();
      await tester.tap(find.text('21').first, warnIfMissed: false); // after the last day
      await tester.tap(find.text('18').first);
      await tester.pump();
      await tester.ensureVisible(find.byType(CupertinoPicker).first);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(CupertinoPicker).first, const Offset(0, -80));
      await tester.pumpAndSettle();
      await confirm(tester);
      final date = await answer;
      expect((date!.month, date.day), (6, 18));
      expect(date.hour, greaterThan(9));
    });

    testWidgets('the month wheels stop at months that have days to pick', (tester) async {
      final answer = await open(tester);
      await tester.tap(find.textContaining('2026').last);
      await tester.pumpAndSettle();
      final month = find.byType(CupertinoPicker).last;
      await tester.drag(month, const Offset(0, 600)); // up to January
      await tester.pumpAndSettle();
      await confirm(tester);
      await tester.tap(find.text('6').first);
      await tester.pump();
      await confirm(tester);
      expect(await answer, DateTime(2026, 3, 6, 9, 30));
    });
  });

  testWidgets('an attached file is listed with its size and can be removed', (tester) async {
    _phone(tester);
    di.registerSingleton<FileUtil>(FileUtil());
    final dir = Directory.systemTemp.createTempSync('attached');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/plan.pdf')..writeAsBytesSync(List.filled(2048, 0));
    final controller = AttachFileController();
    addTearDown(controller.dispose);
    final list = ValueNotifier<Widget?>(null);
    void show(Widget? widget) => list.value = widget;
    controller
      ..addAttachedFilesWidgetChangeListener(show)
      ..updateFiles([file]);
    await tester.pumpWidget(
      _app(Material(child: ValueListenableBuilder(valueListenable: list, builder: (_, w, _) => w ?? const Text('none')))),
    );
    expect(find.text('(2.0 KB)'), findsOneWidget);
    await tester.tap(find.text('PDF'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('none'), findsOneWidget);
    controller
      ..removeAttachedFilesWidgetChangeListener(show)
      ..clear();
  });

  testWidgets('files picked after the screen closed are dropped', (tester) async {
    final picked = Completer<List<File>>();
    final files = _Files();
    when(() => files.pickFiles(allowedExtensions: any(named: 'allowedExtensions'))).thenAnswer((_) => picked.future);
    final controller = AttachFileController();
    await tester.pumpWidget(_app(Material(child: AttachFileWidget(controller: controller, fileUtil: files))));
    await tester.tap(find.byType(IconButton));
    await tester.pumpWidget(const SizedBox());
    picked.complete([File('a.pdf')]);
    await tester.pump();
    expect(controller.value, isEmpty);
  });
}
