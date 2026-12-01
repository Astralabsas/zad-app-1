# نوتس فريق E25 (الدفعات B3 وما بعدها)

**اقرا الملف ده وبس، وبعدين الملفات اللي في صف دفعتك.** ماتستكشفش المشروع، وماتقراش `CLAUDE_HISTORY.md` ولا `SESSION_LOG.md`.
اللي تتعلمه ويفيد اللي بعدك ضيفه في «اللي اتعرف» تحت.

## الفريق الحالي (E26/E15، من ٢٠٢٦-١٢-٠١): ١ Sonnet + ٢ Haiku، المدير الجلسة الرئيسية
| العامل | الشغل | المكان |
|---|---|---|
| Sonnet G | E26c كارت صالة البيت | `.claude/worktrees/e26c` (`feat/e26c-family-lounge`) |
| Haiku كشّاف | خريطة E26a/E26b (الأنماط، `household_role`، ترتيب الرئيسية) | قراية بس في `f3`، يرجّع النص للمدير |
| Haiku مشغّل | رسم الشاشات PNG محلياً (`screens_png_test`) وحصر المكسور | `f3`، من غير تعديل كود |

- قبل ما تبدأ: `E25_WIRING_AUDIT.md` (كل شاشة بتقرا منين) وقسم «اللي اتعرف». ماتعيدش الفحص ده.
- الاستشارة عن طريق المدير: سؤالك أو اكتشافك يرجع في التقرير، والمدير يحطه هنا ويبعته للي محتاجه.
- المساحة ضيقة: ممنوع أي بناء أو تنزيل. شوف `df -h /workspaces` لو حاجة وقعت.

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
- (B6) أي `repeat()` بإيدك (`AnimationController` أو `flutter_animate`) لازم يقف مع تقليل الحركة و`ZadIdleMotion.loops`.
- (B6) رأس لعبة من غير ما ياكل من الملعب: `shared/companion/presentation/game_title.dart`. تست شكل فيه ديالوج الـPIN: `pump` بمدة، مش `pumpAndSettle` (فيه `Timer` دوري).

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

## أعطال المالك من الـAPK (b20f3643) — أولوية قبل B7
1. رفيق زاد التفاعلي فوق البار اختفي. بار منتجات شي إن بالصور مش ظاهر. (تحت الحصر)
2. لينك شي إن من البوت ما فتحش التطبيق؛ العمولة (شي إن وأمازون) أهم حاجة. (تحت الحصر)
3. دمج «أماكني» و«عروضي» و«متاجر قريبة» في صفحة واحدة بصور زادو، من غير تكرار.
4. البوت قال «عدلت» ومفيش تعديل: `CONFIRM_REQUIRED_TOOLS` (`zad-brain/validators.ts`) بيحوّل تعديل الفلوس لاقتراح بزرار تأكيد. المالك عاوز تنفيذ فوري للإضافة والمسح والتعديل ⇒ تنفيذ مباشر لطلب العميل الصريح + زرار تراجع (`zad_agent_undo`)، وممنوع الرد يقول «تم» من غير تنفيذ.
5. الإعلانات قليلة: `ADMOB_APP_OPEN_UNIT` فاضي في بناء الـAPK (إعلان الفتح مقفول)، و`AppOpenRule.minAbsence` = ٤ ساعات، و`InterstitialPacer` = فجوة ٤ دقايق وسقف ٤/ساعة.

