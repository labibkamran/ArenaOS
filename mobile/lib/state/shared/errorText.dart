// Plain-language explanations for API error codes and sync rejections shown to users
import '../../services/api/apiClient.dart';

const Map<String, String> _messages = {
  'NETWORK': 'You appear to be offline. Check your connection and try again.',
  'UNAUTHENTICATED': 'Your email or password is incorrect, or your session expired. Please sign in again.',
  'FORBIDDEN': 'Your role does not allow this action.',
  'RATE_LIMITED': 'Too many requests in a short time. Please wait a few seconds and retry.',
  'OUT_OF_STOCK': 'Sorry, that item just sold out. Choose another size or remove it from the cart.',
  'PAYMENT_DECLINED': 'Your payment was declined. No money was taken. Try another payment method.',
  'PAYMENT_CAPTURE_FAILED': 'The payment could not be completed and was cancelled. No money was taken.',
  'INVALID_DISCOUNT_CODE': 'That discount code is not valid.',
  'VALIDATION_ERROR': 'Some details are missing or invalid. Please check the form.',
  'MATCH_NOT_IN_PROGRESS': 'The match is not in progress, so the score cannot change.',
  'ILLEGAL_TRANSITION': 'The match cannot move to that status from its current state.',
  'TIE_NOT_ALLOWED': 'The scores are level and this sport needs a winner. Record a tie-break winner first.',
  'INVALID_COMPENSATION': 'That event was already corrected or cannot be corrected.',
  'INNINGS_COMPLETE': "This team's innings is already complete.",
  'SERIES_ALREADY_DECIDED': 'The series has already been decided.',
  'DUPLICATE_EVENT_ID': 'This action conflicts with one already recorded.',
  'INVALID_BASE_VERSION': 'The match or player changed on the server since you last viewed it. Refresh and try again.',
  'TRANSFER_WINDOW_CLOSED': 'The transfer window is closed for that date.',
  'SQUAD_FULL': 'The destination squad is already full.',
  'NOT_IN_SQUAD': 'The player is no longer in that squad.',
  'PLAYER_ON_LOAN': 'The player is on loan and cannot be moved until the loan ends.',
  'MIN_POSITION_VIOLATION': 'The squad would fall below the minimum players needed for that position.',
  'CROSS_TENANT_TRANSFER': 'Players can only move between squads of the same organisation.',
  'SCHEDULE_CONFLICT': 'That time clashes with another fixture (venue, team, player or rest period). Pick another slot.',
  'MATCH_NOT_FOUND': 'That match no longer exists.',
  'PLAYER_NOT_FOUND': 'That player no longer exists.',
  'SQUAD_NOT_FOUND': 'That squad no longer exists.',
  'LEAGUE_NOT_FOUND': 'That league no longer exists.',
  'STREAM_NOT_FOUND': 'This co-stream has not started yet.',
  'GUEST_WRITE_FORBIDDEN': 'Sign in to take part. Guests can watch and follow the score.',
};

String describeCode(String? code) => _messages[code] ?? 'Something went wrong. Please try again.';

String describeError(Object error) => error is ApiException ? describeCode(error.code) : describeCode(null);
