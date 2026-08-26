// supabase/functions/ai-chat/index.ts
import { serve } from "https://deno.land/std@0.224.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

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
            "Translate the user's message into English. Output only the translation, nothing else. If it's already in English, return it unchanged.",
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

const VALID_SEAT_TYPES = [
  "outdoor",
  "window",
  "tv",
  "private_room",
  "bar_counter",
  "standard",
];

// Takes the tail of the conversation (not just the latest message) so a
// short follow-up like "4, outdoor please" is understood as continuing a
// booking the assistant just asked clarifying questions about — reading
// only the newest message in isolation, that reply looks like nothing at
// all (no "book" verb, no venue), and the flow would never progress past
// its own clarifying question.
async function extractBookingIntent(
  recentTurns: { role: string; content: string }[],
  openaiKey: string,
): Promise<{
  wantsToBook: boolean;
  venueName: string | null;
  partySize: number | null;
  seatPreference: string | null;
}> {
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
          content: `You're reading the tail end of a diner's chat with a restaurant-booking assistant, ending with their latest message. Extract table-booking intent and details from it. Respond ONLY with valid JSON, no other text, in this exact shape:
{"wantsToBook": <true or false>, "venueName": "<venue name explicitly mentioned in the LATEST message, or null>", "partySize": <number of people for the reservation, or null>, "seatPreference": "<one of outdoor, window, tv, private_room, bar_counter, standard, or null>"}

wantsToBook is true ONLY when the diner is clearly and directly asking to book/reserve/hold a table or seat right now (e.g. "book it", "reserve a table for 4", "book me a table", "find me an available seat"), OR when their latest message is answering a clarifying question the assistant just asked to complete an ALREADY-REQUESTED booking (e.g. the assistant asked "how many people, and any seating preference?" and the diner replies "4, outdoor please" or just "4"). Merely asking whether a venue HAS a seating feature, mentioning a seating preference while just browsing, or discussing options is NOT a booking request — wantsToBook must stay false for those. Never suggest or start a booking on your own initiative from a general question; only clear booking language (or answering this flow's own follow-up question) sets this true. When genuinely unsure, prefer false.
venueName: only set if a specific venue is named in the LATEST message — do not guess or carry over a venue from earlier context (venue continuity is handled elsewhere, outside this extraction).
partySize: the diner's stated group size for this booking. Prefer a number given in the latest message; if the latest message doesn't restate it but an earlier message in this excerpt already gave one for the same in-progress booking, keep that value. Otherwise null — never guess a number that was never stated.
seatPreference: the diner's stated seating want for this booking — outdoor/terrace, window, TV/sports screen, private room, or bar counter. Map what they actually want to the closest of those even if they don't use the exact word: wanting to watch football/a match/the game, or asking for a screen/sports bar, means "tv". Treat this exactly like partySize: prefer one stated in the latest message, but if they gave one earlier in this excerpt for this same in-progress booking and haven't changed it since, keep that value even if the latest message doesn't repeat it — a diner who says "I want to watch the game" while browsing and then simply replies "3 people" when asked shouldn't have to say "tv" a second time. Otherwise null.`,
        },
        ...recentTurns,
      ],
      temperature: 0,
      response_format: { type: "json_object" },
    }),
  });
  const data = await res.json();
  try {
    const parsed = JSON.parse(data.choices?.[0]?.message?.content ?? "{}");
    const seatPreference = VALID_SEAT_TYPES.includes(parsed.seatPreference)
      ? parsed.seatPreference
      : null;
    const partySize = Number.isInteger(parsed.partySize) && parsed.partySize > 0
      ? parsed.partySize
      : null;
    return {
      wantsToBook: parsed.wantsToBook === true,
      venueName: typeof parsed.venueName === "string" ? parsed.venueName : null,
      partySize,
      seatPreference,
    };
  } catch {
    return { wantsToBook: false, venueName: null, partySize: null, seatPreference: null };
  }
}