## مواصفة F1 — العمولة (أول شريحة بعد B6، فرع `fix/affiliate-commission`)
- مبدأ: مفيش لينك أمازون/شي إن يخرج للعميل من غير عمولة. لينك مش مضمون = مايتعرضش كلينك شراء.
- أمازون غير eg/sa بيخرج خام (`shared/affiliate/domain/affiliate.dart:144-155`، `zad-brain/dealLink.ts:110-141`): وسّع التاج من `AMAZON_ASSOCIATE_TAG_<CC>`، ومن غير تاج حوّله لبحث على متجر المالك لسوق العميل.
- `telegram.ts`: `amazonButtonRows` :284 و`amazonAppRedirect` :125 يرفضوا اللي من غير `tag=`.
- شي إن: `sheinLinkButtons` :313-322 يقبل بس لينك جاي من قاعدة البيانات (onelink أو لينك القالب)، مش لينك كتبه الموديل (`chatDeals.ts:317-322` برومبت بس).
- شي إن يفتح التطبيق: تحويل `?open=shein` بـintent:// زي أمازون (باكيدج شي إن يتأكد منه)، وفي Flutter نفس ترتيب أمازون.
- سجّل كليك شي إن وأمازون في كل المسارات (`affiliate_repository.dart:103-113`؛ شي إن مالوش تسجيل خالص).
- fallback البار `20261129170000:103` بيحط onelink أي عرض ومن غير فلتر بلد: فلتر ببلد العميل أو ALL (مايجريشن جديد).
- تستات deno وflutter بتقع على الكود القديم لكل مسار.

## مواصفة F2 — الرفيق وبار شي إن
- رجّع `CompanionFloatingPet` في `zad_shell.dart` (اتشال في `048586b9`؛ كان جوه `ZadScrollAwayScope` وعلى الرئيسية) من غير زادو تاني في مشهد الرئيسية.
- `home_shein_strip.dart:90-92` بيرمي المنتج من غير صورة: صورة بديلة من `ZadArt`، وبار شي إن ظاهر لوحده مش مدفون آخر الصف.

## مواصفة F3 — صفحة واحدة «أماكني وعروضي»
- دلوقتي: `MyPlacesScreen` (تبويبات أماكني/عروض/محلات) و`NearbyDealsScreen` (نفس `DealsView`+`NearbyList`) و`OffersScreen` (عروضي). المطلوب شاشة واحدة بصور زادو، كل بيانات مرة واحدة، وكل المداخل (قائمة B5 في حصر `aae972`: drawer `places`/`deals`، `zad_shell` :264 :323، `agent_screen_router` :94، `offers_screen` :54، `screens_wiring` :92 :127 :128 :203 :217، `sections_grid` :165 :282، `home_quick_cards` :45، `home_deals_carousel` :203 :272) تفتح عليها.

## F4 البوت (تنفيذ فوري + تراجع) وF5 الإعلانات: بند ٤ و٥ فوق. F5 مستني موافقة المالك على الأرقام.

## الحالة الحية لشي إن (قراية من الإنتاج ٢٠٢٦-١٢-٠١)
- `zad_affiliate_offers`: لينكين OneLink للمالك، شغالين، بـ`koc_id`، لـEG/SA/ALL. دول مصدر العمولة المعتمد.
- `zad_shein_affiliate_config`: `store_code` و`link_template` لسه `REPLACE_ME` (لينك لكل منتج مش متاح؛ مش شرط للبار).
- `zad_shein_products`: ٥ منتجات، صفر صور وصفر لينكات ⇒ البار فاضي بسبب فلتر الصورة. كل منتج بياخد لينك العرض (OneLink).

## نتيجة F1 (٢٠٢٦-١٢-٠١، مش مرفوعة)
- البوابة: السيرفر `_shared/commissionLinks.ts`، التطبيق `commissionUrl` في `shared/affiliate/domain/affiliate.dart`. أي مسار جديد بيبعت أو بيفتح لينك متجر يعدّي عليها.
- SHEIN: زرار البوت من `shein_links` اللي العقل بيرجّعها (find_deals بس). `pushToTelegram` بيشيل أي لينك SHEIN (مفيش مسار استباقي بيبعت لينك معتمد حالياً).
- باكدج SHEIN = `com.zzkko` (ظاهر في `notificationOffers_test.ts` وصفحة بلاي «SHEIN-Shopping Online»). تحويل `?open=shein` لـonelink بس؛ لينك القالب بيفضل مباشر. ماتأكدش على جهاز إن التطبيق بيستقبل onelink بالـintent (لو لأ بيرجع للمتصفح). `MainActivity.kt` ماتبناش محلياً.
- تاجات AE/TR/US في التطبيق محتاجة `--dart-define=AMAZON_ASSOCIATE_TAG_<CC>`؛ السيرفر من أسرار المشروع. من غيرها اللينك بيبقى بحث على سوق العميل. في `pushToTelegram` وإشعار التطبيق مفيش بلد ⇒ amazon.sa.
- لينكات تتبع شبكات الشركاء (`zad_coupons`) اللي هوستها مش shein بتفضل؛ هوست shein المباشر بيتشال. لينك صفحة محل عادي مش أمازون/SHEIN ماتغيرش.
- تطبيقات قديمة لسه بتفتح `zad_my_deals` الخام (RPC مابيفلترش)؛ `home_deals` متفلتر من السيرفر.
- مايجريشن `20261201030000_shein_fallback_country.sql` (فلتر بلد لينك البار) + تستها في CI. ماتطبقتش على الحي. `affiliate_clicks` مااحتاجش تغيير (`product_id` nullable)، وكليكات SHEIN `source_screen = shein_…`.

