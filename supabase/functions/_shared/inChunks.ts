// A long `.in()` list makes the request's address too long, and one answer stops at 1,000 rows: ask by 200 ids, every page.
import { allPages } from "./allPages.ts";

export async function inChunks<T>(
  ids: string[],
  page: (chunk: string[], from: number, to: number) => PromiseLike<{ data: unknown; error: { message: string } | null }>,
): Promise<T[]> {
  const out: T[] = [];
  for (let i = 0; i < ids.length; i += 200) {
    const chunk = ids.slice(i, i + 200);
    const { data, error } = await allPages<T>((from, to) => page(chunk, from, to));
    if (error) console.error("read failed:", error.message);
    out.push(...(data ?? []));
  }
  return out;
}
