// League table rows with qualification status and team display names
class StandingRow {
  const StandingRow({
    required this.rank,
    required this.teamId,
    required this.played,
    required this.won,
    required this.drawn,
    required this.lost,
    required this.diff,
    required this.points,
    required this.scored,
    required this.status,
  });

  final int rank;
  final String teamId;
  final int played;
  final int won;
  final int drawn;
  final int lost;
  final num diff;
  final int points;
  final num scored;
  final String status;

  factory StandingRow.fromJson(Map<String, dynamic> json) => StandingRow(
        rank: json['rank'] as int,
        teamId: json['team_id'] as String,
        played: json['played'] as int,
        won: json['won'] as int,
        drawn: json['drawn'] as int,
        lost: json['lost'] as int,
        diff: json['diff'] as num,
        points: json['points'] as int,
        scored: (json['scored'] as num?) ?? 0,
        status: json['status'] as String,
      );
}

class Standings {
  const Standings({required this.leagueId, required this.qualificationSpots, required this.rows, required this.teamNames});

  final String leagueId;
  final int qualificationSpots;
  final List<StandingRow> rows;
  final Map<String, String> teamNames;

  String nameOf(String teamId) => teamNames[teamId] ?? teamId;

  factory Standings.fromJson(Map<String, dynamic> json) => Standings(
        leagueId: json['league_id'] as String,
        qualificationSpots: json['qualification_spots'] as int,
        rows: [for (final row in json['table'] as List) StandingRow.fromJson(row as Map<String, dynamic>)],
        teamNames: Map<String, String>.from(json['team_names'] as Map),
      );
}
