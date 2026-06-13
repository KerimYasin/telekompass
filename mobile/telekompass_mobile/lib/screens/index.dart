// ─────────────────────────────────────────────────────────────────────────────
// screens/index.dart
// lib/screens altındaki tüm ekran widget'larını tek noktadan dışa aktarır.
// Diğer dosyalar bu index'i import ederek her ekranı ayrı ayrı import etmek
// zorunda kalmaz.
//
// Ekranlar:
//   • auth/login_screen.dart      → Kullanıcı girişi
//   • auth/register_screen.dart   → Yeni hesap oluşturma
//   • home/home_screen.dart       → Ana dashboard
//   • navigation/...              → Alt navigasyon çerçevesi
//   • news/news_screen.dart       → Telekom haber akışı
//   • plans/plan_list_screen.dart → Tarife listesi
//   • profile/profile_screen.dart → Kullanıcı profili
//   • recommendation/...          → Öneri formu ve sonuçları
// ─────────────────────────────────────────────────────────────────────────────

export 'auth/login_screen.dart';
export 'auth/register_screen.dart';
export 'home/home_screen.dart';
export 'navigation/main_navigation_screen.dart';
export 'news/news_screen.dart';
export 'plans/plan_list_screen.dart';
export 'profile/profile_screen.dart';
export 'profile/favorites_screen.dart';
export 'profile/notifications_screen.dart';
export 'profile/settings_screen.dart';
export 'recommendation/profile_form_screen.dart';
export 'recommendation/recommendations_screen.dart';
