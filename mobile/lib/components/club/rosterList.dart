// Active roster list; managers get a labelled action button per player
import 'package:flutter/material.dart';

import '../../models/clubModel.dart';

class RosterList extends StatelessWidget {
  const RosterList({super.key, required this.members, required this.canManage, required this.onManage});

  final List<RosterMember> members;
  final bool canManage;
  final ValueChanged<RosterMember> onManage;

  @override
  Widget build(BuildContext context) {
    if (members.isEmpty) {
      return const Padding(padding: EdgeInsets.all(16), child: Text('No players registered yet.'));
    }
    return Column(
      children: [
        for (final member in members)
          ListTile(
            leading: CircleAvatar(child: Text(member.position.toUpperCase().substring(0, member.position.length.clamp(1, 2)))),
            title: Text(member.name),
            subtitle: Text([
              member.role.replaceAll('_', ' '),
              if (member.isOnLoan) 'on loan until ${member.loanEndDate}',
            ].join(' · ')),
            trailing: canManage
                ? IconButton(
                    tooltip: 'Manage ${member.name}',
                    icon: const Icon(Icons.swap_horiz),
                    onPressed: () => onManage(member),
                  )
                : null,
          ),
      ],
    );
  }
}
