import 'package:flutter/material.dart';
import '../pages/jelajah_page.dart';
import '../pages/scan_page.dart';
import '../pages/asisten_page.dart';
import '../pages/game_page.dart';
import '../pages/paspor_page.dart';
import '../pages/saran_kesan_page.dart';
import '../pages/profil_page.dart';

final GlobalKey<_MainShellState> mainShellKey =
    GlobalKey<_MainShellState>();

final GlobalKey pasporKey = GlobalKey();

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _idx = 0;

  int get indexAktif => _idx;

  void pindahTab(int index) {
    if (index < 0 || index >= _pages.length) return;
    setState(() => _idx = index);
  }

  late final List<Widget> _pages = [
    const JelajahPage(),
    const ScanPage(),
    const AsistenPage(),
    const GamePage(),
    PasporPage(key: pasporKey),
    const SaranKesanPage(),
    const ProfilPage(),
  ];

  @override
  Widget build(BuildContext context) {
    const bgColor = Color(0xFFFAF2EA);
    const primaryColor = Color(0xFFC47959);
    const darkBrown = Color(0xFF3B2418);

    return Scaffold(
      body: IndexedStack(
        index: _idx,
        children: _pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: NavigationBar(
          selectedIndex: _idx,
          onDestinationSelected: pindahTab,
          backgroundColor: bgColor,
          indicatorColor: const Color(0xFFEBD7C2),
          elevation: 0,
          labelBehavior:
              NavigationDestinationLabelBehavior.alwaysShow,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.explore_outlined, color: darkBrown),
              selectedIcon: Icon(Icons.explore, color: primaryColor),
              label: 'Jelajah',
            ),
            NavigationDestination(
              icon: Icon(Icons.camera_alt_outlined, color: darkBrown),
              selectedIcon: Icon(Icons.camera_alt, color: primaryColor),
              label: 'Scan AI',
            ),
            NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline, color: darkBrown),
              selectedIcon: Icon(Icons.chat_bubble, color: primaryColor),
              label: 'Asisten',
            ),
            NavigationDestination(
              icon: Icon(Icons.sports_esports_outlined, color: darkBrown),
              selectedIcon: Icon(Icons.sports_esports, color: primaryColor),
              label: 'Game',
            ),
            NavigationDestination(
              icon: Icon(Icons.book_outlined, color: darkBrown),
              selectedIcon: Icon(Icons.book, color: primaryColor),
              label: 'Paspor',
            ),
            NavigationDestination(
              icon: Icon(Icons.rate_review_outlined, color: darkBrown),
              selectedIcon: Icon(Icons.rate_review, color: primaryColor),
              label: 'Saran',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline, color: darkBrown),
              selectedIcon: Icon(Icons.person, color: primaryColor),
              label: 'Profil',
            ),
          ],
        ),
      ),
    );
  }
}