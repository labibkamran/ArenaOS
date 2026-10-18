// Deep-link targets and guest live data: match score, co-stream session and chat messages
enum LinkKind { match, costream, player, club }

class DeepLinkTarget {
  const DeepLinkTarget(this.kind, this.id);

  final LinkKind kind;
  final String id;

  static DeepLinkTarget? parse(String? raw) {
    final uri = raw == null ? null : Uri.tryParse(raw);
    if (uri == null || uri.scheme != 'nascon') return null;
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
  });

  final String matchId;
  final String status;
  final String homeName;
  final String awayName;
  final String scoreText;
  final String? chatRoomId;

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
  );

  LiveScore withUpdate(Map<String, dynamic> json) => LiveScore(
    matchId: matchId,
    status: json['status'] as String,
    homeName: homeName,
    awayName: awayName,
    scoreText: json['score_text'] as String,
    chatRoomId: chatRoomId,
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
  });

  final String sessionId;
  final String status;
  final String? activeHost;
  final List<String> participants;
  final String layout;
  final String playbackUrl;
  final String chatRoomId;

  factory CostreamSession.fromJson(Map<String, dynamic> json) =>
      CostreamSession(
        sessionId: json['session_id'] as String,
        status: json['status'] as String,
        activeHost: json['active_host'] as String?,
        participants: List<String>.from(json['active_participants'] as List),
        layout: json['layout'] as String,
        playbackUrl: json['composite_playback_url'] as String,
        chatRoomId: json['chat_room_id'] as String,
      );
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
