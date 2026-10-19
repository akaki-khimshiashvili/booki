// Live end-to-end check of the app's Randomizer → BookiAI flow.
//
// Builds exactly the prompts the Flutter Randomizer sends (from the app's
// own ARB strings, both languages), sends each through the deployed
// ai-chat function with maxResults: 1 like the app does, then checks the
// answer against real Supabase data: one card, an active venue in a
// randomizable category, the requested district / cuisine / interests
// respected (or deliberately avoided for "Something different"), a real
// dish from that venue's menu suggested, the reply in the right script.
//
// Usage (test-user credentials as in README.md):
//   deno run --allow-env --allow-net --allow-read --env-file=.env \
//     supabase/functions/ai-chat/evaluation/run_randomizer.ts [--repeat=2]
import { accessToken, env, restGet, sendMessage } from "./live_client.ts";
import type { ChatResponse } from "./types.ts";

type Lang = "en" | "ka";

interface VenueRow {
  id: string;
  title: string;
  primary_category: string;
  district_id: string | null;
  district_name: string | null;
  cuisines: string[] | null;
  is_open?: boolean;
}

interface DishRow {
  venue_id: string;
  name: string;
}

const randomizable = new Set(["restaurant", "cafe"]);

function numberArg(name: string, fallback: number): number {
  const v = Deno.args.find((a) => a.startsWith(`--${name}=`))?.split("=")[1];
  const n = Number(v);
  return Number.isInteger(n) && n > 0 ? n : fallback;
}

function arb(lang: Lang): Record<string, string> {
  const path = new URL(`../../../../lib/l10n/app_${lang}.arb`, import.meta.url);
  return JSON.parse(Deno.readTextFileSync(path));
}

function fill(template: string, values: Record<string, string>): string {
  return template.replace(/\{(\w+)\}/g, (_, k) => values[k] ?? `{${k}}`);
}

function formatEnumLabel(v: string): string {
  return v.split("_").map((w) => w[0].toUpperCase() + w.slice(1)).join(" ");
}

/// Mirrors _buildVenuePrompt in randomizer_dialog.dart.
function venuePrompt(
  s: Record<string, string>,
  scope: "other" | "myInterests" | "select",
  opts: { interests: string[]; cuisines: string[]; districts: string[] },
): string {
  const clauses = [s.randomizerPromptVenueBase];
  if (scope === "myInterests" && opts.interests.length) {
    clauses.push(s.randomizerPromptCuisineInterests);
  } else if (scope === "other") {
    clauses.push(s.randomizerPromptCuisineOther);
  } else if (scope === "select" && opts.cuisines.length) {
    clauses.push(
      fill(s.randomizerPromptCuisineSelected, {
        cuisines: opts.cuisines.map(formatEnumLabel).join(
          ` ${s.randomizerPromptJoinOr} `,
        ),
      }),
    );
  }
  if (opts.districts.length) {
    clauses.push(
      fill(s.randomizerPromptDistricts, {
        districts: opts.districts.join(` ${s.randomizerPromptJoinOr} `),
      }),
    );
  }
  return `${clauses.join(" ")}. ${s.randomizerPromptVenueFoodSuffix}`;
}

interface Case {
  id: string;
  lang: Lang;
  interests: string[];
  message: string;
  kind: "venue" | "food";
  scope?: "other" | "myInterests" | "select" | "none";
  districtIds?: string[];
  cuisines?: string[];
  foodVenueId?: string;
}

interface Check {
  name: string;
  ok: boolean;
  soft?: boolean;
  detail?: string;
}

const georgian = /[Ⴀ-ჿ]/;

