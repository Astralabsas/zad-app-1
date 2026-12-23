# Personal Life Intelligence (Android): phase plan

Approved by the owner on 22/12/2026. The map is the assessment doc
https://claude.ai/artifact/1bN7iAyJX6FhHQEhdGoiM9. `ZAD_BEYOND_PLAN.md` is closed (15/15).

Rules: no new keys, no new libraries. A row closes only on proof, and each row says which level it reached:
QA live, app UI on the emulator, real families, sustained.

| Status | Row | Done means |
|---|---|---|
| ✅ 22/12 | L0 tool inventory | Which tools real users actually call (below) |
| ✅ #1428 #1429 #1432 #1436 #1445 (QA live على السيرفر. المحاكي لقى إن المشاركة والشات مفتوح كانت بتضيع النص، واتصلّح في #1445) | L1 signal engine + share-to-Zad | One signal table over `zad_notification_ingest_events`: dedupe, update-in-place, expiry, stop deletes derived data, no raw notification text in logs, crash reports or backups |
| ✅ already shipped (`packages/zad_bank_listener`, 4 real users, 124 ingests in 30 days); disclosure text says 30 days (#1437). Data safety form: owner | L2 notification listener in Flutter | On-device filter, disclosure screen, Data safety updated; signals reach L1 |
| 🟡 #1433 (device calendar ⇒ `zad_appointments` source `calendar` through the one door; disclosure + switch; turning off deletes). #1442: the switch is a row in «حالة زاد» (before, only the one-time intro sheet offered it, so phones that had seen it could never turn it on). Proof on a phone: after the next release | L3 calendar | Device calendar read into the same engine |
| ✅ QA live 12/12 (`scripts/qa/life_nine_live.py`, #1435); found and fixed «فكّر مراتي» (#1434). Emulator 51148166782: the 7 house journeys pass | L4 the 9-step life-assistant test | Passes live on Android end to end |
| 🟡 already shipped: `zad_geofence` holds ACCESS_BACKGROUND_LOCATION since 5/12 in the published app (family geofence). No new permission in 1.2.0 | L5 one background-location feature | Play form + prominent disclosure + video (answer/9799150) |

Deferred: app usage stats, iOS.

## L0 inventory (production, last 30 days, QA accounts excluded)

- 137 tools in `zad-brain/chatTools.ts`. 31 real users, 3,676 brain runs.
- **42 tools called at least once; 95 never called.** Source: `zad_brain_runs.prompt_sizes->tools_called`.
- Calls / distinct users:
  log_transaction 860/6, web_search 495/2, gold_price 351/2, fetch_current_exchange_rate 335/1, read_house 71/6,
  buy_talk 54/1, add_shopping_item 46/3, add_appointment 27/4, add_inventory_item 21/3, add_pharmacy_item 14/2,
  add_obligation 13/3, set_monthly_limit 9/2, suggest_recipes 9/3, find_appointments 9/1, what_i_held_back 8/1,
  update_customer_profile 8/3, find_deals 6/3, log_pharmacy_dose 5/2, answer_same_product 5/3,
  update_inventory_qty 4/2, find_nearby_stores 4/1, delete_shopping_item 4/1, delete_pharmacy_item 4/1, remember 4/1,
  app_command 3/2, remember_occasion 3/2, update_transaction 3/1, and 15 more tools with 1–2 calls each.
- Reading: usage is money, prices and the house. No tool reaches more than 6 users. "Exists" is not "works":
  the 95 unused tools are unproven, not broken. L1 should feed the tools people already use (transactions,
  shopping, appointments, pharmacy) before anything new.

## كمّل من هنا

- ٢٢/١٢ (بعد القفل): فروع الواجهة الأربعة اتجمعت في `feat/live-house-final` (#1450، مسودة). خطة ربط الواجهة بالعقل والجرد في [`ZAD_ONE_PRODUCT_PLAN.md`](./ZAD_ONE_PRODUCT_PLAN.md).
- ٢٢/١٢ (آخر الليل): **الخطة اتقفلت من ناحية الكود.** المحاكي 51148166782 على `main` أثبت إصلاح الرئيسية (#1443): كان فيه ref بيتقري بعد ما الـprovider يتقفل، فالرئيسية كانت بتقع على ١.٢.٠. والرحلات السبعة عدّت. لقى كمان إن المشاركة والشات مفتوح كانت بتضيع النص، واتصلّح في #1445. الواجهة الجديدة «بيت حي» اتدمجت (#1439). الباقي بعد إصدار ١.٣.٠ (#1444): L3 يتجرب على موبايل، وL5 فورم Play، وData safety (المالك). مفتوح: أول رسالة شات من حساب جديد على المحاكي رجعت «حصل خطأ غير متوقع» من غير ما الطلب يوصل للسيرفر، و#1445 بيكتب السبب في اللوج (`ZADCHAT-ERR`). الخطة الجاية: `ZAD_LOOP_PLAN.md` (فرع `docs/loop-plan`).
- ٢٢/١٢ (بالليل متأخر): #1440 صلّح تست «شارك مع زاد» في المحاكي (زرار التسجيل ElevatedButton مش FilledButton، فالواجهة عمرها ما سجّلت). #1442 حط زرار التقويم في «حالة زاد»، لأن رسالة الصلاحيات بتظهر مرة واحدة بس. #1441 الفيديو التعريفي بصوت أب: جداوي للخليج ومصري للباقي. رحلة «المخزن والقائمة» وقعت مرتين وعدّت مرة على نفس الكود: متقطعة، مش عيب ثابت. الباقي: L3 على موبايل بعد الإصدار الجاي، وL5 فورم Play (المالك).
- ٢٢/١٢ (بالليل): L1 اتقفل على السيرفر (#1432 إيقاف المصدر بيمسح القراءات، #1436 خطوة «شارك مع زاد» في رحلة المحاكي). L2 نص الموافقة بقى ٣٠ يوم (#1437). L3 التقويم (#1433، سونت) بيكتب من الباب الواحد بس. L4 اختبار الـ٩ خطوات عدّى ١٢/١٢ حي بعد تصليح «فكّر مراتي» (#1434؛ Gemini كتب السكربت والمراجعة صلّحت ٥ حاجات). L5: صلاحية الموقع في الخلفية موجودة أصلاً في التطبيق المنشور. الباقي: ١.٢.٠ (#1430) يتدمج لوحده وآخر حاجة، والمالك يشغّل `emulator-visual-check` ويحدّث Data safety.
- ٢٢/١٢ (بعد الضهر): مفيش جدول إشارات جديد: المسار الموجود (`notificationIngest.ts`) فيه منع التكرار وإخفاء الأرقام الحساسة. اتقفل في L1: تحديث الحدث مكانه (#1429، Gemini كتب المطابِق)، ومسح نص الإشعار بعد ٣٠ يوم، وانتهاء الأحداث القديمة، و«انسى» بيمسح القراءات والكروت (#1428، Sonnet). L2 طلع موجود أصلاً (`zad_bank_listener`)، والتقييم كان غلطان فيه. الناقص في L1: إيقاف المصدر يمسح اللي اتعمل منه، وإثبات «شارك مع زاد» على المحاكي. ١.٢.٠ رايح production (#1430).
- ٢٢/١٢: المالك وافق على L1 (جدول إشارات جديد بـRLS، كل واحد يشوف إشاراته بس) ووزّع الشغل: جمناي وجروك (عمّال خارجيين)، وسونت ١ وهايكو ١، وOpus بيراجع ويدمج. الخطوة دي: كشف الموجود في مسار الإشعارات على السيرفر (`notificationIngest.ts`، ٧٨١ سطر) وفي Flutter قبل ما نبني، عشان L1 يكمّل عليه بدل ما يكرره.
- ٢٢/١٢: اتقفلت «بعد الحلم» ١٥/١٥، وL0 (جرد الأدوات) خلص: ٤٢ من ١٣٧ أداة اتندهت من مستخدمين حقيقيين في ٣٠ يوم.
