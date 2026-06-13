/// Named routes for the application
class AppRoutes {
  // Auth
  static const String login = '/login';
  static const String register = '/register';

  // Main
  static const String home = '/home';
  static const String splashScreen = '/';

  // Plans
  static const String planslist = '/plans';
  static const String planDetail = '/plans/:id';
  static const String planComparison = '/plans/comparison';

  // News
  static const String news = '/news';

  // Profile
  static const String profile = '/profile';

  // Favorites
  static const String favorites = '/favorites';

  // Utility method to generate plan detail route
  static String planDetailRoute(String planId) => '/plans/$planId';
}
