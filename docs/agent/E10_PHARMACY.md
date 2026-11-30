# E10 توصية الصيدليات والنواقص الدوائية (قرار المالك ٢٠٢٦-١١-٣٠)

**القرار:** الصيدليات: نبني سيرفر. السينما: **مؤجلة لما بعد الإطلاق الأول** (مصدر بيانات خارجي جديد). الترندات خلصت (E20b).

**الباب الوحيد (سيرفر):** الحساب والقرار على السيرفر، والتطبيق والبوت بيعرضوا الإشعار بس. **من غير جداول جديدة.**

## الموجود (مؤكد بالـgrep)
- المخزون: `zad_pharmacy_items` (`remaining_quantity`, `daily_dose_count`, `units_per_dose`, `dose_times`, `family_member_id`, `is_private`) و`zad_pharmacy_doses` و`zad_pharmacy_restocks`. الحساب: `supabase/functions/_shared/or/pharmacyStock.ts` (`daysOfSupply`, `reorderPoint`, `shouldReorder`، النوع `PharmacyStockInput`).
- **أداة الشات `check_medicine_reorder`** (`zad-brain/pharmacyReorderTool.ts` + تنفيذها `execHouseholdLookups.ts:607-613`) **بتبني `PharmacyStockInput` من الجداول بالفعل**: أعد استعمال نفس منطق بناء المدخلات، ماتشتقّوش تاني (عشان الرقمين ما يختلفوش).
- الموقع: `zad_users.last_lat/last_lon/last_location_at` (فريش ١٤ يوم زي `zad_restock_alert_candidates`).
- أماكن قريبة: `zad-core-intelligence/googlePlaces.ts` (`googleNearby(fetchImpl, key, {lat, lon, tag:'pharmacy', radius})` ⇒ `NearbyPlace[]`، المفاتيح من `googlePlacesKeys`)، والكاش `ai_response_cache` بمفتاح `nearby_pois:tag:lat3dp:lon3dp:radius` وTTL ٧ أيام (`zad-brain/index.ts:1337-1351، 3066-3120`).
- نمط الإشعار والسقف: `zad-restock-alerts/index.ts` + `_shared/or/restockAlertDispatch.ts` (`app_notifications` بـ`bot_push: true`، `dedupe_key`، ساعات الهدوء `quietWindowOf/isQuietHourIn/localHourIn` من `zad-brain/shared.ts`).

## المطلوب (شريحة واحدة، كومِت واحد)
1. **دالة خالصة** `_shared/or/pharmacyShortage.ts`: `planPharmacyShortage({items, now, quiet, sentTodayCount, cap})` ⇒ قايمة أدوية قربت تخلص (من `shouldReorder` و`daysOfSupply`) مرتبة بالأقرب، مقصوصة بحد أقصى ٣ في الإشعار، وقرار `send | none | capped | quiet`. وحد أقصى **إشعار واحد دوائي في اليوم** لكل مستخدم. و`pickNearestPharmacies(places, lat, lon, n=2)` (أقرب n بالمسافة، مع المسافة بالمتر).
2. **نص الإشعار** (دالة خالصة، عربي مصري قصير، من غير إيموجي): «<الدواء> هيخلص بعد <N> يوم. أقرب صيدلية: <الاسم> على بعد <م> متر.» ولو مفيش مكان قريب أو الموقع مش فريش: نفس الجملة من غير الشق التاني (ماتخمنش مكان).
3. **RPC خدمي** (`service_role` فقط، `revoke` من public/anon/authenticated، `security definer`، `search_path = public`) `zad_pharmacy_shortage_candidates(p_limit int)`: المستخدمين اللي عندهم أدوية، مع مدخلات الحساب أو الصفوف الخام الكافية لبناء `PharmacyStockInput`، وآخر موقع (لو فريش). **الأدوية `is_private` تفضل لصاحبها بس وماتتبعتش لحد تاني** (الإشعار لصاحب الحساب نفسه فقط، من غير أي مشاركة عيلة).
4. **Edge function** `zad-pharmacy-shortage/index.ts` (على نمط `zad-restock-alerts`، بنفس بوابة السر `cronSecret`): تنده الـRPC، تخطّط، تجيب الصيدليات القريبة عبر `googleNearby` مع الكاش، وتكتب `app_notifications` (`bot_push: true`، `dedupe_key = 'pharmacy_short:<item_id>:<yyyy-mm-dd>'` عشان نفس الدواء ما يتكررش في نفس اليوم؛ وتخطّى لو في إشعار لنفس الدواء في آخر ٣ أيام بنفس `like 'pharmacy_short:<item_id>:%'`). ما تكتبش جدول لوج جديد.
5. **migration** بعد `20261130130000`: الـRPC + كرون يومي بنفس نمط `20261123120000_restock_alert_dispatch.sql` (سر الـVault يدوي من المالك: اكتب ده في رأس الملف زي ما عملوا).
6. تستات deno للدالة الخالصة (كل الفروع: لا أدوية، خلص قريب، سقف، هدوء، خصوصية، مفيش موقع، مسافة) وللنص. وتست SQL لو في نمط scaffold قريب (`supabase/sql/tests/`) لخصوصية `is_private` وصلاحيات الـRPC، وسطره في `edge-functions.yml` لو لازم.
7. **التليجرام:** `app_notifications` بـ`bot_push` بيوصل البوت عبر الـtrigger الموجود (`zad-telegram-bot` job `notification_push`) فمفيش إرسال تاني.

## ممنوع
جدول جديد، `apply_migration`، لمس Flutter (الشاشة بتاعة الصيدلية فيها فعلاً شريط نواقص؛ لو عايز عرض هنعمله شريحة تانية)، لمس `zad-brain/index.ts` غير لو مستحيل (grep + offset/limit)، السينما.
