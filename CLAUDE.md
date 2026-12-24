# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

**زاد:** مساعد مالي ومنزلي للعيلة. التطبيق Flutter (`zad_flutter/`)، والسيرفر Supabase (`supabase/`).

**اقرا [`AGENTS_CONTEXT.md`](./AGENTS_CONTEXT.md) الأول، وهو بس.** فيه المعمارية، والباب الوحيد للكتابة، وإزاي تختبر،
والقواعد اللي مابتتكسرش، وفين كل حاجة. حدّثه في نفس الكومِت اللي بيغيّر حاجة مكتوبة فيه.

الملف ده قصير عن قصد، لأنه بيتبعت مع كل خطوة في الجلسة. النسخة القديمة الطويلة (تاريخ Kotlin، وحقائق الموديلات
المقاسة، والنشر، وقواعد الواجهة والترجمة، وقناة البنك) في [`docs/agent/CLAUDE_HISTORY.md`](./docs/agent/CLAUDE_HISTORY.md).
**ماتقراهاش كلها.** دوّر بـgrep على العنوان اللي محتاجه واقرا الجزء ده بس. ونفس الكلام على `ZAD_OR_PLAN.md` و`SESSION_LOG.md`.

**فين وصلنا:** الخطة الوحيدة الشغالة [`docs/agent/ZAD_ONE_PRODUCT_PLAN.md`](./docs/agent/ZAD_ONE_PRODUCT_PLAN.md). ابدأ من «كمّل من هنا»، وحدّثها في نفس الكومِت (لوحة `/zad-plan` بتقراها). تفاصيل العيلة والتعلم في `ZAD_LOOP_PLAN.md`. أي خطة تانية في `docs/agent/` للتاريخ بس.

## 🚫 ممنوع البناء والمحاكي داخل الكودسبيس (Zero Local Builds — قرار المالك ٢٠٢٦-١١-٢٩)

- **ممنوع** `flutter build` (apk / appbundle / أي هدف)، وتنزيل Android SDK أو الـEmulator أو الـNDK، وتشغيل Docker لصور تقيلة داخل الكودسبيس. المساحة ٣٢GB وبتتملي.
- المسموح محلياً: `flutter analyze` و`flutter test <ملف>` (والـ`deno` للسيرفر) **بس**.
- أي بناء APK أو محاكي أو سكرين شوت بيحصل في السحابة: `.github/workflows/emulator-visual-check.yml` (يدوي، `workflow_dispatch`) بيطلّع السكرين شوتس والـAPK كـArtifact. نزّله من تبويب Actions.

## الأوامر

```bash
# Flutter 3.47.9 (نفس نسخة الـCI)
cd zad_flutter
cp env.example.json env.json                  # كل worktree جديد، قبل التست (gitignored)
flutter pub get && flutter analyze            # لازم «No issues found!»
flutter test test/app/journeys_test.dart      # ملف واحد
flutter test <ملف> --plain-name "<اسم التست>"  # تست واحد
deno run -A tool/gen_views/gen_views.ts       # بيولّد lib/core/generated/zad_views.g.dart (الـCI بيشغّله بـ --check)

# السيرفر
cd supabase/functions
deno check zad-brain/index.ts
deno test -A zad-brain/<ملف>_test.ts --filter "<اسم التست>"
```

- محلياً ملف التست المستهدف بس. التستات الكاملة في الـCI: `flutter-pr-check.yml` و`edge-functions.yml`.
- تست SQL جديد في `supabase/sql/tests/` مابيشتغلش في الـCI غير لما يتضاف سطر ليه في `LIST` جوه `edge-functions.yml`
  (السقالة، بعدها المايجريشنز بالترتيب، والتست آخر واحد). التشغيل المحلي والـe2e في `AGENTS_CONTEXT.md` قسم «التستات».
- فانكشن جديدة في `supabase/functions/`: الـCI بيعملها `deno check` لوحده، بس تستاتها محتاجة خطوة `Test <الاسم>` في `edge-functions.yml`.
- المايجريشن ملف في `supabase/migrations/` والـCI بينشره. ماتنفّذش SQL بالإيد على الإنتاج: بيكسر `supabase db push` للكل.

## الصورة الكبيرة

