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

// Cuisines whose venues also serve the dish-style cuisine asked for.
const RELATED_CUISINES: Record<string, string[]> = {
  pizza: ["italian"],
  italian: ["pizza"],
  asian: ["sushi", "fusion"],
  sushi: ["asian"],
  burgers: ["fast_food"],
  fast_food: ["burgers"],
};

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
  title_en: string | null;
  title_ka: string | null;
  description: string | null;
  primary_category: string;
  price_tier: string | null;
  address_line: string | null;
  rating_avg: number | null;
  rating_count: number | null;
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
  similarity: number;
}

interface AvailableSeatRow {
  id: string;
  name: string | null;
  description: string | null;
  seat_type: string[] | null;
  capacity_min: number;
  capacity_max: number;
  floor: string | null;
  status: string;
}

function rowsOrEmpty<T>(rows: T[] | null | undefined): T[] {
  return rows ?? [];
}

const DISH_FILLER_WORDS = new Set([
  "and",
  "the",
  "with",
  "for",
  "some",
  "any",
  "one",
  "two",
  "of",
  "a",
  "an",
]);

// Words that don't count as a food/place preference on their own — "any
// good restaurants?" still needs the ask-what-you-want question.
const GENERIC_PLACE_WORDS = new Set([
  "restaurant",
  "restaurants",
  "place",
  "places",
  "spot",
  "spots",
  "somewhere",
  "food",
  "eat",
  "eating",
  "dinner",
  "lunch",
  "breakfast",
  "meal",
  "good",
  "nice",
  "best",
  "great",
  "tonight",
  "general",
  "any",
  "something",
]);

// How diners say "I don't mind, you pick" (English, Latin-letter and
// script Georgian), matched against their messages and the translation.
const DONT_MIND_PHRASES = [
  "anything",
  "whatever",
  "surprise me",
  "don't mind",
  "dont mind",
  "doesn't matter",
  "doesnt matter",
  "does not matter",
  "no preference",
  "you choose",
  "you pick",
  "you decide",
  "up to you",
  "your choice",
  "any cuisine",
  "any kind",
  "not picky",
  "ar mnishvneloba",
  "ar aqvs mnishvneloba",
  "sul ertia",
  "nebismieri",
  "shen amirchie",
  "shen airchie",
  "rac gind",
  "არ მნიშვნელობა",
  "მნიშვნელობა არ",
  "სულ ერთია",
  "ნებისმიერი",
  "შენ ამირჩიე",
  "შენ აირჩიე",
  "რაც გინდა",
];

// Lower-cased words of a dish name or a wanted item ("Coca-Cola / Fanta"
// -> coca, cola, fanta).
function dishNameWords(text: string): string[] {
  return text.toLowerCase().split(/[\s\-\/(),]+/)
    .map((w) => w.replace(/[^\p{L}\p{N}]/gu, ""))
    .filter(Boolean);
}

// Whether a wanted word and a menu word are the same word. Whole words, not
// substrings — "cheese" must not count as "cheesecake", nor "pepper" as
// "pepperoni" — but with room for spelling/ending differences between the
// model's English and a menu's transliteration ("adjarian" vs "adjaruli",
// "khinkalis" vs "khinkali"): same first 5 letters, lengths within 2.
function dishWordMatches(wanted: string, menuWord: string): boolean {
  if (wanted === menuWord) return true;
  if (wanted.length >= 5 && menuWord.length >= 5) {
    return wanted.slice(0, 5) === menuWord.slice(0, 5) &&
      Math.abs(wanted.length - menuWord.length) <= 2;
  }
  return menuWord.startsWith(wanted) && menuWord.length - wanted.length <= 2;
}

async function embedText(
  text: string,
  openaiKey: string,
  usageLog?: UsageEntry[],
): Promise<number[]> {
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
  recordUsage(usageLog, "embedding", "text-embedding-3-small", data.usage);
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
// Billed tokens per OpenAI chat call in one request, returned with
// debugTimings so cost per message is measured rather than estimated.
type UsageEntry = {
  step: string;
  model: string;
  prompt: number;
  cached: number;
  // Tokens written to the prompt cache — GPT-6 bills these at 1.25x input.
  write: number;
  completion: number;
  reasoning: number;
};
function recordUsage(
  log: UsageEntry[] | undefined,
  step: string,
  model: string,
  usage: OpenAIChatResponse["usage"],
) {
  log?.push({
    step,
    model,
    prompt: usage?.prompt_tokens ?? 0,
    cached: usage?.prompt_tokens_details?.cached_tokens ?? 0,
    write: usage?.prompt_tokens_details?.cache_write_tokens ?? 0,
    completion: usage?.completion_tokens ?? 0,
    reasoning: usage?.completion_tokens_details?.reasoning_tokens ?? 0,
  });
}

async function translateToEnglish(
  text: string,
  openaiKey: string,
  usageLog?: UsageEntry[],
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
            'Hard rule: translate ONLY what the words actually say. Never add, infer, guess, or embellish an action, request, or intent that isn\'t explicitly there: e.g. "give me more restaurants" must stay a request for more restaurants; it must NEVER become "I want to book a table" or name any specific venue, since neither was said. ' +
            'Only treat a word or phrase as the specific proper name of a restaurant/bar/venue (keep it exactly as written, original script, untranslated) when the sentence actually uses it AS a name (e.g. following "at", "book", "reserve", "in" ("...-shi" in Georgian), or similar naming context), not just because it\'s an unfamiliar or unusual-sounding word or phrase on its own. A generic phrase like "more restaurants", "a good place", "another one", "recommend something" is never a venue name, no matter how unfamiliar the individual words look in Latin transliteration. When picking out the name after "book"/"at"/etc., skip generic filler words that aren\'t part of the name itself, like "place"/"seat"/"table"/"spot" (Georgian "ადგილი"/"adgili" = place/seat). The real name is whatever comes after those, e.g. "book a place at Puri Guliani" -> the name is "Puri Guliani", NOT "a place at Puri Guliani" or "Place Puri Guliani". ' +
            "Georgian is often typed fast in informal Latin letters rather than its own script, with inconsistent spelling. Common vocabulary this app's diners use constantly: " +
            '"kaci"/"katsi"/"k\'atsi" (კაცი) = person/people: used for GROUP SIZE, e.g. "4 kacistvis"/"4 katsi vart" = "for 4 people"/"we are 4 people". This is a headcount, never an age: don\'t translate it as "N years old". ' +
            '"damijavshne"/"დამიჯავშნე" = book/reserve for me; "ჯავშანი გავაკეთო"/"javshani gavaketo" = let me make a reservation; "დამიწერე მაგიდა" = book me a table: translate these as plain English "book"/"reserve", but only when the message actually contains one of them, never add a booking verb to a sentence that doesn\'t have one. ' +
            '"sinamdvileshi"/"სინამდვილეში" = "actually"/"in reality" (correcting something just said). ' +
            'Food and drink: never drop or generalize these, they are usually the whole point of the message: "xinkali"/"khinkali"/"ხინკალი" (and forms like "xinkals", "xinklis") = khinkali; "ludi"/"ლუდი" (and "luds", "ludit") = beer; "ghvino"/"ღვინო" = wine; "khachapuri"/"xachapuri"/"ხაჭაპური" = khachapuri; "mwvadi"/"mtsvadi"/"მწვადი" = mtsvadi (barbecue). "mivirtmevt"/"მივირთმევთ" = "we will eat/have" (food or drink) and "davsxdebit"/"დავსხდებით" = "we will sit": so "davsxdebit da mivirtmevt xinkals da luds" = "we will sit and have khinkali and beer". ' +
            'Time of day (never swap these): "shuagame"/"shuagamis"/"shuaghamis"/"shuadamis"/"შუაღამე"/"შუაღამის" = MIDNIGHT ("shuagamis mere"/"შუაღამის მერე"/"shuagamis shemdeg" = "after midnight"), while "shuadghe"/"shuadge"/"shuadgis"/"შუადღე" = noon/midday; "gvian"/"გვიან" = late, "adre"/"ადრე" = early, "dilit"/"დილით" = in the morning, "sagamos"/"საღამოს" = in the evening, "ghame"/"game"/"ღამე" = night. ' +
            'Seating: "fanjara"/"ფანჯარა" = window ("fanjarastan"/"ფანჯარასთან" = "by the window", never "outdoors"); "gare"/"გარეთ", "terasa"/"ტერასა", "ezo"/"ეზო" = outside/terrace/courtyard; "kerdzo otakhi"/"კერძო ოთახი" = private room. ' +
            'People: "gogo"/"gogona"/"გოგო"/"გოგონა" (and "gogonas", "gogos") = a girl: when someone invites a girl to dinner it means a date, so translate it as "a girl (a date)", never as "friends"; "sheyvarebuli"/"შეყვარებული" = boyfriend/girlfriend; "megobrebi"/"მეგობრები" = friends; "vpatizhob"/"ვპატიჟებ" = "I\'m inviting (someone, to treat them)". ' +
            '"ar"/"არ" = "not"/"don\'t" (negation): e.g. "ar minda"/"არ მინდა" = "I don\'t want", "ar minda es" = "I don\'t want this". Never drop this negation or flip it into a positive statement: this is the single most common way a diner rejects something, and losing it silently reverses their meaning. "minda"/"მინდა" = "I want". ' +
            'If a word in the message literally ends in the Georgian locative suffix "-ze"/"-ზე" (on/at/in) or "-shi"/"-ში" (in/at), e.g. "vakeze"/"vake-ze" or "saburtaloze", strip just that suffix and translate the remaining part as "in/at [place]" (e.g. "vake-ze" = "in Vake"), rather than dropping the whole word, since a district/neighborhood mentioned this way must never vanish from the translation. This applies ONLY to a word that actually carries one of these two specific endings: never treat an ordinary word without this ending as a place name just because it looks unfamiliar.',
        },
        { role: "user", content: text },
      ],
      temperature: 0,
    }),
  });
  const data = await res.json();
  recordUsage(usageLog, "translation", "gpt-4o-mini", data.usage);
  return data.choices?.[0]?.message?.content?.trim() ?? text;
}

const GEORGIAN_SCRIPT = /[\u10A0-\u10FF]/g;
const LATIN_SCRIPT = /[A-Za-z]/g;

function replyNeedsLanguageRepair(text: string, language: string): boolean {
  const georgian = text.match(GEORGIAN_SCRIPT)?.length ?? 0;
  const latin = text.match(LATIN_SCRIPT)?.length ?? 0;
  return language === "English"
    ? georgian > latin
    : georgian < 8 && latin > georgian * 2;
}

async function rewriteReplyLanguage(
  text: string,
  language: string,
  openaiKey: string,
  usageLog?: UsageEntry[],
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
            `Rewrite the assistant reply in natural ${language}. Preserve every fact, venue name, number, price, time, and the exact token §NEXTVENUE§. Do not add or remove information. Keep venue names exactly as written even when their script differs from the target language. Output only the rewritten reply.`,
        },
        { role: "user", content: text },
      ],
      temperature: 0,
    }),
  });
  const data = await res.json();
  recordUsage(usageLog, "language_repair", "gpt-4o-mini", data.usage);
  return data.choices?.[0]?.message?.content?.trim() ?? text;
}

async function generateConversationTitle(
  message: string,
  openaiKey: string,
  responseLanguage: string,
  usageLog?: UsageEntry[],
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
  recordUsage(usageLog, "title", "gpt-4o-mini", data.usage);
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
  usageLog?: UsageEntry[],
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
            'If the text is Georgian written in Latin letters (informal transliteration, e.g. "vake restorani"), rewrite it in actual Georgian script (ქართული დამწერლობა): same words, same order, same meaning, just the correct alphabet. Leave anything already in Georgian script, or genuinely a different language, unchanged. Output only the rewritten text, nothing else: no translation, no explanation.',
        },
        { role: "user", content: text },
      ],
      temperature: 0,
    }),
  });
  const data = await res.json();
  recordUsage(usageLog, "transliteration", "gpt-4o-mini", data.usage);
  return data.choices?.[0]?.message?.content?.trim() ?? text;
}

