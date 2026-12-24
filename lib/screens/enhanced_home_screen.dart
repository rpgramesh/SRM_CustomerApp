import 'package:flutter/material.dart';
import '../data/truganina_menu.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:provider/provider.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:restaurant_app/models/menu_item.dart';
import 'package:restaurant_app/widgets/enhanced_menu_item_card.dart';
import 'package:restaurant_app/widgets/enhanced_category_chip.dart';
import 'package:restaurant_app/widgets/dish_image.dart';
import 'package:restaurant_app/theme/design_tokens.dart';
import 'package:restaurant_app/providers/auth_provider.dart';
import 'package:restaurant_app/providers/cart_provider.dart';
import 'package:restaurant_app/providers/favorites_provider.dart';

import 'package:restaurant_app/services/offer_service.dart';
import 'package:restaurant_app/services/branch_service.dart'; // Add this import
import 'enhanced_cart_screen.dart';
import 'reserve_table_screen.dart';
import 'order_online_screen.dart';
import 'order_history_screen.dart';
import 'notifications_screen.dart';
import 'current_order_tracking_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'customer_details_screen.dart';
import 'package:restaurant_app/widgets/widgets_1/customNavBar.dart';
import 'package:restaurant_app/theme/responsive_layout.dart';
import 'package:restaurant_app/widgets/voice_order_button.dart';
import 'reorder_screen.dart';
import 'special_deals_screen.dart';

class EnhancedHomeScreen extends StatefulWidget {
  const EnhancedHomeScreen({super.key});

  @override
  State<EnhancedHomeScreen> createState() => _EnhancedHomeScreenState();
}

