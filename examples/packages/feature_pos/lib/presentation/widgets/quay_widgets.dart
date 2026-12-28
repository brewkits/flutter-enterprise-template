import 'package:feature_pos/domain/models.dart';
import 'package:feature_pos/l10n/quay_strings.dart';
import 'package:flutter/material.dart';

/// Network state and outbox size, always visible at the counter, with a
/// button to send what is waiting now.
class NetStrip extends StatelessWidget {
  const NetStrip({
    required this.online,
    required this.pendingWrites,
    required this.onSyncNow,
    super.key,
  });

  final bool online;
  final int pendingWrites;
  final VoidCallback onSyncNow;

  @override
  Widget build(BuildContext context) {
    final s = QuayStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = online ? QuayColors.positive : scheme.error;
    return Material(
      color: online ? scheme.surface : scheme.errorContainer.withValues(alpha: 0.5),
      shape: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
        child: Row(
          children: [
            _StatusDot(color: color),
            const SizedBox(width: 8),
            Icon(online ? Icons.wifi : Icons.wifi_off, size: 16, color: color),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                online ? s.online : s.offline,
                style: theme.textTheme.labelLarge?.copyWith(color: color),
              ),
            ),
            if (pendingWrites > 0) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: QuayColors.warning.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  s.pendingWrites(pendingWrites),
                  key: const Key('quay.pending'),
                  style: theme.textTheme.labelMedium?.copyWith(color: QuayColors.warningText),
                ),
              ),
              const SizedBox(width: 4),
              TextButton.icon(
                onPressed: onSyncNow,
                icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                label: Text(s.syncNow),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StatusDot extends StatelessWidget {
  const _StatusDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 8,
    height: 8,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      boxShadow: [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 6)],
    ),
  );
}

/// Quầy's few fixed colours, on top of the app theme.
abstract final class QuayColors {
  static const positive = Color(0xFF12A150);
  static const warning = Color(0xFFF59E0B);
  static const warningText = Color(0xFFB45309);

  static const List<Color> accents = [
    Color(0xFFF97316),
    Color(0xFF8B5CF6),
    Color(0xFF10B981),
    Color(0xFFEAB308),
    Color(0xFFEC4899),
    Color(0xFF06B6D4),
  ];
}

/// The icon and accent colour for a menu item: drinks, food or a keepsake,
/// guessed from the item's id; the colour stays the same for an item.
({IconData icon, Color color}) itemLook(MenuItem item) {
  final id = item.id.toLowerCase();
  final icon = switch (id) {
    _ when id.contains('ca_phe') || id.contains('coffee') => Icons.coffee,
    _ when id.contains('tra') || id.contains('tea') => Icons.emoji_food_beverage,
    _ when id.contains('nuoc') || id.contains('juice') => Icons.local_drink,
    _ when id.contains('banh') || id.contains('bread') => Icons.bakery_dining,
    _ when id.contains('ly') || id.contains('cup') => Icons.card_giftcard,
    _ => Icons.restaurant,
  };
  final hash = id.codeUnits.fold<int>(0, (h, c) => (h * 31 + c) & 0x7fffffff);
  return (icon: icon, color: QuayColors.accents[hash % QuayColors.accents.length]);
}

class MenuTile extends StatelessWidget {
  const MenuTile({
    required this.item,
    required this.qtyInCart,
    required this.onAdd,
    required this.onRemove,
    super.key,
  });

