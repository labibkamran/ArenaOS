// Deep-link targets and guest live data: match score, co-stream session and chat messages
enum LinkKind { match, costream, player, club }

class DeepLinkTarget {
  const DeepLinkTarget(this.kind, this.id);

  final LinkKind kind;
  final String id;

  static DeepLinkTarget? parse(String? raw) {
    final uri = raw == null ? null : Uri.tryParse(raw);
    if (uri == null || uri.scheme != 'arenaos') return null;
    final segments = [
      if (uri.host.isNotEmpty) uri.host,
      ...uri.pathSegments.where((segment) => segment.isNotEmpty),
    ];
    if (segments.length < 2) return null;
    final id = segments[1];
    if (segments.first == 'stream' || id.startsWith('cs-session-')) {
      return DeepLinkTarget(LinkKind.costream, id);
    }
    if (id.startsWith('player-')) return DeepLinkTarget(LinkKind.player, id);
    if (id.startsWith('club-')) return DeepLinkTarget(LinkKind.club, id);
    return DeepLinkTarget(LinkKind.match, id);
  }
}

class LiveScore {
  const LiveScore({
    required this.matchId,
    required this.status,
    required this.homeName,
    required this.awayName,
    required this.scoreText,
    this.chatRoomId,
    this.streamPath,
  });

  final String matchId;
  final String status;
  final String homeName;
  final String awayName;
  final String scoreText;
  final String? chatRoomId;
  final String? streamPath;

  bool get isLive => status == 'in_progress';

  factory LiveScore.fromJson(Map<String, dynamic> json) => LiveScore(
    matchId: json['match_id'] as String,
    status: json['status'] as String,
    homeName:
        (json['home'] as Map)['name'] as String? ??
        (json['home'] as Map)['team_id'] as String,
    awayName:
        (json['away'] as Map)['name'] as String? ??
        (json['away'] as Map)['team_id'] as String,
    scoreText: json['score_text'] as String,
    chatRoomId: json['chat_room_id'] as String?,
    streamPath: json['stream_path'] as String?,
  );

  LiveScore withUpdate(Map<String, dynamic> json) => LiveScore(
    matchId: matchId,
    status: json['status'] as String,
    homeName: homeName,
    awayName: awayName,
    scoreText: json['score_text'] as String,
    chatRoomId: chatRoomId,
    streamPath: streamPath,
  );
}

class CostreamSession {
  const CostreamSession({
    required this.sessionId,
    required this.status,
    required this.activeHost,
    required this.participants,
    required this.layout,
    required this.playbackUrl,
    required this.chatRoomId,
    this.participantStreams = const {},
    this.muted = const [],
    this.spotlight,
  });

  final String sessionId;
  final String status;
  final String? activeHost;
  final List<String> participants;
  final String layout;
  final String playbackUrl;
  final String chatRoomId;
  final Map<String, String> participantStreams;
  final List<String> muted;
  final String? spotlight;

  factory CostreamSession.fromJson(Map<String, dynamic> json) =>
      CostreamSession(
        sessionId: json['session_id'] as String,
        status: json['status'] as String,
        activeHost: json['active_host'] as String?,
        participants: List<String>.from(json['active_participants'] as List),
        layout: json['layout'] as String,
        playbackUrl: json['composite_playback_url'] as String,
        chatRoomId: json['chat_room_id'] as String,
        participantStreams: Map<String, String>.from((json['participant_streams'] as Map?) ?? const {}),
        muted: List<String>.from(((json['controls'] as Map?)?['muted'] as List?) ?? const []),
        spotlight: (json['controls'] as Map?)?['spotlight'] as String?,
      );
}

class StreamKeyInfo {
  const StreamKeyInfo({required this.streamKey, required this.status, required this.rtmpUrl});

  final String streamKey;
  final String status;
  final String? rtmpUrl;

  bool get isActive => status == 'active';

  factory StreamKeyInfo.fromJson(Map<String, dynamic> json) => StreamKeyInfo(
        streamKey: json['stream_key'] as String,
        status: json['status'] as String,
        rtmpUrl: (json['ingest_endpoints'] as Map?)?['rtmp'] as String?,
      );
}

class PlayerSummary {
  const PlayerSummary({required this.playerId, required this.name, required this.clubName});

  final String playerId;
  final String name;
  final String clubName;

  factory PlayerSummary.fromJson(Map<String, dynamic> json) =>
      PlayerSummary(playerId: json['player_id'] as String, name: json['name'] as String, clubName: json['club_name'] as String);
}

class AppNotice {
  const AppNotice({required this.type, required this.title, required this.message, this.sessionId, this.inviteToken});

  final String type;
  final String title;
  final String message;
  final String? sessionId;
  final String? inviteToken;

  bool get isInvite => type == 'costream_invite';

  static AppNotice? fromJson(Map<String, dynamic> json) {
    switch (json['type']) {
      case 'order_status':
        return AppNotice(type: 'order_status', title: 'Order ${json['order_id']}', message: 'Status changed from ${json['from']} to ${json['to']}.');
      case 'costream_invite':
        return AppNotice(
          type: 'costream_invite',
          title: 'Co-stream invite',
          message: 'You are invited to go live in ${json['session_id']}.',
          sessionId: json['session_id'] as String?,
          inviteToken: json['invite_token'] as String?,
        );
    }
    return null;
  }
}

class ChatMessage {
  const ChatMessage({
    required this.messageId,
    required this.sender,
    required this.text,
    required this.flagged,
  });

  final String messageId;
  final String sender;
  final String text;
  final bool flagged;

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    messageId: json['message_id'] as String,
    sender: json['sender'] as String,
    text: json['text'] as String,
    flagged: json['flagged'] as bool? ?? false,
  );
}
