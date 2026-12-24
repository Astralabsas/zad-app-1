// Content-Type is part of the contract with the app: its library decodes a reply only when the reply says it is
// JSON. Without the label every screen got a String where it expects data and showed its empty state (23/12/2026).
export const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-zad-trace-id",
  "Content-Type": "application/json",
};

/** The chat stream. Same key as above: a key in another letter case would add to the label, not replace it. */
export const STREAM_HEADERS = { ...CORS_HEADERS, "Content-Type": "text/event-stream", "Cache-Control": "no-cache" };
