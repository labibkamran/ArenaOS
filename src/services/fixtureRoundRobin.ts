// Round-robin schedule by the circle method with byes, double legs and withdrawal policies (contract 5.7-A)
import { ApiError } from "../middleware/errorHandler";

export interface Withdrawal {
  team_id: string;
  after_round: number;
}

interface RoundRobinMatch {
  match_id: string;
  leg: number;
  home: string;
  away: string;
  status: "scheduled" | "forfeit" | "voided";
  awarded_to: string | null;
}

export function circleRounds(teams: string[]): { pairs: [string, string][]; bye: string | null }[] {
  const slots: (string | null)[] = teams.length % 2 === 0 ? [...teams] : [null, ...teams];
  const n = slots.length;
  const rounds: { pairs: [string, string][]; bye: string | null }[] = [];
  for (let round = 0; round < n - 1; round++) {
    const pairs: [string, string][] = [];
    let bye: string | null = null;
    for (let i = 0; i < n / 2; i++) {
      const a = slots[i];
      const b = slots[n - 1 - i];
      if (a === null || b === null) {
        bye = a ?? b;
        continue;
      }
      const flip = i === 0 && round % 2 === 1;
      pairs.push(flip ? [b, a] : [a, b]);
    }
    rounds.push({ pairs, bye });
    slots.splice(1, 0, slots.pop()!);
  }
  return rounds;
}

export function roundRobin(teams: string[], legs: number, withdrawals: Withdrawal[], policy: "void_all" | "forfeit_remaining") {
  const base = circleRounds(teams);
  const perLeg = base.length;
  const roundCount = perLeg * legs;
  const teamSet = new Set(teams);
  for (const withdrawal of withdrawals) {
    if (!teamSet.has(withdrawal.team_id) || withdrawal.after_round < 0 || withdrawal.after_round > roundCount) {
      throw new ApiError(400, "VALIDATION_ERROR", "Invalid withdrawal.", { fields: ["params.withdrawals"] });
    }
  }
  const lastRound = new Map(withdrawals.map((withdrawal) => [withdrawal.team_id, withdrawal.after_round]));

  const rounds = [];
  const summary = { total: 0, scheduled: 0, forfeit: 0, voided: 0 };
  for (let leg = 1; leg <= legs; leg++) {
    for (let index = 0; index < perLeg; index++) {
      const roundNumber = (leg - 1) * perLeg + index + 1;
      const { pairs, bye } = base[index];
      const matches: RoundRobinMatch[] = pairs.map(([first, second], matchIndex) => {
        const [home, away] = leg % 2 === 1 ? [first, second] : [second, first];
        const match: RoundRobinMatch = {
          match_id: `RR-L${leg}-R${roundNumber}-M${matchIndex + 1}`,
          leg,
          home,
          away,
          status: "scheduled",
          awarded_to: null,
        };
        const homeOut = lastRound.has(home);
        const awayOut = lastRound.has(away);
        if ((homeOut && awayOut) || ((homeOut || awayOut) && policy === "void_all")) {
          match.status = "voided";
        } else if (homeOut || awayOut) {
          const withdrawn = homeOut ? home : away;
          if (roundNumber > lastRound.get(withdrawn)!) {
            match.status = "forfeit";
            match.awarded_to = homeOut ? away : home;
          }
        }
        summary[match.status] += 1;
        summary.total += 1;
        return match;
      });
      rounds.push({ round: roundNumber, matches, byes: bye === null ? [] : [bye] });
    }
  }
  return { format: "round_robin", legs, team_count: teams.length, round_count: roundCount, rounds, summary };
}
