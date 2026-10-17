// Orders: customers track their orders; the selling club moves them through packed/shipped/delivered or refunds
import 'package:flutter/material.dart';

import '../../components/shared/screenHeader.dart';
import '../../theme/appTheme.dart';

import '../../components/layout/auroraCanvas.dart';

import '../../components/layout/appTopBar.dart';
import '../../components/shared/messageView.dart';
import '../../components/shared/noticeBanner.dart';
import '../../components/store/orderTile.dart';
import '../../models/orderModel.dart';
import '../../state/appScope.dart';
import '../../state/store/storeController.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => AppScope.of(context).store.loadOrders(),
    );
  }

  Future<void> _act(
    StoreController store,
    OrderSummary order,
    String status,
  ) async {
    final isRefund = status == 'cancelled' || status == 'refunded';
    if (isRefund) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('${orderActionLabels[status]}?'),
          content: const Text(
            'The customer is refunded through the payment gateway. This cannot be undone.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep order'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(orderActionLabels[status]!),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    final error = await store.updateOrder(order, status);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error ?? 'Order ${order.orderId} is now $status.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    return Scaffold(
      appBar: const AppTopBar(title: 'Orders'),
      body: AuroraCanvas(
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) => RefreshIndicator(
            onRefresh: store.loadOrders,
            child: ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.xl),
              children: [
                ScreenHeader(
                  title: 'Orders',
                  subtitle: store.orders.any((order) => order.nextStatuses.isNotEmpty)
                      ? 'Pack, ship and deliver club orders, or refund them.'
                      : 'Track your purchases and their delivery status.',
                ),
                if (store.ordersFromCache)
                  const NoticeBanner(
                    message:
                        'You are offline. Showing orders saved on this device.',
                  ),
                if (store.ordersError != null)
                  MessageView(
                    icon: Icons.wifi_off,
                    title: 'Could not load orders',
                    message: store.ordersError,
                    actionLabel: 'Retry',
                    onAction: store.loadOrders,
                  )
                else if (store.isLoadingOrders && store.orders.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 48),
                    child: MessageView.loading(title: 'Loading orders…'),
                  )
                else if (store.orders.isEmpty)
                  const MessageView(
                    icon: Icons.receipt_long,
                    title: 'No orders yet',
                    message: 'Orders you place in the store appear here.',
                  )
                else
                  for (final order in store.orders)
                    OrderTile(
                      order: order,
                      isBusy: store.updatingOrderId == order.orderId,
                      onAction: (status) => _act(store, order, status),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