async function main() {
  const url = env("SUPABASE_URL")!.replace(/^"|"$/g, "");
  const anon = env("SUPABASE_ANON_KEY")!.replace(/^"|"$/g, "");
  const token = await accessToken(url, anon);
  const userId = JSON.parse(atob(token.split(".")[1])).sub as string;
  const repeat = numberArg("repeat", 2);

  const rpc = async <T>(fn: string, params: Record<string, unknown>) => {
    const r = await fetch(`${url}/rest/v1/rpc/${fn}`, {
      method: "POST",
      headers: {
        apikey: anon,
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(params),
    });
    if (!r.ok) throw new Error(`${fn} failed (${r.status}): ${await r.text()}`);
    return await r.json() as T;
  };
  const setInterests = async (interests: string[]) => {
    const r = await fetch(`${url}/rest/v1/profiles?id=eq.${userId}`, {
      method: "PATCH",
      headers: {
        apikey: anon,
        Authorization: `Bearer ${token}`,
        "Content-Type": "application/json",
        Prefer: "return=minimal",
      },
      body: JSON.stringify({ cuisine_interests: interests }),
    });
    if (!r.ok) throw new Error(`profile update failed: ${await r.text()}`);
  };

  const venuesEn = await rpc<VenueRow[]>("get_venues", { lang: "en" });
  const venuesKa = await rpc<VenueRow[]>("get_venues", { lang: "ka" });
  const byId = new Map(venuesEn.map((v) => [v.id, v]));
  const pool = venuesEn.filter((v) => randomizable.has(v.primary_category));
  const dishes = await restGet<DishRow[]>(url, anon, token, "venue_dishes", {
    select: "venue_id,name",
  });
  const dishesByVenue = new Map<string, string[]>();
  for (const d of dishes) {
    dishesByVenue.set(d.venue_id, [
      ...(dishesByVenue.get(d.venue_id) ?? []),
      d.name,
    ]);
  }

  // Real districts / cuisines with the most randomizable venues, so every
  // scoped prompt is actually satisfiable.
  const count = (keys: (string | null)[]) => {
    const m = new Map<string, number>();
    for (const k of keys) if (k) m.set(k, (m.get(k) ?? 0) + 1);
    return [...m.entries()].sort((a, b) => b[1] - a[1]);
  };
  const topDistricts = count(pool.map((v) => v.district_id)).slice(0, 2)
    .map(([id]) => id);
  const topCuisines = count(pool.flatMap((v) => v.cuisines ?? [])).map((
    [c],
  ) => c);
  const interest = topCuisines[0];
  const [cuisineA, cuisineB] = [topCuisines[1], topCuisines[2]];
  const districtName = (id: string, lang: Lang) =>
    (lang === "en" ? venuesEn : venuesKa).find((v) => v.district_id === id)
      ?.district_name ?? id;

  console.log(
    `Pool: ${pool.length} restaurants/cafes of ${venuesEn.length} venues · ` +
      `districts used: ${
        topDistricts.map((d) => districtName(d, "en")).join(", ")
      } · interest: ${interest} · chosen cuisines: ${cuisineA}, ${cuisineB}\n`,
  );

  const en = arb("en"), ka = arb("ka");
  const cases: Case[] = [];
  const add = (c: Omit<Case, "id">, times = 1) => {
    for (let i = 0; i < times; i++) {
      cases.push({ ...c, id: `${c.lang}:${c.scope ?? c.kind}#${cases.length + 1}` });
    }
  };
  const vp = (
    lang: Lang,
    scope: "other" | "myInterests" | "select",
    o: { interests: string[]; cuisines: string[]; districts: string[] },
  ) => venuePrompt(lang === "en" ? en : ka, scope, o);
  const dn = (ids: string[], lang: Lang) =>
    ids.map((d) => districtName(d, lang));

  // Venue tab.
  add({
    lang: "en",
    kind: "venue",
    scope: "other",
    interests: [interest],
    message: vp("en", "other", {
      interests: [interest],
      cuisines: [],
      districts: [],
    }),
  }, repeat + 1);
  add({
    lang: "en",
    kind: "venue",
    scope: "other",
    interests: [interest],
    districtIds: [topDistricts[0]],
    message: vp("en", "other", {
      interests: [interest],
      cuisines: [],
      districts: dn([topDistricts[0]], "en"),
    }),
  }, repeat);
  add({
    lang: "en",
    kind: "venue",
    scope: "myInterests",
    interests: [interest],
    message: vp("en", "myInterests", {
      interests: [interest],
      cuisines: [],
      districts: [],
    }),
  }, repeat);
  add({
    lang: "en",
    kind: "venue",
    scope: "select",
    interests: [],
    cuisines: [cuisineA, cuisineB],
    message: vp("en", "select", {
      interests: [],
      cuisines: [cuisineA, cuisineB],
      districts: [],
    }),
  }, repeat);
  add({
    lang: "en",
    kind: "venue",
    scope: "select",
    interests: [],
    cuisines: [cuisineA],
    districtIds: topDistricts,
    message: vp("en", "select", {
      interests: [],
      cuisines: [cuisineA],
      districts: dn(topDistricts, "en"),
    }),
  });
  add({
    lang: "en",
    kind: "venue",
    scope: "none",
    interests: [],
    message: vp("en", "myInterests", {
      interests: [],
      cuisines: [],
      districts: [],
    }),
  }, repeat);
  // Georgian.
  add({
    lang: "ka",
    kind: "venue",
    scope: "other",
    interests: [interest],
    districtIds: [topDistricts[0]],
    message: vp("ka", "other", {
      interests: [interest],
      cuisines: [],
      districts: dn([topDistricts[0]], "ka"),
    }),
  });
  add({
    lang: "ka",
    kind: "venue",
    scope: "select",
    interests: [],
    cuisines: [cuisineA],
    message: vp("ka", "select", {
      interests: [],
      cuisines: [cuisineA],
      districts: [],
    }),
  });
  // Food tab — venues that actually have a menu.
  const withMenu = pool.filter((v) => (dishesByVenue.get(v.id)?.length ?? 0));
  const pickFood = [...withMenu].sort(() => Math.random() - 0.5).slice(0, 4);
  pickFood.forEach((v, i) => {
    const lang: Lang = i === 3 ? "ka" : "en";
    const title = lang === "ka"
      ? venuesKa.find((k) => k.id === v.id)?.title ?? v.title
      : v.title;
    add({
      lang,
      kind: "food",
      interests: [],
      foodVenueId: v.id,
      message: fill((lang === "en" ? en : ka).randomizerPromptFoodAtVenue, {
        venueTitle: title,
      }),
    });
  });

  // The bulk dish read above is capped at PostgREST's max-rows, so check
  // each picked venue's menu with its own query.
  const menuCache = new Map<string, string[]>();
  const menuOf = async (venueId: string) => {
    if (!menuCache.has(venueId)) {
      const rows = await restGet<DishRow[]>(url, anon, token, "venue_dishes", {
        select: "venue_id,name",
        venue_id: `eq.${venueId}`,
      });
      menuCache.set(venueId, rows.map((r) => r.name));
    }
    return menuCache.get(venueId)!;
  };

  let currentInterests: string | null = null;
  const results: {
    c: Case;
    res?: ChatResponse;
    checks: Check[];
    ms: number;
    error?: string;
  }[] = [];

  for (const c of cases) {
    const key = JSON.stringify(c.interests);
    if (key !== currentInterests) {
      await setInterests(c.interests);
      currentInterests = key;
    }
    const started = performance.now();
    let res: ChatResponse | undefined;
    let error: string | undefined;
    try {
      res = await sendMessage(url, anon, token, {
        message: c.message,
        languageCode: c.lang,
        maxResults: 1,
      });
    } catch (e) {
      error = String(e);
    }
    const ms = performance.now() - started;
    const checks: Check[] = [];
    if (res) {
      const ids = res.recommendedVenueIds ?? [];
      const reply = res.reply ?? "";
      const letters = reply.match(/\p{L}/gu) ?? [];
      const kaShare = letters.filter((l) => georgian.test(l)).length /
        Math.max(letters.length, 1);
      checks.push({
        name: "reply in the right language",
        ok: c.lang === "ka" ? kaShare > 0.5 : kaShare < 0.1,
        detail: `${Math.round(kaShare * 100)}% Georgian letters`,
      });
      if (c.lang === "en" && kaShare > 0) {
        checks.push({
          name: "no Georgian-script names in an English reply",
          soft: true,
          ok: false,
        });
      }
      if (c.kind === "venue") {
        checks.push({
          name: "exactly one venue card",
          ok: ids.length === 1,
          detail: `${ids.length} cards`,
        });
        const v = byId.get(ids[0] ?? "");
        if (v) {
          checks.push({
            name: "restaurant/cafe",
            soft: true,
            ok: randomizable.has(v.primary_category),
            detail: v.primary_category,
          });
          if (c.districtIds?.length) {
            checks.push({
              name: "in requested district",
              ok: c.districtIds.includes(v.district_id ?? ""),
              detail: v.district_name ?? "?",
            });
          }
          const vc = v.cuisines ?? [];
          if (c.scope === "select" && c.cuisines?.length) {
            checks.push({
              name: "serves a chosen cuisine",
              ok: vc.some((x) => c.cuisines!.includes(x)),
              detail: vc.join(", "),
            });
          }
          if (c.scope === "myInterests") {
            checks.push({
              name: "matches saved interests",
              ok: vc.some((x) => c.interests.includes(x)),
              detail: vc.join(", "),
            });
          }
          if (c.scope === "other") {
            checks.push({
              name: "avoids saved interests",
              ok: !vc.some((x) => c.interests.includes(x)),
              detail: vc.join(", "),
            });
          }
          const menu = await menuOf(v.id);
          checks.push({
            name: "suggests a real dish from its menu",
            ok: menu.some((d) => reply.toLowerCase().includes(d.toLowerCase())),
            detail: menu.length ? `${menu.length} dishes on menu` : "no menu",
          });
        }
      } else {
        checks.push({
          name: "no other venue recommended",
          ok: ids.every((id) => id === c.foodVenueId),
          detail: `${ids.length} cards`,
        });
        const menu = await menuOf(c.foodVenueId!);
        checks.push({
          name: "suggests a real dish from that venue",
          ok: menu.some((d) => reply.toLowerCase().includes(d.toLowerCase())),
          detail: `${menu.length} dishes on menu`,
        });
      }
    }
    results.push({ c, res, checks, ms, error });

    const v = byId.get(res?.recommendedVenueIds?.[0] ?? "");
    const failed = checks.filter((k) => !k.ok);
    const mark = error
      ? "ERROR"
      : failed.some((k) => !k.soft)
      ? "FAIL "
      : failed.length
      ? "warn "
      : "PASS ";
    console.log(`${mark} ${c.id.padEnd(16)} ${(ms / 1000).toFixed(1)}s`);
    console.log(`   > ${c.message}`);
    if (error) console.log(`   ! ${error}`);
    if (c.kind === "venue" && v) {
      console.log(
        `   = ${v.title} · ${v.primary_category} · ${v.district_name} · ${
          (v.cuisines ?? []).join(", ")
        }`,
      );
    }
    if (res) {
      console.log(
        `   < ${res.reply.replace(/\s+/g, " ").slice(0, 260)}${
          res.reply.length > 260 ? "…" : ""
        }`,
      );
    }
    for (const k of checks) {
      console.log(
        `     ${k.ok ? "✓" : k.soft ? "~" : "✗"} ${k.name}${
          k.detail ? ` (${k.detail})` : ""
        }`,
      );
    }
    console.log("");
  }

  await setInterests([]);

  // Summary.
  const hard = results.flatMap((r) => r.checks.filter((k) => !k.soft));
  const soft = results.flatMap((r) => r.checks.filter((k) => k.soft));
  const errors = results.filter((r) => r.error).length;
  const times = results.map((r) => r.ms).sort((a, b) => a - b);
  const variety = new Map<string, Set<string>>();
  for (const r of results.filter((r) => r.c.kind === "venue")) {
    const k = r.c.message;
    if (!variety.has(k)) variety.set(k, new Set());
    const id = r.res?.recommendedVenueIds?.[0];
    if (id) variety.get(k)!.add(byId.get(id)?.title ?? id);
  }
  console.log("──────── summary ────────");
  console.log(`calls: ${results.length}, errors: ${errors}`);
  console.log(
    `hard checks: ${hard.filter((k) => k.ok).length}/${hard.length} passed`,
  );
  console.log(
    `soft checks (warnings): ${soft.filter((k) => k.ok).length}/${soft.length} ok`,
  );
  console.log(
    `latency: median ${(times[times.length >> 1] / 1000).toFixed(1)}s, ` +
      `max ${(times[times.length - 1] / 1000).toFixed(1)}s`,
  );
  for (const [msg, set] of variety) {
    const n = results.filter((r) => r.c.message === msg).length;
    if (n > 1) {
      console.log(
        `variety ${set.size}/${n} distinct: ${[...set].join(" | ")}  ← "${
          msg.slice(0, 70)
        }…"`,
      );
    }
  }
}

await main();
