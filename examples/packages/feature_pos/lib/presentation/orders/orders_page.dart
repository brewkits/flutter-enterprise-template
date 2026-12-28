import 'dart:async';

import 'package:feature_pos/domain/models.dart';
import 'package:feature_pos/l10n/quay_strings.dart';
import 'package:feature_pos/presentation/orders/orders_cubit.dart';
import 'package:feature_pos/presentation/widgets/quay_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The shift's orders, each with where it stands. Statuses change live as the
/// outbox delivers queued orders.
class OrdersPage extends StatefulWidget {
  const OrdersPage({required this.cubit, required this.shiftId, super.key});

  final OrdersCubit cubit;
  final String shiftId;

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  late final OrdersCubit _cubit = widget.cubit;

  @override
  void initState() {
    super.initState();
    _cubit.watch(widget.shiftId);
  }

  @override
  void didUpdateWidget(covariant OrdersPage oldWidget) {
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
      child: BlocBuilder<OrdersCubit, List<PosOrder>>(
        builder: (context, orders) {
          final cubit = context.read<OrdersCubit>();
          return Scaffold(
            appBar: AppBar(title: Text(s.ordersTitle)),
            body: orders.isEmpty
                ? Center(child: Text(s.noOrders))
                : Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Card(
                            margin: EdgeInsets.zero,
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      s.shiftTotal(formatVnd(cubit.paidTotal)),
                                      key: const Key('quay.shiftTotal'),
                                      style: Theme.of(context).textTheme.titleLarge,
                                    ),
                                  ),
                                  Text(
                                    s.reportOrders(orders.length),
                                    style: Theme.of(context).textTheme.bodyMedium,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Card(
                            margin: EdgeInsets.zero,
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              children: [
                                for (var i = 0; i < orders.length; i++) ...[
                                  if (i > 0) const Divider(),
                                  _OrderTile(order: orders[i]),
                                ],
                              ],
                            ),
                          ),
                          const Padding(padding: EdgeInsets.all(16), child: FakeMoneyNote()),
                        ],
                      ),
                    ),
                  ),
          );
        },
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});

  final PosOrder order;

  @override
  Widget build(BuildContext context) {
    final s = QuayStrings.of(context);
    final theme = Theme.of(context);
    final time = TimeOfDay.fromDateTime(order.createdAt).format(context);
    final lines = order.lines.map((l) => '${l.qty}× ${l.name}').join(', ');
    return ExpansionTile(
      key: Key('quay.order.${order.id}'),
      shape: const Border(),
      collapsedShape: const Border(),
      tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      title: Text(
        '#${order.shortCode} · ${formatVnd(order.totalMinor)}',
        style: theme.textTheme.titleSmall,
      ),
      subtitle: Text('$time · $lines', maxLines: 1, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall),
      trailing: StatusChip(status: order.status),
      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.statusDetail(order.status)),
        if (order.reason != null) ...[
          const SizedBox(height: 4),
          Text(order.reason!, style: theme.textTheme.bodySmall),
        ],
      ],
    );
  }
}