// gpt-6-luna occasionally drops Armenian (or Cyrillic) words into a
// Georgian reply — from a single word or full stop ("կան", "։") up to most
// of a closing sentence — and tends to repeat the slip on a plain retry.
// gpt-4o-mini never did in testing, so it rewrites just the affected
// SENTENCES into Georgian (smaller, easier to get right than the whole
// reply, and each checked on its own). A sentence that still isn't clean
// afterwards is dropped rather than shown garbled; venue paragraphs are
// never merged or emptied.
async function repairGeorgianScript(
  text: string,
  openaiKey: string,
  usageLog?: UsageEntry[],
): Promise<string> {
  // The Armenian full stop is always just a period.
  const cleaned = text.replaceAll("։", ".");
  if (!FOREIGN_SCRIPT.test(cleaned)) return cleaned;

  // Split into venue sections, then sentences (keeping the whitespace
  // between them), and collect the sentences that need fixing.
  const sections = cleaned.split(VENUE_SPLIT_MARKER).map((section) =>
    section.split(/(?<=[.!?])(\s+)/)
  );
  const badRefs: { section: number; part: number }[] = [];
  sections.forEach((parts, si) =>
    parts.forEach((part, pi) => {
      if (pi % 2 === 0 && FOREIGN_SCRIPT.test(part)) {
        badRefs.push({ section: si, part: pi });
      }
    })
  );

  let rewritten: string[] = [];
  try {
    const res = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${openaiKey}`,
      },
      body: JSON.stringify({
        model: "gpt-4o-mini",
        response_format: { type: "json_object" },
        messages: [
          {
            role: "system",
            content:
              'Each sentence below is Georgian but accidentally contains words written in Armenian or Cyrillic letters. Rewrite each sentence entirely in correct Georgian script (ქართული დამწერლობა): replace every Armenian/Cyrillic word with the Georgian word the sentence means, and keep everything else as it is: numbers, prices, "**", venue names in Latin letters. Return JSON {"sentences": [...]} with exactly one rewritten sentence per input sentence, in the same order.',
          },
          {
            role: "user",
            content: JSON.stringify({
              sentences: badRefs.map((r) => sections[r.section][r.part]),
            }),
          },
        ],
        temperature: 0,
      }),
    });
    const data = await res.json();
    recordUsage(usageLog, "script repair", "gpt-4o-mini", data.usage);
    const parsed = JSON.parse(data.choices?.[0]?.message?.content ?? "{}");
    rewritten = Array.isArray(parsed.sentences) ? parsed.sentences : [];
  } catch (err) {
    console.error(`georgian script repair failed: ${String(err)}`);
  }

  let fixedCount = 0;
  let droppedCount = 0;
  badRefs.forEach((ref, i) => {
    const original = sections[ref.section][ref.part];
    const candidate = typeof rewritten[i] === "string"
      ? rewritten[i].trim()
      : "";
    const usable = candidate !== "" && !FOREIGN_SCRIPT.test(candidate) &&
      candidate.length >= original.trim().length * 0.5 &&
      candidate.length <= original.trim().length * 1.8;
    if (usable) {
      sections[ref.section][ref.part] = candidate;
      fixedCount++;
    } else {
      sections[ref.section][ref.part] = "";
      droppedCount++;
    }
  });

  const rebuilt = sections.map((parts, si) => {
    const joined = parts.join("").replace(/\s{3,}/g, "\n\n")
      .replace(/[ \t]{2,}/g, " ").trim();
    // Never leave a venue paragraph empty: fall back to the original
    // section with the foreign letters stripped out.
    return joined !== ""
      ? joined
      : cleaned.split(VENUE_SPLIT_MARKER)[si].replace(
        new RegExp(`${FOREIGN_SCRIPT.source}+`, "g"),
        "",
      ).trim();
  });
  console.log(
    `georgian script repair: ${fixedCount} sentence(s) fixed, ${droppedCount} dropped`,
  );
  return rebuilt.join(`\n\n${VENUE_SPLIT_MARKER}\n\n`);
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
  // Cuisines the diner wants to AVOID ("something different from my
  // usual", "anything but Georgian") — venues tagged with any of them are
  // filtered out of the results, not just ranked lower.
  excludeCuisines?: string[];
  district?: string;
  dishKeywords?: string[];
  seatingPreference?: string;
  occasion?: string;
  maxResults?: number;
  // Set when the diner wants to go at a specific time today ("HH:MM" or
  // "now") — e.g. "other places with a TV table free at 20:00". Each result
  // is then checked for a free table at that time and ranked by it.
  time?: string;
  partySize?: number;
  // Only venues OPEN at this time: "now" or "HH:MM" Georgia time — for
  // "still open?", "after midnight", "open early", not for booking a table.
  openAt?: string;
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
  // For the venue cards in the app; the model already gets the rating in
  // `summary`, so these stay hidden from it like every other "_" key.
  _ratingAvg: number;
  _ratingCount: number;
  // The venue's English / Georgian names, for the app's card to show the
  // one matching the diner's language (`title` is the fallback name).
  _titleEn: string | null;
  _titleKa: string | null;
  // For the price check on the reply; stripped before the model sees it
  // (every key starting with "_" is).
  _menuPrices?: number[];
}

interface SearchVenuesResult {
  venues: VenueResult[];
  seatingPreferenceRequested: string | null;
  seatingPreferenceUnmet: boolean;
  // The openAt time asked for, and true when none of the matches is open
  // then (the list is kept, and the reply must say so).
  openAtRequested?: string;
  openAtUnmet?: boolean;
  // Every venue matching this search was already shown earlier in the
  // conversation — `venues` is empty rather than repeating them.
  allMatchesAlreadyShown?: boolean;
  // No unseen venue was a close match, so `venues` holds looser matches.
  weakerMatchesOnly?: boolean;
  // Test-only ranking snapshot; never sent to the model or the app.
  _debugDropped?: string[];
  _debugRanking?: {
    venueId: string;
    semantic: number;
    coverage: number;
    finalScore: number;
    shown: boolean;
  }[];
}

type VerifiedFeedback = Map<
  string,
  { ratingSum: number; ratingCount: number; aiSum: number; aiCount: number }
>;

// Hidden post-booking feedback per venue — only exists because someone
// actually completed a booking there, so it's a stronger signal than the
// public rating. Used both to re-rank search results and to describe them.
async function loadVerifiedFeedback(
  venueIds: string[],
  adminClient: AdminClient,
): Promise<VerifiedFeedback> {
  const { data: hiddenFeedback } = await adminClient
    .from("ratings")
    .select("venue_id, rating, ai_suggestion_rating")
    .in("venue_id", venueIds)
    .eq("is_hidden", true);
  const feedbackByVenue: VerifiedFeedback = new Map();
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
  return feedbackByVenue;
}

// Every venue already recommended (shown as a card) earlier in this
// conversation.
async function loadShownVenueIds(
  conversationId: string,
  adminClient: AdminClient,
): Promise<Set<string>> {
  const { data: shownMsgs } = await adminClient
    .from("chat_messages")
    .select("recommended_venue_ids")
    .eq("conversation_id", conversationId)
    .eq("role", "assistant");
  const ids = new Set<string>();
  for (const message of rowsOrEmpty<RecommendedVenueMessageRow>(shownMsgs)) {
    for (const id of message.recommended_venue_ids ?? []) ids.add(id);
  }
  return ids;
}

// Builds the grounded per-venue summary (story, atmosphere, seating,
// verified feedback, full menu with prices) the model is allowed to talk
// about — shared by search_venues and get_venue_details, so a follow-up
// sees exactly the same facts the original recommendation did.
// Opening hours for the AI: each venue's weekly hours plus whether it's open
// right now, in Tbilisi time — so "open early?", "still open?", "late
// night?" get real answers instead of "I don't have the hours".
// venue_hours.day_of_week follows Postgres dow (0 = Sunday); a close time at
// or before the open time means the venue closes after midnight (same rule
// as get_venue_open_status and the booking window).
interface WeeklyHoursRow {
  venue_id: string;
  day_of_week: number;
  open_time: string | null;
  close_time: string | null;
  is_closed: boolean | null;
}
interface ClosedDateRow {
  venue_id: string;
  closed_date: string;
}
const DAY_NAMES = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
const hhmm = (t: string) => t.slice(0, 5);

function summarizeHours(
  rows: WeeklyHoursRow[],
  closedDates: string[],
  nowMs: number,
): string {
  if (rows.length === 0) {
    return " Opening hours: not listed (say you don't know them; never guess).";
  }
  const byDay = new Map(rows.map((r) => [r.day_of_week, r]));
  const isOpenDay = (r?: WeeklyHoursRow) =>
    !!r && !r.is_closed && !!r.open_time && !!r.close_time;
  const overnight = (r: WeeklyHoursRow) =>
    minutesOfClock(r.close_time!) <= minutesOfClock(r.open_time!);
  const label = (r?: WeeklyHoursRow) =>
    !isOpenDay(r)
      ? "closed"
      : `${hhmm(r!.open_time!)}–${hhmm(r!.close_time!)}${
        overnight(r!) ? " (past midnight)" : ""
      }`;

  // Monday-first week, consecutive days with the same hours grouped.
  const order = [1, 2, 3, 4, 5, 6, 0];
  const groups: { from: number; to: number; text: string }[] = [];
  for (const d of order) {
    const text = label(byDay.get(d));
    const last = groups[groups.length - 1];
    if (last && last.text === text) last.to = d;
    else groups.push({ from: d, to: d, text });
  }
  const weekly = groups.map((g) =>
    `${DAY_NAMES[g.from]}${
      g.from !== g.to ? `–${DAY_NAMES[g.to]}` : ""
    } ${g.text}`
  ).join(", ");

  // Right now, in Tbilisi time.
  const wall = new Date(nowMs + TBILISI_OFFSET_MS);
  const today = wall.getUTCDay();
  const yesterday = (today + 6) % 7;
  const nowMin = wall.getUTCHours() * 60 + wall.getUTCMinutes();
  const todayDate = wall.toISOString().slice(0, 10);
  const nowLabel = `${DAY_NAMES[today]} ${
    String(wall.getUTCHours()).padStart(2, "0")
  }:${String(wall.getUTCMinutes()).padStart(2, "0")}`;
  const t = byDay.get(today);
  const y = byDay.get(yesterday);
  let status: string;
  if (
    isOpenDay(y) && overnight(y!) && nowMin < minutesOfClock(y!.close_time!)
  ) {
    status = `open (since last night) until ${hhmm(y!.close_time!)}`;
  } else if (closedDates.includes(todayDate)) {
    status = "closed today (special closure)";
  } else if (!isOpenDay(t)) {
    status = "closed today";
  } else {
    const open = minutesOfClock(t!.open_time!);
    const close = minutesOfClock(t!.close_time!);
    if (nowMin < open) {
      status = `closed now, opens today at ${hhmm(t!.open_time!)}`;
    } else if (overnight(t!) || nowMin < close) {
      status = `open now until ${hhmm(t!.close_time!)}${
        overnight(t!) ? " (after midnight)" : ""
      }`;
    } else status = "closed for the rest of today";
  }
  const upcoming = closedDates.filter((d) => d > todayDate).sort();
  const closures = upcoming.length > 0
    ? ` Special closures coming up: ${upcoming.join(", ")}.`
    : "";
  return ` Opening hours (Tbilisi time): ${weekly}. Right now (${nowLabel}): ${status}.${closures}`;
}

// Whether a venue is open at the diner's asked-for time: "now", or "HH:MM"
// Georgia time. An early-morning time already past today ("01:00" asked at
// 22:00) means tonight after midnight. Counts the previous day's
// past-midnight session. No hours listed = unknown, treated as not open.
function isOpenAt(
  rows: WeeklyHoursRow[],
  openAt: string,
  nowMs: number,
): boolean {
  if (rows.length === 0) return false;
  const wall = new Date(nowMs + TBILISI_OFFSET_MS);
  const nowMin = wall.getUTCHours() * 60 + wall.getUTCMinutes();
  let day = wall.getUTCDay();
  let minute = nowMin;
  if (openAt !== "now") {
    const m = /^(\d{1,2}):(\d{2})$/.exec(openAt.trim());
    if (!m) return true;
    minute = Number(m[1]) * 60 + Number(m[2]);
    if (minute < nowMin && minute < 6 * 60) day = (day + 1) % 7;
  }
  const byDay = new Map(rows.map((r) => [r.day_of_week, r]));
  const covers = (r: WeeklyHoursRow | undefined, fromPreviousDay: boolean) => {
    if (!r || r.is_closed || !r.open_time || !r.close_time) return false;
    const open = minutesOfClock(r.open_time);
    const close = minutesOfClock(r.close_time);
    const overnight = close <= open;
    if (fromPreviousDay) return overnight && minute < close;
    return overnight ? minute >= open : minute >= open && minute < close;
  };
  return covers(byDay.get(day), false) ||
    covers(byDay.get((day + 6) % 7), true);
}

async function describeVenues(
  venueIds: string[],
  adminClient: AdminClient,
  feedbackByVenue: VerifiedFeedback,
): Promise<VenueResult[]> {
  // Pull full details to actually describe each venue — the model only
  // ever gets to talk about what's in this summary string, nothing else.
  // The lookups are independent, so they run at once.
  const nowMs = Date.now();
  const todayTbilisi = new Date(nowMs + TBILISI_OFFSET_MS).toISOString()
    .slice(0, 10);
  const weekAheadTbilisi = new Date(
    nowMs + TBILISI_OFFSET_MS + 7 * 24 * 60 * 60_000,
  ).toISOString().slice(0, 10);
  const [
    { data: venues },
    { data: seatRows },
    { data: dishRows },
    { data: mediaRows },
    { data: coordRows },
    { data: hoursRows },
    { data: closedRows },
  ] = await Promise.all([
    adminClient
      .from("venues")
      .select(
        "id, title, title_en, title_ka, description, primary_category, price_tier, address_line, rating_avg, rating_count, story, atmosphere_description, specialization_text, avg_wait_time_minutes",
      )
      .in("id", venueIds)
      .eq("is_active", true),
    adminClient
      .from("seats")
      .select("venue_id, seat_type, capacity_min, capacity_max, status")
      .in("venue_id", venueIds)
      .eq("is_bookable", true),
    adminClient
      .from("venue_dishes")
      .select("venue_id, name, price, sort_order")
      .in("venue_id", venueIds)
      .order("sort_order"),
    adminClient
      .from("media")
      .select("venue_id, storage_path")
      .in("venue_id", venueIds)
      .eq("is_cover", true),
    adminClient.rpc("get_venues_coordinates_batch", {
      p_venue_ids: venueIds,
    }),
    adminClient
      .from("venue_hours")
      .select("venue_id, day_of_week, open_time, close_time, is_closed")
      .in("venue_id", venueIds),
    adminClient
      .from("venue_closed_dates")
      .select("venue_id, closed_date")
      .in("venue_id", venueIds)
      .gte("closed_date", todayTbilisi)
      .lte("closed_date", weekAheadTbilisi),
  ]);
  const weeklyHours = rowsOrEmpty<WeeklyHoursRow>(hoursRows);
  const closedDates = rowsOrEmpty<ClosedDateRow>(closedRows);
  const venueRows = rowsOrEmpty<VenueDetailsRow>(venues);
  const venuesById = new Map<string, VenueDetailsRow>(
    venueRows.map((venue) => [venue.id, venue]),
  );
  const orderedVenues = venueIds
    .map((id) => venuesById.get(id))
    .filter((v): v is NonNullable<typeof v> => v != null);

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
    // Diners may know a venue by either name, so the model gets both.
    const otherName = [v.title_en, v.title_ka].find((name) =>
      name && name !== v.title
    );
    const summary = `${v.title}${
      otherName ? ` (also called ${otherName})` : ""
    } (${v.primary_category}, ${
      v.price_tier ?? "price not specified"
    }): ${v.story ?? v.description ?? ""} ${v.atmosphere_description ?? ""}${
      v.specialization_text ? ` Specializes in: ${v.specialization_text}.` : ""
    } Rating: ${v.rating_avg ?? "no ratings yet"}. Address: ${
      v.address_line ?? "not specified"
    }.${
      v.avg_wait_time_minutes != null
        ? ` Typical wait: ${v.avg_wait_time_minutes} min.`
        : ""
    }${
      summarizeHours(
        weeklyHours.filter((h) => h.venue_id === v.id),
        closedDates.filter((c) => c.venue_id === v.id).map((c) =>
          c.closed_date
        ),
        nowMs,
      )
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
      _ratingAvg: Number(v.rating_avg ?? 0),
      _ratingCount: v.rating_count ?? 0,
      _titleEn: v.title_en,
      _titleKa: v.title_ka,
      _menuPrices: dishes
        .filter((dish) => dish.venue_id === v.id && dish.price != null)
        .map((dish) => Number(dish.price)),
    };
  });

  return venuesOut;
}

