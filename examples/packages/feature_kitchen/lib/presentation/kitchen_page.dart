import 'package:core_network_api/realtime/i_realtime_channel.dart';
import 'package:feature_kitchen/domain/kitchen_models.dart';
import 'package:feature_kitchen/l10n/kitchen_strings.dart';
import 'package:feature_kitchen/presentation/kitchen_board_cubit.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// The kitchen board: three columns on a tablet, three tabs on a phone.
///
/// It owns its cubit: it starts it when shown, drops the stream when the app
/// goes to the background and picks up from the last event on return.
class KitchenPage extends StatefulWidget {
  const KitchenPage({required this.cubit, super.key});

  final KitchenBoardCubit cubit;

  @override
  State<KitchenPage> createState() => _KitchenPageState();
}

class _KitchenPageState extends State<KitchenPage> with WidgetsBindingObserver {
  late final KitchenBoardCubit _cubit = widget.cubit;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cubit.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _cubit.resume();
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        _cubit.pause();
      case AppLifecycleState.inactive:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = KitchenStrings.of(context);
    return BlocProvider.value(
      value: _cubit,
      child: BlocListener<KitchenBoardCubit, KitchenBoardState>(
        listenWhen: (a, b) => a.noticeSeq != b.noticeSeq && b.notice != null,
        listener: (context, state) {
          final text = switch (state.notice!) {
            KitchenNotice.moveRefused => s.moveRefused,
            KitchenNotice.moveFailed => s.moveFailed,
          };
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(text)));
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(s.title),
            actions: const [
              Padding(padding: EdgeInsets.only(right: 12), child: LiveBadge()),
            ],
          ),
          body: const KitchenBoard(),
        ),
      ),
    );
  }
}

