import 'package:flutter_clip_shadow/flutter_clip_shadow.dart';
import 'package:flutter/material.dart';
import 'package:restaurant_app/screens/screens_1/moreScreen.dart';
import 'package:restaurant_app/screens/reorder_screen.dart';
import '../../const/colors.dart';
import '../../utils/helper.dart';
import '../voice_order_button.dart';
import '../../theme/responsive_layout.dart';

class CustomNavBar extends StatelessWidget {
  final bool home;
  final bool menu;
  final bool offer;
  final bool profile;
  final bool more;
  const CustomNavBar({super.key, this.home = false, this.menu = false, this.offer = false, this.profile = false, this.more = false});

  Widget _item(BuildContext context, IconData icon, String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: active ? AppColor.orange : Colors.grey, size: 24),
        Text(label, style: TextStyle(color: active ? AppColor.orange : Colors.black)),
      ]),
    );
  }

  Widget _reorderItem(BuildContext context) {
    return Stack(clipBehavior: Clip.none, children: [
      GestureDetector(
        onTap: () {
          if (!profile) Navigator.of(context).pushReplacementNamed(ReorderScreen.routeName);
        },
        child: Padding(
          padding: const EdgeInsets.only(left: 22),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.replay_rounded, color: profile ? AppColor.orange : Colors.grey, size: 24),
            Text('Reorder', style: TextStyle(color: profile ? AppColor.orange : Colors.black)),
          ]),
        ),
      ),
      Positioned(
        left: -8,
        top: -2,
        child: Tooltip(
          message: 'Talk to Delhi Nights assistant',
          child: GestureDetector(
            onTap: () => VoiceOrderButton.showAssistant(context),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFC9A227),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 5, offset: Offset(0, 2))],
              ),
              child: const Icon(Icons.mic, size: 21, color: Color(0xFF173D2A)),
            ),
          ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    // Desktop website: slim centered navigation bar (same items + mic),
    // instead of the mobile wave bottom bar. Home uses top header nav.
    if (ResponsiveLayout.isDesktop(context)) {
      // Fixed height: a bare Center here expands to fill the
      // bottomNavigationBar slot, squeezing the page body blank.
      return Container(
        height: 72,
        color: const Color(0xFFF7F3EF),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
        alignment: Alignment.center,
        child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Container(
              height: 56,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xFFE3D5B8)),
                boxShadow: const [
                  BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, 3))
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _item(context, Icons.grid_view_rounded, 'Menu', menu, () {
                    if (!menu) Navigator.of(context).pushReplacementNamed('/homeScreen');
                  }),
                  _item(context, Icons.local_offer_rounded, 'Offers', offer, () {
                    if (!offer) Navigator.of(context).pushReplacementNamed('/offerScreen');
                  }),
                  Tooltip(
                    message: 'Delhi Nights home',
                    child: GestureDetector(
                      onTap: () {
                        if (!menu && !home) {
                          Navigator.of(context).pushReplacementNamed('/homeScreen');
                        }
                      },
                      child: Container(
                        height: 44,
                        width: 44,
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF173D2A),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFC9A227), width: 2),
                        ),
                        child: Image.asset('assets/images/delhinightslogo.png',
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(Icons.home, color: Colors.white)),
                      ),
                    ),
                  ),
                  _reorderItem(context),
                  _item(context, Icons.more_horiz_rounded, 'More', more, () {
                    if (!more) Navigator.of(context).pushReplacementNamed(MoreScreen.routeName);
                  }),
                ],
              ),
            ),
        ),
      );
    }
    final width = Helper.getScreenWidth(context);
    return SizedBox(
      height: 90,
      width: width,
      child: Stack(clipBehavior: Clip.none, children: [
        Align(
          alignment: Alignment.bottomCenter,
          child: ClipShadow(
            boxShadow: [BoxShadow(color: AppColor.placeholder, offset: const Offset(10, -5), blurRadius: 10)],
            clipper: WaveClipper(),
            child: Container(
              height: 60,
              width: width,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              color: Colors.white,
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                _item(context, Icons.grid_view_rounded, 'Menu', menu, () {
                  if (!menu) Navigator.of(context).pushReplacementNamed('/homeScreen');
                }),
                _item(context, Icons.local_offer_rounded, 'Offers', offer, () {
                  if (!offer) Navigator.of(context).pushReplacementNamed('/offerScreen');
                }),
                const SizedBox(width: 64),
                _reorderItem(context),
                _item(context, Icons.more_horiz_rounded, 'More', more, () {
                  if (!more) Navigator.of(context).pushReplacementNamed(MoreScreen.routeName);
                }),
              ]),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 26),
            child: Tooltip(
              message: 'Delhi Nights home',
              child: SizedBox(
                height: 64,
                width: 64,
                child: FloatingActionButton(
                  elevation: 4,
                  backgroundColor: const Color(0xFF173D2A),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFC9A227), width: 2)),
                  onPressed: () {
                    if (!menu && !home) Navigator.of(context).pushReplacementNamed('/homeScreen');
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: Image.asset('assets/images/delhinightslogo.png', fit: BoxFit.contain, errorBuilder: (context, error, stackTrace) => const Icon(Icons.home, color: Colors.white)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class WaveClipper extends CustomClipper<Path> {
  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
  @override
  Path getClip(Size size) {
    var path = Path();
    path.moveTo(0, 0);
    path.lineTo(size.width * 0.3, 0);
    path.quadraticBezierTo(size.width * 0.375, 0, size.width * 0.375, size.height * 0.1);
    path.cubicTo(size.width * 0.4, size.height * 0.9, size.width * 0.6, size.height * 0.9, size.width * 0.625, size.height * 0.1);
    path.quadraticBezierTo(size.width * 0.625, 0, size.width * 0.7, 0.1);
    path.lineTo(size.width, 0);
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.lineTo(0, 0);
    path.close();
    return path;
  }
}
