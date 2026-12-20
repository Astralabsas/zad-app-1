# مراجعة جاهزية iOS (بند 5.4، ١٨/١٢/٢٠٢٦)

مراجعة قراءة بس على `zad_flutter/` (من غير بيلد محلي). الخلاصة: **الكود الحالي مش هيقع على iOS**، لكن مفيش مجلد `ios/` خالص، وفيه ٣ ميزات أندرويد بس بطبيعتها لازم تتقفل أو يتعملها بديل.

## ١. اللي ناقص عشان يتبني أصلاً (شغل المالك أو شريحة لوحدها)

| الناقص | ليه |
|---|---|
| مجلد `zad_flutter/ios/` (`flutter create --platforms=ios .` على جهاز Mac أو في CI على `macos-latest`) | مش موجود |
| `GoogleService-Info.plist` (Firebase Messaging) | ملف أندرويد بس موجود |
| AdMob iOS App ID و Rewarded Unit لـiOS في `Info.plist` | الـIDs الموجودة أندرويد بس |
| منتجات App Store Connect (اشتراك + بذور الرفيق) | `play_billing.dart` بيستورد `in_app_purchase_android` مباشرة (سطر 28-29، 377) |
| `NS*UsageDescription` (كاميرا، مايك، موقع، Face ID، الصور) | `image_picker`، `record`، `geolocator`، `local_auth`، `mobile_scanner` |
| ووركفلو CI على `macos-latest` (بيلد بس، من غير توقيع) | كل الـCI حالياً Ubuntu/أندرويد |

## ٢. القنوات الأصلية (MethodChannel): كلها محمية

كل نداء `invokeMethod` ملفوف في `try … on Object` أو ورا `Platform.isAndroid`، فعلى iOS من غير الكود الأصلي بيرجع `null` بهدوء:

| القناة | الملف | الحماية | على iOS |
|---|---|---|---|
| `zad/link` | `app/link/app_link.dart` | `try/on Object` | الروابط تحتاج Universal Links / `app_links` |
| `zad/share` | `app/share/share_intake.dart` | `try/on Object` | يحتاج Share Extension |
| `zad/app` | `app/zad_shell.dart` | `catch` | بيرجع `null` |
| `zad/travel` | `travel_banner.dart`، `network_country.dart` | `try/on Object` | بلد الشبكة `null`، والبلد من اللغة/الموقع |
| `zad/amazon_app` | `amazon_app.dart`، `shein_app.dart` | `isAndroid` + `catch` | بيفتح الرابط في المتصفح |
| `zad/ringtone` | `alert_prefs.dart` | تخزين Hive بس | صوت النظام الافتراضي |
| `zad/alarm` | `native_alarm.dart` | `isAndroid` | iOS مايسمحش بضبط ساعة المنبه: إشعار محلي بدل كده |
| `zad/battery` | `battery_settings.dart` | `isAndroid` + `catch` | مالوش معنى على iOS، يتخفى |
| `zad/pet_sound` | `pet_sound.dart` | `isAndroid` + `catch` | صامت |

## ٣. ميزات أندرويد بس بطبيعتها (قرار منتج)

1. **قراءة إشعارات البنك** (`packages/zad_bank_listener`، Android only في `pubspec.yaml`): iOS مايسمحش لتطبيق يقرا إشعارات تطبيق تاني. البديل الموجود: مشاركة الرسالة/الكشف (`share_intake`) واستيراد الكشف وكاميرا الإيصال.
2. **الأماكن والجيوفنس** (`packages/zad_geofence`، Google Play services): البديل `CLLocationManager` region monitoring (حد ٢٠ منطقة) في شريحة لاحقة؛ لحد ساعتها تذكير المكان يتخفى على iOS.
3. **ضبط منبه الساعة** (`zad/alarm`، 1.14): إشعار محلي بصوت (`flutter_local_notifications`) بدل المنبه.

## ٤. الخطوة الجاية المقترحة

شريحة واحدة: ووركفلو `ios-build-check.yml` على `macos-latest` (`flutter create --platforms=ios` + `flutter build ios --no-codesign`، يدوي `workflow_dispatch`) + فصل `play_billing.dart` ورا `Platform.isAndroid` مع `StoreKit` عبر `in_app_purchase` العام. **اتعمل ٢٠/١٢/٢٠٢٦:** البيلد نجح من غير توقيع (run 50652812418)، و`play_billing.dart` اتبنى زي ما هو. المستودع عام فالدقايق مجانية. باقي جدول القسم ١ محتاج حساب Apple.
