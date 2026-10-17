// Points table with qualification status shown as text + icon, scrollable horizontally on narrow screens
import 'package:flutter/material.dart';

import '../../models/standingsModel.dart';
import '../../theme/appTheme.dart';
import '../shared/statusLabel.dart';

StatusLabel qualificationLabel(String status) => switch (status) {
      'clinched' => const StatusLabel(text: 'Qualified', icon: Icons.verified, color: AppColors.success),
      'eliminated' => const StatusLabel(text: 'Out', icon: Icons.block, color: AppColors.danger),
      _ => const StatusLabel(text: 'In contention', icon: Icons.hourglass_bottom, color: AppColors.warning),
    };

class StandingsTable extends StatelessWidget {
  const StandingsTable({super.key, required this.standings});

  final Standings standings;

  @override
  Widget build(BuildContext context) {
    String diffText(num value) => value is int ? (value > 0 ? '+$value' : '$value') : value.toStringAsFixed(3);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 14,
        headingTextStyle: Theme.of(context).textTheme.labelLarge,
        columns: const [
          DataColumn(label: Text('#'), numeric: true),
          DataColumn(label: Text('Team')),
          DataColumn(label: Tooltip(message: 'Played', child: Text('P')), numeric: true),
          DataColumn(label: Tooltip(message: 'Won', child: Text('W')), numeric: true),
          DataColumn(label: Tooltip(message: 'Drawn', child: Text('D')), numeric: true),
          DataColumn(label: Tooltip(message: 'Lost', child: Text('L')), numeric: true),
          DataColumn(label: Tooltip(message: 'Difference', child: Text('Diff')), numeric: true),
          DataColumn(label: Tooltip(message: 'Points', child: Text('Pts')), numeric: true),
          DataColumn(label: Text('Status')),
        ],
        rows: [
          for (final row in standings.rows)
            DataRow(cells: [
              DataCell(Text('${row.rank}')),
              DataCell(Text(standings.nameOf(row.teamId), style: const TextStyle(fontWeight: FontWeight.w600))),
              DataCell(Text('${row.played}')),
              DataCell(Text('${row.won}')),
              DataCell(Text('${row.drawn}')),
              DataCell(Text('${row.lost}')),
              DataCell(Text(diffText(row.diff))),
              DataCell(Text('${row.points}', style: const TextStyle(fontWeight: FontWeight.bold))),
              DataCell(qualificationLabel(row.status)),
            ]),
        ],
      ),
    );
  }
}
