// Swiss pairing: history standings with Buchholz, exact round 1, bye selection and branch-and-bound minimum-difference pairing (contract 5.7-B)
import { ApiError } from "../middleware/errorHandler";

export interface SwissHistoryRound {
  round: number;
  bye: string | null;
  matches: { home: string; away: string; result: "home" | "away" | "draw" }[];
}

interface TeamRecord {
  team: string;
  seed: number;
  halfPoints: number;
  opponents: string[];
  hadBye: boolean;
}

const searchNodeLimit = 3_000_000;

function buildRecords(teams: string[], history: SwissHistoryRound[]): Map<string, TeamRecord> {
  const records = new Map(teams.map((team, index) => [team, { team, seed: index + 1, halfPoints: 0, opponents: [] as string[], hadBye: false }]));
  const invalid = () => new ApiError(400, "VALIDATION_ERROR", "History references unknown teams.", { fields: ["params.history"] });
  for (const round of history) {
    if (round.bye !== null) {
      const record = records.get(round.bye);
      if (!record) throw invalid();
      record.halfPoints += 2;
      record.hadBye = true;
    }
    for (const match of round.matches) {
      const home = records.get(match.home);
      const away = records.get(match.away);
      if (!home || !away || home === away) throw invalid();
      home.opponents.push(away.team);
      away.opponents.push(home.team);
      if (match.result === "home") home.halfPoints += 2;
      else if (match.result === "away") away.halfPoints += 2;
      else {
        home.halfPoints += 1;
        away.halfPoints += 1;
      }
    }
  }
  return records;
}

function buchholzHalf(record: TeamRecord, records: Map<string, TeamRecord>): number {
  return record.opponents.reduce((sum, opponent) => sum + records.get(opponent)!.halfPoints, 0);
}

function lowerBound(sortedHalfPoints: number[]): number {
  let total = 0;
  for (let i = 0; i + 1 < sortedHalfPoints.length; i += 2) total += Math.abs(sortedHalfPoints[i] - sortedHalfPoints[i + 1]);
  return total;
}

export function minimumPairing(pool: TeamRecord[]): [TeamRecord, TeamRecord][] | null {
  const ordered = [...pool].sort((a, b) => b.halfPoints - a.halfPoints || a.seed - b.seed);
  const played = new Set(ordered.flatMap((record) => record.opponents.map((opponent) => `${record.team}|${opponent}`)));
  const used = new Array(ordered.length).fill(false);
  let best: [number, number][] | null = null;
  let bestCost = Infinity;
  let nodes = 0;
  const current: [number, number][] = [];

  const remainingBound = () => lowerBound(ordered.filter((_, index) => !used[index]).map((record) => record.halfPoints));

  function search(cost: number): void {
    if (++nodes > searchNodeLimit || cost + remainingBound() >= bestCost) return;
    const first = used.indexOf(false);
    if (first === -1) {
      best = [...current];
      bestCost = cost;
      return;
    }
    used[first] = true;
    const candidates = ordered
      .map((record, index) => ({ record, index }))
      .filter(({ record, index }) => !used[index] && !played.has(`${ordered[first].team}|${record.team}`))
      .sort((a, b) => Math.abs(ordered[first].halfPoints - a.record.halfPoints) - Math.abs(ordered[first].halfPoints - b.record.halfPoints) || a.index - b.index);
    for (const { record, index } of candidates) {
      used[index] = true;
      current.push([first, index]);
      search(cost + Math.abs(ordered[first].halfPoints - record.halfPoints));
      current.pop();
      used[index] = false;
    }
    used[first] = false;
  }

  search(0);
  if (best === null) return null;
  return (best as [number, number][]).map(([a, b]) => [ordered[a], ordered[b]]);
}

export function swissRound(teams: string[], totalRounds: number, round: number, history: SwissHistoryRound[]) {
  const n = teams.length;
  const rounds = history.map((entry) => entry.round).sort((a, b) => a - b);
  if (rounds.length !== round - 1 || rounds.some((value, index) => value !== index + 1)) {
    throw new ApiError(400, "VALIDATION_ERROR", "History must contain exactly the earlier rounds.", { fields: ["params.history"] });
  }
  const records = buildRecords(teams, history);
  const standings = [...records.values()]
    .map((record) => ({ record, buchholz: buchholzHalf(record, records) }))
    .sort((a, b) => b.record.halfPoints - a.record.halfPoints || b.buchholz - a.buchholz || a.record.seed - b.record.seed)
    .map(({ record, buchholz }, index) => ({ rank: index + 1, team_id: record.team, score: record.halfPoints / 2, buchholz: buchholz / 2 }));

  let pairs: [TeamRecord, TeamRecord][] = [];
  let bye: string | null = null;
  if (round === 1) {
    const half = Math.floor(n / 2);
    if (n % 2 === 1) bye = teams[n - 1];
    for (let i = 0; i < half; i++) pairs.push([records.get(teams[i])!, records.get(teams[i + half])!]);
  } else {
    const all = [...records.values()];
    const byeCandidates = n % 2 === 0 ? [null] : all.filter((record) => !record.hadBye).sort((a, b) => a.halfPoints - b.halfPoints || b.seed - a.seed);
    let found: [TeamRecord, TeamRecord][] | null = null;
    for (const candidate of byeCandidates) {
      found = minimumPairing(all.filter((record) => record !== candidate));
      if (found) {
        bye = candidate?.team ?? null;
        break;
      }
    }
    if (!found) throw new ApiError(409, "NO_VALID_PAIRING", `No rematch-free pairing exists for round ${round}.`, { round });
    pairs = found;
  }

  const rankOf = new Map(standings.map((row) => [row.team_id, row.rank]));
  const pairings = pairs
    .map(([a, b]) => (round === 1 ? (a.seed < b.seed ? [a, b] : [b, a]) : rankOf.get(a.team)! < rankOf.get(b.team)! ? [a, b] : [b, a]))
    .sort((x, y) => (round === 1 ? x[0].seed - y[0].seed : rankOf.get(x[0].team)! - rankOf.get(y[0].team)!))
    .map(([home, away], index) => ({ match_id: `SW-R${round}-M${index + 1}`, home: home.team, away: away.team }));

  return { format: "swiss", round, total_rounds: totalRounds, pairings, bye, standings };
}
