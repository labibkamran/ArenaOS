// Variant chooser tiles: size and colour, price and stock left; the selected tile is outlined, sold-out tiles are disabled and labelled
import 'package:flutter/material.dart';

import '../../models/productModel.dart';
import '../../theme/appTheme.dart';

class VariantPicker extends StatelessWidget {
  const VariantPicker({super.key, required this.variants, required this.selected, required this.onSelected});

  final List<ProductVariant> variants;
  final ProductVariant? selected;
  final ValueChanged<ProductVariant> onSelected;

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final variant in variants)
          Semantics(
            button: true,
            selected: selected?.variantId == variant.variantId,
            enabled: variant.inStock,
            label: '${variant.label}, ${formatPkr(variant.priceMinor)}, ${variant.inStock ? '${variant.stock} left' : 'sold out'}',
            excludeSemantics: true,
            child: GestureDetector(
              onTap: variant.inStock ? () => onSelected(variant) : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 140,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: variant.inStock ? Colors.white.withValues(alpha: 0.85) : Colors.white.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                  border: Border.all(
                    color: selected?.variantId == variant.variantId ? brand : Colors.white,
                    width: selected?.variantId == variant.variantId ? 2.5 : 1.2,
                  ),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(variant.size, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: AppColors.ink))),
                    if (selected?.variantId == variant.variantId) Icon(Icons.check_circle, color: brand, size: 20),
                  ]),
                  Text(variant.color, style: const TextStyle(color: AppColors.inkSoft)),
                  const SizedBox(height: 6),
                  Text(formatPkr(variant.priceMinor), style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                  Text(
                    variant.inStock ? '${variant.stock} left' : 'Sold out',
                    style: TextStyle(color: variant.inStock ? AppColors.success : AppColors.danger, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ]),
              ),
            ),
          ),
      ],
    );
  }
}
