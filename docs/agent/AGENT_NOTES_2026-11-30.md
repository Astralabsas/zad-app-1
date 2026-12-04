# نوتس العمّال — ٢٠٢٦-١١-٣٠ (E23 + مراقبة E22 + إصلاح E20b)

**القراية الأول (بالترتيب، وبس):** `CLAUDE.md` ← `AGENTS_CONTEXT.md` ← `docs/agent/HANDOFF.md` ← الملف ده.
ماتستكشفش المشروع. ماتقراش `CLAUDE_HISTORY.md` ولا `SESSION_LOG.md` كلهم؛ grep على اللي محتاجه.
**الكوتة الأسبوعية:** مفيش agents فرعية، مفيش قراية ملفات كبيرة كاملة (`zad-brain/index.ts` حوالي ١٠٬٠٠٠ سطر: grep ثم offset/limit).
**ممنوع:** `flutter build`، المحاكي، `flutter test` الكامل، `apply_migration`، الدمج في `main`، تغيير `config.toml`.
**التحقق:** `deno check` + `deno test -A <ملف>` / `flutter analyze` + `flutter test <ملف>`. اقرا `EXIT=` الحقيقي.

## قرار المالك (٢٠٢٦-١١-٣٠)
١. E23 على فرع منفصل `feat/e23-ai-speed` من `main`، مقتصر على تسريع الذكاء، ومايستناش E20b.
٢. E22: راقب الـCI، ولو نجح يتدمج الأول (سطر `edge-functions.yml` بتاعه يثبت في main).
٣. بعده E20b يتعمله merge من main ويتضاف سطر `supabase/sql/tests/chef_trend_items_test.sql` بعد `trend_surge_read_test.sql` في `edge-functions.yml`.
٤. إصلاح E20b: لما المستخدم يدوس إلغاء على سؤال «واقف في حاجة؟» في خطوة الطبخ، الطلب يتلغي أو الرد المتأخر يتجاهل بالكامل، ومايظهرش في الشات الرئيسي.

## العامل ١ — Sonnet (sonnet-builder): E23 تسريع الذكاء
الفرع: `feat/e23-ai-speed` (worktree جديد من `origin/main`).
- **Streaming:** `agent_turn_stream` موجود في `zad-brain/index.ts` (`handleAgentTurnStream`، `streamGeminiTurn`، `streamTail.ts`). اقيس الأول هو بيبث فعلاً ولا بيرجع للتجميع، وموصّل بأي شاشة Flutter ولا لأ. المطلوب الرد يظهر كلمة بكلمة من أول جزء.
- **Cache في السيرفر** للترندات والوصفات الجاهزة (قرائة بس، TTL قصير، مفتاح بالسوق/اللغة، من غير ما تخلط بيانات مستخدمين). مفيش جدول جديد من غير RLS ومستهلك في نفس الـPR.
- **فقاعة تفكير فورية** لزادو في الواجهة من أول جزء من الثانية (قبل أول رد)، بـ`ZadSpacing/ZadType/ZadColors` وARB للنص.
- كومِت لكل شريحة، `deno check` + تست مستهدف، `flutter analyze` + تست الملف المتغيّر، ارفع الفرع بعد كل كومِت، وافتح PR draft. علّم مربع E23 في `ZAD_EXPERIENCE_PLAN.md` وضيف قيد في `SESSION_LOG.md`.

## العامل ٢ — Haiku (haiku-runner): مراقبة E22 والـCI
- افتح PR لـ`feat/e22-receipt-twin` على `main` لو مفيش (الفرع مرفوع، والـPR مش موجود)، وراقب `gh run list/view` لحد ما يخلص.
- لو فشل: اجمع اسم الـjob وآخر ٣٠ سطر خطأ وارجع بيهم، ماتصلحش.
- **ماتدمجش.** الدمج بقرار من الجلسة الرئيسية بعد قراية النتيجة.

## بعد ما E22 يتدمج (الجلسة الرئيسية)
merge `main` في `feat/e20b-chef-eco`، سطر الـSQL، إصلاح الإلغاء (٤ فوق)، `flutter analyze` + تست الملف، PR.
