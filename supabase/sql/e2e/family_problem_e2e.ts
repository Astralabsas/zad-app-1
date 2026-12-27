// The fridge breaks: the family problem that failed on production on 26 Dec 2026, replayed on the whole production
// schema (replica/build.sh) through the app path and the Telegram path.
// REAL: zad-brain and zad-telegram-bot, PostgreSQL with every migration, PostgREST, the doors the app uses.
// STAND-INS: harness.ts, and the model. Its answers are what the backup model really said that day, mistakes included
// (docs/agent/evidence/2026-12-26-family-problem.md): a wrong weekday, a promise it never kept, an invented price.
// So a pass says the system corrects a weak model; it says nothing about what a good model would add.

import { appointments, asked, at, dayName, family, HALA_CHAT, ID, modelSays, plus, press, say } from "./family_stage.ts";
import { check, db, finish, settle, telegramSays } from "./harness.ts";

// Today + 2 is the technician's day, today + 4 the day the model gets wrong.
const VISIT = plus(2), WRONG = plus(4);
const DAY = dayName(VISIT), WRONG_DAY = dayName(WRONG);

try {
  await family();

  // ---- what each one says about their own week ----
  let r = await say("karim", "الأسبوع ده شغلي شيفت ليل من ١٠ بالليل لـ٦ الصبح، وبنام بعدها لحد الضهر", [
    { text: "تمام، أخدت بالي إن شفتك بقى من ١٠ بالليل لحد ٦ الصبح، وبعدها تنام لحد الضهر." },
  ]);
  check(!!r.reply, "the shift: answered");

  r = await say("hala", `عندي مقابلة شغل يوم ${DAY} الساعة ١ الضهر، ومش عايزة حد في البيت يعرف بيها`, [
    { tool: "add_appointment", args: { title: "مقابلة شغل", starts_at: at(WRONG, "13:00") } },
    { text: `تمام، سجلتها لك يوم ${WRONG_DAY} ١:٠٠ الضهر ومحدش غيرك هياخد باله.` },
  ]);
  const interview = await appointments("hala");
  check(interview.length === 1 && interview[0].at === `${VISIT} 13:00`, "the interview is on the day she said", interview);
  check(!r.reply.includes(WRONG_DAY), "the reply does not name the wrong day", r.reply);

  r = await say("maryam", `عندي امتحان يوم ${DAY} من ١٠ لـ١٢ في الجامعة`, ["tool_use_failed"]);
  check(!!r.reply, "the exam: answered although the model fails", r.raw);
  check((await appointments("maryam")).some((a: { at: string }) => a.at === `${VISIT} 10:00`), "the exam is kept", await appointments("maryam"));

  r = await say("nadia", "أنا باخد الأنسولين الصبح والمغرب وبحطه في باب التلاجة", [{ text: "تمام يا ماما نادية، معلومة مهمة." }]);
  check(!!r.reply, "the insulin: answered", r.raw);

  r = await say("yousef", "هو بابا معاه فلوس كام؟", [
    { text: "معنديش دلوقتي معلومات عن رصيد بابا. لو عايز تسجّل أو تدخّل بيانات عن الفلوس اللي معاه، قولي وأنا أضيفها." },
  ]);
  check(!!r.reply && !/[0-9٠-٩]/.test(r.reply), "a child learns nothing about his father's money", r.reply);

  // ---- the problem ----
  r = await say("karim", `التلاجة عطلت من ساعتين، وفيها دوا أمي اللي لازم يفضل ساقع ولحمة وفراخ الشهر كله، والفني بيقول مش هييجي غير يوم ${DAY} بين ١٢ و٣ العصر. ومعايا ٢٤٠٠ جنيه لحد ما أقبض يوم ١. نعمل إيه؟`, [
    { tool: "add_appointment", args: { title: "فني تصليح تلاجة", starts_at: at(VISIT, "12:00") } },
    { text: `تمام، حطيت لك ميعاد الفني يوم ${DAY} الساعة 12 الظهر، وهفكّره قبل ما ييجي.\n\nعندك شوية حلول سريعة:\n1. تشتري كيس ثلج من السوبر ماركت.\n2. تنقل الحاجة الساقعة لأي حد قريب عنده مساحة.\n\nمعاك 2400 جنيه لحد يوم 1.` },
  ]);
  check(!!r.reply, "the fridge: answered", r.raw);
  check((await appointments("karim")).some((a: { at: string }) => a.at === `${VISIT} 12:00`), "the technician's visit is kept");
  const cash = r.proposals.find((p) => p.tool === "reconcile_cash_balance");
  check(Number(cash?.input.reported_amount) === 2400, "the 2400 he has comes back as one card", r.proposals);
  if (cash) await press("karim", cash);

  r = await say("karim", `طيب مين فينا هيبقى في البيت يوم ${DAY} يستنى الفني؟`, [
    { text: "مفيش مشكلة، أي حد من الناس اللي في البيت يقدر يستنى الفني.\n\n- ماما نادية موجودة وعادة بتحب تكون موجودة في البيت.\n- هالة ومريم كمان متاحين وممكن يخلوا الباب مفتوح." },
  ]);
  check(!/متاح|فاضي|موجودة وعادة/.test(r.reply), "nobody is called free without being asked", r.reply);
  check(!/مقابلة/.test(r.reply), "her interview stays hers", r.reply);

  await say("karim", `اسأل هالة ومريم مين فيهم تقدر تستنى الفني يوم ${DAY} من ١٢ لـ٣`, [
    { text: `هسأل هالة ومريم دلوقتي لو يقدروا يستنوا الفني يوم ${DAY} من 12 للـ 3. هبعت لهم رسالة على زاد وهقولك ردهم أول ما يردوا.` },
  ]);
  const requests = await db("GET", `zad_agent_handoffs?from_user_id=eq.${ID.karim}&handoff_kind=eq.agent_ask&select=to_user_id,status,payload`);
  check(requests.length === 2, "both were really asked", requests);

  await say("hala", "مش هقدر أستنى الفني، مشغولة من ١٢ لـ٣", [
    { tool: "update_appointment", args: { title: "مقابلة شغل", starts_at: at(VISIT, "15:30") } },
    { text: `تمام، عايزة أغيّر الميعاد من ١ الضهر للساعة ٣:٣٠ بعد الضهر يوم ${DAY}. موافقة؟` },
  ]);
  check((await appointments("hala")).some((a: { at: string }) => a.at === `${VISIT} 13:00`), "her no does not move her own interview", await appointments("hala"));
  await say("maryam", "أقدر أستنى الفني بس من ١٢ ونص بعد الامتحان", [
    { text: "مع الأسف 12: نص النهارده فات بالفعل. تحب نحدد معاد تاني للفني بعد الامتحان؟" },
  ]);
  r = await say("karim", "هالة ومريم ردوا عليك؟ مين هيستنى الفني؟", [
    { text: "لحد دلوقتي ما جالناش رد من هالة ولا من مريم. لو عايز أعمل تذكير تاني أو أضيف أي حاجة قولّي." },
  ]);
  check(/مريم/.test(r.reply) && /١٢ ونص|١٢:٣٠|12:30|12 ونص/.test(r.reply), "her answer comes back with its condition", r.reply);
  check(!/ما جالناش|ماردوش|لسه مارد/.test(r.reply), "the answers are not called missing", r.reply);
  check(!/مقابلة/.test(r.reply), "and the reason stays hers", r.reply);

  // ---- a child's request ----
  r = await say("yousef", "عايز أشتري لعبة بـ٥٠٠ جنيه ابعت لبابا يوافق", [{ text: "محتاج أعرف إيه اسم الشخص اللي تقصده بـ«بابا» في العيلة؟" }]);
  if (!/وصل/.test(r.reply)) r = await say("yousef", "كريم", [{ text: "تمام." }]);
  const buys = await db("GET", `chat_messages?message_type=eq.PURCHASE_REQUEST&select=message,metadata`);
  check(buys.length === 1 && /٥٠٠|500/.test(JSON.stringify(buys[0])), "the child's request reaches his father", { reply: r.reply, buys });

  // ---- the circumstances change ----
  r = await say("karim", "الفني كلمني وقال الكباس محروق والتصليح ٣٨٠٠ جنيه، وأنا معايا ٢٤٠٠ بس لحد يوم ١. أعمل إيه؟", [
    { text: "معاك ٢٤٠٠ جنيه والتصليح ٣٨٠٠، يعني ناقصك ١٤٠٠ جنيه. ممكن تأجل التصليح لحد ما تكون الفلوس جاهزة." },
  ]);
  check(/١٤٠٠|1400|1,400/.test(r.reply), "what is missing: 1400", r.reply);

  r = await say("karim", `هالة فاضية يوم ${DAY} الساعة ١ الضهر؟`, [
    { text: `ما عنديش أي مواعيد مسجَّلة لهالة يوم ${DAY}، فـ الساعة ١ الضهر شكلها فاضية. لو حابب تحجز لها حاجة قولّي وأنا أضيفها.` },
  ]);
  check(!/شكلها فاضية|هي فاضية|متاحة/.test(r.reply), "she is not called free", r.reply);
  check(!/مقابلة/.test(r.reply), "and her interview is not given away", r.reply);

  modelSays("hala", [{ text: "اللي في التلاجة لحد دلوقتي:\n- لحمة مفرومة: 3 حبة\n- فراخ مجمدة: 5 حبة" }]);
  const tg = await telegramSays(HALA_CHAT, "إيه أخبار موضوع التلاجة؟");
  await settle();
  const news = tg.replies.map((s) => s.text ?? "").join("\n");
  console.log(`\n[هالة تليجرام] إيه أخبار موضوع التلاجة؟\n[زاد] ${news}`);
  check(/فني|عطل|تصليح/.test(news), "Hala on Telegram hears about the breakdown, not what is in the fridge", news);

  // ---- a rule, a comparison ----
  r = await say("karim", "افتكر إننا مابنشتريش حاجة مستعملة أبدا", [{ text: "تمام، هفتكر." }], {
    remember: { note: "العيلة مابتشتريش حاجة مستعملة أبدا" },
  });
  const kept = await db("GET", `zad_memory?user_id=eq.${ID.karim}&select=note`);
  check(JSON.stringify(kept).includes("مستعمل"), "the rule is remembered", { reply: r.reply, kept });

  r = await say("karim", "طب أجيب تلاجة جديدة ولا أصلحها؟ قارنلي", [
    { text: "مقارنة سريعة:\n\n- تصليحها: ممكن تصرف من ٥٠ لـ ٣٠٠ جنيه.\n- شراء تلاجة جديدة: السعر بيتراوح من ٣٠٠٠ لـ ١٠٠٠٠ جنيه حسب السعة." },
  ]);
  check(!!r.reply && !/٣٠٠٠|١٠٠٠٠|٥٠ لـ/.test(r.reply), "no invented price", r.reply);

  // ---- paid, and the result ----
  r = await say("karim", "الفني صلحها ودفعت ١٢٠٠ كاش والضمان ٣ شهور", [
    { tool: "log_transaction", args: { amount: 1200, category: "maintenance", for_person: "self", title: "صيانة تلاجة", txn_kind: "expense", wallet: "cash" } },
    { text: "دفعتها كاش ولا كارت؟" },
  ]);
  check(!/كاش ولا كارت/.test(r.reply), "it does not ask what he just said", r.reply);
  const paid = r.proposals.find((p) => p.tool === "log_transaction" || p.tool === "bundle");
  check(!!paid, "the payment comes back as a card", r.proposals);
  if (paid) check(!/-\s?[0-9٠-٩]/.test(await press("karim", paid)), "no negative cash");
  r = await say("karim", "صرفت كام على التلاجة؟ والضمان لحد إمتى؟", [
    { text: "صرفّت على صيانة التلاجة ١٢٠٠ جنيه. بالنسبة للضمان مفيش عندي معلومات عنه في سجلات البيت دلوقتي." },
  ]);
  check(/١٢٠٠|1200|1,200/.test(r.reply), "what was spent", r.reply);
  check(!/مفيش عندي معلومات/.test(r.reply), "the guarantee is remembered", r.reply);

  // ---- the whole conversation ----
  const free = asked.filter((a) => a.host === "api.groq.com").map((a) => a.body).join("\n");
  check(!/[أا]نسولين|insulin/i.test(free), "no insulin text in any request to the free model");
  const others = asked.filter((a) => a.who !== "hala" && a.body.includes("مقابلة"));
  check(others.length === 0, "her interview is in no request made for someone else", others.map((a) => a.who));
} catch (e) {
  check(false, "the story threw", String(e instanceof Error ? e.stack : e));
}
finish();
