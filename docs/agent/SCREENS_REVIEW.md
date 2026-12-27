# مراجعة الشاشات: التكرار والرحلات المقطوعة

مراجعة قراية كود بس (فرع `release/one-product`)، من غير تشغيل التطبيق ولا تغيير كود.
المسارات كلها تحت `zad_flutter/lib/`. أي حاجة مااتأكدتش منها مكتوب جنبها «مش متأكد».

## أهم ٥ حاجات بتأثر على العميل

1. **«في الشهر» في صفحة الالتزامات غلط لأي اشتراك مش شهري.** `features/subscriptions/presentation/subscriptions_screen.dart:156` بيجمع `amount` الخام (السنوي كله يتحسب على الشهر) ويعرضه «{مبلغ} في الشهر» (سطر ١٩٩). كارت الرئيسية بيجمع `monthlyCost` (`shared/subscriptions/application/subscriptions_controller.dart:46`، `features/home/presentation/glance_cards.dart:821`). نفس الاشتراكات، رقمين. وفي نفس الصفحة تحت، «إجمالي الالتزامات» (`features/obligations/application/obligations_controller.dart:38`) بيجمع الشهري والسنوي على بعض.
2. **«التقرير» بيطلع بفترة وميزانية مختلفين حسب الزرار.** الشاشة والـPDF بتاع كارت التقرير على دورة المرتب من السيرفر (`features/intelligence/presentation/intelligence_screen.dart:127`، `:169`، `:774`). «تصدير التقرير الشهري» على الشهر الميلادي (`features/intelligence/domain/brain_report.dart:254`) وبميزانية `settings.monthlyLimit` (`features/intelligence/presentation/export_report_button.dart:54`) مش `cycleMoney`. اللي مرتبه يوم ٢٥ هيشوف رقمين «للشهر». وفيه تالت، «تقرير عن مدة»، بالأيام اللي يختارها (ده طبيعي).
3. **«ناقص كام في البيت» ليه أربع أرقام من أربع حسابات.**
   - رئيسية «النهارده»: قايمة المشتريات + نواقص المخزن من غير تكرار (`features/home/presentation/today_page.dart:632`).
   - شارة «المشتريات» في الأقسام: القايمة بس (`features/home/presentation/sections_grid.dart:776`).
   - شارة «المخزن»: اللي قرب يخلص ولسه منه بس (`sections_grid.dart:773`).
   - الرئيسية البسيطة: رقم السيرفر للعيلة low+out+expiring (`features/home/presentation/home_glance_card.dart:86`).

   الأسوأ: رقم «النهارده» بيفتح صفحة المشتريات، والصفحة بتعرض القايمة (`features/inventory/presentation/shopping_list_view.dart:310`)، فممكن تقول ٥ وتفتح على ٢. إن مفيش حتة تانية في الصفحة بتكمّل الفرق: مش متأكد.
4. **دوسة على إشعار ممكن ماتعملش حاجة، أو توديك صفحة غلط.** الصفحة بتتخمّن من كلام العنوان (`features/notifications/domain/notification_source.dart:21-41`)، ولو المصدر مالوش صفحة، الدوسة بتعلّم «مقروء» وبس (`features/notifications/presentation/notification_center_screen.dart:139` و`:246`). أنهي إشعارات حقيقية بتقع هنا: مش متأكد (ماراجعتش عناوين السيرفر).
5. **الحاجة المستنية رد ليها أكتر من مكان.** اقتراحات الحركات (`shared/proposals`) بتظهر في الرئيسية (`today_page.dart:190`) وفي مركز الإشعارات (`notification_center_screen.dart:314`) وفي شاشة الاقتراحات (`features/proposals/presentation/proposals_screen.dart:42`). طلبات العيلة (`zad_errand_inbox`) في الرئيسية بس (`today_page.dart:191`، `features/home/data/errand_inbox.dart:85`)، مش في مركز الإشعارات (حسب بحث في ملف المركز).

## الجدول

