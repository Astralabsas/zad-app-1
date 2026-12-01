# E8 العيلة كعالم: المقاس والشريحة الأولى

**المقاس (٢٠٢٦-١١-٣٠، بالـgrep):** البروفايلات (`zad_view_family_roster`، `zad_view_family`)، والسكور (`family_tasbiha`)، والأونلاين (`last_seen_at` و`zad_family_chat_state`)، وشات العيلة (`chat_messages`) **كلها موجودة وموصّلة** في `zad_flutter/lib/features/family/presentation/` (`family_screen.dart`، `family_tabs.dart`، `family_chat_tab.dart`، `family_roster_widgets.dart`). **الفجوة الوحيدة:** تقرير الأب/الأم الأسبوعي. السيرفر بيكتبه (`supabase/functions/parent-digest/index.ts:148` في `zad_parent_digests`، الكرون الأسبوعي شغّال، وغير مقفول بـ`ZAD_FAMILY_DIGEST`) ومفيش أي كود Flutter بيقراه. العيلة بتستعمل `ZadWorldScaffold` (رسّام) مش `ZadScene`: مانغيّرش ده.

## E8.1 — شاشة «تقرير الأسبوع» للوالد (Flutter بس، من غير أي تغيير سيرفر)
- القراية: جدول `zad_parent_digests`، والـRLS بيخلّي الوالد يقرا صفوفه بس (سياسة `parent_reads_own_digests`، `20260823230000_parent_neural_digests.sql`). الأعمدة من `parent-digest/index.ts` (family_id, parent_user_id, child_user_id, child_alias, week_start, total_spent, tx_count, top_category, delta_vs_prev_pct, daily_limit_exceeded, summary_text). اقرا الميجريشن للأنواع والـnullability. اقرا بنفس نمط `family_remote.dart` (`.from(...)`)، أحدث ١٢ صف بـ`week_start desc`. مفيش كتابة.
- الواجهة: قسم «تقرير الأسبوع» في تاب «الأبناء» (`family_tabs.dart`)، يظهر للوالد بس (استعمل نفس شرط الدور الموجود في التاب)، كارت لكل طفل لأحدث أسبوع: الاسم، `summary_text`، المصروف، عدد العمليات، أعلى فئة، التغيير عن الأسبوع اللي فات (لون حسب الاتجاه مش حسب الإشارة)، وأيام تجاوز الحد. تحتها قائمة الأسابيع السابقة مطوية.
- مشهد زادو: `ParentReportScene` على نمط `lib/features/scan/presentation/scan_scene.dart` و`ZadScene`: `waiting` / `empty` (لسه مفيش تقرير، الكرون أسبوعي) / `ready`. سطور ARB (ar وar_SA وen)، من غير إيموجي، `flutter gen-l10n`.
- وضع الطفل: القسم مايظهرش لحساب الطفل.
- تستات: provider بـfake repo (فاضي / صف / أكتر من طفل)، ويجت المشهد، وويجت القسم (يظهر للوالد ويختفي للطفل). `dart format -l 80` و`flutter analyze` EXIT=0 وتستات الملفات اللي لمستها بس. ممنوع build والمحاكي و`flutter test` الكامل. ماتغيّرش `zad_shell.dart:155-164` ولا بار التنقل.

## E8.2 — موجز الصبح جوه التطبيق
المواصفة: `docs/agent/E8_2_MORNING_DIGEST.md`. السيرفر: `20261201020000_family_digest_text.sql` (عمودين `title` و`body`، المستخدم يقرا صفوفه بس) والـwiring بيكتبهم مع حجز اليوم. Flutter: `MorningDigestCard` في تاب المهام لأي فرد. مفيش صفوف على الحي لحد ما المالك يفتح `ZAD_FAMILY_DIGEST`.