- **مسار الكتابة:** زرار في التطبيق ← `commitMyIntent` (`core/data/commit_my_intent.dart`) ← RPC `zad_commit_my_intent`
  ← الباب `zad_commit_intent` ← `zad_intent_<المجال>` والحدث في `zad_events`. الكتابة الأوفلاين بتستنى في
  `core/data/sync/outbox.dart`، و`client_event_id` هو اللي بيمنع التكرار.
- **مسار القراية:** الشاشة بتعرض اللي راجع من RPC جاهز، من غير منطق أعمال في Dart.
- **طبقات `zad_flutter/lib/`** (`test/architecture/feature_boundaries_test.dart` بيقع لو اتكسرت): `core/` مابيستوردش غير نفسه،
  و`shared/` بيستورد `core/` ونفسه، و`features/<x>/` بيستورد `core/` و`shared/` ونفسه بس، و`app/` بيربطهم (`app/wiring/`).
  فيتشر محتاج فيتشر تاني؟ عن طريق `shared/`: خدمة مشتركة، أو عقد `app/` بيربطه.
  كل ملف في فيتشر لازم يبقى جوه `presentation/` أو `application/` أو `data/` أو `domain/` أو `background/`،
  وكل عقد جديد في `ZadScreens` أو `ZadSlots` (`shared/navigation/`) لازم يتربط في `app/wiring/screens_wiring.dart`.
- **السيرفر:** `zad-brain` (الشات والأدوات)، و`zad-core-intelligence` (الرؤية والأكشنز)، و`zad-telegram-bot`.
  المشترك في `_shared/`، والحسابات الصافية في `_shared/or/`، وحراس السكيما والعقود في `_schema/`.

## دوكس قديمة، ماتمشيش وراها

- `README.md` و`PROJECT_MAP.md` و`docs/agent/QUICK_REFERENCE.md` وقسم المعمارية في `AGENTS.md`: بيوصفوا تطبيق Kotlin القديم.
- قاعدة ٥ في `AGENTS.md` («ادفع على main على طول») **ملغية**: الدمج في `main` بينشر على الإنتاج. اشتغل على فرع وPR.
- `docs/agent/HANDOFF.md` واقف عند ١٨/١٢.

## أهم ٨ حاجات

1. **الدمج في `main` بينشر على الإنتاج** (المايجريشنز والـedge functions من الـCI). ماتدمجش من غير طلب المالك. شغل خطة الحلم: المالك إدّى إذن الدمج ١٢/١٢ بعد ما التستات تعدّي وطريقة الرجوع تبقى واضحة، وقوله بعد كل دمج.
2. **الشغل اللي مااترفعش بيضيع** لما الكودسبيس يموت. ارفع الفرع بعد كل كومِت.
3. **ماتقولش «خلص» من غير نتيجة اتشغّلت بعد التغيير.** اقرا `EXIT=` الحقيقي، مش آخر سطر في `| tail`.
4. **الـsecret بيغلب الـdefault اللي في الكود** (`ZAD_MODEL_*` و`ZAD_GROQ_TEXT_MODEL`): تغيير الـdefault مابيغيّرش الإنتاج.
5. **الأدوات مش موجودة دايماً في الكونتينر.** اتأكد الأول، ولو ناقصة نزّلها:
   - Deno: `curl -fsSL https://deno.land/install.sh | DENO_INSTALL=$HOME/.deno sh`
   - Flutter فقط للـanalyze والتست. **Android SDK والمحاكي وبناء الـAPK ممنوعين محلياً** (القسم فوق).
6. **ماتستعملش agents غير لو المالك طلب** (بتصرف كوتة كتير). الشرايح اللي كلها كود ومحددة كويس تروح للعمّال الخارجيين: `.claude/skills/external-workers/SKILL.md`. **استثناء دائم:** شغل خطة الحلم (`ZAD_ECOSYSTEM_PLAN.md`) بيستعمل ١ Sonnet و١ أو ٢ Haiku بإذن المالك (١٢/١٢).
7. **الردود قصيرة:** إيه اللي اتغير وليه. من غير مقدمات، ومن غير إعادة الطلب.
8. لو اللي مكتوب في الدوكس عكس الكود: وقّف واسأل.
