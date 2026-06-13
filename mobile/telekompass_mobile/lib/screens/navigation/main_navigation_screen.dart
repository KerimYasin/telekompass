// ─────────────────────────────────────────────────────────────────────────────
// main_navigation_screen.dart
// Uygulamann alt navigasyon çubuğunu (BottomNavigationBar) ve tab içeriklerini
// yöneten ana kapı ekranı. Kullanıcı bir sekmeye ilk tıkladığında ilgili ekran
// yüklenirken, ziyaret edilmemiş sekmeler boş widget olarak durur (lazy loading).
// ─────────────────────────────────────────────────────────────────────────────
import 'package:flutter/material.dart';

import '../home/home_screen.dart';
import '../news/news_screen.dart';
import '../plans/plan_list_screen.dart';
import '../profile/profile_screen.dart';
import '../recommendation/profile_form_screen.dart';

/// [MainNavigationScreen] — Alt navigasyon çubuğunu barındıran çerçeve ekran.
/// 5 sekme içerir: Ana Sayfa, Planlar, Haberler, Öneri Al, Profil.
class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

/// [_MainNavigationScreenState] — Navigasyon state yönetimi.
/// [_selectedIndex]: aktif sekme indeksi.
/// [_visitedTabs]: daha önce ziyaret edilen sekme indekslerini tutar;
/// ziyaret edilmemiş sekmeler boş [SizedBox] olarak gösterilir (bellek tasarrufu).
class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 0;
  final Set<int> _visitedTabs = {0};

  /// Sekme değişitirme metodu. Seçilen sekmenin indeksini [_visitedTabs]'a ekler
  /// ve aktif sekmeyi günceller.
  void _selectTab(int index) {
    setState(() {
      _visitedTabs.add(index);
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      _visitedTabs.contains(0)
          ? HomeScreen(onNavigateToTab: _selectTab)
          : const SizedBox.shrink(),
      _visitedTabs.contains(1)
          ? const PlanListScreen()
          : const SizedBox.shrink(),
      _visitedTabs.contains(2) ? const NewsScreen() : const SizedBox.shrink(),
      _visitedTabs.contains(3)
          ? const ProfileFormScreen()
          : const SizedBox.shrink(),
      _visitedTabs.contains(4)
          ? const ProfileScreen()
          : const SizedBox.shrink(),
    ];

    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Ana Sayfa',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'Planlar',
          ),
          NavigationDestination(
            icon: Icon(Icons.campaign_outlined),
            selectedIcon: Icon(Icons.campaign),
            label: 'Haberler',
          ),
          NavigationDestination(
            icon: Icon(Icons.auto_awesome_outlined),
            selectedIcon: Icon(Icons.auto_awesome),
            label: 'Öneri Al',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
