// Single and double elimination brackets: exact seeded placement, byes, routing graph and result propagation (contract 5.7-C/D)
import { ApiError } from "../middleware/errorHandler";

export interface Slot {
  match_id: string;
  slot: "home" | "away";
}

export interface BracketMatch {
  match_id: string;
  bracket: string;
  round: number;
  index: number;
  home: string | null;
  away: string | null;
  home_seed: number | null;
  away_seed: number | null;
  bye: boolean;
  winner: string | null;
  loser: string | null;
  winner_to: Slot | null;
  loser_to: Slot | null;
  conditional?: boolean;
  required?: boolean | null;
}

export interface MatchResultInput {
  match_id: string;
  winner: string;
}

export function seedOrder(size: number): number[] {
  let order = [1];
  for (let length = 2; length <= size; length *= 2) {
    order = order.flatMap((seed) => [seed, length + 1 - seed]);
  }
  return order;
}

export function bracketSize(teamCount: number): number {
  let size = 1;
  while (size < teamCount) size *= 2;
  return size;
}

function newMatch(match_id: string, bracket: string, round: number, index: number): BracketMatch {
  return {
    match_id,
    bracket,
    round,
    index,
    home: null,
    away: null,
    home_seed: null,
    away_seed: null,
    bye: false,
    winner: null,
    loser: null,
    winner_to: null,
    loser_to: null,
  };
}

class Bracket {
  readonly matches = new Map<string, BracketMatch>();
  private readonly seeds: Map<string, number>;

  constructor(private readonly teams: string[]) {
    this.seeds = new Map(teams.map((team, index) => [team, index + 1]));
  }

  add(match: BracketMatch): BracketMatch {
    this.matches.set(match.match_id, match);
    return match;
  }

  private readonly emptySlots = new Set<string>();

  place(team: string | null, target: Slot | null): void {
    if (!target) return;
    const match = this.matches.get(target.match_id)!;
    if (team === null) this.emptySlots.add(`${target.match_id}:${target.slot}`);
    else {
      match[target.slot] = team;
      match[`${target.slot}_seed`] = this.seeds.get(team) ?? null;
    }
    this.advanceWalkover(match);
  }

  private advanceWalkover(match: BracketMatch): void {
    if (match.winner !== null || match.bracket === "grand_final") return;
    const homeEmpty = this.emptySlots.has(`${match.match_id}:home`);
    const awayEmpty = this.emptySlots.has(`${match.match_id}:away`);
    if (!homeEmpty && !awayEmpty) return;
    const present = homeEmpty ? match.away : match.home;
    if (homeEmpty && awayEmpty) {
      match.bye = true;
      this.place(null, match.winner_to);
    } else if (present !== null) {
      match.bye = true;
      match.winner = present;
      this.place(present, match.winner_to);
    }
  }

  seedFirstRound(prefix: string, bracket: string): BracketMatch[] {
    const size = bracketSize(this.teams.length);
    const order = seedOrder(size);
    const firstRound: BracketMatch[] = [];
    for (let index = 1; index <= size / 2; index++) {
      const [a, b] = [order[2 * index - 2], order[2 * index - 1]];
      const [homeSeed, awaySeed] = a < b ? [a, b] : [b, a];
      const match = this.add(newMatch(`${prefix}${index}`, bracket, 1, index));
      match.home = this.teams[homeSeed - 1];
      match.home_seed = homeSeed;
      if (awaySeed <= this.teams.length) {
        match.away = this.teams[awaySeed - 1];
        match.away_seed = awaySeed;
      } else {
        match.bye = true;
      }
      firstRound.push(match);
    }
    return firstRound;
  }

  decide(match: BracketMatch, winner: string): void {
    match.winner = winner;
    match.loser = match.home === winner ? match.away : match.home;
    this.place(match.winner, match.winner_to);
    this.place(match.loser, match.loser_to);
  }

  resolveByes(): void {
    for (const match of this.matches.values()) {
      if (match.bye && match.winner === null && match.home !== null && match.round === 1) {
        match.winner = match.home;
        this.place(match.winner, match.winner_to);
        this.place(null, match.loser_to);
      }
    }
  }

  applyResults(results: MatchResultInput[], onDecided?: (match: BracketMatch) => void): void {
    for (const result of results) {
      if (!this.matches.has(result.match_id)) {
        throw new ApiError(400, "VALIDATION_ERROR", `Unknown match ${result.match_id}.`, { fields: ["params.results"] });
      }
    }
    let pending = [...results];
    while (pending.length > 0) {
      const next = pending.filter((result) => {
        const match = this.matches.get(result.match_id)!;
        if (match.home === null || match.away === null) return true;
        if (result.winner !== match.home && result.winner !== match.away) {
          throw new ApiError(400, "VALIDATION_ERROR", `${result.winner} did not play ${result.match_id}.`, { fields: ["params.results"] });
        }
        this.decide(match, result.winner);
        onDecided?.(match);
        return false;
      });
      if (next.length === pending.length) {
        throw new ApiError(400, "VALIDATION_ERROR", `${next[0].winner} is not a participant of ${next[0].match_id}.`, { fields: ["params.results"] });
      }
      pending = next;
    }
  }
}

