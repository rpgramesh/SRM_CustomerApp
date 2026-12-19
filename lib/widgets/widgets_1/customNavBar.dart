import 'package:flutter_clip_shadow/flutter_clip_shadow.dart';
import 'package:flutter/material.dart';
import 'package:restaurant_app/screens/screens_1/moreScreen.dart';
import 'package:restaurant_app/screens/reorder_screen.dart';
import '../../const/colors.dart';
import '../../utils/helper.dart';
import '../voice_order_button.dart';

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

  Widget _item(BuildContext context, IconData icon, String label, bool active, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: active ? AppColor.orange : Colors.grey, size: 24),
          Text(label, style: TextStyle(color: active ? AppColor.orange : Colors.black)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 90,
      width: Helper.getScreenWidth(context),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: ClipShadow(
              boxShadow: [
                BoxShadow(color: AppColor.placeholder, offset: const Offset(10, -5), blurRadius: 10),
              ],
              clipper: WaveClipper(),
              child: Container(
                height: 60,
                width: Helper.getScreenWidth(context),
                padding: const EdgeInsets.symmetric(horizontal: 20),
                color: Colors.white,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _item(context, Icons.grid_view_rounded, 'Menu', menu, () {
                      if (!menu) Navigator.of(context).pushReplacementNamed('/homeScreen');
                    }),
                    _item(context, Icons.local_offer_rounded, 'Offers', offer, () {
                      if (!offer) Navigator.of(context).pushReplacementNamed('/offerScreen');
                    }),
                    const SizedBox(width: 64),
                    _item(context, Icons.replay_rounded, 'Reorder', profile, () {
                      if (!profile) Navigator.of(context).pushReplacementNamed(ReorderScreen.routeName);
                    }),
                    _item(context, Icons.more_horiz_rounded, 'More', more, () {
                      if (!more) Navigator.of(context).pushReplacementNamed(MoreScreen.routeName);
                    }),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: Tooltip(
              message: 'Talk to Delhi Nights assistant',
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  SizedBox(
                    height: 64,
                    width: 64,
                    child: FloatingActionButton(
                      elevation: 4,
                      backgroundColor: const Color(0xFF173D2A),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: const BorderSide(color: Color(0xFFC9A227), width: 2),
                      ),
                      onPressed: () => VoiceOrderButton.showAssistant(context),
                      child: Padding(
                        padding: const EdgeInsets.all(7),
                        child: Image.asset(
                          'assets/images/delhinightslogo.png',
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) =>
                              const Icon(Icons.home, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: -6,
                    bottom: -4,
                    child: GestureDetector(
                      onTap: () => VoiceOrderButton.showAssistant(context),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: const Color(0xFFC9A227),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                          boxShadow: const [
                            BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2)),
                          ],
                        ),
                        child: const Icon(Icons.mic, size: 17, color: Color(0xFF173D2A)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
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
    path.cubicTo(size.width * 0.4, size.height * 0.9, size.width * 0.6, size.height * 0.9,
        size.width * 0.625, size.height * 0.1);
    path.quadraticBezierTo(size.width * 0.625, 0, size.width * 0.7, 0.1);
    path.lineTo(size.width, 0);
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.lineTo(0, 0);
    path.close();
    return path;
  }
}
