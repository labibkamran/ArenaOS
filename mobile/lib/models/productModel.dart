// Store catalogue, cart lines and the signed order receipt
class ProductVariant {
  const ProductVariant({required this.variantId, required this.size, required this.color, required this.priceMinor, required this.stock});

  final String variantId;
  final String size;
  final String color;
  final int priceMinor;
  final int stock;

  bool get inStock => stock > 0;
  String get label => '$size · $color';

  factory ProductVariant.fromJson(Map<String, dynamic> json) => ProductVariant(
        variantId: json['variant_id'] as String,
        size: json['size'] as String,
        color: json['color'] as String,
        priceMinor: json['price_minor'] as int,
        stock: json['stock'] as int,
      );
}

class Product {
  const Product({required this.productId, required this.name, required this.category, required this.variants});

  final String productId;
  final String name;
  final String category;
  final List<ProductVariant> variants;

  int get fromPriceMinor => variants.map((variant) => variant.priceMinor).reduce((a, b) => a < b ? a : b);

  factory Product.fromJson(Map<String, dynamic> json) => Product(
        productId: json['product_id'] as String,
        name: json['name'] as String,
        category: json['category'] as String,
        variants: [for (final variant in json['variants'] as List) ProductVariant.fromJson(variant as Map<String, dynamic>)],
      );
}

class CartLine {
  const CartLine({required this.product, required this.variant, required this.quantity});

  final Product product;
  final ProductVariant variant;
  final int quantity;

  int get totalMinor => variant.priceMinor * quantity;

  CartLine withQuantity(int value) => CartLine(product: product, variant: variant, quantity: value);
}

class ReceiptLine {
  const ReceiptLine({required this.variantId, required this.quantity, required this.unitPriceMinor});

  final String variantId;
  final int quantity;
  final int unitPriceMinor;
}

class OrderReceipt {
  const OrderReceipt({
    required this.orderId,
    required this.lines,
    required this.subtotalMinor,
    required this.discountMinor,
    required this.totalMinor,
    required this.paidAt,
    required this.signature,
    required this.pdfBase64,
  });

  final String orderId;
  final List<ReceiptLine> lines;
  final int subtotalMinor;
  final int discountMinor;
  final int totalMinor;
  final String paidAt;
  final String signature;
  final String pdfBase64;

  factory OrderReceipt.fromJson(Map<String, dynamic> json) {
    final receipt = json['receipt'] as Map<String, dynamic>;
    final payload = receipt['payload'] as Map<String, dynamic>;
    return OrderReceipt(
      orderId: payload['order_id'] as String,
      lines: [
        for (final item in payload['items'] as List)
          ReceiptLine(
            variantId: item['variant_id'] as String,
            quantity: item['quantity'] as int,
            unitPriceMinor: item['unit_price_minor'] as int,
          ),
      ],
      subtotalMinor: payload['subtotal_minor'] as int,
      discountMinor: payload['discount_minor'] as int,
      totalMinor: payload['total_minor'] as int,
      paidAt: payload['paid_at'] as String,
      signature: receipt['signature'] as String,
      pdfBase64: receipt['pdf_base64'] as String,
    );
  }
}

String formatPkr(int minor) => 'PKR ${(minor / 100).toStringAsFixed(2)}';
