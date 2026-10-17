// Store owner: catalogue, cart, mock-gateway checkout with duplicate-tap protection, and the latest receipt
import 'package:flutter/foundation.dart';

import '../../models/orderModel.dart';
import '../../models/productModel.dart';
import '../../services/api/apiClient.dart';
import '../../services/store/storeService.dart';
import '../../services/sync/syncService.dart';
import '../shared/errorText.dart';

class PaymentOption {
  const PaymentOption(this.token, this.label, this.hint);

  final String token;
  final String label;
  final String hint;
}

const paymentOptions = [
  PaymentOption(
    'tok_success',
    'Test card — approved',
    'Simulates a successful payment.',
  ),
  PaymentOption(
    'tok_declined',
    'Test card — declined',
    'Simulates a bank decline.',
  ),
  PaymentOption(
    'tok_capture_fail',
    'Test card — capture fails',
    'Authorised, then fails to capture.',
  ),
];

class StoreController extends ChangeNotifier {
  StoreController(this._store);

  final StoreService _store;

  List<Product> products = [];
  List<CartLine> cart = [];
  bool isLoading = false;
  bool fromCache = false;
  bool isCheckingOut = false;
  String? errorMessage;
  String? checkoutError;
  OrderReceipt? lastReceipt;
  String? _pendingOrderId;

  static const categories = ['All', 'Apparel', 'Accessories', 'Digital'];
  int categoryIndex = 0;

  void setCategory(int index) {
    categoryIndex = index;
    notifyListeners();
  }

  List<Product> get visibleProducts => categoryIndex == 0
      ? products
      : products
            .where(
              (product) =>
                  product.category == categories[categoryIndex].toLowerCase(),
            )
            .toList();

  int get ordersToPack => orders.where((order) => order.status == 'paid' && order.nextStatuses.isNotEmpty).length;

  int get revenueMinor => orders
      .where((order) => order.status != 'cancelled' && order.status != 'refunded')
      .fold(0, (sum, order) => sum + order.totalMinor);

  int get cartCount => cart.fold(0, (sum, line) => sum + line.quantity);
  int get cartTotalMinor => cart.fold(0, (sum, line) => sum + line.totalMinor);

  Future<void> load() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final loaded = await _store.fetchProducts();
      products = loaded.value;
      fromCache = loaded.fromCache;
    } catch (error) {
      errorMessage = describeError(error);
    }
    isLoading = false;
    notifyListeners();
  }

  void addToCart(Product product, ProductVariant variant, int quantity) {
    final index = cart.indexWhere(
      (line) => line.variant.variantId == variant.variantId,
    );
    if (index >= 0) {
      cart[index] = cart[index].withQuantity(
        (cart[index].quantity + quantity).clamp(1, 10),
      );
    } else {
      cart = [
        ...cart,
        CartLine(product: product, variant: variant, quantity: quantity),
      ];
    }
    _pendingOrderId = null;
    notifyListeners();
  }

  void setQuantity(CartLine line, int quantity) {
    cart = [
      for (final item in cart)
        if (item.variant.variantId != line.variant.variantId)
          item
        else if (quantity > 0)
          item.withQuantity(quantity.clamp(1, 10)),
    ];
    _pendingOrderId = null;
    notifyListeners();
  }

  Future<bool> checkout({
    required String? discountCode,
    required String paymentToken,
  }) async {
    if (isCheckingOut || cart.isEmpty) return false;
    isCheckingOut = true;
    checkoutError = null;
    notifyListeners();
    _pendingOrderId ??= SyncService.newId('ord');
    try {
      final code = discountCode?.trim();
      lastReceipt = await _store.checkout(
        orderId: _pendingOrderId!,
        lines: cart,
        discountCode: code == null || code.isEmpty ? null : code.toUpperCase(),
        paymentToken: paymentToken,
      );
      cart = [];
      _pendingOrderId = null;
      await load();
      return true;
    } catch (error) {
      checkoutError = describeError(error);
      if (!(error is ApiException && error.isNetwork)) _pendingOrderId = null;
      return false;
    } finally {
      isCheckingOut = false;
      notifyListeners();
    }
  }

  Future<String?> changePrice(String variantId, String pkrText, DateTime effectiveFrom) async {
    final value = double.tryParse(pkrText.trim());
    if (value == null || value < 0) return 'Enter a price in PKR, for example 4500';
    try {
      await _store.schedulePrice(variantId, (value * 100).round(), effectiveFrom);
      await load();
      return null;
    } catch (error) {
      return describeError(error);
    }
  }

  Future<String> saveReceipt(OrderReceipt receipt) =>
      _store.saveReceiptPdf(receipt);

  List<OrderSummary> orders = [];
  bool isLoadingOrders = false;
  bool ordersFromCache = false;
  String? ordersError;
  String? updatingOrderId;

  Future<void> loadOrders() async {
    isLoadingOrders = true;
    ordersError = null;
    notifyListeners();
    try {
      final loaded = await _store.fetchOrders();
      orders = loaded.value;
      ordersFromCache = loaded.fromCache;
    } catch (error) {
      ordersError = describeError(error);
    }
    isLoadingOrders = false;
    notifyListeners();
  }

  Future<String?> updateOrder(OrderSummary order, String status) async {
    if (updatingOrderId != null) return null;
    updatingOrderId = order.orderId;
    notifyListeners();
    try {
      await _store.changeOrderStatus(order.orderId, status);
      await loadOrders();
      return null;
    } catch (error) {
      return describeError(error);
    } finally {
      updatingOrderId = null;
      notifyListeners();
    }
  }
}
