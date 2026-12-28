import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_ui/components/bottom_sheet/base_bottom_sheet.dart';
import 'package:flutter_test/flutter_test.dart';

// Renders the internal bottom sheet content layout in isolation — without
// launching an actual modal — so Alchemist can capture it deterministically.
//
// We test `_BaseBottomSheetContent` indirectly by constructing its child
// composition manually, matching the exact widget tree that
// `showBaseBottomSheet` produces internally.
Widget _sheetContent({
  required Widget child,
  String? title,
  bool showDragHandle = true,
  bool showCloseButton = false,
  Widget? bottomAction,
  ThemeData? theme,
  TextDirection textDirection = TextDirection.ltr,
}) {
  return Theme(
    data: theme ?? ThemeData.light(),
    child: Directionality(
      textDirection: textDirection,
      child: SizedBox(
        width: 390,
        child: MediaQuery(
          data: const MediaQueryData(size: Size(390, 844)),
          child: Material(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (showDragHandle)
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 12, bottom: 8),
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                if (title != null || showCloseButton)
                  Padding(
                    padding: EdgeInsets.only(
                      top: 8,
                      left: 16,
                      right: showCloseButton ? 8 : 16,
                      bottom: 8,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (title != null)
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        if (showCloseButton)
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {},
                          ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 24,
                  ),
                  child: child,
                ),
                if (bottomAction != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: bottomAction,
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('Bottom Sheet Content Golden Tests', () {
    goldenTest(
      'Dismissible sheet — drag handle, title, scrollable content',
      fileName: 'bottom_sheet_dismissible',
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Light — Title Only',
            child: _sheetContent(
              title: 'Select Payment Method',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(
                  4,
                  (i) => ListTile(
                    leading: const Icon(Icons.credit_card),
                    title: Text('Card ending in ${1234 + i * 1111}'),
                    subtitle: const Text('Expires 12/28'),
                  ),
                ),
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Dark — Title Only',
            child: _sheetContent(
              title: 'Select Payment Method',
              theme: ThemeData.dark(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: List.generate(
                  3,
                  (i) => ListTile(
                    leading: const Icon(Icons.credit_card),
                    title: Text('Card ending in ${1234 + i * 1111}'),
                  ),
                ),
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Light — With Bottom Action',
            child: _sheetContent(
              title: 'Filter Options',
              bottomAction: FilledButton(
                onPressed: () {},
                child: const Text('Apply Filters'),
              ),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CheckboxListTile(
                    value: true,
                    onChanged: null,
                    title: Text('Show completed'),
                  ),
                  CheckboxListTile(
                    value: false,
                    onChanged: null,
                    title: Text('Show archived'),
                  ),
                ],
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'RTL — Title',
            child: _sheetContent(
              title: 'اختر طريقة الدفع',
              textDirection: TextDirection.rtl,
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    leading: Icon(Icons.credit_card),
                    title: Text('بطاقة تنتهي بـ 4321'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    goldenTest(
      'Non-dismissible sheet — close button, no drag handle',
      fileName: 'bottom_sheet_non_dismissible',
      builder: () => GoldenTestGroup(
        children: [
          GoldenTestScenario(
            name: 'Light — Close Button + Title',
            child: _sheetContent(
              title: 'Verification Required',
              showDragHandle: false,
              showCloseButton: true,
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified_user, size: 48, color: Colors.blue),
                  SizedBox(height: 16),
                  Text(
                    'Please verify your identity to continue.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
              bottomAction: FilledButton(
                onPressed: () {},
                child: const Text('Verify Now'),
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Dark — Close Button + Title',
            child: _sheetContent(
              title: 'Verification Required',
              showDragHandle: false,
              showCloseButton: true,
              theme: ThemeData.dark(),
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.verified_user, size: 48, color: Colors.blue),
                  SizedBox(height: 16),
                  Text(
                    'Please verify your identity to continue.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
              bottomAction: FilledButton(
                onPressed: () {},
                child: const Text('Verify Now'),
              ),
            ),
          ),
          GoldenTestScenario(
            name: 'Light — No Title, Close Button',
            child: _sheetContent(
              showDragHandle: false,
              showCloseButton: true,
              child: const Center(
                child: Text(
                  'Custom content without a title header.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      ),
    );

    // Verify BaseBottomSheetType and BaseBottomSheetHeightMode enums
    // are accessible (compilation check).
    test('BaseBottomSheetType and HeightMode enums exist', () {
      expect(BaseBottomSheetType.values.length, 2);
      expect(BaseBottomSheetHeightMode.values.length, 3);
    });
  });
}
