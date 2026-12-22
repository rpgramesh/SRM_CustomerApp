import 'package:cloud_firestore/cloud_firestore.dart';

class DealChoiceGroup {
  final String label;
  final int choose;
  final List<String> options;
  const DealChoiceGroup({required this.label, required this.choose, required this.options});
  factory DealChoiceGroup.fromMap(Map<String, dynamic> m) => DealChoiceGroup(
        label: '${m['label'] ?? ''}',
        choose: (m['choose'] as num?)?.toInt() ?? 1,
        options: ((m['options'] as List?) ?? const []).map((e) => '$e').toList(),
      );
  Map<String, dynamic> toMap() => {'label': label, 'choose': choose, 'options': options};
}

class DealAddon {
  final String name;
  final double price;
  const DealAddon({required this.name, required this.price});
  factory DealAddon.fromMap(Map<String, dynamic> m) => DealAddon(
        name: '${m['name'] ?? ''}',
        price: (m['price'] as num?)?.toDouble() ?? 0,
      );
  Map<String, dynamic> toMap() => {'name': name, 'price': price};
}

/// Admin-published Party / Bulk / Takeaway deal (Firestore special_deals).
class SpecialDeal {
  final String id;
  final String type; // party | bulk | takeaway
  final String title;
  final String description;
  final String serves;
  final double price;
  final double? oldPrice;
  final List<String> includes;
  final List<DealChoiceGroup> choiceGroups;
  final List<DealAddon> addons;
  final String branchId; // all | cobblebank | truganina | hoppers_crossing
  final String branchName;
  final bool pickupOnly;
  final int preorderLeadHours;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final bool isActive;
  final bool isPublished;
  final String imageUrl;
  final int sortOrder;
  final bool isSample;

  const SpecialDeal({
    required this.id, required this.type, required this.title,
    this.description = '', this.serves = '', required this.price, this.oldPrice,
    this.includes = const [], this.choiceGroups = const [], this.addons = const [],
    this.branchId = 'all', this.branchName = 'All branches', this.pickupOnly = true,
    this.preorderLeadHours = 2, this.startsAt, this.endsAt,
    this.isActive = true, this.isPublished = false, this.imageUrl = '',
    this.sortOrder = 0, this.isSample = false,
  });

  String get typeLabel => switch (type) {
        'party' => 'Party Deal',
        'bulk' => 'Bulk Orders',
        _ => 'Takeaway Special',
      };

  bool get isLiveNow {
    final now = DateTime.now();
    return isActive && isPublished &&
        (startsAt == null || !startsAt!.isAfter(now)) &&
        (endsAt == null || endsAt!.isAfter(now));
  }

  bool availableAtBranch(String branch) => branchId == 'all' || branchId == branch;

  factory SpecialDeal.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      SpecialDeal.fromMap(doc.id, doc.data() ?? {});

  factory SpecialDeal.fromMap(String id, Map<String, dynamic> m) {
    DateTime? dt(dynamic v) => v is Timestamp ? v.toDate() : DateTime.tryParse('${v ?? ''}');
    return SpecialDeal(
      id: id,
      type: '${m['type'] ?? 'takeaway'}',
      title: '${m['title'] ?? ''}',
      description: '${m['description'] ?? ''}',
      serves: '${m['serves'] ?? ''}',
      price: (m['price'] as num?)?.toDouble() ?? 0,
      oldPrice: (m['oldPrice'] as num?)?.toDouble(),
      includes: ((m['includes'] as List?) ?? const []).map((e) => '$e').toList(),
      choiceGroups: ((m['choiceGroups'] as List?) ?? const [])
          .whereType<Map>().map((e) => DealChoiceGroup.fromMap(Map<String, dynamic>.from(e))).toList(),
      addons: ((m['addons'] as List?) ?? const [])
          .whereType<Map>().map((e) => DealAddon.fromMap(Map<String, dynamic>.from(e))).toList(),
      branchId: '${m['branchId'] ?? 'all'}',
      branchName: '${m['branchName'] ?? 'All branches'}',
      pickupOnly: m['pickupOnly'] != false,
      preorderLeadHours: (m['preorderLeadHours'] as num?)?.toInt() ?? 2,
      startsAt: dt(m['startsAt']), endsAt: dt(m['endsAt']),
      isActive: m['isActive'] != false,
      isPublished: m['isPublished'] == true,
      imageUrl: '${m['imageUrl'] ?? ''}',
      sortOrder: (m['sortOrder'] as num?)?.toInt() ?? 0,
      isSample: m['isSample'] == true,
    );
  }

  Map<String, dynamic> toMap() => {
        'type': type, 'title': title, 'description': description, 'serves': serves,
        'price': price, 'oldPrice': oldPrice, 'includes': includes,
        'choiceGroups': choiceGroups.map((e) => e.toMap()).toList(),
        'addons': addons.map((e) => e.toMap()).toList(),
        'branchId': branchId, 'branchName': branchName, 'pickupOnly': pickupOnly,
        'preorderLeadHours': preorderLeadHours,
        'startsAt': startsAt == null ? null : Timestamp.fromDate(startsAt!),
        'endsAt': endsAt == null ? null : Timestamp.fromDate(endsAt!),
        'isActive': isActive, 'isPublished': isPublished, 'imageUrl': imageUrl,
        'sortOrder': sortOrder, 'isSample': isSample,
      };

