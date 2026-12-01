# E9 — أجواء المناسبات في كل العوالم

## الموجود
- `app_campaigns` (`new_year`، `festive_season`، `winter` بـ`decor='pines'`)، و`homeCampaignProvider` ← `SeasonHeaderLayer` في الهيدر، وبانر الرئيسية.
- `orbLookFor` بيلبّس زادو حسب `eventKey`.

## الناقص (نطاق الشريحة)
1. **العوالم:** `shared/worlds/world_scaffold.dart` بيمرّر `OrbOccasion.none` ومشهد العالم من غير أي جو.
   - زادو في مشهد العالم ياخد `orbOccasionProvider`.
   - المشهد ياخد نفس جو الحملة (جزيئات + `PinesDecor`) بكثافة هادية، فوق الرسمة وتحت الزرار والفقاعة، `IgnorePointer`، ويحترم `disableAnimations`.
   - المصدر نفس `homeCampaignProvider` (الإخفاء/الفترة الهادية يسريوا على العوالم). من غير حملة = الشكل الحالي بالظبط.
2. **عيد الميلاد القبطي (مصر بس):** ميجريشن جديد `supabase/migrations/20261201010000_app_campaigns_coptic_christmas.sql`:
   `event_key='coptic_christmas'`، `target_country='EG'`، `01-05` ← `01-07`، `peak_md='01-07'`، `particles='snow'`، `decor='pines'`، `badge=''`، من غير `story_slides` ومن غير أي إيموجي، نص مصري قصير عن تجهيز البيت والعزومات من المتاح. idempotent، ونفس نمط `20261129200000`.
   - `orbLookFor('coptic_christmas')` = `winterCap`.
   - تست SQL + سطره في `.github/workflows/edge-functions.yml`، وراجع تستات `app_campaigns_*` اللي بتعدّ الصفوف.
3. **كريسماس ٢٥/١٢:** برا النطاق، مستني قرار المالك (الأسواق).

## القبول
- تست widget: العالم من غير حملة مفيهوش طبقة؛ بحملة pines فيه الطبقة وزادو لابس؛ تقليل الحركة يثبّت.
- `flutter analyze` نضيف، والتستات المتأثرة (`test/shared/orb`، `test/shared/worlds`، `season_header_test`) `EXIT=0`.
- من غير نص جديد مكتوب في الكود (ARB لو لزم)، `ZadSpacing/ZadType/ZadColors`.
