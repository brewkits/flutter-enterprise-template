import 'dart:async';

import 'package:feature_pos/domain/models.dart';
import 'package:feature_pos/l10n/quay_strings.dart';
import 'package:feature_pos/presentation/sell/sell_cubit.dart';
import 'package:feature_pos/presentation/widgets/quay_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_base_core/utils/screen_protector.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Payment: the customer scans, the cashier confirms, and the sale is
/// recorded. Screenshots are blocked while the payment code is on screen.
class PaySheet extends StatefulWidget {
  const PaySheet({required this.shift, super.key});

  final Shift shift;

  @override
  State<PaySheet> createState() => _PaySheetState();
}

class _PaySheetState extends State<PaySheet> {
  PosOrder? _result;
  late final int _total = context.read<SellCubit>().state.totalMinor;

  @override
  void initState() {
    super.initState();
    unawaited(ScreenProtector.setScreenProtection(true));
  }

  @override
  void dispose() {
    unawaited(ScreenProtector.setScreenProtection(false));
    super.dispose();
  }

  Future<void> _confirm() async {
    final order = await context.read<SellCubit>().charge(widget.shift);
    if (mounted) setState(() => _result = order);
  }

  @override
  Widget build(BuildContext context) {
    final s = QuayStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final charging = context.select<SellCubit, bool>((c) => c.state.charging);
    final result = _result;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(s.payTitle, style: theme.textTheme.titleMedium?.copyWith(color: scheme.onSurfaceVariant), textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(
              formatVnd(result?.totalMinor ?? _total),
              style: theme.textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            if (result == null) ...[
              Center(
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: const FakeQr(data: QuayDemo.payToken, size: 168),
                ),
              ),
              const SizedBox(height: 16),
              Text(s.payHint, textAlign: TextAlign.center, style: muted),
              const SizedBox(height: 20),
              FilledButton.icon(
                key: const Key('quay.confirmPay'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                onPressed: charging ? null : _confirm,
                icon: charging
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.qr_code_scanner),
                label: Text(charging ? s.paying : s.customerScanned),
              ),
            ] else ...[
              Center(child: _ResultMark(status: result.status)),
              const SizedBox(height: 12),
              Center(child: StatusChip(status: result.status)),
              const SizedBox(height: 10),
              Text('#${result.shortCode}', textAlign: TextAlign.center, style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              Text(s.statusDetail(result.status), textAlign: TextAlign.center, style: muted),
              if (result.reason != null) ...[
                const SizedBox(height: 4),
                Text(result.reason!, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
              ],
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('quay.newSale'),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                onPressed: () => Navigator.of(context).pop(),
                child: Text(s.newSale),
              ),
            ],
            const SizedBox(height: 12),
            const FakeMoneyNote(),
          ],
        ),
      ),
    );
  }
}

/// A large mark for how the sale ended, so the cashier reads it from a step
/// back.
class _ResultMark extends StatelessWidget {
  const _ResultMark({required this.status});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (status) {
      OrderStatus.paid => (Icons.check_rounded, QuayColors.positive),
      OrderStatus.queued => (Icons.schedule_send_rounded, QuayColors.warningText),
      OrderStatus.soldOut => (Icons.remove_shopping_cart_outlined, scheme.error),
      OrderStatus.failed => (Icons.close_rounded, scheme.error),
    };
    return Container(
      width: 72,
      height: 72,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
      child: Icon(icon, size: 40, color: color),
    );
  }
}
