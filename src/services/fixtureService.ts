// Dispatches a validated fixture request to the matching pure generator (nothing is stored)
import { validationError } from "../middleware/errorHandler";
import { FixtureRequest } from "../validators/fixtureValidator";
import { doubleElimination, singleElimination } from "./fixtureBrackets";
import { roundRobin } from "./fixtureRoundRobin";
import { swissRound } from "./fixtureSwiss";

export function generateFixtures(request: FixtureRequest): Record<string, unknown> {
  switch (request.format) {
    case "round_robin":
      return roundRobin(request.teams, request.params.legs, request.params.withdrawals, request.params.withdrawal_policy);
    case "swiss": {
      const n = request.teams.length;
      const totalRounds = request.params.total_rounds ?? Math.ceil(Math.log2(n));
      if (totalRounds > n - 1) throw validationError(["params.total_rounds"]);
      if (request.params.round > totalRounds) throw validationError(["params.round"]);
      return swissRound(request.teams, totalRounds, request.params.round, request.params.history);
    }
    case "single_elim":
      return singleElimination(request.teams, request.params.third_place_match, request.params.results);
    case "double_elim":
      return doubleElimination(request.teams, request.params.bracket_reset, request.params.results);
  }
}
