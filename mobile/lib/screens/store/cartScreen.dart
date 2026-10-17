// Cart and checkout: quantities, discount code, mock payment method, confirmation and plain-language errors
import 'package:flutter/material.dart';

import '../../components/layout/glassSheet.dart';

import '../../components/layout/appTopBar.dart';
import '../../components/shared/messageView.dart';
import '../../components/shared/noticeBanner.dart';
import '../../components/shared/primaryButton.dart';
import '../../components/store/cartLineTile.dart';
import '../../models/productModel.dart';
import '../../state/appScope.dart';
import '../../state/store/storeController.dart';
import '../../theme/appTheme.dart';
import 'receiptScreen.dart';

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _discount = TextEditingController();
  String _token = paymentOptions.first.token;

  @override
  void dispose() {
    _discount.dispose();
    super.dispose();
  }

  Future<void> _pay(StoreController store) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm payment'),
        content: Text(
          'Pay ${formatPkr(store.cartTotalMinor)} before any discount with the selected test card?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Pay now'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await store.checkout(
      discountCode: _discount.text,
      paymentToken: _token,
    );
    if (ok && mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => ReceiptScreen(receipt: store.lastReceipt!),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final store = deps.store;
    return Scaffold(
      appBar: const AppTopBar(title: 'Cart'),
      body: GlassSheet(
        child: ListenableBuilder(
          listenable: Listenable.merge([store, deps.sync]),
          builder: (context, _) {
            if (store.cart.isEmpty) {
              return const MessageView(
                icon: Icons.remove_shopping_cart,
                title: 'Your cart is empty',
                message: 'Add an item from the store.',
              );
            }
            return ListView(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              children: [
                for (final line in store.cart)
                  CartLineTile(
                    line: line,
                    onQuantity: (value) => store.setQuantity(line, value),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Subtotal ${formatPkr(store.cartTotalMinor)}',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        controller: _discount,
                        textCapitalization: TextCapitalization.characters,
                        decoration: const InputDecoration(
                          labelText: 'Discount code (optional)',
                          helperText: 'Try WELCOME10 for 10% off',
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Payment method (mock gateway)',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      RadioGroup<String>(
                        groupValue: _token,
                        onChanged: (value) =>
                            setState(() => _token = value ?? _token),
                        child: Column(
                          children: [
                            for (final option in paymentOptions)
                              RadioListTile<String>(
                                value: option.token,
                                title: Text(option.label),
                                subtitle: Text(option.hint),
                              ),
                          ],
                        ),
                      ),
                      if (!deps.sync.isOnline)
                        const NoticeBanner(
                          message:
                              'Checkout needs a connection. Reconnect to pay.',
                        ),
                      if (store.checkoutError != null)
                        NoticeBanner(
                          message: store.checkoutError!,
                          kind: NoticeKind.error,
                        ),
                      const SizedBox(height: AppSpacing.sm),
                      PrimaryButton(
                        label: 'Buy now',
                        icon: Icons.lock,
                        isBusy: store.isCheckingOut,
                        onPressed: deps.sync.isOnline
                            ? () => _pay(store)
                            : null,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
