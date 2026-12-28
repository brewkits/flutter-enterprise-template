import 'dart:async';

import 'package:feature_pos/domain/models.dart';
import 'package:feature_pos/l10n/quay_strings.dart';
import 'package:feature_pos/presentation/shift/shift_report_cubit.dart';
import 'package:feature_pos/presentation/widgets/quay_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The end-of-shift report: what this device sold, and whether the server
/// took exactly that money. Opened after closing a shift, and from the
/// "shift sent" notification (`/quay/shift/<id>`).
class ShiftReportPage extends StatefulWidget {
  const ShiftReportPage({required this.cubit, required this.shiftId, this.guard, super.key});

  final ShiftReportCubit cubit;
  final String shiftId;

  /// Wraps the report's body, for example in a `BiometricGate`: the app bar
  /// (title, back) stays usable while the figures are locked.
  final Widget Function(Widget body)? guard;

  @override
  State<ShiftReportPage> createState() => _ShiftReportPageState();
}

class _ShiftReportPageState extends State<ShiftReportPage> {
  late final ShiftReportCubit _cubit = widget.cubit;

  @override
  void initState() {
    super.initState();
    unawaited(_cubit.watch(widget.shiftId));
  }

  @override
  void didUpdateWidget(covariant ShiftReportPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.cubit, _cubit)) unawaited(widget.cubit.close());
  }

  @override
  void dispose() {
    unawaited(_cubit.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = QuayStrings.of(context);
    return BlocProvider.value(
      value: _cubit,
      child: Scaffold(
        appBar: AppBar(title: Text(s.reportTitle)),
        body: (widget.guard ?? _open)(BlocBuilder<ShiftReportCubit, ShiftReportState>(
          builder: (context, state) {
            final summary = state.summary;
            if (summary == null) {
              return state.missing
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(s.shiftNotFound, key: const Key('quay.report.notFound'), textAlign: TextAlign.center),
                      ),
                    )
                  : const Center(child: CircularProgressIndicator());
            }
            final theme = Theme.of(context);
            final stall = QuayDemo.stallOf(summary.shift.stallId);
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.stallName(stall),
                              style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              formatVnd(summary.paidTotalMinor),
                              key: const Key('quay.report.total'),
                              style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _Line(icon: Icons.receipt_long, text: s.reportOrders(summary.orders)),
                                _Line(icon: Icons.check_circle, text: s.reportPaid(summary.paid), color: QuayColors.positive),
                                if (summary.soldOut > 0)
                                  _Line(icon: Icons.remove_shopping_cart, text: s.reportSoldOut(summary.soldOut), color: theme.colorScheme.error),
                                if (summary.failed > 0)
                                  _Line(icon: Icons.error_outline, text: s.reportFailed(summary.failed), color: theme.colorScheme.error),
                                if (summary.queued > 0)
                                  _Line(icon: Icons.schedule, text: s.reportQueued(summary.queued), color: QuayColors.warningText),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _ServerCheckCard(state: state),
                    const SizedBox(height: 24),
                    const FakeMoneyNote(),
                  ],
                ),
              ),
            );
          },
        )),
      ),
    );
  }

  static Widget _open(Widget body) => body;
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = color ?? theme.colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: c),
          const SizedBox(width: 8),
          Flexible(
            child: Text(text, style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onSurface)),
          ),
        ],
      ),
    );
  }
}

/// The server check in a card tinted by its result.
class _ServerCheckCard extends StatelessWidget {
  const _ServerCheckCard({required this.state});

  final ShiftReportState state;

  @override
  Widget build(BuildContext context) {
    final s = QuayStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final done = state.check == ServerCheck.done;
    final tint = !done
        ? null
        : state.matches
        ? QuayColors.positive
        : scheme.error;
    return Card(
      margin: EdgeInsets.zero,
      color: tint == null ? null : Color.alphaBlend(tint.withValues(alpha: 0.08), scheme.surface),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: tint?.withValues(alpha: 0.4) ?? scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.serverCheck, style: theme.textTheme.titleMedium),
            const SizedBox(height: 10),
            _ServerCheck(state: state),
          ],
        ),
      ),
    );
  }
}

class _ServerCheck extends StatelessWidget {
  const _ServerCheck({required this.state});

  final ShiftReportState state;

  @override
  Widget build(BuildContext context) {
    final s = QuayStrings.of(context);
    final scheme = Theme.of(context).colorScheme;
    switch (state.check) {
      case ServerCheck.shiftOpen:
        return Text(s.shiftOpen);
      case ServerCheck.waiting:
        return Text(s.serverWaiting, key: const Key('quay.report.waiting'));
      case ServerCheck.loading:
        return const LinearProgressIndicator();
      case ServerCheck.unavailable:
        return Row(
          children: [
            Expanded(child: Text(s.serverUnavailable)),
            TextButton(onPressed: context.read<ShiftReportCubit>().retry, child: Text(s.retry)),
          ],
        );
      case ServerCheck.done:
        final server = state.server!;
        final local = state.summary!;
        final ok = state.matches;
        return Row(
          key: Key(ok ? 'quay.report.matches' : 'quay.report.differs'),
          children: [
            Icon(ok ? Icons.verified : Icons.warning_amber, color: ok ? QuayColors.positive : scheme.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                ok
                    ? s.serverMatches(formatVnd(server.paidTotalMinor), server.paid)
                    : s.serverDiffers(formatVnd(local.paidTotalMinor), formatVnd(server.paidTotalMinor)),
              ),
            ),
          ],
        );
    }
  }
}
