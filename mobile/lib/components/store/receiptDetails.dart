// Receipt body: order id, paid time, lines, totals and the HMAC signature reference
import 'package:flutter/material.dart';

import '../../models/productModel.dart';
import '../../theme/appTheme.dart';

class ReceiptDetails extends StatelessWidget {
  const ReceiptDetails({super.key, required this.receipt});

  final OrderReceipt receipt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget row(String label, String value, {bool bold = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            Expanded(child: Text(label)),
            Text(value, style: bold ? theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold) : null),
          ]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Order ${receipt.orderId}', style: theme.textTheme.titleMedium),
            Text('Paid ${receipt.paidAt}', style: theme.textTheme.bodySmall),
            const Divider(),
            for (final line in receipt.lines) row('${line.variantId} × ${line.quantity}', formatPkr(line.unitPriceMinor * line.quantity)),
            const Divider(),
            row('Subtotal', formatPkr(receipt.subtotalMinor)),
            row('Discount', '− ${formatPkr(receipt.discountMinor)}'),
            row('Total paid', formatPkr(receipt.totalMinor), bold: true),
            const SizedBox(height: AppSpacing.sm),
            Text('Signature ${receipt.signature.substring(0, 16)}…', style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}
