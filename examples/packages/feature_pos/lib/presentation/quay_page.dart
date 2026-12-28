import 'dart:async';

import 'package:feature_pos/domain/models.dart';
import 'package:feature_pos/l10n/quay_strings.dart';
import 'package:feature_pos/presentation/quay_session_cubit.dart';
import 'package:feature_pos/presentation/sell/sell_cubit.dart';
import 'package:feature_pos/presentation/sell/sell_view.dart';
import 'package:feature_pos/presentation/widgets/quay_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Entry of Quầy: opens a shift when none is open, then sells.
class QuayPage extends StatefulWidget {
  const QuayPage({
    required this.session,
    required this.sellCubit,
    required this.onOpenOrders,
    this.onShiftClosed,
    this.bannerBuilder,
    super.key,
  });

  final QuaySessionCubit session;
  final SellCubit sellCubit;
  final void Function(Shift shift) onOpenOrders;

  /// Called with the shift just closed, to show its report.
  final void Function(Shift shift)? onShiftClosed;

  /// The menu banner (an OTA module in the app); tests pass a plain widget.
  final WidgetBuilder? bannerBuilder;

  @override
  State<QuayPage> createState() => _QuayPageState();
}

class _QuayPageState extends State<QuayPage> {
  /// The cubit this page started with. GoRouter may rebuild the route and
  /// hand over a new factory cubit; that one is closed unused.
  late final SellCubit _sell = widget.sellCubit;

  @override
  void initState() {
    super.initState();
    unawaited(widget.session.start());
  }

  @override
  void didUpdateWidget(covariant QuayPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.sellCubit, _sell)) unawaited(widget.sellCubit.close());
  }

  @override
  void dispose() {
    // The session is shared (lazy singleton); the sell cubit is this page's.
    unawaited(_sell.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: widget.session),
        BlocProvider.value(value: _sell),
      ],
      child: BlocBuilder<QuaySessionCubit, QuaySessionState>(
        builder: (context, session) {
          if (session.loading) {
            return const Scaffold(body: Center(child: CircularProgressIndicator()));
          }
          final shift = session.shift;
          if (shift == null) return const _OpenShiftView();
          return SellView(
            shift: shift,
            onOpenOrders: () => widget.onOpenOrders(shift),
            onShiftClosed: widget.onShiftClosed,
            bannerBuilder: widget.bannerBuilder,
          );
        },
      ),
    );
  }
}

class _OpenShiftView extends StatefulWidget {
  const _OpenShiftView();

  @override
  State<_OpenShiftView> createState() => _OpenShiftViewState();
}

class _OpenShiftViewState extends State<_OpenShiftView> {
  Stall _stall = QuayDemo.stalls.first;

  @override
  Widget build(BuildContext context) {
    final s = QuayStrings.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.appTitle),
        actions: [SwitchCashierButton(onSwitch: context.read<QuaySessionCubit>().switchCashier)],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: QuayColors.accents.first.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.storefront, color: QuayColors.accents.first, size: 28),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(s.openShiftTitle, style: theme.textTheme.headlineSmall),
                      const SizedBox(height: 6),
                      Text(
                        s.openShiftHint,
                        style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                      const SizedBox(height: 24),
                      SegmentedButton<Stall>(
                        segments: [
                          for (final stall in QuayDemo.stalls)
                            ButtonSegment(value: stall, label: Text(s.stallName(stall))),
                        ],
                        selected: {_stall},
                        onSelectionChanged: (v) => setState(() => _stall = v.first),
                      ),
                      const SizedBox(height: 28),
                      FilledButton.icon(
                        key: const Key('quay.openShift'),
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: Text(s.openShift),
                        onPressed: () => context.read<QuaySessionCubit>().openShift(_stall),
                      ),
                      const SizedBox(height: 12),
                      const FakeMoneyNote(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
