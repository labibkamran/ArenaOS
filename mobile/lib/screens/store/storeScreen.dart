// Store tab: catalogue list with cart shortcut and loading, empty, cached and error states
import 'package:flutter/material.dart';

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
    WidgetsBinding.instance.addPostFrameCallback((_) => AppScope.of(context).store.load());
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
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())),
                icon: const Icon(Icons.shopping_cart),
                label: Text('Cart (${store.cartCount})'),
              ),
        body: RefreshIndicator(
          onRefresh: store.load,
          child: ListView(
            padding: const EdgeInsets.only(top: 8, bottom: 96),
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.receipt_long),
                  title: const Text('Orders'),
                  subtitle: const Text('Track your purchases and their delivery status'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OrdersScreen())),
                ),
              ),
              if (store.fromCache) const NoticeBanner(message: 'You are offline. Browsing is available; checkout needs a connection.'),
              if (store.errorMessage != null)
                MessageView(icon: Icons.wifi_off, title: 'Could not load the store', message: store.errorMessage, actionLabel: 'Retry', onAction: store.load)
              else if (store.isLoading && store.products.isEmpty)
                const Padding(padding: EdgeInsets.only(top: 48), child: MessageView.loading(title: 'Loading products…'))
              else if (store.products.isEmpty)
                const MessageView(icon: Icons.storefront_outlined, title: 'No products yet', message: 'Club merchandise will appear here.')
              else
                for (final product in store.products)
                  ProductCard(
                    product: product,
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: product.productId))),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
