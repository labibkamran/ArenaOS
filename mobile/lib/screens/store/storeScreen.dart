// Store tab: catalogue list with cart shortcut and loading, empty, cached and error states
import 'package:flutter/material.dart';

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
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => AppScope.of(context).store.load(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => Scaffold(
        floatingActionButton: store.cart.isEmpty
            ? null
            : FloatingActionButton.extended(
                onPressed: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const CartScreen())),
                icon: const Icon(Icons.shopping_cart),
                label: Text('Cart (${store.cartCount})'),
              ),
        backgroundColor: Colors.transparent,
        body: AuroraCanvas(
          child: RefreshIndicator(
            onRefresh: store.load,
            child: ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                _StoreHero(
                  tenantName:
                      AppScope.of(context).auth.home?.tenant?.name ?? 'Club',
                  onOrders: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const OrdersScreen()),
                  ),
                ),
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
                else if (store.products.isEmpty)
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
                        for (final product in store.products)
                          ProductCard(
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

class _StoreHero extends StatelessWidget {
  const _StoreHero({required this.tenantName, required this.onOrders});

  final String tenantName;
  final VoidCallback onOrders;

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppSpacing.radius + 4),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.night, Color.lerp(AppColors.steel, brand, 0.55)!],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
        boxShadow: AppShadows.card,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$tenantName store',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Official kit, accessories and digital items',
                  style: TextStyle(color: AppColors.onGlassMuted),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              backgroundColor: Colors.white.withValues(alpha: 0.14),
              side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
            ),
            onPressed: onOrders,
            icon: const Icon(Icons.receipt_long, size: 18),
            label: const Text('Orders'),
          ),
        ],
      ),
    );
  }
}