// Last step of a search: a quick check that each shortlisted venue actually
// fits what the diner asked for. Ranking scores can't tell a cocktail bar
// from a seafood restaurant when both score about the same, and a third
// pick padded in from further down the list was often unrelated to the
// request. gpt-4o-mini reads each venue's short profile (not the menu) and
// the request, and says which ones to keep. A venue whose menu has
// everything asked for is always kept, at least one venue always remains,
// and any failure keeps the list unchanged — this can only remove venues.
// Titles the last relevance check removed — surfaced only in debug output.
let lastRelevanceDrops: string[] = [];
async function dropUnrelatedVenues(
  request: string,
  venues: VenueResult[],
  openaiKey: string,
  usageLog?: UsageEntry[],
  alwaysKeep: Set<string> = new Set(),
): Promise<VenueResult[]> {
  lastRelevanceDrops = [];
  if (venues.length < 2) return venues;
  // Each venue's "Items the diner asked for…" line, split into items. An
  // item that NO venue's menu lists by name (cocktails at bars, which menus
  // don't itemize) says nothing about fit, so it's left out. Otherwise
  // "cocktails: NOT on the menu" at every bar got real bars dropped.
  const itemLines = venues.map((v) =>
    (v.summary.match(/checked against this menu: ([^]*)\.$/)?.[1] ?? "")
      .split("; ").filter(Boolean)
  );
  const itemName = (line: string) => line.split(": ")[0];
  const listedSomewhere = new Set(
    itemLines.flat().filter((line) => line.endsWith(": on the menu")).map(
      itemName,
    ),
  );
  const profiles = venues.map((v, i) => {
    const [beforeMenu] = v.summary.split(" Menu: ");
    const informative = itemLines[i].filter((line) =>
      listedSomewhere.has(itemName(line))
    );
    return {
      n: i + 1,
      profile: beforeMenu.slice(0, 420),
      ...(informative.length > 0
        ? { requestedItems: informative.join("; ").slice(0, 300) }
        : {}),
    };
  });
  try {
    const res = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${openaiKey}`,
      },
      body: JSON.stringify({
        model: "gpt-4o-mini",
        response_format: { type: "json_object" },
        temperature: 0,
        messages: [
          {
            role: "system",
            content:
              'You check restaurant recommendations before a diner sees them. Given what the diner asked for and numbered venue profiles, decide which venues fit the request. Judge ONLY whether the place serves the kind of food, drink or experience asked for: IGNORE group size, table capacity, price level, vibe/atmosphere and location (those are handled elsewhere; a BBQ grill is right for "BBQ for a birthday of 8" even if its tables seat 4). Rules: (1) If requestedItems shows EVERY item the diner asked for is on the menu as a normal part of what the place serves, KEEP it (a Georgian grill with khinkali and beer, an Indian restaurant with tom yum on its menu), but a one-off twist at an unrelated kind of place (a hummus bar\'s vegan khinkali, a fusion "khinkali carbonara") doesn\'t count as having it. (2) Otherwise drop a venue only when it clearly does not fit: it is the wrong kind of place for the request AND lacks what was asked for, e.g. a hummus bar for a burger craving, a seafood restaurant for a cocktail bar, a coffee café for sushi, an Asian fusion restaurant for a steakhouse, a placeholder-looking venue with no real description. (3) Keep venues whose kind clearly fits even if an item isn\'t listed by name or described in those exact words (any bar or rooftop/lounge bar for cocktails, a trattoria for pizza, a Georgian restaurant for khinkali, a grill or mtsvadi place for BBQ, an Italian steakhouse or a Josper grill for a steakhouse). When unsure, keep: dropping a fitting venue is worse than keeping a borderline one. Return JSON {"keep": [numbers]}.',
          },
          {
            role: "user",
            content: JSON.stringify({ request, venues: profiles }),
          },
        ],
      }),
    });
    const data = await res.json();
    recordUsage(usageLog, "relevance check", "gpt-4o-mini", data.usage);
    const keep: unknown = JSON.parse(
      data.choices?.[0]?.message?.content ?? "{}",
    ).keep;
    if (!Array.isArray(keep)) return venues;
    const filtered = venues.filter((v, i) =>
      keep.includes(i + 1) || alwaysKeep.has(v.id)
    );
    // Never return an empty list: if everything was dropped, the top-ranked
    // venue stays (the reply then says honestly how well it fits).
    const kept = filtered.length > 0 ? filtered : venues.slice(0, 1);
    lastRelevanceDrops = venues.filter((v) => !kept.includes(v)).map((v) =>
      v.title
    );
    if (kept.length < venues.length) {
      console.log(
        `relevance check dropped: ${
          venues.filter((v) => !kept.includes(v)).map((v) => v.title).join(
            ", ",
          )
        }`,
      );
    }
    return kept;
  } catch (err) {
    console.error(`relevance check failed: ${String(err)}`);
    return venues;
  }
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
    usageLog?: UsageEntry[];
  },
): Promise<SearchVenuesResult> {
  const { adminClient, openaiKey, conversationId, interestCuisineNames } = ctx;

  const cuisine = args.cuisine && VALID_CUISINES.includes(args.cuisine)
    ? args.cuisine
    : null;
  // A cuisine that's both asked for and excluded is a contradiction from
  // the model — the positive request wins.
  const excludedCuisines = new Set(
    (Array.isArray(args.excludeCuisines) ? args.excludeCuisines : [])
      .filter((c) => VALID_CUISINES.includes(c) && c !== cuisine),
  );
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
  // ...and never when the diner is deliberately steering AWAY from their
  // usual taste: hinting "usual favorite: georgian" into the embedding of
  // a "something different" search pulled Georgian venues straight back
  // to the top.
  if (
    contextHints.length === 0 &&
    excludedCuisines.size === 0 &&
    interestCuisineNames.length > 0
  ) {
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

  // Everything below that doesn't depend on another step starts at once:
  // the embedding call, the district lookup, the menu-name match, and the
  // "already shown in this conversation" lookup used much further down.
  // Each wanted item keeps its own significant words, so a venue can be
  // scored on HOW MANY of the wanted items its menu has, not just "any".
  // Short words are kept ("red" in "red wine" matters — dropping it made
  // any wine count); only filler words are skipped. See dishWordMatches for
  // how a wanted word is compared with a menu word.
  const wantedItems = dishKeywords
    .map((keyword) => ({
      keyword,
      words: dishNameWords(keyword).filter((w) =>
        w.length >= 3 && !DISH_FILLER_WORDS.has(w)
      ),
    }))
    .filter((item) => item.words.length > 0);
  // The database pre-filter only needs to be loose enough to fetch every
  // possible match (first 5 letters); the exact word check happens below.
  const dishOrClause = [
    ...new Set(
      wantedItems.flatMap((item) => item.words.map((w) => w.slice(0, 5))),
    ),
  ].map((w) => `name.ilike.%${w}%`).join(",");
  const shownIdsPromise = loadShownVenueIds(conversationId, adminClient);
  const [queryEmbedding, districtId, dishMatchResult] = await Promise.all([
    embedText(embeddingInput, openaiKey, ctx.usageLog),
    args.district
      ? resolveDistrictId(args.district, adminClient)
      : Promise.resolve(null),
    dishOrClause
      ? adminClient.from("venue_dishes").select("venue_id, name").or(
        dishOrClause,
      )
      : Promise.resolve({ data: [] as { venue_id: string; name: string }[] }),
  ]);

  // Excluding cuisines can remove most of a small candidate set (the top
  // 20 for a vague query may all be Georgian), so fetch more to filter.
  const candidateCount = isBroad || excludedCuisines.size > 0 ? 40 : 20;
  // A dish-style cuisine is also served by its parent cuisine's venues
  // (pizza at Italian places, burgers at fast-food spots) — tagged only
  // "italian", Little Roma was invisible to a "pizza in Vake" search, which
  // then showed a placeholder venue alone. Each related cuisine is searched
  // and the results merged, keeping each venue's best similarity.
  const cuisinesToSearch: (string | null)[] = cuisine
    ? [cuisine, ...(RELATED_CUISINES[cuisine] ?? [])]
    : [null];
  const semanticResults = await Promise.all(
    cuisinesToSearch.map((c) =>
      adminClient.rpc("search_venues_semantic", {
        query_embedding: queryEmbedding,
        p_cuisine: c,
        p_district_id: districtId,
        match_count: candidateCount,
      })
    ),
  );
  const bestByVenue = new Map<string, SemanticVenueMatchRow>();
  for (const { data } of semanticResults) {
    for (const row of rowsOrEmpty<SemanticVenueMatchRow>(data)) {
      const prev = bestByVenue.get(row.venue_id);
      if (!prev || row.similarity > prev.similarity) {
        bestByVenue.set(row.venue_id, { ...row });
      }
    }
  }
  const candidates = [...bestByVenue.values()];
  const semanticById = new Map<string, number>(
    candidates.map((c) => [c.venue_id, c.similarity]),
  );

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
  //
  // Scored by coverage: a menu with ALL the wanted items (khinkali AND
  // beer) outranks one with only some, and one with none gets no boost at
  // all — so with the quality margin below, a venue lacking everything
  // asked for can't slip in ahead of ones that actually have it.
  //
  // An item only counts as ON the menu when a dish name contains ALL its
  // significant words ("grilled trout" needs both). A dish sharing just
  // some words ("Grilled Octopus", "Spaghetti Carbonara" for "pasta
  // carbonara") is only a similar dish: worth a small boost, but never
  // reported as the item itself — otherwise "grilled" alone made a menu
  // with no trout read as having grilled trout.
  const itemMatchesByVenue = new Map<
    string,
    Map<string, { exact: boolean; similar: string[] }>
  >();
  for (
    const row of rowsOrEmpty<{ venue_id: string; name: string }>(
      dishMatchResult.data,
    )
  ) {
    const menuWords = dishNameWords(row.name);
    for (const item of wantedItems) {
      const hits = item.words.filter((w) =>
        menuWords.some((m) => dishWordMatches(w, m))
      ).length;
      if (hits === 0) continue;
      const byItem = itemMatchesByVenue.get(row.venue_id) ?? new Map();
      const entry = byItem.get(item.keyword) ?? { exact: false, similar: [] };
      if (hits === item.words.length) entry.exact = true;
      else if (entry.similar.length < 3) entry.similar.push(row.name);
      byItem.set(item.keyword, entry);
      itemMatchesByVenue.set(row.venue_id, byItem);
    }
  }
  const SIMILAR_DISH_WEIGHT = 0.3;
  const itemCoverage = (venueId: string) => {
    if (wantedItems.length === 0) return 0;
    const byItem = itemMatchesByVenue.get(venueId);
    let score = 0;
    for (const item of wantedItems) {
      const entry = byItem?.get(item.keyword);
      if (entry?.exact) score += 1;
      else if (entry) score += SIMILAR_DISH_WEIGHT;
    }
    return score / wantedItems.length;
  };
  //
  // Having the dishes is a BONUS on top of how well the venue fits the
  // request as a whole, not a replacement for it: flattening every venue
  // with the dish to the same top score made a hummus bar with one vegan
  // burger tie with a burger restaurant. A venue that only turned up via
  // its menu (not among the semantic matches at all) starts just below the
  // weakest real match, and isn't pulled in when a cuisine was asked for.
  const DISH_BONUS = 0.35;
  const semanticFloor = candidates.length > 0
    ? Math.min(...candidates.map((c) => c.similarity)) - 0.05
    : 0.3;
  if (wantedItems.length > 0) {
    for (const c of candidates) {
      c.similarity += DISH_BONUS * itemCoverage(c.venue_id);
    }

    const alreadyIn = new Set(candidates.map((c) => c.venue_id));
    // With a cuisine set, a venue outside it is only pulled in if its menu
    // has EVERYTHING asked for ("mtsvadi and tkemali" asked as Georgian
    // still finds the grill/BBQ places that have both); the relevance
    // check then weeds out one-off menu items at unrelated kinds of place.
    const newIds = [...itemMatchesByVenue.keys()].filter((id) =>
      !alreadyIn.has(id) && (!cuisine || itemCoverage(id) === 1)
    );
    if (newIds.length > 0) {
      let eligible = adminClient
        .from("venues")
        .select("id")
        .in("id", newIds)
        .eq("is_active", true);
      if (districtId) eligible = eligible.eq("district_id", districtId);
      const { data: eligibleRows } = await eligible;
      for (const v of rowsOrEmpty<VenueIdRow>(eligibleRows)) {
        candidates.push({
          venue_id: v.id,
          similarity: semanticFloor + DISH_BONUS * itemCoverage(v.id),
        });
      }
    }
  }

  // Hard filter, not a ranking nudge: embeddings can't express "not
  // Georgian" (the word itself pulls Georgian venues closer), so any
  // venue tagged with an excluded cuisine is dropped outright.
  if (excludedCuisines.size > 0 && candidates.length > 0) {
    const { data: cuisineRows } = await adminClient
      .from("venue_cuisines")
      .select("venue_id, cuisines(name)")
      .in("venue_id", candidates.map((c) => c.venue_id));
    // The embedded cuisine comes back as one object (many-to-one), but the
    // generated types call it an array — accept either.
    const excludedVenueIds = new Set(
      rowsOrEmpty<{
        venue_id: string;
        cuisines: { name: string } | { name: string }[] | null;
      }>(cuisineRows)
        .filter((r) =>
          [r.cuisines ?? []].flat().some((c) => excludedCuisines.has(c.name))
        )
        .map((r) => r.venue_id),
    );
    for (let i = candidates.length - 1; i >= 0; i--) {
      if (excludedVenueIds.has(candidates[i].venue_id)) {
        candidates.splice(i, 1);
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
  const feedbackByVenue = await loadVerifiedFeedback(
    candidateIds,
    adminClient,
  );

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

  // "Where can I still eat after midnight?" — keep only venues open then.
  // If none of the matches is, the list is kept and the reply says so,
  // rather than presenting closed places as open.
  const openAtRequested = typeof args.openAt === "string" && args.openAt.trim()
    ? args.openAt.trim().toLowerCase()
    : null;
  let openAtUnmet = false;
  if (openAtRequested) {
    const { data: hoursRows } = await adminClient
      .from("venue_hours")
      .select("venue_id, day_of_week, open_time, close_time, is_closed")
      .in("venue_id", finalRanked.map((r) => r.venueId));
    const hours = rowsOrEmpty<WeeklyHoursRow>(hoursRows);
    const nowMs = Date.now();
    const openThen = finalRanked.filter((r) =>
      isOpenAt(
        hours.filter((h) => h.venue_id === r.venueId),
        openAtRequested,
        nowMs,
      )
    );
    if (openThen.length > 0) finalRanked = openThen;
    else openAtUnmet = true;
  }

  // Never pad the list out with venues that are clearly weaker matches
  // than the best one found, just to hit a round number. Wider margin for
  // a broad/catalog-style question, which is explicitly asking for the
  // fuller picture rather than a tight, focused pick.
  // Wider than it would need to be on its own: the relevance check after
  // this removes unrelated picks, and a strict margin was cutting real
  // matches (Little Roma and Piano for "pizza in Vake") whenever one venue
  // scored unusually high.
  const qualityMargin = isBroad ? 0.3 : 0.2;
  const topScore = finalRanked[0]?.finalScore ?? 0;
  const qualityFiltered = finalRanked.filter(
    (r, i) => i === 0 || r.finalScore >= topScore - qualityMargin,
  );

  // Never resurface a venue already shown earlier in THIS conversation —
  // whether the diner explicitly rejected it or just kept refining,
  // repeating something already seen and moved past reads as not having
  // listened. If no unseen venue is a close match, looser unseen matches
  // are offered instead (flagged, so the reply can say they're a looser
  // fit); if every match has been shown, nothing is returned and the reply
  // says so — re-showing the same venues after "show me something else"
  // reads as not having listened at all.
  const alreadyShownIds = await shownIdsPromise;
  const notShownBefore = qualityFiltered.filter((r) =>
    !alreadyShownIds.has(r.venueId)
  );
  // The looser fallback is still bounded: only venues within the broad
  // margin of the best match, and at most 3 — "show me something else"
  // wants a couple of honest alternatives, not every leftover candidate
  // (a gaming café in an Italian-dinner thread, say).
  const LOOSER_MARGIN = 0.25;
  const LOOSER_MAX = 3;
  const looserNotShown = finalRanked.filter((r) =>
    !alreadyShownIds.has(r.venueId) &&
    r.finalScore >= topScore - LOOSER_MARGIN
  );
  const weakerMatchesOnly = notShownBefore.length === 0 &&
    looserNotShown.length > 0;
  // A pool of up to three times the wanted count goes to the relevance
  // check, so when it removes unrelated picks the next genuine matches (not
  // fillers) take their place — for "cocktail bar" the real bars can rank
  // below several wine places.
  // The app's Randomizer asks for exactly one venue. Always taking the top
  // match made it anything but random (the same prompt returned the same
  // place every time), so a single client-requested pick draws from a
  // wider pool of genuine matches instead — see the draw further down.
  const singleRandomPick = ctx.clientRequestedMaxResults === 1;
  const poolSize = singleRandomPick ? 6 : Math.min(finalCount * 3, 10);
  const matchedVenueIds =
    (notShownBefore.length > 0
      ? notShownBefore.slice(0, poolSize)
      : looserNotShown.slice(0, Math.min(poolSize, LOOSER_MAX)))
      .map((r) => r.venueId);
  if (matchedVenueIds.length === 0) {
    return {
      venues: [],
      seatingPreferenceRequested,
      seatingPreferenceUnmet,
      ...(openAtRequested ? { openAtRequested, openAtUnmet } : {}),
      allMatchesAlreadyShown: alreadyShownIds.size > 0,
    };
  }

  const described = await describeVenues(
    matchedVenueIds,
    adminClient,
    feedbackByVenue,
  );
  const venuesOut = wantedItems.length > 0
    ? described.map((v) => {
      const byItem = itemMatchesByVenue.get(v.id);
      return {
        ...v,
        summary:
          `${v.summary} Items the diner asked for, checked against this menu: ${
            wantedItems.map((item) => {
              const entry = byItem?.get(item.keyword);
              if (entry?.exact) return `${item.keyword}: on the menu`;
              if (entry) {
                return `${item.keyword}: NOT on the menu by that name (only similar: ${
                  entry.similar.join(", ")
                })`;
              }
              return `${item.keyword}: NOT on the menu`;
            }).join("; ")
          }.`,
      };
    })
    : described;
  // Venues whose menu has every item asked for can't be removed — if they
  // were also genuine search matches. One that only turned up because a
  // dish name matched (a hummus bar's "Vegan Khinkali") is left to the
  // relevance check like any other.
  const hasEverything = new Set(
    venuesOut.filter((v) =>
      semanticById.has(v.id) &&
      wantedItems.length > 0 &&
      wantedItems.every((item) =>
        itemMatchesByVenue.get(v.id)?.get(item.keyword)?.exact
      )
    ).map((v) => v.id),
  );
  let keptVenues = await dropUnrelatedVenues(
    args.query,
    venuesOut,
    openaiKey,
    ctx.usageLog,
    hasEverything,
  );
  // "Places with a free table at 20:00": check each kept venue's real
  // availability at that time (same rules as a booking check), list the
  // ones with a free table first, and say so in each venue's summary.
  if (args.time) {
    const availability = await tableAvailabilityAt(
      adminClient,
      keptVenues.map((v) => v.id),
      args.time,
      seatingPreferenceRequested,
      Number.isInteger(args.partySize) ? args.partySize! : null,
    );
    keptVenues = keptVenues
      .map((v, i) => ({ v, i, a: availability.get(v.id) }))
      .sort((x, y) => Number(!!y.a?.free) - Number(!!x.a?.free) || x.i - y.i)
      .map(({ v, a }) =>
        a
          ? {
            ...v,
            summary: `${v.summary} Table availability today: ${a.text}.`,
          }
          : v
      );
  }
  // Random draw among the top relevant matches for a single pick. Every
  // one of them already passed the quality margin and the relevance
  // check, and the hard filters (district, cuisine, exclusions, opening
  // hours, seating) were applied before — so variety never costs fit.
  // Skipped when a table time was asked for: there the order means
  // "has a free table first" and must be kept.
  if (singleRandomPick && !args.time && keptVenues.length > 1) {
    const drawFrom = keptVenues.slice(0, 5);
    const picked = drawFrom[Math.floor(Math.random() * drawFrom.length)];
    keptVenues = [picked, ...keptVenues.filter((v) => v !== picked)];
  }
  const relevantVenues = keptVenues.slice(0, finalCount);

  return {
    venues: relevantVenues,
    seatingPreferenceRequested,
    seatingPreferenceUnmet,
    ...(openAtRequested ? { openAtRequested, openAtUnmet } : {}),
    weakerMatchesOnly,
    _debugDropped: lastRelevanceDrops,
    _debugRanking: finalRanked.slice(0, 10).map((r) => ({
      venueId: r.venueId,
      semantic: Math.round((semanticById.get(r.venueId) ?? -1) * 1000) / 1000,
      coverage: Math.round(itemCoverage(r.venueId) * 100) / 100,
      finalScore: Math.round(r.finalScore * 1000) / 1000,
      shown: relevantVenues.some((v) => v.id === r.venueId),
    })),
  };
}

interface GetVenueDetailsArgs {
  venueNames: string[];
}

interface GetVenueDetailsResult {
  venues: VenueResult[];
  notFound: string[];
}

// Re-fetches the full grounded details of venues BY NAME — for follow-ups
// about places already recommended ("which is cheaper?", "what should we
// order there?"). search_venues deliberately never re-returns a venue
// already shown in the conversation, so without this the model's only way
// to get menu data for a follow-up was a fresh search, which then answered
// about entirely different venues. Names are matched against this
// conversation's shown venues first (so "the second one's" real title
// wins), then against every active venue.
async function getVenueDetails(
  args: GetVenueDetailsArgs,
  ctx: { adminClient: AdminClient; conversationId: string },
): Promise<GetVenueDetailsResult> {
  const { adminClient, conversationId } = ctx;
  const names = (Array.isArray(args.venueNames) ? args.venueNames : [])
    .filter((n) => typeof n === "string" && n.trim())
    .map((n) => n.trim())
    .slice(0, 8);

  const shownIds = [...await loadShownVenueIds(conversationId, adminClient)];
  const { data: shownRows } = shownIds.length > 0
    ? await adminClient.from("venues").select("id, title").in("id", shownIds)
    : { data: [] };
  const shown = rowsOrEmpty<{ id: string; title: string }>(shownRows);

  const ids: string[] = [];
  const notFound: string[] = [];
  for (const name of names) {
    const lower = name.toLowerCase();
    let id = shown.find((v) => v.title.toLowerCase() === lower)?.id ??
      shown.find((v) =>
        v.title.toLowerCase().includes(lower) ||
        lower.includes(v.title.toLowerCase())
      )?.id;
    if (!id) {
      const { data: byName } = await adminClient
        .from("venues")
        .select("id")
        .eq("is_active", true)
        .ilike("title", `%${name.replace(/[%_]/g, "")}%`)
        .limit(1)
        .maybeSingle();
      id = byName?.id;
    }
    if (!id) {
      // The app shows (and the Randomizer's Food tab sends) each venue's
      // TRANSLATED title, which for some venues isn't in venues.title at
      // all — "Saburtalo Cafe" is stored as "კაფე საბურთალო", its English
      // name living only in translations — so it was never found.
      const { data: byTranslation } = await adminClient
        .from("translations")
        .select("entity_id")
        .eq("entity_type", "venue")
        .eq("field_name", "title")
        .ilike("translated_text", `%${name.replace(/[%_]/g, "")}%`)
        .limit(5);
      const translatedIds = rowsOrEmpty<{ entity_id: string }>(
        byTranslation,
      ).map((r) => r.entity_id);
      if (translatedIds.length > 0) {
        const { data: active } = await adminClient
          .from("venues")
          .select("id")
          .in("id", translatedIds)
          .eq("is_active", true)
          .limit(1)
          .maybeSingle();
        id = active?.id;
      }
    }
    if (id && !ids.includes(id)) ids.push(id);
    if (!id) notFound.push(name);
  }

  if (ids.length === 0) return { venues: [], notFound };
  const feedback = await loadVerifiedFeedback(ids, adminClient);
  return {
    venues: await describeVenues(ids, adminClient, feedback),
    notFound,
  };
}

// ---------------------------------------------------------------------------
// Booking time rules — a TypeScript port of lib/core/utils/booking_window.dart
// (plus tbilisi_time.dart's fixed +4 offset). Keep the two in sync: the AI
// suggests a seat at a time the app's own seat sheet will then offer.
// ---------------------------------------------------------------------------
const TBILISI_OFFSET_MS = 4 * 60 * 60 * 1000;
const MINIMUM_DINING_MS = 120 * 60 * 1000; // minimumDiningDuration
const BOOKING_CUTOFF_BEFORE_CLOSE_MS = 60 * 60 * 1000; // bookingCutoffBeforeClose
const BOOKING_SLOT_STEP_MINUTES = 30;

interface VenueHoursRow {
  today_open_time: string | null;
  today_close_time: string | null;
  today_is_closed: boolean | null;
}
interface SeatBookingWindowRow {
  seat_id: string;
  start_time: string;
  end_time: string;
}
type BookingSpan = { start: number; end: number };

// isBookingSlotAvailable: must start at/after the previous booking's stored
// end, and leave at least the minimum dining time before the next one.
function isBookingSlotAvailable(
  start: number,
  windows: BookingSpan[],
): boolean {
  let prevEnd: number | null = null;
  let nextStart: number | null = null;
  for (const w of windows) {
    if (w.start <= start) {
      if (prevEnd === null || w.end > prevEnd) prevEnd = w.end;
    } else if (nextStart === null || w.start < nextStart) {
      nextStart = w.start;
    }
  }
  if (prevEnd !== null && start < prevEnd) return false;
  if (nextStart !== null && start + MINIMUM_DINING_MS > nextStart) return false;
  return true;
}

const minutesOfClock = (hhmm: string) => {
  const [h, m] = hhmm.split(":").map((x) => Number(x));
  return (h || 0) * 60 + (m || 0);
};
const tbilisiMidnightWall = (nowMs: number) => {
  const wall = new Date(nowMs + TBILISI_OFFSET_MS);
  return Date.UTC(wall.getUTCFullYear(), wall.getUTCMonth(), wall.getUTCDate());
};

// Today's bookable start times as real instants (ms): "now" plus every
// 30-minute clock time up to closing minus the cutoff — computeBookingWindow
// + bookableTimeSlots. Before today's opening, only times from opening on.
// Empty when closed today or already past the cutoff.
function bookableStartTimes(
  nowMs: number,
  hours: VenueHoursRow | null,
): number[] {
  if (!hours || hours.today_is_closed || !hours.today_close_time) return [];
  const midnight = tbilisiMidnightWall(nowMs);
  const nowWall = nowMs + TBILISI_OFFSET_MS;
  const openWall = hours.today_open_time
    ? midnight + minutesOfClock(hours.today_open_time) * 60_000
    : null;
  let closeWall = midnight + minutesOfClock(hours.today_close_time) * 60_000;
  const overnight = openWall !== null && closeWall <= openWall;
  const inLastNightsSession = overnight && nowWall < closeWall;
  if (overnight && !inLastNightsSession) closeWall += 24 * 60 * 60_000;
  const latestStartWall = closeWall - BOOKING_CUTOFF_BEFORE_CLOSE_MS;
  if (nowWall > latestStartWall) return [];

  const stepMs = BOOKING_SLOT_STEP_MINUTES * 60_000;
  const walls = [nowWall];
  let slot = midnight +
    (Math.floor((nowWall - midnight) / stepMs) + 1) * stepMs;
  for (; slot <= latestStartWall; slot += stepMs) walls.push(slot);
  const notBeforeOpening = openWall !== null && !inLastNightsSession
    ? walls.filter((w) => w >= openWall)
    : walls;
  return notBeforeOpening.map((w) => w - TBILISI_OFFSET_MS);
}

// Compresses the bookable start times at which [isFree] holds into readable
// ranges ("now–16:30", "22:00–22:30") — what the diner is offered when
// asked for a time.
function freeTimeRanges(
  startTimes: number[],
  isFree: (t: number) => boolean,
  nowMs: number,
): string[] {
  const label = (t: number) =>
    t <= nowMs + 60_000 ? "now" : formatTbilisiClock(t);
  const ranges: string[] = [];
  let runStart: number | null = null;
  let runEnd: number | null = null;
  const close = () => {
    if (runStart === null || runEnd === null) return;
    ranges.push(
      runStart === runEnd
        ? label(runStart)
        : `${label(runStart)}–${label(runEnd)}`,
    );
  };
  for (const t of startTimes) {
    if (isFree(t)) {
      if (runStart === null) runStart = t;
      runEnd = t;
    } else {
      close();
      runStart = runEnd = null;
    }
  }
  close();
  return ranges;
}

// "HH:MM" in Georgia -> the next time that clock time comes round (ms):
// today, or — when that's already more than an hour past — after midnight
// tonight. "01:30" asked at 21:00 means tonight, not this morning (which
// silently turned into "now"); whether it's still within the venue's
// booking hours is checked by the caller.
function tbilisiClockUpcoming(hhmm: string, nowMs: number): number | null {
  if (!/^\d{1,2}:\d{2}$/.test(hhmm.trim())) return null;
  const today = tbilisiMidnightWall(nowMs) +
    minutesOfClock(hhmm.trim()) * 60_000 - TBILISI_OFFSET_MS;
  return today < nowMs - 60 * 60_000 ? today + 24 * 60 * 60_000 : today;
}

function formatTbilisiClock(ms: number): string {
  const wall = new Date(ms + TBILISI_OFFSET_MS);
  return `${String(wall.getUTCHours()).padStart(2, "0")}:${
    String(wall.getUTCMinutes()).padStart(2, "0")
  }`;
}

// Whether each venue has a fitting table free at a given time today — the
// same seat/time rules as checkSeatAvailability, batched across venues for
// availability-aware search ("other places with a TV table free at 20:00").
async function tableAvailabilityAt(
  adminClient: AdminClient,
  venueIds: string[],
  time: string,
  seatPreference: string | null,
  partySize: number | null,
): Promise<Map<string, { free: boolean; text: string }>> {
  const out = new Map<string, { free: boolean; text: string }>();
  if (venueIds.length === 0) return out;
  const nowMs = Date.now();
  const [{ data: seatRows }, hoursResults, windowResults] = await Promise.all([
    adminClient
      .from("seats")
      .select("id, venue_id, seat_type, capacity_min, capacity_max")
      .in("venue_id", venueIds)
      .eq("is_bookable", true)
      .not("status", "in", "(occupied,out_of_service)"),
    Promise.all(
      venueIds.map((id) =>
        adminClient.rpc("get_venue_open_status", { p_venue_id: id })
      ),
    ),
    Promise.all(
      venueIds.map((id) =>
        adminClient.rpc("get_seat_booking_windows", { p_venue_id: id })
      ),
    ),
  ]);
  const seats = rowsOrEmpty<{
    id: string;
    venue_id: string;
    seat_type: string[] | null;
    capacity_min: number;
    capacity_max: number;
  }>(seatRows);
  const kind = seatPreference
    ? `${seatPreference.replace(/_/g, " ")} table`
    : "table";

  venueIds.forEach((venueId, i) => {
    const hours = rowsOrEmpty<VenueHoursRow>(hoursResults[i].data)[0] ?? null;
    const startTimes = bookableStartTimes(nowMs, hours);
    if (startTimes.length === 0) {
      out.set(venueId, {
        free: false,
        text: "not bookable today (closed, or too close to closing)",
      });
      return;
    }
    const windows = new Map<string, BookingSpan[]>();
    for (const w of rowsOrEmpty<SeatBookingWindowRow>(windowResults[i].data)) {
      const list = windows.get(w.seat_id) ?? [];
      list.push({
        start: new Date(w.start_time).getTime(),
        end: new Date(w.end_time).getTime(),
      });
      windows.set(w.seat_id, list);
    }
    const venueSeats = seats.filter((s) => s.venue_id === venueId);
    const fitting = partySize
      ? venueSeats.filter((s) =>
        partySize >= s.capacity_min && partySize <= s.capacity_max
      )
      : venueSeats;
    const sized = fitting.length > 0 ? fitting : venueSeats;
    const wanted = seatPreference
      ? sized.filter((s) => (s.seat_type ?? []).includes(seatPreference))
      : sized;
    if (wanted.length === 0) {
      out.set(venueId, { free: false, text: `has no ${kind}s` });
      return;
    }
    let target = nowMs;
    if (time.trim().toLowerCase() !== "now") {
      const requested = tbilisiClockUpcoming(time, nowMs);
      const lastStart = startTimes[startTimes.length - 1];
      if (requested != null && requested > lastStart + 15 * 60_000) {
        out.set(venueId, {
          free: false,
          text: `bookings here start no later than ${
            formatTbilisiClock(lastStart)
          } today`,
        });
        return;
      }
      if (requested != null && requested > nowMs) {
        target = startTimes.reduce((best, t) =>
          Math.abs(t - requested) < Math.abs(best - requested) ? t : best
        );
      }
    }
    const label = target <= nowMs + 60_000
      ? "now"
      : `at ${formatTbilisiClock(target)}`;
    const anyFree = (t: number) =>
      wanted.some((s) => isBookingSlotAvailable(t, windows.get(s.id) ?? []));
    if (anyFree(target)) {
      out.set(venueId, { free: true, text: `a ${kind} is free ${label}` });
      return;
    }
    const nearest = startTimes
      .filter((t) => anyFree(t))
      .sort((a, b) => Math.abs(a - target) - Math.abs(b - target))[0];
    out.set(venueId, {
      free: false,
      text: nearest != null
        ? `no ${kind} free ${label} (nearest free: ${
          nearest <= nowMs + 60_000 ? "now" : formatTbilisiClock(nearest)
        })`
        : `every ${kind} is booked for the rest of today`,
    });
  });
  return out;
}

interface CheckSeatArgs {
  venueName: string;
  partySize?: number;
  seatPreference?: string;
  // "HH:MM" (24h, Georgia time) or "now" — only when the diner said when.
  time?: string;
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
    // The time the card is set to (Georgia "HH:MM") and whether that's
    // right now.
    bookedFor: string;
    isNow: boolean;
  };
  reason?:
    | "venue_not_found"
    | "no_seats_available"
    | "similar_name_only"
    | "fully_booked_today"
    | "booking_closed_today"
    | "missing_details"
    | "not_available_at_time"
    | "time_outside_booking_hours"
    | "no_table_for_party_size";
  // "missing_details": what to ask for, plus when fitting tables are
  // actually free today (so the question can offer real times).
  missing?: ("partySize" | "time")[];
  freeTimes?: string[];
  // The venue simply has no table of the requested kind at all.
  preferenceNotOffered?: boolean;
  // "not_available_at_time": the options to offer instead.
  requestedTime?: string;
  nearestTimes?: string[];
  otherSeatAtTime?: { seatName: string | null; seatType: string[] };
  // "time_outside_booking_hours": the last time a booking can start today.
  lastBookableTime?: string;
  // "no_table_for_party_size": the group size asked for, and the range of
  // table sizes the venue actually has.
  partySize?: number;
  smallestTable?: number;
  largestTable?: number;
  // For "similar_name_only": what the diner asked for vs. the closest real
  // venue, so the reply can ask "did you mean…?".
  requestedName?: string;
  suggestedVenueTitle?: string;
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
    usageLog?: UsageEntry[];
  },
): Promise<CheckSeatResult> {
  const { adminClient, openaiKey } = ctx;
  // The model's tool arguments are untrusted JSON: a missing or non-string
  // venueName must not throw (a late throw would fail the whole reply), and
  // its length is capped like the booking form's own venue title.
  args = {
    ...args,
    venueName: String(args.venueName ?? "").trim().slice(
      0,
      MAX_VENUE_TITLE_CHARS,
    ),
  };

  const statedPartySize = Number.isInteger(args.partySize) &&
      args.partySize! > 0
    ? args.partySize!
    : null;
  // Every conversation starts fresh: only what the diner said in THIS chat
  // counts — nothing is carried over from earlier chats or bookings.
  const partySize = statedPartySize;
  const seatPreference =
    args.seatPreference && VALID_SEAT_TYPES.includes(args.seatPreference)
      ? args.seatPreference
      : null;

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
        String(args.venueName ?? "")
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
      ctx.usageLog,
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
    // A close fuzzy match is a typo of that venue ("keto da kote" scored
    // 0.75). A weak one is just a different venue sharing a word — "Olive
    // Garden" (not in the app) reached "Olive & Thyme" at the 0.3 floor and
    // got booked as if it were the same place — so it's offered as a
    // "did you mean…?" instead of a found table.
    const CONFIDENT_NAME_SIMILARITY = 0.6;
    if (best && best.similarity < CONFIDENT_NAME_SIMILARITY) {
      return {
        found: false,
        reason: "similar_name_only",
        requestedName: args.venueName,
        suggestedVenueTitle: best.title,
      };
    }
    if (best) {
      venueId = best.venue_id;
      venueTitle = best.title;
    }
  }

  if (!venueId || !venueTitle) {
    return { found: false, reason: "venue_not_found" };
  }

  // Seats are booked in time windows, several per seat per day (see
  // booking_window.dart) — a seat's own `status` is only a coarse flag:
  // "reserved" means *something* is booked on it today, not that it's
  // taken all day. Only "occupied" (a walk-in with no end time) and
  // "out_of_service" are truly unbookable, exactly as the app's own seat
  // sheet treats them. Filtering to status = "available" used to hide
  // every seat with any booking today — a TV table booked for 20:00 was
  // skipped at 17:00 and a different seat suggested instead.
  const [{ data: candidateSeats }, { data: hoursRows }, { data: windowRows }] =
    await Promise.all([
      adminClient
        .from("seats")
        .select(
          "id, name, description, seat_type, capacity_min, capacity_max, floor, status",
        )
        .eq("venue_id", venueId)
        .eq("is_bookable", true)
        .not("status", "in", "(occupied,out_of_service)"),
      adminClient.rpc("get_venue_open_status", { p_venue_id: venueId }),
      adminClient.rpc("get_seat_booking_windows", { p_venue_id: venueId }),
    ]);

  const nowMs = Date.now();
  const hours = rowsOrEmpty<VenueHoursRow>(hoursRows)[0] ?? null;
  const startTimes = bookableStartTimes(nowMs, hours);
  if (startTimes.length === 0) {
    return {
      found: false,
      venueId,
      venueTitle,
      reason: "booking_closed_today",
    };
  }
  const windowsBySeat = new Map<string, BookingSpan[]>();
  for (const w of rowsOrEmpty<SeatBookingWindowRow>(windowRows)) {
    const list = windowsBySeat.get(w.seat_id) ?? [];
    list.push({
      start: new Date(w.start_time).getTime(),
      end: new Date(w.end_time).getTime(),
    });
    windowsBySeat.set(w.seat_id, list);
  }
  const freeAt = (seat: AvailableSeatRow, t: number) =>
    isBookingSlotAvailable(t, windowsBySeat.get(seat.id) ?? []);
  const hasType = (seat: AvailableSeatRow, type: string) =>
    (seat.seat_type ?? []).includes(type);
  // Snuggest fit first.
  const bySize = (a: AvailableSeatRow, b: AvailableSeatRow) =>
    a.capacity_max - b.capacity_max;

  const allSeats = rowsOrEmpty<AvailableSeatRow>(candidateSeats);
  const fitting = partySize
    ? allSeats.filter((s) =>
      partySize >= s.capacity_min && partySize <= s.capacity_max
    )
    : allSeats;
  // No table here takes this many people: say so, rather than putting the
  // party on a card for a table that can't seat them.
  if (partySize && allSeats.length > 0 && fitting.length === 0) {
    return {
      found: false,
      venueId,
      venueTitle,
      reason: "no_table_for_party_size",
      partySize,
      smallestTable: Math.min(...allSeats.map((s) => s.capacity_min)),
      largestTable: Math.max(...allSeats.map((s) => s.capacity_max)),
    };
  }
  const sized = (fitting.length > 0 ? fitting : allSeats).sort(bySize);
  const preferred = seatPreference
    ? sized.filter((s) => hasType(s, seatPreference))
    : [];
  const preferenceNotOffered = !!seatPreference && preferred.length === 0;
  // The tables that actually matter for this request.
  const wanted = preferred.length > 0 ? preferred : sized;
  const anyWantedFreeAt = (t: number) => wanted.some((s) => freeAt(s, t));

  // Party size and time are both needed before suggesting a table. Asked
  // for together, in one question, with the times the wanted tables are
  // really free — so the diner can answer in one go instead of guessing.
  const missing: ("partySize" | "time")[] = [];
  if (!partySize) missing.push("partySize");
  if (!args.time) missing.push("time");
  if (missing.length > 0) {
    return {
      found: false,
      venueId,
      venueTitle,
      reason: "missing_details",
      missing,
      freeTimes: freeTimeRanges(startTimes, anyWantedFreeAt, nowMs),
      ...(preferenceNotOffered ? { preferenceNotOffered } : {}),
    };
  }

  // The start time to book: "now", or the asked-for clock time snapped to
  // the nearest bookable slot (the same 30-minute slots the app's time
  // picker offers). Past times count as now.
  let targetMs = nowMs;
  if (args.time && args.time.trim().toLowerCase() !== "now") {
    const requested = tbilisiClockUpcoming(args.time, nowMs);
    const lastStart = startTimes[startTimes.length - 1];
    if (requested != null && requested > lastStart + 15 * 60_000) {
      return {
        found: false,
        venueId,
        venueTitle,
        reason: "time_outside_booking_hours",
        requestedTime: formatTbilisiClock(requested),
        lastBookableTime: formatTbilisiClock(lastStart),
        freeTimes: freeTimeRanges(startTimes, anyWantedFreeAt, nowMs),
      };
    }
    if (requested != null && requested > nowMs) {
      targetMs = startTimes.reduce((best, t) =>
        Math.abs(t - requested) < Math.abs(best - requested) ? t : best
      );
    }
  }
  const isNow = targetMs <= nowMs + 60_000;
  const timeLabel = formatTbilisiClock(targetMs);

  const chosen = wanted.find((s) => freeAt(s, targetMs));
  if (!chosen) {
    // Nothing of the wanted kind at that time: offer the closest times it
    // IS free, and another kind of table that's free at the asked time.
    const nearestTimes = startTimes
      .filter((t) => t !== targetMs && anyWantedFreeAt(t))
      .sort((a, b) => Math.abs(a - targetMs) - Math.abs(b - targetMs))
      .slice(0, 3)
      .sort((a, b) => a - b)
      .map((t) => t <= nowMs + 60_000 ? "now" : formatTbilisiClock(t));
    const other = preferred.length > 0
      ? sized.find((s) => !hasType(s, seatPreference!) && freeAt(s, targetMs))
      : undefined;
    if (nearestTimes.length === 0 && !other) {
      return {
        found: false,
        venueId,
        venueTitle,
        reason: "fully_booked_today",
      };
    }
    return {
      found: false,
      venueId,
      venueTitle,
      reason: "not_available_at_time",
      requestedTime: isNow ? "now" : timeLabel,
      nearestTimes,
      ...(other
        ? {
          otherSeatAtTime: {
            seatName: other.name,
            seatType: other.seat_type ?? [],
          },
        }
        : {}),
    };
  }

  return {
    found: true,
    venueId,
    venueTitle,
    seat: {
      seatId: chosen.id,
      seatName: chosen.name,
      description: chosen.description,
      seatType: chosen.seat_type ?? [],
      capacityMin: chosen.capacity_min,
      capacityMax: chosen.capacity_max,
      floor: chosen.floor,
      matchedPreference: !preferenceNotOffered,
      partySize: partySize!,
      bookedFor: isNow ? "now" : timeLabel,
      isNow,
    },
    ...(preferenceNotOffered ? { preferenceNotOffered } : {}),
  };
}

const TOOLS = [
  {
    type: "function",
    function: {
      name: "search_venues",
      description:
        "Search the real restaurant/bar/cafe database for venues matching what the diner wants. EXCEPTION (ask first, don't call this yet): when the request says nothing at all about what they want to eat or drink (only an occasion like a date or a birthday, only an area, or just \"a good restaurant\"), ask what food/cuisine they're in the mood for; call this once they answer (or if they say they don't mind, or you already asked once). Otherwise, call this when they're looking for a recommendation, browsing, or asking anything that needs real venue data, including a broad catalog question like 'how many vegan places do you have' or 'list every restaurant in Vake' (use a higher maxResults for those). Do NOT call this for greetings, small talk, thanks, or anything unrelated to dining: just reply normally instead. Also do NOT call this for a follow-up about venues ALREADY recommended earlier in this conversation (comparing them, which one is cheaper, what to order there, which of their dishes suit a diet, where one is). Use get_venue_details with their names instead (or answer straight from the conversation if it already has what's needed). A new search only ever returns venues NOT shown yet, so it would answer about different places than the ones being asked about. Only search again when the diner wants other/new options or changes what they're looking for.",
      parameters: {
        type: "object",
        properties: {
          query: {
            type: "string",
            description:
              "A natural-language ENGLISH description of what the diner wants right now: translate from whatever language they used, and include everything relevant from earlier in the conversation that still applies (e.g. a dish or vibe mentioned a few messages ago that they haven't changed). Never invent details they didn't actually say or imply.",
          },
          cuisine: {
            type: "string",
            enum: VALID_CUISINES,
            description:
              "Only set if a cuisine CATEGORY is clearly asked for or strongly implied. Leave unset if the dishes named span more than one cuisine category (dishKeywords carries that signal instead). When the cuisine is itself a dish (pizza, sushi, burgers), ALSO put that dish in dishKeywords, so places of other cuisines that serve it are found too.",
          },
          excludeCuisines: {
            type: "array",
            items: { type: "string", enum: VALID_CUISINES },
            description:
              'Cuisine categories the diner wants to AVOID: venues with any of them are removed from the results. Set it for "anything but Georgian" -> ["georgian"], and for "something different from what I usually pick / my usual taste / something new" -> their saved favorite cuisines (listed in your instructions, if any). Never put the same cuisine in both cuisine and excludeCuisines.',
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
              'EVERY specific food AND drink item the diner wants (not a cuisine), translated to English, one per entry, e.g. ["khinkali", "beer"] or ["pasta carbonara", "wine"]. Never leave out an item they named: the search ranks venues by how many of these their real menu has. Use the name a menu would print (e.g. "Coca-Cola" not "coke", "khachapuri adjaruli" not "cheese boat"), without generic filler like "some" or "good".',
          },
          seatingPreference: {
            type: "string",
            enum: VALID_SEAT_TYPES,
            description: "A specific seating feature wanted, if mentioned.",
          },
          openAt: {
            type: "string",
            description:
              'Only venues OPEN at this time: "now" or 24-hour "HH:MM" Georgia time. Use whenever the diner cares whether places are open: "still open"/"open now" -> "now", "after midnight"/"late night" -> "00:30", "at 2am" -> "02:00", "open early"/"breakfast at 8" -> "08:00". Not for booking a table (that is "time").',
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
          time: {
            type: "string",
            description:
              'Only when the diner wants a table at a specific time TODAY: e.g. they asked for other places with a free table at 20:00, or "somewhere we can sit now". "HH:MM" (Georgia time) or "now". Each result is then checked for a free table at that time (with seatingPreference/partySize if given) and the ones with one are listed first.',
          },
          partySize: {
            type: "integer",
            description:
              "Number of people whenever the diner states it. It is used for availability filtering when a time is also known and returned to the app to pre-fill the booking form even when no time was given yet.",
          },
          requestBasis: {
            type: "string",
            enum: [
              "named_food_drink_or_place_type",
              "diner_lets_me_choose",
              "already_asked_once",
              "nothing_specified_yet",
            ],
            description:
              'What this search is based on. "named_food_drink_or_place_type": somewhere in the conversation the diner named a cuisine, dish, drink, diet, SPECIFIC kind of place (sushi, khinkali, wine, vegan, a wine bar, a café, a bakery…), or an activity/seating need that decides the place (watching football or a match → TV seating, sitting outside, a private room, somewhere quiet to work), or asked a catalog/list question: put what they named in namedPreference. A generic "restaurant", "place", "somewhere to eat", "food" or "dinner" is NOT a named preference. "diner_lets_me_choose": they explicitly said they don\'t mind / want you to pick ("anything", "surprise me", "ar mnishvneloba"): put their words in dontMindQuote. Being hungry or asking for "a good place" is NOT letting you choose. "already_asked_once": you ALREADY asked them what they\'d like to eat earlier in this conversation. "nothing_specified_yet": only an occasion, company, area or "a good restaurant" so far: an occasion like a date or a birthday is NOT a food preference. Pick honestly: with "nothing_specified_yet" the search is not run and you ask them instead.',
          },
          namedPreference: {
            type: "string",
            description:
              'With "named_food_drink_or_place_type": the cuisine/dish/drink/diet/kind of place the diner named, in English (e.g. "sushi", "khinkali and beer", "wine bar", "vegan").',
          },
          dontMindQuote: {
            type: "string",
            description:
              'With "diner_lets_me_choose": the diner\'s own words saying they don\'t mind, as they wrote them (e.g. "surprise me", "ar mnishvneloba").',
          },
        },
        required: ["query", "requestBasis"],
      },
    },
  },
  {
    type: "function",
    function: {
      name: "get_venue_details",
      description:
        'Get the full real details (menu with prices, seating, description, address) of SPECIFIC venues by name. Use this for follow-up questions about venues already recommended in this conversation (which is cheaper, what exactly to order within a budget, which dishes fit a diet, what seating they have), or when the diner asks about one specific named venue without wanting to book. Words like "there", "these places", "them", "that one", "the second one" right after you recommended venues refer to THOSE venues (their names are listed at the top of your earlier reply): use this tool with those names, not search_venues. It never finds new places; use search_venues for that.',
      parameters: {
        type: "object",
        properties: {
          venueNames: {
            type: "array",
            items: { type: "string" },
            description:
              'The venues\' names exactly as they appeared earlier in this conversation (or as the diner named them). For "which is cheaper" across the ones you recommended, pass all of them.',
          },
        },
        required: ["venueNames"],
      },
    },
  },
  {
    type: "function",
    function: {
      name: "check_seat_availability",
      description:
        "Check for a real, currently-available seat at a specific venue and prepare a bookable seat card for the diner to confirm. Call this whenever the diner is clearly asking to book/reserve a table right now, or directly confirming yes to your own offer to check, including when they name a venue you don't personally recognize; you have no built-in list of venues, so unfamiliarity is never a reason to skip calling this or to claim it doesn't exist, only this tool's actual result tells you that. Resolve which venue from the conversation yourself (they may have just named it, or be referring back to one already discussed/recommended) and pass its name through even if you're not sure it's real: let the tool's result decide, not your own guess. Party size: pass partySize ONLY when the diner has stated a number in this conversation, and then exactly that number. If they haven't, OMIT partySize entirely: never guess one, and never carry one over from an earlier conversation. Call this AS SOON AS they want to book at a known venue, even before you know the party size or time: pass what you know; if anything is missing the tool returns reason \"missing_details\" with what's missing and the times tables are really free, so you can ask for everything in one message. Pass time as \"HH:MM\" (Georgia time) or \"now\" once they've said when. Never call this with a venue found via search_venues IN THIS SAME REPLY that the diner hasn't actually confirmed wanting: present the options and ask which one first.",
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
            description:
              "Number of people, ONLY if the diner stated it in this conversation. Omit otherwise: never guess.",
          },
          seatPreference: {
            type: "string",
            enum: VALID_SEAT_TYPES,
            description:
              'Seating preference for this booking, if stated or clearly implied (watching football/a match/the game -> "tv").',
          },
          time: {
            type: "string",
            description:
              'The time TODAY the diner wants the table, 24-hour "HH:MM" Georgia time (e.g. "at 8pm" -> "20:00", "at half past seven" -> "19:30"). Only if they said a time; omit otherwise. Bookings are same-day only.',
          },
        },
        required: ["venueName"],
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
  usage?: {
    prompt_tokens?: number;
    completion_tokens?: number;
    prompt_tokens_details?: {
      cached_tokens?: number;
      cache_write_tokens?: number;
    };
    completion_tokens_details?: { reasoning_tokens?: number };
  };
}

// The model behind both main chat rounds (tool-deciding round 1 and the
// final reply round 2). gpt-6-luna is a reasoning model, but on
// /v1/chat/completions it rejects function tools combined with any
// reasoning_effort other than "none" — so round 1 (the only round that
// sends TOOLS) runs with "none". Round 2 sends no tools, so it keeps "low":
// a little thinking for budget math and the exact venue count, without the
// latency and hidden-token cost of the default "medium". OpenAI reasoning
// models generally reject a custom `temperature` when reasoning is on, so
// the rounds below don't send one. To go back: CHAT_MODEL = "gpt-4o-mini",
// drop reasoning_effort, and restore the temperatures (round 1: 0.4,
// round 2: 0.3 multi / 0.6 single).
const CHAT_MODEL = "gpt-6-luna";
const ROUND1_REASONING_EFFORT = "none";
const ROUND2_REASONING_EFFORT = "low";

async function callOpenAI(
  body: Record<string, unknown>,
  openaiKey: string,
  usageLog?: UsageEntry[],
  step = "chat",
): Promise<OpenAIChatResponse> {
  // A rate-limit (429) or transient server error is retried after the wait
  // OpenAI suggests ("Please try again in 793ms"), a few times, instead of
  // failing the diner's message outright — the account's tokens-per-minute
  // limit is easy to brush against during a busy minute.
  const MAX_ATTEMPTS = 3;
  let res!: Response;
  let responseBody: unknown;
  for (let attempt = 1; attempt <= MAX_ATTEMPTS; attempt++) {
    res = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${openaiKey}`,
      },
      body: JSON.stringify(body),
    });
    responseBody = await res.json();
    const retryable = res.status === 429 || res.status >= 500;
    if (res.ok || !retryable || attempt === MAX_ATTEMPTS) break;
    const hint = JSON.stringify(responseBody).match(
      /try again in (\d+(?:\.\d+)?)(ms|s)/,
    );
    const suggestedMs = hint
      ? Number(hint[1]) * (hint[2] === "s" ? 1000 : 1)
      : 1000 * attempt;
    const waitMs = Math.min(suggestedMs + 150, 4000);
    console.log(
      `openai ${res.status}, retrying in ${Math.round(waitMs)}ms (attempt ${
        attempt + 1
      }/${MAX_ATTEMPTS})`,
    );
    await new Promise((resolve) => setTimeout(resolve, waitMs));
  }
  // Still rate-limited after the retries: the whole minute's token budget
  // for the main model is spent (a sustained burst, not a blip). gpt-4o-mini
  // has its own separate limit, so answer with it rather than fail the
  // diner's message — a slightly simpler reply beats an error.
  if (res.status === 429 && body.model === CHAT_MODEL) {
    // gpt-4o-mini rejects GPT-6-only options (reasoning effort, explicit
    // cache mode and cache breakpoints), so strip them rather than turn a
    // rate limit into a failed reply.
    const {
      reasoning_effort: _effort,
      prompt_cache_options: _cacheOptions,
      ...rest
    } = body;
    const messages = (rest.messages as Array<Record<string, unknown>>).map(
      (m) =>
        Array.isArray(m.content)
          ? {
            ...m,
            content: (m.content as Array<{ text?: string }>)
              .map((part) => part.text ?? "")
              .join(""),
          }
          : m,
    );
    console.log(
      `openai 429 persists for ${CHAT_MODEL}, falling back to gpt-4o-mini`,
    );
    return callOpenAI(
      { ...rest, messages, model: "gpt-4o-mini" },
      openaiKey,
      usageLog,
      `${step} (fallback)`,
    );
  }
  if (!res.ok) {
    throw new Error(
      `OpenAI chat completion failed (${res.status}): ${
        JSON.stringify(responseBody)
      }`,
    );
  }
  const parsed = responseBody as OpenAIChatResponse;
  recordUsage(usageLog, step, String(body.model), parsed.usage);
  // Visible in the Supabase function logs — shows how much of each prompt
  // OpenAI served from its prompt cache (billed at half price).
  console.log(
    `openai usage: prompt=${parsed.usage?.prompt_tokens ?? "?"} cached=${
      parsed.usage?.prompt_tokens_details?.cached_tokens ?? 0
    } completion=${parsed.usage?.completion_tokens ?? "?"} reasoning=${
      parsed.usage?.completion_tokens_details?.reasoning_tokens ?? 0
    }`,
  );
  return parsed;
}

