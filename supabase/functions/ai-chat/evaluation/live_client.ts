import type { ChatResponse, DatabaseVenue } from "./types.ts";

export function env(name: string): string | undefined {
  const value = Deno.env.get(name)?.trim();
  return value ? value : undefined;
}

export async function accessToken(
  url: string,
  anonKey: string,
): Promise<string> {
  const existing = env("BOOKI_TEST_ACCESS_TOKEN");
  if (existing) return existing;
  const email = env("BOOKI_TEST_EMAIL");
  const password = env("BOOKI_TEST_PASSWORD");
  if (!email || !password) {
    throw new Error(
      "Set BOOKI_TEST_ACCESS_TOKEN, or both BOOKI_TEST_EMAIL and BOOKI_TEST_PASSWORD.",
    );
  }
  const response = await fetch(`${url}/auth/v1/token?grant_type=password`, {
    method: "POST",
    headers: { apikey: anonKey, "Content-Type": "application/json" },
    body: JSON.stringify({ email, password }),
  });
  const body = await response.json();
  if (!response.ok || typeof body.access_token !== "string") {
    throw new Error(
      `Test-user login failed (${response.status}): ${JSON.stringify(body)}`,
    );
  }
  return body.access_token;
}

export async function sendMessage(
  url: string,
  anonKey: string,
  token: string,
  body: Record<string, unknown>,
): Promise<ChatResponse> {
  const response = await fetch(`${url}/functions/v1/ai-chat`, {
    method: "POST",
    headers: {
      apikey: anonKey,
      Authorization: `Bearer ${token}`,
      "Content-Type": "application/json",
    },
    body: JSON.stringify({ ...body, debugTimings: true }),
  });
  const data = await response.json();
  if (!response.ok) {
    throw new Error(
      `ai-chat failed (${response.status}): ${JSON.stringify(data)}`,
    );
  }
  return data as ChatResponse;
}

export async function restGet<T>(
  url: string,
  anonKey: string,
  token: string,
  table: string,
  parameters: Record<string, string>,
): Promise<T> {
  const endpoint = new URL(`${url}/rest/v1/${table}`);
  for (const [name, value] of Object.entries(parameters)) {
    endpoint.searchParams.set(name, value);
  }
  const response = await fetch(endpoint, {
    headers: { apikey: anonKey, Authorization: `Bearer ${token}` },
  });
  if (!response.ok) {
    throw new Error(
      `${table} lookup failed (${response.status}): ${await response.text()}`,
    );
  }
  return await response.json() as T;
}

export async function loadDatabaseVenues(
  url: string,
  anonKey: string,
  token: string,
  ids: string[],
): Promise<DatabaseVenue[]> {
  if (ids.length === 0) return [];
  const filter = `in.(${ids.join(",")})`;
  const [venues, dishes] = await Promise.all([
    restGet<DatabaseVenue[]>(url, anonKey, token, "venues", {
      select: "id,title,is_active",
      id: filter,
    }),
    restGet<Array<{ venue_id: string; price: number | null }>>(
      url,
      anonKey,
      token,
      "venue_dishes",
      { select: "venue_id,price", venue_id: filter },
    ),
  ]);
  return venues.map((venue) => ({
    ...venue,
    menuPrices: dishes
      .filter((dish) => dish.venue_id === venue.id && dish.price != null)
      .map((dish) => Number(dish.price)),
  }));
}
