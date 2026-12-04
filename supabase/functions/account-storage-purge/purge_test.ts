import { assertEquals } from "jsr:@std/assert@1";
import { type PurgedObject, purgeStorage } from "./purge.ts";

function fake(initial: PurgedObject[], broken: string[] = []) {
  let left = [...initial];
  const calls: Array<[string, string[]]> = [];
  return {
    calls,
    left: () => left,
    list: () => Promise.resolve(left.slice(0, 2)),
    remove(bucket: string, names: string[]) {
      calls.push([bucket, names]);
      if (broken.includes(bucket)) return Promise.resolve({ error: "boom", removed: 0 });
      left = left.filter((o) => !(o.bucket_id === bucket && names.includes(o.name)));
      return Promise.resolve({ error: null, removed: names.length });
    },
  };
}

Deno.test("removes every listed object, bucket by bucket, across batches", async () => {
  const port = fake([
    { bucket_id: "avatars", name: "u/avatar.jpg" },
    { bucket_id: "family-chat", name: "f/u/a.jpg" },
    { bucket_id: "family-chat", name: "f/u/b.pdf" },
  ]);
  assertEquals(await purgeStorage(port), { removed: 3, failed: [] });
  assertEquals(port.left(), []);
});

Deno.test("a bucket that fails is reported and the loop stops when nothing moves", async () => {
  const port = fake([{ bucket_id: "avatars", name: "u/avatar.jpg" }], ["avatars"]);
  assertEquals(await purgeStorage(port), { removed: 0, failed: ["avatars: boom"] });
  assertEquals(port.calls.length, 1);
});
