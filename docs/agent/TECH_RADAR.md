# رادار التكنولوجيا لزاد (١٣/١٢/٢٠٢٦)

بحث على النت يوم ١٣/١٢، ومقارن بالموجود في الكود. المصادر في آخر الملف، وأغلبها مقالات مقارنة من شركات، فأي حاجة هنا محتاجة تجربة صغيرة قبل ما نعتمدها.

## موجود عندنا وكويس
- **HiGHS** للحسابات (LP/MILP) في `_shared/or`. نفضل عليه ونتأكد من آخر نسخة.
- **pg_cron** للمواعيد، و**pgvector** للذاكرة، و`valid_from/valid_until` في جداول كتير.
- **فلاجات + قياس قبل الفتح** (قرار المالك ١٣/١٢)، و**k-anonymity** في الجمهور (٣ بيوت على الأقل).

## الناقص، بالأولوية

| الأولوية | إيه | ليه | يخدم |
|---|---|---|---|
| ١ | **Langfuse self-hosted** (MIT) أو OpenTelemetry: تتبّع كل نداء للمودل والأدوات، وتقييم بعيلات الاختبار | النهارده مش شايفين ليه زاد قال اللي قاله، ولا بنقيس الجودة بعد كل تغيير | ٤.٥، ١.١٣، A14 |
| ٢ | **Supabase Queues (pgmq)**: الأحداث تتحط في طابور بتسليم مضمون وإعادة محاولة، بدل ما الكرون يدوّر عليها | ٣.٢ «الأحداث تحرّك ردود أفعال» محتاج تسليم مرة واحدة من غير ما حاجة تضيع | ٣.١، ٣.٢ |
| ٣ | **ذاكرة زمنية زي Graphiti**: كل معلومة ليها «صحيحة من إمتى لإمتى»، والجديدة تقفل القديمة بدل ما تمسحها. نعملها في Postgres نفسه، من غير خدمة جديدة | «الطفل ذوقه اتغير» و«إمتى بدأت وإمتى اتغيرت» | ٣.٤، ٣.٧، ٣.١٠ |
| ٤ | **Gemini File Search** للمستندات والفواتير، و**الأدوات المدمجة مع function calling في نفس الطلب** | وكيل الويب والمستندات من غير ما نبني بحث بنفسنا | ٤.١٢، ٤.١١ |
| ٥ | **Gemini Live API** للصوت المباشر | محادثة صوت حقيقية مع زادو، بدل تسجيل وبعدين رد | ١.١٧، رؤية Jarvis |
| ٦ | **flutter_gemma (Gemma 4 E2B على الموبايل)** | تصنيف رسايل البنك والإشعارات أوفلاين ومن غير ما الداتا تطلع من الموبايل | ٣.١، الخصوصية |
| ٧ | **Promptfoo** لتستات البرومبت في الـCI | حالته في ٢٠٢٦ مش واضحة، فنستعمل تستات Deno الموجودة مع Langfuse بداله | |

## مبادئ ناقصة
- **Outbox**: كل كتابة تكتب حدث في نفس المعاملة، وبعدين الطابور يوزّعه (٣.١ و٣.٢).
- **التطوير بالتقييم**: كل تغيير في البرومبت أو المودل يتقاس على عيلات الاختبار الـ٨ قبل الدمج.
- **الذاكرة ثنائية الزمن**: إمتى حصلت المعلومة، وإمتى عرفناها.
- **الوكيل بيخطط وبعدين بينفّذ** (plan → act → check)، والتنفيذ دايماً من الباب الواحد وبتأكيد.

## الجاي
أول تجربتين صغيرتين: pgmq لنوع حدث واحد في ٣.٢، وLangfuse على `zad-brain` بس في بيئة تجربة. كل واحدة PR صغير ورا فلاج.