## خريطة F3 (من الكشّاف ٢٠٢٦-١٢-٠١، تحت `zad_flutter/lib/`)
- الشاشات: `features/places/presentation/my_places_screen.dart` (٦٥٣؛ التبويبات :262-282، عن طريق `ZadSlots` في `screens_wiring` :275-276)، `features/nearby/presentation/nearby_deals_screen.dart` (٥٤)، `features/offers/presentation/offers_screen.dart` (٢٩٥؛ `OffersWorld` :86).
- المكرر: `DealsView` (`nearby/deals_view.dart:32`) و`NearbyList` (`nearby/nearby_view.dart:25`).
- مداخل MyPlaces: `sections_grid` :167، `home_nearby_stores` :57، `appointments_screen` :486، `screens_wiring` :92 :203.
- مداخل NearbyDeals: `zad_shell` :264 :323، `agent_screen_router` :94، `home_deals_carousel` :273، `offers_screen` :56، `screens_wiring` :127.
- مداخل Offers: `sections_grid` :282، `home_quick_cards` :45، `home_deals_carousel` :204، `screens_wiring` :128 :217. الدرج (بيانات بس): `zad_chrome` :657 :719.
- تستات: `places/places_world_test`، `offers/offers_world_test`، `nearby/{nearby_view,nearby_invite_card}_test`، `home/home_quick_cards_test`.

## طلبات المالك الجديدة (٢٠٢٦-١٢-٠١)
- **F5 الإعلانات (المالك طلب زيادتها):** فيديو أكتر، وإعلان مع طلبات الذكاء، وزرار واضح «شاهد إعلان وخد محاولة» جنبه «اشترك بريميوم». الأرقام المقترحة: فتح بعد غياب ٣٠ دقيقة بحد ٤/يوم؛ interstitial كل ٣ دقايق و٦/ساعة. مفيش إعلان في اللعب ووضع الطفل، والمشترك من غير إعلانات، وفيديو المكافأة باختيار العميل. تبدأ بعد F4.
- **F6 زادو في الرئيسية (المالك مش عاجبه):** صورة أنضف، أنيميشن وحركات، إبهار بصري؛ زادو واحد، وتقليل الحركة بيثبّته. تبدأ بعد F2 (نفس الملفات).

