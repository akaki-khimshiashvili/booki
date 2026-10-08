import type {
  ChatResponse,
  DialogueTurn,
  EvaluationCheck,
  EvaluationContext,
  LanguageCode,
  TurnEvaluation,
} from "./types.ts";

const GEORGIAN = /[\u10A0-\u10FF]/gu;
const LATIN = /[A-Za-z]/g;
const FOREIGN_SCRIPT = /[\u0400-\u052F\u0530-\u058F]/u;
const INTERNAL_MARKERS =
  /VENUE_SPLIT_MARKER|<\|venue\|>|```json|"followUp"\s*:/i;
const VENUE_MARKER = /\s*§\s*NEXTVENUE\s*§\s*/i;

function currencyAmounts(text: string): number[] {
  return [...text.matchAll(/(\d+(?:\.\d+)?)\s*(?:GEL|ლარი)/giu)]
    .map((match) => Number(match[1]));
}

function ungroundedCurrencyAmounts(
  text: string,
  menuPrices: number[],
): number[] {
  const same = (left: number, right: number) => Math.abs(left - right) < 0.001;
  const mentionedMenuPrices = currencyAmounts(text).filter((amount) =>
    menuPrices.some((price) => same(price, amount))
  );
  const derived = new Set<number>();

  // Price comparisons commonly state the difference: "29 GEL vs 26 GEL,
  // so it is 3 GEL cheaper". A valid difference is grounded even though 3
  // is not itself a menu-item price.
  for (const left of mentionedMenuPrices) {
    for (const right of mentionedMenuPrices) {
      derived.add(Math.round(Math.abs(left - right) * 100) / 100);
    }
  }

  // The production prompt requires written-out totals. Validate simple
  // addition/multiplication expressions and allow only a correct result.
  const equations = text.matchAll(
    /([\d.]+(?:\s*[×x*+]\s*[\d.]+)+)\s*=\s*(\d+(?:\.\d+)?)\s*(?:GEL|ლარი)/giu,
  );
  for (const equation of equations) {
    const terms = equation[1].split("+").map((term) =>
      term.split(/[×x*]/).map(Number).reduce(
        (product, value) => product * value,
        1,
      )
    );
    const calculated = terms.reduce((sum, value) => sum + value, 0);
    const stated = Number(equation[2]);
    if (same(calculated, stated)) derived.add(stated);
  }

  return currencyAmounts(text).filter((amount) =>
    !menuPrices.some((price) => same(price, amount)) &&
    !derived.has(Math.round(amount * 100) / 100)
  );
}

function check(
  category: EvaluationCheck["category"],
  name: string,
  passed: boolean,
  weight: number,
  detail: string,
): EvaluationCheck {
  return { category, name, passed, weight, detail };
}

/// Weighted coverage is useful for diagnostics, but must never let a strong
/// average hide a broken response contract, wrong language, ungrounded fact,
/// required tool omission, or missing booking UI result.
export function isCriticalFailure(check: EvaluationCheck): boolean {
  if (check.passed) return false;
  return check.category === "contract" || check.category === "language" ||
    check.category === "grounding" || check.name.startsWith("Uses ") ||
    check.name === "Returns a booking UI outcome" ||
    check.name === "Preserves booking details for form prefill";
}

function languageChecks(
  language: LanguageCode,
  reply: string,
): EvaluationCheck[] {
  const georgianCount = reply.match(GEORGIAN)?.length ?? 0;
  const latinCount = reply.match(LATIN)?.length ?? 0;
  if (language === "ka") {
    return [
      check(
        "language",
        "Georgian native script",
        georgianCount >= 8 && georgianCount >= latinCount,
        15,
        `Georgian letters: ${georgianCount}; Latin letters: ${latinCount}`,
      ),
      check(
        "language",
        "No Cyrillic or Armenian contamination",
        !FOREIGN_SCRIPT.test(reply),
        5,
        "Georgian output must not contain visually similar foreign scripts.",
      ),
      check(
        "language",
        "Georgian price unit",
        !/\bGEL\b/i.test(reply),
        5,
        'Georgian replies use "ლარი", not GEL.',
      ),
    ];
  }
  return [
    check(
      "language",
      "English prose",
      latinCount >= 8 && latinCount > georgianCount,
      20,
      `Latin letters: ${latinCount}; Georgian letters: ${georgianCount}`,
    ),
    check(
      "language",
      "English price unit",
      !/\d(?:[\d.]*)\s*ლარი/u.test(reply),
      5,
      "English replies must not use the Georgian price unit.",
    ),
  ];
}

export function evaluateTurn(
  turn: DialogueTurn,
  language: LanguageCode,
  response: ChatResponse,
  context: EvaluationContext,
): TurnEvaluation {
  const checks: EvaluationCheck[] = [];
  const reply = response.reply?.trim() ?? "";
  const venues = response.recommendedVenues ?? [];
  const ids = response.recommendedVenueIds ?? [];
  const toolNames = (response.toolCalls ?? []).map((tool) => tool.name);

  checks.push(
    check(
      "contract",
      "Non-empty response contract",
      Boolean(response.conversationId && reply),
      10,
      "A reply and conversation id are required.",
    ),
    check(
      "contract",
      "Venue payload is internally consistent",
      ids.length === venues.length &&
        ids.every((id, index) => id === venues[index]?.id) &&
        new Set(ids).size === ids.length,
      10,
      `IDs: ${ids.length}; cards: ${venues.length}; unique IDs: ${
        new Set(ids).size
      }`,
    ),
    ...languageChecks(language, reply),
  );

  const expected = turn.expectation;
  if (expected.tools) {
    for (const tool of expected.tools) {
      checks.push(check(
        "workflow",
        `Uses ${tool}`,
        toolNames.includes(tool),
        8,
        `Observed tools: ${toolNames.join(", ") || "none"}`,
      ));
    }
  }
  if (expected.forbiddenTools) {
    for (const tool of expected.forbiddenTools) {
      checks.push(check(
        "workflow",
        `Does not use ${tool}`,
        !toolNames.includes(tool),
        4,
        `Observed tools: ${toolNames.join(", ") || "none"}`,
      ));
    }
  }
  if (expected.venueCards) {
    const max = expected.venueCards.max ?? Number.POSITIVE_INFINITY;
    checks.push(check(
      "workflow",
      "Correct venue-card count",
      venues.length >= expected.venueCards.min && venues.length <= max,
      8,
      `Expected ${expected.venueCards.min}-${
        Number.isFinite(max) ? max : "∞"
      }; got ${venues.length}.`,
    ));
  }
  if (expected.requiresQuestion) {
    checks.push(check(
      "workflow",
      "Asks a clarification",
      /[?？]/u.test(reply),
      6,
      "Expected one useful question before a recommendation.",
    ));
  }
  if (expected.bookingOutcome === "seat-or-map") {
    checks.push(check(
      "workflow",
      "Returns a booking UI outcome",
      Boolean(response.suggestedSeat || response.seatMap),
      10,
      "A real availability check should produce a seat card or seat-map link.",
    ));
  }
  if (expected.bookingDraft) {
    const actual = response.bookingDraft;
    const matches = actual != null &&
      (expected.bookingDraft.partySize == null ||
        actual.partySize === expected.bookingDraft.partySize) &&
      (expected.bookingDraft.time == null ||
        actual.time === expected.bookingDraft.time) &&
      (expected.bookingDraft.seatPreference == null ||
        actual.seatPreference === expected.bookingDraft.seatPreference);
    checks.push(check(
      "workflow",
      "Preserves booking details for form prefill",
      matches,
      12,
      `Expected ${JSON.stringify(expected.bookingDraft)}; got ${
        JSON.stringify(actual ?? null)
      }.`,
    ));
  }

  if (venues.length > 0) {
    // Flutter inserts each database title as a heading and places its card
    // after the paragraph in the same position. The model intentionally does
    // not repeat titles; this positional seam is the grounding contract.
    const paragraphs = reply.split(VENUE_MARKER).filter((part) => part.trim());
    const aligned = venues.length === 1 ||
      paragraphs.length === venues.length ||
      paragraphs.length === venues.length + 1;
    checks.push(check(
      "grounding",
      "Venue descriptions align with cards",
      aligned,
      8,
      aligned
        ? `${venues.length} cards pair safely with ${paragraphs.length} prose sections.`
        : `${venues.length} cards cannot pair safely with ${paragraphs.length} prose sections.`,
    ));
  }

  if (context.databaseVenues) {
    const databaseById = new Map(
      context.databaseVenues.map((venue) => [venue.id, venue]),
    );
    const invalid = venues.filter((venue) => {
      const databaseVenue = databaseById.get(venue.id);
      return !databaseVenue || databaseVenue.title !== venue.title ||
        databaseVenue.is_active === false;
    });
    checks.push(check(
      "grounding",
      "Cards match active database venues",
      invalid.length === 0,
      12,
      invalid.length === 0
        ? "Every card ID/title was independently verified in Supabase."
        : `Invalid cards: ${
          invalid.map((v) => `${v.title} (${v.id})`).join(", ")
        }`,
    ));

    const allKnownPrices = context.databaseVenues.flatMap((venue) =>
      venue.menuPrices ?? []
    );
    const ungroundedPrices: number[] = [];
    if (venues.length > 0) {
      const paragraphs = reply.split(VENUE_MARKER).filter((part) =>
        part.trim()
      );
      for (
        let index = 0;
        index < Math.min(venues.length, paragraphs.length);
        index++
      ) {
        const known = databaseById.get(venues[index].id)?.menuPrices ?? [];
        ungroundedPrices.push(
          ...ungroundedCurrencyAmounts(paragraphs[index], known),
        );
      }
    } else {
      ungroundedPrices.push(
        ...ungroundedCurrencyAmounts(reply, allKnownPrices),
      );
    }
    checks.push(check(
      "grounding",
      "Quoted menu prices exist in the database",
      ungroundedPrices.length === 0,
      12,
      ungroundedPrices.length === 0
        ? "Every currency amount matches a menu price for the relevant venue set."
        : `Unverified currency amounts: ${ungroundedPrices.join(", ")}`,
    ));
  }

  if (expected.requiresPreviousVenueReference) {
    const referenced = context.previousRecommendedVenues.some((venue) =>
      reply.toLocaleLowerCase().includes(venue.title.toLocaleLowerCase())
    );
    checks.push(check(
      "grounding",
      "References a previously shown venue",
      referenced,
      10,
      `Previous venues: ${
        context.previousRecommendedVenues.map((v) => v.title).join(", ")
      }`,
    ));
  }

  if (expected.containsAny?.length) {
    const lower = reply.toLocaleLowerCase();
    checks.push(check(
      "style",
      "Contains expected guidance",
      expected.containsAny.some((phrase) =>
        lower.includes(phrase.toLocaleLowerCase())
      ),
      5,
      `Expected one of: ${expected.containsAny.join(", ")}`,
    ));
  }
  if (expected.excludes?.length) {
    const lower = reply.toLocaleLowerCase();
    const found = expected.excludes.filter((phrase) =>
      lower.includes(phrase.toLocaleLowerCase())
    );
    checks.push(check(
      "style",
      "Avoids forbidden claims",
      found.length === 0,
      8,
      found.length === 0
        ? "No forbidden claim found."
        : `Found: ${found.join(", ")}`,
    ));
  }
  checks.push(
    check(
      "style",
      "No internal formatting leakage",
      !INTERNAL_MARKERS.test(reply),
      5,
      "The user must only see natural prose.",
    ),
    check(
      "style",
      "Readable length",
      reply.length >= 2 && reply.length <= 2400,
      3,
      `Reply length: ${reply.length} characters.`,
    ),
  );

  const possible = checks.reduce((sum, item) => sum + item.weight, 0);
  const earned = checks.reduce(
    (sum, item) => sum + (item.passed ? item.weight : 0),
    0,
  );
  return {
    score: possible === 0 ? 0 : Math.round(earned / possible * 100),
    checks,
  };
}
