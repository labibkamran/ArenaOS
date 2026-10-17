// Offline action in the exact contract 5.14 format plus its local status and sync result
enum ActionStatus { pending, applied, rejected }

class QueuedAction {
  const QueuedAction({
    required this.actionId,
    required this.type,
    required this.queuedAt,
    required this.baseVersion,
    required this.payload,
    required this.description,
    this.status = ActionStatus.pending,
    this.errorCode,
  });

  final String actionId;
  final String type;
  final String queuedAt;
  final int baseVersion;
  final Map<String, dynamic> payload;
  final String description;
  final ActionStatus status;
  final String? errorCode;

  Map<String, dynamic> toContractJson() => {
        'action_id': actionId,
        'type': type,
        'queued_at': queuedAt,
        'base_version': baseVersion,
        'payload': payload,
      };

  QueuedAction withResult(ActionStatus value, String? code) => QueuedAction(
        actionId: actionId,
        type: type,
        queuedAt: queuedAt,
        baseVersion: baseVersion,
        payload: payload,
        description: description,
        status: value,
        errorCode: code,
      );
}

class ActionResult {
  const ActionResult({required this.actionId, required this.status, required this.errorCode});

  final String actionId;
  final String status;
  final String? errorCode;

  factory ActionResult.fromJson(Map<String, dynamic> json) => ActionResult(
        actionId: json['action_id'] as String,
        status: json['status'] as String,
        errorCode: json['error_code'] as String?,
      );
}
