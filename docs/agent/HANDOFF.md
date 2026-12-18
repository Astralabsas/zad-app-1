# HANDOFF — نقطة استئناف موحدة لأي جلسة جديدة (٢٠٢٦-١٢-١٨)

- **الفرع الأساسي (`main`):** أحدث دمج يشمل `#1272`–`#1276`، `#1278`، `#1279` + إصلاح ديسك وتزامن المحاكي في `.github/workflows/emulator-visual-check.yml`.
- **أبرز ما اندمج في `main`:**
  - `PR #1275`: قاطع ميزانية جوجل `$9.00` من `$10.00` (`budgetGuard.ts` + `20261233030000_google_budget_guard.sql`، مسار مجاني `10 Gemini + 10 Groq` أولاً، بوابة Rewarded Ad واستثناء رعاية العيلة) + `retention-days: 5` لـ CI.
  - `PR #1276`: `5.2b` تنظيف الـ 4 تبويبات خلف `ZAD_NEW_NAV` + `5.13b` مبدّل الأوضاع بضغطة وترتيب ذكي وتلميح الجد/الجدة.
  - `PR #1278`: `4.23` (`askWhenUnsure.ts`, `ZAD_ASK_UNSURE`) + `4.28` (`weeklyPredictor.ts`, `ZAD_WEEKLY_PREDICT`) + `5.12` (`log_glucose_reading`).
  - `PR #1279`: `4.1` (`decisionCard.ts`) + `4.3` (`optionImpact.ts`) + `4.5` (`acceptSummary`) + `4.8` (`nearPlace.ts`) + `4.19` (`cityContext.ts`).
  - `PR #1277`: `5.5` الدعوة بالفايدة (`ZAD_VALUE_INVITE`). `PR #1281`: `5.7` فيديو زادو + `explainer-video-render.yml`.
- **PR مفتوح:** `PR #1280` (`feat/companion-outfit-510` — `5.10`): إصلاح تستين الفوتر مدفوع `01b130deb`؛ ادمج لو `Flutter PR check` أخضر.
- **المتبقي بالترتيب لأي جلسة جديدة:**
  1. `gh pr checks 1280` وادمج لو أخضر. المالك يدوس Run على `explainer-video-render.yml` (التوكن بيرجع 403 على `workflow_dispatch`) ويوافق على الـMP4.
  2. راجع نتيجة تشغيلة المحاكي `50361071719` (`0.1`، شغالة من 18:30 بعد إصلاح الديسك)؛ لو الـArtifacts ممتلئة امسح القديم via `gh api`.
  3. استكمل `5.3` (أول تشغيل `<3m` من نتيجة المحاكي). مراجعة iOS خلصت في `docs/agent/IOS_READINESS.md` (الجاي: `ios-build-check.yml` على macOS بموافقة المالك)، ثم `6.1`/`6.2` (بعد شهر من داتا `usage_ledger`).
  4. بوابات خارج الكود للمالك: `1.12` (OIDC)، `6.3`، `7.1`، `7.2`، `4.8` (سياسة الموقع في Play)، وتفعيل فلاجات `PRODUCTION_FLAGS_CHECKLIST.md` بالتدريج.
- **قواعد وثوابت البيئة:** **Zero Local Builds** (ممنوع `flutter build` محلياً؛ `flutter` غير مثبت في الحاوية ويعمل عبر `flutter-pr-check.yml`). الـ Deno في `~/.deno/bin/deno`. الباب الواحد `zad_commit_intent`. جميع الفلاجات الجديدة مقفولة افتراضياً.
