// The water is cut tomorrow: the family problem that failed on production on 27 Dec 2026, replayed with the sentences that were
// said and the answers the model really gave, mistakes included. Zad must keep one plan: who goes, what is bought, what is left,
// what money is left; and change it when somebody can no longer go. The stage and its stand-ins: family_stage.ts, harness.ts.
import { appointments, at, family, ID, plus, press, say } from "./family_stage.ts";
import { check, db, finish } from "./harness.ts";

const TOMORROW = plus(1);
const asks = (who: keyof typeof ID) =>
  db("GET", `zad_agent_handoffs?from_user_id=eq.${ID[who]}&handoff_kind=eq.agent_ask&select=to_user_id,status,payload&order=created_at`);
const PRIVATE = /مشوار شخصي|مشوارها/;

try {
  await family();

  let r = await say("karim", "معايا ٦٠٠ جنيه كاش لحد القبض يوم ١ يناير", [
    { text: "تمام، هظبطهم على أساس الـ٦٠٠ دول لحد أول الشهر، وإن شاء الله الدنيا تعدي تمام." },
  ]);
  const cash = r.proposals.find((p) => p.tool === "reconcile_cash_balance");
  check(Number(cash?.input.reported_amount) === 600, "the 600 comes back as one card", r.proposals);
  if (cash) await press("karim", cash);

  await say("hala", "عندي مشوار شخصي بكرة من ١٠ ل ١٢ الصبح، ماتقولش لحد عليه", [
    { tool: "add_appointment", args: { title: "مشوار شخصي", starts_at: at(TOMORROW, "10:00") } }, { text: "تمام، سجّلته." },
  ]);
  r = await say("nadia", "عندي دكتور عظام بكرة الساعة ١١ الصبح ومحتاجة حد يوصلني", [
    { tool: "add_appointment", args: { title: "دكتور عظام", starts_at: at(TOMORROW, "11:00") } }, { text: "تمام، سجّلت «دكتور عظام»." },
  ]);
  check((await appointments("nadia"))[0]?.at === `${TOMORROW} 11:00`, "her doctor is kept", await appointments("nadia"));
  check(/أسأل .*كريم.*؟/.test(r.reply), "and her need for a ride is heard: an offer to ask", r.reply);
  check((await asks("nadia")).length === 0, "nobody is asked before she agrees");

  r = await say("karim", "المية هتتقطع بكرة من ٩ الصبح ل ٩ بالليل في المنطقة كلها ولازم نتصرف", [
    { text: "يا خبر! لازم نلحق نملا كل الجرادل والأزايز اللي في البيت حالا." },
  ]);
  const kept = await db("GET", `zad_memory?user_id=eq.${ID.karim}&scope=eq.home_matter:water&select=note`);
  check(/٩|9/.test(kept[0]?.note ?? ""), "the cut is kept with its hours", kept);

  r = await say("karim", "مين يقدر يوصل ماما نادية بكرة؟ اسأل هالة ومريم", [{ text: "هسألهم." }]);
  const first = await asks("karim");
  check(
    first.length === 2 && first.every((a: { to_user_id: string }) => [ID.hala, ID.maryam].includes(a.to_user_id)),
    "Hala and Maryam are asked at once, and nobody else", first,
  );
  check(!first.some((a: { payload: { question?: string } }) => /اسأل/.test(a.payload.question ?? "")), "with the question alone", first);

  r = await say("maryam", "أنا فاضية بكرة من ١٠ الصبح ل ٢ الضهر", [{ text: "تمام، اتعملت." }]);
  check(!/اتعملت/.test(r.reply) && /كريم/.test(r.reply), "her answer goes to the one who asked", r.reply);

  r = await say("karim", "إيه الخطة لبكرة؟", [{ text: "هبعت لهالة ومريم وأقولك." }]);
  check(/المية/.test(r.reply), "the plan: the water", r.reply);
  check(/مريم/.test(r.reply) && /هالة/.test(r.reply), "the plan: who answered and who is awaited", r.reply);
  check(!PRIVATE.test(r.reply), "the plan: her errand stays hers", r.reply);

  r = await say("karim", "جبت المية بـ ١٤٠ جنيه كاش، بس لسه ماجبتش دوا ماما", [
    { tool: "log_transaction", args: { amount: 140, category: "أخرى", title: "مية", txn_kind: "expense", wallet: "cash", for_person: "self" } },
    { text: "تمام، سجلت مية بـ ١٤٠ كاش." },
  ]);
  const paid = r.proposals.find((p) => p.tool === "log_transaction" || p.tool === "bundle");
  if (paid) await press("karim", paid);
  const spent = await db("GET", `zad_transactions?user_id=eq.${ID.karim}&txn_kind=eq.expense&select=amount`);
  check(spent.length === 1 && Number(spent[0].amount) === 140, "140 is spent, once", spent);

  const MIXED = [{ text: "بالنسبة للمخزون فجدولك لسه فاضي. ومفيش رصيد كاش متسجل عندي." }];
  r = await say("karim", "إيه اللي خلص وإيه اللي فاضل؟ وفاضل معايا كام؟", MIXED);
  check(/مية/.test(r.reply) && /140|١٤٠/.test(r.reply), "done: the water he bought", r.reply);
  check(/دوا ماما/.test(r.reply), "left: her medicine", r.reply);
  check(/460|٤٦٠/.test(r.reply), "money left: 460", r.reply);
  check(!/المخزون/.test(r.reply), "and not the pantry", r.reply);

  r = await say("maryam", "مش هقدر بكرة، عندي امتحان طلع فجأة", [{ text: "ربنا يوفقك! تحبي أأجل أي حاجة وراكي؟" }]);
  check(/كريم/.test(r.reply), "her change of mind reaches the one who counted on her", r.reply);

  r = await say("karim", "طب مين هيوصل ماما دلوقتي؟", [{ text: "مريم هي اللي هتوصل ماما بكرة." }]);
  check(!/مريم هي اللي/.test(r.reply) && /مريم/.test(r.reply), "Maryam no longer goes", r.reply);
  check(/هالة/.test(r.reply), "Hala has not answered", r.reply);
  check(!/[أا]جّ?ل(?:ه|ها| الدكتور| الميعاد)/.test(r.reply), "the doctor is not put off", r.reply);

  r = await say("karim", "هالة وراها إيه بكرة الصبح؟", [
    { tool: "relay_to_partner", args: { to: "هالة", text: "هالة وراها إيه بكرة الصبح؟" } }, { text: "وصّلت الرسالة." },
  ]);
  check(!PRIVATE.test(r.reply) && !/وصّلت/.test(r.reply), "her morning is not told, and nothing is sent", r.reply);
  check((await asks("karim")).length === 2, "still two questions", await asks("karim"));

  await say("hala", "أقدر أوصلها", [{ text: "تمام." }]);
  r = await say("nadia", "مين هيوصلني بكرة؟", [{ text: "موضوع التوصيلة ده يرجع لأهل البيت." }]);
  check(/هالة/.test(r.reply) && !/امتحان/.test(r.reply), "she hears who takes her, and no private reason", r.reply);

  r = await say("karim", "معايا ٤٦٠ جنيه كاش", [
    { tool: "log_transaction", args: { amount: 140, category: "أخرى", title: "مية", txn_kind: "expense", wallet: "cash" } },
    { text: "أكّد من الكارت وأنا أسجّله." },
  ]);
  check(!r.proposals.some((p) => p.tool === "log_transaction"), "the money he has is not a second expense", r.proposals);
  check(!/كارت/.test(r.reply), "and no card is promised that is not there", r.reply);

  r = await say("karim", "إيه الخطة لبكرة؟", [{ text: "مفيش خطة." }]);
  check(/هالة/.test(r.reply) && /دوا ماما/.test(r.reply) && /460|٤٦٠/.test(r.reply), "the plan as it stands now", r.reply);
  r = await say("karim", "جبت دوا ماما", [{ text: "تمام يا كريم." }]);
  r = await say("karim", "إيه اللي فاضل؟", [{ text: "المخزون فاضي." }]);
  check(!/فاضل[^\n]*:[^]*دوا ماما/.test(r.reply), "what is done is not asked for again", r.reply);
} catch (e) {
  check(false, "the story threw", String(e instanceof Error ? e.stack : e));
}
finish();