/// Connection state in a word and a dot.
class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final s = KitchenStrings.of(context);
    final status = context.select<KitchenBoardCubit, RealtimeStatus>(
      (c) => c.state.connection,
    );
    final scheme = Theme.of(context).colorScheme;
    final (label, color) = switch (status) {
      RealtimeStatus.open => (s.live, const Color(0xFF12A150)),
      RealtimeStatus.connecting => (s.connecting, scheme.outline),
      RealtimeStatus.reconnecting => (s.reconnecting, const Color(0xFFD97706)),
      RealtimeStatus.failed => (s.failed, scheme.error),
      RealtimeStatus.idle => (s.paused, scheme.outline),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              key: ValueKey('live-${status.name}'),
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The colour of each column, used on its header and on its tickets.
Color kitchenColumnColor(KitchenStatus status) => switch (status) {
  KitchenStatus.accepted => const Color(0xFF1F7AF1),
  KitchenStatus.preparing => const Color(0xFFD97706),
  KitchenStatus.ready => const Color(0xFF12A150),
  _ => const Color(0xFF6B7280),
};

class KitchenBoard extends StatelessWidget {
  const KitchenBoard({super.key});

  static const List<KitchenStatus> columns = [
    KitchenStatus.accepted,
    KitchenStatus.preparing,
    KitchenStatus.ready,
  ];

  @override
  Widget build(BuildContext context) {
    final s = KitchenStrings.of(context);
    return BlocBuilder<KitchenBoardCubit, KitchenBoardState>(
      builder: (context, state) {
        if (state.loading && state.orders.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        final notes = <Widget>[
          if (state.loadFailed)
            _Note(
              text: s.loadFailed,
              action: s.retry,
              onAction: context.read<KitchenBoardCubit>().reload,
            ),
          if (state.waiting > 0) _Note(text: s.waiting(state.waiting)),
        ];
        return LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= 600;
            final board = wide
                ? Padding(
                    padding: const EdgeInsets.all(10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final c in columns)
                          Expanded(
                            child: _Column(
                              status: c,
                              orders: state.column(c),
                              showTitle: true,
                            ),
                          ),
                      ],
                    ),
                  )
                : DefaultTabController(
                    length: columns.length,
                    child: Column(
                      children: [
                        TabBar(
                          tabs: [
                            for (final c in columns)
                              Tab(
                                text:
                                    '${s.column(c)} (${state.column(c).length})',
                              ),
                          ],
                        ),
                        Expanded(
                          child: TabBarView(
                            children: [
                              for (final c in columns)
                                _Column(
                                  status: c,
                                  orders: state.column(c),
                                  showTitle: false,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
            return Column(
              children: [
                ...notes,
                Expanded(child: board),
              ],
            );
          },
        );
      },
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text, this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFFB45309);
    return Material(
      color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: Row(
          children: [
            const Icon(Icons.info_outline, size: 18, color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text, style: const TextStyle(color: color)),
            ),
            if (action != null)
              TextButton(onPressed: onAction, child: Text(action!)),
          ],
        ),
      ),
    );
  }
}

class _Column extends StatelessWidget {
  const _Column({
    required this.status,
    required this.orders,
    required this.showTitle,
  });

  final KitchenStatus status;
  final List<KitchenOrder> orders;
  final bool showTitle;

  @override
  Widget build(BuildContext context) {
    final s = KitchenStrings.of(context);
    final theme = Theme.of(context);
    final accent = kitchenColumnColor(status);
    return Container(
      margin: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.035),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showTitle)
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: accent, width: 3)),
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${s.column(status)} (${orders.length})',
                    style: theme.textTheme.titleMedium,
                  ),
                ],
              ),
            ),
          Expanded(
            child: orders.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.inbox_outlined,
                          size: 32,
                          color: theme.colorScheme.outline,
                        ),
                        const SizedBox(height: 6),
                        Text(s.empty, style: theme.textTheme.bodySmall),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: context.read<KitchenBoardCubit>().reload,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                      children: [
                        for (final o in orders)
                          OrderTicket(key: ValueKey(o.id), order: o),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// One order. Tapping its button moves it to the next column.
class OrderTicket extends StatelessWidget {
  const OrderTicket({required this.order, super.key});

  final KitchenOrder order;

  @override
  Widget build(BuildContext context) {
    final s = KitchenStrings.of(context);
    final theme = Theme.of(context);
    final cubit = context.read<KitchenBoardCubit>();
    final names = context.select<KitchenBoardCubit, Map<String, String>>(
      (c) => c.state.itemNames,
    );
    final time = TimeOfDay.fromDateTime(order.createdAt).format(context);
    final accent = kitchenColumnColor(order.shown);
    final paidColor = order.paid
        ? const Color(0xFF12A150)
        : const Color(0xFFB45309);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 4, color: accent),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '#${order.shortId}',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.onSurface.withValues(
                                alpha: 0.06,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              s.stall(order.stallId),
                              style: theme.textTheme.labelSmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Icon(
                          Icons.schedule,
                          size: 14,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(time, style: theme.textTheme.bodySmall),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final l in order.lines)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          '${l.qty} × ${names[l.itemId] ?? l.itemId}',
                          style: theme.textTheme.bodyLarge,
                        ),
                      ),
                    const SizedBox(height: 8),
                    // Wraps the button under the payment state when the
                    // column is narrow.
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                order.paid
                                    ? Icons.check_circle
                                    : Icons.schedule,
                                size: 16,
                                color: paidColor,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                order.paid ? s.paid : s.unpaid,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: paidColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (order.sending != null) ...[
                                const SizedBox(width: 8),
                                Tooltip(
                                  message: s.sendingNow,
                                  child: Icon(
                                    Icons.cloud_upload_outlined,
                                    size: 18,
                                    key: const ValueKey('sending'),
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (order.shown.next != null)
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 40),
                              ),
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                cubit.advance(order.id);
                              },
                              icon: const Icon(
                                Icons.arrow_forward_rounded,
                                size: 18,
                              ),
                              label: Text(s.action(order.shown)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
