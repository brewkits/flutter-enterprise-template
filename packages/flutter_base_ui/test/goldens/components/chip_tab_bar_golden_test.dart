import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/tab/app_chip_tab_bars.dart';
import 'package:flutter_base_ui/components/tab/chip_tab_item.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final tabs = [
    const ChipTabItem(label: 'All'),
    const ChipTabItem(label: 'Active'),
    const ChipTabItem(label: 'Completed'),
    const ChipTabItem(label: 'Cancelled'),
  ];

  group('ChipTabBar Golden Tests', () {
    goldenTest(
      'renders correctly across variants and themes',
      fileName: 'chip_tab_bar',
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Fixed - No selection',
            child: FixedChipTabBar(
              items: tabs,
              selectedIndex: null,
              onTap: (_, __) {},
            ),
          ),
          GoldenTestScenario(
            name: 'Fixed - First selected',
            child: FixedChipTabBar(
              items: tabs,
              selectedIndex: 0,
              onTap: (_, __) {},
            ),
          ),
          GoldenTestScenario(
            name: 'Scrollable - Second selected',
            child: ScrollableChipTabBar(
              items: tabs,
              selectedIndex: 1,
              onTap: (_, __) {},
            ),
          ),
          GoldenTestScenario(
            name: 'Dark - First selected',
            child: Theme(
              data: ThemeData.dark(),
              child: FixedChipTabBar(
                items: tabs,
                selectedIndex: 0,
                onTap: (_, __) {},
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'RTL - Fixed',
            child: Directionality(
              textDirection: TextDirection.rtl,
              child: FixedChipTabBar(
                items: const [
                  ChipTabItem(label: 'الكل'),
                  ChipTabItem(label: 'نشط'),
                  ChipTabItem(label: 'مكتمل'),
                ],
                selectedIndex: 0,
                onTap: (_, __) {},
              ),
            ),
          ),
        ],
      ),
    );
  });
}
