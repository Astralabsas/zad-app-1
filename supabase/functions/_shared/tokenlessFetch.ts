/** A fetch whose errors never show [secret]: Deno puts the whole address in the text of a network error. */
export function tokenlessFetch(secret: string, fetchImpl: typeof fetch = fetch): typeof fetch {
  return async (input, init) => {
    try {
      return await fetchImpl(input, init);
    } catch (e) {
      const text = String((e as Error)?.message ?? e);
      throw new Error(secret ? text.replaceAll(secret, "<token>") : text);
    }
  };
}