## المصادر
- ذاكرة الوكلاء: https://dev.to/agdex_ai/letta-vs-zepgraphiti-vs-mem0-choosing-an-ai-agent-memory-architecture-155a ، https://www.cognee.ai/open-source-memory-frameworks-llm-agents
- Supabase: https://supabase.com/features ، https://supabase.com/changelog/43465-developer-update-march-2026
- flutter_gemma: https://pub.dev/documentation/flutter_gemma/
- HiGHS: https://www.npmjs.com/package/highs ، https://cdn.jsdelivr.net/npm/@bubblyworld/highs-ts@1.2.0/README.md
- Gemini: https://ai.google.dev/gemini-api/docs/changelog
- التقييم والتتبّع: https://langfuse.com/docs ، https://mlflow.org/articles/tags/rag-evaluation-tools/

---

## تدقيق نقاط الضعف وترقيات التكنولوجيا العالمية (١٨/١٢/٢٠٢٦)

تقييم صريح ومبني على حقائق الكود وتشغيلات CI والمحاكي اليوم، يحدد أهم نقاط الضعف الحالية، وأقوى التقنيات مفتوحة المصدر المُتحقَّق منها (2025/2026)، و٦ تجارب «إبهار عالمي» تميّز زاد في السوق العربي والعالمي.

### ١. أهم ٨ نقاط ضعف حقيقية في زاد اليوم (بالأرقام والأدلة)

| # | نقطة الضعف | الدليل الفعلي من الكود / التشغيل | الأثر والعلاج المقترح |
|---|---|---|---|
| ١ | **أغلب قدرات الذكاء الجديدة ما زالت مقفولة وراء فلاجات في الإنتاج** | فلاجات `ZAD_AWARE` و`ZAD_ONE_CARD` و`ZAD_DECISION_CARD` و`ZAD_FAMILY_COUNCIL` و`ZAD_FAMILY_MESH` و`ZAD_NATIVE_ALARM` كلها `OFF` افتراضياً؛ العميل الحي لا يلمس القفزة بعد | تشغيل خطة التفعيل التدريجي (`PRODUCTION_FLAGS_CHECKLIST.md`: بيت المالك ← عيلات الاختبار ← 10% ← الكل) مع التراجع التلقائي |
| ٢ | **خط أساس قبول الاقتراحات أقل من `1%`** | الأرقام المرصودة: `2` من `297` اقتراح اتنفّذوا، و`283` بلا رد، وسيناريوهات قبول `0/3` | ربط `loadNightlyAcceptSummary` (`4.5`) و`Langfuse` لتقييم كل برومبت واقتراح قبل فتح أي فلاج جديد |
| ٣ | **تضخم تخزين أرتيفاكتس GitHub Actions (`153.15 GB`)** | تدقيق API اليوم: `1,866` أرتيفاكت نشط (`0` منتهي)، منها `79.3 GB` `app-debug` و`39.9 GB` `app-release-aab` و`32.3 GB` `app-release` (`145.92 GB` أقدم من 7 أيام)؛ أفشل كل خطوات `upload-artifact` في تشغيلة `50361071719` | حذف الأرتيفاكتس الأقدم من 7–14 يوم بعد موافقة المالك، وتعميم `retention-days: 5` على كل الـworkflows |
| ٤ | **مهلة المحاكي السحابي (`exit=124`) و١٣ زر ميت** | في `50361071719`: 6/6 رحلات و16/16 شاشة نجحوا بـ0 `StateError`، لكن `visual_check.sh` ضرب مهلة `22m` عند الصورة 166 (~3 دقايق أُهدرت في إعادة Gradle)، و`backend_check.sh` علّقت ~8.8 دقايق على `store_offers` بعد فشل Native Ad (`code 0`) مع `13 DEAD` | تمرير `--use-application-binary` لتفادي إعادة البناء، تقسيم تصوير الشاشات أو رفع المهلة، وفرز الـ13 زر ميت (أغلبها تابات نشطة أو Semantics مكررة) |
| ٥ | **تحذيران حقيقيان في الباك إند على حساب QA** | في لوج `50361071719`: خطأ `PostgrestException (23502)` مرتين (`null value in column "confidence" of relation "zad_pantry_bets"`), و`RealtimeSubscribeStatus.channelError` على اشتراك `public.zad_family_shares` بفلتر `family_id` | إضافة قيمة افتراضية/تمرير `confidence` في `zad_pantry_bets` والتحقق من تفعيل Realtime Publication وصلاحيات `zad_family_shares` |
| ٦ | **غياب مجلد `zad_flutter/ios/` بالكامل** | التحقق المحلي: `zad_flutter/ios` غير موجود أصلاً؛ رغم إضافة guards لـiOS في `play_billing.dart` لا يوجد مشروع Xcode ولا macOS CI ولا WidgetKit/Live Activities | توليد `ios/` وإعداد macOS CI وAPNs لفتح سوق الخليج الضخم على iPhone |
| ٧ | **جدولة العيلة متعددة الأدمغة تبدأ بـHeuristics لا MILP كامل** | رغم وجود HiGHS في `_shared/or`، محرك تعارضات العيلة يبدأ بقواعد حتمية مبدئية قد لا تعطي الحل الأمثل رياضياً في الجداول المزدحمة (مواعيد + سواقين + ميزانية + نوافذ طاقة) | ترقية `familyOrOptimizer.ts` تدريجياً لاستخدام `ERGO-Code/highs-js` (WASM) في التعارضات المركّبة (`8.7`) |
| ٨ | **صوت Push-to-Talk ومزامنة شبكية بدل Local-First** | الصوت الحالي تسجيل ثم رفع ثم رد (تأخير ثوانٍ بلا مقاطعة)، وبعض الشاشات تنتظر الشبكة، ورسوم الرفيق البرمجية أقل حيوية من آلات الحالة التفاعلية | الانتقال لـ`sherpa-onnx` + Gemini Live API (`8.6`)، وتجربة `PowerSync`/`Drift` للـLocal-First و`Rive` للرفيق الحي |

