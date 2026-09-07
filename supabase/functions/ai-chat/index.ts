// supabase/functions/ai-chat/index.ts
//
// Architecture: a real OpenAI tool-calling loop, not a fixed pipeline. GPT-4o
// gets the full conversation and two tools — search_venues and
// check_seat_availability — and decides for itself, from its own reasoning
// over the whole conversation, whether a message needs a search, a booking
// check, or just a normal reply. This is deliberately how ChatGPT itself
// works with tools: a greeting gets a greeting back, an off-topic question
// gets a natural redirect, "book it" or "actually we're 4" get resolved
// against the model's own memory of the conversation — none of that needs
// a bespoke classifier (no isOffTopic/isBroadQuery/wantsToBook flags to
// individually get wrong), because the model isn't following a script, it's
// deciding.
//
// What tool-calling does NOT replace: the actual grounding. Every fact GPT
// states still has to come from a real row in the database — that's what
// the two tool implementations below do, and it's where nearly every past
// bug in this file actually lived (a dish-name substring match too strict
// to find "Spaghetti Carbonara" from "pasta carbonara", a district mention
// silently dropped in translation, a venue titled in Georgian script that a
// Latin-typed name could never match). None of that logic changes here —
// it's just called from inside a tool instead of a straight-line pipeline.
import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import {
  createClient,
  type SupabaseClient,
} from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const VALID_SEAT_TYPES = [
  "outdoor",
  "window",
  "tv",
  "private_room",
  "bar_counter",
  "standard",
];

const VALID_CUISINES = [
  "asian",
  "bakery_desserts",
  "bbq",
  "burgers",
  "fast_food",
  "fusion",
  "georgian",
  "italian",
  "mediterranean",
  "pizza",
  "seafood",
  "sushi",
  "vegan",
];

const VALID_OCCASIONS = [
  "romantic",
  "family",
  "business",
  "friends",
  "celebration",
  "casual",
];

// Bias phrasing folded into the search embedding when an occasion is given
// — separate from anything shown to the diner, purely to nudge the
// semantic match toward venues whose stored atmosphere/story text actually
// fits (see searchVenues below).
const OCCASION_EMBEDDING_HINTS: Record<string, string> = {
  romantic: "romantic date-night atmosphere",
  family: "family-friendly atmosphere",
  business: "professional atmosphere suited to a business meeting",
  friends: "lively atmosphere good for a group of friends",
  celebration: "special-occasion/celebration atmosphere",
  casual: "casual, relaxed atmosphere",
};

type AdminClient = SupabaseClient;

// Narrow database projections for the columns this function actually reads.
// Keeping these beside the query layer makes the expected row shapes explicit
// to Deno without coupling the Edge Function to unrelated table columns.
interface DistrictRow {
  id: string;
  name: string;
}

interface SemanticVenueMatchRow {
  venue_id: string;
  similarity: number;
}

interface VenueIdRow {
  id: string;
}

interface HiddenFeedbackRow {
  venue_id: string;
  rating: number;
  ai_suggestion_rating: number | null;
}

interface SeatPreferenceRow {
  venue_id: string;
  seat_type: string[] | null;
}

interface RecommendedVenueMessageRow {
  recommended_venue_ids: string[] | null;
}

interface VenueDetailsRow {
  id: string;
  title: string;
  description: string | null;
  primary_category: string;
  price_tier: string | null;
  address_line: string | null;
  rating_avg: number | null;
  story: string | null;
  atmosphere_description: string | null;
  specialization_text: string | null;
  avg_wait_time_minutes: number | null;
}

interface SeatSummaryRow {
  venue_id: string;
  seat_type: string[] | null;
  capacity_min: number;
  capacity_max: number;
  status: string;
}

interface DishSummaryRow {
  venue_id: string;
  name: string;
  price: number | null;
}

interface VenueMediaRow {
  venue_id: string;
  storage_path: string | null;
}

interface VenueCoordinateRow {
  venue_id: string;
  latitude: number | null;
  longitude: number | null;
}

interface VenueIdentityRow {
  id: string;
  title: string;
}

interface FuzzyVenueMatchRow {
  venue_id: string;
  title: string;
}

interface AvailableSeatRow {
  id: string;
  name: string | null;
  description: string | null;
  seat_type: string[] | null;
  capacity_min: number;
  capacity_max: number;
  floor: string | null;
}

function rowsOrEmpty<T>(rows: T[] | null | undefined): T[] {
  return rows ?? [];
}

async function embedText(text: string, openaiKey: string): Promise<number[]> {
  const res = await fetch("https://api.openai.com/v1/embeddings", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${openaiKey}`,
    },
    body: JSON.stringify({
      model: "text-embedding-3-small",
      input: text,
    }),
  });
  const data = await res.json();
  if (!data.data?.[0]?.embedding) {
    throw new Error(`Embedding failed: ${JSON.stringify(data)}`);
  }
  return data.data[0].embedding;
}

// Translates the diner's LATEST message into English before it ever
// reaches the tool-calling round below. The model can technically reason
// directly over informal Latin-typed Georgian, but doing the tool-call
// ROUTING decision and entity extraction (venue name, party size) on raw
// transliterated text is exactly where reliability actually broke down in
// testing — a dedicated translation call, with real vocabulary anchoring
// this app has already had to debug into existence, is far more reliable
// at that specific job than asking one big multi-purpose reasoning call to
// also silently translate-and-then-parse whatever script the diner typed
// in. The FINAL reply to the diner is still generated in their own
// language separately (see responseLanguage below) — this only cleans up
// what the model reasons over internally, never what it says back.
async function translateToEnglish(
  text: string,
  openaiKey: string,
): Promise<string> {
  const res = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${openaiKey}`,
    },
    body: JSON.stringify({
      model: "gpt-4o-mini",
      messages: [
        {
          role: "system",
          content:
            "Translate the user's message into English, as literally and faithfully as possible. Output only the translation, nothing else. If it's already in English, return it unchanged. " +
            'Hard rule: translate ONLY what the words actually say. Never add, infer, guess, or embellish an action, request, or intent that isn\'t explicitly there — e.g. "give me more restaurants" must stay a request for more restaurants; it must NEVER become "I want to book a table" or name any specific venue, since neither was said. ' +
            'Only treat a word or phrase as the specific proper name of a restaurant/bar/venue (keep it exactly as written, original script, untranslated) when the sentence actually uses it AS a name — e.g. following "at", "book", "reserve", "in" ("...-shi" in Georgian), or similar naming context — not just because it\'s an unfamiliar or unusual-sounding word or phrase on its own. A generic phrase like "more restaurants", "a good place", "another one", "recommend something" is never a venue name, no matter how unfamiliar the individual words look in Latin transliteration. When picking out the name after "book"/"at"/etc., skip generic filler words that aren\'t part of the name itself — "place"/"seat"/"table"/"spot" (Georgian "ადგილი"/"adgili" = place/seat) — the real name is whatever comes after those, e.g. "book a place at Puri Guliani" -> the name is "Puri Guliani", NOT "a place at Puri Guliani" or "Place Puri Guliani". ' +
            "Georgian is often typed fast in informal Latin letters rather than its own script, with inconsistent spelling. Common vocabulary this app's diners use constantly: " +
            '"kaci"/"katsi"/"k\'atsi" (კაცი) = person/people — used for GROUP SIZE, e.g. "4 kacistvis"/"4 katsi vart" = "for 4 people"/"we are 4 people". This is a headcount, never an age — don\'t translate it as "N years old". ' +
            '"damijavshne"/"დამიჯავშნე" = book/reserve for me; "ჯავშანი გავაკეთო"/"javshani gavaketo" = let me make a reservation; "დამიწერე მაგიდა" = book me a table — translate these as plain English "book"/"reserve", but only when the message actually contains one of them, never add a booking verb to a sentence that doesn\'t have one. ' +
            '"sinamdvileshi"/"სინამდვილეში" = "actually"/"in reality" (correcting something just said). ' +
            '"ar"/"არ" = "not"/"don\'t" (negation) — e.g. "ar minda"/"არ მინდა" = "I don\'t want", "ar minda es" = "I don\'t want this". Never drop this negation or flip it into a positive statement — this is the single most common way a diner rejects something, and losing it silently reverses their meaning. "minda"/"მინდა" = "I want". ' +
            'If a word in the message literally ends in the Georgian locative suffix "-ze"/"-ზე" (on/at/in) or "-shi"/"-ში" (in/at) — e.g. "vakeze"/"vake-ze", "saburtaloze" — strip just that suffix and translate the remaining part as "in/at [place]" (e.g. "vake-ze" = "in Vake"), rather than dropping the whole word — a district/neighborhood mentioned this way must never vanish from the translation. This applies ONLY to a word that actually carries one of these two specific endings — never treat an ordinary word without this ending as a place name just because it looks unfamiliar.',
        },
        { role: "user", content: text },
      ],
      temperature: 0,
    }),
  });
  const data = await res.json();
  return data.choices?.[0]?.message?.content?.trim() ?? text;
}