function groupRounds(matches: BracketMatch[]): { round: number; matches: BracketMatch[] }[] {
  const rounds = new Map<number, BracketMatch[]>();
  for (const match of matches) rounds.set(match.round, [...(rounds.get(match.round) ?? []), match]);
  return [...rounds.entries()].sort((a, b) => a[0] - b[0]).map(([round, list]) => ({ round, matches: list }));
}

const advance = (prefix: string, round: number, index: number): Slot => ({
  match_id: `${prefix}${round + 1}M${Math.ceil(index / 2)}`,
  slot: index % 2 === 1 ? "home" : "away",
});

export function singleElimination(teams: string[], thirdPlaceMatch: boolean, results: MatchResultInput[]) {
  const bracket = new Bracket(teams);
  const size = bracketSize(teams.length);
  const roundCount = Math.log2(size);
  const all: BracketMatch[] = [];
  for (let round = 1; round <= roundCount; round++) {
    for (let index = 1; index <= size / 2 ** round; index++) {
      const match = round === 1 ? null : bracket.add(newMatch(`R${round}M${index}`, "main", round, index));
      if (match) all.push(match);
    }
  }
  all.unshift(...bracket.seedFirstRound("R1M", "main"));
  for (const match of all) {
    if (match.round < roundCount) match.winner_to = advance("R", match.round, match.index);
  }
  if (thirdPlaceMatch && roundCount >= 2) {
    const third = bracket.add(newMatch("TP", "third_place", roundCount, 2));
    all.push(third);
    const semis = all.filter((match) => match.round === roundCount - 1 && match.bracket === "main");
    semis.forEach((semi, position) => (semi.loser_to = { match_id: "TP", slot: position === 0 ? "home" : "away" }));
  }
  bracket.resolveByes();
  bracket.applyResults(results);
  return { format: "single_elim", bracket_size: size, rounds: groupRounds(all) };
}

export function doubleElimination(teams: string[], bracketReset: boolean, results: MatchResultInput[]) {
  const bracket = new Bracket(teams);
  const size = bracketSize(teams.length);
  const k = Math.log2(size);
  const winners: BracketMatch[] = bracket.seedFirstRound("WR1M", "winners");
  for (let round = 2; round <= k; round++) {
    for (let index = 1; index <= size / 2 ** round; index++) winners.push(bracket.add(newMatch(`WR${round}M${index}`, "winners", round, index)));
  }
  const losers: BracketMatch[] = [];
  const loserRounds = 2 * (k - 1);
  for (let round = 1; round <= loserRounds; round++) {
    const j = Math.ceil(round / 2);
    for (let index = 1; index <= size / 2 ** (j + 1); index++) losers.push(bracket.add(newMatch(`LR${round}M${index}`, "losers", round, index)));
  }
  const gf1 = bracket.add(newMatch("GF1", "grand_final", 1, 1));
  const grandFinal = [gf1];
  if (bracketReset) {
    const gf2 = bracket.add(newMatch("GF2", "grand_final", 2, 1));
    gf2.conditional = true;
    gf2.required = null;
    gf1.winner_to = { match_id: "GF2", slot: "home" };
    gf1.loser_to = { match_id: "GF2", slot: "away" };
    grandFinal.push(gf2);
  }

  for (const match of winners) {
    match.winner_to = match.round < k ? advance("WR", match.round, match.index) : { match_id: "GF1", slot: "home" };
    if (match.round === 1) match.loser_to = { match_id: `LR1M${Math.ceil(match.index / 2)}`, slot: match.index % 2 === 1 ? "home" : "away" };
    else match.loser_to = { match_id: `LR${2 * match.round - 2}M${match.index}`, slot: "away" };
  }
  for (const match of losers) {
    if (match.round === loserRounds) match.winner_to = { match_id: "GF1", slot: "away" };
    else if (match.round % 2 === 1) match.winner_to = { match_id: `LR${match.round + 1}M${match.index}`, slot: "home" };
    else match.winner_to = advance("LR", match.round, match.index);
  }

  bracket.resolveByes();
  const gf2 = bracket.matches.get("GF2");
  const syncGrandFinal = () => {
    if (!gf2) return;
    gf2.home = gf1.home;
    gf2.away = gf1.away;
    gf2.home_seed = gf1.home_seed;
    gf2.away_seed = gf1.away_seed;
    gf2.required = gf1.winner === null ? null : gf1.winner === gf1.away;
  };
  syncGrandFinal();
  bracket.applyResults(results, syncGrandFinal);
  syncGrandFinal();
  return {
    format: "double_elim",
    bracket_size: size,
    bracket_reset: bracketReset,
    winners: groupRounds(winners),
    losers: groupRounds(losers),
    grand_final: grandFinal,
  };
}
