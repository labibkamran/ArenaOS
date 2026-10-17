// League hero: stadium photo card with league title, subtitle, league switcher and optional translucent filter pills
import 'package:flutter/material.dart';

import '../../models/homeModel.dart';
import '../../theme/appTheme.dart';

class HeroFilter {
  const HeroFilter(this.label, this.count);

  final String label;
  final int? count;
}

class LeagueHero extends StatelessWidget {
  const LeagueHero({
    super.key,
    required this.leagueName,
    required this.leagues,
    required this.selectedLeagueId,
    required this.onLeagueChanged,
    required this.subtitle,
    this.filters = const [],
    this.selectedFilter = 0,
    this.onFilterChanged,
  });

  final String leagueName;
  final String subtitle;
  final List<NamedRef> leagues;
  final String? selectedLeagueId;
  final ValueChanged<String> onLeagueChanged;
  final List<HeroFilter> filters;
  final int selectedFilter;
  final ValueChanged<int>? onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.sm),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppSpacing.radius + 4), boxShadow: AppShadows.card),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/match_bg.webp',
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.2),
              excludeFromSemantics: true,
              errorBuilder: (context, error, stackTrace) => const ColoredBox(color: AppColors.steel),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x330F172A), Color(0x660F172A), Color(0xD90F172A)],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Align(alignment: Alignment.topRight, child: LeagueSwitcher(leagues: leagues, selectedId: selectedLeagueId, onChanged: onLeagueChanged, onPhoto: true)),
                const SizedBox(height: 56),
                Text(leagueName, style: textTheme.headlineSmall?.copyWith(color: Colors.white, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(subtitle, style: textTheme.bodyMedium?.copyWith(color: AppColors.onGlassMuted)),
                if (filters.isNotEmpty) const SizedBox(height: AppSpacing.md),
                if (filters.isNotEmpty)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (var i = 0; i < filters.length; i++)
                        Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.sm),
                          child: _FilterPill(filter: filters[i], selected: i == selectedFilter, onTap: () => onFilterChanged?.call(i)),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({required this.filter, required this.selected, required this.onTap});

  final HeroFilter filter;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = filter.count == null ? filter.label : '${filter.label} ${filter.count}';
    return Semantics(
      button: true,
      selected: selected,
      label: '${filter.label}${filter.count == null ? '' : ', ${filter.count} matches'}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Colors.white : Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: Colors.white.withValues(alpha: selected ? 1 : 0.35)),
          ),
          child: Text(label, style: TextStyle(color: selected ? AppColors.ink : Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
        ),
      ),
    );
  }
}

class LeagueSwitcher extends StatelessWidget {
  const LeagueSwitcher({super.key, required this.leagues, required this.selectedId, required this.onChanged, this.onPhoto = false});

  final List<NamedRef> leagues;
  final String? selectedId;
  final ValueChanged<String> onChanged;
  final bool onPhoto;

  @override
  Widget build(BuildContext context) {
    if (leagues.length < 2) return const SizedBox(height: 40);
    return PopupMenuButton<String>(
      tooltip: 'Switch league',
      initialValue: selectedId,
      onSelected: onChanged,
      position: PopupMenuPosition.under,
      offset: const Offset(0, 8),
      itemBuilder: (context) => [
        for (final league in leagues)
          PopupMenuItem(
            value: league.id,
            height: 56,
            child: Row(children: [
              Icon(
                league.id == selectedId ? Icons.check_circle : Icons.circle_outlined,
                color: league.id == selectedId ? Theme.of(context).colorScheme.primary : AppColors.muted,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(league.name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink)),
                  Text(
                    '${league.detail?[0].toUpperCase() ?? ''}${league.detail?.substring(1) ?? ''}',
                    style: const TextStyle(color: AppColors.muted, fontSize: 13),
                  ),
                ]),
              ),
            ]),
          ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 40),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: onPhoto ? Colors.white.withValues(alpha: 0.16) : Colors.white.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: onPhoto ? Colors.white.withValues(alpha: 0.35) : Colors.white),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.swap_horiz, color: onPhoto ? Colors.white : AppColors.ink, size: 18),
            const SizedBox(width: 6),
            Text('League', style: TextStyle(color: onPhoto ? Colors.white : AppColors.ink, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}
