// Fixture summaries, full match detail, timeline events and the pinned product showcase
class TeamScore {
  const TeamScore({required this.teamId, required this.name, required this.score});

  final String teamId;
  final String name;
  final num score;

  factory TeamScore.fromJson(Map<String, dynamic> json) =>
      TeamScore(teamId: json['team_id'] as String, name: json['name'] as String, score: json['score'] as num);
}

class MatchSummary {
  const MatchSummary({
    required this.matchId,
    required this.status,
    required this.outcome,
    required this.home,
    required this.away,
    this.leagueId,
    this.scheduledAt,
    this.venue,
  });

  final String matchId;
  final String? leagueId;
  final String status;
  final String outcome;
  final DateTime? scheduledAt;
  final String? venue;
  final TeamScore home;
  final TeamScore away;

  bool get isLive => status == 'in_progress';
  bool get isUpcoming => status == 'upcoming';

  factory MatchSummary.fromJson(Map<String, dynamic> json) => MatchSummary(
        matchId: json['match_id'] as String,
        leagueId: json['league_id'] as String?,
        status: json['status'] as String,
        outcome: json['outcome'] as String,
        scheduledAt: json['scheduled_at'] == null ? null : DateTime.parse(json['scheduled_at'] as String).toLocal(),
        venue: json['venue'] as String?,
        home: TeamScore.fromJson(json['home'] as Map<String, dynamic>),
        away: TeamScore.fromJson(json['away'] as Map<String, dynamic>),
      );
}

class MatchEvent {
  const MatchEvent({
    required this.sequence,
    required this.eventId,
    required this.type,
    required this.payload,
    required this.compensated,
  });

  final int sequence;
  final String eventId;
  final String type;
  final Map<String, dynamic> payload;
  final bool compensated;

  bool get canBeCorrected => !compensated && (type == 'score' || type == 'discipline' || type == 'tiebreak_winner');

  factory MatchEvent.fromJson(Map<String, dynamic> json) => MatchEvent(
        sequence: json['sequence'] as int,
        eventId: json['event_id'] as String,
        type: json['type'] as String,
        payload: Map<String, dynamic>.from(json['payload'] as Map),
        compensated: json['compensated'] as bool,
      );
}

class PinnedProduct {
  const PinnedProduct({required this.productId, required this.name, required this.fromPriceMinor});

  final String productId;
  final String name;
  final int fromPriceMinor;

  factory PinnedProduct.fromJson(Map<String, dynamic> json) => PinnedProduct(
        productId: json['product_id'] as String,
        name: json['name'] as String,
        fromPriceMinor: json['from_price_minor'] as int,
      );
}

class MatchDetail {
  const MatchDetail({
    required this.summary,
    required this.version,
    required this.events,
    required this.scoringEventTypes,
    required this.canScore,
    this.pinnedProduct,
  });

  final MatchSummary summary;
  final int version;
  final List<MatchEvent> events;
  final List<String> scoringEventTypes;
  final PinnedProduct? pinnedProduct;
  final bool canScore;

  factory MatchDetail.fromJson(Map<String, dynamic> json) => MatchDetail(
        summary: MatchSummary.fromJson(json),
        version: json['version'] as int,
        events: [for (final event in json['events'] as List) MatchEvent.fromJson(event as Map<String, dynamic>)],
        scoringEventTypes: [for (final type in json['scoring_event_types'] as List) type as String],
        pinnedProduct: json['pinned_product'] == null ? null : PinnedProduct.fromJson(json['pinned_product'] as Map<String, dynamic>),
        canScore: json['can_score'] as bool,
      );
}
