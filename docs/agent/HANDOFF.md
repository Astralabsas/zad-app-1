# HANDOFF — نقطة استئناف موحدة لأي جلسة جديدة (٢٠٢٦-١٢-١٨ مساءً)

- **الفرع الأساسي (`main`):** يشمل `#1272`–`#1279` و`#1281` + قسم **٨ (`8.1`–`8.9`)** في `docs/agent/ZAD_ECOSYSTEM_PLAN.md` + تدقيق نقاط الضعف ورادار التقنيات في `docs/agent/TECH_RADAR.md` + رفع مهلة المحاكي `visual_check.sh` إلى `32m` (`emulator-visual-check.yml`: `35m` خطوة / `75m` جوب).
- **أبرز ما اندمج في `main`:**
  - `PR #1275`: قاطع ميزانية جوجل `$9.00` من `$10.00` (`budgetGuard.ts` + `20261233030000_google_budget_guard.sql`، مسار مجاني `10 Gemini + 10 Groq` أولاً، بوابة Rewarded Ad واستثناء رعاية العيلة) + `retention-days: 5` لـ CI.
  - `PR #1276`: `5.2b` تنظيف الـ 4 تبويبات خلف `ZAD_NEW_NAV` + `5.13b` مبدّل الأوضاع بضغطة وترتيب ذكي وتلميح الجد/الجدة.
  - `PR #1278`: `4.23` (`askWhenUnsure.ts`, `ZAD_ASK_UNSURE`) + `4.28` (`weeklyPredictor.ts`, `ZAD_WEEKLY_PREDICT`) + `5.12` (`log_glucose_reading`).
  - `PR #1279`: `4.1` (`decisionCard.ts`) + `4.3` (`optionImpact.ts`) + `4.5` (`acceptSummary`) + `4.8` (`nearPlace.ts`) + `4.19` (`cityContext.ts`).
  - `PR #1277`: `5.5` الدعوة بالفايدة (`ZAD_VALUE_INVITE`). `PR #1281`: `5.7` فيديو زادو + `explainer-video-render.yml`.
- **PR #1280 (`5.10` محرر لبس الرفيق):** `Flutter PR check/verify` أخضر (33m5s) — جاهز للدمج (`gh pr merge 1280 --squash --delete-branch`).
- **٤ فروع مُتحقَّق منها (4/4 PASS) ومدفوعة على `origin` جاهزة لفتح/دمج PRs (كل الفلاجات OFF افتراضياً):**
  1. `feat/wave4-receipt-unexplained` (`c3802fc73`): `4.6` كارت الفاتورة الموحّد + `4.18` الفرق غير المفسّر وإعادة التخطيط (34/34 targeted + 2406/2406 `zad-brain` + 30/30 `_schema`).
  2. `feat/econ-growth-67` (`9d357c5e2`): `6.1`/`6.2` حدود الاستهلاك وSSV + `7.1`/`7.2`/`7.4`/`7.6` + مايجريشن `20261233050000` (33/33 `_shared` + 30/30 `_schema`).
  3. `feat/flutter-512-54-polish` (`97a618072`): `5.12` تظليل الصف + `6.2` شارة إعلان وحارس SSV + `5.4` iOS `play_billing` guard + `5.3` تست أول تشغيل (`gen_views` 5/5).
  4. `feat/family-mesh-or-clock` (`e894ce05f`): `8.1`–`8.5` شبكة أدمغة العيلة (`20261233060000`) + محرك OR المتناغم بالعمر والميول والاحتياجات (`familyOrOptimizer.ts`) + الساعة/التايمر (`nativeClockAction.ts`) + `docs/agent/MUSE_AND_FAMILY_MESH.md` (22/22 `_shared` + 30/30 `_schema`).
- **تشخيص المحاكي `50361071719` (`0.1` & `5.3`) وتنظيف الأرتيفاكتس:**
  - الديسك (`14G`→`30G`) وبيلد APK وإقلاع المحاكي نجحوا. **6/6 رحلات PASS** (50–80s؛ أول تشغيل→الرئيسية ~29s) و**16/16 شاشة باك إند PASS** (`OK=65, DEAD=13, ERROR=0, OVERFLOW=0, StateError=0`).
  - فشل `visual_check.sh` بـ`exit=124` عند `22m` (تم رفعه لـ`32m` على `main`)، وفشل `upload-artifact` بسبب امتلاء التخزين (`153.15 GB` / `1,866` أرتيفاكت؛ `1,679` أقدم من 7 أيام = `145.97 GB` جاهزة للحذف).
- **موجة الجلسة القادمة بالترتيب:**
  1. دمج `PR #1280` + فتح/دمج PRs الفروع الأربعة المدفوعة + حذف الـ`1,679` أرتيفاكت الأقدم من `2026-12-11` (~145.97 GB).
  2. توصيل `SET_NATIVE_TIMER` في `MainActivity.kt` و`native_alarm.dart` (~15 سطر).
  3. توصيل `familyAgentMesh.ts` و`familyOrOptimizer.ts` و`nativeClockAction.ts` في `zad-brain` خلف `ZAD_FAMILY_MESH` / `ZAD_NATIVE_ALARM`.
  4. إصلاح تحذيري الباك إند من `50361071719`: `zad_pantry_bets.confidence` (`PostgrestException 23502`) و`zad_family_shares` Realtime (`channelError`).
  5. بوابات المالك: `Run` على `explainer-video-render.yml` والمحاكي بعد تفريغ الأرتيفاكتس، `1.12` (OIDC)، `6.3`/`7.1`/`7.2`/`4.8`، وموافقة بيلد macOS لـ`ios/` (`docs/agent/IOS_READINESS.md`)، وتفعيل فلاجات `PRODUCTION_FLAGS_CHECKLIST.md` بالتدريج.
- **قواعد وثوابت البيئة:** **Zero Local Builds** (ممنوع `flutter build` محلياً؛ `flutter` يعمل عبر `flutter-pr-check.yml`). الـ Deno في `~/.deno/bin/deno`. الباب الواحد `zad_commit_intent`. جميع الفلاجات الجديدة مقفولة افتراضياً.
