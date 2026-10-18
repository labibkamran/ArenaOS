// Role-aware home shell: sliding bottom tab bar (Fixtures, Standings, Store, Club, Profile) under a top bar with the connection badge
import 'package:flutter/material.dart';

import '../../components/layout/appTopBar.dart';
import '../../components/layout/slidingTabBar.dart';
import '../../state/appScope.dart';
import '../club/clubScreen.dart';
import '../fixtures/fixturesScreen.dart';
import '../live/scanScreen.dart';
import '../profile/profileScreen.dart';
import '../standings/standingsScreen.dart';
import '../store/storeScreen.dart';

const _tabs = [
  TabItem(label: 'Fixtures', icon: Icons.event_outlined, selectedIcon: Icons.event),
  TabItem(label: 'Standings', icon: Icons.leaderboard_outlined, selectedIcon: Icons.leaderboard),
  TabItem(label: 'Store', icon: Icons.storefront_outlined, selectedIcon: Icons.storefront),
  TabItem(label: 'Club', icon: Icons.shield_outlined, selectedIcon: Icons.shield),
  TabItem(label: 'Profile', icon: Icons.person_outline, selectedIcon: Icons.person),
];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final deps = AppScope.of(context);
      final leagues = deps.auth.home?.leagues ?? const [];
      final preferred = deps.auth.user?.leagueId;
      if (deps.league.leagueId == null && leagues.isNotEmpty) {
        deps.league.select(leagues.any((league) => league.id == preferred) ? preferred! : leagues.first.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final deps = AppScope.of(context);
    final user = deps.auth.user!;
    return Scaffold(
      appBar: AppTopBar(
        title: _tabs[_tab].label,
        actions: [
          Semantics(
            identifier: 'scan-qr',
            child: IconButton(
              tooltip: 'Scan a match QR code',
              icon: const Icon(Icons.qr_code_scanner_rounded),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ScanScreen())),
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          const FixturesScreen(),
          const StandingsScreen(),
          const StoreScreen(),
          ClubTab(user: user),
          const ProfileScreen(),
        ],
      ),
      bottomNavigationBar: SlidingTabBar(items: _tabs, index: _tab, onSelected: (index) => setState(() => _tab = index)),
    );
  }
}
