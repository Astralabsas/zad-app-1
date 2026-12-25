/**
 * Every row of a read, past the API's cap per request (1,000 by default). `page` must apply `.range(from, to)` to a read
 * with a stable order. Reads until an empty page, so a smaller cap on the project cannot cut the list short.
 */
export async function allPages<T>(
  page: (from: number, to: number) => PromiseLike<{ data: unknown; error: { message: string } | null }>,
  size = 1000,
): Promise<{ data: T[] | null; error: { message: string } | null }> {
  const all: T[] = [];
  while (true) {
    const { data, error } = await page(all.length, all.length + size - 1);
    if (error) return { data: null, error };
    const rows = (data ?? []) as T[];
    if (rows.length === 0) return { data: all, error: null };
    all.push(...rows);
  }
}
