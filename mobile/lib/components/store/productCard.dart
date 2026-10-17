// Catalogue row: product name, category, starting price and availability
import 'package:flutter/material.dart';

import '../../models/productModel.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final available = product.variants.any((variant) => variant.inStock);
    final icon = switch (product.category) {
      'apparel' => Icons.checkroom,
      'digital' => Icons.wallpaper,
      _ => Icons.shopping_bag_outlined,
    };
    return Card(
      child: ListTile(
        leading: Icon(icon, size: 32, semanticLabel: product.category),
        title: Text(product.name),
        subtitle: Text('${product.category} · from ${formatPkr(product.fromPriceMinor)}${available ? '' : ' · Sold out'}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}
