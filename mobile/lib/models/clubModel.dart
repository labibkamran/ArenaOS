// Club profile (venue, staff, history, roster) and the squads a manager can move players to
class RosterMember {
  const RosterMember({
    required this.playerId,
    required this.name,
    required this.position,
    required this.role,
    required this.registrationType,
    required this.leagueId,
    required this.version,
    this.loanEndDate,
  });

  final String playerId;
  final String name;
  final String position;
  final String role;
  final String registrationType;
  final String leagueId;
  final int version;
  final String? loanEndDate;

  bool get isOnLoan => registrationType == 'loan';

  factory RosterMember.fromJson(Map<String, dynamic> json) => RosterMember(
        playerId: json['player_id'] as String,
        name: json['name'] as String,
        position: json['position'] as String,
        role: json['role'] as String,
        registrationType: json['registration_type'] as String,
        leagueId: json['league_id'] as String,
        version: json['version'] as int,
        loanEndDate: json['loan_end_date'] as String?,
      );
}

class StaffMember {
  const StaffMember({required this.role, required this.name});

  final String role;
  final String name;
}

class SeasonRecord {
  const SeasonRecord({required this.season, required this.played, required this.won, required this.drawn, required this.lost});

  final String season;
  final int played;
  final int won;
  final int drawn;
  final int lost;
}

class ClubProfile {
  const ClubProfile({
    required this.clubId,
    required this.name,
    required this.venueName,
    required this.social,
    required this.staff,
    required this.history,
    required this.roster,
  });

  final String clubId;
  final String name;
  final String venueName;
  final Map<String, String> social;
  final List<StaffMember> staff;
  final List<SeasonRecord> history;
  final List<RosterMember> roster;

  factory ClubProfile.fromJson(Map<String, dynamic> json) {
    final venue = (json['venue'] as Map?) ?? const {};
    return ClubProfile(
      clubId: json['club_id'] as String,
      name: json['name'] as String,
      venueName: (venue['name'] as String?) ?? 'Venue not set',
      social: Map<String, String>.from((json['social'] as Map?) ?? const {}),
      staff: [
        for (final member in (json['staff'] as List?) ?? const [])
          StaffMember(role: member['role'] as String, name: member['name'] as String),
      ],
      history: [
        for (final season in (json['history'] as List?) ?? const [])
          SeasonRecord(
            season: season['season'] as String,
            played: season['played'] as int,
            won: season['won'] as int,
            drawn: season['drawn'] as int,
            lost: season['lost'] as int,
          ),
      ],
      roster: [for (final player in json['roster'] as List) RosterMember.fromJson(player as Map<String, dynamic>)],
    );
  }
}

class SquadOption {
  const SquadOption({required this.squadId, required this.name});

  final String squadId;
  final String name;
}

class RosterOptions {
  const RosterOptions({required this.leagueId, required this.windowOpen, required this.windowClose, required this.squads});

  final String leagueId;
  final String windowOpen;
  final String windowClose;
  final List<SquadOption> squads;

  factory RosterOptions.fromJson(Map<String, dynamic> json) {
    final window = json['transfer_window'] as Map<String, dynamic>;
    return RosterOptions(
      leagueId: json['league_id'] as String,
      windowOpen: window['open'] as String,
      windowClose: window['close'] as String,
      squads: [
        for (final squad in json['squads'] as List) SquadOption(squadId: squad['squad_id'] as String, name: squad['name'] as String),
      ],
    );
  }
}
