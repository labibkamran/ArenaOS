// Store tab: catalogue list with cart shortcut and loading, empty, cached and error states
import 'package:flutter/material.dart';

import '../../models/productModel.dart';

import '../../components/shared/statTile.dart';

import '../../components/shared/primaryButton.dart';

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
                _ManagerStoreStats(store: store),
                Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.sm),
                  child: PrimaryButton(
                    label: store.ordersToPack == 0 ? 'View club orders' : 'Fulfil orders · ${store.ordersToPack} to pack',
                    icon: Icons.inventory_2_outlined,
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrdersScreen())),
                  ),
                ),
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