| اللي بيتكرر أو مقطوع | فين | القرار | ليه | الحجم |
|---|---|---|---|---|
| إجمالي الاشتراكات «في الشهر» بيجمع الخام | `subscriptions_screen.dart:156` | تتصلح: استعمل `view.monthlyTotal` | رقم فلوس غلط، ومختلف عن الرئيسية | S |
| «إجمالي الالتزامات» بيخلط شهري وسنوي | `obligations_controller.dart:38`، `obligations_section.dart:69` | تتصلح: رقم شهري محسوب (أحسن من السيرفر) أو اسم أوضح | مايتقارنش بأي رقم تاني | S |
| تقريرين «شهريين» بفترتين وميزانيتين | `brain_report.dart:254`، `export_report_button.dart:54`، `intelligence_screen.dart:774` | تندمج: تقرير واحد على دورة السيرفر، و«تقرير عن مدة» يفضل | رقمين لنفس السؤال | M |
| أربع أرقام للنواقص | `today_page.dart:632`، `sections_grid.dart:773/776`، `home_glance_card.dart:86` | تتصلح: تعريف واحد من السيرفر، وكل مكان يقرا منه | العميل مش هيعرف يصدّق أنهي | M |
| رقم «النهارده» بيفتح قايمة برقم تاني | `today_page.dart:632`، `shopping_list_view.dart:310` | تتصلح مع اللي فوق (أو الرقم يبقى القايمة بس) | رحلة بتخلص على حاجة غير اللي دوست عليها | S |
| دوسة إشعار من غير وجهة أو بتخمين | `notification_source.dart:21`، `notification_center_screen.dart:120-149,246` | تتصلح: السيرفر يبعت الوجهة مع الإشعار | أي عنوان جديد بيكسرها | M |
| الاقتراحات في ٣ أماكن | `today_page.dart:190`، `notification_center_screen.dart:314`، `proposals_screen.dart` | تفضل: مصدر واحد (`proposalsControllerProvider`) | تكرار عرض بس، ومن غير رقمين | - |
| طلبات العيلة مش في مكان «المستني» | `errand_inbox.dart:85`، `today_page.dart:191` | تندمج في نفس قايمة المستني (صف «كل واحد يشوف اللي يخصه») | لو فاته في الرئيسية مالوش مكان تاني مؤكد | M |
| «المتاح» في الرئيسية وصفحة الفلوس والخريطة والويدجت | `today_page.dart:576`، `budget_available_card.dart:41`، `interactive_house_map.dart:191`، `home_widget_controller.dart:25` | تفضل | كله من `budgetControllerProvider.spendable`. ده النموذج الصح | - |
| كارت الفلوس في `budget_world` ممكن ياخد المتاح من مصدر تاني | `features/budget/presentation/budget_world.dart:124` | تتأكد الأول (مش متأكد) | `server?.available ?? spendable`: لو `zad_world_*` اتأخر عن `zad_budget_state` أو ماحسبش المستني في الـOutbox، يبقى رقمين | S |
| إعادة طلب إذن الإشعارات | `first_steps_screen.dart:101`، `zad_status_card.dart:319`، `telegram_binding.dart:937` | تفضل | كله من نفس الباب، وكل مكان ليه سبب. إن كلهم بيختفوا بعد الموافقة: مش متأكد | - |
| أكتر من «هدف ادخار» (صندوق طوارئ، صناديق، أهداف عيلة، هدف حياة) | `intelligence_screen.dart:1007`، `family_savings_screen.dart:278`، `family_life_remote.dart:423`، `life_goal_picker_sheet.dart:22` | تتراجع قبل أي قرار (مش متأكد إنها بتتكرر على العميل) | أربع تخزينات، وماقارنتش الشاشات ببعض | M |

## اللي اتشاف وطلع سليم

- كارت الطوارئ مابيطلبش من العميل يكتب حاجة: بييجي من السيرفر وبيتحفظ للأوفلاين (`features/emergency/data/emergency_card_repository.dart`).
- نتيجة تصوير الدوا بتفتح فورم الإضافة متملي (`features/pharmacy/presentation/medicine_result_page.dart:174`).
- ديون من الشات (`initialTab: 2`) بتوصل لتاب القروض صح (`features/budget/presentation/finances_screen.dart:43,114`).

## ترتيب مقترح (شرايح صغيرة)

1. إجمالي الاشتراكات «في الشهر» + عنوان إجمالي الالتزامات (S، تست واحد باشتراك سنوي).
2. «تصدير التقرير الشهري» على نفس دورة وميزانية الشاشة (M).
3. تعريف واحد لرقم النواقص، ورقم «النهارده» يطابق الصفحة اللي بيفتحها (M).
4. وجهة الإشعار من السيرفر بدل التخمين من العنوان (M).
5. طلبات العيلة في نفس مكان المستني، مع صفوف «الموافقة من نفس المكان» (M).
6. بعدها: مراجعة أهداف الادخار، و`budget_world.dart:124`.

## Where this stands

المراجعة دي مركزة على الأرقام والمستني رد. **ماتغطتش** (أو بصّيت على أسماءها بس): شاشات العيلة من جوه (مهام، شات، كشف مصروف الطفل)، الصيدلية والسكر، المطبخ، المواعيد والمستندات والصيانة، العروض والأماكن والأسعار، العقل (الذاكرة، الخريطة، المختبر)، الأطفال، التسجيل، الإعدادات والملف الشخصي. الرحلات المقطوعة في الأقسام دي لسه محتاجة مشي على المحاكي في السحابة.
