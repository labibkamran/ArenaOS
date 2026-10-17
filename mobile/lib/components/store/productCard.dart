// Glass product tile: gradient artwork panel with category icon, name, category, starting price and stock status
import 'package:flutter/material.dart';

import '../../models/productModel.dart';
import '../../theme/appTheme.dart';
import '../shared/statusLabel.dart';

StatusLabel _stockLabel(Product product) {
  final total = product.variants.fold<int>(0, (sum, variant) => sum + variant.stock);
  final lowest = product.variants.map((variant) => variant.stock).fold<int>(1 << 30, (min, value) => value < min ? value : min);
  if (total == 0) return const StatusLabel(text: 'Out of stock', icon: Icons.block, color: AppColors.danger);
  if (lowest <= 2) return StatusLabel(text: '$total in stock · low', icon: Icons.warning_amber_rounded, color: AppColors.warning);
  return StatusLabel(text: '$total in stock', icon: Icons.inventory_2_outlined, color: AppColors.success);
}

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product, required this.onTap, this.manageMode = false});

  final Product product;
  final VoidCallback onTap;
  final bool manageMode;

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    final textTheme = Theme.of(context).textTheme;
    final available = product.variants.any((variant) => variant.inStock);
    final icon = switch (product.category) {
      'apparel' => Icons.checkroom,
      'digital' => Icons.wallpaper,
      _ => Icons.shopping_bag_outlined,
    };
    return Semantics(
      button: true,
      label: '${product.name}, ${product.category}, from ${formatPkr(product.fromPriceMinor)}, ${available ? 'in stock' : 'sold out'}',
      excludeSemantics: true,
      child: Container(
        decoration: AppGlass.card(),
        clipBehavior: Clip.antiAlias,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm + 2),
                        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [AppColors.night, Color.lerp(AppColors.steel, brand, 0.6)!]),
                      ),
                      child: Icon(icon, size: 48, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(product.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: textTheme.titleSmall?.copyWith(color: AppColors.ink, height: 1.2)),
                  const SizedBox(height: 2),
                  Text('From ${formatPkr(product.fromPriceMinor)}', style: textTheme.titleMedium?.copyWith(color: AppColors.ink, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  if (manageMode)
                    _stockLabel(product)
                  else if (available)
                    const StatusLabel(text: 'In stock', icon: Icons.check_circle, color: AppColors.success)
                  else
                    const StatusLabel(text: 'Sold out', icon: Icons.block, color: AppColors.danger),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
