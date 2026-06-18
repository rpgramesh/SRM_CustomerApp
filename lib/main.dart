import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:restaurant_app/firebase_options.dart';
import 'package:restaurant_app/providers/cart_provider.dart';
import 'package:restaurant_app/providers/auth_provider.dart';
import 'package:restaurant_app/providers/favorites_provider.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;

import 'package:restaurant_app/services/order_service.dart';
import 'package:restaurant_app/screens/enhanced_home_screen.dart';
// import 'package:restaurant_app/services/stripe_service.dart'; // Removed for web compatibility
//import 'package:restaurant_app/screens/mapsample.dart';

import 'package:restaurant_app/screens/screens_1/changeAddressScreen.dart';
import 'package:restaurant_app/screens/favorites_screen.dart';

import 'package:restaurant_app/screens/screens_1/landingScreen.dart';
import 'package:restaurant_app/screens/screens_1/loginScreen.dart';
import 'package:restaurant_app/screens/screens_1/signUpscreen.dart';
//import 'package:restaurant_app/screens/screens_1/registerScreen.dart';
import 'package:restaurant_app/screens/screens_1/forgetPwScreen.dart';
import 'package:restaurant_app/screens/screens_1/sentOTPScreen.dart';
import 'package:restaurant_app/screens/screens_1/newPwScreen.dart';
import 'package:restaurant_app/screens/screens_1/introScreen.dart';
import 'package:restaurant_app/screens/screens_1/homeScreen.dart';
import 'package:restaurant_app/screens/screens_1/menuScreen.dart';
import 'package:restaurant_app/screens/screens_1/moreScreen.dart';
import 'package:restaurant_app/screens/screens_1/offerScreen.dart';
import 'package:restaurant_app/screens/screens_1/profileScreen.dart';
import 'package:restaurant_app/screens/screens_1/dessertScreen.dart';
import 'package:restaurant_app/screens/screens_1/individualItem.dart';
import 'package:restaurant_app/screens/screens_1/paymentScreen.dart';
import 'package:restaurant_app/screens/screens_1/notificationScreen.dart';
import 'package:restaurant_app/screens/screens_1/aboutScreen.dart';
import 'package:restaurant_app/screens/screens_1/inboxScreen.dart';
import 'package:restaurant_app/screens/screens_1/myOrderScreen.dart';
import 'package:restaurant_app/screens/screens_1/checkoutScreen.dart';

// Add this import
import 'package:restaurant_app/services/offer_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // Initialize Firebase
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Initialize Firebase App Check only on supported targets
    if (defaultTargetPlatform == TargetPlatform.android) {
      await FirebaseAppCheck.instance.activate(
        androidProvider: AndroidProvider.debug,
      );
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      await FirebaseAppCheck.instance.activate(
        appleProvider: AppleProvider.debug,
      );
    }
    print('Firebase initialized successfully');
  } catch (e) {
    print('Error during initialization: $e');
    return;
  }

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => CartProvider()),
      ChangeNotifierProvider(create: (_) => AuthProvider()),
      ChangeNotifierProvider(create: (_) => FavoritesProvider()),

      ChangeNotifierProvider<OrderService>(create: (_) => OrderService()),

      // below code from other app to integrate
      Provider<LandingScreen>(create: (_) => LandingScreen()),
      Provider<LoginScreen>(create: (_) => LoginScreen()),
      Provider<SignUpScreen>(create: (_) => SignUpScreen()),
      Provider<ForgetPwScreen>(create: (_) => ForgetPwScreen()),
      Provider<SendOTPScreen>(create: (_) => SendOTPScreen()),
      Provider<NewPwScreen>(create: (_) => NewPwScreen()),
      Provider<IntroScreen>(create: (_) => IntroScreen()),
      Provider<HomeScreen>(create: (_) => HomeScreen()),
      Provider<MenuScreen>(create: (_) => MenuScreen()),
      Provider<OfferScreen>(create: (_) => OfferScreen()),
      Provider<OfferService>(create: (_) => OfferService()),
      Provider<ProfileScreen>(create: (_) => ProfileScreen()),
      Provider<MoreScreen>(create: (_) => MoreScreen()),
      Provider<DessertScreen>(create: (_) => DessertScreen()),
      Provider<IndividualItem>(create: (_) => IndividualItem()),
      Provider<PaymentScreen>(create: (_) => PaymentScreen()),
      Provider<NotificationScreen>(create: (_) => NotificationScreen()),
      Provider<AboutScreen>(create: (_) => AboutScreen()),
      Provider<InboxScreen>(create: (_) => InboxScreen()),
      Provider<MyOrderScreen>(create: (_) => MyOrderScreen()),
      Provider<CheckoutScreen>(create: (_) => CheckoutScreen()),
      Provider<ChangeAddressScreen>(create: (_) => ChangeAddressScreen()),
      //Provider<MapSample>(create: (_) => MapSample()),
    ],
    child: MaterialApp(
      theme: ThemeData(fontFamily: 'Metropolis'),
      home: const EnhancedHomeScreen(),
      routes: {
        // Customer app routes
        '/offerScreen': (context) => const OfferScreen(),
        '/homeScreen': (context) => const EnhancedHomeScreen(),
        '/favoritesScreen': (context) => const FavoritesScreen(),
        '/profileScreen': (context) => const ProfileScreen(),
        '/moreScreen': (context) => const MoreScreen(),
        '/menuScreen': (context) => const MenuScreen(),
        '/dessertScreen': (context) => const DessertScreen(),
        '/paymentScreen': (context) => const PaymentScreen(),
        '/notificationScreen': (context) => const NotificationScreen(),
        '/aboutScreen': (context) => const AboutScreen(),
        '/inboxScreen': (context) => const InboxScreen(),
        '/myOrderScreen': (context) => const MyOrderScreen(),
        '/checkoutScreen': (context) => const CheckoutScreen(),
        '/changeAddressScreen': (context) => const ChangeAddressScreen(),

        // Auth routes
        '/landingScreen': (context) => const LandingScreen(),
        '/loginScreen': (context) => const LoginScreen(),
        '/signUpScreen': (context) => const SignUpScreen(),
        '/forgetPwScreen': (context) => const ForgetPwScreen(),
        '/sentOTPScreen': (context) => const SendOTPScreen(),
        '/newPwScreen': (context) => const NewPwScreen(),
        '/introScreen': (context) => const IntroScreen(),
      },
    ),
  ));
}
