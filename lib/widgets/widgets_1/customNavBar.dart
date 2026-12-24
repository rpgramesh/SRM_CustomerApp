import 'package:flutter/material.dart';
import 'package:restaurant_app/screens/screens_1/moreScreen.dart';
import 'package:restaurant_app/screens/reorder_screen.dart';
import '../voice_order_button.dart';
import '../../theme/responsive_layout.dart';

class CustomNavBar extends StatelessWidget {
  final bool home;
  final bool menu;
  final bool offer;
  final bool profile;
  final bool more;

  const CustomNavBar({
    super.key,
    this.home = false,
    this.menu = false,
    this.offer = false,
    this.profile = false,
    this.more = false,
  });

  static const _green = Color(0xFF173D2A);
  static const _gold = Color(0xFFC9A227);
  static const _muted = Color(0xFF6B7A70);

  Widget _item({
    required IconData icon,
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    final color = active ? _green : _muted;
    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        label: label,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: active ? FontWeight.w900 : FontWeight.w700,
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

  Widget _homeItem(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        selected: home || menu,
        label: 'Delhi Nights home',
        child: InkWell(
          onTap: () {
            if (!menu && !home) {
              Navigator.of(context).pushReplacementNamed('/homeScreen');
            }
          },
          borderRadius: BorderRadius.circular(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                height: 42,
                width: 42,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: _green,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: _gold, width: 1.5),
                ),
                child: Image.asset(
                  'assets/images/delhinightslogo.png',
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) =>
                      const Icon(Icons.home, color: Colors.white, size: 22),
                ),
              ),
              const SizedBox(height: 1),
              const Text(
                'Home',
                maxLines: 1,
                style: TextStyle(
                  color: _green,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _voiceItem(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        label: 'Talk to Delhi Nights assistant',
        child: InkWell(
          onTap: () => VoiceOrderButton.showAssistant(context),
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: _gold,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black12,
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(Icons.mic, size: 20, color: _green),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Voice',
                  maxLines: 1,
                  style: TextStyle(
                    color: _green,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final desktop = ResponsiveLayout.isDesktop(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Container(
      height: (desktop ? 72 : 70) + bottomInset,
      padding: EdgeInsets.fromLTRB(6, 4, 6, 4 + bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE3D5B8))),
        boxShadow: [
          BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, -2)),
        ],
      ),
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: desktop ? 900 : double.infinity),
        child: Row(
          children: [
            _item(
              icon: Icons.grid_view_rounded,
              label: 'Menu',
              active: menu,
              onTap: () {
                if (!menu) {
                  Navigator.of(context).pushReplacementNamed('/homeScreen');
                }
              },
            ),
            _item(
              icon: Icons.local_offer_rounded,
              label: 'Offers',
              active: offer,
              onTap: () {
                if (!offer) {
                  Navigator.of(context).pushReplacementNamed('/offerScreen');
                }
              },
            ),
            _homeItem(context),
            _voiceItem(context),
            _item(
              icon: Icons.replay_rounded,
              label: 'Reorder',
              active: profile,
              onTap: () {
                if (!profile) {
                  Navigator.of(context)
                      .pushReplacementNamed(ReorderScreen.routeName);
                }
              },
            ),
            _item(
              icon: Icons.more_horiz_rounded,
              label: 'More',
              active: more,
              onTap: () {
                if (!more) {
                  Navigator.of(context)
                      .pushReplacementNamed(MoreScreen.routeName);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}