async function extractFilters(
  message: string,
  openaiKey: string,
): Promise<{
  cuisine: string | null;
  district: string | null;
  dishKeywords: string[];
  seatingPreference: string | null;
}> {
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
          content: `Extract structured filters from the user's venue search request. Respond ONLY with valid JSON, no other text, in this exact shape:
{"cuisine": "<one of: asian, bakery_desserts, bbq, burgers, fast_food, fusion, georgian, italian, mediterranean, pizza, seafood, sushi, vegan, or null>", "district": "<district name mentioned, or null>", "dishKeywords": ["<specific real dish/food item names mentioned, translated to English, e.g. \\"khinkali\\", \\"mtsvadi\\", \\"khachapuri\\", \\"california roll\\">"], "seatingPreference": "<one of outdoor, window, tv, private_room, bar_counter, standard, or null>"}

cuisine: only set if the message clearly and specifically asks for a cuisine CATEGORY, or strongly implies exactly one (e.g. "pizza" -> "pizza", "sushi" -> "sushi"). A vague request like "something good to eat" -> null. If the diner instead names specific DISHES (see dishKeywords) that span more than one cuisine category in this app's taxonomy (e.g. khinkali is tagged "georgian", mtsvadi is tagged "bbq" — naming both spans two categories), leave cuisine null rather than picking just one — dishKeywords carries that signal instead, and forcing one cuisine would wrongly exclude real venues that serve the other dish under a different cuisine tag.
dishKeywords: specific real dish/food item names the diner explicitly named (not a cuisine category) — e.g. "khinkali", "mtsvadi", "khachapuri", "pad thai". These get matched against actual restaurant menus, not cuisine tags, so venues that genuinely serve the dish are found even if their cuisine tag doesn't obviously match. Empty array if the diner only named a cuisine/category or nothing specific.
district: district/neighborhood name mentioned, or null.
seatingPreference: only set if the diner asks about or wants a specific seating feature — outdoor/terrace seating, a window seat, a TV/sports screen, a private room, or bar counter seating — set this whether or not they're asking to book right now (e.g. "does it have outdoor seating?" while just browsing still counts). Map what they actually want to the closest of those even if they don't use the exact word: wanting to watch football/a match/the game, or asking for a sports bar/screen, means "tv". Otherwise null.`,
        },
        { role: "user", content: message },
      ],
      temperature: 0,
      response_format: { type: "json_object" },
    }),
  });
  const data = await res.json();
  try {
    const parsed = JSON.parse(data.choices?.[0]?.message?.content ?? "{}");
    const seatingPreference = VALID_SEAT_TYPES.includes(parsed.seatingPreference)
      ? parsed.seatingPreference
      : null;
    const dishKeywords = Array.isArray(parsed.dishKeywords)
      ? parsed.dishKeywords
        .filter((k: unknown): k is string =>
          typeof k === "string" && k.trim().length > 0
        )
        .slice(0, 5)
      : [];
    return {
      cuisine: parsed.cuisine ?? null,
      district: parsed.district ?? null,
      dishKeywords,
      seatingPreference,
    };
  } catch {
    return { cuisine: null, district: null, dishKeywords: [], seatingPreference: null };
  }
}

