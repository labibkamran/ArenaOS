// Role-aware home shell: bottom navigation for Fixtures, Standings, Store and Club with the sync status bar
import 'package:flutter/material.dart';

import '../../components/layout/appTopBar.dart';
import '../../state/appScope.dart';
import '../club/clubScreen.dart';
import '../fixtures/fixturesScreen.dart';
import '../settings/settingsScreen.dart';
import '../standings/standingsScreen.dart';
import '../store/storeScreen.dart';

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
    final tenantName = deps.auth.home?.tenant?.name ?? 'NaSCon League';
    const titles = ['Fixtures', 'Standings', 'Store', 'Club'];
    return Scaffold(
      appBar: AppTopBar(
        title: '${titles[_tab]} · $tenantName',
        actions: [
          IconButton(
            tooltip: 'Settings and sign out',
            icon: const Icon(Icons.account_circle),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen())),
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
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.event_outlined), selectedIcon: Icon(Icons.event), label: 'Fixtures'),
          NavigationDestination(icon: Icon(Icons.leaderboard_outlined), selectedIcon: Icon(Icons.leaderboard), label: 'Standings'),
          NavigationDestination(icon: Icon(Icons.storefront_outlined), selectedIcon: Icon(Icons.storefront), label: 'Store'),
          NavigationDestination(icon: Icon(Icons.groups_outlined), selectedIcon: Icon(Icons.groups), label: 'Club'),
        ],
      ),
    );
  }
}
