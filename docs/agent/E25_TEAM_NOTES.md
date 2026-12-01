# نوتس فريق E25 (الدفعات B3 وما بعدها)

**اقرا الملف ده وبس، وبعدين الملفات اللي في صف دفعتك.** ماتستكشفش المشروع، وماتقراش `CLAUDE_HISTORY.md` ولا `SESSION_LOG.md`.
اللي تتعلمه ويفيد اللي بعدك ضيفه في «اللي اتعرف» تحت.

## قواعد
- مكوّنات مشتركة بس (`zad_flutter/lib/core/design/components/`): `ZadSheetHero`، `ZadEmptyState`، `ZadScene`، `zad_appear`، `zad_card`، و`ZadArt`/`ZadLottie`. مثال جاهز لنفس الشغل: `lib/features/family/presentation/family_art.dart` واستخدامه في `family_tabs.dart`.
- `ZadSpacing/ZadType/ZadColors`، RTL، نص جديد في `app_ar.arb` (بـ`@description`) و`app_ar_SA.arb` و`app_en.arb` ثم `flutter gen-l10n`. من غير إيموجي. تقليل الحركة بيثبّت كل حاجة.
- الشكل بس: مفيش تغيير منطق ولا كتابة ولا إعلان. زادو واحد في الشاشة. مفيش overflow على ٣٦٠×٦٤٠ بخط ×١٫٣ ومع الكيبورد.
- الشروط والنصوص القانونية: النص مايتغيرش حرف.

## ممنوع
`flutter build`، المحاكي، `flutter test` الكامل، `git commit/push/merge`، أي ملف في `supabase/`.

## التحقق
من `zad_flutter/` (`export PATH=$HOME/flutter/bin:$PATH`): `dart format` على الملفات المعدّلة، `flutter analyze`، `flutter test <ملف التست الجديد>`. رجّع `EXIT=` الحقيقي.
التست: على نمط `test/features/family/family_visual_test.dart`.

## ملفات الدفعات (تحت `zad_flutter/lib/features/`)
- **B3:** `profile/presentation/{profile_sub_screens(900),consumption_pattern_screen(385),automation_diagnostics_screen(401)}`، `notification_reads/presentation/notification_reads_screens(225)`، `auth/presentation/{sign_out_action(99),terms_content(117)}`، `support/presentation/terms_screen(163)`
- **B4:** `brain/presentation/{memory_screen(545),staff_screen(180),agent_action_log_screen(260),brain_health_screen(495),guard_events_screen(224),profile_sheet(314),why_changed_sheet(229)}`، `intelligence/presentation/executive_dossier_sheet(327)`، `family/presentation/parent_report_*`، `goals/presentation/life_goal_picker_sheet(319)`، `modes/presentation/modes_cards(582)`

## اللي اتعرف
- ديالوج فيه رسمة رأس: استعمل `ZadHeroDialog(art:, tint:, title:, ...)` (`core/design/components/zad_hero_dialog.dart`)، ومعاه `scrollable: true`. ماتبنيش `AlertDialog.icon` بإيدك: لو اتقلبت `null` والكيبورد بيطلع، الحقل بيضيّع تركيزه. التست: `test/core/design/dialog_focus_test.dart`. ولا تستعمل الودجت جوه `Scaffold.body` (الكيبورد مابيبانش فيه).
- (B4) `CompanionOrb` مابيقراش تقليل الحركة لوحده: ابعت `animated: !MediaQuery.disableAnimationsOf(context)`.
- (B4) خلّي `ZadIdleMotion.loops = true` في تست الشكل عشان تقليل الحركة هو اللي يتختبر (مثال: `test/features/brain/brain_visual_test.dart`).

- (B5) شيت `showModalBottomSheet` من غير `isScrollControlled` حدّه ٩/١٦ من الشاشة: أي رأس مرسوم فيه لازم جواه `SingleChildScrollView`. وأي `ZadEmptyState` تحت رأس شيت في `Column` لازم `Flexible(child: SingleChildScrollView(...))`.
- (B5) ديالوج `scrollable: true` ماتسيبش جوه محتواه `SingleChildScrollView` تاني. ومحتوى تحميل جوه ديالوج مرسوم = `ZadShimmer` وبس (الرسمة في الرأس).
- (B5) `test/architecture/arabic_literals_test.dart` واقع من B4: `brain/presentation/staff_screen.dart: 15 → 21` (من B5 مفيش زيادة). شغّله مع أي دفعة.
- (B5) تست شكل لعدة شيتات مع الكيبورد (`ValueNotifier` للـ`viewInsets` + فحص التركيز): `test/features/scan/scan_visual_test.dart`.