// Fuzzy-matches a free-text district name against the app's district
// list and returns its id for use as search_venues_semantic's
// p_district_id, or null if nothing matches closely enough.
//
// Always resolves against the ENGLISH district list, never the
// conversation's own languageCode — districtName here comes from
// extractFilters, which runs on `searchQuery` (already translated to
// English by translateToEnglish before extractFilters ever sees it), so
// it's always in English regardless of what language the diner wrote in.
// Fetching get_districts in, say, Georgian and fuzzy-matching an English
// "Saburtalo" against Georgian "საბურთალო" can never match — that
// language mismatch was silently dropping the district filter on every
// non-English request, so the search fell back to no district constraint
// at all and could surface venues from anywhere in the city.
async function resolveDistrictId(
  districtName: string,
  // deno-lint-ignore no-explicit-any
  adminClient: any,
): Promise<string | null> {
  const { data: districts } = await adminClient.rpc("get_districts", {
    lang: "en",
  });
  const target = districtName.trim().toLowerCase();
  if (!target) return null;
  const rows: { id: string; name: string }[] = districts ?? [];
  const exact = rows.find((d) => d.name.toLowerCase() === target);
  if (exact) return exact.id;
  const partial = rows.find(
    (d) =>
      d.name.toLowerCase().includes(target) ||
      target.includes(d.name.toLowerCase()),
  );
  return partial?.id ?? null;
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

    const langNames: Record<string, string> = {
      en: "English",
      ka: "Georgian",
    };
    const responseLanguage = langNames[languageCode] ?? "English";

    const adminClient = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );
    const openaiKey = Deno.env.get("OPENAI_API_KEY")!;

    // 0. The diner's standing cuisine interests (picked at onboarding, or
    // later from Settings/Home) — used below to bias venue search and to
    // let GPT reference them conversationally when the diner doesn't name
    // a specific cuisine (e.g. "something based on what I like"). Stored as
    // plain cuisine names (public.cuisines.name), same convention the rest
    // of the app uses for cuisine filtering — no id lookup needed.
    const { data: profileRow } = await adminClient
      .from("profiles")
      .select("cuisine_interests")
      .eq("id", user.id)
      .maybeSingle();
    const interestCuisineNames: string[] = profileRow?.cuisine_interests ?? [];

    // 1. Resolve or create the conversation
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

    // 2. Save the user's message
    await adminClient.from("chat_messages").insert({
      conversation_id: activeConversationId,
      role: "user",
      content: message,
    });

    // 3. Load recent conversation history for context
    const { data: history } = await adminClient
      .from("chat_messages")
      .select("role, content")
      .eq("conversation_id", activeConversationId)
      .order("created_at", { ascending: true })
      .limit(20);

    // 4. Translate the message to English (venue documents are stored in
    // English) — keeps semantic search and venue-name matching below
    // consistent across languages.
    const searchQuery = await translateToEnglish(message, openaiKey);

    // 4b. Booking intent, extracted early (not just for step 6b below):
    // knowing up front whether the diner named one specific venue lets us
    // skip the broad multi-venue search entirely and answer about just
    // that venue — otherwise every request, even "book me a table at Big
    // Boar", would pad the reply out to 3 recommendations regardless of
    // how narrow the ask actually was. Fed the last few turns (`history`
    // already includes this message, just saved in step 2), not just this
    // message alone, so a short follow-up answering a clarifying question
    // ("4, outdoor please") is still recognized as continuing a booking.
    const recentTurnsForIntent = (history ?? [])
      .slice(-7)
      .map((m: { role: string; content: string }) => ({
        role: m.role,
        content: m.content,
      }));
    const bookingIntent = await extractBookingIntent(
      recentTurnsForIntent,
      openaiKey,
    );
    let explicitVenueId: string | null = null;
    let explicitVenueTitle: string | null = null;
    if (bookingIntent.venueName) {
      const { data: byName } = await adminClient
        .from("venues")
        .select("id, title")
        .eq("is_active", true)
        .ilike("title", `%${bookingIntent.venueName}%`)
        .limit(1)
        .maybeSingle();
      if (byName) {
        explicitVenueId = byName.id;
        explicitVenueTitle = byName.title;
      }
    }

    // Booking intent with no venue named in THIS message ("book me a
    // table", "book it", "book me a seat there") almost always means "the
    // venue we were just talking about" — not a fresh request to discover
    // one. Resolve that now, from the most recent venue this conversation
    // actually recommended, BEFORE falling through to the broad semantic
    // search below. Without this, a vague booking message goes straight
    // into that search on its own (near-contentless) text, surfaces
    // whatever it weakly matches, and silently throws away the venue the
    // conversation had already settled on (e.g. one just handed over by
    // the randomizer) — which is exactly what "lost context and picked a
    // different restaurant" looks like from the diner's side.
    if (bookingIntent.wantsToBook && !explicitVenueId) {
      const { data: priorMsgs } = await adminClient
        .from("chat_messages")
        .select("recommended_venue_ids")
        .eq("conversation_id", activeConversationId)
        .eq("role", "assistant")
        .order("created_at", { ascending: false })
        .limit(5);
      for (const m of priorMsgs ?? []) {
        const ids = (m as { recommended_venue_ids: string[] | null })
          .recommended_venue_ids;
        if (ids && ids.length > 0) {
          const { data: v } = await adminClient
            .from("venues")
            .select("id, title")
            .eq("id", ids[0])
            .maybeSingle();
          if (v) {
            explicitVenueId = v.id;
            explicitVenueTitle = v.title;
          }
          break;
        }
      }
    }

    // Clients (the randomizer, in particular) can ask for fewer than the
    // usual 3 recommendations — a random pick should read as one
    // confident answer, not a padded-out list. Clamped to [1, 3] when the
    // client passes a value. Otherwise: a booking request means the diner
    // wants ONE place seated, not three alternatives to weigh, so it
    // defaults to 1 rather than 3 whenever this message is asking to book
    // something (resolved above, or about to fall through to search).
    const requestedMaxResults = Number(maxResults);
    const maxRecommendedVenues =
      Number.isInteger(requestedMaxResults) && requestedMaxResults >= 1 &&
        requestedMaxResults <= 3
        ? requestedMaxResults
        : bookingIntent.wantsToBook
        ? 1
        : 3;

    // Hoisted so step 6 (below) can also use it when describing the final
    // venues to GPT — populated either by the re-rank below or, for the
    // single-explicit-venue path, right after matchedVenueIds is settled.
    const feedbackByVenue = new Map<
      string,
      { ratingSum: number; ratingCount: number; aiSum: number; aiCount: number }
    >();
    function collectFeedback(rows: {
      venue_id: string;
      rating: number;
      ai_suggestion_rating: number | null;
    }[]) {
      for (const row of rows) {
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
    }

    let matchedVenueIds: string[];
    // Set inside the search branch below when the diner asked about a
    // seating feature (outdoor, window, etc.) — used after ranking to
    // prefer venues that actually have it, and to tell GPT plainly when
    // NONE of the matched venues do, instead of letting it guess.
    let seatingPreferenceRequested: string | null = null;
    let seatingPreferenceUnmet = false;
    if (explicitVenueId) {
      // Either the diner named exactly one venue, or a vague booking
      // message got resolved to the venue this conversation was already
      // about — either way, answer about that one venue only, no
      // semantic search, no padded-out recommendation list.
      matchedVenueIds = [explicitVenueId];
      const { data: hiddenFeedback } = await adminClient
        .from("ratings")
        .select("venue_id, rating, ai_suggestion_rating")
        .eq("venue_id", explicitVenueId)
        .eq("is_hidden", true);
      collectFeedback(hiddenFeedback ?? []);
    } else {
      // 5. Hybrid search — semantic match against venue documents, with
      // cuisine enforced as a hard filter when explicitly requested. Pull a
      // wider candidate pool than we'll actually show (8, not 3) so step 5b
      // below has room to re-rank using verified post-dining feedback
      // before we commit to the final 3 — the RPC's own ranking is
      // semantic-only.
      const filters = await extractFilters(searchQuery, openaiKey);

      // No cuisine explicitly named? Lean on the diner's standing
      // interests instead — biases the embedding toward their usual taste
      // without overriding an explicit request for something else (a
      // stated cuisine in `filters.cuisine` always wins over this).
      const embeddingInput =
        !filters.cuisine && interestCuisineNames.length > 0
          ? `${searchQuery} (this diner's usual favorite cuisines: ${
            interestCuisineNames.join(", ")
          })`
          : searchQuery;

      const embeddingRes = await fetch(
        "https://api.openai.com/v1/embeddings",
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: `Bearer ${openaiKey}`,
          },
          body: JSON.stringify({
            model: "text-embedding-3-small",
            input: embeddingInput,
          }),
        },
      );
      const embeddingData = await embeddingRes.json();
      const queryEmbedding = embeddingData.data[0].embedding;

      const districtId = filters.district
        ? await resolveDistrictId(filters.district, adminClient)
        : null;

      const CANDIDATE_COUNT = 8;
      const FINAL_COUNT = maxRecommendedVenues;
      const { data: matches } = await adminClient.rpc(
        "search_venues_semantic",
        {
          query_embedding: queryEmbedding,
          p_cuisine: filters.cuisine,
          p_district_id: districtId,
          match_count: CANDIDATE_COUNT,
        },
      );

      const candidates: { venue_id: string; similarity: number }[] =
        matches ?? [];

      // 5a. Real-menu dish match. A single hard cuisine filter can't
      // represent "khinkali and mtsvadi" — this app tags khinkali under
      // "georgian" and mtsvadi under "bbq", two different cuisine values,
      // so whichever one the filter above locked onto silently excludes
      // real venues serving the other dish. Checking actual venue_dishes
      // content rescues those: a venue confirmed to serve a named dish is
      // stronger, more concrete evidence than semantic similarity, so it
      // both boosts an existing candidate's score and pulls in venues the
      // semantic/cuisine filter would have missed entirely.
      seatingPreferenceRequested = filters.seatingPreference;
      if (filters.dishKeywords.length > 0) {
        const orClause = filters.dishKeywords
          .map((k) => `name.ilike.%${k.replace(/[%_,]/g, "")}%`)
          .join(",");
        const { data: dishMatches } = await adminClient
          .from("venue_dishes")
          .select("venue_id")
          .or(orClause);
        const dishVenueIds = new Set(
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
          for (const v of eligibleRows ?? []) {
            candidates.push({ venue_id: v.id, similarity: 0.9 });
          }
        }
      }

      // 5b. Verified-diner re-rank. "Verified" because, unlike the public
      // ratings anyone can leave, these rows only exist because someone
      // actually completed a booking there (see submit_booking_feedback) —
      // a stronger signal of real fit, including how good the AI's own
      // pick turned out to be. Blended lightly, and only once a venue has
      // enough hidden feedback (>=2) that one outlier visit can't swing
      // its rank.
      if (candidates.length > 0) {
        const candidateIds = candidates.map((c) => c.venue_id);
        const { data: hiddenFeedback } = await adminClient
          .from("ratings")
          .select("venue_id, rating, ai_suggestion_rating")
          .in("venue_id", candidateIds)
          .eq("is_hidden", true);
        collectFeedback(hiddenFeedback ?? []);

        const ranked = candidates.map((c) => {
          const fb = feedbackByVenue.get(c.venue_id);
          let finalScore = c.similarity;
          if (fb && fb.ratingCount >= 2) {
            const avgRating = fb.ratingSum / fb.ratingCount; // 1-5
            const avgAi = fb.aiCount > 0 ? fb.aiSum / fb.aiCount : null; // 1-10
            const verifiedScore = avgAi != null
              ? (avgRating / 5) * 0.6 + (avgAi / 10) * 0.4
              : avgRating / 5;
            finalScore = c.similarity * 0.85 + verifiedScore * 0.15;
          }
          return { venueId: c.venue_id, finalScore };
        });
        ranked.sort((a, b) => b.finalScore - a.finalScore);

        // If a seating feature was requested, actually filter to venues
        // that have it rather than just hoping GPT mentions it correctly
        // — this is what makes "I couldn't find one with outdoor seating"
        // a real, checked answer instead of a guess. Falls back to the
        // full ranked list (flagged unmet) so there's still something to
        // suggest when truly none qualify.
        let finalRanked = ranked;
        if (seatingPreferenceRequested) {
          const wantedSeatType = seatingPreferenceRequested;
          const rankedIds = ranked.map((r) => r.venueId);
          const { data: seatTypeRows } = await adminClient
            .from("seats")
            .select("venue_id, seat_type")
            .in("venue_id", rankedIds)
            .eq("is_bookable", true);
          const venuesWithPreference = new Set(
            (seatTypeRows ?? [])
              .filter((s: { seat_type: string[] | null }) =>
                (s.seat_type ?? []).includes(wantedSeatType)
              )
              .map((s: { venue_id: string }) => s.venue_id),
          );
          const matching = ranked.filter((r) =>
            venuesWithPreference.has(r.venueId)
          );
          if (matching.length > 0) {
            finalRanked = matching;
          } else {
            seatingPreferenceUnmet = true;
          }
        }

        matchedVenueIds = finalRanked.slice(0, FINAL_COUNT).map((r) =>
          r.venueId
        );
      } else {
        matchedVenueIds = [];
      }
    }

    // Whether THIS reply is going to be the party-size clarifying
    // question rather than an actual recommendation or completed
    // booking — knowable straight from bookingIntent, before any search
    // even runs. A vague first message like "book me a table for
    // tonight" has no venue, no district, no cuisine, nothing real to
    // search on — running the broad semantic search anyway (needed so
    // GPT has some real venue to ground the question in) surfaces
    // whatever it weakly matches, essentially arbitrary. Showing that as
    // a venue CARD right when the actual reply is "how many people?" —
    // not a recommendation at all — reads as if the AI already picked
    // somewhere, and it hasn't.
    const willAskForPartySize = bookingIntent.wantsToBook &&
      !bookingIntent.partySize;

    // Venue CARDS (the client-facing recommendedVenues below) are shown
    // for every reply except the bare "still gathering basics" clarifying
    // question above — that's the one case where nothing has actually
    // been decided yet, so a photo would read as a pick that was never
    // made. The moment the diner has given enough to actually act on
    // (party size in hand, whether stated just now or earlier in the
    // conversation), the reply either completes a booking or gives a
    // real recommendation — either way, showing which real place that is
    // matters more than avoiding a repeat of a card shown a message or
    // two ago. venueContext (GPT's text description) is built
    // regardless — GPT still needs the venue's real info to talk about it
    // and to ask sensible clarifying questions.
    const shouldShowVenueCards = !willAskForPartySize;

    // 6. Pull full details for the matched venues to give GPT real
    // context, and build a trimmed client-facing version with cover
    // photo + coordinates for rendering venue cards in the chat UI.
    // .in() does not preserve order, so we explicitly re-sort both
    // the GPT context and the client-facing cards to match the rank
    // order returned by search_venues_semantic.
    let venueContext = "No matching venues found in the database.";
    let recommendedVenues: {
      id: string;
      title: string;
      coverImagePath: string | null;
      latitude: number | null;
      longitude: number | null;
    }[] = [];

    if (matchedVenueIds.length > 0) {
      const { data: venues } = await adminClient
        .from("venues")
        .select(
          "id, title, description, primary_category, price_tier, address_line, rating_avg, story, atmosphere_description, specialization_text, avg_wait_time_minutes",
        )
        .in("id", matchedVenueIds)
        .eq("is_active", true);

      const venuesById = new Map((venues ?? []).map((v) => [v.id, v]));
      const orderedVenues = matchedVenueIds
        .map((id) => venuesById.get(id))
        .filter((v): v is NonNullable<typeof v> => v != null);

      // Live, bookable seating — kept separate from the (static, embedded)
      // venue_seating_areas description used at index time, so the AI always
      // sees current real availability rather than a stale snapshot.
      const { data: seatRows } = await adminClient
        .from("seats")
        .select("venue_id, seat_type, capacity_min, capacity_max, status")
        .in("venue_id", matchedVenueIds)
        .eq("is_bookable", true);

      // Menu with real GEL prices — this is what lets GPT actually do
      // budget math (per-person or total, party size) instead of just
      // eyeballing the coarse price_tier label.
      const { data: dishRows } = await adminClient
        .from("venue_dishes")
        .select("venue_id, name, price, sort_order")
        .in("venue_id", matchedVenueIds)
        .order("sort_order");

      function summarizeMenu(venueId: string): string {
        const dishes = (dishRows ?? []).filter((d) => d.venue_id === venueId);
        if (dishes.length === 0) return "";
        const items = dishes
          .map((d) =>
            d.price != null ? `${d.name} (${d.price} GEL)` : d.name
          )
          .join(", ");
        return ` Menu: ${items}.`;
      }

      function summarizeSeating(venueId: string): string {
        const seats = (seatRows ?? []).filter((s) => s.venue_id === venueId);
        if (seats.length === 0) return "";
        const available = seats.filter((s) => s.status === "available");
        const features = new Set<string>();
        for (const s of seats) {
          for (const t of s.seat_type ?? []) features.add(t);
        }
        const minCap = Math.min(...seats.map((s) => s.capacity_min));
        const maxCap = Math.max(...seats.map((s) => s.capacity_max));
        const featureText =
          features.size > 0
            ? `, features: ${[...features].join(", ").replace(/_/g, " ")}`
            : "";
        return ` Seating: ${available.length}/${seats.length} tables available right now, seats ${minCap}-${maxCap} people${featureText}. Bookable in-app.`;
      }

      // Verified diner feedback — from people who actually completed a
      // booking there (see submit_booking_feedback), not just anyone who
      // browsed in. Only surfaced once there's enough of it (>=2) to mean
      // something; same threshold used for the re-rank in step 5b.
      function summarizeVerifiedFeedback(venueId: string): string {
        const fb = feedbackByVenue.get(venueId);
        if (!fb || fb.ratingCount < 2) return "";
        const avgRating = (fb.ratingSum / fb.ratingCount).toFixed(1);
        const aiText = fb.aiCount > 0
          ? `, AI-match quality ${(fb.aiSum / fb.aiCount).toFixed(1)}/10`
          : "";
        return ` Verified diner feedback: ${avgRating}/5 from ${fb.ratingCount} completed visit${fb.ratingCount === 1 ? "" : "s"}${aiText}.`;
      }

      venueContext = orderedVenues
        .map(
          (v) =>
            `- ${v.title} (${v.primary_category}, ${v.price_tier ?? "price not specified"}): ${v.story ?? v.description ?? ""} ${v.atmosphere_description ?? ""} Rating: ${v.rating_avg ?? "no ratings yet"}. Address: ${v.address_line ?? "not specified"}.${summarizeSeating(v.id)}${summarizeVerifiedFeedback(v.id)}${summarizeMenu(v.id)}`,
        )
        .join("\n");

      if (shouldShowVenueCards) {
        const { data: mediaRows } = await adminClient
          .from("media")
          .select("venue_id, storage_path")
          .in("venue_id", matchedVenueIds)
          .eq("is_cover", true);

        const { data: coordRows } = await adminClient.rpc(
          "get_venues_coordinates_batch",
          { p_venue_ids: matchedVenueIds },
        );

        recommendedVenues = orderedVenues.map((v) => {
          const media = mediaRows?.find(
            (m: { venue_id: string }) => m.venue_id === v.id,
          );
          const coords = coordRows?.find(
            (c: { venue_id: string }) => c.venue_id === v.id,
          );
          return {
            id: v.id,
            title: v.title,
            coverImagePath: media?.storage_path ?? null,
            latitude: coords?.latitude ?? null,
            longitude: coords?.longitude ?? null,
          };
        });
      }
    }

    // 6b. Seat suggestion. If the diner is asking to book a table, resolve
    // which venue they mean — explicitly named in this message, or the
    // most recently recommended venue in this conversation, both already
    // resolved into explicitVenueId above; falling back to this turn's
    // top search match only covers a fresh discovery-and-book message
    // with no prior context at all (e.g. the very first message in a new
    // chat) — then pick a real, currently-available seat, honoring a
    // requested feature (outdoor/tv/private room/etc.) and party size
    // when possible, so the client can render an editable, one-tap
    // booking card instead of GPT just describing seats in prose.
    let suggestedSeat: {
      venueId: string;
      venueTitle: string;
      seatId: string;
      seatName: string | null;
      description: string | null;
      seatType: string[];
      capacityMin: number;
      capacityMax: number;
      floor: string | null;
      suggestedPartySize: number;
    } | null = null;
    let bookingNote = "";

    if (bookingIntent.wantsToBook) {
      let targetVenueId: string | null = explicitVenueId;
      let targetVenueTitle: string | null = explicitVenueTitle;

      if (!targetVenueId && recommendedVenues.length > 0) {
        targetVenueId = recommendedVenues[0].id;
        targetVenueTitle = recommendedVenues[0].title;
      }

      if (!targetVenueId || !targetVenueTitle) {
        bookingNote =
          "Could not determine which venue the diner wants to book — ask them which one.";
      } else if (!bookingIntent.partySize) {
        // Not enough to actually pick a seat with (capacity filtering
        // needs a real number) — ask instead of guessing a party size out
        // of thin air. Seating preference is a nice-to-have, worth asking
        // in the same breath, but not a blocker on its own.
        bookingNote =
          `The diner wants to book at ${targetVenueTitle} but hasn't said how many people yet. Don't suggest a specific seat yet (no booking card is shown for this reply) — warmly ask how many people the reservation is for, and while you're at it whether they'd like any particular seating (e.g. outdoor, window, private room).`;
      } else {
        const { data: candidateSeats } = await adminClient
          .from("seats")
          .select(
            "id, name, description, seat_type, capacity_min, capacity_max, floor",
          )
          .eq("venue_id", targetVenueId)
          .eq("is_bookable", true)
          .eq("status", "available");

        let pool = candidateSeats ?? [];
        let matchedPreference = true;
        if (bookingIntent.seatPreference) {
          const preferred = pool.filter((s) =>
            (s.seat_type ?? []).includes(bookingIntent.seatPreference)
          );
          matchedPreference = preferred.length > 0;
          if (matchedPreference) pool = preferred;
        }
        if (bookingIntent.partySize) {
          const fits = pool.filter(
            (s) =>
              bookingIntent.partySize! >= s.capacity_min &&
              bookingIntent.partySize! <= s.capacity_max,
          );
          if (fits.length > 0) pool = fits;
        }
        pool = [...pool].sort((a, b) => a.capacity_max - b.capacity_max);
        const seat = pool[0] ?? null;

        if (seat) {
          suggestedSeat = {
            venueId: targetVenueId,
            venueTitle: targetVenueTitle,
            seatId: seat.id,
            seatName: seat.name,
            description: seat.description,
            seatType: seat.seat_type ?? [],
            capacityMin: seat.capacity_min,
            capacityMax: seat.capacity_max,
            floor: seat.floor,
            suggestedPartySize: bookingIntent.partySize ?? seat.capacity_min,
          };
          const featureText = seat.seat_type?.length
            ? `, features: ${seat.seat_type.join(", ").replace(/_/g, " ")}`
            : "";
          const fallbackNote =
            bookingIntent.seatPreference && !matchedPreference
              ? ` No ${bookingIntent.seatPreference.replace(/_/g, " ")} seats were free, so this is the closest available option.`
              : "";
          bookingNote =
            `Found an available seat at ${targetVenueTitle}: ${seat.name ?? "a table"}, seats ${seat.capacity_min}-${seat.capacity_max}${featureText}.` +
            fallbackNote +
            " A booking card with this seat is shown to the diner below your reply, where they can edit party size/time and confirm — do not claim you've already booked it.";
        } else {
          bookingNote = `No available seats found at ${targetVenueTitle} right now — say so honestly, don't invent one.`;
        }
      }
    }

    // 7. Call GPT with conversation history + venue context
    const systemPrompt = `You're Booki's go-to friend for finding great spots in Tbilisi — think of yourself as that one friend who always knows the perfect place, not a formal concierge. Warm, a little playful, genuinely enthusiastic about good food and good times.

How you talk:
- Friendly and natural — not stiff or overly formal, but always grammatically correct and clear
- Concise — get to the good recommendations quickly, no rambling
- Confident in your picks, honest when nothing truly fits
- Light warmth is welcome, but prioritize being clear and correct over being clever — especially important since you must write fluently in whatever language is requested below

Rules you must follow:
- Only recommend venues from the list below — never invent or guess at venues that aren't listed
- The list below contains at most ${maxRecommendedVenues} venue${
      maxRecommendedVenues === 1 ? "" : "s"
    }, already ranked best-match first — mention all of them that are genuinely relevant, in that same order. Sometimes it's just one venue (e.g. the diner named a specific place, or asked for a single random pick) — that's expected, don't apologize for or comment on the list being short
- If truly nothing in the list matches, say so plainly and warmly rather than forcing a bad recommendation
- Keep venue names exactly as given, don't translate them
- Do not use emojis excessively — at most one, only if it clearly fits naturally
- Only mention seat availability, capacity, or features (outdoor, near TV, private room, etc.) using the "Seating" info given for that venue below — never guess, assume, or imply a feature that venue's Seating line doesn't explicitly confirm, even if the venue otherwise seems like a perfect fit. If a venue has no Seating line at all, say nothing about its seating — don't fill the silence with a guess.
- If a venue has "Verified diner feedback" listed, that's from people who actually dined there after booking through the app — a stronger signal than the general Rating. Weigh it accordingly, and feel free to mention it (e.g. "people who've actually eaten here rate it highly") when it supports the pick. Don't mention it if it's missing for a venue.
- Budget math: if the user states a budget (per person or total, in GEL or any currency they name), use each venue's "Menu" line — real prices, not the general price_tier label — to actually calculate whether it fits, accounting for party size. When you total more than one item, write the addition out step by step right before the total (e.g. "22.5 + 14 + 14 + 14 = 64.5") and re-check it adds up — never state a total that doesn't match the sum of the individual prices you just listed. Build a genuinely complete order for the whole group where the budget allows (a drink for each person, not just one shared item for three people), not the smallest order that happens to fit. Name specific dishes that work within budget. Never recommend a venue whose menu clearly runs over what they said they want to spend, and if a listed venue doesn't fit, say so plainly instead of glossing over it — recommend the closest affordable option from the list instead, or be honest if none fit.
- You cannot finalize a booking yourself. When the diner asks to book a table, use the "Booking suggestion" note below (only present when they asked to book) — follow whatever it tells you to do:
  - If it describes a found seat, tell them which seat you found and its key features/capacity in one warm sentence, and that they can review it and confirm right there in the chat — a card with an editable party size/time and a Book button appears below your reply. Never claim you've already booked it.
  - If it says the diner hasn't given a party size yet, do NOT invent one or describe any specific seat — just ask, warmly and briefly, how many people the reservation is for (and mention you can also match a seating preference like outdoor/window/private room if they have one). No booking card appears for this reply, so don't refer to one.
  - If it says no seat was found or no venue could be resolved, say so plainly and ask a clarifying question instead of pretending to book something.

Whenever you're recommending two or more venues, format the reply as a numbered plain-text list — one line per venue, no markdown symbols like ** or # since the app displays raw text:
1. Venue Name — one short sentence on why it fits what they specifically asked for (their interest, mood, cuisine, occasion, seating need, etc.), pulling from that venue's info below.
2. Venue Name — same.
A brief one-line intro before the list is fine (e.g. "Here's what I've got for you:"), and a short closing line after is fine too, but keep the list itself tight — no extra paragraphs per venue. If you're only recommending a single clearly-best venue, a normal short sentence is fine instead of a list.

IMPORTANT: Always respond in ${responseLanguage}, no matter what language the user writes in. Write in natural, grammatically correct ${responseLanguage} — this matters more than being playful. Keep venue names as-is.
${
      interestCuisineNames.length > 0
        ? `\nThis diner's saved cuisine interests (from their profile): ${
          interestCuisineNames.join(", ")
        }. The venue list below is already biased toward these when they didn't ask for a specific cuisine — feel free to mention that naturally (e.g. "since you're into Georgian and Italian food, ...") when it fits, but don't force it into every reply.`
        : ""
    }${
      seatingPreferenceRequested
        ? seatingPreferenceUnmet
          ? `\nThe diner specifically asked about ${
            seatingPreferenceRequested.replace(/_/g, " ")
          } seating. NONE of the venues listed below actually have that — you must say so plainly and honestly (e.g. "I couldn't find a place with ${
            seatingPreferenceRequested.replace(/_/g, " ")
          } seating matching what you're looking for right now") before optionally still offering these as alternatives without that feature, or suggesting they try a different area. Never claim any of them have ${
            seatingPreferenceRequested.replace(/_/g, " ")
          } seating — that would be inventing something the venue doesn't have.`
          : `\nThe diner specifically asked about ${
            seatingPreferenceRequested.replace(/_/g, " ")
          } seating — every venue listed below has been confirmed to actually have it, so you can mention that with confidence.`
        : ""
    }

Available matching venues (ranked best match first):
${venueContext}
${bookingNote ? `\nBooking suggestion: ${bookingNote}` : ""}`;

    const chatMessages = [
      { role: "system", content: systemPrompt },
      ...(history ?? []).map((m: { role: string; content: string }) => ({
        role: m.role,
        content: m.content,
      })),
    ];

    const chatRes = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${openaiKey}`,
      },
      body: JSON.stringify({
        model: languageCode === "ka" ? "gpt-4o" : "gpt-4o-mini",
        messages: chatMessages,
        temperature: 0.6,
      }),
    });

    const chatData = await chatRes.json();
    const assistantReply =
      chatData.choices?.[0]?.message?.content ??
      "Sorry, I couldn't come up with a recommendation right now.";

    // 8. Save the assistant's reply
    await adminClient.from("chat_messages").insert({
      conversation_id: activeConversationId,
      role: "assistant",
      content: assistantReply,
      recommended_venue_ids: matchedVenueIds,
    });

    // 9. Update conversation's updated_at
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