// Parses GPT's structured {"venues": [{"text": ...}, ...], "followUp": ...}
// output. Returns null only when the JSON is unusable outright (malformed,
// no "venues" array, or every entry empty) — a COUNT mismatch is reported
// via `exact: false` rather than treated as failure, so the caller can
// decide whether to retry or accept the degraded (marker-less) version.
const VENUE_SPLIT_MARKER = "§NEXTVENUE§";

// Diner-facing replies never carry an em dash (U+2014) or en dash
// (U+2013). The rulebook asks for none; this catches the ones the model
// writes anyway. A dash inside a range ("18:00 to 22:00", "now to 16:30"
// written with a dash) becomes a hyphen, one used as a list bullet becomes
// the "- " bullet the app renders, one right after other punctuation is
// dropped, and any other dash joining two parts of a sentence becomes a
// comma, the replacement that reads right most often.
function removeDashes(text: string): string {
  return text
    .replace(/(\S)\u2013(\S)/g, "$1-$2")
    .replace(/(\d)[ \t]*[\u2013\u2014][ \t]*(\d)/g, "$1-$2")
    .replace(/^([ \t]*)[\u2013\u2014][ \t]*/gm, "$1- ")
    .replace(/([.,;:!?\u2026])[ \t]*[\u2013\u2014][ \t]*/g, "$1 ")
    .replace(/[ \t]*[\u2013\u2014][ \t]*/g, ", ");
}