## خريطة F5/F6 (من الكشّاف، تحت `zad_flutter/lib/`)
- Interstitial: `shared/ads/domain/interstitial_pacer.dart` :72 فجوة ٤د، :75 ٤/ساعة، :78 بعد rewarded ٥د، :81 إحماء ٢د، :88-91 عقوبات. الاستدعاء `interstitialsProvider.atBreak` (`shared/ads/application/interstitials.dart` :21-45).
- Gate: `shared/ads/application/ads_policy.dart` :21. App open: `shared/ads/application/app_open.dart` :33 (٤ ساعات)، من `zad_app.dart` :61؛ الوحدة `core/env/zad_env.dart` :101.
- الذكاء: `shared/ads/presentation/ai_wait_ad.dart` (native مكتوم بعد ١٫٥ث، interstitial بعد ٦ث) ومتوصل في ١٠ أماكن. الـrewarded بضغطة بس (`watch_ad_button.dart`).
- **موجود فعلاً:** «شاهد إعلان وخد محاولة» + زرار الباقات في `attempts_chip.dart` :187-199، `out_of_attempts_card.dart` :58-63، `chat_screen.dart` :658-678، و`paywall_screen.dart` :443. الرئيسية `home_screen.dart` :250-265. الناقص إنهم يبقوا ظاهرين وواضحين مع طلب الذكاء.
- زادو: `home_screen.dart` :101-123 (`ZadWorldScaffold` + `HomeWorldScene`)، مرسوم كله `CustomPaint` (`shared/orb/presentation/companion_orb.dart` :421؛ blink :337، تلويح في `world_scaffold.dart` :171-208). مفيش صورة ولا Rive لزادو في `assets/` (`assets/rive` فاضي؛ `zad_mascot.dart` مستني `zad_mascot.riv`).
- **قرار المالك (٢٠٢٦-١٢-٠١):** الاتنين موجودين: زادو المشهد **و**الرفيق الطاير فوق البار، والرفيق حي: يكسر الجدار الرابع في حركاته وكلامه. (يلغي «زادو واحد» للرئيسية.)

## الجولة التانية (بعد دمج F2 وF4 في `fix/affiliate-commission`)
| العامل | الشغل | المكان |
|---|---|---|
| Sonnet C | F5 الإعلانات | `.claude/worktrees/f5` (`feat/f5-ads`) |
| Sonnet D | F6 زادو في الرئيسية + فقاعة الرفيق اللي بتغطي كارت الفلوس | `.claude/worktrees/f6` (`feat/f6-zado-look`) |
F3 بعد F6.

## اللي اتعرف (F2/F4)
- worktree جديد: `mkdir -p zad_flutter/build` و`flutter pub get` قبل `gen-l10n`/`dart format`.
- `ZadDotPulse` بيعمل `repeat()` من غير تقليل الحركة: لفّه بـ`TickerMode`.
- أي كلام لزادو على الرئيسية يعدّي على `zadFourthWallProvider` (`hold`/`takenFrom`).
- تطويل أوصاف أدوات العقل بيوقّع `promptBudget_test`.
- صورة الشاشات محلياً: `flutter test test/visual/screens_png_test.dart --run-skipped --tags screens-png --dart-define=ZAD_SCREENS=true --update-goldens` (الناتج `test/visual/out/`، ماتكمّتوش).

## حصر B7/B8 (كشّاف ٢٠٢٦-١٢-٠١)
- B7: قايمة الـ٢٤ شاشة «الجزئية» مش متسجلة في أي دوك (`E25_VISUAL_PLAN.md` فيه العدد بس). لازم تصنيف جديد قبل الشريحة.
- B8: ٤١ ملف في `zad_flutter/lib` فيهم إيموجي (أكترها `food_emoji`، `pantry_categories`، `brain_report`، `family_life_controller`، `tasbiha`)، وفي السيرفر أكترها `zad-telegram-bot/{telegram,index}.ts` و`zad-brain/{voiceMoments,shared}.ts`. منها مفاتيح داخلية: افحص إيه بيظهر للعميل قبل الشيل.

