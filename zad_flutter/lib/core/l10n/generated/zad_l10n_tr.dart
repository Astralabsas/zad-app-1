// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'zad_l10n.dart';

// ignore_for_file: type=lint

/// The translations for Turkish (`tr`).
class ZadL10nTr extends ZadL10n {
  ZadL10nTr([String locale = 'tr']) : super(locale);

  @override
  String get purchaseOtherAccount => 'Başka bir Zad hesabından Google Play satın alımı yapılmış. Etkinleştirmek için ödeme yaptığın hesapla giriş yap.';

  @override
  String get appTitle => 'Zad';

  @override
  String get splashSlogan => 'Huzurlu bir ev için akıllı planlama';

  @override
  String get splashPrivacy => 'Veri gizliliğin her zaman önce gelir';

  @override
  String get settingsLanguageSection => 'Dil';

  @override
  String get languageSystem => 'Telefonla aynı';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get authTagline => 'Huzurlu bir ev için akıllı yönetim';

  @override
  String get authSignInTitle => 'Giriş yap';

  @override
  String get authSignInSubtitle => 'E-postanı ve şifreni gir';

  @override
  String get authEmail => 'E-posta';

  @override
  String get authPassword => 'Şifre';

  @override
  String get authTogglePassword => 'Şifreyi göster veya gizle';

  @override
  String get authForgotPassword => 'Şifreni mi unuttun?';

  @override
  String get authSignInButton => 'Giriş yap';

  @override
  String get authNoAccount => 'Hesabın yok mu? ';

  @override
  String get authSignUpNow => 'Hemen kaydol';

  @override
  String get authResetTitle => 'Şifreyi sıfırla';

  @override
  String get authResetBody => 'E-postanı gir. Şifreni sıfırlaman için sana bir bağlantı gönderelim.';

  @override
  String get authResetSent => 'Bağlantı gönderildi!';

  @override
  String get authNewPasswordTitle => 'Yeni şifre';

  @override
  String get authNewPasswordBody => 'Hesabın için yeni şifreyi yaz.';

  @override
  String get authNewPasswordSave => 'Kaydet';

  @override
  String get authNewPasswordDone => 'Şifren değiştirildi.';

  @override
  String get authResetLinkDead => 'Bu şifre sıfırlama bağlantısı artık çalışmıyor. Yeni bir tane iste ve bu telefonda aç.';

  @override
  String get commonClose => 'Kapat';

  @override
  String get commonSend => 'Gönder';

  @override
  String get authTermsDecline => 'Reddet';

  @override
  String get authTermsAccept => 'Kabul et ve devam et';

  @override
  String get authCountry => 'Ülke';

  @override
  String get authPickCountry => 'Ülkeni seç';

  @override
  String get authSignUpTitle => 'Hesap oluştur';

  @override
  String get authSignUpSubtitle => 'Devam etmek için bilgilerini gir';

  @override
  String get authName => 'Adın';

  @override
  String get authNameHint => 'Ayşe Yılmaz';

  @override
  String get authAgreeTo => 'Kabul ediyorum: ';

  @override
  String get authTermsLink => 'koşullar ve gizlilik politikası';

  @override
  String get authSignUpDone => 'Kaydın tamam! İçeri alınıyorsun…';

  @override
  String get authHaveAccount => 'Zaten hesabın var mı? ';

  @override
  String get authSignOut => 'Çıkış yap';

  @override
  String get authSignOutTitle => 'Çıkış yapılsın mı?';

  @override
  String get authSignOutBody => 'Hesaplarına ulaşmak için yeniden giriş yapman gerekecek.';

  @override
  String get commonWait => 'Bekle';

  @override
  String get adInlineLabel => 'Reklam';

  @override
  String get authSignOutConfirm => 'Çıkış yap';

  @override
  String get authErrorInvalidCredentials => 'E-posta veya şifre yanlış.';

  @override
  String get authErrorEmailTaken => 'Bu e-postayla zaten bir hesap var. Onunla giriş yapmayı dene ya da şifreni sıfırla.';

  @override
  String get authErrorWeakPassword => 'Şifre çok kısa — en az 6 karakter kullan.';

  @override
  String get authErrorInvalidEmail => 'Bu e-posta doğru görünmüyor.';

  @override
  String get authErrorEmailNotConfirmed => 'Önce e-postanı onaylaman gerekiyor. Gönderdiğimiz bağlantı için gelen kutuna bak.';

  @override
  String get authErrorRateLimited => 'Kısa sürede çok fazla deneme yapıldı. Biraz bekleyip tekrar dene.';

  @override
  String get authErrorSignupDisabled => 'Kayıt şu anda kapalı.';

  @override
  String get authErrorUserBanned => 'Bu hesap askıya alınmış.';

  @override
  String get authErrorOffline => 'İnternet bağlantısı yok — giriş yapmak için gerekli.';

  @override
  String get authErrorServer => 'Hizmet şu anda yanıt vermiyor. Birazdan tekrar dene.';

  @override
  String get authErrorUnknown => 'Beklenmedik bir sorun oluştu. Tekrar dene.';

  @override
  String authSignOutPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count değişiklik henüz sunucuya ulaşmadı. Şimdi çıkış yaparsan gönderilmeyecek. Tekrar çevrimiçi olana kadar beklemen daha iyi.',
      one: 'Bir değişiklik henüz sunucuya ulaşmadı. Şimdi çıkış yaparsan gönderilmeyecek. Tekrar çevrimiçi olana kadar beklemen daha iyi.',
    );
    return '$_temp0';
  }

  @override
  String get paywallBasicTitle => 'Temel';

  @override
  String get paywallBasicBadge => 'En avantajlı';

  @override
  String get paywallBasicPerkNoAds => 'Hiç reklam yok';

  @override
  String get paywallBasicPerkAttempts => 'Ayda 3.000 hak (günde yaklaşık 100)';

  @override
  String get paywallBasicPerkPriority => 'Yoğun zamanlarda yerin korunur ve Zad sohbetlerini daha uzun hatırlar';

  @override
  String get paywallBasicPerkTelegram => 'Telegram botunda fotoğraf ve sesli mesaj';

  @override
  String get paywallPlusTitle => 'Plus';

  @override
  String get paywallPlusBadge => 'En popüler';

  @override
  String get paywallAllBasicPerks => 'Temel\'deki her şey';

  @override
  String get paywallPlusPerkAttempts => 'Ayda 6.000 hak (günde yaklaşık 200)';

  @override
  String get paywallPlusPerkDaily => 'Her gün fiş taraması ve derin bir analiz için yeterli';

  @override
  String get paywallFamilyTitle => 'Aile';

  @override
  String get paywallFamilyBadge => 'En geniş kota';

  @override
  String get paywallFamilyPerkAttempts => 'Ayda 9.000 hak (günde yaklaşık 300)';

  @override
  String get paywallFamilyPerkHeavy => 'Evde Zad\'a en çok başvuran kişi için';

  @override
  String get paywallNoPlayTitle => 'Google Play kullanılamıyor';

  @override
  String get paywallNoPlayBody => 'Abonelikler Google Play üzerinden yapılır. Zad mağazadan değil bir dosyadan kurulduysa, Google Play\'den kurup buradan abone ol.';

  @override
  String get paywallNotOnPlayTitle => 'Bu plan henüz mağazada yok';

  @override
  String get paywallNotOnPlayBody => 'Bu plan henüz Google Play\'de yayında değil. Yakında tekrar dene.';

  @override
  String get paywallFailedTitle => 'Google Play açılamadı';

  @override
  String get paywallFailedBody => 'Ödeme açılırken bir sorun oluştu. Bağlantını kontrol edip tekrar dene.';

  @override
  String get commonOk => 'Tamam';

  @override
  String get paywallTitle => 'Zad Premium (Zad VIP)';

  @override
  String get paywallHeadline => 'Ailene uyan Zad planını seç';

  @override
  String get paywallSubhead => 'Reklamsız, daha çok hak, yoğun zamanlarda korunan yer — ödeme resmi Google Play mağazasından yapılır.';

  @override
  String get paywallSafePayment => 'Güvenli ödeme';

  @override
  String get paywallBillingNote => 'Ödeme ve yenileme güvenle Google Play hesabından yapılır; istediğin zaman mağazadan iptal edebilirsin.';

  @override
  String get paywallStayFree => 'Ya da ücretsiz planda kal';

  @override
  String get paywallFreeTerms => 'Her gün 30 mesaj; her 2 saatte 3 sesli soru ve 2 görsel. Harcama kaydetmek her zaman ücretsiz. Derin analiz 3 mesaj sayılır.';

  @override
  String get paywallFromPlay => 'Google Play\'den';

  @override
  String get paywallAutoRenew => 'Aylık, otomatik yenilenir';

  @override
  String paywallSubscribeTo(String plan) {
    return 'Google Play\'de $plan planına abone ol';
  }

  @override
  String paywallAttemptsPerMonth(int count) {
    return 'Ayda $count hak';
  }

  @override
  String get paywallPeriodMonthly => 'Aylık';

  @override
  String get paywallPeriodYearly => 'Yıllık';

  @override
  String get paywallAutoRenewYearly => 'Yıllık, otomatik yenilenir';

  @override
  String paywallPricePerYear(String price) {
    return 'Yılda $price';
  }

  @override
  String paywallPricePerMonth(String price) {
    return 'Ayda $price';
  }

  @override
  String paywallStatePlan(String plan) {
    return 'Şu anki planın: $plan';
  }

  @override
  String get paywallStateInvite => 'Evine uyan planı seç';

  @override
  String get navHome => 'Ana sayfa';

  @override
  String get navHomeStock => 'Evim';

  @override
  String get navMore => 'Daha fazla';

  @override
  String get navFamily => 'Aile';

  @override
  String get navVoiceAssistant => 'Zad — sesli asistan';

  @override
  String get navCamera => 'Fiş ve ürün fotoğrafı çek';

  @override
  String get pulseOneSaved => 'bir şey kaydedildi';

  @override
  String get pulseTwoSaved => 'iki şey kaydedildi';

  @override
  String pulseFewSaved(int n) {
    return '$n şey kaydedildi';
  }

  @override
  String pulseManySaved(int n) {
    return '$n şey kaydedildi';
  }

  @override
  String pulseOffline(String what) {
    return 'İnternet yok — $what, çevrimiçi olunca gönderilecek';
  }

  @override
  String get pulseThinking => 'Zad düşünüyor…';

  @override
  String get pulseSyncing => 'Eşitleniyor…';

  @override
  String get authPreparingAccount => 'Hesabın hazırlanıyor…';

  @override
  String get shareTooLarge => 'Dosya Zad\'ın tek seferde okuyamayacağı kadar büyük — daha küçüğünü gönder';

  @override
  String get shareUnsupported => 'Zad yalnızca metin, resim, PDF ve CSV dosyalarını okur';

  @override
  String get shareUnreadable => 'Paylaşılan şeyi açamadım — tekrar göndermeyi dene';

  @override
  String get shareWhatImage => 'Bu resim ne?';

  @override
  String get shareWhatImageHint => 'Zad okuyacak ve bir şey kaydetmeden önce ne bulduğunu gösterecek';

  @override
  String get shareReceipt => 'Alışveriş fişi';

  @override
  String get shareStatement => 'Banka ekstresi';

  @override
  String get drawerCompanion => 'Zad yol arkadaşı';

  @override
  String get drawerBrain => 'Zad\'ın beyni';

  @override
  String get drawerAppointments => 'Randevularım';

  @override
  String get drawerPlaces => 'Mekanlarım';

  @override
  String get drawerObligations => 'Yükümlülüklerim';

  @override
  String get drawerPlans => 'Zad\'ın aylık planları';

  @override
  String get drawerShopping => 'Alışveriş listesi';

  @override
  String get drawerPharmacy => 'Aile eczanesi';

  @override
  String get drawerMaintenance => 'Ev bakımı';

  @override
  String get drawerDocuments => 'Belgelerim';

  @override
  String get drawerNearby => 'Yakındaki dükkanlar';

  @override
  String get drawerTips => 'Zad\'ın ipuçları';

  @override
  String get drawerTasbiha => 'Tesbih';

  @override
  String get drawerNotifications => 'Bildirimler';

  @override
  String get drawerAccount => 'Hesabım';

  @override
  String get drawerGroupZad => 'Zad';

  @override
  String get drawerGroupMoney => 'Para';

  @override
  String get drawerRoomHome => 'Ev';

  @override
  String get drawerFamilyMembers => 'Üyeler';

  @override
  String get drawerReceipt => 'Fiş';

  @override
  String get drawerSavings => 'Birikim';

  @override
  String get apptAddCta => 'Randevu ekle';

  @override
  String get apptAskZad => 'Zad\'a söyle';

  @override
  String get subsAddFirst => 'İlkini ekle';

  @override
  String get placesOrbitHome => 'Ev';

  @override
  String get placesOrbitCaption => 'Eve en yakın olan en sık gittiğin yerdir, gerçek mesafe değil.';

  @override
  String placesHabitVisits(int count) {
    return '$count ziyaret';
  }

  @override
  String placesHabitVisitsOn(int count, String day) {
    return '$count ziyaret · genellikle $day';
  }

  @override
  String placesOrbitNode(String name, int count) {
    return '$name, $count ziyaret';
  }

  @override
  String get memoryGraphResetView => 'Grafiği eski haline getir';

  @override
  String get drawerKidsMode => 'Çocuk modu';

  @override
  String get drawerFullMode => 'Tam mod';

  @override
  String get shellOpenProfile => 'Profilini görmek için dokun';

  @override
  String get shellZadUser => 'Zad kullanıcısı';

  @override
  String get shellHello => 'Hoş geldin';

  @override
  String shellHelloName(String name) {
    return 'Merhaba, $name';
  }

  @override
  String shellCompanionTag(String name, int level) {
    return '$name · seviye $level';
  }

  @override
  String widgetSeasonTomorrow(String name) {
    return '$name yarın';
  }

  @override
  String widgetSeasonTwoDays(String name) {
    return '$name için iki gün kaldı';
  }

  @override
  String widgetSeasonDays(int n, String name) {
    return '$name için $n gün kaldı';
  }

  @override
  String homeFxExcluded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count işlem toplama katılmadı — para birimlerinin döviz kuru yok',
      one: 'Bir işlem toplama katılmadı — para biriminin döviz kuru yok',
    );
    return '$_temp0';
  }

  @override
  String get homeBankListening => 'Banka mesajları dinleniyor ve bakiyen güncelleniyor';

  @override
  String get homeBankStopped => 'Banka mesajlarını okumanın açılması gerekiyor — düzeltmek için dokun';

  @override
  String get homeBirthday => 'Doğum günün kutlu olsun!';

  @override
  String homeBirthdayName(String who) {
    return 'Doğum günün kutlu olsun, $who!';
  }

  @override
  String get homeBirthdayWish => 'Zad sana güzelliklerle ve huzurla dolu bir yıl diler.';

  @override
  String get homeBirthdayThanks => 'Teşekkürler Zad';

  @override
  String get commonHide => 'Gizle';

  @override
  String homeStoriesLabel(String name) {
    return 'Zad\'ın hikayeleri: $name';
  }

  @override
  String get homeStories => 'Zad\'ın hikayeleri';

  @override
  String get homeCloseDay => 'Gününü kapat';

  @override
  String get homeCloseDayHint => 'On saniye: bugün nakit bir şey ödedin mi? Yol arkadaşın da akşam yemeğini yer';

  @override
  String get coverageBlind => 'Bu dönemde henüz hiçbir harcama göremiyorum';

  @override
  String get coverageBlindHint => 'Görebilmem için gününü kapat ya da bankanı bağla';

  @override
  String get coverageFull => 'Harcamalarının neredeyse tamamını görüyorum';

  @override
  String get coverageFullHint => 'Böyle devam et — yukarıdaki rakamlar gerçek';

  @override
  String coveragePartial(String share) {
    return 'Harcamalarının yaklaşık $share kadarını görüyorum';
  }

  @override
  String get coveragePartialHint => 'Daha fazlasını görebilmem için gününü kapat ya da bankanı bağla';

  @override
  String get briefTitle => 'Zad\'ın bugünkü özeti';

  @override
  String get briefAllGood => 'Her şey yolunda — bugün acil bir şey yok.';

  @override
  String get briefAskZad => 'Zad\'a her şeyi sor';

  @override
  String get glanceStockTitle => 'Stok durumu ve eksikler';

  @override
  String get glanceStockSubtitle => 'Bozulmayı ve gerçekten neye ihtiyacın olduğunu izliyoruz';

  @override
  String get glanceOpenStock => 'Kileri aç →';

  @override
  String get glanceStockHealth => 'Kiler durumu';

  @override
  String glanceStockPercent(int percent) {
    return 'Stok %$percent dolu';
  }

  @override
  String get glanceStockEmpty => 'Kiler boş';

  @override
  String get glanceStockEmptyHint => 'Bir market fişinin fotoğrafını çek ya da ürünlerini ekle; Zad neyin biteceğini ihtiyaç duymadan önce söylesin';

  @override
  String glanceLowCount(int count) {
    return '$count ürün azalıyor';
  }

  @override
  String get glanceExpired => 'Tarihi geçmiş';

  @override
  String glanceDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days gün kaldı',
      one: '1 gün kaldı',
    );
    return '$_temp0';
  }

  @override
  String glanceQtyLeft(String qty) {
    return '$qty kaldı';
  }

  @override
  String get glanceRunningOut => 'Bitiyor';

  @override
  String get glanceAddToCart => 'Listeye ekle';

  @override
  String get glancePharmacyEmptyLabel => 'Henüz ilaç yok';

  @override
  String glanceAdherence(int percent, String verdict) {
    return 'Alınan dozlar: %$percent • $verdict';
  }

  @override
  String get glanceAdherenceGood => 'yolunda';

  @override
  String get glanceAdherenceLow => 'dikkat gerekiyor';

  @override
  String glanceActiveMedicines(int count) {
    return '$count aktif ilaç • dozların gidişatı hâlâ toplanıyor';
  }

  @override
  String get glancePharmacyTitle => 'Aile eczanesi ve dozlar';

  @override
  String get glanceOpenPharmacy => 'Eczaneyi aç →';

  @override
  String get glancePharmacyEmpty => 'Eczane boş';

  @override
  String get glancePharmacyEmptyHint => 'Bir ilaç kutusunun fotoğrafını çek ya da elle ekle; Zad dozları hatırlatsın ve bitmeden uyarsın';

  @override
  String get glanceNextDose => 'Sıradaki doz';

  @override
  String get glanceTookDose => 'Aldım';

  @override
  String glanceDosesPerDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Günde $count doz',
      one: 'Günde 1 doz',
    );
    return '$_temp0';
  }

  @override
  String get glanceSubsTitle => 'Aylık abonelikler';

  @override
  String get glanceSubsNone => 'Henüz abonelik yok';

  @override
  String glanceSubsTotal(String amount) {
    return 'Aylık toplam: $amount';
  }

  @override
  String get glanceSeeAll => 'Tümünü gör →';

  @override
  String get glanceSubsEmpty => 'Henüz abonelik yok';

  @override
  String get glanceSubsEmptyHint => 'Aylık aboneliklerini ekle; Zad onları kullanılabilir tutarda hesaba katsın ve yenilemeleri hatırlatsın';

  @override
  String glanceNextRenewal(String title) {
    return 'Sıradaki yenileme: $title';
  }

  @override
  String glanceInstalment(String amount) {
    return 'Ödeme: $amount';
  }

  @override
  String groceryWhatToAdd(String shop, String amount) {
    return '$shop mağazasından $amount tutarında alışveriş yaptın — kilere ne eklensin?';
  }

  @override
  String get groceryOtherItem => 'Başka bir ürünün adı…';

  @override
  String get commonAdd => 'Ekle';

  @override
  String groceryAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün eklendi',
      one: '1 ürün eklendi',
    );
    return '$_temp0';
  }

  @override
  String get commonDone => 'Tamam';

  @override
  String get activationTitle => 'Zad\'ı evine göre ayarla';

  @override
  String get activationSubtitle => 'Bakiye, uyarılar ve tahminlerin ilk günden işe yaraması için dört adım';

  @override
  String activationProgress(int done, int total) {
    return '$done/$total';
  }

  @override
  String get activationBalance => 'Başlangıç bakiyeni belirle';

  @override
  String get activationBalanceHint => 'Şu an elinde ne olduğunu gir; Zad giren ve çıkan parayı doğru takip etsin';

  @override
  String get activationBank => 'Banka bildirimlerini okumayı aç';

  @override
  String get activationBankHint => 'Zad işlemleri yakalasın ve onaylaman için göstersin';

  @override
  String get activationFirstItem => 'İlk ev ürününü ekle';

  @override
  String get activationFirstItemHint => 'Sık aldığın bir şeyle başla; Zad ne kadar hızlı tükettiğini öğrensin';

  @override
  String get activationGoal => 'Evinin ilk hedefini belirle';

  @override
  String get activationGoalHint => 'Zad her hafta seninle takip eder';

  @override
  String get activationAllSet => 'Her şey hazır! Zad\'a sesle ya da Telegram botunda \"markete 50 harcadım\" demeyi dene — onayını isteyip kaydeder.';

  @override
  String get commonOpen => 'Aç';

  @override
  String get amazonOutOfStock => 'Kilerde bitti';

  @override
  String get amazonRunningLow => 'Azalıyor';

  @override
  String get amazonOnList => 'Alışveriş listende';

  @override
  String get amazonSuggestion => 'Evin için bir öneri';

  @override
  String get amazonShop => 'Amazon\'dan al';

  @override
  String get amazonApproxPrice => 'Yaklaşık fiyat';

  @override
  String get amazonUpdatedToday => 'Bugün güncellendi';

  @override
  String amazonPriceAge(int days) {
    return '$days gün önceki fiyat';
  }

  @override
  String get amazonName => 'Amazon';

  @override
  String get amazonDisclosure => 'Ortaklık bağlantısı — sana ek maliyet olmadan Zad komisyon kazanır';

  @override
  String get amazonOut => 'Bitti';

  @override
  String get shopPlanButton => 'Alışveriş planı: ne, nereden';

  @override
  String get shopPlanAsk => 'Bana bir alışveriş planı yap: ne almalıyım, nereden ve en ucuzu nerede?';

  @override
  String get shopPhotoCredit => 'Fotoğraflar: Pexels';

  @override
  String get sheinUnsplashCredit => 'Temsili fotoğraflar Unsplash\'tan, ürünün kendisi değil';

  @override
  String get sheinPexelsCredit => 'Temsili fotoğraflar Pexels\'ten, ürünün kendisi değil';

  @override
  String get amazonLow => 'Azalıyor';

  @override
  String get amazonNoNeeds => 'Eksiğini ekle ya da bugünün fırsatlarına bak';

  @override
  String amazonOneNeed(String name) {
    return '$name bitti — Amazon\'dan sipariş et';
  }

  @override
  String amazonManyNeeds(int count) {
    return '$count şeyin eksik — her birini tek dokunuşla sipariş et';
  }

  @override
  String get amazonSuggest => 'Öneri';

  @override
  String get amazonDeals => 'Fırsatlar';

  @override
  String get amazonOrder => 'Sipariş et';

  @override
  String get amazonBuyChip => 'Amazon\'dan';

  @override
  String amazonBuyChipLabel(String name) {
    return '$name ürününü Amazon\'dan sipariş et';
  }

  @override
  String get amazonChipsNote => 'Amazon bağlantıları · Zad komisyon kazanabilir';

  @override
  String get homeOffline => 'İnternet bağlantısı yok';

  @override
  String get homeOfflineHint => 'Verilerin telefonda kayıtlı; çevrimiçi olunca eşitlenecek';

  @override
  String get homeTalkToZad => 'Zad ile konuş';

  @override
  String homeHello(String name) {
    return 'Merhaba, $name!';
  }

  @override
  String get homeBrainActive => 'Zad\'ın beyni açık';

  @override
  String get homeScanPantry => 'Kileri tara';

  @override
  String get commonSeeAll => 'Tümünü gör';

  @override
  String get dayToday => 'Bugün';

  @override
  String get dayYesterday => 'Dün';

  @override
  String dayAgo(int days) {
    return '$days gün önce';
  }

  @override
  String checkInFinished(String item) {
    return '$item bitti mi?';
  }

  @override
  String get checkInHint => 'Tüketim hızına göre neredeyse bitmiş olmalı';

  @override
  String get checkInDone => 'Bitti';

  @override
  String get checkInNotYet => 'Henüz değil';

  @override
  String get metricsSafeDaily => 'Güvenli günlük harcama';

  @override
  String get metricsToMonthEnd => 'Ay sonuna kadar';

  @override
  String get metricsToPayday => 'Maaş gününe kadar';

  @override
  String metricsDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days gün',
      one: '1 gün',
    );
    return '$_temp0';
  }

  @override
  String get commonNotNow => 'Şimdi değil';

  @override
  String get quietRestoreFailed => 'Uyarıları geri getiremedim. Tekrar dene.';

  @override
  String get quietRestore => 'Uyarıları geri getir';

  @override
  String metricsPaydayOn(int day, String month) {
    return '$day $month';
  }

  @override
  String get sectionPantry => 'Kiler';

  @override
  String get sectionBudget => 'Bütçe';

  @override
  String get sectionSubscriptions => 'Abonelikler';

  @override
  String get sectionStatement => 'Ekstre içe aktar';

  @override
  String get sectionPlans => 'Zad\'ın akıllı aylık planları';

  @override
  String sectionWithBadge(String name, int count) {
    return '$name, $count';
  }

  @override
  String get tasbihaGarden => 'Tesbih bahçesi';

  @override
  String tasbihaProgress(int clicks, int target) {
    return '$clicks/$target tesbih';
  }

  @override
  String travelSwitch(String country, String currency) {
    return 'Görünüşe göre $country ülkesindesin — $currency para birimine geçilsin mi?';
  }

  @override
  String get travelSwitchButton => 'Geç';

  @override
  String get commonDismiss => 'Kapat';

  @override
  String recipeAskSpoil(String items) {
    return '$items bozulmadan yapılacak tarifler öner';
  }

  @override
  String recipeAskRunOut(String items) {
    return '$items bitmeden yapılacak tarifler öner';
  }

  @override
  String get listSeparator => ', ';

  @override
  String recipeStagnant(String names) {
    return '$names bir süredir duruyor ve kullanmadın';
  }

  @override
  String recipeRunningOut(String names) {
    return '$names yakında bitecek';
  }

  @override
  String get recipeStagnantHint => 'Bozulmadan kullanmak için tarifler';

  @override
  String get recipeRunningOutHint => 'Ziyan olmadan yapılacak tarifler';

  @override
  String get recipeOpenChat => 'Zad sohbetinde devamı için dokun →';

  @override
  String get profileSaveFailed => 'Profilini kaydedemedik — tekrar dene';

  @override
  String get whoTitle => 'Kendini tanıt';

  @override
  String get whoBody => 'Adın, sana nasıl hitap edileceği, işin ve maaş günün — seninle doğru konuşup seni hatırlayabilmem için.';

  @override
  String get whoGo => 'Tanışalım';

  @override
  String get commonLater => 'Sonra';

  @override
  String monthName(String month) {
    String _temp0 = intl.Intl.selectLogic(
      month,
      {
        'm1': 'Ocak',
        'm2': 'Şubat',
        'm3': 'Mart',
        'm4': 'Nisan',
        'm5': 'Mayıs',
        'm6': 'Haziran',
        'm7': 'Temmuz',
        'm8': 'Ağustos',
        'm9': 'Eylül',
        'm10': 'Ekim',
        'm11': 'Kasım',
        'm12': 'Aralık',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String get chatVoiceUnavailable => 'Ses şu anda kullanılamıyor — yanıt önünde yazılı';

  @override
  String get chatNewTooltip => 'Yeni bir sohbet başlat';

  @override
  String get chatNewTitle => 'Yeni sohbet başlatılsın mı?';

  @override
  String get chatNewBody => 'Şimdiye kadarki sohbet bu telefondan silinir. Zad\'ın senin hakkında öğrendikleri olduğu gibi kalır.';

  @override
  String get chatClear => 'Temizle';

  @override
  String get chatWelcome => 'Hoş geldin! Ben Zad, akıllı aile asistanın. Bugün sana nasıl yardımcı olabilirim?\nTarif sor, buzdolabına bak ya da eksikleri alışveriş listesine ekle!';

  @override
  String get chatBusy => 'Yapay zeka şu anda biraz yoğun. Birazdan tekrar dene.';

  @override
  String get chatUnexpected => 'Beklenmedik bir sorun oluştu.';

  @override
  String get chatResend => 'Ulaşmadı — tekrar gönder';

  @override
  String get chatUndo => 'Geri al';

  @override
  String get chatUndone => 'Geri alındı';

  @override
  String get chatUndoFailed => 'Geri alınamadı, hiçbir şey değişmedi';

  @override
  String get chatCardAlreadyHandled => 'Bu istek zaten yapıldı';

  @override
  String get chatCardExpired => 'Bu isteğin süresi geçti, hâlâ istiyorsan tekrar gönder';

  @override
  String get chatCardMissing => 'Bu istek bulunamadı, hâlâ istiyorsan tekrar gönder';

  @override
  String get chatStopVoice => 'Sesi durdur';

  @override
  String get chatListen => 'Yanıtı dinle';

  @override
  String get chatReport => 'Bu yanıtı bildir';

  @override
  String get chatReportTitle => 'Bu yanıtta sorun ne?';

  @override
  String get chatReportOffensive => 'Saldırgan veya uygunsuz';

  @override
  String get chatReportWrong => 'Yanlış veya yanıltıcı';

  @override
  String get chatReportHarmful => 'Zarara yol açabilecek tavsiye';

  @override
  String get chatReportOther => 'Başka bir şey';

  @override
  String get chatReportSent => 'Teşekkürler — bildirimin ulaştı, bu yanıtı inceleyeceğiz.';

  @override
  String get chatReportFailed => 'Bildirim gönderilemedi — tekrar dene';

  @override
  String get chatWorldEyebrow => 'Her şeyi sor';

  @override
  String get chatStateThinking => 'Düşünüyor…';

  @override
  String get chatStateListening => 'Dinliyor…';

  @override
  String get chatStateSpeaking => 'Konuşuyor…';

  @override
  String get chatStateEmpty => 'Dinliyorum';

  @override
  String chatStateCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mesaj',
      one: '1 mesaj',
    );
    return '$_temp0';
  }

  @override
  String get chatThinking => 'Düşünüyor…';

  @override
  String get chatChecking => 'Kontrol ediliyor…';

  @override
  String get refillBack => 'Hakların geri geldi — mesajını tekrar gönder';

  @override
  String refillDays(int days) {
    return 'Hakların $days gün sonra yenilenir';
  }

  @override
  String get refillHour => 'bir saat';

  @override
  String get refillTwoHours => 'iki saat';

  @override
  String refillFewHours(int h) {
    return '$h saat';
  }

  @override
  String refillManyHours(int h) {
    return '$h saat';
  }

  @override
  String refillMinutes(int m) {
    return '$m dakika';
  }

  @override
  String get refillAnd => ' ve ';

  @override
  String refillIn(String span) {
    return 'Hakların $span sonra yenilenir';
  }

  @override
  String get chatSubscribeFeature => 'Bunu açmak için abone ol';

  @override
  String get chatSubscribeMore => 'Daha çok hak için abone ol';

  @override
  String get chatNotDone => 'Henüz yapılmadı.';

  @override
  String get chatDoIt => 'Yap';

  @override
  String get chatBundleConfirm => 'Tamam';

  @override
  String get chatBundleRemoveLine => 'Bu satırı kaldır';

  @override
  String get chatTranscribing => 'Konuşma yazıya çevriliyor…';

  @override
  String get chatHint => 'Zad\'a yaz…';

  @override
  String get chatSend => 'Gönder';

  @override
  String get chatBackupReply => 'Kısa yanıt: Zad yakında tam gücüyle geri döner';

  @override
  String get voiceTooShort => 'Çok kısa dokundun — bas, konuşmaya başla, sonra durdur.';

  @override
  String get voiceDenied => 'Mikrofon iznine ihtiyacım var. Uygulama ayarlarını açıp kayda izin ver.';

  @override
  String get voiceFailed => 'Konuşmayı yazıya çeviremedim. Tekrar dene.';

  @override
  String get subscribePulseTitle => 'Abone ol, Zad hep yanında olsun';

  @override
  String get subscribePulseBody => 'Reklamsız, daha çok hak ve sınırsız ses.';

  @override
  String get subscribePulseClose => 'Kapat';

  @override
  String get voiceOutToday => 'Sesli soru hakkın bitti (her 2 saatte 3) — kendiliğinden geri gelir ya da bir reklam izleyip bir tane daha kazan. Sorunu yaz ya da Zad ile sınırsız konuşmak için abone ol.';

  @override
  String get voiceRecord => 'Ses kaydet';

  @override
  String get commonCancel => 'Vazgeç';

  @override
  String get voiceDone => 'Tamam';

  @override
  String chatEmergency(String trade) {
    return 'Evde acil durum mu? $trade ustan bir dokunuş uzağında.';
  }

  @override
  String get chatTechnicians => 'Ustalarım';

  @override
  String get intChatTitle => 'Zad ile sohbet';

  @override
  String get intChatSubtitle => 'Harcamalarını, kilerini ya da aklındaki her şeyi sor';

  @override
  String get intChatHide => 'Sohbeti gizle';

  @override
  String get intChatOpen => 'Sohbeti aç';

  @override
  String get intPromptRecipe => 'Buzdolabından bir tarif öner';

  @override
  String get intPromptSpending => 'Bu ayki harcamalarımı analiz et';

  @override
  String get intPromptShopping => 'Alışverişte neyim eksik?';

  @override
  String get intPromptSave => 'Bu ay nasıl daha çok biriktiririm?';

  @override
  String get intPromptSubs => 'Aboneliklerimi bul';

  @override
  String get intPromptHealthy => 'Hızlı ve sağlıklı bir yemek';

  @override
  String get intChatClear => 'Sohbeti temizle';

  @override
  String get intChatClearBody => 'Zad\'ın beyniyle olan sohbetteki tüm mesajlar silinecek. Para verilerin ve kilerin etkilenmez.';

  @override
  String get intChatEmpty => 'Zad\'a her şeyi sor';

  @override
  String get intChatInputHint => 'Zad\'a buzdolabını ya da bütçeni sor...';

  @override
  String get intChatListen => 'Dinle';

  @override
  String intChatMemoryUsed(int count) {
    return 'Zad\'ın senin hakkında hatırladığı $count şeye dayanıyor';
  }

  @override
  String get meshThinking => 'Sinir ağı çalışıyor...';

  @override
  String get meshFinance => 'Para temsilcisi bağlandı';

  @override
  String get meshPantry => 'Mutfak ve kiler temsilcisi bağlandı';

  @override
  String get meshPharmacy => 'Eczane temsilcisi bağlandı';

  @override
  String get meshFamily => 'Aile temsilcisi bağlandı';

  @override
  String get meshDefault => 'Zad\'ın temsilci ağı';

  @override
  String get voiceChipSpending => 'Harcamalarımı analiz et';

  @override
  String get voiceChipMeal => 'Bir yemek öner';

  @override
  String get voiceChipLeft => 'Bütçede ne kaldı?';

  @override
  String get voiceChipCoffee => 'Kahveye 50 harcadım';

  @override
  String get voiceSheetDenied => 'Uygulamaya mikrofon izni ver';

  @override
  String get voiceSheetFailed => 'Sesin tanınırken bir sorun oluştu';

  @override
  String get voiceSheetOutToday => 'Sesli soru hakkın bitti — her 2 saatte 3, kendiliğinden geri gelir';

  @override
  String get voiceOutOfAttempts => 'Hakkın kalmadı — bir reklam izle, kaydını sana tekrarlatmadan yazıya çevireyim.';

  @override
  String get voiceSheetOutOfAttempts => 'Hakkın kalmadı — bir reklam izle, devam edeyim';

  @override
  String get voiceSheetTooShort => 'Net bir şey duyamadım — tekrar dene';

  @override
  String get voiceSheetBrainDown => 'Şu anda Zad\'ın beynine ulaşamadım';

  @override
  String get voiceSpeaking => 'Zad konuşuyor…';

  @override
  String get voiceWriting => 'Söylediklerin yazılıyor…';

  @override
  String get voiceThinking => 'Düşünüyor…';

  @override
  String get voicePreparing => 'Ses hazırlanıyor…';

  @override
  String get voiceTitle => 'Zad sesli asistan';

  @override
  String voiceErrorRetry(String error) {
    return '$error\nMikrofona dokunup tekrar dene';
  }

  @override
  String get voiceWorking => 'Zad\'ın beyni düşünüyor ve istediğini yapıyor…';

  @override
  String get voiceListening => 'Zad dinliyor — acele etme';

  @override
  String get voiceTapMic => 'Mikrofona dokun ve Zad ile konuş';

  @override
  String get voiceHoldToTalk => 'Dokun ve konuş, göndermek için tekrar dokun';

  @override
  String get voiceReleaseToReply => 'Dinliyorum… bırak ya da göndermek için tekrar dokun';

  @override
  String get voicePressToInterrupt => 'Sözümü kesmek için bas ve konuş';

  @override
  String get voiceOrPick => 'Ya da hazır bir soru seç:';

  @override
  String budgetSuggest(String amount) {
    return 'Zad, son iki ayın ortalamasına göre bütçeni $amount yapmanı öneriyor';
  }

  @override
  String get commonApply => 'Uygula';

  @override
  String get txFilterAll => 'Tümü';

  @override
  String get txFilterExpenses => 'Giderler';

  @override
  String get txFilterIncome => 'Gelir';

  @override
  String get txFilterBank => 'Banka';

  @override
  String get budgetThisMonth => 'Bu ay';

  @override
  String get budgetNoTransactions => 'Henüz işlem yok.';

  @override
  String get budgetNoTransactionsHint => 'Harcamaları otomatik takip için bir işlem ekle ya da bankanı bağla';

  @override
  String get txEdit => 'İşlemi düzenle';

  @override
  String get txDelete => 'İşlemi sil';

  @override
  String get financesTitle => 'Bütçe ve yükümlülükler';

  @override
  String get financesTabMoves => 'Hareketler ve bütçe';

  @override
  String get financesAddTx => 'İşlem';

  @override
  String get financesCategoryBudgets => 'Kategori bütçeleri';

  @override
  String get financesSetCategory => 'Kategori belirle';

  @override
  String get financesNoCategories => 'Henüz hiçbir kategori için bütçe belirlemedin. \"Kategori belirle\"ye dokun; Zad her birini ayrı takip etsin.';

  @override
  String get financesAvailable => 'Elinizdeki';

  @override
  String get financesEditBalance => 'Bakiyeyi düzenle';

  @override
  String get financesNoBudget => 'Henüz bütçeni belirlemedin';

  @override
  String financesRemainingCommitted(String remaining, String committed) {
    return '$committed ayrıldı · ödenince $remaining kalır';
  }

  @override
  String financesNoLimit(String amount) {
    return '$amount — limit yok';
  }

  @override
  String get financesSmartAnalysis => 'Akıllı analiz';

  @override
  String get financesSetCategoryBudget => 'Kategori bütçesi belirle';

  @override
  String financesEditCategoryBudget(String category) {
    return '$category bütçesini düzenle';
  }

  @override
  String get financesCategory => 'Kategori';

  @override
  String get financesMonthlyBudget => 'Aylık bütçe';

  @override
  String get commonSave => 'Kaydet';

  @override
  String financesInsightTitle(String category) {
    return 'Akıllı analiz: $category';
  }

  @override
  String get financesAnalysing => 'Analiz ediliyor...';

  @override
  String get financesInsightEmpty => 'Bu kategoriyi analiz etmek için henüz yeterli veri yok.';

  @override
  String financesPredictedNext(String amount) {
    return 'Gelecek ay beklenen: $amount';
  }

  @override
  String get gateTitle => 'Başlamadan önce, bu ay ne kadar paran var?';

  @override
  String get gateBody => 'Zad rakam uydurmaz. Her gün \"kullanılabilir\" ve \"kalan\" buradan hesaplanır; istediğin zaman değiştirebilirsin.';

  @override
  String get gateMarket => 'Ülke ve para birimi';

  @override
  String get commonChange => 'Değiştir';

  @override
  String get gateCeiling => 'Bu ayki bakiyen';

  @override
  String get gateStart => 'Başlayalım';

  @override
  String get budgetOver => 'Bütçe aşıldı! Kısmaya çalış';

  @override
  String budgetNear(int pct) {
    return 'Bütçenin %$pct kadarına ulaştın. Dikkatli ol';
  }

  @override
  String budgetFine(int pct) {
    return 'Bütçenin %$pct kadarını harcadın. İyi gidiyorsun';
  }

  @override
  String budgetGreat(int pct) {
    return 'Harika! Yolundasın — yalnızca %$pct harcandı';
  }

  @override
  String get trendUp => 'Yükseliyor';

  @override
  String get trendDown => 'Düşüyor';

  @override
  String get trendFlat => 'Sabit';

  @override
  String eventToday(String title) {
    return 'Bugünkü «$title» için artırıldı';
  }

  @override
  String eventAhead(String title, String when) {
    return '$when olan «$title» için biraz ayırıyorum';
  }

  @override
  String get eventTomorrow => 'yarın';

  @override
  String eventOnDay(String day) {
    return '$day günü';
  }

  @override
  String weekdayName(String day) {
    String _temp0 = intl.Intl.selectLogic(
      day,
      {
        'd1': 'Pazartesi',
        'd2': 'Salı',
        'd3': 'Çarşamba',
        'd4': 'Perşembe',
        'd5': 'Cuma',
        'd6': 'Cumartesi',
        'd7': 'Pazar',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String get eventOuting => 'bir gezme';

  @override
  String get txNoTitle => 'Açıklama yok';

  @override
  String get txAddExpense => 'Gider ekle';

  @override
  String get txAddIncome => 'Gelir veya maaş ekle';

  @override
  String get txKindExpense => 'Borç (gider)';

  @override
  String get txKindIncome => 'Alacak (maaş)';

  @override
  String get txDescriptionExample => 'Açıklama (ör. maaş, kira)';

  @override
  String get txAmount => 'Tutar';

  @override
  String get txDebit => 'Tutarı düş';

  @override
  String get txCredit => 'Tutarı ekle';

  @override
  String get commonDelete => 'Sil';

  @override
  String txDeleteConfirm(String title) {
    return '\"$title\" silinsin mi?';
  }

  @override
  String get txDescription => 'Açıklama';

  @override
  String get txForPerson => 'Kimin için? (senin ya da tüm ev içinse boş bırak)';

  @override
  String get txForPersonHint => 'Anne, Baba, Yusuf…';

  @override
  String txForPersonTag(String person) {
    return '$person için';
  }

  @override
  String get habitTrialTitle => 'İki haftalık deneme';

  @override
  String get habitTrialTry => 'İki hafta dene';

  @override
  String get habitTrialNo => 'Hayır, teşekkürler';

  @override
  String get habitTrialKeep => 'Devam etsin';

  @override
  String get habitTrialDrop => 'Bırak';

  @override
  String get habitTrialStarted => 'Haydi. Deneme bugün başlıyor, iki hafta sürecek; sonra nasıl gittiğini rakamlarla anlatacağım.';

  @override
  String get habitTrialDeclined => 'Tamam, bir süre tekrar önermeyeceğim.';

  @override
  String get habitTrialKept => 'Oldu. Devam ediyor — hatırlayıp üzerine kuracağım.';

  @override
  String get habitTrialDropped => 'Tamam, bırakıldı. Denediğin için teşekkürler.';

  @override
  String get habitTrialAlready => 'Tamam, yanıtın zaten kaydedilmişti.';

  @override
  String get habitTrialGone => 'Bu deneme artık yok.';

  @override
  String get habitTrialFailed => 'Üzgünüm, yanıtını şu anda kaydedemedim — birazdan tekrar dene.';

  @override
  String get learningTitle => 'Öğrendim ki';

  @override
  String get learningRight => 'Doğru';

  @override
  String get learningWrong => 'Doğru değil';

  @override
  String get openOfferSource => 'Teklifi aç';

  @override
  String get learningKept => 'Anladım. Bunu hatırlayacağım.';

  @override
  String get learningCorrected => 'Tamam, düzelttiğin için teşekkürler — bir daha söylemeyeceğim.';

  @override
  String get learningAlready => 'Tamam, yanıtın zaten kaydedilmişti.';

  @override
  String get learningGone => 'Bu not artık yok.';

  @override
  String get learningFailed => 'Üzgünüm, yanıtını şu anda kaydedemedim — birazdan tekrar dene.';

  @override
  String get txType => 'Tür';

  @override
  String get txExpense => 'Gider';

  @override
  String get txIncome => 'Gelir';

  @override
  String get quickCash => 'Nakit gider';

  @override
  String get quickExpense => 'Hızlı gider';

  @override
  String get quickSubtitle => 'Giderini saniyeler içinde kaydet';

  @override
  String get quickName => 'Ad';

  @override
  String get quickNameHint => 'ör. saç tıraşı, market';

  @override
  String get quickCategory => 'Kategori';

  @override
  String get txScanReceipt => 'Fiş fotoğrafı';

  @override
  String get txLog => 'İşlem kaydet';

  @override
  String get txTitle => 'İşlemler';

  @override
  String get txNoneHere => 'Burada işlem yok';

  @override
  String get txTryFilter => 'Başka bir filtre dene.';

  @override
  String get commonEdit => 'Düzenle';

  @override
  String get walletCash => 'Nakit';

  @override
  String get walletCard => 'Kart';

  @override
  String get walletBank => 'Banka';

  @override
  String get txPendingOne => 'Hâlâ burada kayıtlı';

  @override
  String txPendingCount(int count) {
    return '$count tanesi hâlâ burada kayıtlı';
  }

  @override
  String get txLoadFailed => 'İşlemleri yükleyemedim';

  @override
  String get txNonePeriod => 'Bu dönemde işlem yok';

  @override
  String get txPullToRetry => 'Tekrar denemek için ekranı aşağı çek.';

  @override
  String get txNoneHint => 'Bir gider kaydettiğin ya da bir banka mesajı geldiği an burada göreceksin.';

  @override
  String get dateDayHeader => 'd MMMM EEEE';

  @override
  String get cycleYearly => 'Yıllık';

  @override
  String get cycleWeekly => 'Haftalık';

  @override
  String get cycleMonthly => 'Aylık';

  @override
  String get subsTabAll => 'Tümü';

  @override
  String get subsTabSubs => 'Abonelikler';

  @override
  String get subsTabBills => 'Faturalar';

  @override
  String get subsTabInstalments => 'Taksitler';

  @override
  String get subsTabLoans => 'Krediler';

  @override
  String get subsNone => 'Abonelik yok';

  @override
  String get subsNoneInTab => 'Bu kategoride bir şey yok';

  @override
  String get subsActive => 'Aktif';

  @override
  String get subsMonthlyTotal => 'Aylık abonelik toplamı';

  @override
  String get subsActiveCount => 'Aktif abonelikler';

  @override
  String subsDetected(int count) {
    return '$count tane otomatik bulundu';
  }

  @override
  String get subsClearAll => 'Tümünü temizle';

  @override
  String get subsBnpl => 'Şimdi al, sonra öde';

  @override
  String get subsLoans => 'Taksitler, krediler ve kira';

  @override
  String subsPaid(String title) {
    return '$title ödemesi kaydedildi ve tarih gelecek aya alındı';
  }

  @override
  String get subsFixed => 'Sabit yükümlülükler';

  @override
  String get subsTitle => 'Abonelik, fatura, taksit';

  @override
  String get subsWorldNone => 'Henüz abonelik yok';

  @override
  String subsWorldTotal(String amount) {
    return 'Ayda $amount';
  }

  @override
  String subsWorldNextToday(String amount, String title) {
    return 'Ayda $amount · $title bugün yenileniyor';
  }

  @override
  String subsWorldNext(String amount, String title, int days) {
    return 'Ayda $amount · $title $days gün sonra';
  }

  @override
  String get subsEmptyHint => 'Ekle\'ye dokun; Zad sıradaki yenilemeyi takip etsin.';

  @override
  String subsBnplTag(String name) {
    return 'Şimdi al sonra öde · $name';
  }

  @override
  String get subsRenewsToday => 'Bugün yenileniyor';

  @override
  String subsExpiredAgo(int days) {
    return '$days gün önce bitti';
  }

  @override
  String subsRenewsIn(int days) {
    return '$days gün sonra yenileniyor';
  }

  @override
  String subsPerYear(String amount) {
    return '≈ yılda $amount';
  }

  @override
  String get subsPaidMark => 'Ödendi';

  @override
  String get subsToggleAuto => 'Otomatik ödemeyi aç veya kapat';

  @override
  String get subsDisable => 'Devre dışı bırak';

  @override
  String get subsEnable => 'Etkinleştir';

  @override
  String get subsAdd => 'Yeni abonelik ekle';

  @override
  String get subsEdit => 'Aboneliği düzenle';

  @override
  String get commonConfirm => 'Onayla';

  @override
  String get subsSuggested => 'Önerilen hizmetler ve abonelikler:';

  @override
  String get subsKind => 'Yükümlülük türü:';

  @override
  String get subsKindSub => 'Aylık abonelik';

  @override
  String get subsKindInstalment => 'Taksit';

  @override
  String get subsKindBill => 'Fatura';

  @override
  String get subsKindRent => 'Yükümlülük';

  @override
  String get subsTotalAmount => 'Toplam tutar';

  @override
  String get subsRemaining => 'Kalan taksit';

  @override
  String get subsNameHint => 'Abonelik adı (ör. Netflix)';

  @override
  String subsAmount(String symbol) {
    return 'Tutar ($symbol)';
  }

  @override
  String get subsProvider => 'Sağlayıcı';

  @override
  String get subsRenewalDate => 'Yenileme tarihi (YYYY-AA-GG)';

  @override
  String get commonPickDate => 'Tarih seç';

  @override
  String get subsCycle => 'Faturalama dönemi';

  @override
  String subsSuggestedCategory(String category) {
    return 'Önerilen kategori: $category';
  }

  @override
  String get oblKindRent => 'Kira';

  @override
  String get oblKindInstallment => 'Taksit';

  @override
  String get oblKindDebt => 'Borç';

  @override
  String get oblKindTuition => 'Okul ücreti';

  @override
  String get oblKindUtility => 'Fatura (elektrik, su vb.)';

  @override
  String get oblKindOther => 'Diğer';

  @override
  String get recurMonthly => 'Aylık';

  @override
  String get recurQuarterly => 'Üç aylık';

  @override
  String get recurYearly => 'Yıllık';

  @override
  String get recurOnce => 'Bir kez';

  @override
  String get oblStatusPaid => 'Ödendi';

  @override
  String get oblStatusPending => 'Ödenecek';

  @override
  String get oblStatusScheduled => 'Planlandı';

  @override
  String oblInDays(int days) {
    return '$days gün sonra';
  }

  @override
  String get oblTotal => 'Toplam yükümlülük';

  @override
  String get oblAdd => 'Yükümlülük ekle';

  @override
  String get oblNone => 'Yükümlülük yok';

  @override
  String get oblNoneHint => 'Sabit taksitler ve faturalar kaydedildikçe burada görünür';

  @override
  String oblDeleteConfirm(String title) {
    return '«$title» yükümlülüklerinden kaldırılsın mı?';
  }

  @override
  String get oblAddNew => 'Yeni yükümlülük ekle';

  @override
  String get oblEdit => 'Yükümlülüğü düzenle';

  @override
  String get oblNameHint => 'Yükümlülük adı (kira, elektrik...)';

  @override
  String oblAmountIn(String currency) {
    return 'Tutar ($currency)';
  }

  @override
  String get oblDueDay => 'Aylık son ödeme günü (1-31)';

  @override
  String get oblDayRange => '1 ile 31 arasında';

  @override
  String get oblRecurrence => 'Tekrar';

  @override
  String get debtSaveFailed => 'Kaydedilmedi — bağlantını kontrol et.';

  @override
  String debtPaymentOn(String name) {
    return '$name için bir ödeme';
  }

  @override
  String debtRemaining(String amount) {
    return 'Kalan: $amount';
  }

  @override
  String get debtPaidAmount => 'Ödenen tutar';

  @override
  String get debtDelete => 'Borcu sil';

  @override
  String debtDeleteConfirm(String name) {
    return '«$name» borçlarından kaldırılsın mı?';
  }

  @override
  String get debtPlanner => 'Borç ödeme planlayıcı';

  @override
  String get debtAdd => 'Borç ekle';

  @override
  String get debtPickStrategy => 'Sana uyan ödeme stratejisini seç';

  @override
  String get debtNone => 'Kayıtlı borç yok';

  @override
  String get debtNoneHint => 'Borçlarını ekle, ödemeyi planlamana yardım edelim';

  @override
  String get debtSnowball => 'Kartopu (önce en küçüğü)';

  @override
  String get debtAvalanche => 'Çığ (önce en yüksek faizli)';

  @override
  String debtMonths(int months) {
    return '$months ay';
  }

  @override
  String get debtLogPayment => 'Ödeme kaydet';

  @override
  String debtMonthsToPayoff(int months) {
    return 'Tamamını ödemek $months ay';
  }

  @override
  String debtTotalInterest(String amount) {
    return 'Toplam faiz: $amount';
  }

  @override
  String get debtAnalysing => 'Zad analiz ediyor...';

  @override
  String get debtExplain => 'Yapay zeka ile açıkla';

  @override
  String get debtName => 'Borcun adı';

  @override
  String get debtLeft => 'Kalan tutar';

  @override
  String get debtRate => 'Yıllık faiz oranı %';

  @override
  String get debtMinimum => 'Aylık asgari ödeme';

  @override
  String dealDiscount(String pct) {
    return '%$pct indirim';
  }

  @override
  String dealAt(String price, String store) {
    return '$store: $price';
  }

  @override
  String dealCached(String when) {
    return 'Arama şu an yoğun — bunlar bulduğumuz son fırsatlar$when';
  }

  @override
  String get dealTitle => 'Eksiklerin için fırsatlar';

  @override
  String get dealLive => 'Canlı arama sonucu';

  @override
  String get dealSubtitle => 'Eksiğin olan ürünlerde gerçek fırsatlar';

  @override
  String get dealTapRefresh => 'Sonuçları internetten yenilemek için dokun';

  @override
  String get dealSearching => 'İnternette aranıyor...';

  @override
  String get dealFailed => 'Şu anda arama yapılamadı — birazdan yenilemeyi dene';

  @override
  String get dealFailedHint => 'Arama hizmeti yoğun. Birazdan tekrar yenileye dokun; sürerse bağlantını kontrol et.';

  @override
  String get dealNone => 'Şu anda belirli bir sonuç yok';

  @override
  String get dealRefresh => 'İnternetten yenile';

  @override
  String get goalTitle => 'Evinin şu anki en önemli hedefi ne?';

  @override
  String get goalBody => 'Birini seç — Zad 3 ay boyunca her hafta seninle takip eder; istediğin zaman iptal edebilirsin.';

  @override
  String get goalSave => 'Her ay bir miktar biriktirmek';

  @override
  String get goalSaveHint => 'Miktarı belirle; ulaşman için Zad harcamanı izler';

  @override
  String get goalMonthly => 'Aylık miktar';

  @override
  String get goalBudget => 'Ayın bütçesinde kalmak';

  @override
  String get goalBudgetHint => 'Harcama bütçeyi aşmadan Zad seni uyarır';

  @override
  String get goalDebts => 'Borçlarımı ödemek';

  @override
  String get goalDebtsHint => 'Zad kalanı ve sıradaki taksiti seninle takip eder';

  @override
  String get goalWaste => 'Daha az yiyecek israfı';

  @override
  String get goalWasteHint => 'Zad ürünleri bozulmadan hatırlatır';

  @override
  String get goalOwn => 'Kendi sözlerimle başka bir hedef';

  @override
  String get goalOwnHint => 'Nasıl söylüyorsan öyle yaz';

  @override
  String get goalWrite => 'Hedefini yaz';

  @override
  String get goalTooMany => 'Devam eden 5 hedefin var — önce birini bitir ya da iptal et';

  @override
  String get goalSaveFailed => 'Hedefi kaydedemedim — tekrar dene';

  @override
  String get goalStart => 'Hedefi başlat';

  @override
  String get heldTitle => 'Neyi neden beklettim';

  @override
  String get heldNone => 'Bu hafta bir şey bekletilmedi — söylemeye değer her şey söylendi.';

  @override
  String get heldFailed => 'Şu anda beklettiklerimi okuyamıyorum.';

  @override
  String get heldLoading => 'Okunuyor…';

  @override
  String get heldAskHint => 'Ayrıntılar için sohbette «bana neyi söylemedin?» diye sorabilirsin.';

  @override
  String heldTimes(int count) {
    return '$count kez';
  }

  @override
  String get heldActionDropped => 'gönderilmedi';

  @override
  String get heldActionWaiting => 'hâlâ bekliyor';

  @override
  String get heldActionPostponed => 'sonra gönderildi';

  @override
  String get heldReasonMuted => 'bu türü bir süre durdurmamı istemiştin';

  @override
  String get heldReasonLearnedQuiet => 'bu türe nadiren karşılık verdiğini fark ettim, o yüzden daha az gönderiyorum';

  @override
  String get heldReasonQuietHours => 'uyku saatindi';

  @override
  String get heldReasonReplyHour => 'genelde yanıt verdiğin saati bekledim';

  @override
  String get heldReasonPacing => 'sana yeni bir şey ulaşmıştı';

  @override
  String get heldReasonDailyCap => 'günlük mesaj hakkı dolmuştu';

  @override
  String get heldReasonBusyDay => 'günün randevularla doluydu';

  @override
  String get heldReasonCircumstance => 'sana biraz alan bırakıyordum';

  @override
  String get heldReasonDuplicate => 'biraz önce söylemiştim';

  @override
  String get heldReasonExpired => 'uygun an gelmeden güncelliğini yitirdi';

  @override
  String get heldReasonNotRelevant => 'artık önemi kalmadı (yapıldı ya da değişti)';

  @override
  String get heldReasonNothingNew => 'söyleyecek yeni bir şey yoktu';

  @override
  String get heldReasonOther => 'başka bir neden';

  @override
  String get heldKindGoodNight => 'İyi geceler';

  @override
  String get heldKindCloseDay => '«Gününü kapat»';

  @override
  String get heldKindMorning => 'Günaydın';

  @override
  String get heldKindWeeklyStory => 'Haftanın para hikayesi';

  @override
  String get heldKindNewcomer => 'Tanışma sorusu';

  @override
  String get heldKindSalary => '«Bu maaş mı?»';

  @override
  String get heldKindVoice => 'Sesli mesaj';

  @override
  String get heldKindDigest => 'Ev özeti';

  @override
  String get heldKindForecast => 'Haftalık harcama tahmini';

  @override
  String get heldKindSpendingAhead => 'Bütçenin önünde giden harcama';

  @override
  String get heldKindBill => 'Fatura hatırlatması';

  @override
  String get heldKindWarranty => 'Bitmek üzere olan garanti';

  @override
  String get heldKindGoal => 'Hedef takibin';

  @override
  String get heldKindHabit => 'Tekrarlayan bir alışkanlık';

  @override
  String get heldKindShortage => 'Yakında bitecekler';

  @override
  String get heldKindRestock => 'Temel bir ürün bitti';

  @override
  String get heldKindPet => 'Yol arkadaşının çağrısı';

  @override
  String get heldKindNote => 'Zad\'dan bir not';

  @override
  String get exampleCityEg => 'ör. İstanbul, Ankara';

  @override
  String get exampleCitySa => 'ör. Riyad, Cidde';

  @override
  String get exampleCityOther => 'ör. şehrin';

  @override
  String get exampleStoreEg => 'ör. Carrefour, Spinneys';

  @override
  String get exampleStoreSa => 'ör. Panda, Othaim';

  @override
  String get exampleStoreOther => 'ör. marketin adı';

  @override
  String get walletBankEg => 'Cüzdan / InstaPay';

  @override
  String get walletBankSa => 'Cüzdan / STC Pay';

  @override
  String get walletBankOther => 'Cüzdan / havale';

  @override
  String get keepAliveAllow => 'Zad çalışmaya devam etsin';

  @override
  String get diagTitle => 'Otomasyon kontrolü';

  @override
  String get diagMenuSubtitle => 'Banka bildirimleri ve Zad\'ın mesajları — tam olarak nerede takılıyorlar';

  @override
  String get diagRefresh => 'Yenile';

  @override
  String get diagBankTitle => 'Banka bildirimlerinden sunucuya ulaşanlar';

  @override
  String get diagBankNote => 'Son 14 gün: telefonun gönderdiği her bildirim, Zad\'ın onunla ne yaptığı ve nedeni.';

  @override
  String get diagReadFailedTitle => 'Sunucudan okunamadı';

  @override
  String get diagReadFailedBody => 'Bağlantını kontrol et ve yenilemek için aşağı çek.';

  @override
  String get diagBankEmptyTitle => 'Sunucuya hiç bildirim ulaşmadı';

  @override
  String get diagBankEmptyBody => 'Son zamanlarda kartla ödeme yaptıysan kopukluk telefonda — yukarıdaki bölüme bak.';

  @override
  String get diagNotification => 'Bildirim';

  @override
  String get diagBankNoAccess => 'İlk adımda takıldı: bildirim erişimi kapalı. Yukarıdaki bölümden aç.';

  @override
  String get diagBankNotBound => 'Erişim açık ama okuma hizmeti hiç bağlanmadı. Erişimi kapatıp tekrar aç.';

  @override
  String get diagBankSilent => 'Okuma hizmeti iki gündür bir şey görmedi — Android durdurdu. Erişimi kapatıp aç ve Zad\'ı pil tasarrufundan çıkar.';

  @override
  String get diagBankStuck => 'Bazı bildirimler telefonda okundu ama henüz gönderilmedi. Çevrimiçi ol ve Zad\'ı bir dakika açık tut.';

  @override
  String get diagBankNothing => 'Telefon çalışıyor ama sunucuya banka bildirimi ulaşmadı. Kartla ödediysen bankan takip etmediğimiz bir uygulamadan gönderiyor — adını bize söyle.';

  @override
  String get diagBankSetAside => 'Bildirimler sunucuya ulaştı ama hepsi bir kenara ayrıldı — nedeni her birinin altında yazıyor.';

  @override
  String get diagBankWaiting => 'Bazı işlemler seni bekliyor. Kaydedilmeleri için bildirimden ya da ana ekrandan onayla.';

  @override
  String get diagBankOk => 'Çalışıyor: bildirimler geliyor ve kaydediliyor.';

  @override
  String get diagProTitle => 'Zad\'ın başlattığı mesajlar';

  @override
  String get diagProNote => 'Günaydın, dozlar, randevular, «gününü kapat» — ulaşıp ulaşmadıkları ve nedeni.';

  @override
  String get diagTelegram => 'Telegram';

  @override
  String get diagPush => 'Uygulama bildirimleri';

  @override
  String get diagUnknown => 'Bilinmiyor';

  @override
  String get diagLinked => 'Bağlı';

  @override
  String get diagNotLinked => 'Bağlı değil';

  @override
  String get diagPushOff => 'Bu telefon Zad\'ın bildirimleri için kayıtlı değil';

  @override
  String get diagProEmptyTitle => 'Zad son 14 günde hiç mesaj başlatmadı';

  @override
  String get diagProEmptyBody => 'Sana ulaşmanın bir yolu varsa ilk günaydın ertesi sabah gelir.';

  @override
  String get diagProNoChannel => 'Zad\'ın sana ulaşma yolu yok: Telegram bağlı değil ve bu telefon bildirimlere kayıtlı değil. Ayarlardan Telegram\'ı bağla ya da uygulamayı açıp bildirimlere izin ver.';

  @override
  String get diagProNothing => 'Sunucu 14 günde hiçbir şey göndermedi. Bu normal değil — bunun ekran görüntüsünü bize gönder.';

  @override
  String get diagProFailing => 'Mesajların çoğu başarısız oldu — nedeni her birinin altında yazıyor.';

  @override
  String get diagProOk => 'Çalışıyor: Zad mesaj başlatıyor ve sana ulaşıyor.';

  @override
  String get diagMomentMorning => 'Günaydın';

  @override
  String get diagMomentNight => 'İyi geceler';

  @override
  String get diagMomentCloseDay => 'Gününü kapat';

  @override
  String get diagMomentDoseDue => 'Doz zamanı';

  @override
  String get diagMomentDoseMissed => 'Kaçırılan doz';

  @override
  String get diagMomentDoseNudge => 'Doz hatırlatması';

  @override
  String get diagMomentAppointment => 'Yaklaşan randevu';

  @override
  String get diagMomentWeekly => 'Haftalık özet';

  @override
  String get diagMomentMonthly => 'Aylık hikaye';

  @override
  String get diagIngestRecorded => 'Gider olarak kaydedildi';

  @override
  String get diagIngestWaiting => 'Onayını bekliyor';

  @override
  String get diagIngestPromo => 'Para hareketi değil, reklam sayıldı';

  @override
  String get diagIngestOtp => 'Doğrulama kodu veya güvenlik uyarısı';

  @override
  String get diagIngestOrder => 'Sipariş veya teslimat durumu';

  @override
  String get diagIngestPersonal => 'Kişisel mesaj';

  @override
  String get diagIngestNonFinancial => 'Parayla ilgili değil';

  @override
  String get diagIngestUnavailable => 'Beyin yanıt vermedi ve gönderen bilinmiyor';

  @override
  String get diagIngestInfo => 'Bilgi mesajı (bakiye veya uyarı)';

  @override
  String get diagIngestFailedTxn => 'Başarısız veya beklemedeki işlem';

  @override
  String get diagIngestMerged => 'Aynı işlem başka yerden de geldi ve birleştirildi';

  @override
  String get diagIngestServerError => 'Sunucu hatası — tekrar denenecek';

  @override
  String get diagIngestReviewing => 'Ulaştı, hâlâ inceleniyor';

  @override
  String get diagMomentNoChannel => 'Ulaşma yolu yok: Telegram ve uygulama bildirimi yok';

  @override
  String get diagMomentSkipped => 'Ertelendi veya bırakıldı (sessiz saatler veya günlük sınır)';

  @override
  String get diagMomentSent => 'Teslim edildi';

  @override
  String get diagMomentPending => 'Zamanını bekliyor';

  @override
  String diagPushOn(int count) {
    return 'Bu telefon kayıtlı ($count)';
  }

  @override
  String diagIngestKind(String kind) {
    return '$kind olarak sınıflandırıldı';
  }

  @override
  String get introTagline => 'Huzurlu bir ev için akıllı özen';

  @override
  String get introPantryTitle => 'Kilerin';

  @override
  String get introPantryBody => 'Mutfağındaki ve evindeki her şeyi takip et';

  @override
  String get introFamilyTitle => 'Tüm aile';

  @override
  String get introFamilyBody => 'Bütçeyi ve ev işlerini ailenle paylaş';

  @override
  String get introAssistantTitle => 'Akıllı bir asistan';

  @override
  String get introAssistantBody => 'Neye ihtiyacın olduğunu gören ve senden öğrenen yapay zeka';

  @override
  String get introBudgetTitle => 'Daha akıllı bir bütçe';

  @override
  String get introBudgetBody => 'Paranın nereye gittiğini gör ve daha çok biriktir';

  @override
  String get introNext => 'İleri';

  @override
  String get introStart => 'Zad ile başla';

  @override
  String get introSkip => 'Atla';

  @override
  String get introSignUp => 'Hesabın yok mu? Oluştur';

  @override
  String get introLogoLabel => 'Zad logosu';

  @override
  String get appointmentGuardTitle => 'Kaydetmeden önce:';

  @override
  String get appointmentGuardAsk => 'Böyle mi kaydedelim, yoksa saati değiştirelim mi?';

  @override
  String get appointmentGuardKeep => 'Yine de kaydet';

  @override
  String get appointmentMemberLabel => 'Aile üyesi (isteğe bağlı)';

  @override
  String get qtyLeftLittle => 'Az kaldı';

  @override
  String get qtyLeftHalf => 'Yaklaşık yarısı kaldı';

  @override
  String get qtyLeftMost => 'Çoğu duruyor';

  @override
  String get scanLineToPharmacy => 'Eczaneye';

  @override
  String get scanPantryWithMedicines => 'Elindekiler artar, alışveriş listesindekiler düşer, ilaçlar da eczaneye gider.';

  @override
  String scanBankQuestion(String amount, String merchant) {
    return 'Banka $merchant için $amount tutarını zaten kaydetti. Bu fiş aynı ödeme mi?';
  }

  @override
  String get scanBankSame => 'Aynı ödeme (ikinci kez düşülmez)';

  @override
  String get scanBankCash => 'Nakit ödedim';

  @override
  String get scanModeDeductStock => 'Düş + kilere ekle';

  @override
  String get scanModeStockOnly => 'Yalnızca kiler (önceden düşüldü)';

  @override
  String get scanModeDeductOnly => 'Yalnızca düş';

  @override
  String get scanModePrompt => 'Nakit ödeyip daha önce düştün mü? Seç:';

  @override
  String get scanDeductOnlyDone => 'Gider kaydedildi, kiler değişmedi';

  @override
  String get scanBankOther => 'Başka bir şey (ikisini de kaydet)';

  @override
  String get scanBankCashHint => 'O banka kaydı nakit çekim sayılır ve bu fiş nakdinden düşülür.';

  @override
  String scanDeductQuestion(String amount) {
    return '$amount bakiyeden düşülüp fiş kaydedilsin mi, yoksa hiçbir şey düşülmeden yalnızca ürünler kilere/kayda mı eklensin?';
  }

  @override
  String get scanDeductYes => 'Stok + gider';

  @override
  String get scanDeductLinesOnly => 'Yalnızca stok';

  @override
  String get dealsTabNearby => 'Yakındaki dükkanlar';

  @override
  String get dealsFailedTitle => 'Fırsatlar yüklenemedi';

  @override
  String get dealsFailedBody => 'Bağlantını kontrol et ve tekrar denemek için aşağı çek.';

  @override
  String get dealsCodesHeader => 'İndirim kodları';

  @override
  String get dealsStoresHeader => 'Mağaza fırsatları';

  @override
  String get dealsFootnote => 'Fırsatlar kaynaklarından tarihleriyle gelir — bir fırsat bitmiş olabilir. Amazon düğmesi ülkenin mağazasında arama açar ve Zad bundan küçük bir komisyon kazanır.';

  @override
  String get dealsOnAmazon => 'Amazon\'da';

  @override
  String dealsCopied(String code) {
    return '$code kopyalandı';
  }

  @override
  String dealsCodeTitle(String store, String off) {
    return '$store — $off indirim';
  }

  @override
  String dealsPercent(String n) {
    return '%$n';
  }

  @override
  String dealsPrice(String store, String price, String currency) {
    return '$store · $price $currency';
  }

  @override
  String dealsWasPrice(String price) {
    return '$price yerine';
  }

  @override
  String dealsMinOrder(String amount) {
    return '$amount ve üzeri siparişlerde';
  }

  @override
  String dealsUntil(String date) {
    return '$date tarihine kadar';
  }

  @override
  String get dealsSourceVideo => 'Mağazanın videosu';

  @override
  String get dealsSourcePost => 'Mağazanın paylaşımı';

  @override
  String get dealsSourcePage => 'Mağazanın sayfası';

  @override
  String get dealsSourceFlyer => 'Mağazanın broşürü';

  @override
  String get dealsSourceReceipts => 'Yakınındaki evlerin fişleri';

  @override
  String get dealsSourcePartner => 'Ortak bağlantısı';

  @override
  String get dealsSourceOther => 'Kaynak';

  @override
  String get homeDealsTitle => 'Bitenlerin için fırsatlar';

  @override
  String get recipesWeekGroup => 'Bu haftanın planı';

  @override
  String get recipesWeekAction => 'Haftalık plan';

  @override
  String get recipesAddToPantry => 'Kilere ekle';

  @override
  String recipesWeekDay(int day) {
    return '$day. gün';
  }

  @override
  String get recipesChefSecret => 'Şefin sırrı';

  @override
  String get recipesOnDeal => 'Şu anda indirimde';

  @override
  String recipesFromCreator(String handle) {
    return '@$handle adlı kişinin videosundan';
  }

  @override
  String get recipesTrendingGroup => 'Şu an gündemde';

  @override
  String chefWorldState(int total, int ready) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total tarif',
      one: '1 tarif',
    );
    return '$_temp0 · $ready tanesi tam';
  }

  @override
  String get chefStateEmpty => 'Kiler boş — yiyecek ekle, öneride bulunayım';

  @override
  String get chefStateReady => 'Kilerinden bir yemek önermeye hazır';

  @override
  String get chefStateThinking => 'Kilerinden bir yemek düşünülüyor…';

  @override
  String get chefError => 'Şef Zad\'a ulaşamadım. Birazdan tekrar dene.';

  @override
  String get chefStale => 'Son önerilerden bu yana kilerin değişti — istersen yenilerini iste.';

  @override
  String get chefReadyTitle => 'Şef Zad hazır';

  @override
  String get chefReadyBody => '\"Kilerimden tarifler\"e dokun; Şef Zad elindekilerden ne pişirebileceğini ve yalnızca azıcık eksiği olanları söylesin.';

  @override
  String get chefEmptyTitle => 'Kiler boş';

  @override
  String get chefEmptyBody => 'Elindekileri kilere ekle, Şef Zad onlardan yemek önersin.';

  @override
  String get chefAskCta => 'Kilerimden tarifler';

  @override
  String get chefAsking => 'Şef Zad düşünüyor…';

  @override
  String get chefAskAgain => 'Yeni öneriler';

  @override
  String get chefGroupPantry => 'Kilerinden';

  @override
  String get chefGroupMore => 'Diğer yemekler';

  @override
  String get chefComplete => 'Tam';

  @override
  String chefMissingCount(int count) {
    return '$count eksik';
  }

  @override
  String chefMinutes(int count) {
    return '$count dk';
  }

  @override
  String get chefHaveHeading => 'Elinde var';

  @override
  String get chefMissingHeading => 'Eksik';

  @override
  String get chefMethodHeading => 'Yapılışı';

  @override
  String get chefStepByStep => 'Tam tarif, adım adım';

  @override
  String chefAddMissing(int count) {
    return 'Eksikleri alışveriş listesine ekle ($count)';
  }

  @override
  String chefPhotoCredit(String photographer) {
    return 'Fotoğraf: $photographer, Pexels';
  }

  @override
  String get chefAddedOne => 'Alışveriş listesine 1 ürün eklendi.';

  @override
  String chefAddedMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Alışveriş listesine $count ürün eklendi.',
      one: 'Alışveriş listesine $count ürün eklendi.',
    );
    return '$_temp0';
  }

  @override
  String get chefNothingToAdd => 'Eksiklerin hepsi zaten listede ya da kilerde.';

  @override
  String get chefRatePrompt => 'Beğendin mi? Şef Zad hatırlar.';

  @override
  String get chefLike => 'Beğendim';

  @override
  String get chefDislike => 'Bana göre değil';

  @override
  String get chefDetailIngredients => 'Malzemeler';

  @override
  String get chefDetailSteps => 'Yapılışı';

  @override
  String get chefDetailAddToShopping => 'Eksikleri listeye ekle';

  @override
  String get chefDetailClose => 'Kapat';

  @override
  String get chefDetailRetry => 'Tekrar dene';

  @override
  String get chefDetailLoading => 'Şef Zad tarifi hazırlıyor…';

  @override
  String get chefDetailEmpty => 'Şef Zad bu tarifi göndermedi — tekrar dene';

  @override
  String get chefDetailSlow => 'Şef Zad yanıt vermekte gecikiyor — tekrar dene';

  @override
  String get chefDetailFailed => 'Üzgünüm, tarif yüklenirken bir sorun oluştu';

  @override
  String get homeDealsSeeAll => 'Tüm fırsatlar';

  @override
  String get homeDealsSearching => 'Mağazalarında fırsat aranıyor — bulduklarımızı görmek için dokun';

  @override
  String get sheinShop => 'SHEIN\'den al';

  @override
  String get sheinDisclosure => 'Bu bağlantılardan yapılan alışverişlerden Zad, sana ek maliyet olmadan SHEIN\'den komisyon kazanır.';

  @override
  String get homeNearbyTitle => 'Yakınındaki dükkanlar';

  @override
  String get homeNearbySeeAll => 'Mekanlarım';

  @override
  String get homeNearbyFind => 'Yakınındaki marketleri ve eczaneleri gör — konumunu ayarlamak için dokun';

  @override
  String get homeDealsOrderOnAmazon => 'Amazon\'dan sipariş et — hızlı teslimat';

  @override
  String get amazonAssociatesDisclosure => 'Amazon Associate olarak Zad, uygun alışverişlerden gelir elde eder — sana ek bir maliyeti yoktur.';

  @override
  String get homeDealsWhyNeed => 'Sende bitti';

  @override
  String get homeDealsWhyFavorite => 'Senin mağazan';

  @override
  String get homeDealsWhyFire => 'Büyük indirim';

  @override
  String get homeDealsWhyWant => 'Sormuştun';

  @override
  String get homeDealsWhySeason => 'Sezondan önce';

  @override
  String get homeDealsWhyTop => 'En yüksek indirim';

  @override
  String homeDealsCode(String code) {
    return 'Kod: $code';
  }

  @override
  String get bankTestLifeEvent => 'Bir randevu veya etkinlik';

  @override
  String get outOfAttemptsTitle => 'Hakkın kalmadı';

  @override
  String get lowAttemptsTitle => 'Hakkın bitmek üzere';

  @override
  String get outOfAttemptsBody => '5 mesaj için bir reklam izle ya da abone ol.';

  @override
  String get outOfAttemptsPlans => 'Planlara bak';

  @override
  String get patternTitle => 'Alışveriş düzenin';

  @override
  String get patternMenuSubtitle => 'Mağazaların, ne zaman alışveriş yaptığın ve her ürünün döngüsü';

  @override
  String get patternLearningTitle => 'Hâlâ öğreniyor';

  @override
  String get patternLearningMessage => 'Zad düzenini her gece fişlerinden ve harcamalarından çıkarır. Bir fiş tara ya da bir alışveriş kaydet, yarın tekrar bak.';

  @override
  String get patternReadFailed => 'Düzenin şu anda okunamadı. Tekrar denemek için aşağı çek.';

  @override
  String get patternWeekly => 'Haftalık ortalama harcaman';

  @override
  String get patternStores => 'Mağazaların';

  @override
  String patternStoreLine(String visits, String share) {
    return '$visits ziyaret · mağaza harcamanın %$share kadarı';
  }

  @override
  String get patternWhen => 'Ne zaman alışveriş yapıyorsun';

  @override
  String patternWhenLine(String day, String part) {
    return 'Genellikle $day günü, $part';
  }

  @override
  String patternEvery(String days) {
    return 'Yaklaşık $days günde bir alışveriş';
  }

  @override
  String get patternWhenUnknown => 'Ne zaman alışveriş yaptığını bilmem için en az 4 alışveriş gerekiyor';

  @override
  String get patternPartMorning => 'sabah';

  @override
  String get patternPartNoon => 'öğlen';

  @override
  String get patternPartEvening => 'akşam';

  @override
  String get patternPartNight => 'gece';

  @override
  String get patternItems => 'Her ürünün döngüsü';

  @override
  String get patternItemsHint => 'Ne sıklıkla aldığını Zad\'a söylemek için bir ürüne dokun';

  @override
  String patternItemEvery(String days) {
    return '$days günde bir';
  }

  @override
  String get patternSourceCustomer => 'Sen belirledin';

  @override
  String get patternSourceLearned => 'Alışverişlerinden';

  @override
  String get patternSourceEstimate => 'İlk tahmin';

  @override
  String get patternDueNow => 'Alma zamanı';

  @override
  String patternDueIn(String days) {
    return 'Sıradaki alım $days gün sonra';
  }

  @override
  String patternEditTitle(String item) {
    return '$item ürününü ne sıklıkla alıyorsun?';
  }

  @override
  String get patternEditField => 'Gün';

  @override
  String get patternEditInvalid => '1 ile 365 arasında bir sayı gir';

  @override
  String get patternEditSave => 'Kaydet';

  @override
  String get patternEditReset => 'Zad karar versin';

  @override
  String get patternEditNotInPantry => 'Bu ürün şu anda kilerinde değil';

  @override
  String patternEditSaved(String item) {
    return 'Kaydedildi — Zad $item için buna göre plan yapacak';
  }

  @override
  String get homeBankOffBanner => 'Banka mesajlarını okumanın açılması gerekiyor. Bakiyen ve harcamaların kendiliğinden güncellensin diye tekrar açmak için buraya dokun.';

  @override
  String get homeBankStalledHint => 'Zaten açıksa: açılan ekranda kapatıp tekrar aç.';

  @override
  String get homeLocationOffBanner => 'Konumun kapalı. Zad market fırsatlarını ve yakındaki dükkanları eşleştirip işini düzgün yapabilsin diye aç.';

  @override
  String get homeLocationLater => 'Şimdi değil';

  @override
  String get channelCardTitle => 'Zad\'ın sana ulaşma yolu yok';

  @override
  String get channelCardBody => 'Bildirimler kapalı ve Telegram bağlı değil; ilaç saatleri, faturalar ve bütçe uyarıları sana ulaşmaz. İkisinden biri yeterli.';

  @override
  String get channelCardNotifications => 'Bildirimleri aç';

  @override
  String get channelCardTelegram => 'Telegram\'ı bağla';

  @override
  String get briefWhy => 'Neden?';

  @override
  String briefWhyDose(String name, String time) {
    return '$name programından: $time dozu, henüz bir şey kaydedilmedi.';
  }

  @override
  String briefWhyMissed(String count) {
    return 'Bugün saati geçmiş ve kaydı olmayan doz sayısı: $count.';
  }

  @override
  String get briefWhyOverspent => 'Bu dönemin kullanılabilir parası sıfırın altında: açılış bakiyesinden harcananlar ve sabit yükümlülükler çıkınca.';

  @override
  String briefWhyRenewal(String name) {
    return '«$name» aboneliklerinde ve bu onun sıradaki yenilemesi.';
  }

  @override
  String briefWhyShortage(String name, String left, String threshold) {
    return '$name: $left kaldı; bu, az sayıldığı seviye ($threshold).';
  }

  @override
  String briefWhyRunningOut(String name, String left, String perDay) {
    return '$name: $left kaldı ve günde yaklaşık $perDay kullanıyorsun.';
  }

  @override
  String briefWhyRunningOutApprox(String name, String left, String perDay) {
    return '$name: $left kaldı; tüketimin hâlâ ölçülüyor — günde yaklaşık $perDay, yani bu bir tahmin.';
  }

  @override
  String get briefWhyFamily => 'Aile sohbetinde biri bunun gerektiğini söyledi; Zad sohbeti incelerken fark etti.';

  @override
  String briefMedicineLow(String name, String days) {
    return '$name $days gün içinde bitiyor';
  }

  @override
  String get briefMedicineLowDetail => 'Bitmeden yeni bir kutu al';

  @override
  String briefBudgetDanger(String daily, String days) {
    return 'Bütçe riskte: $days gün boyunca günde $daily kaldı';
  }

  @override
  String get briefBudgetDangerDetail => 'Para bölümünü aç — hâlâ toparlamak için zaman var';

  @override
  String briefSeasonRamadan(String days) {
    return 'Ramazan\'a $days gün';
  }

  @override
  String briefSeasonHijjah(String days) {
    return 'Zilhicce\'nin ilk on gününe $days gün';
  }

  @override
  String get briefSeasonDetail => 'Fiyatlar artmadan temel ihtiyaçları al';

  @override
  String briefWhyMedicineLow(String name, String days) {
    return '$name: kalan hap ÷ günlük doz = $days gün.';
  }

  @override
  String briefWhyBudgetDanger(String available, String days, String daily) {
    return '$days güne $available kullanılabilir = günde $daily; şu ana kadarki harcaman yetmeyeceğini gösteriyor.';
  }

  @override
  String get briefWhySeason => 'Ülkenin saatine göre Ümmü\'l-Kura takviminden — sezondan önce fiyatlar yükselir.';

  @override
  String get accountRestoreTitle => 'Hesabın silinmek üzere';

  @override
  String accountRestoreBody(int days) {
    return 'Hesabının silinmesini istedin. Hesap ve tüm verileri $days gün içinde silinecek. Geri yüklensin mi?';
  }

  @override
  String get accountRestoreLeave => 'Çıkış yap';

  @override
  String get accountRestoreYes => 'Hesabımı geri yükle';

  @override
  String get accountRestoreFailed => 'Hesap şu anda geri yüklenemedi. Uygulamayı yeniden açıp tekrar dene.';

  @override
  String get settingsCompanionSection => 'Yol arkadaşın';

  @override
  String get settingsFoodPatternTitle => 'Evinin yemek tablosu';

  @override
  String get settingsFoodPatternBody => 'Zad ayda en fazla bir kez, kayıtlı alışverişlerden evinin beslenmesini anlatır ve eklemeler önerir. Bu bir alışveriş tanımıdır, tıbbi tavsiye değildir.';

  @override
  String get commuteTitle => 'Ne zaman çıkıp döndüğümü öğren';

  @override
  String get commuteBody => 'İsteğe bağlı. Yalnızca saatler; yer veya rota yok.';

  @override
  String get commuteConsentTitle => 'Zad günlük saatlerini öğrensin mi?';

  @override
  String get commuteConsentBody => 'Zad, evden çıkışlarından ve eve dönüşlerinden genellikle ne zaman çıkıp döndüğünü bulur; böylece hatırlatmaları gününe uydurup sana doğru zamanda ulaşabilir.\n\nBu hesap telefonunda yapılır. Sunucuya yalnızca saatlerin ve hafta günlerinin özeti gider: koordinat, iş yeri veya rota gitmez. Ailenden hiç kimse görmez. Kapatırsan telefondan ve sunucudan silinir.';

  @override
  String get commuteConsentAgree => 'Kabul ediyorum';

  @override
  String get commuteConsentDecline => 'Şimdi değil';

  @override
  String get settingsPetCallsTitle => 'Zado\'nun seslenmeleri';

  @override
  String get settingsPetCallsBody => 'Zado acıkınca ya da susayınca Telegram\'dan ve bildirimle sana yazar. Bunu kapatmak günaydın mesajını veya fırsatları durdurmaz.';

  @override
  String get settingsFourthWallTitle => 'Zado\'nun gevezeliği';

  @override
  String get settingsFourthWallBody => 'Zado bazen dokunuşlarına ya da yokluğuna yorum yapar. Kapatırsan sessiz kalır; diğer her şey eskisi gibi çalışır.';

  @override
  String get homeWidgetSubs => 'Abonelikler';

  @override
  String get homeWidgetSubsEmpty => 'Bir tane ekle';

  @override
  String get homeWidgetSubsToday => 'Bugün';

  @override
  String get homeWidgetSubsTomorrow => 'Yarın';

  @override
  String homeWidgetSubsInDays(Object days) {
    return '$days gün sonra';
  }

  @override
  String get homeWidgetPantry => 'Kiler';

  @override
  String homeWidgetPantryShort(Object count) {
    return '$count ürün az';
  }

  @override
  String get homeWidgetPantryFine => 'Her şey yolunda';

  @override
  String homeWidgetPantryCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün',
      one: '$count ürün',
    );
    return '$_temp0';
  }

  @override
  String get homeWidgetPantryEmpty => 'Ürün ekle';

  @override
  String get homeWidgetPharmacy => 'Eczane';

  @override
  String get homeWidgetPharmacyNone => 'Doz kalmadı';

  @override
  String homeWidgetPharmacyActive(Object count) {
    return '$count ilaç';
  }

  @override
  String get homeWidgetPharmacyEmpty => 'Bir tane ekle';

  @override
  String get homeWidgetShortages => 'Alınacaklar';

  @override
  String homeWidgetShortagesCount(int count) {
    return '$count alınacak';
  }

  @override
  String get homeWidgetShortagesEmpty => 'Eksik yok';

  @override
  String get placesOffersTitle => 'Mekanlarım ve fırsatlar';

  @override
  String get placesTabMine => 'Mekanlarım';

  @override
  String get placesOutingsTurnOn => 'Çıkışlarımı kaydetmeye başla';

  @override
  String placesOutingsWaiting(int minMinutes, int maxHours) {
    return 'Açık. Bir sonraki gidiş dönüşün burada görünecek. Evden $minMinutes dakika ile $maxHours saat arasında uzak kalırsan çıkış kaydedilir.';
  }

  @override
  String get familyHeaderTitle => 'Ailem';

  @override
  String get chefFullRecipe => 'Tam tarif ve şefin sırları';

  @override
  String get chefSecrets => 'Şefin sırları';

  @override
  String get chefSourceLink => 'Tarifi kaynağında gör';

  @override
  String chefSourceHandle(Object handle) {
    return '@$handle sayfasında gör';
  }

  @override
  String get chefAsk => 'Bu yemeği şefe sor';

  @override
  String chefAskPrefill(Object name) {
    return 'Şef, $name hakkında: ';
  }

  @override
  String familyTitleOf(Object name) {
    return '$name ailesi';
  }

  @override
  String familyMembersCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count üye',
      one: '1 üye',
    );
    return '$_temp0';
  }

  @override
  String get familyActionInvite => 'Davet et';

  @override
  String get familyActionShare => 'Paylaş';

  @override
  String get familyActionSos => 'SOS';

  @override
  String get familyChatTools => 'Sohbet araçları';

  @override
  String get familyChatQuickReplies => 'Hızlı yanıtlar';

  @override
  String get familyChatRequest => 'Para isteği';

  @override
  String get familyChatPoll => 'Anket';

  @override
  String get familyChatTask => 'Yeni görev';

  @override
  String get familyChatGrocery => 'Market isteği';

  @override
  String get familyChatSos => 'Acil çağrı';

  @override
  String get pulseTitle => 'Paranın nabzı';

  @override
  String pulseLastDays(num days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Son $days gün',
    );
    return '$_temp0';
  }

  @override
  String pulseLess(Object pct) {
    return 'Önceki döneme göre %$pct daha az';
  }

  @override
  String pulseMore(Object pct) {
    return 'Önceki döneme göre %$pct daha fazla';
  }

  @override
  String get pulseDaily => 'Günlük ortalama';

  @override
  String get pulsePeak => 'En yüksek gün';

  @override
  String get pulseTop => 'En büyük kategori';

  @override
  String pulseAskPrompt(Object category) {
    return '$category harcamamı analiz et';
  }

  @override
  String get profileLanguageSubtitle => 'Arapça, İngilizce veya Türkçe';

  @override
  String get profileCompanionTitle => 'Zad yol arkadaşı';

  @override
  String get profileCompanionSubtitle => 'Zado, kıyafetler, oyunlar ve seviye';

  @override
  String get profilePremiumTitle => 'Zad Premium';

  @override
  String get profilePremiumSubtitle => 'Planın, avantajların ve bakiyen';

  @override
  String get tourOpen => 'Zad turu';

  @override
  String get tourVideo => 'Zad videosu';

  @override
  String get tourVideoBody => 'Bir dakika, Arapça: Zad evin için ne yapar';

  @override
  String get tourVideoFailed => 'Video bu telefonda oynatılamadı';

  @override
  String get profileTourSubtitle => 'Uygulamanın her bölümünde hızlı bir gezinti';

  @override
  String get tourNext => 'İleri';

  @override
  String get tourSkip => 'Atla';

  @override
  String get tourDone => 'Başlayalım';

  @override
  String tourStepOf(Object step, Object total) {
    return '$step/$total';
  }

  @override
  String get tourWelcomeTitle => 'Zad\'a hoş geldin';

  @override
  String get tourWelcomeBody => 'Yarım dakikada her şeyin yerini öğreneceksin.';

  @override
  String get tourHomeTitle => 'Bugün';

  @override
  String get tourHomeBody => 'Kullanılabilir paran ve bugün en önemli olan.';

  @override
  String get tourSceneTitle => 'Yaşayan evin';

  @override
  String get tourSceneBody => 'Girmek için bir odaya dokun: mutfak, eczane, kiler. Zado burada yaşıyor, onu besle ve ilgilen.';

  @override
  String get tourMoneyTitle => 'Para';

  @override
  String get tourMoneyBody => 'Bütçen, harcamaların ve aylık yükümlülüklerin tek yerde.';

  @override
  String get tourMicTitle => 'Zad ile konuş';

  @override
  String get tourMicBody => '\"Kahveye 50 kaydet\" de ya da bir şey sor, Zad yanıtlasın.';

  @override
  String get tourCameraTitle => 'Fiş tara';

  @override
  String get tourCameraBody => 'Bir fişin fotoğrafını çek; Zad harcamayı kaydedip kileri doldursun.';

  @override
  String get tourHouseTitle => 'Ev';

  @override
  String get tourHouseBody => 'Kiler, alışveriş listesi, eczane ve şefin tarifleri.';

  @override
  String get tourMoreTitle => 'Daha fazla';

  @override
  String get tourMoreBody => 'Zad\'ın beyni, hesabın ve tüm özellikler.';

  @override
  String get tourFamilyTitle => 'Aile';

  @override
  String get tourFamilyBody => 'Aile üyeleri, ortak harcamalar ve görevler tek yerde.';

  @override
  String get tourBellTitle => 'Bildirimler';

  @override
  String get tourBellBody => 'Zad\'ın tüm uyarıları ve hatırlatmaları tek yerde.';

  @override
  String get shoppingBasketEmpty => 'Sepet boş — ihtiyacın olanı ekle';

  @override
  String get rewardVoiceOne => 'bir sesli soru';

  @override
  String rewardVoiceMany(String n) {
    return '$n sesli soru';
  }

  @override
  String get rewardImageOne => 'bir görsel';

  @override
  String rewardImageMany(String n) {
    return '$n görsel';
  }

  @override
  String get messagesOne => '1 mesaj';

  @override
  String get messagesTwo => '2 mesaj';

  @override
  String messagesFew(String n) {
    return '$n mesaj';
  }

  @override
  String messagesMany(String n) {
    return '$n mesaj';
  }

  @override
  String get quotaKindMessages => 'Mesajlar';

  @override
  String get quotaKindVoice => 'Sesli sorular';

  @override
  String get quotaKindImages => 'Görseller';

  @override
  String quotaOfTotal(String left, String total) {
    return '$left/$total';
  }

  @override
  String get quotaScanFromImages => 'Görsel hakkından 1 görsel';

  @override
  String get tickerLoading => 'Fiyatlar alınıyor...';

  @override
  String get tickerError => 'Canlı fiyatlar şu anda alınamadı — tekrar dene';

  @override
  String get tickerEmpty => 'Ülken için henüz canlı fiyat yok — yenilemek için dokun';

  @override
  String get tickerRefresh => 'Fiyatları yenile';

  @override
  String get tickerContribute => 'Fiyat ekle';

  @override
  String get householdTitle => 'Ev';

  @override
  String get householdPrices => 'Fiyatlar';

  @override
  String get householdFamily => 'Aile';

  @override
  String get householdPantry => 'Kiler';

  @override
  String get householdShopping => 'Alışveriş';

  @override
  String get householdPharmacy => 'Eczane';

  @override
  String get householdRecipes => 'Tarifler';

  @override
  String get notifTitle => 'Bildirimler';

  @override
  String notifUnread(int count) {
    return '$count okunmamış';
  }

  @override
  String get notifReadAloud => 'Bildirimleri sesli oku';

  @override
  String get notifEmptyTitle => 'Şu anda bildirim yok.';

  @override
  String get notifEmptyBody => 'Bir şey ilgini gerektirir gerektirmez haber veririz';

  @override
  String get notifBankSection => 'Seni bekleyen banka işlemleri';

  @override
  String get notifInsightsSection => 'Zad\'ın içgörüleri';

  @override
  String get notifBrainSection => 'Zad\'ın beyninden uyarılar';

  @override
  String get notifAppSection => 'Uygulama bildirimleri';

  @override
  String get notifNotImportant => 'Önemli değil';

  @override
  String get notifWrongNumber => 'Rakam yanlış';

  @override
  String get notifAlreadyKnew => 'Zaten biliyordum';

  @override
  String notifOnAmazon(String name) {
    return 'Amazon\'da $name';
  }

  @override
  String get notifBell => 'Bildirimler';

  @override
  String notifBellUnread(int count) {
    return 'Bildirimler — $count okunmamış';
  }

  @override
  String get shopNoReach => 'Zad\'a şu anda ulaşılamadı. Tekrar dene.';

  @override
  String get shopAddHint => 'Ne alman gerekiyor?';

  @override
  String get shopAddTooltip => 'Ekle';

  @override
  String get shopAddProduct => 'Listeye ürün ekle';

  @override
  String get shopSmartFill => 'Akıllı doldurma';

  @override
  String get shopWhatsApp => 'WhatsApp';

  @override
  String get shopPriorityHigh => 'Acil';

  @override
  String get shopPriorityMedium => 'Orta';

  @override
  String get shopPriorityLow => 'Düşük';

  @override
  String get shopEmptyTitle => 'Şu anda eksik yok';

  @override
  String get shopEmptyBody => 'İhtiyacın olanı alışveriş listesine ekle, resmiyle burada görünsün';

  @override
  String get shopFilterEmptyTitle => 'Bu öncelikte bir şey yok';

  @override
  String get shopFilterEmptyBody => 'Başka bir öncelik dene.';

  @override
  String get shopBought => 'Alındı';

  @override
  String get shopBasketTitle => 'Zad\'ın akıllı sepeti';

  @override
  String shopBasketPartial(int priced, int lines) {
    String _temp0 = intl.Intl.pluralLogic(
      lines,
      locale: localeName,
      other: '$lines ürünün $priced tanesi için tahmin — kalanı «Akıllı doldurma» tahmin eder',
      one: '$lines ürünün $priced tanesi için tahmin — kalanı «Akıllı doldurma» tahmin eder',
    );
    return '$_temp0';
  }

  @override
  String get shopBudgetLeftUnknown => 'Kalan bütçe: —';

  @override
  String shopBudgetLeft(String amount) {
    return 'Kalan bütçe: $amount';
  }

  @override
  String shopBudgetPct(int pct) {
    return 'Bütçenin %$pct kadarı';
  }

  @override
  String get shopOverBudget => 'Bu liste kalan bütçeni aşıyor!';

  @override
  String get shopCanWait => 'Bekleyebilir';

  @override
  String shopAddedBy(String name) {
    return 'Ekleyen: $name';
  }

  @override
  String get shopMayNeed => 'Bunlara da ihtiyacın olabilir';

  @override
  String get shopAddToList => 'Listeye ekle';

  @override
  String shopStockLow(String qty) {
    return 'Evde yalnızca $qty var';
  }

  @override
  String shopStockEnough(String qty) {
    return 'Evde $qty var — eksik değil';
  }

  @override
  String shopRunsOutIn(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days gün içinde bitiyor',
      one: '1 gün içinde bitiyor',
    );
    return '$_temp0';
  }

  @override
  String shopAllergyBadge(String allergen) {
    return 'Alerji uyarısı: $allergen';
  }

  @override
  String shopAllergySemantics(String allergen, String item) {
    return 'Alerji uyarısı: $item içinde $allergen';
  }

  @override
  String shopBoughtItem(String name) {
    return '$name alındı';
  }

  @override
  String shopRemoveGroupTitle(String name) {
    return '$name listeden kaldırılsın mı?';
  }

  @override
  String shopRemoveGroupBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count satır birlikte kaldırılacak.',
      one: '1 satır kaldırılacak.',
    );
    return '$_temp0';
  }

  @override
  String get shopRemoveThem => 'Kaldır';

  @override
  String shopGroupKinds(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name · $count çeşit',
      one: '$name · 1 çeşit',
    );
    return '$_temp0';
  }

  @override
  String get shopHideKinds => 'Çeşitleri gizle';

  @override
  String get shopShowKinds => 'Çeşitleri göster';

  @override
  String get shopFieldName => 'Ürün adı';

  @override
  String get shopFieldQty => 'Miktar';

  @override
  String get shopFieldPrice => 'Tahmini fiyat';

  @override
  String get shopFieldStore => 'Mağaza (isteğe bağlı)';

  @override
  String get pantryEmptyTitle => 'Kilerin boş';

  @override
  String get pantryEmptyBody => 'Evinin kilerini düzenlemek için ürün eklemeye başla';

  @override
  String get pantryScan => 'Tara';

  @override
  String get pantrySearchEmptyTitle => 'Sonuç yok';

  @override
  String get pantrySearchEmptyBody => 'Başka bir kelime dene';

  @override
  String get pantryAllOutTitle => 'Biten her şey alışveriş listende';

  @override
  String get pantryAllOutBody => 'Aldığında orada işaretle, buraya geri gelsin';

  @override
  String get pantryScanTooltip => 'Kileri tara';

  @override
  String get pantryAddManual => 'Elle ekle';

  @override
  String pantryLowBanner(int count) {
    return 'Azalıyor ($count)';
  }

  @override
  String get pantryUnspecified => ' (belirtilmemiş)';

  @override
  String get pantryToShopping => 'Alışverişe ekle';

  @override
  String get pantryExpiringSoon => 'Tarihi yaklaşıyor';

  @override
  String get pantrySuggestRecipe => 'Tarif öner';

  @override
  String get pantryExpired => 'Tarihi geçmiş';

  @override
  String pantryRunsOutIn(int days) {
    return '$days gün içinde biter';
  }

  @override
  String get pantryShouldBeOut => 'Bitmiş olmalı';

  @override
  String pantryDaysLeft(String days) {
    return '$days gün kaldı';
  }

  @override
  String get pantryLow => 'Az';

  @override
  String get pantryExpiredShort => 'Tarihi geçti';

  @override
  String pantryDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days gün',
      one: '1 gün',
    );
    return '$_temp0';
  }

  @override
  String get pantryUseOne => 'Bir tane kullan';

  @override
  String get pantryAddOne => 'Bir tane ekle';

  @override
  String get pantryEditItem => 'Ürünü düzenle';

  @override
  String get pantryOut => 'Bitti';

  @override
  String pantryKinds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count çeşit',
      one: '1 çeşit',
    );
    return '$_temp0';
  }

  @override
  String get pantryShowKinds => 'Çeşitleri göster';

  @override
  String get pantryUsedOne => 'Bir tane kullanıldı';

  @override
  String get pantryIncreaseOne => 'Bir tane ekle';

  @override
  String pantryQty(String qty) {
    return 'Miktar: $qty';
  }

  @override
  String get pantryAdded => 'Eklendi';

  @override
  String get pantryAddTitle => 'Yeni ürün ekle';

  @override
  String get pantryClose => 'Kapat';

  @override
  String get pantryNameHint => 'ör. süt';

  @override
  String get pantryUnit => 'Birim';

  @override
  String get pantryCategory => 'Bölüm';

  @override
  String get pantryExpiryField => 'Son kullanma tarihi (isteğe bağlı)';

  @override
  String get necessityEssential => 'Zorunlu';

  @override
  String get necessityImportant => 'Önemli';

  @override
  String get necessityLuxury => 'Keyfi';

  @override
  String get necessityAuto => 'Otomatik';

  @override
  String get pantryNecessityHelp => 'Otomatikte Zad karar verir. Keyfi ürün eksik sayılmaz.';

  @override
  String get pantryExpiryPick => 'Tarih seç';

  @override
  String pantryExpiryEstimate(String date) {
    return 'Tahmini: $date';
  }

  @override
  String get pantryExpiryEstimateNote => 'Bırakırsan bu tahmini kaydederim; gerçek tarihi biliyorsan değiştir';

  @override
  String get pantryExpiryIn3Days => '3 gün';

  @override
  String get pantryExpiryInWeek => 'Bir hafta';

  @override
  String get pantryExpiryInMonth => 'Bir ay';

  @override
  String get pantryExpiryClear => 'Tarihi temizle';

  @override
  String get notifNoneNew => 'Yeni bildirim yok';

  @override
  String get pantryFinish => 'Tükendi';

  @override
  String pantryFinishedSnack(String name) {
    return '$name tükendi';
  }

  @override
  String get pantryUndo => 'Geri al';

  @override
  String get pantryDeleteItem => 'Ürünü sil';

  @override
  String get pantryStarterTitle => 'Evinin temel ürünlerini tek dokunuşla ekle';

  @override
  String get pantryStarterBody => 'Şu an elinde olanları işaretle; Zad takip eder ve bitmeden haber verir.';

  @override
  String pantryStarterAdd(int count) {
    return '$count ürün ekle';
  }

  @override
  String get pantryStarterReceipt => 'Ya da bir fişin fotoğrafını çek';

  @override
  String get introTitle => 'Bana kendinden bahset';

  @override
  String get introLead => 'Seninle doğru konuşabilmem ve önemsediklerini gözetebilmem için beş soru ve bir isteğe bağlı soru.';

  @override
  String get introNameQuestion => 'Sana nasıl sesleneyim?';

  @override
  String get introNameHint => 'Adın veya takma adın';

  @override
  String get introGenderQuestion => 'Sana nasıl hitap edeyim?';

  @override
  String get introGenderMale => 'Erkek';

  @override
  String get introGenderFemale => 'Kadın';

  @override
  String get introRoleQuestion => 'Evde kimsin?';

  @override
  String get introRoleFather => 'Baba';

  @override
  String get introRoleMother => 'Anne';

  @override
  String get introRoleHusband => 'Koca';

  @override
  String get introRoleWife => 'Karı';

  @override
  String get introRoleSon => 'Oğul';

  @override
  String get introRoleDaughter => 'Kız çocuk';

  @override
  String get introRoleSingle => 'Yalnız yaşıyorum';

  @override
  String get introRoleStudent => 'Öğrenci';

  @override
  String get introRoleGrandparent => 'Büyükanne/büyükbaba';

  @override
  String get introRoleOther => 'Başka bir şey';

  @override
  String get introCaresQuestion => 'Kime bakıyorsun?';

  @override
  String get introCaresHint => 'Uyanların hepsini seç.';

  @override
  String get introCaresChildren => 'Çocuklarım';

  @override
  String get introCaresParents => 'Anne babam';

  @override
  String get introCaresSpouse => 'Eşim';

  @override
  String get introCaresSiblings => 'Kardeşlerim';

  @override
  String get introCaresGrandparents => 'Büyükanne ve büyükbabam';

  @override
  String get introCaresNobody => 'Kimse — yalnızca kendim';

  @override
  String get introHouseholdQuestion => 'Evde kaç kişi yaşıyor?';

  @override
  String get introHouseholdHint => 'Sen dahil. Evin tüketimini hesaplayabileyim diye.';

  @override
  String get introHouseholdMany => '7 veya daha fazla';

  @override
  String get introTraitsQuestion => 'Evini ne tanımlar?';

  @override
  String get introTraitsHint => 'İsteğe bağlı. Uyanı seç ya da atla.';

  @override
  String get introTraitNewlywed => 'Yeni evli';

  @override
  String get introTraitStudentAbroad => 'Yurt dışında okuyorum';

  @override
  String get introTraitSingleParent => 'Tek ebeveyn';

  @override
  String get introTraitAlone => 'Evde yalnızım';

  @override
  String get introPayDayQuestion => 'Maaşını ayın hangi günü alıyorsun?';

  @override
  String get introPayDayHint => 'İsteğe bağlı — ayını maaş gününden başlatayım diye.';

  @override
  String get introPayDayNone => 'Değişiyor / söylemek istemiyorum';

  @override
  String introPayDay(int day) {
    return '$day. gün';
  }

  @override
  String get introSave => 'Haydi';

  @override
  String get introSaveFailed => 'Kaydedemedim — bağlantını kontrol edip tekrar dene.';

  @override
  String get firstStepsTitle => 'İlk adımlar';

  @override
  String get firstStepsLead => 'İki dakikada üç adım; Zad bugün seninle çalışmaya başlar.';

  @override
  String get firstStepsSpendTitle => 'İlk giderini kaydet';

  @override
  String get firstStepsSpendBody => 'Bugün harcadığın herhangi bir şey — kahve, yol, ekmek. Zad ayını buradan anlamaya başlar.';

  @override
  String get firstStepsSpendDone => 'Kaydedildi ✓';

  @override
  String get firstStepsSpendAction => 'Gider kaydet';

  @override
  String get firstStepsAlertsTitle => 'Bildirimleri aç';

  @override
  String get firstStepsAlertsBody => 'Bütçe azalınca haber vereyim, ilaç ve faturaları zamanında hatırlatayım diye.';

  @override
  String get firstStepsAlertsDone => 'Açık ✓';

  @override
  String get firstStepsAlertsAction => 'Aç';

  @override
  String get firstStepsTelegramTitle => 'Telegram botunu bağla';

  @override
  String get firstStepsTelegramBody => 'O olmadan hatırlatmalar ve «gününü kapat» sorusu uygulama dışında sana ulaşmaz.';

  @override
  String get firstStepsGo => 'Zad\'a geç';

  @override
  String get firstStepsLater => 'Sonra bitir — Zad\'ı aç';

  @override
  String get petLinesHungry => 'Karnım gurulduyor… beni besler misin?\nÇok acıktım, azıcık bir şey\nYemek kokusu mu? Yok, bu benim açlığım';

  @override
  String get petLinesThirsty => 'Susadım… biraz su?\nAğzım kurudu, su ver\nBir bardak su, her şey tamam';

  @override
  String get petLinesSleepy => 'Uykum var… iyi geceler\nHaaaayy, yarın devam edelim mi?\nGözlerim kendiliğinden kapanıyor…';

  @override
  String petLinesSad(String name) {
    return 'Seni özledim… yemeğimi ve suyumu da unuttun\n$name biraz üzgün… gel yanında otur';
  }

  @override
  String get petLinesHappy => 'Seninle mutluyum\nBeni hatırladığın için teşekkürler\nSen en iyi arkadaşsın';

  @override
  String get petFirstMicHint => '“50 gider ekle” demeyi dene\nBuraya dokun ve benimle konuş';

  @override
  String get petLinesIdleLogged => 'Günün nasıl?\nİhtiyacın olursa buradayım\nBugün kayıt yaptın — aferin';

  @override
  String get petLinesIdleNotLogged => 'Bugünkü harcamanı kaydettin mi?\nTek bir gider, seninle gurur duyayım';

  @override
  String get petLinesFed => 'Mmm, harika!\nTeşekkürler\nHayatımın en güzel yemeği';

  @override
  String get petLinesFull => 'Doydum\nDaha fazla yiyemem';

  @override
  String get petLinesWatered => 'Oh, ferahladım!\nÇok daha iyi';

  @override
  String get petLinesNotThirsty => 'Şimdi su istemiyorum\nYeterince içtim';

  @override
  String get petLinesPetted => 'Hihi, gıdıklanıyorum\nDaha! Daha!\nSeni seviyorum';

  @override
  String get cookDone => 'Pişirdim';

  @override
  String get cookSheetTitle => 'Kullandıklarını kilerden düş';

  @override
  String get cookSheetHint => 'Bunlar benim tahminim — daha çok ya da az kullandıysan değiştir.';

  @override
  String cookConfirm(int count) {
    return '$count ürünü düş';
  }

  @override
  String get cookNothing => 'Bu tarifin malzemelerinden hiçbiri kilerinde yok.';

  @override
  String cookDoneSnack(int count) {
    return 'Kilerden $count ürün düşüldü';
  }

  @override
  String get cookLess => 'Azalt';

  @override
  String get cookMore => 'Artır';

  @override
  String get profileRegionTitle => 'Bölgen';

  @override
  String get profileRegionHijazi => 'Hicaz';

  @override
  String get profileRegionNajdi => 'Necd';

  @override
  String get profileRegionEast => 'Doğu';

  @override
  String get profileRegionSouth => 'Güney';

  @override
  String get profileRegionGeneral => 'Genel';

  @override
  String get pantryCatAll => 'Tümü';

  @override
  String get pantryCatGrocery => 'Bakkaliye';

  @override
  String get pantryCatVegetables => 'Sebze';

  @override
  String get pantryCatFruit => 'Meyve';

  @override
  String get pantryCatMeat => 'Et';

  @override
  String get pantryCatDairy => 'Süt ürünleri';

  @override
  String get pantryCatDrinks => 'İçecekler';

  @override
  String get pantryCatCare => 'Kişisel bakım';

  @override
  String get pantryCatOther => 'Diğer';

  @override
  String get pantryUnitPiece => 'Adet';

  @override
  String get pantryUnitKilo => 'kg';

  @override
  String get pantryUnitGram => 'g';

  @override
  String get pantryUnitLitre => 'Litre';

  @override
  String get pantryUnitCan => 'Kutu';

  @override
  String get pantryUnitBag => 'Poşet';

  @override
  String get pantryUnitBottle => 'Şişe';

  @override
  String get pantryUnitCrate => 'Kasa';

  @override
  String get shopShareHeader => 'Zad alışveriş listesi:';

  @override
  String shopShareTotal(String total, String currency) {
    return 'Toplam: $total $currency';
  }

  @override
  String shopShareEstimate(int priced, int all) {
    String _temp0 = intl.Intl.pluralLogic(
      all,
      locale: localeName,
      other: '($all ürünün $priced tanesi için tahmin)',
      one: '($all ürünün $priced tanesi için tahmin)',
    );
    return '$_temp0';
  }

  @override
  String get agentToolSetAppSetting => 'Bir ayarı değiştirdi';

  @override
  String get agentToolDeleteMemory => 'Bir notu unuttu';

  @override
  String get agentToolRestoreDeleted => 'Silinen bir şeyi geri getirdi';

  @override
  String get agentToolMarkSubscriptionPaid => 'Bir abonelik ödedi';

  @override
  String get agentToolAddShortages => 'Eksikleri listeye ekledi';

  @override
  String get agentToolSnoozeDose => 'Bir dozu erteledi';

  @override
  String get agentToolReportPrice => 'Fiyat bildirdi';

  @override
  String get agentToolClearPlaceVisits => 'Ziyaret edilen yerleri temizledi';

  @override
  String get agentToolRateRecipe => 'Bir tarifi puanladı';

  @override
  String get agentToolDismissInsight => 'Bir içgörüyü kapattı';

  @override
  String get rewardsCardTitle => 'Zad ödülleri';

  @override
  String get rewardsCardBody => 'Ek mesaj için reklam izle ya da abone olup reklamları geç.';

  @override
  String get rewardsSubscribe => 'Zad Premium\'a geç';

  @override
  String get rewardsTelegram => 'Telegram\'da Zad botu';

  @override
  String get profileTelegramSubtitle => 'Hatırlatmalar sana ulaşsın diye hesabını bağla';

  @override
  String get profileExportTitle => 'Verilerimi dışa aktar';

  @override
  String get profileExportSubtitle => 'Zad\'ın senin hakkında bildiği her şeyin bir kopyası';

  @override
  String get profileExportFailed => 'Dosya hazırlanamadı, tekrar dene';

  @override
  String get profileExportSubject => 'Zad\'daki verilerim';

  @override
  String get homeCareRenewsToday => 'Bugün yenileniyor';

  @override
  String get homeCareRenewsTomorrow => 'Yarın yenileniyor';

  @override
  String homeCareRenewsInDays(Object days) {
    return '$days gün sonra yenileniyor';
  }

  @override
  String homeCareDoseAt(Object time) {
    return 'Doz saati $time';
  }

  @override
  String get homeCareDoseNow => 'Doz zamanı geldi';

  @override
  String get introSayPantry => 'Bu buzdolabı benim!';

  @override
  String get introSayFamily => 'Tüm ev tek elde';

  @override
  String get introSayAssistant => 'Senden her gün öğreniyorum';

  @override
  String get introSayBudget => 'Ve birlikte biriktiriyoruz';

  @override
  String get authZadoWatching => 'Zado yazdıklarını izliyor… şifre hariç.';

  @override
  String get authZadoNotLooking => 'Bakmıyorum, söz';

  @override
  String authZadoHello(String name) {
    return 'Merhaba $name!';
  }

  @override
  String get consentTitle => 'Başlamadan önce anlaşmamız';

  @override
  String consentVersionLine(String terms, String updated) {
    return 'Koşullar $terms ve Gizlilik Politikası 4.0 · $updated';
  }

  @override
  String get consentPoint1Lead => 'Yalnızca senin girdiklerini saklarız.';

  @override
  String get consentPoint1Body => 'Hesabın, paran, kilerin, ilaçların, randevuların ve aile sohbetin; Zad bunlarda sana yardım edebilsin diye.';

  @override
  String get consentPoint2Lead => 'Her izin senin elinde.';

  @override
  String get consentPoint2Body => 'Banka bildirimleri, konum, kamera ve mikrofon: her biri o özelliği kullandığında istenir ve istediğin an kapatabilirsin.';

  @override
  String get consentPoint3Lead => 'Verilerini asla satmayız.';

  @override
  String get consentPoint3Body => 'Banka şifrelerini, kart numaralarını veya tek kullanımlık kodları da asla okumayız.';

  @override
  String get consentPointAiLead => 'Gönderdiklerin dışarıdaki yapay zeka sağlayıcılarına gider.';

  @override
  String get consentPointAiBody => 'Seni anlayıp yanıtlamak için yazdıkların veya söylediklerin, banka mesajların ve fişlerin işlenmek üzere üçüncü taraf yapay zeka sağlayıcılarına (Google ve Groq gibi) gönderilir; başka hiçbir amaçla değil.';

  @override
  String get consentPoint4Lead => 'Yapay zeka yardım eder ama yanılabilir.';

  @override
  String get consentPoint4Body => 'Herhangi bir karardan önce rakamları kontrol et; Zad bir banka veya finans danışmanı değildir.';

  @override
  String get consentPoint5Lead => 'Ücretsiz planda Google';

  @override
  String get consentPoint5Body => ' reklamları vardır. Çocuk hesaplarında hiç reklam yoktur.';

  @override
  String get consentPoint6Lead => 'Verilerin senindir.';

  @override
  String get consentPoint6Body => 'İstediğin zaman dışa aktar ya da hesabını sil; silme 14 gün sonra tamamlanır, bu sürede geri dönebilirsin.';

  @override
  String get consentPoint7Lead => 'Zad 18 yaş ve üzeri yetişkinler içindir.';

  @override
  String get consentPoint7Body => 'Çocuklar, velilerinin ailesine üye olarak katılır.';

  @override
  String get consentLegalToggle => 'Tam hukuki metin (İngilizce)';

  @override
  String get consentPrivacyLink => 'Gizlilik Politikası';

  @override
  String get consentTermsLink => 'Kullanım Koşulları';

  @override
  String get consentTermsVersion => '2.2';

  @override
  String get consentTermsUpdated => 'Kasım 2026';

  @override
  String get worldLabelBrain => 'Zad\'ın beyni';

  @override
  String get worldLabelChef => 'Şef Zad';

  @override
  String get worldLabelInv => 'Kiler';

  @override
  String get worldLabelShop => 'Alışveriş';

  @override
  String get worldLabelTx => 'İşlemler';

  @override
  String get worldLabelBudget => 'Para';

  @override
  String get worldLabelStmt => 'Ekstre';

  @override
  String get worldLabelSubs => 'Yükümlülükler';

  @override
  String get worldLabelPh => 'Eczane';

  @override
  String get worldLabelAppt => 'Randevular';

  @override
  String get worldLabelMaint => 'Bakım';

  @override
  String get worldLabelDocs => 'Belgeler';

  @override
  String get worldLabelPlaces => 'Mekanlarım';

  @override
  String get worldLabelComp => 'Zad\'ın yol arkadaşı';

  @override
  String get worldLabelChat => 'Sohbet';

  @override
  String get worldLabelNotif => 'Bildirimler';

  @override
  String get worldLabelProfile => 'Hesabım';

  @override
  String get worldLabelPrem => 'Zad planları';

  @override
  String get worldLabelTas => 'Tesbih bahçesi';

  @override
  String get worldLabelGames => 'Zado\'nun oyunları';

  @override
  String get worldLabelPrices => 'Günün fiyatları';

  @override
  String get worldLabelOffers => 'Fırsatlarım';

  @override
  String get worldLabelAch => 'Başarımlar';

  @override
  String get worldLinksTitle => 'Bağlı olduğu yerler';

  @override
  String get worldLinksHint => 'Burada olanlar şunları etkiler:';

  @override
  String get worldBack => 'Geri';

  @override
  String pantryWorldEyebrow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün',
      one: '1 ürün',
      zero: 'Henüz ürün yok',
    );
    return '$_temp0';
  }

  @override
  String pantryWorldState(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count şey bitiyor',
      one: '1 şey bitiyor',
      zero: 'Bitmek üzere bir şey yok',
    );
    return '$_temp0';
  }

  @override
  String pantryLegendLow(int count) {
    return '$count tanesi bitiyor';
  }

  @override
  String pantryLegendExpiring(int count) {
    return '$count tanesinin tarihi yaklaşıyor';
  }

  @override
  String pantryLegendOk(int count) {
    return '$count tanesi iyi';
  }

  @override
  String get brainWorldState => 'Bağlı ve öğreniyor';

  @override
  String brainWorldEyebrow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count öğe bağlı',
      one: '1 öğe bağlı',
      zero: 'Henüz bağlantı yok',
    );
    return '$_temp0';
  }

  @override
  String get brainFilterAll => 'Tümü';

  @override
  String get brainFilterLabel => 'Alan filtreleri';

  @override
  String get brainNetworkEmptyTitle => 'Zad seni hâlâ tanıyor';

  @override
  String get brainNetworkEmptyMessage => 'Harcamalarını kaydet ya da kiler ürünleri ve ilaç ekle, bu ağ büyüsün.';

  @override
  String get brainCardStaffTitle => 'Zad\'ın ekibi';

  @override
  String get brainCardStaffBody => 'Sabah turunda fark ettikleri';

  @override
  String get brainCardMemoryTitle => 'Zad benim hakkımda ne biliyor';

  @override
  String get brainCardMemoryBody => 'Düzelt ya da unutsun';

  @override
  String get brainCardGraphTitle => 'Zad\'ın ağı';

  @override
  String get brainCardGraphBody => 'Zad\'ın bildiği kişiler, yerler ve şeyler ile aralarındaki bağlar — Obsidian\'a aktar';

  @override
  String get brainCardMapTitle => 'Zad\'ın haritası';

  @override
  String get brainCardMapBody => 'Bütçen ve evin nasıl bağlanıyor';

  @override
  String get brainCardLogTitle => 'Zad senin için ne yaptı';

  @override
  String get brainCardLogBody => 'Kaydettiği ve değiştirdiği her şey; geri alınır';

  @override
  String get brainCardHealthTitle => 'Zad\'ın beyin sağlığı';

  @override
  String get brainCardHealthBody => 'Zad arka planda çalışıyor mu yoksa durdu mu, ve nedeni';

  @override
  String brainTelemetryLinks(int active, int total) {
    return 'Bağlantılar: $active/$total';
  }

  @override
  String get brainTelemetryDecisions => 'Bugünkü kararlar';

  @override
  String get brainTelemetryGauge => 'Kararlılık';

  @override
  String get brainTelemetryStable => 'Kararlı';

  @override
  String get brainTelemetryAlert => 'Uyarı';

  @override
  String get zadStatusTitle => 'Zad\'ın durumu';

  @override
  String get zadStatusAllGood => 'Zad çalışıyor ve gözlüyor';

  @override
  String get zadStatusNeedsFix => 'Bir şey senden bir adım bekliyor';

  @override
  String zadStatusAllButOne(String what) {
    return 'Şunun dışında her şey çalışıyor: $what';
  }

  @override
  String get zadStatusWorking => 'Çalışıyor';

  @override
  String get zadStatusStopped => 'Açılmalı';

  @override
  String get zadStatusMaybe => 'Durabilir';

  @override
  String get zadStatusBank => 'Banka mesajlarını okuma';

  @override
  String get zadStatusBankOk => 'Zad banka mesajlarını okuyup kaydediyor.';

  @override
  String get zadStatusBankOff => 'Banka mesajlarını okuma kapalı. Bakiyen ve harcamaların kendiliğinden güncellensin diye aç.';

  @override
  String get zadStatusBankStalled => 'Hizmet bir süredir bildirim görmedi. Açıksa: açılan ekranda kapatıp tekrar aç.';

  @override
  String get zadStatusBankSilent => 'Açık ama henüz mesaj gelmedi. Banka mesajı bekliyor ve gelmediyse: kapatıp tekrar aç.';

  @override
  String get zadStatusNotifications => 'Bildirimler';

  @override
  String get zadStatusNotificationsOk => 'Doz, fatura ve bütçe uyarıları sana ulaşıyor.';

  @override
  String get zadStatusNotificationsOff => 'Bildirimler kapalı, doz ve fatura uyarıları sana ulaşmayacak.';

  @override
  String get zadStatusLocation => 'Konum';

  @override
  String get zadStatusLocationOk => 'Konum açık; fırsatlar ve yakındaki dükkanlar bulunduğun yere göre hesaplanıyor.';

  @override
  String get zadStatusLocationServiceOff => 'Telefonda konum kapalı, bu yüzden okumalar gerçekten bulunduğun yerden olmayacak.';

  @override
  String get zadStatusLocationDenied => 'Zad\'ın nerede olduğunu bilmesine izin yok, bu yüzden fırsatlar ve yakındaki dükkanlar çalışmayacak.';

  @override
  String get zadStatusBackground => 'Her zaman konum';

  @override
  String get zadStatusBackgroundOk => 'Sokak uyarıları uygulama kapalıyken bile çalışır.';

  @override
  String get zadStatusBackgroundOff => '\"Her zaman\" izni olmadan sokak uyarıları uygulama kapalıyken çalışmaz.';

  @override
  String get zadStatusBattery => 'Pil tasarrufu';

  @override
  String get zadStatusBatteryOk => 'Telefon Zad\'ı arka planda kısıtlamıyor.';

  @override
  String get zadStatusBatteryWarn => 'Telefon Zad\'ı arka planda durdurabilir. Okuma kesilmesin diye \"Kısıtlanmamış\"ı seç.';

  @override
  String get zadStatusFixOpenSettings => 'Ayarları aç';

  @override
  String get zadStatusFixAllow => 'İzin ver';

  @override
  String get zadStatusFixLocationOn => 'Konumu aç';

  @override
  String get zadStatusFixBattery => 'Kısıtlamaları kaldır';

  @override
  String get zadStatusFixPaste => 'Mesajı buraya paylaş veya yapıştır';

  @override
  String get pasteMessageTitle => 'Banka mesajını yapıştır';

  @override
  String get pasteMessageBody => 'Banka veya fatura mesajını kopyalayıp buraya yapıştır ya da mesajlarından Zad ile paylaş. Zad bir şey kaydetmeden önce sorar.';

  @override
  String get pasteMessageHint => 'Mesajı buraya yapıştır';

  @override
  String get pasteMessageSend => 'Zad\'a gönder';

  @override
  String get pasteMessageSent => 'Zad aldı — bir şey kaydetmeden önce sana soracak';

  @override
  String get pasteMessageFailed => 'Gönderilmedi — tekrar dene';

  @override
  String get rescueBankTitle => 'Banka mesajlarını okumanın açılması gerekiyor';

  @override
  String get rescueBankBody => 'Telefon Zad\'ı arka planda kapattı, yeni ödemeler kaydedilmiyor. Bildirim erişimini tekrar aç ve pil kısıtlamalarını kaldır.';

  @override
  String get rescueLocationTitle => 'Zad için konum kapatıldı';

  @override
  String get rescueLocationBody => 'Konum olmadan mağaza ve bölge uyarıları çalışmaz. Tekrar izin ver.';

  @override
  String get rescueOpenListener => 'Bildirim erişimi';

  @override
  String get rescueBattery => 'Pil kısıtlamaları';

  @override
  String get rescueAutostart => 'Otomatik başlatma';

  @override
  String get gamesHubButton => 'Zado\'nun oyunları';

  @override
  String get gamesHubTitle => 'Zado\'nun oyunları';

  @override
  String get gamesBackTooltip => 'Geri';

  @override
  String get gamesHubIntro => 'Oyna, seriyi koru, tohum kazan';

  @override
  String gamesHubToday(int target, String game) {
    return 'Günün görevi: \"$game\" oyununda $target puan';
  }

  @override
  String gamesHubWeekly(int days, int goal) {
    return 'Haftalık kutu: $goal günlük seride $days gün tamam';
  }

  @override
  String gamesHubStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Arka arkaya $count gün',
      one: '1 gün',
      zero: 'Serine bugün başla',
    );
    return '$_temp0';
  }

  @override
  String gamesHubBest(int score) {
    return 'En iyi: $score';
  }

  @override
  String get gamesHubNotPlayed => 'Henüz oynanmadı';

  @override
  String get gamesHubPlay => 'Oyna';

  @override
  String get gamesHubChallengeDone => 'Günün görevi tamam';

  @override
  String get gameNameBall => 'Topu yakala';

  @override
  String get gameNameRun => 'Zado\'nun Zıplaması';

  @override
  String get gameNameSort => 'Zado Sıralıyor';

  @override
  String get gameNameStar => 'Yıldızları Yakala';

  @override
  String get gameBlurbBall => 'Top sürekli kaçıyor: hızlı yakala ve kombo yap';

  @override
  String get gameBlurbRun => 'Kasaların üstünden atla, tohum topla, tempo hep artıyor';

  @override
  String get gameBlurbSort => 'Aynı tohumları birleştir, her gün yeni bulmaca';

  @override
  String get gameBlurbStar => 'Zado\'yu hareket ettir ve yıldızları düşmeden yakala';

  @override
  String gameBest(int score) {
    return 'En iyi: $score';
  }

  @override
  String get gameNewBest => 'Yeni rekor!';

  @override
  String get gameEndTitle => 'Tur bitti';

  @override
  String gameEndScore(int score) {
    return '$score puan';
  }

  @override
  String gameChallenge(int target) {
    return 'Günün görevi: $target puana ulaş';
  }

  @override
  String gameChallengeProgress(int done, int target) {
    return '$done/$target';
  }

  @override
  String get gameChallengeDone => 'Bugünkü görev tamam, aferin!';

  @override
  String gameSeedsGranted(int count) {
    return '+$count tohum';
  }

  @override
  String gameSeedsLeft(int count) {
    return 'Bugün $count tohum kaldı';
  }

  @override
  String get gameSeedsCapped => 'Günlük tohum sınırına ulaşıldı';

  @override
  String get gameDouble => 'Tohumları ikiye katla';

  @override
  String get gameDoubleHint => 'Kısa bir reklamla';

  @override
  String get gameContinue => 'Buradan devam et';

  @override
  String get gameContinueHint => 'Kısa bir reklamla, her turda bir kez';

  @override
  String get gameAdUnavailable => 'Şu anda reklam yok';

  @override
  String get gameAdDismissed => 'Reklam erken kapatıldı. Tohumları ikiye katlamak için sonuna kadar izle';

  @override
  String get gameAdFailed => 'Reklam yüklenmedi. Birazdan tekrar dene';

  @override
  String get gameAgain => 'Tekrar oyna';

  @override
  String get gameDone => 'Tamam';

  @override
  String get gamePaused => 'Oyun duraklatıldı';

  @override
  String get gameResume => 'Devam et';

  @override
  String gameScoreSemantics(int score) {
    return 'Puan $score';
  }

  @override
  String gameCombo(int n) {
    return 'Kombo ×$n';
  }

  @override
  String gameLevel(int n) {
    return 'Seviye $n';
  }

  @override
  String gameLives(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count can',
      one: '1 can',
      zero: 'Can kalmadı',
    );
    return '$_temp0';
  }

  @override
  String runGameTitle(String name) {
    return '$name Zıplıyor';
  }

  @override
  String runGameHint(String name) {
    return '$name zıplasın diye ekrana dokun';
  }

  @override
  String runGameHit(String name) {
    return '$name çarptı!';
  }

  @override
  String runGameSeedsSemantics(int count) {
    return 'Tohum $count';
  }

  @override
  String get sortGameTitle => 'Zado Sıralıyor';

  @override
  String get sortGameHint => 'Herhangi bir yöne kaydır ya da okları kullan ve aynı tohumları birleştir';

  @override
  String get sortGameDaily => 'Günün bulmacası';

  @override
  String get sortGameStuck => 'Hamle kalmadı';

  @override
  String get sortGameLeft => 'Sol';

  @override
  String get sortGameRight => 'Sağ';

  @override
  String get sortGameUp => 'Yukarı';

  @override
  String get sortGameDown => 'Aşağı';

  @override
  String sortGameTile(int value) {
    return '$value. seviye tohum';
  }

  @override
  String sortGameStage(int stage) {
    return '$stage. aşama';
  }

  @override
  String get starGameTitle => 'Yıldızları Yakala';

  @override
  String starGameHint(String name) {
    return 'Yıldızları yakalamak için $name karakterini sağa sola sürükle';
  }

  @override
  String get starGameOver => 'Yıldızlar kaçtı';

  @override
  String shopWorldEyebrow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count şey eksik',
      one: '1 şey eksik',
      zero: 'Eksik yok',
    );
    return '$_temp0';
  }

  @override
  String shopWorldStores(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dükkandan',
      one: '1 dükkandan',
    );
    return '$_temp0';
  }

  @override
  String get shopWorldAnyStore => 'Herhangi bir dükkandan';

  @override
  String get shopWorldDone => 'Liste boş';

  @override
  String get shopGroupAnyStore => 'Herhangi bir dükkan';

  @override
  String shopPantryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Kilerde $count ürün',
      one: 'Kilerde 1 ürün',
      zero: 'Kiler boş',
    );
    return '$_temp0';
  }

  @override
  String apptWorldToday(String weekday) {
    return 'Bugün $weekday';
  }

  @override
  String apptWorldNext(String title, String when) {
    return '$title $when';
  }

  @override
  String get apptWorldNone => 'Yaklaşan bir şey yok';

  @override
  String get apptNextLabel => 'Sıradaki';

  @override
  String get apptInNow => 'şimdi';

  @override
  String apptInMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dakika sonra',
      one: '1 dakika sonra',
    );
    return '$_temp0';
  }

  @override
  String apptInHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count saat sonra',
      one: '1 saat sonra',
    );
    return '$_temp0';
  }

  @override
  String apptInDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gün sonra',
      one: '1 gün sonra',
    );
    return '$_temp0';
  }

  @override
  String phEyebrowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ilaç',
      one: '1 ilaç',
    );
    return '$_temp0';
  }

  @override
  String get phFamilyEyebrow => 'Aile eczanesi';

  @override
  String phMemberState(String name) {
    return '$name programı';
  }

  @override
  String get phNoDosesToday => 'Bugün doz yok';

  @override
  String phDoseDueNow(String name) {
    return '$name için doz zamanı';
  }

  @override
  String phNextDose(String when) {
    return 'Sıradaki doz $when';
  }

  @override
  String phDoseMissedLine(String name) {
    return '$name dozunu kaçırdın';
  }

  @override
  String get phDosesDone => 'Bugünün dozları tamam';

  @override
  String get phPeriodMorning => 'sabah';

  @override
  String get phPeriodNoon => 'öğlen';

  @override
  String get phPeriodAfternoon => 'öğleden sonra';

  @override
  String get phPeriodNight => 'gece';

  @override
  String phClockWords(String hour, String minutes, String period) {
    return '$period $hour$minutes';
  }

  @override
  String get phDoseTaken => 'Alındı';

  @override
  String get phDoseDue => 'Şimdi alınmalı';

  @override
  String get phDoseMissed => 'Kaçırıldı';

  @override
  String get phDoseUpcoming => 'Yaklaşıyor';

  @override
  String get phDoseSnoozed => 'Ertelendi';

  @override
  String get phDosePassed => 'Saati geçti';

  @override
  String get phSnooze => 'Sonra';

  @override
  String get phTake => 'Al';

  @override
  String get phTakeFor => 'Alındı işaretle';

  @override
  String phForPerson(String name) {
    return '$name için';
  }

  @override
  String get phCourseDone => 'Kür bitti';

  @override
  String phExpiredAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gün önce tarihi geçti',
      one: '1 gün önce tarihi geçti',
    );
    return '$_temp0';
  }

  @override
  String phExpiresIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gün içinde tarihi doluyor',
      one: '1 gün içinde tarihi doluyor',
    );
    return '$_temp0';
  }

  @override
  String phRemaining(int count, String unit) {
    return '$count $unit kaldı';
  }

  @override
  String phSupplyDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gün yeter',
      one: '1 gün yeter',
      zero: 'Bir günden az yeter',
    );
    return '$_temp0';
  }

  @override
  String get phDelete => 'Sil';

  @override
  String get phBadDoseTime => 'Bir doz saati anlaşılmıyor — düzelt';

  @override
  String get phNoSchedule => 'Saat yok — hatırlatmayacağım';

  @override
  String get phSetTimes => 'Doz saatlerini ayarla';

  @override
  String get phConfirmQtyBadge => 'Miktar onay bekliyor';

  @override
  String get phTakeDose => 'Doz al';

  @override
  String get phRefill => 'Yeniden al';

  @override
  String get phToShopping => 'Alışverişe ekle';

  @override
  String get phHowMuchLeft => 'Kalan miktarı güncelle';

  @override
  String phAddedToShopping(String name) {
    return '$name alışveriş listesine eklendi';
  }

  @override
  String get phDosesToday => 'Bugünün dozları';

  @override
  String get phNoDosesLeft => 'Bugün için doz kalmadı.';

  @override
  String get phNoTimesYet => 'Henüz hiçbir ilacın saati yok — aşağıdan birine saat belirle, hatırlatayım.';

  @override
  String get phLoadFailed => 'İlaçlar yüklenemedi';

  @override
  String get phEmptyTitle => 'Henüz ilaç yok';

  @override
  String get phPullRetry => 'Tekrar denemek için aşağı çek.';

  @override
  String get phEmptyGuide => 'Düğmeyle ekle, kutusunu fotoğrafla ya da Zad\'a \"Sabah akşam birer tablet Concor kullanıyorum\" de; saatleriyle kaydetsin.';

  @override
  String get phMedicines => 'İlaçlar';

  @override
  String phTimesTitle(String name) {
    return '$name saatleri';
  }

  @override
  String get phTimesHint => 'Her saatte hatırlatırım ve dozu tek dokunuşla kaydedebilirsin.';

  @override
  String get phSaveTimes => 'Saatleri kaydet';

  @override
  String get phAdherence => 'Doz uyumu';

  @override
  String get phAdherenceWaiting => 'İlk dozu bekliyor';

  @override
  String get phCountTotal => 'İlaçlar';

  @override
  String get phCountExpiring => 'Tarihi yaklaşan';

  @override
  String get phCountLow => 'Stoku az';

  @override
  String phExpiredBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tarihi geçmiş ilaç — güvenle imha et',
      one: '1 tarihi geçmiş ilaç — güvenle imha et',
    );
    return '$_temp0';
  }

  @override
  String get phExpiringHeading => 'Tarihi yaklaşıyor — güvenle imha et';

  @override
  String get phCostSpending => 'Bu ayki sağlık harcaması';

  @override
  String get phCostBoxes => 'İlaç kutusu fiyatları';

  @override
  String get phTabMe => 'Ben';

  @override
  String get phTabMember => 'Üye';

  @override
  String get phMemberFallback => 'üye';

  @override
  String phHeadNote(String name) {
    return 'Aile reisisin — $name programını görür, düzenler ve yardım ettiysen bir dozu işaretlersin';
  }

  @override
  String phReadOnlyNote(String name) {
    return '$name programı yalnızca takip içindir — aile reisi düzenler';
  }

  @override
  String phAddFor(String name) {
    return '$name için ilaç';
  }

  @override
  String phMemberLoadFailed(String name) {
    return '$name ilaçları yüklenemedi';
  }

  @override
  String get phMemberEmptyTitle => 'Henüz görebileceğin ilaç yok';

  @override
  String get phMemberEmptyGuide => 'Herkesin ilaçları onay verince burada görünür — Ailem bölümündeki sayfasından takip isteği gönder';

  @override
  String phMemberDoses(String name) {
    return '$name bugünkü dozları';
  }

  @override
  String get phEdit => 'Düzenle';

  @override
  String phEditTitle(String name) {
    return '$name ilacını düzenle';
  }

  @override
  String get phPhoto => 'İlaç fotoğrafı';

  @override
  String get phAdd => 'Ekle';

  @override
  String get phScanUnclear => 'Kutu net okunamadı — daha iyi bir açıyla dene';

  @override
  String get phScanOk => 'İlaç bilgileri okundu';

  @override
  String get phScanReading => 'İlaç kutusu yapay zeka ile okunuyor...';

  @override
  String get phScanBtn => 'Kutuyu kamerayla tara';

  @override
  String get phAddTitle => 'İlaç ekle';

  @override
  String get phReviewTitle => 'İlacı gözden geçir';

  @override
  String get phReadFromBox => 'Kutudan okundu — kaydetmeden önce yanlışları düzelt.';

  @override
  String get phFieldName => 'İlaç adı';

  @override
  String get phCareTitle => 'Hatırlatmalar kime gitsin?';

  @override
  String get phCareHint => 'Doz ve kaçırılan doz hatırlatmaları o kişiye gider ve ilacın kimin olduğunu söyler. Seçim yapmazsan sende kalır.';

  @override
  String phCareFor(String person) {
    return '$person ilaçları';
  }

  @override
  String get phCarePending => 'Onay bekleniyor — o zamana kadar hatırlatmalar sende';

  @override
  String get phCareAccepted => 'Kabul edildi — hatırlatmalar oraya gidiyor';

  @override
  String get phCareDeclined => 'Reddedildi — hatırlatmalar sende kalıyor';

  @override
  String phCareRequest(String owner, String person) {
    return '$owner, $person ilaçlarının hatırlatmalarıyla ilgilenmeni istedi';
  }

  @override
  String phCareMine(String person) {
    return '$person ilaçlarının hatırlatmalarıyla sen ilgileniyorsun';
  }

  @override
  String get phCareOwner => 'Aile reisi';

  @override
  String get phCareAccept => 'Kabul et';

  @override
  String get phCareReject => 'Yapamam';

  @override
  String get phCareStop => 'İlgilenmeyi bırak';

  @override
  String get phCareFailed => 'Kaydedilmedi — bağlantını kontrol edip tekrar dene';

  @override
  String get phFieldForWhom => 'Kimin için? (seninse boş bırak)';

  @override
  String get phHintPeople => 'Anne, Baba, Yusuf…';

  @override
  String get phFieldDosageNote => 'Kullanım notu (ör. yemekten sonra)';

  @override
  String get phFieldTimesOptional => 'Doz saatleri (isteğe bağlı)';

  @override
  String get phTimesNone => 'Saat yoksa hatırlatma yok — saatleri kendin seç.';

  @override
  String get phFieldAmount => 'Tutar';

  @override
  String phFieldAmountCur(String currency) {
    return 'Tutar ($currency)';
  }

  @override
  String get phMoreDetails => 'Daha fazla ayrıntı (isteğe bağlı)';

  @override
  String get phSave => 'Kaydet';

  @override
  String get phCancel => 'Vazgeç';

  @override
  String get phConfirm => 'Onayla';

  @override
  String get phPickTime => 'Doz saati seç';

  @override
  String get phAddTime => 'Saat ekle';

  @override
  String get phPickExpiry => 'Son kullanma tarihi — seçmek için dokun';

  @override
  String get phFieldQty => 'Kalan miktar';

  @override
  String get phFieldUnit => 'Birim';

  @override
  String get phFieldDailyCount => 'Günlük doz sayısı';

  @override
  String phFieldPerDose(String unit) {
    return 'Her dozda kaç $unit?';
  }

  @override
  String get phPresetMorning => 'Sabah';

  @override
  String get phPresetNoon => 'Öğlen';

  @override
  String get phPresetEvening => 'Akşam';

  @override
  String get phPresetBed => 'Yatmadan önce';

  @override
  String get phFieldIngredient => 'Etken madde';

  @override
  String get phFieldDosageFreq => 'Dozaj (ör. 8 saatte bir tablet)';

  @override
  String get phChronic => 'Kronik ilaç / aylık tekrarlayan reçete';

  @override
  String get phForFamilyMember => 'Hangi aile üyesi için';

  @override
  String get phNone => 'Yok';

  @override
  String phDeleteBody(String name) {
    return '\"$name\" eczaneden silinsin mi?';
  }

  @override
  String phQtyCurrent(String name, int count, String unit) {
    return '$name — kayıtlı miktar: $count $unit';
  }

  @override
  String get phPerDoseHelp => 'Bu olmadan stokun kaç gün yeteceğini hesaplayamam';

  @override
  String phRefillTitle(String name) {
    return '$name yeniden al';
  }

  @override
  String phAddedQty(String unit) {
    return 'Eklenen miktar ($unit)';
  }

  @override
  String get phPrice => 'Fiyat';

  @override
  String get phExpiryDate => 'Son kullanma tarihi';

  @override
  String get phAlarmHint => 'Doz hatırlatmaları zamanında çalsın diye Ayarlar\'dan \"Kesin alarmlar\"ı aç';

  @override
  String get phErrNotHead => 'Aile üyesinin ilaçlarını yalnızca aile reisi düzenleyebilir.';

  @override
  String get phErrOffline => 'Şu anda internet yok — hiçbir şey kaydedilmedi. Gelince tekrar dene.';

  @override
  String get phErrNotFound => 'O ilaç artık yok — sayfayı yenile.';

  @override
  String get phErrDuplicate => 'Bu üyenin zaten aynı adda bir ilacı var.';

  @override
  String get phErrRejected => 'Sunucu kaydetmeyi reddetti. Tekrar dene.';

  @override
  String get tasEyebrow => '33\'te bir çiçek · 99\'da bir ağacın yeni aşaması';

  @override
  String tasStateLine(int count, int flowers) {
    return '$count tesbih · $flowers çiçek';
  }

  @override
  String get tasStateEmpty => 'İlk tesbihini çek, çiçekler açsın';

  @override
  String get tasTabMine => 'Bahçem';

  @override
  String get tasTabFamily => 'Aile ağaçları';

  @override
  String get tasTabChallenges => 'Meydan okumalar';

  @override
  String get tasStage1 => 'Tohum';

  @override
  String get tasStage2 => 'Filiz';

  @override
  String get tasStage3 => 'Fidan';

  @override
  String get tasStage4 => 'Ağaç';

  @override
  String get tasStage5 => 'Meyve veren ağaç';

  @override
  String get tasStatLevel => 'Aşama';

  @override
  String tasStatLevelValue(int level) {
    return '$level/5';
  }

  @override
  String get tasStatTotal => 'Toplam';

  @override
  String get tasStatStreak => 'Seri';

  @override
  String get tasStatFlowers => 'Çiçekler';

  @override
  String get tasStatSession => 'Bu oturum';

  @override
  String tasNext(int score, int next) {
    return 'Sonraki aşama için $score / $next';
  }

  @override
  String get tasComplete => 'Tamamlandı!';

  @override
  String tasStreakDays(int days) {
    return 'Arka arkaya $days gün';
  }

  @override
  String get tasTapLabel => 'Say';

  @override
  String get tasReset => 'Sıfırla';

  @override
  String get tasCycle => 'Tur';

  @override
  String get tasLevelUp => 'Ağacın büyüdü!';

  @override
  String get tasBloom => 'Yeni bir çiçek açtı!';

  @override
  String tasSeedsGranted(int seeds) {
    return '+$seeds tohum';
  }

  @override
  String tasMyTrees(int count) {
    return 'Ağaçlarım ($count)';
  }

  @override
  String get tasNewTree => 'Yeni ağaç';

  @override
  String get tasNoTreeTitle => 'Henüz ağaç yok';

  @override
  String get tasNoTreeMsg => 'İlk ağacını dik ve saymaya başla.';

  @override
  String get tasTreeNameLabel => 'Ağacın adı';

  @override
  String get tasRenameTitle => 'Ağaca ad ver';

  @override
  String get tasNewTreeHint => 'Bahçene yeni bir ağaç ekle!';

  @override
  String get tasTreeNameExample => 'ör. elma ağacı';

  @override
  String get tasCancel => 'Vazgeç';

  @override
  String get tasSave => 'Kaydet';

  @override
  String get tasAdd => 'Ekle';

  @override
  String get tasLeaderboard => 'Sıralama';

  @override
  String get tasShare => 'Sıralamayı paylaş';

  @override
  String get tasNoTreesTitle => 'Henüz ağaç yok';

  @override
  String get tasNoTreesMsg => 'Aileden biri saymaya başlar başlamaz ağacı burada görünür.';

  @override
  String tasMemberTrees(int trees, int mature) {
    return '$trees ağaç | $mature meyve veriyor';
  }

  @override
  String get tasUnit => 'tesbih';

  @override
  String get tasChallengesTitle => 'Aile meydan okumaları';

  @override
  String get tasChallengesTagline => 'Aileni saymaya davet et!';

  @override
  String get tasNewChallenge => 'Yeni meydan okuma';

  @override
  String get tasNoChallengesTitle => 'Şu anda meydan okuma yok';

  @override
  String get tasNoChallengesAdmin => 'Ailenin ilk meydan okumasını başlatmak için + düğmesine dokun.';

  @override
  String get tasNoChallengesMember => 'Yöneticiden yeni bir meydan okuma başlatmasını iste!';

  @override
  String get tasOngoing => 'Devam ediyor';

  @override
  String get tasChallengeTitleLabel => 'Meydan okuma başlığı';

  @override
  String get tasChallengeDescLabel => 'Açıklama (isteğe bağlı)';

  @override
  String get tasChallengeTargetLabel => 'Hedef (tesbih sayısı)';

  @override
  String get tasNightSky => 'Gece bahçesi';

  @override
  String get tasDaySky => 'Gündüz bahçesi';

  @override
  String txWorldEyebrow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count işlem',
      one: '1 işlem',
      zero: 'Henüz işlem yok',
    );
    return '$_temp0';
  }

  @override
  String txWorldState(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tanesi kendiliğinden kaydedildi',
      one: '1 tanesi kendiliğinden kaydedildi',
      zero: 'Bugün kendiliğinden bir şey kaydedilmedi',
    );
    return '$_temp0';
  }

  @override
  String get txSourceBank => 'Banka mesajı';

  @override
  String txSourceBankNamed(String bank) {
    return '$bank · mesaj';
  }

  @override
  String get txSourceReceipt => 'Fotoğraflanan fiş';

  @override
  String get txSourceVoice => 'Sen söyledin';

  @override
  String get txSourceStatement => 'Ekstreden';

  @override
  String get txSourcePharmacy => 'Eczaneden yeniden alım';

  @override
  String get txSourceManual => 'Elle yazdın';

  @override
  String budgetWorldUntil(int day) {
    return 'Ayın $day. gününe kadar';
  }

  @override
  String budgetWorldDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gün kaldı',
      one: '1 gün kaldı',
      zero: 'Son gün',
    );
    return '$_temp0';
  }

  @override
  String budgetWorldState(String amount, String perDay) {
    return 'Elinizde $amount · günde $perDay';
  }

  @override
  String budgetWorldAvailable(String amount) {
    return 'Elinizde $amount';
  }

  @override
  String statementWorldStateLess(int pct) {
    return 'Geçen ayın aynı günlerine göre %$pct daha az harcadın';
  }

  @override
  String statementWorldStateMore(int pct) {
    return 'Geçen ayın aynı günlerine göre %$pct daha çok harcadın';
  }

  @override
  String get statementWorldStateSame => 'Harcaman geçen ayla aynı seviyede';

  @override
  String get statementWorldStateNone => 'Paranın nereye gittiğini görmek için bir ekstre içe aktar';

  @override
  String get statementWorldBreakdownTitle => 'Paran nereden geliyor, nereye gidiyor';

  @override
  String get statementWorldIn => 'Gelir';

  @override
  String get statementWorldEmptyTitle => 'Bu ay henüz bir şey yok';

  @override
  String get statementWorldEmptyBody => 'Bir ekstre içe aktar ya da işlem kaydet; gelir ve harcamaların kategorilere göre burada görünsün.';

  @override
  String get statementPickBody => 'Ekstreni seç: banka uygulamandan bir PDF, bir fotoğraf ya da CSV dosyası. Zad kayıtları okur, ekstre bakiyesiyle karşılaştırır ve sen incelemeden hiçbir şey kaydedilmez.';

  @override
  String get statementReading => 'Ekstre okunuyor… uzun olanı bir dakika sürer';

  @override
  String get statementPickButton => 'Ekstre seç';

  @override
  String get statementMapIntro => 'Dosyadaki hangi sütunun ne olduğunu belirt — dosyalar bankadan bankaya değişir';

  @override
  String get statementMapDate => 'Tarih sütunu';

  @override
  String get statementMapTitle => 'Açıklama sütunu';

  @override
  String get statementMapAmount => 'Tutar sütunu';

  @override
  String get statementMapCategory => 'Kategori sütunu (isteğe bağlı)';

  @override
  String get statementMapInvert => 'Tutarın işaretini ters çevir (burada eksi para girişiyse)';

  @override
  String get statementMapContinue => 'İncelemeye devam et';

  @override
  String get statementMapNone => 'Yok';

  @override
  String statementMapColumnN(int n) {
    return '$n. sütun';
  }

  @override
  String statementPreviewCount(int rows, int checked) {
    return '$rows satır — $checked tanesi içe aktarma için seçili';
  }

  @override
  String get statementPreviewEmptyTitle => 'Dosyada işlem bulunamadı';

  @override
  String get statementPreviewEmptyBody => 'Dosya okundu ama içe aktarabileceğim satır yok — CSV ya da okunabilir PDF biçiminde bir ekstre olduğundan emin ol.';

  @override
  String get statementRowUnreadable => 'Bu satırın tarihi veya tutarı okunamadı';

  @override
  String get statementRowBalance => 'Ekstre bakiyesi bu satırla uyuşmuyor — tutarı kontrol et';

  @override
  String get statementCheckBalanced => 'Rakamlar ekstre bakiyesiyle uyuşuyor';

  @override
  String get statementCheckMismatch => 'Bazı rakamlar ekstre bakiyesiyle uyuşmuyor — o satırlar işaretsiz bırakıldı, incele';

  @override
  String get statementCheckUnknown => 'Ekstrede karşılaştıracak bakiye yok — içe aktarmadan önce her satırı incele';

  @override
  String statementDropped(String text, int n) {
    return '$text. $n satır okunamadı.';
  }

  @override
  String placesWorldEyebrow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gezi',
      one: '1 gezi',
      zero: 'Henüz gezi yok',
    );
    return '$_temp0';
  }

  @override
  String placesWorldState(int count, String alerts) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mekan',
      one: '1 mekan',
      zero: 'Mekan yok',
    );
    String _temp1 = intl.Intl.selectLogic(
      alerts,
      {
        'on': 'sokak uyarıları açık',
        'other': 'sokak uyarıları kapalı',
      },
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String docsEyebrowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count belge',
      one: '1 belge',
    );
    return '$_temp0';
  }

  @override
  String get docsStateEmpty => 'Çekmece boş — ilk belgeni ekle';

  @override
  String docsStateNearest(String name, String status) {
    return 'En yakın: $name — $status';
  }

  @override
  String get docsPrivacy => 'Zad yalnızca belgenin türünü ve son geçerlilik tarihini saklar — numara ve fotoğraf yok — ve önceden hatırlatır.';

  @override
  String get docsDueOne => 'Bir belgenin yakında yenilenmesi gerekiyor';

  @override
  String docsDueMany(int count) {
    return '$count belgenin yakında yenilenmesi gerekiyor';
  }

  @override
  String get docsEmptyTitle => 'Henüz belge yok';

  @override
  String get docsEmptyMessage => 'Pasaportunu, kimliğini veya ehliyetini son geçerlilik tarihiyle ekle; Zad yenilemen için zamanında hatırlatsın. Ya da sohbette Zad\'a \"pasaportum 15 Mart 2027\'de bitiyor\" de.';

  @override
  String get docsAdd => 'Belge ekle';

  @override
  String get docsDelete => 'Sil';

  @override
  String docsExpires(String date) {
    return '$date tarihinde bitiyor';
  }

  @override
  String get docsSaveFailedEdit => 'Kaydedilmedi — aynı tür ve adda bir belge olabilir ya da çevrimdışısın.';

  @override
  String get docsSaveFailedAdd => 'Kaydedilmedi — bağlantını kontrol et.';

  @override
  String get docsDeleteFailed => 'Kaldırılmadı — bağlantını kontrol et.';

  @override
  String maintEyebrowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count cihaz',
      one: '1 cihaz',
    );
    return '$_temp0';
  }

  @override
  String get maintStateNone => 'Henüz kayıtlı bir şey yok';

  @override
  String get maintStateNoSchedule => 'Bir bakım aralığı belirle, Zad hatırlatsın';

  @override
  String maintStateNext(String name, String status) {
    return 'Sıradaki: $name — $status';
  }

  @override
  String maintStateOverdue(String name, int days) {
    return '$name $days gün gecikmiş';
  }

  @override
  String maintServiceOverdue(int days) {
    return '$days gün gecikmiş';
  }

  @override
  String maintServiceIn(int days) {
    return 'Bakıma $days gün';
  }

  @override
  String get maintServiceSoon => 'Bakım yaklaşıyor';

  @override
  String get maintWarrantyEnded => 'Garanti bitti';

  @override
  String maintWarrantyIn(int days) {
    return 'Garanti $days gün sonra bitiyor';
  }

  @override
  String get maintStatDevices => 'Cihazlar';

  @override
  String get maintStatSoon => 'Yaklaşan bakım';

  @override
  String get maintStatWarranty => 'Biten garanti';

  @override
  String maintOverdueBanner(int count) {
    return '$count cihazın bakım tarihi geçti';
  }

  @override
  String get maintEmptyTitle => 'Henüz cihaz yok';

  @override
  String get maintEmptyMessage => 'Klimayı, şofbeni veya arabayı ekle; Zad bakım ve garantisini hatırlatsın.';

  @override
  String get maintAdd => 'Cihaz ekle';

  @override
  String get maintServicedToday => 'Bugün bakım yapıldı';

  @override
  String get maintDelete => 'Sil';

  @override
  String get maintTechnicians => 'Güvendiğim ustalar';

  @override
  String get maintTechniciansHint => 'Denediğin bir ustayı ara veya WhatsApp\'tan yaz';

  @override
  String get maintAddFailed => 'Cihaz kaydedilmedi — bağlantını kontrol et.';

  @override
  String get notifMarkAllRead => 'Tümünü okundu say';

  @override
  String get notifAllRead => 'Hepsi okundu';

  @override
  String achWorldState(int done, int total) {
    return '$total başarımdan $done tanesi';
  }

  @override
  String achLevel(int level) {
    return 'Seviye $level';
  }

  @override
  String achLevelPoints(int points, int next) {
    return '$points/$next puan';
  }

  @override
  String get achOnTrack => 'Doğru yoldasın!';

  @override
  String get achContributions => 'Katkılar';

  @override
  String get achStreak => 'Seri';

  @override
  String get achShelf => 'Başarımlar';

  @override
  String get achNext => 'Sıradaki başarım';

  @override
  String get achLocked => 'Kilitli';

  @override
  String get achLoadFailed => 'Başarımlar yüklenemedi';

  @override
  String get achLoadFailedHint => 'Bağlantını kontrol edip tekrar dene';

  @override
  String get achRetry => 'Tekrar dene';

  @override
  String get pricesEyebrow => 'Fiyat panosu';

  @override
  String get pricesWorldNeutral => 'İnsanların bildirdiği piyasa fiyatları';

  @override
  String get pricesWorldFlat => 'Bugün fiyatlar sabit';

  @override
  String pricesWorldUp(String name) {
    return '$name yükseliyor';
  }

  @override
  String pricesWorldDown(String name) {
    return '$name düşüyor';
  }

  @override
  String pricesWorldUpDown(String up, String down) {
    return '$up yükseliyor, $down düşüyor';
  }

  @override
  String get pricesMine => 'Bildirimlerin';

  @override
  String get pricesReportNew => 'Fiyat bildir';

  @override
  String get pricesCheapestTitle => 'Yakınında en ucuz';

  @override
  String get pricesCheapestNote => 'Son 14 günün Zad topluluk bildirimlerinden — resmi fiyat değil';

  @override
  String get pricesCityLabel => 'Şehir veya bölge (isteğe bağlı)';

  @override
  String get pricesSearch => 'Ara';

  @override
  String get pricesFetchFailed => 'Fiyatlar şu anda alınamadı';

  @override
  String get pricesFetchFailedHint => 'Bağlantını kontrol edip tekrar dene';

  @override
  String get pricesRetry => 'Tekrar dene';

  @override
  String get pricesNoReportsTitle => 'Burada henüz bildirim yok';

  @override
  String get pricesNoReportsHint => 'İlk fiyatı sen bildir — komşuların teşekkür edecek';

  @override
  String get pricesFirstReport => 'İlk fiyatı bildir';

  @override
  String pricesRowMeta(String where, int count) {
    return '$where · $count bildirim';
  }

  @override
  String get pricesTrendsTitle => 'Piyasandaki eğilimler';

  @override
  String pricesTrendsNote(int days) {
    return 'Ülkendeki birçok evin son $days günde aldığı veya listelediği şeyler — ad yok, mağaza yok';
  }

  @override
  String get pricesTrendsNoMarket => 'Önce ülkeni seç';

  @override
  String get pricesTrendsNoMarketHint => 'Eğilimler ülke bazında hesaplanır.';

  @override
  String get pricesTrendsEmpty => 'Piyasanda henüz eğilim yok';

  @override
  String pricesTrendsEmptyHint(int homes) {
    return 'Bir ürün, en az $homes farklı ev onu aldığında veya listelediğinde burada görünür — böylece kimse alışverişinden tanınamaz. Taradığın her fiş o günü yaklaştırır.';
  }

  @override
  String get pricesTrendUp => 'Yükseliyor';

  @override
  String get pricesTrendDown => 'Düşüyor';

  @override
  String get pricesTrendFlat => 'Sabit';

  @override
  String get pricesTrendFresh => 'Yeni';

  @override
  String pricesHomes(int n) {
    return '$n ev';
  }

  @override
  String get pricesTopTitle => 'En çok katkı verenler';

  @override
  String get pricesTopNone => 'Henüz katkı yok';

  @override
  String get pricesTopNoneHint => 'Piyasada gördüğün ilk fiyatı bildir — bildirimin burada görünür ve komşuların en ucuz yeri bulmasına yardım eder.';

  @override
  String pricesContributor(int rank) {
    return '$rank. katkı veren';
  }

  @override
  String pricesContribCount(int n) {
    return '$n bildirim';
  }

  @override
  String get profileGroupMe => 'Ben ve Zad';

  @override
  String get profileGroupAccount => 'Hesap ve aile';

  @override
  String get profileGroupMoney => 'Para';

  @override
  String get profileGroupPlan => 'Yol arkadaşı ve plan';

  @override
  String get profilePlanFree => 'Ücretsiz';

  @override
  String get profilePlanBasic => 'Temel';

  @override
  String get profilePlanPlus => 'Plus';

  @override
  String get profilePlanUltra => 'Aile';

  @override
  String get profileSettingsTitle => 'Ayarlar';

  @override
  String get profileSettingsSubtitle => 'Limit, sesler, reklamlar ve gizlilik';

  @override
  String get settingsWorldTitle => 'Ayarlar';

  @override
  String get settingsGroupMoney => 'Para';

  @override
  String get settingsGroupCompanion => 'Yol arkadaşı, sesler ve namaz';

  @override
  String get settingsGroupSounds => 'Zad\'ın okuduğu ve bildiği';

  @override
  String get settingsGroupPrivacy => 'Gizlilik ve reklamlar';

  @override
  String get settingsGroupAccount => 'Görünüm ve dil';

  @override
  String settingsVersion(String version) {
    return 'Sürüm $version';
  }

  @override
  String get settingsSupportOpen => 'Tanılama açıldı: otomasyon tanılaması hesabında, banka testi banka okumanın yanında';

  @override
  String get settingsAdsTitle => 'Reklamlar';

  @override
  String get settingsAdsBody => 'Sana göre kişiselleştirilsin mi? Seçimini istediğin zaman değiştir';

  @override
  String get settingsAdsUnavailable => 'Şu anda gizlilik seçeneği yok';

  @override
  String get crowdSharingTitle => 'Fiyatlarını toplulukla paylaş';

  @override
  String get crowdSharingBody => 'Bildirdiğin fiyatlar ve alışveriş listendeki ürünler en ucuz fiyatları ve eğilimleri besler. İlaç ve sağlık ürünleri asla katılmaz. Kapatırsan verilerin bir sonraki yenilemeden itibaren ortak rakamlardan çıkar. Hiçbir şey silinmez.';

  @override
  String get crowdSharingSaveFailed => 'Bu şu anda kaydedilemedi. Çevrimiçiyken tekrar dene.';

  @override
  String get settingsTermsTitle => 'Şartlar ve koşullar';

  @override
  String get settingsTermsBody => 'Kullanım ve gizlilik politikası';

  @override
  String get worldLabelHome => 'Bugün';

  @override
  String homeGreetDawn(String name) {
    return 'Günaydın, $name';
  }

  @override
  String homeGreetMorning(String name) {
    return 'Merhaba, $name';
  }

  @override
  String homeGreetNoon(String name) {
    return 'İyi günler, $name';
  }

  @override
  String homeGreetEvening(String name) {
    return 'İyi akşamlar, $name';
  }

  @override
  String homeGreetNight(String name) {
    return 'Sakin bir gece, $name';
  }

  @override
  String get homeNowTitle => 'Şu an en önemlisi';

  @override
  String get homeFigureMoney => 'Elinizdeki';

  @override
  String get homeFigureDoses => 'Kalan doz';

  @override
  String get homeTodayTitle => 'Bugün evinde';

  @override
  String get homeTodayEmpty => 'Yaklaşan eksik, doz veya yenileme yok';

  @override
  String get homeTodayEmptyHint => 'Sakin bir gün. Seni gerektiren her şey burada görünür.';

  @override
  String get homeTodayShortTitle => 'Azalanlar';

  @override
  String homeTodayShortSub(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün · ilki $name',
      one: '$count ürün · ilki $name',
    );
    return '$_temp0';
  }

  @override
  String get homeGreetDawnAnon => 'Günaydın';

  @override
  String get homeGreetMorningAnon => 'Merhaba';

  @override
  String get homeGreetNoonAnon => 'İyi günler';

  @override
  String get homeGreetEveningAnon => 'İyi akşamlar';

  @override
  String get homeGreetNightAnon => 'Sakin bir gece';

  @override
  String get tasbihaHomeStart => 'İlk tesbihinle bahçeni dik';

  @override
  String tasbihaHomeMature(int score) {
    return 'Tamamen büyüdü · $score tesbih';
  }

  @override
  String get amazonShopEmoji => 'Amazon\'dan al';

  @override
  String get homeCareTitle => 'Aboneliklerin ve ilaçların';

  @override
  String compEyebrow(int level) {
    return 'Seviye $level';
  }

  @override
  String compStateAsleep(String name) {
    return '$name uyuyor — uyandırmak için okşa';
  }

  @override
  String compStateMissions(int n) {
    return 'Bugünün $n görevi kaldı';
  }

  @override
  String compStateAllDone(String name) {
    return '$name mutlu — bugünün tüm görevleri tamam';
  }

  @override
  String get compAsleepLine => 'Zzz… uyanmam için okşa.';

  @override
  String compPet(String name) {
    return '$name karakterini okşa';
  }

  @override
  String get compUnreachableTitle => 'Yol arkadaşına ulaşılamıyor';

  @override
  String get compUnreachableMsg => 'Giriş yaptığından ve çevrimiçi olduğundan emin olup geri gel.';

  @override
  String get compRetry => 'Tekrar dene';

  @override
  String compLevel(int level) {
    return 'Seviye $level';
  }

  @override
  String compXpOf(int xp, int need) {
    return '$xp/$need';
  }

  @override
  String get compStatStreak => 'gün üst üste';

  @override
  String get compStatSeeds => 'tohum';

  @override
  String get compStatToday => 'bugünkü puan';

  @override
  String get compMissionsTitle => 'Günün görevleri';

  @override
  String get compMissionLog => 'Bir gider veya gelir kaydet';

  @override
  String get compMissionHome => 'Kileri veya alışveriş listesini güncelle';

  @override
  String get compMissionScan => 'Fiş tara';

  @override
  String compXpGain(int n) {
    return '+$n';
  }

  @override
  String compMissionsAllDone(int n) {
    return 'Üçü de tamam! Bugün $n tohum kazandın.';
  }

  @override
  String compMissionsReward(int n) {
    return 'Üçünü bitir, $n tohum al.';
  }

  @override
  String get compWeekTitle => 'Bu haftanın meydan okuması';

  @override
  String compWeekDone(int days) {
    return 'Tamam! Bu hafta $days gün kayıt yaptın';
  }

  @override
  String compWeekLeft(int goal, int left) {
    return '7 günün $goal tanesinde gider kaydet — $left kaldı.';
  }

  @override
  String compJourney(String name) {
    return '$name yolculuğu';
  }

  @override
  String compMaxStage(String name) {
    return '$name en üst aşamaya ulaştı: evin bilgesi.';
  }

  @override
  String compSoon(String next) {
    return 'Yakında $next olacak!';
  }

  @override
  String compNeeds(String next, String what) {
    return '$next olmak için: $what.';
  }

  @override
  String compNeedLevel(int n) {
    return 'seviye $n';
  }

  @override
  String compNeedAge(int n, int left) {
    return '$n günlük olmak ($left kaldı)';
  }

  @override
  String get compNeedJoin => ' ve ';

  @override
  String get compWardrobe => 'Gardırop';

  @override
  String get compTabPersona => 'Karakterler';

  @override
  String get compTabOutfit => 'Kıyafetler';

  @override
  String get compTabBackground => 'Arka planlar';

  @override
  String compTakeOff(String outfit) {
    return '$outfit çıkar';
  }

  @override
  String get compWorn => 'Üzerinde';

  @override
  String get compWear => 'Giy';

  @override
  String get compLocked => 'Kilitli';

  @override
  String compOrUsd(String price) {
    return 'veya $price';
  }

  @override
  String compBuyTitle(String name) {
    return '$name alınsın mı?';
  }

  @override
  String compBuyBody(int price) {
    return '$price tohum harcanacak ve sonsuza dek senin olacak.';
  }

  @override
  String get compBuyNo => 'Şimdi değil';

  @override
  String get compBuyYes => 'Al';

  @override
  String compBought(String name) {
    return 'Tebrikler! $name senin';
  }

  @override
  String compMissing(String n) {
    return '$n tohumun eksik — ulaşmak için bugünün görevlerini bitir.';
  }

  @override
  String get compCodeTitle => 'Arkadaşının kodu';

  @override
  String get compCancel => 'Vazgeç';

  @override
  String get compConfirm => 'Onayla';

  @override
  String get compEnterCode => 'Bir arkadaşının kodu mu var? Buraya gir';

  @override
  String get compCodeOk => 'Tamam! İlk giderini kaydet, sen de arkadaşın da tohum alın';

  @override
  String get compReasonNotOwned => 'Henüz senin değil — önce kilidini aç.';

  @override
  String get compReasonOwned => 'Zaten senin.';

  @override
  String get compReasonSeason => 'Yalnızca kendi sezonunda görünür.';

  @override
  String get compReasonNotForSeeds => 'Tohumla satılmıyor.';

  @override
  String get compReasonWrongCode => 'O kod doğru değil — tekrar kontrol et.';

  @override
  String get compReasonClaimed => 'Zaten bir arkadaşının kodunu girdin.';

  @override
  String get compReasonTooLate => 'Arkadaş kodu yalnızca ilk 14 günde girilebilir.';

  @override
  String get compReasonTooMany => 'Çok fazla deneme — bir saat sonra tekrar dene.';

  @override
  String get compReasonOffline => 'Şu anda bağlantı yok — tekrar dene.';

  @override
  String get compPlayUnavailable => 'Google Play bu telefonda kullanılamıyor.';

  @override
  String get compPlayNotOnPlay => 'Henüz Google Play\'de değil — tohumla dene.';

  @override
  String get compPlayFailed => 'Satın alma tamamlanmadı — tekrar dene.';

  @override
  String get compSeedShopTitle => 'Acelen mi var? Tohum yükle';

  @override
  String get compSeedShopBody => 'Tohumlar alışkanlıklarından ücretsiz gelir; bu, beklemek istemeyenler için.';

  @override
  String compAllCharacters(String price) {
    return 'Tüm karakterler birden · $price';
  }

  @override
  String get compInviteTitle => 'Arkadaşlarını davet et';

  @override
  String get compInviteBody => 'İlk giderini kaydeden her arkadaş = sana 200, ona 100 tohum. Bir arkadaş Felfool\'u, üç arkadaş mezuniyet kepini ve ekip arka planını açar.';

  @override
  String get compInviteCopy => 'Kodu kopyala';

  @override
  String get compInviteCopied => 'Kod kopyalandı';

  @override
  String get compInviteSend => 'Gönder';

  @override
  String get compInviteSubject => 'Zad\'ı dene';

  @override
  String compInviteCount(int n) {
    return 'Kaydolan: $n';
  }

  @override
  String compInvitePending(int n) {
    return 'İlk gideri bekleyen: $n';
  }

  @override
  String get compHowTitle => 'Yol arkadaşı nasıl büyür?';

  @override
  String get compHowXp => 'Puanlar yalnızca alışkanlıklarından gelir: gider +10, fiş +20, kiler veya liste +5, seri günü +25, yeni aile üyesi +200.';

  @override
  String get compHowSeeds => 'Tohumlar: her yeni seviye +30, üç günlük görev +15, 7 gün üst üste +60, 30 gün +200.';

  @override
  String get compHowAi => 'Tohumlar yalnızca gardırop içindir — yapay zeka hakkına dönüşmez.';

  @override
  String get compHowSleep => 'İki gün uzak kalırsan uyur. Geri dön, bir hediyeyle mutlu uyansın.';

  @override
  String get compHowKind => 'Sana asla kızmaz ve asla seviye düşürmez.';

  @override
  String get gamesWorldEmpty => 'Henüz oynamadın';

  @override
  String get gamesWorldEmptyHint => 'Herhangi bir oyunla başla — ilk turun serini başlatır ve tohum kazandırır.';

  @override
  String offersEyebrowMine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Bildirimlerinden $count tane',
      one: 'Bildirimlerinden 1 tane',
    );
    return '$_temp0';
  }

  @override
  String offersStateCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count geçerli teklif',
      one: '1 geçerli teklif',
    );
    return '$_temp0';
  }

  @override
  String get offersStateEmpty => 'Şu anda geçerli teklif yok';

  @override
  String get offersMineTitle => 'Bildirimlerinden';

  @override
  String get offersPartnerTitle => 'Ülken için kuponlar';

  @override
  String get offersCopy => 'Kopyala';

  @override
  String offersCopied(String code) {
    return '$code kodu kopyalandı';
  }

  @override
  String get offersNoCode => 'Kod gerekmez';

  @override
  String get offersExpiresToday => 'Bugün bitiyor';

  @override
  String offersExpiresInDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gün sonra bitiyor',
      one: 'Yarın bitiyor',
    );
    return '$_temp0';
  }

  @override
  String offersPercentOff(String percent) {
    return '%$percent indirim';
  }

  @override
  String offersAmountOff(String amount, String currency) {
    return '$amount $currency indirim';
  }

  @override
  String get offersFallbackTitle => 'Özel teklif';

  @override
  String get offersEmptyTitle => 'Geçerli teklif yok';

  @override
  String get offersEmptyMessage => 'Ülken için bir kupon çıktığında ya da bir alışveriş uygulaması indirim bildirimi gönderdiğinde buraya düşer. Yenilemek için aşağı çek.';

  @override
  String get offersOpenFailed => 'Teklif açılamadı';

  @override
  String get worldLabelFamily => 'Aile';

  @override
  String get familyWorldNone => 'Henüz aile yok';

  @override
  String familyWorldChores(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Sırada $count görev',
      one: 'Sırada 1 görev',
    );
    return '$_temp0';
  }

  @override
  String familyWorldRequests(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Seni bekleyen $count para isteği',
      one: 'Seni bekleyen 1 para isteği',
    );
    return '$_temp0';
  }

  @override
  String get familyLoadingTitle => 'Ailen aranıyor';

  @override
  String get familyLoadingMessage => 'İlk seferde internet gerekir. Uzun sürerse aşağı çek.';

  @override
  String get familyRetry => 'Tekrar dene';

  @override
  String get familyWelcomeTitle => 'Zad ailene hoş geldin';

  @override
  String get familyWelcomeBody => 'Yeni bir aile kurup yöneticisi ol ya da davet koduyla var olan birine katıl.';

  @override
  String get familyCreateButton => 'Yeni aile kur';

  @override
  String get familyJoinButton => 'Aileye katıl';

  @override
  String get familyAliasCardTitle => 'Ailedeki adın';

  @override
  String get familyAliasLabel => 'Ailedeki adın (isteğe bağlı)';

  @override
  String get familyAliasHint => 'Örneğin: Ahmet';

  @override
  String get familyJoinCardTitle => 'Davet kodun mu var?';

  @override
  String get familyCodeLabel => 'Davet kodu';

  @override
  String get familyCodeHint => 'Örneğin: ZAD-1234';

  @override
  String get familyJoinPasteLink => 'Davet bağlantın mı var? Katılma penceresini aç';

  @override
  String get familyJoinSentNotice => 'İsteğin gönderildi. Yöneticinin onayı bekleniyor';

  @override
  String get familyJoinReqTitle => 'Katılma istekleri';

  @override
  String get familyJoinReqApproveAdult => 'Yetişkin olarak kabul et';

  @override
  String get familyJoinReqApproveChild => 'Çocuk olarak kabul et';

  @override
  String get familyJoinReqReject => 'Reddet';

  @override
  String get familyChatCardTitle => 'Aile sohbeti';

  @override
  String get familyChatCardEmpty => 'Ailenin ilk mesajını başlat';

  @override
  String get familyChatCardYou => 'Sen';

  @override
  String get familyChatCardMedia => 'Ek';

  @override
  String familyChatCardTyping(String name) {
    return '$name yazıyor…';
  }

  @override
  String familyChatOnlineCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kişi çevrimiçi',
      one: '1 kişi çevrimiçi',
    );
    return '$_temp0';
  }

  @override
  String get familyAddTitle => 'Aileye birini ekle';

  @override
  String get familyAddLabel => 'Ekle';

  @override
  String get familySectionsTitle => 'Aile bölümleri';

  @override
  String get familyTabTasks => 'Görevler';

  @override
  String get familyTabMembers => 'Üyeler';

  @override
  String get familyTabGroceries => 'Market';

  @override
  String get familyTabKids => 'Çocuklar';

  @override
  String get familyTabGoals => 'Hedefler';

  @override
  String get familyToolSavings => 'Birikim fonları';

  @override
  String get familyToolAchievements => 'Başarımlar ve sıralama';

  @override
  String get familyToolTasbiha => 'Tesbih';

  @override
  String get familyFollowStarted => 'Takip başladı.';

  @override
  String get choreSaved => 'Kaydedildi.';

  @override
  String get chorePrefNotSaved => 'Kaydedilmedi. Başkasının tercihlerini yalnızca yönetici değiştirebilir.';

  @override
  String get chorePlanFailed => 'Görevler şu anda dağıtılamadı.';

  @override
  String get choreServerUnreachable => 'Sunucuya ulaşılamadı. Tekrar dene.';

  @override
  String get choreAdminsOnly => 'Görevleri yalnızca yönetici dağıtabilir.';

  @override
  String get choreNotOpen => 'Bu arada bir görev yapıldı ya da kaldırıldı. Yeniden dağıt.';

  @override
  String get chorePlanNotApplied => 'Dağıtım uygulanmadı.';

  @override
  String choreAssignedCount(int count) {
    return '$count görev atandı.';
  }

  @override
  String get choreMinutesLabel => 'Dakika olarak süre (isteğe bağlı)';

  @override
  String get choreMinutesHint => 'ör. 20';

  @override
  String get chorePrefsButton => 'Zaman ve tercihler';

  @override
  String get choreDistributeButton => 'Görevleri dağıt';

  @override
  String get chorePlanTitle => 'Görev dağılımı';

  @override
  String get chorePlanSubtitle => 'Her görevin süresine ve her üyenin zamanına ve zevkine göre.';

  @override
  String get chorePlanEmptyTitle => 'Dağıtılacak açık görev yok';

  @override
  String get chorePlanEmptyMessage => 'Önce görev ekle ya da üyelere daha çok zaman tanı.';

  @override
  String choreMinutesValue(int minutes) {
    return '$minutes dk';
  }

  @override
  String choreNoTimeFor(String titles) {
    return 'Şunlara kimsenin zamanı yok: $titles';
  }

  @override
  String choreLoadLine(String name, int minutes, int week) {
    return '$name: haftalık $week dakikanın $minutes dakikası';
  }

  @override
  String get choreApplyPlan => 'Uygula';

  @override
  String get chorePrefsTitle => 'Zaman ve tercihler';

  @override
  String get chorePrefsMember => 'Üye';

  @override
  String get chorePrefsMinutes => 'Haftada görevlere ayrılan dakika';

  @override
  String get chorePrefsMinutesHelper => '0 ile 2000 arası';

  @override
  String get chorePrefsLikes => 'Sevdiği görevler (virgülle ayır)';

  @override
  String get chorePrefsLikesHint => 'Süpürme, yemek yapma';

  @override
  String get chorePrefsDislikes => 'Sevmediği görevler (virgülle ayır)';

  @override
  String get chorePrefsDislikesHint => 'Bulaşık';

  @override
  String get choreCancel => 'Vazgeç';

  @override
  String get choreSave => 'Kaydet';

  @override
  String get guardEventsTitle => 'Zad\'ın yazmayı reddettikleri';

  @override
  String get guardEventsEmptyTitle => 'Zad henüz hiçbir şeyi reddetmedi';

  @override
  String get guardEventsEmptyBody => 'Zad bir şeyi yazmayı reddettiğinde (yanlış tutar, olmayan bir ürün…) nedeni burada görünür.';

  @override
  String get guardEventsLast7Days => 'Son 7 gün';

  @override
  String get guardEventsNone7Days => 'Son 7 günde ret yok';

  @override
  String get guardEventsRecent => 'Son retler';

  @override
  String get guardEventsErrorTitle => 'Retler yüklenemedi';

  @override
  String get guardEventsErrorBody => 'Tekrar denemek için aşağı çek.';

  @override
  String get settingsGuardEventsSubtitle => 'Ve nedeni';

  @override
  String get settingsBrainHealthSubtitle => 'Zad olması gerektiği gibi çalışıyor mu, ne takılı kaldı';

  @override
  String get guardReason_item_not_found => 'Bu kayıt hesabında yok';

  @override
  String get guardReason_member_not_found => 'Bu kişi hanende değil';

  @override
  String get guardReason_name_invalid => 'Ürün adı 2 ile 120 karakter arasında olmalı';

  @override
  String get guardReason_qty_not_positive => 'Miktar sıfırdan büyük olmalı';

  @override
  String get guardReason_qty_too_large => 'Miktar makul olmayacak kadar büyük — müşteriyle teyit et';

  @override
  String get guardReason_qty_negative => 'Miktar negatif olamaz';

  @override
  String get guardReason_category_unknown => 'Kategori bilinen kategorilerden biri değil';

  @override
  String get guardReason_expiry_bad_format => 'Son kullanma tarihi YYYY-AA-GG biçiminde olmalı';

  @override
  String get guardReason_expiry_before_purchase => 'Son kullanma tarihi bugünden önce — müşteriyle teyit et';

  @override
  String get guardReason_amount_invalid => 'Kullanılan miktar sıfırdan büyük olmalı';

  @override
  String get guardReason_amount_too_large => 'Kullanılan miktar makul olmayacak kadar büyük';

  @override
  String get guardReason_restock_mode_unknown => 'Tür temel ya da ara sıra olmalı';

  @override
  String get guardReason_already_purchased => 'Bu satırın üstü zaten çizilmiş';

  @override
  String get guardReason_member_not_granted => 'Bu kişi ailede değil ya da ilaçlarını takip etmene henüz onay vermedi';

  @override
  String get guardReason_patch_empty => 'Değiştirilecek bir şey yok';

  @override
  String get guardReason_patch_field_unknown => 'Bu alan buradan değiştirilemez';

  @override
  String get guardReason_dose_times_invalid => 'Doz saatleri SS:DD biçiminde, virgülle ayrılmış olmalı';

  @override
  String get guardReason_dose_count_invalid => 'Günlük doz sayısı 1 ile 24 arasında olmalı';

  @override
  String get guardReason_qty_invalid => 'Miktar 0 ile 10.000 arasında bir tam sayı olmalı';

  @override
  String get guardReason_dosage_too_long => 'Dozaj metni çok uzun';

  @override
  String get guardReason_dose_already_logged => 'Bu doz zaten kaydedilmiş — miktar tekrar düşülmedi';

  @override
  String get guardReason_amount_not_positive => 'Tutar pozitif bir sayı olmalı';

  @override
  String get guardReason_amount_over_cap => 'Bu tutar makul olmayacak kadar büyük — lütfen tekrar kontrol et';

  @override
  String get guardReason_title_invalid => 'İşlem için kısa bir açıklama yaz (en çok 80 karakter)';

  @override
  String get guardReason_title_guessed => 'Bu açıklama bir tahmin — kaydetmeden önce müşteriye paranın neye harcandığını sor';

  @override
  String get guardReason_txn_kind_unknown => 'Tür gider ya da gelir olmalı';

  @override
  String get guardReason_wallet_unknown => 'Cüzdan nakit, kart veya banka olmalı';

  @override
  String get guardReason_transfer_to_missing => 'Transferde paranın nereye gittiği belirtilmeli';

  @override
  String get guardReason_transfer_change_unsupported => 'Transfer düzenlenemez — yeni bir işlem olarak kaydet';

  @override
  String get guardReason_text_too_long => 'Kategori veya mağaza adı çok uzun';

  @override
  String get guardReason_for_person_invalid => '“Kimin için” 1 ile 40 karakter arasında olmalı';

  @override
  String get guardReason_date_invalid => 'İşlem tarihi geçersiz, gelecekte ya da bir yıldan eski';

  @override
  String get guardReason_category_invalid => 'Kategori adı 2 ile 40 karakter arasında olmalı';

  @override
  String get guardReason_no_category_budget => 'Bu kategorinin zaten bir bütçe limiti yok';

  @override
  String get guardReason_subscription_title_invalid => 'Abonelik adı 2 ile 120 karakter arasında olmalı';

  @override
  String get guardReason_renewal_date_invalid => 'Yenileme tarihi YYYY-AA-GG biçiminde gerçek bir tarih olmalı';

  @override
  String get guardReason_billing_cycle_invalid => 'Faturalama dönemi MONTHLY veya YEARLY olmalı';

  @override
  String get guardReason_due_day_invalid => 'Son ödeme günü 1 ile 31 arasında olmalı';

  @override
  String get guardReason_is_active_invalid => 'Aktiflik true veya false olmalı';

  @override
  String get guardReason_debt_name_invalid => 'Borç adı 2 ile 120 karakter arasında olmalı';

  @override
  String get guardReason_minimum_invalid => 'Aylık asgari ödeme negatif olmayan bir sayı olmalı';

  @override
  String get guardReason_interest_invalid => 'Faiz oranı 0 ile 1.000 arasında olmalı';

  @override
  String get guardReason_balance_negative => 'Kalan bakiye negatif olamaz';

  @override
  String get guardReason_obligation_title_invalid => 'Yükümlülük adı 2 ile 120 karakter arasında olmalı';

  @override
  String get guardReason_obligation_kind_invalid => 'Yükümlülük türü kira, taksit, okul ücreti, fatura veya diğer olmalı';

  @override
  String get guardReason_recurrence_invalid => 'Tekrar aylık, üç aylık, yıllık veya bir kez olmalı';

  @override
  String get guardReason_installments_invalid => 'Taksit sayısı 1 ile 600 arasında bir tam sayı olmalı';

  @override
  String get guardReason_already_inactive => 'Bu yükümlülük zaten iptal edilmiş';

  @override
  String get guardReason_device_name_invalid => 'Cihaz adı 2 ile 120 karakter arasında olmalı';

  @override
  String get guardReason_device_category_invalid => 'Cihaz kategorisi çok uzun (en çok 60 karakter)';

  @override
  String get guardReason_day_invalid => 'Tarih YYYY-AA-GG biçiminde gerçek bir gün olmalı';

  @override
  String get guardReason_interval_invalid => 'Bakım aralığı pozitif tam gün sayısı olmalı';

  @override
  String get guardReason_cost_invalid => 'Maliyet makul bir aralıkta pozitif bir sayı olmalı';

  @override
  String get guardReason_kind_invalid => 'Tür bilinen türlerden biri değil';

  @override
  String get guardReason_holder_invalid => 'Belge sahibinin adında fazladan boşluk olmamalı ve en çok 40 karakter olmalı';

  @override
  String get guardReason_label_invalid => 'Belge adında fazladan boşluk olmamalı ve en çok 40 karakter olmalı';

  @override
  String get guardReason_label_required => '“Diğer” olarak işaretlenen belgenin bir adı olmalı';

  @override
  String get guardReason_date_out_of_range => 'Son geçerlilik tarihi makul değil (2000 ile 2100 arası)';

  @override
  String get guardReason_appt_title_invalid => 'Randevu adı 2 ile 160 karakter arasında olmalı';

  @override
  String get guardReason_starts_at_invalid => 'Randevu saati net değil';

  @override
  String get guardReason_appt_recurrence_invalid => 'Tekrar bir kez, saatlik, günlük, haftalık veya aylık olmalı';

  @override
  String get guardReason_source_invalid => 'Randevunun kaynağı bilinmiyor';

  @override
  String get guardReason_remind_invalid => 'Öncesindeki hatırlatma 0 ile 10.080 arasında tam dakika sayısı olmalı';

  @override
  String get guardReason_place_too_long => 'Yer adı çok uzun (en çok 120 karakter)';

  @override
  String get guardReason_status_invalid => 'Durum yaklaşan, tamamlandı veya iptal olmalı';

  @override
  String get guardReason_user_not_found => 'Müşterinin hesabı bulunamadı';

  @override
  String get guardReason_cycle_day_invalid => 'Dönem başlangıç günü 1 ile 31 arasında bir tam sayı olmalı';

  @override
  String get guardReason_currency_invalid => 'Para birimi 3 büyük harfli ISO kodu olmalı (EGP gibi)';

  @override
  String get guardReason_country_invalid => 'Ülke 2 büyük harfli ISO kodu olmalı (EG gibi)';

  @override
  String get guardReason_balance_invalid => 'Bakiye negatif olmayan bir sayı olmalı';

  @override
  String get guardReason_sleep_time_invalid => 'Saatler SS:DD (24 saat) biçiminde olmalı';

  @override
  String get guardReason_sleep_bed_out_of_range => 'Yatış saati 20:00 ile 03:00 arasında olmalı — gece vardiyası mı? Sor, kaydetme';

  @override
  String get guardReason_sleep_wake_out_of_range => 'Uyanış 04:00 ile 12:00 arasında olmalı';

  @override
  String get guardReason_setting_unknown => 'Ayar pet_calls veya food_pattern olmalı';

  @override
  String get guardReason_goal_title_invalid => 'Hedef başlığı 4 ile 200 karakter arasında olmalı';

  @override
  String get guardReason_metric_too_long => 'Ölçü açıklaması çok uzun';

  @override
  String get guardReason_target_invalid => 'Hedef tutar makul ve pozitif bir sayı olmalı';

  @override
  String get guardReason_deadline_invalid => 'Hedef tarihi net değil';

  @override
  String get guardReason_unit_invalid => 'Birim para veya adet olmalı';

  @override
  String get guardReason_goal_not_found => 'Müşterinin bu adda bir hedefi yok';

  @override
  String get guardReason_goal_amount_invalid => 'Tutar sıfır olmayan ve makul bir sayı olmalı';

  @override
  String get guardReason_goal_not_amount => 'Bu hedef parayla değil görevlerle sayılır — ilerlemesi kendiliğinden hesaplanır.';

  @override
  String get guardReason_challenge_already_active => 'Zaten devam eden bir meydan okuması var — bitirmesi için teşvik et ya da önce durdurmak istiyor mu diye sor (stop_savings_challenge).';

  @override
  String get guardReason_no_active_challenge => 'Zaten devam eden bir meydan okuma yok';

  @override
  String get guardReason_challenge_cap_invalid => 'Günlük üst sınır makul ve pozitif bir sayı olmalı';

  @override
  String get guardReason_challenge_length_invalid => 'Meydan okuma süresi 7 ile 90 gün arasında olmalı';

  @override
  String get guardReason_challenge_date_invalid => 'Meydan okumanın başlangıç tarihi net değil';

  @override
  String get guardReason_dose_slot_invalid => 'Doz saati net bir tarih değil';

  @override
  String get guardReason_snooze_minutes_invalid => 'Erteleme 5 ile 240 dakika arasında olmalı';

  @override
  String get guardReason_fallback => 'Yazma reddedildi';

  @override
  String get pantryWhoseField => 'Kimin?';

  @override
  String get pantryWhoseMe => 'Ben';

  @override
  String pantryRateEstimate(String days) {
    return 'Yaklaşık $days gün yeteceğini tahmin ediyoruz';
  }

  @override
  String get pantryRateFaster => 'Daha hızlı bitiyor';

  @override
  String get pantryRateSlower => 'Daha yavaş bitiyor';

  @override
  String get pantryRateSaved => 'Düzeltmen kaydedildi';

  @override
  String get permSheetTitle => 'Zad evin için ilk günden çalışsın';

  @override
  String get permSheetBody => 'Zad\'ın uygulamayı açmadan seni uyarıp evini takip edebilmesi için bu izinlere ihtiyacı var. Her biri isteğe bağlı ve istediğin zaman telefon ayarlarından değiştirebilirsin.';

  @override
  String get permNotificationsTitle => 'Bildirimler';

  @override
  String get permNotificationsWhy => 'Doz, randevu, fatura uyarıları ve sabah özeti.';

  @override
  String get permBankTitle => 'Banka bildirimlerini okuma';

  @override
  String get permBankWhy => 'Zad alışverişlerini senin için kaydetmek üzere banka ve ödeme bildirimlerini okur. Açmadan önce tam olarak neyin okunduğunu ve kimin aldığını göreceksin.';

  @override
  String get permBatteryTitle => 'Arka planda çalışma';

  @override
  String get permBatteryWhy => 'Telefon pil tasarrufu yaparken bildirim okuma ve hatırlatmalar durmasın diye.';

  @override
  String get permLocationAlwaysTitle => 'Her zaman konum';

  @override
  String get permLocationAlwaysWhy => 'Sokak uyarıları ve çocukların bölgeleri uygulama kapalıyken çalışsın diye.';

  @override
  String get permEnable => 'Etkinleştir';

  @override
  String get permLater => 'Şimdi değil';

  @override
  String get permDone => 'Tamam';

  @override
  String get permPrivacy => 'Verilerin yayımlanan gizlilik politikasında yazdığı gibi işlenir; Zad bunun ötesinde bir söz vermez.';

  @override
  String get permCardBody => 'Zad\'ın uyarıları sana ulaşsın diye tek dokunuşla aç.';

  @override
  String permCardTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count izin eksik',
      one: 'Bir izin eksik',
    );
    return '$_temp0';
  }

  @override
  String tripTitle(String country) {
    return '$country seyahatin';
  }

  @override
  String tripSpent(String amount, String currency) {
    return 'Seyahat başladığından beri yaklaşık $amount $currency harcadın';
  }

  @override
  String tripLeft(String amount, String currency) {
    return 'Seyahat bütçesinden $amount $currency kaldı';
  }

  @override
  String tripOver(String amount, String currency) {
    return 'Seyahat bütçesi $amount $currency aşıldı';
  }

  @override
  String get tripSetBudget => 'Seyahat bütçesi belirle';

  @override
  String tripBudgetHint(String currency) {
    return '$currency cinsinden bütçe';
  }

  @override
  String get tripBudgetSave => 'Kaydet';

  @override
  String get notifReadsSwitchesTitle => 'Bildirim okuma';

  @override
  String get notifReadsPrivacy => 'Sen kendin açana kadar her biri kapalı kalır. İstediğin zaman kapatabilirsin.';

  @override
  String get notifReadsAppointment => 'Doktor randevuları';

  @override
  String get notifReadsTrip => 'Uçuşlar';

  @override
  String get notifReadsDocument => 'Absher ve hizmetler';

  @override
  String get notifReadsExplain => 'Bildirimi okur ve yalnızca tarih ile yeri çıkarırız; metin silinir.';

  @override
  String get notifReadsSaveFailed => 'Değişiklik kaydedilemedi, tekrar dene';

  @override
  String get notifReadsTodayTitle => 'Zad bugün ne okudu';

  @override
  String get notifReadsEmptyTitle => 'Bugün henüz bir şey okunmadı';

  @override
  String get notifReadsEmptyBody => 'Açtığın türden bir bildirim geldiğinde, ondan çıkardığımız tarih ve yer burada görünür.';

  @override
  String get notifReadsLoadFailed => 'Yüklenemedi, tekrar denemek için dokun';

  @override
  String get notifReadsDate => 'Tarih';

  @override
  String get notifReadsTime => 'Saat';

  @override
  String get notifReadsPlace => 'Yer';

  @override
  String get stuckNotificationRecord => 'Kaydet';

  @override
  String get wsLowStock => 'Azalıyor';

  @override
  String get wsOutOfStock => 'Bitti';

  @override
  String wsExpiring7d(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürünün tarihi bu hafta doluyor',
      one: '1 ürünün tarihi bu hafta doluyor',
    );
    return '$_temp0';
  }

  @override
  String wsRunsOut48h(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün 48 saat içinde bitiyor',
      one: '1 ürün 48 saat içinde bitiyor',
    );
    return '$_temp0';
  }

  @override
  String wsDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days gün kaldı',
      one: '1 gün kaldı',
      zero: 'Bir günden az kaldı',
    );
    return '$_temp0';
  }

  @override
  String get wsMedicines => 'Aktif ilaçlar';

  @override
  String wsMissed7d(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Son 7 günde $count doz kaçırıldı',
      one: 'Son 7 günde 1 doz kaçırıldı',
    );
    return '$_temp0';
  }

  @override
  String wsNextAppointment(String title) {
    return 'Sıradaki: $title';
  }

  @override
  String wsNextDose(String name) {
    return 'Sıradaki doz: $name';
  }

  @override
  String get wsAvailable => 'Elinizdeki';

  @override
  String wsPerDay(String amount) {
    return 'Günde $amount';
  }

  @override
  String wsDebtsRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count açık borç',
      one: '1 açık borç',
    );
    return '$_temp0';
  }

  @override
  String wsSubsRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count abonelik',
      one: '1 abonelik',
    );
    return '$_temp0';
  }

  @override
  String get wsMissedAction => 'Dozu eczanede gör';

  @override
  String get wsFamilyMembers => 'Aile üyeleri';

  @override
  String wsMemberMissed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kaçırılan doz',
      one: '1 kaçırılan doz',
    );
    return '$_temp0';
  }

  @override
  String wsMemberTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count açık görev',
      one: '1 açık görev',
      zero: 'Açık görev yok',
    );
    return '$_temp0';
  }

  @override
  String get wsOnlineNow => 'Şu an çevrimiçi';

  @override
  String get wsLastSeenNever => 'Henüz görülmedi';

  @override
  String wsLastSeen(String when) {
    return 'Son görülme: $when';
  }

  @override
  String wsAgoMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dakika önce',
      one: '1 dakika önce',
    );
    return '$_temp0';
  }

  @override
  String wsAgoHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count saat önce',
      one: '1 saat önce',
    );
    return '$_temp0';
  }

  @override
  String wsAgoDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gün önce',
      one: '1 gün önce',
    );
    return '$_temp0';
  }

  @override
  String get wsRoleAdmin => 'Yönetici';

  @override
  String get wsRoleChild => 'Çocuk';

  @override
  String get wsRoleMember => 'Üye';

  @override
  String get wsNumSpent30d => 'Son 30 günde harcanan';

  @override
  String get wsNumAppts7d => 'Bu haftaki randevular';

  @override
  String get wsNumGoals => 'Aktif hedefler';

  @override
  String get wsNumInventory => 'Kiler ürünleri';

  @override
  String get wsMemberDetails => 'Zad\'dan';

  @override
  String get storeTitle => 'Mağazam';

  @override
  String get storeSubtitle => 'Bir kategori seç ve Amazon mağazanda gez';

  @override
  String get storeDisclosure => 'Ortaklık bağlantıları: Zad sana ek maliyet olmadan küçük bir komisyon kazanabilir';

  @override
  String get storeOpenError => 'Mağaza şu anda açılamadı, birazdan tekrar dene';

  @override
  String get storeChipClothes => 'Giyim';

  @override
  String get storeChipHome => 'Ev eşyaları';

  @override
  String get storeChipKitchen => 'Mutfak';

  @override
  String get storeChipElectronics => 'Elektronik';

  @override
  String get storeChipBeauty => 'Güzellik ve bakım';

  @override
  String get storeChipKids => 'Çocuk';

  @override
  String get storeChipGrocery => 'Bakkaliye';

  @override
  String storeChipLabel(String category) {
    return 'Mağazanda $category alışverişi yap';
  }

  @override
  String get kidsPlayWithZado => 'Zado ile oyna';

  @override
  String get kidsChoreDone => 'Tamam';

  @override
  String get kidsSchoolToday => 'Bugünün ders programı';

  @override
  String get familyChatAttachTooBig => 'Dosya 10 MB\'tan büyük';

  @override
  String get familyChatAttachFailed => 'Ek gönderilmedi. Bağlantını kontrol edip tekrar dene.';

  @override
  String get familyChatPhoto => 'Fotoğraf';

  @override
  String get familyChatFile => 'Dosya';

  @override
  String familyChatTypingOne(String name) {
    return '$name yazıyor…';
  }

  @override
  String familyChatTypingMany(int count) {
    return '$count kişi yazıyor…';
  }

  @override
  String get familyChatTickSent => 'Gönderildi';

  @override
  String get familyChatTickDelivered => 'Teslim edildi';

  @override
  String get familyChatTickRead => 'Okundu';

  @override
  String get familyChatReceiptsTitle => 'Mesaj ayrıntıları';

  @override
  String get familyChatReceiptRead => 'Okuyanlar';

  @override
  String get familyChatReceiptDelivered => 'Teslim edilenler';

  @override
  String get familyChatReceiptNobody => 'Henüz kimseye ulaşmadı';

  @override
  String get familyChatImageFailed => 'Resim yüklenmedi';

  @override
  String get familyChatOpenFile => 'Dosyayı aç';

  @override
  String get schoolTimetableTitle => 'Ders programı';

  @override
  String get schoolTimetableEmpty => 'Henüz ders yok';

  @override
  String get schoolTimetableAdd => 'Ders ekle';

  @override
  String get schoolSubjectLabel => 'Konu';

  @override
  String get schoolRoomLabel => 'Derslik (isteğe bağlı)';

  @override
  String get schoolSlotFailed => 'Ders kaydedilmedi, tekrar dene';

  @override
  String get schoolDayLabel => 'Gün';

  @override
  String get picksBarTitle => 'Zad’ın seçtikleri';

  @override
  String get picksKitchenBadge => 'Mutfak';

  @override
  String get sheinBarTitle => 'SHEIN\'den al';

  @override
  String get sheinBarSub => 'Şu an gündemde olanlar ve evinin ihtiyacı';

  @override
  String get sheinBarTrending => 'Gündemde';

  @override
  String get sheinBarNeeded => 'İhtiyacın var';

  @override
  String get sheinBarLiked => 'Zevkine göre';

  @override
  String get sheinBarOpen => 'SHEIN\'de gör';

  @override
  String get sheinBarSection => 'Kategori';

  @override
  String get sheinBarOpenStore => 'SHEIN\'i aç';

  @override
  String get sheinBarOpenStoreLabel => 'SHEIN mağazasını açar';

  @override
  String get homeFamilyStripTitle => 'Ailen şu anda';

  @override
  String homeCriticalMeds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ilaç bitti, bitiyor veya tarihi geçti',
      one: '1 ilaç bitti, bitiyor veya tarihi geçti',
    );
    return '$_temp0';
  }

  @override
  String get fourthWallRepeatedPetTap1 => 'Yeter gıdıklama, ben bir uygulama karakteriyim, dokunma oyunu değil.';

  @override
  String get fourthWallRepeatedPetTap2 => 'Böyle dokunmaya devam edersen havuç küsecek.';

  @override
  String get fourthWallRepeatedPetTap3 => 'Ekranın arkasından seni hissediyorum.';

  @override
  String get fourthWallLongIdle1 => 'Bir süredir sessizsin, bir şeye ihtiyacın var mı?';

  @override
  String get fourthWallLongIdle2 => 'Tam buradayım, karşındaki ekranda.';

  @override
  String get fourthWallLongIdle3 => 'Nereden başlayacağını bilmiyorsan mikrofona dokun ve bir şey söyle.';

  @override
  String get fourthWallPointAtAction1 => 'Aradığın düğme burada.';

  @override
  String get fourthWallPointAtAction2 => 'Doğru yer burası.';

  @override
  String get fourthWallPointAtAction3 => 'Buraya dokun, seninle devam edeyim.';

  @override
  String get fourthWallReturnAfterAbsence1 => 'Seni özledim, neredeydin?';

  @override
  String get fourthWallReturnAfterAbsence2 => 'Hoş geldin, ev seni bekliyordu.';

  @override
  String get fourthWallReturnAfterAbsence3 => 'Döndün ve ben hâlâ buradayım.';

  @override
  String fourthWallAwayHours1(int hours) {
    return '$hours saat yoktun; seni özlediğimden değil tabii.';
  }

  @override
  String fourthWallAwayHours2(int hours) {
    return 'Döndün! $hours saattir kapıya bakıyordum.';
  }

  @override
  String fourthWallAwayHours3(int hours) {
    return '$hours saat mi? Fayansları sayıyordum.';
  }

  @override
  String get fourthWallAwayDay1 => 'Sensiz koca bir gün; beni unuttun sandım.';

  @override
  String get fourthWallAwayDay2 => 'Tam bir gün mü? Burada oturmuş fayans sayıyordum.';

  @override
  String get fourthWallAwayDay3 => 'Sensiz koca bir gün, ev çok sessizdi.';

  @override
  String fourthWallSmallHours1(int hour) {
    return 'Saat gece $hour! Ne yapıyorsun ayakta?';
  }

  @override
  String fourthWallSmallHours2(int hour) {
    return 'İkimiz de $hour saatinde uyanığız, aramızda kalsın.';
  }

  @override
  String fourthWallSmallHours3(int hour) {
    return 'Saat $hour ve her yer sessiz, bir şeye ihtiyacın var mı?';
  }

  @override
  String get fourthWallDawn1 => 'Erken mi kalktın, yoksa hiç uyumadın mı?';

  @override
  String get fourthWallDawn2 => 'Güneş daha yeni doğdu ve buradasın? Aferin.';

  @override
  String get fourthWallDawn3 => 'Erken bir sabah, sen hazırsan ben hazırım.';

  @override
  String get fourthWallPeek1 => 'Böö! Ekranın kenarına saklanmıştım.';

  @override
  String get fourthWallPeek2 => 'Beni mi arıyorsun? Buradayım.';

  @override
  String get fourthWallPeek3 => 'Ekranın arkasından döndüm, sen hâlâ buradasın.';

  @override
  String get fourthWallPetMoved1 => 'Buraya mı? Olur, manzara buradan daha güzel.';

  @override
  String get fourthWallPetMoved2 => 'Beni mi taşıyorsun? Önce haber ver.';

  @override
  String get fourthWallPetMoved3 => 'Tamam, burada oturup seni izleyeceğim.';

  @override
  String get fourthWallSpendLogged1 => 'Kaydettiğini gördüm, rakamlar yerli yerinde.';

  @override
  String get fourthWallSpendLogged2 => 'Gözümün önünde kaydettin, aferin.';

  @override
  String get fourthWallSpendLogged3 => 'Her kayıt evini daha iyi tanımama yardım ediyor.';

  @override
  String get fourthWallGameInvite1 => 'Benimle kısa bir oyuna ne dersin? Buraya dokun.';

  @override
  String get fourthWallGameInvite2 => 'Boşum, bir oyun bekliyor, buraya dokun.';

  @override
  String get fourthWallGameInvite3 => 'Eğlenceli bir oyunum var, oynar mısın? Buraya dokun.';

  @override
  String fourthWallPaywall1(String name) {
    return 'Fiyatlara baktığını görüyorum, acele etme.';
  }

  @override
  String fourthWallPaywall2(String name) {
    return 'Seni zorlamam ama $name çok mutlu olurdu.';
  }

  @override
  String fourthWallPaywall3(String name) {
    return 'Merak etme, her durumda yanındayım.';
  }

  @override
  String get gameNameQuest => 'Zado\'nun Macerası';

  @override
  String get gameBlurbQuest => 'Koş, boşlukların ve dikenlerin üstünden atla, düşmanları ez, tohum topla';

  @override
  String questTitle(String name) {
    return '$name Macerası';
  }

  @override
  String questHint(String name) {
    return '$name zıplasın diye ekrana dokun, daha yükseğe zıplamak için basılı tut';
  }

  @override
  String questOver(String name) {
    return '$name kalbi kalmadı';
  }

  @override
  String questLevel(int level) {
    return 'Bölüm $level';
  }

  @override
  String questLivesSemantics(int count) {
    return 'Kalp $count';
  }

  @override
  String get questMoveLeft => 'Yavaşla';

  @override
  String get questMoveRight => 'Hızlan';

  @override
  String get petPlayButton => 'Onunla oyna';

  @override
  String petPlayedLine(int score) {
    return 'Oynadık, $score yakaladım!';
  }

  @override
  String ballGameTitle(String name) {
    return '$name ile oyna';
  }

  @override
  String get ballGameHint => 'Top kaçmadan yakala!';

  @override
  String ballGameClock(int n) {
    return '$n sn';
  }

  @override
  String ballVerdict0(String name) {
    return '$name tekrar oynamayı bekliyor';
  }

  @override
  String ballVerdict1(String name) {
    return 'Güzel! $name mutlu';
  }

  @override
  String ballVerdict2(String name) {
    return 'Bravo! $name havalara uçtu';
  }

  @override
  String ballVerdict3(String name) {
    return 'Efsane! $name inanamıyor';
  }

  @override
  String get savingsSceneWaiting => 'Fonların toplanıyor, bir saniye…';

  @override
  String get savingsSceneEmpty => 'Henüz fon yok. İlkini aç, seninle sayayım.';

  @override
  String savingsSceneProgress(int done, int total) {
    return '$total fonun $done tanesi tamam, devam et.';
  }

  @override
  String get savingsSceneAllDone => 'Tüm fonlar tamam. Hepinize aferin!';

  @override
  String get aiSceneWaiting => 'İşlemlerin okunuyor ve rapor yazılıyor, bir saniye…';

  @override
  String aiSceneEmpty(int count) {
    return '3 giderin $count tanesi kaydedildi. Devam et, seninle analiz edeyim.';
  }

  @override
  String get aiSceneResult => 'Rapor hazır. İşte bulduklarım.';

  @override
  String get nearbySceneWaiting => 'Etrafına bakılıyor, bir saniye…';

  @override
  String get nearbySceneEmpty => 'Şu anda yakınında bir şey yok. Konumunu ayarla, bakayım.';

  @override
  String nearbySceneResult(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Yakınında $count dükkan bulundu.',
      one: 'Yakınında 1 dükkan bulundu.',
    );
    return '$_temp0';
  }

  @override
  String get scanSceneWaiting => 'Fişin okunuyor, bir saniye…';

  @override
  String get scanSceneEmpty => 'Kağıdı seçemiyorum. Tekrar fotoğrafla, seninleyim.';

  @override
  String get scanSceneResult => 'Okudum. Tutarı ve kategoriyi kontrol et, buradayım.';

  @override
  String get supportSceneWaiting => 'Zad hakkında ne istersen sor, seninleyim.';

  @override
  String get supportSceneChatting => 'Benimle devam et. Bir yere varamazsak destek ekibiyle konuş.';

  @override
  String get supportSceneTicketSent => 'Mesajın destek ekibine ulaştı. E-postayla yanıt verecekler.';

  @override
  String get marketScenePicking => 'Ülkeni seç, lehçeyi ve para birimini ayarlayayım.';

  @override
  String get marketScenePicked => 'Tamam. Devam\'a dokun, seninleyim.';

  @override
  String get bankSceneNotGranted => 'Banka bildirimlerini okumama izin ver, harcamalarını kaydedeyim.';

  @override
  String get bankSceneSilent => 'Açık • ilk bildirim bekleniyor.';

  @override
  String get bankSceneStalled => 'Banka mesajlarını okumanın yeniden açılması gerekiyor. Erişimi kapatıp tekrar aç.';

  @override
  String get bankSceneFlowing => 'Banka mesajları geliyor, seninle kaydediyorum.';

  @override
  String get bankSceneGuideStep => 'Adım adım, seninleyim. Bunu yalnızca bir kez açacaksın.';

  @override
  String get budgetSuggestionSceneIdle => 'Gerçekte harcadığına daha yakın bir bütçe hesapladım. Uygulamak ister misin?';

  @override
  String get budgetSuggestionSceneApplied => 'Uygulandı. Bütçen güncellendi.';

  @override
  String get budgetSuggestionSceneDismissed => 'Peki, olduğu gibi bıraktık.';

  @override
  String get affiliateSuggestionSceneConsent => 'Bitenler için alternatif önerebilirim. Karar senin.';

  @override
  String get affiliateSuggestionSceneBrowsing => 'Bunlar bitirdiklerinin alternatifleri. Sana uyanı seç.';

  @override
  String get chefSceneToss => 'Hop! Havada çevirdim';

  @override
  String get chefSceneTaste => 'Hmm... bir tutam tuz lazım';

  @override
  String get chefScenePot => 'Tencere fokurduyor... harika kokuyor';

  @override
  String get chefSceneZadoLabel => 'Aşçı Zado';

  @override
  String get chefScenePotLabel => 'Şefin tenceresi';

  @override
  String get chefCookStart => 'Zado ile birlikte pişir';

  @override
  String get chefCookNext => 'İleri';

  @override
  String get chefCookBack => 'Geri';

  @override
  String get chefCookFinish => 'Pişirmeyi bitirdik';

  @override
  String get chefCookExit => 'Pişirmeden çık';

  @override
  String get chefCookIngredients => 'Malzemeleri hazırla';

  @override
  String get chefCookTimerStart => 'Zamanlayıcıyı başlat';

  @override
  String get chefCookTimerStop => 'Zamanlayıcıyı durdur';

  @override
  String get chefCookTimerDone => 'Süre doldu';

  @override
  String chefCookTimerLeft(String time) {
    return '$time kaldı';
  }

  @override
  String chefCookPotLabel(int n, int total) {
    return 'Tencere: $total malzemenin $n tanesi içinde';
  }

  @override
  String get chefCookStarsLabel => 'Aşçıya üç yıldız';

  @override
  String chefCookStepOf(int n, int total) {
    return 'Adım $n/$total';
  }

  @override
  String get chefPicksTitle => 'Şefin seçimleri';

  @override
  String get chefPicksSub => 'Kilerinden, zevkinden ve günün gündeminden';

  @override
  String chefPicksFamily(int n) {
    return '$n kişilik bir eve göre';
  }

  @override
  String chefPickExpiring(String items) {
    return '$items yakında bozulacak, kullan';
  }

  @override
  String chefPickPantry(String items) {
    return 'Sende $items var';
  }

  @override
  String get chefPickTrend => 'Bugün gündemde';

  @override
  String chefPickTrendItem(String item) {
    return 'Bugün herkes $item alıyor';
  }

  @override
  String get chefPickLiked => 'Daha önce beğenmiştin';

  @override
  String get chefPickDefault => 'Şefin bugünkü seçimi';

  @override
  String chefPickMissing(String items) {
    return 'Eksik: $items';
  }

  @override
  String chefChipAdd(String name) {
    return '$name ürününü alışveriş listesine ekle';
  }

  @override
  String chefChipAdded(String name) {
    return '$name listede';
  }

  @override
  String get chefSecretLocked => 'Şefin sırrını açmak için dokun';

  @override
  String get chefSecretOpened => 'Şefin sırrı açık';

  @override
  String get chefStuckButton => 'Bir yerde takıldın mı?';

  @override
  String get chefStuckField => 'Bu adım hakkında sor';

  @override
  String get chefStuckSend => 'Zado\'ya sor';

  @override
  String get chefStuckCancel => 'Vazgeç';

  @override
  String get chefStuckClose => 'Kapat';

  @override
  String get chefStuckRetry => 'Tekrar dene';

  @override
  String get chefStuckFailed => 'Zado bu sefer yanıtlayamadı. Tekrar dene.';

  @override
  String get chefStuckBusy => 'Zado hâlâ başka bir soruyu yanıtlıyor. Biraz bekle.';

  @override
  String get chefStuckLocked => 'Bugünkü soru sınırına ulaştın. Yarın devam ederiz.';

  @override
  String get chefStuckWait1 => 'Zado tencereyi karıştırıp düşünüyor…';

  @override
  String get chefStuckWait2 => 'Şefin defterine bakılıyor…';

  @override
  String get chefStuckWait3 => 'Bir saniye, yanıt geliyor. Gözün tencerede olsun.';

  @override
  String get chefStuckWait4 => 'Tadılıyor ve tuzu ayarlanıyor…';

  @override
  String get chefStuckSaid => 'Zado diyor ki';

  @override
  String get tasbihaHomeNudge => 'Bugün henüz tesbih yok, birlikte bir tane çekelim';

  @override
  String get shopTitle => 'Eksiklerini al';

  @override
  String get shopSub => 'Amazon\'dan ve yakınındaki dükkanlardan tek dokunuşla';

  @override
  String get shopOrder => 'Sipariş et';

  @override
  String get shopNearbyTitle => 'Yakınında';

  @override
  String get shopKindMarket => 'Market';

  @override
  String get shopKindPharmacy => 'Eczane';

  @override
  String get parentReportTitle => 'Haftalık rapor';

  @override
  String get parentReportSubtitle => 'Her alışveriş değil, her çocuk için bir özet.';

  @override
  String get parentReportSceneWaiting => 'Haftalık raporlar getiriliyor…';

  @override
  String get parentReportSceneEmpty => 'Henüz rapor yok. Her hafta bir tane gelir.';

  @override
  String get parentReportSceneReady => 'Haftalık raporlar geldi.';

  @override
  String get parentReportChildFallback => 'Çocuk';

  @override
  String parentReportSpent(String amount) {
    return 'Harcanan: $amount';
  }

  @override
  String parentReportTxCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count alışveriş',
      one: '1 alışveriş',
    );
    return '$_temp0';
  }

  @override
  String parentReportTopCategory(String name) {
    return 'En çok harcanan kategori: $name';
  }

  @override
  String parentReportDeltaUp(String pct) {
    return 'Geçen haftadan %$pct fazla';
  }

  @override
  String parentReportDeltaDown(String pct) {
    return 'Geçen haftadan %$pct az';
  }

  @override
  String get parentReportDeltaFlat => 'Geçen haftayla aynı';

  @override
  String get parentReportDeltaNone => 'Karşılaştırılacak önceki hafta yok';

  @override
  String parentReportLimitExceeded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Günlük limit $count gün aşıldı',
      one: 'Günlük limit 1 gün aşıldı',
    );
    return '$_temp0';
  }

  @override
  String parentReportWeekOf(String date) {
    return '$date haftası';
  }

  @override
  String get parentReportEarlier => 'Önceki haftalar';

  @override
  String get txHeroExpense => 'Ne harcadığını söyle, bakiye ona göre güncellensin';

  @override
  String get txHeroIncome => 'Yeni gelir mi? Kaydet, bakiye artsın';

  @override
  String get txHeroEdit => 'Düzeltilmesi gerekeni düzelt';

  @override
  String get groceryHeroLine => 'Kileri doldurmak için aldıklarını seç';

  @override
  String get proposalsTitle => 'Onayına ihtiyaç var';

  @override
  String get proposalsHeroLine => 'Sen karar vermeden hiçbir şey sayılmaz';

  @override
  String get proposalsLoading => 'İstekler kontrol ediliyor';

  @override
  String get proposalsLoadingHint => 'Bir saniye.';

  @override
  String get oblHeroLine => 'Bir kez ekle, Zad tarihini gözünde tutsun';

  @override
  String get familyLoading => 'Ailenin verileri yükleniyor…';

  @override
  String get morningDigestTitle => 'Sabah özeti';

  @override
  String get morningDigestToday => 'Bugün';

  @override
  String get morningDigestYesterday => 'Dün';

  @override
  String get adOrPremiumSubscribe => 'Premium\'a geç';

  @override
  String get familyLoungeTitle => 'Aile oturma odası';

  @override
  String get familyLoungeInventory => 'Kiler ürünleri';

  @override
  String get familyLoungeMedicines => 'Görebildiğin ilaçlar';

  @override
  String get familyLoungeChores => 'Açık görevler';

  @override
  String get familyLoungeAdults => 'Evdeki yetişkinler';

  @override
  String get familyLoungeBudget => 'Toplam aile bütçesi';

  @override
  String get familyLoungeRealAvailable => 'Ailenin elindeki';

  @override
  String familyLoungeReservedValue(String available, String reserved) {
    return '$available ($reserved ayrıldı)';
  }

  @override
  String get memberScoreLabel => 'Tamamlanan';

  @override
  String get memberTasksLabel => 'Görevler';

  @override
  String get memberTreesLabel => 'Ağaçlar';

  @override
  String get memberRoleAdmin => 'Aile yöneticisi';

  @override
  String get memberRoleChild => 'Çocuk';

  @override
  String get memberRoleMember => 'Üye';

  @override
  String get familyReportTile => 'Aile raporu';

  @override
  String get familyAddWho => 'Kimi ekliyorsun?';

  @override
  String get familyAddKindDad => 'Baba';

  @override
  String get familyAddKindMom => 'Anne';

  @override
  String get familyAddKindSon => 'Oğul';

  @override
  String get familyAddKindDaughter => 'Kız çocuk';

  @override
  String get familyAddKindElder => 'Büyükler';

  @override
  String get choreAssignMinor => '18 yaşından küçükler görev veremez.';

  @override
  String get choreAssignNotAllowed => 'Görevi yalnızca aile yöneticisi veya üyeyi davet eden kişi atayabilir.';

  @override
  String get choreAssignInvalidTitle => 'Görevin adını yaz (en çok 120 karakter).';

  @override
  String get choreAssignFailed => 'Görev atanmadı. Tekrar dene.';

  @override
  String choreAssignMessage(String assigner, String assignee, String title) {
    return '$assigner, $assignee kişisinden şunu yapmasını istedi: $title';
  }

  @override
  String get choreRespondNotYours => 'Bu görev başkasının.';

  @override
  String get choreRespondNotPending => 'Bu göreve zaten yanıt verilmiş.';

  @override
  String get choreRespondFailed => 'Yanıtın kaydedilemedi. Tekrar dene.';

  @override
  String get choreSuggestFailed => 'Zad\'ın önerisi şu anda alınamadı.';

  @override
  String get memberTraitsNotAllowed => 'Bunu yalnızca yönetici veya üyeyi davet eden düzenleyebilir.';

  @override
  String get memberTraitsFailed => 'Kaydedilemedi. Tekrar dene.';

  @override
  String get memberTraitsSaved => 'Üye bilgileri kaydedildi.';

  @override
  String choreCardAssignee(String name) {
    return 'Atanan: $name';
  }

  @override
  String choreCardMinutes(String minutes) {
    return '$minutes dk';
  }

  @override
  String get choreStatusPending => 'Yanıt bekliyor';

  @override
  String get choreStatusAccepted => 'Kabul edildi';

  @override
  String get choreStatusRejected => 'Reddedildi';

  @override
  String get choreStatusDone => 'Tamamlandı';

  @override
  String get choreCardGone => 'Bu görev iptal edildi.';

  @override
  String choreCardReason(String reason) {
    return 'Neden: $reason';
  }

  @override
  String get choreAccept => 'Kabul et';

  @override
  String get choreReject => 'Reddet';

  @override
  String get choreRejectReasonLabel => 'Neden (isteğe bağlı)';

  @override
  String get choreRejectConfirm => 'Görevi reddet';

  @override
  String get choreUndoAssign => 'Atamayı geri al';

  @override
  String memberAssignAction(String name) {
    return '$name kişisine görev ver';
  }

  @override
  String get memberAssignSheetTitle => 'Görev ata';

  @override
  String get memberAssignTitleLabel => 'Görev adı';

  @override
  String get memberAssignSuggest => 'Zad öneriyor';

  @override
  String get memberAssignSuggestHint => 'Zad üyeleri yük ve zevke göre sıralar; kararı sen verirsin.';

  @override
  String get memberAssignNoMembers => 'Sıralanacak üye yok.';

  @override
  String get memberAssignWho => 'Atanan';

  @override
  String get memberAssignSend => 'Ata';

  @override
  String get memberAssignTitleFirst => 'Önce görevin adını yaz.';

  @override
  String get memberTraitsAction => 'Üye bilgileri';

  @override
  String get memberTraitsKindLabel => 'Yakınlık';

  @override
  String get memberTraitsBirthYear => 'Doğum yılı (isteğe bağlı)';

  @override
  String get memberTraitsSave => 'Kaydet';

  @override
  String get memberKindNone => 'Belirtilmemiş';

  @override
  String get memberKindParent => 'Anne/baba';

  @override
  String get memberKindSpouse => 'Eş';

  @override
  String get memberKindChild => 'Çocuk';

  @override
  String get memberKindElder => 'Büyükanne/büyükbaba';

  @override
  String get memberKindRelative => 'Akraba';

  @override
  String get memberKindOther => 'Diğer';

  @override
  String get choreUndoAnswered => 'Bu atamaya yanıt verildi veya tamamlandı, geri alınamaz.';

  @override
  String get choreUndoFailed => 'Atama geri alınamadı. Tekrar dene.';

  @override
  String get profileTabTasks => 'Görevler';

  @override
  String get profileTabTrees => 'Ağaçlar';

  @override
  String get profileTabAbout => 'Hakkında';

  @override
  String profileDoneTitle(String count) {
    return 'Tamamlanan ($count)';
  }

  @override
  String profileUpcomingTitle(String count) {
    return 'Yaklaşan ($count)';
  }

  @override
  String get profileDoneEmpty => 'Henüz tamamlanan yok.';

  @override
  String get profileUpcomingEmpty => 'Yaklaşan bir şey yok.';

  @override
  String profileTasksWithZad(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 've Zad ile $count görev daha',
    );
    return '$_temp0';
  }

  @override
  String get profileTreesEmpty => 'Henüz tesbih ağacı yok. İlk tesbih bir ağaç diker.';

  @override
  String profileResponsibleBy(String name) {
    return '$name ilgileniyor';
  }

  @override
  String profileAge(String age) {
    return '$age yaşında';
  }

  @override
  String get profileScoreHint => 'Puan = görevler ve yükümlülükler, yetişkinin birikim hedefi ve tesbih. Asla parayla karşılaştırılmaz.';

  @override
  String get profileScoreNone => 'Henüz sayılacak bir şey yok. İlk görev puanı başlatır.';

  @override
  String profileReward(String amount) {
    return 'Ödül: $amount';
  }

  @override
  String get profileSpendLimit => 'Harcama limiti';

  @override
  String get profileEdit => 'Düzenle';

  @override
  String get profileDaily => 'Günlük';

  @override
  String get profileWeekly => 'Haftalık';

  @override
  String get profileChildModeTitle => 'Çocuk modu';

  @override
  String get profileChildModeNeedsConsent => 'Bu kişi yetişkin; çocuk moduna yalnızca kendisi onay verebilir.';

  @override
  String get profileRoleTitle => 'Ailedeki rolü';

  @override
  String get profileRemove => 'Aileden çıkar';

  @override
  String profileRemoveAsk(String name) {
    return '$name aileden çıkarılsın mı?';
  }

  @override
  String get profileRemoveYes => 'Çıkar';

  @override
  String get profileReportAction => 'Aile raporu PDF';

  @override
  String get profileRetry => 'Tekrar dene';

  @override
  String get familyAddBirthYear => 'Doğum yılı (isteğe bağlı)';

  @override
  String get familyAddResponsible => 'Kodla katıldığında, onu davet eden ve ilgilenen sen olarak kaydedilirsin; türü ve yaşı da onunla birlikte kaydedilir.';

  @override
  String get familyAddChildNote => 'Çocuklar para öğeleri olmadan katılır ve onları sen takip edersin.';

  @override
  String profilePercent(String value) {
    return '%$value';
  }

  @override
  String get familyAddBirthYearBad => 'Bu yıl geçerli değil. 2012 gibi dört rakam kullan.';

  @override
  String get undoChoreAnswered => 'Bu göreve zaten yanıt verilmiş veya görev bitmiş, geri alınamaz.';

  @override
  String get undoChoreFinal => 'Bir görevi kabul etmek veya reddetmek kesindir, geri alınamaz.';

  @override
  String get familyAddPrepareFailed => 'Davet gönderildi ama tür ve yıl kaydedilmedi. Katıldıktan sonra profilden ekleyebilirsin.';

  @override
  String get brainWeekTitle => 'Bu hafta ne öğrendim';

  @override
  String get brainWeekSubtitle => 'Zad\'ın son 7 günde senin hakkında öğrendikleri. Yanlış olanı geri al.';

  @override
  String get brainWeekEmptyTitle => 'Henüz yeni bir şey öğrenilmedi';

  @override
  String get brainWeekEmptyBody => 'Zad ile konuştukça ya da evinden bahsettikçe, ne anladığı burada görünür.';

  @override
  String get brainDecisionsTitle => 'Geri alabileceğin kararlar';

  @override
  String get brainDecisionsSubtitle => 'Zad\'ın son 7 günde kaydettiği veya değiştirdikleri. Geri almak eski haline döndürür.';

  @override
  String get brainDecisionsEmptyTitle => 'Bu hafta karar yok';

  @override
  String get brainDecisionsEmptyBody => 'Zad\'ın senin için kaydettiği veya değiştirdiği her şey burada görünür ve geri alabilirsin.';

  @override
  String get brainWeekFailedTitle => 'Zad\'ın haftası yüklenemedi';

  @override
  String get brainWeekFailedBody => 'Bağlantını kontrol edip tekrar dene.';

  @override
  String get brainWeekRetry => 'Tekrar dene';

  @override
  String get brainWeekUndo => 'Geri al';

  @override
  String get brainWeekUndone => 'Geri alındı';

  @override
  String get brainWeekNotUndoable => 'Geri alınamaz';

  @override
  String brainWeekUndoConfirmTitle(String label) {
    return '\"$label\" geri alınsın mı?';
  }

  @override
  String get brainWeekUndoConfirmBody => 'Zad değişiklikten önceki haline döndürecek. Geri almayı geri alamazsın.';

  @override
  String get brainWeekUndoKeep => 'Bekle';

  @override
  String brainWeekUndoDone(String label) {
    return '\"$label\" geri alındı';
  }

  @override
  String brainWeekShowAll(int count) {
    return 'Tümünü göster ($count)';
  }

  @override
  String get brainWeekShowLess => 'Daha az göster';

  @override
  String get brainLabCardTitle => 'Zad\'ın laboratuvarı';

  @override
  String get brainLabCardBody => 'Karar vermeden önce dene';

  @override
  String get brainLabEyebrow => 'Gerçek verilerinle deneyler';

  @override
  String get brainLabState => 'Yalnızca hesaplama, hiçbir şey değişmez';

  @override
  String get brainLabNotAllowedTitle => 'Laboratuvar yetişkinler içindir';

  @override
  String get brainLabNotAllowedBody => 'Bu rakamlar evin yetişkinlerine aittir.';

  @override
  String get brainLabFailedTitle => 'Hesaplanamadı';

  @override
  String get brainLabFailedBody => 'Bağlantını kontrol edip birazdan tekrar dene.';

  @override
  String get brainLabResTitle => 'Evin bunu kaldırır mı?';

  @override
  String get brainLabResBody => 'Bir kez ya da her ay ödeyeceğin bir tutar gir; Zad evinin gerçek geçmişinden 6 ay boyunca hesaplasın.';

  @override
  String get brainLabResOneTime => 'Tek seferlik tutar';

  @override
  String get brainLabResMonthly => 'Aylık tutar';

  @override
  String get brainLabResRun => 'Hesapla';

  @override
  String get brainLabResNeedAmount => 'Önce bir tutar gir';

  @override
  String get brainLabResNoHistoryTitle => 'Henüz yeterli hareket yok';

  @override
  String get brainLabResNoHistoryBody => 'Önce biraz gelir ve harcama kaydet, Zad hesaplasın.';

  @override
  String get brainLabVerdictAffordable => 'Rahatça karşılayabilirsin';

  @override
  String get brainLabVerdictTight => 'Sıkışık olacak ama eksiye düşmeyeceksin';

  @override
  String get brainLabVerdictNot => 'Karşılayamazsın: bakiye sıfırın altına iniyor';

  @override
  String brainLabResFirstNegative(String month) {
    return 'Bakiye ilk kez $month ayında sıfırın altına iniyor';
  }

  @override
  String brainLabResLowest(String amount, String month) {
    return 'En düşük bakiye: $month ayında $amount';
  }

  @override
  String brainLabResPayback(int months) {
    return 'Aylık fazla bunu $months ayda geri öder';
  }

  @override
  String brainLabResDailyCut(String amount) {
    return 'Başa baş olmak için günde $amount biriktirmen gerekir';
  }

  @override
  String get brainLabResLowHistory => 'İki aydan az geçmiş var, bu yüzden yaklaşık bir sonuç';

  @override
  String get brainLabResFits => 'Bu dönem: fark etmeden karşılanır';

  @override
  String get brainLabResNoticeable => 'Bu dönem: biraz hissedersin';

  @override
  String get brainLabResHeavy => 'Bu dönem: kalanın üzerinde ağır bir yük';

  @override
  String get brainLabResOver => 'Bu dönem: kullanılabilir olandan fazla';

  @override
  String get brainLabBasketTitle => 'En ucuz sepet';

  @override
  String get brainLabBasketBody => 'Zad, insanların bildirdiği fiyatlardan en düşük toplam için alışveriş listeni mağazalara böler.';

  @override
  String get brainLabBasketRun => 'Listemden hesapla';

  @override
  String get brainLabBasketEmptyTitle => 'Alışveriş listen boş';

  @override
  String get brainLabBasketEmptyBody => 'Listeye bir şeyler ekle ve geri gel.';

  @override
  String get brainLabBasketNoPricesTitle => 'Yeterli güvenilir fiyat yok';

  @override
  String get brainLabBasketNoPricesBody => 'Zad bir fiyatı yalnızca en az üç ev bildirdiğinde söyler.';

  @override
  String brainLabBasketTotal(String amount) {
    return 'Toplam: $amount';
  }

  @override
  String brainLabBasketLine(String item, int qty, String amount) {
    return '$item x $qty: $amount';
  }

  @override
  String brainLabBasketUnavailable(String items) {
    return '$items için güvenilir fiyat yok';
  }

  @override
  String get brainLabBasketThin => 'Az fiyat var, bu yüzden karşılaştırma yaklaşık';

  @override
  String get brainLabChoreTitle => 'Kim ne yapıyor';

  @override
  String get brainLabChoreBody => 'Zad açık görevleri herkesin zamanına ve zevkine göre paylaştırmayı önerir. Kararı sen verirsin.';

  @override
  String get brainLabChoreRun => 'Paylaşım öner';

  @override
  String get brainLabChoreApply => 'Paylaşımı uygula';

  @override
  String get brainLabChoreApplied => 'Uygulandı. Fikrin değişirse yukarıdaki \"Geri alabileceğin kararlar\" altında bulursun.';

  @override
  String get brainLabChoreNoFamily => 'Paylaşım bir aile içindir. Önce Ailem bölümünden üye ekle.';

  @override
  String get agentToolFamilyChorePlanApply => 'Aile görev paylaşımı';

  @override
  String get balanceCardOwnLabel => 'Şu anki bakiyen';

  @override
  String balanceCardFreeLine(String free, String currency) {
    return 'Serbest harcama: $free $currency';
  }

  @override
  String monthlyLimitSpentCounted(String amount) {
    return 'Harcanan, bakiyede sayıldı · $amount';
  }

  @override
  String get monthlyLimitCycleTransactions => 'Bu dönemin işlemleri';

  @override
  String balanceCardSemantics(String balance, String free, String currency, int days) {
    return 'Bakiyen $balance $currency, serbest harcama $free $currency, $days gün kaldı';
  }

  @override
  String get stockSignalsCardTitle => 'Evinin rakamları';

  @override
  String get trackRecordCardTitle => 'Zad ne kadar haklıydı';

  @override
  String get trackRecordCardBody => 'Ne kadar doğru, ardından ne oldu';

  @override
  String get trackRecordEyebrow => 'Rakamlarla';

  @override
  String get trackRecordTitle => 'Zad ne kadar haklıydı';

  @override
  String get trackRecordState => 'Gerçekte olanlardan sayıldı';

  @override
  String get trackAccuracyTitle => 'Hafıza doğruluğu (son 90 gün)';

  @override
  String get trackAccuracyNone => 'Zad henüz hatırladığı bir şeyi kontrol etmeni istemedi.';

  @override
  String trackAccuracyFew(int answered, int asked) {
    return '$asked sorudan $answered tanesini yanıtladın. Yüzde için çok az.';
  }

  @override
  String trackAccuracyScore(int pct, int yes, int answered) {
    return '%$pct doğru ($answered yanıttan $yes tanesi)';
  }

  @override
  String get trackOutcomesTitle => 'Zad\'ın mesajlarının ardından olanlar (son 60 gün)';

  @override
  String get trackOutcomesNone => 'Henüz sonucu sayılan bir mesaj yok.';

  @override
  String trackOutcomeCounts(int sent, int replied, int acted, int dismissed) {
    return 'Gönderilen $sent · bir gün içinde yanıtlanan $replied · harekete geçilen $acted · kapatılan $dismissed';
  }

  @override
  String trackKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(
      kind,
      {
        'bill_reminder': 'Fatura hatırlatması',
        'car_reminder': 'Araba hatırlatması',
        'goal_review': 'Hedef incelemesi',
        'habit_budget': 'Alışkanlık bütçesi',
        'habit_trial': 'Alışkanlık denemesi',
        'habit_trial_result': 'Alışkanlık denemesi sonucu',
        'home_weekly_digest': 'Haftalık özet',
        'listener_gap_alert': 'Banka bildirimlerinin açılması gerekiyor',
        'med_followup': 'İlaç takibi',
        'memory_check': 'Hafıza kontrolü',
        'pet_call': 'Yol arkadaşı çağrısı',
        'predicted_shortage': 'Yakında bitecek',
        'restock_link': 'Yeniden alım bağlantısı',
        'spend_forecast': 'Harcama tahmini',
        'spending_ahead': 'Ayın önünde giden harcama',
        'warranty_reminder': 'Garanti hatırlatması',
        'other': 'Diğer mesajlar',
      },
    );
    return '$_temp0';
  }

  @override
  String get trackTrendsTitle => 'Ülkende gündemde';

  @override
  String get trackTrendsNone => 'Şu anda doğrulanmış gündem videosu yok.';

  @override
  String trackTrendSource(String platform) {
    return '$platform üzerinde bir video';
  }

  @override
  String get trackTrendOpenFailed => 'Bağlantı açılamadı.';

  @override
  String get trackLoadFailed => 'Sunucudan yüklenemedi.';

  @override
  String get stockSignalsCardBody => 'Kiler, ilaç, fiyatlar ve faturalar';

  @override
  String get stockSignalsEyebrow => 'Kaynağıyla birlikte sunucudan rakamlar';

  @override
  String get stockSignalsState => 'Yalnızca hesaplama. Sen dokunmadan hiçbir şey değişmez';

  @override
  String get stockSignalsNotAllowedTitle => 'Bu rakamlar yetişkinler içindir';

  @override
  String get stockSignalsNotAllowedBody => 'Bunlar evdeki yetişkinlerin kiler ve para rakamlarıdır.';

  @override
  String get stockSignalsFailedTitle => 'Rakamlar gelmedi';

  @override
  String get stockSignalsFailedBody => 'Bağlantını kontrol edip birazdan tekrar dene.';

  @override
  String get stockSignalsRetry => 'Tekrar dene';

  @override
  String get stockSignalsChannelFailed => 'Bu bölüm okunamadı; bu, gösterilecek bir şey olmadığı anlamına gelmez. Birazdan tekrar dene.';

  @override
  String get stockSignalsSugTitle => 'Günün önerileri';

  @override
  String stockSignalsSugBody(int count) {
    return 'Zad seni sıkmamak için günde en çok $count öneri gösterir. Biten ilaç her zaman görünür.';
  }

  @override
  String get stockSignalsSugEmpty => 'Bugün öneri yok: hiçbir şey azalmıyor.';

  @override
  String stockSignalsSugHeld(int count) {
    return 'Seni sıkmamak için $count öneri daha sonraya bekletildi';
  }

  @override
  String get stockSignalsSugAdd => 'Listeye ekle';

  @override
  String get stockSignalsOnList => 'Listede';

  @override
  String stockSignalsAdded(String name) {
    return '$name listeye eklendi';
  }

  @override
  String stockSignalsAlready(String name) {
    return '$name zaten listede';
  }

  @override
  String get stockSignalsUndo => 'Geri al';

  @override
  String stockSignalsUndone(String name) {
    return '$name listeden çıkarıldı';
  }

  @override
  String get stockSignalsAddFailed => 'Eklenemedi. Tekrar dene.';

  @override
  String get stockSignalsOut => 'Bitti';

  @override
  String get stockSignalsSoon => 'Bitiyor';

  @override
  String get stockSignalsMedOut => 'İlaç bitti';

  @override
  String get stockSignalsMedSoon => 'İlaç bitiyor';

  @override
  String get stockSignalsEssential => 'Gerekli';

  @override
  String get stockSignalsRegular => 'Olağan';

  @override
  String get stockSignalsStockTitle => 'Kiler: biten veya bitmek üzere olanlar';

  @override
  String get stockSignalsStockBody => 'Tahmine değil, evinin alışveriş döngüsüne göre. Gerekli: sık aldığın ya da temel olarak işaretlediğin; kalanı akla geldikçe alınır.';

  @override
  String get stockSignalsStockEmpty => 'Kilerdeki her şey yerinde. Hiçbir şey bitmiyor.';

  @override
  String get stockSignalsMedTitle => 'İlaç: doza ve süreye göre';

  @override
  String get stockSignalsMedBody => 'Stok ÷ günlük doz × doz başına birim; genel bir tüketim oranı değil.';

  @override
  String get stockSignalsMedEmpty => 'Her ilacın bir haftadan fazla stoku var.';

  @override
  String stockSignalsMedDays(int days) {
    return '$days gün yeter';
  }

  @override
  String get stockSignalsMedNoForecast => 'Tahmin yok';

  @override
  String get stockSignalsMedAsNeeded => 'Doz programı olmayan, gerektikçe kullanılan; bu yüzden ne zaman biteceğini tahmin etmiyoruz.';

  @override
  String get stockSignalsTrendsTitle => 'Evler bugün ne alıyor';

  @override
  String get stockSignalsTrendsBody => '5 veya daha fazla evden toplanmış rakamlar. Bir tanımdır, alışveriş tavsiyesi değil.';

  @override
  String get stockSignalsTrendsEmpty => 'Bugün alışverişte sıçrama yok.';

  @override
  String stockSignalsTrendLine(String item, int count) {
    return '$item: bugün $count alım';
  }

  @override
  String get stockSignalsAudTitle => 'Eksiğin olan nerede?';

  @override
  String get stockSignalsAudBody => 'Son 90 günde insanların bildirimlerine göre ürünün mağazada bulunma olasılığı.';

  @override
  String get stockSignalsAudEmpty => 'Eksiğin olan ürünler hakkında henüz yeterli bildirim yok.';

  @override
  String stockSignalsAudLine(String item, String store, int pct) {
    return '$item: $store, %$pct';
  }

  @override
  String get stockSignalsPriceTitle => 'Yükselen fiyatlar';

  @override
  String get stockSignalsPriceBody => 'Son 14 günün ortancası, önceki 15 ile 60 gün arasının ortancasına karşı.';

  @override
  String get stockSignalsPriceEmpty => 'Hiçbir ürünün fiyatı belirgin şekilde yükselmedi.';

  @override
  String stockSignalsPriceLine(String item, int pct, String before, String recent) {
    return '$item: +%$pct ($before → $recent)';
  }

  @override
  String stockSignalsPriceSource(int recent, int before) {
    return '$recent yeni ve $before önceki bildirimden (her tarafta en az 3)';
  }

  @override
  String get stockSignalsBillTitle => 'Geçen yıla göre faturalar';

  @override
  String get stockSignalsBillBody => 'Geçen yılın aynı ayı, gerçek rakamlar. Mevsimlik tahmin ölçülene kadar kapalı.';

  @override
  String get stockSignalsBillEmpty => 'Bu ay veya geçen ay hizmet faturası yok.';

  @override
  String stockSignalsBillLine(String label, String month, String amount) {
    return '$label $month: $amount';
  }

  @override
  String stockSignalsBillVs(String last, int pct) {
    return 'Geçen yılın aynı ayı $last: %$pct';
  }

  @override
  String get stockSignalsBillNoLastYear => 'Karşılaştırılacak geçen yılın aynı ayından fatura yok.';

  @override
  String get agentToolStockSuggestionAdd => 'Listeye bir öneri ekledi';

  @override
  String get chefJourneyStock => 'Kiler';

  @override
  String get chefJourneyAsk => 'Fikirler';

  @override
  String get chefJourneyCook => 'Pişir';

  @override
  String chefJourneyStepLabel(int n, String name) {
    return 'Aşama $n/3: $name';
  }

  @override
  String chefCookNowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Kilerinden $count yemek hazır',
      one: 'Kilerinden 1 yemek hazır',
    );
    return '$_temp0';
  }

  @override
  String get familyStockTitle => 'Ev stoku';

  @override
  String get familyStockItems => 'Stoktaki ürünler';

  @override
  String get familyStockLow => 'Azalıyor';

  @override
  String get familyStockOut => 'Bitti';

  @override
  String get familyStockExpiring => 'Bir hafta içinde tarihi doluyor';

  @override
  String get familyStockLowListTitle => 'Bitmeye en yakın olanlar';

  @override
  String get familyStockEmpty => 'Stok henüz boş. Evde herhangi birinin eklediği ilk ürün burada görünür.';

  @override
  String get remoteMemberTitle => 'Uzaktan';

  @override
  String get remoteBadge => 'Uzakta';

  @override
  String get remoteAskAction => 'İzin iste';

  @override
  String get remoteAskPending => 'İstek gönderildi. Yanıtı bekleniyor.';

  @override
  String get remoteAskSent => 'İsteğin gönderildi. Bildirim alacak.';

  @override
  String get remoteAskFailed => 'İstek gönderilemedi. Tekrar dene.';

  @override
  String get remoteStockTitle => 'Onun stoku';

  @override
  String get remoteStockEmpty => 'Onun tarafında henüz kayıtlı ürün yok.';

  @override
  String get remoteMedicinesTitle => 'Onun ilaçları';

  @override
  String get remoteSpendingTitle => 'Onun son 30 günlük harcaması';

  @override
  String get remoteLockedMedicines => 'İlaçlarını görebilmen için önce onayı gerekiyor.';

  @override
  String get remoteLockedSpending => 'Harcamasını görebilmen için önce onayı gerekiyor.';

  @override
  String familyStockLowItem(String name, int qty) {
    return '$name: $qty kaldı';
  }

  @override
  String remoteMedicinesLine(int active, int missed) {
    return '$active ilaç kullanımda, bu hafta $missed doz kaçırıldı';
  }

  @override
  String remoteMedicinesLowLine(int count) {
    return '$count ilaç neredeyse bitti';
  }

  @override
  String remoteStockLine(int items, int low) {
    String _temp0 = intl.Intl.pluralLogic(
      items,
      locale: localeName,
      other: '$items ürün, $low tanesi azalıyor',
      one: '$items ürün, $low tanesi azalıyor',
    );
    return '$_temp0';
  }

  @override
  String medTaskForPerson(String person) {
    return '$person için';
  }

  @override
  String medTaskDaysLeft(int count) {
    return 'Kalan $count gün yeter';
  }

  @override
  String get medTaskNotEnoughToday => 'Kalan, bugünün dozlarına yetmeyecek';

  @override
  String get medTaskPharmacyStep => 'Sıradaki adım: eczane';

  @override
  String medTaskNearest(String name, int meters) {
    return '$name, $meters m uzakta';
  }

  @override
  String get medTaskNoPharmacy => 'Yeni konum yok, bu yüzden eczane önerilmiyor.';

  @override
  String get medTaskDoneButton => 'Yeniden alımı kaydet';

  @override
  String get medTaskQtyTitle => 'Ne kadar aldın';

  @override
  String get medTaskQtyLabel => 'Miktar';

  @override
  String get medTaskQtyInvalid => '1 ile 10000 arasında bir sayı gir.';

  @override
  String get medTaskQtyConfirm => 'Kaydet';

  @override
  String get medTaskQueued => 'Telefonuna kaydedildi; çevrimiçi olur olmaz gönderilir.';

  @override
  String get medTaskRecorded => 'Yeniden alım kaydedildi ve stok arttı.';

  @override
  String get medTaskDoneFailed => 'Yeniden alım kaydedilemedi. Tekrar dene.';

  @override
  String get medTaskUndo => 'Yeniden alımı geri al';

  @override
  String get medTaskUndone => 'Yeniden alım geri alındı.';

  @override
  String get medTaskUndoFailed => 'Yeniden alım geri alınamadı.';

  @override
  String get medTaskStripTitle => 'Alınacak ilaç';

  @override
  String get medTaskStripEmpty => 'Şu anda yeniden alınması gereken ilaç yok.';

  @override
  String get medTaskUseCard => 'Stok artsın diye yeniden alımı ilaç kartından kaydet.';

  @override
  String get settingsSeasonTitle => 'Mevsimlik görünüm';

  @override
  String get eidDateApprox => 'Bayram tarihi yaklaşıktır; resmi hilal gözlemine bağlıdır.';

  @override
  String widgetSeasonApprox(String line) {
    return '$line (yaklaşık, hilal gözlemi bekleniyor)';
  }

  @override
  String get settingsAutoAccentTitle => 'Zamanla değişen renkler';

  @override
  String get settingsAutoAccentBody => 'Her hafta yeni bir vurgu rengi; Ramazan, Bayram ve Ulusal Gün için özel renkler. Klasik görünüm için kapat.';

  @override
  String get settingsSeasonCountry => 'Bulunduğun ülkenin özel günleri';

  @override
  String get settingsSeasonBody => 'Kendiliğinden sakin renkler: 25 Aralık - 7 Ocak arası Noel ve yılbaşı, bulunduğun ülkenin özel günleri. İstemezsen kapat.';

  @override
  String get settingsSeasonChristmas => 'Noel';

  @override
  String get settingsSeasonNewYear => 'Yılbaşı';

  @override
  String purchaseRatingTitle(String item) {
    return '\"$item\" nasıldı?';
  }

  @override
  String get purchaseRatingNecessary => 'İhtiyacım vardı';

  @override
  String get purchaseRatingImpulse => 'Anlık ya da tesadüfen';

  @override
  String get purchaseRatingDisliked => 'Beğenmedim';

  @override
  String get purchaseRatingDismiss => 'Şimdi değil';

  @override
  String get purchaseRatingFailed => 'Kaydedilmedi — bağlantını kontrol et.';

  @override
  String get purchaseRatingSaved => 'Kaydedildi, teşekkürler.';

  @override
  String get rescuePlanTitle => 'Maaş gününe kadar kurtarma planı';

  @override
  String get rescuePlanHint => 'Yalnızca bir öneri. Açıp karar vermek için bir kaleme dokun. Hiçbir şey kendiliğinden ödenmez veya ertelenmez.';

  @override
  String get rescuePlanPayNow => 'Önce bunları öde';

  @override
  String get rescuePlanDefer => 'Bekleyebilir';

  @override
  String get rescuePlanUncovered => 'Senin kararını bekliyor';

  @override
  String rescuePlanShortfall(String amount) {
    return '$amount eksik';
  }

  @override
  String get apptWentYes => 'Evet, tamam';

  @override
  String get apptWentTitle => 'Randevularım';

  @override
  String get apptWentDone => 'Tamam, randevu gidildi olarak işaretlendi.';

  @override
  String get apptWentGone => 'Bu randevu iptal edilmiş ya da artık yok, hiçbir şey değişmedi.';

  @override
  String get apptWentFailed => 'Üzgünüm, kaydedemedim — Randevularım\'da “Tamamlandı”ya bas.';

  @override
  String get apptWentChildYes => 'Evet, gitti';

  @override
  String get apptWentChildDone => 'Tamam, gittiği kaydedildi.';

  @override
  String get apptWentChildFailed => 'Üzgünüm, kaydedemedim — birazdan tekrar dene.';

  @override
  String get familyChatSosAck => 'Gördüm, ilgileniyorum';

  @override
  String familyChatSosAcked(String name) {
    return '$name çağrıyı gördüğünü onayladı';
  }

  @override
  String get familyChatSosAckFailed => 'Kaydedilemedi. Tekrar dene.';

  @override
  String get familyLinksTitle => 'Bağlı evler';

  @override
  String get familyLinksNote => 'Yalnızca bağlamak hiçbir veriyi açmaz. İlaçlarını yalnızca adıyla seçtiklerin görebilir.';

  @override
  String get familyLinksCreate => 'Bağlantı kodu oluştur';

  @override
  String get familyLinksEnter => 'Bağlantı kodum var';

  @override
  String get familyLinksCodeLabel => 'Bağlantı kodu';

  @override
  String get familyLinksLink => 'İki evi bağla';

  @override
  String get familyLinksOtherHome => 'Bağlı bir ev';

  @override
  String familyLinksWithName(String name) {
    return '$name evi';
  }

  @override
  String get familyLinksWaiting => 'Diğer ev bekleniyor. Kod 7 gün boyunca bir kez çalışır.';

  @override
  String get familyLinksCopy => 'Kodu kopyala';

  @override
  String get familyLinksCopied => 'Kod kopyalandı';

  @override
  String get familyLinksUnlink => 'Bağlantıyı kaldır';

  @override
  String get familyLinksDropCode => 'Kodu iptal et';

  @override
  String get familyLinksUnlinkAsk => 'Bu evle bağlantı kaldırılsın mı?';

  @override
  String get familyLinksInvalidCode => 'O kod doğru değil.';

  @override
  String get familyLinksUsedCode => 'O kod zaten kullanılmış veya iptal edilmiş. Yenisini iste.';

  @override
  String get familyLinksExpiredCode => 'O kodun süresi dolmuş. Yenisini iste.';

  @override
  String get familyLinksSelf => 'Bu senin evinin kodu. Diğer eve gönder.';

  @override
  String get familyLinksAlready => 'Bu iki ev zaten bağlı.';

  @override
  String get familyLinksTooMany => 'Çok fazla deneme. Sonra tekrar dene.';

  @override
  String get familyLinksTooManyCodes => 'Bekleyen çok fazla kod var. Önce birini iptal et.';

  @override
  String get familyLinksFailed => 'İşlem tamamlanmadı. Tekrar dene.';

  @override
  String get bankDiscloseTitle => 'Zad\'ın bildirimlerini okuması gerekiyor';

  @override
  String get bankDiscloseBody => '\"Bildirim erişimi\", uygulama kapalıyken bile Zad\'ın telefonundaki tüm bildirimleri görmesini sağlar. Zad harcamalarını kaydetmek ve seni ilgilendirenleri hatırlatmak için telefonda yalnızca SMS uygulamanın, tanıdığı bankaların ve senin seçtiğin uygulamaların metnini alır. Sohbet uygulamalarının ve seçmediğin uygulamaların metnini almaz; çocuk hesabında hiçbir şey okunmaz.\n\nZad\'ın sunucusuna gönderilenler (başlık ve metin): yalnızca bunlardan: banka ve cüzdan bildirimleri, tutar içeren her bildirim (mesajlaşma uygulamasından bile olsa), alışveriş ve teslimat uygulamalarının teklifleri ve randevular, resmi evrak işleri, sonuçlar (tahlil sonuçları dahil) ve kargolarla ilgili duyurular. Hesap ve kart numaraları maskelenmiş bir kopya 30 gün saklanır, sonra metin silinir; ondan kaydedilenler (bir harcama veya randevu) sen silene kadar kalır.\n\nKimler alır: Zad\'ın sunucusu, anlamak için yapay zeka hizmeti (Google Gemini veya Groq) ve bağladıysan Telegram. Satmayız ve reklam için kullanmayız. Tek kullanımlık şifreler (OTP) yok sayılır.\n\nErişimi istediğin zaman telefonunun ayarlarından kapatabilirsin.';

  @override
  String get pharmacyNotMedical => 'Zad bir ev düzenleyicisidir, tıbbi cihaz değildir: hiçbir rahatsızlığı teşhis etmez, tedavi etmez, iyileştirmez veya önlemez. İlaçla ilgili her karardan önce doktoruna veya eczacına danış.';

  @override
  String get locationDiscloseTitle => 'Zad\'ın konumuna ihtiyacı var';

  @override
  String get locationDiscloseBody => 'Zad, \"Yakınında\" bölümünü açtığında veya konum gerektiren bir düğmeye dokunduğunda telefonunun konumunu okur: yakındaki dükkan ve eczaneleri göstermek, sokak uyarılarını açmak ve çocukların için belirlediğin bir yeri kaydetmek için.\n\nKimler alır: yaklaşık bir nokta (yaklaşık 100 m) Zad\'ın sunucusuna gider ve son konumun olarak saklanır; ayrıca harita hizmetlerine (Google Places, LocationIQ, OpenStreetMap) ve bir hava durumu hizmetine (Open-Meteo) gider. Yapay zeka asistanı (Google Gemini veya Groq) şehrini ve yakındaki dükkanların adlarını alabilir. Bulunduğun yeri çocuğun için bir yer olarak kaydedersen, tam nokta saklanır ve onun telefonuna gönderilir.\n\nBu izin yalnızca uygulama açıkken geçerlidir. Arka planda kullanımın ayrı bir izni vardır.';

  @override
  String get locationDiscloseBackgroundTitle => 'Uygulama kapalıyken bile her zaman konum';

  @override
  String get locationDiscloseBackgroundBody => 'Zad, uygulama kapalı veya kullanılmıyorken bile telefonunun konumunu arka planda şunlar için kullanır:\n• Sokak uyarıları: bir marketin veya eczanenin yakınında eksiklerini hatırlatmak ve evden çıkıp döndüğünü fark etmek.\n• Eczane radarı: \"Başkalarının ilaç bulmasına yardım et\" açıksa, bir eczaneye ulaşman birinin orada olduğuna dair anonim bir işaret olarak paylaşılır.\n• Çocukların yerleri: takip edilmeyi kabul ettiysen, takip eden kişi onun belirlediği bir yere girdiğini veya oradan çıktığını öğrenir.\n\nKimler alır: Zad\'ın sunucusu yanından geçtiğin bir dükkanın adını ve konumunu, çıkış ve dönüş saatlerini ve dükkan ararken yaklaşık bir noktayı (yaklaşık 100 m) alır. Harita hizmetleri (Google Places, LocationIQ, OpenStreetMap) yaklaşık noktayı alır; yapay zeka asistanı (Google Gemini veya Groq) gezilerini ve dükkan adlarını görebilir. Seni takip eden kişi yalnızca girdi ve çıktı bilgisini alır.\n\nİstediğin zaman Zad\'dan veya Android ayarlarından durdurabilirsin. Sonraki adımda \"Her zaman izin ver\"i seç.';

  @override
  String get locationDiscloseAccept => 'Kabul ediyorum';

  @override
  String get locationDiscloseDecline => 'Hayır, teşekkürler';

  @override
  String get staplesTitle => 'Zad\'ın fark ettiği alışveriş alışkanlıkları';

  @override
  String get staplesBody => 'Yalnızca alışveriş günlerinden. Alışkanlık durursa güven azalır.';

  @override
  String get staplesEmpty => 'Henüz yok: aynı ürün için eşit aralıklı en az 3 alışveriş günü gerekir.';

  @override
  String get staplesFailed => 'Alışkanlıklar şu anda okunamadı.';

  @override
  String staplesLine(String item, int days) {
    return '$item ürününü yaklaşık $days günde bir alıyorsun';
  }

  @override
  String staplesWhy(int count, int window, String date) {
    return 'Neden: son $window günde $count farklı alışveriş günü, sonuncusu $date';
  }

  @override
  String get staplesRight => 'Doğru';

  @override
  String get staplesWrong => 'Yanlış';

  @override
  String get staplesConfirmed => 'Bunun doğru olduğunu söyledin';

  @override
  String get staplesRightSaid => 'Not edildi';

  @override
  String get staplesWrongTitle => 'Bu alışkanlık yanlış mı?';

  @override
  String staplesWrongBody(String item) {
    return '30 gün gizlenecek ve $item önerilmeyecek. Sonrasında tekrar görünebilir; istediğin zaman geri getirebilirsin.';
  }

  @override
  String get staplesWrongYes => 'Evet, yanlış';

  @override
  String get staplesWrongSaid => '30 gün gizlendi';

  @override
  String get staplesUndo => 'Geri al';

  @override
  String get staplesMutedTitle => 'Şimdilik gizli';

  @override
  String staplesMutedLine(String item, String date) {
    return '$item: $date tarihinden itibaren tekrar görünebilir';
  }

  @override
  String get staplesRestore => 'Geri getir';

  @override
  String get staplesRestored => 'Geri getirildi';

  @override
  String get staplesNotSaved => 'Kaydedilmedi. Tekrar dene.';

  @override
  String get twinTitle => 'Zad\'ın fark ettiği diğer şeyler';

  @override
  String get twinBody => 'Yalnızca kaydettiklerinden. Alışkanlık değişirse güven azalır.';

  @override
  String get twinEmpty => 'Henüz yeterli kanıt yok.';

  @override
  String twinConsumption(String item, String amount) {
    return '$item: haftada yaklaşık $amount kullanılıyor';
  }

  @override
  String twinWeekly(String day) {
    return 'Ev alışverişi $day günleri tekrarlanıyor';
  }

  @override
  String twinSeason(String season, int percent) {
    String _temp0 = intl.Intl.selectLogic(
      season,
      {
        'winter': 'Kışın',
        'spring': 'İlkbaharda',
        'summer': 'Yazın',
        'other': 'Sonbaharda',
      },
    );
    return '$_temp0 market harcaması yaklaşık %$percent artıyor';
  }

  @override
  String twinCommitment(String name, String amount) {
    return 'Aylık bir ödeme: $name, yaklaşık $amount';
  }

  @override
  String twinTransport(String mode, int count) {
    String _temp0 = intl.Intl.selectLogic(
      mode,
      {
        'fuel': 'Yakıt için ödüyorsun',
        'ride': 'Taksi veya yolculuk uygulamaları için ödüyorsun',
        'other': 'Toplu taşıma için ödüyorsun',
      },
    );
    return '$_temp0 (ayda yaklaşık $count)';
  }

  @override
  String twinWhy(String evidence, int window, String date) {
    return 'Neden: son $window günde $evidence, sonuncusu $date';
  }

  @override
  String twinEvidenceUse(int count) {
    return 'stok $count kez azaldı';
  }

  @override
  String twinEvidenceRepurchase(int count) {
    return '$count tekrar alımdan bir tahmin';
  }

  @override
  String twinEvidenceWeekly(int count, int total) {
    return '$total alışveriş gününden $count tanesi bu güne denk geldi';
  }

  @override
  String twinEvidenceSeason(int count) {
    return 'bu mevsim $count yılda olağanın üzerindeydi';
  }

  @override
  String twinEvidenceCommitment(int count) {
    return 'yaklaşık bir ay arayla $count ödeme';
  }

  @override
  String twinEvidenceTransport(int count) {
    return 'bu harcama $count günde kaydedildi';
  }

  @override
  String get twinWrongBody => '30 gün gizlenecek. Sonrasında tekrar görünebilir; istediğin zaman geri getirebilirsin.';

  @override
  String get sleepDiscloseTitle => 'Zad uyku saatlerini öğrensin mi?';

  @override
  String get sleepDiscloseBody => 'Kabul edersen telefonun, uygulama kapalıyken bile, gece ekranın ne zaman kilitlenip açıldığını kaydeder; böylece sen uyurken Zad sessiz kalır. Bu anlar telefonunda kalır; Zad\'ın sunucusuna yalnızca yatış saatin, kalkış saatin ve gece sayısı gönderilir. İstediğin zaman kapatabilirsin; bu, öğrenileni temizler.';

  @override
  String get adSheetWatch => 'Bir reklam izle ve devam et';

  @override
  String get adSheetBody => 'Tek reklam, isteğin kendiliğinden yeniden gönderilir.';

  @override
  String get adSheetConfirming => 'Ödül onaylanıyor, ardından isteğin gönderiliyor…';

  @override
  String get adSheetLate => 'Ödül henüz bakiyene ulaşmadı.';

  @override
  String get adSheetCheckAgain => 'Tekrar kontrol et';

  @override
  String get adCardTitle => 'Reklam izle, hak kazan';

  @override
  String adCardGives(String reward) {
    return 'Bu reklam sana $reward verir';
  }

  @override
  String get adCardMore => 'Daha çok izle, daha çok kazan';

  @override
  String pricesPrivateRefused(String item) {
    return '“$item” fiyatı paylaşılmadı: ilaç ve sağlık fiyatları özeldir ve başkalarına asla gösterilmez.';
  }

  @override
  String get familyLinksMeds => 'İlaçlarımı kim görüyor';

  @override
  String get familyLinksMedsNote => 'Sen açana kadar hiç kimse. Yalnızca adları, dozları ve saatleri görürler; stokunu veya harcamanı asla. Özel ilaçlar özel kalır.';

  @override
  String get familyLinksMedsShared => 'Sana açılan ilaçlar';

  @override
  String familyLinksMedsFrom(String name) {
    return '$name tarafından';
  }

  @override
  String get familyLinksMedsNone => 'Henüz gösterilecek ilaç yok.';

  @override
  String familyLinksMedsFor(String name) {
    return '$name için';
  }

  @override
  String get familyLinksSomeone => 'Diğer evden biri';

  @override
  String get urgentRelayTitle => 'Uyuyorsam uyanık birine de haber ver';

  @override
  String get urgentRelayNote => 'Yalnızca acil durumlar (onaylanmayan bir doz veya randevu, SOS). Sana yine gelir; bir kopyası bilmesine izin verilen uyanık bir aile üyesine gider.';

  @override
  String get urgentRelayFailed => 'Kaydedilmedi. Tekrar dene.';

  @override
  String get carsTitle => 'Arabalar';

  @override
  String get carsHint => 'Yağ, lastik, akü, sigorta ve ehliyet; tarihe ve km\'ye göre';

  @override
  String carsStateCount(int count) {
    return 'Kayıtlı araba: $count';
  }

  @override
  String get carAdd => 'Araba ekle';

  @override
  String get carName => 'Araba adı';

  @override
  String get carOdometer => 'Şu anki kilometre (km), isteğe bağlı';

  @override
  String carReading(int km, String date) {
    return 'Kilometre: $km km ($date tarihinde)';
  }

  @override
  String carReadingNoDate(int km) {
    return 'Kilometre: $km km';
  }

  @override
  String get carReadingUnknown => 'Kilometre girilmedi';

  @override
  String get carUpdateReading => 'Kilometreyi güncelle';

  @override
  String get carDelete => 'Arabayı sil';

  @override
  String carDeleteConfirm(String name) {
    return '\"$name\" ve tüm kalemleri silinecek.';
  }

  @override
  String get carAddTask => 'Kalem ekle';

  @override
  String get carTaskOil => 'Motor yağı';

  @override
  String get carTaskTyres => 'Lastikler';

  @override
  String get carTaskBattery => 'Akü';

  @override
  String get carTaskInsurance => 'Sigorta';

  @override
  String get carTaskLicence => 'Ruhsat';

  @override
  String get carIntervalDays => 'Kaç günde bir, isteğe bağlı';

  @override
  String get carIntervalKm => 'Kaç km\'de bir, isteğe bağlı';

  @override
  String get carLastDate => 'Son yapılış (YYYY-AA-GG), isteğe bağlı';

  @override
  String get carLastKm => 'Son seferki kilometre (km), isteğe bağlı';

  @override
  String get carDueDate => 'Bitiş tarihi (YYYY-AA-GG)';

  @override
  String get carDoneToday => 'Bugün yapıldı';

  @override
  String get carDoneKm => 'Şu anki kilometre (km); olmadan km hatırlatması olmaz';

  @override
  String get carEdit => 'Düzenle';

  @override
  String get carSave => 'Kaydet';

  @override
  String get carCancel => 'Vazgeç';

  @override
  String carExpiresOn(String date) {
    return '$date tarihinde bitiyor';
  }

  @override
  String carExpiredOn(String date) {
    return '$date tarihinde bitti';
  }

  @override
  String carDueOn(String date) {
    return '$date tarihinde yapılmalı';
  }

  @override
  String carWasDueOn(String date) {
    return '$date tarihinde yapılmalıydı';
  }

  @override
  String carKmLeft(int left, int due, int reading) {
    return 'Son okumana ($reading km) göre $due km\'ye $left km kaldı';
  }

  @override
  String carKmOver(int due, int reading) {
    return 'Son okumana ($reading km) göre süresi geçti ($due km)';
  }

  @override
  String get carKmNeeds => 'Km hatırlatması için hem şu anki hem son seferki kilometre gerekir';

  @override
  String get carUnknown => 'Henüz bilinmiyor, ayrıntılarını ekle';

  @override
  String get carSaveFailed => 'Kaydedilmedi, bağlantını kontrol et.';

  @override
  String get guardReason_car_task_invalid => 'Bilinmeyen araba kalemi';

  @override
  String get guardReason_car_not_found => 'O araba hesabında kayıtlı değil';

  @override
  String get guardReason_car_task_exists => 'O kalem bu araba için zaten kayıtlı';

  @override
  String get guardReason_car_field_invalid => 'O alan bu kaleme ait değil';

  @override
  String get guardReason_km_invalid => 'Kilometre veya mesafe tam km sayısı olmalı';

  @override
  String get pantryMergeAction => 'Başka bir ürünle aynı mı? Birleştir';

  @override
  String pantryMergeTitle(String item) {
    return '“$item” hangi ürünle aynı?';
  }

  @override
  String get pantryMergeKeepTitle => 'Hangi ad kalsın?';

  @override
  String pantryMergeKeepBody(String a, String b) {
    return '“$a” ve “$b” kilerde ve alışveriş listesinde tek ürün olur, miktarları toplanır. Birleştirme geri alınamaz.';
  }

  @override
  String pantryMergeDone(String item) {
    return '“$item” ile birleştirildi';
  }

  @override
  String get pantryMergeFailed => 'Hiçbir şey birleştirilmedi. Bağlantını kontrol edip tekrar dene.';

  @override
  String get pantryMergeNotSame => 'Aynı ürün değil';

  @override
  String get pantryMergeNotSameDone => 'Anlaşıldı, bu ikisini tekrar sormayacağız';

  @override
  String get pantryMergeNotSameFailed => 'Yanıt kaydedilmedi. Bağlantını kontrol edip tekrar dene.';

  @override
  String get notifShareTitle => 'Bildirimlerinden öğrenilenleri paylaşma';

  @override
  String get notifShareNote => 'Yalnızca başlıklar, tarihler ve teklifler: bildirim metni, tutar veya kod yok. Sen evet demeden kimse bir şey görmez.';

  @override
  String notifShareAsk(String name) {
    return '$name görebilsin mi?';
  }

  @override
  String get notifShareYes => 'İzin ver';

  @override
  String get notifShareNo => 'Hayır';

  @override
  String notifShareAllowed(String name) {
    return '$name görebilir';
  }

  @override
  String get notifShareStop => 'Durdur';

  @override
  String get notifShareSaved => 'Seçimin kaydedildi.';

  @override
  String get notifShareFailed => 'Kaydedilmedi. Tekrar dene.';

  @override
  String get notifShareItemsTitle => 'Onun bildirimlerinden (seninle paylaşılan)';

  @override
  String get notifShareSomeone => 'Bir aile üyesi';

  @override
  String get familyPantryAlertHint => 'Zad ona bir şeyin bittiğini söylediğinde, Bildirimler\'de ürünleri içeren bir satır alırsın.';

  @override
  String get familyPantryOpenNotifications => 'Bildirimleri aç';

  @override
  String get familyReportPantry => 'Kiler eksikleri: bildirimlerine gönderildi';

  @override
  String get familySharePantry => 'Kiler';

  @override
  String familyShareAskPantry(String name) {
    return '$name, kilerinde bazı şeylerin olup olmadığını görmek ve bir şey azaldığında haber almak istiyor';
  }

  @override
  String weekdayShort(String day) {
    String _temp0 = intl.Intl.selectLogic(
      day,
      {
        'd1': 'Pzt',
        'd2': 'Sal',
        'd3': 'Çar',
        'd4': 'Per',
        'd5': 'Cum',
        'd6': 'Cmt',
        'd7': 'Paz',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String get schoolLoadFailed => 'Ders programı yüklenemedi';

  @override
  String get commonRetry => 'Tekrar dene';

  @override
  String get loadFailedTitle => 'Yüklenemedi';

  @override
  String get loadFailedBody => 'Bağlantını kontrol edip tekrar dene.';

  @override
  String get traitPromptTitle => 'Aile yöneticisi özelliklerini görsün mü?';

  @override
  String get traitPromptBody => 'Zad bazı şeyleri kendi verilerinden çıkarır ve onları yalnızca sen görürsün. Aile yöneticisinin görmesine izin verebilir ya da gizli tutabilirsin. Bunu Aile bölümündeki kendi sayfandan değiştirebilirsin.';

  @override
  String get traitPromptKeep => 'Gizli tut';

  @override
  String get traitCardTitle => 'Özellikler';

  @override
  String get traitCardPrivate => 'Kendi verilerinden çıkarıldı. Sen onaylamadıkça çıkarılanları başka kimse görmez.';

  @override
  String get traitCardShared => 'Onayladın: aile yöneticisi aşağıdakileri görebilir.';

  @override
  String get traitCardSharedWithYou => 'Bu kişi, verilerinden çıkarılanları görmeni onayladı.';

  @override
  String get traitCardMinor => 'Bir çocuk hakkında hiçbir şey çıkarılmaz. Burada yalnızca elle girilenler var.';

  @override
  String get traitCardNoAccount => 'Kendi hesabı yok, bu yüzden hiçbir şey çıkarılmaz. Burada yalnızca elle girilenler var.';

  @override
  String get traitCardStopped => 'Hakkında çıkarım yapılmasını durdurdun.';

  @override
  String get traitCardNotApproved => 'Kendi hesabından onaylayana kadar çıkarılan hiçbir şey sana gösterilmez.';

  @override
  String get traitCardEmpty => 'Henüz bir şey yok.';

  @override
  String get traitCardAdd => 'Not ekle';

  @override
  String get traitCardAddHint => 'Örneğin: acısız yemek sever';

  @override
  String get traitCardSave => 'Kaydet';

  @override
  String get traitCardDelete => 'Bu notu sil';

  @override
  String get traitCardApprove => 'Aile yöneticisi görsün';

  @override
  String get traitCardUnshare => 'Paylaşmayı durdur';

  @override
  String get traitCardStop => 'Çıkarımı durdur';

  @override
  String get traitCardResume => 'Çıkarımı tekrar aç';

  @override
  String traitCardSpending(String category, int share) {
    return 'Sık sık «$category» için harcıyor (alışverişlerin %$share kadarı)';
  }

  @override
  String traitCardInterest(String name) {
    return 'Sürekli «$name» ile ilgileniyor';
  }

  @override
  String traitCardCommitment(String title, String recurrence) {
    String _temp0 = intl.Intl.selectLogic(
      recurrence,
      {
        'monthly': 'aylık',
        'quarterly': 'üç aylık',
        'yearly': 'yıllık',
        'other': 'tekrarlayan',
      },
    );
    return 'Tekrarlayan yükümlülük: $title ($_temp0)';
  }

  @override
  String traitCardSubscription(String title) {
    return '$title abonesi';
  }

  @override
  String traitCardAppointment(String title, String recurrence) {
    String _temp0 = intl.Intl.selectLogic(
      recurrence,
      {
        'daily': 'günlük',
        'weekly': 'haftalık',
        'monthly': 'aylık',
        'other': 'tekrarlayan',
      },
    );
    return 'Tekrarlayan randevu: $title ($_temp0)';
  }

  @override
  String traitCardSource(String source) {
    String _temp0 = intl.Intl.selectLogic(
      source,
      {
        'you': 'Sen yazdın',
        'member': 'O yazdı',
        'holder': 'Aile yöneticisinden',
        'said': 'Zad\'a sohbette söyledin',
        'transactions': 'Harcamalardan',
        'obligations': 'Yükümlülüklerden',
        'subscriptions': 'Aboneliklerden',
        'appointments': 'Randevulardan',
        'other': 'Başka bir kaynak',
      },
    );
    return '$_temp0';
  }

  @override
  String traitCardFrom(String source, String date) {
    return '$source · $date';
  }

  @override
  String supportAgentLine(String body) {
    return 'Destek: $body';
  }

  @override
  String get supportLiveStarted => 'Şu anda bir destek temsilcisiyle konuşuyorsun. Buraya yaz, ona ulaşır; yanıtı burada görünür.';

  @override
  String get supportLiveFailed => 'Şu anda bağlayamadım — birazdan tekrar dene.';

  @override
  String get supportLiveSendFailed => 'Mesajın ulaşmadı — tekrar gönder.';

  @override
  String get supportLiveNow => 'Bir destek temsilcisiyle konuşuyorsun';

  @override
  String get supportLiveEnd => 'Sohbeti bitir';

  @override
  String get supportLiveAsk => 'Canlı sohbet';

  @override
  String get custodyTitle => 'Çocuğun kalacağı ev';

  @override
  String get custodyNote => 'Program işlemeden önce diğer ev onaylamalı. İki evden biri programı durdurabilir.';

  @override
  String get custodyPropose => 'Program öner';

  @override
  String get custodyEdit => 'Değişiklik öner';

  @override
  String get custodyOtherHome => 'diğer ev';

  @override
  String custodyTodayOurs(String child) {
    return '$child bugün bizim evde';
  }

  @override
  String custodyTodayAt(String child, String home) {
    return '$child bugün şurada: $home';
  }

  @override
  String custodyNextOurs(String when) {
    return 'Bizim eve sıradaki teslim: $when';
  }

  @override
  String custodyNextTheirs(String when) {
    return 'Diğer eve sıradaki teslim: $when';
  }

  @override
  String custodyZone(String zone) {
    return '$zone saatiyle';
  }

  @override
  String get custodyWaitingMine => 'Diğer evin onayı bekleniyor';

  @override
  String custodyWaitingTheirs(String child) {
    return 'Diğer ev $child için bir program önerdi';
  }

  @override
  String get custodyOldStays => 'Değişiklik onaylanana kadar onaylı program geçerli kalır.';

  @override
  String get custodyApprove => 'Onayla';

  @override
  String get custodyDecline => 'Reddet';

  @override
  String get custodyStop => 'Programı durdur';

  @override
  String custodyStopAsk(String child) {
    return '$child için program durdurulsun mu? İki ev için de durur.';
  }

  @override
  String custodyMessageCoparent(String child) {
    return 'Diğer ebeveyne $child hakkında yaz';
  }

  @override
  String get custodyWhichHome => 'Hangi evle?';

  @override
  String get custodyChild => 'Çocuk';

  @override
  String get custodyChildTyped => 'Adını yazacağım';

  @override
  String get custodyChildName => 'Çocuğun adı';

  @override
  String get custodyWeek => 'Bir hafta';

  @override
  String get custodyTwoWeeks => 'İki hafta';

  @override
  String get custodyDaysHint => 'Değiştirmek için güne dokun. Her eve en az bir gün gerekir.';

  @override
  String custodyWeekOf(String date) {
    return '$date haftası';
  }

  @override
  String custodyDayOurs(String day) {
    return '$day · bizde';
  }

  @override
  String custodyDayTheirs(String day) {
    return '$day · onlarda';
  }

  @override
  String custodyHandover(String time) {
    return 'Teslim saati: $time';
  }

  @override
  String get custodyTimezone => 'Saat dilimi';

  @override
  String get custodySend => 'Öneriyi gönder';

  @override
  String get custodyStale => 'Öneri değişti. En son haline bak.';

  @override
  String get custodyChildExists => 'Bu çocuğun zaten bir programı var.';

  @override
  String get custodyFailed => 'İşlem tamamlanmadı. Tekrar dene.';

  @override
  String get custodyDelegate => 'Sorumluluğu diğer eve devret';

  @override
  String get custodyDelegateUntil => 'Hangi günün sonuna kadar?';

  @override
  String custodyDelegatedOurs(String date) {
    return '$date gününün sonuna kadar sorumluluk bizim evde';
  }

  @override
  String custodyDelegatedTheirs(String date) {
    return '$date gününün sonuna kadar sorumluluk diğer evde';
  }

  @override
  String custodyDelegationWaiting(String date) {
    return 'Diğer evin kabulü bekleniyor ($date sonuna kadar)';
  }

  @override
  String custodyDelegationAsk(String child, String date) {
    return 'Diğer ev, $date sonuna kadar $child için sorumluluğu almanızı istiyor';
  }

  @override
  String get custodyDelegationAccept => 'Devralıyorum';

  @override
  String get custodyDelegationDecline => 'Devralmıyorum';

  @override
  String get custodyDelegationEnd => 'Devri bitir';

  @override
  String get custodyDelegationWithdraw => 'Teklifi geri çek';

  @override
  String get custodyDelegateNotYours => 'Yalnızca şu an sorumlu olan ev devredebilir.';

  @override
  String get introCarQuestion => 'Araban var mı?';

  @override
  String get introCarYes => 'Evet';

  @override
  String get introCarNo => 'Hayır';

  @override
  String scanBankDayQuestion(String amount, String merchant, String day) {
    return '$day tarihinde $merchant için $amount: bu fiş o banka çekimi mi?';
  }

  @override
  String get scanStockOnlySame => 'Yalnızca stok (aynı ödeme)';

  @override
  String get scanStockAndExpense => 'Stok + gider';

  @override
  String cashLeftRecorded(String amount) {
    return 'Kaydedildi, $amount nakit kaldı';
  }

  @override
  String get discPrivacyTitle => 'Evinin güvenliği ve gizliliği';

  @override
  String get discPrivacySubtitle => 'Evin bize emanet: verilerin nasıl korunuyor';

  @override
  String get discPrivacyIsolated => 'Verilerin diğer tüm evlerden ayrı tutulur.';

  @override
  String get discPrivacyTransit => 'Telefonun ile sunucumuz arasında şifrelenir.';

  @override
  String get discPrivacySharing => 'İsteğe bağlı paylaşım, sen açana kadar kapalıdır.';

  @override
  String get discPrivacyNoSale => 'Verilerini satmayız.';

  @override
  String get discPrivacyControl => 'İstediğin zaman indir veya sil.';

  @override
  String get discPrivacyWhere => 'İndirme ve hesap silme hesap ekranındadır.';

  @override
  String get discPrivacyFull => 'Gizlilik politikasının tamamı';

  @override
  String get discTry => 'Dene';

  @override
  String get discTourTitle => 'Zad’da hızlı tur';

  @override
  String get discTourSubtitle => 'Bir dakikada dört temel özellik';

  @override
  String get discTourChat => 'Her şeyi gönder';

  @override
  String get discTourChatBody => 'Fiş fotoğrafı, banka mesajı, sesli not veya soru, tek kutuda.';

  @override
  String get discTourHome => 'Harcamalar ve kiler';

  @override
  String get discTourHomeBody => 'Evde ne var, ne bitiyor, ne harcadın.';

  @override
  String get discTourHealth => 'Aile sağlığı ve ilaçlar';

  @override
  String get discTourHealthBody => 'Doz saatleri ve ilaç bitmeden uyarı.';

  @override
  String get discTourOffers => 'Fırsatlar ve tasarruf';

  @override
  String get discTourOffersBody => 'Evinin ihtiyaçlarında fırsatlar.';

  @override
  String get discWhatCanI => 'Neler yapabilirim?';

  @override
  String get discSendAnything => 'Buraya her şeyi gönder (fotoğraf, ses, banka mesajı veya soru), yerine koyayım.';

  @override
  String get discWelcomeSafety => '🔒 Verilerin diğer evlerden ayrıdır; paylaşım sen açana kadar kapalıdır.';

  @override
  String get discButtonExpense => 'Bir harcama kaydet';

  @override
  String get discButtonTour => 'Hızlı tur';

  @override
  String get discExampleExpense => 'Ulaşıma 50 harcadım';

  @override
  String get discExampleShopping => 'Alışveriş listesine süt ve ekmek ekle';

  @override
  String get discExampleMedicine => 'İlacımı her gün 9’da hatırlat';

  @override
  String get discExampleMeal => 'Evdekilerle ne pişirebilirim?';

  @override
  String get discExampleAppointment => 'Perşembe 18:00’de doktor randevum var';

  @override
  String get homePlanStartBody => 'Kimin ne yapacağını Zad’a söyle. Herkese haber verir ve bitene kadar takip eder.';

  @override
  String get homePlanStart => 'Ev işlerini paylaştır';

  @override
  String get discExampleShare => 'Babam ekmek ve süt alsın, Sara yarın 5’te annemi doktora götürsün';

  @override
  String get discForFamily => 'Aile için';

  @override
  String get discExampleLeft => 'Ne kaldı, kimde ne var?';

  @override
  String get discExampleBillPaid => 'Araba taksitini ödedim';

  @override
  String get discExampleMonth => 'Bu ay ne kadar harcadım?';

  @override
  String get heldReasonLowValue => 'seni rahatsız etmeye değeceğinden emin değildim';

  @override
  String get heldReasonFasting => 'oruçluyken akşam ezanını bekledim';

  @override
  String twinSpendStore(String name, int percent) {
    return 'Market alışverişinin çoğu $name üzerinden (alışveriş günlerinin %$percent\'i)';
  }

  @override
  String twinSpendSmall(String name, String amount) {
    return '$name için küçük ödemeler birikiyor: ayda yaklaşık $amount';
  }

  @override
  String twinSpendDay(String day, int percent) {
    return '$day günü harcama yükseliyor: günlük harcamaların %$percent\'i';
  }

  @override
  String twinEvidenceSpend(int count) {
    return 'bu harcama $count günde kaydedildi';
  }

  @override
  String get tasteTitle => 'Sevilen ve sevilmeyen yemekler';

  @override
  String get tasteBody => 'Yalnızca yemek önerilerinde, isimsiz kullanılır. Hiçbir yemek yasaklanmaz.';

  @override
  String get tasteEmpty => 'Henüz bir şey kaydedilmedi.';

  @override
  String get tasteFailed => 'Yemek tercihleri şu anda okunamadı.';

  @override
  String tasteLikes(String item) {
    return 'Seviyor: $item';
  }

  @override
  String tasteDislikes(String item) {
    return 'Damak tadına uymuyor: $item';
  }

  @override
  String get tasteAddLike => 'Sevilen ekle';

  @override
  String get tasteAddDislike => 'Sevilmeyen ekle';

  @override
  String get tasteHint => 'Örneğin: bamya';

  @override
  String get glTitle => 'Şeker ve insülin';

  @override
  String get glNotMedical => 'Zad tıbbi bir cihaz değildir; doktorun veya acil servisin yerini tutmaz.';

  @override
  String get glIntro => 'Ölçümlerini ve dozlarını kaydet. Zad seninle takip eder, doktorunun verdiği sınırlarda uyarır ve verileri doktorun için hazırlar. Zad teşhis koymaz, doz önermez.';

  @override
  String get glTurnOn => 'Takibi aç';

  @override
  String get glTurnOff => 'Takibi kapat';

  @override
  String get glTurnOffAsk => 'Takip kapatılsın mı? Kayıtların kalır, senden başkası göremez.';

  @override
  String get glGuardianOnly => 'Takibi velin açar ve ayarlar.';

  @override
  String get glAlertOff => 'Tehlike uyarısı çalışmıyor. Doktorunun verdiği alt ve üst sınırı gir.';

  @override
  String get glAddReading => 'Ölçüm ekle';

  @override
  String get glAddDose => 'Doz ekle';

  @override
  String get glAte => 'Yemek yedim';

  @override
  String get glAteSaved => 'Öğün kaydedildi.';

  @override
  String get choreLoadTitle => 'Bu hafta evi kim üstlendi';

  @override
  String choreLoadRow(String done, String open) {
    return '$done bitti · $open kaldı';
  }

  @override
  String get glReadings => 'Ölçümler';

  @override
  String get glDoses => 'Dozlar';

  @override
  String get glNoReadings => 'Henüz ölçüm yok. Yazdığın ya da fotoğrafını çekip onayladığın ilk ölçüm burada kalır.';

  @override
  String get glShowOlder => 'Eskileri göster';

  @override
  String get glNoDoses => 'Henüz doz yok.';

  @override
  String get glRegimen => 'Reçetendeki insülin';

  @override
  String get glAddRegimen => 'Reçeteden insülin ekle';

  @override
  String get glFromPrescription => 'Reçetende yazanı aynen gir. Zad hiçbir sayıyı hesaplamaz veya değiştirmez.';

  @override
  String get glKindMeal => 'Öğün öncesi';

  @override
  String get glKindLong => 'Uzun etkili';

  @override
  String get glInsulinName => 'İnsülin adı';

  @override
  String get glPrescribedUnits => 'Reçetedeki ünite';

  @override
  String get glAddTime => 'Saat ekle';

  @override
  String get glPenOpened => 'Kalem veya flakonun açıldığı gün';

  @override
  String get glPenValidDays => 'Açıldıktan sonra kaç gün kullanılır (prospektüsten)';

  @override
  String glPenExpired(String name) {
    return '$name: açıldıktan sonraki süre doldu. Prospektüse bak veya eczacıya sor.';
  }

  @override
  String glPenUntil(String date) {
    return 'Kalem $date tarihine kadar';
  }

  @override
  String get glUnitsTaken => 'Gerçekte aldığın ünite';

  @override
  String glUnitsCount(String units) {
    return '$units ünite';
  }

  @override
  String get glUnitsInvalid => 'Ünite sayısını gir.';

  @override
  String get glSite => 'Enjeksiyon yeri';

  @override
  String glLastSite(String site) {
    return 'Son kaydettiğin yer: $site';
  }

  @override
  String get glSiteAbdomenLeft => 'Karın, sol';

  @override
  String get glSiteAbdomenRight => 'Karın, sağ';

  @override
  String get glSiteThighLeft => 'Sol uyluk';

  @override
  String get glSiteThighRight => 'Sağ uyluk';

  @override
  String get glSiteArmLeft => 'Sol kol';

  @override
  String get glSiteArmRight => 'Sağ kol';

  @override
  String get glSiteButtockLeft => 'Kalça, sol';

  @override
  String get glSiteButtockRight => 'Kalça, sağ';

  @override
  String glDuplicate(int minutes) {
    return '$minutes dakika önce bir doz kaydettin. Emin misin?';
  }

  @override
  String get glValue => 'Ölçüm değeri';

  @override
  String get glValueInvalid => 'Sayıyı cihazda göründüğü gibi gir.';

  @override
  String glUnusual(String value, String unit) {
    return '$value $unit alışılmış aralığın dışında. Cihazda bu mu yazıyor?';
  }

  @override
  String get glCtxFasting => 'Açlık';

  @override
  String get glCtxBeforeMeal => 'Yemekten önce';

  @override
  String get glCtxAfterMeal => 'Yemekten sonra';

  @override
  String get glCtxBedtime => 'Yatmadan önce';

  @override
  String get glCtxOther => 'Diğer';

  @override
  String get glConfirmPhotoTitle => 'Ölçümü onayla';

  @override
  String get glConfirmPhotoBody => 'Sayıyı, birimi ve saati cihazdan kontrol et. Sen onaylamadan kaydedilmez.';

  @override
  String get glConfirmSave => 'Evet, kaydet';

  @override
  String get glSave => 'Kaydet';

  @override
  String get glCancel => 'İptal';

  @override
  String get glYes => 'Evet';

  @override
  String get glNo => 'Hayır';

  @override
  String get glRemove => 'Sil';

  @override
  String get glRemoveAsk => 'Bu kayıt silinsin mi?';

  @override
  String get glClear => 'Tarihi temizle';

  @override
  String get glNotSet => 'Belirlenmedi';

  @override
  String get glSaveFailed => 'Kaydedilemedi. İnternetini kontrol edip tekrar dene.';

  @override
  String get glLoadFailed => 'Veriler şu anda okunamadı.';

  @override
  String get glOfflineCopy => 'Bu, telefonundaki kopya.';

  @override
  String get glSettings => 'Takip ayarları';

  @override
  String get glUnit => 'Cihaz birimi';

  @override
  String get glLimitsFromDoctor => 'Sınırları doktorundan al. Zad kendi sayısını koymaz.';

  @override
  String get glLowLimit => 'Tehlikeli alt sınır';

  @override
  String get glHighLimit => 'Tehlikeli üst sınır';

  @override
  String get glDoctorInstructions => 'Düşük veya yüksek şeker için doktorumun talimatı';

  @override
  String get glDoctorPhone => 'Doktorun numarası';

  @override
  String get glEmergencyPhone => 'Acil numarası';

  @override
  String get glContactPhone => 'Numaram (yakınımın araması için)';

  @override
  String get glMealCheckMinutes => 'Öğün dozundan kaç dakika sonra “yedin mi?” diye sorayım (boş = sorma)';

  @override
  String get glHba1cEvery => 'HbA1c kaç ayda bir';

  @override
  String get glLastHba1c => 'Son HbA1c testi';

  @override
  String get glNextCheckup => 'Sıradaki kontrol';

  @override
  String get glSleepOptIn => 'Ölçümleri uyku saatlerimle karşılaştır';

  @override
  String get glLimitsInvalid => 'Birimi ve sınırları kontrol et: üst sınır alt sınırdan büyük olmalı.';

  @override
  String get glRemindersInvalid => 'Dakika 15–360, ay 1–12 olmalı.';

  @override
  String get glSharing => 'Kimler görebilir';

  @override
  String get glSharingBody => 'Sen isim seçene kadar kapalıdır, istediğin an kaldırabilirsin. Aile grubunda veya Telegram grubunda görünmez.';

  @override
  String get glAlertNeedsInternet => 'Telefonundaki tehlike uyarısı internetsiz çalışır; yakınına bildirim için internet gerekir.';

  @override
  String get glNoOneToChoose => 'Ailende henüz hesabı olan bir yetişkin yok.';

  @override
  String get glUnnamed => 'Aile üyesi';

  @override
  String get glCanSee => 'Ölçüm ve dozlarımı görebilir';

  @override
  String get glGetsAlerts => 'Ölçümüm sınırı aşınca bildirim alsın';

  @override
  String get glChannelAlerts => 'Şeker uyarıları';

  @override
  String glDangerTitle(String value) {
    return 'Ölçümün $value';
  }

  @override
  String get glDoctorSays => 'Doktorunun talimatı:';

  @override
  String get glMeasureAgainHint => 'Tekrar ölç, gerekirse doktorunu veya acili ara.';

  @override
  String get glPastLow => 'Ölçüm doktorunun verdiği alt sınıra ulaştı. Sakin ol.';

  @override
  String get glPastHigh => 'Ölçüm doktorunun verdiği üst sınıra ulaştı. Sakin ol.';

  @override
  String get glCallDoctor => 'Doktoru ara';

  @override
  String get glCallEmergency => 'Acili ara';

  @override
  String get glMeasureAgain => 'Tekrar ölç';

  @override
  String get glCareTitle => 'Takip ettiğim kişiler';

  @override
  String glNeedsCheck(String name) {
    return '$name için bir bakman gerekiyor';
  }

  @override
  String get glCall => 'Ara';

  @override
  String get glCheckedOnThem => 'Durumuna baktım';

  @override
  String get glNoOneSharedWithMe => 'Kimse ölçümlerini seninle paylaşmadı.';

  @override
  String get glChildTracking => 'Çocuğum için şeker takibi';

  @override
  String get glAteQuestion => 'Yemek yedin mi?';

  @override
  String get glAteQuestionBody => 'Öğün dozu kaydettin ama sonrasında yemek kaydı yok. Yemek yemezsen şeker düşebilir. Yediysen “Yemek yedim”e dokun.';

  @override
  String get glChannelChecks => 'Şeker takibi hatırlatmaları';

  @override
  String get glPhoto => 'Cihaz fotoğrafı';

  @override
  String get glPhotoPrivacy => 'Onayladıktan sonra ölçüm burada «Ölçümler» altında kaydedilir; istediğin zaman geri dönüp bakabilirsin. Cihaz fotoğrafının kendisi saklanmaz.';

  @override
  String get glUnclear => 'Fotoğraf net değil. Sayıyı kendin yaz.';

  @override
  String get glOtherUnit => 'Fotoğraftaki birim seçtiğinden farklı. Cihazı kontrol edip sayıyı yaz.';

  @override
  String get prayerTitle => 'Namaz ve Ramazan';

  @override
  String get prayerFajr => 'İmsak (sabah)';

  @override
  String get prayerSunrise => 'Güneş';

  @override
  String get prayerDhuhr => 'Öğle';

  @override
  String get prayerAsr => 'İkindi';

  @override
  String get prayerMaghrib => 'Akşam (iftar)';

  @override
  String get prayerIsha => 'Yatsı';

  @override
  String get prayerFromPhone => 'Telefonunda konumuna göre hesaplanır. Konum gönderilmez.';

  @override
  String get prayerFromCapital => 'Bunlar başkentin vakitleri. Kendi vakitlerin için Mekanlarım\'dan konuma izin ver.';

  @override
  String get prayerCheck => 'Dakika hassasiyetinde hesap. Camininkiyle karşılaştırıp artı eksiyle düzelt.';

  @override
  String get prayerHanafi => 'Hanefi ikindi';

  @override
  String get prayerIftarAlert => 'Akşam vaktinde uyar';

  @override
  String get prayerSuhoorAlert => 'Sahur uyarısı (evin saati veya imsaktan 45 dakika önce)';

  @override
  String get prayerThirstTitle => 'Daha az susamak için';

  @override
  String get prayerThirstBody => 'Sahurda tuzlu, turşu, kafein ve ağır tatlıyı azalt. Su, yoğurt, salatalık ve meyve yardımcı olur. Suyu iftarla imsak arasına yay. Kronik hastalık, ilaç ya da gebelik varsa orucu ve ilaç saatlerini doktoruna sor.';

  @override
  String get prayerNextTitle => 'Sonraki namaz';

  @override
  String prayerNextIn(String prayer, String left) {
    return '$prayer için $left kaldı';
  }

  @override
  String prayerLeftHM(int hours, int minutes) {
    return '$hours sa $minutes dk';
  }

  @override
  String prayerLeftM(int minutes) {
    return '$minutes dk';
  }

  @override
  String get rmCountdownTitle => 'Ramazan\'a kalan';

  @override
  String rmCountdownBody(int days, int hours) {
    return '$days gün $hours saat';
  }

  @override
  String rmInProgress(int day) {
    return 'Ramazan\'ın mübarek olsun, bugün $day. gün';
  }

  @override
  String get prayerAlertsTitle => 'Her namazda haber ver';

  @override
  String get prayerAlertsHint => 'Tüm yıl boyunca bildirim istediğin namazları seç';

  @override
  String prayerSalahTitle(String prayer) {
    return '$prayer vakti';
  }

  @override
  String get prayerSalahBody => 'Namaz vaktinde';

  @override
  String get prayerChannel => 'Zad — iftar ve sahur';

  @override
  String get prayerIftarTitle => 'Akşam vakti';

  @override
  String get prayerIftarBody => 'Su ve hurmayla yavaşça başla';

  @override
  String get prayerSuhoorTitle => 'Sahur vakti';

  @override
  String get prayerSuhoorBody => 'İmsaktan önce ye';

  @override
  String get glPatterns => 'Bu ayın gözlemleri';

  @override
  String glPatternsNotEnough(int min, int count) {
    return 'Henüz yeterli değil. Son bir ayda en az $min ölçüm gerekiyor; sende $count var.';
  }

  @override
  String get glPatternsNone => 'Bu ayın ölçümlerinde tekrar eden bir şey görünmüyor.';

  @override
  String get glSlotNight => 'gece';

  @override
  String get glSlotMorning => 'sabah';

  @override
  String get glSlotMidday => 'öğle';

  @override
  String get glSlotEvening => 'akşam';

  @override
  String glNoteAverage(String slot, String average, int count) {
    return 'Gözlem ($slot): $count ölçümde ortalaman $average.';
  }

  @override
  String glNoteHigh(String slot, int high, int count) {
    return 'Gözlem ($slot): $count ölçümün $high tanesi yüksek sınırında veya üstündeydi.';
  }

  @override
  String glNoteLow(String slot, int low, int count) {
    return 'Gözlem ($slot): $count ölçümün $low tanesi düşük sınırında veya altındaydı.';
  }

  @override
  String glNoteSleep(int inSleep, int total) {
    return 'Gözlem: sınırların dışındaki $total ölçümün $inSleep tanesi her zamanki uyku saatlerindeydi.';
  }

  @override
  String get glRegularityTitle => 'Son ayda kaydedilen dozlar';

  @override
  String glRegularity(String name, int doses, int days, int perDay) {
    return '$name: $days günde $doses doz kaydedildi (reçete: günde $perDay).';
  }

  @override
  String glRegularityNoTimes(String name, int doses, int days) {
    return '$name: $days günde $doses doz kaydedildi.';
  }

  @override
  String get glHba1cReminder => 'HbA1c testi zamanı';

  @override
  String get glCheckupReminder => 'Doktor randevusu';

  @override
  String glCareReminderBody(String day) {
    return 'Tarih: $day.';
  }

  @override
  String glHba1cNext(String day) {
    return 'Sonraki HbA1c testi: $day';
  }

  @override
  String glHba1cOverdue(String day) {
    return 'HbA1c testi $day tarihinde yapılacaktı. Yaptırdıysan tarihini ayarlara gir.';
  }

  @override
  String glCheckupOn(String day) {
    return 'Doktor randevusu: $day';
  }

  @override
  String get glReportShare => 'Ayın raporunu paylaş (PDF)';

  @override
  String get glReportPrivacy => 'Rapor telefonunda hazırlanır; sen paylaşmadıkça kimse almaz.';

  @override
  String get glReportTitle => 'Şeker ve insülin raporu';

  @override
  String glReportPeriod(String from, String to) {
    return '$from – $to';
  }

  @override
  String get glReportFailed => 'Rapor hazırlanamadı. Tekrar dene.';

  @override
  String get hcTitle => 'Sağlık durumum';

  @override
  String get hcIntro => 'Yemek önerilerinin sırasını etkiler; gıda alerjisi alışveriş listende yalnızca sana görünen bir uyarı gösterir. Hiçbir şey engellenmez. Yapay zekâya adın, tanın veya geçmişin olmadan kısa bir tercih gider.';

  @override
  String get hcDiabetes => 'Diyabetim var';

  @override
  String get hcHypertension => 'Yüksek tansiyonum var';

  @override
  String get hcAllergy => 'Gıda alerjim var';

  @override
  String get hcPregnancy => 'Hamilelik';

  @override
  String get hcAllergens => 'Neye alerjin var?';

  @override
  String get hcAllergenMilk => 'Süt';

  @override
  String get hcAllergenEggs => 'Yumurta';

  @override
  String get hcAllergenPeanuts => 'Yer fıstığı';

  @override
  String get hcAllergenNuts => 'Kuruyemiş';

  @override
  String get hcAllergenWheat => 'Buğday ve gluten';

  @override
  String get hcAllergenFish => 'Balık';

  @override
  String get hcAllergenShellfish => 'Kabuklu deniz ürünleri';

  @override
  String get hcAllergenSesame => 'Susam';

  @override
  String get hcAllergenSoy => 'Soya';

  @override
  String get hcAllergyWarning => 'Öneriler garanti değildir: içindekileri her zaman kendin kontrol et.';

  @override
  String get hcSaveFailed => 'Kaydedilmedi. Bu yalnızca yetişkinler içindir ve internet gerektirir.';

  @override
  String get rmFasting => 'Oruçluyum';

  @override
  String get rmWaterAlert => 'Akşam ile imsak arasında su içmeyi hatırlat';

  @override
  String get rmWaterHint => 'Ramazan\'da veya “Oruçluyum” açıkken çalışır';

  @override
  String get rmWaterTitle => 'Su vakti';

  @override
  String get rmWaterBody => 'İmsaktan önce yavaşça bir bardak';

  @override
  String rmEasyOn(String items) {
    return 'Kilerinden sahurda az tüket: $items';
  }

  @override
  String rmPrefer(String items) {
    return 'Kilerinden sahura iyi gelenler: $items';
  }

  @override
  String get rmMedsTitle => 'Bazı ilaç saatleri oruç vaktine denk geliyor';

  @override
  String get rmMedsBody => 'Doktoruna danış, saati kendin değiştirme. İlaç hatırlatmaları aynen kalır.';

  @override
  String get rmOpenPharmacy => 'Eczaneyi aç';

  @override
  String get rmFamilyTitle => 'Evin sahuru';

  @override
  String get rmFamilyNone => 'Henüz saat belirlenmedi';

  @override
  String rmFamilyTime(String time) {
    return 'Saat: $time';
  }

  @override
  String rmFamilySuggest(String time) {
    return 'Çoğunuza uyan: $time';
  }

  @override
  String get rmFamilySet => 'Saati belirle';

  @override
  String get rmFamilyUse => 'Öneriyi kullan';

  @override
  String rmNotSuit(String names) {
    return 'Bu saat $names için uygun değil';
  }

  @override
  String rmUnknown(int count) {
    return 'Uyku saatini söylemeyen kişi sayısı: $count. Onlara sor.';
  }

  @override
  String get rmBeforeFajr => 'Sahur imsaktan önce olmalı';

  @override
  String get rmSaveFailed => 'Kaydedilmedi. İnternet gerekiyor.';

  @override
  String get rmPlanTitle => 'Sahur çevresinde uykun';

  @override
  String get rmPlanAsk => 'Genelde ne zaman yatıp kalktığını söyle. Söylemeden tahmin yürütmeyiz.';

  @override
  String get rmPlanSet => 'Uyku saatlerimi gir';

  @override
  String get rmPlanBed => 'Genelde kaçta yatarsın?';

  @override
  String get rmPlanWake => 'Kaçta kalkarsın?';

  @override
  String rmPlanFirst(String from, String to) {
    return '$from ile $to arasında uyu';
  }

  @override
  String rmPlanSecond(String from, String to) {
    return 'Sabah namazından sonra $from ile $to arası';
  }

  @override
  String rmPlanNap(int minutes) {
    return 'Öğleden sonra yaklaşık $minutes dakika kestir';
  }

  @override
  String rmPlanBusy(String time) {
    return 'O sabahki ilk işin: $time';
  }

  @override
  String get rmSleepRange => 'Yatış 20.00–03.00, kalkış 04.00–12.00 arası olmalı';

  @override
  String get rxTitle => 'Eczane radarı';

  @override
  String get rxIntro => 'Seyahatte de olsan çevrendeki en yakın açık eczaneler.';

  @override
  String get rxTravel => 'Seyahatte misin? Yolculuğa yetecek ve biraz fazla ilacını reçetenle birlikte yanına al. İnsülin kullanıyorsan ve saat farkı varsa saatleri doktoruna sor.';

  @override
  String get rxMedicine => 'İlaç adı (isteğe bağlı)';

  @override
  String get rxFind => 'Çevremde ara';

  @override
  String get rxWebToo => 'İlacı web sayfalarında da ara';

  @override
  String get rxNoLocation => 'En yakın eczaneyi bulmak için konumun gerekiyor.';

  @override
  String get rxFailed => 'Arama yapılamadı. Tekrar dene.';

  @override
  String get rxNone => 'Çevrende eczane bulunamadı.';

  @override
  String get rxOpen24 => '24 saat açık';

  @override
  String get rxOpenNow => 'Şu an açık';

  @override
  String get rxClosedNow => 'Şu an kapalı';

  @override
  String get rxUnknownHours => 'Saatler bilinmiyor: gitmeden önce arayıp doğrula';

  @override
  String rxToday(String hours) {
    return 'Bugün: $hours';
  }

  @override
  String get rxSourceOfficial => 'Saatler eczanenin sitesinden';

  @override
  String get rxSourceOsm => 'Saatler OpenStreetMap\'ten';

  @override
  String get rxSourceGoogle => 'Saatler Google\'dan';

  @override
  String get rxAttribution => 'Yer verileri: © OpenStreetMap katkıcıları, bir kısmı Google\'dan.';

  @override
  String rxSold(String week) {
    return 'İşaret: burada satıldı, $week haftası (bir müşteri fişinden)';
  }

  @override
  String rxFound(String week) {
    return 'İşaret: biri ilacı burada buldu, $week haftası';
  }

  @override
  String rxSeenOpen(String week) {
    return 'İşaret: biri açık buldu, $week haftası';
  }

  @override
  String rxVisited(String week) {
    return 'İşaret: biri oradaydı, $week haftası';
  }

  @override
  String get rxCallFirst => 'Gitmeden önce arayıp doğrula.';

  @override
  String get rxSightings => 'Bu ilaç için şehrinde görülenler';

  @override
  String get rxWeb => 'Web aramasından, doğrulama değil';

  @override
  String get rxNeverAvailable => 'Zad bir ilacın stokta olduğunu garanti edemez ve başka ilaç önermez. Etken maddeyi yalnızca eczacıya sor.';

  @override
  String get rxCall => 'Ara';

  @override
  String get rxMap => 'Harita';

  @override
  String get rxFoundOpen => 'Açık buldum';

  @override
  String get rxFoundIt => 'İlacı buldum';

  @override
  String get rxShareTitle => 'Başkalarının ilaç bulmasına yardım et';

  @override
  String get rxShareBody => 'Sen açana kadar kapalı. Paylaşılan: eczane fişindeki ilaç adı, eczane, şehir ve hafta. Sokak uyarıları açıkken bir eczaneye ulaşırsan: birinin orada olduğu. Ad, fiyat, fotoğraf veya saat yok; günler sonra görünür. Psikiyatri, bağımlılık, cinsel yolla bulaşan hastalık, doğurganlık ve kürtaj ilaçları asla paylaşılmaz. İstediğin zaman kapatabilirsin; önceden paylaşılanlar anonimdir ve sana bağlanamaz.';

  @override
  String get rxShareFirst => 'Önce \"Başkalarının ilaç bulmasına yardım et\" seçeneğini aç.';

  @override
  String get rxShareFailed => 'Kaydedilmedi. İnternet gerekiyor.';

  @override
  String get rxThanks => 'Teşekkürler. Birkaç gün içinde başkaları görecek.';

  @override
  String get rxSensitive => 'Bu ilaç asla paylaşılmayanlardan.';

  @override
  String get rxNotSaved => 'Şu an kaydedilemedi.';

  @override
  String get psTitle => 'Bana özel';

  @override
  String get psMenuSubtitle => 'Sana ait notlar, eşyalar ve harcamalar, şifreli';

  @override
  String get psOnlyYou => 'Buradakiler yalnızca sana ait. Biz bile göremeyiz';

  @override
  String get psIntro => 'Özel notlar, eşyaların, harcamaların ve döngü takibi. Hepsi kaydedilmeden önce telefonunda şifrelenir.';

  @override
  String get psNotInBudget => 'Buraya yazılan harcamalar ev bütçesine eklenmez.';

  @override
  String get psStart => 'Alanı aç';

  @override
  String get psRecoveryTitle => 'Kurtarma anahtarı';

  @override
  String get psRecoveryExplain => 'Verilerini yeni telefonda geri getiren tek anahtar budur. Kopyala ve bu telefonun dışında güvenli bir yerde sakla.';

  @override
  String get psRecoveryWarning => 'Hem bu anahtarı hem telefonunu kaybedersen veriler kalıcı olarak gider. Biz kurtaramayız.';

  @override
  String get psCopy => 'Anahtarı kopyala';

  @override
  String get psCopied => 'Kopyalandı';

  @override
  String get psSavedConfirm => 'Anahtarı güvenli bir yere kaydettim';

  @override
  String get psPin => 'PIN (4-8 rakam)';

  @override
  String get psPinAgain => 'PIN tekrar';

  @override
  String get psActivate => 'Etkinleştir';

  @override
  String get psRestoreExplain => 'Bu alan hesabında zaten açık. Kurtarma anahtarını gir ve bu telefon için bir PIN seç.';

  @override
  String get psRestore => 'Geri yükle';

  @override
  String get psMistyped => 'Anahtar eksik veya yanlış yazılmış';

  @override
  String get psWrongKey => 'Bu, bu alanın anahtarı değil';

  @override
  String get psFailed => 'Bağlanılamadı. İnternetini kontrol edip tekrar dene.';

  @override
  String get psRetry => 'Tekrar dene';

  @override
  String get psUnlock => 'Aç';

  @override
  String get psWrongPin => 'PIN yanlış';

  @override
  String psPinWait(int seconds) {
    return '$seconds saniye bekleyip tekrar dene';
  }

  @override
  String get psForgotPin => 'PIN kodumu unuttum';

  @override
  String get psStartOver => 'Anahtarım kayboldu: alanı sil ve baştan başla';

  @override
  String get psDeleteSpace => 'Tüm alanı sil';

  @override
  String get psDeleteSpaceConfirm => 'Alandaki her şey sunucudan ve bu telefondan kalıcı olarak silinecek. Devam edilsin mi?';

  @override
  String get psShowKey => 'Kurtarma anahtarını göster';

  @override
  String get psLock => 'Kilitle';

  @override
  String get psTabNotes => 'Notlar';

  @override
  String get psTabItems => 'Eşyalarım';

  @override
  String get psTabExpenses => 'Harcamalarım';

  @override
  String get psTabCycle => 'Döngü';

  @override
  String get psEmptyNotes => 'Henüz not yok';

  @override
  String get psEmptyItems => 'Henüz eşya yok';

  @override
  String get psEmptyExpenses => 'Henüz harcama yok';

  @override
  String get psEmptyCycle => 'Henüz kayıt yok';

  @override
  String get psEmptyHint => 'Eklemek için + tuşuna bas';

  @override
  String get psAdd => 'Ekle';

  @override
  String get psSave => 'Kaydet';

  @override
  String get psCancel => 'Vazgeç';

  @override
  String get psDelete => 'Sil';

  @override
  String get psDeleteConfirm => 'Bu kayıt silinsin mi?';

  @override
  String get psNote => 'Not';

  @override
  String get psItemName => 'Ne olduğu';

  @override
  String get psAmount => 'Tutar';

  @override
  String get psExpenseWhat => 'Ne için';

  @override
  String psTotal(String total) {
    return 'Bu ay: $total';
  }

  @override
  String psPeriodStart(String day) {
    return 'Başlangıç: $day';
  }

  @override
  String psPeriodEnd(String day) {
    return 'Bitiş: $day';
  }

  @override
  String get psPeriodEndOpen => 'Bitiş: henüz değil';

  @override
  String get psSevere => 'Belirtiler şiddetli';

  @override
  String get psSymCramps => 'Kramp';

  @override
  String get psSymHeadache => 'Baş ağrısı';

  @override
  String get psSymBack => 'Bel ağrısı';

  @override
  String get psSymFatigue => 'Yorgunluk';

  @override
  String get psSymMood => 'Ruh hali değişimi';

  @override
  String get psSymBloating => 'Şişkinlik';

  @override
  String get psSymNausea => 'Bulantı';

  @override
  String get psSymDizzy => 'Baş dönmesi';

  @override
  String get psSymHeavy => 'Yoğun kanama';

  @override
  String psEstimate(String day) {
    return 'Sonraki (tahmini): $day civarı';
  }

  @override
  String psEstimateRange(String from, String to) {
    return 'Olası aralık: $from - $to';
  }

  @override
  String get psEstimateNeeds => 'Tahmin için en az iki başlangıç kaydet';

  @override
  String get psEstimateNote => 'Bu yalnızca bir tahmindir: doğum kontrolü, doğurganlık planlaması veya teşhis değildir.';

  @override
  String get psSeeDoctor => 'Bir doktora danışman iyi olur';

  @override
  String get psSupply => 'Öncesinde malzemeleri hatırlat';

  @override
  String get psSupplyHint => 'Bu telefonda ayrıntı göstermeyen bir hatırlatma';

  @override
  String get psReminderText => 'Zad\'dan bir hatırlatma';

  @override
  String homeDealsCheaperBy(String amount) {
    return 'Son ödediğinden $amount ucuz';
  }

  @override
  String homeDealsPaid(String price, String name) {
    return '$name için $price ödedin';
  }

  @override
  String get brainCardAnalysisTitle => 'Zad analizi';

  @override
  String get brainCardAnalysisBody => 'Paran, evin, sağlığın ve ailen tek çizgide, bir de Zad\'ın buldukları';

  @override
  String get brainCardFamilyBody => 'Randevular, görevler ve aile ilaçları';

  @override
  String get periodReportTitle => 'Dönem raporu';

  @override
  String get periodReportBody => 'Bir hafta, ay veya üç ay; ev veya tek kişi';

  @override
  String get periodReportWeek => 'Hafta';

  @override
  String get periodReportMonth => 'Ay';

  @override
  String get periodReportQuarter => '3 ay';

  @override
  String get periodReportEveryone => 'Herkes';

  @override
  String get periodReportTotal => 'Harcanan';

  @override
  String periodReportCount(int count) {
    return 'İşlem sayısı: $count';
  }

  @override
  String periodReportRange(String from, String to) {
    return '$from – $to';
  }

  @override
  String periodReportChange(String pct) {
    return 'Önceki döneme göre %$pct';
  }

  @override
  String get periodReportTooFew => 'Oran veya karşılaştırma için işlem sayısı çok az.';

  @override
  String get periodReportByCategory => 'Kategoriye göre';

  @override
  String get periodReportByDay => 'Gün gün';

  @override
  String get periodReportShare => 'PDF indir veya paylaş';

  @override
  String get periodReportFailed => 'Dosya oluşturulamadı, tekrar dene.';

  @override
  String get chefSceneWash => 'Zado yıkıyor';

  @override
  String get chefSceneChop => 'Zado doğruyor';

  @override
  String get chefSceneKnead => 'Zado yoğuruyor';

  @override
  String get chefSceneStir => 'Zado karıştırıyor';

  @override
  String get chefScenePour => 'Zado ekliyor';

  @override
  String get chefSceneFry => 'Zado kızartıyor';

  @override
  String get chefSceneBoil => 'Ocakta';

  @override
  String get chefSceneBake => 'Fırında';

  @override
  String get chefSceneRest => 'Dinlenmeye bırak';

  @override
  String get chefSceneServe => 'Servis zamanı';

  @override
  String get chefSceneOther => 'Zado yanında';

  @override
  String get zadStatusNotOn => 'Açık değil';

  @override
  String get zadStatusStreets => 'Mağaza yakını uyarıları';

  @override
  String get zadStatusSleep => 'Uyku saati öğrenme';

  @override
  String get zadStatusBankIdle => 'Zad banka bildirimlerini okumuyor. Açarsan harcamaların kendiliğinden kaydedilir.';

  @override
  String get zadStatusStreetsIdle => 'Market veya eczane yanından geçerken evin eksiklerini hatırlatır.';

  @override
  String get zadStatusStreetsNoLocation => 'Konum kapalı veya reddedilmiş, mağaza uyarıları durdu.';

  @override
  String get zadStatusSleepOk => 'Gece ekran kilidi saatlerinden öğrenir; sen uyurken Zad bildirim göndermez.';

  @override
  String get zadStatusSleepIdle => 'Gece ekran kilidi saatlerini kullanır. Bildirim erişimi gerekir.';

  @override
  String get zadStatusSleepNoAccess => 'Açık, ama bildirim erişimi olmadan hiçbir şey kaydedilmiyor.';

  @override
  String get zadStatusTurnOn => 'Aç';

  @override
  String get zadStatusTurnOff => 'Kapat';

  @override
  String get zadStatusTurnOffSettings => 'Ayarlardan kapat';

  @override
  String get zadStatusYourCall => 'Neyin açık olacağına sen karar verirsin; istediğin zaman değiştirebilirsin.';

  @override
  String get activationStreetsFailed => 'Şu an açılamadı. «Mekanlarım» sayfasından tekrar dene.';

  @override
  String activationReminderTitle(String what) {
    return 'Aç: $what';
  }

  @override
  String get activationReminderBody => 'Açıktı, şimdi yeniden açılması gerekiyor. Geri istersen Zad\'ı aç.';

  @override
  String get zadStatusApps => 'Uygulamaların';

  @override
  String get zadStatusAppsOk => 'Zad seçtiğin uygulamaları okuyor.';

  @override
  String get zadStatusAppsIdle => 'Uygulama seçilmedi. Banka ve SMS, banka okumasına dahil.';

  @override
  String get zadStatusChoose => 'Seç';

  @override
  String get appChoiceTitle => 'Zad neleri okuyor?';

  @override
  String get appChoiceAskBody => 'Zad artık yalnızca SMS uygulamanı ve tanıdığı bankaları okuyor. Diğer uygulamalar (teslimat, mağaza, Absher veya tanımadığı bir banka) sen seçmedikçe okunmaz.';

  @override
  String get appChoiceAlways => 'SMS uygulaman ve Zad\'ın tanıdığı bankalar, erişim açıkken okunur. Bankanın uygulaması kaydedilmiyorsa aşağıdan seç.';

  @override
  String get appChoiceOffByDefault => 'Diğer her uygulama, sen açana kadar kapalıdır. Uygulama listesi yalnızca burada göstermek için telefonundan okunur; gönderilmez ve saklanmaz. Telefonunda yalnızca seçimin ve bildirim gönderen uygulamaların adları tutulur.';

  @override
  String get appChoiceNeverChat => 'WhatsApp ve Telegram gibi sohbet uygulamaları asla okunmaz; tek kullanımlık şifreler (OTP) gönderilmez.';

  @override
  String get appChoiceWhatIsSent => 'Ayıklama telefonda yapılır: tutar, reddedilen veya bekleyen ödeme, teklif, randevu, sonuç, kargo ya da resmi işlem içerenler ve tanınan bir banka uygulamasının tutarsız mesajları da Zad sunucusuna ve yapay zeka hizmetine (Google Gemini veya Groq) gönderilir; numaraları maskelenmiş bir kopya hesabını silene kadar saklanır.';

  @override
  String get appChoiceAbsher => 'Absher uygulamasından yalnızca tür ve tarih alınır; kimlik numarası, plaka veya kod alınmaz.';

  @override
  String get appChoiceChildNothing => 'Çocuk hesabında hiçbir bildirim okunmaz.';

  @override
  String get appChoiceChild => 'Çocuk hesabında hiçbir bildirim okunmaz.';

  @override
  String get appChoiceNeedsAccess => 'Seçimlerin çalışması için bildirim erişimi gerekir.';

  @override
  String get appChoiceSuggested => 'Telefonundan öneriler';

  @override
  String get appChoiceOthers => 'Telefonundaki diğer uygulamalar';

  @override
  String get appChoiceEmpty => 'Henüz gösterilecek uygulama yok.';

  @override
  String get appChoiceSearch => 'Uygulama ara';

  @override
  String get bankDiscloseReads => 'Uygulama kapalıyken bile okunur: SMS uygulamanın, Zad\'ın tanıdığı bankaların ve yalnızca senin seçtiğin uygulamaların bildirimleri.';

  @override
  String get bankDiscloseSends => 'Seni ilgilendirenlerin (tutar, ödeme, teklif, randevu, kargo) başlığı ve metni Zad sunucusuna, yapay zeka hizmetine (Google Gemini veya Groq) ve bağladıysan Telegram\'a gönderilir.';

  @override
  String get bankDiscloseWhy => 'Neden: harcamalarını kaydetmek ve sana hatırlatmak için. Satmayız, reklam için kullanmayız.';

  @override
  String get bankDiscloseOtp => 'Tek kullanımlık şifreler (OTP) yok sayılır.';

  @override
  String get bankDiscloseOff => 'İstediğin zaman telefon ayarlarından kapatabilirsin.';

  @override
  String get bankDiscloseMore => 'Tüm ayrıntılar';

  @override
  String get bankWaitingFirst => 'Açık • ilk bildirim bekleniyor';

  @override
  String get presenceTitle => 'Evde kim var';

  @override
  String get presenceShare => 'Durumumu aileyle paylaş';

  @override
  String get presenceShareNote => 'Yalnızca evde ya da dışarıda. Konumun kimseye gönderilmez.';

  @override
  String get presenceHome => 'Evde 🏠';

  @override
  String get presenceAway => 'Dışarıda 🚗';

  @override
  String get presenceAsleep => 'Evde — uyuyor 😴';

  @override
  String get presenceUnknown => 'Bilinmiyor';

  @override
  String get presenceSomeone => 'Aileden biri';

  @override
  String get presenceSaveWifi => 'Ev Wi-Fi ağını kaydet';

  @override
  String get presenceUpdateWifi => 'Ev Wi-Fi ağını güncelle';

  @override
  String get presenceWifiSaved => 'Ev Wi-Fi ağı kaydedildi';

  @override
  String get presenceNoWifi => 'Ev Wi-Fi ağına bağlan, konumu aç ve tekrar dene';

  @override
  String get presenceLocationWhy => 'Zad evde olduğunu anlayabilsin diye Android, uygulamayı kullanırken konum izni ister: ev Wi-Fi ağını okumak ve bulunduğun yeri yalnızca telefonunda karşılaştırmak için. Konumun gönderilmez.';

  @override
  String get presenceContinue => 'Devam';

  @override
  String get presenceFailed => 'Olmadı, tekrar dene';

  @override
  String get bankDiscloseTls => 'Verilerin aktarım sırasında küresel güvenlik standardıyla (TLS) şifrelenir.';

  @override
  String get brainStatusTitle => 'Zad\'ın durumu';

  @override
  String get brainStatusConnected => 'Bağlı';

  @override
  String get brainStatusOffline => 'Şu an Zad’a ulaşılamıyor';

  @override
  String get brainStatusChecking => 'Kontrol ediliyor…';

  @override
  String get brainStatusNotifications => 'Bildirimler';

  @override
  String get brainStatusBank => 'Banka mesajlarını okuma';

  @override
  String get brainStatusAllowed => 'İzinli';

  @override
  String get brainStatusAllow => 'İzin ver';

  @override
  String brainStatusQuota(int percent) {
    return 'Bugünkü hakkının %$percent kadarını kullandın';
  }

  @override
  String get brainMapTabSections => 'Bölümler';

  @override
  String get brainMapTabNetwork => 'Kişiler ve yerler';

  @override
  String brainNotesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count not',
      zero: 'not yok',
    );
    return '$_temp0';
  }

  @override
  String get hcBadgeDiabetes => 'Şeker';

  @override
  String get hcBadgeHypertension => 'Tansiyon';

  @override
  String get hcBadgeAllergy => 'Gıda alerjisi';

  @override
  String get hcBadgePregnancy => 'Hamilelik';

  @override
  String get hcThyroid => 'Tiroid sorunum var';

  @override
  String get hcBadgeThyroid => 'Tiroid';

  @override
  String get hcCholesterol => 'Kolesterolüm yüksek';

  @override
  String get hcBadgeCholesterol => 'Kolesterol';

  @override
  String get hcAsthma => 'Astımım var';

  @override
  String get hcBadgeAsthma => 'Astım';

  @override
  String get hcHeart => 'Kalp sorunum var';

  @override
  String get hcBadgeHeart => 'Kalp';

  @override
  String get hcKidney => 'Böbrek sorunum var';

  @override
  String get hcBadgeKidney => 'Böbrek';

  @override
  String get careTitle => 'Kontrollerim';

  @override
  String get careAskDoctor => 'Genel bir hatırlatma, tıbbi tavsiye değil. Sana uygun zamanı doktoruna sor.';

  @override
  String get careNever => 'Henüz tarih yok';

  @override
  String careLastDone(String date) {
    return 'Son seferi: $date';
  }

  @override
  String careNextDue(String date) {
    return 'Sıradaki yaklaşık: $date';
  }

  @override
  String get careOverdue => 'Zamanı geçti';

  @override
  String get careMarkDone => 'Bugün yaptırdım';

  @override
  String get careSaved => 'Kaydedildi';

  @override
  String get careCheckHba1c => 'HbA1c testi';

  @override
  String get careCheckEye => 'Göz muayenesi';

  @override
  String get careCheckKidneyUrine => 'Böbrekler için idrar tahlili';

  @override
  String get careCheckFoot => 'Ayak muayenesi';

  @override
  String get careCheckLipids => 'Yağ (lipid) tahlili';

  @override
  String get careCheckHomeBp => 'Evde tansiyon ölçümü';

  @override
  String get careCheckKidney => 'Böbrek kontrolü';

  @override
  String get careCheckTsh => 'Tiroid tahlili';

  @override
  String get careCheckKidneyFunction => 'Böbrek fonksiyon testi';

  @override
  String get hcMenuSubtitle => 'Zad’ın yemekte dikkate aldıkları';

  @override
  String get photoCapTitle => 'Bugünkü fotoğraflar bitti';

  @override
  String get photoCapMessage => 'Bugünkü ücretsiz fotoğraf hakkın doldu (günde 3). Yarın yenilenir. Sesle söyle ya da yaz.';

  @override
  String get photoUnavailableTitle => 'Fotoğraf okuma şu an kullanılamıyor';

  @override
  String get photoUnavailableMessage => 'Fotoğrafı şu an okuyamadım. Biraz sonra tekrar dene ya da sesle söyle.';

  @override
  String get photoSayIt => 'Sesle söyle';

  @override
  String get photoTypeIt => 'Elle yaz';

  @override
  String get placesNeedHome => 'Açık, ama Zad evin yerini henüz bilmiyor. Şu an evdeysen “Burası evim”e dokun ya da iki gecede öğrensin. Konum telefonunda kalır.';

  @override
  String get placesSetHome => 'Burası evim';

  @override
  String get placesSetHomeFailed => 'Konumun şu an alınamadı. Tekrar dene.';

  @override
  String get placesNeedAlways => 'Konum ayarlarında “Her zaman izin ver” eksik; onsuz uygulama kapalıyken çıkış kaydedilmez.';

  @override
  String get placesNeedLocation => 'Telefonunda konum kapalı ya da reddedilmiş.';

  @override
  String get placesOpenSettings => 'Ayarları aç';

  @override
  String get placesOutingsOff => 'Sokak uyarıları açıkken Zad ne zaman çıkıp döndüğünü ve ne harcadığını bilir; evinin yeri telefonundan çıkmaz.';

  @override
  String get placesOutingsFailed => 'Çıkışların okunamadı';

  @override
  String get placesRetry => 'Tekrar dene';

  @override
  String get placesOutingsFailedBody => 'Çıkışların duruyor, bağlantı getiremedi.';

  @override
  String homeDealsPaidHome(String price, String name) {
    return 'Evde $name için $price ödendi';
  }

  @override
  String dealsHouseholdSpent(String total, String name) {
    return '$name için hanenin toplam harcaması: $total (senin ödediğinden ayrı)';
  }

  @override
  String get compItemTamra => 'Hurma';

  @override
  String get compItemRumman => 'Nar';

  @override
  String get compItemGhayma => 'Bulut';

  @override
  String get compItemRoundGlasses => 'Yuvarlak gözlük';

  @override
  String get compItemBowTie => 'Papyon';

  @override
  String get compItemHeadphones => 'Kulaklık';

  @override
  String get compItemCrown => 'Taç';

  @override
  String get compItemSea => 'Deniz';

  @override
  String get compItemDesert => 'Çölde gün batımı';

  @override
  String get compItemSpace => 'Uzay';

  @override
  String get compLineTamra => 'Ben Hurma. Azar azar, ev bereketle dolar.';

  @override
  String get compLineRumman => 'Ben Nar. Yazılan her tanenin bir yeri var.';

  @override
  String get compLineGhayma => 'Ben Bulut. Hafifim, nazikçe hatırlatırım.';

  @override
  String get periodTopicSpending => 'Harcama';

  @override
  String get periodTopicPantry => 'Kiler';

  @override
  String get periodTopicPharmacy => 'Eczane';

  @override
  String get periodTopicFamily => 'Aile';

  @override
  String get periodPantryNow => 'Kilerin şu anki hali.';

  @override
  String periodPantryCounts(int total, int low) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total ürün, $low tanesi bitti ya da azalıyor',
      one: '$total ürün, $low tanesi bitti ya da azalıyor',
    );
    return '$_temp0';
  }

  @override
  String get periodPantryShare => 'Biten ya da azalan';

  @override
  String get periodPantryEmpty => 'Kiler boş.';

  @override
  String get periodPharmacyEmpty => 'Kayıtlı ilaç yok.';

  @override
  String get periodDosesNote => 'Yalnızca kaydedilen dozlar; uyum değerlendirmesi değildir.';

  @override
  String periodDosesLine(String name, int count) {
    return '$name: $count doz kaydedildi';
  }

  @override
  String periodMedicineOut(String name) {
    return '$name bitti.';
  }

  @override
  String get periodFamilyEmpty => 'Henüz hiçbir aile üyesi harcamasını seninle paylaşmıyor.';

  @override
  String get periodFamilyMe => 'Ben';

  @override
  String get periodFamilyNote => 'Son 30 gün. Yalnızca harcamasını paylaşanlar.';

  @override
  String periodFamilyTotal(String amount) {
    return 'Toplam: $amount';
  }

  @override
  String get periodTopicTasks => 'Görevler';

  @override
  String get periodTasksEmpty => 'Bu dönemde görev yok.';

  @override
  String get periodTasksNote => 'Dönemde verilen görevler ve kaçının bittiği.';

  @override
  String periodTasksLine(String name, int done, int total) {
    return '$name: $total görevden $done tamamlandı';
  }

  @override
  String get periodFamilyCategories => 'Ailenin en çok harcadığı yerler';

  @override
  String scanQrFound(String seller, String total) {
    return 'Bu faturada QR var: $seller, toplam $total.';
  }

  @override
  String get scanQrTotalOnly => 'Yalnızca toplamı kaydet';

  @override
  String get scanQrReadItems => 'Kalemleri oku';

  @override
  String get scanQrTotalRead => 'Toplam QR\'dan okundu. Kontrol edip onayla';

  @override
  String scanMismatch(String sum, String total) {
    return 'Kalemlerin toplamı $sum, genel toplam $total ile uyuşmuyor. Vergi, teslimat, indirim ya da yanlış okunan bir satır olabilir. Hangisi kaydedilsin?';
  }

  @override
  String scanMismatchPrinted(String total) {
    return 'Genel toplam $total';
  }

  @override
  String scanMismatchSum(String sum) {
    return 'Kalemler $sum';
  }

  @override
  String get scanMismatchRetake => 'Tekrar çek';

  @override
  String get profileEditName => 'Adı değiştir';

  @override
  String get profileEditNameFailed => 'Ad şu anda kaydedilemedi. Tekrar dene.';

  @override
  String twinContextWeekend(String higher, int percent) {
    String _temp0 = intl.Intl.selectLogic(
      higher,
      {
        'weekend': 'Hafta sonu diğer günlerden yaklaşık %$percent fazla harcıyorsun',
        'other': 'Hafta sonu diğer günlerden yaklaşık %$percent az harcıyorsun',
      },
    );
    return '$_temp0';
  }

  @override
  String twinContextRain(String higher, int percent) {
    String _temp0 = intl.Intl.selectLogic(
      higher,
      {
        'rainy': 'Yağmurlu günlerde kuru günlerden yaklaşık %$percent fazla harcıyorsun',
        'other': 'Yağmurlu günlerde kuru günlerden yaklaşık %$percent az harcıyorsun',
      },
    );
    return '$_temp0';
  }

  @override
  String twinEvidenceContext(int count) {
    return '$count harcama günü karşılaştırıldı';
  }

  @override
  String get msDisclaimer => 'Bu yalnızca kutuda veya reçetede yazanları tanıtır. Tavsiye değildir, doktorunun veya eczacının yerine geçmez. Zad, tedavi veya satın alma kararlarından sorumlu değildir. Fiyatlar yaklaşıktır ve değişebilir.';

  @override
  String get msEntryBox => 'İlaç kutusunu tara';

  @override
  String get msEntryRx => 'Reçeteyi tara';

  @override
  String get msHomeTitle => 'İlacını tanı';

  @override
  String get msHomeIntro => 'Bir kutunun veya reçetenin fotoğrafını çek; üzerinde yazanları, fiyatlarını ve en yakın eczaneleri gör. Yalnızca bilgi, tavsiye değil.';

  @override
  String get msConsentTitle => 'İlaç fotoğraflarını okumaya onayın';

  @override
  String get msConsentBody => 'Fotoğraf yalnızca üzerindeki yazıyı okuyan bir yapay zekâ hizmetine gönderilir ve saklanmaz. Okunan metin yalnızca bir reçetede Kaydet\'e dokunursan saklanır. Fiyatlar yalnızca ilaç adıyla aranır, adın veya hastanın adı kullanılmaz. Onayını istediğin zaman geri çekebilirsin.';

  @override
  String get msConsentAgree => 'Kabul ediyorum, devam';

  @override
  String get msConsentWithdraw => 'Onayı geri çek';

  @override
  String get msChildBlocked => 'İlaç tarama çocuk hesabında kullanılamaz.';

  @override
  String get msReading => 'Fotoğraftaki yazı okunuyor...';

  @override
  String get msUnclear => 'Fotoğraf okunamadı. Daha yakından ve daha iyi ışıkta dene.';

  @override
  String get msFailed => 'Bir sorun oluştu. Tekrar dene.';

  @override
  String get msBoxTitle => 'İlaç bilgisi';

  @override
  String get msRxTitle => 'Reçete bilgisi';

  @override
  String get msPrinted => 'Kutuda yazan';

  @override
  String msStrength(String value) {
    return 'Doz gücü: $value';
  }

  @override
  String msForm(String value) {
    return 'Form: $value';
  }

  @override
  String msActive(String value) {
    return 'Etken madde: $value';
  }

  @override
  String get msPriceTitle => 'Fiyat';

  @override
  String get msNoPrice => 'Fiyat bulunamadı';

  @override
  String msYourLast(String price, String date) {
    return 'En son $price ödedin ($date)';
  }

  @override
  String get msCrowdLabel => 'Yakındaki Zad müşterilerinden benzer fiyat';

  @override
  String msCrowdLine(String price, int count, String date) {
    return '$count bildirimden $price, son bildirim $date';
  }

  @override
  String get msLabelOfficial => 'Resmî fiyat';

  @override
  String get msLabelStore => 'Mağaza fiyatı';

  @override
  String msSourceLine(String source, String date) {
    return 'Kaynak: $source, $date';
  }

  @override
  String get msNearest => 'En yakın eczaneler';

  @override
  String get msNoPharmacies => 'En yakın eczaneler bulunamadı (konum gerekli).';

  @override
  String get msAvailTitle => 'Bulunabilir';

  @override
  String msAvailLine(String pharmacy, String week) {
    return '$pharmacy: müşteri bildirimine göre, $week haftası';
  }

  @override
  String get msAvailUnknown => 'Stok bilinmiyor. Gitmeden önce eczaneyi ara.';

  @override
  String get msForTitle => 'Ne için kullanılır';

  @override
  String msForPrinted(String text) {
    return 'Prospektüse/kutuya göre: $text';
  }

  @override
  String get msForUnknown => 'Fotoğraftakinde yazmıyor. Eczacıya sor.';

  @override
  String get msIllegible => 'Okunmuyor, eczacıya sor';

  @override
  String msRxQty(String value) {
    return 'Miktar: $value';
  }

  @override
  String msRxLinePrice(String price) {
    return 'Hesaplanan fiyat: $price';
  }

  @override
  String msRxTotal(String total) {
    return 'Yaklaşık toplam: $total';
  }

  @override
  String get msRxNoTotal => 'Bir satırın fiyatı yok veya okunmuyor, bu yüzden toplam yok.';

  @override
  String get msRxSave => 'Kaydet';

  @override
  String get msRxSaved => 'Okunan metin fotoğrafsız kaydedildi.';

  @override
  String get msShareTitle => 'İlaç fiyatlarını komşularla paylaş';

  @override
  String get msShareBody => 'Eczaneden bir alışveriş kaydettiğinde yalnızca ilaç, fiyat, şehir ve gün paylaşılır; adın veya adresin asla. Sen açana kadar kapalıdır.';

  @override
  String get msOpenSource => 'Kaynağı aç';

  @override
  String get msSaveFailed => 'Kaydedilmedi. İnternet gerekiyor.';

  @override
  String get glSceneZadoLabel => 'Zado glikoz ölçüm cihazını tutuyor';

  @override
  String get glSceneMeterLabel => 'Glikoz ölçüm cihazı';

  @override
  String glSceneLabelReading(String value) {
    return 'Son ölçüm $value';
  }

  @override
  String get glSceneLabelNone => 'Henüz ölçüm yok';

  @override
  String get glSceneHint => 'Yeni ölçüm eklemek için uzun bas';

  @override
  String glSceneMeasured(String value) {
    return 'Son ölçümün $value';
  }

  @override
  String get glSceneNone => 'Henüz ölçüm yok. İlk ölçümünü eklemek için Zado\'ya uzun bas.';

  @override
  String get glSceneInRange => 'Ölçümün doktorunun belirlediği sınırlar içinde. Harika!';

  @override
  String get glSceneNoLimits => 'Bu, kaydettiğin son ölçüm. Doktorunun sınırlarını ayarlardan ekle.';

  @override
  String get glSceneOpenAlert => 'Uyarıyı aç';

  @override
  String get learnedTitle => 'Zad\'ın öğrendikleri';

  @override
  String get learnedEyebrow => 'Gizliliğin';

  @override
  String get learnedState => 'Zad\'ın senin hakkında öğrendiği her şey, açıkça';

  @override
  String get learnedPendingTitle => 'Onayını bekleyenler';

  @override
  String get learnedLogTitle => 'Öğrendikleri';

  @override
  String get learnedEmpty => 'Zad henüz senin hakkında bir şey öğrenmedi.';

  @override
  String get learnedUnnamed => 'Öğrendiği bir şey';

  @override
  String get learnedPlansTitle => 'Biten planlar';

  @override
  String get learnedPlanAll => 'Hepsi yapıldı';

  @override
  String learnedPlanPart(int percent) {
    return '%$percent yapıldı';
  }

  @override
  String get learnedPlanChanged => 'Değiştirildi';

  @override
  String get learnedSettingsBody => 'Zad\'ın senin hakkında öğrendikleri ve kaydı';

  @override
  String get placesNeedNotifications => 'Zad için bildirimler kapalı; bir dükkâna vardığında uyarı görünmez.';

  @override
  String get placesAllowNotifications => 'Bildirimleri aç';

  @override
  String pantryUnitShown(String unit, String stored) {
    String _temp0 = intl.Intl.selectLogic(
      unit,
      {
        'piece': 'adet',
        'kilo': 'kg',
        'gram': 'g',
        'litre': 'litre',
        'box': 'kutu',
        'bag': 'poşet',
        'bottle': 'şişe',
        'crate': 'kasa',
        'other': '$stored',
      },
    );
    return '$_temp0';
  }

  @override
  String get popularStoresHeader => 'Ülkendeki popüler mağazalar';

  @override
  String get popularStoresEmpty => 'Ülken için henüz mağaza listelenmedi.';

  @override
  String popularStoresOpen(String store) {
    return '$store mağazasını aç';
  }

  @override
  String get quickExpenseSavedToast => 'Harcama kaydedildi';

  @override
  String get quickExpenseUndo => 'Geri al';

  @override
  String get compEmptyMsg => 'Henüz arkadaş verisi yok. Biraz sonra tekrar dene.';

  @override
  String get peopleTitle => 'Evde seninle kim yaşıyor?';

  @override
  String get peopleHint => 'İsteğe bağlı. Senin hesabına kaydedilir.';

  @override
  String get peopleEmpty => 'Henüz kimse eklenmedi.';

  @override
  String get peopleAdd => 'Kişi ekle';

  @override
  String get peopleName => 'Ad';

  @override
  String get peopleAge => 'Yaş';

  @override
  String get peopleConfirm => 'Ekle';

  @override
  String get peopleCancel => 'Geri';

  @override
  String get peopleRemove => 'Kaldır';

  @override
  String peopleRemoveTitle(String name) {
    return '$name evden kaldırılsın mı?';
  }

  @override
  String peopleBorn(String year) {
    return '$year doğumlu';
  }

  @override
  String get peopleExists => 'Bu ad zaten kayıtlı.';

  @override
  String get peopleNotSaved => 'Kaydedilmedi. Tekrar dene.';

  @override
  String get peopleRelationSpouse => 'Eş';

  @override
  String get peopleRelationBrother => 'Erkek kardeş';

  @override
  String get peopleRelationSister => 'Kız kardeş';

  @override
  String get peopleRelationGrandfather => 'Büyükbaba';

  @override
  String get peopleRelationGrandmother => 'Büyükanne';

  @override
  String get alarmNoticeTitle => 'Zad alarmı';

  @override
  String alarmNoticeBody(String time) {
    return '$time alarmını kurmak için dokun';
  }

  @override
  String get navFourToday => 'Bugün';

  @override
  String get navFourFamily => 'Aile';

  @override
  String get navFourHome => 'Ev';

  @override
  String get navFourMoney => 'Para';

  @override
  String get navFourAskZad => 'Zad\'a sor';

  @override
  String get fdlSosTitle => 'Acil çağrıyı onayla';

  @override
  String get fdlSosBody => 'Tüm aile üyelerine hemen yardıma ihtiyacın olduğunu bildiren bir uyarı gidecek. Emin misin?';

  @override
  String get fdlSosSend => 'Çağrıyı gönder';

  @override
  String fdlShareInviteText(String code, String link) {
    return 'Zad uygulamasında aileme katıl!\nDavet kodu: $code\nYa da bağlantıyı aç: $link';
  }

  @override
  String get fdlShareSubject => 'Daveti paylaş';

  @override
  String get fdlInviteTitle => 'Yeni üyeleri davet et';

  @override
  String get fdlMethodLink => 'Bağlantı';

  @override
  String get fdlMethodCode => 'Kod';

  @override
  String get fdlScanToJoin => 'Katılmak için kodu tara:';

  @override
  String get fdlInviteLinkLabel => 'Davet bağlantısı:';

  @override
  String get fdlInviteCodeLabel => 'Davet kodu:';

  @override
  String get fdlShareViaWhatsApp => 'WhatsApp ile paylaş:';

  @override
  String get fdlAllApps => 'Tüm uygulamalar';

  @override
  String fdlShareQrText(String link) {
    return 'Zad uygulamasında aileme katıl! Kodu tara: $link';
  }

  @override
  String fdlShareLinkText(String link) {
    return 'Zad uygulamasında aileme katıl!\nDavet bağlantısı: $link';
  }

  @override
  String fdlShareCodeText(String code) {
    return 'Zad uygulamasında aileme katıl!\nDavet kodu: $code';
  }

  @override
  String get fdlAliasHint => 'örn. Oğul Ahmet';

  @override
  String get fdlCodeHint => 'örn. ZAD-1234';

  @override
  String get fdlPasteInvite => 'Davet bağlantısını ya da kodunu yapıştır';

  @override
  String get fdlChoreAddTitle => 'Yeni görev ekle';

  @override
  String get fdlChoreHint => 'örn. Odayı topla';

  @override
  String get fdlRewardLabel => 'Ödül';

  @override
  String fdlRewardLabelCurrency(String currency) {
    return 'Ödül ($currency)';
  }

  @override
  String get fdlAssignee => 'Görevli:';

  @override
  String get fdlDueOptional => 'Teslim tarihi (isteğe bağlı)';

  @override
  String get fdlGroceryTitle => 'Alışverişe ekle';

  @override
  String get fdlGroceryHint => 'örn. süt';

  @override
  String get fdlRequestTitle => 'Harçlık ya da alışveriş talebi';

  @override
  String get fdlRequestWhat => 'Ne almak istiyorsun?';

  @override
  String get fdlRequestAmount => 'İstenen tutar';

  @override
  String fdlRequestAmountCurrency(String currency) {
    return 'İstenen tutar ($currency)';
  }

  @override
  String get fdlRequestSend => 'Talebi gönder';

  @override
  String fdlLimitBody(String name) {
    return '$name için günlük/haftalık en yüksek harcamayı belirle. Sınırı kaldırmak için boş bırak.';
  }

  @override
  String fdlLimitDaily(String currency) {
    return 'Günlük sınır ($currency)';
  }

  @override
  String fdlLimitWeekly(String currency) {
    return 'Haftalık sınır ($currency)';
  }

  @override
  String get fdlClosingDayAfter => 'İki gün sonra';

  @override
  String get fdlClosingWeek => 'Bir hafta sonra';

  @override
  String get fdlClosingByMe => 'Ben kapatırım';

  @override
  String get fdlPollTitle => 'Aile oylaması';

  @override
  String get fdlPollQuestion => 'Soru';

  @override
  String fdlPollOption(int n) {
    return 'Seçenek $n';
  }

  @override
  String get fdlPollAddOption => '+ Seçenek ekle';

  @override
  String get fdlPollCloses => 'Ne zaman kapanır?';

  @override
  String get fdlPollSend => 'Oylamayı gönder';

  @override
  String get prfMemorySubtitle => 'Zad yardımcı olmak için harcamandan ve stokundan öğrenir — öğrendiklerini gör, istediğini sil';

  @override
  String get prfLogSubtitle => 'Zad\'ın senin için kaydettiği ya da değiştirdiği her şey';

  @override
  String get prfAssistantAlertsTitle => 'Akıllı asistan uyarıları';

  @override
  String get prfAssistantAlertsSubtitle => 'Akıllı uyarıları yönet';

  @override
  String get prfNewGoalTitle => 'Yeni yaşam hedefi';

  @override
  String get prfNewGoalSubtitle => 'Zad bir tasarruf hedefini ya da alışkanlığı seninle takip etsin';

  @override
  String get prfEditProfileTitle => 'Profili düzenle';

  @override
  String get prfEditProfileSubtitle => 'Ad ya da takma ad';

  @override
  String get prfFamilyTitle => 'Aileyi yönet';

  @override
  String get prfFamilySubtitle => 'Üyeler ve yetkiler';

  @override
  String get prfRegionalTitle => 'Bölgesel ayarlar';

  @override
  String get prfRegionalSubtitle => 'Ülke ve para birimi';

  @override
  String get prfSupportTitle => 'Destek';

  @override
  String get prfSupportSubtitle => 'Şikayet ya da sorun mu var? Destek ekibiyle konuş';

  @override
  String get prfTermsSubtitle => 'Kullanım ve gizlilik politikası';

  @override
  String get prfDeleteAccountTitle => 'Hesabı sil';

  @override
  String get prfDeleteAccountSubtitle => '14 günlük süreden sonra silinir';

  @override
  String get prfBudgetTitle => 'Bütçe ve ödeme yöntemleri';

  @override
  String get prfBudgetSubtitle => 'Aylık bütçe ve banka bağlantısı';

  @override
  String get prfStatementSubtitle => 'Bankadan CSV hesap özeti içe aktar';

  @override
  String get prfAchievementsSubtitle => 'Fiyat katkılarından kazandığın puanlar ve başarılar';

  @override
  String get prfSignOut => 'Çıkış yap';

  @override
  String get prfDeleteBody => 'Hesabını şimdi kapatacağız, 14 gün sonra hesap ve tüm verileri kalıcı olarak silinecek. Fikrini değiştirirsen o süre dolmadan aynı hesapla giriş yap, geri getirebilirsin.';

  @override
  String get prfDeleteConfirm => 'Evet, hesabı sil';

  @override
  String get prfDeleteFailed => 'Hesap silinemedi. Bağlantını kontrol edip tekrar dene.';

  @override
  String get prfSaved => 'Değişiklikler kaydedildi';

  @override
  String get prfSaveFailed => 'Değişiklikler kaydedilemedi — bağlantını kontrol edip tekrar dene';

  @override
  String get prfEditNameTitle => 'Adı düzenle';

  @override
  String get prfGoalName => 'Hedef adı';

  @override
  String get prfGoalMetricEg => 'Nasıl ölçeceğiz? (örn. ayda 500 EGP)';

  @override
  String get prfGoalMetricSa => 'Nasıl ölçeceğiz? (örn. ayda 500 SAR)';

  @override
  String get prfGoalDeadline => 'Bitiş tarihi (isteğe bağlı)';

  @override
  String get prfGoalDeadlineHint => 'örn. 2026-12-31';

  @override
  String get prfGoalSave => 'Kaydet';

  @override
  String get prfAliasLabel => 'Ad / takma ad';

  @override
  String get prfAliasHint => 'örn. Baba';

  @override
  String get prfSaveChanges => 'Değişiklikleri kaydet';

  @override
  String get prfCurrency => 'Para birimi';

  @override
  String get prfCurrencyAuto => 'Para birimi yukarıda seçtiğin ülkeye göre otomatik belirlenir';

  @override
  String prfChangeCountryTitle(String country) {
    return 'Ülkeyi $country olarak değiştir?';
  }

  @override
  String prfCurrencyWillBe(String symbol, String code) {
    return 'Para birimi $code olacak.';
  }

  @override
  String prfLimitConverted(String from, String to) {
    return 'Aylık sınırın $from değerinden $to değerine dönüşecek, kategori bütçeleri de öyle.';
  }

  @override
  String get prfNoRate => 'Dönüşüm oranını bilmiyorum, bu yüzden aylık sınırın aynı rakamda kalacak — değişiklikten sonra gözden geçir.';

  @override
  String get prfChange => 'Değiştir';

  @override
  String get prfKidsRelockTitle => 'Çocuk modunu yeniden kilitle';

  @override
  String get prfKidsRelockSubtitle => 'Cihazı çocuk moduna geri alır';

  @override
  String get prfKidsEnterTitle => 'Çocuk moduna geç';

  @override
  String get prfKidsEnterSubtitle => 'Cihazı çocuğuna kısa süreliğine verirken — çıkmak için PIN gerekir';

  @override
  String get psNoFamily => 'Şu anda hiçbir aileye katılmadın.';

  @override
  String get psFamilyInviteCode => 'Aile davet kodu';

  @override
  String get psKickFailed => 'Üye çıkarılamadı, lütfen sonra tekrar dene.';

  @override
  String get psRoleFailed => 'Yetki değiştirilemedi, lütfen sonra tekrar dene.';

  @override
  String get psPromoteAdmin => 'Yönetici yap';

  @override
  String get psDemoteMember => 'Üyeye geri döndür';

  @override
  String get psSetChild => 'Çocuk olarak ayarla';

  @override
  String get psKickMember => 'Üyeyi çıkar';

  @override
  String get psBudgetPageTitle => 'Ödeme yöntemleri ve bütçe';

  @override
  String get psCurrentMonthlyBudget => 'Güncel aylık bütçe';

  @override
  String get psDiagNoPermission => 'İzin verilmemiş — bildirim erişimi ayarlarından aç';

  @override
  String get psDiagNotBound => 'Servis bağlı değil — yeniden bağla düğmesine bas';

  @override
  String get psDiagNoNotifs => 'Servis bağlı ama bildirim ulaşmıyor — requestRebind dene';

  @override
  String get psDiagWaiting => 'Test bildiriminin dinleyiciye ulaşması bekleniyor...';

  @override
  String get psDiagAllGood => 'İzleme tamamen çalışıyor';

  @override
  String get psDiagFiltering => 'Dinleyici yakaladı ve filtreleme çalışıyor';

  @override
  String get psDiagUnknown => 'Bilinmeyen durum — tekrar dene';

  @override
  String psParseOk(String amount, String kind) {
    return 'Ayrıştırma başarılı ✓\nTutar: $amount\nİşyeri: —\nTür: $kind';
  }

  @override
  String get psKindCompleted => 'Tamamlanan işlem';

  @override
  String get psKindPending => 'Beklemede';

  @override
  String get psKindInfo => 'Bilgi';

  @override
  String get psKindAmbiguous => 'Sunucuda doğrulanır';

  @override
  String get psKindOffer => 'Sahibine bir teklif';

  @override
  String get psParseFail => 'Ayrıştırma başarısız — örnek mesajın ayrıştırıcısı yok';

  @override
  String get psTest => 'Test';

  @override
  String get psBankReadTitle => 'İzinlerin gerçek durumu — bir izin sistem ayarlarından geri alınırsa burada hemen görürsün';

  @override
  String get psRowReading => 'Okuma servisi bağlantısı';

  @override
  String get psRowDeviceNotifs => 'Cihaza bildirim ulaşması';

  @override
  String psLastConnected(String time) {
    return 'Son gerçek bağlantı: $time';
  }

  @override
  String get psNotConnectedYet => 'İzin açık olsa bile servis henüz bağlanmadı';

  @override
  String psLastSeen(String time) {
    return 'Servise ulaşan son bildirim: $time';
  }

  @override
  String get psNoneSeen => 'Servise henüz hiç bildirim ulaşmadı';

  @override
  String psLastParsed(int minutes) {
    return 'Okunan son işlem: $minutes dk önce';
  }

  @override
  String get psNoneParsed => 'Henüz okunan işlem yok';

  @override
  String get psTestNotifButton => 'Test — Zad testi — örnek işlem';

  @override
  String get psRejectedTitle => 'Son reddedilen mesajlar';

  @override
  String get psRejectedBody => 'Belirli bir banka ya da cüzdan kaydedilmiyorsa nedenini burada bulursun (OTP, bekleyen mesaj ya da anlaşılamayan metin).';

  @override
  String psStatusOn(String label) {
    return '$label: çalışıyor ✓';
  }

  @override
  String psStatusOff(String label) {
    return '$label: çalışmıyor';
  }

  @override
  String get psVoiceTitle => 'Bildirimlerin ve dozların sesli okunması';

  @override
  String get psVoiceDesc => 'Zad, uygulama kapalıyken de ilaç, namaz, azalan ürünler ve randevuları sesli söyler. İlaç ve namaz uyku saatlerinde sessiz kalır.';

  @override
  String get psSayMedicineTitle => 'İlacın adını söyle';

  @override
  String get psSayMedicineDesc => 'Doz saatinde telefon ilacın adını yüksek sesle söyler. Kapalıyken yalnızca ilaç vakti olduğunu söyler.';

  @override
  String get psLowStockTitle => 'Düşük stok uyarıları';

  @override
  String get psLowStockDesc => 'Temel bir ürün bitmek üzereyken bildirim gönderir';

  @override
  String get psOverBudgetTitle => 'Bütçe aşımı uyarıları';

  @override
  String get psOverBudgetDesc => 'Bütçenin büyük kısmı harcandığında erken uyarı';

  @override
  String get psTasbihTitle => 'Tesbih hatırlatması';

  @override
  String get psTasbihDesc => 'Bugün tesbih yapmadıysan saat 17:00\'de nazik bir hatırlatma';

  @override
  String get psNapTitle => 'Zad arkadaşım uzak kalırsam beni çağırır';

  @override
  String get psNapDesc => 'İki gün uzak kalırsan bir bildirim, iki gün sonra bir tane daha — günde birden fazla değil, geceleri hiç';

  @override
  String get psCareTitle => 'Zad arkadaşım beni yemeği ve suyu için uyarır';

  @override
  String get psCareDesc => 'Acıktığında ya da susadığında bir bildirim, her beslediğinde ya da suladığında ertelenir — geceleri hiç';

  @override
  String get psSleepTitle => 'Zad uyku saatlerimi öğrenir';

  @override
  String get psSleepDesc => 'Geceleri ekranın kilitlenme ve açılma saatlerinden öğrenir, böylece sen uyurken uyarı göndermez. Yalnızca yatma ve uyanma saati saklanır — anların kendisi değil. Dozlar ve acil durumlar olduğu gibi kalır.';

  @override
  String get psSoundTitle => 'Alarm sesi';

  @override
  String get psSoundDesc => 'İlaç dozları ve sahur için, telefon sessizdeyken bile çalar. Diğer bildirimlerin sesi telefon ayarlarındadır.';

  @override
  String get psSoundDefault => 'Varsayılan ses';

  @override
  String ffLocationDisclosure(String asker) {
    return 'Zad, $asker tarafından belirlenen yerlere (okul gibi) girip çıktığını — uygulama kapalıyken bile — bilir ve belirlediği saatlerde çıkarsan ona haber verir. Konumun sürekli gönderilmez, yolun da gönderilmez. Paylaşım açık olduğu sürece görünür bir bildirim kalır; «Ailem» bölümünden istediğin zaman durdurabilirsin. Sonraki adımda «Her zaman izin ver» seçeneğini seç.';
  }

  @override
  String get ffServerFail => 'Sunucuya ulaşamadım. Tekrar dene.';

  @override
  String get ffShareTitle => 'Giriş ve çıkışlarını paylaş';

  @override
  String get ffAgreeContinue => 'Kabul ediyorum, devam';

  @override
  String get ffNeedAlways => 'Kabul ettim ama uygulama kapalıyken çalışması için konum için «Her zaman izin ver» gerekli.';

  @override
  String get ffAgreedZones => 'Kabul ettim — belirleyeceği yerlerde çalışacak.';

  @override
  String get ffAgreedOffline => 'Kabul ettim. İnternet gelince tamamlarım.';

  @override
  String get ffRequestsTitle => 'Takip istekleri';

  @override
  String get ffRequestsNote => 'Onayın olmadan kimse hiçbir şey görmez, istediğin zaman iptal edebilirsin.';

  @override
  String get ffDeclined => 'Tamam, görmeyecek.';

  @override
  String ffAccepted(String scope) {
    return 'Kabul ettim — $scope takip edebilir.';
  }

  @override
  String get ffNo => 'Hayır';

  @override
  String get ffYes => 'Kabul et';

  @override
  String get ffWhoFollows => 'Seni kim takip ediyor';

  @override
  String get ffFollowCancelled => 'Takip iptal edildi.';

  @override
  String get ffRequestSent => 'İstek gönderildi — kabul edince göreceksin.';

  @override
  String get ffRequestFailed => 'İsteği gönderemedim. Tekrar dene.';

  @override
  String get ffFollowing => 'Takip';

  @override
  String get ffFollowLoadFailed => 'Takibi şu an getiremedim.';

  @override
  String get ffFollowLoading => 'Paylaşılanlar getiriliyor…';

  @override
  String get ffStatusNone => 'İstenmedi';

  @override
  String get ffStatusPending => 'Onayı bekleniyor';

  @override
  String get ffStatusGranted => 'Kabul etti';

  @override
  String get ffStatusDeclined => 'Reddetti';

  @override
  String get ffStatusRevoked => 'İptal edildi';

  @override
  String get ffAskFollow => 'Takip iste';

  @override
  String get ffAskWhat => 'Neyi takip etmek istiyorsun?';

  @override
  String get ffAskLine => 'Ona bir istek gider, o seçer. Onayından önce hiçbir şey görünmez.';

  @override
  String get ffAskSend => 'İsteği gönder';

  @override
  String get ffDoseMissed => 'kaçtı';

  @override
  String get ffDoseDue => 'vakti geldi';

  @override
  String ffNoSchedule(String name) {
    return '$name: saat yok';
  }

  @override
  String get ffMedsToday => 'Bugünkü ilaçlar';

  @override
  String get ffNoMeds => 'Kayıtlı ilaç yok.';

  @override
  String get ffSpend30 => 'Son 30 günün harcaması';

  @override
  String get ffTasksAppts => 'Görevler ve randevular';

  @override
  String get ffNoChoresOpen => 'Açık görev yok';

  @override
  String ffChoresStillOpen(int n) {
    return '$n görev hâlâ açık';
  }

  @override
  String ffChoresOpen(int n) {
    return '$n açık görev';
  }

  @override
  String get ffLoadingShort => 'Getiriliyor…';

  @override
  String ffLateDoses(int n) {
    return ' — $n kaçtı';
  }

  @override
  String get ffNoDosesToday => 'Bugün doz yok';

  @override
  String ffDosesCount(int taken, int total, String late) {
    return 'Dozlar: $total içinden $taken$late';
  }

  @override
  String ffSpent30(String amount) {
    return '30 günlük harcama: $amount';
  }

  @override
  String ffZoneInside(String place) {
    return '$place içinde';
  }

  @override
  String ffZoneLeft(String place) {
    return '$place yerinden çıktı';
  }

  @override
  String ffZoneUnknown(String place) {
    return '$place: henüz yok';
  }

  @override
  String get ffNothingAgreed => 'Henüz hiçbir takibi kabul etmedi';

  @override
  String ffNotShared(String list) {
    return 'Paylaşılmayan: $list';
  }

  @override
  String get ffReportTitle => 'Aile raporu';

  @override
  String get ffReportLine => 'Yalnızca her üyenin paylaşmayı kabul ettikleri — gerisi onayından sonra görünür.';

  @override
  String get ffReportNobody => 'Aileye henüz kimse katılmadı. Davet kodunu «Ailem» bölümünden gönder.';

  @override
  String get ffFamilyMember => 'Bir aile üyesi';

  @override
  String get ffWd0 => 'Paz';

  @override
  String get ffWd1 => 'Pzt';

  @override
  String get ffWd2 => 'Sal';

  @override
  String get ffWd3 => 'Çar';

  @override
  String get ffWd4 => 'Per';

  @override
  String get ffWd5 => 'Cum';

  @override
  String get ffWd6 => 'Cmt';

  @override
  String get ffNoEntryYet => 'Henüz giriş ya da çıkış yok';

  @override
  String ffInsideSince(String day, String time) {
    return '$day$time saatinden beri içeride';
  }

  @override
  String ffLeftAt(String day, String time) {
    return '$day$time çıktı';
  }

  @override
  String ffZoneSaved(String name) {
    return '«$name» kaydedildi — ona bildirim gidecek.';
  }

  @override
  String get ffZoneSaveFailed => 'Bölgeyi kaydedemedim. Tekrar dene.';

  @override
  String ffZoneRemoved(String name) {
    return '«$name» kaldırıldı.';
  }

  @override
  String get ffZoneRemoveFailed => 'Kaldıramadım. Tekrar dene.';

  @override
  String get ffPlaces => 'Yerler';

  @override
  String get ffNoZones => 'Henüz bölge yok. Okulun tam içindeyken «Bölge ekle»ye dokun.';

  @override
  String get ffRemoveZone => 'Bölgeyi kaldır';

  @override
  String get ffAddZone => 'Bölge ekle';

  @override
  String get ffKindSchool => 'Okul';

  @override
  String get ffKindClub => 'Kulüp';

  @override
  String get ffKindOther => 'Başka bir yer';

  @override
  String get ffNoLocation => 'Konumunu bulamadım. Konumu aç ve tekrar dene.';

  @override
  String get ffNewZone => 'Yeni bölge';

  @override
  String get ffNewZoneLine => 'Bu gün ve saatlerde çıkarsa sana uyarı gelir. Bunların dışında uyarısız kaydedilir.';

  @override
  String get ffZoneName => 'Adı';

  @override
  String get ffZoneNameHint => 'Nil Okulu';

  @override
  String get ffUseHere => 'Şu an bulunduğum yeri kullan';

  @override
  String get ffPlaceSet => 'Yer belirlendi ✓ — hareket ettiysen tekrar dokun';

  @override
  String get ffMustBeThere => 'Belirlerken yerin tam içinde olmalısın.';

  @override
  String get ffRadius => 'Çevresinde ne kadar';

  @override
  String ffMeters(int r) {
    return '$r m';
  }

  @override
  String get ffAlertDays => 'Uyarı günleri';

  @override
  String get ffAlertHours => 'Uyarı saatleri';

  @override
  String ffFrom(String time) {
    return '$time saatinden';
  }

  @override
  String ffTo(String time) {
    return '$time saatine kadar';
  }

  @override
  String get ffHoursOrder => 'Başlangıç saati bitişten önce olmalı.';

  @override
  String get ffSaveZone => 'Bölgeyi kaydet';

  @override
  String get ffChatDisclosure => 'Zad aile sohbetinde yalnızca senin mesajlarını okur — kabul etmemiş kimsenin mesajlarını değil — «ekmek lazım» gibi ev isteklerini anlamak ve ailede biri söylenenleri sorarsa yanıt vermek için. Mesajlar anlaşılmak üzere bir yapay zekâ modeline (Google Gemini) gönderilir. Tüm aile kabul ettiğini görecek ve istediğin zaman buradan durdurabilirsin.';

  @override
  String get ffChatReadTitle => 'Zad mesajlarını okusun mu?';

  @override
  String get ffChatOn => 'Tamam — Zad mesajlarını okuyacak.';

  @override
  String get ffChatOff => 'Durdurdum — Zad mesajlarını okumayacak.';

  @override
  String get ffChatNobody => 'Zad sohbet mesajlarını okumuyor';

  @override
  String ffChatReaders(String names) {
    return 'Zad şu kişilerin mesajlarını okuyor: $names';
  }

  @override
  String get ffChatStop => 'Mesajlarım için durdur';

  @override
  String get ffChatStart => 'Mesajlarımı okusun';

  @override
  String get ffScopeSpending => 'Harcama';

  @override
  String get ffScopeTasks => 'Görevler ve randevular';

  @override
  String get ffScopeLocation => 'Yerler (okul…)';

  @override
  String get ffSep => ', ';

  @override
  String get camTitle => 'Akıllı tarayıcı';

  @override
  String get camScanMedicine => 'İlaç kutusunu tara';

  @override
  String get camScanInventory => 'Stoku tara';

  @override
  String get camScanReceipt => 'Fişi tara';

  @override
  String get camManualAdd => 'Ürünleri elle ekle';

  @override
  String get camOk => 'Tamam';

  @override
  String get camStatusInitial => 'Buzdolabının, market poşetlerinin ya da fişin fotoğrafını çek, yapay zekâ okusun!';

  @override
  String get camAnalyzingImage => 'Fotoğraf yapay zekâ ile inceleniyor...';

  @override
  String get camPermBlocked => 'Kamera izni kalıcı olarak engellendi — fotoğraf çekebilmek için ayarları açıp izni ver';

  @override
  String get camPermNeeded => 'Taramak için kamera iznine ihtiyacımız var. Elle de ekleyebilirsin';

  @override
  String get camOpenFailed => 'Kamera açılamadı. Bir kamera uygulaması kur ya da elle gir';

  @override
  String get camAnalyzeError => 'Analiz sırasında bir hata oldu. Tekrar dene';

  @override
  String camRecognized(String name) {
    return 'Tanındı: $name';
  }

  @override
  String get camMedUnclear => 'Kutu net okunamadı, lütfen daha net bir açıdan dene';

  @override
  String camItemsExtracted(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ürün bulundu! Gözden geçirip onayla',
      one: '$n ürün bulundu! Gözden geçirip onayla',
    );
    return '$_temp0';
  }

  @override
  String get camNoItems => 'Yapay zekâ net ürün bulamadı. Daha yakından ya da daha iyi ışıkta çekmeyi dene, ya da elle ekle';

  @override
  String camReceiptExtracted(String store) {
    return '$store fişi okundu! Gözden geçirip onayla';
  }

  @override
  String get camReceiptUnreadable => 'Fiş okunamadı, lütfen daha net bir fotoğrafla dene';

  @override
  String get camAddCancelled => 'Ekleme iptal edildi';

  @override
  String camInjecting(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ürün stoka ekleniyor...',
      one: '$n ürün stoka ekleniyor...',
    );
    return '$_temp0';
  }

  @override
  String camInjected(String summary) {
    return 'Eklendi: $summary';
  }

  @override
  String get camReceiptErrTitle => 'Fiş okunamadı';

  @override
  String get camReceiptCancelled => 'Fiş iptal edildi';

  @override
  String camSavedPharmacy(String store, String total) {
    return '$store fişi ($total) eczaneye kaydedildi!';
  }

  @override
  String camSavedHousehold(String store, String total) {
    return '$store fişi ($total) kaydedildi ve stok güncellendi!';
  }

  @override
  String camReceiptSummary(String store, String summary) {
    return '$store fişi: $summary';
  }

  @override
  String camSavedWithTotal(String store, String total) {
    return '$store fişi $total tutarıyla kaydedildi, ürünler stoka eklendi!';
  }

  @override
  String camReceiptSummaryTotal(String store, String total, String summary) {
    return '$store fişi ($total): $summary';
  }

  @override
  String camManualAdded(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ürün elle eklendi!',
      one: '$n ürün elle eklendi!',
    );
    return '$_temp0';
  }

  @override
  String get camCapturedImage => 'Çekilen fotoğraf';

  @override
  String get camPromptCapture => 'Stokun ya da fişin fotoğrafını çek';

  @override
  String get camPromptAi => 'Yapay zekâ ürünleri otomatik çıkaracak';

  @override
  String get camOpenSettings => 'Uygulama ayarlarını aç';

  @override
  String get camConfirmInventory => 'Çıkarılan ürünleri onayla';

  @override
  String get camExtractedList => 'Şu ürünler bulundu. Kaydetmeden önce gözden geçirebilirsin:';

  @override
  String get camInject => 'Stoka ekle';

  @override
  String get camSaveToPharmacy => 'Eczaneye kaydet';

  @override
  String camExpiry(String date) {
    return 'Son kullanma tarihi: $date';
  }

  @override
  String get camConfirmReceipt => 'Çıkarılan fişi onayla';

  @override
  String get camReviewItems => 'Harcamalara ve stoka kaydetmeden önce ürünleri gözden geçir:';

  @override
  String get camReceiptTypeHint => 'Fiş türü (Zad otomatik seçti, değiştirebilirsin):';

  @override
  String get camTypeGrocery => 'Süpermarket';

  @override
  String get camTypeGeneral => 'Genel harcamalar';

  @override
  String get camLess => 'Miktarı azalt';

  @override
  String get camMore => 'Miktarı artır';

  @override
  String get camRegisterReceipt => 'Fişi kaydet';

  @override
  String get camAddAnother => 'Başka ürün ekle';

  @override
  String camSaveCount(int n) {
    return 'Kaydet ($n)';
  }

  @override
  String get camUnitPiece => 'Parça';

  @override
  String get camUnitCarton => 'Koli';

  @override
  String get camUnitBottle => 'Şişe';

  @override
  String get camCatVeg => 'Sebze';

  @override
  String get camCatFruit => 'Meyve';

  @override
  String get camCatDairy => 'Süt ürünleri';

  @override
  String get camCatMeat => 'Et';

  @override
  String get camCatGrocery => 'Bakliyat';

  @override
  String get camCatDrinks => 'İçecekler';

  @override
  String get camCatCleaning => 'Temizlik';

  @override
  String get camCatCanned => 'Konserve';

  @override
  String get camCatGeneral => 'Genel';

  @override
  String get settingsTimeZoneTitle => 'Saat dilimi';

  @override
  String get settingsTimeZoneDefault => 'Hesap ülkesine göre';

  @override
  String get settingsTimeZoneDefaultOption => 'Hesap ülkesine göre (varsayılan)';

  @override
  String settingsTimeZoneDeviceNow(String device) {
    return 'Telefonunun saat dilimi şu an: $device';
  }

  @override
  String get emergencyCardTitle => 'Acil durum kartı';

  @override
  String get emergencyBiometricReason => 'Acil durum kartını aç';

  @override
  String get emergencyBiometricTitle => 'Kartı parmak izi veya yüzle kilitle';

  @override
  String get emergencyBiometricNote => 'İsteğe bağlı, yalnızca bu telefonda sana özel. Kart çevrimdışıyken de açılır.';

  @override
  String get emergencyBiometricUnlock => 'Kartın kilidini aç';

  @override
  String get emergencyCardOpen => 'Acil durum kartını aç';

  @override
  String emergencyCardAmbulance(String number) {
    return 'Ambulansı ara $number';
  }

  @override
  String get emergencyCardAmbulanceNone => 'Ülkendeki ambulansı ara';

  @override
  String get emergencyCardConditions => 'Alerjiler ve kronik hastalıklar';

  @override
  String get emergencyCardMedicines => 'İlaçlar';

  @override
  String get emergencyCardNothing => 'Burada henüz kayıt yok';

  @override
  String get emergencyCardMe => 'Ben';

  @override
  String emergencyCardOffline(String when) {
    return 'Çevrimdışı. Bu son kayıtlı kopya, güncelleme $when';
  }

  @override
  String get emergencyCardUnavailable => 'Kart yüklenemedi ve kayıtlı kopya yok. Ambulansı ara.';

  @override
  String get emergencyCardPhoneEmergency => 'Acil numarayı ara';

  @override
  String get emergencyCardPhoneDoctor => 'Doktoru ara';

  @override
  String get emergencyCardCondDiabetes => 'Şeker';

  @override
  String get emergencyCardCondHypertension => 'Tansiyon';

  @override
  String get emergencyCardCondAllergy => 'Alerji';

  @override
  String get emergencyCardCondPregnancy => 'Hamilelik';

  @override
  String familyPersonMergeTitle(String a, String b) {
    return 'Aynı kişi mi? “$a” ve “$b”';
  }

  @override
  String get familyPersonMergeYes => 'Birleştir';

  @override
  String get familyPersonMergeNo => 'Aynı kişi değil';

  @override
  String ffAskLocation(String name) {
    return '$name, belirlediği yerlere (okul gibi) girip çıktığını bilmek istiyor';
  }

  @override
  String ffAskScope(String name, String scope) {
    return '$name, şunu takip etmek istiyor: $scope';
  }

  @override
  String marketName(String country) {
    String _temp0 = intl.Intl.selectLogic(
      country,
      {
        'SA': 'Suudi Arabistan',
        'EG': 'Mısır',
        'AE': 'BAE',
        'KW': 'Kuveyt',
        'QA': 'Katar',
        'BH': 'Bahreyn',
        'OM': 'Umman',
        'JO': 'Ürdün',
        'LB': 'Lübnan',
        'IQ': 'Irak',
        'SY': 'Suriye',
        'YE': 'Yemen',
        'PS': 'Filistin',
        'LY': 'Libya',
        'SD': 'Sudan',
        'MA': 'Fas',
        'TN': 'Tunus',
        'DZ': 'Cezayir',
        'TR': 'Türkiye',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String get ftbChoresTitle => 'Aile görevleri';

  @override
  String ftbChoresDone(int done, int total) {
    return '$done/$total tamamlandı';
  }

  @override
  String get ftbFilterPending => 'Yaklaşan';

  @override
  String get ftbFilterDone => 'Tamamlanan';

  @override
  String get ftbNoChores => 'Görev yok';

  @override
  String get ftbNoChoresBody => 'Aile üyelerinin katılması için bir görev ekle';

  @override
  String get ftbMembersHint => 'Başarılarını görmek için bir üyeye dokun';

  @override
  String get ftbDeleteFamilyButton => 'Aileyi sil ve yeniden oluştur';

  @override
  String get ftbLeaveFamilyButton => 'Aileden ayrıl';

  @override
  String get ftbDeleteFamilyTitle => 'Aileyi kalıcı olarak sil';

  @override
  String get ftbLeaveFamilyTitle => 'Ayrılmayı onayla';

  @override
  String get ftbDeleteFamilyBody => 'Bu ailenin son üyesi sensin. Silersen sohbet, görevler ve tüm veriler kalıcı olarak silinir ve geri alınamaz. Sonra yeni bir aile oluşturabilirsin.';

  @override
  String get ftbLeaveFamilyBody => 'Aile sohbetine, görevlere ve ortak bakiyelere erişimini kaybedeceksin. Aileden ayrılmak istediğine emin misin?';

  @override
  String get ftbDeleteConfirm => 'Kalıcı olarak sil';

  @override
  String get ftbLeaveConfirm => 'Ayrıl';

  @override
  String get termsAppBar => 'Şartlar ve koşullar';

  @override
  String get termsTitle => 'Kullanım şartları ve kullanıcı sözleşmesi';

  @override
  String get termsUpdated => 'Son güncelleme: Temmuz 2026\n\nZad uygulamasını kullanmadan önce lütfen bu kullanım şartlarını dikkatle okuyun.';

  @override
  String get termsS1Title => '1. Şartların kabulü';

  @override
  String get termsS1Body => 'Hesap oluşturarak veya Zad uygulamasını kullanarak bu şartları kabul etmiş olursunuz. Kabul etmiyorsanız lütfen uygulamayı kullanmayın.';

  @override
  String get termsS2Title => '2. Hizmetin niteliği — biz bir araçız, sorumlu taraf değiliz';

  @override
  String get termsS2Body => 'Zad yalnızca bir düzenleme ve kişisel yardım aracıdır. Kendi finansal ve ev verilerinizi takip etmenize, düzenlemenize ve görüntülemenize yardımcı olan bir yazılım sunuyoruz. Paranızı yönetmiyoruz, sizin adınıza karar vermiyoruz, paranızı tutmuyoruz, ödeme işlemiyoruz ve hiçbir şekilde finans kuruluşu, mali danışman ya da güvenilir vekil (fiduciary) olarak hareket etmiyoruz.\n\nUygulamadaki her özellik — bütçe yönetimi, harcama takibi, fatura tarama, stok takibi, abonelik takibi, bildirimler yoluyla işlem tespiti ve her türlü \"akıllı\" veya \"yapay zekâ destekli\" içgörü dahil — yalnızca zaten elinizde bulunan veya sizin ürettiğiniz bilgileri düzenlemenize yardımcı olmak için vardır. Bu bilgilerin doğruluğunu doğrulamıyoruz, garanti etmiyoruz ve sorumluluğunu üstlenmiyoruz; bunlara dayanarak yapacağınız hiçbir işlemin sorumluluğunu da üstlenmiyoruz.\n\nŞunlardan yalnızca ve yalnızca siz sorumlusunuz:\n- verdiğiniz her finansal karar;\n- uygulamanın gösterdiği, hesapladığı, tespit ettiği veya önerdiği her verinin doğruluğundan emin olmak;\n- yapay zekâ tarafından üretilen içgörüler veya tahminler ya da bildirimler yoluyla tespit dahil, her otomatik özelliğe güvenmenizin sonuçları;\n- uygulamadaki bilgiler doğru olsun ya da olmasın, bütçenizle, harcamanızla, birikimlerinizle veya ev yönetiminizle ilgili tüm sonuçlar.\n\nUygulamayı kullanmanızın sonuçlarından dolayı hiçbir şekilde sorumluluk veya yükümlülük kabul etmiyoruz. Zad\'ı kullanmanız, sizinle aramızda herhangi bir danışmanlık ilişkisi, güvenilir vekillik yükümlülüğü veya herhangi bir sonuç garantisi doğurmaz. Uygulama tamamen bir düzenleme ve kolaylaştırma aracı olarak sunulmaktadır — gösterdiği bilgileri nasıl kullandığınızın sorumluluğu tamamen size aittir.';

  @override
  String get termsS3Title => '3. Gizlilik ve veriler';

  @override
  String get termsS3Body => 'Gizliliğinize saygı duyuyoruz. Verileriniz güvenli bir şekilde saklanır. Kişisel finansal verilerinizi hiçbir üçüncü tarafa satmıyoruz.';

  @override
  String get termsS4Title => '4. Üçüncü taraf yapay zekâ özellikleri — yalnızca yardım, kesin başvuru kaynağı değil';

  @override
  String get termsS4Body => 'Bazı özellikler (fatura tarama, harcama tahminleri, abonelik tespiti, davranışsal içgörüler, yemek önerileri, sesli giriş) verileri işlemek ve öneriler üretmek için üçüncü taraf yapay zekâ hizmetlerini kullanır. Bu çıktılar yalnızca kolaylık olarak sunulur ve asla doğru, eksiksiz, doğrulanmış veya kesin başvuru kaynağı gibi ele alınmamalıdır. Yapay zekâ tarafından üretilen içerik yanlış, güncelliğini yitirmiş veya durumunuza uygun olmayabilir.\n\nKullanılan yapay zekâ modellerinin sahibi değiliz ve bunları kontrol etmiyoruz. Yapay zekânın ürettiği, önerdiği, tahmin ettiği veya tespit edemediği hiçbir şeyden sorumlu değiliz. Bir rakama, kategoriye veya öneriye dayanarak harekete geçmeden önce bunları kendiniz kontrol etmelisiniz. Herhangi bir yapay zekâ çıktısına finansal rehberlik olarak güvenmek tamamen kendi sorumluluğunuzdadır.';

  @override
  String get termsS5Title => '5. Aile paylaşımı';

  @override
  String get termsS5Body => 'Aile üyelerinizi davet ederseniz, ev verilerinize erişimlerinden siz sorumlusunuz.';

  @override
  String get termsS6Title => '6. Yasaklı davranışlar';

  @override
  String get termsS6Body => 'Zad\'ı tersine mühendislikle çözmek, hacklemek veya yasa dışı herhangi bir faaliyette kullanmak yasaktır.';

  @override
  String get termsS7Title => '7. Aracı biz sunuyoruz — sonuçtan siz sorumlusunuz';

  @override
  String get termsS7Body => 'Uygulamada gösterilen hiçbir bakiyenin, harcama kategorisinin, abonelik durumunun, stok seviyesinin, eksik uyarısının veya bütçe tahmininin doğruluğunu garanti etmiyoruz ve sorumluluğunu kabul etmiyoruz. Otomatik işlem tespitinin her işlemi yakalayacağını ya da yakaladığında her zaman doğru olacağını da garanti etmiyoruz.\n\nZad\'ı kullanarak şunları kabul etmiş olursunuz:\n- biz pasif bir bilgi düzenleme aracıyız, finansal kararlarınızda etkin bir taraf değiliz;\n- uygulamayı kullanmanızdan veya ona güvenmenizden kaynaklanan her türlü mali kayıp, kaçırılan ödeme, aşırı harcama, bozulan stok, aile anlaşmazlığı veya diğer olumsuz sonuç yalnızca sizin sorumluluğunuzdadır;\n- yasaların izin verdiği azami ölçüde, bu sonuçlar için mali veya başka türlü hiçbir sorumluluk kabul etmeyeceğiz.';

  @override
  String get rscUnreadableTitle => 'Faturayı okuyamadım';

  @override
  String get rscUnreadableBody => 'Daha net bir fotoğraf dene — kâğıt düz, ışık iyi ve son tutar fotoğrafta görünür olsun.';

  @override
  String get rscOfflineTitle => 'Sunucuya ulaşamadım';

  @override
  String get rscOfflineBody => 'Fotoğraf hâlâ sende. İnternet geri gelince tekrar dene.';

  @override
  String get edgeServerUnavailable => 'Sunucu şu anda kullanılamıyor. Biraz sonra tekrar deneyin.';

  @override
  String get rscPickTitle => 'Faturanın fotoğrafını çek';

  @override
  String get rscPickBody => 'Mağazayı, tutarı ve ürünleri okuyup bir şey kaydetmeden önce kontrol etmen için sana göstereceğim.';

  @override
  String get rscOpenCamera => 'Kamerayı aç';

  @override
  String get rscPickFromGallery => 'Fotoğraflardan seç';

  @override
  String get rscPickHint => 'Bakiye veya maaş bildiriminin ekran görüntüsünü de seçebilirsin; bunu bütçen yapmayı önereceğim.';

  @override
  String get rscScanAgain => 'Tekrar çek';

  @override
  String get rscConfirmTitle => 'Faturayı kontrol et';

  @override
  String get rscNotPurchaseTitle => 'Bu bir satın alma faturası değil';

  @override
  String get rscConfirmBody => 'Kaydetmeden önce tutarı ve kategoriyi kontrol et. Henüz hiçbir şey kaydedilmedi.';

  @override
  String get rscNotPurchaseBody => 'Bu, harcanmış bir şey değil, bakiye veya maaş görüntüsü gibi görünüyor. Bu rakamı gider olarak kaydetmek yerine bütçen yapabilirim.';

  @override
  String rscDate(String date) {
    return 'Fatura tarihi $date — kendi gün ve ayına kaydedilecek.';
  }

  @override
  String get rscTotalLabel => 'Tutar';

  @override
  String get rscBalanceLabel => 'Bakiye';

  @override
  String get rscCategory => 'Kategori';

  @override
  String get rscPaidHow => 'Nasıl ödendi? (faturada yazmıyor)';

  @override
  String get rscPaid => 'Ödeme şekli';

  @override
  String get rscDeductTitle => 'Tutarı bakiyemden düş';

  @override
  String get rscDeductHint => 'Nakit ödediysen ve daha önce düştüysen kapat; ürünler yalnızca kilere girer.';

  @override
  String rscAddPantry(int n) {
    return 'Ürünleri kilere ekle ($n)';
  }

  @override
  String get rscPantryHint => 'Zaten olanların miktarı artar, alışveriş listesindekiler listeden çıkarılır.';

  @override
  String rscAddPharmacy(int n) {
    return 'İlaçları eczaneye ekle ($n)';
  }

  @override
  String get rscPharmacyHint => 'Zaten sahip olduklarının stoku kutu değil hap sayısıyla artar, yeniler kaydedilir. Değiştirmek için sayıya dokun.';

  @override
  String rscItemsReadOnly(int n) {
    return 'Okuduğum ürünler ($n) — yalnızca inceleme için';
  }

  @override
  String get rscSavePantryOnly => 'Yalnızca kilere ekle';

  @override
  String get rscSaveExpense => 'Gider olarak kaydet';

  @override
  String get rscSaveAndPantry => 'Kaydet ve kilere ekle';

  @override
  String get rscSaveAndPharmacy => 'Kaydet ve eczaneye ekle';

  @override
  String get rscMakeBudget => 'Bütçem yap';

  @override
  String get rscSavedQueued => 'Gider kaydedildi, ürünler internet gelir gelmez girecek.';

  @override
  String rscIntakeNew(int n) {
    return '$n yeni';
  }

  @override
  String rscIntakeToppedUp(int n) {
    return '$n miktarı arttı';
  }

  @override
  String rscIntakeTicked(int n) {
    return '$n alışveriş listesinden çıkarıldı';
  }

  @override
  String rscIntakePillsUp(int n) {
    return '$n stoku arttı';
  }

  @override
  String rscIntakeUncounted(int n) {
    return '$n sayı olmadığı için artmadı';
  }

  @override
  String rscPantryDone(String parts) {
    return 'Gider kaydedildi — kiler: $parts.';
  }

  @override
  String rscPharmacyDone(String parts) {
    return 'Gider kaydedildi — eczane: $parts.';
  }

  @override
  String get rscPharmacyFailed => 'Gider kaydedildi ama tüm ilaçlar eczaneye girmedi. Ana ekrandan kontrol et.';

  @override
  String get rscListSep => ', ';

  @override
  String rscAddsTo(String name) {
    return 'Şuna eklenir: $name';
  }

  @override
  String get rscNewInPharmacy => 'Eczanede yeni';

  @override
  String rscHowMany(String unit) {
    return 'Kaç $unit?';
  }

  @override
  String rscCountHint(String name) {
    return '$name — kutu sayısı × bir kutudaki miktar.';
  }

  @override
  String get rscCancel => 'İptal';

  @override
  String get rscOk => 'Tamam';

  @override
  String get rscWalletCard => 'Visa / kart';

  @override
  String get rscWalletCash => 'Nakit';

  @override
  String intSosFrom(String alias) {
    return '$alias acil çağrı gönderdi!';
  }

  @override
  String get intNoReply => 'Zad şu an yanıt veremedi — tekrar dene.';

  @override
  String get intAnalysing => 'Zad analiz ediyor...';

  @override
  String get intExplainAi => 'Yapay zekâ ile açıkla';

  @override
  String get intReportTitle => 'Kapsamlı yapay zekâ raporunu oluştur';

  @override
  String get intReportSubtitle => 'Tüm işlemlerinin ve harcamalarının yapay zekâ modelleriyle anlık, ayrıntılı analizi';

  @override
  String get intShareReport => 'Raporu PDF olarak paylaş';

  @override
  String get intSaveFailed => 'Değişiklikler kaydedilemedi — bağlantını kontrol edip tekrar dene';

  @override
  String get intRetry => 'Tekrar dene';

  @override
  String get intRefreshReport => 'Raporu yenile';

  @override
  String get intUpdateBalance => 'Bakiyeyi güncelle';

  @override
  String get intFundLabel => 'Acil durum fonu bakiyesi';

  @override
  String get intCancel => 'İptal';

  @override
  String get intSave => 'Kaydet';

  @override
  String get intLevelCritical => 'Kritik';

  @override
  String get intLevelLow => 'Düşük';

  @override
  String get intLevelHealthy => 'Sağlıklı';

  @override
  String get intStressTitle => 'Finansal dayanıklılık testi';

  @override
  String get intStressQuestion => 'Gelirin dursa kaç gün dayanabilirsin?';

  @override
  String get intStressNotEnough => 'Hesaplamak için henüz yeterli harcama yok: bir hafta içinde en az 5 gerekli.';

  @override
  String intCoverageDays(int days) {
    return '$days gün karşılama';
  }

  @override
  String intTargetDays(int days) {
    return 'Hedef: $days gün';
  }

  @override
  String get intUsingAvailable => 'Mevcut bakiyen (henüz acil durum fonu belirlemedin)';

  @override
  String get intFundBalance => 'Acil durum fonu bakiyesi';

  @override
  String get intDailyAvg => 'Ortalama günlük harcama';

  @override
  String intSaveMonthly(String amount) {
    return 'Hedefe ulaşmak için ayda $amount biriktir';
  }

  @override
  String bhDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n gün',
      one: '1 gün',
    );
    return '$_temp0';
  }

  @override
  String bhHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n saat',
      one: '1 saat',
    );
    return '$_temp0';
  }

  @override
  String get bhNever => 'Hiç';

  @override
  String get bhNow => 'Az önce';

  @override
  String get bhReasonNoProactive => 'Zad seni hâlâ tanıyor ve biraz kullanımdan sonra proaktif uyarılar göndermeye başlayacak';

  @override
  String bhReasonSilent(String since) {
    return 'Zad $since süredir proaktif uyarı göndermiyor';
  }

  @override
  String bhReasonTasksBackedUp(int n) {
    return 'Takılan veya geciken görevler: $n';
  }

  @override
  String bhReasonRunsFailing(int failed, int total) {
    return 'Başarısız çalıştırmalar: $total içinden $failed';
  }

  @override
  String bhReasonTasksFailed(int n) {
    return 'Başarısız olan görevler: $n';
  }

  @override
  String bhReasonNotRetried(int n) {
    return 'Yeniden denenmeyen istekler: $n';
  }

  @override
  String bhReasonQuota(int percent) {
    return 'Sohbet kullanımı günlük sınıra yaklaştı (%$percent) — yanıtlar yarına kadar durabilir';
  }

  @override
  String get bhCannotSee => 'Beynin durumunu şu an okuyamadım. Bu her şeyin yolunda olduğu anlamına gelmez — göremediğim anlamına gelir.';

  @override
  String get bhTitle => 'Zad\'ın beyin sağlığı';

  @override
  String get bhRefresh => 'Yenile';

  @override
  String get bhCannotSeeTitle => 'Beyni şu an göremiyorum';

  @override
  String get bhTryAgain => 'Tekrar dene';

  @override
  String get bhActivity => 'Etkinlik';

  @override
  String get bhLastProactive => 'Son proaktif uyarı';

  @override
  String get bhRuns7 => 'Son 7 günün çalıştırmaları';

  @override
  String get bhRunsFailed => 'Başarısız olanlar';

  @override
  String get bhInsights7 => 'Son 7 günün içgörüleri';

  @override
  String get bhInsightsPending => 'Henüz görmediğin içgörüler';

  @override
  String get bhLastFailureKind => 'Son arıza türü';

  @override
  String get bhFailProviderBusy => 'Sağlayıcı meşgul';

  @override
  String get bhFailConfig => 'Yapılandırma sorunu';

  @override
  String get bhFailUnknown => 'Bilinmiyor';

  @override
  String get bhTasksAndQueue => 'Görevler ve kuyruk';

  @override
  String get bhTasksBackedUp => 'Takılan veya geciken görevler';

  @override
  String get bhTasksWaiting => 'Sırasını bekleyen görevler';

  @override
  String get bhTasksFailed7 => 'Son 7 günde başarısız olan görevler';

  @override
  String get bhNotRetried => 'Yeniden denenmeyen istekler';

  @override
  String get bhChatUse => 'Sohbet kullanımı';

  @override
  String get bhRequests => 'İstekler';

  @override
  String get bhReplySize => 'Yanıt boyutu';

  @override
  String bhOfLimit(int used, int limit) {
    return '$limit içinden $used';
  }

  @override
  String get bhQuotaNote => 'Bu hak yalnızca sohbet yanıtları içindir ve her gün GMT saatine göre sıfırlanır — Zad\'ın arka planda yaptığı işle ilgisi yoktur';

  @override
  String get bhLearning => 'Öğrenme';

  @override
  String get bhActiveGoals => 'Zad\'ın üzerinde çalıştığı hedefler';

  @override
  String get bhDrift7 => 'Zad\'ın son 7 gündeki beklenmedik eylemleri';

  @override
  String get bhStatusHealthy => 'Beyin gayet iyi çalışıyor';

  @override
  String get bhStatusQuiet => 'Göz atmaya değer bir şey var';

  @override
  String get bhStatusStalled => 'Beyin durdu ve müdahale gerekiyor';

  @override
  String get bhNoProblem => 'Tespit edilen bir sorun yok. Zad arka planda çalışır ve her adımı kaydeder.';

  @override
  String get memWait => 'Dur';

  @override
  String get memForgetTitle => 'Bu notu unut?';

  @override
  String get memForgetBody => 'Zad bunu gelecek hiçbir yanıtta hatırlamayacak.';

  @override
  String get memForgetYes => 'Unut';

  @override
  String get memForgotten => 'Unutuldu';

  @override
  String get memClearTitle => 'Çıkışların silinsin mi?';

  @override
  String get memClearBody => 'Kaydedilen tüm çıkışlar (saatler, harcamalar ve mağazalar) silinecek. Harcamaların kendisi silinmez.';

  @override
  String get memClearYes => 'Sil';

  @override
  String get memCleared => 'Çıkışların silindi';

  @override
  String get memSaved => 'Kaydedildi';

  @override
  String get memTitle => 'Zad benim hakkımda ne biliyor';

  @override
  String get memStale => 'Son kopyayı getiremedim — gördüğün, burada kaydedilen son şey.';

  @override
  String get memRemembers => 'Zad\'ın seninle ilgili hatırladıkları';

  @override
  String get memNoneTitle => 'Henüz anı yok';

  @override
  String get memNoneBody => 'Zad, söylediklerinden ve uygulamayı nasıl kullandığından seni giderek tanıyacak.';

  @override
  String get memUnknown => 'Henüz bilmiyor';

  @override
  String memPeople(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n kişi',
      one: '1 kişi',
    );
    return '$_temp0';
  }

  @override
  String memKids(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n çocuk',
      one: '1 çocuk',
    );
    return '$_temp0';
  }

  @override
  String memPayDay(int day) {
    return 'Ayın $day. günü';
  }

  @override
  String get memWho => 'Zad için kimsin';

  @override
  String get memWhoSub => 'Zad seninle buna göre konuşur — istediğin gibi düzenle';

  @override
  String get memEdit => 'Düzenle';

  @override
  String get memLineName => 'Sana nasıl hitap etmemi istersin';

  @override
  String get memLineGender => 'Cinsiyet';

  @override
  String get memLineRole => 'Evdeki rolün';

  @override
  String get memLineAge => 'Yaş';

  @override
  String get memLineJob => 'İşin';

  @override
  String get memLinePay => 'Maaş günü';

  @override
  String get memLineHome => 'Ev';

  @override
  String get memLineCity => 'Şehir';

  @override
  String get memLineDialect => 'Lehçe';

  @override
  String get memDialectDefault => 'Ülken ve konuşman gibi';

  @override
  String get memLineVoice => 'Zad\'ın sesi';

  @override
  String get memHabitsTitle => 'Alışkanlıkların ve hareketlerin';

  @override
  String get memHabitsSub => 'Harcamalarından ve çıkışlarından — konum veya koordinat olmadan';

  @override
  String get memHabitsLearning => 'Alışkanlıklarını hâlâ öğreniyor — harcamalarını kaydet, burada görünecek.';

  @override
  String get memHabitWeekly => 'Haftalık ortalama harcaman';

  @override
  String get memHabitTopCats => 'En çok harcadığın şeyler';

  @override
  String get memHabitBusyDay => 'En çok harcama yaptığın gün';

  @override
  String get memHabitSubs => 'Aylık aboneliklerin';

  @override
  String get memHabitOutings30 => 'Son 30 gündeki çıkışların';

  @override
  String memOutingsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n çıkış',
      one: '1 çıkış',
    );
    return '$_temp0';
  }

  @override
  String get memHabitPerOuting => 'Çıkış başına ortalama harcama';

  @override
  String get memHabitPlaces => 'En çok gittiğin yerler';

  @override
  String get memClearOutings => 'Çıkışlarımı sil';

  @override
  String get memListSep => ', ';

  @override
  String memUntil(String date) {
    return '$date tarihine kadar';
  }

  @override
  String memConfirmedTimes(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n kez doğrulandı',
      one: 'Bir kez doğrulandı',
    );
    return '$_temp0';
  }

  @override
  String memAbout(String names) {
    return 'Hakkında: $names';
  }

  @override
  String get memForgetThis => 'Bunu unut';

  @override
  String memSince(String date) {
    return '$date tarihinden beri';
  }

  @override
  String memChanged(String date) {
    return '$date tarihinde düzeltildi';
  }

  @override
  String get memCorrectThis => 'Doğru değil, düzelt';

  @override
  String get memCorrectTitle => 'Bunu düzelt';

  @override
  String get memCorrectHint => 'Doğrusu';

  @override
  String get memFreezeThis => 'Sabitle';

  @override
  String get memUnfreezeThis => 'Sabitlemeyi kaldır';

  @override
  String get memFrozenTag => 'Sabit';

  @override
  String get memCorrected => 'Düzeltildi';

  @override
  String get memFrozenDone => 'Sabitlendi. Zad bunu kendi kendine değiştirmez';

  @override
  String get memUnfrozenDone => 'Sabitleme kaldırıldı';

  @override
  String get modesBrokeTitle => 'Ay sonuna kadar param tükenir mi?';

  @override
  String get modesBrokeSubtitle => 'Zad elindekini kalan günlere böler ve alışveriş önerilerini durdurur.';

  @override
  String get modesBrokeAction => 'Acil durum modunu aç';

  @override
  String get modesEmergencyActive => 'Acil durum modu açık';

  @override
  String get modesBrokePrompt => 'Ay sonuna kadar ne kadarın olduğunu söyle, günlere bölüştüreyim.';

  @override
  String modesBrokeAllowance(String money, int days) {
    return 'Bugünkü harcama payın: $money — kalan $days gün.';
  }

  @override
  String get modesBrokeBannerHint => 'Alışveriş önerileri durduruldu, yalnızca evdekilerle tarifler var. Birlikte aşacağız.';

  @override
  String get modesHowMuchHave => 'Elimde ne kadar var?';

  @override
  String get modesGotPaidEndMode => 'Maaşı aldım — modu kapat';

  @override
  String get modesEmergencyTitle => 'Acil durum modu';

  @override
  String modesBrokeDialogHint(int days) {
    return '$days gün kaldı. Elindekini yaz ya da boş bırak, bakiyenden hesaplayayım.';
  }

  @override
  String get modesHowMuchMonthEnd => 'Ay sonuna kadar ne kadarın var?';

  @override
  String get modesChallengeTitle => '30 günlük tasarruf meydan okuması';

  @override
  String get modesChallengeSubtitle => 'Günlük limit, art arda günler ve Zad her aşamada sesiyle seninle kutlar.';

  @override
  String get modesStartChallenge => 'Meydan okumayı başlat';

  @override
  String get modesStopChallenge => 'Meydan okumayı durdur';

  @override
  String modesChallengeDays(int days) {
    return '$days günlük tasarruf meydan okuması';
  }

  @override
  String modesChallengeDayOf(int day, int total) {
    return '$total günün $day. günü';
  }

  @override
  String modesShareText(int day, int days, int streak) {
    return 'Zad ile $days günlük tasarruf meydan okumasının $day. günündeyim, serim $streak gün üst üste! Sen de bana meydan okur musun?';
  }

  @override
  String get modesShareChallenge => 'Meydan okumayı paylaş';

  @override
  String get modesStreak => 'üst üste';

  @override
  String get modesDaysWon => 'kazandığım gün';

  @override
  String get modesBestStreak => 'En uzun seri';

  @override
  String modesSpentToday(String spent, String cap) {
    return 'Bugün $spent harcadım, limit $cap';
  }

  @override
  String get modesCapSuggestion => 'Ortalama harcamanın biraz altında bir limit önerdim. İstediğin gibi değiştir.';

  @override
  String get modesCapSpecify => 'Bir günde en fazla ne kadar harcayacağını belirle.';

  @override
  String get modesDailyCap => 'Günlük limit';

  @override
  String modesDaysChoice(int d) {
    return '$d gün';
  }

  @override
  String get modesStopConfirmTitle => 'Meydan okuma durdurulsun mu?';

  @override
  String get modesStopConfirmBody => 'Serin bozulacak, kazandığın günler yine de sayılacak. İstediğin zaman tekrar başlayabilirsin.';

  @override
  String get docScanNotClear => 'Fotoğrafta net değil — düzelt ya da kaldır';

  @override
  String get docScanAsNeeded => 'Gerektiğinde — belirli saat yok';

  @override
  String docScanTimesPerDay(int n) {
    return 'Günde $n kez';
  }

  @override
  String docScanDurationDays(int d) {
    return '$d gün boyunca';
  }

  @override
  String get docScanTimesNotWritten => 'Saatler yazılmamış — eczaneden belirlet';

  @override
  String get famSavRamadan => 'Ramazan';

  @override
  String get famSavEidAlFitr => 'Ramazan Bayramı';

  @override
  String get famSavEidAlAdha => 'Kurban Bayramı';

  @override
  String get famSavBackToSchool => 'Okula dönüş';

  @override
  String get famSavErrClosed => 'Bu meydan okumanın süresi doldu.';

  @override
  String get famSavErrNoAccount => 'Bu üyenin kaydedileceği bir hesabı yok.';

  @override
  String get famSavErrRecord => 'Kaydedilemedi — tekrar dene.';

  @override
  String get famSavErrChallengeRecord => 'Meydan okuma kaydedilemedi — tekrar dene.';

  @override
  String get famSavChallengeRewardAdded => 'Meydan okuma tamamlandı! Ödül bakiyene eklendi.';

  @override
  String get famSavErrNet => 'Kaydedilemedi — internet bağlantını kontrol et.';

  @override
  String famSavSeasonChallengeTitle(String eventName, String badge) {
    return '$eventName $badge meydan okuması';
  }

  @override
  String get famSavAdminRewardOnly => 'Ödülü yalnızca aile yöneticisi belirler.';

  @override
  String get famSavChallengesTitle => 'Ailenin finansal meydan okumaları';

  @override
  String get famSavNewChallenge => 'Yeni meydan okuma';

  @override
  String get famSavNoActiveChallenges => 'Şu anda aktif meydan okuma yok';

  @override
  String famSavBadgeSemantics(String title, String badge) {
    return '$title, rozeti: $badge';
  }

  @override
  String famSavEarnedBadge(String badge) {
    return '$badge rozetini kazandın';
  }

  @override
  String get famSavFundDone => 'Meydan okuma tamamlandı!';

  @override
  String get famSavCompleteChallenge => 'Meydan okumayı tamamla';

  @override
  String famSavProgress(String current, String target) {
    return '$current / $target';
  }

  @override
  String famSavReward(String amount) {
    return 'Ödül: $amount';
  }

  @override
  String get famSavNewFund => 'Yeni fon';

  @override
  String get famSavNameLabel => 'Fon adı';

  @override
  String get famSavTargetLabel => 'Hedef tutar';

  @override
  String get famSavLinkSeason => 'Bir etkinlikle bağla (isteğe bağlı)';

  @override
  String get famSavAddAmount => 'Tutar ekle';

  @override
  String get famSavAmount => 'Tutar';

  @override
  String get famSavFundsTitle => 'Birikim fonları';

  @override
  String get famSavJoinFamily => 'Meydan okumalara katılmak için bir aileye katıl';

  @override
  String famSavSeasonOffer(String name) {
    return '$name meydan okuması: birlikte biriktirin, bitiren rozeti alır';
  }

  @override
  String get famSavStartIt => 'Başlat';

  @override
  String get famSavChallengeTitleLabel => 'Meydan okuma başlığı';

  @override
  String get famSavRewardLabel => 'Ödül tutarı';

  @override
  String get famSavDurationDays => 'Süre (gün)';

  @override
  String get homeModeBody => 'Büyük simgeler, daha az adım, önce ses.';

  @override
  String get homeModeCurrent => 'Standart';

  @override
  String get homeModeSimple => 'Basit';

  @override
  String get homeModeSuggestBody => 'Daha basit bir görünüm ister misin? Daha büyük simgeler, daha az adım, önce ses.';

  @override
  String get homeModeSuggestTry => 'Basit\'i dene';

  @override
  String get homeModeSuggestNo => 'Hayır, teşekkürler';

  @override
  String get homeGlanceTitle => 'Hızlı bakış';

  @override
  String get homeGlanceMoney => 'Para';

  @override
  String get homeGlanceHealth => 'Sağlık';

  @override
  String get homeGlanceHouse => 'Ev';

  @override
  String get homeGlanceLoading => 'Hâlâ yükleniyor...';

  @override
  String get homeGlanceUnknown => 'Şu an yok';

  @override
  String homeGlanceMoneyNeg(String amount) {
    return 'Ayrılan ödemeler elinizdekinden $amount fazla';
  }

  @override
  String homeGlanceMoneyLow(String amount) {
    return 'Ayrılanlardan sonra sadece $amount kalıyor';
  }

  @override
  String homeGlanceMoneyOk(String amount) {
    return 'Elinizde $amount';
  }

  @override
  String homeGlanceHealthMissed(int count) {
    return 'Kaçan dozlar: $count';
  }

  @override
  String get homeGlanceHealthOk => 'Tüm dozlar yolunda';

  @override
  String homeGlanceHouseSome(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün bitiyor veya bozulmak üzere',
      one: '$count ürün bitiyor veya bozulmak üzere',
    );
    return '$_temp0';
  }

  @override
  String get homeGlanceHouseOk => 'Kiler iyi';

  @override
  String get goBubblePharmacy => 'Eczaneye gidelim';

  @override
  String get goBubbleBudget => 'Bütçeye gidelim';

  @override
  String get goBubbleShopping => 'Alışveriş listesine gidelim';

  @override
  String get goBubbleInventory => 'Kilere gidelim';

  @override
  String get goBubbleRecipes => 'Zad Şef\'e gidelim';

  @override
  String get goBubbleSubscriptions => 'Aboneliklere gidelim';

  @override
  String get goBubbleDocuments => 'Belgelerime gidelim';

  @override
  String get goBubbleInsights => 'Zad içgörülerine gidelim';

  @override
  String get goBubbleDismiss => 'Kapat';

  @override
  String get goBubbleBank => 'Banka okuma durdu, birlikte açalım';

  @override
  String get goBubbleBankAction => 'Aç';

  @override
  String get goBubbleBattery => 'Zad\'ı pil tasarrufundan çıkar';

  @override
  String get deadLetterTitle => 'Kaydedilemedi — tekrar dene';

  @override
  String get deadLetterRetry => 'Tekrar dene';

  @override
  String get deadLetterDiscard => 'Sil';

  @override
  String get staffMyTripsTitle => 'Yolculuklarım';

  @override
  String get staffNoTrips => 'Şu an yolculuk yok.';

  @override
  String get staffTripDone => 'Tamam';

  @override
  String get staffTripReopen => 'Yeniden aç';

  @override
  String get staffAdminTitle => 'Personel ve yolculuklar';

  @override
  String get staffAddDriver => 'Şoför ekle';

  @override
  String get staffDriverLabel => 'Şoför';

  @override
  String get staffMaidLabel => 'Yardımcı';

  @override
  String get staffOtherLabel => 'Personel';

  @override
  String get staffNameLabel => 'Ad (isteğe bağlı)';

  @override
  String get staffInviteTitle => 'Davet kodu';

  @override
  String staffInviteBody(String code) {
    return 'Bu kodu ver. Bir kez ve 7 gün geçerli: $code';
  }

  @override
  String staffUnclaimed(String code) {
    return 'Kod henüz kullanılmadı: $code';
  }

  @override
  String get staffTripAdd => 'Yeni yolculuk';

  @override
  String get staffTripTitleLabel => 'Yolculuk';

  @override
  String get staffTripPlaceLabel => 'Yer (isteğe bağlı)';

  @override
  String get staffTripCancel => 'Yolculuğu iptal et';

  @override
  String get staffRemove => 'Personelden çıkar';

  @override
  String get staffClaimTitle => 'Bir haneden kodun var mı?';

  @override
  String get staffClaimLabel => 'Personel kodu';

  @override
  String get staffClaimButton => 'Kodu kullan';

  @override
  String get staffTripStatusCancelled => 'İptal edildi';

  @override
  String get staffFailed => 'Olmadı. Kodu kontrol et veya tekrar dene.';

  @override
  String get staffSave => 'Kaydet';

  @override
  String get staffClose => 'Tamam';

  @override
  String get prayerModeAskBody => 'Namaz modunu açalım mı? (namaz vakitleri, zikirler ve tesbih)';

  @override
  String get prayerModeAskYes => 'Evet, aç';

  @override
  String get prayerModeAskNo => 'Şimdi değil';

  @override
  String get settingsPrayerModeTitle => 'Namaz modu';

  @override
  String get settingsPrayerModeBody => 'Namaz vakitleri, zikirler ve tesbih. İstediğin zaman kapatabilirsin.';

  @override
  String get prayerSalahPreBody => '10 dakika sonra';

  @override
  String get prayerLevelFullTitle => 'Namaz vaktinde ses';

  @override
  String get prayerLevelFullHint => 'Bu kapalıyken namaz bildirimi sessiz görünür; sesli uyarılar açıksa Zad vaktinde söyler. Vaktinde ses ve 10 dakika önce sessiz bir hatırlatma için aç (sabah namazı sessiz kalır)';

  @override
  String get councilTitle => 'Aile meclisi';

  @override
  String get councilNote => 'Herkes düşüncesini söyler, karar hepimizden çıkar. Kimin ne oy verdiğini kimse görmez.';

  @override
  String get councilOpen => 'Meclis aç';

  @override
  String get councilEmpty => 'Şu an açık meclis yok.';

  @override
  String get councilTopicLabel => 'Soru';

  @override
  String get councilTopicHint => 'Örneğin: tatilde nereye gidelim?';

  @override
  String councilOptionLabel(int n) {
    return 'Seçenek $n';
  }

  @override
  String get councilAddOption => 'Seçenek ekle';

  @override
  String get councilDomainLabel => 'Tür';

  @override
  String get councilDomainGeneral => 'Genel';

  @override
  String get councilDomainMoney => 'Para';

  @override
  String get councilDomainHealth => 'Sağlık';

  @override
  String get councilDurationLabel => 'Süre';

  @override
  String councilDurationHours(int hours) {
    return '$hours sa';
  }

  @override
  String get councilOpenAction => 'Aç';

  @override
  String councilLeftDays(int n) {
    return '$n gün kaldı';
  }

  @override
  String councilLeftHours(int n) {
    return '$n saat kaldı';
  }

  @override
  String councilLeftMinutes(int n) {
    return '$n dakika kaldı';
  }

  @override
  String get councilTimeUp => 'Süre doldu';

  @override
  String councilVoted(int voted, int members) {
    return '$voted/$members oy verdi';
  }

  @override
  String get councilWant => 'İstiyorum';

  @override
  String get councilOkay => 'Olur';

  @override
  String get councilNo => 'Uygun değil';

  @override
  String get councilVeto => 'Kesinlikle hayır';

  @override
  String get councilVetoClear => 'Reddi geri al';

  @override
  String councilMoreFor(String option) {
    return '$option için diğer seçenekler';
  }

  @override
  String councilChoiceSemantics(String option, String choice) {
    return '$option: $choice';
  }

  @override
  String get councilResolve => 'Karara bağla';

  @override
  String councilDecided(String option) {
    return 'Karar: $option';
  }

  @override
  String get councilNoDecision => 'Kararsız kapandı';

  @override
  String get councilCancelled => 'İptal edildi';

  @override
  String get councilGaveWay => 'Fedakârlığın için teşekkürler. Bir dahaki sefere senin görüşün öncelikli.';

  @override
  String get councilRateAsk => 'Bu karar işe yaradı mı?';

  @override
  String get councilRateYes => 'Evet, işe yaradı';

  @override
  String get councilRateNo => 'Hayır, yaramadı';

  @override
  String get councilRatedYes => 'Kaydedildi: işe yaradı.';

  @override
  String get councilRatedNo => 'Kaydedildi: işe yaramadı.';

  @override
  String councilNeedVotes(int have, int need) {
    return 'Daha çok oy gerekli: $have/$need. Ailenin geri kalanının oy vermesini bekle.';
  }

  @override
  String get councilNeedVotesPlain => 'Daha çok oy gerekli. Ailenin geri kalanının oy vermesini bekle.';

  @override
  String get councilTie => 'Eşitlik var. Konuşun; biri fikrini değiştirirse yeniden sonuçlandırın.';

  @override
  String get councilNoAgreement => 'Herkesin kabul ettiği seçenek yok. Farklı seçeneklerle yeni bir meclis aç.';

  @override
  String get councilNotAllowed => 'Bu meclisi karara bağlayamazsın.';

  @override
  String get councilClosed => 'Bu meclis kapandı.';

  @override
  String get councilMinorVeto => 'Para ve sağlık seçeneklerini yalnızca yetişkinler tamamen reddedebilir. Uygun olmadığını söyleyebilirsin.';

  @override
  String get councilTooMany => 'Çok açık meclis var. Önce birini karara bağla.';

  @override
  String get councilBadTopic => 'Soruyu en az iki karakterle yaz.';

  @override
  String get councilBadOptions => 'En az iki farklı seçenek yaz.';

  @override
  String get councilMinorNotAllowed => 'Para ve sağlık kararlarını yetişkinler açar.';

  @override
  String get councilFailed => 'Tamamlanamadı. Tekrar dene.';

  @override
  String get twoOkTitle => 'Büyük harcamalar için iki onay';

  @override
  String get twoOkOff => 'Kapalı. Her yönetici tek başına onaylayabilir.';

  @override
  String twoOkOn(String amount, String currency) {
    return '$amount $currency ve üzeri için iki yöneticinin onayı gerekir.';
  }

  @override
  String twoOkAmount(String currency) {
    return 'Tutar ($currency)';
  }

  @override
  String get twoOkHelp => 'Bu tutar ve üzerindeki istekler ikinci onayı bekler. Tek bir ret yeterlidir.';

  @override
  String get twoOkTurnOff => 'Kuralı kapat';

  @override
  String get twoOkNeedAdmins => 'Bu kural için ailede iki yönetici gerekir.';

  @override
  String get twoOkAdminOnly => 'Bu kuralı yalnızca yönetici değiştirebilir.';

  @override
  String get twoOkFailed => 'Kural değiştirilemedi. Tekrar dene.';

  @override
  String get twoOkWaiting => 'Onayın kaydedildi. Bir yöneticinin daha onaylaması gerekiyor.';

  @override
  String get vaultTitle => 'Aile kasası';

  @override
  String get vaultMenuSubtitle => 'Belgeler ve acil durum kartı şifreli; yalnızca ailenin yetişkinleri okuyabilir';

  @override
  String get vaultFailed => 'Kasa açılamadı. Bağlantını kontrol edip tekrar dene.';

  @override
  String get vaultRetry => 'Tekrar dene';

  @override
  String get vaultSetupTitle => 'Ailenin yetişkinleri için kilitli bir kutu';

  @override
  String get vaultSetupBody => 'Belgeler ve acil durum kartı telefondan çıkmadan önce şifrelenir. Zad sunucuları yalnızca karışık veri saklar ve okuyamaz.';

  @override
  String get vaultLossWarning => 'Tüm telefonlar ve kurtarma kodu kaybolursa içerik kimse tarafından, bizim tarafımızdan da, geri getirilemez.';

  @override
  String get vaultCreate => 'Kasayı oluştur';

  @override
  String get vaultCodeTitle => 'Kurtarma kodun';

  @override
  String get vaultCodeBody => 'Bu kodu yazıp güvenli bir yerde sakla. Yalnızca bir kez gösterilir. Ailedeki başka bir yetişkin kasayı telefonunda açmak için buna ihtiyaç duyar.';

  @override
  String get vaultCodeSaved => 'Kodu yazdım ve sakladım';

  @override
  String get vaultContinue => 'Devam';

  @override
  String get vaultJoinTitle => 'Aile kasasını bu telefonda aç';

  @override
  String get vaultJoinBody => 'Kurtarma kodunu gir. Kasa oluşturulurken bir kez gösterilmişti.';

  @override
  String get vaultCodeLabel => 'Kurtarma kodu';

  @override
  String get vaultOpen => 'Aç';

  @override
  String get vaultWrongCode => 'Bu ailenin kurtarma kodu değil. Kontrol edip tekrar dene.';

  @override
  String get vaultJoinFailed => 'Kasaya ulaşılamadı. Tekrar dene.';

  @override
  String get vaultEmpty => 'Henüz bir şey yok. Bir belge veya acil durum kartı ekle.';

  @override
  String get vaultOfflineNote => 'Telefonda kayıtlı kopya gösteriliyor.';

  @override
  String get vaultAdd => 'Ekle';

  @override
  String get vaultItemTitle => 'Başlık';

  @override
  String get vaultItemBody => 'Ayrıntılar';

  @override
  String get vaultItemEmergency => 'Bu acil durum kartı';

  @override
  String get vaultAddPhoto => 'Fotoğraf ekle';

  @override
  String get vaultPhotoTooBig => 'Bu fotoğraf çok büyük. Daha küçük birini seç.';

  @override
  String get vaultSave => 'Kaydet';

  @override
  String get vaultDelete => 'Sil';

  @override
  String get vaultSaveFailed => 'Kaydedilemedi. Kaydetmek için bağlantı gerekir.';

  @override
  String get vaultNewCode => 'Yeni kurtarma kodu oluştur';

  @override
  String get vaultNewCodeNote => 'Eski kod çalışmaz olur.';

  @override
  String get vaultSignOutUnsaved => 'Aile kasasının kurtarma kodunu sakladığını henüz onaylamadın. Çıkış yapmak kasanın anahtarını bu telefondan siler; kod veya oturumu açık başka bir telefon olmadan kasayı bir daha açamazsın.';

  @override
  String get vaultSaveCopy => 'Aile kasasına bir kopya kaydet';

  @override
  String get vaultSaved => 'Aile kasasına kaydedildi.';

  @override
  String get vaultNeedsOpen => 'Önce profilinden aile kasasını aç.';

  @override
  String get vaultEmergencyKind => 'Acil durum kartı';

  @override
  String get acctMyDetails => 'Bilgilerim';

  @override
  String get acctMyDetailsSub => 'Ad, fotoğraf, aile ve hedefler';

  @override
  String get acctSubscription => 'Abonelik ve haklar';

  @override
  String get acctSubscriptionSub => 'Planın, avantajların ve hakların';

  @override
  String get acctNotifications => 'Bildirimler ve izinler';

  @override
  String get acctNotificationsSub => 'Alarm ve sesi, Zad\'ın okuduğu uygulamalar ve yerlerin';

  @override
  String get acctGroupPhone => 'Telefonunda Zad';

  @override
  String get acctToneSub => 'Zad\'ın alarm sesini seç ve dene';

  @override
  String get acctAppsSub => 'Zad\'ın okuyacağı uygulamaları seç: Absher, eczane, fırsatlar, internet';

  @override
  String get acctPlacesTitle => 'Yerlerin ve sokak uyarıları';

  @override
  String get acctPlacesSub => 'Bir dükkânın yakınındayken Zad evde eksik olanı hatırlatır';

  @override
  String get acctPrivacy => 'Gizlilik ve güvenlik';

  @override
  String get acctPrivacySub => 'Zad\'ın bildikleri, verilerin ve hesabı silme';

  @override
  String get acctKnow => 'Zad\'ı tanı';

  @override
  String get acctKnowSub => 'Tanıtım videosu ve tur';

  @override
  String get acctSettingsSub => 'Dil, bölge, ana sayfa görünümü ve daha fazlası';

  @override
  String get acctGroupGoals => 'Hedeflerim ve başarılarım';

  @override
  String get acctGroupAlerts => 'Uyarılar';

  @override
  String get acctGroupKnows => 'Zad\'ın bildikleri';

  @override
  String get acctGroupData => 'Verilerin';

  @override
  String get acctGroupLearn => 'İzle ve öğren';

  @override
  String get acctGroupHelp => 'Yardım';

  @override
  String get acctGroupApp => 'Uygulama';

  @override
  String get acctAllSettings => 'Tüm ayarlar';

  @override
  String get voiceBargeInMicOn => 'Mikrofon açık: konuş, Zad susar';

  @override
  String get smartHomeChip => 'Cihazlar';

  @override
  String get smartHomeTitle => 'Ev cihazları';

  @override
  String get smartHomeIntro => 'Kendi Home Assistant\'ını bağla ve evdeyken cihazları yönet. Adres ve anahtar yalnızca bu telefonda kalır, Zad sunucularına gitmez.';

  @override
  String get smartHomeAddressLabel => 'Home Assistant adresi';

  @override
  String get smartHomeAddressHint => 'Örnek: http://192.168.1.10:8123';

  @override
  String get smartHomeTokenLabel => 'Uzun ömürlü erişim anahtarı';

  @override
  String get smartHomeConnect => 'Bağlan';

  @override
  String get smartHomeConnecting => 'Bağlanılıyor…';

  @override
  String get smartHomeErrAddress => 'Bu adres kabul edilmedi. https kullan; http yalnızca ev içi adresler için (192.168…, 10… veya .local).';

  @override
  String get smartHomeErrToken => 'Anahtar reddedildi. Home Assistant profilinden yeni bir uzun ömürlü anahtar oluştur.';

  @override
  String get smartHomeErrUnreachable => 'Ulaşılamıyor. Ev ağında olduğundan ve adresin doğru olduğundan emin ol.';

  @override
  String get smartHomeRetry => 'Tekrar dene';

  @override
  String get smartHomeDisconnect => 'Bağlantıyı kes';

  @override
  String get smartHomeEmptyTitle => 'Cihaz yok';

  @override
  String get smartHomeEmptyBody => 'Home Assistant\'ında ışık, anahtar, fan, iklim, panjur veya kilit yok.';

  @override
  String get smartHomeKindLight => 'Işıklar';

  @override
  String get smartHomeKindSwitch => 'Anahtarlar';

  @override
  String get smartHomeKindFan => 'Fanlar';

  @override
  String get smartHomeKindClimate => 'İklim';

  @override
  String get smartHomeKindCover => 'Panjurlar';

  @override
  String get smartHomeKindLock => 'Kilitler';

  @override
  String get smartHomeStateOn => 'Açık';

  @override
  String get smartHomeStateOff => 'Kapalı';

  @override
  String get smartHomeStateUnavailable => 'Kullanılamıyor';

  @override
  String get smartHomeLock => 'Kilitle';

  @override
  String get smartHomeUnlock => 'Kilidi aç';

  @override
  String get smartHomeOpen => 'Aç';

  @override
  String get smartHomeClose => 'Kapat';

  @override
  String smartHomeConfirmBody(String action, String name) {
    return '«$name» için «$action» yapılacak. Emin misin?';
  }

  @override
  String smartHomeNotConfirmed(String name) {
    return '«$name» komuta yanıt vermedi; durumu değişmedi.';
  }

  @override
  String smartHomeTarget(String temp) {
    return 'Hedef $temp°';
  }

  @override
  String get smartHomeTempUp => 'Sıcaklığı artır';

  @override
  String get smartHomeTempDown => 'Sıcaklığı azalt';

  @override
  String get prfGoalMetricOther => 'Nasıl ölçeceğiz? (örn. ayda 500)';

  @override
  String get bankMarketUnverifiedNote => 'Banka mesajlarını okuma, ülkendeki bankalarda henüz denenmedi; bazı mesajlar atlanabilir.';

  @override
  String get familySendTitle => 'Mesaj gönder';

  @override
  String get familySendTo => 'Kime?';

  @override
  String get familySendToAll => 'Tüm aile';

  @override
  String get familySendHint => 'Mesajını yaz';

  @override
  String get familySendNote => 'Mesaj, aile sohbetinde herkese görünür.';

  @override
  String get familySendAction => 'Gönder';

  @override
  String get familySendDone => 'Mesaj aile sohbetine ulaştı';

  @override
  String get familySendFailed => 'Mesaj gitmedi. Bağlantını kontrol edip tekrar dene.';

  @override
  String get familyActivityTitle => 'Neler oluyor';

  @override
  String get familyActivitySeeAll => 'Hepsini gör';

  @override
  String familyActivityChoreDone(String name, String title) {
    return '$name \"$title\" görevini bitirdi';
  }

  @override
  String familyActivityMessage(String name, String text) {
    return '$name: $text';
  }

  @override
  String get familyActivityNow => 'şimdi';

  @override
  String get familyNeedsTitle => 'Aile sana ihtiyaç duyuyor';

  @override
  String familyNeedsVotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Seni bekleyen $count açık oylama',
      one: 'Seni bekleyen 1 açık oylama',
    );
    return '$_temp0';
  }

  @override
  String get familyGroupDaily => 'Ailenin günü';

  @override
  String get familyGroupHome => 'Ev';

  @override
  String get familyGroupMoney => 'Para ve çocuklar';

  @override
  String get familyGroupManage => 'Yönetim';

  @override
  String get familyNoneInvite => 'Aileni başlat ve birini davet et';

  @override
  String get familyNoneJoin => 'Davet kodum var';

  @override
  String get budgetCardToday => 'Bugün';

  @override
  String get budgetCardSpent => 'Harcanan';

  @override
  String get budgetCardReserved => 'Ayrılan';

  @override
  String get budgetCardDaysLeft => 'Kalan gün';

  @override
  String get budgetCardLog => 'Harcama ekle';

  @override
  String get budgetCardDetails => 'Ayrıntılar';

  @override
  String get allSectionsTitle => 'Tüm bölümler';

  @override
  String get sectionGroupMoney => 'Para';

  @override
  String get sectionGroupKitchen => 'Yemek';

  @override
  String get sectionGroupShopping => 'Alışveriş';

  @override
  String get sectionGroupHealth => 'Sağlık';

  @override
  String get sectionGroupFamily => 'Aile';

  @override
  String get sectionGroupHome => 'Ev';

  @override
  String get sectionGroupCalm => 'Huzur';

  @override
  String get sectionGroupZad => 'Zad ve hesabım';

  @override
  String get sectionBankLink => 'Banka bağlantısı';

  @override
  String get pantryStarterShelf => 'Ya da rafının fotoğrafını çek';

  @override
  String get errandAccept => 'Ben yaparım';

  @override
  String get errandDecline => 'Yapamam';

  @override
  String get errandBought => 'Aldım';

  @override
  String get errandApprove => 'Onayla';

  @override
  String get errandReject => 'Hayır';

  @override
  String get errandStWaiting => 'Yanıt bekleniyor';

  @override
  String get errandStAccepted => 'Alıyor';

  @override
  String get errandStAwaitApproval => 'Ev bütçesi onayı bekleniyor';

  @override
  String get errandStDone => 'Alındı ✓';

  @override
  String get errandPlanDone => 'Yapıldı';

  @override
  String get errandPlanCant => 'Yapamadım';

  @override
  String get errandStAgreed => 'Kabul etti, onay bekleniyor';

  @override
  String get errandStDeclined => 'Kimse yapamadı';

  @override
  String get errandStApprovalDeclined => 'Ev parası reddedildi, kendin öde';

  @override
  String errandHeadroomLeft(String after, String currency, int days) {
    return 'Bundan sonra $days gün için $after $currency kalıyor';
  }

  @override
  String errandHeadroomLeftNoDays(String after, String currency) {
    return 'Bundan sonra $after $currency kalıyor';
  }

  @override
  String errandHeadroomOver(String over, String currency) {
    return 'Bu, mevcut tutardan $over $currency fazla';
  }

  @override
  String errandApproveAsk(String who, String amount) {
    return '$who ev bütçesinden $amount ödeyecek';
  }

  @override
  String get errandAmount => 'Tutar';

  @override
  String get errandItem => 'Ürün';

  @override
  String get errandOwn => 'Cebimden';

  @override
  String get errandHouse => 'Ev bütçesinden';

  @override
  String get errandSubmit => 'Onayla';

  @override
  String get errandFailed => 'Olmadı, tekrar dene';

  @override
  String get errandUnavailable => 'Bulamadım';

  @override
  String get errandAltHint => 'Alternatif (isteğe bağlı)';

  @override
  String get errandStAltProposed => 'Alternatife cevap bekleniyor';

  @override
  String get errandStAltAccepted => 'Alternatif kabul edildi, alıyor';

  @override
  String get errandStUnavailable => 'Mevcut değil';

  @override
  String get errandStExpired => 'Cevap gelmedi, istek bitti';

  @override
  String errandAltAsk(String alt) {
    return 'Bunun yerine buldu: $alt';
  }

  @override
  String get errandAltYes => 'Tamam';

  @override
  String get errandAltNo => 'Hayır';

  @override
  String get errandErrAmount => '0\'dan büyük, 1.000.000\'a kadar bir tutar yaz';

  @override
  String get errandErrItem => 'Ürün adını yaz';

  @override
  String get errandErrNoHouseMoney => 'Ev parasından sorumlu kimse yok, kendi cebinden öde';

  @override
  String get errandErrNotAccepted => 'İstek şu an buna uygun bir aşamada değil';

  @override
  String get errandErrMinor => 'Çocuklar için kullanılamaz';

  @override
  String get errandErrStore => 'Alışveriş tamamlanmadı, hiçbir şey düşülmedi, tekrar dene';

  @override
  String get errandErrInvalid => 'Bilgilerde bir sorun var, kontrol et';

  @override
  String get errandErrNotFound => 'İstek artık yok';

  @override
  String get errandErrOffline => 'Bağlantı yok, tekrar dene';

  @override
  String get zadLookTitle => 'Zad görünümü';

  @override
  String get zadLookCalm => 'Sakin';

  @override
  String get zadLookLuxe => 'Lüks';

  @override
  String get zadLookLiving => 'Canlı ev';

  @override
  String get savedCardTitle => 'Zad bu ay sana tasarruf ettirdi';

  @override
  String get savedReasonCheaperPrice => 'Daha ucuz fiyat bulundu';

  @override
  String get savedReasonAvoidedWaste => 'İsraf önlendi';

  @override
  String get savedReasonCancelledSub => 'Abonelik iptal edildi';

  @override
  String get savedReasonAvoidedDuplicate => 'Yinelenen ödeme önlendi';

  @override
  String get calendarDiscloseTitle => 'Zad takvim etkinliklerini okusun mu?';

  @override
  String get calendarDiscloseReads => 'Zad, önümüzdeki 14 günün takvim etkinliklerinin başlığını, saatini ve yerini okur, başka bir şey okumaz.';

  @override
  String get calendarDiscloseSends => 'Seni hatırlatabilmek ve çakışmaları fark edebilmek için Zad\'ın sunucusuna gönderilir.';

  @override
  String get calendarDiscloseNotShared => 'Kimseyle paylaşılmaz.';

  @override
  String get calendarDiscloseOff => 'İstediğin zaman kapatabilirsin; kapatınca Zad\'ın kopyaladıkları silinir.';

  @override
  String get permCalendarTitle => 'Takvim etkinlikleri';

  @override
  String get permCalendarWhy => 'Zad etkinliklerini hatırlatsın ve iki etkinlik çakışırsa uyarsın diye.';

  @override
  String houseMapOnline(int count) {
    return '$count çevrimiçi';
  }

  @override
  String get houseMapNoneOnline => 'Çevrimiçi kimse yok';

  @override
  String get houseMapOpenFamily => 'Aileyi aç';

  @override
  String get houseMapTasbih => 'Tesbih';

  @override
  String houseNeedDoses(int count) {
    return 'Vakti gelen doz: $count';
  }

  @override
  String houseNeedKitchen(int count) {
    return 'Mutfakta eksik: $count';
  }

  @override
  String houseNeedShopping(int count) {
    return 'Alınacaklar: $count';
  }

  @override
  String get houseNeedBudget => 'Ev bütçesini belirle';

  @override
  String get houseNeedGo => 'Bakalım';

  @override
  String get houseMapNeedSomething => 'Bir şey lazım mı?';

  @override
  String get houseMapAllGood => 'Her şey yolunda';

  @override
  String houseMapMissing(int count) {
    return '$count eksik';
  }

  @override
  String houseMapItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count öğe',
      one: '$count öğe',
    );
    return '$_temp0';
  }

  @override
  String houseMapDoses(int count) {
    return '$count doz';
  }

  @override
  String get houseMapNoDoseNow => 'Şu an doz yok';

  @override
  String get houseMapSetBudget => 'Bütçe belirle';

  @override
  String get houseMapOpenGarage => 'Garajı aç';

  @override
  String get houseMapOffice => 'Ofis';

  @override
  String get houseMapLivingRoom => 'Oturma odası';

  @override
  String get houseMapHealth => 'Sağlık';

  @override
  String get houseMapKitchen => 'Mutfak';

  @override
  String get houseMapShopping => 'Alışveriş';

  @override
  String get houseMapGarage => 'Garaj';

  @override
  String get houseMapGarden => 'Bahçe';

  @override
  String get homeSectionsTitle => 'Zad bölümleri';

  @override
  String get homeMostUsed => 'En çok kullandıkların';

  @override
  String get learnedConfirm => 'Doğru, kaydet';

  @override
  String get learnedReject => 'Hayır, yanlış';

  @override
  String get learnedAnswerFailed => 'Cevabın kaydedilmedi. Tekrar dene.';

  @override
  String get familyAskSomeone => 'Birinden iste';

  @override
  String get familyAskStarter => 'Süt lazım, biri gelirken getirsin';

  @override
  String get familyRotateCode => 'Aile kodunu değiştir';

  @override
  String get familyRotateCodeBody => 'Eski kod ve bağlantısı çalışmaz. Mevcut üyeler etkilenmez.';

  @override
  String get familyRotateCodeDone => 'Kod değişti. Yenisini davetten paylaş.';

  @override
  String get familyRotateCodeFailed => 'Kod değişmedi. Tekrar dene.';

  @override
  String get trashTitle => 'Silinenler';

  @override
  String get trashNote => 'Silinenler 30 gün burada kalır.';

  @override
  String get trashEmpty => 'Son 30 günde bir şey silinmedi.';

  @override
  String get trashRestore => 'Geri yükle';

  @override
  String get trashRestored => 'Geri yüklendi.';

  @override
  String get trashRestoreFailed => 'Geri yüklenmedi. Tekrar dene.';

  @override
  String trashKind(String table) {
    String _temp0 = intl.Intl.selectLogic(
      table,
      {
        'zad_transactions': 'İşlem',
        'zad_inventory': 'Kiler ürünü',
        'zad_pharmacy_items': 'İlaç',
        'zad_shopping_list': 'Alışveriş ürünü',
        'zad_subscriptions': 'Abonelik',
        'zad_debts': 'Borç',
        'zad_obligations': 'Fatura',
        'zad_maintenance_items': 'Bakım',
        'zad_documents': 'Belge',
        'zad_appointments': 'Randevu',
        'zad_category_budgets': 'Kategori bütçesi',
        'other': 'Öğe',
      },
    );
    return '$_temp0';
  }

  @override
  String get weekCardTitle => 'Zad ile haftam';

  @override
  String weekLess(int pct) {
    return 'Geçen haftadan %$pct daha az harcadın';
  }

  @override
  String weekMore(int pct) {
    return 'Geçen haftadan %$pct daha çok harcadın';
  }

  @override
  String get weekSame => 'Geçen haftayla aynı harcama';

  @override
  String get weekFirst => 'Zad ile ilk hafta';

  @override
  String weekTop(String category) {
    return 'En çok harcanan: $category';
  }

  @override
  String get weekShare => 'Haftanı paylaş';

  @override
  String get houseMoneyTitle => 'Ev parasından kim öder';

  @override
  String get houseMoneyNote => 'Biri bir işi bitirince, tutarı ev parasına yalnızca buradakiler yazabilir.';

  @override
  String get houseMoneySaved => 'Kaydedildi.';

  @override
  String get houseMoneyFailed => 'Kaydedilmedi. Tekrar dene.';

  @override
  String get itemPrefTitle => 'Evinin markaları';

  @override
  String get itemPrefEmpty => 'Henüz yok. Zad’a örneğin şunu söyle: “Pınar süt alıyoruz.”';

  @override
  String itemPrefLine(String kind, String item, String brand) {
    String _temp0 = intl.Intl.selectLogic(
      kind,
      {
        'preferred_brand': '$item: $brand alıyorsun',
        'rejected_brand': '$item: $brand istemiyorsun',
        'other': '$item: tek seferlik',
      },
    );
    return '$_temp0';
  }

  @override
  String get itemPrefClear => 'Sil';

  @override
  String get itemPrefCleared => 'Silindi.';

  @override
  String get itemPrefClearFailed => 'Silinmedi. Tekrar dene.';

  @override
  String get txCatGrocery => 'Market';

  @override
  String get txCatRestaurants => 'Restoran';

  @override
  String get txCatTransport => 'Ulaşım';

  @override
  String get txCatFuel => 'Yakıt';

  @override
  String get txCatBills => 'Faturalar';

  @override
  String get txCatSubscriptions => 'Abonelikler';

  @override
  String get txCatHealth => 'Sağlık';

  @override
  String get txCatEducation => 'Eğitim';

  @override
  String get txCatFun => 'Eğlence';

  @override
  String get txCatClothes => 'Giyim';

  @override
  String get txCatInstallments => 'Taksitler';

  @override
  String get txCatOther => 'Diğer';

  @override
  String get txCatIncome => 'Gelir';

  @override
  String get phUnitTablet => 'tablet';

  @override
  String get phUnitCapsule => 'kapsül';

  @override
  String get phUnitMl => 'ml';

  @override
  String get phUnitSpray => 'sprey';

  @override
  String get phUnitDrop => 'damla';

  @override
  String get phUnitCream => 'krem';

  @override
  String get phUnitSachet => 'saşe';

  @override
  String get phUnitAmpoule => 'ampul';

  @override
  String get phUnitBox => 'kutu';

  @override
  String get petStageSeed => 'Tohum';

  @override
  String get petStageSprout => 'Filiz';

  @override
  String get petStageLittle => 'Ufaklık';

  @override
  String get petStageCompanion => 'Yoldaş';

  @override
  String get petStageSage => 'Bilge';

  @override
  String get petStageSeedLine => 'Hâlâ kabuğunda, gözleri kocaman.';

  @override
  String get petStageSproutLine => 'Kabuğundan çıktı, iki minik eli var.';

  @override
  String get petStageLittleLine => 'Artık ayakları var, her şeyi giyebilir.';

  @override
  String get petStageCompanionLine => 'Çevresinde yumuşak bir ışık var, sen sevinince dans eder.';

  @override
  String get petStageSageLine => 'Altın bir hale ve çevresinde dönen yıldızlar.';

  @override
  String get petMoodIdle => 'sakin';

  @override
  String get petMoodListening => 'dinliyor';

  @override
  String get petMoodFocused => 'düşünüyor';

  @override
  String get petMoodSpeaking => 'konuşuyor';

  @override
  String get petMoodHappy => 'mutlu';

  @override
  String get petMoodAlert => 'uyarı';

  @override
  String get petMoodCelebrating => 'kutluyor';

  @override
  String get petMoodSad => 'üzgün';

  @override
  String get petMoodHungry => 'aç';

  @override
  String get petMoodThirsty => 'susuz';

  @override
  String get petMoodSleepy => 'uykulu';

  @override
  String get petLoggedFull => 'Kaydedildi ✓ ama ben doydum';

  @override
  String get petLoggedYum => 'Kaydedildi ✓ Nefis!';

  @override
  String petCareSemantics(String name, String mood) {
    return '$name — $mood. Beslemek ve su vermek için dokun';
  }

  @override
  String petCareStreak(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n gün bakım',
    );
    return '$_temp0';
  }

  @override
  String get petMeterFood => 'Tokluk';

  @override
  String get petMeterWater => 'Su';

  @override
  String get petMeterJoy => 'Mutluluk';

  @override
  String petPatHint(String name) {
    return 'Sevmek için $name üzerine dokun';
  }

  @override
  String get petFeed => 'Besle';

  @override
  String get petWater => 'Su ver';

  @override
  String get petStudio => 'Yoldaş stüdyosu';

  @override
  String get petMissedYou => 'Seni özledim!';

  @override
  String petWasAsleep(String name) {
    return '$name seni beklerken uyuyakaldı…';
  }

  @override
  String petWelcomeSeeds(int n) {
    return 'Döndüğün için sana $n tohum getirdim. Hadi birlikte devam edelim!';
  }

  @override
  String get petGoOn => 'Hadi birlikte devam edelim!';

  @override
  String petAwayDays(int n) {
    return '$n gündür yoktun, battaniyenin altında uyudu. Uyandırmak için dokun.';
  }

  @override
  String get petTapWake => 'Uyandırmak için dokun.';

  @override
  String get petLetsGo => 'Hadi gidelim';

  @override
  String get petWakeUp => 'Uyandır';

  @override
  String petGrew(String name, String stage) {
    return '$name büyüdü! Şimdi: $stage';
  }

  @override
  String petChanging(String name) {
    return '$name değişiyor…';
  }

  @override
  String petLevel(int n) {
    return 'Seviye $n!';
  }

  @override
  String get petWait => 'Bekle… bir şey oluyor!';

  @override
  String petLevelBody(String name) {
    return 'Kaydettiğin her şey $name için büyüme oldu.';
  }

  @override
  String get petWow => 'Harika!';

  @override
  String get alarmSetCta => 'Alarm kur';

  @override
  String get alarmLabelTitle => 'Alarm ne için?';

  @override
  String get alarmLabelHint => 'Örneğin: sabah namazı';

  @override
  String alarmSetDone(String time) {
    return 'Saat uygulamasında $time için alarm kuruldu.';
  }

  @override
  String get alarmSetFailed => 'Alarm kurulamadı. Saat uygulamasından kur.';

  @override
  String get scanOpenCamera => 'Kamerayı aç';

  @override
  String get scanFromGallery => 'Fotoğraflardan seç';

  @override
  String get scanAgain => 'Tekrar çek';

  @override
  String get scanOtherPhoto => 'Başka fotoğraf seç';

  @override
  String get docScanRxUnreadable => 'Reçeteyi okuyamadım';

  @override
  String get docScanTableUnreadable => 'Ders programını okuyamadım';

  @override
  String get docScanUnreadableHint => 'Sayfanın tamamını yakından, parlama olmadan ve iyi ışıkta çek.';

  @override
  String get docScanFailed => 'Tamamlayamadım';

  @override
  String get docScanFailedHint => 'Bağlantı ya da sunucu — biraz sonra tekrar dene.';

  @override
  String get docScanRxTitle => 'Reçetenin fotoğrafını çek';

  @override
  String get docScanTableTitle => 'Ders programının fotoğrafını çek';

  @override
  String get docScanRxLine => 'İlaçları ve dozları yazıldığı gibi aktarırım; saatleriyle ecza dolabına girmeden önce sen kontrol edersin.';

  @override
  String get docScanTableLine => 'Günleri ve dersleri okurum, kaydetmeden önce kontrol edersin — akşamları yarının çantasını hatırlatırım.';

  @override
  String get docScanReading => 'Sayfayı okuyorum…';

  @override
  String docScanRxFound(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ilaç buldum',
    );
    return '$_temp0';
  }

  @override
  String get docScanRxNote => 'Zad yalnızca reçetede yazanı aktarır — dozları ve saatleri eczacına ya da doktoruna danış.';

  @override
  String get docScanRxWho => 'Reçete kimin için?';

  @override
  String docScanRxWhoPrinted(String name) {
    return 'Üzerinde yazan: $name — boş = sen';
  }

  @override
  String get docScanRxWhoEmpty => 'Boş = sen';

  @override
  String docScanRxSave(int n) {
    return 'Ecza dolabına ekle ($n)';
  }

  @override
  String docScanTableFound(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n günlük program',
    );
    return '$_temp0';
  }

  @override
  String get docScanTableWho => 'Bu program kimin?';

  @override
  String docScanTableClass(String name) {
    return '$name sınıfı';
  }

  @override
  String get docScanChildName => 'Çocuğun adı';

  @override
  String get docScanNameFirst => 'Önce adını yaz';

  @override
  String docScanTableSave(String name) {
    return '$name için programı kaydet';
  }

  @override
  String docScanRxSaved(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ilaç saatleriyle ecza dolabına eklendi.',
    );
    return '$_temp0';
  }

  @override
  String get docScanRxNotSaved => 'Hiçbir şey eklenmedi — ecza dolabına bakıp elle ekle.';

  @override
  String docScanTableSaved(int n) {
    return 'Program kaydedildi ($n ders) — akşamları yarının çantasını hatırlatırım.';
  }

  @override
  String get docScanTableNotSaved => 'Program kaydedilmedi — tekrar dene.';

  @override
  String get photoScanNoItems => 'Fotoğrafta ürün bulamadım';

  @override
  String get photoScanBoxUnreadable => 'Kutuyu okuyamadım';

  @override
  String get photoScanNoItemsHint => 'Yaklaş; ürünler ve üzerlerindeki yazılar görünsün, ışık iyi olsun.';

  @override
  String get photoScanBoxHint => 'İlacın adının yazdığı yüzü yakından ve parlama olmadan çek.';

  @override
  String get photoScanNoServer => 'Sunucuya ulaşamadım';

  @override
  String get photoScanNoServerHint => 'İnternet gelince tekrar dene.';

  @override
  String get photoScanPantryTitle => 'Kilerin fotoğrafını çek';

  @override
  String get photoScanBoxTitle => 'İlaç kutusunun fotoğrafını çek';

  @override
  String get photoScanPantryLine => 'Raf, buzdolabı ya da alışveriş poşetleri — ürünleri ve miktarları okurum, kilere girmeden önce sen seçersin.';

  @override
  String get photoScanBoxLine => 'Adı, adedi, dozu ve son kullanma tarihini okurum; formu dolu açarım, kaydetmeden önce kontrol edersin.';

  @override
  String get photoScanReading => 'Fotoğrafı okuyorum…';

  @override
  String photoScanFound(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n ürün buldum',
    );
    return '$_temp0';
  }

  @override
  String get photoScanFoundLine => 'Yanlış olanın işaretini kaldır. Evde olanın miktarı artar, alışveriş listesindekiler listeden çıkar.';

  @override
  String photoScanSave(int n) {
    return 'Kilere ekle ($n)';
  }

  @override
  String get photoScanPartial => 'Ürünlerin hepsi kilere girmedi — kilere bakıp eksikleri elle ekle.';

  @override
  String photoScanAdded(int n) {
    return '$n yeni';
  }

  @override
  String photoScanTopped(int n) {
    return '$n ürünün miktarı arttı';
  }

  @override
  String photoScanTicked(int n) {
    return '$n ürün listeden çıktı';
  }

  @override
  String photoScanDone(String what) {
    return 'Kiler: $what.';
  }

  @override
  String docStatusExpired(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n gün önce doldu',
    );
    return '$_temp0';
  }

  @override
  String get docStatusToday => 'Bugün doluyor';

  @override
  String docStatusIn(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n gün içinde',
    );
    return '$_temp0';
  }

  @override
  String get docStatusValid => 'Geçerli';

  @override
  String get docExpiry => 'Son geçerlilik tarihi';

  @override
  String get docAddTitle => 'Belge ekle';

  @override
  String get docEditTitle => 'Belgeyi düzenle';

  @override
  String get docName => 'Belge adı';

  @override
  String get docNameHint => 'Kulüp kartı';

  @override
  String get docWhose => 'Kimin?';

  @override
  String get docWhoseHint => 'Seninse boş bırak';

  @override
  String docExpiresOn(String date) {
    return 'Bitiş: $date';
  }

  @override
  String get docMissingBoth => 'Belgenin adını yaz ve bitiş tarihini seç.';

  @override
  String get docMissingDate => 'Bitiş tarihini seç.';

  @override
  String get maintAddTitle => 'Cihaz ekle';

  @override
  String get maintName => 'Cihaz adı';

  @override
  String get maintBought => 'Satın alma tarihi (YYYY-MM-DD)';

  @override
  String get maintWarrantyDate => 'Garanti bitişi (YYYY-MM-DD)';

  @override
  String get maintEvery => 'Bakım aralığı (gün)';

  @override
  String maintCost(String currency) {
    return 'Tutar ($currency)';
  }

  @override
  String get maintCategory => 'Kategori';

  @override
  String maintCat(String cat) {
    String _temp0 = intl.Intl.selectLogic(
      cat,
      {
        'ac': 'Klima',
        'heater': 'Şofben',
        'washer': 'Çamaşır makinesi',
        'car': 'Araba',
        'filter': 'Su filtresi',
        'other': 'Genel',
      },
    );
    return '$_temp0';
  }

  @override
  String techCallNumber(String phone) {
    return '$phone numarasını ara';
  }

  @override
  String get techLoadFailed => 'Listeyi getiremedim';

  @override
  String get techLoadFailedHint => 'Bağlantını kontrol edip yeniden aç.';

  @override
  String get techEmpty => 'Henüz usta yok';

  @override
  String get techEmptyHint => 'Güvendiğin tesisatçıyı ve elektrikçiyi ekle — acil durumda sohbetten tek dokunuşla ulaşırsın.';

  @override
  String techCall(String name) {
    return '$name kişisini ara';
  }

  @override
  String get techAdd => 'Usta ekle';

  @override
  String get techSaveFailed => 'Kaydedilmedi — bu numara zaten kayıtlı olabilir. Tekrar dene.';

  @override
  String get techNew => 'Yeni usta';

  @override
  String get techName => 'Ad';

  @override
  String get techPhone => 'Telefon';

  @override
  String get techNote => 'Not (isteğe bağlı)';

  @override
  String get techNoteHint => 'Akşamları gelir, şofbenden iyi anlar…';

  @override
  String techTrade(String trade) {
    String _temp0 = intl.Intl.selectLogic(
      trade,
      {
        'plumber': 'Tesisatçı',
        'electrician': 'Elektrikçi',
        'gas': 'Doğalgaz ustası',
        'ac': 'Klima',
        'carpenter': 'Marangoz',
        'locksmith': 'Çilingir',
        'appliances': 'Beyaz eşya',
        'other': 'Diğer',
      },
    );
    return '$_temp0';
  }

  @override
  String get gasSafetyLine => 'Gaz kokusu mu var? Vanayı kapat, pencereleri aç, hiçbir elektriği açıp kapatma — sonra ara.';

  @override
  String docKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(
      kind,
      {
        'passport': 'Pasaport',
        'national_id': 'Kimlik kartı',
        'residence': 'Oturma izni',
        'driving_license': 'Sürücü belgesi',
        'vehicle_license': 'Araç ruhsatı',
        'other': 'Başka belge',
      },
    );
    return '$_temp0';
  }

  @override
  String get bankCardAskTitle => 'Zad banka mesajlarını okusun';

  @override
  String get bankCardAskBody => 'Zad bildirimleri görebilince harcamalarını banka mesajlarından kendisi kaydeder. Zad yalnızca bildirimi okur — mesaj göndermez, yazmaz.';

  @override
  String get bankCardOpenSettings => 'Ayarları aç';

  @override
  String get bankCardStalledTitle => 'Zad artık banka mesajlarını görmüyor';

  @override
  String get bankCardStalledBody => 'İki gün ya da daha uzun süredir bildirim gelmedi; Android hizmeti durdurmuş. Ayarlardan Zad iznini kapatıp yeniden aç, harcamalar yine kendiliğinden kaydedilir.';

  @override
  String get bankCardRecheck => 'Tekrar kontrol et';

  @override
  String get bankKeepAlways => 'Zad hep çalışsın';

  @override
  String get bankKeepTitle => 'Zad çalışır kalsın';

  @override
  String get bankGuideTitle => 'Banka bildirimlerini okumayı aç';

  @override
  String get bankGuideIntro => 'Zad harcamanı kendiliğinden kaydetmek için banka bildirimini okur. Android hiçbir uygulamanın bu izni istemesine izin vermez; bir kez elle açman gerekir.';

  @override
  String get bankGuideStep1 => 'Bildirim erişimini aç ve \"Zad\"a dokun';

  @override
  String get bankGuideStep1Restricted => '\"Kısıtlanmış ayar\" yazısı çıkarsa ya da anahtar griyse \"Tamam\"a dokun ve 2. adıma geç.';

  @override
  String get bankGuideStep1Plain => 'Listede Zad iznini aç ve buraya dön.';

  @override
  String get bankGuideOpenAccess => 'İzni aç';

  @override
  String get bankGuideStep2 => 'Kısıtlanmış ayarlara izin ver';

  @override
  String get bankGuideStep2Body => '\"Uygulama bilgileri\"nde üstteki ⋮ simgesine dokun, \"Kısıtlanmış ayarlara izin ver\"i seç ve PIN ile onayla. Zad mağazadan değil dosyadan kurulduğu için bu adım gerekli.';

  @override
  String get bankGuideOpenInfo => 'Uygulama bilgilerini aç';

  @override
  String get bankGuideStep3 => 'İzne dönüp aç';

  @override
  String get bankGuideStep3Body => 'Anahtar artık çalışır. Listede Zad iznini aç ve buraya dön.';

  @override
  String get bankGuideOnlyReads => 'Zad yalnızca harcamayı kaydetmek için bildirimi okur — mesaj göndermez, bir şey yazmaz.';

  @override
  String get bankGuideSketch => 'Uygulama bilgileri ekranının çizimi; ⋮ menüsü açık, \"Kısıtlanmış ayarlara izin ver\" görünüyor';

  @override
  String get bankGuideAppInfo => 'Uygulama bilgileri';

  @override
  String get bankGuideMenuUninstall => 'Tüm kullanıcılar için kaldır';

  @override
  String get bankGuideMenuAllow => 'Kısıtlanmış ayarlara izin ver';

  @override
  String get bankBatteryTitle => 'Okuma kendiliğinden durmasın diye';

  @override
  String get bankBatteryBody => 'Xiaomi, Oppo, Realme ve Samsung telefonlar pil için uygulamaları kapatıp izni geri alır. \"Uygulama bilgileri > Pil\"de \"Kısıtlanmamış\"ı seç, \"Otomatik başlatma\" varsa aç.';

  @override
  String get bankGuideDone => 'Tamam, Zad artık banka bildirimlerini okuyor';

  @override
  String get bankGuideDoneBody => 'Her harcama ya da yatan para kendiliğinden kaydedilir; emin olmazsa Zad sorar.';

  @override
  String get bankGuideBack => 'Geri';

  @override
  String get stuckTitle => 'Bir bildirim Zad\'a ulaşmadı';

  @override
  String stuckWithAmount(String amount, String title) {
    return '$amount tutarında bir bildirim ($title) geldi ama iletilemedi. Kaydedeyim mi?';
  }

  @override
  String stuckNoAmount(String title) {
    return 'Bir bildirim ($title) geldi ama tutarı okunamadı. Bak, işlemse elle ekle.';
  }

  @override
  String get affAltTitle => 'Öneri: Amazon\'dan bir alternatif';

  @override
  String affClicks(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Zad, Amazon önerilerinde $n dokunuş saydı',
    );
    return '$_temp0';
  }

  @override
  String get affStop => 'Önerileri kapat';

  @override
  String get affConsentTitle => 'Amazon\'dan alışveriş önerileri';

  @override
  String get affConsentBody => 'Zad ihtiyaçlarına uyan Amazon ürünlerini önerir. Satın alımlardan komisyon kazanabiliriz.';

  @override
  String get affStart => 'Önerileri aç';

  @override
  String get affAmazon => 'Amazon';

  @override
  String get affBuy => 'Amazon\'dan al';

  @override
  String affNone(String term) {
    return '\"$term\" için öneriler hazırlanıyor';
  }

  @override
  String get affNoneHint => 'Ürünü doğrudan Amazon\'da ara';

  @override
  String get affSearch => 'Amazon\'da ara';

  @override
  String attCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n hak',
    );
    return '$_temp0';
  }

  @override
  String attBalance(String what) {
    return 'Kalan: $what';
  }

  @override
  String get attTitle => 'Zad enerjisi';

  @override
  String attYouHave(String what) {
    return '$what kaldı';
  }

  @override
  String get attCostRecord => 'Gider ya da gelir kaydı';

  @override
  String get attFree => 'Ücretsiz';

  @override
  String get attCostChat => 'Sohbet mesajı';

  @override
  String get attCostScan => 'Fiş ya da fotoğraf tarama';

  @override
  String get attCostBrain => 'Derin analiz ya da plan';

  @override
  String attPlan(String plan) {
    return 'Planın: $plan';
  }

  @override
  String attPlanRenews(String plan, String day) {
    return 'Planın: $plan — $day tarihinde yenilenir';
  }

  @override
  String get attFull => 'Hakların dolu';

  @override
  String get attNow => 'Hakların şimdi yenileniyor';

  @override
  String get attAm => 'ÖÖ';

  @override
  String get attPm => 'ÖS';

  @override
  String attBackToday(String many, String time) {
    return '$many hak saat $time yenilenir';
  }

  @override
  String attBackTomorrow(String many, String time) {
    return '$many hak yarın saat $time yenilenir';
  }

  @override
  String irPercent(String value) {
    return '%$value';
  }

  @override
  String get irGroupHouse => 'Ev giderleri';

  @override
  String get irGroupKids => 'Çocuk ihtiyaçları';

  @override
  String get irGroupPharmacy => 'İlaç ve eczane';

  @override
  String get irGroupActivities => 'Aile etkinlikleri';

  @override
  String irTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kez',
      one: '$count kez',
    );
    return '$_temp0';
  }

  @override
  String irStepDuplicate(String title, String times, String amount) {
    return '“$title” bir haftada $times alındı ($amount) — çıkmadan liste yaz ve haftada bir alışveriş yap.';
  }

  @override
  String irStepTransport(String share, int trips, String amount) {
    return 'Ulaşım bu ayki harcamanın $share kadarını aldı ($trips yolculuk, ortanca $amount) — işlerini aynı güne topla ve çağırmadan önce fiyat karşılaştır.';
  }

  @override
  String irStepSmall(int count, String threshold, String total) {
    return '$count küçük alışveriş (her biri en fazla $threshold) toplam $total etti — küçük şeyler için haftalık sabit bir tutar belirle.';
  }

  @override
  String irStepCaps(String amount) {
    return 'Tablodaki önerilen sınırlara uyarsan gelecek ay yaklaşık $amount tasarruf edersin.';
  }

  @override
  String get irHealthExcellent => 'Mükemmel';

  @override
  String get irHealthGood => 'İyi';

  @override
  String get irHealthAttention => 'Dikkat gerekiyor';

  @override
  String get irHealthDanger => 'Riskli';

  @override
  String get irPowerUnknown => 'Belirsiz';

  @override
  String get irPowerStrong => 'Güçlü';

  @override
  String get irPowerBalanced => 'Dengeli';

  @override
  String get irPowerWeak => 'Zayıf';

  @override
  String irWeekdayFull(String day) {
    String _temp0 = intl.Intl.selectLogic(
      day,
      {
        'd1': 'Pazartesi',
        'd2': 'Salı',
        'd3': 'Çarşamba',
        'd4': 'Perşembe',
        'd5': 'Cuma',
        'd6': 'Cumartesi',
        'd7': 'Pazar',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String irWeekdayCasual(String day) {
    String _temp0 = intl.Intl.selectLogic(
      day,
      {
        'd1': 'Pazartesi',
        'd2': 'Salı',
        'd3': 'Çarşamba',
        'd4': 'Perşembe',
        'd5': 'Cuma',
        'd6': 'Cumartesi',
        'd7': 'Pazar',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String get irDayUnknown => 'Bilinmiyor';

  @override
  String irInsightTop(String category, String amount) {
    return 'Bu ay en çok harcadığın: $category ($amount)';
  }

  @override
  String irInsightOverBudget(String category, String amount) {
    return '$category bütçesini $amount aştın';
  }

  @override
  String irInsightSubs(String monthly, String yearly) {
    return 'Etkin aboneliklerin ayda $monthly tutuyor (yılda $yearly)';
  }

  @override
  String irInsightSubsShare(int pct, String title, String amount) {
    return 'Abonelikler bütçenin %$pct kadarı — kullanmıyorsan $title ($amount) aboneliğine bak';
  }

  @override
  String irInsightStreams(int count, String amount) {
    return '$count yayın aboneliğin var — birini iptal etmek ayda $amount kazandırır';
  }

  @override
  String irInsightRunsOut(String name, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$name tahminen $days gün içinde bitecek',
      zero: '$name bitmek üzere',
    );
    return '$_temp0';
  }

  @override
  String irInsightBalanceLasts(String amount, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days gün',
    );
    return 'Şu anki hızınla ($amount/gün) bakiye $_temp0 yeter';
  }

  @override
  String irInsightDailyHigh(String avg, String safe) {
    return 'Günlük harcaman ($avg) güvenli tutarın ($safe) üzerinde — biraz kıs';
  }

  @override
  String irInsightSaved(int pct, String amount) {
    return 'Geçen ayın aynı dönemine göre %$pct daha az harcadın — $amount tasarruf ettin!';
  }

  @override
  String irInsightSpentMore(int pct) {
    return 'Harcaman geçen ayın aynı dönemine göre %$pct arttı';
  }

  @override
  String irInsightImpulse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count plansız alışveriş',
    );
    return 'Son 30 günde $_temp0 (ortalamanın iki katından fazla)';
  }

  @override
  String irExportTitle(int month, int year) {
    return 'Zad finans raporu — $month/$year';
  }

  @override
  String get irExportUnknown => 'henüz belirlenmedi';

  @override
  String irExportHealth(int score, String label) {
    return 'Finansal sağlık: $score/100 ($label)';
  }

  @override
  String irExportPower(String status, String safe) {
    return 'Harcama gücü: $status — günlük güvenli: $safe';
  }

  @override
  String get irExportNumbers => 'Rakamlar:';

  @override
  String irExportBudget(String amount) {
    return '• Bütçe: $amount';
  }

  @override
  String irExportSpent(String amount) {
    return '• Harcanan: $amount';
  }

  @override
  String irExportIncome(String amount) {
    return '• Gelir: $amount';
  }

  @override
  String irExportRemaining(String amount) {
    return '• Kalan: $amount';
  }

  @override
  String irExportSubs(String amount) {
    return '• Abonelikler: $amount/ay';
  }

  @override
  String get irExportCompare => 'Geçen ayla karşılaştırma (aynı dönem):';

  @override
  String irExportThisLast(String now, String last, String delta) {
    return '• Bu ay: $now | Geçen ay: $last ($delta)';
  }

  @override
  String get irExportByCategory => 'Kategoriye göre:';

  @override
  String irExportOf(String amount, String pct) {
    return ' / $amount ($pct)';
  }

  @override
  String get irExportTop => 'En çok ödenenler:';

  @override
  String get irExportBehavior => 'Para alışkanlıkların:';

  @override
  String irExportTopDay(String day) {
    return '• En çok harcanan gün: $day';
  }

  @override
  String irExportWeekend(String pct) {
    return '• Hafta sonu harcaması: toplamın $pct kadarı';
  }

  @override
  String irExportAvg(String amount) {
    return '• Ortalama işlem: $amount';
  }

  @override
  String irExportImpulse(int count) {
    return '• Plansız alışveriş (30 gün): $count';
  }

  @override
  String get irExportNotes => 'Zad’ın notları:';

  @override
  String get irExportSignature => '— Zad uygulamasından rapor';

  @override
  String get irReportTitle => 'Zad aylık raporu';

  @override
  String get irShareSubject => 'Zad finans raporu';

  @override
  String get irShareReportTitle => 'Zad raporunu paylaş';

  @override
  String get irShareFamily => 'Aileyle paylaş';

  @override
  String get irHealthTitle => 'Finansal sağlık';

  @override
  String get irMonthlyReport => 'Aylık rapor';

  @override
  String get irExportMonthly => 'Aylık raporu dışa aktar';

  @override
  String get irStrategic => 'Stratejik rapor';

  @override
  String get irPrepareFailed => 'Rapor şu anda hazırlanamadı';

  @override
  String get irSummaryHeading => 'Özet';

  @override
  String get irNotesHeading => 'Zad’ın notları';

  @override
  String get irAdviceHeading => 'Zad’ın önerileri';

  @override
  String get irOverviewHeading => 'Aya genel bakış';

  @override
  String get irFamilyHeading => 'Aile ve çocuk harcamaları';

  @override
  String get irHabitsHeading => 'Masraflı alışkanlıklar ve tüketim uyarıları';

  @override
  String get irSavingsHeading => 'Zad’ın tasarruf önerileri';

  @override
  String get irTableHeading => 'Kategori karşılaştırması ve gelecek ay için önerilen sınırlar';

  @override
  String get irStampCaption => 'Zad onaylı';

  @override
  String irIssuedLine(String date) {
    return '$date tarihinde hazırlandı — Zad’ın para alışkanlığı analizi';
  }

  @override
  String irPageOf(int page, String total) {
    return 'Sayfa $page / $total';
  }

  @override
  String get irKpiSpent => 'Toplam harcama';

  @override
  String get irKpiIncome => 'Gelir';

  @override
  String irLeft(String amount) {
    return '$amount kaldı';
  }

  @override
  String irDeficit(String amount) {
    return '$amount açık';
  }

  @override
  String get irKpiUsage => 'Bütçe kullanımı';

  @override
  String get irNoBudget => 'Bütçe yok';

  @override
  String get irKpiCount => 'İşlem sayısı';

  @override
  String irShareOfSpend(String share, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count işlem',
    );
    return 'Harcamanın $share kadarı · $_temp0';
  }

  @override
  String get irGroupEmpty => 'Bu ay burada kayıtlı gider yok';

  @override
  String irOtherSpend(String amount, String share) {
    return 'Bu grupların dışındaki harcama: $amount ($share)';
  }

  @override
  String irTransportLine(String amount, int trips, String share, String median) {
    String _temp0 = intl.Intl.pluralLogic(
      trips,
      locale: localeName,
      other: '$trips yolculukta',
    );
    return 'Ulaşım: $_temp0 $amount (harcamanın $share kadarı, ortanca yolculuk $median)';
  }

  @override
  String irSmallLine(int count, String threshold, String total, String share) {
    return 'Her biri en fazla $threshold olan $count işlem, toplam $total (harcamanın $share kadarı)';
  }

  @override
  String get irAllClear => 'Tekrarlanan alışveriş, pahalı yolculuk ya da biriken küçük harcama yok — böyle devam et.';

  @override
  String get irDuplicatesTitle => 'Aynı hafta tekrarlanan alışverişler';

  @override
  String irDuplicateLine(String title, String times, String amount) {
    return '“$title” — $times, toplam $amount';
  }

  @override
  String get irTransportTitle => 'Pahalı yolculuklar';

  @override
  String irTripLine(String title, String amount) {
    return 'Her zamankinden pahalı: “$title” ($amount)';
  }

  @override
  String get irSmallTitle => 'Biriken küçük alışverişler';

  @override
  String get irNoAlerts => 'Bu ay endişe verici bir alışkanlık yok';

  @override
  String irTransportOk(String amount, int trips, String share) {
    String _temp0 = intl.Intl.pluralLogic(
      trips,
      locale: localeName,
      other: '$trips yolculukta',
    );
    return 'Ulaşım normal sınırlarda: $_temp0 $amount (harcamanın $share kadarı).';
  }

  @override
  String get irProjected => 'Gelecek ay beklenen tasarruf';

  @override
  String get irProjectedNote => 'Tablodaki her sınıra uyarsan; temel giderlere (ilaç, faturalar, kira, taksit, okul) dokunmadan.';

  @override
  String get irNoLines => 'Bu ay karşılaştırmak için yeterli kalem yok.';

  @override
  String get irColItem => 'Kalem';

  @override
  String get irColThis => 'Bu ay';

  @override
  String get irColLast => 'Geçen ay';

  @override
  String get irColChange => 'Değişim';

  @override
  String get irColCap => 'Önerilen sınır';

  @override
  String get irColSaving => 'Tasarruf';

  @override
  String get irEssential => 'Temel';

  @override
  String get irNew => 'Yeni';

  @override
  String get irStable => 'Sabit';

  @override
  String get irStepsHeading => 'Gelecek ay için pratik adımlar';

  @override
  String irChangeNew(String name, String amount) {
    return '$name: bu ay yeni ($amount)';
  }

  @override
  String irChangeUp(String name, int pct, String before, String now) {
    return '$name: %$pct arttı ($before → $now)';
  }

  @override
  String irChangeDown(String name, int pct, String before, String now) {
    return '$name: %$pct azaldı ($before → $now)';
  }

  @override
  String get irBehaviorTitle => 'Harcama alışkanlıkların';

  @override
  String irPeakDay(String day, String amount, String currency) {
    return 'En çok $day günü harcıyorsun — ortalama $amount $currency';
  }

  @override
  String get irTopPlaces => 'En çok harcadığın yerler';

  @override
  String irPlaceTotal(String total, String currency, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kez',
    );
    return '$total $currency · $_temp0';
  }

  @override
  String get irWhatChanged => 'Geçen aya göre ne değişti';

  @override
  String get irDossierTitle => 'Zad’ın kapsamlı stratejik raporu';

  @override
  String irDossierIssued(String date) {
    return 'Hazırlanma tarihi: $date';
  }

  @override
  String get irDossierDailyUnknown => '• Güvenli günlük harcama: hesaplanabilmesi için bütçe ve bakiye gerekiyor.';

  @override
  String irDossierDaily(String amount) {
    return '• Önerilen güvenli günlük harcama: $amount/gün.';
  }

  @override
  String irDossierSpent(String amount) {
    return '• Bu dönemdeki toplam harcama: $amount.';
  }

  @override
  String irDossierFamily(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count üye',
    );
    return '• Ortak aile zekâsı: $_temp0 bağlı ve anlık eşitleniyor.';
  }

  @override
  String irDossierLowStock(int count) {
    return '• Kilerde azalan ürün: $count.';
  }

  @override
  String irDossierAdherence(String percent) {
    return '• Bu haftaki ilaç uyumu: $percent.';
  }

  @override
  String get irDossierNoAdherence => '• İlaç uyumu: oran için henüz yeterli doz kaydı yok.';

  @override
  String get irDossierShareHead => 'Zad raporu:';

  @override
  String irDossierShareSpent(String amount) {
    return '• Toplam harcama: $amount';
  }

  @override
  String irDossierShareAdherence(String percent) {
    return '• İlaç uyumu: $percent';
  }

  @override
  String get irDossierSection1 => '1. Nakit akışı ve gelecek ay';

  @override
  String get irDossierSection2 => '2. Ev ve aile yönetimi';

  @override
  String get irDossierShareTitle => 'Zad raporunu paylaş';

  @override
  String get irDossierShare => 'Raporu paylaş';

  @override
  String get irDossierClose => 'Raporu kapat';

  @override
  String get brToolLogTransaction => 'İşlem kaydedildi';

  @override
  String get brToolUpdateTransaction => 'İşlem düzenlendi';

  @override
  String get brToolDeleteTransaction => 'İşlem silindi';

  @override
  String get brToolSetTransactionCategory => 'İşlem kategorilendi';

  @override
  String get brToolMergeDuplicateExpense => 'Yinelenen işlem birleştirildi';

  @override
  String get brToolReconcileCashBalance => 'Nakit mutabakatı yapıldı';

  @override
  String get brToolParseNotificationPayload => 'Banka mesajı okundu';

  @override
  String get brToolSetMonthlyLimit => 'Bütçe sınırı değiştirildi';

  @override
  String get brToolConfirmCycleStart => 'Maaş dönemi onaylandı';

  @override
  String get brToolSetMarket => 'Ülke ve para birimi değiştirildi';

  @override
  String get brToolAddObligation => 'Yükümlülük eklendi';

  @override
  String get brToolConfirmObligation => 'Yükümlülük onaylandı';

  @override
  String get brToolUpdateObligation => 'Yükümlülük düzenlendi';

  @override
  String get brToolDeleteObligation => 'Yükümlülük silindi';

  @override
  String get brToolAddSubscription => 'Abonelik eklendi';

  @override
  String get brToolUpdateSubscription => 'Abonelik düzenlendi';

  @override
  String get brToolDeleteSubscription => 'Abonelik silindi';

  @override
  String get brToolAddDebt => 'Borç eklendi';

  @override
  String get brToolUpdateDebt => 'Borç düzenlendi';

  @override
  String get brToolDeleteDebt => 'Borç silindi';

  @override
  String get brToolAddInventoryItem => 'Kilere ürün eklendi';

  @override
  String get brToolUpdateInventoryQty => 'Kiler miktarı değiştirildi';

  @override
  String get brToolDeleteInventoryItem => 'Kilerden ürün silindi';

  @override
  String get brToolAddShoppingItem => 'Alışveriş listesine eklendi';

  @override
  String get brToolCompleteShoppingItem => 'Alışveriş listesinde işaretlendi';

  @override
  String get brToolDeleteShoppingItem => 'Alışveriş listesinden silindi';

  @override
  String get brToolAddPharmacyItem => 'İlaç eklendi';

  @override
  String get brToolUpdatePharmacyItem => 'İlaç düzenlendi';

  @override
  String get brToolDeletePharmacyItem => 'İlaç silindi';

  @override
  String get brToolLogPharmacyDose => 'İlaç dozu kaydedildi';

  @override
  String get brToolAddMaintenanceItem => 'Bakım için cihaz eklendi';

  @override
  String get brToolUpdateMaintenanceItem => 'Cihaz düzenlendi';

  @override
  String get brToolDeleteMaintenanceItem => 'Cihaz silindi';

  @override
  String get brToolSaveDocument => 'Belge kaydedildi';

  @override
  String get brToolDeleteDocument => 'Belge kaldırıldı';

  @override
  String get brToolAddGatheringToList => 'Davet malzemeleri listeye eklendi';

  @override
  String get brToolAddAppointment => 'Randevu eklendi';

  @override
  String get brToolUpdateAppointment => 'Randevu düzenlendi';

  @override
  String get brToolAddPlaceReminder => 'Konum hatırlatıcısı kuruldu';

  @override
  String get brToolCancelPlaceReminder => 'Konum hatırlatıcısı iptal edildi';

  @override
  String get brToolScheduleTask => 'Hatırlatıcı planlandı';

  @override
  String get brToolRemember => 'Hakkında not kaydedildi';

  @override
  String get brToolLinkMemory => 'Notlar bağlandı';

  @override
  String get brToolUpdateCustomerProfile => 'Profilin güncellendi';

  @override
  String get brToolSetLifeGoal => 'Yeni hedef';

  @override
  String get brToolSetBrokeMode => 'Tasarruf modu';

  @override
  String get brToolStartSavingsChallenge => 'Birikim mücadelesi başladı';

  @override
  String get brToolStopSavingsChallenge => 'Birikim mücadelesi durduruldu';

  @override
  String get brToolUpdateEmergencyFundBalance => 'Acil durum fonu güncellendi';

  @override
  String get brToolAllocateIncome => 'Gelir dağıtıldı';

  @override
  String get brToolSetSleepWindow => 'Uyku saatlerin';

  @override
  String get brToolLearnSkill => 'Yeni beceri öğrenildi';

  @override
  String get brToolSaveTrustedTechnician => 'Usta kaydedildi';

  @override
  String get brToolOpenSupportTicket => 'Destek talebi açıldı';

  @override
  String get brToolAnswerSameProduct => 'Ürün eşleştirildi';

  @override
  String get brToolOther => 'Zad’ın bir değişikliği';

  @override
  String get brSourceChat => 'Uygulama sohbeti';

  @override
  String get brSourceTelegram => 'Telegram';

  @override
  String get brSourceVoice => 'Sesli mesaj';

  @override
  String get brSourceConfirm => 'Senin onayınla';

  @override
  String get brSourceDaily => 'Günlük kontrol';

  @override
  String get brSourceEvent => 'Otomatik olay';

  @override
  String get brUndoNewer => 'Aynı şeyde daha yeni bir değişiklik var — önce onu geri al';

  @override
  String get brUndoAlready => 'Bu zaten geri alınmış';

  @override
  String get brUndoNever => 'Bu hiç uygulanmadı, geri alınacak bir şey yok';

  @override
  String get brUndoNot => 'Bu geri alınamaz';

  @override
  String get brUndoMissing => 'Bu öğe silinmiş ya da artık yok';

  @override
  String get brUndoNotAllowed => 'Oturumda bir sorun var — çıkıp yeniden giriş yap';

  @override
  String get brUndoOffline => 'Bağlantı yok — internet gelince dene';

  @override
  String get brUndoUnknown => 'Geri alınamadı, tekrar dene';

  @override
  String get brFieldAmount => 'Tutar';

  @override
  String get brFieldQuantity => 'Miktar';

  @override
  String get brFieldRemainingQty => 'Kalan miktar';

  @override
  String get brFieldRemaining => 'Kalan';

  @override
  String get brFieldPrice => 'Fiyat';

  @override
  String get brFieldUnit => 'Birim';

  @override
  String get brFieldCategory => 'Kategori';

  @override
  String get brFieldKind => 'Tür';

  @override
  String get brFieldStatus => 'Durum';

  @override
  String get brFieldWhen => 'Zaman';

  @override
  String get brFieldReminder => 'Hatırlatıcı';

  @override
  String get brFieldRecurrence => 'Tekrar';

  @override
  String get brFieldDosage => 'Doz';

  @override
  String get brFieldDoseTimes => 'Doz saatleri';

  @override
  String get brFieldDosesToday => 'Günlük doz';

  @override
  String get brFieldExpiry => 'Son kullanma';

  @override
  String get brFieldRenewal => 'Yenileme';

  @override
  String get brFieldDueDay => 'Vade günü';

  @override
  String get brFieldCycle => 'Dönem';

  @override
  String get brFieldActive => 'Etkin';

  @override
  String get brFieldForPerson => 'Kimin için';

  @override
  String get brFieldPlace => 'Yer';

  @override
  String get brFieldNote => 'Not';

  @override
  String get brFieldNotes => 'Notlar';

  @override
  String get brFieldExpectedCost => 'Tahmini maliyet';

  @override
  String get brFieldCurrency => 'Para birimi';

  @override
  String get brFieldCountry => 'Ülke';

  @override
  String get brFieldPayDay => 'Maaş günü';

  @override
  String get brFieldBed => 'Yatış';

  @override
  String get brFieldWake => 'Kalkış';

  @override
  String get brFieldDailyCap => 'Günlük sınır';

  @override
  String get brFieldLengthDays => 'Süre (gün)';

  @override
  String get brFieldTrade => 'Meslek';

  @override
  String get brFieldMetric => 'Ölçüt';

  @override
  String get brStatusUpcoming => 'Yaklaşan';

  @override
  String get brStatusDone => 'Tamamlandı';

  @override
  String get brStatusCancelled => 'İptal edildi';

  @override
  String get brStatusActive => 'Etkin';

  @override
  String get brStatusAbandoned => 'Durduruldu';

  @override
  String brChange(String from, String to) {
    return '$from → $to';
  }

  @override
  String get brEdited => 'Düzenlendi';

  @override
  String get brRemoved => 'Kaldırıldı';

  @override
  String get brYes => 'Evet';

  @override
  String get brNo => 'Hayır';

  @override
  String brMore(String shown, int more) {
    return '$shown • +$more daha';
  }

  @override
  String brItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count öğe',
    );
    return '$_temp0';
  }

  @override
  String get brKindPeople => 'Kişiler';

  @override
  String get brKindPerson => 'Kişi';

  @override
  String get brKindPlaces => 'Yerler';

  @override
  String get brKindPlace => 'Yer';

  @override
  String get brKindItems => 'Ürünler';

  @override
  String get brKindItem => 'Ürün';

  @override
  String get brKindOrgs => 'Kurumlar';

  @override
  String get brKindOrg => 'Kurum';

  @override
  String get brNoName => 'Adsız';

  @override
  String brNoNotesYet(String name) {
    return '$name hakkında henüz not yok.';
  }

  @override
  String brVaultFrom(String index) {
    return 'Kaynak: [[$index]].';
  }

  @override
  String get brRelLeadsTo => 'şuna yol açar:';

  @override
  String get brRelCoOccurs => 'şununla birlikte olur:';

  @override
  String get brRelExplains => 'şunu açıklar:';

  @override
  String get brRelContradicts => 'şununla çelişir:';

  @override
  String get brRelOther => 'şununla bağlantılı:';

  @override
  String get brVaultTitle => 'Zad’ın bildikleri';

  @override
  String brVaultExported(String date) {
    return '$date tarihinde Zad’dan dışa aktarılan kopya';
  }

  @override
  String get brVaultOriginal => 'Asıl kayıt uygulamada — buradaki değişiklikler Zad’a geri dönmez.';

  @override
  String get brVaultLoose => 'Bir kişi ya da şeye bağlı olmayan notlar';

  @override
  String get brVaultLinks => 'Notlar arası bağlantılar';

  @override
  String get brMapBudget => 'Bütçe';

  @override
  String get brMapObligations => 'Yükümlülükler';

  @override
  String get brMapSubscriptions => 'Abonelik ve taksitler';

  @override
  String get brMapDebts => 'Borçlar';

  @override
  String get brMapPantry => 'Kiler';

  @override
  String get brMapShopping => 'Alışveriş';

  @override
  String get brMapPharmacy => 'Eczane';

  @override
  String get brMapMaintenance => 'Bakım';

  @override
  String brPerMonth(String amount) {
    return '$amount/ay';
  }

  @override
  String brAskMore(String label) {
    return '$label hakkında daha fazla anlat';
  }

  @override
  String get brLegendSolid => 'Rakamlara dayanan bağlantı';

  @override
  String get brLegendDashed => 'Henüz hesaplanmıyor';

  @override
  String get brLegendLive => 'Zad’ın burada güncel bir tespiti var';

  @override
  String get brReserved => 'Ayrılan';

  @override
  String get brAvailable => 'Kullanılabilir';

  @override
  String get brNoItemsHere => 'Burada henüz bir şey yok';

  @override
  String get brOpenScreen => 'Ekranı aç';

  @override
  String get brVaultSubject => 'Zad ağı — Obsidian';

  @override
  String get brVaultShare => 'Zad ağını dışa aktar';

  @override
  String get brExportObsidian => 'Obsidian’a aktar';

  @override
  String get brExportFailed => 'Dosyalar hazırlanamadı. Tekrar dene.';

  @override
  String get brGraphEmptyTitle => 'Henüz ağ yok';

  @override
  String get brGraphEmptyBody => 'Zad’a kişilerinden, yerlerinden ve eşyalarından bahsettikçe burada görünüp birbirine bağlanırlar.';

  @override
  String get brGraphFailed => 'Ağ yüklenemedi';

  @override
  String get brCheckNet => 'Bağlantını kontrol edip tekrar dene.';

  @override
  String brGraphSemantics(int count) {
    return '$count öğeli ağ — aşağıdaki listede aynıları var';
  }

  @override
  String get brProfileTitle => 'Zad seni nasıl tanıyor';

  @override
  String get brProfileName => 'Sana nasıl hitap edeyim?';

  @override
  String get brProfileRole => 'Evdeki rolün';

  @override
  String get brProfileAge => 'Yaş';

  @override
  String get brProfileJob => 'İşin';

  @override
  String get brProfilePayDay => 'Ayın kaçında maaş alıyorsun?';

  @override
  String get brProfilePayEvery => 'Ne sıklıkla maaş alıyorsun';

  @override
  String get brProfileHousehold => 'Evdeki kişi sayısı';

  @override
  String get brProfileKids => 'Çocuk sayısı';

  @override
  String get brProfileCity => 'Şehir';

  @override
  String get brProfileDialect => 'Lehçe';

  @override
  String get brProfileVoice => 'Zad’ın sesi';

  @override
  String get brStaffPantry => 'Kiler sorumlusu';

  @override
  String get brStaffNurse => 'Hemşire';

  @override
  String get brStaffAccountant => 'Muhasebeci';

  @override
  String get brStaffSecretary => 'Aile sekreteri';

  @override
  String get brStaffHome => 'Ev sorumlusu';

  @override
  String get brStaffResearcher => 'Araştırmacı';

  @override
  String get brStaffCoach => 'Kurulum koçu';

  @override
  String get brStaffIntro => 'Ekip her sabah evini kontrol eder — kiler, eczane, para, aile ve ayarlar — ve dikkat isteyenleri Zad’a bildirir.';

  @override
  String get brStaffEmptyTitle => 'Ekip bildirmeye değer bir şey bulmadı';

  @override
  String get brStaffEmptyBody => 'Sıradaki tur sabah — bir şey bulurlarsa burada görünür.';

  @override
  String get brStaffFailed => 'Ekibin notları yüklenemedi';

  @override
  String get brPullRetry => 'Tekrar denemek için aşağı çek.';

  @override
  String brUndoAsk(String action) {
    return '“$action” geri alınsın mı?';
  }

  @override
  String get brUndoBody => 'Zad bunu değişiklikten önceki haline döndürecek. Bu geri alma sonradan iptal edilemez.';

  @override
  String brUndoDone(String action) {
    return '“$action” geri alındı';
  }

  @override
  String get brLogFailed => 'Kayıt yüklenemedi';

  @override
  String get brLogEmpty => 'Henüz değişiklik yok';

  @override
  String get brLogEmptyBody => 'Zad’ın senin için kaydettiği ya da değiştirdiği her şey burada görünür.';

  @override
  String get brApplied => 'Uygulandı';

  @override
  String get brReverted => 'Geri alındı';

  @override
  String get brRejected => 'Reddedildi';

  @override
  String get brWhyTitle => 'Son değişiklikler';

  @override
  String get brWhyLine => 'Zad’ın verilerindeki otomatik değişiklikleri — ne, ne zaman';

  @override
  String get brWhyEmpty => 'Henüz kayıtlı otomatik değişiklik yok';

  @override
  String get brAgoNow => 'Şimdi';

  @override
  String brAgoMin(int count) {
    return '$count dk önce';
  }

  @override
  String brAgoHour(int count) {
    return '$count sa önce';
  }

  @override
  String brAgoDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gün önce',
    );
    return '$_temp0';
  }

  @override
  String get brPvFemale => 'Kadın';

  @override
  String get brPvMale => 'Erkek';

  @override
  String get brPvVoiceBoy => 'Erkek sesi';

  @override
  String get brPvVoiceGirl => 'Kız sesi';

  @override
  String get brPvFather => 'Baba';

  @override
  String get brPvMother => 'Anne';

  @override
  String get brPvHusband => 'Koca';

  @override
  String get brPvWife => 'Eş (kadın)';

  @override
  String get brPvSon => 'Oğul';

  @override
  String get brPvDaughter => 'Kız çocuk';

  @override
  String get brPvSingle => 'Yalnız yaşıyorum';

  @override
  String get brPvStudent => 'Öğrenci';

  @override
  String get brPvGrandparent => 'Büyükanne/büyükbaba';

  @override
  String get brPvRoleOther => 'Diğer';

  @override
  String get brPvAgeUnder18 => '18 altı';

  @override
  String get brPvAge18 => '18–24';

  @override
  String get brPvAge25 => '25–34';

  @override
  String get brPvAge35 => '35–44';

  @override
  String get brPvAge45 => '45–54';

  @override
  String get brPvAge55 => '55 ve üzeri';

  @override
  String get brPvWeekly => 'Haftalık';

  @override
  String get brPvBiweekly => 'İki haftada bir';

  @override
  String get brPvDaily => 'Günlük';

  @override
  String get brPvIrregular => 'Düzensiz';

  @override
  String get brPvMonthly => 'Aylık';

  @override
  String get brPvChildren => 'Çocuklarım';

  @override
  String get brPvParents => 'Annem ya da babam';

  @override
  String get brPvSpouse => 'Eşim';

  @override
  String get brPvSiblings => 'Kardeşlerim';

  @override
  String get brPvGrandparents => 'Büyükannem ya da büyükbabam';

  @override
  String get brPvDialectSA => 'Suudi';

  @override
  String get brPvDialectGulf => 'Körfez';

  @override
  String get brPvDialectLevant => 'Levanten';

  @override
  String get brPvDialectIQ => 'Irak';

  @override
  String get brPvDialectMA => 'Fas';

  @override
  String get brPvDialectTN => 'Tunus';

  @override
  String get brPvDialectDZ => 'Cezayir';

  @override
  String get brPvDialectLY => 'Libya';

  @override
  String get brPvDialectSD => 'Sudan';

  @override
  String get brPvDialectYE => 'Yemen';

  @override
  String get brPvDialectEG => 'Mısır';

  @override
  String get kidsSaveFailed => 'Şu an kaydedilemedi. Tekrar dene.';

  @override
  String get kidsLoadingFamily => 'Aile bilgileri yükleniyor...';

  @override
  String kidsGreeting(String name) {
    return 'Merhaba, $name!';
  }

  @override
  String get kidsNiceDay => 'Güzel bir gün, daha güzel bir bütçe';

  @override
  String get kidsChoresTitle => 'Görevlerim';

  @override
  String get kidsNoChoresToday => 'Şu an görev yok. Günün tadını çıkar!';

  @override
  String get kidsFamilyMessagesTitle => 'Son aile mesajları';

  @override
  String get kidsOpenChat => 'Sohbeti aç';

  @override
  String get kidsNoMessagesYet => 'Henüz mesaj yok';

  @override
  String get kidsFirstMessageHint => 'Aile sohbetindeki ilk mesaj burada görünecek.';

  @override
  String get kidsAvailableAllowance => 'Kullanılabilir harçlığın';

  @override
  String kidsSavingsGoal(String amount) {
    return 'Birikim hedefi: $amount';
  }

  @override
  String kidsSpentOfLimit(String spent, String limit) {
    return 'Bugün harcanan: $spent / $limit';
  }

  @override
  String get kidsAskMoreAllowance => 'Daha fazla harçlığa mı ihtiyacın var?';

  @override
  String get kidsBadgeThreeChores => '3 görev';

  @override
  String get kidsBadgeFullWeek => 'Tam bir hafta';

  @override
  String get kidsBadgeHalfGoal => 'Hedefin yarısı';

  @override
  String get kidsTasbihaGarden => 'Tesbih bahçesi';

  @override
  String kidsTreeScore(int score) {
    return 'Ağacın: $score tesbih';
  }

  @override
  String get kidsPlantTree => 'Ağacını dik!';

  @override
  String get kidsEnterAmount => 'Tutarı yaz';

  @override
  String get kidsEnterWhatYouWant => 'Ne almak istediğini yaz';

  @override
  String get kidsRequestMoney => 'Para iste';

  @override
  String get kidsAllowanceChoice => 'Harçlık';

  @override
  String get kidsBuyThing => 'Bir şey almak istiyorum';

  @override
  String get kidsAllowanceHint => 'Onaylanırsa tutar bakiyene eklenir.';

  @override
  String get kidsPurchaseHint => 'Onaylanırsa tutar bakiyenden düşülür.';

  @override
  String get kidsWhyLabel => 'Neden? (isteğe bağlı)';

  @override
  String get kidsWhatToBuyLabel => 'Ne almak istiyorsun?';

  @override
  String kidsAmountLabel(String currency) {
    return 'Tutar ($currency)';
  }

  @override
  String get kidsWriteYourName => 'Adını yaz';

  @override
  String get kidsChangePhotoAndName => 'Fotoğrafını ve adını değiştir';

  @override
  String get kidsYourName => 'Adın';

  @override
  String get kidsPinMinDigits => 'En az 4 rakam gir';

  @override
  String get kidsPinWrong => 'PIN yanlış, tekrar dene';

  @override
  String get kidsPinMismatch => 'İki PIN eşleşmiyor, baştan başla';

  @override
  String get kidsExitNeedsParent => 'Çocuk modundan çıkmak için bir ebeveynin PIN\'i gerekir. Annene ya da babana açmasını iste.';

  @override
  String get kidsPinVerifyTitle => 'Çocuk modu PIN\'i';

  @override
  String get kidsPinSetupTitle => 'Çocuk modundan çıkmak için bir PIN belirle';

  @override
  String get kidsPinConfirmTitle => 'PIN\'i onayla';

  @override
  String get kidsPinNeededEachTime => 'Bu cihazda çocuk modundan çıkmak istediğin her seferde buna ihtiyacın olacak';

  @override
  String get kidsWaitAndRetry => 'Bir saniye bekleyip tekrar dene';

  @override
  String get settingsLimitUnset => 'Henüz belirlenmedi';

  @override
  String get settingsMonthlyLimitTitle => 'Aylık limit';

  @override
  String get settingsSalaryDayTitle => 'Maaş günü';

  @override
  String get settingsUiSoundsTitle => 'Arayüz sesleri';

  @override
  String get settingsUiSoundsSubtitle => 'Bir harcama kaydettiğinde, fiş taradığında veya bir hedefe ulaştığında kısa bir ses';

  @override
  String get settingsPendingOne => 'Telefonunda kaydedilmiş, henüz gönderilmemiş bir değişiklik var. Çevrimiçi olunca kendiliğinden gidecek.';

  @override
  String settingsPendingMany(int count) {
    return 'Telefonunda kaydedilmiş, henüz gönderilmemiş $count değişiklik var. Çevrimiçi olunca kendiliğinden gidecek.';
  }

  @override
  String get settingsNotificationsTitle => 'Bildirimleri okumaya izin ver';

  @override
  String get settingsCheckAgain => 'Tekrar kontrol et';

  @override
  String get settingsBankNotGranted => 'İzin verilmedi — Zad banka mesajlarını göremiyor';

  @override
  String get settingsBankStalled => 'Yeniden açılması gerekiyor — iki gündür bildirim gelmedi';

  @override
  String get settingsBankFlowing => 'Çalışıyor, mesajlar geliyor';

  @override
  String get settingsBankReassure => 'Zad bildirimi yalnızca harcamayı kaydetmek için okur — mesaj göndermez ve hiçbir şey yazmaz.';

  @override
  String get settingsOpenSystemSettings => 'Sistem ayarlarını aç';

  @override
  String get settingsEnableStepByStep => 'Adım adım etkinleştir';

  @override
  String get settingsSalaryDayPrompt => 'Maaşın ne zaman yatıyor?';

  @override
  String get settingsCycleExplainer => 'Zad, dönemi bu günden başlayıp bir sonraki ayın bir önceki gününe kadar sayar — takvim ayının ilk gününden değil.';

  @override
  String get settingsFromMonthStart => 'Ayın 1\'inden';

  @override
  String get settingsCalendarUnset => 'Ayın 1\'inden (henüz belirlenmedi)';

  @override
  String settingsDayN(int day) {
    return '$day. gün';
  }

  @override
  String settingsDayOfMonth(int day) {
    return 'Her ayın $day. günü';
  }

  @override
  String get settingsShortMonthNote => 'Kısa aylarda son gün baz alınır';

  @override
  String get limitEditBalanceLine => 'Mevcut bakiyeni yaz, Zad ona göre çalışır: her gelir artırır, her gider azaltır.';

  @override
  String get limitFinalWord => 'Bu sayı senin son sözün. Zad yanlış hesapladıysa buradan düzelt, ona göre devam etsin.';

  @override
  String get limitSavedLocally => 'Hemen telefonuna kaydedilir ve çevrimiçi olunca gönderilir.';

  @override
  String get limitSavedNotSynced => 'Telefonuna kaydedildi ama henüz sunucuya ulaşmadı. Tekrar deneyeceğiz.';

  @override
  String get limitStartLogging => 'İlk harcamanı kaydederek başla: faturanın fotoğrafını çek ya da Zad\'a sor';

  @override
  String get limitEditCategory => 'Kategoriyi düzenle';

  @override
  String limitRemainingCommitted(String balance, String currency, String committed) {
    return 'Kalan $balance $currency · ayrılan $committed $currency';
  }

  @override
  String limitAvailable(String amount, String currency) {
    return 'Kullanılabilir: $amount $currency';
  }

  @override
  String get balNoBudget => 'Bütçeni henüz belirlemedin';

  @override
  String balAvailableDays(String amount, String currency, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$amount $currency kullanılabilir, $n gün kaldı',
    );
    return '$_temp0';
  }

  @override
  String get balSpentPeriod => 'Bu dönem harcanan';

  @override
  String get balAskBudget => 'Aylık bütçeni söyle, sana her gün ne kadarın olduğunu söyleyeyim.';

  @override
  String get balThisMonth => 'Bu ay kullanılabilir';

  @override
  String get balThisCycle => 'Bu maaş döneminde kullanılabilir';

  @override
  String balSpent(String amount, String currency) {
    return 'Harcanan $amount $currency';
  }

  @override
  String balReserved(String amount, String currency) {
    return 'Ayrılan $amount $currency';
  }

  @override
  String get balQuick => 'Hızlı gider';

  @override
  String get balEditBudget => 'Bütçeyi düzenle';

  @override
  String balOnPace(int n) {
    return 'Bütçeye uygun gidiyor, dönemin %$n kadarı geçti';
  }

  @override
  String get balAhead => 'Harcama günlerden hızlı';

  @override
  String get priceSent => 'Fiyat kaydedildi. Katkın için teşekkürler!';

  @override
  String get priceTitle => 'Fiyatı bildir';

  @override
  String get priceIntro => 'Güncel piyasa fiyatlarına katkıda bulun. Ailelerin verisi tahminleri iyileştirir.';

  @override
  String get priceItem => 'Ürün adı';

  @override
  String get priceItemHint => 'Örneğin: ekmek, süt, yumurta';

  @override
  String get priceErrItem => 'Ürün adını yaz';

  @override
  String get priceErrLong => 'Ad çok uzun';

  @override
  String get priceCategory => 'Kategori';

  @override
  String priceCat(String cat) {
    String _temp0 = intl.Intl.selectLogic(
      cat,
      {
        'bread': 'Ekmek ve unlu mamul',
        'milk': 'Süt ve süt ürünleri',
        'eggs': 'Yumurta',
        'oil': 'Yağ',
        'vegetables': 'Sebze',
        'fruits': 'Meyve',
        'other': 'Genel',
      },
    );
    return '$_temp0';
  }

  @override
  String get pricePrice => 'Fiyat';

  @override
  String get pricePriceHint => 'Örneğin: 15.50';

  @override
  String get priceErrNone => 'Fiyatı yaz';

  @override
  String get priceErrHigh => 'Bu sayı çok yüksek';

  @override
  String get priceArea => 'Bölge';

  @override
  String get priceStore => 'Mağaza adı (isteğe bağlı)';

  @override
  String get priceSend => 'Fiyatı gönder';

  @override
  String get compNone => 'Yok';

  @override
  String get compAccBow => 'Fiyonk';

  @override
  String get compAccGlasses => 'Gözlük';

  @override
  String get compAccFlower => 'Çiçek';

  @override
  String get compItemSunglasses => 'Güneş gözlüğü';

  @override
  String get compItemWinterHat => 'Kış şapkası';

  @override
  String get compItemChefHat => 'Aşçı şapkası';

  @override
  String get compItemShemagh => 'Şemağ';

  @override
  String get compItemGradCap => 'Mezuniyet kepi';

  @override
  String get compItemMorning => 'Sabah';

  @override
  String get compItemNight => 'Gece';

  @override
  String get compItemGarden => 'Bahçe';

  @override
  String get compItemKitchen => 'Mutfak';

  @override
  String get compItemStars => 'Yıldızlı gökyüzü';

  @override
  String get compItemShilla => 'Arkadaşlar';

  @override
  String compOpenLevel(int n) {
    return '$n. seviyede açılır';
  }

  @override
  String compOpenInvite(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n arkadaşın kaydolunca açılır',
    );
    return '$_temp0';
  }

  @override
  String get compOpenPlus => 'Plus planıyla hediye';

  @override
  String get compOpenRamadan => 'Yalnızca Ramazan\'da';

  @override
  String get compOpenEid => 'Yalnızca bayramda';

  @override
  String get compLineZado => 'Merhaba! Ben Zado, evle ilgili her şeyde yanındayım.';

  @override
  String get compLineBasbous => 'Bugün tasarruf ettik mi? O zaman bir dilim revaniyi hak ettik.';

  @override
  String get compLineFella => 'Her şey yerli yerinde kayıtlıyken ev yasemin kokar.';

  @override
  String get compLineFelfool => 'Hadi şampiyon! Haftanın görevi: 100 biriktir ve kazan.';

  @override
  String get compLineMishmish => 'Buzdolabı dolu, ev sıcak mı? O zaman mutluyum.';

  @override
  String get compLineToota => 'Gel, bu ayın planını birlikte çizelim.';

  @override
  String get compLineFanoos => 'Hayırlı Ramazanlar! Sahur listeni hazırladım.';

  @override
  String get compLineMaamoul => 'Bayramın mübarek olsun! Bayram harçlığı kaydedildi mi?';

  @override
  String compInviteText(String code) {
    return 'Zad\'ı dene — evinin parasını düzenler, seninle büyüyen bir yol arkadaşın olur.\n\nKaydolurken arkadaşının kodunu yaz: $code\nİlk harcamanı kaydedince 100 tohum hediye alırsın.';
  }

  @override
  String petDreamTalked(String what) {
    return 'Rüyamda “$what” bana dünü anlattı… ona ihtiyacın olduğunu anladım';
  }

  @override
  String petDreamMarket(String what) {
    return 'Rüyamda büyük bir çarşıdaydım, her dükkânın adı “$what” idi. Dün onun günüydü';
  }

  @override
  String petDreamChase(String what) {
    return 'Rüyamda “$what” beni kovalıyordu';
  }

  @override
  String petDreamPlay(String what) {
    return 'Rüyamda “$what” ile oynuyordum. Dünün en büyüğü oydu';
  }

  @override
  String petWeekDoneGrown(int n) {
    return 'Bu hafta 7 günün $n günü… bu ev yolunu biliyor';
  }

  @override
  String petWeekDoneYoung(int n) {
    return 'Bu hafta $n gün! Sevinçten büyüdüm';
  }

  @override
  String petWeekSomeGrown(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Bu hafta $n gün kaydettik. Adım adım varıyoruz',
    );
    return '$_temp0';
  }

  @override
  String petWeekSomeYoung(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Birlikte $n gün kaydettik! Devam mı?',
    );
    return '$_temp0';
  }

  @override
  String get petWeekNewGrown => 'Yeni hafta, temiz sayfa. İstediğinde buradayım';

  @override
  String get petWeekNewYoung => 'Yeni hafta! “Gider kaydet” oyununu oynayalım mı?';

  @override
  String camSumAdded(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n yeni ürün',
    );
    return '$_temp0';
  }

  @override
  String camSumTopped(int n) {
    return '$n miktar güncellendi';
  }

  @override
  String camSumTicked(int n) {
    return '$n ürün listeden çıktı';
  }

  @override
  String get camSumNone => 'değişiklik yok';

  @override
  String get camSumOffline => 'ürünler internet gelince kilere girecek';

  @override
  String get camReceiptName => 'Fiş';

  @override
  String get camPharmacyName => 'Eczane';

  @override
  String get apptDoneOnce => 'Bu seferki kaydedildi; randevu tekrarlanmaya devam ediyor.';

  @override
  String apptForWho(String name) {
    return '$name için';
  }

  @override
  String get apptCancelOne => 'Randevuyu iptal et';

  @override
  String get apptNewTitle => 'Yeni randevu';

  @override
  String get apptLoadFailedTitle => 'Randevuların şu an yüklenemedi';

  @override
  String get apptLoadFailedBody => 'Bağlantını kontrol edip tekrar dene.';

  @override
  String get apptEmptyTitle => 'Yaklaşan randevu yok';

  @override
  String get apptEmptyBody => 'Bir randevu ya da iş ekle veya Zad’a sesli söyle; öncesinde sana hatırlatır.';

  @override
  String get apptZadReminders => 'Zad hatırlatmaları';

  @override
  String get apptSayTitle => 'Zad’a söyle, kaydedip hatırlatsın';

  @override
  String get apptSayExample => '“Yarın 5’te bankaya gitmeyi hatırlat” de; öncesinde sesli hatırlatır.';

  @override
  String get apptMyPlaces => 'Mekanlarım: bir yere varınca hatırlatmalar ve gezilerin';

  @override
  String get apptMoneyDues => 'Ödemelerin (kira, taksit, faturalar)';

  @override
  String get apptDoneTooltip => 'Tamam';

  @override
  String apptPastCount(int count) {
    return 'Geçmiş ($count)';
  }

  @override
  String get apptTitleField => 'Randevu';

  @override
  String get apptPlaceField => 'Yer (isteğe bağlı)';

  @override
  String get apptForField => 'Kimin için? (senin içinse boş bırak)';

  @override
  String get apptForHint => 'Anne, baba, Yusuf…';

  @override
  String get apptRemindBefore => 'Öncesinde hatırlat';

  @override
  String get apptRemindOnTime => 'Tam vaktinde';

  @override
  String apptRemindMinutes(int minutes) {
    return '$minutes dk';
  }

  @override
  String get apptTimePassed => 'Bu saat geçti. İleri bir saat seç.';

  @override
  String get apptErrorInvalid => 'Bir değer kabul edilmedi (başlık 2-160 karakter). Kontrol edip tekrar dene.';

  @override
  String get apptErrorSession => 'Oturum sona erdi. Çıkıp tekrar giriş yap, sonra randevuyu ekle.';

  @override
  String get apptErrorGeneric => 'Randevu kaydedilmedi. Tekrar dene.';

  @override
  String get apptErrorOffline => 'Bağlantı yok, randevu kaydedilmedi. Kontrol edip tekrar dene.';

  @override
  String get apptGroupToday => 'Bugün';

  @override
  String get apptGroupTomorrow => 'Yarın';

  @override
  String get apptGroupWeek => 'Bu hafta';

  @override
  String get apptGroupLater => 'Daha sonra';

  @override
  String get apptGroupPast => 'Geçmiş';

  @override
  String get apptKindWork => 'İş';

  @override
  String get apptKindErrand => 'Ayak işi';

  @override
  String get apptKindMedical => 'Doktor ve sağlık';

  @override
  String get apptKindFamily => 'Aile';

  @override
  String get apptKindPersonal => 'Kişisel';

  @override
  String get apptKindOther => 'Diğer';

  @override
  String get apptRepeatHourly => 'Her saat';

  @override
  String get apptRepeatDaily => 'Her gün';

  @override
  String get apptRepeatWeekly => 'Her hafta';

  @override
  String get apptRepeatMonthly => 'Her ay';

  @override
  String get apptRepeatOnce => 'Bir kez';

  @override
  String apptClashTwo(String first, String second) {
    return '$first ve $second';
  }

  @override
  String apptClashWarning(String names) {
    return 'Aynı saatlerde $names var. Yine de kaydedebilir ya da saati değiştirebilirsin.';
  }

  @override
  String get remDoseTitle => 'İlaç saati';

  @override
  String get remDoseSpeech => 'İlaç vaktin geldi. Geçmiş olsun.';

  @override
  String remDoseSpeechNamed(String medicine) {
    return '$medicine saati';
  }

  @override
  String remDoseBody(String medicine) {
    return '$medicine dozunun zamanı';
  }

  @override
  String get remDoseTaken => 'Aldım';

  @override
  String get remDoseSnooze => 'Ertele';

  @override
  String get remChannelTasbih => 'Zad: tesbih hatırlatması';

  @override
  String get remChannelPet => 'Zad yoldaşı';

  @override
  String get remChannelSeason => 'Zad: yaklaşan özel günler';

  @override
  String get remChannelDocument => 'Zad: süresi dolacak belgeler';

  @override
  String remPetThirsty(String name) {
    return '$name susadı';
  }

  @override
  String remPetHungry(String name) {
    return '$name acıktı';
  }

  @override
  String get remPetThirstyBody => 'Bir bardak suyla yine oynar. Gel su ver.';

  @override
  String get remPetHungryBody => 'Onu beslemeni bekliyor. Seni özledi.';

  @override
  String remPetCall1(String name) {
    return '$name hâlâ seni bekliyor';
  }

  @override
  String get remPetCall1Body => 'Sabahtan beri karnı gurulduyor. Tek bir lokma?';

  @override
  String remPetCall2(String name) {
    return '$name seni soruyor';
  }

  @override
  String get remPetCall2Body => 'Boş kabın yanında oturuyor. Gel besle.';

  @override
  String remPetCall3(String name) {
    return '$name üzgün';
  }

  @override
  String get remPetCall3Body => 'Bir gündür yemek yemedi. Bitkin, seni bekliyor.';

  @override
  String remPetCall4(String name) {
    return '$name seni çok özledi';
  }

  @override
  String get remPetCall4Body => 'Sensiz oynamıyor. Bir dakika onu mutlu eder.';

  @override
  String remPetCall5(String name) {
    return '$name açlıktan halsiz';
  }

  @override
  String get remPetCall5Body => 'İki gündür ne yemek ne su. Hâlâ bekliyor.';

  @override
  String remPetCall6(String name) {
    return '$name yapayalnız';
  }

  @override
  String get remPetCall6Body => 'Her gün kapıya bakıyor. Gel içini rahatlat.';

  @override
  String remNap1(String name) {
    return '$name seni beklerken uyudu';
  }

  @override
  String get remNap1Body => 'İki gündür yoksun. Gel uyandır; dönüş hediyesi tohumların hazır.';

  @override
  String remNap2(String name) {
    return '$name hâlâ uyuyor';
  }

  @override
  String get remNap2Body => 'Tek bir harcama kaydet, mutlu uyansın; serin yeniden başlasın.';

  @override
  String get remTasbihTitle => 'Tesbih vakti';

  @override
  String get remTasbihBody => 'Ağacın seni bekliyor. Biraz tesbih çek, büyüsün.';

  @override
  String get remSeasonRamadan => 'Ramazan';

  @override
  String get remSeasonFitr => 'Ramazan Bayramı';

  @override
  String get remSeasonAdha => 'Kurban Bayramı';

  @override
  String get remSeasonSchool => 'Okula dönüş';

  @override
  String remSeasonTitle(String name) {
    return '$name yaklaşıyor';
  }

  @override
  String remSeasonBody(String name) {
    return '$name masraflarına hazırlan. Şimdiden biriktir.';
  }

  @override
  String remDocOwned(String title, String holder) {
    return '$holder: $title';
  }

  @override
  String remDocToday(String document) {
    return '$document bugün sona eriyor';
  }

  @override
  String remDocInDays(String document, int days) {
    return '$document $days gün sonra sona eriyor';
  }

  @override
  String get remDocPassportBody => 'Birçok ülke pasaportta 6 ay geçerlilik ister. Seyahat varsa erken yenile.';

  @override
  String remDocBody(String date) {
    return 'Son gün $date. Yenilemeye erken başla.';
  }

  @override
  String get achFirstStepName => 'İlk adım';

  @override
  String get achFirstStepDesc => 'İlk fiyatını ekle';

  @override
  String get achRisingStarName => 'Yükselen yıldız';

  @override
  String get achRisingStarDesc => '10 fiyat ekle';

  @override
  String get achMarketAnalystName => 'Piyasa analisti';

  @override
  String get achMarketAnalystDesc => '50 fiyat ekle';

  @override
  String get achExpertReporterName => 'Uzman muhabir';

  @override
  String get achExpertReporterDesc => '100 fiyat ekle';

  @override
  String get achOnFireName => 'Aralıksız bir hafta';

  @override
  String get achOnFireDesc => '7 gün üst üste katkı yap';

  @override
  String get achConsistencyName => 'Sabır ve azim';

  @override
  String get achConsistencyDesc => 'Toplam 500 puana ulaş';

  @override
  String get achFirstTransactionName => 'İlk işlem';

  @override
  String get achFirstTransactionDesc => 'İlk işlemini kaydet';

  @override
  String get achFirstReceiptName => 'İlk fiş';

  @override
  String get achFirstReceiptDesc => 'İlk fişinin fotoğrafını çek';

  @override
  String get achStreak7Name => '7 günlük seri';

  @override
  String get achStreak7Desc => 'Serini 7 gün koru';

  @override
  String get achTasbihTreeName => 'Tesbih ağacı';

  @override
  String get achTasbihTreeDesc => '99 dokunuşluk ilk tesbih ağacını tamamla';

  @override
  String get achSaved1000Name => 'Bin birikti';

  @override
  String get achSaved1000Desc => 'Bir hedefte 1000 biriktir';

  @override
  String get achZadoRun300Name => 'Zado\'nun Zıplaması';

  @override
  String get achZadoRun300Desc => 'Zado\'nun Zıplaması\'nda 300 puan topla';

  @override
  String achProgressContributions(Object done, Object total) {
    return 'Katkılar: $done/$total';
  }

  @override
  String achProgressStreak(Object done, Object total) {
    return 'Üst üste gün: $done/$total';
  }

  @override
  String achProgressPoints(Object done, Object total) {
    return 'Puan: $done/$total';
  }

  @override
  String get supWelcome => 'Merhaba! Zad uygulamasının kullanımıyla ilgili soruları yanıtlıyorum: bir özelliği anlamana ya da teknik bir sorunu çözmene yardım edebilirim. Sorun kişisel verilerinle ilgiliyse (harcamaların, bakiyen, aboneliklerin) \"Zad\'ın beyni\" sohbetine sor; gerçek hesabını yalnızca o görür.';

  @override
  String get supFallback => 'Şu anda yanıt veremiyorum. Biraz sonra tekrar dene. Sorun sürerse bu ekrandaki hata kaydını açıp bize gönder; düzeltmek için gereken bilgiler orada.';

  @override
  String get supContactTeam => 'Destek ekibine yaz';

  @override
  String get supFormIntro => 'Sorunu ya da şikâyetini yaz. Doğrudan destek ekibine ulaşır ve e-postana yanıt verirler.';

  @override
  String get supSubject => 'Konu';

  @override
  String get supSubjectHint => 'Örnek: eczane sayfası boş';

  @override
  String get supDetails => 'Ayrıntılar';

  @override
  String get supAttachLog => 'Hata kaydını ekle (daha hızlı çözmemize yardım eder)';

  @override
  String get supTicketSent => 'Mesajın destek ekibine ulaştı. En kısa sürede e-postana yanıt verecekler.';

  @override
  String get supMailOpened => 'E-postanı açtık: gönder\'e bas, destek ekibine ulaşsın';

  @override
  String supMailUs(Object email) {
    return 'Bize $email adresinden yaz';
  }

  @override
  String get supCrashLog => 'Hata kaydı';

  @override
  String get supShareLogSubject => 'Kaydı paylaş';

  @override
  String get supClearLog => 'Temizle';

  @override
  String get supScreenTitle => 'Uygulama yardımı';

  @override
  String get supScreenEyebrow => 'Genel sorular: hesabına erişimi yok';

  @override
  String get supInputHint => 'Mesajını buraya yaz...';

  @override
  String get supPersonBarText => 'Şikâyetin ya da sorunun mu var? Destek ekibine yaz';

  @override
  String get supTyping => 'Yazıyor...';

  @override
  String get tgNoApp => 'Bu cihazda Telegram uygulaması ya da tarayıcı yok';

  @override
  String get tgLinkTitle => 'Telegram\'ı bağla';

  @override
  String get tgLinkSubtitle => 'Bakiyeni ve işlemlerini Zad botundan gör';

  @override
  String get tgAlreadyLinked => 'Hesabın zaten Telegram\'a bağlı';

  @override
  String get tgUnlink => 'Bağlantıyı kaldır';

  @override
  String get tgCodeFailed => 'Kod oluşturulamadı. Tekrar dene';

  @override
  String get tgNewCode => 'Yeni kod';

  @override
  String get tgCodeCopied => 'Kod kopyalandı';

  @override
  String get tgOpenBot => 'Botu aç, otomatik bağla';

  @override
  String tgManualStart(Object command) {
    return 'Düğme çalışmadı mı? Bota şunu gönder: $command';
  }

  @override
  String get tgCodeValid => 'Kod yalnızca 10 dakika geçerli. Kopyalamak için dokun';

  @override
  String get tgLinked => 'Telegram\'a bağlı';

  @override
  String get tgBenefitVoice => 'Önemli şeyler için Zad\'ın sesiyle sesli uyarı gönderir: kaçırılan ilaç, yaklaşan randevu, tehlikedeki bütçe';

  @override
  String get tgBenefitBank => 'Her banka hareketini bakiyene işlenmeden önce seninle doğrular';

  @override
  String get tgBenefitShortages => 'Eksikleri ve yaklaşan faturaları hatırlatır';

  @override
  String get tgBenefitSummary => 'Ev özetini ve harcama tahminini gönderir';

  @override
  String get tgBenefitOneMessage => 'Harcamanı tek mesajla kaydet';

  @override
  String get tgPromptTitle => 'Zad seninle Telegram\'da konuşsun';

  @override
  String get tgPromptBody => 'Zad\'ın bir Telegram botu var; uyarılar ve takip oradan gelir. Telegram yoksa indir ve bir kez bağla: uygulama kapalıyken bile Zad önemli olanı sana ulaştırır.';

  @override
  String get tgWithoutLink => 'Bağlamazsan raporlar ve sesli uyarılar uygulama dışında sana ulaşmaz; Zad deneyimi eksik kalır.';

  @override
  String get tgBannerTitle => 'Telegram botunu bağla (tam deneyim için gerekli)';

  @override
  String get tgBannerBody => 'Zad uyarıları ve takibi bir Telegram botundan gönderir. Almak için Telegram\'ı indirip hesabını bağla.';

  @override
  String get tgStartBot => 'Botu şimdi başlat';

  @override
  String get tgCardBody => 'Harcama kaydet, Zad\'a sor, uyarıları al. Hesabını bağla';

  @override
  String get plcPharmacy => 'Eczane';

  @override
  String get plcSupermarket => 'Süpermarket';

  @override
  String get plcMall => 'AVM';

  @override
  String get plcAnyShop => 'Herhangi bir dükkân';

  @override
  String get plcSessionExpired => 'Oturumun süresi doldu. Çıkış yapıp tekrar gir, sonra hatırlatmayı kaydet.';

  @override
  String get plcSaveOffline => 'İnternet yok, hatırlatma kaydedilmedi. Bağlantını kontrol edip tekrar dene.';

  @override
  String get plcSaveFailed => 'Hatırlatma kaydedilemedi. Tekrar dene.';

  @override
  String get plcStillLearning => 'Hâlâ öğreniyorum. Birkaç çıkıştan sonra sık gittiğin dükkânları öğrenip gitmeden önce eksikleri hatırlatacağım.';

  @override
  String get plcAddReminder => 'Yer hatırlatması';

  @override
  String get plcLearnedTitle => 'Çıkışlarından öğrendiklerim';

  @override
  String get plcLearning => 'Çıkışlarına bakıyoruz…';

  @override
  String get plcOutingsTitle => 'Çıkışların';

  @override
  String plcAwayHours(Object hours, Object minutes) {
    return '$hours sa $minutes dk';
  }

  @override
  String plcAwayMinutes(Object minutes) {
    return '$minutes dk';
  }

  @override
  String plcAway(Object time) {
    return 'Dışarıda $time';
  }

  @override
  String get plcNoSpend => 'Harcama yok';

  @override
  String get plcNoOutings => 'Kayıtlı çıkış yok';

  @override
  String get plcForgetOuting => 'Bu çıkışı sil';

  @override
  String get plcArriveTitle => 'Bir yere vardığında';

  @override
  String get plcArriveEmpty => 'Zad\'a \"Eczaneye gidince Panadol almamı hatırlat\" de; vardığında sesli söyler.';

  @override
  String get plcCancelReminder => 'Hatırlatmayı iptal et';

  @override
  String get plcWhat => 'Neyi hatırlatayım?';

  @override
  String nbyMetres(Object metres) {
    return '$metres m';
  }

  @override
  String nbyKilometres(Object km) {
    return '$km km';
  }

  @override
  String get nbyBlockedTitle => 'Zad için konum kapalı';

  @override
  String get nbyBlockedBody => 'Çevrendeki dükkânları görmek için ayarlardan aç.';

  @override
  String get nbyServiceOffTitle => 'Telefonunda konum kapalı';

  @override
  String get nbyServiceOffBody => 'Aç, sonra \"Konumumu bul\"a dokun.';

  @override
  String get nbyOpenLocationSettings => 'Konum ayarlarını aç';

  @override
  String get nbyStartTitle => 'Çevrende ne var, bakalım mı?';

  @override
  String get nbyStartBody => '\"Konumumu bul\"a dokun. Yalnızca dokunduğunda bir kez alırız, seni takip etmeyiz.';

  @override
  String get nbyNoFix => 'Konumunu bulamadım. Dışarıda ya da pencere kenarında tekrar dene.';

  @override
  String get nbyStale => 'Dükkânları alamadım. Elimdeki son liste bu.';

  @override
  String get nbySupermarkets => 'Süpermarketler';

  @override
  String nbyOnList(Object items) {
    return 'Listende: $items';
  }

  @override
  String get nbyPharmacies => 'Eczaneler';

  @override
  String nbyRunningOut(Object items) {
    return 'Bitmek üzere: $items';
  }

  @override
  String get nbyDisclaimer => 'Mesafeler açık haritalardan. Fiyat ya da kampanya içermez.';

  @override
  String get nbyLocating => 'Konumun bulunuyor…';

  @override
  String get nbyLocate => 'Konumumu bul';

  @override
  String get nbyRelocate => 'Konumumu güncelle';

  @override
  String nbyNoneInRange(Object distance) {
    return '$distance içinde bir şey yok. Mesafeyi büyüt.';
  }

  @override
  String get faqBank => 'Zad\'ın banka mesajlarını okuyabilmesi için: ana sayfada \"Banka bildirimlerini okumayı aç\"a dokun ve adımları izle. Anahtar griyse ya da \"Kısıtlanmış ayar\" çıkarsa: \"Uygulama bilgisi\" → üstteki ⋮ → \"Kısıtlanmış ayarlara izin ver\", sonra izni tekrar aç. Xiaomi ve Oppo\'da durmaması için pili \"Kısıtlama yok\" yap.';

  @override
  String get faqAllowance => '\"Aile\" → \"Çocuk harçlıkları\" altında her çocuğu ve bakiyesini görürsün. \"Harçlık gönder\" bakiyeyi hemen artırır. Çocuk \"harçlık\" isteyebilir (onaylarsan eklenir) ya da \"bir şey al\" isteyebilir (onaylarsan ve bakiyesi yeterse düşülür).';

  @override
  String get faqReceipt => 'Fişi kamera düğmesiyle çek. Zad tutarı, kalemleri ve fiş tarihini okur ve o güne kaydeder. Kaydetmeden önce tutarı ve kategoriyi kontrol et; kalemleri aynı adımda kilere ekleyebilirsin.';

  @override
  String get faqCountry => 'Ülke ve para birimi kayıt sırasında belirlenir. Değiştirmek için: \"Hesabım\" → \"Ayarlar\" → pazar. Saat dilimi ve hatırlatma saatleri hesabın ülkesine göre işler.';

  @override
  String get faqVoice => 'Sohbette mikrofona dokunup konuş; Zad sesli yanıt verir. Yanıt gecikirse ya da ses gelmezse bağlantını kontrol edip tekrar dene. Yazılı yanıt sohbette görünür kalır.';

  @override
  String get faqAppointments => 'Randevular \"Randevularım\" → \"Yeni randevu\" altında; ya da sohbette Zad\'a \"Perşembe saat 5\'te doktoru hatırlat\" de. İlaçlar \"Aile eczanesi\"nde; her ilacın aileden kime ait olduğunu seçebilirsin.';

  @override
  String get faqFamily => '\"Aile\" altında yeni aile oluşturup kodu yakınlarına gönder ya da \"Katıl\"a dokunup sana gelen kodu yaz. Rolleri ve ödülleri yalnızca yönetici değiştirebilir.';

  @override
  String get faqPassword => 'Giriş ekranında \"Şifreni mi unuttun?\"a dokunup e-postanı yaz; değiştirmen için bir bağlantı gelir.';

  @override
  String get faqDeleteAccount => 'Hesabını \"Hesabım\" → \"Hesabı sil\" ile silebilirsin. Hesap ve verilerin 14 gün sonra kalıcı olarak silinir; daha önce giriş yaparsan geri alabilirsin.';

  @override
  String get kagBrandXiaomi => 'Xiaomi / Redmi / POCO';

  @override
  String get kagStepsXiaomi => 'Ayarlar → Uygulamalar → Zad → \"Otomatik başlatma\" açık, \"Pil tasarrufu\" → \"Kısıtlama yok\".';

  @override
  String get kagBrandOppo => 'Oppo / Realme / OnePlus';

  @override
  String get kagStepsOppo => 'Ayarlar → Pil → Zad → \"Arka plan etkinliğine izin ver\" ve \"Otomatik başlatma\" açık.';

  @override
  String get kagBrandVivo => 'Vivo';

  @override
  String get kagStepsVivo => 'Ayarlar → Pil → \"Arka planda yüksek güç tüketimi\" → Zad ve \"Otomatik başlatma\" açık.';

  @override
  String get kagBrandHuawei => 'Huawei / Honor';

  @override
  String get kagStepsHuawei => 'Ayarlar → Pil → Uygulama başlatma → Zad → \"Elle yönet\" ve üç seçeneği de aç.';

  @override
  String get kagBrandSamsung => 'Samsung';

  @override
  String get kagStepsSamsung => 'Ayarlar → Uygulamalar → Zad → Pil → \"Kısıtlanmamış\" seç ve \"Uyuyan uygulamalar\"dan çıkar.';

  @override
  String get kagBrandOther => 'Diğer telefonlar';

  @override
  String get kagStepsOther => 'Uygulama bilgisi → Pil → \"Kısıtlama yok\".';

  @override
  String get kagTitleOk => 'Pil tasarrufu Zad\'ı kapatmayacak';

  @override
  String get kagTitle => 'Zad arka planda uyanık kalsın';

  @override
  String get kagBodyOk => 'Telefonun Xiaomi, Oppo, Realme ya da Vivo ise \"Otomatik başlatma\"nın da açık olduğunu kontrol et.';

  @override
  String get kagBody => 'Birçok telefon pil tasarrufu için uygulamaları kapatır; sokak uyarıları, hatırlatmalar ve banka okuma durur. Ayarlardan tek bir adım bunu çözer.';

  @override
  String get kagHideSteps => 'Adımları gizle';

  @override
  String get kagShowSteps => 'Telefonum için adımlar';

  @override
  String get kagOpenSettings => 'Zad ayarlarını aç';

  @override
  String get salOnHome => 'Açık. Zad evini biliyor ve dükkânlarda hatırlatacak.';

  @override
  String get salOnLearning => 'Açık. Zad evinin yerini iki gecede öğrenir.';

  @override
  String get salNeedsAlways => 'Uygulama kapalıyken çalışması için \"Her zaman izin ver\" gerekiyor';

  @override
  String get salNeedsLocation => 'Telefonunda konum kapalı ya da reddedilmiş';

  @override
  String get salNoFix => 'Şu anda konumunu bulamadık. Dışarıda tekrar dene.';

  @override
  String get salFailed => 'Android dükkânları kaydetmeyi reddetti. Tekrar dene.';

  @override
  String get salOff => 'Market ya da eczanenin yanından geçerken Zad eksiklerini hatırlatır';

  @override
  String get salSection => 'Dışarıdayken';

  @override
  String get salSwitch => 'Dükkân yakınında uyarılar';

  @override
  String get salWhyTitle => 'Zad sokakta yanında';

  @override
  String get salWhyShops => 'Market ya da eczanenin yanından mı geçiyorsun? Zad evde eksik olanları ve bitmek üzere olan ilaçları söyler.';

  @override
  String get salWhyHome => 'Bir çıkıştan eve mi döndün? Ne kadarı nerede harcadığını söyler. Evinin konumu telefonunda kalır; sunucu yalnızca çıkış ve dönüş saatini bilir.';

  @override
  String get salWhyBattery => 'Dükkânları sürekli açık bir GPS değil Android izler; pil etkilenmez. İstediğin zaman buradan kapatabilirsin.';

  @override
  String get salWhyNext => 'Sonraki adımda \"Her zaman izin ver\"i seç.';

  @override
  String get salContinue => 'Devam et';

  @override
  String get occNewYearTitle => 'Mutlu yıllar!';

  @override
  String occNewYearAsk(int year) {
    return 'Zad $year para hedeflerini tek dokunuşla hazırlasın mı?';
  }

  @override
  String occNewYearAskGulf(int year) {
    return 'Zad $year para hedeflerini tek dokunuşla hazırlasın mı?';
  }

  @override
  String get occNewYearAction => 'Hazırla';

  @override
  String occNewYearPrompt(int year) {
    return '$year para hedeflerimi gerçek rakam ve harcamalarımdan hazırla; onaylayacağım hedefler öner.';
  }

  @override
  String get occRamadanTitle => 'Ramazan mübarek';

  @override
  String get occRamadanAsk => 'Evde eksik olanlardan bir Ramazan alışveriş listesi hazırlayayım mı?';

  @override
  String get occRamadanAskGulf => 'Evde eksik olanlardan bir Ramazan alışveriş listesi hazırlayayım mı?';

  @override
  String get occRamadanAction => 'Listeyi hazırla';

  @override
  String get occRamadanPrompt => 'Evde gerçekten eksik olanlardan Ramazan listesi hazırla ve bütçe içinde alışveriş listesine ekle.';

  @override
  String get occFitrTitle => 'Ramazan Bayramın kutlu olsun!';

  @override
  String get occFitrAsk => 'Eldeki paradan bayram bütçesi (harçlık, giysi, davet) yapayım mı?';

  @override
  String get occFitrAskGulf => 'Eldeki paradan bayram bütçesi (harçlık, giysi, davet) yapayım mı?';

  @override
  String get occEidAction => 'Yap';

  @override
  String get occFitrPrompt => 'Ramazan Bayramı bütçesi yap: harçlık, giysi ve davetler, eldekinden, bütçeyi aşmadan.';

  @override
  String get occAdhaTitle => 'Kurban Bayramın kutlu olsun!';

  @override
  String get occAdhaAsk => 'Eldeki paradan bayram bütçesi yapayım mı?';

  @override
  String get occAdhaAskGulf => 'Eldeki paradan bayram bütçesi yapayım mı?';

  @override
  String get occAdhaPrompt => 'Eldekinden Kurban Bayramı bütçesi yap: harçlık, davetler ve kesersek kurban.';

  @override
  String get occHijriTitle => 'Hicri yılın kutlu olsun';

  @override
  String get occHijriAsk => 'Hedeflerini gözden geçirip gidişatına bakalım mı?';

  @override
  String get occHijriAskGulf => 'Hedeflerini gözden geçirip gidişatına bakalım mı?';

  @override
  String get occHijriAction => 'Gözden geçir';

  @override
  String get occHijriPrompt => 'Hedeflerimi gözden geçir, her birinin durumunu söyle ve geride kalanlar için küçük bir adım öner.';

  @override
  String get occMotherTitle => 'Anneler Günü kutlu olsun';

  @override
  String get occMotherAsk => 'Bütçe içinde bir Anneler Günü hediyesi önereyim mi?';

  @override
  String get occMotherAskGulf => 'Bütçe içinde bir Anneler Günü hediyesi önereyim mi?';

  @override
  String get occSuggestAction => 'Öner';

  @override
  String get occMotherPrompt => 'Bütçem içinde bir Anneler Günü hediyesi öner.';

  @override
  String get occOwnAnnivTitle => 'Yıl dönümünüz kutlu olsun';

  @override
  String get occOwnAnnivAsk => 'Bu akşam için bütçe içinde bir gezme önereyim mi?';

  @override
  String get occOwnAnnivAskGulf => 'Bu akşam için bütçe içinde bir gezme önereyim mi?';

  @override
  String get occOwnAnnivPrompt => 'Bugün evlilik yıl dönümümüz. Bütçem içinde bu akşam için bir gezme öner.';

  @override
  String get occOwnAnnivSoonTitle => 'Yıl dönümünüze 3 gün kaldı';

  @override
  String get occOwnAnnivSoonAsk => 'Bütçe içinde bir hediye ya da gezme önereyim mi?';

  @override
  String get occOwnAnnivSoonAskGulf => 'Bütçe içinde bir hediye ya da gezme önereyim mi?';

  @override
  String occOwnAnnivSoonPrompt(String date) {
    return 'Yıl dönümümüz $date. Bütçem içinde bir hediye ya da gezme öner.';
  }

  @override
  String occBirthdayOf(String name) {
    return '$name doğum günü';
  }

  @override
  String occAnniversaryOf(String name) {
    return '$name evlilik yıl dönümü';
  }

  @override
  String occTodayTitle(String what) {
    return 'Bugün: $what';
  }

  @override
  String get occTodayAsk => 'Gönderebileceğin bir tebrik mesajı yazayım mı?';

  @override
  String get occTodayAskGulf => 'Gönderebileceğin bir tebrik mesajı yazayım mı?';

  @override
  String get occTodayAction => 'Yaz';

  @override
  String occTodayPrompt(String what) {
    return 'Bugün $what. Göndereceğim kısa, sıcak bir tebrik yaz.';
  }

  @override
  String occSoonTitle(String what) {
    return '$what: 3 gün kaldı';
  }

  @override
  String get occSoonAsk => 'Bütçe içinde bir hediye önerip parasını ayırayım mı?';

  @override
  String get occSoonAskGulf => 'Bütçe içinde bir hediye önerip parasını ayırayım mı?';

  @override
  String get occSoonAction => 'Hediye öner';

  @override
  String occSoonPrompt(String what, String date) {
    return '$what $date tarihinde. Bütçem içinde iki hediye fikri öner; onaylarsam parasını o güne kadar hedef olarak ayır.';
  }

  @override
  String get briefToday => 'bugün';

  @override
  String get briefTomorrow => 'yarın';

  @override
  String get briefAfterTomorrow => 'öbür gün';

  @override
  String briefInDays(int days) {
    return '$days gün sonra';
  }

  @override
  String briefDoseTitle(String name) {
    return '$name dozu zamanı';
  }

  @override
  String briefDoseDetail(String time) {
    return 'Saati $time. Alınca “Aldım”a dokun.';
  }

  @override
  String briefMissedTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Kaçan $count doz',
      one: 'Kaçan bir doz',
    );
    return '$_temp0';
  }

  @override
  String get briefMissedDetail => 'Eczaneyi açıp alınanları kaydet';

  @override
  String briefOverspentTitle(String amount) {
    return 'Eldekinden $amount fazla harcadın';
  }

  @override
  String get briefOverspentDetail => 'Param’a bak. Zad nereden kısacağını önerebilir.';

  @override
  String briefInstalment(String name, String when) {
    return '$name taksidi $when';
  }

  @override
  String briefRenewal(String name, String when) {
    return '$name $when';
  }

  @override
  String get briefListComma => ', ';

  @override
  String briefMore(int count) {
    return ' ve $count tane daha';
  }

  @override
  String briefShortTitle(String names) {
    return 'Eksiğin: $names';
  }

  @override
  String get briefShortDetail => 'Evim’i açıp alışveriş listesine ekle';

  @override
  String briefAbout(String when) {
    return 'yaklaşık $when';
  }

  @override
  String briefRunningTitle(String names) {
    return 'Yakında bitecek: $names';
  }

  @override
  String get briefRunningEstimate => 'Şimdiye kadarki tüketimine göre tahmin. Alışveriş listesine ekleyelim mi?';

  @override
  String get briefRunningRate => 'Tüketim hızına göre. Alışveriş listesine ekleyelim mi?';

  @override
  String briefFamilyTitle(String names) {
    return 'Aile sohbetinden: $names';
  }

  @override
  String get briefFamilyNobody => 'Bunların eksik olduğu söylendi. Alışveriş listesine ekleyelim mi?';

  @override
  String get briefAndJoin => ' ve ';

  @override
  String briefFamilySaid(int count, String who) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$who bunların eksik olduğunu söylediler. Alışveriş listesine ekleyelim mi?',
      one: '$who bunların eksik olduğunu söyledi. Alışveriş listesine ekleyelim mi?',
    );
    return '$_temp0';
  }

  @override
  String get closeDayTitle => 'Gününü kapat';

  @override
  String get closeDayIntro => 'Her cevap gününü kapatır, yoldaşın da akşam yemeğini yer.';

  @override
  String get closeDayAllGood => 'Hepsi tamam';

  @override
  String get closeDayCash => 'Nakit harcadım';

  @override
  String get closeDayMissing => 'Eksik bir şey var';

  @override
  String get closeDayLinkBank => 'Kendim görebilmem için bankayı bağla';

  @override
  String get closeDayOffline => 'Bağlantı yok. Geri gelince gününü kapat.';

  @override
  String get closeDayFailed => 'Gününü şu an kapatamadım. Tekrar dene.';

  @override
  String get closeDayNothing => 'Bugün hiç harcama görmedim. Nakit harcadın mı?';

  @override
  String get closeDayUnnamed => 'Harcama';

  @override
  String closeDayThings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count harcama',
      one: 'bir harcama',
    );
    return '$_temp0';
  }

  @override
  String closeDayAndMore(int count) {
    return ' ve $count tane daha';
  }

  @override
  String closeDaySeen(String things, String listed, String more) {
    return 'Bugün $things gördüm: $listed$more. Nakit bir şey var mı?';
  }

  @override
  String get closeDayAlready => 'Günün zaten kapalı';

  @override
  String closeDayPoints(int xp) {
    return ' yoldaşına +$xp puan';
  }

  @override
  String get closeDayDinner => ', akşam yemeğini de yedi';

  @override
  String closeDayDone(String points, String dinner) {
    return 'Günün kapandı$points$dinner';
  }

  @override
  String get questionYes => 'Evet';

  @override
  String get questionNo => 'Hayır';

  @override
  String get questionBookAnyway => 'Yine de kaydet';

  @override
  String get questionOpenCamera => 'Kamerayı aç';

  @override
  String get questionSend => 'Gönder';

  @override
  String get insightsTitle => 'Zad’ın akıllı bakışı';

  @override
  String get insightsRegion => 'Ülke ve para birimi';

  @override
  String get insightsWarning => 'Uyarı';

  @override
  String get insightsInfo => 'Bilgi';

  @override
  String get insightsNotRelevant => 'Önemli değil';

  @override
  String get insightsWrongNumber => 'Sayı yanlış';

  @override
  String get insightsAlreadyKnew => 'Zaten biliyordum';

  @override
  String localBudgetTitle(String category) {
    return '$category bütçesi tükenmek üzere';
  }

  @override
  String localBudgetBody(String spent, String budget, String category) {
    return 'Bu ay $category için $budget tutarının $spent kadarını harcadın.';
  }

  @override
  String localSubIdleTitle(String name) {
    return 'Kullanılmayan abonelik: $name';
  }

  @override
  String localSubIdleBody(String name, String amount) {
    return '$name için son zamanlarda hareket yok. İptal edersen yılda $amount tasarruf edebilirsin.';
  }

  @override
  String localSubCostlyTitle(String name) {
    return 'Pahalı abonelik: $name';
  }

  @override
  String localSubCostlyBody(String amount) {
    return 'Bu abonelik sana yılda $amount tutuyor. Devam etmeye değer mi?';
  }

  @override
  String get localWelcomeTitle => 'Zad’a hoş geldin';

  @override
  String get localWelcomeBody => 'Verilerini inceleyip akıllı öneriler verebilmemiz için işlem ya da kiler ürünü ekle.';

  @override
  String get smartBudgetHead => 'Bütçe uyarısı';

  @override
  String smartBudgetTitle(int pct) {
    return 'Bütçe uyarısı — %$pct';
  }

  @override
  String smartBudgetBody(String spent, String limit) {
    return '$limit bütçenin $spent kadarını harcadın. Harcamalarını gözden geçir!';
  }

  @override
  String smartRenewTitle(String name) {
    return '$name yakında yenileniyor!';
  }

  @override
  String smartRenewBody(String name, String amount, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days gün içinde',
      zero: 'bugün',
    );
    return '$name aboneliğin $amount tutarında $_temp0 yenilenecek.';
  }

  @override
  String get smartLowTitle => 'Stok azaldı';

  @override
  String smartLowBody(String items) {
    return 'Bu ürünler alışveriş listene eklendi: $items';
  }

  @override
  String smartCheckTitle(String name) {
    return '$name bitti mi?';
  }

  @override
  String smartCheckBody(String name) {
    return 'Kullanım hızına göre $name bitmek üzere olmalı. Kileri aç ve miktarı güncelle ki daha iyi öğreneyim.';
  }

  @override
  String get pushChannelName => 'Zad uyarıları';

  @override
  String get pushChannelDescription => 'Zad asistanından zamanında uyarılar';

  @override
  String get pushListen => 'Zad’ı dinle';

  @override
  String get pushYesMe => 'Evet, bendim';

  @override
  String get pushNotMe => 'Ben değildim';

  @override
  String get sharingTitle => 'Giriş ve çıkışlarını paylaşıyorsun';

  @override
  String sharingBody(String who, String places) {
    return '$who şu yerlere giriş ve çıkışını görebilir: $places. Konumun sürekli değil. “Ailem” bölümünden durdurabilirsin.';
  }

  @override
  String get sharingSomeone => 'Aileden biri';

  @override
  String get sharingAnd => ' ve ';

  @override
  String get sharingChannelName => 'Aileyle yer paylaşımı';

  @override
  String get sharingChannelDescription => 'Giriş ve çıkış paylaşımı açık olduğu sürece görünür';

  @override
  String get flqOk => 'Tamam';

  @override
  String get flqSoon => 'Birazdan oradayım';

  @override
  String get flqMilk => 'Listeye süt ekle';

  @override
  String get flqBread => 'Listeye ekmek ekle';

  @override
  String get flqAllowance => 'Harçlığa ihtiyacım var';

  @override
  String get flqOrderFood => 'Yemek söyleyelim mi?';

  @override
  String get flqWellDone => 'Aferin hepinize!';

  @override
  String get flqThanks => 'Çok teşekkürler';

  @override
  String get flqBless => 'Allah sizi mutlu etsin';

  @override
  String get flqTasbih => 'Tesbihe devam!';

  @override
  String get flLoadFailed => 'Aile verileri alınamadı. Tekrar denemek için aşağı çek.';

  @override
  String get flMessageFailed => 'Mesaj gönderilemedi. İnternetini kontrol et.';

  @override
  String get flItemUnclear => 'Lütfen ürünün adını açıkça yaz. Örnek: \'süt ekle\'';

  @override
  String flItemAdded(Object name) {
    return '\'$name\' alışveriş listesine eklendi';
  }

  @override
  String flItemError(Object name) {
    return 'Üzgünüm, \'$name\' eklenirken bir hata oluştu';
  }

  @override
  String flTaskAdded(Object name, Object title) {
    return '$name için görev eklendi: \'$title\'';
  }

  @override
  String get flAiBusy => 'Yapay zekâ şu anda biraz meşgul. Birazdan tekrar dene.';

  @override
  String get flPauseAdminOnly => 'Düşünme molasını yalnızca yönetici değiştirebilir.';

  @override
  String get flPauseFailed => 'Düşünme molası değiştirilemedi. Tekrar dene.';

  @override
  String get flServerUnreachable => 'Sunucuya ulaşılamadı. Tekrar dene.';

  @override
  String get flAllowanceAdminOnly => 'Harçlığı yalnızca yönetici gönderebilir.';

  @override
  String get flAllowanceAmount => 'Sıfırdan büyük bir tutar yaz.';

  @override
  String get flAllowanceFailed => 'Harçlık gönderilemedi. Tekrar dene.';

  @override
  String flAllowanceSent(Object amount, Object name) {
    return '$name için $amount harçlık gönderdim';
  }

  @override
  String get flSos => 'Dikkat, acil durum!';

  @override
  String get flDecideAdminOnly => 'Bu kararı yalnızca yönetici verebilir.';

  @override
  String get flDecideNoBalance => 'Bakiyesi bu istek için yetmiyor. Önce harçlık gönder, sonra onayla.';

  @override
  String get flDecideFailed => 'Karar kaydedilemedi. Tekrar dene.';

  @override
  String flApproved(Object request) {
    return 'İstek onaylandı: $request';
  }

  @override
  String flRejected(Object request) {
    return 'İstek reddedildi: $request';
  }

  @override
  String get flPollClosed => 'Oylama kapandı.';

  @override
  String get flVoteFailed => 'Oyun kaydedilemedi. Tekrar dene.';

  @override
  String get flPollCloseForbidden => 'Oylamayı yalnızca açan kişi ya da yönetici kapatabilir.';

  @override
  String get flPollCloseFailed => 'Oylama kapatılamadı. Tekrar dene.';

  @override
  String get flEditNotSaved => 'Değişiklik kaydedilemedi.';

  @override
  String get flRewardAdminOnly => 'Ödülü yalnızca yönetici belirleyebilir.';

  @override
  String get flChoreNotAdded => 'Görev eklenemedi. Tekrar dene.';

  @override
  String get flUndoAdminOnly => 'Tamamlanan görevi yalnızca yönetici geri alabilir.';

  @override
  String get flChoreNotYours => 'Bu başkasının görevi.';

  @override
  String get flChoreUpdateFailed => 'Görev güncellenemedi.';

  @override
  String flChorePaid(Object amount) {
    return 'Harika! Bakiyeye $amount eklendi.';
  }

  @override
  String get flItemNotAdded => 'Ürün eklenemedi. Tekrar dene.';

  @override
  String get flLimitsAdminOnly => 'Harcama sınırlarını yalnızca yönetici belirleyebilir.';

  @override
  String get flLimitsNotSaved => 'Sınırlar kaydedilemedi. Tekrar dene.';

  @override
  String get flGoalNoSuggestion => 'Zad şu anda hedef öneremedi. Tekrar dene.';

  @override
  String get flGoalNotSaved => 'Hedef kaydedilemedi. Tekrar dene.';

  @override
  String get proposalAlreadyPosted => 'Zaten kaydedilmişti, tekrarlanmadı.';

  @override
  String get proposalPosted => 'Tamam, kaydedildi.';

  @override
  String get proposalAlreadyRejected => 'Zaten reddedilmişti.';

  @override
  String get proposalRejected => 'Tamam, sayılmayacak.';

  @override
  String get proposalMerged => 'Bunları tek işlem saydık, iki kez sayılmayacak.';

  @override
  String get proposalExpired => 'Bu talebin üzerinden bir haftadan fazla zaman geçti ve süresi doldu.';

  @override
  String get proposalPostpone4h => '4 saat ertele';

  @override
  String get proposalPickDirection => 'Yönü seç';

  @override
  String get proposalIncomeExpected => 'Beklenen gelir';

  @override
  String get proposalTransferExpected => 'Beklenen transfer';

  @override
  String get proposalExpenseExpected => 'Beklenen gider';

  @override
  String proposalSource(String source) {
    return 'Kaynak: $source';
  }

  @override
  String get proposalBalanceUnchanged => 'Kararından önce bakiye değişmeyecek.';

  @override
  String get proposalDecideFailed => 'Karar uygulanamadı. Tekrar dene.';

  @override
  String get proposalDeciding => 'Karar uygulanıyor…';

  @override
  String get proposalDuplicateQuestion => 'Aynı tutarda, neredeyse aynı anda başka bir işlem var. Bu aynı işlem mi?';

  @override
  String get proposalSameTransaction => 'Aynı işlem';

  @override
  String get proposalSeparateTransaction => 'Başka bir işlem';

  @override
  String get proposalDirectionWrong => 'Yön yanlış mı?';

  @override
  String get proposalLoadFailed => 'Talepler yüklenemedi';

  @override
  String get proposalNothingWaiting => 'Senden bekleyen bir şey yok';

  @override
  String get proposalBankWaitingHint => 'Onayını gerektiren bir banka mesajı geldiğinde burada göreceksin.';

  @override
  String get proposalKindTransfer => 'Transfer';

  @override
  String get familyRoleAdmin => 'Yönetici';

  @override
  String get familyRoleMember => 'Üye';

  @override
  String get familyRoleChild => 'Çocuk';

  @override
  String get familyFailInvalidCode => 'Bu kod doğru değil. Aile yöneticisinden yeni bir tane al.';

  @override
  String get familyFailTooMany => 'Çok fazla kod denendi. Bir saat bekleyip tekrar dene.';

  @override
  String get familyFailAlreadyInFamily => 'Zaten bir ailedesin. Önce oradan çık.';

  @override
  String get familyFailLastAdmin => 'Son yönetici sensin. Önce başka birini yönetici yap.';

  @override
  String get familyFailNotAllowed => 'Bu yalnızca yöneticiler için.';

  @override
  String get familyFailOffline => 'Bunun için internet bağlantısı gerekir.';

  @override
  String get familyFailUnknown => 'Bir sorun oluştu. Tekrar dene.';

  @override
  String famDoneTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count görev',
      one: '$count görev',
    );
    return '$_temp0';
  }

  @override
  String famTreeScore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tesbih',
      one: '$count tesbih',
    );
    return '$_temp0';
  }

  @override
  String get famSavingsGoalTitle => 'Birikim hedefi';

  @override
  String get famNoLimit => 'Limit yok';

  @override
  String get famGroceriesTitle => 'Ortak market listesi';

  @override
  String get famGroceriesSubtitle => 'Aile üyelerinin eklediği ya da Zad\'ın önerdiği alışveriş listesi.';

  @override
  String get famNoGroceryRequests => 'Şu an market talebi yok.';

  @override
  String get famGroceryHint => 'Sohbete \"süt ekle\" yaz ya da üstteki + simgesine dokun.';

  @override
  String get famExpensesTitle => 'Çocukların harcamaları';

  @override
  String get famChildrenOverview => 'Çocukların bakiyeleri ve taleplerine genel bakış';

  @override
  String get famNoChildrenYet => 'Henüz kayıtlı çocuk yok';

  @override
  String get famSetChildHint => 'Üyeler sayfasından bir üyeyi \"çocuk\" yap.';

  @override
  String get famThinkPause => '24 saat düşünme molası';

  @override
  String get famThinkPauseHint => 'Satın alma talebi gönderildikten bir gün sonrasına kadar onaylanmaz. Reddetmek her zaman mümkün; harçlık talepleri etkilenmez.';

  @override
  String famChildExpenseTitle(String alias) {
    return '$alias için harçlık';
  }

  @override
  String get famAddedToBalance => 'Bakiyesine hemen eklenir';

  @override
  String get famTransferAction => 'Gönder';

  @override
  String famBalanceLine(String amount) {
    return 'Bakiye: $amount';
  }

  @override
  String famGoalLine(String amount) {
    return 'Hedef: $amount';
  }

  @override
  String famChoresProgress(int done, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'görev',
      one: 'görev',
    );
    return '$done/$total $_temp0';
  }

  @override
  String get famSendAllowance => 'Harçlık gönder';

  @override
  String get famMonthlySpending => 'Aylık harcama';

  @override
  String famPendingRequests(int count) {
    return 'Bekleyen talepler ($count)';
  }

  @override
  String get famApprove => 'Onayla';

  @override
  String get famBudgetRewards => 'Bütçe ve ödüller';

  @override
  String get famSavingsGoalFamily => 'Aile birikim hedefi';

  @override
  String get famNoGoalThisMonth => 'Bu ay için henüz birikim hedefi yok';

  @override
  String get famSuggestGoal => 'Yapay zekayla hedef öner';

  @override
  String get famNoChildrenForStats => 'İstatistiklerini göstermek için eklenmiş çocuk yok.';

  @override
  String get famChildBalanceStats => 'Çocuk bakiyesi istatistikleri';

  @override
  String get famTotalRewardsPaid => 'Ödenen toplam ödül';

  @override
  String famGoalSummary(String amount, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days gün',
      one: '$days gün',
    );
    return 'Hedef: $amount, $_temp0 içinde';
  }

  @override
  String get famApproveGoal => 'Hedefi onayla';

  @override
  String get famChatStartHint => 'Sohbete ailene ilk mesajı göndererek başla';

  @override
  String get famChatAddChores => 'Görev ekle';

  @override
  String get famChatRequestGroceries => 'Market iste';

  @override
  String get famChatAskZad => '@Zad\'a danış';

  @override
  String get famUnpin => 'Sabitlemeyi kaldır';

  @override
  String get famPin => 'Sabitle';

  @override
  String get famReact => 'Tepki ver';

  @override
  String famEmergencyFrom(String alias) {
    return '$alias adlı kişiden acil çağrı!';
  }

  @override
  String famPurchaseFrom(String alias) {
    return '$alias adlı kişiden satın alma talebi';
  }

  @override
  String get famApproveAndDeduct => 'Onayla ve düş';

  @override
  String get famApproved => 'Onaylandı';

  @override
  String get famRejected => 'Reddedildi';

  @override
  String famVoteFrom(String alias) {
    return '$alias oyu';
  }

  @override
  String famPollCloses(String time, String closesIn) {
    return '$time · $closesIn kapanır';
  }

  @override
  String get famClosePoll => 'Oylamayı kapat';

  @override
  String get famPollNoVotes => 'Hiç oy almadan kapandı';

  @override
  String get famPollTie => 'Berabere kapandı — karar sizin';

  @override
  String famPollAdultsAgreed(String option) {
    return 'Yetişkinlerin hepsi «$option» üzerinde anlaştı';
  }

  @override
  String famPollMajority(String option) {
    return 'Çoğunluk «$option» seçti';
  }

  @override
  String get famClosesInHour => 'bir saat içinde';

  @override
  String famClosesInHours(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours saat',
      one: '$hours saat',
    );
    return '$_temp0 içinde';
  }

  @override
  String get famClosesTomorrow => 'yarın';

  @override
  String famClosesInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days gün',
      one: '$days gün',
    );
    return '$_temp0 içinde';
  }

  @override
  String get famComposerHint => 'Mesaj yaz ya da @Zad...';

  @override
  String get alsOn => 'Açık: Zad uygulama kapalıyken de seni uyarabilir';

  @override
  String get alsOff => 'Kapalı: Zad\'ın uyarıları sana ulaşmaz';

  @override
  String get alsChecking => 'Kontrol ediliyor…';

  @override
  String get alsTitle => 'Uyarılar';

  @override
  String get alsPhone => 'Zad\'ın bu telefondaki uyarıları';

  @override
  String get alsOpenSystem => 'Sistem ayarlarını aç';

  @override
  String get alsTurnOn => 'Uyarıları aç';

  @override
  String get adEarned => 'Ödülün yolda…';

  @override
  String get adDismissed => 'Reklam ödülden önce kapatıldı.';

  @override
  String get adNoneNow => 'Şu an reklam yok. Biraz sonra tekrar dene.';

  @override
  String get adDoneToday => 'Bugünkü reklamlar bitti';

  @override
  String get adNextInMinute => 'Sonraki reklam bir dakika sonra';

  @override
  String adWeekSeen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Bu hafta $n reklam izledin',
    );
    return '$_temp0';
  }

  @override
  String adWeekBody(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Yaklaşık $n dakikanı aldı. Abonelikte hiç reklam yok, daha çok hak var.',
    );
    return '$_temp0';
  }

  @override
  String get adWeekPlans => 'Paketleri gör';

  @override
  String get adWeekLater => 'Şimdi değil';

  @override
  String get camSheetTitle => 'Akıllı Zad kamerası';

  @override
  String get camSheetPrescription => 'Reçete';

  @override
  String get camSheetTimetable => 'Ders programı';

  @override
  String get camSheetCancel => 'İptal';

  @override
  String get lbTitle => 'Ailemizin bahçesi';

  @override
  String get lbSubtitle => 'Ailede tesbih sıralaması';

  @override
  String lbStreak(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Üst üste $n gün',
    );
    return '$_temp0';
  }

  @override
  String get lbWho => 'Bu hafta bizi kim geçecek?';

  @override
  String get lbTry => 'Zad\'ı indir, ailenle bir hafta dene';

  @override
  String get lbSubject => 'Sıralamayı paylaş';

  @override
  String get affBuyAmazon => 'Amazon\'dan al';

  @override
  String get mktSaveFailed => 'Seçimini kaydedemedik. Tekrar dene.';

  @override
  String get mktTitle => 'Yurdun neresi?';

  @override
  String get mktState => 'Zad senin dilinle konuşur, ülkenin para birimiyle hesaplar';

  @override
  String get mktContinue => 'Devam';

  @override
  String get billPending => 'Google Play ödemeyi hâlâ onaylıyor. Biter bitmez paket açılacak.';

  @override
  String get billCanceled => 'Ödeme iptal edildi.';

  @override
  String billRefused(String why) {
    return 'Google Play ödemeyi reddetti: $why';
  }

  @override
  String get billUnknown => 'bilinmeyen hata';

  @override
  String get billNotGranted => 'Google ödemeyi onayladı ama paket açılmadı. Desteğe yaz.';

  @override
  String get billPetAdded => 'Yol arkadaşının dolabına eklendi';

  @override
  String get billGranted => 'Paketin açıldı';

  @override
  String get billRetryLater => 'Paketi şu an açamadık. Zad\'ı açtığında tekrar deneyeceğiz.';

  @override
  String get briefTook => 'Aldım';

  @override
  String get briefAddThem => 'Ekle';

  @override
  String authConfirmSent(String email) {
    return '$email adresine onay bağlantısı gönderdik. Aç ve geri dön.';
  }

  @override
  String get authResetIfKnown => 'Bu e-posta kayıtlıysa şifre değiştirme bağlantısı gönderildi.';

  @override
  String get whenNow => 'Şimdi';

  @override
  String whenMinutes(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n dakika önce',
    );
    return '$_temp0';
  }

  @override
  String whenHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n saat önce',
    );
    return '$_temp0';
  }

  @override
  String get whenYesterday => 'Dün';

  @override
  String get kidsHeroName => 'Şampiyon';

  @override
  String get famLimitDaily => 'Günlük';

  @override
  String get refusalNoAttempts => 'Yeterli hakkın kalmadı';

  @override
  String get refusalWait => 'Biraz bekle';

  @override
  String famAskMoney(String amount) {
    return 'Harçlığa ihtiyacım var: $amount';
  }

  @override
  String famAskMoneyWhy(String amount, String why) {
    return 'Harçlığa ihtiyacım var: $amount — $why';
  }

  @override
  String famAskBuy(String amount, String what) {
    return '$what almak için $amount lazım';
  }

  @override
  String get famPauseUnknown => 'Düşünme molası açık: istek henüz 24 saati doldurmadı. İkna olmadıysan şimdi reddet.';

  @override
  String famPauseHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Düşünme molası: $n saat içinde onaylayabilirsin. İkna olmadıysan şimdi reddet.',
    );
    return '$_temp0';
  }

  @override
  String tsbStage(String level) {
    String _temp0 = intl.Intl.selectLogic(
      level,
      {
        'l5': 'meyveli',
        'l4': 'ağaç',
        'l3': 'fidan',
        'l2': 'filizlenmiş tohum',
        'other': 'tohum',
      },
    );
    return '$_temp0';
  }

  @override
  String tsbSaidStage(String tree, String stage) {
    return 'Tesbih: $tree artık $stage aşamasında!';
  }

  @override
  String tsbSaidScore(String tree, int n) {
    return '$tree $n tesbihe ulaştı!';
  }

  @override
  String tsbSaidFruit(String tree) {
    return 'Tebrikler! $tree ilk kez meyve verdi!';
  }

  @override
  String tsbSaidStreak(String tree, int n) {
    return '$tree $n gündür aralıksız etkin! Devam!';
  }

  @override
  String get tsbSeedName => 'Tohum';

  @override
  String memScope(String scope) {
    String _temp0 = intl.Intl.selectLogic(
      scope,
      {
        'general': 'Senin hakkında',
        'spending_pattern': 'Harcaman',
        'cycle_pattern': 'Maaş dönemi',
        'weekly_synthesis': 'Haftanın özeti',
        'data_quality': 'Veri doğruluğu',
        'dismissal': 'Kapattığın uyarı',
        'proactive_dismissal': 'Kapattığın uyarı',
        'other': 'Not',
      },
    );
    return '$_temp0';
  }

  @override
  String get memFailOffline => 'Şu an bağlantı yok. İnternet gelince tekrar dene';

  @override
  String get memFailNotSaved => 'Bunu kaydedemedim, tekrar dene';

  @override
  String quietExams(String date) {
    return 'Sınav dönemi: Zad uyarıları $date tarihine kadar kısıyor';
  }

  @override
  String quietUntil(String date) {
    return 'Zad uyarıları $date tarihine kadar kısıyor. İlaç ve randevular aynı kalıyor';
  }

  @override
  String orbState(String state) {
    String _temp0 = intl.Intl.selectLogic(
      state,
      {
        'idle': 'Zad: sakin',
        'listening': 'Zad: dinliyor',
        'focused': 'Zad: düşünüyor',
        'speaking': 'Zad: konuşuyor',
        'happy': 'Zad: mutlu',
        'alert': 'Zad: uyarı',
        'celebrating': 'Zad: kutluyor',
        'sad': 'Zad: üzgün',
        'hungry': 'Zad: aç',
        'thirsty': 'Zad: susamış',
        'sleepy': 'Zad: uykulu',
        'other': 'Zad',
      },
    );
    return '$_temp0';
  }

  @override
  String orbAsleep(String name) {
    return '$name uyuyor';
  }

  @override
  String get permExactAlarmsTitle => 'Zamanında alarmlar';

  @override
  String get permExactAlarmsWhy => 'İlaç ve sahur alarmları geç değil, tam dakikasında çalsın diye.';

  @override
  String get alarmTestCta => 'Alarmı dene';

  @override
  String get alarmTestSoon => '5 saniye sonra çalacak. Ekranı kilitle ve dinle.';

  @override
  String get alarmTestBody => 'Alarm çalışıyor. İlaç hatırlatmaları da bu sesle çalar.';

  @override
  String get alarmTestBlocked => 'Zad bildirimleri kapalı, alarm çalamaz. Telefon ayarlarından aç.';

  @override
  String get phClockCta => 'Telefon saatine ekle';

  @override
  String phClockBody(String times) {
    return 'Saat uygulamasına her gün için alarm eklenir: $times. Oradan silene kadar kalır, Zad\'ın hatırlatması da çalışmaya devam eder.';
  }

  @override
  String get phClockDone => 'Saatler, Saat uygulamasına gönderildi.';

  @override
  String get pushQuietChannelName => 'Sessiz gece uyarıları';

  @override
  String get pushQuietChannelDescription => 'Uyku saatlerinde Zad uyarıları, sessiz';

  @override
  String get pushFamilyChatChannelName => 'Aile sohbeti';

  @override
  String get pushFamilyChatChannelDescription => 'Aileden gelen mesajlar';

  @override
  String get pushPlaceChannelName => 'Konum hatırlatıcıları';

  @override
  String get pushPlaceChannelDescription => 'Hatırlatıcısı olan bir yere vardığında sesli uyarı';

  @override
  String get pushSosChannelName => 'Acil durum çağrısı';

  @override
  String get pushSosChannelDescription => 'Aileden birinin yardım çağrısı';

  @override
  String get alarmChannelName => 'Zad alarmları';

  @override
  String get actionPhoto => 'Fotoğraf';

  @override
  String get actionTalk => 'Konuş';

  @override
  String get pantryPhoto => 'Kiler fotoğrafı';

  @override
  String get homeShopTabShein => 'SHEIN';

  @override
  String get homeShopTabDeals => 'Yakınında fırsatlar';

  @override
  String get homeShopTabPicks => 'Trend';

  @override
  String get glPickUnitTitle => 'Cihazın hangi birimi gösteriyor?';

  @override
  String get glPickUnitBody => 'Cihazın ekranında, sayının yanında yazar.';

  @override
  String glUnitDiffers(String unit) {
    return 'Fotoğraftaki cihaz $unit gösteriyor, sen diğer birimi seçtin. Birimi değiştirip bu sayıyla devam edelim mi? Yazdığın alt ve üst sınırlar silinir, yeni birimle tekrar yazarsın.';
  }

  @override
  String get glUnitSwitch => 'Değiştir ve devam et';

  @override
  String get glUnitKeep => 'Hayır, elle yazacağım';

  @override
  String get camBlockedTitle => 'Zad kamerayı kullanamıyor';

  @override
  String get camBlockedBody => 'Telefon ayarlarından kamera iznini aç, sonra dönüp fotoğrafı çek.';

  @override
  String get camLostTitle => 'Fotoğrafın geri geldi';

  @override
  String get camLostBody => 'Kamera açıkken telefon Zad\'ı kapattı ama fotoğraf kaybolmadı.';

  @override
  String get camLostRead => 'Oku';

  @override
  String get glPhotoSugar => 'Şeker cihazı fotoğrafı';

  @override
  String get homeRefillTitle => 'Yeniden alınacak ilaçlar';

  @override
  String get marketSearchHint => 'Ülkeni ya da para birimini ara';

  @override
  String get stmtUnreadable => 'Bu dosyayı okuyamadım. Ekstrenin CSV ya da PDF dosyasını veya fotoğrafını gönder.';

  @override
  String get stmtTooBig => 'Dosya 10 MB\'den büyük. Ekstreyi ay ay gönder ya da sayfaların fotoğrafını çek.';

  @override
  String get stmtNothingFound => 'Bu ekstrede okuyabildiğim bir işlem yok. Daha net bir fotoğraf ya da bankanın uygulamasından bir PDF dene.';

  @override
  String get stmtOffline => 'Sunucuya ulaşamadım. İnternetini kontrol edip tekrar dene.';

  @override
  String stmtImported(int added, int skipped) {
    return '$added işlem eklendi, $skipped işlem zaten kayıtlıydı';
  }

  @override
  String stmtImportCount(int count) {
    return '$count işlemi içe aktar';
  }

  @override
  String get voiceChannelPrayer => 'Zad\'ın sesi: namaz';

  @override
  String get voiceChannelShortage => 'Zad\'ın sesi: azalanlar';

  @override
  String get voiceChannelAppointment => 'Zad\'ın sesi: randevular';

  @override
  String alarmNoticeZadRings(String time) {
    return 'Zad saat $time çalacak. Telefonun saatine de kurmak için dokun.';
  }

  @override
  String get psSoundZad => 'Zad zil sesi';

  @override
  String get psSoundUseZad => 'Zad zil sesini kullan';

  @override
  String get alarmTestMuted => 'Telefonunun alarm sesi sıfırda, hiçbir şey duymazsın. Ses tuşlarından veya ayarlardan aç.';

  @override
  String get homePlanTitle => 'Evin planı';

  @override
  String get homePlanAttention => 'Dikkat';

  @override
  String get homePlanLeft => 'Kalanlar';

  @override
  String get homePlanSet => 'Ayarlananlar';

  @override
  String homePlanDone(int n) {
    return 'Biten $n';
  }

  @override
  String homePlanMore(int n) {
    return '$n tane daha';
  }

  @override
  String get homePlanAsk => 'Değiştir ya da Zad’a sor';

  @override
  String get homePlanAskText => 'Geriye ne kaldı?';

  @override
  String get homePlanStateDone => 'Tamam';

  @override
  String get homePlanStateWaiting => 'Yanıt bekleniyor';

  @override
  String get homePlanStateNotYet => 'Henüz değil';

  @override
  String get homePlanStatePartial => 'Kısmen yapıldı';

  @override
  String get homePlanStateCant => 'Yapamadı';

  @override
  String get scanEmptyPhotosLine => 'Şimdilik ücretsiz fotoğraf hakkın bitti. Bir fotoğraf için reklam izle.';

  @override
  String get psZadRingTitle => 'Zad alarmları kendi çalsın';

  @override
  String get psZadRingDesc => 'Uygulama kapalıyken alarm veya zamanlayıcı istediğinde Zad kendisi çalar. Kapatırsan sadece bildirim gelir. İlaç dozları, sahur ve acil çağrı çalmaya devam eder.';

  @override
  String get anPeriodWeek => 'Hafta';

  @override
  String get anPeriodMonth => 'Ay';

  @override
  String get anPeriodQuarter => '3 ay';

  @override
  String anRange(String from, String to) {
    return '$from - $to';
  }

  @override
  String get anStateFallback => 'Ne kadar çok kaydedersen resim o kadar netleşir';

  @override
  String get anAreaMoney => 'Para';

  @override
  String get anAreaHouse => 'Ev';

  @override
  String get anAreaHealth => 'Sağlık';

  @override
  String get anAreaFamily => 'Aile';

  @override
  String get anAreaZad => 'Zad';

  @override
  String get anCaptionWeek => 'Son 7 günde kaydedilen';

  @override
  String get anCaptionMonth => 'Son 30 günde kaydedilen';

  @override
  String get anCaptionQuarter => 'Son 3 ayda kaydedilen';

  @override
  String anCaptionSpan(String from, String to) {
    return '$from - $to haftası';
  }

  @override
  String anCaptionDay(String weekday, String date) {
    return '$weekday $date';
  }

  @override
  String anPillUp(int pct) {
    return 'Öncekinden %$pct fazla';
  }

  @override
  String anPillDown(int pct) {
    return 'Öncekinden %$pct az';
  }

  @override
  String anPrev(String weekly) {
    String _temp0 = intl.Intl.selectLogic(
      weekly,
      {
        'yes': 'Önceki hafta',
        'other': 'Önceki gün',
      },
    );
    return '$_temp0';
  }

  @override
  String anNext(String weekly) {
    String _temp0 = intl.Intl.selectLogic(
      weekly,
      {
        'yes': 'Sonraki hafta',
        'other': 'Sonraki gün',
      },
    );
    return '$_temp0';
  }

  @override
  String get anHintLit => 'Yanan günler bu bulgunun günleri';

  @override
  String get anHintPicked => 'Tüm döneme dönmek için güne tekrar dokun';

  @override
  String anHintIdle(String weekly) {
    String _temp0 = intl.Intl.selectLogic(
      weekly,
      {
        'yes': 'O hafta olanları görmek için bir haftaya dokun',
        'other': 'O gün olanları görmek için bir güne dokun',
      },
    );
    return '$_temp0';
  }

  @override
  String get anPlotLabel => 'Gün gün grafik';

  @override
  String get anPlotAll => 'Tüm dönem';

  @override
  String get anBeforeStart => 'Sen başlamadan önce';

  @override
  String anTopDay(String date, String amount) {
    return 'En pahalı gün $date: $amount';
  }

  @override
  String get anNoExpenseYet => 'İlk harcamanı kaydet';

  @override
  String anPerDay(String amount) {
    return 'Günde $amount';
  }

  @override
  String anWas(int value) {
    return 'önce $value';
  }

  @override
  String anTrips(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count alışveriş',
    );
    return '$_temp0';
  }

  @override
  String anInTrips(String trips) {
    return '${trips}te';
  }

  @override
  String get anScanReceipt => 'Market fişini çek';

  @override
  String anItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ürün',
    );
    return '$_temp0';
  }

  @override
  String anDosesOfTotal(int taken, int due) {
    return '$due dozdan $taken kayıtlı';
  }

  @override
  String get anNoDosesRecorded => 'Kayıtlı doz yok';

  @override
  String anVisits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count randevu',
    );
    return '$_temp0';
  }

  @override
  String get anNoVisits => 'Randevu yok';

  @override
  String anTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count görev',
    );
    return '$_temp0';
  }

  @override
  String anZadDays(String days) {
    return '${days}de';
  }

  @override
  String anActiveDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gün',
    );
    return '$_temp0';
  }

  @override
  String get anZadNothingYet => 'Henüz bir şey yapmadı';

  @override
  String anActs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count iş',
    );
    return '$_temp0';
  }

  @override
  String get anNoExpense => 'Kayıtlı harcama yok';

  @override
  String get anNoPurchases => 'Fişli alışveriş yok';

  @override
  String get anAllDoses => 'Tüm dozlar kaydedildi';

  @override
  String anDosesUnrecorded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count doz kaydedilmedi',
    );
    return '$_temp0';
  }

  @override
  String get anNoDoses => 'Doz yok';

  @override
  String anOf(int taken, int due) {
    return '$taken / $due';
  }

  @override
  String anTasksDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count görev bitti',
    );
    return '$_temp0';
  }

  @override
  String get anNoFamily => 'Randevu ya da görev yok';

  @override
  String get anZadSorted => 'Kaydetti ve düzenledi';

  @override
  String get anZadIdle => 'Bir şey yapmadı';

  @override
  String get anListSep => ', ';

  @override
  String get anFindingsTitle => 'Zad\'ın buldukları';

  @override
  String get anShowDays => 'Bu günleri göster';

  @override
  String get anResetPlot => 'Grafiği sıfırla';

  @override
  String get anAskZad => 'Zad\'a sor';

  @override
  String anAskFinding(String finding) {
    return '$finding. Bunu biraz daha anlat.';
  }

  @override
  String anMore(int count) {
    return 'Kalanı göster ($count)';
  }

  @override
  String anPeakTitle(String day) {
    return 'Haftanın en pahalı günü $day';
  }

  @override
  String anPeakSay(String day, num ratio) {
    String _temp0 = intl.Intl.pluralLogic(
      ratio,
      locale: localeName,
      other: '$ratio katı',
    );
    return '$day harcaması diğer günlerin $_temp0';
  }

  @override
  String get anOtherDays => 'Diğer günler';

  @override
  String anDearTitle(String date, int pct) {
    return '$date tek başına harcamanın %$pct kadarını aldı';
  }

  @override
  String anDearSay(String date, int pct, String top) {
    return '$date tek başına harcamanın %$pct kadarını aldı, en büyüğü $top';
  }

  @override
  String get anThatDay => 'O gün';

  @override
  String get anUsualDay => 'Günlük ortalama';

  @override
  String get anPaydayTitle => 'Maaştan sonraki ilk hafta en pahalısı';

  @override
  String anPaydaySay(num ratio) {
    String _temp0 = intl.Intl.pluralLogic(
      ratio,
      locale: localeName,
      other: '$ratio katı',
    );
    return 'Maaştan sonraki ilk haftanın harcaması kalanın $_temp0';
  }

  @override
  String get anFirstWeek => 'İlk hafta';

  @override
  String get anLater => 'Sonrası';

  @override
  String anCategoryNew(String category) {
    return '$category harcaması bu dönem yeni';
  }

  @override
  String anCategoryGone(String category) {
    return 'Bu dönem $category harcaması yok';
  }

  @override
  String anCategoryUp(String category, int pct) {
    return '$category harcaması %$pct arttı';
  }

  @override
  String anCategoryDown(String category, int pct) {
    return '$category harcaması %$pct azaldı';
  }

  @override
  String anOnPrevious(String sentence) {
    return 'Önceki döneme göre $sentence';
  }

  @override
  String get anThisPeriod => 'Bu dönem';

  @override
  String get anPreviousPeriod => 'Önceki dönem';

  @override
  String anPlaceTitle(String place) {
    return 'En çok gittiğin yer: $place';
  }

  @override
  String anPlaceSay(String place, String times, String amount) {
    return '$place: $times, her seferinde yaklaşık $amount';
  }

  @override
  String anPlaceTotal(String amount) {
    return 'Toplam $amount';
  }

  @override
  String anTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kez',
    );
    return '$_temp0';
  }

  @override
  String anPriceSay(String item, int pct) {
    return '$item %$pct pahalandı';
  }

  @override
  String anPriceSayLast(String item, int pct) {
    return '$item son alışından beri %$pct pahalandı';
  }

  @override
  String anOnDate(String date) {
    return '$date günü';
  }

  @override
  String get anSmallTitle => 'Az şey için çok alışveriş';

  @override
  String anSmallSay(int small, String trips) {
    return '$trips içinden $small tanesi en fazla 3 ürün içindi';
  }

  @override
  String anTripsOf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count alışveriş',
    );
    return '$_temp0';
  }

  @override
  String get anSmallTrips => 'Küçük alışveriş';

  @override
  String get anBigTrips => 'Büyük alışveriş';

  @override
  String get anVisitsTitle => 'Randevu günleri daha pahalı';

  @override
  String anVisitsSay(num ratio) {
    String _temp0 = intl.Intl.pluralLogic(
      ratio,
      locale: localeName,
      other: '$ratio katı',
    );
    return 'Randevu gününün harcaması diğer günlerin $_temp0';
  }

  @override
  String get anWithVisit => 'Randevulu';

  @override
  String get anWithoutVisit => 'Randevusuz';

  @override
  String get anBusyTitle => 'Yoğun günlerde daha az doz kaydediliyor';

  @override
  String anBusySay(int pct) {
    return 'Dışarıda geçen günlerde dozların yalnızca %$pct kadarı kaydediliyor';
  }

  @override
  String get anBusyDays => 'Dışarıda';

  @override
  String get anHomeDays => 'Evde';

  @override
  String anThrown(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count şey',
    );
    return '$_temp0';
  }

  @override
  String anWasteTitle(String things) {
    return '$things çöpe gitti';
  }

  @override
  String anWasteSay(String things, String names) {
    return '$things çöpe gitti: $names';
  }

  @override
  String get anHoursTitle => 'Ne zaman harcıyorsun';

  @override
  String get anMorning => 'Sabah';

  @override
  String get anNoon => 'Öğle';

  @override
  String get anEvening => 'Akşam';

  @override
  String get anNight => 'Gece';

  @override
  String anCellLabel(String day, String slot, String amount) {
    return '$day $slot, $amount';
  }

  @override
  String anCellName(String day, String slot) {
    return '$day $slot';
  }

  @override
  String anCellSum(String name, String amount) {
    return '$name: $amount';
  }

  @override
  String anCellRest(String times, String top) {
    return ', $times, en çok $top.';
  }

  @override
  String anOnce(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kez',
    );
    return '$_temp0';
  }

  @override
  String get anCellEmpty => ': kayıtlı harcama yok.';

  @override
  String get anCellNone => 'Harcama yok';

  @override
  String get anLess => 'Az';

  @override
  String anMoreSince(String date) {
    return 'Çok, $date tarihinden beri';
  }

  @override
  String get anCategoriesTitle => 'Para nereye gitti';

  @override
  String anPlaceIn(String place, String amount, String times) {
    return '$place $amount, $times';
  }

  @override
  String get anNeedsFirst => 'Zad daha çok şey bulsun diye';

  @override
  String get anNeedsLater => 'Hâlâ bilmem gerekenler';

  @override
  String anNeedExpenses(String days) {
    return '$days daha harcama kaydet';
  }

  @override
  String anDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count gün',
    );
    return '$_temp0';
  }

  @override
  String get anNeedExpensesWhy => 'Haftanın hangi günü daha pahalı, öğreneyim';

  @override
  String anNeedReceipts(String receipts) {
    return '$receipts daha çek';
  }

  @override
  String anReceipts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fiş',
    );
    return '$_temp0';
  }

  @override
  String get anNeedReceiptsWhy => 'Neyin pahalandığını söyleyeyim';

  @override
  String anNeedDoses(String days) {
    return '$days daha ilaç kaydet';
  }

  @override
  String get anNeedDosesWhy => 'Dozların ne zaman kaydedilip ne zaman kaydedilmediğini göreyim';

  @override
  String anNeedLabels(String expenses) {
    return '$expenses türsüz';
  }

  @override
  String anExpenses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count harcama',
    );
    return '$_temp0';
  }

  @override
  String get anNeedLabelsWhy => 'Türünü seç, analiz daha doğru olsun';

  @override
  String get anReportsTitle => 'Raporlar';

  @override
  String get anReportMonthly => 'Aylık rapor';

  @override
  String get anReportMonthlyBody => 'Göndereceğin ya da saklayacağın bir PDF';

  @override
  String get anReportPeriod => 'Bir dönemin raporu';

  @override
  String get anReportPeriodBody => 'Günleri, kişiyi ve konuyu seç';

  @override
  String get anReportStress => 'Gelir durursa';

  @override
  String get anReportStressBody => 'Elindeki kaç gün yeter';

  @override
  String get anReportAi => 'Zad\'ın ay hakkındaki görüşü';

  @override
  String get anReportAiBody => 'Zad rakamları okuyup düşüncesini yazar';

  @override
  String get anAskAll => 'Gördüklerini Zad\'a sor';

  @override
  String get anOffline => 'Analiz şu an gelmiyor. Bunlar yalnızca bu telefonun rakamları.';

  @override
  String get anRetry => 'Tekrar dene';

  @override
  String get brainGroupHome => 'Evin ve ailen';

  @override
  String get brainGroupKnows => 'Zad seni ne kadar tanıyor';

  @override
  String get brainGroupWork => 'Zad\'ın işleri';

  @override
  String anSince(String date) {
    return '$date gününden beri harcamalarına göre';
  }

  @override
  String anCellTimes(String times) {
    return ', $times.';
  }

  @override
  String get psSoundPickerUnavailable => 'Bu telefonda zil sesi seçici yok. Zad zil sesini bırakıp “Alarmı dene”ye dokun.';

  @override
  String get psSoundSilentNotAllowed => 'Alarmın bir sesi olmalı. Başka bir ses seçmek için “Değiştir”e veya “Zad zil sesini kullan”a dokun.';

  @override
  String get psSoundRefused => 'Telefonun bu sesi kullanamadı, Zad zil sesine döndük. “Değiştir”e dokunup telefonun seslerinden seç.';

  @override
  String get psSoundNotifsOff => 'Zad bildirimleri kapalı, alarm çalamaz. Açmak için “Etkinleştir”e dokun.';

  @override
  String get psSoundUnavailable => 'Alarm ayarları şu an hazır değil. Sayfayı kapatıp tekrar aç.';

  @override
  String salaryAskTitle(String amount) {
    return '$amount geldi. Bu maaşınız mı?';
  }

  @override
  String salaryAskBody(String day) {
    return 'Evetse, ayınız $day. günde başlar.';
  }

  @override
  String get salaryAskYes => 'Evet, ayı başlat';

  @override
  String get salaryAskNo => 'Hayır, maaş değil';

  @override
  String salaryAskDone(String day) {
    return 'Tamam, ayınız $day. günde başladı.';
  }

  @override
  String get salaryAskFailed => 'Gönderilemedi. Birazdan tekrar deneyin.';

  @override
  String get dayPlanTitle => 'Bugünün planı';

  @override
  String get dayPlanLocked => 'Paketin bitti: bir reklam izle, planı tamamlayalım';

  @override
  String get dayPlanAgree => 'Onayla';

  @override
  String get dayPlanRecommended => 'Önerilen';

  @override
  String get dayPlanDone => 'Tamam, plan kaydedildi';

  @override
  String get dayPlanToday => 'Bugün';

  @override
  String get dayPlanTomorrow => 'Yarın';

  @override
  String get dayPlanTitleTomorrow => 'Yarının planı';
}