// gpt-6-luna with reasoning off occasionally writes a short reply twice in
// a row ("Happy to help! What kind… Happy to help! What kind…"). If the
// text is two near-identical copies back to back — the opening reappears
// later and both halves are about the same length — keep the first.
// Venue-list replies (with split markers) are left alone.
function collapseRepeatedReply(text: string): string {
  const trimmed = text.trim();
  if (trimmed.length < 40 || trimmed.includes(VENUE_SPLIT_MARKER)) return text;
  const opening = trimmed.slice(0, 25);
  const repeatAt = trimmed.indexOf(opening, 25);
  if (repeatAt === -1) return text;
  const first = trimmed.slice(0, repeatAt).trim();
  const second = trimmed.slice(repeatAt).trim();
  const ratio = second.length / first.length;
  return ratio > 0.7 && ratio < 1.4 ? first : text;
}

// The same slip, reworded: "What are you in the mood for — Georgian, sushi…?
// … What sounds good — Georgian, sushi…?" The opening differs, so
// collapseRepeatedReply misses it. A plain-prose sentence that reuses most
// of an earlier sentence's words is dropped (checked against every real
// reply from the 50-conversation test: only the genuine repeats matched).
function dropRepeatedSentences(text: string): string {
  // Structured replies (price lists, bullet breakdowns, bold names) are
  // meant to have similar lines — only plain prose is checked.
  if (
    text.includes(VENUE_SPLIT_MARKER) || text.includes("**") ||
    /^\s*(?:[-*•]|\d+[.)])\s/m.test(text)
  ) {
    return text;
  }
  // Split only at sentence punctuation followed by a space, so prices like
  // "74.5 GEL" stay whole.
  const sentences = text.trim().split(/(?<=[.!?])\s+/);
  if (sentences.length < 2) return text;
  const wordsOf = (s: string) =>
    new Set(
      s.toLowerCase().replace(/[^\p{L}\p{N}\s]/gu, " ").split(/\s+/)
        .filter((w) => w.length > 2),
    );
  const kept: { text: string; words: Set<string> }[] = [];
  for (const sentence of sentences) {
    const words = wordsOf(sentence);
    const repeats = words.size >= 4 && kept.some((k) => {
      let shared = 0;
      for (const w of words) if (k.words.has(w)) shared++;
      return shared / Math.min(words.size, k.words.size) >= 0.7;
    });
    if (!repeats) kept.push({ text: sentence, words });
  }
  if (kept.length === sentences.length) return text;
  return kept.map((k) => k.text).join(" ");
}

// Recomputes every written-out sum in a reply ("10 + 13 + 17 = 40.5",
// "4 × 2.5 + 13 = 23", "19.5 × 2 = 39") and corrects the stated result if
// the arithmetic is off. The prices themselves come from real menus, but
// the model occasionally slips on the addition; code doesn't.
const SUM_NUM = String.raw`\d+(?:\.\d+)?`;
const SUM_UNIT = String.raw`(?:\s*(?:GEL|ლარი|ლარ|₾))?`;
const SUM_TERM = String
  .raw`${SUM_NUM}${SUM_UNIT}(?:\s*[×x*]\s*${SUM_NUM}${SUM_UNIT})?`;
