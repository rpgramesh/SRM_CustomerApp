import 'package:shared_preferences/shared_preferences.dart';

class RestaurantBranch {
  final String id;
  final String name;
  final String address;
  const RestaurantBranch(this.id, this.name, this.address);
}

/// Delhi Nights branches. Cobblebank is default for existing data.
class BranchService {
  static const branches = <RestaurantBranch>[
    RestaurantBranch('cobblebank', 'Cobblebank',
        'Shop T10/201/243 Ferris Rd, Cobblebank VIC 3338'),
    RestaurantBranch(
        'truganina', 'Truganina', '24 Infinity Dr, Truganina VIC 3029'),
    RestaurantBranch('hoppers_crossing', 'Hoppers Crossing',
        '13 Old Geelong Rd, Hoppers Crossing VIC 3029'),
  ];

  static RestaurantBranch current = branches.first;

  static Future<RestaurantBranch> load() async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString('selected_branch_id');
    current = branches.firstWhere((b) => b.id == id,
        orElse: () => branches.first);
    return current;
  }

  static Future<void> select(RestaurantBranch branch) async {
    current = branch;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_branch_id', branch.id);
  }

  static Map<String, dynamic> get orderFields => {
        'branchId': current.id,
        'branchName': current.name,
        'branchAddress': current.address,
      };
}
