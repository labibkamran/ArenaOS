// Product detail: variant picker, quantity and add-to-cart with confirmation feedback
import 'package:flutter/material.dart';

import '../../components/layout/glassSheet.dart';

import '../../components/layout/appTopBar.dart';
import '../../components/shared/appToast.dart';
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
      appBar: AppTopBar(
        title: 'Product',
        actions: [
          ListenableBuilder(
            listenable: store,
            builder: (context, _) => IconButton(
              tooltip: store.cartCount == 0 ? 'Cart is empty' : 'Cart, ${store.cartCount} items',
              icon: Badge(
                isLabelVisible: store.cartCount > 0,
                label: Text('${store.cartCount}'),
                backgroundColor: AppColors.danger,
                child: const Icon(Icons.shopping_cart_outlined),
              ),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())),
            ),
          ),
        ],
      ),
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
            final brand = Theme.of(context).colorScheme.primary;
            final textTheme = Theme.of(context).textTheme;
            final icon = switch (product.category) {
              'apparel' => Icons.checkroom,
              'digital' => Icons.wallpaper,
              _ => Icons.shopping_bag_outlined,
            };
            return ListView(
              padding: const EdgeInsets.all(AppSpacing.md),
              children: [
                Container(
                  height: 180,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppSpacing.radius),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.night, Color.lerp(AppColors.steel, brand, 0.6)!],
                    ),
                  ),
                  child: Icon(icon, size: 88, color: Colors.white, semanticLabel: product.category),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(product.name, style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink)),
                const SizedBox(height: 4),
                Text(
                  '${product.category[0].toUpperCase()}${product.category.substring(1)} · from ${formatPkr(product.fromPriceMinor)}',
                  style: textTheme.bodyMedium?.copyWith(color: AppColors.inkSoft),
                ),
                const SizedBox(height: AppSpacing.lg),
                Text('Choose an option', style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                const SizedBox(height: AppSpacing.sm),
                VariantPicker(
                  variants: product.variants,
                  selected: selected,
                  onSelected: (variant) => setState(() => _variant = variant),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(children: [
                  Text('Quantity', style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                  const Spacer(),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: Colors.white),
                    ),
                    child: Row(children: [
                      IconButton(
                        tooltip: 'Decrease quantity',
                        icon: const Icon(Icons.remove),
                        onPressed: _quantity > 1 ? () => setState(() => _quantity--) : null,
                      ),
                      SizedBox(
                        width: 28,
                        child: Text('$_quantity', textAlign: TextAlign.center, style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                      ),
                      IconButton(
                        tooltip: 'Increase quantity',
                        icon: const Icon(Icons.add),
                        onPressed: _quantity < maxQuantity ? () => setState(() => _quantity++) : null,
                      ),
                    ]),
                  ),
                ]),
                const SizedBox(height: AppSpacing.lg),
                if (AppScope.of(context).auth.user?.isClubManager ?? false)
                  _PriceEditor(variant: selected)
                else if (selected == null)
                  const Text('All options are sold out.')
                else
                  PrimaryButton(
                    label: 'Add to cart · ${formatPkr(selected.priceMinor * _quantity)}',
                    icon: Icons.add_shopping_cart,
                    onPressed: () {
                      store.addToCart(product, selected, _quantity);
                      showAppToast(
                        context,
                        icon: Icons.add_shopping_cart,
                        iconColor: const Color(0xFF4ADE80),
                        title: 'Added to cart',
                        message: '${product.name} · ${selected.label} × $_quantity',
                        actionLabel: 'View cart',
                        onAction: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())),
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

class _PriceEditor extends StatefulWidget {
  const _PriceEditor({required this.variant});

  final ProductVariant? variant;

  @override
  State<_PriceEditor> createState() => _PriceEditorState();
}

class _PriceEditorState extends State<_PriceEditor> {
  final _price = TextEditingController();
  DateTime _from = DateTime.now();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final variant = widget.variant;
    if (variant == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await AppScope.of(context).store.changePrice(variant.variantId, _price.text, _from);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) {
      showAppToast(
        context,
        icon: Icons.sell_outlined,
        iconColor: const Color(0xFF4ADE80),
        title: 'Price updated',
        message: '${variant.label} now PKR ${_price.text.trim()} from ${_from.toLocal().toString().substring(0, 16)}',
      );
      _price.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final variant = widget.variant;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.8),
        borderRadius: BorderRadius.circular(AppSpacing.radius),
        border: Border.all(color: Colors.white),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Icon(Icons.tune, color: AppColors.ink),
          const SizedBox(width: AppSpacing.sm),
          Text('Manage this product', style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: AppColors.ink)),
        ]),
        const SizedBox(height: 4),
        Text(
          variant == null ? 'Select an option above to change its price.' : 'Change the price of ${variant.label} (now ${formatPkr(variant.priceMinor)}).',
          style: textTheme.bodyMedium?.copyWith(color: AppColors.inkSoft),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _price,
          enabled: variant != null && !_busy,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: 'New price (PKR)', hintText: 'e.g. 4200', prefixIcon: const Icon(Icons.sell_outlined), errorText: _error),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.night),
          onPressed: variant == null
              ? null
              : () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _from,
                    firstDate: DateTime.now().subtract(const Duration(days: 1)),
                    lastDate: DateTime(2028, 12, 31),
                    helpText: 'Price applies from',
                  );
                  if (picked != null) setState(() => _from = picked);
                },
          icon: const Icon(Icons.event),
          label: Text('Applies from ${_from.toLocal().toString().substring(0, 10)}'),
        ),
        const SizedBox(height: AppSpacing.sm),
        PrimaryButton(label: 'Save price', icon: Icons.check, isBusy: _busy, onPressed: variant == null ? null : _apply),
        const SizedBox(height: AppSpacing.sm),
        Text('Stock shown above updates live after every sale or refund.', style: textTheme.bodySmall?.copyWith(color: AppColors.inkSoft)),
      ]),
    );
  }
}
