// Variant chooser showing size/colour, price and stock; sold-out variants are disabled and labelled
import 'package:flutter/material.dart';

import '../../models/productModel.dart';

class VariantPicker extends StatelessWidget {
  const VariantPicker({super.key, required this.variants, required this.selected, required this.onSelected});

  final List<ProductVariant> variants;
  final ProductVariant? selected;
  final ValueChanged<ProductVariant> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final variant in variants)
          ChoiceChip(
            label: Text('${variant.label}\n${formatPkr(variant.priceMinor)} · ${variant.inStock ? '${variant.stock} left' : 'Sold out'}'),
            selected: selected?.variantId == variant.variantId,
            onSelected: variant.inStock ? (_) => onSelected(variant) : null,
          ),
      ],
    );
  }
}
