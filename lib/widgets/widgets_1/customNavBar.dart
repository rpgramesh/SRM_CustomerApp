//import 'package:clip_shadow/clip_shadow.dart';
import 'package:flutter_clip_shadow/flutter_clip_shadow.dart';

import 'package:flutter/material.dart';
import 'package:restaurant_app/screens/screens_1/moreScreen.dart';
import 'package:restaurant_app/screens/screens_1/profileScreen.dart';
import 'package:restaurant_app/screens/screens_1/homeScreen.dart';
import '../../const/colors.dart';
import '../../utils/helper.dart';

class CustomNavBar extends StatelessWidget {
  final bool home;
  final bool menu;
  final bool offer;
  final bool profile;
  final bool more;

  const CustomNavBar(
      {super.key,
      this.home = false,
      this.menu = false,
      this.offer = false,
      this.profile = false,
      this.more = false});
  @override
  Widget build(BuildContext context) {

      return SizedBox(
      height: 90,
      width: Helper.getScreenWidth(context),
      child: Stack(
        children: [
          Align(
            alignment: Alignment.bottomCenter,
            child: ClipShadow(
              boxShadow: [
                BoxShadow(
                  color: AppColor.placeholder,
                  offset: Offset(
                    10,
                    -5,
                  ),
                  blurRadius: 10,
                ),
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
                    GestureDetector(
                      onTap: () {
                        if (!menu) {
                          Navigator.of(context)
                              .pushReplacementNamed('/homeScreen');
                        }
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          menu
                              ? Image.asset(
                                  Helper.getAssetName(
                                      "more_filled.png", "virtual"),
                                )
                              : Image.asset(
                                  Helper.getAssetName("more.png", "virtual"),
                                ),
                          menu
                              ? Text("Menu",
                                  style: TextStyle(color: AppColor.orange))
                              : Text("Menu"),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        if (!offer) {
                          Navigator.of(context)
                              .pushReplacementNamed('/offerScreen');
                        }
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          offer
                              ? Image.asset(
                                  Helper.getAssetName(
                                      "bag_filled.png", "virtual"),
                                )
                              : Image.asset(
                                  Helper.getAssetName("bag.png", "virtual"),
                                ),
                          offer
                              ? Text("Offers",
                                  style: TextStyle(color: AppColor.orange))
                              : Text("Offers"),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 20,
                    ),
                    GestureDetector(
                      onTap: () {
                        if (!profile) {
                          Navigator.of(context)
                              .pushReplacementNamed(ProfileScreen.routeName);
                        }
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          profile
                              ? Image.asset(
                                  Helper.getAssetName(
                                      "user_filled.png", "virtual"),
                                )
                              : Image.asset(
                                  Helper.getAssetName("user.png", "virtual"),
                                ),
                          profile
                              ? Text("Profile",
                                  style: TextStyle(color: AppColor.orange))
                              : Text("Profile"),
                        ],
                      ),
                    ),
                    GestureDetector(
                      onTap: () {
                        if (!more) {
                          Navigator.of(context)
                              .pushReplacementNamed(MoreScreen.routeName);
                        }
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          more
                              ? Image.asset(
                                  Helper.getAssetName(
                                      "menu_filled.png", "virtual"),
                                )
                              : Image.asset(
                                  Helper.getAssetName("menu.png", "virtual"),
                                ),
                          more
                              ? Text("Profile",
                                  style: TextStyle(color: AppColor.orange))
                              : Text("More"),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: 60,
              width: 60,
              child: FloatingActionButton(
                elevation: 0,
                backgroundColor: home ? AppColor.primary : AppColor.primary,
                onPressed: () {
                  if (!home) {
                    Navigator.of(context)
                        .pushReplacementNamed(HomeScreen.routeName);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Image.asset(
                    'assets/images/delhinightslogo.png',
                    fit: BoxFit.contain,
                    errorBuilder: (context, error, stackTrace) =>
                        const Icon(Icons.home, color: Colors.white),
                  ),
                ),
              ),
            ),
          )
        ],
      ),
    );
  }











  //     return SizedBox(
  //       height: 120,
  //       width: Helper.getScreenWidth(context),
      
  //       // child: Stack(
  //       //   children: [
  //       //     ClipPath(
  //       //       clipper: WaveClipper(),
  //       //       child: Container(
  //       //         color: Colors.deepOrangeAccent,
  //       //         height: 90,
  //       //         alignment: Alignment.center,
  //       child: Stack(
  //         children: [
  //             Align(
  //             alignment: Alignment.bottomCenter,
              
  //             child: Container(
  //             height: 80,
  //             width: Helper.getScreenWidth(context),
  //             padding: const EdgeInsets.symmetric(horizontal: 20),
  //             color: Colors.white,
  //             child: Row(
  //               mainAxisAlignment: MainAxisAlignment.spaceBetween,
  //               children: [
  //                 GestureDetector(
  //                   onTap: () {
  //                     if (!menu) {
  //                     Navigator.of(context).pushReplacementNamed(MenuScreen.routeName);  // written by Ramesh
  //                     }
  //                   },
  //                   child: Column(
  //                     mainAxisAlignment: MainAxisAlignment.center,
  //                     children: [
  //                       menu
  //                           ? Image.asset(
  //                               Helper.getAssetName(
  //                                   "more_filled.png", "virtual"),
  //                             )
  //                           : Image.asset(
  //                               Helper.getAssetName("more.png", "virtual"),
  //                             ),
  //                       menu
  //                           ? Text("Menu",
  //                               style: TextStyle(color: AppColor.orange))
  //                           : Text("Menu"),
  //                     ],
  //                   ),
  //                 ),
  //                 GestureDetector(
  //                   onTap: () {
  //                     if (!offer) {
  //                       Navigator.of(context).pushReplacementNamed(OfferScreen.routeName);  // written by Ramesh
  //                     }
  //                   },
  //                   child: Column(
  //                     mainAxisAlignment: MainAxisAlignment.center,
  //                     children: [
  //                       offer
  //                           ? Image.asset(
  //                               Helper.getAssetName(
  //                                   "bag_filled.png", "virtual"),
  //                             )
  //                           : Image.asset(
  //                               Helper.getAssetName("bag.png", "virtual"),
  //                             ),
  //                       offer
  //                           ? Text("Offers",
  //                               style: TextStyle(color: AppColor.orange))
  //                           : Text("Offers"),
  //                     ],
  //                   ),
  //                 ),
  //                 SizedBox(
  //                   width: 20,
  //                 ),
  //                   SizedBox(
  //                     width: 20,
  //                   ),
  //                   GestureDetector(
  //                     onTap: () {
  //                       if (!profile) {
  //                             Navigator.of(context).pushReplacementNamed(ProfileScreen.routeName);  // written by Ramesh
  //                         Navigator.of(context)
  //                             .pushReplacementNamed('/profile');
  //                       }
  //                     },
  //                     child: Column(
  //                       mainAxisAlignment: MainAxisAlignment.center,
  //                       children: [
  //                         profile
  //                             ? Image.asset(
  //                                 Helper.getAssetName(
  //                                     "user_filled.png", "virtual"),
  //                               )
  //                             : Image.asset(
  //                                 Helper.getAssetName("user.png", "virtual"),
  //                               ),
  //                         profile
  //                             ? Text("Profile",
  //                                 style: TextStyle(color: AppColor.orange))
  //                             : Text("Profile"),
  //                       ],
  //                     ),
  //                   ),
  //                   GestureDetector(
  //                     onTap: () {
  //                       if (!more) {
  //                       Navigator.of(context).pushReplacementNamed(MoreScreen.routeName);  // written by Ramesh
  //                       }
  //                     },
  //                     child: Column(
  //                       mainAxisAlignment: MainAxisAlignment.center,
  //                       children: [
  //                         more
  //                             ? Image.asset(
  //                                 Helper.getAssetName(
  //                                     "menu_filled.png", "virtual"),
  //                               )
  //                             : Image.asset(
  //                                 Helper.getAssetName("menu.png", "virtual"),
  //                               ),
  //                         more
  //                             ? Text("Profile",
  //                                 style: TextStyle(color: AppColor.orange))
  //                             : Text("More"),
  //                       ],
  //                     ),
  //                   ),
  //                 ],
  //               ),
  //             ),
  //           ),
  //         //),
  //             Align(
  //           alignment: Alignment.bottomCenter,
  //           child: SizedBox(
  //             height: 70,
  //             width: 70,
  //             child: FloatingActionButton(
  //               elevation: 0,
  //               backgroundColor: home ? AppColor.orange : AppColor.placeholder,
  //               onPressed: () {
  //                 if (!home) {Navigator.of(context).pushReplacementNamed(HomeScreen.routeName);}
  //               },
  //               child: Image.asset(Helper.getAssetName("home_white.png", "virtual")),
  //             ),
  //           ),
  //         )
  //       ],
  //      ),
  //             );
  //     //       ),
  //     //     ],
  //     //   ),
  //     // );
  // }
}

class WaveClipper extends CustomClipper<Path> {
  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) {
    return false;
  }
  @override
    Path getClip(Size size)
    {
      debugPrint(size.width.toString());
      var path = Path();
      path.moveTo(0,0);
      path.lineTo(size.width * 0.3, 0);
path.quadraticBezierTo(
      size.width * 0.375,
      0,
      size.width * 0.375,
      size.height * 0.1,
    );
    path.cubicTo(
      size.width * 0.4,
      size.height * 0.9,
      size.width * 0.6,
      size.height * 0.9,
      size.width * 0.625,
      size.height * 0.1,
    );
    path.quadraticBezierTo(
      size.width * 0.625,
      0,
      size.width * 0.7,
      0.1,
    );
    path.lineTo(size.width, 0);
    path.lineTo(size.width, size.height);
    path.lineTo(0, size.height);
    path.lineTo(0, 0);
    path.close();
    return path;
    }
}
