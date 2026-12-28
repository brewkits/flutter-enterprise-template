import 'dart:async';

import 'package:feature_cockpit/domain/cockpit_models.dart';
import 'package:feature_cockpit/l10n/cockpit_strings.dart';
import 'package:feature_cockpit/presentation/cockpit_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Puts the cockpit over every page: a tab on the right edge that opens the
/// panel with a tap or a swipe to the left. Give it to
/// `AppExtensions.appBuilder` in non-production builds only.
class CockpitOverlay extends StatefulWidget {
  const CockpitOverlay({required this.createCubit, required this.child, super.key});

  /// Called once, when the overlay first appears. The overlay closes it.
  final CockpitCubit Function() createCubit;
  final Widget child;

  @override
  State<CockpitOverlay> createState() => _CockpitOverlayState();
}

class _CockpitOverlayState extends State<CockpitOverlay> {
  late final CockpitCubit _cubit = widget.createCubit()..start();

  @override
  void dispose() {
    unawaited(_cubit.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _cubit,
      // The panel sits above the app's Navigator, so it brings its own
      // Overlay for tooltips and snackbars-free feedback.
      child: Overlay(
        initialEntries: [
          OverlayEntry(
            builder: (context) => Stack(
              children: [
                widget.child,
                const _EdgeTab(),
                const _Panel(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EdgeTab extends StatelessWidget {
  const _EdgeTab();

  @override
  Widget build(BuildContext context) {
    final s = CockpitStrings.of(context);
    final cubit = context.read<CockpitCubit>();
    final open = context.select<CockpitCubit, bool>((c) => c.state.open);
    if (open) return const SizedBox.shrink();
    return Positioned(
      right: 0,
      top: MediaQuery.sizeOf(context).height * 0.4,
      child: Semantics(
        button: true,
        label: s.open,
        child: GestureDetector(
          key: const Key('cockpit.tab'),
          onTap: cubit.openPanel,
          onHorizontalDragEnd: (d) {
            if ((d.primaryVelocity ?? 0) < 0) unawaited(cubit.openPanel());
          },
          child: const Material(
            color: Colors.deepOrange,
            borderRadius: BorderRadius.horizontal(left: Radius.circular(10)),
            elevation: 4,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 14),
              child: Icon(Icons.bug_report, color: Colors.white, size: 20),
            ),
          ),
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel();

  @override
  Widget build(BuildContext context) {
    final open = context.select<CockpitCubit, bool>((c) => c.state.open);
    if (!open) return const SizedBox.shrink();
    final width = MediaQuery.sizeOf(context).width;
    final cubit = context.read<CockpitCubit>();
    return Positioned.fill(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: GestureDetector(
              key: const Key('cockpit.scrim'),
              onTap: cubit.closePanel,
              child: const ColoredBox(color: Color(0x66000000)),
            ),
          ),
          SizedBox(
            width: width < 480 ? width * 0.9 : 420,
            child: const Material(elevation: 12, child: SafeArea(child: CockpitPanel())),
          ),
        ],
      ),
    );
  }
}

/// The panel's content: presets, active faults, outbox, server counters,
/// money check.
class CockpitPanel extends StatelessWidget {
  const CockpitPanel({this.presets = ChaosPreset.all, this.stats = CockpitStrings.shownStats, super.key});

  /// The faults offered, [ChaosPreset.all] in the app.
  final List<ChaosPreset> presets;

  /// The server counters shown, [CockpitStrings.shownStats] in the app.
  final List<String> stats;

  @override
  Widget build(BuildContext context) {
    final s = CockpitStrings.of(context);
    final theme = Theme.of(context);
    return BlocBuilder<CockpitCubit, CockpitState>(
      builder: (context, state) {
        final cubit = context.read<CockpitCubit>();
        final server = state.server;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(child: Text(s.title, style: theme.textTheme.titleLarge)),
                IconButton(
                  key: const Key('cockpit.close'),
                  tooltip: s.close,
                  icon: const Icon(Icons.close),
                  onPressed: cubit.closePanel,
                ),
              ],
            ),
            Text(s.devOnly, style: theme.textTheme.bodySmall),
            if (!state.reachable) ...[
              const SizedBox(height: 12),
              Text(s.unreachable, key: const Key('cockpit.unreachable'), style: TextStyle(color: theme.colorScheme.error)),
            ],
            if (state.applied != null) ...[
              const SizedBox(height: 8),
              Text(
                state.applyFailed ? s.failed : s.applied(s.preset(state.applied!)),
                key: ValueKey('cockpit.applied.${state.appliedSeq}'),
              ),
            ],
            _Section(title: s.presets),
            for (final p in presets)
              ListTile(
                key: Key('cockpit.preset.${p.id}'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(s.preset(p.id)),
                trailing: p.scenario == null ? null : Chip(label: Text(p.scenario!), visualDensity: VisualDensity.compact),
                enabled: state.busy == null,
                onTap: () => cubit.apply(p),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                key: const Key('cockpit.reset'),
                onPressed: state.busy == null ? () => cubit.apply(ChaosPreset.reset) : null,
                icon: const Icon(Icons.healing),
                label: Text(s.resetAll),
              ),
            ),
            if (server != null) ...[
              _Section(title: s.active),
              Text(
                server.chaos.isEmpty
                    ? s.noFaults
                    : server.chaos.entries.map((e) => '${e.key}: ${e.value}').join('\n'),
                key: const Key('cockpit.activeFaults'),
              ),
            ],
            _Section(title: s.outbox),
            if (state.outbox.isEmpty)
              Text(s.outboxEmpty)
            else ...[
              Wrap(
                spacing: 6,
                children: [
                  for (final e in state.outboxByStatus.entries)
                    Chip(label: Text('${e.key} ${e.value}'), visualDensity: VisualDensity.compact),
                ],
              ),
              for (final r in state.outbox.take(20))
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text('${r.method} ${r.path}', overflow: TextOverflow.ellipsis),
                  subtitle: Text(
                    [r.status, if (r.retries > 0) s.retries(r.retries), ?r.group, ?r.account, ?r.lastError].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            if (server != null) ...[
              _Section(title: s.money),
              Row(
                key: const Key('cockpit.money'),
                children: [
                  Icon(
                    server.moneyConserved ?? false ? Icons.verified : Icons.warning_amber,
                    color: server.moneyConserved ?? false ? Colors.green : theme.colorScheme.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(server.moneyConserved ?? false ? s.moneyOk : s.moneyBroken)),
                ],
              ),
              _Section(title: s.server),
              for (final k in stats)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(child: Text(s.stat(k))),
                      Text('${server.stat(k)}', key: Key('cockpit.stat.$k')),
                    ],
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 6),
    child: Text(title, style: Theme.of(context).textTheme.titleSmall),
  );
}
