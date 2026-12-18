import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:restaurant_app/firebase_options.dart';
import 'package:restaurant_app/providers/cart_provider.dart';
import 'package:restaurant_app/providers/auth_provider.dart';
import 'package:restaurant_app/providers/favorites_provider.dart';
import 'package:firebase_app_check/firebase_app_check.dart';

import 'package:restaurant_app/services/order_service.dart';
import 'package:restaurant_app/screens/enhanced_home_screen.dart';
import 'package:restaurant_app/screens/auth/auth_screens.dart';
import 'package:restaurant_app/widgets/auth_wrapper.dart';
import 'package:restaurant_app/screens/splash_screen.dart';
// import 'package:restaurant_app/services/stripe_service.dart'; // Removed for web compatibility
//import 'package:restaurant_app/screens/mapsample.dart';

import 'package:restaurant_app/screens/screens_1/changeAddressScreen.dart';
import 'package:restaurant_app/screens/favorites_screen.dart';

import 'package:restaurant_app/screens/screens_1/introScreen.dart';
import 'package:restaurant_app/screens/screens_1/homeScreen.dart';
import 'package:restaurant_app/screens/screens_1/menuScreen.dart';
import 'package:restaurant_app/screens/screens_1/moreScreen.dart';
import 'package:restaurant_app/screens/screens_1/offerScreen.dart';
import 'package:restaurant_app/screens/profile_screen.dart';
import 'package:restaurant_app/screens/reorder_screen.dart';
import 'package:restaurant_app/screens/enhanced_cart_screen.dart';
import 'package:restaurant_app/screens/screens_1/dessertScreen.dart';
import 'package:restaurant_app/screens/screens_1/individualItem.dart';
import 'package:restaurant_app/screens/screens_1/paymentScreen.dart';
import 'package:restaurant_app/screens/screens_1/notificationScreen.dart';
import 'package:restaurant_app/screens/screens_1/aboutScreen.dart';
import 'package:restaurant_app/screens/screens_1/inboxScreen.dart';
import 'package:restaurant_app/screens/screens_1/myOrderScreen.dart';
import 'package:restaurant_app/screens/screens_1/checkoutScreen.dart';
import 'package:flutter/foundation.dart';
// Add this import
import 'package:restaurant_app/services/offer_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    // Initialize Firebase
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    print('Firebase initialized successfully');
    if (!kIsWeb) {
      FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
      await FirebasePerformance.instance.setPerformanceCollectionEnabled(true);
    }
  } catch (e) {
    print('Error during initialization: $e');
    return;
  }

  try {
    if (defaultTargetPlatform == TargetPlatform.android) {
      await FirebaseAppCheck.instance.activate(
        androidProvider:
            kDebugMode ? AndroidProvider.debug : AndroidProvider.playIntegrity,
      );
    }
  } catch (e) {
    print('App Check failed, continuing: $e');
  }

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: (_) => AuthProvider()),
      ChangeNotifierProxyProvider<AuthProvider, CartProvider>(
        create: (_) => CartProvider(),
        update: (_, auth, cart) => cart!..setUserId(auth.user?.uid),
      ),
      ChangeNotifierProxyProvider<AuthProvider, FavoritesProvider>(
        create: (_) => FavoritesProvider(),
        update: (_, auth, favorites) => favorites!..setUserId(auth.user?.uid),
      ),

      ChangeNotifierProvider<OrderService>(create: (_) => OrderService()),

      // below code from other app to integrate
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
      theme: ThemeData(fontFamily: 'Metropolis', fontFamilyFallback: const ['Noto Color Emoji', 'Apple Color Emoji', 'Segoe UI Emoji']),
      home: const SplashScreen(),
      routes: {
        // Customer app routes
        '/offerScreen': (context) => const OfferScreen(),
        '/homeScreen': (context) => const EnhancedHomeScreen(),
        '/favoritesScreen': (context) => const FavoritesScreen(),
        '/profileScreen': (context) => const ProfileScreen(),
        ReorderScreen.routeName: (context) => const ReorderScreen(),
        '/cart': (context) => const EnhancedCartScreen(orderType: 'pickup'),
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
        '/landingScreen': (context) => const AuthWelcomeScreen(),
        '/loginScreen': (context) => const AuthSignInScreen(),
        '/signUpScreen': (context) => const AuthSignUpScreen(),
        '/forgetPwScreen': (context) => const AuthSignInScreen(),
        '/sentOTPScreen': (context) => AuthOtpScreen(
              phoneNumber:
                  context.read<AuthProvider>().pendingPhoneNumber ?? '',
            ),
        '/introScreen': (context) => const IntroScreen(),
      },
    ),
  ));
}
