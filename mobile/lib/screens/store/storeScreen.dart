// Store tab: catalogue list with cart shortcut and loading, empty, cached and error states
import 'package:flutter/material.dart';

import '../../models/productModel.dart';

import '../../components/shared/statTile.dart';


import '../../components/shared/screenHeader.dart';
import '../../state/store/storeController.dart';

import '../../theme/appTheme.dart';

import '../../components/shared/emptyState.dart';

import '../../components/layout/auroraCanvas.dart';

import '../../components/shared/messageView.dart';
import '../../components/shared/noticeBanner.dart';
import '../../components/store/productCard.dart';
import '../../state/appScope.dart';
import 'cartScreen.dart';
import 'ordersScreen.dart';
import 'productScreen.dart';

class StoreScreen extends StatefulWidget {
  const StoreScreen({super.key});

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final deps = AppScope.of(context);
      deps.store.load();
      if (deps.auth.user?.isClubManager ?? false) deps.store.loadOrders();
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    final isManager = AppScope.of(context).auth.user?.isClubManager ?? false;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => Scaffold(
        backgroundColor: Colors.transparent,
        body: AuroraCanvas(
          child: RefreshIndicator(
            onRefresh: store.load,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                if (isManager) ...[
                ScreenHeader(
                  title: 'Store management',
                  subtitle: 'Stock and orders for your club',
                  trailing: IconButton.filledTonal(
                    tooltip: 'Club orders',
                    icon: const Icon(Icons.receipt_long),
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrdersScreen())),
                  ),
                  bottom: ChoiceChips(labels: StoreController.categories, selected: store.categoryIndex, onSelected: store.setCategory),
                ),
                _FulfilmentCard(
                  toPack: store.ordersToPack,
                  onOpen: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrdersScreen())),
                ),
                _ManagerStoreStats(store: store),
                ] else ...[
                ScreenHeader(
                  title: '${AppScope.of(context).auth.home?.tenant?.name ?? 'Club'} store',
                  subtitle: 'Official kit, accessories and digital items',
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    IconButton.filledTonal(
                      tooltip: 'My orders',
                      icon: const Icon(Icons.receipt_long),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrdersScreen())),
                    ),
                    const SizedBox(width: 4),
                    IconButton.filled(
                      tooltip: store.cartCount == 0 ? 'Cart is empty' : 'Cart, ${store.cartCount} items',
                      icon: Badge(
                        isLabelVisible: store.cartCount > 0,
                        label: Text('${store.cartCount}'),
                        backgroundColor: AppColors.danger,
                        child: const Icon(Icons.shopping_cart_outlined),
                      ),
                      onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())),
                    ),
                  ]),
                  bottom: ChoiceChips(labels: StoreController.categories, selected: store.categoryIndex, onSelected: store.setCategory),
                ),
                ],
                if (store.fromCache)
                  const NoticeBanner(
                    message: 'You are offline. Browsing works; checkout needs a connection.',
                  ),
                if (store.errorMessage != null)
                  MessageView(
                    icon: Icons.wifi_off,
                    title: 'Could not load the store',
                    message: store.errorMessage,
                    actionLabel: 'Retry',
                    onAction: store.load,
                  )
                else if (store.isLoading && store.products.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 48),
                    child: MessageView.loading(title: 'Loading products…'),
                  )
                else if (store.visibleProducts.isEmpty)
                  EmptyState(
                    icon: Icons.storefront_outlined,
                    title: 'No products yet',
                    message: 'Club merchandise will appear here.',
                    actionLabel: 'Refresh',
                    onAction: store.load,
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: GridView.count(
                      crossAxisCount: 2,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: AppSpacing.sm,
                      crossAxisSpacing: AppSpacing.sm,
                      childAspectRatio: 0.62,
                      children: [
                        for (final product in store.visibleProducts)
                          ProductCard(
                            manageMode: isManager,
                            product: product,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    ProductScreen(productId: product.productId),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}


class _ManagerStoreStats extends StatelessWidget {
  const _ManagerStoreStats({required this.store});

  final StoreController store;

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    final variants = store.products.expand((product) => product.variants).toList();
    final low = variants.where((variant) => variant.stock <= 2).length;
    return StatGrid(tiles: [
      StatTile(
        label: 'To pack',
        value: '${store.ordersToPack}',
        icon: Icons.inventory_2_outlined,
        caption: 'paid orders waiting',
        visual: StripedProgress(fraction: store.orders.isEmpty ? 0 : store.ordersToPack / store.orders.length, color: AppColors.warning),
      ),
      StatTile(
        label: 'Revenue',
        value: formatPkr(store.revenueMinor).replaceFirst('.00', ''),
        icon: Icons.payments_outlined,
        caption: 'paid, excluding refunds',
        visual: StripedProgress(fraction: store.orders.isEmpty ? 0 : 1, color: AppColors.success),
      ),
      StatTile(
        label: 'Low stock',
        value: '$low',
        icon: Icons.warning_amber_rounded,
        caption: 'options with 2 or fewer',
        visual: StripedProgress(fraction: variants.isEmpty ? 0 : low / variants.length, color: AppColors.danger),
      ),
      StatTile(
        label: 'Products',
        value: '${store.products.length}',
        icon: Icons.storefront_outlined,
        caption: '${variants.length} sizes and options',
        visual: MiniBars(values: [for (final variant in variants) variant.stock], color: brand),
      ),
    ]);
  }
}

class _FulfilmentCard extends StatelessWidget {
  const _FulfilmentCard({required this.toPack, required this.onOpen});

  final int toPack;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final urgent = toPack > 0;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        color: urgent ? const Color(0xFFFFF7ED) : Colors.white.withValues(alpha: 0.85),
        border: Border.all(color: urgent ? AppColors.warning : Colors.white, width: urgent ? 1.5 : 1.2),
        boxShadow: AppShadows.card,
      ),
      child: Row(children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(shape: BoxShape.circle, color: (urgent ? AppColors.warning : AppColors.success).withValues(alpha: 0.15)),
          child: Icon(urgent ? Icons.inventory_2_outlined : Icons.check_circle_outline, color: urgent ? AppColors.warning : AppColors.success),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              urgent ? '$toPack order${toPack == 1 ? '' : 's'} to pack' : 'All orders fulfilled',
              style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800, fontSize: 16),
            ),
            Text(
              urgent ? 'Customers have paid. Pack and ship them next.' : 'New paid orders will appear here.',
              style: const TextStyle(color: AppColors.inkSoft),
            ),
          ]),
        ),
        const SizedBox(width: AppSpacing.sm),
        urgent
            ? FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.night, minimumSize: const Size(48, 48)),
                onPressed: onOpen,
                child: const Text('Fulfil now'),
              )
            : TextButton(style: TextButton.styleFrom(foregroundColor: AppColors.night), onPressed: onOpen, child: const Text('View')),
      ]),
    );
  }
}
