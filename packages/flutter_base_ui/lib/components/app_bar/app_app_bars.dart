// common_widget/app_bar/app_app_bars.dart
import 'package:flutter/material.dart';
import 'package:flutter_base_core/l10n/localizations.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/components/app_bar/base_app_bar.dart';
import 'package:flutter_base_ui/components/button/app_buttons.dart';
import 'package:flutter_base_ui/components/button/base_button.dart';
import 'package:flutter_base_ui/components/search/base_search_view.dart';
import 'package:flutter_base_ui/components/search/base_search_view_controller.dart';
import 'package:flutter_base_ui/resources/icons.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';
import 'package:flutter_base_ui/utils/image_loader.dart';

/// Extension methods for BaseAppBar to provide specific app bar styles.
///
/// Available styles:
/// - [style1]: Title (String) + Action Button (String + Icon). Standard height.
/// - [style2]: Avatar/Name (String) + Action Button (String + Icon). Taller height.
/// - [style3]: Back Button + Search View (Widget). Standard height.
/// - [style4]: Title with Dropdown (String). Standard height.
/// - [style5]: Back Button only. Standard height.
/// - [style6]: Title only (Left). Standard height.
/// - [style7]: Back Button + Title (String). Standard height.
/// - [style8]: Back Button + Action Button (String + Icon). No Title. Standard height.
///
/// Button icons can be either:
/// - [iconPath]: SVG asset path (String) - **Priority**
/// - [icon]: Material IconData - Fallback
/// If both provided, iconPath takes priority.
extension BaseAppBarStyles on BaseAppBar {
  /// Style 1: Title (Left) + Button (Right). Standard height.
  ///
  /// User provides specific data and the factory builds the widgets.
  /// For button icon: provide either [actionButtonIconPath] (SVG) or [actionButtonIcon] (IconData).
  /// If both provided, [actionButtonIconPath] takes priority.
  static BaseAppBar style1({
    required String title,
    required String actionButtonText,
    required void Function() onActionButtonPressed,
    Key? key,
    String? actionButtonIconPath,
    IconData? actionButtonIcon,
  }) {
    return BaseAppBar(
      key: key,
      leading: null,
      centerTitle: false,
      title: Builder(
        builder: (context) => Text(
          title,
          style: textHeadingH1.copyWith(color: context.theme.textPrimaryTextColor),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      actions: [
        Builder(
          builder: (context) => Padding(
            padding: EdgeInsetsDirectional.only(end: 16.ws),
            child: SecondaryButton(
              text: actionButtonText,
              iconPath: actionButtonIconPath,
              icon: actionButtonIcon,
              onPressed: onActionButtonPressed,
              // An app bar gives its actions no width to fill.
              widthBehavior: ButtonWidthBehavior.content,
            ),
          ),
        ),
      ],
      backgroundColor: null,
      foregroundColor: null,
      elevation: 0,
      titleSpacing: 16.ws,
      preferredSize: const Size.fromHeight(kToolbarHeight),
    );
  }

  /// Style 2: Back Button (Left) + Avatar/Name (Center) + Button (Right). Taller height.
  ///
  /// User provides specific data and the factory builds the widgets.
  /// For button icon: provide either [actionButtonIconPath] (SVG) or [actionButtonIcon] (IconData).
  /// If both provided, [actionButtonIconPath] takes priority.
  static BaseAppBar style2({
    required String avatarUrl,
    required String name,
    required String actionButtonText,
    required void Function() onActionButtonPressed,
    Key? key,
    void Function()? onBackButtonPressed,
    String? actionButtonIconPath,
    IconData? actionButtonIcon,
  }) {
    const customHeight = 94;

    return BaseAppBar(
      key: key,
      leading: Builder(
        builder: (context) => Padding(
          padding: EdgeInsetsDirectional.only(
            start: 8.ws,
            top: 4.hs,
            bottom: 4.hs,
          ),
          child: SecondaryIconButton(
            iconPath: AppIcons.back,
            size: 48.rs,
            iconSize: Size(15.ws, 12.hs),
            semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed:
                onBackButtonPressed ??
                () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }
                },
          ),
        ),
      ),
      title: null,
      centerTitle: false,
      actions: [
        Builder(
          builder: (context) => Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: EdgeInsetsDirectional.only(end: 16.ws, top: 8.hs),
              child: SecondaryButton(
                text: actionButtonText,
                iconPath: actionButtonIconPath,
                icon: actionButtonIcon,
                onPressed: onActionButtonPressed,
                widthBehavior: ButtonWidthBehavior.content,
              ),
            ),
          ),
        ),
      ],
      flexibleSpace: SafeArea(
        child: Builder(
          builder: (context) => Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 8.hs,
                child: ClipOval(
                  child: ImageLoader.fromRemote(
                    avatarUrl,
                    width: 40.rs,
                    height: 40.rs,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              Positioned(
                top: 8.hs + 40.rs + 8.hs,
                child: Text(
                  name,
                  style: textContentBody.copyWith(color: context.theme.textPrimaryTextColor),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
      backgroundColor: null,
      foregroundColor: null,
      elevation: 0,
      titleSpacing: NavigationToolbar.kMiddleSpacing,
      preferredSize: Size.fromHeight(customHeight.hs),
    );
  }

  /// Style 3: Back Button (Left) + Search View (Fill). Standard height.
  ///
  /// This style accepts a searchView Widget directly as it's a complex widget.
  static BaseAppBar style3({
    required Widget searchView,
    Key? key,
    void Function()? onBackButtonPressed,
  }) {
    return BaseAppBar(
      key: key,
      leading: Builder(
        builder: (context) => Padding(
          padding: EdgeInsetsDirectional.only(
            start: 8.ws,
            top: 4.hs,
            bottom: 4.hs,
          ),
          child: SecondaryIconButton(
            iconPath: AppIcons.back,
            size: 48.rs,
            iconSize: Size(15.ws, 12.hs),
            semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed:
                onBackButtonPressed ??
                () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }
                },
          ),
        ),
      ),
      centerTitle: false,
      title: searchView,
      actions: const [],
      backgroundColor: null,
      foregroundColor: null,
      elevation: 0,
      titleSpacing: NavigationToolbar.kMiddleSpacing,
      preferredSize: const Size.fromHeight(kToolbarHeight),
    );
  }

  /// Style 4: Title with Dropdown (Left). Standard height.
  ///
  /// User provides specific data and the factory builds the widgets.
  static BaseAppBar style4({
    required String title,
    Key? key,
    void Function()? onTitlePressed,
  }) {
    return BaseAppBar(
      key: key,
      leading: null,
      centerTitle: false,
      title: Builder(
        builder: (context) => InkWell(
          onTap: onTitlePressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    title,
                    style: textHeadingH1.copyWith(color: context.theme.textPrimaryTextColor),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(width: 8.ws),
                Icon(
                  Icons.keyboard_arrow_down,
                  color: context.theme.textPrimaryTextColor,
                  size: 24.rs,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: const [],
      backgroundColor: null,
      foregroundColor: null,
      elevation: 0,
      titleSpacing: 16.ws,
      preferredSize: const Size.fromHeight(kToolbarHeight),
    );
  }

  /// Style 5: Back Button only. Standard height.
  static BaseAppBar style5({Key? key, void Function()? onBackButtonPressed}) {
    return BaseAppBar(
      key: key,
      leading: Builder(
        builder: (context) => Padding(
          padding: EdgeInsetsDirectional.only(
            start: 8.ws,
            top: 4.hs,
            bottom: 4.hs,
          ),
          child: SecondaryIconButton(
            iconPath: AppIcons.back,
            size: 48.rs,
            iconSize: Size(15.ws, 12.hs),
            semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed:
                onBackButtonPressed ??
                () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }
                },
          ),
        ),
      ),
      centerTitle: false,
      title: null,
      actions: const [],
      backgroundColor: null,
      foregroundColor: null,
      elevation: 0,
      titleSpacing: NavigationToolbar.kMiddleSpacing,
      preferredSize: const Size.fromHeight(kToolbarHeight),
    );
  }

  /// Style 6: Title only (Left). Standard height.
  ///
  /// Simple app bar with just a title on the left, no buttons.
  static BaseAppBar style6({required String title, Key? key}) {
    return BaseAppBar(
      key: key,
      leading: null,
      centerTitle: false,
      title: Builder(
        builder: (context) => Text(
          title,
          style: textHeadingH1.copyWith(color: context.theme.textPrimaryTextColor),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      actions: const [],
      backgroundColor: null,
      foregroundColor: null,
      elevation: 0,
      titleSpacing: 16.ws,
      preferredSize: const Size.fromHeight(kToolbarHeight),
    );
  }

  /// Style 7: Back Button (Left) + Title (Left). Standard height.
  ///
  /// User provides specific data and the factory builds the widgets.
  static BaseAppBar style7({
    required String title,
    Key? key,
    void Function()? onBackButtonPressed,
  }) {
    return BaseAppBar(
      key: key,
      leading: Builder(
        builder: (context) => Padding(
          padding: EdgeInsetsDirectional.only(
            start: 8.ws,
            top: 4.hs,
            bottom: 4.hs,
          ),
          child: SecondaryIconButton(
            iconPath: AppIcons.back,
            size: 48.rs,
            iconSize: Size(15.ws, 12.hs),
            semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed:
                onBackButtonPressed ??
                () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }
                },
          ),
        ),
      ),
      centerTitle: false,
      title: Builder(
        builder: (context) => Text(
          title,
          style: textHeadingH1.copyWith(color: context.theme.textPrimaryTextColor),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      actions: const [],
      backgroundColor: null,
      foregroundColor: null,
      elevation: 0,
      titleSpacing: NavigationToolbar.kMiddleSpacing,
      preferredSize: const Size.fromHeight(kToolbarHeight),
    );
  }

  /// Style 8: Back Button (Left) + Action Button (Right). No Title. Standard height.
  ///
  /// User provides specific data and the factory builds the widgets.
  /// For button icon: provide either [actionButtonIconPath] (SVG) or [actionButtonIcon] (IconData).
  /// If both provided, [actionButtonIconPath] takes priority.
  static BaseAppBar style8({
    required String actionButtonText,
    required void Function() onActionButtonPressed,
    Key? key,
    void Function()? onBackButtonPressed,
    String? actionButtonIconPath,
    IconData? actionButtonIcon,
  }) {
    return BaseAppBar(
      key: key,
      leading: Builder(
        builder: (context) => Padding(
          padding: EdgeInsetsDirectional.only(
            start: 8.ws,
            top: 4.hs,
            bottom: 4.hs,
          ),
          child: SecondaryIconButton(
            iconPath: AppIcons.back,
            size: 48.rs,
            iconSize: Size(15.ws, 12.hs),
            semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed:
                onBackButtonPressed ??
                () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }
                },
          ),
        ),
      ),
      centerTitle: false,
      title: null,
      actions: [
        Padding(
          padding: EdgeInsetsDirectional.only(end: 16.ws),
          child: SecondaryButton(
            text: actionButtonText,
            iconPath: actionButtonIconPath,
            icon: actionButtonIcon,
            onPressed: onActionButtonPressed,
            widthBehavior: ButtonWidthBehavior.content,
          ),
        ),
      ],
      backgroundColor: null,
      foregroundColor: null,
      elevation: 0,
      titleSpacing: NavigationToolbar.kMiddleSpacing,
      preferredSize: const Size.fromHeight(kToolbarHeight),
    );
  }
}

/// Back button, and an archive button for the item with [itemId] when all
/// three of its parameters are given.
class ArchiveAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const ArchiveAppBar({
    super.key,
    this.onBackButtonPressed,
    this.onArchiveButtonPressed,
    this.isArchivedNotifier,
    this.itemId,
    this.archiveButtonIcon,
    this.actionButtonHeight = BaseButton.kDefaultButtonHeight,
  });
  final VoidCallback? onBackButtonPressed;
  final void Function(int)? onArchiveButtonPressed;
  final ValueNotifier<bool?>? isArchivedNotifier;
  final int? itemId;
  final String? archiveButtonIcon;
  final double actionButtonHeight;

  // Calculate the specific height needed for this style
  static const double _preferredHeight = 60; // Keep consistent with BaseAppBar

  @override
  Widget build(BuildContext context) {
    return BaseAppBar(
      leading: Builder(
        builder: (context) => Padding(
          padding: EdgeInsetsDirectional.only(
            start: 8.ws,
            top: 4.hs,
            bottom: 4.hs,
          ),
          child: SecondaryIconButton(
            iconPath: AppIcons.back,
            size: 48.rs,
            iconSize: Size(15.ws, 12.hs),
            semanticLabel: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed:
                onBackButtonPressed ??
                () {
                  if (Navigator.of(context).canPop()) {
                    Navigator.of(context).pop();
                  }
                },
          ),
        ),
      ),
      centerTitle: false,
      title: null,
      actions:
          isArchivedNotifier != null &&
              onArchiveButtonPressed != null &&
              itemId != null
          ? [
              ValueListenableBuilder<bool?>(
                valueListenable: isArchivedNotifier!,
                builder: (context, isArchived, child) {
                  if (isArchived == null) return const SizedBox.shrink();

                  final language = AppLocalizations.of(context)!;
                  final buttonText = isArchived
                      ? language.unarchive_message
                      : language.archive_message;

                  return Padding(
                    padding: EdgeInsetsDirectional.only(
                      end: 16.ws,
                      top: 8.hs,
                      bottom: 8.hs,
                    ),
                    child: SizedBox(
                      height: actionButtonHeight,
                      child: ElevatedButton(
                        onPressed: () =>
                            onArchiveButtonPressed!(itemId!),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          elevation: 0,
                          shadowColor: Colors.transparent,
                          padding: EdgeInsets.symmetric(
                            horizontal: 12.ws,
                            vertical: 10.hs,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: 8.borderRadius,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ImageLoader.fromSvg(
                              archiveButtonIcon ??
                                  (isArchived
                                      ? AppIcons.unarchive
                                      : AppIcons.archive),
                              width: 20.ws,
                              height: 20.hs,
                              color: context.theme.primaryColor,
                            ),
                            SizedBox(width: 8.ws),
                            Text(
                              buttonText,
                              style: textContentBody.primaryColor,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ]
          : [],
      backgroundColor: null,
      foregroundColor: null,
      elevation: 0,
      titleSpacing: NavigationToolbar.kMiddleSpacing,
      preferredSize: const Size.fromHeight(_preferredHeight),
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(_preferredHeight); // Use the calculated taller height
}

/// SearchAppBar widget: Title + Search View with expand/collapse.
///
/// Behavior:
/// - Default: Shows title text (left) + compact search button (right)
/// - On search tap: Search expands, title becomes back button
/// - On back tap: Triggers onBackPressed callback for custom logic
class SearchAppBar extends StatefulWidget implements PreferredSizeWidget {
  const SearchAppBar({
    required this.title,
    required this.onSearchChanged,
    super.key,
    this.onBackPressed,
    this.debounceDuration = const Duration(milliseconds: 350),
    this.hintText,
    this.initialValue,
    this.searchViewHeight = 40.0,
    this.searchViewExpandedWidth,
    this.controller,
    this.focusNode,
  });
  final String title;
  final void Function(String) onSearchChanged;
  final void Function()? onBackPressed;
  final Duration debounceDuration;
  final String? hintText;
  final String? initialValue;
  final double searchViewHeight;
  final double? searchViewExpandedWidth;
  final TextEditingController? controller;
  final FocusNode? focusNode;

  @override
  State<SearchAppBar> createState() => _SearchAppBarState();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class _SearchAppBarState extends State<SearchAppBar> {
  late final BaseSearchViewController _viewController;
  late final GlobalKey _searchViewKey;
  bool _isSearchExpanded = false;

  @override
  void initState() {
    super.initState();
    _viewController = BaseSearchViewController();
    _searchViewKey = GlobalKey();
    _viewController.addListener(_onExpandedChanged);
  }

  @override
  void dispose() {
    _viewController.removeListener(_onExpandedChanged);
    _viewController.dispose();
    super.dispose();
  }

  void _onExpandedChanged() {
    if (_isSearchExpanded != _viewController.isExpanded) {
      setState(() {
        _isSearchExpanded = _viewController.isExpanded;
      });
    }
  }

  void _onSearchTap() {
    _viewController.expand();
  }

  void _onBackTap() {
    widget.onBackPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final searchViewWidget = BaseSearchView(
      key: _searchViewKey,
      onSearchChanged: widget.onSearchChanged,
      debounceDuration: widget.debounceDuration,
      hintText: widget.hintText,
      initialValue: widget.initialValue,
      height: widget.searchViewHeight,
      expandedWidth: widget.searchViewExpandedWidth,
      textController: widget.controller,
      viewController: _viewController,
      onTap: _onSearchTap,
      focusNode: widget.focusNode,
    );

    if (_isSearchExpanded) {
      // Expanded state: Back button + full-width search using BaseAppBarStyles.style3
      return BaseAppBarStyles.style3(
        onBackButtonPressed: _onBackTap,
        searchView: searchViewWidget,
      );
    } else {
      // Collapsed state: Title + compact search button
      return AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: context.theme.backgroundPrimaryBackgroundColor,
        elevation: 0,
        titleSpacing: 16.ws,
        title: Row(
          children: [
            Expanded(
              child: Text(
                widget.title,
                style: textHeadingH1.copyWith(color: context.theme.textPrimaryTextColor),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            SizedBox(width: 16.ws),
            searchViewWidget,
          ],
        ),
      );
    }
  }
}
