// Order list entry with lifecycle status and the transitions the signed-in role may apply
class OrderSummary {
  const OrderSummary({
    required this.orderId,
    required this.status,
    required this.totalMinor,
    required this.createdAt,
    required this.itemCount,
    required this.isMine,
    required this.nextStatuses,
  });

  final String orderId;
  final String status;
  final int totalMinor;
  final DateTime createdAt;
  final int itemCount;
  final bool isMine;
  final List<String> nextStatuses;

  factory OrderSummary.fromJson(Map<String, dynamic> json) => OrderSummary(
        orderId: json['order_id'] as String,
        status: json['status'] as String,
        totalMinor: json['total_minor'] as int,
        createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
        itemCount: (json['items'] as List).fold<int>(0, (sum, item) => sum + (item['quantity'] as int)),
        isMine: json['is_mine'] as bool,
        nextStatuses: [for (final status in json['next_statuses'] as List) status as String],
      );
}
