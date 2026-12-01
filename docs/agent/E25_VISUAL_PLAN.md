# E25 — كل شاشة وشيت فيها إبهار بصري (طلب المالك ٢٠٢٦-١٢-٠١)

الجرد (ثابت بـgrep، ٢٠٢٦-١٢-٠١): ١٢٥ سطر؛ ٤٢ غني، ٢٤ جزئي، ٥٩ سادة. الحكم على الشكل للمالك من الصور أو الـAPK.

## قواعد كل دفعة
- مكوّنات مشتركة بس: `ZadScene`، `CompanionOrb`، `ZadArt`، `ZadLottie`، `ZadEmptyState`، `ZadSlideIn`/`ZadPop`/`ZadShimmer`. مفيش مكتبة ولا صور جديدة من برا.
- `ZadSpacing/ZadType/ZadColors`، RTL، نص جديد في ARB، من غير إيموجي، تقليل الحركة بيثبّت كل حاجة.
- الشكل بس: مفيش تغيير منطق ولا كتابة ولا إعلان. زادو واحد في الشاشة. الحركة ماتأخرش إدخال البيانات ولا تغطي زرار، والكيبورد مايعملش overflow (شاشة ٣٦٠×٦٤٠ وخط ×١٫٣).
- وضع الطفل والخصوصية زي ما هم. PR لكل دفعة، ومفيش دمج من غير طلب المالك.

## الدفعات
| # | النطاق | الحالة |
|---|---|---|
| B1 | رأس شيت مشترك `ZadSheetHero` (رسمة متحركة هادية + سطر) + حالة تحميل/فاضي برسمة؛ `add_transaction_sheet`، `edit_transaction_sheet`، `quick_expense_sheet`، `close_day_sheet`، `monthly_limit_sheet`، `grocery_purchase_prompt`، `home_blocks` (آخر العمليات/أوفلاين)، `urgent_recipe_card`، `proposals_screen`، `debts_tab`، `obligations_section` | `[~]` |
| B2 | العيلة: `family_tabs`، `family_chat_tab`، `family_follow`، `family_dialogs`، `chore_planning` | `[~]` PR #909 |
| B3 | البروفايل والإعدادات: `profile_sub_screens`، `consumption_pattern`، `automation_diagnostics`، `notification_reads`، `sign_out`، `terms` | `[~]` مرفوعة على feat/e25-visual-b3 |
| B4 | العقل: `memory`، `staff`، `action_log`، `health`، `guard_events`، `profile_sheet`، `why_changed`، `executive_dossier`، `report`، `life_goal_picker`، `modes_cards` | `[~]` مرفوعة على feat/e25-visual-b4 |
| B5 | مسح وصيدلية: `camera_choice`، `photo_scan`، `document_scan`، `pharmacy_*`، `trusted_technicians`، `budget_gate`، `budget_category_dialogs`، `attempts_chip`، `street_alerts`، `essential_permissions`، `campaign_stories` | `[~]` مرفوعة على feat/e25-visual-b5 |
| B6 | الأطفال والبداية والألعاب: `kids_*`، `pin_prompt`، `tasbiha_dialogs`، `telegram_binding`، `first_steps`، `introduce_yourself`، `auth_gate`، `pet_run`، `zado_sort` | `[~]` مرفوعة على feat/e25-visual-b6 |
| B7 | تلميع «الجزئي» (٢٤) | `[ ]` |
| B8 | الإيموجي الباقي في الواجهة (غير النصوص المخزّنة/المتطابقة) | `[ ]` |
