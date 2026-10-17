// Cart line with labelled quantity stepper and remove action
import 'package:flutter/material.dart';

import '../../models/productModel.dart';

class CartLineTile extends StatelessWidget {
  const CartLineTile({super.key, required this.line, required this.onQuantity});

  final CartLine line;
  final ValueChanged<int> onQuantity;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: ListTile(
          title: Text(line.product.name),
          subtitle: Text('${line.variant.label} · ${formatPkr(line.totalMinor)}'),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: line.quantity == 1 ? 'Remove from cart' : 'Decrease quantity',
                icon: Icon(line.quantity == 1 ? Icons.delete_outline : Icons.remove),
                onPressed: () => onQuantity(line.quantity - 1),
              ),
              Text('${line.quantity}', semanticsLabel: 'Quantity ${line.quantity}'),
              IconButton(
                tooltip: 'Increase quantity',
                icon: const Icon(Icons.add),
                onPressed: line.quantity < 10 ? () => onQuantity(line.quantity + 1) : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