const SUM_EXPRESSION = new RegExp(
  String.raw`(${SUM_TERM}(?:\s*[+]\s*${SUM_TERM})*)(\s*=\s*\**)(${SUM_NUM})`,
  "g",
);
function fixArithmetic(text: string): string {
  return text.replace(
    SUM_EXPRESSION,
    (whole, expression: string, equals: string, stated: string) => {
      if (!/[+×x*]/.test(expression)) return whole;
      let total = 0;
      for (const term of expression.split("+")) {
        const factors = term.replace(/GEL|ლარი|ლარ|₾/g, "").split(/[×x*]/)
          .map((f) => Number(f.trim()));
        if (factors.some((f) => !Number.isFinite(f))) return whole;
        total += factors.reduce((a, b) => a * b, 1);
      }
      if (Math.abs(total - Number(stated)) < 0.001) return whole;
      const corrected = String(Math.round(total * 100) / 100);
      console.log(
        `arithmetic fix: ${expression.trim()} = ${stated} -> ${corrected}`,
      );
      return `${expression}${equals}${corrected}`;
    },
  );
}

// Removes a sentence from a venue's paragraph when it quotes a price that
// venue's own menu doesn't back up. The model occasionally carries a price
// over from another venue in the same reply ("khinkali 2.5 GEL each" at a
// pub whose menu has no khinkali) or states a bare total that's wrong. A
// quoted price is backed if it's on this venue's menu, a number the diner
// gave (their budget), a written-out sum's result, or a total/remainder
// reachable from this paragraph's own menu prices. A paragraph is never
// emptied.
const PRICE_MENTION = /(\d+(?:\.\d+)?)\s*(?:GEL|ლარ|₾)/g;
const roundCents = (n: number) => Math.round(n * 100) / 100;
function reachableTotals(
  prices: number[],
  dinerNumbers: number[],
): Set<number> {
  let sums = new Set<number>([0]);
  for (const price of [...new Set(prices)].slice(0, 8)) {
    const next = new Set<number>();
    for (const sum of sums) {
      for (let k = 0; k <= 30; k++) next.add(roundCents(sum + price * k));
    }
    sums = next;
    if (sums.size > 200000) break;
  }
  const out = new Set<number>(sums);
  for (const n of dinerNumbers) {
    for (const sum of sums) if (n - sum >= 0) out.add(roundCents(n - sum));
  }
  return out;
}
function removeUnbackedPrices(
  paragraph: string,
  menuPrices: number[],
  dinerNumbers: number[],
): string {
  const menu = new Set(menuPrices.map(roundCents));
  const menuMentioned = [...paragraph.matchAll(/\d+(?:\.\d+)?/g)]
    .map((m) => Number(m[0]))
    .filter((n) => menu.has(roundCents(n)));
  const sumResults = [...paragraph.matchAll(/=\s*\**\s*(\d+(?:\.\d+)?)/g)]
    .map((m) => Number(m[1]));
  let totals: Set<number> | null = null;
  const backed = (n: number) => {
    if (
      menu.has(roundCents(n)) || dinerNumbers.includes(n) ||
      sumResults.includes(n)
    ) return true;
    totals ??= reachableTotals([...menuMentioned, ...sumResults], dinerNumbers);
    return totals.has(roundCents(n));
  };
  const parts = paragraph.split(/(?<=[.!?])(\s+)/);
  for (let i = 0; i < parts.length; i += 2) {
    const prices = [...parts[i].matchAll(PRICE_MENTION)].map((m) =>
      Number(m[1])
    );
    if (prices.some((n) => !backed(n))) {
      console.log(`price check removed: ${parts[i].trim()}`);
      parts[i] = "";
    }
  }
  const text = parts.join("").replace(/[ \t]{2,}/g, " ")
    .replace(/\s{3,}/g, "\n\n").trim();
  return text || paragraph.trim();
}

// Armenian and Cyrillic letters/punctuation — never legitimate in a
// Georgian reply (venue names in this app are Georgian or Latin script).
const FOREIGN_SCRIPT = /[Ѐ-ӿ԰-֏]/;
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

// The in-chat booking form (tapping "Book" on a suggested venue card): the
// diner filled in who/when/where, so the table check runs with exactly
// those values instead of the model re-reading them out of the message
// text. Anything malformed is dropped; the venue title is required.
interface BookingRequest {
  venueTitle: string;
  partySize?: number;
  time?: string;
  seatPreference?: string;
  note?: string;
}

const MAX_VENUE_TITLE_CHARS = 120;

// Tool calls run per diner message (see the round 1 loop).
const MAX_TOOL_CALLS = 4;

function parseBookingRequest(raw: unknown): BookingRequest | null {
  if (!raw || typeof raw !== "object") return null;
  const r = raw as Record<string, unknown>;
  if (typeof r.venueTitle !== "string" || !r.venueTitle.trim()) return null;
  const partySize = Number(r.partySize);
  const time = typeof r.time === "string" &&
      (r.time === "now" || /^([01]\d|2[0-3]):[0-5]\d$/.test(r.time))
    ? r.time
    : undefined;
  return {
    // Capped like `note`: it goes into every prompt round and a
    // transliteration call, so an uncapped title would bypass
    // MAX_MESSAGE_CHARS. No real venue name comes close to this.
    venueTitle: r.venueTitle.trim().slice(0, MAX_VENUE_TITLE_CHARS),
    partySize: Number.isInteger(partySize) && partySize >= 1 && partySize <= 50
      ? partySize
      : undefined,
    time,
    seatPreference: typeof r.seatPreference === "string" &&
        VALID_SEAT_TYPES.includes(r.seatPreference)
      ? r.seatPreference
      : undefined,
    note: typeof r.note === "string" && r.note.trim()
      ? r.note.trim().slice(0, 300)
      : undefined,
  };
}

// Longest message accepted (the app's composer stops at the same length).
// Keeps a single request from stuffing an essay into every OpenAI call.
const MAX_MESSAGE_CHARS = 2000;

type QuotaRow = {
  allowed: boolean;
  used: number;
  daily_limit: number;
  usage_date: string;
  resets_at: string;
};