## خريطة B4 (من الكشّاف، السطور تقريبية)
- `memory_screen`: تحميل :180 و:338 و:538، فاضي :185 (ZadEmptyState)، خطأ :151، حوار :66، تست `memory_screen_test`.
- `staff_screen`: تحميل :133، فاضي :112، خطأ :125، تست موجود.
- `agent_action_log_screen`: تحميل :119، فاضي/خطأ :115-132، حوار :62، تست موجود.
- `brain_health_screen`: تحميل :143، فاضي :146 و:291، خطأ :316، تست موجود.
- `guard_events_screen`: تحميل :145، فاضي :59، خطأ :134، `_empty` :167، تست موجود.
- `profile_sheet`: رأس الشيت :135 (نص مكتوب في الكود)، من غير تست.
- `why_changed_sheet`: تحميل :145، فاضي :112، مفيش فرع خطأ، من غير تست.
- `executive_dossier_sheet`: عناوين مكتوبة في الكود :214-247، وإيموجي :101 :182 :213 :220 :247 (:101 نص مشاركة، راجع تسته قبل التغيير).
- `parent_report_scene/section`: بيستعملوا `ZadScene`، تست `parent_report_test`.
- `life_goal_picker_sheet`: خيارات :112-167، خطأ :186، من غير تست.
- `modes_cards`: حوارات :154 :464 :556، تست `modes_test`.

## خريطة B5 (من الكشّاف، بـgrep، السطور تقريبية)
- مفيش إيموجي في ملفات B5، ومفيش `ZadSheetHero`/`ZadScene`/`ZadLottie` فيها.
- `scan/camera_choice_sheet`: شيت :31، من غير تست.
- `scan/photo_scan_sheet`: شيتات :28 :33، تحميل :163 :294، إعادة :182، تست `photo_scan_test`.
- `scan/document_scan_sheet`: شيت :28، تحميل :160 :449، تستين.
- `maintenance/trusted_technicians_sheet`: شيت :21، حوار :269، تحميل :158، فاضي :168، من غير تست.
- `budget/budget_gate_screen` :56، من غير تست. `budget_category_dialogs`: :29 :131، تحميل :143، فاضي :151، من غير تست.
- `shared/quota/.../attempts_chip`: شيت :93، تست موجود.
- `places/street_alerts_section`: :203 :237، تست موجود. `home/essential_permissions` :146، تست. `home/campaign_stories` :29 :127، تست.
- `pharmacy/presentation` (١٩ ملف، فيها `ZadArt`/`ZadEmptyState` جزئياً): الشيتات في `add_sheet` :25، `dialogs` :52 :134، `form_openers` :19 :52، `times_sheet` :19؛ تحميل `family` :183 و`scan_row` :119. تستات `test/features/pharmacy/`.
- (B3) `core/design/components/zad_art_loading.dart` = `ZadArtLoading(art:)`: حالة تحميل مرسومة جاهزة بدل `CircularProgressIndicator`، ومن غير نص جديد.
- (B3) `ZadAppearOnEntry` مابيحترمش تقليل الحركة؛ لأي دخول جديد استعمل `ZadScene` (للـbox بس، مش حوالين scrollable).
- (B3) `Center(child: ZadSheetHero(art: ...))` من غير عنوان = رسمة رأس بتصغر لوحدها على الشاشة القصيرة. جوه `Scaffold.body` الكيبورد مابيبانش في `viewInsets`.
- (B3) شاشات حسابي الفرعية نصها مكتوب في الكود وبعض تستاتها من غير l10n delegates: ماتضيفش `context.l10n` فيها. التست الكامل للنمط: `test/features/profile/profile_visual_test.dart` (`ProviderScope(retry: (_, _) => null)` عشان حالة الخطأ).

## الناقص في E9/E10/E11/E13 (حصر الكشّاف ٢٠٢٦-١٢-٠١)
- E9: كريسماس ٢٥/١٢ مش موجود (قبطي بس، مستني قرار المالك). عوالم المسرح (الشيف، خريطة العقل) ماتأكدتش.
- E10: الصيدلية موجودة (planner + RPC + cron + فانكشن). السينما وصيانة العربية مش مبنيين.
- E11: أمازون في `shopping_list_view` و`chef_missing_chips`؛ باقي أماكن النواقص و#605 ونص الأذونات/الجولة محتاجين فحص.
- E13: متنفذ. الفاضل تأكيد حالات التست و«مفيش إعلان في اللعب/وضع الطفل» وapp-open بعد ٤ ساعات.
- مفيش TODO/FIXME ولا تستات متعطلة (تستات الصور مشروطة بـ`ZAD_SCREENS`).

## حصر E14/E15 (٢٠٢٦-١٢-٠١)
- **E15:** مفيش أي `zad_view_*` بترجّع قرار OR للواجهة. `zad_view_family_home` من غير قارئ. محتاج شغل سيرفر (عرض/RPC فيه القرار وسببه) ثم كارت واحد في المشاهد.
- **E15 موديولات `_shared/or` من غير مستدعي:** basketMilp, memberWallets, undoPolicy, weeklyPatterns, tripReport, tripFamilyShare, trendSurgeRead, ventGuard, intentBatch, jobQueue وغيرها (تأكد بـgrep قبل التوصيل).
- **E14 كتابة مباشرة خارج استثناءات AGENTS_CONTEXT:43** (راجع القاعدة نفسها قبل أي تغيير): `pharmacy_remote` :207 :282 :292 :302، `inventory_remote` :74 :87 :136 :145، `modes_repository` :56-82، `memory_remote` :110 :150 :184، `category_budgets_store` :122، `profile_controller` :151-196، `home_amazon_row` :399.
- `server_contract_test` بيحرس أسماء `zad_*` بس، مش الكتابة المباشرة.
