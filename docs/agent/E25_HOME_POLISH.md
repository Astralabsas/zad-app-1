# E25 — تلميع الرئيسية (فوق دفعة ١)

عيوب مقاسة من لقطة ٣٠/١١ ومن الكود. شكل بس، بنفس قواعد `E25_VISUAL_PLAN.md`.

1. «عوالمك» (`home/presentation/sections_grid.dart` ~575): الاسم الطويل («قائمة التسوق»، «صيدلية العائلة») بيتقص. سطرين متوازنين من غير overflow على عرض ٣٦٠ وخط ×١٫٣.
2. «معدل الصرف اليومي الآمن» (`metrics_duo.dart` ~93): الاسم يظهر كامل (سطرين)، والكارتين نفس الارتفاع.
3. «النهارده في بيتك» الفاضي (`home_today_card.dart` ~157): رسمة متحركة هادية عبر `ZadEmptyState(art: ZadHeroArt(...))`، نفس النص.
4. «عروض على نواقصك» الفاضي (`nearby/presentation/home_deals_carousel.dart` `_SearchingCard`) وكارت «جنبك» (`home_nearby_stores.dart` `_FindCard`): كارتين مصوّرين بحركة هادية بدل أيقونة Material، نفس الضغط ونفس النص.
5. لوجو الهيدر (`app/shell/zad_chrome.dart`) أصل SVG مرسوم: ماتغيّروش (قرار المالك).

## القبول
تستات widget للقص (٣٦٠ عرض، خط ×١٫٣، عربي وإنجليزي)؛ الـgoldens لو اتغيّرت تتحدّث للملف المتأثر بس وتتذكر في التقرير؛ `flutter analyze` + `test/features/{home,nearby}` + `test/app` + `test/architecture` `EXIT=0`. سطر في `UI_OVERHAUL_STATUS.md`.
