// Aggregates line coverage per graded backend area from coverage-final.json and writes COVERAGE.json
const fs = require("fs");
const path = require("path");

const areas = {
  fixtures: [
    "fixtureRoundRobin",
    "fixtureSwiss",
    "fixtureBrackets",
    "fixtureService",
    "fixtureValidator",
    "fixtureController",
    "scheduleConflicts",
    "scheduleService",
  ],
  scoring: ["scoreProjection", "signatureService", "eventService", "sportService", "eventValidator", "sportValidator", "scoringController"],
  standings: ["standingsEngine", "leagueService", "leagueValidator", "leagueController"],
  store: ["checkoutService", "orderPricing", "paymentGateway", "receiptPdf", "checkoutValidator", "storeController", "orderService", "catalogService"],
  roster: ["rosterRules", "rosterService", "rosterValidator", "rosterController"],
  rbac: ["rbacPolicy", "tokenService", "authenticate", "rateLimiter", "authService", "rbacController"],
};

const root = path.join(__dirname, "..");
const final = JSON.parse(fs.readFileSync(path.join(root, "coverage", "coverage-final.json"), "utf8"));
const result = {};
for (const [area, modules] of Object.entries(areas)) {
  let covered = 0;
  let total = 0;
  for (const [file, data] of Object.entries(final)) {
    if (!modules.includes(path.basename(file, ".ts"))) continue;
    const lines = new Map();
    for (const [id, location] of Object.entries(data.statementMap)) {
      for (let line = location.start.line; line <= location.end.line; line++) {
        lines.set(line, Math.max(lines.get(line) ?? 0, data.s[id]));
      }
    }
    total += lines.size;
    covered += [...lines.values()].filter((hits) => hits > 0).length;
  }
  result[area] = total === 0 ? 0 : Math.floor((covered / total) * 1000) / 10;
}
fs.writeFileSync(path.join(root, "COVERAGE.json"), `${JSON.stringify(result, null, 2)}\n`);
console.log("Per-area line coverage (written to COVERAGE.json):", result);
