// League selector shared by the fixtures and standings tabs
import 'package:flutter/material.dart';

import '../../models/homeModel.dart';
import '../../theme/appTheme.dart';

class LeaguePicker extends StatelessWidget {
  const LeaguePicker({super.key, required this.leagues, required this.selectedId, required this.onChanged});

  final List<NamedRef> leagues;
  final String? selectedId;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.sm),
      child: DropdownButtonFormField<String>(
        initialValue: selectedId,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'League'),
        items: [
          for (final league in leagues)
            DropdownMenuItem(value: league.id, child: Text('${league.name} · ${league.detail}', overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (value) {
          if (value != null) onChanged(value);
        },
      ),
    );
  }
}
