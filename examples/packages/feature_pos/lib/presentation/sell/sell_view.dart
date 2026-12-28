import 'dart:async';

import 'package:feature_pos/domain/models.dart';
import 'package:feature_pos/l10n/quay_strings.dart';
import 'package:feature_pos/presentation/quay_session_cubit.dart';
import 'package:feature_pos/presentation/sell/pay_sheet.dart';
import 'package:feature_pos/presentation/sell/sell_cubit.dart';
import 'package:feature_pos/presentation/widgets/quay_widgets.dart';
import 'package:feature_pos/router/quay_paths.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/network/outbox_notice.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class SellView extends StatefulWidget {
  const SellView({
    required this.shift,
    required this.onOpenOrders,
    this.onShiftClosed,
    this.bannerBuilder,
    super.key,
  });

  final Shift shift;
  final VoidCallback onOpenOrders;

  /// Called with the shift just closed, to show its report.
  final void Function(Shift shift)? onShiftClosed;
  final WidgetBuilder? bannerBuilder;

  @override
  State<SellView> createState() => _SellViewState();
}

class _SellViewState extends State<SellView> {
  @override
  void initState() {
    super.initState();
    unawaited(context.read<SellCubit>().start());
  }

  String _stallLabel(QuayLocalizations s) {
    final stall = QuayDemo.stalls.where((x) => x.id == widget.shift.stallId).firstOrNull;
    return stall == null ? widget.shift.stallId : s.stallName(stall);
  }

  Future<void> _closeShift() async {
    final s = QuayStrings.of(context);
    final session = context.read<QuaySessionCubit>();
    final waiting = session.state.pendingWrites;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.closeShiftTitle),
        content: Text(s.closeShiftBody(waiting)),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s.cancel)),
          FilledButton(
            key: const Key('quay.confirmClose'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(s.closeShift),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final closed = await session.closeShift(
      notice: (shift) => OutboxNotice(
        title: s.noticeTitle(QuayDemo.stallOf(shift.stallId)),
        body: s.noticeBody,
        deepLink: '$quayShiftPath/${shift.id}',
      ),
    );
    if (closed != null) widget.onShiftClosed?.call(closed);
  }

  Future<void> _charge() async {
    final cubit = context.read<SellCubit>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => BlocProvider.value(
        value: cubit,
        child: PaySheet(shift: widget.shift),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = QuayStrings.of(context);
    final session = context.watch<QuaySessionCubit>().state;
    return Scaffold(
      appBar: AppBar(
        title: Text('${_stallLabel(s)} · ${s.sellTitle}'),
        actions: [
          SwitchCashierButton(onSwitch: context.read<QuaySessionCubit>().switchCashier),
          IconButton(
            key: const Key('quay.orders'),
            tooltip: s.viewOrders,
            icon: const Icon(Icons.receipt_long_outlined),
            onPressed: widget.onOpenOrders,
          ),
          // A phone keeps the title readable: the button shrinks to its icon.
          if (MediaQuery.sizeOf(context).width < 600)
            IconButton(
              key: const Key('quay.closeShift'),
              tooltip: s.closeShift,
              icon: const Icon(Icons.lock_clock_outlined),
              onPressed: _closeShift,
            )
          else
            Padding(
              padding: const EdgeInsets.only(left: 4, right: 12),
              child: OutlinedButton.icon(
                key: const Key('quay.closeShift'),
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 40)),
                icon: const Icon(Icons.lock_clock_outlined, size: 18),
                label: Text(s.closeShift),
                onPressed: _closeShift,
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          NetStrip(
            online: session.online,
            pendingWrites: session.pendingWrites,
            onSyncNow: () => unawaited(context.read<QuaySessionCubit>().syncNow()),
          ),
          Expanded(
            child: BlocBuilder<SellCubit, SellState>(
              builder: (context, state) {
                final cubit = context.read<SellCubit>();
                return LayoutBuilder(
                  builder: (context, box) {
                    final menu = _menu(context, state, cubit, s);
                    if (box.maxWidth < 900) {
                      return Column(
                        children: [
                          Expanded(child: menu),
                          CartBar(
                            totalMinor: state.totalMinor,
                            itemCount: state.itemCount,
                            onClear: cubit.clear,
                            onCharge: _charge,
                          ),
                        ],
                      );
                    }
                    // A tablet or desktop till: menu on the left, the order
                    // on the right, the way a counter screen is read.
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: menu),
                        VerticalDivider(width: 1, color: Theme.of(context).colorScheme.outlineVariant),
                        SizedBox(
                          width: 360,
                          child: CartPanel(
                            cart: state.cart,
                            totalMinor: state.totalMinor,
                            itemCount: state.itemCount,
                            onAdd: cubit.add,
                            onRemove: cubit.remove,
                            onClear: cubit.clear,
                            onCharge: _charge,
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _menu(BuildContext context, SellState state, SellCubit cubit, QuayLocalizations s) {
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: cubit.refreshMenu,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (widget.bannerBuilder != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: widget.bannerBuilder!(context),
              ),
            ),
          if (state.menuFromCache)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  children: [
                    Icon(Icons.history, size: 16, color: theme.colorScheme.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(child: Text(s.menuStale, style: theme.textTheme.bodySmall)),
                  ],
                ),
              ),
            ),
          if (state.menu.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: Text(s.emptyMenu, textAlign: TextAlign.center)),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 210,
                  mainAxisExtent: 150,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                ),
                itemCount: state.menu.length,
                itemBuilder: (context, i) {
                  final item = state.menu[i];
                  return MenuTile(
                    key: Key('quay.item.${item.id}'),
                    item: item,
                    qtyInCart: state.qtyOf(item.id),
                    onAdd: () => cubit.add(item),
                    onRemove: () => cubit.remove(item),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
