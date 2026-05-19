class DeliveryOrder {
  final int id;
  final String storeName;
  final String clientName;
  final String clientPhone;
  final String clientAddress;
  final String brand;
  final String weight;
  final int quantity;
  final double totalPrice;
  final String currency;
  String status;
  final String? notes;
  final DateTime? createdAt;

  DeliveryOrder({
    required this.id,
    required this.storeName,
    required this.clientName,
    required this.clientPhone,
    required this.clientAddress,
    required this.brand,
    required this.weight,
    required this.quantity,
    required this.totalPrice,
    required this.currency,
    required this.status,
    this.notes,
    this.createdAt,
  });

  factory DeliveryOrder.fromJson(Map<String, dynamic> j) => DeliveryOrder(
    id: j['id'] as int,
    storeName: j['storeName'] ?? '',
    clientName: j['clientName'] ?? '',
    clientPhone: j['clientPhone'] ?? '',
    clientAddress: j['clientAddress'] ?? '',
    brand: j['brand'] ?? '',
    weight: j['weight'] ?? '',
    quantity: (j['quantity'] as num?)?.toInt() ?? 1,
    totalPrice: (j['totalPrice'] as num?)?.toDouble() ?? 0,
    currency: j['currency'] ?? 'XOF',
    status: j['status'] ?? 'pending',
    notes: j['notes'],
    createdAt: j['createdAt'] != null ? DateTime.tryParse(j['createdAt']) : null,
  );
}