  /// Sample deals based on the reference posters, Delhi Nights branding.
  /// Prices are editable in Admin; labelled sample until owner confirms.
  static List<SpecialDeal> samples() => const [
        SpecialDeal(
          id: 'sample_party_deal', type: 'party', title: 'Party Deal',
          description: 'Perfect for parties, functions, birthdays and family gatherings. Pickup only, pre-order required.',
          serves: '10-12 people', price: 299, sortOrder: 1, isSample: true,
          includes: ['Rice', 'Naan', 'Raita'],
          choiceGroups: [
            DealChoiceGroup(label: 'Starters of your choice', choose: 2,
                options: ['Veg Samosa', 'Chicken Tikka', 'Paneer Tikka', 'Onion Bhaji', 'Chicken 65']),
            DealChoiceGroup(label: 'Mains of your choice', choose: 3,
                options: ['Butter Chicken', 'Lamb Rogan Josh', 'Daal Makhani', 'Palak Paneer', 'Chicken Curry', 'Goat Curry']),
          ],
          addons: [DealAddon(name: 'Add one more starter', price: 39), DealAddon(name: 'Add dessert', price: 20)],
          preorderLeadHours: 24,
        ),
        SpecialDeal(
          id: 'sample_bulk_chicken_tikka', type: 'bulk', title: 'Bulk Chicken Tikka Tray',
          description: 'Bulk tray for parties and functions. Pre-order to avoid disappointment.',
          serves: '40 pcs (3 litre tray)', price: 95, sortOrder: 2, isSample: true,
          includes: ['Chicken Tikka 40 pcs', 'Mint chutney'],
          addons: [DealAddon(name: 'Extra naan basket', price: 20), DealAddon(name: 'Add dessert tray', price: 35)],
          preorderLeadHours: 24,
        ),
        SpecialDeal(
          id: 'sample_bulk_biryani', type: 'bulk', title: 'Jumbo Veg Biryani',
          description: 'Jumbo bulk biryani tray with raita.',
          serves: '2.3-2.4 kg', price: 70, sortOrder: 3, isSample: true,
          includes: ['Jumbo Veg Biryani', 'Raita'],
          choiceGroups: [DealChoiceGroup(label: 'Spice level', choose: 1, options: ['Mild', 'Medium', 'Hot'])],
          addons: [DealAddon(name: 'Add dessert', price: 20)],
          preorderLeadHours: 12,
        ),
        SpecialDeal(
          id: 'sample_takeaway_butter_chicken', type: 'takeaway', title: 'Takeaway Deal 1 - Butter Chicken',
          description: 'Butter Chicken, rice, naan and a choice of soft drink can.',
          serves: '1 person', price: 25.90, sortOrder: 4, isSample: true,
          includes: ['Butter Chicken', 'Rice', 'Naan'],
          choiceGroups: [DealChoiceGroup(label: 'Soft drink can', choose: 1,
              options: ['Coke', 'Coke No Sugar', 'Sprite', 'Fanta', 'Solo'])],
          addons: [DealAddon(name: 'Extra garlic naan', price: 4.99), DealAddon(name: 'Add dessert', price: 6.99)],
          preorderLeadHours: 1,
        ),
        SpecialDeal(
          id: 'sample_takeaway_lamb', type: 'takeaway', title: 'Takeaway Deal 2 - Lamb Rogan Josh',
          description: 'Lamb Rogan Josh, rice, naan and a choice of soft drink can.',
          serves: '1 person', price: 26.90, sortOrder: 5, isSample: true,
          includes: ['Lamb Rogan Josh', 'Rice', 'Naan'],
          choiceGroups: [DealChoiceGroup(label: 'Soft drink can', choose: 1,
              options: ['Coke', 'Coke No Sugar', 'Sprite', 'Fanta', 'Solo'])],
          addons: [DealAddon(name: 'Extra garlic naan', price: 4.99), DealAddon(name: 'Add dessert', price: 6.99)],
          preorderLeadHours: 1,
        ),
        SpecialDeal(
          id: 'sample_takeaway_daal', type: 'takeaway', title: 'Takeaway Deal 3 - Daal Makhani',
          description: 'Daal Makhani, rice, naan and a choice of soft drink can.',
          serves: '1 person', price: 25.90, sortOrder: 6, isSample: true,
          includes: ['Daal Makhani', 'Rice', 'Naan'],
          choiceGroups: [DealChoiceGroup(label: 'Soft drink can', choose: 1,
              options: ['Coke', 'Coke No Sugar', 'Sprite', 'Fanta', 'Solo'])],
          addons: [DealAddon(name: 'Extra garlic naan', price: 4.99), DealAddon(name: 'Add dessert', price: 6.99)],
          preorderLeadHours: 1,
        ),
      ];
}
