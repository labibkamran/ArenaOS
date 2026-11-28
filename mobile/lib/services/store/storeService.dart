// Catalogue and checkout requests plus saving the server-generated PDF receipt to device storage
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../models/orderModel.dart';
import '../../models/productModel.dart';
import '../api/apiClient.dart';

class StoreService {
  StoreService(this._api);

  final ApiClient _api;

  Future<Loaded<List<Product>>> fetchProducts() async {
    final result = await _api.getWithCache('/api/v1/products');
    final products = [for (final item in result.data['products'] as List) Product.fromJson(item as Map<String, dynamic>)];
    return Loaded(products, fromCache: result.fromCache);
  }

  Future<OrderReceipt> checkout({
    required String orderId,
    required List<CartLine> lines,
    required String? discountCode,
    required String paymentToken,
  }) async {
    final body = await _api.post('/api/v1/checkout', {
      'order_id': orderId,
      'items': [
        for (final line in lines) {'variant_id': line.variant.variantId, 'quantity': line.quantity},
      ],
      'discount_code': discountCode,
      'payment_token': paymentToken,
    });
    return OrderReceipt.fromJson(body);
  }

  Future<Loaded<List<OrderSummary>>> fetchOrders() async {
    final result = await _api.getWithCache('/api/v1/orders');
    return Loaded([for (final item in result.data['orders'] as List) OrderSummary.fromJson(item as Map<String, dynamic>)], fromCache: result.fromCache);
  }

  Future<void> changeOrderStatus(String orderId, String status) => _api.post('/api/v1/orders/$orderId/status', {'status': status});

  Future<void> schedulePrice(String variantId, int priceMinor, DateTime effectiveFrom) => _api.post(
        '/api/v1/variants/$variantId/price-schedule',
        {'price_minor': priceMinor, 'effective_from': '${effectiveFrom.toUtc().toIso8601String().split('.').first}Z'},
      );

  Future<String> saveReceiptPdf(OrderReceipt receipt) async {
    final bytes = base64Decode(receipt.pdfBase64);
    final paidDate = receipt.paidAt.length >= 10 ? receipt.paidAt.substring(0, 10) : 'undated';
    final safeOrder = receipt.orderId.toLowerCase().replaceAll(RegExp(r'[^a-z0-9-]'), '-');
    final name = 'nascon-receipt-$paidDate-$safeOrder.pdf';
    try {
      final publicFolder = Directory('/storage/emulated/0/Download/ArenaOS');
      await publicFolder.create(recursive: true);
      final file = File(p.join(publicFolder.path, name));
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    } on FileSystemException {
      final directory = await getExternalStorageDirectory() ?? await getApplicationDocumentsDirectory();
      final file = File(p.join(directory.path, name));
      await file.writeAsBytes(bytes, flush: true);
      return file.path;
    }
  }

}
