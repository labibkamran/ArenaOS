// Pinned merchandise showcase on the match page with a shop action
import 'package:flutter/material.dart';

import '../../models/matchModel.dart';
import '../../models/productModel.dart';

class PinnedProductCard extends StatelessWidget {
  const PinnedProductCard({super.key, required this.product, required this.onShop});

  final PinnedProduct product;
  final VoidCallback onShop;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.shopping_bag_outlined, semanticLabel: 'Featured product'),
        title: Text(product.name),
        subtitle: Text('Featured for this match · from ${formatPkr(product.fromPriceMinor)}'),
        trailing: FilledButton.tonal(onPressed: onShop, child: const Text('Shop')),
      ),
    );
  }
}
