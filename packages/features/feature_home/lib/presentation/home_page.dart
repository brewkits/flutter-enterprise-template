import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:feature_home/domain/models/home_model.dart';
import 'package:feature_home/presentation/home_cubit.dart';
import 'package:feature_home/presentation/home_shortcut.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/app/core_context.dart';
import 'package:flutter_base_core/di/di.dart';
import 'package:flutter_base_core/network/ota/module_registry_service.dart';
import 'package:flutter_base_core/presentation/sdui/sdui_builder.dart';
import 'package:flutter_base_core/error/error_message.dart';
import 'package:flutter_base_ui/components/error_widget.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_base_ui/utils/base/base_page_state.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

class HomePage extends StatefulWidget {
  const HomePage({required this.cubit, super.key});
  final HomeCubit cubit;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends BasePageState<HomePage, HomeModel, HomeCubit> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      cubit.fetchHomeData();
    });
  }

  @override
  HomeCubit provideCubit() => widget.cubit;

  @override
  Widget buildContentState(BuildContext context, DataState<HomeModel> state) {
    // context.theme is the single source for all design tokens — never use
    // Theme.of(context).primaryColor for custom tokens; that bypasses the
    // design system and makes future Design System changes inconsistent.
    final theme = context.theme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          environment.appName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            onPressed: cubit.openSettings,
            tooltip: language.settings,
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: cubit.refresh,
        child: state.maybeWhen(
          loading: () => _buildSkeleton(context, theme),
          success: (data) => _buildContent(context, theme, data),
          // A failed load used to fall through to the skeleton and stay there
          // with no way out. Show the error with a retry button instead; the
          // scroll view keeps pull-to-refresh working.
          error: (error) =>
              _buildError(context, theme, resolveLocalizedMessage(error)),
          orElse: () => _buildSkeleton(context, theme),
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, AppThemeData theme, HomeModel data) {
    return _Centered(
      child: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(
            child: RepaintBoundary(child: SduiBuilder(configKey: 'home_banner')),
          ),
          SliverToBoxAdapter(
            child: OtaModuleWrapper(
              moduleName: 'home_promo_slot',
              registry: di.get<IModuleRegistryService>(),
            ),
          ),
          SliverToBoxAdapter(child: _buildWelcomeCard(context, theme, data)),
          ..._buildShortcuts(context, theme),
          const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
        ],
      ),
    );
  }

  /// The greeting failed to load, but the shortcuts below it are local
  /// pages (some work offline): keep them reachable under the
  /// error instead of hiding the whole home screen behind it.
  Widget _buildError(BuildContext context, AppThemeData theme, String message) {
    return _Centered(
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: ErrorViewWidget(
                key: const Key('home_error_view'),
                message: message,
                onRetry: cubit.fetchHomeData,
              ),
            ),
          ),
          ..._buildShortcuts(context, theme),
          const SliverPadding(padding: EdgeInsets.only(bottom: 24)),
        ],
      ),
    );
  }

  /// The app's shortcuts (see [HomeShortcuts]) under a header, or nothing
  /// when the app added none.
  List<Widget> _buildShortcuts(BuildContext context, AppThemeData theme) {
    final items = _shortcutItems(context);
    if (items.isEmpty) return const [];
    return [
      SliverToBoxAdapter(child: _buildSectionHeader(theme)),
      _buildShortcutGrid(context, theme, items),
    ];
  }

  /// The shortcuts as cards: one column on a phone, two or three on a
  /// tablet or desktop.
  Widget _buildShortcutGrid(BuildContext context, AppThemeData theme, List<_ShortcutItem> items) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid.builder(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 420,
          mainAxisExtent: 96,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
        ),
        itemCount: items.length,
        itemBuilder: (context, index) =>
            _buildShortcutCard(context, items[index], theme, index),
      ),
    );
  }

  /// The error is shown in the page itself (see [_buildError]), so skip the
  /// extra error toast the base page would show.
  @override
  void handleErrorState(ErrorMessage error) {}

  Widget _buildSkeleton(BuildContext context, AppThemeData theme) {
    // A simple mock skeleton. Real implementation would use shimmer package.
    final block = theme.utilityUiBorderColor.withValues(alpha: 0.5);
    return _Centered(
      child: CustomScrollView(
        physics: const NeverScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                height: 120,
                decoration: BoxDecoration(
                  color: block,
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 36, 16, 0),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 420,
                mainAxisExtent: 96,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemCount: 6,
              itemBuilder: (context, index) => Container(
                decoration: BoxDecoration(
                  color: block,
                  borderRadius: BorderRadius.circular(theme.radiusXL),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<_ShortcutItem> _shortcutItems(BuildContext context) => [
    if (di.isRegistered<HomeShortcuts>())
      for (final shortcut in di.get<HomeShortcuts>().items)
        _ShortcutItem(
          title: shortcut.title(context),
          subtitle: shortcut.subtitle(context),
          icon: shortcut.icon,
          color: shortcut.color,
          route: shortcut.route,
        ),
  ];

  void _handleItemTap(_ShortcutItem item) => cubit.openRoute(item.route);

  Widget _buildWelcomeCard(BuildContext context, AppThemeData theme, HomeModel data) {
    final onBrand = theme.onPrimaryColor;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(theme.spacingL),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [theme.primaryColor, theme.primaryHoverColor],
            begin: AlignmentDirectional.topStart,
            end: AlignmentDirectional.bottomEnd,
          ),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: onBrand.withValues(alpha: 0.18),
              child: Icon(Icons.waving_hand_outlined, color: onBrand),
            ),
            SizedBox(width: theme.spacingM),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.greeting,
                    style: text.titleLarge?.copyWith(color: onBrand),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    language.homeGreetingSubtitle,
                    style: text.bodyMedium?.copyWith(
                      color: onBrand,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _Pill(
                    icon: Icons.notifications_none,
                    label: language.homeUnreadNotifications(
                      data.unreadNotificationsCount,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(AppThemeData theme) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 28, 16, 12),
      child: Text(
        language.homeShortcutsTitle,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
          fontSize: 12,
          color: theme.textTertiaryColor,
        ),
      ),
    );
  }

  /// Accent colours for shortcuts that don't bring their own.
  static const List<Color> _accents = [
    Color(0xFF1F7AF1),
    Color(0xFF7C3AED),
    Color(0xFF0E9F6E),
    Color(0xFFD97706),
    Color(0xFFE11D48),
    Color(0xFF0891B2),
  ];

  Widget _buildShortcutCard(
    BuildContext context,
    _ShortcutItem item,
    AppThemeData theme,
    int index,
  ) {
    final accent = item.color ?? _accents[index % _accents.length];
    final text = Theme.of(context).textTheme;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _handleItemTap(item),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(theme.radiusL),
                ),
                child: Icon(item.icon, color: accent, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title,
                      style: text.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      item.subtitle,
                      style: text.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 20, color: theme.textTertiaryColor),
            ],
          ),
        ),
      ),
    );
  }
}

/// Keeps the page to a readable width on a tablet or desktop.
class _Centered extends StatelessWidget {
  const _Centered({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 1120),
      child: child,
    ),
  );
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final onBrand = context.theme.onPrimaryColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        // Away from the text's colour: towards it, the text is hard to read.
        color: (onBrand.computeLuminance() > 0.5 ? Colors.black : Colors.white).withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: onBrand),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(color: onBrand),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Private data types ──────────────────────────────────────────────────────

/// A shortcut the app added through `AppExtensions.homeShortcuts`.
class _ShortcutItem {
  const _ShortcutItem({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
    this.color,
  });
  final String title;
  final String subtitle;
  final IconData icon;
  final Color? color;
  final String route;
}
