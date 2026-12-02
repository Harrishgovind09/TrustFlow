import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../l10n.dart';
import '../models.dart';
import '../state/app_cubit.dart';
import '../state/shop_cubit.dart';
import '../widgets.dart';
import 'documents.dart';
import 'orders.dart';

/// Customer home: one place that shows where every order is on its journey
/// and what to do next, then leads into the other tabs.
/// Tab numbers for [onGo]: 1 Orders, 2 Shop, 3 Verify.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onGo});

  final void Function(int tab) onGo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = t.colorScheme;
    final name = context.select<AppCubit, String>((c) => c.state.name);
    final orders = context.select<ShopCubit, List<ShopOrder>>((c) => c.state.orders);
    final loaded = context.select<ShopCubit, bool>((c) => c.state.ordersLoaded);
    final first = name.trim().isEmpty ? '' : name.trim().split(' ').first;
    final recent = [...orders]..sort((a, b) => b.created.compareTo(a.created));

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Container(
          padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 20, 20, 28),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF0B2F6B), Color(0xFF0E7490)],
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                first.isEmpty
                    ? context.tr('Welcome', 'Selamat datang')
                    : context.tr('Hi, $first', 'Hai, $first'),
                style: t.textTheme.headlineMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                context.tr(
                  'Order, pay and get a receipt you can verify.',
                  'Tempah, bayar dan dapatkan resit yang boleh disahkan.',
                ),
                style: t.textTheme.bodyLarge?.copyWith(color: const Color(0xFFD6F3FA)),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!loaded)
                const Padding(padding: EdgeInsets.all(32), child: LoadingView())
              else ...[
                _NextStepCard(orders: recent, onGo: onGo),
                const SizedBox(height: 16),
                _Journey(orders: orders),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.add_circle_outline,
                        label: context.tr('New quote', 'Sebut harga'),
                        onTap: () => onGo(2),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.qr_code_scanner,
                        label: context.tr('Verify shop', 'Sahkan kedai'),
                        onTap: () => onGo(3),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _QuickAction(
                        icon: Icons.receipt_long_outlined,
                        label: context.tr('My orders', 'Pesanan'),
                        onTap: () => onGo(1),
                      ),
                    ),
                  ],
                ),
                if (recent.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.tr('Recent orders', 'Pesanan terkini'),
                          style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: s.onSurface),
                        ),
                      ),
                      TextButton(onPressed: () => onGo(1), child: Text(context.tr('See all', 'Semua'))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final o in recent.take(3)) ...[
                    OrderCard(order: o, ownerMode: false),
                    const SizedBox(height: 12),
                  ],
                ],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// The single most useful thing the customer can do right now.
class _NextStepCard extends StatelessWidget {
  const _NextStepCard({required this.orders, required this.onGo});

  final List<ShopOrder> orders; // newest first
  final void Function(int tab) onGo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = t.colorScheme;
    final shop = context.read<ShopCubit>();

    ShopOrder? pick(bool Function(ShopOrder) test) {
      for (final o in orders) {
        if (test(o)) return o;
      }
      return null;
    }