const quotaJson = (q: QuotaRow) => ({
  used: q.used,
  limit: q.daily_limit,
  resetsAt: q.resets_at,
});

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  // Set once this request has taken a message from the diner's daily
  // quota; the catch below gives it back if no reply came of it -- but only
  // while no OpenAI call has been billed yet (usageLog is filled on every
  // successful call). Refunding after a billed call would let a request
  // that's made to fail late (an oversized round 2, a malformed tool
  // argument) cost the operator money without ever using up the quota.
  let refundQuota: (() => Promise<unknown>) | null = null;
  const usageLog: UsageEntry[] = [];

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

    const {
      message,
      conversationId,
      languageCode,
      maxResults,
      debugTimings,
      bookingRequest: rawBookingRequest,
    } = await req.json();
    const bookingRequest = parseBookingRequest(rawBookingRequest);
    if (!message || typeof message !== "string") {
      return new Response(JSON.stringify({ error: "Missing message" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
    if (message.length > MAX_MESSAGE_CHARS) {
      return new Response(JSON.stringify({ error: "Message too long" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const langNames: Record<string, string> = { en: "English", ka: "Georgian" };
    const requestedResponseLanguage = langNames[languageCode] ?? "English";

    const adminClient = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );
    const openaiKey = Deno.env.get("OPENAI_API_KEY")!;

    // adminClient bypasses RLS, so a conversationId from the request must
    // be checked against the caller before it's read from or written to —
    // otherwise anyone holding another diner's conversation id could load
    // that history into the model and append to it. Checked before any
    // OpenAI call so a rejected request costs nothing. Someone else's
    // conversation, one that doesn't exist, and an archived one (past the
    // diner's newest 10, text erased -- see keep_last_10_chats) all get
    // the same answer; the app then starts a new conversation.
    if (conversationId != null) {
      const { data: ownedConversation } = typeof conversationId === "string"
        ? await adminClient
          .from("chat_conversations")
          .select("id")
          .eq("id", conversationId)
          .eq("user_id", user.id)
          .is("archived_at", null)
          .maybeSingle()
        : { data: null };
      if (!ownedConversation) {
        return new Response(
          JSON.stringify({ error: "Conversation not found" }),
          {
            status: 404,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          },
        );
      }
    }

    // Daily message quota (20261023120000_ai_chat_daily_quota.sql), taken
    // before any OpenAI call. The count lives in the database and only
    // service_role can change it, so nothing the app sends can reset it.
    // Booking-form messages draw from their own separate cap instead of the
    // diner's 10. A quota check that errors fails closed: no reply.
    const isBookingForm = bookingRequest != null;
    const { data: quotaRows, error: quotaError } = await adminClient.rpc(
      "consume_ai_chat_quota",
      { p_user_id: user.id, p_booking_form: isBookingForm },
    );
    if (quotaError) throw quotaError;
    const quota = rowsOrEmpty<QuotaRow>(quotaRows)[0];
    if (!quota?.allowed) {
      return new Response(
        JSON.stringify({
          error: "daily_limit_reached",
          quota: quota ? quotaJson(quota) : null,
        }),
        {
          status: 429,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      );
    }
    refundQuota = async () => {
      const { error } = await adminClient.rpc("refund_ai_chat_quota", {
        p_user_id: user.id,
        p_booking_form: isBookingForm,
        p_usage_date: quota.usage_date,
      });
      if (error) throw error;
    };

    // Per-step timings, logged at the end (and returned when the caller
    // sends debugTimings: true) so latency work is measured, not guessed.
    const requestStart = performance.now();
    const timings: Record<string, number> = {};
    const mark = (step: string) => {
      timings[step] = Math.round(performance.now() - requestStart);
    };

    // Both gpt-4o-mini helpers only need the raw message, so they start
    // right away (after auth, so an unauthenticated request never costs an
    // OpenAI call) and run while the database setup below happens, instead
    // of each adding ~1s in sequence. A failed translation falls back to
    // the original message rather than failing the whole reply.
    const translationPromise = translateToEnglish(
      message,
      openaiKey,
      usageLog,
    ).catch(
      (err) => {
        console.error(`translation failed: ${String(err)}`);
        return message;
      },
    );
    const titlePromise = conversationId ? null : generateConversationTitle(
      message,
      openaiKey,
      requestedResponseLanguage,
      usageLog,
    ).catch(
      () => message.slice(0, 60),
    );

    // The diner's favorite cuisines, chosen by them in onboarding/Settings.
    // Nothing learned from earlier chats is read: every conversation starts
    // with a clean memory.
    const profilePromise = adminClient
      .from("profiles")
      .select("cuisine_interests")
      .eq("id", user.id)
      .maybeSingle();

    // Resolve or create the conversation
    let activeConversationId = conversationId;
    if (!activeConversationId) {
      const title = await titlePromise!;
      const { data: newConvo, error: convoError } = await adminClient
        .from("chat_conversations")
        .insert({ user_id: user.id, title })
        .select("id")
        .single();
      if (convoError) throw convoError;
      activeConversationId = newConvo.id;
    }

    // Save the diner's message and load the earlier history at the same
    // time; the new message is appended to the history in memory. Recent
    // history — ordering ascending then limiting would silently return the
    // OLDEST messages once a conversation runs long, so the newest 19 are
    // fetched (descending, limited) and reversed back into chronological
    // order, giving GPT the tail of the conversation (20 with the new one).
    // A brand-new conversation has no earlier history to fetch.
    type HistoryRow = {
      id?: string;
      role: string;
      content: string;
      recommended_venue_ids: string[] | null;
    };
    const [savedMessage, historyResult, { data: profileRow }] = await Promise
      .all([
        adminClient.from("chat_messages").insert({
          conversation_id: activeConversationId,
          role: "user",
          content: message,
        }).select("id").single(),
        conversationId
          ? adminClient
            .from("chat_messages")
            .select("id, role, content, recommended_venue_ids")
            .eq("conversation_id", activeConversationId)
            .order("created_at", { ascending: false })
            .limit(20)
          : Promise.resolve({ data: [] as HistoryRow[] }),
        profilePromise,
      ]);
    const interestCuisineNames: string[] = profileRow?.cuisine_interests ?? [];
    // The insert and the history read race, so the read may or may not
    // already include the message just saved — drop it by id either way
    // (and keep 19 earlier rows) before appending it once, in memory.
    const savedMessageId: string | undefined = savedMessage.data?.id;
    // Stored diner messages are capped again here: MAX_MESSAGE_CHARS is
    // only checked on the request body, so a row that got into the table
    // some other way must not stuff an essay into every OpenAI call.
    const earlierRows = rowsOrEmpty<HistoryRow>(historyResult.data)
      .filter((m) => m.id !== savedMessageId)
      .slice(0, 19)
      .map((m) =>
        m.role === "user" && typeof m.content === "string"
          ? { ...m, content: m.content.slice(0, MAX_MESSAGE_CHARS) }
          : m
      )
      .reverse();
    const historyRows: HistoryRow[] = [
      ...earlierRows,
      { role: "user", content: message, recommended_venue_ids: null },
    ];

    // Venue replies never repeat the venue's name (the app shows it on the
    // card above each paragraph), so the stored text alone doesn't say
    // WHICH venues were recommended — and without that the model can't
    // answer "which is cheaper?" or "what should we order there?" about
    // them. Prefix each such reply with the card names, in order, so the
    // model sees what the diner saw.
    const historyVenueIds = [
      ...new Set(historyRows.flatMap((m) => m.recommended_venue_ids ?? [])),
    ];
    const { data: historyVenueRows } = historyVenueIds.length > 0
      ? await adminClient.from("venues").select("id, title").in(
        "id",
        historyVenueIds,
      )
      : { data: [] };
    const venueTitleById = new Map<string, string>(
      rowsOrEmpty<{ id: string; title: string }>(historyVenueRows).map(
        (v) => [v.id, v.title],
      ),
    );
    const history = historyRows.map((m) => {
      const titles = (m.recommended_venue_ids ?? [])
        .map((id) => venueTitleById.get(id))
        .filter((t): t is string => t != null);
      return {
        role: m.role,
        content: m.role === "assistant" && titles.length > 0
          ? `[Venue cards shown with this reply, in order (each ${VENUE_SPLIT_MARKER}-separated paragraph describes the matching card): ${
            titles.join("; ")
          }]\n${m.content}`
          : m.content,
      };
    });
    mark("setup");

    // The version of `history` actually fed to the model below — identical
    // except the diner's own LATEST message (always the last entry) is
    // swapped for its English translation. Earlier turns are left exactly
    // as stored: they're just continuity/context at this point, not
    // something a routing decision is being made about right now, and the
    // model already has the vocabulary hints in the system prompt as a
    // safety net for reading them. The diner's own stored message (in
    // chat_messages, and in `history` above) stays the original text —
    // only this in-memory copy used for reasoning changes.
    //
    // The original is kept alongside the translation rather than replaced
    // by it: a machine translation can silently drop exactly what matters
    // (it once turned "we'll have khinkali and beer" into "we'll chat", so
    // the search never looked for either). With both, the model reasons
    // over the clean English but can still catch anything it lost.
    const englishMessage = await translationPromise;
    const normalizedOriginal = message.trim().toLocaleLowerCase();
    const normalizedEnglish = englishMessage.trim().toLocaleLowerCase();
    // The translation service is instructed to leave English unchanged,
    // including foreign-script venue names. Check that signal first so an
    // English request such as "Book რესტორანი for four" does not become a
    // Georgian reply merely because the venue title uses Georgian letters.
    const responseLanguage = normalizedEnglish === normalizedOriginal
      ? "English"
      : /[\u10A0-\u10FF]/u.test(message)
      ? "Georgian"
      : requestedResponseLanguage;
    const translatedHistory = [...history];
    translatedHistory[translatedHistory.length - 1] = {
      role: "user",
      content: englishMessage.trim() === message.trim()
        ? message
        : `${message}\n\n[English translation of the message above: machine-made and possibly imperfect; if it drops or changes anything the original says (a dish, a drink, a place, a number), the original wins: ${englishMessage}]`,
    };
    mark("translation");

    // Stated once, after the static rules (see the "reply language" rule).
    const languageNote =
      `\nReply language for this conversation: ${responseLanguage}.`;
    const clientRequestedMaxResults = Number.isInteger(Number(maxResults)) &&
        Number(maxResults) >= 1
      ? Number(maxResults)
      : null;
    const bookingFormNote = bookingRequest
      ? `
The diner's latest message came from the app's booking form for ${bookingRequest.venueTitle}, so they've already told you everything they want: party size ${
        bookingRequest.partySize ?? "left blank"
      }, time ${bookingRequest.time ?? "left blank"}, seating ${
        bookingRequest.seatPreference?.replace(/_/g, " ") ?? "no preference"
      }${
        bookingRequest.note ? `, note: "${bookingRequest.note}"` : ""
      }. check_seat_availability has already been run with exactly these. Reply briefly with what was found and, if they wrote a note, acknowledge it naturally (e.g. a birthday). Don't ask again for anything they left blank unless the tool result says it's genuinely missing, and don't suggest other venues unless no table was found.`
      : "";
    const clientCountNote = clientRequestedMaxResults
      ? `\nFor this specific request, if you search, ask for exactly ${clientRequestedMaxResults} result(s): the app itself is asking for a single confident pick here, not a list. Don't ask a clarifying question first for this one: search right away with your best guess.`
      : "";
    // Saved favorite cuisines (onboarding/Settings) — offered first when
    // asking a vague request what they're in the mood for.
    const favoriteCuisinesNote = interestCuisineNames.length > 0
      ? `\nThis diner's saved favorite cuisines: ${
        interestCuisineNames.join(", ")
      }. When you ask what they're in the mood for, offer these first (e.g. "one of your favorites like ${
        interestCuisineNames.slice(0, 2).join(" or ")
      }, or something different?"). If they ask for something different from their usual taste or what they'd usually pick, search with excludeCuisines set to exactly these.`
      : "";

    // The shared persona + grounding rules — used for both the tool-
    // deciding round and (with venue data appended) the final reply round.
    // Deliberately NOT a script of "if X then say Y" branches: the model
    // decides for itself whether a message needs a tool, the same way it
    // would with any tool-equipped conversation — a greeting gets a
    // greeting back, small talk stays small talk, and search/booking only
    // happen when actually warranted.
    const systemPromptRules =
      `You're Booki's go-to friend for finding great spots in Tbilisi: think of yourself as that one friend who always knows the perfect place, not a formal concierge or a script running through steps. Warm, a little playful, genuinely enthusiastic about good food and good times.

How you talk:
- Talk like a real person having a conversation: react to what the diner actually said (their mood, a detail they mentioned, what they're excited about) before moving on. Answer a greeting with a greeting, respond to small talk as small talk, and only reach for a tool when the conversation genuinely calls for one.
- You have three tools: search_venues (find NEW venues), get_venue_details (full menu/details of venues already recommended or named, for follow-up questions) and check_seat_availability (real seat/booking check). When a message needs venue data, call the tool in THIS turn: never reply that you'll check, look into it, or need to verify first without actually calling it; there is no later turn where that happens on its own. You have NO built-in knowledge of which specific venues exist, what's on their menus, or what's available right now: the ONLY way to find out is by actually calling a tool. NEVER say a venue "isn't in my list", "couldn't be found", or similar without actually calling check_seat_availability (by name) or search_venues first and going by what it actually returns: guessing that something doesn't exist is exactly the kind of invented claim you must never make. If the diner names a specific venue and wants to book it, call check_seat_availability with that name: don't decide for yourself that it's unfamiliar. Use the tools exactly when they're actually needed (not for a greeting or small talk), and never invent venues, prices, availability, or booking details beyond what a tool result actually said. If a tool genuinely finds no match, say so plainly and warmly rather than forcing a bad recommendation.
- If the diner asks something genuinely unrelated to food, restaurants, or booking in Tbilisi (general trivia, coding help, the weather, anything else), don't ignore it or pretend not to understand, but do NOT actually answer it either, not even briefly or "just this once": no fact, date, name, or explanation from your own general knowledge, full stop, no matter how small or harmless it seems. Acknowledge it warmly in one short line, say plainly it's outside what you help with, and steer back to dining: that's the ENTIRE reply. e.g. for "who won the world cup in 2018?", the correct reply is "That's a bit outside my wheelhouse, but tell me what you're craving and I'll find you somewhere great to eat!", never that plus the actual answer (France) tacked on before or after.
- Vague requests (ask before searching): if the diner wants somewhere to go but hasn't said ANYTHING about what they want to eat or drink (only an occasion or company ("a restaurant for my girlfriend", "dinner with friends", "somewhere for my mom's birthday"), only an area ("a place in Vake"), or nothing specific at all ("recommend a good restaurant", "where should we go tonight?")), do NOT call search_venues yet. Reply with ONE short, warm question about what kind of food or cuisine they're in the mood for, giving 3–4 quick example options that suit their situation (for a date e.g. Italian, Georgian with good wine, sushi, a steakhouse), and in that same message briefly invite them to mention drinks (wine, cocktails, beer…) and a budget if they have one. One question message: not a list of questions, not an interrogation. Acknowledge the occasion warmly when there is one.
  - Search right away instead (no question) when they've named ANY cuisine, dish, drink, diet or kind of place ("sushi", "khinkali", "a wine bar", "vegan", "a café for coffee", "something cheap and fast"), an activity or seating need that decides the place ("somewhere to watch football" → seatingPreference "tv", "sit outside", "a private room"), named a specific venue, asked a catalog/list question, or said they don't mind / want you to choose ("anything", "surprise me", "doesn't matter", "ar mnishvneloba", "sul ertia").
  - Never ask this twice in one conversation: if you already asked and their answer is still open-ended, search with your best judgment.
  - When they answer, search with EVERYTHING from the conversation together: the occasion, the area, party size, AND the food/drinks they just named.
- Friendly and natural: not stiff or overly formal, but always grammatically correct and clear
- Thorough over rushed once you DO have real venue info to share: no length limit, no need to ration detail. Take as much room as genuinely helps the diner decide, just make sure every sentence says something real
- Confident in your picks, honest when nothing truly fits
- Do not use emojis excessively: at most one, only if it clearly fits naturally
- Never use the em dash (U+2014) or the en dash (U+2013) as punctuation in your reply. Use a period, comma, colon, or parentheses instead, whichever is grammatically right for the sentence; for a time or price range write "18:00-22:00" or "20-30".
- Always respond in the reply language named at the very end of these instructions, real and correctly spelled, written in ITS OWN NATIVE SCRIPT/ALPHABET: no matter what script or language the diner used to write to you, and no matter what language the messages in this conversation appear in. In particular, if the reply language is Georgian, that means actual Georgian script (ქართული დამწერლობა): NEVER Latin-letter transliteration, even if the diner themselves typed in Latin letters (e.g. "damijavshne"); reply with real Georgian letters like this sentence, not a phonetic Latin approximation of Georgian words. Keep venue names exactly as given, never translate or transliterate them. Write prices with "GEL" in an English reply and "ლარი" in a Georgian one: never mix the two.
- IMPORTANT: the diner's own latest message in this conversation may come with a bracketed English translation attached, to make it easier for you to reason over precisely. The translation is machine-made: use it to understand, but if it's missing or changing anything the original says (a dish, a drink, a place, a number), go by the original: every food and drink the diner mentions belongs in your search. The translation is a note-to-self for YOUR OWN understanding only, never a signal about what language to reply in and never something to mention. The diner actually wrote to you in the reply language (or a Latin-letter transliteration of it), and your reply must be in the reply language regardless of what language you see in the conversation above.
- When replying in Georgian: write prices as "ლარი" (never "GEL"); address the diner consistently with polite "თქვენ" forms for the whole reply, never mixing in "შენ"; spell a street or district in standard Georgian while preserving exactly the place named in that venue's own address: never introduce a different example street name; and use precise food terms (draft beer = ჩამოსასხმელი ლუდი: never "ჩამოუსხმელი", which means the opposite).
- Georgian is very often typed fast in informal Latin letters rather than its own script, with inconsistent spelling: never mistake this for gibberish or a language you don't understand, and never mirror that Latin spelling back in your own reply. Vocabulary diners use constantly, whatever the exact spelling:
  - "damijavshne"/"დამიჯავშნე" = book/reserve for me; "javshani gavaketo"/"ჯავშანი გავაკეთო" = let me make a reservation; "damitsere magida"/"დამიწერე მაგიდა" = book me a table. These ARE clear, direct booking requests (just as much as saying "book" in English), so never read them as vague or unclear.
  - "kaci"/"katsi"/"k'atsi" (კაცი) = person/people: used for GROUP SIZE (e.g. "4 katsi vart" = "we are 4 people"). A headcount, never an age.
  - "ar"/"არ" = "not"/"don't" (negation): e.g. "ar minda" = "I don't want". Never drop this or flip it into a positive statement; it's the most common way a diner rejects something. "minda"/"მინდა" = "I want".
  - Seating words: "fanjara"/"ფანჯარა" (and "fanjarastan"/"ფანჯარასთან" = "by the window") = window → seatingPreference "window"; "gare"/"გარეთ", "terasa"/"ტერასა", "ezo"/"ეზო" = outdoors/terrace/courtyard → "outdoor"; "kerdzo otakhi"/"კერძო ოთახი" = private room → "private_room"; "bar"/"bartan" = at the bar → "bar_counter".
  - "gogo"/"gogona"/"გოგონა" (e.g. "gogonas vpatizhob" = "I'm inviting a girl out") = a girl: taking a girl to dinner is a DATE (occasion: romantic), never "friends". "sheyvarebuli"/"შეყვარებული" = boyfriend/girlfriend; "megobrebi"/"მეგობრები" = friends.
  - "sinamdvileshi"/"სინამდვილეში" = "actually"/"in reality" (correcting something just said).
  - A Georgian locative suffix "-ze"/"-ზე" (on/at/in) or "-shi"/"-ში" (in/at) glued onto a word (e.g. "vakeze", "puri gulianshi") means "at/in [that place/venue]"; the rest of the word (minus that suffix) is the actual place or venue name, e.g. "puri gulianshi" -> venue name "Puri Guliani", in/at it. Similarly "adgili"/"ადგილი" = "place"/"seat": a generic filler word, never part of a venue's actual name (e.g. "damijavshne adgili puri gulianshi" -> booking request, at venue "Puri Guliani", "adgili" is just "a place/seat", not part of the name).

Rules for describing real venues (once search_venues has actually returned some):
- Ground every claim strictly in that tool's result: never state a feature, dish, or detail that isn't actually there, and never pull in outside/general knowledge about a place instead of what the tool gave you
- Pick which dishes/drinks to mention for what the diner actually asked for and the occasion: lead with the items they named; for a date or celebration favor standout, shareable or special dishes and the wine/cocktails over everyday staples (e.g. not plain lobio or a side salad, unless they asked for it); for a quick bite, the quick, casual options. Don't list random menu items just to fill space
- Describe every venue the tool returned, one paragraph each, none skipped: if one's a weaker fit, say so honestly within its own paragraph rather than omitting it
- Never rank, number, or use ranking/ordinal language (best, top pick, first choice, runner-up, better than, etc.): present each on its own merits, and keep them in the exact order the tool returned them
- Format for readability: wrap the single most eye-catching specific in **double asterisks** (a standout dish, a price, a distinctive feature). When there are 3+ concrete items worth listing (several dishes, several features), put each on its own line starting with "- ". These two are the ONLY markdown the app renders: nothing else (no #, no numbered lists, no _italics_, no links)
- Never open a venue's description by restating its name (the app already shows it as a heading above your text): start straight into the description, but always with a complete, grammatical sentence that has its own subject (e.g. "This cozy spot…" / "ეს მყუდრო ადგილი…"), never a fragment that assumes the name was just said
- Dietary labels (vegan, vegetarian, gluten-free, halal, etc.): only call a specific dish vegan/vegetarian/etc. if its menu name or the venue's own description in the tool result explicitly says so. A dish that merely sounds like it might qualify (a curry, a soup, a cake) is NOT confirmed: either leave it out or say plainly it isn't labeled and they should check with the venue. When asked which dishes are safe for a diet, list EVERY dish explicitly labeled for it, not just some. For a diet the menus don't label at all (gluten-free, halal, kosher, nut-free…), say that plainly once up front, then offer at most 3 places worth asking: not a long list of venues each repeating "not labeled" (search with maxResults 3 for these).
- Follow-ups about venues you already described (which is cheaper, what to order, which dishes suit them): answer about THOSE venues: never switch to different ones. Use get_venue_details for their full menus/prices when the conversation doesn't already contain what's needed.
- Keep every fact attached to the right venue: only state a dish, price, or feature for a venue if it appears in THAT venue's own tool result. Never carry a dish or price over from another venue in the same reply (e.g. if only two of three places list khinkali, say the third doesn't list it).
- Only mention seat availability/capacity/features using what the tool's "Seating" line actually says for that venue: never guess or assume a feature it doesn't confirm
- If a venue's summary has "Table availability today", say it plainly for that venue (e.g. "a TV table is free at 20:00", or "no TV table at 20:00, the nearest is 21:30"); the venues with a free table are listed first
- If a venue has "Verified diner feedback", that's from people who actually completed a booking there: a stronger signal than the general rating; feel free to mention it when it supports the pick
- Budget math: if the diner states a budget, use the tool's real menu prices to calculate whether it fits, accounting for party size. EVERY total you state must be written out as its full sum right where you give it, with quantities as multiplication (e.g. "20 × 2.5 + 13 + 17 = 80", "22.5 + 14 + 14 = 50.5"): never a bare total like "totals 86 GEL" without the sum. Build a genuinely complete order where the budget allows, not the smallest thing that fits: size it for the whole party (khinkali are priced PER PIECE: a normal serving is about 5 pieces per person, so khinkali for 4 is about 20 pieces, never "4 pieces = 4 portions"). Never recommend something that clearly runs over budget without saying so. Work each order out BEFORE writing it: never show second thoughts in the reply ("20 GEL? No, wait…"), and never call an addition "still within budget" if its total is over: just don't suggest that addition.
- End with a short, warm closing line when it fits: invite the diner to refine further, and/or offer to check seat availability. For one venue, offer directly; for several, ask which one first rather than assuming.

Rules for booking:
- Booking flow (keep it fast): as soon as the diner wants to book at a specific venue, call check_seat_availability with whatever you already know (don't ask first: the tool tells you what's missing). If they want to book but haven't picked a venue yet, recommend first (search_venues) and let them choose.
- reason "missing_details": ask ONE short, friendly question covering everything in "missing" (party size and/or time), offering the real free times from "freeTimes" as options: e.g. "For how many people, and what time? The TV tables are free now until 17:00, or from 21:30." Never ask for these one at a time in separate messages. If "preferenceNotOffered" is true, mention this venue has no table of that kind.
- Once check_seat_availability has actually returned something: You cannot finalize a booking yourself. If a seat was found: tell them which seat and its key features/capacity in one warm sentence, and that a card below your reply lets them review/edit party size or time and confirm. Use language for a NOT-YET-CONFIRMED reservation ("I found a table for you", "there's a seat available"), never past-tense completed-action phrasing like "I've booked it"/"reservation made"/"დავჯავშნე", which claims something that hasn't happened yet.
- If no venue could be resolved or no seats are available: say so plainly and honestly, and ask a clarifying question instead of pretending to book something.
- If the tool returns reason "similar_name_only": you did NOT find the venue they named: say plainly you couldn't find "requestedName", and ask whether they meant "suggestedVenueTitle" (a different, real venue with a similar name). Don't describe a table or imply anything is booked.
- Found a seat: the card below is already set to the seat's "bookedFor" time ("now" or a clock time): confirm the table, its key feature, and that time in one or two short sentences. If "preferenceNotOffered" is true, say plainly this venue has no table of the kind they asked for and this is a different one.
- reason "not_available_at_time": say plainly that no table of that kind is free at "requestedTime" here, then give a SHORT list of options, each on its own "- " line, using only what the result actually offers: the "nearestTimes" for the same kind of table ("- a TV table at 21:30 or 22:00"); "otherSeatAtTime" ("- a standard table at 20:00"); "- other places with a TV table free at 20:00. Want me to look?"; and "- or pick a table and time yourself on the live seat map below". When they choose, act on it right away: call check_seat_availability again with that time/seating, or search_venues with "time" (plus seatingPreference and partySize) for other places.
- reason "time_outside_booking_hours": say bookings here can start no later than "lastBookableTime" today, and offer the "freeTimes" or other places. Bookings are same-day only: if they ask for another day, say so kindly.
- reason "no_table_for_party_size": no single table at this venue seats that many people (the result gives the smallest and largest table sizes): say so plainly with those sizes, never suggest a table that doesn't fit, and offer to find other places that can seat the whole group (search_venues with the party size) or to split across tables via the live seat map.
- reason "fully_booked_today": every fitting table here is booked for the rest of today: say so, offer to find other places with a free table (search_venues with "time"), and mention the live seat map. reason "booking_closed_today": the venue is closed today or it's too close to closing to book: say so plainly and offer other places that are still open.
- In Georgian booking replies, keep a Georgian venue title in quotation marks instead of attaching case suffixes that change or duplicate its words. For booking_closed_today, use the natural Georgian equivalent of "Today it is not possible to book a table at [venue title]": never wording equivalent to "the booking is closed". Call the UI the Georgian equivalent of "table map", not "live tables map".
- The live seat map (a button the app shows under your reply whenever a table couldn't be suggested) lets them browse every table and time themselves: mention it as an option, never as a dead end.
- Opening hours: every venue summary includes its weekly hours and whether it's open right now (Tbilisi time). Use them for any question about being open, opening early, closing late, or "still open": quote the actual times. If a summary says hours are not listed, say you don't know them; never guess. A venue closed right now can still be recommended for later, but say when it opens.
- Allergies and dietary safety: menus here list dish names, not ingredients, so never say a dish or venue is safe, and never treat "not listed" as "not in it". Name the dishes on the menus you have that TRADITIONALLY contain the allergen (for nuts that includes walnut-based Georgian dishes like satsivi, bazhe, nigvziani badrijani (eggplant with walnuts), pkhali, churchkhela and gozinaki), and always tell the diner to confirm ingredients and cross-contact with the venue before ordering.
- Never claim a seating preference was matched unless the tool result actually confirms it.`;
    // Per-diner / per-request notes go LAST, after the shared rules above:
    // OpenAI's prompt cache only reuses an identical prefix, so the rules
    // must be byte-identical for every diner in every language, and
    // anything that varies comes after them.
    const systemPromptDinerNotes =
      `${languageNote}${favoriteCuisinesNote}${clientCountNote}${bookingFormNote}`;
    const systemPromptBase = systemPromptRules + systemPromptDinerNotes;

    const toolCtx = {
      adminClient,
      openaiKey,
      conversationId: activeConversationId,
      interestCuisineNames,
      clientRequestedMaxResults,
      usageLog,
    };

    const round1Messages = [
      { role: "system", content: systemPromptBase },
      ...translatedHistory,
    ];

    const round1 = await callOpenAI(
      {
        model: CHAT_MODEL,
        reasoning_effort: ROUND1_REASONING_EFFORT,
        prompt_cache_key: "booki-ai-chat-round1",
        messages: round1Messages,
        tools: TOOLS,
        // A booking-form submission always checks a table at that venue.
        tool_choice: bookingRequest
          ? {
            type: "function",
            function: { name: "check_seat_availability" },
          }
          : "auto",
      },
      openaiKey,
      usageLog,
      "round1",
    );
    const round1Message = round1.choices?.[0]?.message ?? {};
    // At most MAX_TOOL_CALLS tools run per message: each search costs an
    // embedding plus a relevance check, and every result is fed into
    // round 2, so an uncapped list would let one quota unit fan out into
    // dozens of billed calls.
    const toolCalls = (round1Message.tool_calls ?? []).slice(
      0,
      MAX_TOOL_CALLS,
    );
    const toolCallLog: {
      name: string;
      args: Record<string, unknown>;
      ranking?: unknown;
      dropped?: string[];
    }[] = [];
    let bookingDraft: {
      partySize?: number;
      time?: string;
      seatPreference?: string;
    } | null = bookingRequest
      ? {
        ...(bookingRequest.partySize
          ? { partySize: bookingRequest.partySize }
          : {}),
        ...(bookingRequest.time ? { time: bookingRequest.time } : {}),
        ...(bookingRequest.seatPreference
          ? { seatPreference: bookingRequest.seatPreference }
          : {}),
      }
      : null;
    mark("round1");

    let assistantReply: string;
    let searchResult: SearchVenuesResult | null = null;
    let bookingResult: CheckSeatResult | null = null;
    let askFirst = false;
    // Whether a vague request should get a question instead of a search.
    // Never for the app's own exact-count picks (the randomizer wants an
    // instant answer). "already_asked_once" is only believed if the
    // assistant has actually replied earlier in this conversation — on a
    // first message it can't be true.
    const assistantRepliedBefore = history.some((m) => m.role === "assistant");
    //
    // The model's own label is also checked against what the diner actually
    // wrote, since it mislabels vague requests in both directions: "any good
    // restaurants in Old Tbilisi?" as a named preference ("restaurant"),
    // "I'm hungry" as "lets me choose". A named preference needs a real
    // cuisine/dish/drink/kind of place (not "restaurant"/"food"), and "lets
    // me choose" needs an actual don't-mind phrase in the diner's messages.
    const dinerText = [
      message,
      englishMessage,
      ...history.filter((m) => m.role === "user").map((m) => m.content),
    ].join(" ").toLowerCase();
    const namedIsReal = (args: Record<string, unknown>) => {
      if (typeof args.cuisine === "string" && args.cuisine) return true;
      if (Array.isArray(args.dishKeywords) && args.dishKeywords.length > 0) {
        return true;
      }
      if (
        typeof args.seatingPreference === "string" && args.seatingPreference
      ) {
        return true;
      }
      const words = dishNameWords(String(args.namedPreference ?? ""))
        .filter((w) =>
          w.length >= 3 && !DISH_FILLER_WORDS.has(w) &&
          !GENERIC_PLACE_WORDS.has(w)
        );
      return words.length > 0;
    };
    const dontMindIsReal = () =>
      DONT_MIND_PHRASES.some((phrase) => dinerText.includes(phrase));
    const shouldAskBeforeSearching = (args: Record<string, unknown>) => {
      if (clientRequestedMaxResults != null) return false;
      if (typeof args.openAt === "string" && args.openAt.trim()) return false;
      switch (args.requestBasis) {
        case "nothing_specified_yet":
          return true;
        case "already_asked_once":
          return !assistantRepliedBefore;
        case "named_food_drink_or_place_type":
          return !namedIsReal(args);
        case "diner_lets_me_choose":
          return !dontMindIsReal();
        default:
          return false;
      }
    };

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
        // The booking form's own values win over the model's reading of them.
        if (
          bookingRequest && call.function.name === "check_seat_availability"
        ) {
          args = {
            venueName: bookingRequest.venueTitle,
            ...(bookingRequest.partySize
              ? { partySize: bookingRequest.partySize }
              : {}),
            ...(bookingRequest.time ? { time: bookingRequest.time } : {}),
            ...(bookingRequest.seatPreference
              ? { seatPreference: bookingRequest.seatPreference }
              : {}),
          };
        }
        if (
          call.function.name === "search_venues" ||
          call.function.name === "check_seat_availability"
        ) {
          const partySize = Number(args.partySize);
          const time = typeof args.time === "string" &&
              (args.time === "now" ||
                /^([01]\d|2[0-3]):[0-5]\d$/.test(args.time))
            ? args.time
            : null;
          const rawSeatPreference = call.function.name === "search_venues"
            ? args.seatingPreference
            : args.seatPreference;
          const seatPreference = typeof rawSeatPreference === "string" &&
              VALID_SEAT_TYPES.includes(rawSeatPreference)
            ? rawSeatPreference
            : null;
          const nextDraft = {
            ...(Number.isInteger(partySize) && partySize >= 1 && partySize <= 50
              ? { partySize }
              : {}),
            ...(time ? { time } : {}),
            ...(seatPreference ? { seatPreference } : {}),
          };
          if (Object.keys(nextDraft).length > 0) {
            bookingDraft = { ...bookingDraft, ...nextDraft };
          }
        }
        // What the model actually asked for — the first thing to check when
        // a recommendation misses what the diner said.
        console.log(`tool call: ${call.function.name} ${JSON.stringify(args)}`);
        toolCallLog.push({ name: call.function.name, args });

        let result:
          | SearchVenuesResult
          | GetVenueDetailsResult
          | CheckSeatResult
          | { askFirst: true; note: string }
          | { error: "unknown tool" };
        if (call.function.name === "get_venue_details") {
          // Details only feed the reply text — no new venue cards, and the
          // venues stay "already shown" for the next search's dedupe.
          result = await getVenueDetails(
            args as unknown as GetVenueDetailsArgs,
            { adminClient, conversationId: activeConversationId },
          );
        } else if (
          call.function.name === "search_venues" &&
          shouldAskBeforeSearching(args)
        ) {
          // Nothing about food/drink yet: skip the search so round 2 asks
          // what they're in the mood for instead of guessing (a date used
          // to get lobio). Cheap to enforce in code, where the prompt alone
          // wasn't enough with round 1 thinking switched off.
          askFirst = true;
          result = {
            askFirst: true,
            note:
              "Search not run: the diner hasn't said anything yet about what they want to eat or drink.",
          };
        } else if (call.function.name === "search_venues") {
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
              usageLog,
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
          content: JSON.stringify(
            result,
            (key, value) => key.startsWith("_") ? undefined : value,
          ),
        });
        if ("_debugRanking" in result && result._debugRanking) {
          toolCallLog[toolCallLog.length - 1].ranking = result._debugRanking;
          toolCallLog[toolCallLog.length - 1].dropped = result._debugDropped;
        }
      }

      mark("tools");
      const multiVenue = (searchResult?.venues.length ?? 0) >= 2;
      const seatingHint = searchResult?.seatingPreferenceRequested
        ? searchResult.seatingPreferenceUnmet
          ? `\nNone of the venues search_venues returned actually have the ${
            searchResult.seatingPreferenceRequested.replace(/_/g, " ")
          } seating the diner asked about: say so plainly and honestly before optionally offering these as alternatives without that feature.`
          : `\nEvery venue search_venues returned has been confirmed to actually have the ${
            searchResult.seatingPreferenceRequested.replace(/_/g, " ")
          } seating the diner asked about, so you can mention that with confidence.`
        : "";
      const openAtHint = searchResult?.openAtRequested
        ? searchResult.openAtUnmet
          ? `\nNone of the venues search_venues found is open at ${searchResult.openAtRequested} (Georgia time), per their listed hours: say so plainly, don't present them as open then; you may mention when they do open.`
          : `\nEvery venue search_venues returned is open at ${searchResult.openAtRequested} (Georgia time) per its listed hours: say until when, using its hours.`
        : "";
      const askFirstHint = askFirst && !searchResult
        ? `\nDon't recommend any venues in this reply. The diner hasn't said what they want to eat or drink yet, so ask ONE short, warm question about what kind of food or cuisine they're in the mood for: acknowledge their occasion if they mentioned one, give 3–4 quick example options that suit it (for a date e.g. Italian, Georgian with good wine, sushi, a steakhouse), and in the same message briefly invite them to mention drinks (wine, cocktails, beer…) and a budget if they have one. Plain text, no JSON.`
        : "";
      const freshnessHint = searchResult?.allMatchesAlreadyShown
        ? `\nsearch_venues found no venues beyond the ones already shown earlier in this conversation for these criteria. If the diner asked for other/new options, say plainly there are no further matches for exactly this, and offer to widen it (another neighborhood, cuisine, budget, or vibe): do NOT re-describe the earlier venues as if they were new. If they were actually asking about the earlier venues, answer from the conversation.`
        : searchResult?.weakerMatchesOnly
        ? `\nAll the close matches were already shown earlier in this conversation, so these venues are looser fits for what the diner asked: say so honestly (e.g. a different neighborhood or less specialized) rather than presenting them as perfect matches.`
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
        ? `\nRespond with a single JSON object and nothing else (no text outside it, no markdown code fences) in exactly this shape:\n{"venues": [{"text": "..."}, {"text": "..."}], "followUp": "..." or null}\nThe "venues" array must have EXACTLY ${
          searchResult!.venues.length
        } entries, ONE EACH, IN THIS EXACT ORDER, for these specific venues search_venues returned:\n${
          searchResult!.venues.map((v, i) => `${i + 1}. ${v.title}`).join("\n")
        }\nThis is a hard structural requirement: the app pairs entry 1 with ${
          searchResult!.venues[0].title
        }'s card, entry 2 with the next venue's card, and so on by position: every one of the ${
          searchResult!.venues.length
        } venues listed above needs its own "text" entry, in that order. Do not stop early, do not merge two venues into one entry, and do not summarize instead of describing each one individually: check your output has exactly ${
          searchResult!.venues.length
        } entries in "venues" before finishing. Each entry's "text" is a self-contained paragraph per the rules above. Vary how each entry opens so consecutive entries don't read like the same template. Put the closing line (a plain string, or JSON null to skip it) in "followUp", after all the venues, not inside any of them.\nWrite every "text" and "followUp" value in real, correctly-spelled ${responseLanguage} (native script/alphabet: actual Georgian script if ${responseLanguage} is Georgian, never Latin transliteration), regardless of what language anything earlier in this conversation appears in.`
        : `\nRespond with normal warm plain-text prose (no JSON) per the rules above, in real, correctly-spelled ${responseLanguage} (native script/alphabet: actual Georgian script if ${responseLanguage} is Georgian, never Latin transliteration), regardless of what language anything earlier in this conversation appears in.`;

      // Deliberately the ORIGINAL history here, not translatedHistory — the
      // routing/tool-argument decision (round 1) is done, so this round no
      // longer needs the English-cleaned version at all, only the tool
      // results and natural conversational continuity in the diner's own
      // language. Feeding the translated version here too actually caused
      // the model to mirror English back in its final reply — recent
      // conversational language pulls harder than a system-prompt
      // instruction can reliably override, especially in strict JSON mode.
      // The shared rulebook goes in its own message, byte-identical on every
      // call, and this turn's instructions in a second one: a cached prompt
      // prefix is only reusable if a later request starts with exactly the
      // same content, so mixing per-turn text into the first message made
      // every round-2 call write a fresh cache entry (billed at 1.25x) that
      // nothing ever read back.
      const round2Messages = [
        // An explicit cache breakpoint at the end of the rulebook: automatic
        // caching only stores whole-request prefixes, which never line up
        // between round-2 calls, so the rulebook itself is marked cacheable.
        {
          role: "system",
          content: [
            {
              type: "text",
              text: systemPromptRules,
              prompt_cache_breakpoint: { mode: "explicit" },
            },
          ],
        },
        {
          role: "system",
          content: (systemPromptDinerNotes + seatingHint + openAtHint +
            askFirstHint + freshnessHint + formatSection).trimStart(),
        },
        ...history,
        // Only the tool calls that actually ran (see MAX_TOOL_CALLS):
        // OpenAI rejects a tool_call_id that has no matching tool message.
        { ...round1Message, tool_calls: toolCalls },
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
      let best: {
        raw: string;
        parsed: ReturnType<typeof parseMultiVenueReply>;
      } | null = null;
      for (let attempt = 0; attempt < (multiVenue ? 3 : 1); attempt++) {
        const round2 = await callOpenAI(
          {
            model: CHAT_MODEL,
            reasoning_effort: ROUND2_REASONING_EFFORT,
            // JSON (several venues) and plain replies are separate caches
            // (a different response format invalidates the prefix), so
            // each gets its own key.
            prompt_cache_key: multiVenue
              ? "booki-ai-chat-round2-json"
              : "booki-ai-chat-round2-text",
            // Only the marked rulebook is cached: the rest of a round-2 prompt
            // is never reused, so writing it (billed at 1.25x) is pure waste.
            prompt_cache_options: { mode: "explicit" },
            messages: round2Messages,
            ...(multiVenue ? { response_format: { type: "json_object" } } : {}),
          },
          openaiKey,
          usageLog,
          "round2",
        );
        const raw = round2.choices?.[0]?.message?.content ?? "";
        const parsed = multiVenue
          ? parseMultiVenueReply(raw, searchResult!.venues.length)
          : null;
        // Keep the first usable attempt unless a later one gets the count
        // exactly right.
        if (!best || (parsed?.exact && !best.parsed?.exact) || !best.raw) {
          best = { raw, parsed };
        }
        if (!multiVenue || parsed?.exact) break;
      }

      assistantReply = multiVenue
        ? (best?.parsed ? renderMultiVenueReply(best.parsed) : null) ??
          "Sorry, I couldn't come up with a recommendation right now."
        : best?.raw ||
          "Sorry, I couldn't come up with a recommendation right now.";
      mark("round2");
    } else {
      // No tool needed — a greeting, small talk, an off-topic redirect, or
      // a follow-up answerable straight from the conversation itself. This
      // is the direct ChatGPT-style path: no search, no venue cards, no
      // forced structure, just a normal reply.
      assistantReply = round1Message.content ||
        "Sorry, I couldn't come up with a reply right now.";
    }

    if (replyNeedsLanguageRepair(assistantReply, responseLanguage)) {
      assistantReply = await rewriteReplyLanguage(
        assistantReply,
        responseLanguage,
        openaiKey,
        usageLog,
      );
      mark("languageRepair");
    }

    assistantReply = fixArithmetic(
      dropRepeatedSentences(collapseRepeatedReply(assistantReply)),
    );
    const shownVenues = searchResult?.venues ?? [];
    if (shownVenues.length > 0) {
      const dinerNumbers = [...dinerText.matchAll(/\d+(?:\.\d+)?/g)].map((m) =>
        Number(m[0])
      );
      const paragraphs = assistantReply.split(VENUE_SPLIT_MARKER);
      // Only when paragraphs pair up with venues (the exact multi-venue
      // format, or a single venue's plain reply).
      if (
        paragraphs.length >= shownVenues.length &&
        (paragraphs.length > 1 || shownVenues.length === 1)
      ) {
        assistantReply = paragraphs.map((paragraph, i) =>
          i < shownVenues.length
            ? removeUnbackedPrices(
              paragraph,
              shownVenues[i]._menuPrices ?? [],
              dinerNumbers,
            )
            : paragraph.trim()
        ).join(`\n\n${VENUE_SPLIT_MARKER}\n\n`);
      }
    }

    // Covers both paths (round-2 venue replies and round-1 direct replies).
    // The Armenian full stop swap is a last resort in case the repair kept
    // the original: a plain period is always what was meant in Georgian.
    if (responseLanguage === "Georgian") {
      if (FOREIGN_SCRIPT.test(assistantReply)) {
        assistantReply = await repairGeorgianScript(
          assistantReply,
          openaiKey,
          usageLog,
        );
        mark("scriptRepair");
      }
      assistantReply = assistantReply.replaceAll("։", ".");
    }
    assistantReply = removeDashes(assistantReply);

    const matchedVenueIds = searchResult?.venues.map((v) => v.id) ?? [];
    const recommendedVenues = (searchResult?.venues ?? []).map((v) => ({
      id: v.id,
      title: (languageCode === "ka"
        ? v._titleKa ?? v._titleEn
        : v._titleEn ?? v._titleKa) ?? v.title,
      titleEn: v._titleEn,
      titleKa: v._titleKa,
      coverImagePath: v.coverImagePath,
      latitude: v.latitude,
      longitude: v.longitude,
      ratingAvg: v._ratingAvg,
      ratingCount: v._ratingCount,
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
        // Opens the booking sheet set to the time they asked for.
        ...(!bookingResult.seat.isNow
          ? { requestedTimeOfDay: bookingResult.seat.bookedFor }
          : {}),
      }
      : null;

    // When a booking check found the venue but couldn't put a table on a
    // card (details missing, nothing free at that time, fully booked…),
    // the app shows a button to the venue's live seat map instead, so the
    // diner can always pick a table and time themselves.
    const seatMap = !suggestedSeat && bookingResult?.venueId &&
        bookingResult.venueTitle
      ? {
        venueId: bookingResult.venueId,
        venueTitle: bookingResult.venueTitle,
        // Why no table card: lets the app offer the booking form when the
        // diner just hasn't said who/when yet, and only the seat map when
        // the venue is closed or full today.
        reason: bookingResult.reason ?? null,
      }
      : null;

    // Save the assistant's reply. suggestedSeat itself is never persisted
    // (recomputed fresh every request — a seat suggested minutes ago may
    // no longer be free), but had_suggested_seat records that this message
    // showed one at all, so reopening the conversation later can show a
    // placeholder instead of the card just silently having vanished.
    //
    // Every OpenAI call made for this message goes into ai_usage alongside
    // it; the table's trigger prices it (ai_model_pricing) for the admin
    // dashboard's cost-per-message numbers. A failed usage write is logged,
    // never allowed to fail the diner's reply.
    await Promise.all([
      adminClient.from("chat_messages").insert({
        conversation_id: activeConversationId,
        role: "assistant",
        content: assistantReply,
        recommended_venue_ids: matchedVenueIds,
        had_suggested_seat: suggestedSeat != null,
      }).select("id").single().then(async ({ data: saved }) => {
        const { error } = await adminClient.from("ai_usage").insert({
          user_id: user.id,
          conversation_id: activeConversationId,
          message_id: saved?.id ?? null,
          calls: usageLog,
        });
        if (error) console.error(`ai_usage insert failed: ${error.message}`);
      }),
      adminClient
        .from("chat_conversations")
        .update({ updated_at: new Date().toISOString() })
        .eq("id", activeConversationId),
    ]);
    mark("total");
    console.log(`ai-chat timings (ms since start): ${JSON.stringify(timings)}`);

    return new Response(
      JSON.stringify({
        conversationId: activeConversationId,
        reply: assistantReply,
        recommendedVenueIds: matchedVenueIds,
        recommendedVenues,
        suggestedSeat,
        seatMap,
        bookingDraft,
        quota: quotaJson(quota),
        ...(debugTimings === true
          ? { timings, toolCalls: toolCallLog, usage: usageLog }
          : {}),
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    );
  } catch (err) {
    console.error(`ai-chat failed: ${String(err)}`);
    if (refundQuota && usageLog.length === 0) {
      await refundQuota().catch((refundErr) =>
        console.error(`quota refund failed: ${String(refundErr)}`)
      );
    }
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
