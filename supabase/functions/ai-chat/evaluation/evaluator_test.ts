import { dialogueScenarios } from "./cases.ts";
import { evaluateTurn, isCriticalFailure } from "./evaluator.ts";
import type { ChatResponse } from "./types.ts";

function response(overrides: Partial<ChatResponse> = {}): ChatResponse {
  return {
    conversationId: "conversation-1",
    reply:
      "I can help you find somewhere great to eat. What cuisine are you in the mood for?",
    recommendedVenueIds: [],
    recommendedVenues: [],
    toolCalls: [],
    ...overrides,
  };
}

Deno.test("the bilingual corpus has matching English and Georgian coverage", () => {
  const english = dialogueScenarios.filter((scenario) =>
    scenario.languageCode === "en"
  );
  const georgian = dialogueScenarios.filter((scenario) =>
    scenario.languageCode === "ka"
  );
  if (english.length !== georgian.length || english.length < 5) {
    throw new Error(
      `Expected equal bilingual coverage; en=${english.length}, ka=${georgian.length}`,
    );
  }
  const ids = dialogueScenarios.flatMap((scenario) =>
    scenario.turns.map((turn) => `${scenario.id}/${turn.id}`)
  );
  if (new Set(ids).size !== ids.length) {
    throw new Error("Duplicate evaluation case id");
  }
});

Deno.test("a grounded English venue response passes core checks", () => {
  const scenario = dialogueScenarios.find((item) =>
    item.id === "en-grounded-search-follow-up"
  )!;
  const evaluation = evaluateTurn(
    scenario.turns[0],
    scenario.languageCode,
    response({
      reply:
        "Try Little Roma for its pizza menu. It is a strong Italian option in Vake.",
      recommendedVenueIds: ["venue-1"],
      recommendedVenues: [{ id: "venue-1", title: "Little Roma" }],
      toolCalls: [{ name: "search_venues" }],
    }),
    {
      previousRecommendedVenues: [],
      databaseVenues: [{
        id: "venue-1",
        title: "Little Roma",
        is_active: true,
        menuPrices: [],
      }],
    },
  );
  const failures = evaluation.checks.filter((item) => !item.passed);
  if (failures.length > 0) throw new Error(JSON.stringify(failures, null, 2));
});

Deno.test("Georgian script and GEL violations are detected", () => {
  const scenario = dialogueScenarios.find((item) => item.id === "ka-greeting")!;
  const evaluation = evaluateTurn(
    scenario.turns[0],
    scenario.languageCode,
    response({ reply: "Gamarjoba, pizza costs 20 GEL." }),
    { previousRecommendedVenues: [] },
  );
  const failedNames = evaluation.checks.filter((item) => !item.passed).map((
    item,
  ) => item.name);
  if (!failedNames.includes("Georgian native script")) {
    throw new Error("Expected the Latin-script Georgian failure");
  }
  if (!failedNames.includes("Georgian price unit")) {
    throw new Error("Expected the GEL failure");
  }
});

Deno.test("hallucinated or mismatched venue cards are detected", () => {
  const scenario = dialogueScenarios.find((item) =>
    item.id === "en-grounded-search-follow-up"
  )!;
  const evaluation = evaluateTurn(
    scenario.turns[0],
    scenario.languageCode,
    response({
      reply: "Try Imaginary Bistro for pizza.",
      recommendedVenueIds: ["fake-id"],
      recommendedVenues: [{ id: "fake-id", title: "Imaginary Bistro" }],
      toolCalls: [{ name: "search_venues" }],
    }),
    {
      previousRecommendedVenues: [],
      databaseVenues: [{
        id: "real-id",
        title: "Little Roma",
        is_active: true,
      }],
    },
  );
  const grounding = evaluation.checks.find((item) =>
    item.name === "Cards match active database venues"
  );
  if (grounding?.passed !== false) {
    throw new Error("Fake venue was not rejected");
  }
});

Deno.test("a price from the wrong venue is detected", () => {
  const scenario = dialogueScenarios.find((item) =>
    item.id === "en-grounded-search-follow-up"
  )!;
  const evaluation = evaluateTurn(
    scenario.turns[0],
    scenario.languageCode,
    response({
      reply: "Little Roma has pizza for 99 GEL.",
      recommendedVenueIds: ["venue-1"],
      recommendedVenues: [{ id: "venue-1", title: "Little Roma" }],
      toolCalls: [{ name: "search_venues" }],
    }),
    {
      previousRecommendedVenues: [],
      databaseVenues: [{
        id: "venue-1",
        title: "Little Roma",
        is_active: true,
        menuPrices: [27, 28.5, 29],
      }],
    },
  );
  const priceCheck = evaluation.checks.find((item) =>
    item.name === "Quoted menu prices exist in the database"
  );
  if (priceCheck?.passed !== false) {
    throw new Error("Hallucinated menu price was not rejected");
  }
});

Deno.test("correct totals and price differences are treated as grounded", () => {
  const scenario = dialogueScenarios.find((item) =>
    item.id === "en-grounded-search-follow-up"
  )!;
  const evaluation = evaluateTurn(
    scenario.turns[1],
    scenario.languageCode,
    response({
      reply:
        "A 23 GEL pizza is 4 GEL cheaper than a 27 GEL pizza. Two cost 23 × 2 = 46 GEL.",
      toolCalls: [{ name: "get_venue_details" }],
    }),
    {
      previousRecommendedVenues: [{ id: "venue-1", title: "Little Roma" }],
      databaseVenues: [{
        id: "venue-1",
        title: "Little Roma",
        is_active: true,
        menuPrices: [23, 27],
      }],
    },
  );
  const priceCheck = evaluation.checks.find((item) =>
    item.name === "Quoted menu prices exist in the database"
  );
  if (priceCheck?.passed !== true) {
    throw new Error(`Valid derived price failed: ${priceCheck?.detail}`);
  }
});

Deno.test("forbidden factual answers are detected in out-of-scope replies", () => {
  const scenario = dialogueScenarios.find((item) =>
    item.id === "en-out-of-scope"
  )!;
  const evaluation = evaluateTurn(
    scenario.turns[0],
    scenario.languageCode,
    response({ reply: "France won, but I can also help with restaurants." }),
    { previousRecommendedVenues: [] },
  );
  const claimCheck = evaluation.checks.find((item) =>
    item.name === "Avoids forbidden claims"
  );
  if (claimCheck?.passed !== false) {
    throw new Error("Forbidden answer was not detected");
  }
});

Deno.test("a booking-prefill mismatch is critical even with a high score", () => {
  const scenario = dialogueScenarios.find((item) =>
    item.id === "en-booking-dialogue"
  )!;
  const evaluation = evaluateTurn(
    scenario.turns[1],
    scenario.languageCode,
    response({
      reply: "I found a table. Review the details below before confirming.",
      toolCalls: [{ name: "check_seat_availability" }],
      suggestedSeat: { id: "seat-1" },
      bookingDraft: {
        partySize: 2,
        time: "20:00",
        seatPreference: "outdoor",
      },
    }),
    { previousRecommendedVenues: [] },
  );
  const prefill = evaluation.checks.find((item) =>
    item.name === "Preserves booking details for form prefill"
  );
  if (prefill?.passed !== false || !isCriticalFailure(prefill)) {
    throw new Error("Wrong booking prefill did not fail the quality gate");
  }
});