class _EnhancedHomeScreenState extends State<EnhancedHomeScreen>
    with TickerProviderStateMixin {
  String _selectedCategory = 'All';
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Loaded once in initState so typing in search does not reload the menu.
  late Future<List<MenuItem>> _menuItemsFuture;

  // One shared service, so the offer stream is not recreated on rebuild.
  final OfferService _offerService = OfferService();

  int? _scannedTable;
  final List<String> _categories = TruganinaMenu.categories;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _tabController.addListener(_onTabChanged);
    _menuItemsFuture = _getMenuItems();
    BranchService.load().then((_) { if (mounted) setState(() {}); });
  }

  void _onTabChanged() {
    if (!_tabController.indexIsChanging) {
      if (_tabController.index == 1) context.read<CartProvider>().setMode('reserve');
      setState(() {});
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<List<MenuItem>> _getMenuItems() async {
    // Real Truganina menu extracted from delhinights.au (180 items).
    return TruganinaMenu.items;
  }

  @override
  Widget build(BuildContext context) {
    final desktop = ResponsiveLayout.isDesktop(context);
    return Scaffold(
      backgroundColor: const Color(0xFFF7F3EF),
      body: DesktopContent(
        child: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) => [
          _buildAppBar(context),
          _buildBranchSelector(),
          _buildQuickActions(),
          if (_tabController.index == 0) _buildCategoryChipsHeader(),
        ],
        body: PrimaryScrollController.none(
          child: TabBarView(
            controller: _tabController,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              _buildMenuTab(),
              ReserveTableScreen(initialTable: _scannedTable, onBrowseMenu: () { context.read<CartProvider>().setMode('reserve'); _tabController.animateTo(0); }),
              OrderOnlineScreen(onBrowseMenu: () { context.read<CartProvider>().setMode('delivery'); _tabController.animateTo(0); }),
              _buildOffersTab(),
            ],
          ),
        ),
        ),
      ),
      // Desktop website uses top header navigation; mobile keeps bottom nav.
      bottomNavigationBar: desktop ? null : _buildCustomNavBar(),
    );
  }

  Widget _desktopNavLink(IconData icon, String label, VoidCallback onTap,
      {bool active = false}) {
    final color = active ? const Color(0xFFE8C766) : Colors.white;
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: color,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 6),
          Text(label,
              style: TextStyle(
                  fontWeight: active ? FontWeight.w900 : FontWeight.w700,
                  fontSize: 15)),
        ],
      ),
    );
  }


  SliverToBoxAdapter _buildBranchSelector() {
    return SliverToBoxAdapter(
      child: Container(
        color: const Color(0xFF173D2A),
        padding: const EdgeInsets.fromLTRB(14, 0, 12, 6),
        child: Row(children: [
          const Icon(Icons.location_on, color: Color(0xFFC9A227), size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<RestaurantBranch>(
                value: BranchService.current,
                isExpanded: true,
                isDense: true,
                dropdownColor: Colors.white,
                iconEnabledColor: const Color(0xFFC9A227),
                style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                selectedItemBuilder: (_) => BranchService.branches
                    .map((b) => Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Delhi Nights - ${b.name}',
                              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                        ))
                    .toList(),
                items: BranchService.branches
                    .map((b) => DropdownMenuItem(
                          value: b,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(b.name, style: const TextStyle(color: Color(0xFF173D2A), fontWeight: FontWeight.w800)),
                              Text(b.address, style: const TextStyle(color: Color(0xFF5F6F66), fontSize: 11)),
                            ],
                          ),
                        ))
                    .toList(),
                onChanged: (branch) async {
                  if (branch == null) return;
                  await BranchService.select(branch);
                  if (mounted) setState(() {});
                },
              ),
            ),
          ),
        ]),
      ),
    );
  }

  SliverAppBar _buildAppBar(BuildContext context) {
    return SliverAppBar(
      toolbarHeight: 62,
      pinned: true,
      backgroundColor: const Color(0xFF173D2A),
      elevation: 0,
      flexibleSpace: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF102E20), Color(0xFF1E5631), Color(0xFF173D2A)],
          ),
          border: Border(bottom: BorderSide(color: Color(0xFFC9A227), width: 2)),
        ),
      ),
      automaticallyImplyLeading: false,
      titleSpacing: 12,
      title: Row(
        children: [
          SizedBox(
            height: 36,
            width: 46,
            child: Image.asset(
              'assets/images/delhinightslogo.png',
              fit: BoxFit.contain,
              errorBuilder: (context, error, stackTrace) => const Icon(
                Icons.restaurant_menu,
                color: Color(0xFFE8C766),
                size: 28,
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (ResponsiveLayout.isDesktop(context)) ...[
            const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('DELHI NIGHTS',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 17,
                        letterSpacing: 1.2)),
                Text('Taste the Tradition',
                    style: TextStyle(color: Color(0xFFE8C766), fontSize: 12)),
              ],
            ),
            const SizedBox(width: 18),
            _desktopNavLink(Icons.grid_view_rounded, 'Menu', () => _tabController.animateTo(0),
                active: _tabController.index == 0),
            _desktopNavLink(Icons.table_restaurant_rounded, 'Reserve', () => _tabController.animateTo(1),
                active: _tabController.index == 1),
            _desktopNavLink(Icons.storefront_rounded, 'Pickup', () => _tabController.animateTo(2),
                active: _tabController.index == 2),
            _desktopNavLink(Icons.local_offer_rounded, 'Offers', () => _tabController.animateTo(3),
                active: _tabController.index == 3),
            _desktopNavLink(Icons.replay_rounded, 'Reorder',
                () => Navigator.pushNamed(context, ReorderScreen.routeName)),
            _desktopNavLink(Icons.more_horiz_rounded, 'More',
                () => Navigator.pushNamed(context, '/moreScreen')),
            Tooltip(
              message: 'Talk to Delhi Nights assistant',
              child: GestureDetector(
                onTap: () => VoiceOrderButton.showAssistant(context),
                child: Container(
                  width: 36,
                  height: 36,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFC9A227),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [
                      BoxShadow(
                          color: Colors.black26,
                          blurRadius: 5,
                          offset: Offset(0, 2))
                    ],
                  ),
                  child: const Icon(Icons.mic,
                      size: 21, color: Color(0xFF173D2A)),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Container(
              height: 40,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(DesignTokens.radiusLarge),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _searchQuery = value),
                decoration: InputDecoration(
                  hintText: 'Search dishes',
                  prefixIcon: const Icon(Icons.search_rounded,
                      color: Color(0xFF173D2A), size: 20),
                  prefixIconConstraints:
                      const BoxConstraints(minWidth: 34, minHeight: 40),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(
                            Icons.clear,
                            color: DesignTokens.neutralGrey600,
                            size: 18,
                          ),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: DesignTokens.space8,
                  ),
                  hintStyle: const TextStyle(fontSize: 13.5, color: Color(0xFF6B7A70)),
                ),
                style: const TextStyle(fontSize: 14),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner_rounded, size: 22, color: Color(0xFFE8C766)),
            tooltip: 'Scan table QR code',
            onPressed: _scanTableQr,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
          ),
          Stack(
            key: FlyTargets.cartKey,
            children: [
              IconButton(
                icon: const Icon(Icons.shopping_cart_outlined, size: 22, color: Colors.white),
                onPressed: () => _navigateToCart(),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
              ),
              Consumer<CartProvider>(
                builder: (context, cart, child) {
                  if (cart.itemCount == 0) return const SizedBox();
                  return Positioned(
                    right: 1,
                    top: 2,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: DesignTokens.errorRed,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      child: Text(
                        '${cart.itemCount}',
                        style: const TextStyle(
                          color: DesignTokens.neutralWhite,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          Stack(
            key: FlyTargets.favoriteKey,
            clipBehavior: Clip.none,
            children: [
              IconButton(
                icon: const Icon(Icons.favorite_border_rounded, size: 22, color: Colors.white),
                onPressed: () =>
                    Navigator.pushNamed(context, '/favoritesScreen'),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
              ),
              Consumer<FavoritesProvider>(
                builder: (context, favorites, child) {
                  if (favorites.favoriteCount == 0) {
                    return const SizedBox.shrink();
                  }
                  return Positioned(
                    right: 1,
                    top: 2,
                    child: Container(
                      constraints: const BoxConstraints(
                        minWidth: 16,
                        minHeight: 16,
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: const BoxDecoration(
                        color: DesignTokens.errorRed,
                        shape: BoxShape.circle,
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${favorites.favoriteCount}',
                        style: const TextStyle(
                          color: DesignTokens.neutralWhite,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.person_outline_rounded, size: 23, color: Colors.white),
            onPressed: () => _showProfileMenu(),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 40),
          ),
        ],
      ),
    );
  }

  // Four big quick-action cards that replace the tiny text tab bar. Tapping
  // a card switches to that tab immediately and the selected card turns
  // orange so the user always knows where they are.
  SliverPersistentHeader _buildQuickActions() {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _SliverPersistentHeaderDelegate(
        minHeight: 58,
        maxHeight: 58,
        child: Container(
          color: const Color(0xFFF7F3EF),
          padding: const EdgeInsets.fromLTRB(12, 7, 12, 7),
          child: Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFFE4D5B7)),
            ),
            child: Row(
            children: [
              _buildQuickActionCard(
                emoji: '🍽️',
                label: 'Menu',
                subtitle: 'Order food',
                tabIndex: 0,
              ),
              const SizedBox(width: 3),
              Consumer<CartProvider>(builder: (context, cart, _) =>
                _buildQuickActionCard(
                  emoji: '🪑',
                  label: 'Reserve',
                  subtitle: 'Book a table',
                  tabIndex: 1,
                  badgeCount: cart.countFor('reserve'),
                )),
              const SizedBox(width: 3),
              Consumer<CartProvider>(builder: (context, cart, _) =>
                _buildQuickActionCard(
                  emoji: '🏪',
                  label: 'Pickup',
                  badgeCount: cart.countFor('delivery'),
                  subtitle: 'Pick up in store',
                  tabIndex: 2,
                )),
              const SizedBox(width: 3),
              _buildQuickActionCard(
                emoji: '🎁',
                label: 'Offers',
                subtitle: 'Save today',
                tabIndex: 3,
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }

  // Category chips pinned under the quick actions so they stay visible while
  // scrolling the menu. Only shown on the Menu tab.
  SliverPersistentHeader _buildCategoryChipsHeader() {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _SliverPersistentHeaderDelegate(
        minHeight: 78,
        maxHeight: 78,
        child: Container(
          color: const Color(0xFFF7F3EF),
          child: _buildCategoryChips(),
        ),
      ),
    );
  }

  // Menu tab is one scrollable column (SingleChildScrollView with a
  // shrink-wrapped grid). It must NOT use Expanded inside this Column:
  // the hero, quick actions and offers sections above the grid take a
  // variable height, so an Expanded grid would overflow on small phones.
  Widget _buildMenuTab() {
    final bool isSearching = _searchQuery.isNotEmpty;

    return SingleChildScrollView(
      primary: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // if (!isSearching) _buildHeroBanner(),
          if (!isSearching) const SpecialDealsSection(),
          if (!isSearching) _buildSpecialOffersSection(),
          _buildSectionHeading(
            isSearching ? 'Search Results' : 'Popular Dishes',
            subtitle: isSearching
                ? 'Dishes matching your search'
                : null,
          ),
          _buildMenuGrid(),
          // 100px bottom padding so the last row is never hidden behind the
          // bottom navigation bar.
          const SizedBox(height: 28),
        ],
      ),
    );
  }

  //Widget _buildHeroBanner() {
  // return Container(
  //   margin: const EdgeInsets.fromLTRB(
  //     DesignTokens.space16,
  //     DesignTokens.space8,
  //     DesignTokens.space16,
  //     DesignTokens.space16,
  //   ),
  //   padding: const EdgeInsets.all(DesignTokens.space16),
  //   decoration: BoxDecoration(
  //     gradient: const LinearGradient(
  //       begin: Alignment.topLeft,
  //       end: Alignment.bottomRight,
  //       colors: [
  //         Color(0xFF173D2A),
  //         DesignTokens.primaryRed,
  //       ],
  //     ),
  //     borderRadius: BorderRadius.circular(DesignTokens.radiusXLarge),
  //     boxShadow: [
  //       BoxShadow(
  //         color: DesignTokens.primaryRed.withOpacity(0.25),
  //         blurRadius: DesignTokens.elevationLarge,
  //         offset: const Offset(0, 4),
  //       ),
  //     ],
  //   ),
  //   // child: Row(
  //   //   children: [
  //   //     Expanded(
  //   //       child: Column(
  //   //         crossAxisAlignment: CrossAxisAlignment.start,
  //   //         children: [
  //   //           const Text(
  //   //             'Namaste, welcome back',
  //   //             style: TextStyle(
  //   //               color: DesignTokens.neutralWhite,
  //   //               fontSize: 13,
  //   //               fontWeight: FontWeight.w500,
  //   //             ),
  //   //           ),
  //   //           const SizedBox(height: DesignTokens.space4),
  //   //           const Text(
  //   //             'Delhi Nights',
  //   //             style: TextStyle(
  //   //               color: DesignTokens.neutralWhite,
  //   //               fontSize: 22,
  //   //               fontWeight: FontWeight.w700,
  //   //             ),
  //   //           ),
  //   //           const SizedBox(height: DesignTokens.space4),
  //   //           const Text(
  //   //             'Authentic Indian Flavours',
  //   //             style: TextStyle(
  //   //               color: DesignTokens.neutralWhite,
  //   //               fontSize: 14,
  //   //             ),
  //   //           ),
  //   //           const SizedBox(height: DesignTokens.space12),
  //   //           ElevatedButton(
  //   //             onPressed: () => _tabController.animateTo(1),
  //   //             style: ElevatedButton.styleFrom(
  //   //               backgroundColor: DesignTokens.neutralWhite,
  //   //               foregroundColor: Color(0xFF173D2A),
  //   //               padding: const EdgeInsets.symmetric(
  //   //                 horizontal: DesignTokens.space16,
  //   //                 vertical: DesignTokens.space8,
  //   //               ),
  //   //               shape: RoundedRectangleBorder(
  //   //                 borderRadius:
  //   //                     BorderRadius.circular(DesignTokens.radiusLarge),
  //   //               ),
  //   //               elevation: 0,
  //   //             ),
  //   //             child: const Text(
  //   //               'Reserve a Table',
  //   //               style: TextStyle(fontWeight: FontWeight.w600),
  //   //             ),
  //   //           ),
  //   //         ],
  //   //       ),
  //   //     ),
  //   //     const SizedBox(width: DesignTokens.space12),
  //   //     Container(
  //   //       width: 64,
  //   //       height: 72,
  //   //       decoration: const BoxDecoration(
  //   //         color: DesignTokens.neutralWhite,
  //   //         shape: BoxShape.circle,
  //   //       ),
  //   //       padding: const EdgeInsets.all(DesignTokens.space8),
  //   //       child: Image.asset(
  //   //         'assets/images/delhinightslogo.png',
  //   //         fit: BoxFit.contain,
  //   //         errorBuilder: (context, error, stackTrace) => const Icon(
  //   //           Icons.restaurant_menu,
  //   //           color: Color(0xFF173D2A),
  //   //           size: 36,
  //   //         ),
  //   //       ),
  //   //     ),
  //   //   ],
  //   // ),
  // );
  //}

  Widget _buildQuickActionCard({
    required String emoji,
    required String label,
    required String subtitle,
    required int tabIndex,
    int badgeCount = 0,
  }) {
    final bool isSelected = _tabController.index == tabIndex;
    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: badgeCount > 0 ? '$label, $badgeCount items' : label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _tabController.animateTo(tabIndex),
          child: AnimatedContainer(
            duration: DesignTokens.durationFast,
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: isSelected ? const Color(0xFF173D2A) : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      emoji,
                      style: const TextStyle(
                        fontSize: 16,
                        fontFamilyFallback: [
                          'Noto Color Emoji',
                          'Apple Color Emoji',
                          'Segoe UI Emoji'
                        ],
                      ),
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: isSelected
                                ? Colors.white
                                : const Color(0xFF173D2A),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (badgeCount > 0)
                  Positioned(
                    right: -1,
                    top: 1,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: const BoxDecoration(
                        color: Color(0xFFC9A227),
                        shape: BoxShape.circle,
                      ),
                      constraints:
                          const BoxConstraints(minWidth: 15, minHeight: 15),
                      alignment: Alignment.center,
                      child: Text(
                        '$badgeCount',
                        style: const TextStyle(
                          color: Color(0xFF173D2A),
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChips() {
    const categoryImages = {
      'All': '🍽️',
      'Sweets': '🍰',
      'Tiffin Curries': '🍛',
      'Tiffin Packs': '🍱',
      'Jumbo Packs': '🍲',
      'Bulk Packs': '📦',
      'Snacks': '🥨',
    };
    // All categories visible in one row, no horizontal scrolling:
    // each tile shares the width equally and shrinks on small screens.
    return Container(
      height: 78,
      color: DesignTokens.neutralWhite,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          for (var index = 0; index < _categories.length; index++) ...[
            if (index > 0) const SizedBox(width: 6),
            Expanded(child: Builder(builder: (context) {
              final category = _categories[index];
              final selected = _selectedCategory == category;
              return GestureDetector(
                onTap: () => setState(() => _selectedCategory = category),
                child: Container(
                  decoration: BoxDecoration(
                    color: selected ? const Color(0xFF173D2A) : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected ? const Color(0xFFC9A227) : const Color(0xFFE4D5B7),
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(categoryImages[category] ?? '🍽️',
                          style: const TextStyle(fontSize: 24, fontFamilyFallback: ['Noto Color Emoji', 'Apple Color Emoji', 'Segoe UI Emoji'])),
                      const SizedBox(height: 3),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            category,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                              color: selected ? Colors.white : const Color(0xFF173D2A),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            })),
          ],
        ],
      ),
    );
  }

  Widget _buildSectionHeading(String title, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: DesignTokens.neutralGrey900,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: DesignTokens.space2),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 13,
                color: DesignTokens.neutralGrey500,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSpecialOffersSection() {
    return StreamBuilder<List<MenuItem>>(
      stream: _offerService.getOfferItems(),
      builder: (context, offerSnapshot) {
        if (offerSnapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox.shrink();
        }

        final offerItems = offerSnapshot.data ?? [];

        if (offerItems.isEmpty) {
          return const SizedBox.shrink();
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Offers Header
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: DesignTokens.space16,
                vertical: DesignTokens.space8,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  _buildSectionHeading(
                    'Special Offers',
                                      ),
                  if (offerItems.length > 3)
                    Padding(
                      padding:
                          const EdgeInsets.only(bottom: DesignTokens.space4),
                      child: TextButton(
                        onPressed: () =>
                            Navigator.pushNamed(context, '/offerScreen'),
                        child: const Text(
                          'View All',
                          style: TextStyle(
                            color: Color(0xFF173D2A),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // Horizontal Offers List
            SizedBox(
              height: ResponsiveLayout.isDesktop(context) ? 262 : 232,
              child: ScrollConfiguration(
                behavior: const _NoOverscrollBehavior(),
                child: ListView.builder(
                  primary: false,
                  scrollDirection: Axis.horizontal,
                  physics: const ClampingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: DesignTokens.space16,
                  ),
                  itemCount: offerItems.length,
                  itemBuilder: (context, index) {
                    return SizedBox(
                      width: ResponsiveLayout.isDesktop(context) ? 220 : 165,
                      child: Padding(
                        padding:
                            const EdgeInsets.only(right: DesignTokens.space12),
                        child: EnhancedMenuItemCard(item: offerItems[index]),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: DesignTokens.space16),
          ],
        );
      },
    );
  }

  Widget _buildMenuGrid() {
    return FutureBuilder<List<MenuItem>>(
      future: _menuItemsFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(DesignTokens.space16),
              child: Text('Error: ${snapshot.error}'),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SizedBox(
            height: 100,
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final menuItems = snapshot.data ?? [];

        // Apply filtering
        List<MenuItem> filteredItems = menuItems;

        // Filter by category
        if (_selectedCategory != 'All') {
          filteredItems = filteredItems
              .where((item) => item.category == _selectedCategory)
              .toList();
        }

        // Filter by search query
        if (_searchQuery.isNotEmpty) {
          filteredItems = filteredItems
              .where((item) =>
                  item.name
                      .toLowerCase()
                      .contains(_searchQuery.toLowerCase()) ||
                  item.description
                      .toLowerCase()
                      .contains(_searchQuery.toLowerCase()))
              .toList();
        }

        if (filteredItems.isEmpty) {
          return _buildEmptyState();
        }

        // shrinkWrap + NeverScrollableScrollPhysics: the grid scrolls
        // with the SingleChildScrollView above it, it does not scroll
        // on its own and does not need an Expanded parent.
        return GridView.builder(
          primary: false,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(
            horizontal: DesignTokens.space16,
          ),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: ResponsiveLayout.menuColumns(context),
            mainAxisExtent: ResponsiveLayout.isDesktop(context) ? 262 : 238,
            crossAxisSpacing: DesignTokens.space12,
            mainAxisSpacing: DesignTokens.space12,
          ),
          itemCount: filteredItems.length,
          itemBuilder: (context, index) {
            return EnhancedMenuItemCard(item: filteredItems[index]);
          },
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: DesignTokens.space32),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 64,
              color: DesignTokens.neutralGrey400,
            ),
            SizedBox(height: DesignTokens.space16),
            Text(
              'No dishes found',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: DesignTokens.neutralGrey700,
              ),
            ),
            SizedBox(height: DesignTokens.space8),
            Text(
              'Try adjusting your search or category filter',
              style: TextStyle(
                color: DesignTokens.neutralGrey500,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOffersTab() {
    return StreamBuilder<List<MenuItem>>(
      stream: _offerService.getOfferItems(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: Text('Error: ${snapshot.error}'),
          );
        }

        final offerItems = snapshot.data ?? [];

        return SingleChildScrollView(
          primary: false,
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SpecialDealsList(),
            // Promotional Banner
            Container(
              margin: const EdgeInsets.all(DesignTokens.space16),
              padding: const EdgeInsets.all(DesignTokens.space16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF173D2A), Color(0xFF1E5631)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Special Offers',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${offerItems.length} items on offer',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton(
                    onPressed: () =>
                        Navigator.pushNamed(context, '/offerScreen'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Color(0xFF173D2A),
                    ),
                    child: const Text('View All'),
                  ),
                ],
              ),
            ),

            // Offer Items List
            GridView.builder(
                primary: false,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(
                    horizontal: DesignTokens.space16),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: ResponsiveLayout.menuColumns(context),
                  mainAxisExtent:
                      ResponsiveLayout.isDesktop(context) ? 262 : 238,
                  crossAxisSpacing: DesignTokens.space12,
                  mainAxisSpacing: DesignTokens.space12,
                ),
                itemCount: offerItems.length,
                itemBuilder: (context, index) {
                  return EnhancedMenuItemCard(item: offerItems[index]);
                },
            ),
            const SizedBox(height: 28),
          ],
          ),
        );
      },
    );
  }

  Widget _buildCustomNavBar() {
    return CustomNavBar(
        home: true,
        menu: _tabController.index == 0,
        offer: _tabController.index == 3,
        profile: false,
        more: false);
  }

  void _navigateToCart() {
    final cart = context.read<CartProvider>();
    if (cart.mode == 'reserve') {
      // Reserve pre-order items live in the Reserve tab, not Pickup cart.
      // Show them clearly instead of appearing unclickable.
      _tabController.animateTo(1);
      final items = cart.items.values.toList();
      showModalBottomSheet<void>(
        context: context,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (sheetContext) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Reserve pre-order items',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
              const SizedBox(height: 4),
              const Text('These items will be ready on arrival with your table.',
                  style: TextStyle(color: Color(0xFF817772))),
              const SizedBox(height: 12),
              if (items.isEmpty)
                const Text('No pre-order items yet. Browse Menu and tap plus to add.')
              else
                ...items.map((item) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        ClipRRect(borderRadius: BorderRadius.circular(8),
                          child: DishImage(imageUrl: item.imageUrl, dishName: item.name, width: 36, height: 36)),
                        const SizedBox(width: 10),
                        Expanded(child: Text('${item.quantity} × ${item.name}')),
                        Text('A\$${(item.price * item.quantity).toStringAsFixed(2)}',
                            style: const TextStyle(color: Color(0xFF817772))),
                      ]),
                    )),
              const Divider(),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                const Text('Total', style: TextStyle(fontWeight: FontWeight.w800)),
                Text('A\$${cart.totalAmount.toStringAsFixed(2)}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
              ]),
              const SizedBox(height: 14),
              SizedBox(width: double.infinity, child: FilledButton(
                style: FilledButton.styleFrom(backgroundColor: const Color(0xFF173D2A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999))),
                onPressed: () => Navigator.pop(sheetContext),
                child: const Text('Continue Reserve Table'),
              )),
            ]),
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const EnhancedCartScreen(orderType: 'pickup')),
    );
  }


  Future<void> _scanTableQr() async {
    final code = await Navigator.push<String>(context, MaterialPageRoute(
      builder: (_) => const _TableQrScannerScreen()));
    if (code == null || !mounted) return;
    final match = RegExp(r'(?:DELHINIGHTS_TABLE:|table=)(\d+)').firstMatch(code);
    final table = match == null ? null : int.tryParse(match.group(1)!);
    if (table == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('This is not a Delhi Nights table QR code.')));
      return;
    }
    setState(() => _scannedTable = table);
    _tabController.animateTo(1);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Table $table selected. Complete your reservation.')));
  }

  void _showProfileMenu() {
    final user = context.read<AuthProvider>().user;
    final userEmail = user?.email;
    final profileFuture = user == null
        ? null
        : FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: true,
      enableDrag: true,
      barrierColor: Colors.black54,
      backgroundColor: Colors.transparent,
      builder: (context) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.46,
              decoration: const BoxDecoration(
                color: DesignTokens.neutralWhite,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(DesignTokens.radiusLarge),
                  topRight: Radius.circular(DesignTokens.radiusLarge),
                ),
              ),
              child: Material(
                color: Colors.transparent,
                child: ListView(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        vertical: DesignTokens.space16),
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: DesignTokens.neutralGrey300,
                        borderRadius:
                            BorderRadius.circular(DesignTokens.radiusSmall),
                      ),
                      margin: const EdgeInsets.symmetric(horizontal: 160),
                    ),
                  ),
                  _buildProfileSummary(user, profileFuture),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                    child: GridView.count(
                      crossAxisCount: 3,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 1.45,
                      children: [
                        _profileMenuTile(context, Icons.person_outline,
                            'My Profile', () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const ProfileScreen()),
                          );
                        }),
                        _profileMenuTile(context, Icons.history,
                            'Order History', () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const OrderHistoryScreen()),
                          );
                        }),
                        _profileMenuTile(context, Icons.track_changes,
                            'Track Order', () {
                          Navigator.pop(context);
                          _navigateToCurrentOrder();
                        }),
                        _profileMenuTile(
                            context, Icons.notifications_outlined,
                            'Notifications', () {
                          Navigator.pop(context);
                          _navigateToNotifications();
                        }),
                        _profileMenuTile(context, Icons.settings_outlined,
                            'Settings', () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const SettingsScreen()),
                          );
                        }),
                        _profileMenuTile(context, Icons.favorite_outline,
                            'Favorites', () {
                          Navigator.pop(context);
                          Navigator.pushNamed(context, '/favoritesScreen');
                        }),
                      ],
                    ),
                  ),
                  if (user == null)
                    ListTile(
                      leading: const Icon(Icons.login),
                      title: const Text('Sign in'),
                      onTap: () {
                        Navigator.pop(context);
                        Navigator.pushNamed(this.context, '/loginScreen');
                      },
                    ),
                ],
                ),
              ),
            );
      },
    );
  }

  Widget _profileMenuTile(
      BuildContext context, IconData icon, String label, VoidCallback onTap) {
    return Material(
      color: const Color(0xFFF7F3EF),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFF173D2A), size: 22),
            const SizedBox(height: 5),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileSummary(
    User? user,
    Future<DocumentSnapshot<Map<String, dynamic>>>? profileFuture,
  ) {
    if (user == null) {
      return Builder(
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const ListTile(
              leading: CircleAvatar(child: Icon(Icons.person_outline)),
              title: Text('Not signed in'),
              subtitle: Text('Sign in to view your profile'),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/loginScreen');
                },
                icon: const Icon(Icons.login),
                label: const Text('Sign in'),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: profileFuture,
      builder: (context, snapshot) {
        final profile = snapshot.data?.data() ?? const <String, dynamic>{};
        final storedName = profile['fullName'];
        final storedEmail = profile['email'];
        final storedPhone = profile['phoneNumber'];
        final storedPhoto = profile['photoURL'];
        final name = storedName is String && storedName.trim().isNotEmpty
            ? storedName.trim()
            : user.displayName?.trim().isNotEmpty == true
                ? user.displayName!.trim()
                : 'Customer';
        final email = storedEmail is String && storedEmail.isNotEmpty
            ? storedEmail
            : user.email ?? '';
        final phone = storedPhone is String ? storedPhone : '';
        final photoUrl = storedPhoto is String && storedPhoto.isNotEmpty
            ? storedPhoto
            : user.photoURL;

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Row(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundImage: photoUrl == null || photoUrl.isEmpty
                    ? null
                    : NetworkImage(photoUrl),
                child: photoUrl == null || photoUrl.isEmpty
                    ? const Icon(Icons.person_outline)
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (email.isNotEmpty)
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: DesignTokens.neutralGrey600,
                          fontSize: 13,
                        ),
                      ),
                    if (phone.isNotEmpty)
                      Text(
                        phone,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: DesignTokens.neutralGrey600,
                          fontSize: 13,
                        ),
                      ),
                    if (snapshot.connectionState ==
                            ConnectionState.waiting &&
                        !snapshot.hasData)
                      const Text(
                        'Loading profile…',
                        style: TextStyle(fontSize: 12),
                      ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: () async {
                  Navigator.pop(context);
                  await _logout();
                },
                icon: const Icon(Icons.logout, color: Colors.red, size: 19),
                label: const Text('Logout',
                    style: TextStyle(
                        color: Colors.red,
                        fontSize: 13,
                        fontWeight: FontWeight.w800)),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _navigateToCurrentOrder() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CurrentOrderTrackingScreen(),
      ),
    );
  }

  Future<void> _logout() async {
    try {
      await context.read<AuthProvider>().signOut();
      if (!mounted) return;
      Navigator.of(context).pushNamedAndRemoveUntil(
        '/landingScreen',
        (route) => false,
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to log out. Please try again.')),
      );
    }
  }

  void _navigateToNotifications() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const NotificationsScreen(),
      ),
    );
  }

  Widget _buildCompactOfferCard(MenuItem item) {
    return Container(
      decoration: BoxDecoration(
        color: DesignTokens.neutralWhite,
        borderRadius: BorderRadius.circular(DesignTokens.radiusXLarge),
        boxShadow: [
          BoxShadow(
            color: DesignTokens.neutralGrey900.withValues(alpha: 0.08),
            blurRadius: DesignTokens.elevationMedium,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Food image on top with the OFFER badge on the top-left.
          SizedBox(
            height: 110,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                DishImage(
                  imageUrl: item.imageUrl,
                  dishName: item.name,
                  width: double.infinity,
                  height: 110,
                ),
                Positioned(
                  top: DesignTokens.space8,
                  left: DesignTokens.space8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: DesignTokens.space8,
                      vertical: DesignTokens.space4,
                    ),
                    decoration: BoxDecoration(
                      color: DesignTokens.primaryRed,
                      borderRadius:
                          BorderRadius.circular(DesignTokens.radiusSmall),
                    ),
                    child: const Text(
                      'OFFER',
                      style: TextStyle(
                        color: DesignTokens.neutralWhite,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(DesignTokens.space12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Dish name
                Text(
                  item.name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: DesignTokens.neutralGrey900,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: DesignTokens.space4),
                // Price (discount / old price shown only if an original
                // price is available; the MenuItem model has no
                // originalPrice field so we just show the offer price).
                Text(
                  'A\$${item.price.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF173D2A),
                  ),
                ),
                const SizedBox(height: DesignTokens.space8),
                // Big full-width Add button. Tapping it turns into the
                // quantity stepper in the same place so the card does not
                // move.
                Consumer<CartProvider>(
                  builder: (context, cart, child) {
                    final quantity = cart.items[item.id]?.quantity ?? 0;
                    return AnimatedSwitcher(
                      duration: DesignTokens.durationFast,
                      child: quantity == 0
                          ? SizedBox(
                              key: const ValueKey('offer-add'),
                              width: double.infinity,
                              height: 40,
                              child: ElevatedButton(
                                onPressed: () => cart.addItem(item),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Color(0xFF173D2A),
                                  foregroundColor: DesignTokens.neutralWhite,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                        DesignTokens.radiusLarge),
                                  ),
                                  padding: EdgeInsets.zero,
                                ),
                                child: const Text(
                                  'Add',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            )
                          : _buildOfferQuantityStepper(item, cart, quantity),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Quantity stepper for offer cards, full width so it occupies the same
  // space as the Add button.
  Widget _buildOfferQuantityStepper(
      MenuItem item, CartProvider cart, int quantity) {
    return Container(
      key: const ValueKey('offer-stepper'),
      height: 40,
      decoration: BoxDecoration(
        color: Color(0xFF173D2A),
        borderRadius: BorderRadius.circular(DesignTokens.radiusLarge),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => cart.decreaseQuantity(item.id),
              child: const Icon(
                Icons.remove,
                color: DesignTokens.neutralWhite,
                size: 20,
              ),
            ),
          ),
          Text(
            quantity.toString(),
            style: const TextStyle(
              color: DesignTokens.neutralWhite,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => cart.addItem(item),
              child: const Icon(
                Icons.add,
                color: DesignTokens.neutralWhite,
                size: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NoOverscrollBehavior extends ScrollBehavior {
  const _NoOverscrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const ClampingScrollPhysics();
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }
}

/// Simple [SliverPersistentHeaderDelegate] that pins a fixed-height widget
/// (used for the quick-action cards and the category chips so they stay
/// visible while the menu scrolls).
class _SliverPersistentHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double minHeight;
  final double maxHeight;
  final Widget child;

  _SliverPersistentHeaderDelegate({
    required this.minHeight,
    required this.maxHeight,
    required this.child,
  });

  @override
  double get minExtent => minHeight;

  @override
  double get maxExtent => maxHeight;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox.expand(child: child);
  }

  @override
  bool shouldRebuild(_SliverPersistentHeaderDelegate oldDelegate) {
    return maxHeight != oldDelegate.maxHeight ||
        minHeight != oldDelegate.minHeight ||
        child != oldDelegate.child;
  }
}

// Scanner that finishes only once. MobileScanner can fire onDetect many
// times for the same code; popping repeatedly removed underlying screens
// and left a blank page. Manual entry is the fallback when the camera
// is unavailable (for example in a desktop browser).
class _TableQrScannerScreen extends StatefulWidget {
  const _TableQrScannerScreen();
  @override
  State<_TableQrScannerScreen> createState() => _TableQrScannerScreenState();
}

class _TableQrScannerScreenState extends State<_TableQrScannerScreen> {
  bool _done = false;

  void _finish(String code) {
    if (_done || !mounted) return;
    _done = true;
    Navigator.pop(context, code);
  }

  Future<void> _enterManually() async {
    final controller = TextEditingController();
    final number = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFFFFFBF2),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: Color(0xFFE3D5B8))),
        title: const Text('Enter table number',
            style: TextStyle(fontWeight: FontWeight.w900, color: Color(0xFF173D2A))),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Table number', hintText: '1'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, int.tryParse(controller.text.trim())),
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF173D2A), foregroundColor: Colors.white),
              child: const Text('Select table')),
        ],
      ),
    );
    if (number != null && number > 0) _finish('DELHINIGHTS_TABLE:$number');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
          backgroundColor: const Color(0xFF173D2A),
          foregroundColor: Colors.white,
          title: const Text('Scan Table QR Code')),
      body: Stack(children: [
        MobileScanner(onDetect: (capture) {
          for (final barcode in capture.barcodes) {
            final raw = barcode.rawValue;
            if (raw != null && raw.isNotEmpty) {
              _finish(raw);
              return;
            }
          }
        }),
        Positioned(
          left: 16, right: 16, bottom: 24,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
                color: const Color(0xFFFFFBF2),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE3D5B8))),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text('Point the camera at the table QR code.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF173D2A))),
              const SizedBox(height: 8),
              ElevatedButton(
                onPressed: _enterManually,
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF173D2A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(999))),
                child: const Text('Enter table number manually'),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}