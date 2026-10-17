// Event timeline in log order; corrected events are struck through and correctable ones offer "Correct"
import 'package:flutter/material.dart';

import '../../models/matchModel.dart';

class EventTimeline extends StatelessWidget {
  const EventTimeline({super.key, required this.events, required this.teamName, required this.canCorrect, required this.onCorrect});

  final List<MatchEvent> events;
  final String Function(String teamId) teamName;
  final bool canCorrect;
  final ValueChanged<MatchEvent> onCorrect;

  String describe(MatchEvent event) {
    final team = event.payload['team_id'] is String ? teamName(event.payload['team_id'] as String) : null;
    return switch (event.type) {
      'match_init' => 'Match created',
      'match_start' => 'Kick-off',
      'match_end' => 'Full time',
      'score' => '${(event.payload['event_type'] as String).replaceAll('_', ' ')} — $team',
      'discipline' => 'Discipline ${event.payload['points']} — $team',
      'tiebreak_winner' => 'Tie-break won by $team',
      'compensation' => 'Correction: ${event.payload['reason']}',
      _ => event.type,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return const Padding(padding: EdgeInsets.all(16), child: Text('No events yet. The timeline fills in once the match starts.'));
    }
    return Column(
      children: [
        for (final event in events.reversed)
          ListTile(
            leading: CircleAvatar(child: Text('${event.sequence}')),
            title: Text(
              describe(event),
              style: event.compensated ? const TextStyle(decoration: TextDecoration.lineThrough) : null,
            ),
            subtitle: event.compensated ? const Text('Corrected — no longer counts') : null,
            trailing: canCorrect && event.canBeCorrected
                ? TextButton(onPressed: () => onCorrect(event), child: const Text('Correct'))
                : null,
          ),
      ],
    );
  }
}
