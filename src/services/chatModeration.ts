// Pure chat moderation rules: leetspeak-normalized profanity masking, character-flood and per-batch sender rate checks (FR-5.3)
export interface IncomingMessage {
  message_id: string;
  sender: string;
  text: string;
}

export interface ModeratedMessage extends IncomingMessage {
  flagged: boolean;
  reason: string | null;
}

export interface ModerationOutcome {
  filtered: ModeratedMessage[];
  blocked: ModeratedMessage[];
  kicked: string[];
  muted: string[];
  flaggedCount: number;
}

export const profanityDictionary = new Set(["badword", "porn", "scam", "fuck", "shit", "bitch", "asshole", "idiotspam"]);
export const maxMessagesPerWindow = 3;

const leetMap: Record<string, string> = { "@": "a", "0": "o", "1": "i", "3": "e", $: "s" };

function normalize(token: string, bang: string): string {
  return token
    .toLowerCase()
    .replace(/!/g, bang)
    .replace(/[@013$]/g, (char) => leetMap[char])
    .replace(/[​-‍⁠﻿_.\-*]/g, "");
}

export function isProfane(token: string): boolean {
  return ["i", ""].some((bang) => profanityDictionary.has(normalize(token, bang)));
}

function maskToken(token: string): string {
  const core = token.replace(/^[^a-z0-9@$]+|[^a-z0-9@$]+$/gi, "");
  if (core && isProfane(core)) return token.replace(core, "***");
  return isProfane(token) ? "***" : token;
}

export function maskProfanity(text: string): { text: string; flagged: boolean } {
  const masked = text.split(/(\s+)/).map((part) => (/^\s*$/.test(part) ? part : maskToken(part))).join("");
  return { text: masked, flagged: masked !== text };
}

export function isFlood(text: string): boolean {
  return /([^\s])\1{3,}/iu.test(text) || /[!?]{3,}/.test(text);
}

function addOnce(list: string[], user: string): void {
  if (!list.includes(user)) list.push(user);
}

export function moderateBatch(messages: IncomingMessage[]): ModerationOutcome {
  const outcome: ModerationOutcome = { filtered: [], blocked: [], kicked: [], muted: [], flaggedCount: 0 };
  const perSender = new Map<string, number>();
  for (const message of messages) {
    const sent = (perSender.get(message.sender) ?? 0) + 1;
    perSender.set(message.sender, sent);
    if (sent > maxMessagesPerWindow || isFlood(message.text)) {
      outcome.blocked.push({ ...message, flagged: true, reason: sent > maxMessagesPerWindow ? "rate_limit_exceeded" : "flood_character_repeat" });
      addOnce(outcome.muted, message.sender);
      continue;
    }
    const masked = maskProfanity(message.text);
    if (masked.flagged) {
      outcome.filtered.push({ ...message, text: masked.text, flagged: true, reason: "profanity_leetspeak" });
      addOnce(outcome.kicked, message.sender);
    } else {
      outcome.filtered.push({ ...message, flagged: false, reason: null });
    }
  }
  outcome.flaggedCount = outcome.blocked.length + outcome.filtered.filter((message) => message.flagged).length;
  return outcome;
}
