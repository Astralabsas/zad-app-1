import { assertEquals } from "jsr:@std/assert@1";
import { redeemReward } from "./redeem.ts";

/** إيصالات بمفتاح فريد زي الجدول، وسجل بنداءات المنحة. */
function fakeDb(grantFails = 0) {
  const receipts = new Set<string>();
  const grants: Record<string, unknown>[] = [];
  let fails = grantFails;
  const sb = {
    from: () => ({
      insert: (row: { transaction_id: string }) => {
        if (receipts.has(row.transaction_id)) return Promise.resolve({ error: { code: "23505" } });
        receipts.add(row.transaction_id);
        return Promise.resolve({ error: null });
      },
      delete: () => ({
        eq: (_: string, id: string) => {
          receipts.delete(id);
          return Promise.resolve({ error: null });
        },
      }),
    }),
    rpc: (_: string, args: Record<string, unknown>) => {
      if (fails-- > 0) return Promise.resolve({ data: null, error: { message: "down" } });
      grants.push(args);
      return Promise.resolve({ data: { granted: true }, error: null });
    },
  };
  return { sb, grants, receipts };
}

const reward = { txId: "T1", userId: "u1", kind: "scan" as const, adUnit: "5974535887", rewardAmount: 1 };

Deno.test("نفس الـtransaction بيمنح مرة واحدة، وبالنوع", async () => {
  const db = fakeDb();
  assertEquals((await redeemReward(db.sb, reward)).body, "ok");
  assertEquals(await redeemReward(db.sb, reward), { status: 200, body: "duplicate" });
  assertEquals(db.grants, [{ p_user: "u1", p_kind: "scan" }]);
});

Deno.test("من غير نوع: النداء القديم بالحرف", async () => {
  const db = fakeDb();
  await redeemReward(db.sb, { ...reward, kind: null });
  assertEquals(db.grants, [{ p_user: "u1" }]);
});

Deno.test("المنحة وقعت: الإيصال بيتشال وإعادة AdMob بتمنح", async () => {
  const db = fakeDb(1);
  assertEquals((await redeemReward(db.sb, reward)).status, 500);
  assertEquals(db.receipts.size, 0);
  assertEquals((await redeemReward(db.sb, reward)).body, "ok");
  assertEquals(db.grants.length, 1);
});
