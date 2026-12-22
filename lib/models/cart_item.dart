class CartItem {
  final String id;
  final String name;
  final double price;
  final int quantity;
  final String imageUrl;
  // Special deal metadata (Party/Bulk/Takeaway), empty for normal dishes.
  final String dealId;
  final String dealType;
  final String dealTitle;
  final List<String> dealChoices;
  final List<String> dealAddons;
  final String dealPickupTime;
  final String dealBranchId;

  CartItem({
    required this.id, required this.name, required this.price,
    required this.quantity, required this.imageUrl,
    this.dealId = '', this.dealType = '', this.dealTitle = '',
    this.dealChoices = const [], this.dealAddons = const [],
    this.dealPickupTime = '', this.dealBranchId = '',
  });

  bool get isDeal => dealId.isNotEmpty;

  factory CartItem.fromJson(Map<String, dynamic> json) {
    List<String> strings(dynamic v) =>
        v is List ? v.map((e) => '$e').toList() : const [];
    return CartItem(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      imageUrl: json['imageUrl']?.toString() ?? '',
      dealId: json['dealId']?.toString() ?? '',
      dealType: json['dealType']?.toString() ?? '',
      dealTitle: json['dealTitle']?.toString() ?? '',
      dealChoices: strings(json['dealChoices']),
      dealAddons: strings(json['dealAddons']),
      dealPickupTime: json['dealPickupTime']?.toString() ?? '',
      dealBranchId: json['dealBranchId']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
      'id': id, 'name': name, 'price': price, 'quantity': quantity,
      'imageUrl': imageUrl,
      if (isDeal) ...{
        'dealId': dealId, 'dealType': dealType, 'dealTitle': dealTitle,
        'dealChoices': dealChoices, 'dealAddons': dealAddons,
        'dealPickupTime': dealPickupTime, 'dealBranchId': dealBranchId,
      },
    };

  CartItem copyWithQuantity(int quantity) => CartItem(
      id: id, name: name, price: price, quantity: quantity, imageUrl: imageUrl,
      dealId: dealId, dealType: dealType, dealTitle: dealTitle,
      dealChoices: dealChoices, dealAddons: dealAddons,
      dealPickupTime: dealPickupTime, dealBranchId: dealBranchId);

  String get title => name;
  String get category => isDeal ? 'Special Deal' : 'Food';
  double get total => price * quantity;
}
