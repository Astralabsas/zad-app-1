# E7 الباقي — مشاهد الدعم والبنك والسوق والاقتراحات

**نمط واحد (مؤكد من الكود):** ملف مشهد = `StatelessWidget` بـenum مراحل وسطر زادو واحد، ملفوف بـ`ZadScene` (`lib/core/design/components/zad_scene.dart`). المرجع: `lib/features/scan/presentation/scan_scene.dart` (`ScanPhase`، `ValueKey('scan-scene-${phase.name}')`، `CompanionOrb(state, size: 64)`، النص جوه `Semantics(liveRegion: true)`). السطر من ARB عبر `context.l10n` (مفاتيح بنمط `scanSceneWaiting`) في `lib/core/l10n/app_ar.arb` و`app_en.arb`، وبعدها `flutter gen-l10n` (الملفات المولّدة في `lib/core/l10n/generated/` بتتكومِت). المشهد أول عنصر في عمود الشاشة والـphase محسوب inline (`nearby_view.dart:82`). التست: `test/features/<f>/<f>_scene_test.dart` بنمط `scan_scene_test.dart`.

**القواعد:** من غير إيموجي. العربي مصري قصير ومن عينات النص اللي عندك في ARB للمشاهد القديمة (نفس النبرة). ماتغيّرش منطق أي شاشة ولا السيرفر: مشهد عرض بس. لا إعلانات في المشاهد دي (`adAllowed` يفضل false). وضع الطفل: مشهد من غير نكات.

## الشرايح (كومِت لكل واحدة)
1. **دعم** `lib/features/support/presentation/help_support_screen.dart` (class `HelpSupportScreen`): `SupportScene` بمراحل `waiting` (مفيش رسايل بعد) / `chatting` / `ticketSent` (بعد فتح تذكرة عبر `support_tickets.dart`).
2. **بنك** `lib/features/bank/presentation/bank_access_guide_screen.dart` و`bank_access_card.dart`: `BankScene` بمراحل مشتقة من `state.health` الموجود في الكارت (اقرا السويتش، واعمل phase لكل حالة من غير ما تخترع حالات) + مرحلة `guideStep` للدليل.
3. **سوق** `lib/features/market/presentation/market_selection_screen.dart`: `MarketScene` بمراحل `picking` / `picked` (لما `MarketPickerGrid` يرجّع اختيار؛ اقرا الـcallback الموجود).
4. **اقتراحات**: مفيش feature اسمه suggestions. المشهد يتحط في `budget/presentation/budget_suggestion.dart` (`BudgetSuggestionCard`: مرحلة `idle`/`applied`/`dismissed` من أزرار Apply/Dismiss الموجودة) و`affiliate/presentation/affiliate_suggestion.dart` (`AffiliateSuggestionSection`: مرحلة `consent`/`browsing`). ماتعملش شاشة جديدة.

## التحقق (لكل شريحة)
`dart format -l 80` على الملفات اللي لمستها، `flutter analyze` (EXIT=0 وصفر issues)، `flutter test` على ملف تست المشهد الجديد + ملفات التست الموجودة للشاشة اللي اتعدّلت (اعمل grep عن `<screen>_test.dart`). ممنوع `flutter build` والمحاكي و`flutter test` الكامل. **ممنوع تغيّر** `zad_shell.dart:155-164` أو بار التنقل.
