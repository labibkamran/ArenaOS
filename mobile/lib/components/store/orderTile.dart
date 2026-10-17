// Order row with lifecycle status label and the next-status actions available to the club
import 'package:flutter/material.dart';

import '../../models/orderModel.dart';
import '../../models/productModel.dart';
import '../../theme/appTheme.dart';
import '../shared/statusLabel.dart';

const orderActionLabels = {
  'packed': 'Mark packed',
  'shipped': 'Mark shipped',
  'delivered': 'Mark delivered',
  'cancelled': 'Cancel & refund',
  'refunded': 'Refund',
};

StatusLabel orderStatusLabel(String status) => switch (status) {
      'paid' => const StatusLabel(text: 'Paid', icon: Icons.payments, color: AppColors.success),
      'packed' => const StatusLabel(text: 'Packed', icon: Icons.inventory_2, color: AppColors.warning),
      'shipped' => const StatusLabel(text: 'Shipped', icon: Icons.local_shipping, color: AppColors.warning),
      'delivered' => const StatusLabel(text: 'Delivered', icon: Icons.check_circle, color: AppColors.success),
      _ => StatusLabel(text: status[0].toUpperCase() + status.substring(1), icon: Icons.undo, color: AppColors.danger),
    };

class OrderTile extends StatelessWidget {
  const OrderTile({super.key, required this.order, required this.isBusy, required this.onAction});

  final OrderSummary order;
  final bool isBusy;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(child: Text(order.orderId, style: theme.textTheme.titleSmall, overflow: TextOverflow.ellipsis)),
              orderStatusLabel(order.status),
            ]),
            const SizedBox(height: AppSpacing.xs),
            Text('${order.itemCount} item(s) · ${formatPkr(order.totalMinor)}${order.isMine ? ' · your order' : ''}'),
            if (order.nextStatuses.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              if (isBusy)
                const LinearProgressIndicator()
              else
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final status in order.nextStatuses)
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: status == 'cancelled' || status == 'refunded' ? AppColors.danger : AppColors.night,
                          backgroundColor: Colors.white.withValues(alpha: 0.85),
                          side: BorderSide(color: status == 'cancelled' || status == 'refunded' ? AppColors.danger : Colors.white),
                        ),
                        onPressed: () => onAction(status),
                        icon: Icon(
                          switch (status) {
                            'packed' => Icons.inventory_2_outlined,
                            'shipped' => Icons.local_shipping_outlined,
                            'delivered' => Icons.check_circle_outline,
                            _ => Icons.undo,
                          },
                          size: 18,
                        ),
                        label: Text(orderActionLabels[status] ?? status, style: const TextStyle(fontWeight: FontWeight.w700)),
                      ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
