import { assert, assertStringIncludes } from "jsr:@std/assert@1";
import { execHouseholdLookups } from "./execHouseholdLookups.ts";
import { weatherSource } from "./weather.ts";

// A made-up customer with the phone in Alexandria and no city saved.
const rows: Record<string, unknown> = {
  zad_users: { country: "EG", last_lat: 31.2001, last_lon: 29.9187, last_location_at: new Date().toISOString(), travel_country: null },
};
const sb = {
  from: (table: string) => {
    // deno-lint-ignore no-explicit-any
    const q: any = new Proxy({}, {
      get: (_, key) =>
        key === "then"
          ? (done: (v: unknown) => unknown) => done({ data: null, error: null })
          : key === "maybeSingle"
          ? () => Promise.resolve({ data: rows[table] ?? null, error: null })
          : () => q,
    });
    return q;
  },
  // deno-lint-ignore no-explicit-any
} as any;

Deno.test("the weather tool forecasts where the phone is, as the greeting does", async () => {
  const urls: string[] = [], real = weatherSource.fetch;
  weatherSource.fetch = (url) => {
    urls.push(url);
    return Promise.resolve(Response.json({ daily: { time: ["2026-12-27"], weather_code: [1], temperature_2m_max: [20], temperature_2m_min: [12] } }));
  };
  try {
    // deno-lint-ignore no-explicit-any
    const out = await execHouseholdLookups("weather_forecast", sb, "u", {}, {}, {} as any, {} as any, {} as any);
    assert(out);
    assertStringIncludes(urls[0], "latitude=31.2000");
  } finally {
    weatherSource.fetch = real;
  }
});