## خريطة E14/E15 المفصلة (كشّاف ٢٠٢٦-١٢-٠١)
- استثناءات الكتابة المباشرة في `AGENTS_CONTEXT.md:44` (ربط تليجرام، الفنيين، `zad_place_*`).
- E14 ليه باب جاهز: صيدلية (`zad_intent_pharmacy`، `20261128190000:413`، بس `pharmacy.*` مش في غلاف الموبايل `20261129060000:177-180`)، مخزن (`zad_intent_inventory`؛ kinds الحذف والشوبينج مااتأكدتش)، ميزانية التصنيف (`money.category_budget_set` موجود و`category_budgets_store:122` لسه مباشر).
- E14 محتاج باب جديد: `modes_repository` :56-81، `memory_remote` :110 :150، `profile_controller` :151-195، `home_amazon_row:400` (`affiliate_clicks`).
- E15 قرارات بتتحسب ومابترجعش في أي عرض: trend surge، restock alert، pharmacy shortage (`20261130140000:11`)، تنبيه الشريك. المرشح: `zad_view_pharmacy`/`pantry`/`money`. `zad_view_family_home` من غير قارئ.
- موديولات `_shared/or` بدون مستدعي: basketMilp، memberWallets، weeklyPatterns، tripFamilyShare، trendSurgeRead، intentBatch، ventGuard، tripReport.
- (F6) في التستات `ZadIdleMotion.loops = false` من `test/flutter_test_config.dart`: مشهد العالم وزادو واقفين، واللي بيختبر الحركة يشغّلها ويرجّعها بـ`addTearDown`. حركات زادو الذاتية دوال زمن في `shared/orb/presentation/orb_life.dart` (من غير `Timer`).
## اللي اتعرف (F5)
- أي مكان طلب ذكاء بيترفض للرصيد يستعمل `AdOrPremiumActions` (`shared/quota/presentation/`)، مش `WatchAdButton` لوحده. تستاته: لو `adsAllowedProvider` متثبت `false` ثبّت `kidsModeActiveProvider` كمان.
- شاشة لعبة جديدة: `with AdFreePlay` (`shared/ads/application/play_hold.dart`) عشان مفيش إعلان ملء شاشة وهي مفتوحة.

