import 'package:flutter/material.dart';

class AppRoutes {
  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String home = '/home';
  static const String plans = '/plans';
  static const String planDetail = '/planDetail';
  static const String comparison = '/comparison';
  static const String news = '/news';
  static const String newsDetail = '/newsDetail';
  static const String profile = '/profile';
  static const String settings = '/settings';
  static const String favorites = '/favorites';

  static Map<String, WidgetBuilder> getRoutes(BuildContext context) {
    return {
      splash: (context) => const SplashScreen(),
      // Akan ditambahkan sesuai kebutuhan
    };
  }
}

class AppNavigator {
  static void navigateTo(
    BuildContext context,
    String routeName, {
    Object? arguments,
  }) {
    Navigator.of(context).pushNamed(routeName, arguments: arguments);
  }

  static void navigateAndReplace(
    BuildContext context,
    String routeName, {
    Object? arguments,
  }) {
    Navigator.of(context).pushReplacementNamed(routeName, arguments: arguments);
  }

  static void navigateAndRemoveUntil(
    BuildContext context,
    String routeName,
    RoutePredicate predicate, {
    Object? arguments,
  }) {
    Navigator.of(
      context,
    ).pushNamedAndRemoveUntil(routeName, predicate, arguments: arguments);
  }

  static void pop(BuildContext context, {dynamic result}) {
    Navigator.of(context).pop(result);
  }

  static void popUntil(BuildContext context, RoutePredicate predicate) {
    Navigator.of(context).popUntil(predicate);
  }

  static void popToHome(BuildContext context) {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
