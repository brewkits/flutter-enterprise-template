import 'package:core_bloc_base/presentation/base_state.dart';
import 'package:feature_partner_demo/domain/models/partner_demo_data.dart';
import 'package:feature_partner_demo/presentation/partner_demo_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/utils/extension/size_extension.dart';
import 'package:flutter_base_ui/components/primary_button.dart';
import 'package:flutter_base_ui/theme/app_theme_data.dart';
import 'package:flutter_base_ui/theme/text_theme.dart';
import 'package:flutter_base_ui/utils/base/base_page_state.dart';
import 'package:flutter_base_ui/utils/extension/context_extension.dart';

class PartnerDemoPage extends StatefulWidget {
  const PartnerDemoPage({required this.cubit, super.key});
  final PartnerDemoCubit cubit;

  @override
  State<PartnerDemoPage> createState() => _PartnerDemoPageState();
}

class _PartnerDemoPageState
    extends BasePageState<PartnerDemoPage, PartnerDemoData, PartnerDemoCubit> {
  @override
  PartnerDemoCubit provideCubit() => widget.cubit;

  @override
  Widget buildContentState(
    BuildContext context,
    DataState<PartnerDemoData> state,
  ) {
    final theme = context.theme;

    return Scaffold(
      backgroundColor: theme.backgroundAllGreyBackgroundColor,
      appBar: AppBar(
        title: Text(
          'Partner Demo',
          style: textHeadingH3.copyWith(color: theme.textPrimaryTextColor),
        ),
        backgroundColor: theme.backgroundPrimaryBackgroundColor,
        elevation: 0,
        iconTheme: IconThemeData(color: theme.textPrimaryTextColor),
      ),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.all(theme.spacingM),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                _ArchitectureBadges(theme: theme),
                SizedBox(height: theme.spacingM),
                _ApiDemoCard(
                  theme: theme,
                  state: state,
                  onRunDemo: cubit.fetchDemoData,
                ),
                SizedBox(height: theme.spacingM),
                _ArchitectureNote(theme: theme),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Architecture Badges ──────────────────────────────────────────────────────

class _ArchitectureBadges extends StatelessWidget {
  const _ArchitectureBadges({required this.theme});

  final AppThemeData theme;

  static const List<(String, IconData)> _badges = <(String, IconData)>[
    ('HMAC Signing', Icons.lock_outline),
    ('Perf Trace', Icons.speed),
    ('DI (injectable)', Icons.hub_outlined),
    ('Clean Arch', Icons.layers_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.theme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _badges
          .map(
            (b) => Chip(
              avatar: Icon(b.$2, size: 16, color: t.primaryColor),
              label: Text(b.$1, style: textContentSmall),
              backgroundColor: t.backgroundPrimaryBackgroundColor,
              side: BorderSide(color: t.utilityUiBorderColor),
            ),
          )
          .toList(),
    );
  }
}

// ── API Demo Card ────────────────────────────────────────────────────────────

class _ApiDemoCard extends StatelessWidget {
  const _ApiDemoCard({
    required this.theme,
    required this.state,
    required this.onRunDemo,
  });

  final AppThemeData theme;
  final DataState<PartnerDemoData> state;
  final VoidCallback onRunDemo;

  @override
  Widget build(BuildContext context) {
    final t = context.theme;

    return Card(
      elevation: 2,
      color: t.backgroundPrimaryBackgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(t.radiusL),
      ),
      child: Padding(
        padding: EdgeInsets.all(t.spacingM),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('External API Demo', style: textHeadingH3),
            SizedBox(height: 4.hs),
            Text(
              'GET /partner/todos/1 · partner host, no auth, no envelope',
              style: textContentSmall.copyWith(color: t.textTertiaryColor),
            ),
            SizedBox(height: t.spacingM),
            _buildResult(context, t),
            SizedBox(height: t.spacingM),
            PrimaryButton(
              title: state.maybeWhen(loading: () => true, orElse: () => false)
                  ? 'Running…'
                  : 'Run API + Performance Trace',
              onPressed:
                  state.maybeWhen(loading: () => true, orElse: () => false)
                  ? null
                  : onRunDemo,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResult(BuildContext context, AppThemeData t) {
    return state.when(
      initial: () => Text(
        'Tap to run a traced API call via IRestClient.',
        style: textContentCaption.copyWith(color: t.textTertiaryColor),
      ),
      loading: () => const Center(child: CircularProgressIndicator()),
      success: (data) => _ResultSuccess(data: data, theme: t),
      error: (err) => _ResultError(message: err.message, theme: t),
      empty: () => const SizedBox.shrink(),
    );
  }
}

class _ResultSuccess extends StatelessWidget {
  const _ResultSuccess({required this.data, required this.theme});
  final PartnerDemoData data;
  final AppThemeData theme;

  @override
  Widget build(BuildContext context) {
    final t = context.theme;
    return Container(
      padding: EdgeInsets.all(t.spacingS),
      decoration: BoxDecoration(
        color: t.severityPositiveColorBackgroundColor,
        borderRadius: BorderRadius.circular(t.radiusS),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.check_circle_outline,
                size: 16,
                color: t.severityPositiveColor,
              ),
              SizedBox(width: 6.ws),
              Text(
                'HTTP ${data.statusCode} · ${data.elapsedMs} ms',
                style: textContentSmall.copyWith(
                  color: t.severityPositiveColor,
                ),
              ),
            ],
          ),
          SizedBox(height: 4.hs),
          Text(
            '"${data.title}"',
            style: textContentCaption.copyWith(color: t.textPrimaryTextColor),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          SizedBox(height: 2.hs),
          Text(
            'completed: ${data.completed}',
            style: textContentSmall.copyWith(color: t.textTertiaryColor),
          ),
        ],
      ),
    );
  }
}

class _ResultError extends StatelessWidget {
  const _ResultError({required this.message, required this.theme});
  final String message;
  final AppThemeData theme;

  @override
  Widget build(BuildContext context) {
    final t = context.theme;
    return Container(
      padding: EdgeInsets.all(t.spacingS),
      decoration: BoxDecoration(
        color: t.severityNegativeColorSelectedColor,
        borderRadius: BorderRadius.circular(t.radiusS),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 16, color: t.severityNegativeColor),
          SizedBox(width: 6.ws),
          Expanded(
            child: Text(
              message,
              style: textContentSmall.copyWith(color: t.severityNegativeColor),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Architecture Note ────────────────────────────────────────────────────────

class _ArchitectureNote extends StatelessWidget {
  const _ArchitectureNote({required this.theme});
  final AppThemeData theme;

  @override
  Widget build(BuildContext context) {
    final t = context.theme;
    return Container(
      padding: EdgeInsets.all(t.spacingM),
      decoration: BoxDecoration(
        color: t.backgroundPrimarySurfaceColor,
        borderRadius: BorderRadius.circular(t.radiusL),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('How this module works', style: textContentBodyEmphasized),
          SizedBox(height: 8.hs),
          ..._notes(t).map(
            (n) => Padding(
              padding: EdgeInsets.only(bottom: 4.hs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(n.$2, size: 14, color: t.primaryColor),
                  SizedBox(width: 8.ws),
                  Expanded(
                    child: Text(n.$1, style: textContentCaption),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<(String, IconData)> _notes(AppThemeData t) => [
    (
      'PartnerDemoCubit injects IRestClient & IPerformanceService — no concrete classes.',
      Icons.electrical_services_outlined,
    ),
    (
      'getDio(customUrl:) bypasses HMAC signing for third-party hosts. Internal calls use getDio() without customUrl.',
      Icons.lock_open_outlined,
    ),
    (
      'startTrace() / stop() bookend the request; Firebase Performance records duration automatically.',
      Icons.timer_outlined,
    ),
    (
      'Navigation from Home → here goes through EffectRelay. The page never touches GoRouter directly.',
      Icons.route_outlined,
    ),
  ];
}
