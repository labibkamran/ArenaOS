// Signed-in user returned by the login API and the role helpers derived from it
class SessionUser {
  const SessionUser({
    required this.userId,
    required this.email,
    required this.displayName,
    required this.role,
    this.tenantId,
    this.leagueId,
    this.clubId,
    this.playerId,
  });

  final String userId;
  final String email;
  final String displayName;
  final String role;
  final String? tenantId;
  final String? leagueId;
  final String? clubId;
  final String? playerId;

  bool get isOrganizer => role == 'league_organizer' || role == 'super_admin';
  bool get isClubManager => role == 'club_manager' || role == 'super_admin';

  String get roleLabel => const {
        'super_admin': 'Platform admin',
        'league_organizer': 'League organizer',
        'club_manager': 'Club manager',
        'player': 'Player',
        'viewer': 'Viewer',
      }[role] ??
      role;

  factory SessionUser.fromJson(Map<String, dynamic> json) => SessionUser(
        userId: json['user_id'] as String,
        email: json['email'] as String,
        displayName: json['display_name'] as String,
        role: json['role'] as String,
        tenantId: json['tenant_id'] as String?,
        leagueId: json['league_id'] as String?,
        clubId: json['club_id'] as String?,
        playerId: json['player_id'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'user_id': userId,
        'email': email,
        'display_name': displayName,
        'role': role,
        'tenant_id': tenantId,
        'league_id': leagueId,
        'club_id': clubId,
        'player_id': playerId,
      };
}