### ٢. التقنيات والمستودعات مفتوحة المصدر المُتحقَّق منها (2025/2026)

| المجال | المستودع / التقنية | الرخصة | لماذا يناسب زاد؟ | المخاطر / التكلفة |
|---|---|---|---|---|
| **كلمة تنبيه وVAD على الموبايل** | [`k2-fsa/sherpa-onnx`](https://github.com/k2-fsa/sherpa-onnx) (+ Silero-VAD) | **Apache-2.0** (+ **MIT** لـSilero-VAD) | يعمل 100% أوفلاين على Android/iOS عبر C++ FFI في Flutter لكلمة «يا زاد» وكشف الصوت بدون إرسال أي صوت للسحابة قبل النداء | حجم النموذج ~20–40 MB؛ مراجعة رخصة أي وزن صوتي إضافي (ونستبعد النماذج الافتراضية لـ`openWakeWord` لأنها `CC BY-NC-SA 4.0` غير تجارية) |
| **صوت حي بمقاطعة (Barge-in)** | **Gemini Multimodal Live API** (`BidiGenerateContent` WebSocket + جسر WebRTC مثل LiveKit/Pipecat) | خدمة Google API (استهلاك) | محادثة صوتية وفيديو فورية ثنائية الاتجاه بـVAD مدمج ومقاطعة فورية واستدعاء أدوات `zad-brain` | تكلفة دقائق البث؛ يجب ربطه بـ`budgetGuard` وسقف جلسة + مسار مجاني/نصي بديل |
| **أوبريشن ريسيرش (MILP/LP)** | [`ERGO-Code/highs-js`](https://github.com/ERGO-Code/highs-js) (سابقاً `lovasoa/highs-js`) | **MIT** | حلّال HiGHS عالمي مترجم لـWASM يعمل داخل JS/Deno لحل مسائل LP/MILP/QP (تعارض مواعيد العيلة، السواقين، الميزانية) | نحدّ حجم المسألة والمهلة داخل Edge Function؛ (ونستبعد `glpk.js` بسبب رخصة **GPL** التقييدية) |
| **توجيه وجدولة ثقيلة (CP-SAT)** | [`google/or-tools`](https://github.com/google/or-tools) | **Apache-2.0** | حلّال CP-SAT وتوجيه مسارات مثالي لمشاوير السواقين المتعددة والجدولة المعقدة عند التوسع | ثقيل على Edge/WASM؛ يُشغَّل في Worker/خدمة خلفية منفصلة عند الحاجة فقط |
| **ذاكرة زمنية متعددة الوكلاء** | [`getzep/graphiti`](https://github.com/getzep/graphiti) · [`mem0ai/mem0`](https://github.com/mem0ai/mem0) · [`letta-ai/letta`](https://github.com/letta-ai/letta) | **Apache-2.0** (للثلاثة) | `Graphiti` يعطي نمط إبطال الحقائق الزمني (`valid_from/valid_until`)، و`Mem0` طبقة تفضيلات فرد/عيلة، و`Letta` فصل الذاكرة الأساسية عن الأرشيف | لا نضيف قاعدة رسم مدفوعة فوراً؛ نطبق نمط `Graphiti` + `Letta` داخل Postgres/pgvector القائم لتقليل التكلفة |
| **مزامنة Local-First في Flutter** | [`powersync-ja/powersync.dart`](https://github.com/powersync-ja/powersync.dart) + [`simolus3/drift`](https://github.com/simolus3/drift) (أو `electric-sql`) | **Apache-2.0** (PowerSync/ElectricSQL) · **MIT** (Drift) | قراءة وكتابة فورية (`0ms`) على SQLite المحلي مع مزامنة WAL تلقائية مع Supabase Postgres وعمل كامل أوفلاين | يحتاج خدمة PowerSync Open Edition أو Cloud وتصميم Sync Rules متطابقة مع RLS |
| **رفيق حي تفاعلي 60fps** | [`rive-app/rive-flutter`](https://github.com/rive-app/rive-flutter) | Runtime مفتوح المصدر (MIT/متساهل؛ المحرر Freemium) | آلات حالة تفاعلية لزادو تستجيب لحظياً لحالة الميزانية والدواء واللمس والصوت والمواسم | يتطلب أصول `.riv` مصممة باحتراف واختبار أداء على أجهزة أندرويد الاقتصادية |
| **البيت الذكي (Smart Home)** | [`matter-js/matter.js`](https://github.com/matter-js/matter.js) + [`home-assistant/core`](https://github.com/home-assistant/core) | **Apache-2.0** | تحكم محلي مفتوح المعيار في أجهزة البيت (مكيف، إضاءة، أقفال، حساسات) عبر بروتوكول Matter أو نوايا Home Assistant بدون تبعية لمزوّد واحد | يحتاج اختبار أجهزة حقيقية وبوابة محلية وتأكيد الباب الواحد لأي فعل حساس |
| **ويدجات الشاشة الرئيسية** | [`ABausG/home_widget`](https://github.com/ABausG/home_widget) | **BSD-3-Clause** | ويدجات أندرويد وiOS موحّدة لعرض الجرعة القادمة، المتاح من الميزانية، وزر «يا زاد» بضغطة | صيانة قوالب أصلية منفصلة لـAndroid Glance وiOS WidgetKit |
| **تشفير طرف لطرف (E2EE)** | [`sodium`](https://pub.dev/packages/sodium) (`sodium_libs` / `libsodium`) + [`dint-dev/cryptography`](https://github.com/dint-dev/cryptography) | **BSD-3-Clause + ISC** / **Apache-2.0** | تشفير حقيقي لخزنة مستندات العيلة وكارت الطوارئ على الجهاز قبل الرفع للسحابة | تصميم استرداد مفتاح العيلة (Recovery Key) ضروري لمنع فقدان البيانات نهائياً |

### ٣. أفضل ٦ تجارب «إبهار عالمي» (Wow the World) — ميزة تنافسية غير مسبوقة

1. **شبكة أدمغة العيلة + الأوبريشن ريسيرش الصامت («الأولى والأصح»):** كل فرد في البيت له وكيله الخاص، وعند أي تعارض (دكتور الجدة vs امتحان الابن vs السواق vs الميزانية) تتفاوض الأدمغة في الخلفية برياضيات OR لتخرج بخطة واحدة متفق عليها، وكل فرد يصله دوره فقط بأسلوبه — بدون فوضى جروبات الواتساب.
2. **«يا زاد» الحي بالمقاطعة (Arabic Hands-Free Jarvis):** نداء محلي «يا زاد» أوفلاين (`sherpa-onnx`) يفتح محادثة صوتية فورية بالعامية المصرية أو السعودية (Gemini Live API) تقاطعها في نص الكلام وتنفّذ فوراً على الموبايل (منبه، تايمر للفرن، منبه لابنك، تسجيل مصروف، فتح شاشة) في أقل من ثانية.
3. **التناغم العائلي حسب العمر والميول والاحتياجات (`MemberLifeProfile`):** أول نظام بيتي يضبط نبرته وخططه لكل جيل — لغة لعب وتشجيع للطفل بلا أي ضغط مالي، احترام ومختصر للمراهق بلا «زن»، صوت هادي وواجهة بسيطة للجد/الجدة، وملخص تنفيذي للأب والأم — ويقترح خروجات وميزانيات ترضي ميول الكل وتحترم وقت الراحة والدواء والمذاكرة.
4. **الوسيط الهادئ وعزل البيتين (Calm Mediation + Co-Parenting Shield):** ميزة إنسانية نادرة؛ عند إرسال رسالة متوترة بين الشريكين أو الأهل يقترح زاد صياغة أهدأ وأذكى (اختيارية تماماً وبموافقة المرسِل)، وفي بيوت الأبوين المنفصلين يزامن الدواء والمدرسة والسواق للطفل المشترك مع جدار خصوصية مطلق يمنع تسرب أي معلومة مالية أو شخصية.
5. **زادو الحي + البيت المحيطي (Rive Companion + Home Widgets + Matter):** الرفيق لم يعد أيقونة ساكنة — يتحرك على الشاشة الرئيسية (ويدجت) ويتفاعل مع نبض البيت والأجهزة الذكية (Matter/Home Assistant): يفرح عند تحقيق هدف توفير، ينبّه بلطف وقت دواء الجدة، ويقترح «أشغل المكيف قبل ما توصلوا البيت بـ10 دقايق؟».
6. **خزنة العيلة المشفّرة E2EE + كارت الطوارئ الفوري أوفلاين:** وثائق العيلة الحساسة وتاريخ الأمراض والحساسية والأدوية الدائمة مشفّرة بمفتاح لا يملكه إلا البيت نفسه (Zero-Knowledge)، وتفتح أوفلاين بالبصمة في ثانية داخل أي مستشفى أو سفر دولي.

### ٤. مصادر التحقق الإضافية (١٨/١٢/٢٠٢٦)
- الصوت وكلمة التنبيه: https://github.com/k2-fsa/sherpa-onnx ، https://github.com/dscripka/openWakeWord ، https://ai.google.dev/gemini-api/docs/live
- الذاكرة متعددة الوكلاء: https://github.com/mem0ai/mem0 ، https://github.com/getzep/graphiti ، https://github.com/letta-ai/letta
- الأوبريشن ريسيرش (WASM/MILP): https://github.com/ERGO-Code/highs-js ، https://github.com/google/or-tools
- Local-First والواجهة والبيت الذكي والتشفير: https://github.com/powersync-ja/powersync.dart ، https://github.com/simolus3/drift ، https://github.com/rive-app/rive-flutter ، https://github.com/matter-js/matter.js ، https://github.com/home-assistant/core ، https://github.com/ABausG/home_widget ، https://github.com/dint-dev/cryptography