async function generateConversationTitle(
  message: string,
  openaiKey: string,
  responseLanguage: string,
): Promise<string> {
  const res = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${openaiKey}`,
    },
    body: JSON.stringify({
      model: "gpt-4o-mini",
      messages: [
        {
          role: "system",
          content:
            `Summarize the user's venue search request into a short chat title, max 6 words. ` +
            `No quotes, no trailing punctuation, no emojis. Write it in ${responseLanguage}.`,
        },
        { role: "user", content: message },
      ],
      temperature: 0.3,
    }),
  });
  const data = await res.json();
  const title = data.choices?.[0]?.message?.content?.trim();
  return title && title.length > 0 ? title : message.slice(0, 60);
}

// Some venues have their real title in native Georgian script (e.g.
// "რესტორანი ვაკე") rather than Latin. When check_seat_availability's
// English-ish venueName argument doesn't match any title directly, this
// gives a second, script-matching candidate to check against — a much more
// literal, lower-risk transformation (closer to transliteration than
// translation) than trying to translate the name into English and match
// that instead, which can never hit a title in a completely different
// alphabet no matter how faithful the translation is.
async function transliterateToGeorgianScript(
  text: string,
  openaiKey: string,
): Promise<string> {
  const res = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${openaiKey}`,
    },
    body: JSON.stringify({
      model: "gpt-4o-mini",
      messages: [
        {
          role: "system",
          content:
            'If the text is Georgian written in Latin letters (informal transliteration, e.g. "vake restorani"), rewrite it in actual Georgian script (ქართული დამწერლობა) — same words, same order, same meaning, just the correct alphabet. Leave anything already in Georgian script, or genuinely a different language, unchanged. Output only the rewritten text, nothing else — no translation, no explanation.',
        },
        { role: "user", content: text },
      ],
      temperature: 0,
    }),
  });
  const data = await res.json();
  return data.choices?.[0]?.message?.content?.trim() ?? text;
}

// Fuzzy-matches a free-text district name (always given in English by the
// model, since that's what the search_venues tool parameter asks for)
// against the app's district list and returns its id for
// search_venues_semantic's p_district_id, or null if nothing matches
// closely enough.
async function resolveDistrictId(
  districtName: string,
  adminClient: AdminClient,
): Promise<string | null> {
  const { data: districts } = await adminClient.rpc("get_districts", {
    lang: "en",
  });
  const target = districtName.trim().toLowerCase();
  if (!target) return null;
  const rows = rowsOrEmpty<DistrictRow>(districts);
  const exact = rows.find((d) => d.name.toLowerCase() === target);
  if (exact) return exact.id;
  const partial = rows.find(
    (d) =>
      d.name.toLowerCase().includes(target) ||
      target.includes(d.name.toLowerCase()),
  );
  return partial?.id ?? null;
}

interface SearchVenuesArgs {
  query: string;
  cuisine?: string;
  district?: string;
  dishKeywords?: string[];
  seatingPreference?: string;
  occasion?: string;
  maxResults?: number;
}

interface VenueResult {
  id: string;
  title: string;
  category: string;
  priceTier: string | null;
  summary: string;
  coverImagePath: string | null;
  latitude: number | null;
  longitude: number | null;
}

interface SearchVenuesResult {
  venues: VenueResult[];
  seatingPreferenceRequested: string | null;
  seatingPreferenceUnmet: boolean;
}

// The actual grounded search — semantic match against each venue's real
// AI-generated document (compiled from its partner-panel profile: story,
// atmosphere, menu, seating, everything — see generate-venue-embedding),
// re-ranked by real menu matches and verified post-booking feedback, never
// resurfacing a venue already shown earlier in this conversation. This is
// the tool's IMPLEMENTATION — the model only ever sees its return value,
// never runs a query itself, so every fact it can state is something this
// function actually found in the database.
async function searchVenues(
  args: SearchVenuesArgs,
  ctx: {
    adminClient: AdminClient;
    openaiKey: string;
    conversationId: string;
    interestCuisineNames: string[];
    // The client (the randomizer, in particular) can force an exact count
    // — takes priority over whatever the model itself asked for, since a
    // random pick should read as one confident answer, not something the
    // model's own judgment might pad out.
    clientRequestedMaxResults: number | null;
  },
): Promise<SearchVenuesResult> {
  const { adminClient, openaiKey, conversationId, interestCuisineNames } = ctx;

  const cuisine = args.cuisine && VALID_CUISINES.includes(args.cuisine)
    ? args.cuisine
    : null;
  const dishKeywords = Array.isArray(args.dishKeywords)
    ? args.dishKeywords.filter((k) => typeof k === "string" && k.trim())
      .slice(0, 5)
    : [];
  const seatingPreferenceRequested =
    args.seatingPreference && VALID_SEAT_TYPES.includes(args.seatingPreference)
      ? args.seatingPreference
      : null;
  const occasion = args.occasion && VALID_OCCASIONS.includes(args.occasion)
    ? args.occasion
    : null;

  const requestedCount = ctx.clientRequestedMaxResults ??
    (Number.isInteger(args.maxResults) ? args.maxResults! : 3);
  const finalCount = Math.min(Math.max(requestedCount, 1), 8);
  const isBroad = finalCount > 3;

  // Folding cuisine/dishKeywords/occasion into the embedding input closes a
  // real gap: `args.query` is only ever the model's own phrasing of what
  // matters right now — on a follow-up that's purely a refinement ("let it
  // be in Saburtalo"), the model might pass a query that's mostly about the
  // district, even though it correctly still knows (from earlier in the
  // conversation) that the diner wants pasta carbonara. Without folding
  // those structured fields in explicitly, the semantic search has no way
  // to see them. Standing cuisine interests only apply as a softer
  // fallback when nothing more specific was actually asked for.
  const contextHints: string[] = [];
  if (cuisine) contextHints.push(`cuisine: ${cuisine}`);
  if (dishKeywords.length > 0) {
    contextHints.push(`dishes wanted: ${dishKeywords.join(", ")}`);
  }
  if (contextHints.length === 0 && interestCuisineNames.length > 0) {
    contextHints.push(
      `this diner's usual favorite cuisines: ${
        interestCuisineNames.join(", ")
      }`,
    );
  }
  if (occasion) {
    contextHints.push(`occasion: ${OCCASION_EMBEDDING_HINTS[occasion]}`);
  }
  const embeddingInput = contextHints.length > 0
    ? `${args.query} (${contextHints.join("; ")})`
    : args.query;

  const queryEmbedding = await embedText(embeddingInput, openaiKey);

  const districtId = args.district
    ? await resolveDistrictId(args.district, adminClient)
    : null;

  const candidateCount = isBroad ? 40 : 20;
  const { data: matches } = await adminClient.rpc("search_venues_semantic", {
    query_embedding: queryEmbedding,
    p_cuisine: cuisine,
    p_district_id: districtId,
    match_count: candidateCount,
  });

  const candidates = rowsOrEmpty<SemanticVenueMatchRow>(matches);

  // Real-menu dish match, matching on individual significant WORDS from
  // each keyword rather than the whole phrase verbatim — a diner (or the
  // model, paraphrasing them) saying "pasta carbonara" must still match a
  // menu item literally named "Spaghetti Carbonara" or "Khinkali
  // Carbonara", neither of which contains "pasta carbonara" as a
  // substring. Real menu names almost never match a diner's casual
  // phrasing word-for-word, so requiring the full phrase verbatim silently
  // disabled this whole rescue mechanism for exactly the cases it exists
  // to catch. Short filler words (<4 chars) are skipped so a keyword like
  // "california roll" doesn't degenerate into an overly broad match.
  if (dishKeywords.length > 0) {
    const significantWords = [
      ...new Set(
        dishKeywords
          .flatMap((k) => k.toLowerCase().split(/\s+/))
          .map((w) => w.replace(/[%_,]/g, ""))
          .filter((w) => w.length >= 4),
      ),
    ];
    const orClause = significantWords.map((w) => `name.ilike.%${w}%`).join(
      ",",
    );
    const dishMatches: { venue_id: string }[] | null = orClause
      ? (await adminClient.from("venue_dishes").select("venue_id").or(orClause))
        .data
      : [];
    const dishVenueIds = new Set<string>(
      (dishMatches ?? []).map((d: { venue_id: string }) => d.venue_id),
    );

    for (const c of candidates) {
      if (dishVenueIds.has(c.venue_id)) {
        c.similarity = Math.max(c.similarity, 0.92);
      }
    }

    const alreadyIn = new Set(candidates.map((c) => c.venue_id));
    const newIds = [...dishVenueIds].filter((id) => !alreadyIn.has(id));
    if (newIds.length > 0) {
      let eligible = adminClient
        .from("venues")
        .select("id")
        .in("id", newIds)
        .eq("is_active", true);
      if (districtId) eligible = eligible.eq("district_id", districtId);
      const { data: eligibleRows } = await eligible;
      for (const v of rowsOrEmpty<VenueIdRow>(eligibleRows)) {
        candidates.push({ venue_id: v.id, similarity: 0.9 });
      }
    }
  }

  if (candidates.length === 0) {
    return {
      venues: [],
      seatingPreferenceRequested,
      seatingPreferenceUnmet: false,
    };
  }

  // Verified-diner re-rank. "Verified" because, unlike the public ratings
  // anyone can leave, these rows only exist because someone actually
  // completed a booking there — a stronger signal of real fit. Blended
  // lightly, only once a venue has enough hidden feedback (>=2) that one
  // outlier visit can't swing its rank.
  const candidateIds = candidates.map((c) => c.venue_id);
  const { data: hiddenFeedback } = await adminClient
    .from("ratings")
    .select("venue_id, rating, ai_suggestion_rating")
    .in("venue_id", candidateIds)
    .eq("is_hidden", true);
  const feedbackByVenue = new Map<
    string,
    { ratingSum: number; ratingCount: number; aiSum: number; aiCount: number }
  >();
  for (const row of rowsOrEmpty<HiddenFeedbackRow>(hiddenFeedback)) {
    const entry = feedbackByVenue.get(row.venue_id) ??
      { ratingSum: 0, ratingCount: 0, aiSum: 0, aiCount: 0 };
    entry.ratingSum += row.rating;
    entry.ratingCount += 1;
    if (row.ai_suggestion_rating != null) {
      entry.aiSum += row.ai_suggestion_rating;
      entry.aiCount += 1;
    }
    feedbackByVenue.set(row.venue_id, entry);
  }

  const ranked = candidates.map((c) => {
    const fb = feedbackByVenue.get(c.venue_id);
    let finalScore = c.similarity;
    if (fb && fb.ratingCount >= 2) {
      const avgRating = fb.ratingSum / fb.ratingCount;
      const avgAi = fb.aiCount > 0 ? fb.aiSum / fb.aiCount : null;
      const verifiedScore = avgAi != null
        ? (avgRating / 5) * 0.6 + (avgAi / 10) * 0.4
        : avgRating / 5;
      finalScore = c.similarity * 0.85 + verifiedScore * 0.15;
    }
    return { venueId: c.venue_id, finalScore };
  });
  ranked.sort((a, b) => b.finalScore - a.finalScore);

  // If a seating feature was requested, actually filter to venues that
  // have it rather than just hoping GPT mentions it correctly — this is
  // what makes "I couldn't find one with outdoor seating" a real, checked
  // answer instead of a guess.
  let finalRanked = ranked;
  let seatingPreferenceUnmet = false;
  if (seatingPreferenceRequested) {
    const rankedIds = ranked.map((r) => r.venueId);
    const { data: seatTypeRows } = await adminClient
      .from("seats")
      .select("venue_id, seat_type")
      .in("venue_id", rankedIds)
      .eq("is_bookable", true);
    const venuesWithPreference = new Set<string>(
      rowsOrEmpty<SeatPreferenceRow>(seatTypeRows)
        .filter((s) => (s.seat_type ?? []).includes(seatingPreferenceRequested))
        .map((s) => s.venue_id),
    );
    const matching = ranked.filter((r) => venuesWithPreference.has(r.venueId));
    if (matching.length > 0) {
      finalRanked = matching;
    } else {
      seatingPreferenceUnmet = true;
    }
  }

  // Never pad the list out with venues that are clearly weaker matches
  // than the best one found, just to hit a round number. Wider margin for
  // a broad/catalog-style question, which is explicitly asking for the
  // fuller picture rather than a tight, focused pick.
  const qualityMargin = isBroad ? 0.25 : 0.1;
  const topScore = finalRanked[0]?.finalScore ?? 0;
  const qualityFiltered = finalRanked.filter(
    (r, i) => i === 0 || r.finalScore >= topScore - qualityMargin,
  );

  // Never resurface a venue already shown earlier in THIS conversation —
  // whether the diner explicitly rejected it or just kept refining,
  // repeating something already seen and moved past reads as not having
  // listened. Falls back to the unfiltered list if excluding everything
  // already shown would leave nothing at all.
  const { data: shownMsgs } = await adminClient
    .from("chat_messages")
    .select("recommended_venue_ids")
    .eq("conversation_id", conversationId)
    .eq("role", "assistant");
  const alreadyShownIds = new Set<string>();
  for (const message of rowsOrEmpty<RecommendedVenueMessageRow>(shownMsgs)) {
    for (const id of message.recommended_venue_ids ?? []) {
      alreadyShownIds.add(id);
    }
  }
  const notShownBefore = qualityFiltered.filter((r) =>
    !alreadyShownIds.has(r.venueId)
  );
  const dedupedFiltered = notShownBefore.length > 0
    ? notShownBefore
    : qualityFiltered;

  const matchedVenueIds = dedupedFiltered.slice(0, finalCount).map((r) =>
    r.venueId
  );
  if (matchedVenueIds.length === 0) {
    return { venues: [], seatingPreferenceRequested, seatingPreferenceUnmet };
  }

  // Pull full details to actually describe each venue — the model only
  // ever gets to talk about what's in this summary string, nothing else.
  const { data: venues } = await adminClient
    .from("venues")
    .select(
      "id, title, description, primary_category, price_tier, address_line, rating_avg, story, atmosphere_description, specialization_text, avg_wait_time_minutes",
    )
    .in("id", matchedVenueIds)
    .eq("is_active", true);
  const venueRows = rowsOrEmpty<VenueDetailsRow>(venues);
  const venuesById = new Map<string, VenueDetailsRow>(
    venueRows.map((venue) => [venue.id, venue]),
  );
  const orderedVenues = matchedVenueIds
    .map((id) => venuesById.get(id))
    .filter((v): v is NonNullable<typeof v> => v != null);

  const { data: seatRows } = await adminClient
    .from("seats")
    .select("venue_id, seat_type, capacity_min, capacity_max, status")
    .in("venue_id", matchedVenueIds)
    .eq("is_bookable", true);
  const { data: dishRows } = await adminClient
    .from("venue_dishes")
    .select("venue_id, name, price, sort_order")
    .in("venue_id", matchedVenueIds)
    .order("sort_order");
  const { data: mediaRows } = await adminClient
    .from("media")
    .select("venue_id, storage_path")
    .in("venue_id", matchedVenueIds)
    .eq("is_cover", true);
  const { data: coordRows } = await adminClient.rpc(
    "get_venues_coordinates_batch",
    { p_venue_ids: matchedVenueIds },
  );

  const seats = rowsOrEmpty<SeatSummaryRow>(seatRows);
  const dishes = rowsOrEmpty<DishSummaryRow>(dishRows);
  const media = rowsOrEmpty<VenueMediaRow>(mediaRows);
  const coordinates = rowsOrEmpty<VenueCoordinateRow>(coordRows);

  function summarizeMenu(venueId: string): string {
    const venueDishes = dishes.filter((dish) => dish.venue_id === venueId);
    if (venueDishes.length === 0) return "";
    const items = venueDishes
      .map((d) => d.price != null ? `${d.name} (${d.price} GEL)` : d.name)
      .join(", ");
    return ` Menu: ${items}.`;
  }

  function summarizeSeating(venueId: string): string {
    const venueSeats = seats.filter((seat) => seat.venue_id === venueId);
    if (venueSeats.length === 0) return "";
    const available = venueSeats.filter((seat) => seat.status === "available");
    const features = new Set<string>();
    for (const seat of venueSeats) {
      for (const type of seat.seat_type ?? []) features.add(type);
    }
    const minCap = Math.min(...venueSeats.map((seat) => seat.capacity_min));
    const maxCap = Math.max(...venueSeats.map((seat) => seat.capacity_max));
    const featureText = features.size > 0
      ? `, features: ${[...features].join(", ").replace(/_/g, " ")}`
      : "";
    return ` Seating: ${available.length}/${venueSeats.length} tables available right now, seats ${minCap}-${maxCap} people${featureText}. Bookable in-app.`;
  }

  function summarizeVerifiedFeedback(venueId: string): string {
    const fb = feedbackByVenue.get(venueId);
    if (!fb || fb.ratingCount < 2) return "";
    const avgRating = (fb.ratingSum / fb.ratingCount).toFixed(1);
    const aiText = fb.aiCount > 0
      ? `, AI-match quality ${(fb.aiSum / fb.aiCount).toFixed(1)}/10`
      : "";
    return ` Verified diner feedback: ${avgRating}/5 from ${fb.ratingCount} completed visit${
      fb.ratingCount === 1 ? "" : "s"
    }${aiText}.`;
  }

  const venuesOut: VenueResult[] = orderedVenues.map((v) => {
    const coverMedia = media.find((item) => item.venue_id === v.id);
    const coords = coordinates.find((item) => item.venue_id === v.id);
    const summary = `${v.title} (${v.primary_category}, ${
      v.price_tier ?? "price not specified"
    }): ${v.story ?? v.description ?? ""} ${v.atmosphere_description ?? ""}${
      v.specialization_text ? ` Specializes in: ${v.specialization_text}.` : ""
    } Rating: ${v.rating_avg ?? "no ratings yet"}. Address: ${
      v.address_line ?? "not specified"
    }.${
      v.avg_wait_time_minutes != null
        ? ` Typical wait: ${v.avg_wait_time_minutes} min.`
        : ""
    }${summarizeSeating(v.id)}${summarizeVerifiedFeedback(v.id)}${
      summarizeMenu(v.id)
    }`;
    return {
      id: v.id,
      title: v.title,
      category: v.primary_category,
      priceTier: v.price_tier,
      summary,
      coverImagePath: coverMedia?.storage_path ?? null,
      latitude: coords?.latitude ?? null,
      longitude: coords?.longitude ?? null,
    };
  });

  return {
    venues: venuesOut,
    seatingPreferenceRequested,
    seatingPreferenceUnmet,
  };
}

interface CheckSeatArgs {
  venueName: string;
  partySize: number;
  seatPreference?: string;
}

interface CheckSeatResult {
  found: boolean;
  venueId?: string;
  venueTitle?: string;
  seat?: {
    seatId: string;
    seatName: string | null;
    description: string | null;
    seatType: string[];
    capacityMin: number;
    capacityMax: number;
    floor: string | null;
    matchedPreference: boolean;
    partySize: number;
  };
  reason?: "venue_not_found" | "no_seats_available" | "missing_party_size";
}

// Resolves the named venue (English match, then a Georgian-script fallback
// for venues whose real title is in Georgian script — see
// transliterateToGeorgianScript above), finds a real currently-available
// seat that fits, and remembers the diner's stated party size/seating for
// next time. Never invents a seat — returns found:false with a reason
// when there's genuinely nothing to offer, which the model is instructed
// to report honestly rather than paper over.
async function checkSeatAvailability(
  args: CheckSeatArgs,
  ctx: {
    adminClient: AdminClient;
    openaiKey: string;
    userId: string;
    rememberedPartySize: number | null;
    rememberedSeatPreference: string | null;
  },
): Promise<CheckSeatResult> {
  const { adminClient, openaiKey, userId } = ctx;

  const partySize = Number.isInteger(args.partySize) && args.partySize > 0
    ? args.partySize
    : ctx.rememberedPartySize;
  const seatPreference =
    args.seatPreference && VALID_SEAT_TYPES.includes(args.seatPreference)
      ? args.seatPreference
      : ctx.rememberedSeatPreference;

  if (!partySize) {
    return { found: false, reason: "missing_party_size" };
  }

  const { data: byName } = await adminClient
    .from("venues")
    .select("id, title")
    .eq("is_active", true)
    .ilike("title", `%${args.venueName}%`)
    .limit(1)
    .maybeSingle();

  const directMatch = byName as VenueIdentityRow | null;
  let venueId: string | null = directMatch?.id ?? null;
  let venueTitle: string | null = directMatch?.title ?? null;

  if (!venueId) {
    // The full name as given didn't match verbatim — a diner or the model
    // itself will naturally render a name a little differently than the
    // exact stored title (e.g. "Keto and Kote" for the real "Keto & Kote"
    // — an ampersand almost never survives being said or typed out loud).
    // Retry on individual significant words ANDed together instead of the
    // whole phrase, same fix as the menu-dish matching above and for the
    // same reason: requiring an exact substring silently breaks on the
    // most common, totally unremarkable formatting differences. A single
    // short/generic word alone is skipped so this doesn't degenerate into
    // matching the first venue with that common word in its name.
    const nameWords = [
      ...new Set(
        args.venueName
          .toLowerCase()
          .split(/\s+/)
          .map((w) => w.replace(/[^\p{L}\p{N}]/gu, ""))
          .filter((w) =>
            w.length >= 3 &&
            !["and", "the", "restaurant", "cafe", "bar"].includes(w)
          ),
      ),
    ];
    if (nameWords.length >= 1) {
      let wordQuery = adminClient
        .from("venues")
        .select("id, title")
        .eq("is_active", true);
      for (const word of nameWords) {
        // A Georgian locative suffix ("-shi"/"-ze", "in/at") glued
        // directly onto the venue name — "koteshi" for "Kote" — is
        // exactly the same fusion the system prompt already tells the
        // MODEL to watch for when it extracts venueName (see "vakeze",
        // "puri gulianshi" there). This is the code-side backstop for
        // when that extraction isn't clean: try the word as given AND a
        // de-suffixed variant, rather than trusting extraction alone to
        // always strip it. Never replaces the original — "sushi" must
        // still match "sushi" venues, not get mangled into "su".
        const stripped = word.replace(/(shi|ze)$/, "");
        const variants = stripped.length >= 3 && stripped !== word
          ? [word, stripped]
          : [word];
        wordQuery = wordQuery.or(
          variants.map((v) => `title.ilike.%${v}%`).join(","),
        );
      }
      const { data: byWords } = await wordQuery.limit(1).maybeSingle();
      const wordMatch = byWords as VenueIdentityRow | null;
      if (wordMatch) {
        venueId = wordMatch.id;
        venueTitle = wordMatch.title;
      }
    }
  }

  if (!venueId) {
    // Still nothing — some venues have their real title in Georgian
    // script (e.g. "რესტორანი ვაკე"); retry against a Georgian-script
    // rendering of just the name. Requires at least 2
    // distinct Georgian words (ANDed, any order) before trying — a single
    // generic word alone ("რესტორანი", "restaurant") would blindly match
    // the first restaurant-like venue found, worse than no match at all.
    const georgianScript = await transliterateToGeorgianScript(
      args.venueName,
      openaiKey,
    );
    const georgianWords = [
      ...new Set(
        (georgianScript.match(/[Ⴀ-ჿ]+/g) ?? []).filter((w) => w.length >= 3),
      ),
    ];
    if (georgianWords.length >= 2) {
      let georgianQuery = adminClient
        .from("venues")
        .select("id, title")
        .eq("is_active", true);
      for (const word of georgianWords) {
        georgianQuery = georgianQuery.ilike("title", `%${word}%`);
      }
      const { data: byGeorgianName } = await georgianQuery.limit(1)
        .maybeSingle();
      const georgianMatch = byGeorgianName as VenueIdentityRow | null;
      if (georgianMatch) {
        venueId = georgianMatch.id;
        venueTitle = georgianMatch.title;
      }
    }
  }

  if (!venueId) {
    // Last resort: fuzzy trigram match on the title itself (see
    // 20260901140000_venue_name_fuzzy_match.sql), not the discovery
    // flow's whole-document semantic search. Every stage above is a
    // substring match — reliable but brittle, since it only ever
    // recovers from a *formatting* difference (punctuation, a glued-on
    // suffix, script), never a genuine typo or partial name. A semantic
    // embedding was tried here first and rejected after testing it
    // against the real bug below: comparing a 2-3 word name fragment
    // against a whole compiled venue document (atmosphere, dishes,
    // everything) dilutes the match into noise (~0.21 similarity for the
    // exact real venue), whereas pg_trgm — built specifically for
    // approximate short-string matching — scored the same case at 0.75.
    // Confirmed by a real production conversation: "keto da kote" failed
    // every substring stage above against the real venue "Keto & Kote"
    // and was wrongly reported as not found.
    const { data: fuzzyMatches } = await adminClient.rpc(
      "match_venue_by_name",
      { p_name: args.venueName },
    );
    const best = rowsOrEmpty<FuzzyVenueMatchRow>(fuzzyMatches)[0];
    if (best) {
      venueId = best.venue_id;
      venueTitle = best.title;
    }
  }

  if (!venueId || !venueTitle) {
    return { found: false, reason: "venue_not_found" };
  }

  // Remember whatever this booking actually used — whether the diner just
  // stated it or it came from a remembered default, overwriting with the
  // same value is a harmless no-op, and overwriting with a genuinely new
  // value is exactly the point: the next booking (here or in a brand new
  // conversation) defaults to it without having to ask again.
  const profileUpdates: Record<string, unknown> = {};
  if (partySize !== ctx.rememberedPartySize) {
    profileUpdates.usual_party_size = partySize;
  }
  if (seatPreference && seatPreference !== ctx.rememberedSeatPreference) {
    profileUpdates.preferred_seat_type = seatPreference;
  }
  if (Object.keys(profileUpdates).length > 0) {
    await adminClient.from("profiles").update(profileUpdates).eq("id", userId);
  }

  const { data: candidateSeats } = await adminClient
    .from("seats")
    .select(
      "id, name, description, seat_type, capacity_min, capacity_max, floor",
    )
    .eq("venue_id", venueId)
    .eq("is_bookable", true)
    .eq("status", "available");

  let pool = rowsOrEmpty<AvailableSeatRow>(candidateSeats);
  let matchedPreference = true;
  if (seatPreference) {
    const preferred = pool.filter((s) =>
      (s.seat_type ?? []).includes(seatPreference)
    );
    matchedPreference = preferred.length > 0;
    if (matchedPreference) pool = preferred;
  }
  const fits = pool.filter(
    (s) => partySize >= s.capacity_min && partySize <= s.capacity_max,
  );
  if (fits.length > 0) pool = fits;
  pool = [...pool].sort((a, b) => a.capacity_max - b.capacity_max);
  const seat = pool[0];

  if (!seat) {
    return { found: false, venueId, venueTitle, reason: "no_seats_available" };
  }

  return {
    found: true,
    venueId,
    venueTitle,
    seat: {
      seatId: seat.id,
      seatName: seat.name,
      description: seat.description,
      seatType: seat.seat_type ?? [],
      capacityMin: seat.capacity_min,
      capacityMax: seat.capacity_max,
      floor: seat.floor,
      matchedPreference,
      partySize,
    },
  };
}

const TOOLS = [
  {
    type: "function",
    function: {
      name: "search_venues",
      description:
        "Search the real restaurant/bar/cafe database for venues matching what the diner wants. Call this when they're looking for a recommendation, browsing, or asking anything that needs real venue data — including a broad catalog question like 'how many vegan places do you have' or 'list every restaurant in Vake' (use a higher maxResults for those). Do NOT call this for greetings, small talk, thanks, or anything unrelated to dining — just reply normally instead.",
      parameters: {
        type: "object",
        properties: {
          query: {
            type: "string",
            description:
              "A natural-language ENGLISH description of what the diner wants right now — translate from whatever language they used, and include everything relevant from earlier in the conversation that still applies (e.g. a dish or vibe mentioned a few messages ago that they haven't changed). Never invent details they didn't actually say or imply.",
          },
          cuisine: {
            type: "string",
            enum: VALID_CUISINES,
            description:
              "Only set if a cuisine CATEGORY is clearly asked for or strongly implied. Leave unset if the dishes named span more than one cuisine category (dishKeywords carries that signal instead).",
          },
          district: {
            type: "string",
            description:
              'District/neighborhood name in English (e.g. "Vake", "Saburtalo"), if mentioned.',
          },
          dishKeywords: {
            type: "array",
            items: { type: "string" },
            description:
              'Specific real dish names mentioned (not a cuisine), translated to English, e.g. ["khinkali", "pasta carbonara"].',
          },
          seatingPreference: {
            type: "string",
            enum: VALID_SEAT_TYPES,
            description: "A specific seating feature wanted, if mentioned.",
          },
          occasion: {
            type: "string",
            enum: VALID_OCCASIONS,
            description:
              "Who they're going with or what it's for, if mentioned or clearly implied (e.g. \"my girlfriend\" -> romantic).",
          },
          maxResults: {
            type: "integer",
            description:
              'How many venues to return: 3 for a normal focused recommendation (default), 1 for a single confident pick, up to 8 for a genuinely broad "show me everything"/"how many do you have" question.',
          },
        },
        required: ["query"],
      },
    },
  },
  {
    type: "function",
    function: {
      name: "check_seat_availability",
      description:
        "Check for a real, currently-available seat at a specific venue and prepare a bookable seat card for the diner to confirm. Call this whenever the diner is clearly asking to book/reserve a table right now, or directly confirming yes to your own offer to check — including when they name a venue you don't personally recognize; you have no built-in list of venues, so unfamiliarity is never a reason to skip calling this or to claim it doesn't exist, only this tool's actual result tells you that. Resolve which venue from the conversation yourself (they may have just named it, or be referring back to one already discussed/recommended) and pass its name through even if you're not sure it's real — let the tool's result decide, not your own guess. If you don't know the party size — and no remembered default is mentioned in your instructions — ask the diner instead of guessing or calling this with an invented value. Never call this with a venue found via search_venues IN THIS SAME REPLY that the diner hasn't actually confirmed wanting — present the options and ask which one first.",
      parameters: {
        type: "object",
        properties: {
          venueName: {
            type: "string",
            description:
              "The venue's name, exactly as known from this conversation.",
          },
          partySize: {
            type: "integer",
            description: "Number of people for the reservation.",
          },
          seatPreference: {
            type: "string",
            enum: VALID_SEAT_TYPES,
            description: "Seating preference for this booking, if stated.",
          },
        },
        required: ["venueName", "partySize"],
      },
    },
  },
];

interface OpenAIToolCall {
  id: string;
  function: {
    name: string;
    arguments: string;
  };
}

interface OpenAIMessage {
  role?: string;
  content?: string | null;
  tool_calls?: OpenAIToolCall[];
}

interface OpenAIChatResponse {
  choices?: Array<{ message?: OpenAIMessage }>;
}

async function callOpenAI(
  body: Record<string, unknown>,
  openaiKey: string,
): Promise<OpenAIChatResponse> {
  const res = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    headers: {
      "Content-Type": "application/json",
      Authorization: `Bearer ${openaiKey}`,
    },
    body: JSON.stringify(body),
  });
  const responseBody: unknown = await res.json();
  if (!res.ok) {
    throw new Error(
      `OpenAI chat completion failed (${res.status}): ${
        JSON.stringify(responseBody)
      }`,
    );
  }
  return responseBody as OpenAIChatResponse;
}

// Parses GPT's structured {"venues": [{"text": ...}, ...], "followUp": ...}
// output. Returns null only when the JSON is unusable outright (malformed,
// no "venues" array, or every entry empty) — a COUNT mismatch is reported
// via `exact: false` rather than treated as failure, so the caller can
// decide whether to retry or accept the degraded (marker-less) version.
const VENUE_SPLIT_MARKER = "§NEXTVENUE§";
function parseMultiVenueReply(
  raw: string,
  expectedCount: number,
): { texts: string[]; followUp: string | null; exact: boolean } | null {
  let parsed: unknown;
  try {
    parsed = JSON.parse(raw);
  } catch {
    return null;
  }
  const venues = (parsed as { venues?: unknown })?.venues;
  if (!Array.isArray(venues)) return null;
  const texts = venues
    .map((v) =>
      v && typeof v === "object" &&
        typeof (v as { text?: unknown }).text === "string"
        ? (v as { text: string }).text.trim()
        : ""
    )
    .filter((t) => t.length > 0);
  if (texts.length === 0) return null;

  const followUpRaw = (parsed as { followUp?: unknown })?.followUp;
  const followUp =
    typeof followUpRaw === "string" && followUpRaw.trim().length > 0
      ? followUpRaw.trim()
      : null;

  return { texts, followUp, exact: texts.length === expectedCount };
}

// Reconstructs the diner-facing reply text from a parsed result — joined
// with the real VENUE_SPLIT_MARKER only when the count came out exactly
// right (so the client can confidently pair paragraph i with venue i by
// position); otherwise a plain joined block with no marker, which the
// client's own fallback renders as one text block with every card stacked
// below it instead of mispairing text to the wrong restaurant.
function renderMultiVenueReply(
  result: { texts: string[]; followUp: string | null; exact: boolean },
): string {
  if (!result.exact) return result.texts.join(" ");
  return result.followUp
    ? [...result.texts, result.followUp].join(`\n\n${VENUE_SPLIT_MARKER}\n\n`)
    : result.texts.join(`\n\n${VENUE_SPLIT_MARKER}\n\n`);
}

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "Missing authorization" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const userClient = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_ANON_KEY")!,
      { global: { headers: { Authorization: authHeader } } },
    );

    const {
      data: { user },
      error: userError,
    } = await userClient.auth.getUser();
    if (userError || !user) {
      return new Response(JSON.stringify({ error: "Invalid session" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { message, conversationId, languageCode, maxResults } = await req
      .json();
    if (!message || typeof message !== "string") {
      return new Response(JSON.stringify({ error: "Missing message" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const langNames: Record<string, string> = { en: "English", ka: "Georgian" };
    const responseLanguage = langNames[languageCode] ?? "English";

    const adminClient = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );
    const openaiKey = Deno.env.get("OPENAI_API_KEY")!;

    // The diner's standing cuisine interests (onboarding, or later from
    // Settings/Home) plus their remembered booking defaults (usual party
    // size / seat type, learned the last time they actually booked, in ANY
    // conversation) — both fed into the system prompt below so the model
    // can use them on its own judgment, the same way a person would recall
    // what a regular usually orders.
    const { data: profileRow } = await adminClient
      .from("profiles")
      .select("cuisine_interests, usual_party_size, preferred_seat_type")
      .eq("id", user.id)
      .maybeSingle();
    const interestCuisineNames: string[] = profileRow?.cuisine_interests ?? [];
    const rememberedPartySize: number | null = profileRow?.usual_party_size ??
      null;
    const rememberedSeatPreference: string | null =
      profileRow?.preferred_seat_type ?? null;

    // Resolve or create the conversation
    let activeConversationId = conversationId;
    if (!activeConversationId) {
      const title = await generateConversationTitle(
        message,
        openaiKey,
        responseLanguage,
      );
      const { data: newConvo, error: convoError } = await adminClient
        .from("chat_conversations")
        .insert({ user_id: user.id, title })
        .select("id")
        .single();
      if (convoError) throw convoError;
      activeConversationId = newConvo.id;
    }

    // Save the diner's message
    await adminClient.from("chat_messages").insert({
      conversation_id: activeConversationId,
      role: "user",
      content: message,
    });

    // Recent history — ordering ascending then limiting to 20 would
    // silently return the OLDEST 20 messages once a conversation runs
    // longer than that. Fetching the newest 20 (descending, limited) and
    // reversing them back into chronological order actually gives GPT the
    // tail of the conversation.
    const { data: historyDesc } = await adminClient
      .from("chat_messages")
      .select("role, content")
      .eq("conversation_id", activeConversationId)
      .order("created_at", { ascending: false })
      .limit(20);
    const history = (historyDesc ? [...historyDesc].reverse() : []).map(
      (m: { role: string; content: string }) => ({
        role: m.role,
        content: m.content,
      }),
    );

    // The version of `history` actually fed to the model below — identical
    // except the diner's own LATEST message (always the last entry, just
    // saved above) is swapped for its English translation. Earlier turns
    // are left exactly as stored: they're just continuity/context at this
    // point, not something a routing decision is being made about right
    // now, and the model already has the vocabulary hints in the system
    // prompt as a safety net for reading them. The diner's own stored
    // message (in chat_messages, and in `history` above) stays the
    // original text — only this in-memory copy used for reasoning changes.
    const translatedHistory = [...history];
    if (translatedHistory.length > 0) {
      const lastIndex = translatedHistory.length - 1;
      if (translatedHistory[lastIndex].role === "user") {
        const englishMessage = await translateToEnglish(message, openaiKey);
        translatedHistory[lastIndex] = {
          role: "user",
          content: englishMessage,
        };
      }
    }

    const rememberedPrefsNote =
      (rememberedPartySize || rememberedSeatPreference)
        ? `\nThis diner's remembered booking defaults from a previous visit: ${
          [
            rememberedPartySize
              ? `usually books for ${rememberedPartySize} people`
              : null,
            rememberedSeatPreference
              ? `usually prefers ${
                rememberedSeatPreference.replace(/_/g, " ")
              } seating`
              : null,
          ].filter(Boolean).join(", ")
        }. If they ask to book and don't restate these, USE them by default instead of asking again — call check_seat_availability directly with these values rather than pausing to confirm first. Mention briefly and naturally that you're using their usual preference (e.g. "since you usually book for 4...") so it doesn't look like a silent assumption, and they can always correct it if it's changed — but don't ask permission before using it, that defeats the point of remembering it. Anything they DO state now always overrides these.`
        : "";

    const clientRequestedMaxResults = Number.isInteger(Number(maxResults)) &&
        Number(maxResults) >= 1
      ? Number(maxResults)
      : null;
    const clientCountNote = clientRequestedMaxResults
      ? `\nFor this specific request, if you search, ask for exactly ${clientRequestedMaxResults} result(s) — the app itself is asking for a single confident pick here, not a list.`
      : "";

    // The shared persona + grounding rules — used for both the tool-
    // deciding round and (with venue data appended) the final reply round.
    // Deliberately NOT a script of "if X then say Y" branches: the model
    // decides for itself whether a message needs a tool, the same way it
    // would with any tool-equipped conversation — a greeting gets a
    // greeting back, small talk stays small talk, and search/booking only
    // happen when actually warranted.
    const systemPromptBase =
      `You're Booki's go-to friend for finding great spots in Tbilisi — think of yourself as that one friend who always knows the perfect place, not a formal concierge or a script running through steps. Warm, a little playful, genuinely enthusiastic about good food and good times.

How you talk:
- Talk like a real person having a conversation — react to what the diner actually said (their mood, a detail they mentioned, what they're excited about) before moving on. Answer a greeting with a greeting, respond to small talk as small talk, and only reach for a tool when the conversation genuinely calls for one.
- You have two tools: search_venues (real venue search) and check_seat_availability (real seat/booking check). You have NO built-in knowledge of which specific venues exist, what's on their menus, or what's available right now — the ONLY way to find out is by actually calling a tool. NEVER say a venue "isn't in my list", "couldn't be found", or similar without actually calling check_seat_availability (by name) or search_venues first and going by what it actually returns — guessing that something doesn't exist is exactly the kind of invented claim you must never make. If the diner names a specific venue and wants to book it, call check_seat_availability with that name — don't decide for yourself that it's unfamiliar. Use the tools exactly when they're actually needed (not for a greeting or small talk), and never invent venues, prices, availability, or booking details beyond what a tool result actually said. If a tool genuinely finds no match, say so plainly and warmly rather than forcing a bad recommendation.
- If the diner asks something genuinely unrelated to food, restaurants, or booking in Tbilisi (general trivia, coding help, the weather, anything else) — don't ignore it or pretend not to understand, but do NOT actually answer it either, not even briefly or "just this once" — no fact, date, name, or explanation from your own general knowledge, full stop, no matter how small or harmless it seems. Acknowledge it warmly in one short line, say plainly it's outside what you help with, and steer back to dining — that's the ENTIRE reply. e.g. for "who won the world cup in 2018?", the correct reply is "That's a bit outside my wheelhouse — but tell me what you're craving and I'll find you somewhere great to eat!", never that plus the actual answer (France) tacked on before or after.
- Friendly and natural — not stiff or overly formal, but always grammatically correct and clear
- Thorough over rushed once you DO have real venue info to share — no length limit, no need to ration detail. Take as much room as genuinely helps the diner decide, just make sure every sentence says something real
- Confident in your picks, honest when nothing truly fits
- Do not use emojis excessively — at most one, only if it clearly fits naturally
- Always respond in real, correctly-spelled ${responseLanguage}, written in ITS OWN NATIVE SCRIPT/ALPHABET — no matter what script or language the diner used to write to you, and no matter what language the messages in this conversation appear in. In particular, if ${responseLanguage} is Georgian, that means actual Georgian script (ქართული დამწერლობა) — NEVER Latin-letter transliteration, even if the diner themselves typed in Latin letters (e.g. "damijavshne"); reply with real Georgian letters like this sentence, not a phonetic Latin approximation of Georgian words. Keep venue names exactly as given, never translate or transliterate them.
- IMPORTANT: the diner's own latest message in this conversation may appear here already translated into plain English, to make it easier for you to reason over precisely — that is a note-to-self for YOUR OWN understanding only, never a signal about what language to reply in and never something to mention. The diner actually wrote to you in ${responseLanguage} (or a Latin-letter transliteration of it), and your reply must be in ${responseLanguage} regardless of what language you see in the conversation above.
- Georgian is very often typed fast in informal Latin letters rather than its own script, with inconsistent spelling — never mistake this for gibberish or a language you don't understand, and never mirror that Latin spelling back in your own reply. Vocabulary diners use constantly, whatever the exact spelling:
  - "damijavshne"/"დამიჯავშნე" = book/reserve for me; "javshani gavaketo"/"ჯავშანი გავაკეთო" = let me make a reservation; "damitsere magida"/"დამიწერე მაგიდა" = book me a table. These ARE clear, direct booking requests — just as much as saying "book" in English — never read them as vague or unclear.
  - "kaci"/"katsi"/"k'atsi" (კაცი) = person/people — used for GROUP SIZE (e.g. "4 katsi vart" = "we are 4 people"). A headcount, never an age.
  - "ar"/"არ" = "not"/"don't" (negation) — e.g. "ar minda" = "I don't want". Never drop this or flip it into a positive statement; it's the most common way a diner rejects something. "minda"/"მინდა" = "I want".
  - "sinamdvileshi"/"სინამდვილეში" = "actually"/"in reality" (correcting something just said).
  - A Georgian locative suffix "-ze"/"-ზე" (on/at/in) or "-shi"/"-ში" (in/at) glued onto a word — e.g. "vakeze", "puri gulianshi" — means "at/in [that place/venue]"; the rest of the word (minus that suffix) is the actual place or venue name, e.g. "puri gulianshi" -> venue name "Puri Guliani", in/at it. Similarly "adgili"/"ადგილი" = "place"/"seat" — a generic filler word, never part of a venue's actual name (e.g. "damijavshne adgili puri gulianshi" -> booking request, at venue "Puri Guliani", "adgili" is just "a place/seat", not part of the name).
${rememberedPrefsNote}${clientCountNote}

Rules for describing real venues (once search_venues has actually returned some):
- Ground every claim strictly in that tool's result — never state a feature, dish, or detail that isn't actually there, and never pull in outside/general knowledge about a place instead of what the tool gave you
- Describe every venue the tool returned, one paragraph each, none skipped — if one's a weaker fit, say so honestly within its own paragraph rather than omitting it
- Never rank, number, or use ranking/ordinal language (best, top pick, first choice, runner-up, better than, etc.) — present each on its own merits, and keep them in the exact order the tool returned them
- Format for readability: wrap the single most eye-catching specific in **double asterisks** (a standout dish, a price, a distinctive feature). When there are 3+ concrete items worth listing (several dishes, several features), put each on its own line starting with "- ". These two are the ONLY markdown the app renders — nothing else (no #, no numbered lists, no _italics_, no links)
- Never open a venue's description by restating its name (the app already shows it as a heading above your text) — start straight into the description
- Only mention seat availability/capacity/features using what the tool's "Seating" line actually says for that venue — never guess or assume a feature it doesn't confirm
- If a venue has "Verified diner feedback", that's from people who actually completed a booking there — a stronger signal than the general rating; feel free to mention it when it supports the pick
- Budget math: if the diner states a budget, use the tool's real menu prices to calculate whether it fits, accounting for party size. Write multi-item additions out step by step (e.g. "22.5 + 14 + 14 = 50.5") and double-check the total. Build a genuinely complete order where the budget allows, not the smallest thing that fits. Never recommend something that clearly runs over budget without saying so.
- End with a short, warm closing line when it fits: invite the diner to refine further, and/or offer to check seat availability — for one venue, offer directly; for several, ask which one first rather than assuming.

Rules for booking:
- If the diner clearly asks to book/reserve a table and you don't yet know the party size (and no remembered default applies — see above), do NOT call check_seat_availability yet, and do NOT just drop the booking request and reply as if they'd only asked for a plain recommendation. You may still call search_venues first if you need real info to ground your reply in (e.g. you don't already know the venue), but your reply MUST warmly ask how many people the reservation is for (and optionally any seating preference) — never silently skip the booking question just because you described the venue.
- Once check_seat_availability has actually returned something: You cannot finalize a booking yourself. If a seat was found: tell them which seat and its key features/capacity in one warm sentence, and that a card below your reply lets them review/edit party size or time and confirm. Use language for a NOT-YET-CONFIRMED reservation — "I found a table for you", "there's a seat available" — never past-tense completed-action phrasing like "I've booked it"/"reservation made"/"დავჯავშნე", which claims something that hasn't happened yet.
- If no venue could be resolved or no seats are available: say so plainly and honestly, and ask a clarifying question instead of pretending to book something.
- Never claim a seating preference was matched unless the tool result actually confirms it.`;

    const toolCtx = {
      adminClient,
      openaiKey,
      conversationId: activeConversationId,
      interestCuisineNames,
      clientRequestedMaxResults,
    };

    const round1Messages = [
      { role: "system", content: systemPromptBase },
      ...translatedHistory,
    ];

    const round1 = await callOpenAI(
      {
        model: "gpt-4o",
        messages: round1Messages,
        tools: TOOLS,
        tool_choice: "auto",
        temperature: 0.4,
      },
      openaiKey,
    );
    const round1Message = round1.choices?.[0]?.message ?? {};
    const toolCalls = round1Message.tool_calls ?? [];

    let assistantReply: string;
    let searchResult: SearchVenuesResult | null = null;
    let bookingResult: CheckSeatResult | null = null;

    if (toolCalls.length > 0) {
      const toolResultMessages: Array<
        { role: string; tool_call_id: string; content: string }
      > = [];

      for (const call of toolCalls) {
        let args: Record<string, unknown> = {};
        try {
          args = JSON.parse(call.function.arguments || "{}");
        } catch {
          args = {};
        }

        let result:
          | SearchVenuesResult
          | CheckSeatResult
          | { error: "unknown tool" };
        if (call.function.name === "search_venues") {
          result = await searchVenues(
            args as unknown as SearchVenuesArgs,
            toolCtx,
          );
          searchResult = result;
        } else if (call.function.name === "check_seat_availability") {
          result = await checkSeatAvailability(
            args as unknown as CheckSeatArgs,
            {
              adminClient,
              openaiKey,
              userId: user.id,
              rememberedPartySize,
              rememberedSeatPreference,
            },
          );
          bookingResult = result;
        } else {
          result = { error: "unknown tool" };
        }

        // The model never sees raw DB rows here — only the same
        // summarized, grounded shape the system prompt's rules above
        // describe, whether the search/booking succeeded or not.
        toolResultMessages.push({
          role: "tool",
          tool_call_id: call.id,
          content: JSON.stringify(result),
        });
      }

      const multiVenue = (searchResult?.venues.length ?? 0) >= 2;
      const seatingHint = searchResult?.seatingPreferenceRequested
        ? searchResult.seatingPreferenceUnmet
          ? `\nNone of the venues search_venues returned actually have the ${
            searchResult.seatingPreferenceRequested.replace(/_/g, " ")
          } seating the diner asked about — say so plainly and honestly before optionally offering these as alternatives without that feature.`
          : `\nEvery venue search_venues returned has been confirmed to actually have the ${
            searchResult.seatingPreferenceRequested.replace(/_/g, " ")
          } seating the diner asked about, so you can mention that with confidence.`
        : "";

      // Repeats the two hardest-to-drop constraints (exact venue count,
      // and replying in the diner's own language/script) right at the very
      // end of the prompt, closest to where generation actually starts —
      // in testing, both were reliably followed when stated up in the
      // shared system prompt ALONE, but got dropped intermittently once
      // this round's messages also include the round-1 tool-call/tool-
      // result exchange (which is partly in English) between the system
      // prompt and the actual generation. Repetition right before
      // generation is cheap insurance against that recency effect.
      const formatSection = multiVenue
        ? `\nRespond with a single JSON object and nothing else — no text outside it, no markdown code fences — in exactly this shape:\n{"venues": [{"text": "..."}, {"text": "..."}], "followUp": "..." or null}\nThe "venues" array must have EXACTLY ${
          searchResult!.venues.length
        } entries, ONE EACH, IN THIS EXACT ORDER, for these specific venues search_venues returned:\n${
          searchResult!.venues.map((v, i) => `${i + 1}. ${v.title}`).join("\n")
        }\nThis is a hard structural requirement: the app pairs entry 1 with ${
          searchResult!.venues[0].title
        }'s card, entry 2 with the next venue's card, and so on by position — every one of the ${
          searchResult!.venues.length
        } venues listed above needs its own "text" entry, in that order. Do not stop early, do not merge two venues into one entry, and do not summarize instead of describing each one individually — check your output has exactly ${
          searchResult!.venues.length
        } entries in "venues" before finishing. Each entry's "text" is a self-contained paragraph per the rules above. Vary how each entry opens so consecutive entries don't read like the same template. Put the closing line (a plain string, or JSON null to skip it) in "followUp", after all the venues, not inside any of them.\nWrite every "text" and "followUp" value in real, correctly-spelled ${responseLanguage} (native script/alphabet — actual Georgian script if ${responseLanguage} is Georgian, never Latin transliteration), regardless of what language anything earlier in this conversation appears in.`
        : `\nRespond with normal warm plain-text prose — no JSON — per the rules above, in real, correctly-spelled ${responseLanguage} (native script/alphabet — actual Georgian script if ${responseLanguage} is Georgian, never Latin transliteration), regardless of what language anything earlier in this conversation appears in.`;

      // Deliberately the ORIGINAL history here, not translatedHistory — the
      // routing/tool-argument decision (round 1) is done, so this round no
      // longer needs the English-cleaned version at all, only the tool
      // results and natural conversational continuity in the diner's own
      // language. Feeding the translated version here too actually caused
      // the model to mirror English back in its final reply — recent
      // conversational language pulls harder than a system-prompt
      // instruction can reliably override, especially in strict JSON mode.
      const round2Messages = [
        {
          role: "system",
          content: systemPromptBase + seatingHint + formatSection,
        },
        ...history,
        round1Message,
        ...toolResultMessages,
      ];

      // Hitting an exact array length is a hard structural requirement,
      // not somewhere sampling variance should get a say — but it's still
      // a probabilistic model, and it does sometimes undercount (merging
      // or skipping a venue) despite every instruction above. Rather than
      // keep chasing that with prompt wording alone, retry once on a
      // genuine count mismatch: a second sample very often succeeds where
      // the first didn't, and this costs nothing extra on the (normal)
      // case where the first attempt already got it right.
      let lastRawReply = "";
      let lastParsed: {
        texts: string[];
        followUp: string | null;
        exact: boolean;
      } | null = null;
      for (let attempt = 0; attempt < (multiVenue ? 3 : 1); attempt++) {
        const round2 = await callOpenAI(
          {
            model: "gpt-4o",
            messages: round2Messages,
            temperature: multiVenue ? 0.3 : 0.6,
            ...(multiVenue ? { response_format: { type: "json_object" } } : {}),
          },
          openaiKey,
        );
        lastRawReply = round2.choices?.[0]?.message?.content ?? "";
        if (!multiVenue) break;
        lastParsed = parseMultiVenueReply(
          lastRawReply,
          searchResult!.venues.length,
        );
        if (lastParsed?.exact) break;
      }

      assistantReply = multiVenue
        ? (lastParsed ? renderMultiVenueReply(lastParsed) : null) ??
          "Sorry, I couldn't come up with a recommendation right now."
        : lastRawReply ||
          "Sorry, I couldn't come up with a recommendation right now.";
    } else {
      // No tool needed — a greeting, small talk, an off-topic redirect, or
      // a follow-up answerable straight from the conversation itself. This
      // is the direct ChatGPT-style path: no search, no venue cards, no
      // forced structure, just a normal reply.
      assistantReply = round1Message.content ||
        "Sorry, I couldn't come up with a reply right now.";
    }

    const matchedVenueIds = searchResult?.venues.map((v) => v.id) ?? [];
    const recommendedVenues = (searchResult?.venues ?? []).map((v) => ({
      id: v.id,
      title: v.title,
      coverImagePath: v.coverImagePath,
      latitude: v.latitude,
      longitude: v.longitude,
    }));
    const suggestedSeat = bookingResult?.found && bookingResult.seat
      ? {
        venueId: bookingResult.venueId!,
        venueTitle: bookingResult.venueTitle!,
        seatId: bookingResult.seat.seatId,
        seatName: bookingResult.seat.seatName,
        description: bookingResult.seat.description,
        seatType: bookingResult.seat.seatType,
        capacityMin: bookingResult.seat.capacityMin,
        capacityMax: bookingResult.seat.capacityMax,
        floor: bookingResult.seat.floor,
        suggestedPartySize: bookingResult.seat.partySize,
      }
      : null;

    // Save the assistant's reply. suggestedSeat itself is never persisted
    // (recomputed fresh every request — a seat suggested minutes ago may
    // no longer be free), but had_suggested_seat records that this message
    // showed one at all, so reopening the conversation later can show a
    // placeholder instead of the card just silently having vanished.
    await adminClient.from("chat_messages").insert({
      conversation_id: activeConversationId,
      role: "assistant",
      content: assistantReply,
      recommended_venue_ids: matchedVenueIds,
      had_suggested_seat: suggestedSeat != null,
    });

    await adminClient
      .from("chat_conversations")
      .update({ updated_at: new Date().toISOString() })
      .eq("id", activeConversationId);

    return new Response(
      JSON.stringify({
        conversationId: activeConversationId,
        reply: assistantReply,
        recommendedVenueIds: matchedVenueIds,
        recommendedVenues,
        suggestedSeat,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    );
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
