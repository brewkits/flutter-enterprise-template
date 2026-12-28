import 'package:feature_pos/domain/models.dart';
import 'package:feature_pos/l10n/quay_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<QuayLocalizations> stringsFor(WidgetTester tester, Locale locale, {bool delegate = true}) async {
    late QuayLocalizations s;
    await tester.pumpWidget(
      MaterialApp(
        locale: locale,
        supportedLocales: const [Locale('en'), Locale('vi'), Locale('ja'), Locale('fr')],
        localizationsDelegates: [
          if (delegate) QuayLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: Builder(
          builder: (context) {
            s = QuayStrings.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    return s;
  }

  testWidgets('Japanese is translated, not English', (tester) async {
    final s = await stringsFor(tester, const Locale('ja'));
    expect(s.closeShift, 'シフト締め');
    expect(s.stallName(const Stall(id: 'stall_a', name: 'A')), '売り場 A');
    expect(s.status(OrderStatus.soldOut), '売り切れ、請求なし');
  });

  testWidgets('plurals follow the language', (tester) async {
    final en = await stringsFor(tester, const Locale('en'));
    expect(en.itemCount(1), '1 item');
    expect(en.itemCount(3), '3 items');
    expect(en.stockLeft(0), 'Sold out');
    final vi = await stringsFor(tester, const Locale('vi'));
    expect(vi.itemCount(3), '3 món');
  });

  testWidgets('without the delegate, or in another language, it still answers', (tester) async {
    expect((await stringsFor(tester, const Locale('vi'), delegate: false)).sellTitle, 'Bán hàng');
    expect((await stringsFor(tester, const Locale('fr'), delegate: false)).sellTitle, 'Sell');
  });
}
