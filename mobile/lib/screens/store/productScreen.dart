// Product detail: variant picker, quantity and add-to-cart with confirmation feedback
import 'package:flutter/material.dart';

import '../../components/layout/glassSheet.dart';

import '../../components/layout/appTopBar.dart';
import '../../components/shared/messageView.dart';
import '../../components/shared/primaryButton.dart';
import '../../components/store/variantPicker.dart';
import '../../models/productModel.dart';
import '../../state/appScope.dart';
import '../../theme/appTheme.dart';
import 'cartScreen.dart';

class ProductScreen extends StatefulWidget {
  const ProductScreen({super.key, required this.productId});

  final String productId;

  @override
  State<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends State<ProductScreen> {
  ProductVariant? _variant;
  int _quantity = 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final store = AppScope.of(context).store;
      if (store.products.isEmpty) store.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    return Scaffold(
      appBar: const AppTopBar(title: 'Product'),
      body: GlassSheet(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final matches = store.products.where(
              (product) => product.productId == widget.productId,
            );
            if (matches.isEmpty) {
              return store.isLoading
                  ? const MessageView.loading()
                  : const MessageView(
                      icon: Icons.search_off,
                      title: 'Product not found',
                    );
            }
            final product = matches.first;
            final selected =
                _variant ??
                product.variants
                    .where((variant) => variant.inStock)
                    .firstOrNull;
            final maxQuantity = selected == null
                ? 1
                : selected.stock.clamp(1, 10);
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Text(
                  product.name,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(
                  product.category,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Choose an option',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.sm),
                VariantPicker(
                  variants: product.variants,
                  selected: selected,
                  onSelected: (variant) => setState(() => _variant = variant),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    const Text('Quantity'),
                    const Spacer(),
                    IconButton(
                      tooltip: 'Decrease quantity',
                      icon: const Icon(Icons.remove),
                      onPressed: _quantity > 1
                          ? () => setState(() => _quantity--)
                          : null,
                    ),
                    Text(
                      '$_quantity',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    IconButton(
                      tooltip: 'Increase quantity',
                      icon: const Icon(Icons.add),
                      onPressed: _quantity < maxQuantity
                          ? () => setState(() => _quantity++)
                          : null,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (selected == null)
                  const Text('All options are sold out.')
                else
                  PrimaryButton(
                    label:
                        'Add to cart · ${formatPkr(selected.priceMinor * _quantity)}',
                    icon: Icons.add_shopping_cart,
                    onPressed: () {
                      store.addToCart(product, selected, _quantity);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Added ${product.name} (${selected.label}) to your cart.',
                          ),
                          action: SnackBarAction(
                            label: 'View cart',
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const CartScreen(),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