    void openOrder(ShopOrder o) =>
        Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => DocumentsScreen(orderId: o.id)));

    final approve = pick((o) => o.needsApproval);
    final ready = pick((o) => o.stage == OrderStage.ready);
    final active = pick((o) => o.isActive);

    late final IconData icon;
    late final String title;
    late final String body;
    late final Widget button;

    if (approve != null) {
      icon = Icons.brush;
      title = context.tr('Approve your artwork', 'Luluskan reka bentuk anda');
      body = context.tr(
        '#${approve.id} ${approve.title} is waiting for you. Printing starts after you approve.',
        '#${approve.id} ${approve.title} menunggu anda. Cetakan bermula selepas anda lulus.',
      );
      button = ActionBuilder(
        action: () => shop.approveArtwork(approve.id),
        done: 'Artwork approved. The shop will start printing.',
        builder: (context, onPressed) => FilledButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.check_circle),
          label: Text(context.tr('Approve artwork', 'Luluskan reka bentuk')),
        ),
      );
    } else if (ready != null) {
      icon = Icons.inventory_2;
      title = context.tr('Your order is ready', 'Pesanan anda sudah siap');
      body = context.tr(
        '#${ready.id} ${ready.title} can be collected. Show your e-receipt at the shop.',
        '#${ready.id} ${ready.title} boleh diambil. Tunjukkan e-resit di kedai.',
      );
      button = FilledButton.icon(
        onPressed: () => openOrder(ready),
        icon: const Icon(Icons.qr_code_2),
        label: Text(context.tr('Open e-receipt', 'Buka e-resit')),
      );
    } else if (active != null) {
      icon = Icons.print;
      title = context.tr('Your job is in progress', 'Tempahan anda sedang diproses');
      body = context.tr(
        '#${active.id} ${active.title} is at the "${active.stage.label}" step.',
        '#${active.id} ${active.title} berada pada langkah "${active.stage.label}".',
      );
      button = FilledButton.icon(
        onPressed: () => onGo(1),
        icon: const Icon(Icons.timeline),
        label: Text(context.tr('Track order', 'Jejak pesanan')),
      );
    } else {
      icon = Icons.storefront;
      title = context.tr('Start your first order', 'Mulakan tempahan pertama');
      body = context.tr(
        'Pick a product, get a quote and pay with PayPal sandbox.',
        'Pilih produk, dapatkan sebut harga dan bayar dengan PayPal sandbox.',
      );
      button = FilledButton.icon(
        onPressed: () => onGo(2),
        icon: const Icon(Icons.add),
        label: Text(context.tr('Browse the shop', 'Layari kedai')),
      );
    }

    return Card(
      color: s.secondaryContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: s.secondary.withValues(alpha: 0.4)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: s.secondary,
                  foregroundColor: s.onSecondary,
                  child: Icon(icon),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    context.tr('NEXT STEP', 'LANGKAH SETERUSNYA'),
                    style: t.textTheme.labelLarge?.copyWith(
                      color: s.onSecondaryContainer,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: s.onSecondaryContainer),
            ),
            const SizedBox(height: 6),
            Text(body, style: t.textTheme.bodyLarge?.copyWith(color: s.onSecondaryContainer)),
            const SizedBox(height: 16),
            button,
          ],
        ),
      ),
    );
  }
}

/// Counts of the customer's orders at each step of the journey.
class _Journey extends StatelessWidget {
  const _Journey({required this.orders});

  final List<ShopOrder> orders;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = t.colorScheme;
    final steps = [
      (OrderStage.pending, context.tr('Quote', 'Sebut harga'), Icons.request_quote_outlined),
      (OrderStage.artwork, context.tr('Artwork', 'Reka bentuk'), Icons.brush_outlined),
      (OrderStage.printing, context.tr('Printing', 'Cetakan'), Icons.print_outlined),
      (OrderStage.ready, context.tr('Ready', 'Siap'), Icons.inventory_2_outlined),
      (OrderStage.done, context.tr('Collected', 'Diambil'), Icons.verified_outlined),
    ];
    int countOf(OrderStage st) => orders.where((o) => o.stage == st).length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                context.tr('Your order journey', 'Perjalanan pesanan anda'),
                style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < steps.length; i++) ...[
                  Expanded(
                    child: Semantics(
                      label: '${steps[i].$2}: ${countOf(steps[i].$1)} orders',
                      excludeSemantics: true,
                      child: Column(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: countOf(steps[i].$1) > 0 ? s.primary : s.surfaceContainerHighest,
                            ),
                            child: Icon(
                              steps[i].$3,
                              color: countOf(steps[i].$1) > 0 ? s.onPrimary : s.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${countOf(steps[i].$1)}',
                            style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              steps[i].$2,
                              style: t.textTheme.bodySmall?.copyWith(color: s.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (i < steps.length - 1)
                    Padding(
                      padding: const EdgeInsets.only(top: 22),
                      child: Icon(Icons.chevron_right, size: 18, color: s.outline),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
          child: Column(
            children: [
              Icon(icon, color: s.secondary, size: 28),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
