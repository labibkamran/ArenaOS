// Roster rows: position badge, name, role and loan tags, and a labelled Manage pill for club managers
import 'package:flutter/material.dart';

import '../../models/clubModel.dart';
import '../../theme/appTheme.dart';

class RosterList extends StatelessWidget {
  const RosterList({super.key, required this.members, required this.canManage, required this.onManage, this.selfPlayerId});

  final List<RosterMember> members;
  final bool canManage;
  final ValueChanged<RosterMember> onManage;
  final String? selfPlayerId;

  @override
  Widget build(BuildContext context) {
    if (members.isEmpty) {
      return const Padding(padding: EdgeInsets.all(AppSpacing.md), child: Text('No players registered yet.'));
    }
    return Column(children: [
      for (var i = 0; i < members.length; i++) ...[
        if (i > 0) const Divider(height: 1, indent: AppSpacing.md, endIndent: AppSpacing.md),
        _RosterRow(member: members[i], canManage: canManage, isSelf: members[i].playerId == selfPlayerId, onManage: () => onManage(members[i])),
      ],
      const SizedBox(height: AppSpacing.sm),
    ]);
  }
}

class _RosterRow extends StatelessWidget {
  const _RosterRow({required this.member, required this.canManage, required this.isSelf, required this.onManage});

  final RosterMember member;
  final bool canManage;
  final bool isSelf;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final brand = Theme.of(context).colorScheme.primary;
    final textTheme = Theme.of(context).textTheme;
    final isCaptain = member.role == 'captain' || member.role == 'vice_captain';
    final roleLabel = member.role.replaceAll('_', '-');
    return Semantics(
      container: true,
      label: '${member.name}, ${member.position}, $roleLabel${member.isOnLoan ? ', on loan until ${member.loanEndDate}' : ''}',
      child: Container(
        margin: isSelf ? const EdgeInsets.symmetric(horizontal: AppSpacing.sm) : EdgeInsets.zero,
        padding: EdgeInsets.symmetric(horizontal: isSelf ? AppSpacing.sm : AppSpacing.md, vertical: 10),
        decoration: isSelf
            ? BoxDecoration(
                color: brand.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(color: brand.withValues(alpha: 0.5)),
              )
            : null,
        child: Row(children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              gradient: LinearGradient(colors: [AppColors.night, Color.lerp(AppColors.steel, brand, 0.5)!], begin: Alignment.topLeft, end: Alignment.bottomRight),
            ),
            child: Text(member.position.toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(member.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.titleSmall?.copyWith(color: AppColors.ink)),
              const SizedBox(height: 4),
              Wrap(spacing: 6, runSpacing: 4, children: [
                _Tag(text: '${roleLabel[0].toUpperCase()}${roleLabel.substring(1)}', icon: isCaptain ? Icons.star_rounded : null, strong: isCaptain),
                if (member.isOnLoan) _Tag(text: 'On loan to ${member.loanEndDate}', icon: Icons.swap_horiz),
                if (isSelf) const _Tag(text: 'You', icon: Icons.person, strong: true),
              ]),
            ]),
          ),
          if (canManage)
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.night,
                backgroundColor: Colors.white.withValues(alpha: 0.85),
                side: const BorderSide(color: Colors.white),
                minimumSize: const Size(AppSpacing.minTouch, AppSpacing.minTouch),
              ),
              onPressed: onManage,
              icon: const Icon(Icons.swap_horiz, size: 18),
              label: const Text('Manage'),
            ),
        ]),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text, this.icon, this.strong = false});

  final String text;
  final IconData? icon;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: strong ? AppColors.night : Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: strong ? AppColors.night : Colors.white),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 14, color: strong ? const Color(0xFFFBBF24) : AppColors.ink), const SizedBox(width: 3)],
        Text(text, style: TextStyle(color: strong ? Colors.white : AppColors.ink, fontSize: 12, fontWeight: FontWeight.w700)),
      ]),
    );
  }
}
