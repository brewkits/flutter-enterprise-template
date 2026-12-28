import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/app_bar/app_app_bars.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final bars = <String, PreferredSizeWidget Function()>{
    'Style 1: title and action': () => BaseAppBarStyles.style1(
      title: 'Orders',
      actionButtonText: 'New',
      onActionButtonPressed: () {},
    ),
    'Style 4: title with dropdown': () => BaseAppBarStyles.style4(title: 'Category', onTitlePressed: () {}),
    'Style 5: back': BaseAppBarStyles.style5,
    'Style 6: title': () => BaseAppBarStyles.style6(title: 'Simple title'),
    'Style 7: back and title': () => BaseAppBarStyles.style7(title: 'Page title'),
    'Style 8: back and action': () => BaseAppBarStyles.style8(actionButtonText: 'Save', onActionButtonPressed: () {}),
  };

  group('App bar golden tests', () {
    goldenTest(
      'every style, in both themes',
      fileName: 'app_bars',
      builder: () => GoldenTestGroup(
        columns: 2,
        children: [
          for (final MapEntry(key: name, value: bar) in bars.entries)
            for (final theme in [AppTheme.light, AppTheme.dark])
              GoldenTestScenario(
                name: '$name, ${theme.name}',
                child: SizedBox(
                  width: 360,
                  height: 80,
                  child: Theme(
                    data: theme.toAppThemeData().toThemeData(),
                    child: Scaffold(appBar: bar()),
                  ),
                ),
              ),
        ],
      ),
    );
  });
}
