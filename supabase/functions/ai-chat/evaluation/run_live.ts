import { dialogueScenarios } from "./cases.ts";
import { evaluateTurn, isCriticalFailure } from "./evaluator.ts";
import {
  accessToken,
  env,
  loadDatabaseVenues,
  sendMessage,
} from "./live_client.ts";
import type { EvaluationCheck, RecommendedVenue } from "./types.ts";

interface TurnReport {
  scenario: string;
  turn: string;
  message: string;
  reply?: string;
  venues?: RecommendedVenue[];
  score?: number;
  checks?: EvaluationCheck[];
  skipped?: string;
  error?: string;
}

function argument(name: string): string | undefined {
  const prefix = `--${name}=`;
  return Deno.args.find((value) => value.startsWith(prefix))?.slice(
    prefix.length,
  );
}

function interpolate(
  message: string,
  previous: RecommendedVenue[],
): string | null {
  if (!message.includes("{{firstVenue}}")) return message;
  const title = previous[0]?.title;
  return title ? message.replaceAll("{{firstVenue}}", title) : null;
}

function userVisibleReply(report: TurnReport): string | undefined {
  if (!report.reply || !report.venues?.length) return report.reply;
  const parts = report.reply.split(/\s*§\s*NEXTVENUE\s*§\s*/i)
    .map((part) => part.trim()).filter(Boolean);
  if (
    parts.length !== report.venues.length &&
    parts.length !== report.venues.length + 1
  ) return report.reply;

  const visible: string[] = [];
  for (let index = 0; index < report.venues.length; index++) {
    visible.push(
      `${report.venues[index].title}\n${parts[index]}\n[venue card]`,
    );
  }
  if (parts.length > report.venues.length) visible.push(parts.at(-1)!);
  return visible.join("\n\n");
}

function printReport(reports: TurnReport[]): void {
  console.log("\nBOOKI AI BILINGUAL EVALUATION\n");
  for (const report of reports) {
    const label = `${report.scenario}/${report.turn}`;
    if (report.skipped) {
      console.log(`SKIP  ${label}: ${report.skipped}`);
      continue;
    }
    if (report.error) {
      console.log(`ERROR ${label}: ${report.error}`);
      continue;
    }
    console.log(`${String(report.score).padStart(3)}% contract  ${label}`);
    console.log(`  User: ${report.message}`);
    console.log(`  Bot:  ${userVisibleReply(report)}`);
    for (const item of report.checks?.filter((check) => !check.passed) ?? []) {
      console.log(`  FAIL [${item.category}] ${item.name}: ${item.detail}`);
    }
  }

  const scored = reports.filter((report) => typeof report.score === "number");
  const average = scored.length === 0 ? 0 : Math.round(
    scored.reduce((sum, report) => sum + report.score!, 0) / scored.length,
  );
  const failedChecks = scored.flatMap((report) =>
    report.checks?.filter((check) => !check.passed) ?? []
  );
  const criticalFailures = failedChecks.filter(isCriticalFailure);
  const lowest = scored.length === 0
    ? 0
    : Math.min(...scored.map((report) => report.score!));
  const qualityGatePassed = scored.length > 0 &&
    criticalFailures.length === 0 &&
    reports.every((report) => !report.error && !report.skipped) && lowest >= 80;
  console.log(
    `\nAutomated contract average: ${average}% across ${scored.length} completed turns`,
  );
  console.log(`Lowest turn: ${lowest}%`);
  console.log(`Failed checks: ${failedChecks.length}`);
  console.log(`Critical failures: ${criticalFailures.length}`);
  console.log(`Quality gate: ${qualityGatePassed ? "PASS" : "FAIL"}`);
  console.log(
    "The percentage is contract coverage, not an AI-understanding score. A single critical language, grounding, workflow, or response-contract failure fails the quality gate even when the average is high. Spelling, tone, and usefulness still need human review of this transcript.",
  );
}

if (import.meta.main) {
  const url = env("BOOKI_SUPABASE_URL") ?? env("SUPABASE_URL");
  const anonKey = env("BOOKI_SUPABASE_ANON_KEY") ?? env("SUPABASE_ANON_KEY");
  if (!url || !anonKey) {
    throw new Error(
      "Set SUPABASE_URL and SUPABASE_ANON_KEY (or their BOOKI_ equivalents).",
    );
  }
  const token = await accessToken(url.replace(/\/$/, ""), anonKey);
  const selectedId = argument("scenario");
  const selected = selectedId
    ? dialogueScenarios.filter((scenario) => scenario.id === selectedId)
    : dialogueScenarios;
  if (selected.length === 0) {
    throw new Error(`Unknown scenario: ${selectedId}`);
  }

  const reports: TurnReport[] = [];
  for (const scenario of selected) {
    let conversationId: string | undefined;
    const previous: RecommendedVenue[] = [];
    for (const turn of scenario.turns) {
      const message = interpolate(turn.message, previous);
      if (!message) {
        reports.push({
          scenario: scenario.id,
          turn: turn.id,
          message: turn.message,
          skipped:
            "The preceding search returned no venue to use in this turn.",
        });
        continue;
      }
      try {
        const response = await sendMessage(url, anonKey, token, {
          message,
          languageCode: scenario.clientLanguageCode ?? scenario.languageCode,
          conversationId,
        });
        conversationId = response.conversationId;
        const idsToVerify = [
          ...new Set([
            ...(response.recommendedVenueIds ?? []),
            ...previous.map((venue) => venue.id),
          ]),
        ];
        const databaseVenues = await loadDatabaseVenues(
          url,
          anonKey,
          token,
          idsToVerify,
        );
        const evaluation = evaluateTurn(turn, scenario.languageCode, response, {
          previousRecommendedVenues: [...previous],
          databaseVenues,
        });
        reports.push({
          scenario: scenario.id,
          turn: turn.id,
          message,
          reply: response.reply,
          venues: response.recommendedVenues ?? [],
          score: evaluation.score,
          checks: evaluation.checks,
        });
        previous.push(...(response.recommendedVenues ?? []));
      } catch (error) {
        reports.push({
          scenario: scenario.id,
          turn: turn.id,
          message,
          error: error instanceof Error ? error.message : String(error),
        });
      }
    }
  }
  printReport(reports);
  if (
    reports.some((report) =>
      report.error || report.skipped || (report.score ?? 100) < 80 ||
      report.checks?.some(isCriticalFailure)
    )
  ) {
    Deno.exitCode = 1;
  }
}