## قرارات المالك (٢٠٢٦-١٢-٠١، بعد الجولة التانية)
- `ADMOB_APP_OPEN_UNIT` اتضاف في GitHub Secrets، والدمج في `main` اتطلب (PR #910).
- الكريسماس ٢٥/١٢: للدول اللي بتحتفل بيه (أمريكا، أوروبا، لبنان…)، ومخفي في الخليج ومصر (رأس السنة والأعياد المحلية بس؛ كريسماس مصر القبطي الموجود زي ما هو).
- صيانة العربية (E10): **مش مؤجلة** (قرار أحدث ٢٠٢٦-١٢-٠١: مفيش تأجيل لأي حاجة).
- تاج أمازون السعودية `zad0b-21`: لسه مااتأكدش.

## نتيجة F3 (مش مرفوعة)
- الصفحة: `zad_flutter/lib/app/places_offers_screen.dart` (`PlacesOffersScreen`، الأقسام `places/offers/nearby`). المداخل: `ZadScreens.showMyPlaces` و`showOffersScreen` و`showNearbyStores`؛ لينك `deals` والدرج `deals` على قسم العروض. اتشال `NearbyDealsScreen` و`showNearbyDealsScreen` و`ZadSlots.dealsView/nearbyList`.
- تست الصفحة وصورها: `ZAD_SCREENS=1 flutter test test/app/places_offers_screen_test.dart --update-goldens` (الناتج `build/screens/places_offers_*.png`).
## نتيجة B8 (Sonnet F، ٢٠٢٦-١٢-٠١)
- مفيش إيموجي في نصوص `lib/` ولا في ردود/إشعارات البوت والعقل. الرسايل الجديدة من غير إيموجي، وبادئة التنفيذ في البوت بقت `اتسجل: ` / `تنفذ: ` (و`botDialect.PREFIXES` بيطابقها)، وأسطر الإيصالات `• ` (عشان `voiceReply` يفضل مايقراهاش بصوت).
- المتساب عن قصد: `food_emoji`، `pantry_categories`، أعلام `market.dart`، رموز الأطفال، تفاعلات شات العيلة، مفاتيح `achievements`، `tree_emoji` المتخزن (`tasbiha.stageEmoji` ورسمه بقى `ZadArt`)، قارئ `📊` القديم في `family_life`، regex المطابقة (`zadVoice`، `jokeFilter`، `checkInQuestion`، `videoLinks`، `voiceReply`)، برومبتات الموديل (`context.ts`، `chatTools`، برومبت `index.ts`)، علامة `✓` و`↔` النصية. إيموجي المايجريشنز (دوال SQL بتبعت إشعارات) لسه موجود: محتاج مايجريشن.
- برومبت النبرة (`persona.ts`) وعنوان اللحظة (`voiceMoments`) بقوا «من غير إيموجي».

## B7: الشاشات اللي كان تحميلها دوّارة سادة (بالـgrep)
- اتلمّعت بـ`ZadArtLoading`: `documents_screen`، `memory_graph_screen`، `family_screen` (موضعين)، `maintenance_screen`، `tasbiha_screen`، `companion_studio_screen`، `prices_screen`، `appointments_screen`، `statement_steps`، `achievements_screen`.
- فاضل: ديالوجين الانتظار في `profile_screen` (:370 :436)، و`offers_screen` :147 و`nearby/deals_view` :95 (صفحة F3). الدوّارات الصغيرة جوه الزراير مقصودة.
- التصنيف ده لدوّارة التحميل بس؛ حالات الفاضي/الخطأ السادة مااتحصرتش.

## صور الشاشات (محلي، ٢٠٢٦-١٢-٠١)
- من `zad_flutter/`: `flutter test test/visual/screens_png_test.dart --run-skipped --update-goldens`، الناتج `test/visual/out/` (مش متتبع).
- الإطارات السودا حوالين الزراير كانت من رسم ظلال التست مش من التطبيق (`debugDisableShadows`، اتقفلت في التست).
- مرشح للمراجعة: بيتي رسمة السلة مقصوصة من اليمين؛ عيلتي دايرة التنبيه فوق رأس المشهد؛ الترحيب خط أخضر صغير فوق شمال.
- مقصود: زادين في الرئيسية (طلب المالك «الاتنين»)، والرفيق بيعوم وبيتسحب، فتغطية فقاعته للكارت مؤقتة.

## خريطة E26a (من الكشّاف)
- CHECK والأسماء: `20261128120000_household_traits.sql:11` و`zad_intent_trait` :46 (مايجريشن جديد يوسّع الاتنين). آخر `zad_commit_intent`: `20261128150000:8`.
- `trait.*` **مش** في قايمة غلاف الموبايل `zad_commit_my_intent` (آخر تعريف `20261130100000:257`): لازم تتضاف عشان التعريف يكتبها.
- TS: `zad-brain/commitIntent.ts:174` نص `invalid_trait`. تست: `sql/tests/household_traits_test.sql` (و`edge-functions.yml:348`).
- Flutter: `introduce_yourself_screen.dart` :90 :254، `customer_profile.dart:19` (`ProfileOptions.roles`)، `profile_sheet.dart:157`. تست `introduce_yourself_test.dart`.

## خريطة E26b
- `home_screen.dart`: الترتيب :139-175، «شوف أكتر» `_more` :208-281. تست الترتيب `home_screen_test.dart:542-592`.
- `zad_view_home` (`20261128190000:216-248`) مابترجعش دور ولا أنماط: الترتيب لازم ييجي من السيرفر في نفس العرض.

## E27 عيلتي وعقل زاد (طلب المالك ٢٠٢٦-١٢-٠١)
**الفايب:** نفس العوالم الموجودة بالظبط، مش تصميم جديد: مشهد مرسوم فوق (`FamilyScene` / `ZadScene` / `ZadArt`)، عنوان كبير يمين وسطر ملوّن تحته، كروت `ZadWorldCard` بيضا، صف «متصلة بـ» تحت. الشخصيات من `CompanionOrb` (`CompanionPersona`/`CompanionOutfit`). مرجع شكل: `test/visual/out/13_family.png` و`worlds/brain_hub.png` و`worlds/tasbiha.png` (اترسموا محلياً).
**المرجع للفكرة بس (مش للشكل):** https://claude.ai/artifact/B2SQHgSwDNyFuNGshZ1PEm

### E27a عيلتي (worktree `.claude/worktrees/family-ui`، `feat/e27-family-world`)
المشكلة: الصفحة مكدسة (٧ تبويبات chips فوق بعض + كارت دعوة/مشاركة/طوارئ + الشات واخد الصفحة).
- فوق: `FamilyScene` زي ما هو، وجواه أو تحته مباشرة صف «ستوري» لأفراد البيت (من `familyRosterProvider` اللي بيقرا `zad_view_family_roster`): أفاتار كبير، حلقة حواليه، نقطة أونلاين من `last_seen_at` بنفس قواعد `rosterIsOnline`، الاسم. لمسة = بروفايل الفرد. آخر دايرة «+» = إضافة فرد (نفس حوار الدعوة الحالي لحد ما E27c).
- تحته كارت صالة البيت (`FamilyLoungeCard`، موجود).
- الشات يبقى **صفحة كاملة لوحدها** (route) من كارت «شات العيلة» فيه آخر رسالة وعدد اللي مااتقراش؛ مش تبويب. نفس `family_chat_tab` جوا الصفحة، أنضف: الهيدر فيه أفاتارات الموجودين و«بيكتب»، والإضافات (صورة/تصويت/طلب/مهمة) ورا زرار + واحد.
- باقي التبويبات (المهام، البقالة، التسبيح، الأهداف، التقارير…) تبقى شبكة بلاطات عوالم مرسومة (`ZadArt.icon` + اسم + رقم صغير لو موجود) بتفتح كل قسم كصفحة. مفيش chips row.
- الدعوة/المشاركة/الطوارئ: الطوارئ زرار واضح في الهيدر؛ الدعوة في دايرة +؛ المشاركة جوا شيت الإضافة.
- مفيش منطق في Dart، مفيش تغيير سيرفر. وضع الطفل: من غير فلوس زي دلوقتي.
- تستات الشاشة القديمة اللي بتدوّر على chips/tab تتعدّل لنفس السلوك الجديد. أضف `family_world_visual_test` (٣٦٠×٦٤٠ ×١٫٣) و**حدّث `test/visual/screens_png_test.dart`** عشان الصور (13_family و13b) تطلع بالشكل الجديد + صورة للشات.

### E27b بروفايل الفرد زي إنستجرام + تقرير المسؤول + إضافة احترافية (بعد E27a)
### E27c السيرفر: اللي يضيف يبقى المسؤول (الدعوة تشيل الداعي ونوع الفرد)
### E27d عقل زاد: **مايتغيرش**، يتزاد عليه بنفس العالم الداكن: أفراد العيلة كعُقد حوالين زادو في الخريطة، «اتعلّمت الأسبوع ده»، قرارات بتراجع، المعمل (محاكاة الصمود + أرخص سلة + توزيع المهام) من الموجود في السيرفر.

## خريطة E27d (كشّاف ٢٠٢٦-١٢-٠١): إضافات عقل زاد
- الصفحة: `brain_hub_screen.dart` الكروت :44-81 (٦)، الإحصائيات :98-106، قايمة الكروت :123-135؛ المرحلة (الخريطة) :143-157. نقطة إدراج قسم جديد: بين :106 و:107.
- عُقد الخريطة = `MapDomainKey` (٨ مجالات، `knowledge_map.dart:21-45`، القايمة :362)؛ عقدة فرد من العيلة محتاجة قيمة جديدة في الـenum + سطر في `all` + رسم في `_place` (`brain_map_stage.dart:210-240`). الأفراد من `familyRosterProvider` (`shared/worlds`، مسموح للفيتشر يستورده؛ brain مابيستورده لسه).
- **جاهز يتقرا (مستخدم عادي):** «اتعلّمت»: `zad_memory` (`memory_remote.dart:99`) + `user_behavior_profile` (`spending_pattern_by_weekday` مش مقروء)؛ قرارات بتراجع: `agent_actions` + `zad_agent_undo` (مقروءة في `agent_action_log_screen`)؛ توزيع المهام: `zad-core-intelligence chore_plan` + `zad_apply_chore_plan` (`family_life_remote.dart:249,266`).
- **مش جاهز (محتاج سيرفر):** صمود الميزانية/اختبار الضغط (`monthRunway` جوه zad-brain بس، `zad_view_money` مافيهوش runway)، مقارنة السلة بين متاجر (`basketMilp.ts` من غير مستدعي، مفيش RPC). دول E15 (يتعمل لهم عرض/RPC بالأول، وبعدين يتعرضوا في عقل زاد).
