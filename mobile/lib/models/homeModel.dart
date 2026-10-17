// Home payload: tenant branding, leagues, clubs and role capabilities
class TenantBrand {
  const TenantBrand({required this.tenantId, required this.name, required this.primaryColor});

  final String tenantId;
  final String name;
  final String primaryColor;

  factory TenantBrand.fromJson(Map<String, dynamic> json) => TenantBrand(
        tenantId: json['tenant_id'] as String,
        name: json['name'] as String,
        primaryColor: json['primary_color'] as String,
      );
}

class NamedRef {
  const NamedRef({required this.id, required this.name, this.detail});

  final String id;
  final String name;
  final String? detail;
}

class HomeData {
  const HomeData({
    required this.tenant,
    required this.leagues,
    required this.clubs,
    required this.canScore,
    required this.canManageRoster,
  });

  final TenantBrand? tenant;
  final List<NamedRef> leagues;
  final List<NamedRef> clubs;
  final bool canScore;
  final bool canManageRoster;

  factory HomeData.fromJson(Map<String, dynamic> json) {
    final capabilities = json['capabilities'] as Map<String, dynamic>;
    return HomeData(
      tenant: json['tenant'] == null ? null : TenantBrand.fromJson(json['tenant'] as Map<String, dynamic>),
      leagues: [
        for (final league in json['leagues'] as List)
          NamedRef(id: league['league_id'] as String, name: league['name'] as String, detail: league['sport_id'] as String),
      ],
      clubs: [for (final club in json['clubs'] as List) NamedRef(id: club['club_id'] as String, name: club['name'] as String)],
      canScore: capabilities['can_score'] as bool,
      canManageRoster: capabilities['can_manage_roster'] as bool,
    );
  }
}