  final MenuItem item;
  final int qtyInCart;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final s = QuayStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final selected = qtyInCart > 0;
    final look = itemLook(item);
    final low = !item.soldOut && item.stock <= 5;
    final (stockText, stockColor) = item.soldOut
        ? (s.soldOutBadge, scheme.error)
        : (s.stockLeft(item.stock), low ? QuayColors.warningText : scheme.onSurfaceVariant);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? scheme.primary : scheme.outlineVariant,
          width: selected ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        onTap: onAdd,
        onLongPress: selected ? onRemove : null,
        child: Opacity(
          opacity: item.soldOut ? 0.55 : 1,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: look.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(look.icon, color: look.color, size: 24),
                    ),
                    const Spacer(),
                    if (selected)
                      Container(
                        constraints: const BoxConstraints(minWidth: 26),
                        height: 26,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$qtyInCart',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.onPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  item.name,
                  style: theme.textTheme.titleSmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const Spacer(),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        formatVnd(item.priceMinor),
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Text(
                      stockText,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: stockColor,
                        fontWeight: low || item.soldOut ? FontWeight.w700 : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The order being rung up, as a side panel on a tablet or desktop: lines
/// with steppers, the total and the charge button.
class CartPanel extends StatelessWidget {
  const CartPanel({
    required this.cart,
    required this.totalMinor,
    required this.itemCount,
    required this.onAdd,
    required this.onRemove,
    required this.onClear,
    required this.onCharge,
    super.key,
  });

  final List<CartLine> cart;
  final int totalMinor;
  final int itemCount;
  final void Function(MenuItem) onAdd;
  final void Function(MenuItem) onRemove;
  final VoidCallback onClear;
  final VoidCallback onCharge;

  @override
  Widget build(BuildContext context) {
    final s = QuayStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 12, 8),
            child: Row(
              children: [
                Expanded(child: Text(s.currentOrder, style: theme.textTheme.titleMedium)),
                if (cart.isNotEmpty) TextButton(onPressed: onClear, child: Text(s.clearCart)),
              ],
            ),
          ),
          Expanded(
            child: cart.isEmpty
                ? _EmptyCart(text: s.cartEmpty)
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: cart.length,
                    separatorBuilder: (_, __) => const Divider(indent: 8, endIndent: 8),
                    itemBuilder: (context, i) => _CartLineRow(
                      line: cart[i],
                      onAdd: () => onAdd(cart[i].item),
                      onRemove: () => onRemove(cart[i].item),
                    ),
                  ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Text(s.itemCount(itemCount), style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                    const Spacer(),
                    Text(s.total, style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(formatVnd(totalMinor), style: theme.textTheme.headlineSmall),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  key: const Key('quay.charge'),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                  onPressed: cart.isEmpty ? null : onCharge,
                  child: Text(s.charge(formatVnd(totalMinor))),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CartLineRow extends StatelessWidget {
  const _CartLineRow({required this.line, required this.onAdd, required this.onRemove});

  final CartLine line;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final s = QuayStrings.of(context);
    final theme = Theme.of(context);
    final look = itemLook(line.item);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Row(
        children: [
          Icon(look.icon, size: 20, color: look.color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line.item.name, style: theme.textTheme.bodyLarge, overflow: TextOverflow.ellipsis),
                Text(formatVnd(line.totalMinor), style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          _StepButton(icon: Icons.remove, tooltip: s.removeOne, onPressed: onRemove),
          SizedBox(
            width: 32,
            child: Text('${line.qty}', textAlign: TextAlign.center, style: theme.textTheme.titleSmall),
          ),
          _StepButton(icon: Icons.add, tooltip: s.addOne, onPressed: onAdd),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton.outlined(
    tooltip: tooltip,
    visualDensity: VisualDensity.compact,
    iconSize: 18,
    style: IconButton.styleFrom(side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant)),
    onPressed: onPressed,
    icon: Icon(icon),
  );
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shopping_basket_outlined, size: 40, color: theme.colorScheme.outline),
            const SizedBox(height: 10),
            Text(text, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

/// The order summary on a phone: count, total and the charge button, above
/// the bottom edge.
class CartBar extends StatelessWidget {
  const CartBar({
    required this.totalMinor,
    required this.itemCount,
    required this.onClear,
    required this.onCharge,
    super.key,
  });

  final int totalMinor;
  final int itemCount;
  final VoidCallback onClear;
  final VoidCallback onCharge;

  @override
  Widget build(BuildContext context) {
    final s = QuayStrings.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surface,
      shape: Border(top: BorderSide(color: scheme.outlineVariant)),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: itemCount == 0
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    s.cartEmpty,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                )
              : Row(
                  children: [
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.itemCount(itemCount), style: theme.textTheme.bodySmall),
                        Text(formatVnd(totalMinor), style: theme.textTheme.titleLarge),
                      ],
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: s.clearCart,
                      onPressed: onClear,
                      icon: const Icon(Icons.delete_outline),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: FilledButton(
                        key: const Key('quay.charge'),
                        onPressed: onCharge,
                        child: Text(s.charge(formatVnd(totalMinor)), overflow: TextOverflow.ellipsis),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// A stand-in for the customer's wallet QR: a pattern drawn from the fake
/// token. It encodes nothing; the demo knows the token.
class FakeQr extends StatelessWidget {
  const FakeQr({required this.data, this.size = 180, super.key});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'QR',
      child: CustomPaint(
        size: Size.square(size),
        painter: _FakeQrPainter(data, Theme.of(context).colorScheme.onSurface),
      ),
    );
  }
}

class _FakeQrPainter extends CustomPainter {
  _FakeQrPainter(this.data, this.color);

  final String data;
  final Color color;
  static const _n = 21;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / _n;
    final paint = Paint()..color = color;
    var seed = data.codeUnits.fold<int>(17, (h, c) => (h * 31 + c) & 0x7fffffff);
    bool finder(int x, int y) {
      bool inBox(int ox, int oy) {
        final dx = x - ox;
        final dy = y - oy;
        if (dx < 0 || dy < 0 || dx > 6 || dy > 6) return false;
        return dx == 0 || dy == 0 || dx == 6 || dy == 6 || (dx >= 2 && dx <= 4 && dy >= 2 && dy <= 4);
      }

      return inBox(0, 0) || inBox(_n - 7, 0) || inBox(0, _n - 7);
    }

    bool reserved(int x, int y) =>
        (x < 8 && y < 8) || (x >= _n - 8 && y < 8) || (x < 8 && y >= _n - 8);

    for (var y = 0; y < _n; y++) {
      for (var x = 0; x < _n; x++) {
        seed = (seed * 1103515245 + 12345) & 0x7fffffff;
        final on = reserved(x, y) ? finder(x, y) : seed % 3 == 0;
        if (on) canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell, cell), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_FakeQrPainter old) => old.data != data || old.color != color;
}

class StatusChip extends StatelessWidget {
  const StatusChip({required this.status, super.key});

  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (status) {
      OrderStatus.queued => (Icons.schedule_send, QuayColors.warningText),
      OrderStatus.paid => (Icons.check_circle, QuayColors.positive),
      OrderStatus.soldOut => (Icons.remove_shopping_cart, scheme.error),
      OrderStatus.failed => (Icons.error_outline, scheme.error),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Text(
            QuayStrings.of(context).status(status),
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

/// Fixed note that the money is fake, on every Quầy screen.
class FakeMoneyNote extends StatelessWidget {
  const FakeMoneyNote({super.key});

  @override
  Widget build(BuildContext context) => Text(
    QuayStrings.of(context).fakeMoney,
    textAlign: TextAlign.center,
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.outline,
    ),
  );
}

/// Hands the till to another cashier (signs out through the base), after
/// saying what happens to this cashier's shift and unsent sales.
class SwitchCashierButton extends StatelessWidget {
  const SwitchCashierButton({required this.onSwitch, super.key});

  final Future<void> Function() onSwitch;

  @override
  Widget build(BuildContext context) {
    final s = QuayStrings.of(context);
    return IconButton(
      key: const Key('quay.switchCashier'),
      tooltip: s.switchCashier,
      icon: const Icon(Icons.switch_account_outlined),
      onPressed: () async {
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(s.switchCashier),
            content: Text(s.switchCashierBody),
            actions: [
              TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(s.cancel)),
              FilledButton(
                key: const Key('quay.confirmSwitchCashier'),
                onPressed: () => Navigator.of(context).pop(true),
                child: Text(s.switchCashier),
              ),
            ],
          ),
        );
        if (ok ?? false) await onSwitch();
      },
    );
  }
}
