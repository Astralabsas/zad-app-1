import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'zad_l10n_ar.dart';
import 'zad_l10n_en.dart';
import 'zad_l10n_tr.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of ZadL10n
/// returned by `ZadL10n.of(context)`.
///
/// Applications need to include `ZadL10n.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'generated/zad_l10n.dart';
///
/// return MaterialApp(
///   localizationsDelegates: ZadL10n.localizationsDelegates,
///   supportedLocales: ZadL10n.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the ZadL10n.supportedLocales
/// property.
abstract class ZadL10n {
  ZadL10n(String locale) : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static ZadL10n of(BuildContext context) {
    return Localizations.of<ZadL10n>(context, ZadL10n)!;
  }

  static const LocalizationsDelegate<ZadL10n> delegate = _ZadL10nDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('ar', 'SA'),
    Locale('en'),
    Locale('tr')
  ];

  /// Said once when Google Play holds a purchase made by another Zad account on this phone
  ///
  /// In ar, this message translates to:
  /// **'فيه شراء من Google Play اتعمل من حساب زاد تاني. ادخل بالحساب اللي دفعت منه عشان يتفعّل.'**
  String get purchaseOtherAccount;

  /// The app's name, in the task switcher.
  ///
  /// In ar, this message translates to:
  /// **'زاد'**
  String get appTitle;

  /// First line under the wordmark on the launch moment.
  ///
  /// In ar, this message translates to:
  /// **'تدبير ذكي لبيت هادئ'**
  String get splashSlogan;

  /// Second line on the launch moment: the privacy promise.
  ///
  /// In ar, this message translates to:
  /// **'خصوصية بياناتك أولوية، دائماً'**
  String get splashPrivacy;

  /// Settings: the section that picks the app's language.
  ///
  /// In ar, this message translates to:
  /// **'اللغة'**
  String get settingsLanguageSection;

  /// Language choice: follow the phone's language.
  ///
  /// In ar, this message translates to:
  /// **'زي الموبايل'**
  String get languageSystem;

  /// Language choice: Arabic. Always written in Arabic.
  ///
  /// In ar, this message translates to:
  /// **'العربية'**
  String get languageArabic;

  /// Language choice: English. Always written in English.
  ///
  /// In ar, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// Settings: shown under the language picker while the English translation is incomplete.
  ///
  /// In ar, this message translates to:
  /// **'الإنجليزي لسه بيتترجم — شاشات كتير هتفضل عربي لحد ما يخلص.'**
  String get languageEnglishPreview;

  /// No description provided for @languageTurkish.
  ///
  /// In ar, this message translates to:
  /// **'Türkçe'**
  String get languageTurkish;

  /// No description provided for @languageTurkishPreview.
  ///
  /// In ar, this message translates to:
  /// **'التركي لسه جديد — شاشات كتير هتفضل عربي لحد ما يخلص.'**
  String get languageTurkishPreview;

  /// Login: the line under the logo.
  ///
  /// In ar, this message translates to:
  /// **'تدبير ذكي لبيت هادئ'**
  String get authTagline;

  /// Login: the sign-in title, and the link back to it.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الدخول'**
  String get authSignInTitle;

  /// No description provided for @authSignInSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أدخل بريدك الإلكتروني وكلمة المرور'**
  String get authSignInSubtitle;

  /// Login: the email field's label.
  ///
  /// In ar, this message translates to:
  /// **'البريد الإلكتروني'**
  String get authEmail;

  /// No description provided for @authPassword.
  ///
  /// In ar, this message translates to:
  /// **'كلمة المرور'**
  String get authPassword;

  /// Tooltip on the eye icon.
  ///
  /// In ar, this message translates to:
  /// **'إظهار/إخفاء كلمة المرور'**
  String get authTogglePassword;

  /// No description provided for @authForgotPassword.
  ///
  /// In ar, this message translates to:
  /// **'نسيت كلمة المرور؟'**
  String get authForgotPassword;

  /// Login: the main button.
  ///
  /// In ar, this message translates to:
  /// **'دخول'**
  String get authSignInButton;

  /// Followed by the sign-up link; keep the trailing space.
  ///
  /// In ar, this message translates to:
  /// **'ليس لديك حساب؟ '**
  String get authNoAccount;

  /// No description provided for @authSignUpNow.
  ///
  /// In ar, this message translates to:
  /// **'سجل الآن'**
  String get authSignUpNow;

  /// No description provided for @authResetTitle.
  ///
  /// In ar, this message translates to:
  /// **'استعادة كلمة المرور'**
  String get authResetTitle;

  /// No description provided for @authResetBody.
  ///
  /// In ar, this message translates to:
  /// **'أدخل بريدك الإلكتروني. سنرسل لك رابطاً لاستعادة كلمة المرور.'**
  String get authResetBody;

  /// No description provided for @authResetSent.
  ///
  /// In ar, this message translates to:
  /// **'تم إرسال الرابط بنجاح!'**
  String get authResetSent;

  /// No description provided for @authNewPasswordTitle.
  ///
  /// In ar, this message translates to:
  /// **'كلمة سر جديدة'**
  String get authNewPasswordTitle;

  /// No description provided for @authNewPasswordBody.
  ///
  /// In ar, this message translates to:
  /// **'اكتب كلمة السر الجديدة لحسابك.'**
  String get authNewPasswordBody;

  /// No description provided for @authNewPasswordSave.
  ///
  /// In ar, this message translates to:
  /// **'احفظ'**
  String get authNewPasswordSave;

  /// No description provided for @authNewPasswordDone.
  ///
  /// In ar, this message translates to:
  /// **'اتغيرت كلمة السر.'**
  String get authNewPasswordDone;

  /// No description provided for @commonClose.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get commonClose;

  /// No description provided for @commonSend.
  ///
  /// In ar, this message translates to:
  /// **'إرسال'**
  String get commonSend;

  /// Terms dialog: refuse.
  ///
  /// In ar, this message translates to:
  /// **'رفض'**
  String get authTermsDecline;

  /// No description provided for @authTermsAccept.
  ///
  /// In ar, this message translates to:
  /// **'موافق ومتابعة'**
  String get authTermsAccept;

  /// Sign-up: the market field.
  ///
  /// In ar, this message translates to:
  /// **'البلد'**
  String get authCountry;

  /// No description provided for @authPickCountry.
  ///
  /// In ar, this message translates to:
  /// **'اختار بلدك'**
  String get authPickCountry;

  /// Sign-up: the title and the main button.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء حساب'**
  String get authSignUpTitle;

  /// No description provided for @authSignUpSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أدخل بياناتك للمتابعة'**
  String get authSignUpSubtitle;

  /// No description provided for @authName.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستخدم'**
  String get authName;

  /// An example name in the name field.
  ///
  /// In ar, this message translates to:
  /// **'محمد أحمد'**
  String get authNameHint;

  /// Followed by the terms link; keep the trailing space.
  ///
  /// In ar, this message translates to:
  /// **'أوافق على '**
  String get authAgreeTo;

  /// No description provided for @authTermsLink.
  ///
  /// In ar, this message translates to:
  /// **'الشروط وسياسة الخصوصية'**
  String get authTermsLink;

  /// No description provided for @authSignUpDone.
  ///
  /// In ar, this message translates to:
  /// **'تم التسجيل بنجاح! جاري التوجيه...'**
  String get authSignUpDone;

  /// Followed by the sign-in link; keep the trailing space.
  ///
  /// In ar, this message translates to:
  /// **'لديك حساب بالفعل؟ '**
  String get authHaveAccount;

  /// No description provided for @authSignOut.
  ///
  /// In ar, this message translates to:
  /// **'اخرج من الحساب'**
  String get authSignOut;

  /// No description provided for @authSignOutTitle.
  ///
  /// In ar, this message translates to:
  /// **'تخرج من الحساب؟'**
  String get authSignOutTitle;

  /// No description provided for @authSignOutBody.
  ///
  /// In ar, this message translates to:
  /// **'هنحتاج تدخل تاني عشان توصل لحساباتك.'**
  String get authSignOutBody;

  /// No description provided for @commonWait.
  ///
  /// In ar, this message translates to:
  /// **'استنى'**
  String get commonWait;

  /// No description provided for @adInlineLabel.
  ///
  /// In ar, this message translates to:
  /// **'إعلان'**
  String get adInlineLabel;

  /// Sign-out dialog: the confirming button.
  ///
  /// In ar, this message translates to:
  /// **'اخرج'**
  String get authSignOutConfirm;

  /// No description provided for @authErrorInvalidCredentials.
  ///
  /// In ar, this message translates to:
  /// **'الإيميل أو كلمة السر مش مظبوطة.'**
  String get authErrorInvalidCredentials;

  /// No description provided for @authErrorEmailTaken.
  ///
  /// In ar, this message translates to:
  /// **'الإيميل ده مسجّل قبل كده. جرّب تدخل بيه، أو غيّر كلمة السر.'**
  String get authErrorEmailTaken;

  /// No description provided for @authErrorWeakPassword.
  ///
  /// In ar, this message translates to:
  /// **'كلمة السر قصيرة — خليها ٦ حروف على الأقل.'**
  String get authErrorWeakPassword;

  /// No description provided for @authErrorInvalidEmail.
  ///
  /// In ar, this message translates to:
  /// **'الإيميل ده شكله مش مظبوط.'**
  String get authErrorInvalidEmail;

  /// No description provided for @authErrorEmailNotConfirmed.
  ///
  /// In ar, this message translates to:
  /// **'لسه محتاج تأكّد الإيميل. بصّ في رسايلك على اللينك اللي بعتناه.'**
  String get authErrorEmailNotConfirmed;

  /// No description provided for @authErrorRateLimited.
  ///
  /// In ar, this message translates to:
  /// **'جرّبت مرات كتير في وقت قصير. استنى شوية وحاول تاني.'**
  String get authErrorRateLimited;

  /// No description provided for @authErrorSignupDisabled.
  ///
  /// In ar, this message translates to:
  /// **'التسجيل مقفول دلوقتي.'**
  String get authErrorSignupDisabled;

  /// No description provided for @authErrorUserBanned.
  ///
  /// In ar, this message translates to:
  /// **'الحساب ده موقوف.'**
  String get authErrorUserBanned;

  /// No description provided for @authErrorOffline.
  ///
  /// In ar, this message translates to:
  /// **'مفيش اتصال بالنت — الدخول محتاج نت.'**
  String get authErrorOffline;

  /// No description provided for @authErrorServer.
  ///
  /// In ar, this message translates to:
  /// **'الخدمة مش بتردّ دلوقتي. حاول تاني بعد شوية.'**
  String get authErrorServer;

  /// No description provided for @authErrorUnknown.
  ///
  /// In ar, this message translates to:
  /// **'حصل خطأ مش متوقع. حاول تاني.'**
  String get authErrorUnknown;

  /// Sign-out dialog when writes are still waiting to be sent.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{فيه {count} عملية لسه ما اتبعتش للسيرفر. لو خرجت دلوقتي مش هتتبعت. الأحسن تستنى لما النت يرجع.} other{فيه {count} عمليات لسه ما اتبعتش للسيرفر. لو خرجت دلوقتي مش هتتبعت. الأحسن تستنى لما النت يرجع.}}'**
  String authSignOutPending(int count);

  /// No description provided for @paywallBasicTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأساسية (Basic)'**
  String get paywallBasicTitle;

  /// No description provided for @paywallBasicBadge.
  ///
  /// In ar, this message translates to:
  /// **'الأكثر اقتصاداً'**
  String get paywallBasicBadge;

  /// No description provided for @paywallBasicPerkNoAds.
  ///
  /// In ar, this message translates to:
  /// **'من غير إعلانات خالص'**
  String get paywallBasicPerkNoAds;

  /// No description provided for @paywallBasicPerkAttempts.
  ///
  /// In ar, this message translates to:
  /// **'300 محاولة في الشهر (حوالي 10 في اليوم)'**
  String get paywallBasicPerkAttempts;

  /// No description provided for @paywallBasicPerkPriority.
  ///
  /// In ar, this message translates to:
  /// **'مكانك محجوز وقت الزحمة، وزاد بيفتكر كلامكم أطول'**
  String get paywallBasicPerkPriority;

  /// No description provided for @paywallBasicPerkTelegram.
  ///
  /// In ar, this message translates to:
  /// **'صور وفويس في بوت تليجرام'**
  String get paywallBasicPerkTelegram;

  /// No description provided for @paywallPlusTitle.
  ///
  /// In ar, this message translates to:
  /// **'المتقدمة (Plus)'**
  String get paywallPlusTitle;

  /// No description provided for @paywallPlusBadge.
  ///
  /// In ar, this message translates to:
  /// **'الأكثر شعبية'**
  String get paywallPlusBadge;

  /// No description provided for @paywallAllBasicPerks.
  ///
  /// In ar, this message translates to:
  /// **'كل مزايا الأساسية'**
  String get paywallAllBasicPerks;

  /// No description provided for @paywallPlusPerkAttempts.
  ///
  /// In ar, this message translates to:
  /// **'1000 محاولة في الشهر (حوالي 33 في اليوم)'**
  String get paywallPlusPerkAttempts;

  /// No description provided for @paywallPlusPerkDaily.
  ///
  /// In ar, this message translates to:
  /// **'تكفي مسح فواتير وتحليل عميق كل يوم'**
  String get paywallPlusPerkDaily;

  /// No description provided for @paywallFamilyTitle.
  ///
  /// In ar, this message translates to:
  /// **'العيلة (Family)'**
  String get paywallFamilyTitle;

  /// No description provided for @paywallFamilyBadge.
  ///
  /// In ar, this message translates to:
  /// **'أكبر رصيد'**
  String get paywallFamilyBadge;

  /// No description provided for @paywallFamilyPerkAttempts.
  ///
  /// In ar, this message translates to:
  /// **'2500 محاولة في الشهر (حوالي 83 في اليوم)'**
  String get paywallFamilyPerkAttempts;

  /// No description provided for @paywallFamilyPerkHeavy.
  ///
  /// In ar, this message translates to:
  /// **'لأكتر حد بيعتمد على زاد في البيت'**
  String get paywallFamilyPerkHeavy;

  /// No description provided for @paywallNoPlayTitle.
  ///
  /// In ar, this message translates to:
  /// **'Google Play مش متاح'**
  String get paywallNoPlayTitle;

  /// No description provided for @paywallNoPlayBody.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراك بيتم من Google Play. لو زاد متثبت من ملف مش من المتجر، نزّله من Google Play وبعدين اشترك من هنا.'**
  String get paywallNoPlayBody;

  /// No description provided for @paywallNotOnPlayTitle.
  ///
  /// In ar, this message translates to:
  /// **'الباقة لسه مش على المتجر'**
  String get paywallNotOnPlayTitle;

  /// No description provided for @paywallNotOnPlayBody.
  ///
  /// In ar, this message translates to:
  /// **'الباقة دي لسه ماتفعّلتش على Google Play. جرّب تاني قريب.'**
  String get paywallNotOnPlayBody;

  /// No description provided for @paywallFailedTitle.
  ///
  /// In ar, this message translates to:
  /// **'مقدرناش نفتح Google Play'**
  String get paywallFailedTitle;

  /// No description provided for @paywallFailedBody.
  ///
  /// In ar, this message translates to:
  /// **'حصلت مشكلة وإحنا بنفتح الدفع. اتأكد من النت وجرّب تاني.'**
  String get paywallFailedBody;

  /// No description provided for @commonOk.
  ///
  /// In ar, this message translates to:
  /// **'تمام'**
  String get commonOk;

  /// No description provided for @paywallTitle.
  ///
  /// In ar, this message translates to:
  /// **'اشتراكات زاد بريميوم (Zad VIP)'**
  String get paywallTitle;

  /// No description provided for @paywallHeadline.
  ///
  /// In ar, this message translates to:
  /// **'اختر خطة زاد المناسبة لعائلتك'**
  String get paywallHeadline;

  /// No description provided for @paywallSubhead.
  ///
  /// In ar, this message translates to:
  /// **'من غير إعلانات، برصيد محاولات أكبر، ومكان محجوز وقت الزحمة — والدفع عبر متجر Google Play الرسمي.'**
  String get paywallSubhead;

  /// No description provided for @paywallSafePayment.
  ///
  /// In ar, this message translates to:
  /// **'دفع آمن ومحمي'**
  String get paywallSafePayment;

  /// No description provided for @paywallBillingNote.
  ///
  /// In ar, this message translates to:
  /// **'يتم الدفع وتجديد الاشتراك بأمان عبر حساب Google Play الخاص بك، مع إمكانية الإلغاء في أي وقت من متجر التطبيقات.'**
  String get paywallBillingNote;

  /// No description provided for @paywallStayFree.
  ///
  /// In ar, this message translates to:
  /// **'أو كمّل على المجاني'**
  String get paywallStayFree;

  /// No description provided for @paywallFreeTerms.
  ///
  /// In ar, this message translates to:
  /// **'كل ساعتين: ٢٠ رسالة و٣ أسئلة صوتية وصورتين، وتسجيل المصاريف مجاني دايماً. التحليل العميق بـ٣ رسايل.'**
  String get paywallFreeTerms;

  /// No description provided for @paywallFromPlay.
  ///
  /// In ar, this message translates to:
  /// **'من Google Play'**
  String get paywallFromPlay;

  /// No description provided for @paywallAutoRenew.
  ///
  /// In ar, this message translates to:
  /// **'اشتراك شهري تجديد تلقائي'**
  String get paywallAutoRenew;

  /// The buy button.
  ///
  /// In ar, this message translates to:
  /// **'اشترك في {plan} عبر Google Play'**
  String paywallSubscribeTo(String plan);

  /// Under a plan's name.
  ///
  /// In ar, this message translates to:
  /// **'{count} محاولة في الشهر'**
  String paywallAttemptsPerMonth(int count);

  /// No description provided for @paywallPeriodMonthly.
  ///
  /// In ar, this message translates to:
  /// **'شهري'**
  String get paywallPeriodMonthly;

  /// No description provided for @paywallPeriodYearly.
  ///
  /// In ar, this message translates to:
  /// **'سنوي'**
  String get paywallPeriodYearly;

  /// No description provided for @paywallAutoRenewYearly.
  ///
  /// In ar, this message translates to:
  /// **'اشتراك سنوي تجديد تلقائي'**
  String get paywallAutoRenewYearly;

  /// Play's formatted price, per year.
  ///
  /// In ar, this message translates to:
  /// **'{price} في السنة'**
  String paywallPricePerYear(String price);

  /// Play's formatted price, per month.
  ///
  /// In ar, this message translates to:
  /// **'{price} في الشهر'**
  String paywallPricePerMonth(String price);

  /// Premium world state line when the customer is on a paid plan.
  ///
  /// In ar, this message translates to:
  /// **'خطتك دلوقتي: {plan}'**
  String paywallStatePlan(String plan);

  /// Premium world state line on the free plan or when the plan is unknown.
  ///
  /// In ar, this message translates to:
  /// **'اختار الباقة اللي تناسب بيتك'**
  String get paywallStateInvite;

  /// No description provided for @navHome.
  ///
  /// In ar, this message translates to:
  /// **'الرئيسية'**
  String get navHome;

  /// No description provided for @navMoney.
  ///
  /// In ar, this message translates to:
  /// **'فلوسي'**
  String get navMoney;

  /// No description provided for @navHomeStock.
  ///
  /// In ar, this message translates to:
  /// **'بيتي'**
  String get navHomeStock;

  /// No description provided for @navMore.
  ///
  /// In ar, this message translates to:
  /// **'المزيد'**
  String get navMore;

  /// No description provided for @navFamily.
  ///
  /// In ar, this message translates to:
  /// **'العائلة'**
  String get navFamily;

  /// No description provided for @navMyFamily.
  ///
  /// In ar, this message translates to:
  /// **'عيلتي'**
  String get navMyFamily;

  /// No description provided for @navVoiceAssistant.
  ///
  /// In ar, this message translates to:
  /// **'زاد — المساعد الصوتي'**
  String get navVoiceAssistant;

  /// No description provided for @navCamera.
  ///
  /// In ar, this message translates to:
  /// **'تصوير الفواتير والمنتجات'**
  String get navCamera;

  /// No description provided for @pulseOneSaved.
  ///
  /// In ar, this message translates to:
  /// **'حاجة واحدة محفوظة'**
  String get pulseOneSaved;

  /// No description provided for @pulseTwoSaved.
  ///
  /// In ar, this message translates to:
  /// **'حاجتين محفوظين'**
  String get pulseTwoSaved;

  /// No description provided for @pulseFewSaved.
  ///
  /// In ar, this message translates to:
  /// **'{n} حاجات محفوظة'**
  String pulseFewSaved(int n);

  /// No description provided for @pulseManySaved.
  ///
  /// In ar, this message translates to:
  /// **'{n} حاجة محفوظة'**
  String pulseManySaved(int n);

  /// No description provided for @pulseOffline.
  ///
  /// In ar, this message translates to:
  /// **'مفيش نت — {what} وهتتبعت أول ما النت يرجع'**
  String pulseOffline(String what);

  /// No description provided for @pulseThinking.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيفكر…'**
  String get pulseThinking;

  /// No description provided for @pulseSyncing.
  ///
  /// In ar, this message translates to:
  /// **'بنزامن…'**
  String get pulseSyncing;

  /// No description provided for @authPreparingAccount.
  ///
  /// In ar, this message translates to:
  /// **'بنجهّز حسابك…'**
  String get authPreparingAccount;

  /// No description provided for @shareTooLarge.
  ///
  /// In ar, this message translates to:
  /// **'الملف أكبر من إن زاد يقراه مرة واحدة — ابعته أصغر'**
  String get shareTooLarge;

  /// No description provided for @shareUnsupported.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيقرا الكلام والصور وملفات PDF وCSV بس'**
  String get shareUnsupported;

  /// No description provided for @shareUnreadable.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أفتح اللي اتشارك — جرّب تبعته تاني'**
  String get shareUnreadable;

  /// No description provided for @shareWhatImage.
  ///
  /// In ar, this message translates to:
  /// **'الصورة دي إيه؟'**
  String get shareWhatImage;

  /// No description provided for @shareWhatImageHint.
  ///
  /// In ar, this message translates to:
  /// **'زاد هيقراها ويوريك اللي لقاه قبل ما يسجل أي حاجة'**
  String get shareWhatImageHint;

  /// No description provided for @shareReceipt.
  ///
  /// In ar, this message translates to:
  /// **'فاتورة شرا'**
  String get shareReceipt;

  /// No description provided for @shareStatement.
  ///
  /// In ar, this message translates to:
  /// **'كشف حساب'**
  String get shareStatement;

  /// No description provided for @drawerCompanion.
  ///
  /// In ar, this message translates to:
  /// **'رفيق زاد'**
  String get drawerCompanion;

  /// No description provided for @drawerBrain.
  ///
  /// In ar, this message translates to:
  /// **'عقل زاد'**
  String get drawerBrain;

  /// No description provided for @drawerAppointments.
  ///
  /// In ar, this message translates to:
  /// **'مواعيدي'**
  String get drawerAppointments;

  /// No description provided for @drawerPlaces.
  ///
  /// In ar, this message translates to:
  /// **'أماكني'**
  String get drawerPlaces;

  /// No description provided for @drawerObligations.
  ///
  /// In ar, this message translates to:
  /// **'التزاماتي'**
  String get drawerObligations;

  /// No description provided for @drawerPlans.
  ///
  /// In ar, this message translates to:
  /// **'باقات زاد الشهرية'**
  String get drawerPlans;

  /// No description provided for @drawerShopping.
  ///
  /// In ar, this message translates to:
  /// **'قائمة التسوق'**
  String get drawerShopping;

  /// No description provided for @drawerPharmacy.
  ///
  /// In ar, this message translates to:
  /// **'صيدلية العائلة'**
  String get drawerPharmacy;

  /// No description provided for @drawerMaintenance.
  ///
  /// In ar, this message translates to:
  /// **'صيانة المنزل'**
  String get drawerMaintenance;

  /// No description provided for @drawerDocuments.
  ///
  /// In ar, this message translates to:
  /// **'مستنداتي'**
  String get drawerDocuments;

  /// No description provided for @drawerNearby.
  ///
  /// In ar, this message translates to:
  /// **'العروض والمحلات القريبة'**
  String get drawerNearby;

  /// No description provided for @drawerTips.
  ///
  /// In ar, this message translates to:
  /// **'نصايح زاد'**
  String get drawerTips;

  /// No description provided for @drawerTasbiha.
  ///
  /// In ar, this message translates to:
  /// **'تسبيحة'**
  String get drawerTasbiha;

  /// No description provided for @drawerNotifications.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get drawerNotifications;

  /// No description provided for @drawerAccount.
  ///
  /// In ar, this message translates to:
  /// **'حسابي'**
  String get drawerAccount;

  /// No description provided for @drawerGroupZad.
  ///
  /// In ar, this message translates to:
  /// **'زاد'**
  String get drawerGroupZad;

  /// No description provided for @drawerGroupMoney.
  ///
  /// In ar, this message translates to:
  /// **'الفلوس'**
  String get drawerGroupMoney;

  /// No description provided for @drawerGroupHome.
  ///
  /// In ar, this message translates to:
  /// **'البيت والعيلة'**
  String get drawerGroupHome;

  /// No description provided for @drawerRoomHome.
  ///
  /// In ar, this message translates to:
  /// **'البيت'**
  String get drawerRoomHome;

  /// No description provided for @drawerFamilyMembers.
  ///
  /// In ar, this message translates to:
  /// **'الأفراد'**
  String get drawerFamilyMembers;

  /// No description provided for @drawerReceipt.
  ///
  /// In ar, this message translates to:
  /// **'الإيصال'**
  String get drawerReceipt;

  /// No description provided for @drawerSavings.
  ///
  /// In ar, this message translates to:
  /// **'الادخار'**
  String get drawerSavings;

  /// No description provided for @apptAddCta.
  ///
  /// In ar, this message translates to:
  /// **'سجّل ميعاد'**
  String get apptAddCta;

  /// No description provided for @apptAskZad.
  ///
  /// In ar, this message translates to:
  /// **'قول لزاد'**
  String get apptAskZad;

  /// No description provided for @subsAddFirst.
  ///
  /// In ar, this message translates to:
  /// **'ضيف أول اشتراك'**
  String get subsAddFirst;

  /// No description provided for @drawerAllFeatures.
  ///
  /// In ar, this message translates to:
  /// **'كل المزايا'**
  String get drawerAllFeatures;

  /// No description provided for @placesOrbitHome.
  ///
  /// In ar, this message translates to:
  /// **'البيت'**
  String get placesOrbitHome;

  /// No description provided for @placesOrbitCaption.
  ///
  /// In ar, this message translates to:
  /// **'الأقرب للبيت هو اللي بتروحه أكتر، مش المسافة الحقيقية.'**
  String get placesOrbitCaption;

  /// No description provided for @placesHabitVisits.
  ///
  /// In ar, this message translates to:
  /// **'{count} مرات'**
  String placesHabitVisits(int count);

  /// No description provided for @placesHabitVisitsOn.
  ///
  /// In ar, this message translates to:
  /// **'{count} مرات · غالباً {day}'**
  String placesHabitVisitsOn(int count, String day);

  /// No description provided for @placesOrbitNode.
  ///
  /// In ar, this message translates to:
  /// **'{name}، {count} مرات'**
  String placesOrbitNode(String name, int count);

  /// No description provided for @memoryGraphResetView.
  ///
  /// In ar, this message translates to:
  /// **'رجّع الشبكة مكانها'**
  String get memoryGraphResetView;

  /// No description provided for @drawerGroupMore.
  ///
  /// In ar, this message translates to:
  /// **'أكتر'**
  String get drawerGroupMore;

  /// No description provided for @drawerKidsMode.
  ///
  /// In ar, this message translates to:
  /// **'وضع الأطفال'**
  String get drawerKidsMode;

  /// No description provided for @drawerFullMode.
  ///
  /// In ar, this message translates to:
  /// **'الوضع الكامل'**
  String get drawerFullMode;

  /// No description provided for @shellOpenProfile.
  ///
  /// In ar, this message translates to:
  /// **'اضغط لعرض الملف الشخصي'**
  String get shellOpenProfile;

  /// No description provided for @shellZadUser.
  ///
  /// In ar, this message translates to:
  /// **'مستخدم زاد'**
  String get shellZadUser;

  /// No description provided for @shellHello.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً بيك'**
  String get shellHello;

  /// No description provided for @shellHelloName.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً يا {name}'**
  String shellHelloName(String name);

  /// The companion's name and level on the drawer card.
  ///
  /// In ar, this message translates to:
  /// **'{name} · لفل {level}'**
  String shellCompanionTag(String name, int level);

  /// No description provided for @widgetSeasonTomorrow.
  ///
  /// In ar, this message translates to:
  /// **'بكرة {name}'**
  String widgetSeasonTomorrow(String name);

  /// No description provided for @widgetSeasonTwoDays.
  ///
  /// In ar, this message translates to:
  /// **'باقي يومين على {name}'**
  String widgetSeasonTwoDays(String name);

  /// No description provided for @widgetSeasonDays.
  ///
  /// In ar, this message translates to:
  /// **'باقي {n} أيام على {name}'**
  String widgetSeasonDays(int n, String name);

  /// No description provided for @homeFxExcluded.
  ///
  /// In ar, this message translates to:
  /// **'استُبعدت {count} معاملة من الإجمالي — عملتها مالهاش سعر صرف'**
  String homeFxExcluded(int count);

  /// No description provided for @homeBankListening.
  ///
  /// In ar, this message translates to:
  /// **'بسمع رسايل البنك وحدّث رصيدك تلقائياً'**
  String get homeBankListening;

  /// No description provided for @homeBankStopped.
  ///
  /// In ar, this message translates to:
  /// **'قراءة رسايل البنك محتاجة تشغيل — اضغط للإصلاح'**
  String get homeBankStopped;

  /// No description provided for @homeBirthday.
  ///
  /// In ar, this message translates to:
  /// **'كل سنة وإنت طيب!'**
  String get homeBirthday;

  /// No description provided for @homeBirthdayName.
  ///
  /// In ar, this message translates to:
  /// **'كل سنة وإنت طيب يا {who}!'**
  String homeBirthdayName(String who);

  /// No description provided for @homeBirthdayWish.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيتمنالك سنة حلوة مليانة خير وراحة بال.'**
  String get homeBirthdayWish;

  /// No description provided for @homeBirthdayThanks.
  ///
  /// In ar, this message translates to:
  /// **'شكراً يا زاد'**
  String get homeBirthdayThanks;

  /// No description provided for @commonHide.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء'**
  String get commonHide;

  /// No description provided for @homeStoriesLabel.
  ///
  /// In ar, this message translates to:
  /// **'حكايات زاد: {name}'**
  String homeStoriesLabel(String name);

  /// No description provided for @homeStories.
  ///
  /// In ar, this message translates to:
  /// **'حكايات زاد'**
  String get homeStories;

  /// No description provided for @homeCloseDay.
  ///
  /// In ar, this message translates to:
  /// **'اقفل يومك'**
  String get homeCloseDay;

  /// No description provided for @homeCloseDayHint.
  ///
  /// In ar, this message translates to:
  /// **'عشر ثواني: صرفت حاجة كاش النهارده؟ ورفيقك يتعشى'**
  String get homeCloseDayHint;

  /// No description provided for @coverageBlind.
  ///
  /// In ar, this message translates to:
  /// **'لسه مش شايف أي مصروف الدورة دي'**
  String get coverageBlind;

  /// No description provided for @coverageBlindHint.
  ///
  /// In ar, this message translates to:
  /// **'قفّل يومك أو اربط البنك عشان أشوف'**
  String get coverageBlindHint;

  /// No description provided for @coverageFull.
  ///
  /// In ar, this message translates to:
  /// **'أنا شايف تقريباً كل مصروفك'**
  String get coverageFull;

  /// No description provided for @coverageFullHint.
  ///
  /// In ar, this message translates to:
  /// **'كمّل كده، الأرقام اللي فوق دي حقيقية'**
  String get coverageFullHint;

  /// No description provided for @coveragePartial.
  ///
  /// In ar, this message translates to:
  /// **'أنا شايف حوالي {share} من مصروفك'**
  String coveragePartial(String share);

  /// No description provided for @coveragePartialHint.
  ///
  /// In ar, this message translates to:
  /// **'قفّل يومك أو اربط البنك عشان أشوف أكتر'**
  String get coveragePartialHint;

  /// No description provided for @briefTitle.
  ///
  /// In ar, this message translates to:
  /// **'موجز زاد النهارده'**
  String get briefTitle;

  /// No description provided for @briefAllGood.
  ///
  /// In ar, this message translates to:
  /// **'كله تمام — مفيش حاجة مستعجلة النهارده.'**
  String get briefAllGood;

  /// No description provided for @briefAskZad.
  ///
  /// In ar, this message translates to:
  /// **'اسأل زاد عن أي حاجة'**
  String get briefAskZad;

  /// No description provided for @glanceStockTitle.
  ///
  /// In ar, this message translates to:
  /// **'صحة المخزون والنواقص'**
  String get glanceStockTitle;

  /// No description provided for @glanceStockSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مراقبة التلف والاحتياج الفعلي'**
  String get glanceStockSubtitle;

  /// No description provided for @glanceOpenStock.
  ///
  /// In ar, this message translates to:
  /// **'فتح المخزون ←'**
  String get glanceOpenStock;

  /// No description provided for @glanceStockHealth.
  ///
  /// In ar, this message translates to:
  /// **'مؤشر سلامة المؤونة'**
  String get glanceStockHealth;

  /// No description provided for @glanceStockPercent.
  ///
  /// In ar, this message translates to:
  /// **'{percent}% مكتمل'**
  String glanceStockPercent(int percent);

  /// No description provided for @glanceStockEmpty.
  ///
  /// In ar, this message translates to:
  /// **'المخزن لسه فاضي'**
  String get glanceStockEmpty;

  /// No description provided for @glanceStockEmptyHint.
  ///
  /// In ar, this message translates to:
  /// **'صوّر فاتورة السوبرماركت أو ضيف أصنافك، وزاد يقولك إيه قرب يخلص قبل ما تحتاجه'**
  String get glanceStockEmptyHint;

  /// No description provided for @glanceLowCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} قارب النفاد'**
  String glanceLowCount(int count);

  /// No description provided for @glanceExpired.
  ///
  /// In ar, this message translates to:
  /// **'انتهت صلاحيته'**
  String get glanceExpired;

  /// No description provided for @glanceDaysLeft.
  ///
  /// In ar, this message translates to:
  /// **'{days, plural, zero{متبقي {days} أيام} one{متبقي {days} أيام} two{متبقي {days} أيام} few{متبقي {days} أيام} other{متبقي {days} يوم}}'**
  String glanceDaysLeft(int days);

  /// No description provided for @glanceQtyLeft.
  ///
  /// In ar, this message translates to:
  /// **'متبقي {qty}'**
  String glanceQtyLeft(String qty);

  /// No description provided for @glanceRunningOut.
  ///
  /// In ar, this message translates to:
  /// **'قارب ينتهي'**
  String get glanceRunningOut;

  /// No description provided for @glanceAddToCart.
  ///
  /// In ar, this message translates to:
  /// **'أضف للسلة'**
  String get glanceAddToCart;

  /// No description provided for @glancePharmacyEmptyLabel.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أدوية مسجّلة'**
  String get glancePharmacyEmptyLabel;

  /// No description provided for @glanceAdherence.
  ///
  /// In ar, this message translates to:
  /// **'الالتزام بالجرعات: {percent}% • {verdict}'**
  String glanceAdherence(int percent, String verdict);

  /// No description provided for @glanceAdherenceGood.
  ///
  /// In ar, this message translates to:
  /// **'منتظم'**
  String get glanceAdherenceGood;

  /// No description provided for @glanceAdherenceLow.
  ///
  /// In ar, this message translates to:
  /// **'محتاج انتباه'**
  String get glanceAdherenceLow;

  /// No description provided for @glanceActiveMedicines.
  ///
  /// In ar, this message translates to:
  /// **'{count} دواء نشط • لسه بنجمّع بيانات الالتزام'**
  String glanceActiveMedicines(int count);

  /// No description provided for @glancePharmacyTitle.
  ///
  /// In ar, this message translates to:
  /// **'صيدلية العائلة والجرعات'**
  String get glancePharmacyTitle;

  /// No description provided for @glanceOpenPharmacy.
  ///
  /// In ar, this message translates to:
  /// **'فتح الصيدلية ←'**
  String get glanceOpenPharmacy;

  /// No description provided for @glancePharmacyEmpty.
  ///
  /// In ar, this message translates to:
  /// **'الصيدلية فاضية'**
  String get glancePharmacyEmpty;

  /// No description provided for @glancePharmacyEmptyHint.
  ///
  /// In ar, this message translates to:
  /// **'صوّر شريط الدواء أو ضيفه يدوي، وزاد هيفكّرك بمواعيد الجرعات وينبّهك قبل ما يخلص'**
  String get glancePharmacyEmptyHint;

  /// No description provided for @glanceNextDose.
  ///
  /// In ar, this message translates to:
  /// **'الجرعة التالية'**
  String get glanceNextDose;

  /// No description provided for @glanceTookDose.
  ///
  /// In ar, this message translates to:
  /// **'خدت الجرعة'**
  String get glanceTookDose;

  /// No description provided for @glanceDosesPerDay.
  ///
  /// In ar, this message translates to:
  /// **'{count} جرعة يومياً'**
  String glanceDosesPerDay(int count);

  /// No description provided for @glanceSubsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراكات الشهرية'**
  String get glanceSubsTitle;

  /// No description provided for @glanceSubsNone.
  ///
  /// In ar, this message translates to:
  /// **'مفيش اشتراكات مسجّلة'**
  String get glanceSubsNone;

  /// No description provided for @glanceSubsTotal.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي شهري: {amount}'**
  String glanceSubsTotal(String amount);

  /// No description provided for @glanceSeeAll.
  ///
  /// In ar, this message translates to:
  /// **'عرض الكل ←'**
  String get glanceSeeAll;

  /// No description provided for @glanceSubsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش اشتراكات لسه'**
  String get glanceSubsEmpty;

  /// No description provided for @glanceSubsEmptyHint.
  ///
  /// In ar, this message translates to:
  /// **'ضيف اشتراكاتك الشهرية عشان زاد يحسبها في المتاح ويفكّرك بمواعيد التجديد'**
  String get glanceSubsEmptyHint;

  /// No description provided for @glanceNextRenewal.
  ///
  /// In ar, this message translates to:
  /// **'التجديد القادم: {title}'**
  String glanceNextRenewal(String title);

  /// No description provided for @glanceInstalment.
  ///
  /// In ar, this message translates to:
  /// **'القسط: {amount}'**
  String glanceInstalment(String amount);

  /// No description provided for @groceryWhatToAdd.
  ///
  /// In ar, this message translates to:
  /// **'اشتريت من {shop} بـ {amount} — ضيف إيه للمخزون؟'**
  String groceryWhatToAdd(String shop, String amount);

  /// No description provided for @groceryOtherItem.
  ///
  /// In ar, this message translates to:
  /// **'اسم منتج تاني…'**
  String get groceryOtherItem;

  /// No description provided for @commonAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة'**
  String get commonAdd;

  /// No description provided for @groceryAdded.
  ///
  /// In ar, this message translates to:
  /// **'أضفت {count} أصناف'**
  String groceryAdded(int count);

  /// No description provided for @commonDone.
  ///
  /// In ar, this message translates to:
  /// **'تم'**
  String get commonDone;

  /// No description provided for @activationTitle.
  ///
  /// In ar, this message translates to:
  /// **'جهّز زاد لبيتك'**
  String get activationTitle;

  /// No description provided for @activationSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'أربع خطوات تجعل الرصيد والتنبيهات والتوقعات مفيدة من أول يوم'**
  String get activationSubtitle;

  /// No description provided for @activationProgress.
  ///
  /// In ar, this message translates to:
  /// **'{done} من {total}'**
  String activationProgress(int done, int total);

  /// No description provided for @activationBalance.
  ///
  /// In ar, this message translates to:
  /// **'ثبّت رصيد البداية'**
  String get activationBalance;

  /// No description provided for @activationBalanceHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب المبلغ الموجود الآن ليحسب زاد السحب والإيداع بدقة'**
  String get activationBalanceHint;

  /// No description provided for @activationBank.
  ///
  /// In ar, this message translates to:
  /// **'فعّل قراءة إشعارات البنك'**
  String get activationBank;

  /// No description provided for @activationBankHint.
  ///
  /// In ar, this message translates to:
  /// **'اسمح لزاد بالتقاط العمليات وعرضها للتأكيد'**
  String get activationBankHint;

  /// No description provided for @activationFirstItem.
  ///
  /// In ar, this message translates to:
  /// **'أضف أول صنف للبيت'**
  String get activationFirstItem;

  /// No description provided for @activationFirstItemHint.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ بصنف متكرر ليتعلم زاد استهلاكك'**
  String get activationFirstItemHint;

  /// No description provided for @activationGoal.
  ///
  /// In ar, this message translates to:
  /// **'حدد أول هدف لبيتك'**
  String get activationGoal;

  /// No description provided for @activationGoalHint.
  ///
  /// In ar, this message translates to:
  /// **'زاد هيتابعه معاك كل أسبوع'**
  String get activationGoalHint;

  /// No description provided for @activationAllSet.
  ///
  /// In ar, this message translates to:
  /// **'كل حاجة جاهزة! جرب تقول لزاد \"صرفت ٥٠ بقالة\" بالصوت أو من بوت تليجرام — هيسألك تأكيد ويسجلها.'**
  String get activationAllSet;

  /// No description provided for @commonOpen.
  ///
  /// In ar, this message translates to:
  /// **'فتح'**
  String get commonOpen;

  /// No description provided for @amazonOutOfStock.
  ///
  /// In ar, this message translates to:
  /// **'خلص من مخزونك'**
  String get amazonOutOfStock;

  /// No description provided for @amazonRunningLow.
  ///
  /// In ar, this message translates to:
  /// **'قارب على النفاد'**
  String get amazonRunningLow;

  /// No description provided for @amazonOnList.
  ///
  /// In ar, this message translates to:
  /// **'في قايمة التسوق'**
  String get amazonOnList;

  /// No description provided for @amazonSuggestion.
  ///
  /// In ar, this message translates to:
  /// **'اقتراح لبيتك'**
  String get amazonSuggestion;

  /// No description provided for @amazonShop.
  ///
  /// In ar, this message translates to:
  /// **'تسوق من أمازون'**
  String get amazonShop;

  /// No description provided for @amazonApproxPrice.
  ///
  /// In ar, this message translates to:
  /// **'سعر تقريبي'**
  String get amazonApproxPrice;

  /// No description provided for @amazonUpdatedToday.
  ///
  /// In ar, this message translates to:
  /// **'اتحدث النهاردة'**
  String get amazonUpdatedToday;

  /// No description provided for @amazonPriceAge.
  ///
  /// In ar, this message translates to:
  /// **'سعر منذ {days} يوم'**
  String amazonPriceAge(int days);

  /// No description provided for @amazonName.
  ///
  /// In ar, this message translates to:
  /// **'أمازون'**
  String get amazonName;

  /// No description provided for @amazonDisclosure.
  ///
  /// In ar, this message translates to:
  /// **'رابط شراء أفلييت — عمولة لزاد بدون أي زيادة عليك'**
  String get amazonDisclosure;

  /// No description provided for @amazonOut.
  ///
  /// In ar, this message translates to:
  /// **'خلص'**
  String get amazonOut;

  /// No description provided for @shopPhotoCredit.
  ///
  /// In ar, this message translates to:
  /// **'الصور من Pexels'**
  String get shopPhotoCredit;

  /// No description provided for @sheinUnsplashCredit.
  ///
  /// In ar, this message translates to:
  /// **'صور توضيحية من Unsplash، مش صورة المنتج نفسه'**
  String get sheinUnsplashCredit;

  /// No description provided for @amazonLow.
  ///
  /// In ar, this message translates to:
  /// **'قرب يخلص'**
  String get amazonLow;

  /// No description provided for @amazonNoNeeds.
  ///
  /// In ar, this message translates to:
  /// **'ضيف اللي ناقصك، أو شوف عروض النهارده'**
  String get amazonNoNeeds;

  /// No description provided for @amazonOneNeed.
  ///
  /// In ar, this message translates to:
  /// **'ناقصك {name} — اطلبه من أمازون'**
  String amazonOneNeed(String name);

  /// No description provided for @amazonManyNeeds.
  ///
  /// In ar, this message translates to:
  /// **'ناقصك {count} حاجات — اطلب كل واحدة بضغطة'**
  String amazonManyNeeds(int count);

  /// No description provided for @amazonSuggest.
  ///
  /// In ar, this message translates to:
  /// **'اقتراح'**
  String get amazonSuggest;

  /// No description provided for @amazonDeals.
  ///
  /// In ar, this message translates to:
  /// **'العروض'**
  String get amazonDeals;

  /// No description provided for @amazonOrder.
  ///
  /// In ar, this message translates to:
  /// **'اطلبه'**
  String get amazonOrder;

  /// No description provided for @amazonBuyChip.
  ///
  /// In ar, this message translates to:
  /// **'من أمازون'**
  String get amazonBuyChip;

  /// No description provided for @amazonBuyChipLabel.
  ///
  /// In ar, this message translates to:
  /// **'اطلب {name} من أمازون'**
  String amazonBuyChipLabel(String name);

  /// No description provided for @amazonChipsNote.
  ///
  /// In ar, this message translates to:
  /// **'روابط أمازون · زاد ممكن ياخد عمولة'**
  String get amazonChipsNote;

  /// No description provided for @homeOffline.
  ///
  /// In ar, this message translates to:
  /// **'مفيش اتصال بالإنترنت'**
  String get homeOffline;

  /// No description provided for @homeOfflineHint.
  ///
  /// In ar, this message translates to:
  /// **'بياناتك بتتحفظ محلياً وهتتزامن أول ما النت يرجع'**
  String get homeOfflineHint;

  /// No description provided for @homeTalkToZad.
  ///
  /// In ar, this message translates to:
  /// **'كلّم زاد'**
  String get homeTalkToZad;

  /// No description provided for @homeHello.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً يا {name}!'**
  String homeHello(String name);

  /// No description provided for @homeBrainActive.
  ///
  /// In ar, this message translates to:
  /// **'عقل زاد نشط'**
  String get homeBrainActive;

  /// No description provided for @homeScanPantry.
  ///
  /// In ar, this message translates to:
  /// **'مسح مخزون'**
  String get homeScanPantry;

  /// No description provided for @homeRecent.
  ///
  /// In ar, this message translates to:
  /// **'أحدث المعاملات'**
  String get homeRecent;

  /// No description provided for @commonSeeAll.
  ///
  /// In ar, this message translates to:
  /// **'عرض الكل'**
  String get commonSeeAll;

  /// No description provided for @homeRecentEmpty.
  ///
  /// In ar, this message translates to:
  /// **'سيتم عرض المعاملات البنكية هنا'**
  String get homeRecentEmpty;

  /// No description provided for @homeAllTransactions.
  ///
  /// In ar, this message translates to:
  /// **'السجل الكامل للمعاملات'**
  String get homeAllTransactions;

  /// No description provided for @dayToday.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get dayToday;

  /// No description provided for @dayYesterday.
  ///
  /// In ar, this message translates to:
  /// **'أمس'**
  String get dayYesterday;

  /// No description provided for @dayAgo.
  ///
  /// In ar, this message translates to:
  /// **'قبل {days} أيام'**
  String dayAgo(int days);

  /// No description provided for @homeServerDown.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أوصل للسيرفر'**
  String get homeServerDown;

  /// No description provided for @homePreparing.
  ///
  /// In ar, this message translates to:
  /// **'بنجهّز ميزانيتك'**
  String get homePreparing;

  /// No description provided for @homeServerDownHint.
  ///
  /// In ar, this message translates to:
  /// **'هنحاول تاني لوحدنا. تقدر تسحب الشاشة لتحت دلوقتي.'**
  String get homeServerDownHint;

  /// No description provided for @homePreparingHint.
  ///
  /// In ar, this message translates to:
  /// **'ثانية واحدة وهتلاقي كل حاجة هنا.'**
  String get homePreparingHint;

  /// No description provided for @checkInFinished.
  ///
  /// In ar, this message translates to:
  /// **'هل خلص {item}؟'**
  String checkInFinished(String item);

  /// No description provided for @checkInHint.
  ///
  /// In ar, this message translates to:
  /// **'حسب معدل استهلاكك، المفروض قرب يخلص'**
  String get checkInHint;

  /// No description provided for @checkInDone.
  ///
  /// In ar, this message translates to:
  /// **'خلص'**
  String get checkInDone;

  /// No description provided for @checkInNotYet.
  ///
  /// In ar, this message translates to:
  /// **'لسه'**
  String get checkInNotYet;

  /// No description provided for @metricsSafeDaily.
  ///
  /// In ar, this message translates to:
  /// **'معدل الصرف اليومي الآمن'**
  String get metricsSafeDaily;

  /// No description provided for @metricsToMonthEnd.
  ///
  /// In ar, this message translates to:
  /// **'لحد آخر الشهر'**
  String get metricsToMonthEnd;

  /// No description provided for @metricsToPayday.
  ///
  /// In ar, this message translates to:
  /// **'لحد القبض'**
  String get metricsToPayday;

  /// No description provided for @metricsDays.
  ///
  /// In ar, this message translates to:
  /// **'{days, plural, =1{يوم} =2{يومين} few{{days} أيام} other{{days} يوم}}'**
  String metricsDays(int days);

  /// No description provided for @commonNotNow.
  ///
  /// In ar, this message translates to:
  /// **'مش دلوقتي'**
  String get commonNotNow;

  /// No description provided for @quietRestoreFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أرجّع التنبيهات. جرّب تاني.'**
  String get quietRestoreFailed;

  /// No description provided for @quietRestore.
  ///
  /// In ar, this message translates to:
  /// **'رجّع التنبيهات'**
  String get quietRestore;

  /// No description provided for @metricsPaydayOn.
  ///
  /// In ar, this message translates to:
  /// **'يوم {day} {month}'**
  String metricsPaydayOn(int day, String month);

  /// No description provided for @sectionPantry.
  ///
  /// In ar, this message translates to:
  /// **'المخزون'**
  String get sectionPantry;

  /// No description provided for @sectionBudget.
  ///
  /// In ar, this message translates to:
  /// **'الميزانية'**
  String get sectionBudget;

  /// No description provided for @sectionSubscriptions.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراكات'**
  String get sectionSubscriptions;

  /// No description provided for @sectionStatement.
  ///
  /// In ar, this message translates to:
  /// **'استيراد كشف حساب'**
  String get sectionStatement;

  /// No description provided for @sectionPlans.
  ///
  /// In ar, this message translates to:
  /// **'باقات زاد الشهرية الذكية'**
  String get sectionPlans;

  /// No description provided for @sectionWithBadge.
  ///
  /// In ar, this message translates to:
  /// **'{name}، {count}'**
  String sectionWithBadge(String name, int count);

  /// No description provided for @tasbihaGarden.
  ///
  /// In ar, this message translates to:
  /// **'بستان التسبيح'**
  String get tasbihaGarden;

  /// No description provided for @tasbihaProgress.
  ///
  /// In ar, this message translates to:
  /// **'{clicks} من {target} تسبيحة'**
  String tasbihaProgress(int clicks, int target);

  /// No description provided for @travelSwitch.
  ///
  /// In ar, this message translates to:
  /// **'شكلك في {country} — أحوّل لـ {currency}؟'**
  String travelSwitch(String country, String currency);

  /// No description provided for @travelSwitchButton.
  ///
  /// In ar, this message translates to:
  /// **'تحويل'**
  String get travelSwitchButton;

  /// No description provided for @commonDismiss.
  ///
  /// In ar, this message translates to:
  /// **'تجاهل'**
  String get commonDismiss;

  /// No description provided for @recipeAskSpoil.
  ///
  /// In ar, this message translates to:
  /// **'اقترح وصفات بـ {items} قبل ما تتلف'**
  String recipeAskSpoil(String items);

  /// No description provided for @recipeAskRunOut.
  ///
  /// In ar, this message translates to:
  /// **'اقترح وصفات بـ {items} قبل ما تخلص'**
  String recipeAskRunOut(String items);

  /// Joins names in a list: «رز، زيت».
  ///
  /// In ar, this message translates to:
  /// **'، '**
  String get listSeparator;

  /// No description provided for @recipeStagnant.
  ///
  /// In ar, this message translates to:
  /// **'عندك {names} من فترة وماستخدمتهاش'**
  String recipeStagnant(String names);

  /// No description provided for @recipeRunningOut.
  ///
  /// In ar, this message translates to:
  /// **'عندك {names} هيخلص قريب'**
  String recipeRunningOut(String names);

  /// No description provided for @recipeStagnantHint.
  ///
  /// In ar, this message translates to:
  /// **'وصفات تساعدك تستخدمها قبل ما تتلف'**
  String get recipeStagnantHint;

  /// No description provided for @recipeRunningOutHint.
  ///
  /// In ar, this message translates to:
  /// **'وصفات مقترحة بيه قبل ما يضيع'**
  String get recipeRunningOutHint;

  /// No description provided for @recipeOpenChat.
  ///
  /// In ar, this message translates to:
  /// **'اضغط للمزيد في شات زاد ←'**
  String get recipeOpenChat;

  /// No description provided for @profileSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرناش نحفظ الملف — جرب تاني'**
  String get profileSaveFailed;

  /// No description provided for @whoTitle.
  ///
  /// In ar, this message translates to:
  /// **'عرّفني بنفسك'**
  String get whoTitle;

  /// No description provided for @whoBody.
  ///
  /// In ar, this message translates to:
  /// **'اسمك، وتحب أكلمك بصيغة راجل ولا ست، وشغلك وميعاد قبضك — عشان أكلمك صح وأفتكرك.'**
  String get whoBody;

  /// No description provided for @whoGo.
  ///
  /// In ar, this message translates to:
  /// **'يلا نتعرّف'**
  String get whoGo;

  /// No description provided for @commonLater.
  ///
  /// In ar, this message translates to:
  /// **'لاحقاً'**
  String get commonLater;

  /// A month's name; month is m1..m12. Without date-format data, so it works anywhere.
  ///
  /// In ar, this message translates to:
  /// **'{month, select, m1{يناير} m2{فبراير} m3{مارس} m4{أبريل} m5{مايو} m6{يونيو} m7{يوليو} m8{أغسطس} m9{سبتمبر} m10{أكتوبر} m11{نوفمبر} m12{ديسمبر} other{}}'**
  String monthName(String month);

  /// No description provided for @chatVoiceUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'الصوت مش متاح دلوقتي — الرد مكتوب قدامك'**
  String get chatVoiceUnavailable;

  /// No description provided for @chatNewTooltip.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ محادثة جديدة'**
  String get chatNewTooltip;

  /// No description provided for @chatNewTitle.
  ///
  /// In ar, this message translates to:
  /// **'تبدأ محادثة جديدة؟'**
  String get chatNewTitle;

  /// No description provided for @chatNewBody.
  ///
  /// In ar, this message translates to:
  /// **'الكلام اللي فات هيتمسح من التليفون ده. اللي زاد اتعلمه عنك هيفضل زي ما هو.'**
  String get chatNewBody;

  /// No description provided for @chatClear.
  ///
  /// In ar, this message translates to:
  /// **'امسح'**
  String get chatClear;

  /// No description provided for @chatWelcome.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً بيك! أنا زاد، مساعدك العائلي الذكي. أقدر أساعدك إزاي النهاردة؟\nاسألني عن الوصفات، أو راجع ثلاجتك، أو ضيف النواقص لقائمة التسوق!'**
  String get chatWelcome;

  /// No description provided for @chatBusy.
  ///
  /// In ar, this message translates to:
  /// **'الذكاء الاصطناعي مشغول شوية دلوقتي جرب تاني بعد لحظات.'**
  String get chatBusy;

  /// No description provided for @chatUnexpected.
  ///
  /// In ar, this message translates to:
  /// **'حصل خطأ غير متوقع.'**
  String get chatUnexpected;

  /// No description provided for @chatResend.
  ///
  /// In ar, this message translates to:
  /// **'ماوصلتش — ابعتها تاني'**
  String get chatResend;

  /// Button under a chat receipt that takes back a write Zad already made
  ///
  /// In ar, this message translates to:
  /// **'ارجع فيه'**
  String get chatUndo;

  /// Label of that button after the write was taken back
  ///
  /// In ar, this message translates to:
  /// **'رجّعته'**
  String get chatUndone;

  /// Message when taking a write back was refused or failed
  ///
  /// In ar, this message translates to:
  /// **'معرفتش أرجّعه، ومفيش حاجة اتغيرت'**
  String get chatUndoFailed;

  /// No description provided for @chatStopVoice.
  ///
  /// In ar, this message translates to:
  /// **'وقّف الصوت'**
  String get chatStopVoice;

  /// No description provided for @chatListen.
  ///
  /// In ar, this message translates to:
  /// **'اسمع الرد'**
  String get chatListen;

  /// No description provided for @chatReport.
  ///
  /// In ar, this message translates to:
  /// **'بلّغ عن الرد'**
  String get chatReport;

  /// No description provided for @chatReportTitle.
  ///
  /// In ar, this message translates to:
  /// **'إيه المشكلة في الرد ده؟'**
  String get chatReportTitle;

  /// No description provided for @chatReportOffensive.
  ///
  /// In ar, this message translates to:
  /// **'مسيء أو غير لائق'**
  String get chatReportOffensive;

  /// No description provided for @chatReportWrong.
  ///
  /// In ar, this message translates to:
  /// **'معلومة غلط أو مضللة'**
  String get chatReportWrong;

  /// No description provided for @chatReportHarmful.
  ///
  /// In ar, this message translates to:
  /// **'نصيحة ممكن تأذي'**
  String get chatReportHarmful;

  /// No description provided for @chatReportOther.
  ///
  /// In ar, this message translates to:
  /// **'حاجة تانية'**
  String get chatReportOther;

  /// No description provided for @chatReportSent.
  ///
  /// In ar, this message translates to:
  /// **'وصل بلاغك، شكراً. هنراجع الرد ده.'**
  String get chatReportSent;

  /// No description provided for @chatReportFailed.
  ///
  /// In ar, this message translates to:
  /// **'البلاغ ماوصلش — جرّب تاني'**
  String get chatReportFailed;

  /// No description provided for @chatWorldEyebrow.
  ///
  /// In ar, this message translates to:
  /// **'اسأل أي حاجة'**
  String get chatWorldEyebrow;

  /// No description provided for @chatStateThinking.
  ///
  /// In ar, this message translates to:
  /// **'بيفكّر…'**
  String get chatStateThinking;

  /// No description provided for @chatStateListening.
  ///
  /// In ar, this message translates to:
  /// **'بيسمعك…'**
  String get chatStateListening;

  /// No description provided for @chatStateSpeaking.
  ///
  /// In ar, this message translates to:
  /// **'بيتكلم…'**
  String get chatStateSpeaking;

  /// No description provided for @chatStateEmpty.
  ///
  /// In ar, this message translates to:
  /// **'أنا سامعك'**
  String get chatStateEmpty;

  /// Chat world: state line, how many messages are in the conversation.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{رسالة واحدة} =2{رسالتين} few{{count} رسايل} other{{count} رسالة}}'**
  String chatStateCount(int count);

  /// No description provided for @chatThinking.
  ///
  /// In ar, this message translates to:
  /// **'بفكر…'**
  String get chatThinking;

  /// No description provided for @chatChecking.
  ///
  /// In ar, this message translates to:
  /// **'جاري التحقق…'**
  String get chatChecking;

  /// No description provided for @refillBack.
  ///
  /// In ar, this message translates to:
  /// **'رصيدك رجع — ابعت رسالتك تاني'**
  String get refillBack;

  /// No description provided for @refillDays.
  ///
  /// In ar, this message translates to:
  /// **'رصيدك بيتجدد بعد {days} أيام'**
  String refillDays(int days);

  /// No description provided for @refillHour.
  ///
  /// In ar, this message translates to:
  /// **'ساعة'**
  String get refillHour;

  /// No description provided for @refillTwoHours.
  ///
  /// In ar, this message translates to:
  /// **'ساعتين'**
  String get refillTwoHours;

  /// No description provided for @refillFewHours.
  ///
  /// In ar, this message translates to:
  /// **'{h} ساعات'**
  String refillFewHours(int h);

  /// No description provided for @refillManyHours.
  ///
  /// In ar, this message translates to:
  /// **'{h} ساعة'**
  String refillManyHours(int h);

  /// No description provided for @refillMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{m} دقيقة'**
  String refillMinutes(int m);

  /// No description provided for @refillAnd.
  ///
  /// In ar, this message translates to:
  /// **' و'**
  String get refillAnd;

  /// No description provided for @refillIn.
  ///
  /// In ar, this message translates to:
  /// **'رصيدك بيتجدد بعد {span}'**
  String refillIn(String span);

  /// No description provided for @chatSubscribeFeature.
  ///
  /// In ar, this message translates to:
  /// **'اشترك وفعّل الميزة دي'**
  String get chatSubscribeFeature;

  /// No description provided for @chatSubscribeMore.
  ///
  /// In ar, this message translates to:
  /// **'اشترك وخد محاولات أكتر'**
  String get chatSubscribeMore;

  /// No description provided for @chatNotDone.
  ///
  /// In ar, this message translates to:
  /// **'لسه ماتنفذش.'**
  String get chatNotDone;

  /// No description provided for @chatDoIt.
  ///
  /// In ar, this message translates to:
  /// **'اعملها'**
  String get chatDoIt;

  /// No description provided for @chatBundleConfirm.
  ///
  /// In ar, this message translates to:
  /// **'تمام'**
  String get chatBundleConfirm;

  /// No description provided for @chatBundleRemoveLine.
  ///
  /// In ar, this message translates to:
  /// **'شيل السطر ده'**
  String get chatBundleRemoveLine;

  /// No description provided for @chatTranscribing.
  ///
  /// In ar, this message translates to:
  /// **'بحوّل الكلام…'**
  String get chatTranscribing;

  /// No description provided for @chatHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب لزاد…'**
  String get chatHint;

  /// No description provided for @chatSend.
  ///
  /// In ar, this message translates to:
  /// **'ابعت'**
  String get chatSend;

  /// No description provided for @voiceTooShort.
  ///
  /// In ar, this message translates to:
  /// **'مسكت الزرار بسرعة — دوس وابدأ اتكلم، وبعدين قف.'**
  String get voiceTooShort;

  /// No description provided for @voiceDenied.
  ///
  /// In ar, this message translates to:
  /// **'محتاج إذن المايك. افتح إعدادات التطبيق واسمح بالتسجيل.'**
  String get voiceDenied;

  /// No description provided for @voiceFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أحوّل الكلام. جرب تاني.'**
  String get voiceFailed;

  /// No description provided for @subscribePulseTitle.
  ///
  /// In ar, this message translates to:
  /// **'اشترك وزاد يبقى معاك على طول'**
  String get subscribePulseTitle;

  /// No description provided for @subscribePulseBody.
  ///
  /// In ar, this message translates to:
  /// **'من غير إعلانات، ومحاولات أكتر، وصوت من غير حد.'**
  String get subscribePulseBody;

  /// No description provided for @subscribePulseClose.
  ///
  /// In ar, this message translates to:
  /// **'اقفل'**
  String get subscribePulseClose;

  /// No description provided for @voiceOutToday.
  ///
  /// In ar, this message translates to:
  /// **'خلصت أسئلتك الصوتية (٣ كل ساعتين) — بترجع لوحدها، أو شاهد إعلان وخد سؤال زيادة. اكتب سؤالك، أو اشترك وكلّم زاد من غير حد.'**
  String get voiceOutToday;

  /// No description provided for @voiceRecord.
  ///
  /// In ar, this message translates to:
  /// **'سجّل صوت'**
  String get voiceRecord;

  /// No description provided for @commonCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get commonCancel;

  /// No description provided for @voiceDone.
  ///
  /// In ar, this message translates to:
  /// **'خلصت'**
  String get voiceDone;

  /// No description provided for @chatEmergency.
  ///
  /// In ar, this message translates to:
  /// **'طوارئ في البيت؟ الـ{trade} بتاعك قدامك بنقرة.'**
  String chatEmergency(String trade);

  /// No description provided for @chatTechnicians.
  ///
  /// In ar, this message translates to:
  /// **'فنييني'**
  String get chatTechnicians;

  /// No description provided for @intChatTitle.
  ///
  /// In ar, this message translates to:
  /// **'محادثة مع زاد'**
  String get intChatTitle;

  /// No description provided for @intChatSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اسأل عن مصاريفك، مخزونك، أو أي حاجة'**
  String get intChatSubtitle;

  /// No description provided for @intChatHide.
  ///
  /// In ar, this message translates to:
  /// **'إخفاء المحادثة'**
  String get intChatHide;

  /// No description provided for @intChatOpen.
  ///
  /// In ar, this message translates to:
  /// **'افتح المحادثة'**
  String get intChatOpen;

  /// No description provided for @intPromptRecipe.
  ///
  /// In ar, this message translates to:
  /// **'اقترح وصفة من الثلاجة'**
  String get intPromptRecipe;

  /// No description provided for @intPromptSpending.
  ///
  /// In ar, this message translates to:
  /// **'حلل مصاريفي هذا الشهر'**
  String get intPromptSpending;

  /// No description provided for @intPromptShopping.
  ///
  /// In ar, this message translates to:
  /// **'ما الذي ينقصني للتسوق؟'**
  String get intPromptShopping;

  /// No description provided for @intPromptSave.
  ///
  /// In ar, this message translates to:
  /// **'كيف أوفر أكثر هذا الشهر؟'**
  String get intPromptSave;

  /// No description provided for @intPromptSubs.
  ///
  /// In ar, this message translates to:
  /// **'اكتشف اشتراكاتي'**
  String get intPromptSubs;

  /// No description provided for @intPromptHealthy.
  ///
  /// In ar, this message translates to:
  /// **'وجبة صحية سريعة'**
  String get intPromptHealthy;

  /// No description provided for @intChatClear.
  ///
  /// In ar, this message translates to:
  /// **'مسح المحادثة'**
  String get intChatClear;

  /// No description provided for @intChatClearBody.
  ///
  /// In ar, this message translates to:
  /// **'هنمسح كل رسائل المحادثة مع عقل زاد. البيانات المالية والمخزون مش هتتأثر.'**
  String get intChatClearBody;

  /// No description provided for @intChatEmpty.
  ///
  /// In ar, this message translates to:
  /// **'اسأل زاد عن أي شيء'**
  String get intChatEmpty;

  /// No description provided for @intChatInputHint.
  ///
  /// In ar, this message translates to:
  /// **'اسأل زاد عن ثلاجتك أو ميزانيتك...'**
  String get intChatInputHint;

  /// No description provided for @intChatListen.
  ///
  /// In ar, this message translates to:
  /// **'استمع'**
  String get intChatListen;

  /// No description provided for @intChatMemoryUsed.
  ///
  /// In ar, this message translates to:
  /// **'اتبنى على {count} حاجة زاد فاكرها عنك'**
  String intChatMemoryUsed(int count);

  /// No description provided for @meshThinking.
  ///
  /// In ar, this message translates to:
  /// **'الشبكة العصبية بتشتغل...'**
  String get meshThinking;

  /// No description provided for @meshFinance.
  ///
  /// In ar, this message translates to:
  /// **'وكيل المال متصل'**
  String get meshFinance;

  /// No description provided for @meshPantry.
  ///
  /// In ar, this message translates to:
  /// **'وكيل المطبخ والمخزون متصل'**
  String get meshPantry;

  /// No description provided for @meshPharmacy.
  ///
  /// In ar, this message translates to:
  /// **'وكيل الصيدلية متصل'**
  String get meshPharmacy;

  /// No description provided for @meshFamily.
  ///
  /// In ar, this message translates to:
  /// **'وكيل العائلة متصل'**
  String get meshFamily;

  /// No description provided for @meshDefault.
  ///
  /// In ar, this message translates to:
  /// **'شبكة وكلاء زاد'**
  String get meshDefault;

  /// No description provided for @voiceChipSpending.
  ///
  /// In ar, this message translates to:
  /// **'حلل مصاريفي'**
  String get voiceChipSpending;

  /// No description provided for @voiceChipMeal.
  ///
  /// In ar, this message translates to:
  /// **'اقترح وجبة'**
  String get voiceChipMeal;

  /// No description provided for @voiceChipLeft.
  ///
  /// In ar, this message translates to:
  /// **'كام فاضل في الميزانية؟'**
  String get voiceChipLeft;

  /// No description provided for @voiceChipCoffee.
  ///
  /// In ar, this message translates to:
  /// **'صرفت 50 على القهوة'**
  String get voiceChipCoffee;

  /// No description provided for @voiceSheetDenied.
  ///
  /// In ar, this message translates to:
  /// **'امنح التطبيق إذن استخدام الميكروفون'**
  String get voiceSheetDenied;

  /// No description provided for @voiceSheetFailed.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ في التعرف على الصوت'**
  String get voiceSheetFailed;

  /// No description provided for @voiceSheetOutToday.
  ///
  /// In ar, this message translates to:
  /// **'خلصت أسئلتك الصوتية — ٣ كل ساعتين، وبترجع لوحدها'**
  String get voiceSheetOutToday;

  /// Chat composer: voice refused, balance empty; an ad retries the clip.
  ///
  /// In ar, this message translates to:
  /// **'محاولاتك خلصت — شاهد إعلان وهحوّل تسجيلك من غير ما تعيده.'**
  String get voiceOutOfAttempts;

  /// Voice sheet: balance empty; an ad retries the clip.
  ///
  /// In ar, this message translates to:
  /// **'محاولاتك خلصت — شاهد إعلان وهكمّل من غير ما تعيد'**
  String get voiceSheetOutOfAttempts;

  /// No description provided for @voiceSheetTooShort.
  ///
  /// In ar, this message translates to:
  /// **'لم أسمع كلامًا واضحًا، حاول مرة أخرى'**
  String get voiceSheetTooShort;

  /// No description provided for @voiceSheetBrainDown.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أوصل لعقل زاد دلوقتي'**
  String get voiceSheetBrainDown;

  /// No description provided for @voiceSpeaking.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيتكلم…'**
  String get voiceSpeaking;

  /// No description provided for @voiceWriting.
  ///
  /// In ar, this message translates to:
  /// **'بكتب كلامك…'**
  String get voiceWriting;

  /// No description provided for @voiceThinking.
  ///
  /// In ar, this message translates to:
  /// **'بيفكر…'**
  String get voiceThinking;

  /// No description provided for @voicePreparing.
  ///
  /// In ar, this message translates to:
  /// **'بيجهز صوته…'**
  String get voicePreparing;

  /// No description provided for @voiceTitle.
  ///
  /// In ar, this message translates to:
  /// **'مساعد زاد الصوتي'**
  String get voiceTitle;

  /// No description provided for @voiceErrorRetry.
  ///
  /// In ar, this message translates to:
  /// **'{error}\nاضغط المايك وجرّب تاني'**
  String voiceErrorRetry(String error);

  /// No description provided for @voiceWorking.
  ///
  /// In ar, this message translates to:
  /// **'يفكر عقل زاد وينفذ طلبك…'**
  String get voiceWorking;

  /// No description provided for @voiceListening.
  ///
  /// In ar, this message translates to:
  /// **'زاد سامعك — اتكلم براحتك'**
  String get voiceListening;

  /// No description provided for @voiceTapMic.
  ///
  /// In ar, this message translates to:
  /// **'اضغط المايك وكلّم زاد'**
  String get voiceTapMic;

  /// No description provided for @voiceHoldToTalk.
  ///
  /// In ar, this message translates to:
  /// **'اضغط واتكلم، واضغط تاني للإرسال'**
  String get voiceHoldToTalk;

  /// No description provided for @voiceReleaseToReply.
  ///
  /// In ar, this message translates to:
  /// **'بسمعك… سيب أو اضغط تاني عشان أرد'**
  String get voiceReleaseToReply;

  /// No description provided for @voicePressToInterrupt.
  ///
  /// In ar, this message translates to:
  /// **'دوس واتكلم عشان تقاطعني'**
  String get voicePressToInterrupt;

  /// No description provided for @voiceOrPick.
  ///
  /// In ar, this message translates to:
  /// **'أو اختار سؤال جاهز:'**
  String get voiceOrPick;

  /// No description provided for @budgetSuggest.
  ///
  /// In ar, this message translates to:
  /// **'زاد يقترح تعديل ميزانيتك إلى {amount} بناءً على متوسط آخر شهرين'**
  String budgetSuggest(String amount);

  /// No description provided for @commonApply.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق'**
  String get commonApply;

  /// No description provided for @txFilterAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get txFilterAll;

  /// No description provided for @txFilterExpenses.
  ///
  /// In ar, this message translates to:
  /// **'المصروفات'**
  String get txFilterExpenses;

  /// No description provided for @txFilterIncome.
  ///
  /// In ar, this message translates to:
  /// **'الدخل'**
  String get txFilterIncome;

  /// No description provided for @txFilterBank.
  ///
  /// In ar, this message translates to:
  /// **'البنك'**
  String get txFilterBank;

  /// No description provided for @budgetThisMonth.
  ///
  /// In ar, this message translates to:
  /// **'هذا الشهر'**
  String get budgetThisMonth;

  /// No description provided for @budgetNoTransactions.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد معاملات بعد.'**
  String get budgetNoTransactions;

  /// No description provided for @budgetNoTransactionsHint.
  ///
  /// In ar, this message translates to:
  /// **'أضف معاملة أو اربط البنك لتتبع مصاريفك تلقائياً'**
  String get budgetNoTransactionsHint;

  /// No description provided for @txEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل المعاملة'**
  String get txEdit;

  /// No description provided for @txDelete.
  ///
  /// In ar, this message translates to:
  /// **'مسح المعاملة'**
  String get txDelete;

  /// No description provided for @financesTitle.
  ///
  /// In ar, this message translates to:
  /// **'الميزانية والالتزامات'**
  String get financesTitle;

  /// No description provided for @financesTabMoves.
  ///
  /// In ar, this message translates to:
  /// **'الحركات والميزانية'**
  String get financesTabMoves;

  /// No description provided for @financesAddTx.
  ///
  /// In ar, this message translates to:
  /// **'معاملة'**
  String get financesAddTx;

  /// No description provided for @financesCategoryBudgets.
  ///
  /// In ar, this message translates to:
  /// **'ميزانيات الفئات'**
  String get financesCategoryBudgets;

  /// No description provided for @financesSetCategory.
  ///
  /// In ar, this message translates to:
  /// **'تحديد فئة'**
  String get financesSetCategory;

  /// No description provided for @financesNoCategories.
  ///
  /// In ar, this message translates to:
  /// **'لسه ما حددتش ميزانية لأي فئة. اضغط \"تحديد فئة\" عشان زاد يتابعلك كل فئة لوحدها.'**
  String get financesNoCategories;

  /// No description provided for @financesAvailable.
  ///
  /// In ar, this message translates to:
  /// **'متاح'**
  String get financesAvailable;

  /// No description provided for @financesEditBalance.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الرصيد'**
  String get financesEditBalance;

  /// No description provided for @financesNoBudget.
  ///
  /// In ar, this message translates to:
  /// **'لسه محددتش ميزانيتك'**
  String get financesNoBudget;

  /// No description provided for @financesRemainingCommitted.
  ///
  /// In ar, this message translates to:
  /// **'متبقي {remaining} · محجوز {committed}'**
  String financesRemainingCommitted(String remaining, String committed);

  /// No description provided for @financesNoLimit.
  ///
  /// In ar, this message translates to:
  /// **'{amount} — بدون حد'**
  String financesNoLimit(String amount);

  /// No description provided for @financesSmartAnalysis.
  ///
  /// In ar, this message translates to:
  /// **'تحليل ذكي'**
  String get financesSmartAnalysis;

  /// No description provided for @financesSetCategoryBudget.
  ///
  /// In ar, this message translates to:
  /// **'تحديد ميزانية فئة'**
  String get financesSetCategoryBudget;

  /// No description provided for @financesEditCategoryBudget.
  ///
  /// In ar, this message translates to:
  /// **'تعديل ميزانية {category}'**
  String financesEditCategoryBudget(String category);

  /// No description provided for @financesCategory.
  ///
  /// In ar, this message translates to:
  /// **'الفئة'**
  String get financesCategory;

  /// No description provided for @financesMonthlyBudget.
  ///
  /// In ar, this message translates to:
  /// **'الميزانية الشهرية'**
  String get financesMonthlyBudget;

  /// No description provided for @commonSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get commonSave;

  /// No description provided for @financesInsightTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحليل ذكي: {category}'**
  String financesInsightTitle(String category);

  /// No description provided for @financesAnalysing.
  ///
  /// In ar, this message translates to:
  /// **'جاري التحليل...'**
  String get financesAnalysing;

  /// No description provided for @financesInsightEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش بيانات كافية لتحليل الفئة دي حالياً.'**
  String get financesInsightEmpty;

  /// No description provided for @financesPredictedNext.
  ///
  /// In ar, this message translates to:
  /// **'المتوقع الشهر القادم: {amount}'**
  String financesPredictedNext(String amount);

  /// No description provided for @gateTitle.
  ///
  /// In ar, this message translates to:
  /// **'قبل ما نبدأ، معاك كام الشهر ده؟'**
  String get gateTitle;

  /// No description provided for @gateBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد ما بيخترعش أرقام. من الرقم ده بنحسب «المتاح» و«المتبقي» كل يوم، وتقدر تعدّله في أي وقت.'**
  String get gateBody;

  /// No description provided for @gateMarket.
  ///
  /// In ar, this message translates to:
  /// **'البلد والعملة'**
  String get gateMarket;

  /// No description provided for @commonChange.
  ///
  /// In ar, this message translates to:
  /// **'تغيير'**
  String get commonChange;

  /// No description provided for @gateCeiling.
  ///
  /// In ar, this message translates to:
  /// **'رصيدك للشهر ده'**
  String get gateCeiling;

  /// No description provided for @gateStart.
  ///
  /// In ar, this message translates to:
  /// **'يلا نبدأ'**
  String get gateStart;

  /// No description provided for @budgetOver.
  ///
  /// In ar, this message translates to:
  /// **'تجاوزت الميزانية! حاول تقليل المصاريف'**
  String get budgetOver;

  /// No description provided for @budgetNear.
  ///
  /// In ar, this message translates to:
  /// **'وصلت لـ {pct}% من ميزانيتك. كن حذراً'**
  String budgetNear(int pct);

  /// No description provided for @budgetFine.
  ///
  /// In ar, this message translates to:
  /// **'صرفت {pct}% من ميزانيتك. أداء جيد'**
  String budgetFine(int pct);

  /// No description provided for @budgetGreat.
  ///
  /// In ar, this message translates to:
  /// **'رائع! أنت في المسار الصحيح. صرفت {pct}% فقط'**
  String budgetGreat(int pct);

  /// No description provided for @trendUp.
  ///
  /// In ar, this message translates to:
  /// **'في ازدياد'**
  String get trendUp;

  /// No description provided for @trendDown.
  ///
  /// In ar, this message translates to:
  /// **'في انخفاض'**
  String get trendDown;

  /// No description provided for @trendFlat.
  ///
  /// In ar, this message translates to:
  /// **'مستقر'**
  String get trendFlat;

  /// No description provided for @eventToday.
  ///
  /// In ar, this message translates to:
  /// **'زوّدناه عشان «{title}» النهارده'**
  String eventToday(String title);

  /// No description provided for @eventAhead.
  ///
  /// In ar, this message translates to:
  /// **'شايلين حاجة لـ«{title}» {when}'**
  String eventAhead(String title, String when);

  /// No description provided for @eventTomorrow.
  ///
  /// In ar, this message translates to:
  /// **'بكرة'**
  String get eventTomorrow;

  /// No description provided for @eventOnDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم {day}'**
  String eventOnDay(String day);

  /// A weekday; day is d1 (Monday) .. d7 (Sunday), DateTime.weekday.
  ///
  /// In ar, this message translates to:
  /// **'{day, select, d1{الاتنين} d2{التلات} d3{الأربع} d4{الخميس} d5{الجمعة} d6{السبت} d7{الحد} other{}}'**
  String weekdayName(String day);

  /// No description provided for @eventOuting.
  ///
  /// In ar, this message translates to:
  /// **'مشوار'**
  String get eventOuting;

  /// No description provided for @txNoTitle.
  ///
  /// In ar, this message translates to:
  /// **'بدون وصف'**
  String get txNoTitle;

  /// No description provided for @txAddExpense.
  ///
  /// In ar, this message translates to:
  /// **'إضافة مصروف'**
  String get txAddExpense;

  /// No description provided for @txAddIncome.
  ///
  /// In ar, this message translates to:
  /// **'إضافة دخل/راتب'**
  String get txAddIncome;

  /// No description provided for @txKindExpense.
  ///
  /// In ar, this message translates to:
  /// **'خصم (مصروف)'**
  String get txKindExpense;

  /// No description provided for @txKindIncome.
  ///
  /// In ar, this message translates to:
  /// **'إيداع (راتب)'**
  String get txKindIncome;

  /// No description provided for @txDescriptionExample.
  ///
  /// In ar, this message translates to:
  /// **'الوصف (مثال: راتب، إيجار)'**
  String get txDescriptionExample;

  /// No description provided for @txAmount.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ'**
  String get txAmount;

  /// No description provided for @txDebit.
  ///
  /// In ar, this message translates to:
  /// **'خصم المبلغ'**
  String get txDebit;

  /// No description provided for @txCredit.
  ///
  /// In ar, this message translates to:
  /// **'إضافة المبلغ'**
  String get txCredit;

  /// No description provided for @commonDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get commonDelete;

  /// No description provided for @txDeleteConfirm.
  ///
  /// In ar, this message translates to:
  /// **'هل أنت متأكد من حذف معاملة \"{title}\"؟'**
  String txDeleteConfirm(String title);

  /// No description provided for @txDescription.
  ///
  /// In ar, this message translates to:
  /// **'الوصف'**
  String get txDescription;

  /// No description provided for @txForPerson.
  ///
  /// In ar, this message translates to:
  /// **'لمين؟ (سيبها فاضية لو ليك أو للبيت كله)'**
  String get txForPerson;

  /// No description provided for @txForPersonHint.
  ///
  /// In ar, this message translates to:
  /// **'ماما، بابا، يوسف…'**
  String get txForPersonHint;

  /// No description provided for @txForPersonTag.
  ///
  /// In ar, this message translates to:
  /// **'لـ{person}'**
  String txForPersonTag(String person);

  /// No description provided for @habitTrialTitle.
  ///
  /// In ar, this message translates to:
  /// **'تجربة الأسبوعين'**
  String get habitTrialTitle;

  /// No description provided for @habitTrialTry.
  ///
  /// In ar, this message translates to:
  /// **'نجرب أسبوعين'**
  String get habitTrialTry;

  /// No description provided for @habitTrialNo.
  ///
  /// In ar, this message translates to:
  /// **'لأ شكراً'**
  String get habitTrialNo;

  /// No description provided for @habitTrialKeep.
  ///
  /// In ar, this message translates to:
  /// **'ثبّتها'**
  String get habitTrialKeep;

  /// No description provided for @habitTrialDrop.
  ///
  /// In ar, this message translates to:
  /// **'بطّلها'**
  String get habitTrialDrop;

  /// No description provided for @habitTrialStarted.
  ///
  /// In ar, this message translates to:
  /// **'يلا بينا. التجربة بدأت النهارده لمدة أسبوعين، وبعدها هقولك النتيجة بالأرقام.'**
  String get habitTrialStarted;

  /// No description provided for @habitTrialDeclined.
  ///
  /// In ar, this message translates to:
  /// **'تمام، مش هقترحها تاني الفترة دي.'**
  String get habitTrialDeclined;

  /// No description provided for @habitTrialKept.
  ///
  /// In ar, this message translates to:
  /// **'تمام، ثبّتناها — هفتكرها وأبني عليها.'**
  String get habitTrialKept;

  /// No description provided for @habitTrialDropped.
  ///
  /// In ar, this message translates to:
  /// **'تمام، بطّلناها. شكراً إنك جرّبت.'**
  String get habitTrialDropped;

  /// No description provided for @habitTrialAlready.
  ///
  /// In ar, this message translates to:
  /// **'تمام، ردك اتسجّل قبل كده.'**
  String get habitTrialAlready;

  /// No description provided for @habitTrialGone.
  ///
  /// In ar, this message translates to:
  /// **'التجربة دي مابقتش موجودة.'**
  String get habitTrialGone;

  /// No description provided for @habitTrialFailed.
  ///
  /// In ar, this message translates to:
  /// **'معلش، ماقدرتش أسجّل ردك دلوقتي — جرّب تاني بعد شوية.'**
  String get habitTrialFailed;

  /// No description provided for @learningTitle.
  ///
  /// In ar, this message translates to:
  /// **'اتعلمت إن'**
  String get learningTitle;

  /// No description provided for @learningRight.
  ///
  /// In ar, this message translates to:
  /// **'صح'**
  String get learningRight;

  /// No description provided for @learningWrong.
  ///
  /// In ar, this message translates to:
  /// **'مش صح'**
  String get learningWrong;

  /// Button on an offer notification: opens the offer's own post or video
  ///
  /// In ar, this message translates to:
  /// **'افتح العرض'**
  String get openOfferSource;

  /// No description provided for @learningKept.
  ///
  /// In ar, this message translates to:
  /// **'تمام، هفتكرها.'**
  String get learningKept;

  /// No description provided for @learningCorrected.
  ///
  /// In ar, this message translates to:
  /// **'تمام، شكراً إنك صحّحتني — مش هقولها تاني.'**
  String get learningCorrected;

  /// No description provided for @learningAlready.
  ///
  /// In ar, this message translates to:
  /// **'تمام، ردك اتسجّل قبل كده.'**
  String get learningAlready;

  /// No description provided for @learningGone.
  ///
  /// In ar, this message translates to:
  /// **'الملاحظة دي مابقتش موجودة.'**
  String get learningGone;

  /// No description provided for @learningFailed.
  ///
  /// In ar, this message translates to:
  /// **'معلش، ماقدرتش أسجّل ردك دلوقتي — جرّب تاني بعد شوية.'**
  String get learningFailed;

  /// No description provided for @txType.
  ///
  /// In ar, this message translates to:
  /// **'النوع'**
  String get txType;

  /// No description provided for @txExpense.
  ///
  /// In ar, this message translates to:
  /// **'مصروف'**
  String get txExpense;

  /// No description provided for @txIncome.
  ///
  /// In ar, this message translates to:
  /// **'دخل'**
  String get txIncome;

  /// No description provided for @quickCash.
  ///
  /// In ar, this message translates to:
  /// **'مصروف كاش'**
  String get quickCash;

  /// No description provided for @quickExpense.
  ///
  /// In ar, this message translates to:
  /// **'مصروف سريع'**
  String get quickExpense;

  /// No description provided for @quickSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'سجّل مصروفك في ثوانٍ'**
  String get quickSubtitle;

  /// No description provided for @quickName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم'**
  String get quickName;

  /// No description provided for @quickNameHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: حلاقة، بقالة'**
  String get quickNameHint;

  /// No description provided for @quickCategory.
  ///
  /// In ar, this message translates to:
  /// **'التصنيف'**
  String get quickCategory;

  /// No description provided for @txScanReceipt.
  ///
  /// In ar, this message translates to:
  /// **'صوّر فاتورة'**
  String get txScanReceipt;

  /// No description provided for @txLog.
  ///
  /// In ar, this message translates to:
  /// **'سجّل عملية'**
  String get txLog;

  /// No description provided for @txTitle.
  ///
  /// In ar, this message translates to:
  /// **'المعاملات'**
  String get txTitle;

  /// No description provided for @txNoneHere.
  ///
  /// In ar, this message translates to:
  /// **'مفيش معاملات هنا'**
  String get txNoneHere;

  /// No description provided for @txTryFilter.
  ///
  /// In ar, this message translates to:
  /// **'جرّب فلتر تاني.'**
  String get txTryFilter;

  /// No description provided for @commonEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get commonEdit;

  /// No description provided for @walletCash.
  ///
  /// In ar, this message translates to:
  /// **'كاش'**
  String get walletCash;

  /// No description provided for @walletCard.
  ///
  /// In ar, this message translates to:
  /// **'بطاقة'**
  String get walletCard;

  /// No description provided for @walletBank.
  ///
  /// In ar, this message translates to:
  /// **'بنك'**
  String get walletBank;

  /// No description provided for @txPendingOne.
  ///
  /// In ar, this message translates to:
  /// **'لسه محفوظة'**
  String get txPendingOne;

  /// No description provided for @txPendingCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} لسه محفوظة'**
  String txPendingCount(int count);

  /// No description provided for @txLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجيب المعاملات'**
  String get txLoadFailed;

  /// No description provided for @txNonePeriod.
  ///
  /// In ar, this message translates to:
  /// **'مفيش معاملات الفترة دي'**
  String get txNonePeriod;

  /// No description provided for @txPullToRetry.
  ///
  /// In ar, this message translates to:
  /// **'اسحب الشاشة لتحت عشان نحاول تاني.'**
  String get txPullToRetry;

  /// No description provided for @txNoneHint.
  ///
  /// In ar, this message translates to:
  /// **'أول ما تسجّل مصروف — أو توصلك رسالة من البنك — هتلاقيها هنا.'**
  String get txNoneHint;

  /// DateFormat pattern for a day's heading.
  ///
  /// In ar, this message translates to:
  /// **'EEEE، d MMMM'**
  String get dateDayHeader;

  /// No description provided for @cycleYearly.
  ///
  /// In ar, this message translates to:
  /// **'سنوي'**
  String get cycleYearly;

  /// No description provided for @cycleWeekly.
  ///
  /// In ar, this message translates to:
  /// **'أسبوعي'**
  String get cycleWeekly;

  /// No description provided for @cycleMonthly.
  ///
  /// In ar, this message translates to:
  /// **'شهري'**
  String get cycleMonthly;

  /// No description provided for @subsTabAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get subsTabAll;

  /// No description provided for @subsTabSubs.
  ///
  /// In ar, this message translates to:
  /// **'اشتراكات'**
  String get subsTabSubs;

  /// No description provided for @subsTabBills.
  ///
  /// In ar, this message translates to:
  /// **'فواتير'**
  String get subsTabBills;

  /// No description provided for @subsTabInstalments.
  ///
  /// In ar, this message translates to:
  /// **'أقساط'**
  String get subsTabInstalments;

  /// No description provided for @subsTabLoans.
  ///
  /// In ar, this message translates to:
  /// **'قروض'**
  String get subsTabLoans;

  /// No description provided for @subsNone.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد اشتراكات'**
  String get subsNone;

  /// No description provided for @subsNoneInTab.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد عناصر في هذا التصنيف'**
  String get subsNoneInTab;

  /// No description provided for @subsActive.
  ///
  /// In ar, this message translates to:
  /// **'النشطة'**
  String get subsActive;

  /// No description provided for @subsMonthlyTotal.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي الاشتراكات الشهرية'**
  String get subsMonthlyTotal;

  /// No description provided for @subsActiveCount.
  ///
  /// In ar, this message translates to:
  /// **'اشتراكات نشطة'**
  String get subsActiveCount;

  /// No description provided for @subsDetected.
  ///
  /// In ar, this message translates to:
  /// **'{count} اشتراك مكتشف تلقائياً'**
  String subsDetected(int count);

  /// No description provided for @subsClearAll.
  ///
  /// In ar, this message translates to:
  /// **'مسح الكل'**
  String get subsClearAll;

  /// No description provided for @subsBnpl.
  ///
  /// In ar, this message translates to:
  /// **'اشتري دلوقتي وادفع بعدين'**
  String get subsBnpl;

  /// No description provided for @subsLoans.
  ///
  /// In ar, this message translates to:
  /// **'أقساط وقروض وإيجار'**
  String get subsLoans;

  /// No description provided for @subsPaid.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل سداد {title} وترحيل الموعد للشهر القادم بنجاح'**
  String subsPaid(String title);

  /// No description provided for @subsFixed.
  ///
  /// In ar, this message translates to:
  /// **'التزامات ثابتة'**
  String get subsFixed;

  /// No description provided for @subsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراكات والفواتير'**
  String get subsTitle;

  /// No description provided for @subsWorldNone.
  ///
  /// In ar, this message translates to:
  /// **'مفيش اشتراكات لسه'**
  String get subsWorldNone;

  /// No description provided for @subsWorldTotal.
  ///
  /// In ar, this message translates to:
  /// **'{amount} في الشهر'**
  String subsWorldTotal(String amount);

  /// No description provided for @subsWorldNextToday.
  ///
  /// In ar, this message translates to:
  /// **'{amount} في الشهر · {title} بيجدد النهارده'**
  String subsWorldNextToday(String amount, String title);

  /// No description provided for @subsWorldNext.
  ///
  /// In ar, this message translates to:
  /// **'{amount} في الشهر · {title} بعد {days} يوم'**
  String subsWorldNext(String amount, String title, int days);

  /// No description provided for @subsEmptyHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط «إضافة» وزاد يحسب لك التجديد الجاي.'**
  String get subsEmptyHint;

  /// No description provided for @subsBnplTag.
  ///
  /// In ar, this message translates to:
  /// **'اشتري وادفع بعدين · {name}'**
  String subsBnplTag(String name);

  /// No description provided for @subsRenewsToday.
  ///
  /// In ar, this message translates to:
  /// **'يُجدد اليوم'**
  String get subsRenewsToday;

  /// No description provided for @subsExpiredAgo.
  ///
  /// In ar, this message translates to:
  /// **'منتهي منذ {days} يوم'**
  String subsExpiredAgo(int days);

  /// No description provided for @subsRenewsIn.
  ///
  /// In ar, this message translates to:
  /// **'يُجدد بعد {days} يوم'**
  String subsRenewsIn(int days);

  /// No description provided for @subsPerYear.
  ///
  /// In ar, this message translates to:
  /// **'≈ {amount}/سنة'**
  String subsPerYear(String amount);

  /// No description provided for @subsPaidMark.
  ///
  /// In ar, this message translates to:
  /// **'تم الدفع'**
  String get subsPaidMark;

  /// No description provided for @subsToggleAuto.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل/إيقاف الخصم التلقائي'**
  String get subsToggleAuto;

  /// No description provided for @subsDisable.
  ///
  /// In ar, this message translates to:
  /// **'تعطيل'**
  String get subsDisable;

  /// No description provided for @subsEnable.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل'**
  String get subsEnable;

  /// No description provided for @subsAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة اشتراك جديد'**
  String get subsAdd;

  /// No description provided for @subsEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الاشتراك'**
  String get subsEdit;

  /// No description provided for @commonConfirm.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get commonConfirm;

  /// No description provided for @subsSuggested.
  ///
  /// In ar, this message translates to:
  /// **'الخدمات والاشتراكات المقترحة:'**
  String get subsSuggested;

  /// No description provided for @subsKind.
  ///
  /// In ar, this message translates to:
  /// **'تصنيف الالتزام:'**
  String get subsKind;

  /// No description provided for @subsKindSub.
  ///
  /// In ar, this message translates to:
  /// **'اشتراك شهري'**
  String get subsKindSub;

  /// No description provided for @subsKindInstalment.
  ///
  /// In ar, this message translates to:
  /// **'قسط'**
  String get subsKindInstalment;

  /// No description provided for @subsKindBill.
  ///
  /// In ar, this message translates to:
  /// **'فاتورة'**
  String get subsKindBill;

  /// No description provided for @subsKindRent.
  ///
  /// In ar, this message translates to:
  /// **'التزام'**
  String get subsKindRent;

  /// No description provided for @subsTotalAmount.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي المبلغ'**
  String get subsTotalAmount;

  /// No description provided for @subsRemaining.
  ///
  /// In ar, this message translates to:
  /// **'الأقساط المتبقية'**
  String get subsRemaining;

  /// No description provided for @subsNameHint.
  ///
  /// In ar, this message translates to:
  /// **'اسم الاشتراك (مثال: Netflix)'**
  String get subsNameHint;

  /// No description provided for @subsAmount.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ ({symbol})'**
  String subsAmount(String symbol);

  /// No description provided for @subsProvider.
  ///
  /// In ar, this message translates to:
  /// **'مزود الخدمة'**
  String get subsProvider;

  /// No description provided for @subsRenewalDate.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ التجديد (YYYY-MM-DD)'**
  String get subsRenewalDate;

  /// No description provided for @commonPickDate.
  ///
  /// In ar, this message translates to:
  /// **'اختر التاريخ'**
  String get commonPickDate;

  /// No description provided for @subsCycle.
  ///
  /// In ar, this message translates to:
  /// **'دورة الفوترة'**
  String get subsCycle;

  /// No description provided for @subsSuggestedCategory.
  ///
  /// In ar, this message translates to:
  /// **'الفئة المقترحة: {category}'**
  String subsSuggestedCategory(String category);

  /// No description provided for @oblKindRent.
  ///
  /// In ar, this message translates to:
  /// **'إيجار'**
  String get oblKindRent;

  /// No description provided for @oblKindInstallment.
  ///
  /// In ar, this message translates to:
  /// **'قسط'**
  String get oblKindInstallment;

  /// No description provided for @oblKindDebt.
  ///
  /// In ar, this message translates to:
  /// **'دين'**
  String get oblKindDebt;

  /// No description provided for @oblKindTuition.
  ///
  /// In ar, this message translates to:
  /// **'مصاريف دراسية'**
  String get oblKindTuition;

  /// No description provided for @oblKindUtility.
  ///
  /// In ar, this message translates to:
  /// **'فاتورة مرافق'**
  String get oblKindUtility;

  /// No description provided for @oblKindOther.
  ///
  /// In ar, this message translates to:
  /// **'أخرى'**
  String get oblKindOther;

  /// No description provided for @recurMonthly.
  ///
  /// In ar, this message translates to:
  /// **'شهري'**
  String get recurMonthly;

  /// No description provided for @recurQuarterly.
  ///
  /// In ar, this message translates to:
  /// **'ربع سنوي'**
  String get recurQuarterly;

  /// No description provided for @recurYearly.
  ///
  /// In ar, this message translates to:
  /// **'سنوي'**
  String get recurYearly;

  /// No description provided for @recurOnce.
  ///
  /// In ar, this message translates to:
  /// **'مرة واحدة'**
  String get recurOnce;

  /// No description provided for @oblStatusPaid.
  ///
  /// In ar, this message translates to:
  /// **'مدفوع'**
  String get oblStatusPaid;

  /// No description provided for @oblStatusPending.
  ///
  /// In ar, this message translates to:
  /// **'مستحق'**
  String get oblStatusPending;

  /// No description provided for @oblStatusScheduled.
  ///
  /// In ar, this message translates to:
  /// **'مجدول'**
  String get oblStatusScheduled;

  /// No description provided for @oblInDays.
  ///
  /// In ar, this message translates to:
  /// **'بعد {days} يوم'**
  String oblInDays(int days);

  /// No description provided for @oblTotal.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي الالتزامات'**
  String get oblTotal;

  /// No description provided for @oblAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة التزام'**
  String get oblAdd;

  /// No description provided for @oblNone.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد التزامات'**
  String get oblNone;

  /// No description provided for @oblNoneHint.
  ///
  /// In ar, this message translates to:
  /// **'الأقساط والفواتير الثابتة هتظهر هنا أول ما تتسجل'**
  String get oblNoneHint;

  /// No description provided for @oblDeleteConfirm.
  ///
  /// In ar, this message translates to:
  /// **'حذف «{title}» من قائمة الالتزامات؟'**
  String oblDeleteConfirm(String title);

  /// No description provided for @oblAddNew.
  ///
  /// In ar, this message translates to:
  /// **'إضافة التزام جديد'**
  String get oblAddNew;

  /// No description provided for @oblEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الالتزام'**
  String get oblEdit;

  /// No description provided for @oblNameHint.
  ///
  /// In ar, this message translates to:
  /// **'اسم الالتزام (إيجار، كهرباء...)'**
  String get oblNameHint;

  /// No description provided for @oblAmountIn.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ ({currency})'**
  String oblAmountIn(String currency);

  /// No description provided for @oblDueDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم الاستحقاق الشهري (1-31)'**
  String get oblDueDay;

  /// No description provided for @oblDayRange.
  ///
  /// In ar, this message translates to:
  /// **'من 1 لـ 31'**
  String get oblDayRange;

  /// No description provided for @oblRecurrence.
  ///
  /// In ar, this message translates to:
  /// **'التكرار'**
  String get oblRecurrence;

  /// No description provided for @debtSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماتسجلش — اتأكد من النت.'**
  String get debtSaveFailed;

  /// No description provided for @debtPaymentOn.
  ///
  /// In ar, this message translates to:
  /// **'دفعة على {name}'**
  String debtPaymentOn(String name);

  /// No description provided for @debtRemaining.
  ///
  /// In ar, this message translates to:
  /// **'المتبقي: {amount}'**
  String debtRemaining(String amount);

  /// No description provided for @debtPaidAmount.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ المدفوع'**
  String get debtPaidAmount;

  /// No description provided for @debtDelete.
  ///
  /// In ar, this message translates to:
  /// **'حذف الدين'**
  String get debtDelete;

  /// No description provided for @debtDeleteConfirm.
  ///
  /// In ar, this message translates to:
  /// **'حذف «{name}» من قائمة الديون؟'**
  String debtDeleteConfirm(String name);

  /// No description provided for @debtPlanner.
  ///
  /// In ar, this message translates to:
  /// **'مخطط سداد الديون'**
  String get debtPlanner;

  /// No description provided for @debtAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة دين'**
  String get debtAdd;

  /// No description provided for @debtPickStrategy.
  ///
  /// In ar, this message translates to:
  /// **'اختر استراتيجية السداد المناسبة لك'**
  String get debtPickStrategy;

  /// No description provided for @debtNone.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد ديون مسجلة'**
  String get debtNone;

  /// No description provided for @debtNoneHint.
  ///
  /// In ar, this message translates to:
  /// **'أضف ديونك لنساعدك في التخطيط للسداد'**
  String get debtNoneHint;

  /// No description provided for @debtSnowball.
  ///
  /// In ar, this message translates to:
  /// **'كرة الثلج (الأصغر أولاً)'**
  String get debtSnowball;

  /// No description provided for @debtAvalanche.
  ///
  /// In ar, this message translates to:
  /// **'الانهيار الجليدي (الأعلى فائدة أولاً)'**
  String get debtAvalanche;

  /// No description provided for @debtMonths.
  ///
  /// In ar, this message translates to:
  /// **'{months} شهر'**
  String debtMonths(int months);

  /// No description provided for @debtLogPayment.
  ///
  /// In ar, this message translates to:
  /// **'سجّل دفعة'**
  String get debtLogPayment;

  /// No description provided for @debtMonthsToPayoff.
  ///
  /// In ar, this message translates to:
  /// **'{months} شهر للسداد الكامل'**
  String debtMonthsToPayoff(int months);

  /// No description provided for @debtTotalInterest.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي الفوائد: {amount}'**
  String debtTotalInterest(String amount);

  /// No description provided for @debtAnalysing.
  ///
  /// In ar, this message translates to:
  /// **'زاد يقوم بالتحليل...'**
  String get debtAnalysing;

  /// No description provided for @debtExplain.
  ///
  /// In ar, this message translates to:
  /// **'اشرح بالذكاء الاصطناعي'**
  String get debtExplain;

  /// No description provided for @debtName.
  ///
  /// In ar, this message translates to:
  /// **'اسم الدين'**
  String get debtName;

  /// No description provided for @debtLeft.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ المتبقي'**
  String get debtLeft;

  /// No description provided for @debtRate.
  ///
  /// In ar, this message translates to:
  /// **'معدل الفائدة السنوي %'**
  String get debtRate;

  /// No description provided for @debtMinimum.
  ///
  /// In ar, this message translates to:
  /// **'الحد الأدنى للدفعة الشهرية'**
  String get debtMinimum;

  /// No description provided for @dealDiscount.
  ///
  /// In ar, this message translates to:
  /// **'خصم {pct}%'**
  String dealDiscount(String pct);

  /// No description provided for @dealAt.
  ///
  /// In ar, this message translates to:
  /// **'{price} عند {store}'**
  String dealAt(String price, String store);

  /// No description provided for @dealCached.
  ///
  /// In ar, this message translates to:
  /// **'البحث مشغول دلوقتي — دي آخر عروض لقيناها{when}'**
  String dealCached(String when);

  /// No description provided for @dealTitle.
  ///
  /// In ar, this message translates to:
  /// **'العروض المتاحة لنواقصك'**
  String get dealTitle;

  /// No description provided for @dealLive.
  ///
  /// In ar, this message translates to:
  /// **'نتيجة بحث حي'**
  String get dealLive;

  /// No description provided for @dealSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'عروض حقيقية على الأصناف الناقصة عندك'**
  String get dealSubtitle;

  /// No description provided for @dealTapRefresh.
  ///
  /// In ar, this message translates to:
  /// **'اضغط لتحديث النتائج من الإنترنت'**
  String get dealTapRefresh;

  /// No description provided for @dealSearching.
  ///
  /// In ar, this message translates to:
  /// **'يبحث في الإنترنت...'**
  String get dealSearching;

  /// No description provided for @dealFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذّر البحث الآن — جرّب تحدّث تاني بعد شوية'**
  String get dealFailed;

  /// No description provided for @dealFailedHint.
  ///
  /// In ar, this message translates to:
  /// **'خدمة البحث مشغولة دلوقتي. دوس تحديث تاني بعد شوية — ولو اتكررت شوف النت.'**
  String get dealFailedHint;

  /// No description provided for @dealNone.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد نتائج بحث محددة متوفرة حالياً'**
  String get dealNone;

  /// No description provided for @dealRefresh.
  ///
  /// In ar, this message translates to:
  /// **'تحديث من النت'**
  String get dealRefresh;

  /// No description provided for @goalTitle.
  ///
  /// In ar, this message translates to:
  /// **'إيه أهم هدف لبيتك دلوقتي؟'**
  String get goalTitle;

  /// No description provided for @goalBody.
  ///
  /// In ar, this message translates to:
  /// **'اختار واحد — زاد هيتابعه معاك كل أسبوع لمدة ٣ شهور، وتقدر تلغيه في أي وقت.'**
  String get goalBody;

  /// No description provided for @goalSave.
  ///
  /// In ar, this message translates to:
  /// **'أوفّر مبلغ كل شهر'**
  String get goalSave;

  /// No description provided for @goalSaveHint.
  ///
  /// In ar, this message translates to:
  /// **'حدد المبلغ، وزاد يتابع صرفك عشان توصله'**
  String get goalSaveHint;

  /// No description provided for @goalMonthly.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ الشهري'**
  String get goalMonthly;

  /// No description provided for @goalBudget.
  ///
  /// In ar, this message translates to:
  /// **'ألتزم بميزانية الشهر'**
  String get goalBudget;

  /// No description provided for @goalBudgetHint.
  ///
  /// In ar, this message translates to:
  /// **'زاد ينبهك قبل ما الصرف يسبق الميزانية'**
  String get goalBudgetHint;

  /// No description provided for @goalDebts.
  ///
  /// In ar, this message translates to:
  /// **'أسدد ديوني'**
  String get goalDebts;

  /// No description provided for @goalDebtsHint.
  ///
  /// In ar, this message translates to:
  /// **'زاد يتابع معاك المتبقي وأقرب قسط'**
  String get goalDebtsHint;

  /// No description provided for @goalWaste.
  ///
  /// In ar, this message translates to:
  /// **'أقلل هدر المطبخ'**
  String get goalWaste;

  /// No description provided for @goalWasteHint.
  ///
  /// In ar, this message translates to:
  /// **'زاد يفكرك بالأصناف قبل ما تبوظ'**
  String get goalWasteHint;

  /// No description provided for @goalOwn.
  ///
  /// In ar, this message translates to:
  /// **'هدف تاني بكلامي'**
  String get goalOwn;

  /// No description provided for @goalOwnHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتبه زي ما بتقوله'**
  String get goalOwnHint;

  /// No description provided for @goalWrite.
  ///
  /// In ar, this message translates to:
  /// **'اكتب هدفك'**
  String get goalWrite;

  /// No description provided for @goalTooMany.
  ///
  /// In ar, this message translates to:
  /// **'عندك ٥ أهداف شغالة — خلّص واحد أو ألغيه الأول'**
  String get goalTooMany;

  /// No description provided for @goalSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'معرفتش أسجل الهدف — جرّب تاني'**
  String get goalSaveFailed;

  /// No description provided for @goalStart.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ الهدف'**
  String get goalStart;

  /// Brain health: the section listing messages the guards held this week.
  ///
  /// In ar, this message translates to:
  /// **'اللي سكتّ عنه وليه'**
  String get heldTitle;

  /// Brain health: no message was held this week.
  ///
  /// In ar, this message translates to:
  /// **'الأسبوع ده ماسكتّش عن أي حاجة — كل اللي كان يستاهل يتقال اتقال.'**
  String get heldNone;

  /// Brain health: the held-messages read failed.
  ///
  /// In ar, this message translates to:
  /// **'مش قادر أقرا اللي سكتّ عنه دلوقتي.'**
  String get heldFailed;

  /// Brain health: the held-messages read is in flight.
  ///
  /// In ar, this message translates to:
  /// **'بقرا…'**
  String get heldLoading;

  /// Brain health: under the held list, how to ask the brain about it.
  ///
  /// In ar, this message translates to:
  /// **'تقدر تسألني «إيه اللي ماقولتليش عليه؟» في الشات وأقولك بالتفصيل.'**
  String get heldAskHint;

  /// Brain health: how many times a guard held the same message.
  ///
  /// In ar, this message translates to:
  /// **'{count} مرات'**
  String heldTimes(int count);

  /// Held message: it was never sent.
  ///
  /// In ar, this message translates to:
  /// **'ماقولتهاش'**
  String get heldActionDropped;

  /// Held message: it waits for its slot.
  ///
  /// In ar, this message translates to:
  /// **'لسه مستنية'**
  String get heldActionWaiting;

  /// Held message: held, then sent later.
  ///
  /// In ar, this message translates to:
  /// **'أجّلتها'**
  String get heldActionPostponed;

  /// Guard: the customer muted this kind.
  ///
  /// In ar, this message translates to:
  /// **'إنت قلتلي أبطّل النوع ده لفترة'**
  String get heldReasonMuted;

  /// Guard (ZAD_PLAN 3.6): this home ignores this kind, so Zad sends it at most once a week.
  ///
  /// In ar, this message translates to:
  /// **'لاحظت إنك مابتتعاملش مع النوع ده غالباً، فبقلّل منه'**
  String get heldReasonLearnedQuiet;

  /// Guard: inside the sleep window.
  ///
  /// In ar, this message translates to:
  /// **'كان وقت نومك'**
  String get heldReasonQuietHours;

  /// Guard: waiting for the customer's reply hour.
  ///
  /// In ar, this message translates to:
  /// **'استنيت الساعة اللي بترد فيها عادة'**
  String get heldReasonReplyHour;

  /// Guard: too soon after the last message.
  ///
  /// In ar, this message translates to:
  /// **'كان لسه واصلك حاجة من شوية'**
  String get heldReasonPacing;

  /// Guard: the daily cap.
  ///
  /// In ar, this message translates to:
  /// **'وصلت لعدد الرسايل بتاع اليوم'**
  String get heldReasonDailyCap;

  /// Guard: a busy day.
  ///
  /// In ar, this message translates to:
  /// **'يومك كان مليان مواعيد'**
  String get heldReasonBusyDay;

  /// Guard: a hard time (travel, illness, a loss).
  ///
  /// In ar, this message translates to:
  /// **'كنت مراعي ظرفك'**
  String get heldReasonCircumstance;

  /// Guard: a duplicate.
  ///
  /// In ar, this message translates to:
  /// **'كنت قلتهالك قبلها بشوية'**
  String get heldReasonDuplicate;

  /// Guard: past its shelf life.
  ///
  /// In ar, this message translates to:
  /// **'كلامها قدم قبل ما ألاقي وقت مناسب'**
  String get heldReasonExpired;

  /// Guard: no longer relevant.
  ///
  /// In ar, this message translates to:
  /// **'مابقتش تفرق (اتعملت أو اتغيرت)'**
  String get heldReasonNotRelevant;

  /// Guard: nothing new.
  ///
  /// In ar, this message translates to:
  /// **'ماكانش فيه جديد يتقال'**
  String get heldReasonNothingNew;

  /// Guard: a reason this build has no words for.
  ///
  /// In ar, this message translates to:
  /// **'سبب تاني'**
  String get heldReasonOther;

  /// Held voice moment: good night.
  ///
  /// In ar, this message translates to:
  /// **'تصبح على خير'**
  String get heldKindGoodNight;

  /// Held voice moment: close your day.
  ///
  /// In ar, this message translates to:
  /// **'«اقفل يومك»'**
  String get heldKindCloseDay;

  /// Held voice moment: good morning.
  ///
  /// In ar, this message translates to:
  /// **'صباح الخير'**
  String get heldKindMorning;

  /// Held voice moment: the weekly money story.
  ///
  /// In ar, this message translates to:
  /// **'حكاية فلوس الأسبوع'**
  String get heldKindWeeklyStory;

  /// Held voice moment: the newcomer question.
  ///
  /// In ar, this message translates to:
  /// **'سؤال التعارف'**
  String get heldKindNewcomer;

  /// Held voice moment: the salary question.
  ///
  /// In ar, this message translates to:
  /// **'«ده المرتب؟»'**
  String get heldKindSalary;

  /// Held voice moment of another kind.
  ///
  /// In ar, this message translates to:
  /// **'رسالة صوتية'**
  String get heldKindVoice;

  /// Held task: the weekly home digest.
  ///
  /// In ar, this message translates to:
  /// **'ملخص البيت'**
  String get heldKindDigest;

  /// Held task: the spending forecast.
  ///
  /// In ar, this message translates to:
  /// **'توقّع مصروف الأسبوع'**
  String get heldKindForecast;

  /// Held task: spending ahead.
  ///
  /// In ar, this message translates to:
  /// **'الصرف أسرع من الميزانية'**
  String get heldKindSpendingAhead;

  /// Held task: a bill reminder.
  ///
  /// In ar, this message translates to:
  /// **'تذكير فاتورة'**
  String get heldKindBill;

  /// Held task: a warranty reminder.
  ///
  /// In ar, this message translates to:
  /// **'ضمان قرب ينتهي'**
  String get heldKindWarranty;

  /// Held task: a goal review.
  ///
  /// In ar, this message translates to:
  /// **'متابعة هدفك'**
  String get heldKindGoal;

  /// Held task: a habit and the budget.
  ///
  /// In ar, this message translates to:
  /// **'عادة بتتكرر'**
  String get heldKindHabit;

  /// Held task: predicted shortage.
  ///
  /// In ar, this message translates to:
  /// **'حاجات هتخلص قريب'**
  String get heldKindShortage;

  /// Held task: restock link.
  ///
  /// In ar, this message translates to:
  /// **'حاجة ضرورية خلصت'**
  String get heldKindRestock;

  /// Held task: the companion's call.
  ///
  /// In ar, this message translates to:
  /// **'نداء رفيقك'**
  String get heldKindPet;

  /// Held task of another kind.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة من زاد'**
  String get heldKindNote;

  /// Hint under a price report's city field, from the account's market (ZAD_PLAN 3.13).
  ///
  /// In ar, this message translates to:
  /// **'مثل: القاهرة، الجيزة'**
  String get exampleCityEg;

  /// Hint under a price report's city field, from the account's market (ZAD_PLAN 3.13).
  ///
  /// In ar, this message translates to:
  /// **'مثل: الرياض، جدة'**
  String get exampleCitySa;

  /// Hint under a price report's city field, from the account's market (ZAD_PLAN 3.13).
  ///
  /// In ar, this message translates to:
  /// **'مثل: اسم مدينتك'**
  String get exampleCityOther;

  /// Hint under a price report's store field, from the account's market (ZAD_PLAN 3.13).
  ///
  /// In ar, this message translates to:
  /// **'مثل: كارفور، سبينيز'**
  String get exampleStoreEg;

  /// Hint under a price report's store field, from the account's market (ZAD_PLAN 3.13).
  ///
  /// In ar, this message translates to:
  /// **'مثل: بنده، العثيم'**
  String get exampleStoreSa;

  /// Hint under a price report's store field, from the account's market (ZAD_PLAN 3.13).
  ///
  /// In ar, this message translates to:
  /// **'مثل: اسم السوبر ماركت'**
  String get exampleStoreOther;

  /// Receipt scanner: paid from the bank account, named as the account's market names it (ZAD_PLAN 3.13).
  ///
  /// In ar, this message translates to:
  /// **'محفظة / إنستاباي'**
  String get walletBankEg;

  /// Receipt scanner: paid from the bank account, named as the account's market names it (ZAD_PLAN 3.13).
  ///
  /// In ar, this message translates to:
  /// **'محفظة / STC Pay'**
  String get walletBankSa;

  /// Receipt scanner: paid from the bank account, named as the account's market names it (ZAD_PLAN 3.13).
  ///
  /// In ar, this message translates to:
  /// **'محفظة / تحويل'**
  String get walletBankOther;

  /// Battery card: asks Android for the battery-optimisation exemption so the bank reading keeps running (ZAD_PLAN 2.1).
  ///
  /// In ar, this message translates to:
  /// **'خلّي زاد شغال دايماً'**
  String get keepAliveAllow;

  /// Title of the automation diagnostics screen and its settings row.
  ///
  /// In ar, this message translates to:
  /// **'تشخيص الأتمتة'**
  String get diagTitle;

  /// Settings row subtitle.
  ///
  /// In ar, this message translates to:
  /// **'إشعارات البنك ورسايل زاد — واقفة فين بالظبط'**
  String get diagMenuSubtitle;

  /// Button that reads the diagnosis again.
  ///
  /// In ar, this message translates to:
  /// **'حدّث التشخيص'**
  String get diagRefresh;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'اللي وصل السيرفر من إشعارات البنك'**
  String get diagBankTitle;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'آخر ١٤ يوم: كل إشعار الموبايل بعته، وزاد عمل بيه إيه وليه.'**
  String get diagBankNote;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أقرا من السيرفر'**
  String get diagReadFailedTitle;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'اتأكد من النت واسحب لتحت عشان تحدّث.'**
  String get diagReadFailedBody;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'مفيش إشعار وصل السيرفر'**
  String get diagBankEmptyTitle;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'لو دفعت بالكارت الأيام دي، العطل على الموبايل — شوف القسم اللي فوق.'**
  String get diagBankEmptyBody;

  /// A row whose notification had no title.
  ///
  /// In ar, this message translates to:
  /// **'إشعار'**
  String get diagNotification;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'واقفة عند أول خطوة: صلاحية قراءة الإشعارات مقفولة. فعّلها من القسم اللي فوق.'**
  String get diagBankNoAccess;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'الصلاحية شغالة بس خدمة القراءة عمرها ما اتوصلت. اقفل الصلاحية وافتحها تاني.'**
  String get diagBankNotBound;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'خدمة القراءة ماشافتش ولا إشعار من يومين — أندرويد وقّفها. اقفل الصلاحية وافتحها، وشيل زاد من توفير البطارية.'**
  String get diagBankSilent;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'فيه إشعارات اتقرت على الموبايل ولسه مااتبعتتش للسيرفر. افتح النت وسيب زاد مفتوح دقيقة.'**
  String get diagBankStuck;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'الموبايل شغال بس مفيش إشعار بنك وصل السيرفر. لو دفعت بالكارت، يبقى البنك بيبعت الرسالة من تطبيق مش متابَع — ابعتلنا اسمه.'**
  String get diagBankNothing;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات وصلت السيرفر بس كلها اتشالت — السبب جنب كل واحدة تحت.'**
  String get diagBankSetAside;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'فيه حركات مستنية تأكيدك. أكّدها من الإشعار أو من الرئيسية عشان تتسجل.'**
  String get diagBankWaiting;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'السلسلة شغالة: الإشعارات بتوصل وبتتسجل.'**
  String get diagBankOk;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'رسايل زاد اللي بيبدأها'**
  String get diagProTitle;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'صباح الخير، الجرعات، المواعيد، «اقفل يومك» — وصلت ولا لأ وليه.'**
  String get diagProNote;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'تليجرام'**
  String get diagTelegram;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'إشعارات التطبيق'**
  String get diagPush;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'مش عارف'**
  String get diagUnknown;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'مربوط'**
  String get diagLinked;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'مش مربوط'**
  String get diagNotLinked;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'الموبايل مش متسجّل لاستقبال إشعارات زاد'**
  String get diagPushOff;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'زاد مابدأش أي رسالة آخر ١٤ يوم'**
  String get diagProEmptyTitle;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'أول تحية صباح بتوصل الصبح الجاي لو فيه طريق يوصلك.'**
  String get diagProEmptyBody;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'زاد مش لاقي طريق يوصلك: لا تليجرام مربوط ولا الموبايل متسجّل للإشعارات. اربط تليجرام من الإعدادات، أو افتح التطبيق واسمح بالإشعارات.'**
  String get diagProNoChannel;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'السيرفر مابعتش حاجة آخر ١٤ يوم. ده مش طبيعي — ابعتلنا لقطة الشاشة دي.'**
  String get diagProNothing;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'أغلب الرسايل فشلت — السبب جنب كل واحدة تحت.'**
  String get diagProFailing;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'السلسلة شغالة: زاد بيبدأ وبيوصلك.'**
  String get diagProOk;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'صباح الخير'**
  String get diagMomentMorning;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'تصبح على خير'**
  String get diagMomentNight;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'اقفل يومك'**
  String get diagMomentCloseDay;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'ميعاد جرعة'**
  String get diagMomentDoseDue;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'جرعة فاتت'**
  String get diagMomentDoseMissed;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'تذكير جرعة'**
  String get diagMomentDoseNudge;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'ميعاد قريب'**
  String get diagMomentAppointment;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'ملخص الأسبوع'**
  String get diagMomentWeekly;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'حكاية الشهر'**
  String get diagMomentMonthly;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'اتسجلت مصروف'**
  String get diagIngestRecorded;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'مستنية تأكيدك («أكّد الحركة»)'**
  String get diagIngestWaiting;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'العقل شافها إعلان أو عرض، مش فلوس اتحركت'**
  String get diagIngestPromo;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'كود تحقق أو تنبيه أمان'**
  String get diagIngestOtp;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'حالة طلب أو توصيل'**
  String get diagIngestOrder;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'رسالة شخصية'**
  String get diagIngestPersonal;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'مالهاش علاقة بالفلوس'**
  String get diagIngestNonFinancial;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'العقل ماردّش وقتها والمصدر مش معروف'**
  String get diagIngestUnavailable;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'رسالة معلومات (رصيد أو تنبيه)'**
  String get diagIngestInfo;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'عملية فشلت أو لسه معلّقة'**
  String get diagIngestFailedTxn;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'نفس العملية وصلت من مكان تاني واتدمجت'**
  String get diagIngestMerged;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'خطأ في السيرفر — هتتجرب تاني'**
  String get diagIngestServerError;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'وصلت ولسه بتتراجع'**
  String get diagIngestReviewing;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'مفيش طريق يوصلك: لا تليجرام ولا إشعارات التطبيق'**
  String get diagMomentNoChannel;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'اتأجلت أو اتشالت (هدوء أو سقف اليوم)'**
  String get diagMomentSkipped;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'وصلت'**
  String get diagMomentSent;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'مستنية ميعادها'**
  String get diagMomentPending;

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'الموبايل متسجّل ({count})'**
  String diagPushOn(int count);

  /// Automation diagnostics screen.
  ///
  /// In ar, this message translates to:
  /// **'اتصنفت {kind}'**
  String diagIngestKind(String kind);

  /// Intro: the line under the brand.
  ///
  /// In ar, this message translates to:
  /// **'تدبير ذكي لبيت هادئ'**
  String get introTagline;

  /// Intro card 1 title.
  ///
  /// In ar, this message translates to:
  /// **'إدارة المخزون'**
  String get introPantryTitle;

  /// Intro card 1 body.
  ///
  /// In ar, this message translates to:
  /// **'تتبع كل ما في مطبخك وبيتك بذكاء'**
  String get introPantryBody;

  /// Intro card 2 title.
  ///
  /// In ar, this message translates to:
  /// **'العائلة كلها'**
  String get introFamilyTitle;

  /// Intro card 2 body.
  ///
  /// In ar, this message translates to:
  /// **'شارك الميزانية والمهام مع عائلتك'**
  String get introFamilyBody;

  /// Intro card 3 title.
  ///
  /// In ar, this message translates to:
  /// **'مساعد ذكي'**
  String get introAssistantTitle;

  /// Intro card 3 body.
  ///
  /// In ar, this message translates to:
  /// **'ذكاء اصطناعي يتنبأ باحتياجاتك ويتعلم منك'**
  String get introAssistantBody;

  /// Intro card 4 title.
  ///
  /// In ar, this message translates to:
  /// **'الميزانية بذكاء'**
  String get introBudgetTitle;

  /// Intro card 4 body.
  ///
  /// In ar, this message translates to:
  /// **'حلل إنفاقك ووفّر أكثر باقتراحات ذكية'**
  String get introBudgetBody;

  /// Intro: next card.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get introNext;

  /// Intro: last card's button.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ مع زاد'**
  String get introStart;

  /// Intro: skip the cards.
  ///
  /// In ar, this message translates to:
  /// **'تخطي'**
  String get introSkip;

  /// Intro: go to sign-up.
  ///
  /// In ar, this message translates to:
  /// **'ليس لديك حساب؟ أنشئ حساباً جديداً'**
  String get introSignUp;

  /// Intro: the logo, for TalkBack.
  ///
  /// In ar, this message translates to:
  /// **'شعار زاد'**
  String get introLogoLabel;

  /// No description provided for @appointmentGuardTitle.
  ///
  /// In ar, this message translates to:
  /// **'قبل ما أسجّله:'**
  String get appointmentGuardTitle;

  /// No description provided for @appointmentGuardAsk.
  ///
  /// In ar, this message translates to:
  /// **'تسجّله كده ولا تغيّر الوقت؟'**
  String get appointmentGuardAsk;

  /// No description provided for @appointmentGuardKeep.
  ///
  /// In ar, this message translates to:
  /// **'احفظه برضه'**
  String get appointmentGuardKeep;

  /// No description provided for @appointmentMemberLabel.
  ///
  /// In ar, this message translates to:
  /// **'فرد من العيلة (اختياري)'**
  String get appointmentMemberLabel;

  /// No description provided for @qtyLeftLittle.
  ///
  /// In ar, this message translates to:
  /// **'فاضل قليل'**
  String get qtyLeftLittle;

  /// No description provided for @qtyLeftHalf.
  ///
  /// In ar, this message translates to:
  /// **'فاضل نصه'**
  String get qtyLeftHalf;

  /// No description provided for @qtyLeftMost.
  ///
  /// In ar, this message translates to:
  /// **'فاضل كتير'**
  String get qtyLeftMost;

  /// No description provided for @scanLineToPharmacy.
  ///
  /// In ar, this message translates to:
  /// **'للصيدلية'**
  String get scanLineToPharmacy;

  /// No description provided for @scanPantryWithMedicines.
  ///
  /// In ar, this message translates to:
  /// **'اللي موجود هتزيد كميته، واللي في قايمة المشتريات هيتشال منها، والأدوية هتروح الصيدلية.'**
  String get scanPantryWithMedicines;

  /// No description provided for @scanBankQuestion.
  ///
  /// In ar, this message translates to:
  /// **'البنك سجّل {amount} من {merchant} قبل كده. الفاتورة دي هي نفس الدفعة؟'**
  String scanBankQuestion(String amount, String merchant);

  /// No description provided for @scanBankSame.
  ///
  /// In ar, this message translates to:
  /// **'نفس الدفعة (من غير خصم تاني)'**
  String get scanBankSame;

  /// No description provided for @scanBankCash.
  ///
  /// In ar, this message translates to:
  /// **'دفعتها كاش'**
  String get scanBankCash;

  /// No description provided for @scanModeDeductStock.
  ///
  /// In ar, this message translates to:
  /// **'اخصم + مخزن'**
  String get scanModeDeductStock;

  /// No description provided for @scanModeStockOnly.
  ///
  /// In ar, this message translates to:
  /// **'مخزن بس (مخصومة قبل كده)'**
  String get scanModeStockOnly;

  /// No description provided for @scanModeDeductOnly.
  ///
  /// In ar, this message translates to:
  /// **'اخصم بس'**
  String get scanModeDeductOnly;

  /// No description provided for @scanModePrompt.
  ///
  /// In ar, this message translates to:
  /// **'دفعتها كاش وخصمتها قبل كده؟ اختار:'**
  String get scanModePrompt;

  /// No description provided for @scanDeductOnlyDone.
  ///
  /// In ar, this message translates to:
  /// **'اتسجل المصروف من غير ما يتغير المخزن'**
  String get scanDeductOnlyDone;

  /// No description provided for @scanBankOther.
  ///
  /// In ar, this message translates to:
  /// **'حاجة تانية (سجّل الاتنين)'**
  String get scanBankOther;

  /// No description provided for @scanBankCashHint.
  ///
  /// In ar, this message translates to:
  /// **'حركة البنك دي هتتحسب سحب كاش، والفاتورة هتتخصم من الكاش.'**
  String get scanBankCashHint;

  /// No description provided for @scanDeductQuestion.
  ///
  /// In ar, this message translates to:
  /// **'اخصم {amount} من الرصيد وسجّل الفاتورة، ولا أسجّل البنود في المخزن/السجل بس من غير خصم؟'**
  String scanDeductQuestion(String amount);

  /// No description provided for @scanDeductYes.
  ///
  /// In ar, this message translates to:
  /// **'المخزن + مصروف'**
  String get scanDeductYes;

  /// No description provided for @scanDeductLinesOnly.
  ///
  /// In ar, this message translates to:
  /// **'المخزن بس'**
  String get scanDeductLinesOnly;

  /// No description provided for @dealsTabNearby.
  ///
  /// In ar, this message translates to:
  /// **'المحلات القريبة'**
  String get dealsTabNearby;

  /// No description provided for @dealsFailedTitle.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرناش نجيب العروض'**
  String get dealsFailedTitle;

  /// No description provided for @dealsFailedBody.
  ///
  /// In ar, this message translates to:
  /// **'اتأكد من النت واسحب لتحت عشان تجرب تاني.'**
  String get dealsFailedBody;

  /// No description provided for @dealsCodesHeader.
  ///
  /// In ar, this message translates to:
  /// **'أكواد خصم'**
  String get dealsCodesHeader;

  /// No description provided for @dealsStoresHeader.
  ///
  /// In ar, this message translates to:
  /// **'عروض المحلات'**
  String get dealsStoresHeader;

  /// No description provided for @dealsFootnote.
  ///
  /// In ar, this message translates to:
  /// **'العروض من مصادرها ومتعلَّم عليها بتاريخها — ممكن يكون العرض خلص. زرار أمازون بيفتح بحث في متجر بلدك، وزاد بياخد عمولة صغيرة منه.'**
  String get dealsFootnote;

  /// No description provided for @dealsOnAmazon.
  ///
  /// In ar, this message translates to:
  /// **'على أمازون'**
  String get dealsOnAmazon;

  /// No description provided for @dealsCopied.
  ///
  /// In ar, this message translates to:
  /// **'اتنسخ {code}'**
  String dealsCopied(String code);

  /// No description provided for @dealsCodeTitle.
  ///
  /// In ar, this message translates to:
  /// **'{store} — خصم {off}'**
  String dealsCodeTitle(String store, String off);

  /// No description provided for @dealsPercent.
  ///
  /// In ar, this message translates to:
  /// **'{n}%'**
  String dealsPercent(String n);

  /// No description provided for @dealsPrice.
  ///
  /// In ar, this message translates to:
  /// **'{store} · {price} {currency}'**
  String dealsPrice(String store, String price, String currency);

  /// No description provided for @dealsWasPrice.
  ///
  /// In ar, this message translates to:
  /// **'بدل {price}'**
  String dealsWasPrice(String price);

  /// No description provided for @dealsMinOrder.
  ///
  /// In ar, this message translates to:
  /// **'على طلب {amount} أو أكتر'**
  String dealsMinOrder(String amount);

  /// No description provided for @dealsUntil.
  ///
  /// In ar, this message translates to:
  /// **'لحد {date}'**
  String dealsUntil(String date);

  /// No description provided for @dealsSourceVideo.
  ///
  /// In ar, this message translates to:
  /// **'فيديو المحل'**
  String get dealsSourceVideo;

  /// No description provided for @dealsSourcePost.
  ///
  /// In ar, this message translates to:
  /// **'بوست المحل'**
  String get dealsSourcePost;

  /// No description provided for @dealsSourcePage.
  ///
  /// In ar, this message translates to:
  /// **'صفحة المحل'**
  String get dealsSourcePage;

  /// No description provided for @dealsSourceFlyer.
  ///
  /// In ar, this message translates to:
  /// **'نشرة المحل'**
  String get dealsSourceFlyer;

  /// No description provided for @dealsSourceReceipts.
  ///
  /// In ar, this message translates to:
  /// **'فواتير بيوت حواليك'**
  String get dealsSourceReceipts;

  /// No description provided for @dealsSourcePartner.
  ///
  /// In ar, this message translates to:
  /// **'رابط شراكة'**
  String get dealsSourcePartner;

  /// No description provided for @dealsSourceOther.
  ///
  /// In ar, this message translates to:
  /// **'المصدر'**
  String get dealsSourceOther;

  /// No description provided for @homeDealsTitle.
  ///
  /// In ar, this message translates to:
  /// **'عروض على نواقصك'**
  String get homeDealsTitle;

  /// No description provided for @recipesWeekGroup.
  ///
  /// In ar, this message translates to:
  /// **'خطة الأسبوع'**
  String get recipesWeekGroup;

  /// No description provided for @recipesWeekAction.
  ///
  /// In ar, this message translates to:
  /// **'خطة الأسبوع'**
  String get recipesWeekAction;

  /// No description provided for @recipesAddToPantry.
  ///
  /// In ar, this message translates to:
  /// **'ضيف للمخزن'**
  String get recipesAddToPantry;

  /// No description provided for @recipesWeekDay.
  ///
  /// In ar, this message translates to:
  /// **'اليوم {day}'**
  String recipesWeekDay(int day);

  /// No description provided for @recipesChefSecret.
  ///
  /// In ar, this message translates to:
  /// **'سر الشيف'**
  String get recipesChefSecret;

  /// No description provided for @recipesOnDeal.
  ///
  /// In ar, this message translates to:
  /// **'عليه عرض دلوقتي'**
  String get recipesOnDeal;

  /// No description provided for @recipesFromCreator.
  ///
  /// In ar, this message translates to:
  /// **'من فيديو @{handle}'**
  String recipesFromCreator(String handle);

  /// No description provided for @recipesTrendingGroup.
  ///
  /// In ar, this message translates to:
  /// **'ترند دلوقتي'**
  String get recipesTrendingGroup;

  /// Chef world: the state line once there is an answer.
  ///
  /// In ar, this message translates to:
  /// **'{total, plural, =1{وصفة واحدة} =2{وصفتين} few{{total} وصفات} other{{total} وصفة}} · {ready} منها مكتملة'**
  String chefWorldState(int total, int ready);

  /// No description provided for @chefStateEmpty.
  ///
  /// In ar, this message translates to:
  /// **'المخزن فاضي — ضيف أكلك وأنا أقترح'**
  String get chefStateEmpty;

  /// No description provided for @chefStateReady.
  ///
  /// In ar, this message translates to:
  /// **'جاهزة أقترحلك أكلة من مخزنك'**
  String get chefStateReady;

  /// No description provided for @chefStateThinking.
  ///
  /// In ar, this message translates to:
  /// **'بفكر في أكلة من مخزنك…'**
  String get chefStateThinking;

  /// No description provided for @chefError.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أوصل لشيف زاد. جرّب تاني بعد شوية.'**
  String get chefError;

  /// No description provided for @chefStale.
  ///
  /// In ar, this message translates to:
  /// **'مخزنك اتغيّر من آخر اقتراحات — اطلب جديدة لو حابب.'**
  String get chefStale;

  /// No description provided for @chefReadyTitle.
  ///
  /// In ar, this message translates to:
  /// **'شيف زاد جاهزة'**
  String get chefReadyTitle;

  /// No description provided for @chefReadyBody.
  ///
  /// In ar, this message translates to:
  /// **'دوس «وصفات من مخزني» وهتقولك تطبخ إيه من اللي عندك، واللي ناقصه حاجة بسيطة.'**
  String get chefReadyBody;

  /// No description provided for @chefEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'المخزن فاضي'**
  String get chefEmptyTitle;

  /// No description provided for @chefEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'ضيف اللي عندك في المخزن، وشيف زاد تقترح أكلات منه.'**
  String get chefEmptyBody;

  /// No description provided for @chefAskCta.
  ///
  /// In ar, this message translates to:
  /// **'وصفات من مخزني'**
  String get chefAskCta;

  /// No description provided for @chefAsking.
  ///
  /// In ar, this message translates to:
  /// **'شيف زاد بتفكر…'**
  String get chefAsking;

  /// No description provided for @chefAskAgain.
  ///
  /// In ar, this message translates to:
  /// **'اقتراحات جديدة'**
  String get chefAskAgain;

  /// No description provided for @chefGroupPantry.
  ///
  /// In ar, this message translates to:
  /// **'من مخزونك'**
  String get chefGroupPantry;

  /// No description provided for @chefGroupMore.
  ///
  /// In ar, this message translates to:
  /// **'وجبات تانية'**
  String get chefGroupMore;

  /// No description provided for @chefComplete.
  ///
  /// In ar, this message translates to:
  /// **'مكتملة'**
  String get chefComplete;

  /// No description provided for @chefMissingCount.
  ///
  /// In ar, this message translates to:
  /// **'ناقصك {count}'**
  String chefMissingCount(int count);

  /// No description provided for @chefMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{count} دقيقة'**
  String chefMinutes(int count);

  /// No description provided for @chefHaveHeading.
  ///
  /// In ar, this message translates to:
  /// **'من عندك'**
  String get chefHaveHeading;

  /// No description provided for @chefMissingHeading.
  ///
  /// In ar, this message translates to:
  /// **'ناقصك'**
  String get chefMissingHeading;

  /// No description provided for @chefMethodHeading.
  ///
  /// In ar, this message translates to:
  /// **'الطريقة'**
  String get chefMethodHeading;

  /// No description provided for @chefStepByStep.
  ///
  /// In ar, this message translates to:
  /// **'الوصفة كاملة خطوة بخطوة'**
  String get chefStepByStep;

  /// No description provided for @chefAddMissing.
  ///
  /// In ar, this message translates to:
  /// **'ضيف الناقص لقايمة التسوق ({count})'**
  String chefAddMissing(int count);

  /// No description provided for @chefPhotoCredit.
  ///
  /// In ar, this message translates to:
  /// **'صورة: {photographer} على Pexels'**
  String chefPhotoCredit(String photographer);

  /// No description provided for @chefAddedOne.
  ///
  /// In ar, this message translates to:
  /// **'ضفت صنف لقايمة التسوق.'**
  String get chefAddedOne;

  /// No description provided for @chefAddedMany.
  ///
  /// In ar, this message translates to:
  /// **'ضفت {count} أصناف لقايمة التسوق.'**
  String chefAddedMany(int count);

  /// No description provided for @chefNothingToAdd.
  ///
  /// In ar, this message translates to:
  /// **'الناقص كله في قايمة التسوق أو المخزن.'**
  String get chefNothingToAdd;

  /// No description provided for @chefRatePrompt.
  ///
  /// In ar, this message translates to:
  /// **'عجبتك؟ شيف زاد بتفتكر.'**
  String get chefRatePrompt;

  /// No description provided for @chefLike.
  ///
  /// In ar, this message translates to:
  /// **'عجبتني'**
  String get chefLike;

  /// No description provided for @chefDislike.
  ///
  /// In ar, this message translates to:
  /// **'مش لذوقي'**
  String get chefDislike;

  /// No description provided for @chefDetailIngredients.
  ///
  /// In ar, this message translates to:
  /// **'المقادير'**
  String get chefDetailIngredients;

  /// No description provided for @chefDetailSteps.
  ///
  /// In ar, this message translates to:
  /// **'طريقة التحضير'**
  String get chefDetailSteps;

  /// No description provided for @chefDetailAddToShopping.
  ///
  /// In ar, this message translates to:
  /// **'إضافة الناقص للتسوق'**
  String get chefDetailAddToShopping;

  /// No description provided for @chefDetailClose.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get chefDetailClose;

  /// No description provided for @chefDetailRetry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get chefDetailRetry;

  /// No description provided for @chefDetailLoading.
  ///
  /// In ar, this message translates to:
  /// **'شيف زاد يجهز لك الوصفة…'**
  String get chefDetailLoading;

  /// No description provided for @chefDetailEmpty.
  ///
  /// In ar, this message translates to:
  /// **'شيف زاد مارجّعش الوصفة دي — جرب تاني'**
  String get chefDetailEmpty;

  /// No description provided for @chefDetailSlow.
  ///
  /// In ar, this message translates to:
  /// **'شيف زاد اتأخر في الرد — جرب تاني'**
  String get chefDetailSlow;

  /// No description provided for @chefDetailFailed.
  ///
  /// In ar, this message translates to:
  /// **'عذراً، حدث خطأ أثناء تحميل الوصفة'**
  String get chefDetailFailed;

  /// No description provided for @chefHomeTitle.
  ///
  /// In ar, this message translates to:
  /// **'شيف زاد (اقتراحات ذكية)'**
  String get chefHomeTitle;

  /// No description provided for @chefHomeAllDepleted.
  ///
  /// In ar, this message translates to:
  /// **'مخزونك كله خلص — نزّل النواقص في التسوق وأنا أقترحلك أكل.'**
  String get chefHomeAllDepleted;

  /// No description provided for @chefHomePantryEmpty.
  ///
  /// In ar, this message translates to:
  /// **'ضيف أصناف لمخزونك عشان شيف زاد يقترح لك طبق اليوم.'**
  String get chefHomePantryEmpty;

  /// No description provided for @chefHomeComplete.
  ///
  /// In ar, this message translates to:
  /// **'مكتملة من مخزونك'**
  String get chefHomeComplete;

  /// No description provided for @chefHomeMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{count} د'**
  String chefHomeMinutes(int count);

  /// No description provided for @chefHomeMissingList.
  ///
  /// In ar, this message translates to:
  /// **'ناقصك: {items}'**
  String chefHomeMissingList(String items);

  /// No description provided for @chefHomeAddMissing.
  ///
  /// In ar, this message translates to:
  /// **'ضيفهم لقائمة التسوق'**
  String get chefHomeAddMissing;

  /// No description provided for @chefHomeTapSteps.
  ///
  /// In ar, this message translates to:
  /// **'اضغط للخطوات'**
  String get chefHomeTapSteps;

  /// No description provided for @homeDealsSeeAll.
  ///
  /// In ar, this message translates to:
  /// **'كل العروض'**
  String get homeDealsSeeAll;

  /// No description provided for @homeDealsSearching.
  ///
  /// In ar, this message translates to:
  /// **'بندوّرلك على عروض في محلاتك — اضغط تشوف اللي لقيناه'**
  String get homeDealsSearching;

  /// No description provided for @sheinShop.
  ///
  /// In ar, this message translates to:
  /// **'تسوّق على SHEIN'**
  String get sheinShop;

  /// No description provided for @sheinDisclosure.
  ///
  /// In ar, this message translates to:
  /// **'زاد بياخد عمولة من SHEIN على المشتريات من الروابط دي، من غير ما السعر يزيد عليك.'**
  String get sheinDisclosure;

  /// No description provided for @homeNearbyTitle.
  ///
  /// In ar, this message translates to:
  /// **'ماركتات وصيدليات جنبك'**
  String get homeNearbyTitle;

  /// No description provided for @homeNearbySeeAll.
  ///
  /// In ar, this message translates to:
  /// **'أماكني'**
  String get homeNearbySeeAll;

  /// No description provided for @homeNearbyFind.
  ///
  /// In ar, this message translates to:
  /// **'اعرف الماركتات والصيدليات اللي جنبك — اضغط وحدّد مكانك'**
  String get homeNearbyFind;

  /// No description provided for @homeDealsOrderOnAmazon.
  ///
  /// In ar, this message translates to:
  /// **'اطلبه من أمازون، يوصلك بسرعة'**
  String get homeDealsOrderOnAmazon;

  /// No description provided for @amazonAssociatesDisclosure.
  ///
  /// In ar, this message translates to:
  /// **'بصفتنا شريك في Amazon Associates، زاد بياخد عمولة من المشتريات المؤهلة — من غير أي زيادة عليك.'**
  String get amazonAssociatesDisclosure;

  /// No description provided for @homeDealsWhyNeed.
  ///
  /// In ar, this message translates to:
  /// **'ناقص عندك'**
  String get homeDealsWhyNeed;

  /// No description provided for @homeDealsWhyFavorite.
  ///
  /// In ar, this message translates to:
  /// **'من محلك'**
  String get homeDealsWhyFavorite;

  /// No description provided for @homeDealsWhyFire.
  ///
  /// In ar, this message translates to:
  /// **'خصم كبير'**
  String get homeDealsWhyFire;

  /// No description provided for @homeDealsWhyWant.
  ///
  /// In ar, this message translates to:
  /// **'بتدوّر عليه'**
  String get homeDealsWhyWant;

  /// No description provided for @homeDealsWhySeason.
  ///
  /// In ar, this message translates to:
  /// **'قبل الموسم'**
  String get homeDealsWhySeason;

  /// No description provided for @homeDealsWhyTop.
  ///
  /// In ar, this message translates to:
  /// **'من أقوى الخصومات'**
  String get homeDealsWhyTop;

  /// No description provided for @homeDealsCode.
  ///
  /// In ar, this message translates to:
  /// **'كود {code}'**
  String homeDealsCode(String code);

  /// No description provided for @bankTestLifeEvent.
  ///
  /// In ar, this message translates to:
  /// **'ميعاد أو حدث'**
  String get bankTestLifeEvent;

  /// No description provided for @outOfAttemptsTitle.
  ///
  /// In ar, this message translates to:
  /// **'محاولاتك خلصت'**
  String get outOfAttemptsTitle;

  /// No description provided for @lowAttemptsTitle.
  ///
  /// In ar, this message translates to:
  /// **'محاولاتك قربت تخلص'**
  String get lowAttemptsTitle;

  /// No description provided for @outOfAttemptsBody.
  ///
  /// In ar, this message translates to:
  /// **'شاهد إعلان وخد ٥ رسايل، أو اشترك وارتاح.'**
  String get outOfAttemptsBody;

  /// No description provided for @outOfAttemptsPlans.
  ///
  /// In ar, this message translates to:
  /// **'شوف الباقات'**
  String get outOfAttemptsPlans;

  /// No description provided for @patternTitle.
  ///
  /// In ar, this message translates to:
  /// **'نمط استهلاكك'**
  String get patternTitle;

  /// No description provided for @patternMenuSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'محلاتك، ومواعيد شراك، ودورة كل صنف'**
  String get patternMenuSubtitle;

  /// No description provided for @patternLearningTitle.
  ///
  /// In ar, this message translates to:
  /// **'لسه بتعلّم'**
  String get patternLearningTitle;

  /// No description provided for @patternLearningMessage.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيحسب نمطك كل ليلة من فواتيرك ومصروفك. صوّر فاتورة أو سجّل مصروف وارجع بكرة.'**
  String get patternLearningMessage;

  /// No description provided for @patternReadFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أقرا نمطك دلوقتي. اسحب لتحت وجرّب تاني.'**
  String get patternReadFailed;

  /// No description provided for @patternWeekly.
  ///
  /// In ar, this message translates to:
  /// **'متوسط صرفك في الأسبوع'**
  String get patternWeekly;

  /// No description provided for @patternStores.
  ///
  /// In ar, this message translates to:
  /// **'محلاتك'**
  String get patternStores;

  /// No description provided for @patternStoreLine.
  ///
  /// In ar, this message translates to:
  /// **'{visits} زيارة · {share}% من صرفك فيهم'**
  String patternStoreLine(String visits, String share);

  /// No description provided for @patternWhen.
  ///
  /// In ar, this message translates to:
  /// **'إمتى بتشتري'**
  String get patternWhen;

  /// No description provided for @patternWhenLine.
  ///
  /// In ar, this message translates to:
  /// **'غالباً يوم {day} {part}'**
  String patternWhenLine(String day, String part);

  /// No description provided for @patternEvery.
  ///
  /// In ar, this message translates to:
  /// **'مشوار شرا كل {days} أيام تقريباً'**
  String patternEvery(String days);

  /// No description provided for @patternWhenUnknown.
  ///
  /// In ar, this message translates to:
  /// **'محتاج ٤ مشاوير شرا على الأقل عشان أعرف إمتى بتشتري'**
  String get patternWhenUnknown;

  /// No description provided for @patternPartMorning.
  ///
  /// In ar, this message translates to:
  /// **'الصبح'**
  String get patternPartMorning;

  /// No description provided for @patternPartNoon.
  ///
  /// In ar, this message translates to:
  /// **'الضهر'**
  String get patternPartNoon;

  /// No description provided for @patternPartEvening.
  ///
  /// In ar, this message translates to:
  /// **'المسا'**
  String get patternPartEvening;

  /// No description provided for @patternPartNight.
  ///
  /// In ar, this message translates to:
  /// **'بالليل'**
  String get patternPartNight;

  /// No description provided for @patternItems.
  ///
  /// In ar, this message translates to:
  /// **'دورة كل صنف'**
  String get patternItems;

  /// No description provided for @patternItemsHint.
  ///
  /// In ar, this message translates to:
  /// **'دوس على صنف عشان تقول لزاد بتشتريه كل قد إيه'**
  String get patternItemsHint;

  /// No description provided for @patternItemEvery.
  ///
  /// In ar, this message translates to:
  /// **'كل {days} يوم'**
  String patternItemEvery(String days);

  /// No description provided for @patternSourceCustomer.
  ///
  /// In ar, this message translates to:
  /// **'انت اللي حددتها'**
  String get patternSourceCustomer;

  /// No description provided for @patternSourceLearned.
  ///
  /// In ar, this message translates to:
  /// **'من مرات شراك'**
  String get patternSourceLearned;

  /// No description provided for @patternSourceEstimate.
  ///
  /// In ar, this message translates to:
  /// **'تقدير مبدئي'**
  String get patternSourceEstimate;

  /// No description provided for @patternDueNow.
  ///
  /// In ar, this message translates to:
  /// **'وقت شراه'**
  String get patternDueNow;

  /// No description provided for @patternDueIn.
  ///
  /// In ar, this message translates to:
  /// **'الشرا الجاي بعد {days} يوم'**
  String patternDueIn(String days);

  /// No description provided for @patternEditTitle.
  ///
  /// In ar, this message translates to:
  /// **'بتشتري {item} كل قد إيه؟'**
  String patternEditTitle(String item);

  /// No description provided for @patternEditField.
  ///
  /// In ar, this message translates to:
  /// **'عدد الأيام'**
  String get patternEditField;

  /// No description provided for @patternEditInvalid.
  ///
  /// In ar, this message translates to:
  /// **'اكتب رقم من ١ لـ٣٦٥'**
  String get patternEditInvalid;

  /// No description provided for @patternEditSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get patternEditSave;

  /// No description provided for @patternEditReset.
  ///
  /// In ar, this message translates to:
  /// **'خلّي زاد يحكم'**
  String get patternEditReset;

  /// No description provided for @patternEditNotInPantry.
  ///
  /// In ar, this message translates to:
  /// **'الصنف ده مش في مخزنك دلوقتي'**
  String get patternEditNotInPantry;

  /// No description provided for @patternEditSaved.
  ///
  /// In ar, this message translates to:
  /// **'اتحفظ — زاد هيحسب {item} على كده'**
  String patternEditSaved(String item);

  /// No description provided for @homeBankOffBanner.
  ///
  /// In ar, this message translates to:
  /// **'قراءة رسائل البنك محتاجة تشغيل.. اضغط هنا لإعادة تفعيلها لتحديث رصيدك ومصاريفك تلقائياً'**
  String get homeBankOffBanner;

  /// No description provided for @homeBankStalledHint.
  ///
  /// In ar, this message translates to:
  /// **'لو هي مفعّلة: اطفيها وشغّلها تاني من الصفحة اللي هتفتح.'**
  String get homeBankStalledHint;

  /// No description provided for @homeLocationOffBanner.
  ///
  /// In ar, this message translates to:
  /// **'موقعك غير مفعّل.. فعّل اللوكيشن عشان زاد يربط عروض السوبرماركت والمحلات القريبة منك ويقوم بمهامه صح'**
  String get homeLocationOffBanner;

  /// No description provided for @homeLocationLater.
  ///
  /// In ar, this message translates to:
  /// **'مش دلوقتي'**
  String get homeLocationLater;

  /// No description provided for @channelCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'مفيش طريقة أوصلك بيها'**
  String get channelCardTitle;

  /// No description provided for @channelCardBody.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات مقفولة وتليجرام مش مربوط، فمواعيد الدوا والفواتير وتنبيه الميزانية مش هتوصلك. واحدة منهم كفاية.'**
  String get channelCardBody;

  /// No description provided for @channelCardNotifications.
  ///
  /// In ar, this message translates to:
  /// **'فعّل الإشعارات'**
  String get channelCardNotifications;

  /// No description provided for @channelCardTelegram.
  ///
  /// In ar, this message translates to:
  /// **'اربط تليجرام'**
  String get channelCardTelegram;

  /// No description provided for @briefWhy.
  ///
  /// In ar, this message translates to:
  /// **'ليه؟'**
  String get briefWhy;

  /// No description provided for @briefWhyDose.
  ///
  /// In ar, this message translates to:
  /// **'من جدول {name}: جرعة الساعة {time}، ومفيش تسجيل إنها اتاخدت.'**
  String briefWhyDose(String name, String time);

  /// No description provided for @briefWhyMissed.
  ///
  /// In ar, this message translates to:
  /// **'جرعات النهارده اللي عدّى ميعادها ومااتسجلتش: {count}.'**
  String briefWhyMissed(String count);

  /// No description provided for @briefWhyOverspent.
  ///
  /// In ar, this message translates to:
  /// **'المتاح للدورة دي تحت الصفر: رصيد أول الدورة ناقص اللي اتصرف والالتزامات الثابتة.'**
  String get briefWhyOverspent;

  /// No description provided for @briefWhyRenewal.
  ///
  /// In ar, this message translates to:
  /// **'«{name}» متسجل في اشتراكاتك، وده ميعاد تجديده الجاي.'**
  String briefWhyRenewal(String name);

  /// No description provided for @briefWhyShortage.
  ///
  /// In ar, this message translates to:
  /// **'{name}: فاضل {left}، وده الحد اللي بيبقى عنده ناقص ({threshold}).'**
  String briefWhyShortage(String name, String left, String threshold);

  /// No description provided for @briefWhyRunningOut.
  ///
  /// In ar, this message translates to:
  /// **'{name}: فاضل {left}، وبتستهلك حوالي {perDay} في اليوم.'**
  String briefWhyRunningOut(String name, String left, String perDay);

  /// No description provided for @briefWhyRunningOutApprox.
  ///
  /// In ar, this message translates to:
  /// **'{name}: فاضل {left}، واستهلاكك لسه بيتقاس — حوالي {perDay} في اليوم، فده تقدير.'**
  String briefWhyRunningOutApprox(String name, String left, String perDay);

  /// No description provided for @briefWhyFamily.
  ///
  /// In ar, this message translates to:
  /// **'حد في شات العيلة قال إنها ناقصة، وزاد لقطها وهو بيراجع الشات.'**
  String get briefWhyFamily;

  /// No description provided for @briefMedicineLow.
  ///
  /// In ar, this message translates to:
  /// **'{name} هيخلص بعد {days} يوم'**
  String briefMedicineLow(String name, String days);

  /// No description provided for @briefMedicineLowDetail.
  ///
  /// In ar, this message translates to:
  /// **'اطلب علبة جديدة قبل ما يخلص'**
  String get briefMedicineLowDetail;

  /// No description provided for @briefBudgetDanger.
  ///
  /// In ar, this message translates to:
  /// **'الميزانية في خطر: باقي {daily} في اليوم لـ{days} يوم'**
  String briefBudgetDanger(String daily, String days);

  /// No description provided for @briefBudgetDangerDetail.
  ///
  /// In ar, this message translates to:
  /// **'شوف فلوسي — لسه فيه وقت تلحق'**
  String get briefBudgetDangerDetail;

  /// No description provided for @briefSeasonRamadan.
  ///
  /// In ar, this message translates to:
  /// **'رمضان بعد {days} يوم'**
  String briefSeasonRamadan(String days);

  /// No description provided for @briefSeasonHijjah.
  ///
  /// In ar, this message translates to:
  /// **'العشر من ذي الحجة بعد {days} يوم'**
  String briefSeasonHijjah(String days);

  /// No description provided for @briefSeasonDetail.
  ///
  /// In ar, this message translates to:
  /// **'جهّز الأساسيات قبل ما الأسعار تعلى'**
  String get briefSeasonDetail;

  /// No description provided for @briefWhyMedicineLow.
  ///
  /// In ar, this message translates to:
  /// **'{name}: الحبوب اللي فاضلة ÷ الجرعات في اليوم = {days} يوم.'**
  String briefWhyMedicineLow(String name, String days);

  /// No description provided for @briefWhyBudgetDanger.
  ///
  /// In ar, this message translates to:
  /// **'المتاح {available} على {days} يوم = {daily} في اليوم، ومعدل صرفك لحد دلوقتي بيقول إنه مش هيكفي.'**
  String briefWhyBudgetDanger(String available, String days, String daily);

  /// No description provided for @briefWhySeason.
  ///
  /// In ar, this message translates to:
  /// **'من تقويم أم القرى بتوقيت بلدك — والأسعار بتعلى قبل الموسم.'**
  String get briefWhySeason;

  /// No description provided for @accountRestoreTitle.
  ///
  /// In ar, this message translates to:
  /// **'حسابك مجدول للحذف'**
  String get accountRestoreTitle;

  /// No description provided for @accountRestoreBody.
  ///
  /// In ar, this message translates to:
  /// **'طلبت حذف حسابك، وهيتمسح هو وكل بياناته نهائياً بعد {days} يوم. تحب ترجّعه؟'**
  String accountRestoreBody(int days);

  /// No description provided for @accountRestoreLeave.
  ///
  /// In ar, this message translates to:
  /// **'خروج'**
  String get accountRestoreLeave;

  /// No description provided for @accountRestoreYes.
  ///
  /// In ar, this message translates to:
  /// **'رجّع حسابي'**
  String get accountRestoreYes;

  /// No description provided for @accountRestoreFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر استرجاع الحساب دلوقتي. افتح التطبيق تاني وجرّب.'**
  String get accountRestoreFailed;

  /// No description provided for @settingsCompanionSection.
  ///
  /// In ar, this message translates to:
  /// **'رفيقك'**
  String get settingsCompanionSection;

  /// No description provided for @settingsFoodPatternTitle.
  ///
  /// In ar, this message translates to:
  /// **'صورة أكل البيت'**
  String get settingsFoodPatternTitle;

  /// No description provided for @settingsFoodPatternBody.
  ///
  /// In ar, this message translates to:
  /// **'مرة في الشهر بالكتير، زاد يوصف أكل البيت من المشتريات المتسجلة ويقترح إضافات. وصف مشتريات مش نصيحة طبية.'**
  String get settingsFoodPatternBody;

  /// No description provided for @commuteTitle.
  ///
  /// In ar, this message translates to:
  /// **'أتعلم مواعيد نزولك ورجوعك'**
  String get commuteTitle;

  /// No description provided for @commuteBody.
  ///
  /// In ar, this message translates to:
  /// **'اختياري. مواعيد بس، من غير أماكن ولا مشاوير.'**
  String get commuteBody;

  /// No description provided for @commuteConsentTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد يتعلم مواعيد يومك؟'**
  String get commuteConsentTitle;

  /// No description provided for @commuteConsentBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد هيحسب إمتى بتنزل من البيت وبترجع، من خروجك ورجوعك للبيت. عشان يظبط تنبيهاتك على يومك ويكلمك في الوقت المناسب.\n\nبيتحسب على موبايلك، وللسيرفر بيروح ملخص المواعيد والأيام بس، من غير أي إحداثيات أو أماكن شغل أو خط سير. محدش من العيلة بيشوفه. ولو قفلت المفتاح، بيتمسح من الموبايل والسيرفر.'**
  String get commuteConsentBody;

  /// No description provided for @commuteConsentAgree.
  ///
  /// In ar, this message translates to:
  /// **'موافق'**
  String get commuteConsentAgree;

  /// No description provided for @commuteConsentDecline.
  ///
  /// In ar, this message translates to:
  /// **'لأ، مش دلوقتي'**
  String get commuteConsentDecline;

  /// No description provided for @settingsPetCallsTitle.
  ///
  /// In ar, this message translates to:
  /// **'نداءات زادو'**
  String get settingsPetCallsTitle;

  /// No description provided for @settingsPetCallsBody.
  ///
  /// In ar, this message translates to:
  /// **'زادو بيبعتلك لما يجوع أو يعطش، على تليجرام والإشعارات. قفلها مش بيوقف تحية الصبح ولا العروض.'**
  String get settingsPetCallsBody;

  /// No description provided for @settingsFourthWallTitle.
  ///
  /// In ar, this message translates to:
  /// **'كلام زادو'**
  String get settingsFourthWallTitle;

  /// No description provided for @settingsFourthWallBody.
  ///
  /// In ar, this message translates to:
  /// **'زادو بيعلّق أحياناً على اللمس أو الغياب بجمل قصيرة. قفله وهيسكت، والباقي شغال زي ما هو.'**
  String get settingsFourthWallBody;

  /// No description provided for @homeWidgetSubs.
  ///
  /// In ar, this message translates to:
  /// **'اشتراكات'**
  String get homeWidgetSubs;

  /// No description provided for @homeWidgetSubsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'ضيف اشتراك'**
  String get homeWidgetSubsEmpty;

  /// No description provided for @homeWidgetSubsToday.
  ///
  /// In ar, this message translates to:
  /// **'النهارده'**
  String get homeWidgetSubsToday;

  /// No description provided for @homeWidgetSubsTomorrow.
  ///
  /// In ar, this message translates to:
  /// **'بكرة'**
  String get homeWidgetSubsTomorrow;

  /// No description provided for @homeWidgetSubsInDays.
  ///
  /// In ar, this message translates to:
  /// **'بعد {days} يوم'**
  String homeWidgetSubsInDays(Object days);

  /// No description provided for @homeWidgetPantry.
  ///
  /// In ar, this message translates to:
  /// **'المخزون'**
  String get homeWidgetPantry;

  /// No description provided for @homeWidgetPantryShort.
  ///
  /// In ar, this message translates to:
  /// **'{count} ناقص'**
  String homeWidgetPantryShort(Object count);

  /// No description provided for @homeWidgetPantryFine.
  ///
  /// In ar, this message translates to:
  /// **'كله تمام'**
  String get homeWidgetPantryFine;

  /// No description provided for @homeWidgetPantryCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} صنف'**
  String homeWidgetPantryCount(Object count);

  /// No description provided for @homeWidgetPantryEmpty.
  ///
  /// In ar, this message translates to:
  /// **'ضيف أصناف'**
  String get homeWidgetPantryEmpty;

  /// No description provided for @homeWidgetPharmacy.
  ///
  /// In ar, this message translates to:
  /// **'الصيدلية'**
  String get homeWidgetPharmacy;

  /// No description provided for @homeWidgetPharmacyNone.
  ///
  /// In ar, this message translates to:
  /// **'مفيش جرعات'**
  String get homeWidgetPharmacyNone;

  /// No description provided for @homeWidgetPharmacyActive.
  ///
  /// In ar, this message translates to:
  /// **'{count} دوا'**
  String homeWidgetPharmacyActive(Object count);

  /// No description provided for @homeWidgetPharmacyEmpty.
  ///
  /// In ar, this message translates to:
  /// **'ضيف دوا'**
  String get homeWidgetPharmacyEmpty;

  /// No description provided for @homeWidgetShortages.
  ///
  /// In ar, this message translates to:
  /// **'النواقص'**
  String get homeWidgetShortages;

  /// No description provided for @homeWidgetShortagesCount.
  ///
  /// In ar, this message translates to:
  /// **'{count} تتجاب'**
  String homeWidgetShortagesCount(int count);

  /// No description provided for @homeWidgetShortagesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش نواقص'**
  String get homeWidgetShortagesEmpty;

  /// App bar of the one page that holds my places, the offers and the shops nearby.
  ///
  /// In ar, this message translates to:
  /// **'أماكني وعروضي'**
  String get placesOffersTitle;

  /// No description provided for @placesTabMine.
  ///
  /// In ar, this message translates to:
  /// **'أماكني'**
  String get placesTabMine;

  /// No description provided for @placesOutingsTurnOn.
  ///
  /// In ar, this message translates to:
  /// **'فعّل تسجيل خروجاتي'**
  String get placesOutingsTurnOn;

  /// No description provided for @placesOutingsWaiting.
  ///
  /// In ar, this message translates to:
  /// **'شغال. أول ما تخرج وترجع البيت، خروجتك هتظهر هنا. الخروجة بتتسجل لما تغيب عن البيت من {minMinutes} دقيقة لحد {maxHours} ساعة.'**
  String placesOutingsWaiting(int minMinutes, int maxHours);

  /// No description provided for @familyHeaderTitle.
  ///
  /// In ar, this message translates to:
  /// **'عيلتي'**
  String get familyHeaderTitle;

  /// No description provided for @shellLanguageShort.
  ///
  /// In ar, this message translates to:
  /// **'ع'**
  String get shellLanguageShort;

  /// No description provided for @chefHomeTapHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط وأنا أقترحلك طبق من اللي عندك في المخزون.'**
  String get chefHomeTapHint;

  /// No description provided for @chefFullRecipe.
  ///
  /// In ar, this message translates to:
  /// **'الشرح الكامل وأسرار الشيف'**
  String get chefFullRecipe;

  /// No description provided for @chefSecrets.
  ///
  /// In ar, this message translates to:
  /// **'أسرار الشيف'**
  String get chefSecrets;

  /// No description provided for @chefSourceLink.
  ///
  /// In ar, this message translates to:
  /// **'شوف الوصفة في مصدرها'**
  String get chefSourceLink;

  /// No description provided for @chefSourceHandle.
  ///
  /// In ar, this message translates to:
  /// **'شوف الوصفة عند @{handle}'**
  String chefSourceHandle(Object handle);

  /// No description provided for @chefAsk.
  ///
  /// In ar, this message translates to:
  /// **'اسأل الشيف عن الوصفة دي'**
  String get chefAsk;

  /// No description provided for @chefAskPrefill.
  ///
  /// In ar, this message translates to:
  /// **'يا شيف، في وصفة {name}: '**
  String chefAskPrefill(Object name);

  /// No description provided for @familyTitleOf.
  ///
  /// In ar, this message translates to:
  /// **'عيلة {name}'**
  String familyTitleOf(Object name);

  /// No description provided for @familyMembersCount.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{فرد واحد} =2{فردين} few{{count} أفراد} other{{count} فرد}}'**
  String familyMembersCount(num count);

  /// No description provided for @familyActionInvite.
  ///
  /// In ar, this message translates to:
  /// **'دعوة'**
  String get familyActionInvite;

  /// No description provided for @familyActionShare.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة'**
  String get familyActionShare;

  /// No description provided for @familyActionSos.
  ///
  /// In ar, this message translates to:
  /// **'طوارئ'**
  String get familyActionSos;

  /// No description provided for @familyChatTools.
  ///
  /// In ar, this message translates to:
  /// **'أدوات الشات'**
  String get familyChatTools;

  /// No description provided for @familyChatQuickReplies.
  ///
  /// In ar, this message translates to:
  /// **'ردود سريعة'**
  String get familyChatQuickReplies;

  /// No description provided for @familyChatRequest.
  ///
  /// In ar, this message translates to:
  /// **'طلب مصروف'**
  String get familyChatRequest;

  /// No description provided for @familyChatPoll.
  ///
  /// In ar, this message translates to:
  /// **'تصويت'**
  String get familyChatPoll;

  /// No description provided for @familyChatTask.
  ///
  /// In ar, this message translates to:
  /// **'مهمة جديدة'**
  String get familyChatTask;

  /// No description provided for @familyChatGrocery.
  ///
  /// In ar, this message translates to:
  /// **'طلب بقالة'**
  String get familyChatGrocery;

  /// No description provided for @familyChatSos.
  ///
  /// In ar, this message translates to:
  /// **'نداء طوارئ'**
  String get familyChatSos;

  /// No description provided for @pulseTitle.
  ///
  /// In ar, this message translates to:
  /// **'نبض فلوسك'**
  String get pulseTitle;

  /// No description provided for @pulseLastDays.
  ///
  /// In ar, this message translates to:
  /// **'{days, plural, few{آخر {days} أيام} other{آخر {days} يوم}}'**
  String pulseLastDays(num days);

  /// No description provided for @pulseLess.
  ///
  /// In ar, this message translates to:
  /// **'أقل {pct}% من الفترة اللي قبلها'**
  String pulseLess(Object pct);

  /// No description provided for @pulseMore.
  ///
  /// In ar, this message translates to:
  /// **'أكتر {pct}% من الفترة اللي قبلها'**
  String pulseMore(Object pct);

  /// No description provided for @pulseDaily.
  ///
  /// In ar, this message translates to:
  /// **'متوسط اليوم'**
  String get pulseDaily;

  /// No description provided for @pulsePeak.
  ///
  /// In ar, this message translates to:
  /// **'أعلى يوم'**
  String get pulsePeak;

  /// No description provided for @pulseTop.
  ///
  /// In ar, this message translates to:
  /// **'أكبر بند'**
  String get pulseTop;

  /// No description provided for @pulseAskPrompt.
  ///
  /// In ar, this message translates to:
  /// **'حلل صرفي على {category}'**
  String pulseAskPrompt(Object category);

  /// No description provided for @brainReportWaits.
  ///
  /// In ar, this message translates to:
  /// **'سجل 3 مصاريف وتقرير زاد الكامل يجهز'**
  String get brainReportWaits;

  /// No description provided for @profileLanguageSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'عربي أو English أو Türkçe'**
  String get profileLanguageSubtitle;

  /// No description provided for @profileCompanionTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفيق زاد'**
  String get profileCompanionTitle;

  /// No description provided for @profileCompanionSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'زادو، هدومه وألعابه ولفله'**
  String get profileCompanionSubtitle;

  /// No description provided for @profilePremiumTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد بريميوم'**
  String get profilePremiumTitle;

  /// No description provided for @profilePremiumSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اشتراكك ومميزاتك ورصيدك'**
  String get profilePremiumSubtitle;

  /// No description provided for @tourOpen.
  ///
  /// In ar, this message translates to:
  /// **'جولة في زاد'**
  String get tourOpen;

  /// No description provided for @homeTourButton.
  ///
  /// In ar, this message translates to:
  /// **'جولة'**
  String get homeTourButton;

  /// No description provided for @tourVideo.
  ///
  /// In ar, this message translates to:
  /// **'فيديو عن زاد'**
  String get tourVideo;

  /// No description provided for @tourVideoBody.
  ///
  /// In ar, this message translates to:
  /// **'دقيقة بالصورة والصوت: زاد بيعمل إيه في بيتك'**
  String get tourVideoBody;

  /// No description provided for @tourVideoFailed.
  ///
  /// In ar, this message translates to:
  /// **'الفيديو مااشتغلش على الموبايل ده'**
  String get tourVideoFailed;

  /// No description provided for @profileTourSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'لفّة سريعة على كل حتة في التطبيق'**
  String get profileTourSubtitle;

  /// No description provided for @tourNext.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get tourNext;

  /// No description provided for @tourSkip.
  ///
  /// In ar, this message translates to:
  /// **'تخطي'**
  String get tourSkip;

  /// No description provided for @tourDone.
  ///
  /// In ar, this message translates to:
  /// **'يلا نبدأ'**
  String get tourDone;

  /// No description provided for @tourStepOf.
  ///
  /// In ar, this message translates to:
  /// **'{step} من {total}'**
  String tourStepOf(Object step, Object total);

  /// No description provided for @tourWelcomeTitle.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً بيك في زاد'**
  String get tourWelcomeTitle;

  /// No description provided for @tourWelcomeBody.
  ///
  /// In ar, this message translates to:
  /// **'في نص دقيقة هنوريك كل حاجة فين.'**
  String get tourWelcomeBody;

  /// No description provided for @tourHomeTitle.
  ///
  /// In ar, this message translates to:
  /// **'الرئيسية'**
  String get tourHomeTitle;

  /// No description provided for @tourHomeBody.
  ///
  /// In ar, this message translates to:
  /// **'فلوسك المتاحة، وأهم اللي محتاج يتعمل النهارده.'**
  String get tourHomeBody;

  /// No description provided for @tourSceneTitle.
  ///
  /// In ar, this message translates to:
  /// **'بيتك الحي'**
  String get tourSceneTitle;

  /// No description provided for @tourSceneBody.
  ///
  /// In ar, this message translates to:
  /// **'دوس على أي أوضة تدخلها: المطبخ والصيدلية والمخزن. وزادو عايش فيه، أكّله وارعاه.'**
  String get tourSceneBody;

  /// No description provided for @tourMoneyTitle.
  ///
  /// In ar, this message translates to:
  /// **'فلوسي'**
  String get tourMoneyTitle;

  /// No description provided for @tourMoneyBody.
  ///
  /// In ar, this message translates to:
  /// **'ميزانيتك ومصاريفك والتزاماتك الشهرية في مكان واحد.'**
  String get tourMoneyBody;

  /// No description provided for @tourMicTitle.
  ///
  /// In ar, this message translates to:
  /// **'كلّم زاد'**
  String get tourMicTitle;

  /// No description provided for @tourMicBody.
  ///
  /// In ar, this message translates to:
  /// **'قول «سجل ٥٠ جنيه قهوة» أو اسأل أي سؤال، وزاد يرد عليك.'**
  String get tourMicBody;

  /// No description provided for @tourCameraTitle.
  ///
  /// In ar, this message translates to:
  /// **'صوّر الفاتورة'**
  String get tourCameraTitle;

  /// No description provided for @tourCameraBody.
  ///
  /// In ar, this message translates to:
  /// **'صوّر إيصال، وزاد يسجله في مصاريفك ويضيف الحاجات للمخزن.'**
  String get tourCameraBody;

  /// No description provided for @tourHouseTitle.
  ///
  /// In ar, this message translates to:
  /// **'بيتي'**
  String get tourHouseTitle;

  /// No description provided for @tourHouseBody.
  ///
  /// In ar, this message translates to:
  /// **'المخزن والنواقص والصيدلية ووصفات الشيف.'**
  String get tourHouseBody;

  /// No description provided for @tourMoreTitle.
  ///
  /// In ar, this message translates to:
  /// **'المزيد'**
  String get tourMoreTitle;

  /// No description provided for @tourMoreBody.
  ///
  /// In ar, this message translates to:
  /// **'عقل زاد وحسابك وكل المزايا.'**
  String get tourMoreBody;

  /// No description provided for @tourFamilyTitle.
  ///
  /// In ar, this message translates to:
  /// **'عيلتي'**
  String get tourFamilyTitle;

  /// No description provided for @tourFamilyBody.
  ///
  /// In ar, this message translates to:
  /// **'أفراد العيلة والمصروف المشترك والمهام في مكان واحد.'**
  String get tourFamilyBody;

  /// No description provided for @homeQuickRecipes.
  ///
  /// In ar, this message translates to:
  /// **'نطبخ إيه؟'**
  String get homeQuickRecipes;

  /// No description provided for @homeQuickOffers.
  ///
  /// In ar, this message translates to:
  /// **'عروض اليوم'**
  String get homeQuickOffers;

  /// No description provided for @tourBellTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get tourBellTitle;

  /// No description provided for @tourBellBody.
  ///
  /// In ar, this message translates to:
  /// **'كل تنبيهات زاد وتذكيراته في مكان واحد.'**
  String get tourBellBody;

  /// No description provided for @shoppingBasketEmpty.
  ///
  /// In ar, this message translates to:
  /// **'السلة فاضية — ضيف اللي ناقصك'**
  String get shoppingBasketEmpty;

  /// Ad reward piece: one voice question.
  ///
  /// In ar, this message translates to:
  /// **'سؤال صوتي'**
  String get rewardVoiceOne;

  /// Ad reward piece: several voice questions; n in Arabic digits.
  ///
  /// In ar, this message translates to:
  /// **'{n} أسئلة صوتية'**
  String rewardVoiceMany(String n);

  /// Ad reward piece: one image.
  ///
  /// In ar, this message translates to:
  /// **'صورة'**
  String get rewardImageOne;

  /// Ad reward piece: several images.
  ///
  /// In ar, this message translates to:
  /// **'{n} صور'**
  String rewardImageMany(String n);

  /// Count of chat messages: one.
  ///
  /// In ar, this message translates to:
  /// **'رسالة'**
  String get messagesOne;

  /// Count of chat messages: two.
  ///
  /// In ar, this message translates to:
  /// **'رسالتين'**
  String get messagesTwo;

  /// Count of chat messages: 3 to 10.
  ///
  /// In ar, this message translates to:
  /// **'{n} رسايل'**
  String messagesFew(String n);

  /// Count of chat messages: 11 and up.
  ///
  /// In ar, this message translates to:
  /// **'{n} رسالة'**
  String messagesMany(String n);

  /// Quota sheet row: chat messages.
  ///
  /// In ar, this message translates to:
  /// **'رسايل'**
  String get quotaKindMessages;

  /// Quota sheet row: voice questions.
  ///
  /// In ar, this message translates to:
  /// **'أسئلة صوتية'**
  String get quotaKindVoice;

  /// Quota sheet row: images.
  ///
  /// In ar, this message translates to:
  /// **'صور'**
  String get quotaKindImages;

  /// Quota sheet: what is left of a cycle.
  ///
  /// In ar, this message translates to:
  /// **'{left} من {total}'**
  String quotaOfTotal(String left, String total);

  /// Quota sheet: a scan costs one image.
  ///
  /// In ar, this message translates to:
  /// **'صورة من رصيد الصور'**
  String get quotaScanFromImages;

  /// Live price strip: loading.
  ///
  /// In ar, this message translates to:
  /// **'جاري جلب الأسعار...'**
  String get tickerLoading;

  /// Live price strip: fetch failed, tap to retry.
  ///
  /// In ar, this message translates to:
  /// **'تعذر جلب الأسعار الحية الآن — جرب تاني'**
  String get tickerError;

  /// Live price strip: nothing yet, tap to refresh.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش أسعار حية لبلدك — اضغط للتحديث'**
  String get tickerEmpty;

  /// Live price strip: refresh icon (screen reader).
  ///
  /// In ar, this message translates to:
  /// **'تحديث الأسعار'**
  String get tickerRefresh;

  /// Live price strip: button to report a price.
  ///
  /// In ar, this message translates to:
  /// **'ساهم بسعر'**
  String get tickerContribute;

  /// Household screen title.
  ///
  /// In ar, this message translates to:
  /// **'البيت'**
  String get householdTitle;

  /// Household screen: prices button.
  ///
  /// In ar, this message translates to:
  /// **'الأسعار'**
  String get householdPrices;

  /// Household screen: family button.
  ///
  /// In ar, this message translates to:
  /// **'العيلة'**
  String get householdFamily;

  /// Household tab: pantry.
  ///
  /// In ar, this message translates to:
  /// **'المخزن'**
  String get householdPantry;

  /// Household tab: missing items and shopping.
  ///
  /// In ar, this message translates to:
  /// **'نواقص وتسوق'**
  String get householdShopping;

  /// Household tab: pharmacy.
  ///
  /// In ar, this message translates to:
  /// **'الصيدلية'**
  String get householdPharmacy;

  /// Household tab: recipes.
  ///
  /// In ar, this message translates to:
  /// **'وصفات'**
  String get householdRecipes;

  /// Notification center title.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get notifTitle;

  /// Notification center: unread count.
  ///
  /// In ar, this message translates to:
  /// **'{count} غير مقروء'**
  String notifUnread(int count);

  /// Notification center: speak button.
  ///
  /// In ar, this message translates to:
  /// **'قراءة التنبيهات صوتيًا'**
  String get notifReadAloud;

  /// Notification center: empty title.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد إشعارات حالياً.'**
  String get notifEmptyTitle;

  /// Notification center: empty guidance.
  ///
  /// In ar, this message translates to:
  /// **'هنعلمك أول ما يحصل حاجة تستاهل انتباهك'**
  String get notifEmptyBody;

  /// Notification center section: pending bank transactions.
  ///
  /// In ar, this message translates to:
  /// **'عمليات بنكية بانتظارك'**
  String get notifBankSection;

  /// Notification center section: local insights.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات ذكاء زاد'**
  String get notifInsightsSection;

  /// Notification center section: brain alerts.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات عقل زاد'**
  String get notifBrainSection;

  /// Notification center section: app notifications.
  ///
  /// In ar, this message translates to:
  /// **'إشعارات التطبيق'**
  String get notifAppSection;

  /// Insight dismiss reason: not important.
  ///
  /// In ar, this message translates to:
  /// **'مش مهم'**
  String get notifNotImportant;

  /// Insight dismiss reason: wrong number.
  ///
  /// In ar, this message translates to:
  /// **'الرقم غلط'**
  String get notifWrongNumber;

  /// Insight dismiss reason: already known.
  ///
  /// In ar, this message translates to:
  /// **'عرفت خلاص'**
  String get notifAlreadyKnew;

  /// Notification: button to open a product on Amazon.
  ///
  /// In ar, this message translates to:
  /// **'{name} على أمازون'**
  String notifOnAmazon(String name);

  /// Home bell tooltip.
  ///
  /// In ar, this message translates to:
  /// **'التنبيهات'**
  String get notifBell;

  /// Home bell tooltip with unread count.
  ///
  /// In ar, this message translates to:
  /// **'التنبيهات — {count} مش مقروء'**
  String notifBellUnread(int count);

  /// Shopping: smart fill failed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أوصل لزاد دلوقتي. جرّب تاني.'**
  String get shopNoReach;

  /// Shopping: quick-add field hint.
  ///
  /// In ar, this message translates to:
  /// **'محتاج تشتري إيه؟'**
  String get shopAddHint;

  /// Shopping: quick-add button.
  ///
  /// In ar, this message translates to:
  /// **'ضيف'**
  String get shopAddTooltip;

  /// Shopping: open the add sheet / its title.
  ///
  /// In ar, this message translates to:
  /// **'إضافة منتج للقائمة'**
  String get shopAddProduct;

  /// Shopping: ask Zad to fill the list.
  ///
  /// In ar, this message translates to:
  /// **'تعبئة ذكية'**
  String get shopSmartFill;

  /// Shopping: share the list on WhatsApp.
  ///
  /// In ar, this message translates to:
  /// **'واتساب'**
  String get shopWhatsApp;

  /// Shopping priority: high.
  ///
  /// In ar, this message translates to:
  /// **'حرج'**
  String get shopPriorityHigh;

  /// Shopping priority: medium.
  ///
  /// In ar, this message translates to:
  /// **'متوسط'**
  String get shopPriorityMedium;

  /// Shopping priority: low.
  ///
  /// In ar, this message translates to:
  /// **'منخفض'**
  String get shopPriorityLow;

  /// Shopping: empty title.
  ///
  /// In ar, this message translates to:
  /// **'مفيش ناقص دلوقتي'**
  String get shopEmptyTitle;

  /// Shopping: empty guidance.
  ///
  /// In ar, this message translates to:
  /// **'ضيف اللي ناقصك في قايمة التسوق وهيظهر هنا بصورته'**
  String get shopEmptyBody;

  /// Shopping: filter has no rows.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد عناصر بهذا التصنيف'**
  String get shopFilterEmptyTitle;

  /// Shopping: filter empty guidance.
  ///
  /// In ar, this message translates to:
  /// **'جرّب أولوية تانية.'**
  String get shopFilterEmptyBody;

  /// Shopping: bought section header.
  ///
  /// In ar, this message translates to:
  /// **'اتشترى'**
  String get shopBought;

  /// Shopping budget header title.
  ///
  /// In ar, this message translates to:
  /// **'سلة زاد الذكية'**
  String get shopBasketTitle;

  /// Shopping budget header: only some lines priced.
  ///
  /// In ar, this message translates to:
  /// **'تقدير لـ {priced} من {lines} صنف — «تعبئة ذكية» تقدّر الباقي'**
  String shopBasketPartial(int priced, int lines);

  /// Shopping budget header: no budget known.
  ///
  /// In ar, this message translates to:
  /// **'الميزانية المتبقية: —'**
  String get shopBudgetLeftUnknown;

  /// Shopping budget header: budget left.
  ///
  /// In ar, this message translates to:
  /// **'الميزانية المتبقية: {amount}'**
  String shopBudgetLeft(String amount);

  /// Shopping budget header: share of budget.
  ///
  /// In ar, this message translates to:
  /// **'{pct}% من الميزانية'**
  String shopBudgetPct(int pct);

  /// Shopping budget header: over budget.
  ///
  /// In ar, this message translates to:
  /// **'هذه القائمة تتجاوز الميزانية المتبقية!'**
  String get shopOverBudget;

  /// Household shopping list, over budget: this line can wait.
  ///
  /// In ar, this message translates to:
  /// **'ممكن تستنى'**
  String get shopCanWait;

  /// Household shopping list: which member added the line.
  ///
  /// In ar, this message translates to:
  /// **'أضافه {name}'**
  String shopAddedBy(String name);

  /// Shopping: suggestions title.
  ///
  /// In ar, this message translates to:
  /// **'قد تحتاج أيضاً'**
  String get shopMayNeed;

  /// Shopping: add a suggestion.
  ///
  /// In ar, this message translates to:
  /// **'إضافة للقائمة'**
  String get shopAddToList;

  /// Shopping line: pantry stock is low.
  ///
  /// In ar, this message translates to:
  /// **'في البيت {qty} بس'**
  String shopStockLow(String qty);

  /// Shopping line: pantry has enough.
  ///
  /// In ar, this message translates to:
  /// **'في البيت {qty} — مش ناقص'**
  String shopStockEnough(String qty);

  /// Shopping line: predicted days left.
  ///
  /// In ar, this message translates to:
  /// **'ينفد بعد {days} أيام'**
  String shopRunsOutIn(int days);

  /// Shopping line: matches a recorded allergy.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه حساسية: {allergen}'**
  String shopAllergyBadge(String allergen);

  /// Screen reader label of the allergy badge.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه حساسية: {allergen} في {item}'**
  String shopAllergySemantics(String allergen, String item);

  /// Shopping: snackbar after ticking a line.
  ///
  /// In ar, this message translates to:
  /// **'تم شراء {name}'**
  String shopBoughtItem(String name);

  /// Shopping: confirm removing a family of lines.
  ///
  /// In ar, this message translates to:
  /// **'تشيل {name} من القائمة؟'**
  String shopRemoveGroupTitle(String name);

  /// Shopping: confirm body.
  ///
  /// In ar, this message translates to:
  /// **'هيتشالوا {count} سطور مع بعض.'**
  String shopRemoveGroupBody(int count);

  /// Shopping: confirm removing the group.
  ///
  /// In ar, this message translates to:
  /// **'شيلهم'**
  String get shopRemoveThem;

  /// Shopping: a family of lines.
  ///
  /// In ar, this message translates to:
  /// **'{name} · {count} أنواع'**
  String shopGroupKinds(String name, int count);

  /// Shopping: collapse a family.
  ///
  /// In ar, this message translates to:
  /// **'اخفي الأنواع'**
  String get shopHideKinds;

  /// Shopping: expand a family.
  ///
  /// In ar, this message translates to:
  /// **'وريني الأنواع'**
  String get shopShowKinds;

  /// Shopping add sheet: name field.
  ///
  /// In ar, this message translates to:
  /// **'اسم المنتج'**
  String get shopFieldName;

  /// Shopping add sheet: quantity field.
  ///
  /// In ar, this message translates to:
  /// **'الكمية'**
  String get shopFieldQty;

  /// Shopping add sheet: price field.
  ///
  /// In ar, this message translates to:
  /// **'السعر التقديري'**
  String get shopFieldPrice;

  /// Shopping add sheet: store field.
  ///
  /// In ar, this message translates to:
  /// **'المتجر (اختياري)'**
  String get shopFieldStore;

  /// Pantry: empty title.
  ///
  /// In ar, this message translates to:
  /// **'المخزون فارغ'**
  String get pantryEmptyTitle;

  /// Pantry: empty guidance.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ بإضافة منتجات لتنظم مخزون منزلك'**
  String get pantryEmptyBody;

  /// Pantry: scan button on the empty state.
  ///
  /// In ar, this message translates to:
  /// **'تصوير'**
  String get pantryScan;

  /// Pantry: search found nothing.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد نتائج'**
  String get pantrySearchEmptyTitle;

  /// Pantry: search empty guidance.
  ///
  /// In ar, this message translates to:
  /// **'جرّب البحث بكلمة مختلفة'**
  String get pantrySearchEmptyBody;

  /// Pantry: everything ran out, title.
  ///
  /// In ar, this message translates to:
  /// **'كل اللي خلص على قايمة التسوق'**
  String get pantryAllOutTitle;

  /// Pantry: everything ran out, guidance.
  ///
  /// In ar, this message translates to:
  /// **'اشطبه هناك لما تشتريه وهيرجع هنا'**
  String get pantryAllOutBody;

  /// Pantry: scan FAB.
  ///
  /// In ar, this message translates to:
  /// **'تصوير المخزون'**
  String get pantryScanTooltip;

  /// Pantry: manual add FAB.
  ///
  /// In ar, this message translates to:
  /// **'إضافة يدوية'**
  String get pantryAddManual;

  /// Pantry: low-stock banner.
  ///
  /// In ar, this message translates to:
  /// **'نواقص المخزون ({count})'**
  String pantryLowBanner(int count);

  /// Pantry: low-stock banner suffix.
  ///
  /// In ar, this message translates to:
  /// **' (غير محدد)'**
  String get pantryUnspecified;

  /// Pantry: move a low item to the shopping list.
  ///
  /// In ar, this message translates to:
  /// **'نزّلها في التسوق'**
  String get pantryToShopping;

  /// Pantry: expiring section title.
  ///
  /// In ar, this message translates to:
  /// **'ينتهي قريباً'**
  String get pantryExpiringSoon;

  /// Pantry: ask for a recipe from expiring items.
  ///
  /// In ar, this message translates to:
  /// **'اقتراح وصفة'**
  String get pantrySuggestRecipe;

  /// Pantry: item past its date.
  ///
  /// In ar, this message translates to:
  /// **'منتهي الصلاحية'**
  String get pantryExpired;

  /// Pantry row: days until the item runs out at the home's rate.
  ///
  /// In ar, this message translates to:
  /// **'يخلص خلال {days} يوم'**
  String pantryRunsOutIn(int days);

  /// Pantry row: at the home's rate the item is used up; ask to confirm.
  ///
  /// In ar, this message translates to:
  /// **'المفروض خلص'**
  String get pantryShouldBeOut;

  /// Pantry: days until expiry.
  ///
  /// In ar, this message translates to:
  /// **'باقي {days} يوم'**
  String pantryDaysLeft(String days);

  /// Pantry: low-stock tag.
  ///
  /// In ar, this message translates to:
  /// **'منخفض'**
  String get pantryLow;

  /// Pantry: short expired tag.
  ///
  /// In ar, this message translates to:
  /// **'منتهي'**
  String get pantryExpiredShort;

  /// Pantry: days tag.
  ///
  /// In ar, this message translates to:
  /// **'{days} يوم'**
  String pantryDays(int days);

  /// Pantry: decrement.
  ///
  /// In ar, this message translates to:
  /// **'استهلاك واحدة'**
  String get pantryUseOne;

  /// Pantry: increment.
  ///
  /// In ar, this message translates to:
  /// **'زيادة واحدة'**
  String get pantryAddOne;

  /// Pantry: edit an item.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الصنف'**
  String get pantryEditItem;

  /// Pantry: out-of-stock tag.
  ///
  /// In ar, this message translates to:
  /// **'خلص'**
  String get pantryOut;

  /// Pantry: kinds in a family.
  ///
  /// In ar, this message translates to:
  /// **'{count} أنواع'**
  String pantryKinds(int count);

  /// Pantry: expand a family.
  ///
  /// In ar, this message translates to:
  /// **'اعرض الأنواع'**
  String get pantryShowKinds;

  /// Pantry family: decrement.
  ///
  /// In ar, this message translates to:
  /// **'استهلكت واحدة'**
  String get pantryUsedOne;

  /// Pantry family: increment.
  ///
  /// In ar, this message translates to:
  /// **'زوّد واحدة'**
  String get pantryIncreaseOne;

  /// Pantry shortage card: quantity.
  ///
  /// In ar, this message translates to:
  /// **'الكمية: {qty}'**
  String pantryQty(String qty);

  /// Pantry shortage card: added to shopping.
  ///
  /// In ar, this message translates to:
  /// **'أُضيفت'**
  String get pantryAdded;

  /// Pantry add dialog title.
  ///
  /// In ar, this message translates to:
  /// **'إضافة منتج جديد'**
  String get pantryAddTitle;

  /// Pantry add dialog: close.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get pantryClose;

  /// Pantry add dialog: name hint.
  ///
  /// In ar, this message translates to:
  /// **'مثلاً: حليب'**
  String get pantryNameHint;

  /// Pantry dialogs: unit field.
  ///
  /// In ar, this message translates to:
  /// **'الوحدة'**
  String get pantryUnit;

  /// Pantry add dialog: category field.
  ///
  /// In ar, this message translates to:
  /// **'القسم'**
  String get pantryCategory;

  /// Pantry add dialog: expiry field.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الصلاحية (اختياري)'**
  String get pantryExpiryField;

  /// Necessity level: must not run out.
  ///
  /// In ar, this message translates to:
  /// **'ضروري'**
  String get necessityEssential;

  /// Necessity level: the ordinary one.
  ///
  /// In ar, this message translates to:
  /// **'مهم'**
  String get necessityImportant;

  /// Necessity level: bought now and then.
  ///
  /// In ar, this message translates to:
  /// **'كمالي'**
  String get necessityLuxury;

  /// Pantry edit: Zad decides the level.
  ///
  /// In ar, this message translates to:
  /// **'تلقائي'**
  String get necessityAuto;

  /// Pantry edit: line under the necessity choice.
  ///
  /// In ar, this message translates to:
  /// **'تلقائي يعني زاد يقرر. الكمالي مش بيتحسب ناقص.'**
  String get pantryNecessityHelp;

  /// Pantry add/edit: the expiry field when no date is set; tapping opens the calendar.
  ///
  /// In ar, this message translates to:
  /// **'اختار التاريخ'**
  String get pantryExpiryPick;

  /// Pantry add: the guessed expiry from the item kind, shown as an estimate, never as a fact.
  ///
  /// In ar, this message translates to:
  /// **'تقديري: {date}'**
  String pantryExpiryEstimate(String date);

  /// Pantry add: under the estimate — it is saved unless changed.
  ///
  /// In ar, this message translates to:
  /// **'لو سبته كده هحفظ التاريخ التقديري، غيّره لو عارف التاريخ الحقيقي'**
  String get pantryExpiryEstimateNote;

  /// Pantry add/edit: quick chip, expires in three days.
  ///
  /// In ar, this message translates to:
  /// **'٣ أيام'**
  String get pantryExpiryIn3Days;

  /// Pantry add/edit: quick chip, expires in a week.
  ///
  /// In ar, this message translates to:
  /// **'أسبوع'**
  String get pantryExpiryInWeek;

  /// Pantry add/edit: quick chip, expires in a month.
  ///
  /// In ar, this message translates to:
  /// **'شهر'**
  String get pantryExpiryInMonth;

  /// Pantry add/edit: tooltip of the × that removes the expiry date.
  ///
  /// In ar, this message translates to:
  /// **'امسح التاريخ'**
  String get pantryExpiryClear;

  /// Notification center: spoken when there is nothing new.
  ///
  /// In ar, this message translates to:
  /// **'مفيش تنبيهات جديدة'**
  String get notifNoneNew;

  /// Pantry card: one tap sets the item to zero (a use, recorded as such).
  ///
  /// In ar, this message translates to:
  /// **'خلص'**
  String get pantryFinish;

  /// Pantry: after «خلص».
  ///
  /// In ar, this message translates to:
  /// **'{name} خلص'**
  String pantryFinishedSnack(String name);

  /// Pantry: undo the last «خلص».
  ///
  /// In ar, this message translates to:
  /// **'تراجع'**
  String get pantryUndo;

  /// Pantry edit dialog: delete the row.
  ///
  /// In ar, this message translates to:
  /// **'حذف الصنف'**
  String get pantryDeleteItem;

  /// Empty pantry: starter card title.
  ///
  /// In ar, this message translates to:
  /// **'ضيف أساسيات بيتك بلمسة'**
  String get pantryStarterTitle;

  /// Empty pantry: starter card body.
  ///
  /// In ar, this message translates to:
  /// **'علّم على اللي عندك دلوقتي، وزاد يتابعه ويقولك قبل ما يخلص.'**
  String get pantryStarterBody;

  /// Empty pantry: add the ticked basics.
  ///
  /// In ar, this message translates to:
  /// **'ضيف {count}'**
  String pantryStarterAdd(int count);

  /// Empty pantry: the one camera way in.
  ///
  /// In ar, this message translates to:
  /// **'أو صوّر فاتورة الشرا'**
  String get pantryStarterReceipt;

  /// Introduce-yourself screen: title.
  ///
  /// In ar, this message translates to:
  /// **'عرّفني بيك'**
  String get introTitle;

  /// Introduce-yourself: lead line.
  ///
  /// In ar, this message translates to:
  /// **'خمس أسئلة وسؤال اختياري، عشان أكلمك صح وآخد بالي من اللي في رعايتك.'**
  String get introLead;

  /// Introduce-yourself: name question.
  ///
  /// In ar, this message translates to:
  /// **'أناديك بإيه؟'**
  String get introNameQuestion;

  /// Introduce-yourself: name hint.
  ///
  /// In ar, this message translates to:
  /// **'اسمك أو اسم الدلع'**
  String get introNameHint;

  /// Introduce-yourself: gender question.
  ///
  /// In ar, this message translates to:
  /// **'أكلمك بصيغة إيه؟'**
  String get introGenderQuestion;

  /// Gender chip.
  ///
  /// In ar, this message translates to:
  /// **'راجل'**
  String get introGenderMale;

  /// Gender chip.
  ///
  /// In ar, this message translates to:
  /// **'ست'**
  String get introGenderFemale;

  /// Introduce-yourself: role question.
  ///
  /// In ar, this message translates to:
  /// **'إنت مين في البيت؟'**
  String get introRoleQuestion;

  /// Role chip (stored as father).
  ///
  /// In ar, this message translates to:
  /// **'أب'**
  String get introRoleFather;

  /// Role chip (stored as mother).
  ///
  /// In ar, this message translates to:
  /// **'أم'**
  String get introRoleMother;

  /// Role chip.
  ///
  /// In ar, this message translates to:
  /// **'زوج'**
  String get introRoleHusband;

  /// Role chip.
  ///
  /// In ar, this message translates to:
  /// **'زوجة'**
  String get introRoleWife;

  /// Role chip.
  ///
  /// In ar, this message translates to:
  /// **'ابن'**
  String get introRoleSon;

  /// Role chip.
  ///
  /// In ar, this message translates to:
  /// **'بنت'**
  String get introRoleDaughter;

  /// Role chip (stored as single).
  ///
  /// In ar, this message translates to:
  /// **'عايش لوحدي'**
  String get introRoleSingle;

  /// Role chip.
  ///
  /// In ar, this message translates to:
  /// **'طالب'**
  String get introRoleStudent;

  /// Role chip.
  ///
  /// In ar, this message translates to:
  /// **'جد/جدة'**
  String get introRoleGrandparent;

  /// Role chip (stored as other).
  ///
  /// In ar, this message translates to:
  /// **'غير كده'**
  String get introRoleOther;

  /// Introduce-yourself: cares-for question.
  ///
  /// In ar, this message translates to:
  /// **'مين في رعايتك؟'**
  String get introCaresQuestion;

  /// Cares-for hint.
  ///
  /// In ar, this message translates to:
  /// **'اختار كل اللي ينطبق.'**
  String get introCaresHint;

  /// Cares-for chip (stored as children).
  ///
  /// In ar, this message translates to:
  /// **'أولادي'**
  String get introCaresChildren;

  /// Cares-for chip.
  ///
  /// In ar, this message translates to:
  /// **'أبويا أو أمي'**
  String get introCaresParents;

  /// Cares-for chip.
  ///
  /// In ar, this message translates to:
  /// **'زوجي أو زوجتي'**
  String get introCaresSpouse;

  /// Cares-for chip.
  ///
  /// In ar, this message translates to:
  /// **'إخواتي'**
  String get introCaresSiblings;

  /// Cares-for chip.
  ///
  /// In ar, this message translates to:
  /// **'جدي أو جدتي'**
  String get introCaresGrandparents;

  /// Cares-for: the empty answer.
  ///
  /// In ar, this message translates to:
  /// **'محدش — مسؤول عن نفسي بس'**
  String get introCaresNobody;

  /// Introduce-yourself: household size (zad_customer_profile.household_size).
  ///
  /// In ar, this message translates to:
  /// **'كام واحد عايش في البيت؟'**
  String get introHouseholdQuestion;

  /// Household size hint.
  ///
  /// In ar, this message translates to:
  /// **'معاك إنت. عشان أحسب استهلاك البيت صح.'**
  String get introHouseholdHint;

  /// Household size chip: seven and up (stored as 7).
  ///
  /// In ar, this message translates to:
  /// **'7 أو أكتر'**
  String get introHouseholdMany;

  /// Introduction screen: title of the optional home-traits question.
  ///
  /// In ar, this message translates to:
  /// **'إيه اللي بيوصف بيتك؟'**
  String get introTraitsQuestion;

  /// Introduction screen: hint saying the home-traits question can be skipped.
  ///
  /// In ar, this message translates to:
  /// **'اختياري. اختار اللي ينطبق، أو سيبه.'**
  String get introTraitsHint;

  /// Home trait chip: recently married.
  ///
  /// In ar, this message translates to:
  /// **'عرسان جداد'**
  String get introTraitNewlywed;

  /// Home trait chip: a student living abroad.
  ///
  /// In ar, this message translates to:
  /// **'بدرس بعيد عن بلدي'**
  String get introTraitStudentAbroad;

  /// Home trait chip: raising children alone.
  ///
  /// In ar, this message translates to:
  /// **'بربي ولادي لوحدي'**
  String get introTraitSingleParent;

  /// Home trait chip: nobody else in the home.
  ///
  /// In ar, this message translates to:
  /// **'في البيت لوحدي'**
  String get introTraitAlone;

  /// Introduce-yourself: pay day.
  ///
  /// In ar, this message translates to:
  /// **'بتقبض يوم كام في الشهر؟'**
  String get introPayDayQuestion;

  /// Pay day hint.
  ///
  /// In ar, this message translates to:
  /// **'اختياري — عشان أحسب شهرك من يوم القبض.'**
  String get introPayDayHint;

  /// Pay day: no answer.
  ///
  /// In ar, this message translates to:
  /// **'مش ثابت / مش عايز أقول'**
  String get introPayDayNone;

  /// Pay day option.
  ///
  /// In ar, this message translates to:
  /// **'يوم {day}'**
  String introPayDay(int day);

  /// Introduce-yourself: save button.
  ///
  /// In ar, this message translates to:
  /// **'يلا بينا'**
  String get introSave;

  /// Introduce-yourself: save failed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أحفظ — اتأكد من النت وجرّب تاني.'**
  String get introSaveFailed;

  /// First-steps screen title.
  ///
  /// In ar, this message translates to:
  /// **'أول خطوة'**
  String get firstStepsTitle;

  /// First steps: lead.
  ///
  /// In ar, this message translates to:
  /// **'تلات خطوات في دقيقتين، وزاد يبدأ يشتغل معاك من النهارده.'**
  String get firstStepsLead;

  /// First steps: step 1.
  ///
  /// In ar, this message translates to:
  /// **'سجّل أول مصروف'**
  String get firstStepsSpendTitle;

  /// First steps: step 1 body.
  ///
  /// In ar, this message translates to:
  /// **'أي حاجة صرفتها النهارده — قهوة، مواصلات، عيش. من هنا زاد بيبدأ يفهم شهرك.'**
  String get firstStepsSpendBody;

  /// First steps: step 1 done.
  ///
  /// In ar, this message translates to:
  /// **'اتسجل ✓'**
  String get firstStepsSpendDone;

  /// First steps: step 1 button.
  ///
  /// In ar, this message translates to:
  /// **'سجّل مصروف'**
  String get firstStepsSpendAction;

  /// First steps: step 2.
  ///
  /// In ar, this message translates to:
  /// **'فعّل الإشعارات'**
  String get firstStepsAlertsTitle;

  /// First steps: step 2 body.
  ///
  /// In ar, this message translates to:
  /// **'عشان أقولك لما الميزانية تقرب تخلص، وتوصلك مواعيد الدوا والفواتير في وقتها.'**
  String get firstStepsAlertsBody;

  /// First steps: step 2 done.
  ///
  /// In ar, this message translates to:
  /// **'متفعّلة ✓'**
  String get firstStepsAlertsDone;

  /// First steps: step 2 button.
  ///
  /// In ar, this message translates to:
  /// **'فعّل'**
  String get firstStepsAlertsAction;

  /// First steps: step 3.
  ///
  /// In ar, this message translates to:
  /// **'اربط بوت تليجرام'**
  String get firstStepsTelegramTitle;

  /// First steps: step 3 body.
  ///
  /// In ar, this message translates to:
  /// **'من غيره التذكيرات وسؤال «اقفل يومك» مش هتوصلك وانت برّه التطبيق.'**
  String get firstStepsTelegramBody;

  /// First steps: all done.
  ///
  /// In ar, this message translates to:
  /// **'يلا على زاد'**
  String get firstStepsGo;

  /// First steps: skip.
  ///
  /// In ar, this message translates to:
  /// **'كمّل بعدين — افتح زاد'**
  String get firstStepsLater;

  /// Companion lines, one per row: hungry.
  ///
  /// In ar, this message translates to:
  /// **'بطني بتصوصو… تأكّلني؟\nجعان أوي. حاجة صغيرة بس\nشامم ريحة أكل؟ لأ ده أنا اللي جعان'**
  String get petLinesHungry;

  /// Companion lines: thirsty.
  ///
  /// In ar, this message translates to:
  /// **'عطشان… شوية مية؟\nريقي ناشف. اسقيني\nكوباية مية واحدة وأبقى زي الفل'**
  String get petLinesThirsty;

  /// Companion lines: sleepy.
  ///
  /// In ar, this message translates to:
  /// **'نعسان… تصبح على خير\nهاااه. نكمّل بكرة؟\nعيني بتقفل لوحدها…'**
  String get petLinesSleepy;

  /// Companion lines: sad.
  ///
  /// In ar, this message translates to:
  /// **'وحشتني… ونسيت أكلي وميتي\n{name} زعلان شوية… تعالى نقعد سوا'**
  String petLinesSad(String name);

  /// Companion lines: happy.
  ///
  /// In ar, this message translates to:
  /// **'أنا مبسوط معاك\nشكراً إنك فاكرني\nإنت أحلى صاحب'**
  String get petLinesHappy;

  /// The pet's first bubble on Home: sends the customer to try the mic.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تقولي: «ضيف مصروف ٥٠ جنيه»\nاضغط هنا وكلّمني'**
  String get petFirstMicHint;

  /// Companion lines: idle, logged today.
  ///
  /// In ar, this message translates to:
  /// **'يومك عامل إيه؟\nأنا هنا لو احتجتني\nسجّلت النهارده — برافو عليك'**
  String get petLinesIdleLogged;

  /// Companion lines: idle, nothing logged.
  ///
  /// In ar, this message translates to:
  /// **'سجّلت مصروفاتك النهارده؟\nمصروف واحد بس وأفرح بيك'**
  String get petLinesIdleNotLogged;

  /// Companion lines: after a meal.
  ///
  /// In ar, this message translates to:
  /// **'يمّ يمّ!\nتسلم إيدك\nأحلى أكلة'**
  String get petLinesFed;

  /// Companion lines: fed while full.
  ///
  /// In ar, this message translates to:
  /// **'شبعان خلاص\nمش قادر آكل تاني'**
  String get petLinesFull;

  /// Companion lines: after a drink.
  ///
  /// In ar, this message translates to:
  /// **'آآه انتعشت!\nكده أحسن بكتير'**
  String get petLinesWatered;

  /// Companion lines: watered while not thirsty.
  ///
  /// In ar, this message translates to:
  /// **'مش عايز مية دلوقتي\nشربت كفاية'**
  String get petLinesNotThirsty;

  /// Companion lines: after a pat.
  ///
  /// In ar, this message translates to:
  /// **'هيهي بتزغزغني\nكمان! كمان!\nبحبك'**
  String get petLinesPetted;

  /// Recipe: after cooking, take what it used off the pantry.
  ///
  /// In ar, this message translates to:
  /// **'طبختها'**
  String get cookDone;

  /// Cooked sheet: title.
  ///
  /// In ar, this message translates to:
  /// **'اخصم اللي استخدمته من البيت'**
  String get cookSheetTitle;

  /// Cooked sheet: hint under the title.
  ///
  /// In ar, this message translates to:
  /// **'دي الكميات اللي أتوقعها — عدّلها لو استخدمت أكتر أو أقل.'**
  String get cookSheetHint;

  /// Cooked sheet: confirm, with how many rows are ticked.
  ///
  /// In ar, this message translates to:
  /// **'اخصم {count}'**
  String cookConfirm(int count);

  /// Cooked sheet: no pantry row matched.
  ///
  /// In ar, this message translates to:
  /// **'مالقيتش مكونات الوصفة دي في بيتك.'**
  String get cookNothing;

  /// After the cooked sheet: snackbar.
  ///
  /// In ar, this message translates to:
  /// **'خصمت {count} من البيت'**
  String cookDoneSnack(int count);

  /// Cooked sheet: stepper −.
  ///
  /// In ar, this message translates to:
  /// **'أقل'**
  String get cookLess;

  /// Cooked sheet: stepper +.
  ///
  /// In ar, this message translates to:
  /// **'أكتر'**
  String get cookMore;

  /// Profile form: title of the Saudi region chips (ZAD_PLAN 10.16).
  ///
  /// In ar, this message translates to:
  /// **'منطقتك'**
  String get profileRegionTitle;

  /// Profile form: region chip, Jeddah/Makkah/Madinah.
  ///
  /// In ar, this message translates to:
  /// **'حجازي'**
  String get profileRegionHijazi;

  /// Profile form: region chip, Riyadh/Qassim.
  ///
  /// In ar, this message translates to:
  /// **'نجدي'**
  String get profileRegionNajdi;

  /// Profile form: region chip, Eastern Province.
  ///
  /// In ar, this message translates to:
  /// **'شرقي'**
  String get profileRegionEast;

  /// Profile form: region chip, the south (Abha, Jazan, Najran).
  ///
  /// In ar, this message translates to:
  /// **'جنوبي'**
  String get profileRegionSouth;

  /// Profile form: region chip, plain Saudi with no region.
  ///
  /// In ar, this message translates to:
  /// **'عام'**
  String get profileRegionGeneral;

  /// Pantry category chip: every category.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get pantryCatAll;

  /// Pantry category: dry groceries and cans.
  ///
  /// In ar, this message translates to:
  /// **'البقالة'**
  String get pantryCatGrocery;

  /// Pantry category: vegetables.
  ///
  /// In ar, this message translates to:
  /// **'الخضار'**
  String get pantryCatVegetables;

  /// Pantry category: fruit.
  ///
  /// In ar, this message translates to:
  /// **'الفواكه'**
  String get pantryCatFruit;

  /// Pantry category: meat, chicken and fish.
  ///
  /// In ar, this message translates to:
  /// **'اللحوم'**
  String get pantryCatMeat;

  /// Pantry category: milk, cheese, yoghurt.
  ///
  /// In ar, this message translates to:
  /// **'الألبان'**
  String get pantryCatDairy;

  /// Pantry category: drinks and water.
  ///
  /// In ar, this message translates to:
  /// **'المشروبات'**
  String get pantryCatDrinks;

  /// Pantry category: personal care and cleaning.
  ///
  /// In ar, this message translates to:
  /// **'العناية'**
  String get pantryCatCare;

  /// Pantry category: anything else.
  ///
  /// In ar, this message translates to:
  /// **'أخرى'**
  String get pantryCatOther;

  /// Pantry unit menu: one piece.
  ///
  /// In ar, this message translates to:
  /// **'حبة'**
  String get pantryUnitPiece;

  /// Pantry unit menu: kilogram.
  ///
  /// In ar, this message translates to:
  /// **'كجم'**
  String get pantryUnitKilo;

  /// Pantry unit menu: gram.
  ///
  /// In ar, this message translates to:
  /// **'جرام'**
  String get pantryUnitGram;

  /// Pantry unit menu: litre.
  ///
  /// In ar, this message translates to:
  /// **'لتر'**
  String get pantryUnitLitre;

  /// Pantry unit menu: a can or small box.
  ///
  /// In ar, this message translates to:
  /// **'علبة'**
  String get pantryUnitCan;

  /// Pantry unit menu: a bag.
  ///
  /// In ar, this message translates to:
  /// **'كيس'**
  String get pantryUnitBag;

  /// Pantry unit menu: a bottle.
  ///
  /// In ar, this message translates to:
  /// **'قرشة'**
  String get pantryUnitBottle;

  /// Pantry unit menu: a crate or carton.
  ///
  /// In ar, this message translates to:
  /// **'صندوق'**
  String get pantryUnitCrate;

  /// Shared shopping list (WhatsApp): first line.
  ///
  /// In ar, this message translates to:
  /// **'قائمة تسوق زاد:'**
  String get shopShareHeader;

  /// Shared shopping list: the basket total.
  ///
  /// In ar, this message translates to:
  /// **'الإجمالي: {total} {currency}'**
  String shopShareTotal(String total, String currency);

  /// Shared shopping list: the total covers only the priced lines.
  ///
  /// In ar, this message translates to:
  /// **'(تقدير لـ {priced} من {all} صنف)'**
  String shopShareEstimate(int priced, int all);

  /// Brain action log: what a tool the chat ran did (ZAD_PLAN 10.2a).
  ///
  /// In ar, this message translates to:
  /// **'تغيير إعداد'**
  String get agentToolSetAppSetting;

  /// Brain action log: what a tool the chat ran did (ZAD_PLAN 10.2a).
  ///
  /// In ar, this message translates to:
  /// **'نسيان ملاحظة'**
  String get agentToolDeleteMemory;

  /// Brain action log: the chat restored a deleted row from the trash (ZAD_OR_PLAN M1.6).
  ///
  /// In ar, this message translates to:
  /// **'رجّع حاجة اتمسحت'**
  String get agentToolRestoreDeleted;

  /// Brain action log: what a tool the chat ran did (ZAD_PLAN 10.2a).
  ///
  /// In ar, this message translates to:
  /// **'دفع اشتراك'**
  String get agentToolMarkSubscriptionPaid;

  /// Brain action log: what a tool the chat ran did (ZAD_PLAN 10.2a).
  ///
  /// In ar, this message translates to:
  /// **'النواقص للقايمة'**
  String get agentToolAddShortages;

  /// Brain action log: what a tool the chat ran did (ZAD_PLAN 10.2a).
  ///
  /// In ar, this message translates to:
  /// **'تأجيل جرعة'**
  String get agentToolSnoozeDose;

  /// Brain action log: what a tool the chat ran did (ZAD_PLAN 10.2a).
  ///
  /// In ar, this message translates to:
  /// **'بلاغ سعر'**
  String get agentToolReportPrice;

  /// Brain action log: what a tool the chat ran did (ZAD_PLAN 10.2a).
  ///
  /// In ar, this message translates to:
  /// **'مسح الأماكن'**
  String get agentToolClearPlaceVisits;

  /// Brain action log: what a tool the chat ran did (ZAD_PLAN 10.2a).
  ///
  /// In ar, this message translates to:
  /// **'رأيك في وصفة'**
  String get agentToolRateRecipe;

  /// Brain action log: what a tool the chat ran did (ZAD_PLAN 10.2a).
  ///
  /// In ar, this message translates to:
  /// **'قفل تنبيه'**
  String get agentToolDismissInsight;

  /// No description provided for @rewardsCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'مكافآت زاد'**
  String get rewardsCardTitle;

  /// No description provided for @rewardsCardBody.
  ///
  /// In ar, this message translates to:
  /// **'شوف إعلان وخد رسايل زيادة، أو اشترك وارتاح من الإعلانات.'**
  String get rewardsCardBody;

  /// No description provided for @rewardsSubscribe.
  ///
  /// In ar, this message translates to:
  /// **'اشترك في زاد بريميوم'**
  String get rewardsSubscribe;

  /// No description provided for @rewardsTelegram.
  ///
  /// In ar, this message translates to:
  /// **'بوت زاد على تليجرام'**
  String get rewardsTelegram;

  /// No description provided for @profileTelegramSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اربط حسابك وخلّي التذكيرات توصلك'**
  String get profileTelegramSubtitle;

  /// No description provided for @profileExportTitle.
  ///
  /// In ar, this message translates to:
  /// **'تصدير بياناتي'**
  String get profileExportTitle;

  /// No description provided for @profileExportSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'نسخة من كل اللي زاد عارفه عنك'**
  String get profileExportSubtitle;

  /// No description provided for @profileExportFailed.
  ///
  /// In ar, this message translates to:
  /// **'معرفناش نجهز الملف، جرّب تاني'**
  String get profileExportFailed;

  /// No description provided for @profileExportSubject.
  ///
  /// In ar, this message translates to:
  /// **'بياناتي من زاد'**
  String get profileExportSubject;

  /// No description provided for @homeCareRenewsToday.
  ///
  /// In ar, this message translates to:
  /// **'بيتجدد النهارده'**
  String get homeCareRenewsToday;

  /// No description provided for @homeCareRenewsTomorrow.
  ///
  /// In ar, this message translates to:
  /// **'بيتجدد بكرة'**
  String get homeCareRenewsTomorrow;

  /// No description provided for @homeCareRenewsInDays.
  ///
  /// In ar, this message translates to:
  /// **'بيتجدد بعد {days} يوم'**
  String homeCareRenewsInDays(Object days);

  /// No description provided for @homeCareDoseAt.
  ///
  /// In ar, this message translates to:
  /// **'الجرعة {time}'**
  String homeCareDoseAt(Object time);

  /// No description provided for @homeCareDoseNow.
  ///
  /// In ar, this message translates to:
  /// **'جرعتها دلوقتي'**
  String get homeCareDoseNow;

  /// Zado's bubble on the intro's pantry scene.
  ///
  /// In ar, this message translates to:
  /// **'التلاجة دي بتاعتي!'**
  String get introSayPantry;

  /// Zado's bubble on the intro's family scene.
  ///
  /// In ar, this message translates to:
  /// **'البيت كله في إيد واحدة'**
  String get introSayFamily;

  /// Zado's bubble on the intro's assistant scene.
  ///
  /// In ar, this message translates to:
  /// **'بتعلّم منك كل يوم'**
  String get introSayAssistant;

  /// Zado's bubble on the intro's budget scene.
  ///
  /// In ar, this message translates to:
  /// **'ونوفّر سوا'**
  String get introSayBudget;

  /// Hint under the sign-in form.
  ///
  /// In ar, this message translates to:
  /// **'زادو بيبص على اللي بتكتبه… إلا كلمة السر.'**
  String get authZadoWatching;

  /// Hint under the sign-in form while the password field has focus; Zado covers his eyes.
  ///
  /// In ar, this message translates to:
  /// **'مش باصص، والله'**
  String get authZadoNotLooking;

  /// Zado's bubble on the sign-up screen while the customer types a name; {name} is the first word of it.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً يا {name}!'**
  String authZadoHello(String name);

  /// Title of the consent bottom sheet opened from sign-up.
  ///
  /// In ar, this message translates to:
  /// **'قبل ما نبدأ، ده اتفاقنا'**
  String get consentTitle;

  /// Version line under the consent sheet's title; {terms} is the terms version, {updated} the terms' last-updated date.
  ///
  /// In ar, this message translates to:
  /// **'الشروط {terms} وسياسة الخصوصية ٤٫٠ · {updated}'**
  String consentVersionLine(String terms, String updated);

  /// Consent sheet, point 1: the bold lead.
  ///
  /// In ar, this message translates to:
  /// **'بنحفظ اللي بتدخّله بس.'**
  String get consentPoint1Lead;

  /// Consent sheet, point 1: the text after the lead.
  ///
  /// In ar, this message translates to:
  /// **'حسابك وفلوسك ومخزونك وأدويتك ومواعيدك ورسايل العيلة، عشان زاد يساعدك بيهم.'**
  String get consentPoint1Body;

  /// Consent sheet, point 2: the bold lead.
  ///
  /// In ar, this message translates to:
  /// **'كل إذن بموافقتك.'**
  String get consentPoint2Lead;

  /// Consent sheet, point 2: the text after the lead.
  ///
  /// In ar, this message translates to:
  /// **'إشعارات البنك والموقع والكاميرا والمايك، كل واحد بيتطلب لما تستخدم الميزة، وتقدر تقفله في أي وقت.'**
  String get consentPoint2Body;

  /// Consent sheet, point 3: the bold lead.
  ///
  /// In ar, this message translates to:
  /// **'مابنبيعش بياناتك لحد.'**
  String get consentPoint3Lead;

  /// Consent sheet, point 3: the text after the lead.
  ///
  /// In ar, this message translates to:
  /// **'ومابنقراش كلمات سر البنك ولا أرقام الكروت ولا أكواد OTP.'**
  String get consentPoint3Body;

  /// Consent sheet, the third-party AI point: the bold lead. Google Play's User Data policy (2026-07-15) wants this said plainly before any data goes to an outside AI provider.
  ///
  /// In ar, this message translates to:
  /// **'كلامك بيتبعت لذكاء اصطناعي من شركات تانية.'**
  String get consentPointAiLead;

  /// Consent sheet, the third-party AI point: what is sent, to whom, and for what.
  ///
  /// In ar, this message translates to:
  /// **'عشان زاد يفهمك ويرد عليك، اللي بتكتبه أو بتقوله ورسايل البنك وفواتيرك بتتبعت لمزودي ذكاء اصطناعي خارجيين (زي Google و Groq) يعالجوها، وبس.'**
  String get consentPointAiBody;

  /// Consent sheet, point 4: the bold lead.
  ///
  /// In ar, this message translates to:
  /// **'الذكاء الاصطناعي بيساعد، وممكن يغلط.'**
  String get consentPoint4Lead;

  /// Consent sheet, point 4: the text after the lead.
  ///
  /// In ar, this message translates to:
  /// **'راجع الأرقام قبل أي قرار؛ زاد مش بنك ولا مستشار مالي.'**
  String get consentPoint4Body;

  /// Consent sheet, point 5: the bold lead.
  ///
  /// In ar, this message translates to:
  /// **'الخطة المجانية فيها إعلانات'**
  String get consentPoint5Lead;

  /// Consent sheet, point 5: the text after the lead.
  ///
  /// In ar, this message translates to:
  /// **' من Google. حسابات الأطفال مفيهاش إعلانات خالص.'**
  String get consentPoint5Body;

  /// Consent sheet, point 6: the bold lead.
  ///
  /// In ar, this message translates to:
  /// **'بياناتك ملكك.'**
  String get consentPoint6Lead;

  /// Consent sheet, point 6: the text after the lead.
  ///
  /// In ar, this message translates to:
  /// **'تصدّرها في أي وقت، أو تمسح حسابك، والمسح بيتم بعد ١٤ يوم تقدر ترجع فيهم.'**
  String get consentPoint6Body;

  /// Consent sheet, point 7: the bold lead.
  ///
  /// In ar, this message translates to:
  /// **'زاد للكبار من ١٨ سنة.'**
  String get consentPoint7Lead;

  /// Consent sheet, point 7: the text after the lead.
  ///
  /// In ar, this message translates to:
  /// **'الأطفال بيدخلوا كأفراد في عيلة وليّ أمرهم.'**
  String get consentPoint7Body;

  /// Collapsed section holding the English terms, on the consent sheet and the privacy policy.
  ///
  /// In ar, this message translates to:
  /// **'النص القانوني الكامل (بالإنجليزي)'**
  String get consentLegalToggle;

  /// Link button on the consent sheet that opens the published privacy policy (English web page).
  ///
  /// In ar, this message translates to:
  /// **'سياسة الخصوصية'**
  String get consentPrivacyLink;

  /// Link button on the consent sheet that opens the published terms of use (English web page).
  ///
  /// In ar, this message translates to:
  /// **'شروط الاستخدام'**
  String get consentTermsLink;

  /// The terms' version on the consent sheet, in the reader's digits; keep it equal to kTermsVersion in terms_content.dart.
  ///
  /// In ar, this message translates to:
  /// **'٢٫٢'**
  String get consentTermsVersion;

  /// The month the terms were last updated, on the consent sheet; keep it equal to kTermsLastUpdated.
  ///
  /// In ar, this message translates to:
  /// **'نوفمبر ٢٠٢٦'**
  String get consentTermsUpdated;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'عقل زاد'**
  String get worldLabelBrain;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'شيف زاد'**
  String get worldLabelChef;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'المخزون'**
  String get worldLabelInv;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'التسوق'**
  String get worldLabelShop;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'المعاملات'**
  String get worldLabelTx;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'فلوسي'**
  String get worldLabelBudget;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'كشف الحساب'**
  String get worldLabelStmt;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراكات'**
  String get worldLabelSubs;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'الصيدلية'**
  String get worldLabelPh;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'المواعيد'**
  String get worldLabelAppt;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'الصيانة'**
  String get worldLabelMaint;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'المستندات'**
  String get worldLabelDocs;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'أماكني'**
  String get worldLabelPlaces;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'رفيق زاد'**
  String get worldLabelComp;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'الشات'**
  String get worldLabelChat;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get worldLabelNotif;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'حسابي'**
  String get worldLabelProfile;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'بريميوم'**
  String get worldLabelPrem;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'بستان التسبيح'**
  String get worldLabelTas;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'ألعاب زادو'**
  String get worldLabelGames;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'أسعار النهارده'**
  String get worldLabelPrices;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'عروضي'**
  String get worldLabelOffers;

  /// A world's name, in the links strip and its own title.
  ///
  /// In ar, this message translates to:
  /// **'إنجازاتي'**
  String get worldLabelAch;

  /// Links strip heading.
  ///
  /// In ar, this message translates to:
  /// **'متصلة بـ'**
  String get worldLinksTitle;

  /// Links strip hint.
  ///
  /// In ar, this message translates to:
  /// **'اللي بيحصل هنا بيأثر في:'**
  String get worldLinksHint;

  /// Back button of a world screen.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get worldBack;

  /// Pantry world: the count above the title.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{لسه مفيش أصناف} =1{صنف واحد} =2{صنفين} few{{count} أصناف} other{{count} صنف}}'**
  String pantryWorldEyebrow(int count);

  /// Pantry world: the state line under the title.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{مفيش حاجة قربت تخلص} =1{حاجة واحدة قربت تخلص} =2{حاجتين قربوا يخلصوا} few{{count} حاجات قربت تخلص} other{{count} حاجة قربت تخلص}}'**
  String pantryWorldState(int count);

  /// Pantry legend: items running out.
  ///
  /// In ar, this message translates to:
  /// **'{count} قربت تخلص'**
  String pantryLegendLow(int count);

  /// Pantry legend: items about to expire.
  ///
  /// In ar, this message translates to:
  /// **'{count} هتبوظ قريب'**
  String pantryLegendExpiring(int count);

  /// Pantry legend: items that are fine.
  ///
  /// In ar, this message translates to:
  /// **'{count} تمام'**
  String pantryLegendOk(int count);

  /// No description provided for @brainWorldState.
  ///
  /// In ar, this message translates to:
  /// **'متصل ويتعلم'**
  String get brainWorldState;

  /// No description provided for @brainWorldEyebrow.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{لسه مفيش عناصر} other{{count} عنصر متصل}}'**
  String brainWorldEyebrow(int count);

  /// No description provided for @brainFilterAll.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get brainFilterAll;

  /// No description provided for @brainFilterLabel.
  ///
  /// In ar, this message translates to:
  /// **'فلتر المجالات'**
  String get brainFilterLabel;

  /// No description provided for @brainNetworkEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد لسه بيتعلم عنك'**
  String get brainNetworkEmptyTitle;

  /// No description provided for @brainNetworkEmptyMessage.
  ///
  /// In ar, this message translates to:
  /// **'سجّل مصاريفك أو ضيف مخزون وأدوية، وهتلاقي الشبكة بتكبر هنا.'**
  String get brainNetworkEmptyMessage;

  /// No description provided for @brainCardsTitle.
  ///
  /// In ar, this message translates to:
  /// **'جوه عقل زاد'**
  String get brainCardsTitle;

  /// No description provided for @brainCardStaffTitle.
  ///
  /// In ar, this message translates to:
  /// **'فريق زاد'**
  String get brainCardStaffTitle;

  /// No description provided for @brainCardStaffBody.
  ///
  /// In ar, this message translates to:
  /// **'اللي الموظفين لاحظوه في جولة الصبح على بيتك وفلوسك وعيلتك'**
  String get brainCardStaffBody;

  /// No description provided for @brainCardMemoryTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد عارف عني إيه'**
  String get brainCardMemoryTitle;

  /// No description provided for @brainCardMemoryBody.
  ///
  /// In ar, this message translates to:
  /// **'اللي زاد فاكره عنك وبيكلمك على أساسه — صحّحه أو خلّيه ينساه'**
  String get brainCardMemoryBody;

  /// No description provided for @brainCardGraphTitle.
  ///
  /// In ar, this message translates to:
  /// **'شبكة زاد'**
  String get brainCardGraphTitle;

  /// No description provided for @brainCardGraphBody.
  ///
  /// In ar, this message translates to:
  /// **'الناس والأماكن والحاجات اللي زاد عارفها ومترابطة إزاي — وصدّرها لأوبسيديان'**
  String get brainCardGraphBody;

  /// No description provided for @brainCardMapTitle.
  ///
  /// In ar, this message translates to:
  /// **'خريطة زاد'**
  String get brainCardMapTitle;

  /// No description provided for @brainCardMapBody.
  ///
  /// In ar, this message translates to:
  /// **'إزاي ميزانيتك واشتراكاتك وبيتك متصلين ببعض — بملء الشاشة'**
  String get brainCardMapBody;

  /// No description provided for @brainCardLogTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل تعديلات زاد'**
  String get brainCardLogTitle;

  /// No description provided for @brainCardLogBody.
  ///
  /// In ar, this message translates to:
  /// **'كل حاجة زاد سجّلها أو عدّلها لك، وترجع فيها لو غلط'**
  String get brainCardLogBody;

  /// No description provided for @brainCardHealthTitle.
  ///
  /// In ar, this message translates to:
  /// **'صحة عقل زاد'**
  String get brainCardHealthTitle;

  /// No description provided for @brainCardHealthBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد شغال في الخلفية ولا واقف — ولو واقف، ليه'**
  String get brainCardHealthBody;

  /// No description provided for @brainTelemetryLinks.
  ///
  /// In ar, this message translates to:
  /// **'الروابط: {active}/{total}'**
  String brainTelemetryLinks(int active, int total);

  /// No description provided for @brainTelemetryDecisions.
  ///
  /// In ar, this message translates to:
  /// **'قرارات النهارده'**
  String get brainTelemetryDecisions;

  /// No description provided for @brainTelemetryGauge.
  ///
  /// In ar, this message translates to:
  /// **'مؤشر الثبات'**
  String get brainTelemetryGauge;

  /// No description provided for @brainTelemetryStable.
  ///
  /// In ar, this message translates to:
  /// **'مستقر'**
  String get brainTelemetryStable;

  /// No description provided for @brainTelemetryAlert.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه'**
  String get brainTelemetryAlert;

  /// No description provided for @zadStatusTitle.
  ///
  /// In ar, this message translates to:
  /// **'حالة زاد'**
  String get zadStatusTitle;

  /// No description provided for @zadStatusAllGood.
  ///
  /// In ar, this message translates to:
  /// **'زاد شغال وبيتابع'**
  String get zadStatusAllGood;

  /// No description provided for @zadStatusNeedsFix.
  ///
  /// In ar, this message translates to:
  /// **'في حاجة محتاجة منك خطوة'**
  String get zadStatusNeedsFix;

  /// No description provided for @zadStatusAllButOne.
  ///
  /// In ar, this message translates to:
  /// **'كله شغال ما عدا: {what}'**
  String zadStatusAllButOne(String what);

  /// No description provided for @zadStatusWorking.
  ///
  /// In ar, this message translates to:
  /// **'شغال'**
  String get zadStatusWorking;

  /// No description provided for @zadStatusStopped.
  ///
  /// In ar, this message translates to:
  /// **'محتاجة تشغيل'**
  String get zadStatusStopped;

  /// No description provided for @zadStatusMaybe.
  ///
  /// In ar, this message translates to:
  /// **'ممكن يقف'**
  String get zadStatusMaybe;

  /// No description provided for @zadStatusBank.
  ///
  /// In ar, this message translates to:
  /// **'قراءة رسائل البنك'**
  String get zadStatusBank;

  /// No description provided for @zadStatusBankOk.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيقرا رسائل البنك ويسجّلها.'**
  String get zadStatusBankOk;

  /// No description provided for @zadStatusBankOff.
  ///
  /// In ar, this message translates to:
  /// **'قراءة رسائل البنك محتاجة تشغيل. شغّلها عشان رصيدك ومصاريفك تتحدّث لوحدها.'**
  String get zadStatusBankOff;

  /// No description provided for @zadStatusBankStalled.
  ///
  /// In ar, this message translates to:
  /// **'الخدمة مابقتش بتشوف إشعارات من فترة. لو هي مفعّلة: اطفيها وشغّلها تاني من الصفحة اللي هتفتح.'**
  String get zadStatusBankStalled;

  /// No description provided for @zadStatusBankSilent.
  ///
  /// In ar, this message translates to:
  /// **'مفعّلة، بس لسه ماجاتش ولا رسالة. لو مستني رسالة من البنك ومجتش: اطفيها وشغّلها تاني.'**
  String get zadStatusBankSilent;

  /// No description provided for @zadStatusNotifications.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get zadStatusNotifications;

  /// No description provided for @zadStatusNotificationsOk.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات الجرعات والفواتير والميزانية بتوصلك.'**
  String get zadStatusNotificationsOk;

  /// No description provided for @zadStatusNotificationsOff.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات مقفولة، فتنبيهات الجرعات والفواتير مش هتوصلك.'**
  String get zadStatusNotificationsOff;

  /// No description provided for @zadStatusLocation.
  ///
  /// In ar, this message translates to:
  /// **'الموقع'**
  String get zadStatusLocation;

  /// No description provided for @zadStatusLocationOk.
  ///
  /// In ar, this message translates to:
  /// **'الموقع شغال، والعروض والمحلات القريبة بتتحسب من مكانك.'**
  String get zadStatusLocationOk;

  /// No description provided for @zadStatusLocationServiceOff.
  ///
  /// In ar, this message translates to:
  /// **'الموقع مقفول في الموبايل، فالقراءات مش هتبقى من مكانك الحقيقي.'**
  String get zadStatusLocationServiceOff;

  /// No description provided for @zadStatusLocationDenied.
  ///
  /// In ar, this message translates to:
  /// **'زاد مش مسموحله يعرف مكانك، فالعروض والمحلات القريبة مش هتشتغل.'**
  String get zadStatusLocationDenied;

  /// No description provided for @zadStatusBackground.
  ///
  /// In ar, this message translates to:
  /// **'الموقع طول الوقت'**
  String get zadStatusBackground;

  /// No description provided for @zadStatusBackgroundOk.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات الطريق شغالة حتى والتطبيق مقفول.'**
  String get zadStatusBackgroundOk;

  /// No description provided for @zadStatusBackgroundOff.
  ///
  /// In ar, this message translates to:
  /// **'من غير «طول الوقت» تنبيهات الطريق مش هتشتغل والتطبيق مقفول.'**
  String get zadStatusBackgroundOff;

  /// No description provided for @zadStatusBattery.
  ///
  /// In ar, this message translates to:
  /// **'توفير البطارية'**
  String get zadStatusBattery;

  /// No description provided for @zadStatusBatteryOk.
  ///
  /// In ar, this message translates to:
  /// **'الموبايل مش بيقيّد زاد في الخلفية.'**
  String get zadStatusBatteryOk;

  /// No description provided for @zadStatusBatteryWarn.
  ///
  /// In ar, this message translates to:
  /// **'الموبايل ممكن يوقف زاد في الخلفية. اختار «بدون قيود» عشان القراءة ماتقطعش.'**
  String get zadStatusBatteryWarn;

  /// No description provided for @zadStatusFixOpenSettings.
  ///
  /// In ar, this message translates to:
  /// **'افتح الإعدادات'**
  String get zadStatusFixOpenSettings;

  /// No description provided for @zadStatusFixAllow.
  ///
  /// In ar, this message translates to:
  /// **'اسمح'**
  String get zadStatusFixAllow;

  /// No description provided for @zadStatusFixLocationOn.
  ///
  /// In ar, this message translates to:
  /// **'شغّل الموقع'**
  String get zadStatusFixLocationOn;

  /// No description provided for @zadStatusFixBattery.
  ///
  /// In ar, this message translates to:
  /// **'فكّ القيود'**
  String get zadStatusFixBattery;

  /// No description provided for @zadStatusFixPaste.
  ///
  /// In ar, this message translates to:
  /// **'شارك الرسالة أو الصقها هنا'**
  String get zadStatusFixPaste;

  /// No description provided for @pasteMessageTitle.
  ///
  /// In ar, this message translates to:
  /// **'الصق رسالة البنك'**
  String get pasteMessageTitle;

  /// No description provided for @pasteMessageBody.
  ///
  /// In ar, this message translates to:
  /// **'انسخ رسالة البنك أو الفاتورة والصقها هنا، أو شاركها لزاد من الرسايل. زاد هيسألك قبل ما يسجل أي حاجة.'**
  String get pasteMessageBody;

  /// No description provided for @pasteMessageHint.
  ///
  /// In ar, this message translates to:
  /// **'الصق الرسالة هنا'**
  String get pasteMessageHint;

  /// No description provided for @pasteMessageSend.
  ///
  /// In ar, this message translates to:
  /// **'ابعت لزاد'**
  String get pasteMessageSend;

  /// No description provided for @pasteMessageSent.
  ///
  /// In ar, this message translates to:
  /// **'وصلت لزاد — هيسألك قبل ما يسجل أي حاجة'**
  String get pasteMessageSent;

  /// No description provided for @pasteMessageFailed.
  ///
  /// In ar, this message translates to:
  /// **'ما اتبعتتش — جرّب تاني'**
  String get pasteMessageFailed;

  /// No description provided for @rescueBankTitle.
  ///
  /// In ar, this message translates to:
  /// **'قراءة رسائل البنك محتاجة تشغيل'**
  String get rescueBankTitle;

  /// No description provided for @rescueBankBody.
  ///
  /// In ar, this message translates to:
  /// **'الموبايل قفل زاد في الخلفية، فالدفعات الجديدة مابتتسجلش. فعّل الوصول للإشعارات وفكّ قيود البطارية.'**
  String get rescueBankBody;

  /// No description provided for @rescueLocationTitle.
  ///
  /// In ar, this message translates to:
  /// **'الموقع اتقفل عن زاد'**
  String get rescueLocationTitle;

  /// No description provided for @rescueLocationBody.
  ///
  /// In ar, this message translates to:
  /// **'من غير الموقع تنبيهات المحلات والمناطق مابتشتغلش. اسمح بيه تاني.'**
  String get rescueLocationBody;

  /// No description provided for @rescueOpenListener.
  ///
  /// In ar, this message translates to:
  /// **'الوصول للإشعارات'**
  String get rescueOpenListener;

  /// No description provided for @rescueBattery.
  ///
  /// In ar, this message translates to:
  /// **'قيود البطارية'**
  String get rescueBattery;

  /// No description provided for @rescueAutostart.
  ///
  /// In ar, this message translates to:
  /// **'التشغيل التلقائي'**
  String get rescueAutostart;

  /// Care sheet: opens the games hub.
  ///
  /// In ar, this message translates to:
  /// **'ألعاب زادو'**
  String get gamesHubButton;

  /// Games hub: app bar title.
  ///
  /// In ar, this message translates to:
  /// **'ألعاب زادو'**
  String get gamesHubTitle;

  /// Games: back button.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get gamesBackTooltip;

  /// Games hub: header line.
  ///
  /// In ar, this message translates to:
  /// **'العب، كمّل السلسلة، اكسب بذور'**
  String get gamesHubIntro;

  /// Games hub: the daily challenge line.
  ///
  /// In ar, this message translates to:
  /// **'تحدي النهارده: {target} نقطة في «{game}»'**
  String gamesHubToday(int target, String game);

  /// Games hub: weekly box progress.
  ///
  /// In ar, this message translates to:
  /// **'صندوق الأسبوع: {days} من {goal} أيام ورا بعض'**
  String gamesHubWeekly(int days, int goal);

  /// Games: the day streak.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{ابدأ سلسلتك النهارده} =1{يوم واحد} other{{count} أيام ورا بعض}}'**
  String gamesHubStreak(int count);

  /// Games: best score.
  ///
  /// In ar, this message translates to:
  /// **'أحسن نتيجة: {score}'**
  String gamesHubBest(int score);

  /// Games hub: a game with no score yet.
  ///
  /// In ar, this message translates to:
  /// **'لسه ما لعبتش'**
  String get gamesHubNotPlayed;

  /// Games hub: play button on a game card.
  ///
  /// In ar, this message translates to:
  /// **'العب'**
  String get gamesHubPlay;

  /// Games hub: challenge met.
  ///
  /// In ar, this message translates to:
  /// **'تحدي النهارده خلص'**
  String get gamesHubChallengeDone;

  /// Game name.
  ///
  /// In ar, this message translates to:
  /// **'اصطاد الكورة'**
  String get gameNameBall;

  /// Game name.
  ///
  /// In ar, this message translates to:
  /// **'نطّة زادو'**
  String get gameNameRun;

  /// Game name.
  ///
  /// In ar, this message translates to:
  /// **'زادو بيرتّب'**
  String get gameNameSort;

  /// Game name.
  ///
  /// In ar, this message translates to:
  /// **'اصطاد النجوم'**
  String get gameNameStar;

  /// Game card text.
  ///
  /// In ar, this message translates to:
  /// **'كورة بتهرب، اصطادها بسرعة وكوّن كومبو'**
  String get gameBlurbBall;

  /// Game card text.
  ///
  /// In ar, this message translates to:
  /// **'انط فوق الصناديق وخد البذور والسرعة بتزيد'**
  String get gameBlurbRun;

  /// Game card text.
  ///
  /// In ar, this message translates to:
  /// **'ادمج البذور المتشابهة، ولغز جديد كل يوم'**
  String get gameBlurbSort;

  /// Game card text.
  ///
  /// In ar, this message translates to:
  /// **'حرّك زادو وامسك النجوم قبل ما تقع'**
  String get gameBlurbStar;

  /// Game end card: best score.
  ///
  /// In ar, this message translates to:
  /// **'أحسن نتيجة: {score}'**
  String gameBest(int score);

  /// Game end card: best beaten.
  ///
  /// In ar, this message translates to:
  /// **'رقم قياسي جديد!'**
  String get gameNewBest;

  /// Game end card title.
  ///
  /// In ar, this message translates to:
  /// **'خلصت الجولة'**
  String get gameEndTitle;

  /// Game end card score.
  ///
  /// In ar, this message translates to:
  /// **'{score} نقطة'**
  String gameEndScore(int score);

  /// Game end card: challenge.
  ///
  /// In ar, this message translates to:
  /// **'تحدي النهارده: اوصل {target} نقطة'**
  String gameChallenge(int target);

  /// Game end card: challenge progress.
  ///
  /// In ar, this message translates to:
  /// **'{done} من {target}'**
  String gameChallengeProgress(int done, int target);

  /// Game end card: challenge met.
  ///
  /// In ar, this message translates to:
  /// **'خلصت التحدي النهارده، برافو!'**
  String get gameChallengeDone;

  /// Game end card: seeds granted.
  ///
  /// In ar, this message translates to:
  /// **'+{count} بذور'**
  String gameSeedsGranted(int count);

  /// Game end card: daily allowance left.
  ///
  /// In ar, this message translates to:
  /// **'باقي {count} بذور النهارده'**
  String gameSeedsLeft(int count);

  /// Game end card: allowance used up.
  ///
  /// In ar, this message translates to:
  /// **'وصلت للحد اليومي للبذور'**
  String get gameSeedsCapped;

  /// Game end card: rewarded ad to double.
  ///
  /// In ar, this message translates to:
  /// **'ضاعف البذور'**
  String get gameDouble;

  /// Game end card: under the double button.
  ///
  /// In ar, this message translates to:
  /// **'بإعلان قصير'**
  String get gameDoubleHint;

  /// Game end card: resume after an ad.
  ///
  /// In ar, this message translates to:
  /// **'كمّل من مكانك'**
  String get gameContinue;

  /// Game end card: under continue.
  ///
  /// In ar, this message translates to:
  /// **'بإعلان قصير، مرة واحدة في الجولة'**
  String get gameContinueHint;

  /// Game end card: the ad did not play.
  ///
  /// In ar, this message translates to:
  /// **'مفيش إعلان متاح دلوقتي'**
  String get gameAdUnavailable;

  /// Game end card: the double-seeds ad was closed early.
  ///
  /// In ar, this message translates to:
  /// **'الإعلان اتقفل قبل ما يخلص — اتفرج للآخر عشان البذور تتضاعف'**
  String get gameAdDismissed;

  /// Game end card: the ad did not load.
  ///
  /// In ar, this message translates to:
  /// **'الإعلان ماتحمّلش. جرّب كمان شوية'**
  String get gameAdFailed;

  /// Game end card: restart.
  ///
  /// In ar, this message translates to:
  /// **'جولة تانية'**
  String get gameAgain;

  /// Game end card: leave.
  ///
  /// In ar, this message translates to:
  /// **'خلصت'**
  String get gameDone;

  /// Game: shown after the app was left.
  ///
  /// In ar, this message translates to:
  /// **'اللعبة واقفة'**
  String get gamePaused;

  /// Game: resume after a pause.
  ///
  /// In ar, this message translates to:
  /// **'كمّل'**
  String get gameResume;

  /// Game: score for TalkBack.
  ///
  /// In ar, this message translates to:
  /// **'النقط {score}'**
  String gameScoreSemantics(int score);

  /// Game: combo multiplier.
  ///
  /// In ar, this message translates to:
  /// **'كومبو ×{n}'**
  String gameCombo(int n);

  /// Game: level.
  ///
  /// In ar, this message translates to:
  /// **'مستوى {n}'**
  String gameLevel(int n);

  /// Game: lives for TalkBack.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{مفيش محاولات} =1{محاولة واحدة} other{{count} محاولات}}'**
  String gameLives(int count);

  /// Runner: title.
  ///
  /// In ar, this message translates to:
  /// **'نطّة {name}'**
  String runGameTitle(String name);

  /// Runner: before the first tap.
  ///
  /// In ar, this message translates to:
  /// **'المس الشاشة عشان {name} ينط'**
  String runGameHint(String name);

  /// Runner: end card title.
  ///
  /// In ar, this message translates to:
  /// **'{name} خبط!'**
  String runGameHit(String name);

  /// Runner: seeds for TalkBack.
  ///
  /// In ar, this message translates to:
  /// **'بذور {count}'**
  String runGameSeedsSemantics(int count);

  /// Sort game: title.
  ///
  /// In ar, this message translates to:
  /// **'زادو بيرتّب'**
  String get sortGameTitle;

  /// Sort game: hint.
  ///
  /// In ar, this message translates to:
  /// **'اسحب في أي اتجاه أو استخدم الأسهم، وادمج البذور المتشابهة'**
  String get sortGameHint;

  /// Sort game: the daily puzzle tag.
  ///
  /// In ar, this message translates to:
  /// **'لغز النهارده'**
  String get sortGameDaily;

  /// Sort game: end card title.
  ///
  /// In ar, this message translates to:
  /// **'مفيش حركات تانية'**
  String get sortGameStuck;

  /// Sort game: arrow label.
  ///
  /// In ar, this message translates to:
  /// **'يسار'**
  String get sortGameLeft;

  /// Sort game: arrow label.
  ///
  /// In ar, this message translates to:
  /// **'يمين'**
  String get sortGameRight;

  /// Sort game: arrow label.
  ///
  /// In ar, this message translates to:
  /// **'فوق'**
  String get sortGameUp;

  /// Sort game: arrow label.
  ///
  /// In ar, this message translates to:
  /// **'تحت'**
  String get sortGameDown;

  /// Sort game: tile for TalkBack.
  ///
  /// In ar, this message translates to:
  /// **'بذرة بمستوى {value}'**
  String sortGameTile(int value);

  /// Sort game: the stage (1 to 4) the board is in, harder as seeds grow.
  ///
  /// In ar, this message translates to:
  /// **'مرحلة {stage}'**
  String sortGameStage(int stage);

  /// Star game: title.
  ///
  /// In ar, this message translates to:
  /// **'اصطاد النجوم'**
  String get starGameTitle;

  /// Star game: hint.
  ///
  /// In ar, this message translates to:
  /// **'اسحب {name} يمين وشمال عشان يمسك النجوم'**
  String starGameHint(String name);

  /// Star game: end card title.
  ///
  /// In ar, this message translates to:
  /// **'النجوم خلصت منك'**
  String get starGameOver;

  /// Shopping world: the count above the title.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{مفيش حاجة ناقصة} =1{حاجة واحدة ناقصة} =2{حاجتين ناقصين} few{{count} حاجات ناقصة} other{{count} حاجة ناقصة}}'**
  String shopWorldEyebrow(int count);

  /// Shopping world: the state line, how many shops the lines are bought at.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{من محل واحد} =2{من محلين} few{من {count} محلات} other{من {count} محل}}'**
  String shopWorldStores(int count);

  /// Shopping world: the state line when no line names a shop.
  ///
  /// In ar, this message translates to:
  /// **'من أي محل'**
  String get shopWorldAnyStore;

  /// Shopping world: the state line when nothing is left to buy.
  ///
  /// In ar, this message translates to:
  /// **'القايمة فاضية'**
  String get shopWorldDone;

  /// Shopping world: the group of lines with no shop named.
  ///
  /// In ar, this message translates to:
  /// **'أي محل'**
  String get shopGroupAnyStore;

  /// Shopping world: the pantry counter a bought item flies to.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{المخزن فاضي} =1{في المخزن صنف واحد} =2{في المخزن صنفين} few{في المخزن {count} أصناف} other{في المخزن {count} صنف}}'**
  String shopPantryCount(int count);

  /// Appointments world: the line above the title, today's weekday.
  ///
  /// In ar, this message translates to:
  /// **'النهارده {weekday}'**
  String apptWorldToday(String weekday);

  /// Appointments world: the state line, the next appointment and how far it is.
  ///
  /// In ar, this message translates to:
  /// **'{title} {when}'**
  String apptWorldNext(String title, String when);

  /// Appointments world: the state line when nothing is coming.
  ///
  /// In ar, this message translates to:
  /// **'مفيش مواعيد جاية'**
  String get apptWorldNone;

  /// Appointments world: the label of the next appointment's card.
  ///
  /// In ar, this message translates to:
  /// **'الميعاد الجاي'**
  String get apptNextLabel;

  /// Appointments world: the next appointment is due this minute.
  ///
  /// In ar, this message translates to:
  /// **'دلوقتي'**
  String get apptInNow;

  /// Appointments world: minutes left.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{بعد دقيقة} =2{بعد دقيقتين} few{بعد {count} دقايق} other{بعد {count} دقيقة}}'**
  String apptInMinutes(int count);

  /// Appointments world: hours left.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{بعد ساعة} =2{بعد ساعتين} few{بعد {count} ساعات} other{بعد {count} ساعة}}'**
  String apptInHours(int count);

  /// Appointments world: days left.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{بعد يوم} =2{بعد يومين} few{بعد {count} أيام} other{بعد {count} يوم}}'**
  String apptInDays(int count);

  /// Pharmacy world: the count above the title.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{دوا واحد} =2{دواءين} few{{count} أدوية} other{{count} دواء}}'**
  String phEyebrowCount(int count);

  /// Pharmacy world: the eyebrow on a family member tab.
  ///
  /// In ar, this message translates to:
  /// **'صيدلية العيلة'**
  String get phFamilyEyebrow;

  /// Pharmacy world: state line on a member tab.
  ///
  /// In ar, this message translates to:
  /// **'جدول {name}'**
  String phMemberState(String name);

  /// Pharmacy state line: nothing is scheduled.
  ///
  /// In ar, this message translates to:
  /// **'مفيش جرعات النهارده'**
  String get phNoDosesToday;

  /// Pharmacy state line: a dose is due.
  ///
  /// In ar, this message translates to:
  /// **'جرعة {name} وقتها دلوقتي'**
  String phDoseDueNow(String name);

  /// Pharmacy state line: the next dose and when.
  ///
  /// In ar, this message translates to:
  /// **'الجرعة الجاية {when}'**
  String phNextDose(String when);

  /// Pharmacy state line: a dose was missed.
  ///
  /// In ar, this message translates to:
  /// **'فاتتك جرعة {name}'**
  String phDoseMissedLine(String name);

  /// Pharmacy state line: all taken.
  ///
  /// In ar, this message translates to:
  /// **'خلصت جرعات النهارده'**
  String get phDosesDone;

  /// Part of day, after the hour.
  ///
  /// In ar, this message translates to:
  /// **'الصبح'**
  String get phPeriodMorning;

  /// Part of day, after the hour.
  ///
  /// In ar, this message translates to:
  /// **'الضهر'**
  String get phPeriodNoon;

  /// Part of day, after the hour.
  ///
  /// In ar, this message translates to:
  /// **'العصر'**
  String get phPeriodAfternoon;

  /// Part of day, after the hour.
  ///
  /// In ar, this message translates to:
  /// **'بالليل'**
  String get phPeriodNight;

  /// A dose time said in words.
  ///
  /// In ar, this message translates to:
  /// **'{hour}{minutes} {period}'**
  String phClockWords(String hour, String minutes, String period);

  /// A dose state.
  ///
  /// In ar, this message translates to:
  /// **'اتاخدت'**
  String get phDoseTaken;

  /// A dose state.
  ///
  /// In ar, this message translates to:
  /// **'وقتها دلوقتي'**
  String get phDoseDue;

  /// A dose state.
  ///
  /// In ar, this message translates to:
  /// **'فاتت'**
  String get phDoseMissed;

  /// A dose state.
  ///
  /// In ar, this message translates to:
  /// **'جاية'**
  String get phDoseUpcoming;

  /// A dose state.
  ///
  /// In ar, this message translates to:
  /// **'اتأجلت شوية'**
  String get phDoseSnoozed;

  /// A member dose whose record is not readable.
  ///
  /// In ar, this message translates to:
  /// **'الميعاد عدّى'**
  String get phDosePassed;

  /// Dose button.
  ///
  /// In ar, this message translates to:
  /// **'بعدين'**
  String get phSnooze;

  /// Dose button.
  ///
  /// In ar, this message translates to:
  /// **'خدته'**
  String get phTake;

  /// Head marks a member dose taken.
  ///
  /// In ar, this message translates to:
  /// **'خدها'**
  String get phTakeFor;

  /// Whose medicine.
  ///
  /// In ar, this message translates to:
  /// **'لـ{name}'**
  String phForPerson(String name);

  /// Badge.
  ///
  /// In ar, this message translates to:
  /// **'الكورس خلص'**
  String get phCourseDone;

  /// Badge.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{منتهي من يوم} =2{منتهي من يومين} few{منتهي من {count} أيام} other{منتهي من {count} يوم}}'**
  String phExpiredAgo(int count);

  /// Badge.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{تنتهي خلال يوم} =2{تنتهي خلال يومين} few{تنتهي خلال {count} أيام} other{تنتهي خلال {count} يوم}}'**
  String phExpiresIn(int count);

  /// Badge.
  ///
  /// In ar, this message translates to:
  /// **'متبقي {count} {unit}'**
  String phRemaining(int count, String unit);

  /// Badge.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{يكفي أقل من يوم} =1{يكفي يوم} =2{يكفي يومين} few{يكفي {count} أيام} other{يكفي {count} يوم}}'**
  String phSupplyDays(int count);

  /// Delete button and dialog title.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get phDelete;

  /// Prompt.
  ///
  /// In ar, this message translates to:
  /// **'وقت جرعة مش مفهوم — عدّله'**
  String get phBadDoseTime;

  /// Prompt.
  ///
  /// In ar, this message translates to:
  /// **'مالوش مواعيد — مش هفكّرك بيه'**
  String get phNoSchedule;

  /// Button.
  ///
  /// In ar, this message translates to:
  /// **'حدد مواعيد الجرعات'**
  String get phSetTimes;

  /// Badge.
  ///
  /// In ar, this message translates to:
  /// **'الكمية محتاجة تأكيد'**
  String get phConfirmQtyBadge;

  /// Button.
  ///
  /// In ar, this message translates to:
  /// **'تناول جرعة'**
  String get phTakeDose;

  /// Button.
  ///
  /// In ar, this message translates to:
  /// **'تجديد الطلب'**
  String get phRefill;

  /// Button.
  ///
  /// In ar, this message translates to:
  /// **'ضيفه للتسوق'**
  String get phToShopping;

  /// Button and dialog title.
  ///
  /// In ar, this message translates to:
  /// **'حدّث الكمية الباقية'**
  String get phHowMuchLeft;

  /// Snack bar.
  ///
  /// In ar, this message translates to:
  /// **'ضفت {name} لقايمة التسوق'**
  String phAddedToShopping(String name);

  /// Section heading.
  ///
  /// In ar, this message translates to:
  /// **'جرعات النهارده'**
  String get phDosesToday;

  /// Note.
  ///
  /// In ar, this message translates to:
  /// **'مفيش جرعات فاضلة النهارده.'**
  String get phNoDosesLeft;

  /// Note.
  ///
  /// In ar, this message translates to:
  /// **'ولا دوا ليه مواعيد لسه — حدد مواعيد أي دوا تحت عشان أفكّرك بيه.'**
  String get phNoTimesYet;

  /// Error state.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجيب الأدوية'**
  String get phLoadFailed;

  /// Empty state.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أدوية مسجلة بعد'**
  String get phEmptyTitle;

  /// Error guidance.
  ///
  /// In ar, this message translates to:
  /// **'اسحب لتحت نجرب تاني.'**
  String get phPullRetry;

  /// Empty guidance.
  ///
  /// In ar, this message translates to:
  /// **'ضيفه بالزرار، أو صوّر العلبة، أو قول لزاد: \"باخد كونكور قرص الصبح وبالليل\" وهو يسجّله بمواعيده.'**
  String get phEmptyGuide;

  /// Section heading.
  ///
  /// In ar, this message translates to:
  /// **'الأدوية'**
  String get phMedicines;

  /// Sheet title.
  ///
  /// In ar, this message translates to:
  /// **'مواعيد {name}'**
  String phTimesTitle(String name);

  /// Sheet hint.
  ///
  /// In ar, this message translates to:
  /// **'هفكّرك في كل ميعاد، وتقدر تسجّل الجرعة بضغطة.'**
  String get phTimesHint;

  /// Button.
  ///
  /// In ar, this message translates to:
  /// **'احفظ المواعيد'**
  String get phSaveTimes;

  /// Stat label.
  ///
  /// In ar, this message translates to:
  /// **'الالتزام بالجرعات'**
  String get phAdherence;

  /// Stat value.
  ///
  /// In ar, this message translates to:
  /// **'في انتظار أول جرعة'**
  String get phAdherenceWaiting;

  /// Count label.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي الأدوية'**
  String get phCountTotal;

  /// Count label.
  ///
  /// In ar, this message translates to:
  /// **'قرب الانتهاء'**
  String get phCountExpiring;

  /// Count label.
  ///
  /// In ar, this message translates to:
  /// **'مخزون منخفض'**
  String get phCountLow;

  /// Banner.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{دواء منتهي الصلاحية — تخلص منه بأمان} =2{دواءين منتهيين الصلاحية — تخلص منهم بأمان} few{{count} أدوية منتهية الصلاحية — تخلص منها بأمان} other{{count} دواء منتهي الصلاحية — تخلص منه بأمان}}'**
  String phExpiredBanner(int count);

  /// Heading.
  ///
  /// In ar, this message translates to:
  /// **'قرب الانتهاء — تخلص منها بأمان'**
  String get phExpiringHeading;

  /// Cost label.
  ///
  /// In ar, this message translates to:
  /// **'صرف الصحة الشهر ده'**
  String get phCostSpending;

  /// Cost label.
  ///
  /// In ar, this message translates to:
  /// **'أسعار علب الأدوية'**
  String get phCostBoxes;

  /// Family tab.
  ///
  /// In ar, this message translates to:
  /// **'أنا'**
  String get phTabMe;

  /// Family tab with no name.
  ///
  /// In ar, this message translates to:
  /// **'عضو'**
  String get phTabMember;

  /// A member with no name.
  ///
  /// In ar, this message translates to:
  /// **'العضو'**
  String get phMemberFallback;

  /// Head card.
  ///
  /// In ar, this message translates to:
  /// **'إنت رب الأسرة — بتشوف جدول {name} وتعدّل فيه وتعلّم الجرعة لو ساعدته'**
  String phHeadNote(String name);

  /// Non-head card.
  ///
  /// In ar, this message translates to:
  /// **'جدول {name} للمتابعة بس — رب الأسرة هو اللي يعدّل'**
  String phReadOnlyNote(String name);

  /// Head button and form title.
  ///
  /// In ar, this message translates to:
  /// **'دوا لـ{name}'**
  String phAddFor(String name);

  /// Error state.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجيب أدوية {name}'**
  String phMemberLoadFailed(String name);

  /// Empty state.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش أدوية تقدر تشوفها'**
  String get phMemberEmptyTitle;

  /// Empty guidance.
  ///
  /// In ar, this message translates to:
  /// **'أدوية كل فرد بتظهر هنا بعد ما يوافق — اطلب المتابعة من صفحته في «عيلتي»'**
  String get phMemberEmptyGuide;

  /// Section heading.
  ///
  /// In ar, this message translates to:
  /// **'جرعات {name} النهارده'**
  String phMemberDoses(String name);

  /// Button.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get phEdit;

  /// Form title.
  ///
  /// In ar, this message translates to:
  /// **'تعديل {name}'**
  String phEditTitle(String name);

  /// Dock button.
  ///
  /// In ar, this message translates to:
  /// **'صوّر الدوا'**
  String get phPhoto;

  /// Dock button tooltip.
  ///
  /// In ar, this message translates to:
  /// **'إضافة'**
  String get phAdd;

  /// Snack bar.
  ///
  /// In ar, this message translates to:
  /// **'تعذر قراءة العلبة بدقة، يرجى المحاولة بزاوية أوضح'**
  String get phScanUnclear;

  /// Snack bar.
  ///
  /// In ar, this message translates to:
  /// **'تم استخراج بيانات الدواء بنجاح'**
  String get phScanOk;

  /// Progress.
  ///
  /// In ar, this message translates to:
  /// **'جاري قراءة علبة الدواء بالذكاء الاصطناعي...'**
  String get phScanReading;

  /// Button.
  ///
  /// In ar, this message translates to:
  /// **'مسح العبوة بالكاميرا'**
  String get phScanBtn;

  /// Form title.
  ///
  /// In ar, this message translates to:
  /// **'إضافة دواء'**
  String get phAddTitle;

  /// Form title after a scan.
  ///
  /// In ar, this message translates to:
  /// **'راجع الدواء'**
  String get phReviewTitle;

  /// Form note.
  ///
  /// In ar, this message translates to:
  /// **'قريت ده من العلبة — عدّل أي حاجة غلط قبل ما تحفظ.'**
  String get phReadFromBox;

  /// Field.
  ///
  /// In ar, this message translates to:
  /// **'اسم الدواء'**
  String get phFieldName;

  /// Responsible for a relative's medicines.
  ///
  /// In ar, this message translates to:
  /// **'مين المسؤول عن التذكير؟'**
  String get phCareTitle;

  /// Responsible for a relative's medicines.
  ///
  /// In ar, this message translates to:
  /// **'تذكير الجرعة والجرعة الفايتة بيروحوا للمسؤول، ومكتوب فيهم دوا مين. من غير اختيار بيفضلوا عندك.'**
  String get phCareHint;

  /// Responsible for a relative's medicines.
  ///
  /// In ar, this message translates to:
  /// **'أدوية {person}'**
  String phCareFor(String person);

  /// Responsible for a relative's medicines.
  ///
  /// In ar, this message translates to:
  /// **'مستني موافقته — التذكير عندك لحد ما يوافق'**
  String get phCarePending;

  /// Responsible for a relative's medicines.
  ///
  /// In ar, this message translates to:
  /// **'وافق — التذكير بيروحله'**
  String get phCareAccepted;

  /// Responsible for a relative's medicines.
  ///
  /// In ar, this message translates to:
  /// **'رفض — التذكير عندك'**
  String get phCareDeclined;

  /// Responsible for a relative's medicines.
  ///
  /// In ar, this message translates to:
  /// **'{owner} طلب إنك تبقى المسؤول عن تذكيرات أدوية {person}'**
  String phCareRequest(String owner, String person);

  /// Responsible for a relative's medicines.
  ///
  /// In ar, this message translates to:
  /// **'إنت المسؤول عن تذكيرات أدوية {person}'**
  String phCareMine(String person);

  /// Responsible for a relative's medicines.
  ///
  /// In ar, this message translates to:
  /// **'رب الأسرة'**
  String get phCareOwner;

  /// Responsible for a relative's medicines.
  ///
  /// In ar, this message translates to:
  /// **'أوافق'**
  String get phCareAccept;

  /// Responsible for a relative's medicines.
  ///
  /// In ar, this message translates to:
  /// **'مش هقدر'**
  String get phCareReject;

  /// Responsible for a relative's medicines.
  ///
  /// In ar, this message translates to:
  /// **'مش هقدر أكمّل'**
  String get phCareStop;

  /// Responsible for a relative's medicines.
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش — اتأكد من النت وجرّب تاني'**
  String get phCareFailed;

  /// Field.
  ///
  /// In ar, this message translates to:
  /// **'لمين؟ (سيبها فاضية لو ليك)'**
  String get phFieldForWhom;

  /// Field hint.
  ///
  /// In ar, this message translates to:
  /// **'ماما، بابا، يوسف…'**
  String get phHintPeople;

  /// Field.
  ///
  /// In ar, this message translates to:
  /// **'الجرعة (مثال: بعد الأكل)'**
  String get phFieldDosageNote;

  /// Label.
  ///
  /// In ar, this message translates to:
  /// **'مواعيد الجرعة (اختياري)'**
  String get phFieldTimesOptional;

  /// Hint.
  ///
  /// In ar, this message translates to:
  /// **'من غير مواعيد مش هفكّرك — اختار المواعيد بنفسك.'**
  String get phTimesNone;

  /// Field.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ'**
  String get phFieldAmount;

  /// Field.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ ({currency})'**
  String phFieldAmountCur(String currency);

  /// Toggle.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل إضافية (اختياري)'**
  String get phMoreDetails;

  /// Button.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get phSave;

  /// Button.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get phCancel;

  /// Button.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get phConfirm;

  /// Time picker help.
  ///
  /// In ar, this message translates to:
  /// **'اختر ميعاد الجرعة'**
  String get phPickTime;

  /// Chip.
  ///
  /// In ar, this message translates to:
  /// **'إضافة ميعاد'**
  String get phAddTime;

  /// Button.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الانتهاء — اضغط لاختيار التاريخ'**
  String get phPickExpiry;

  /// Field.
  ///
  /// In ar, this message translates to:
  /// **'الكمية المتبقية'**
  String get phFieldQty;

  /// Label.
  ///
  /// In ar, this message translates to:
  /// **'الوحدة'**
  String get phFieldUnit;

  /// Field.
  ///
  /// In ar, this message translates to:
  /// **'جرعات اليوم'**
  String get phFieldDailyCount;

  /// Field.
  ///
  /// In ar, this message translates to:
  /// **'الجرعة الواحدة كام {unit}؟'**
  String phFieldPerDose(String unit);

  /// Dose time preset.
  ///
  /// In ar, this message translates to:
  /// **'صباحاً'**
  String get phPresetMorning;

  /// Dose time preset.
  ///
  /// In ar, this message translates to:
  /// **'ظهراً'**
  String get phPresetNoon;

  /// Dose time preset.
  ///
  /// In ar, this message translates to:
  /// **'مساءً'**
  String get phPresetEvening;

  /// Dose time preset.
  ///
  /// In ar, this message translates to:
  /// **'قبل النوم'**
  String get phPresetBed;

  /// Field.
  ///
  /// In ar, this message translates to:
  /// **'المادة الفعالة'**
  String get phFieldIngredient;

  /// Field.
  ///
  /// In ar, this message translates to:
  /// **'الجرعة (مثال: قرص كل 8 ساعات)'**
  String get phFieldDosageFreq;

  /// Checkbox.
  ///
  /// In ar, this message translates to:
  /// **'دواء مزمن / روشتة متجددة شهرياً'**
  String get phChronic;

  /// Field.
  ///
  /// In ar, this message translates to:
  /// **'لمين في العائلة'**
  String get phForFamilyMember;

  /// Dropdown item.
  ///
  /// In ar, this message translates to:
  /// **'بدون'**
  String get phNone;

  /// Dialog.
  ///
  /// In ar, this message translates to:
  /// **'حذف «{name}» من الصيدلية؟'**
  String phDeleteBody(String name);

  /// Dialog.
  ///
  /// In ar, this message translates to:
  /// **'{name} — الكمية الحالية المسجلة: {count} {unit}'**
  String phQtyCurrent(String name, int count, String unit);

  /// Dialog helper.
  ///
  /// In ar, this message translates to:
  /// **'من غير الرقم ده مقدرش أحسب المخزون هيكفي كام يوم'**
  String get phPerDoseHelp;

  /// Dialog.
  ///
  /// In ar, this message translates to:
  /// **'تجديد طلب {name}'**
  String phRefillTitle(String name);

  /// Field.
  ///
  /// In ar, this message translates to:
  /// **'الكمية المضافة ({unit})'**
  String phAddedQty(String unit);

  /// Field.
  ///
  /// In ar, this message translates to:
  /// **'السعر'**
  String get phPrice;

  /// Button.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الانتهاء'**
  String get phExpiryDate;

  /// Hint.
  ///
  /// In ar, this message translates to:
  /// **'فعّل \"المنبهات الدقيقة\" من الإعدادات عشان تنبيهات مواعيد الدواء تشتغل بدقة'**
  String get phAlarmHint;

  /// Refusal.
  ///
  /// In ar, this message translates to:
  /// **'بس رب الأسرة يقدر يعدّل أدوية حد من العيلة.'**
  String get phErrNotHead;

  /// Offline.
  ///
  /// In ar, this message translates to:
  /// **'مفيش نت دلوقتي — ما اتحفظش حاجة. جرّب تاني لما يرجع.'**
  String get phErrOffline;

  /// Server reason.
  ///
  /// In ar, this message translates to:
  /// **'الدوا ده مش موجود عند العضو دلوقتي — حدّث الصفحة.'**
  String get phErrNotFound;

  /// Server reason.
  ///
  /// In ar, this message translates to:
  /// **'العضو عنده دوا بنفس الاسم ده.'**
  String get phErrDuplicate;

  /// Server reason.
  ///
  /// In ar, this message translates to:
  /// **'السيرفر رفض الحفظ. جرّب تاني.'**
  String get phErrRejected;

  /// No description provided for @tasEyebrow.
  ///
  /// In ar, this message translates to:
  /// **'ورد كل ٣٣ · شجرة كل ٩٩'**
  String get tasEyebrow;

  /// No description provided for @tasStateLine.
  ///
  /// In ar, this message translates to:
  /// **'{count} تسبيحة · {flowers} وردة'**
  String tasStateLine(int count, int flowers);

  /// No description provided for @tasStateEmpty.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ أول تسبيحة والورد هيفتّح'**
  String get tasStateEmpty;

  /// No description provided for @tasTabMine.
  ///
  /// In ar, this message translates to:
  /// **'بستاني'**
  String get tasTabMine;

  /// No description provided for @tasTabFamily.
  ///
  /// In ar, this message translates to:
  /// **'أشجار العيلة'**
  String get tasTabFamily;

  /// No description provided for @tasTabChallenges.
  ///
  /// In ar, this message translates to:
  /// **'التحديات'**
  String get tasTabChallenges;

  /// No description provided for @tasStage1.
  ///
  /// In ar, this message translates to:
  /// **'بذرة'**
  String get tasStage1;

  /// No description provided for @tasStage2.
  ///
  /// In ar, this message translates to:
  /// **'بذرة نبتت'**
  String get tasStage2;

  /// No description provided for @tasStage3.
  ///
  /// In ar, this message translates to:
  /// **'شتلة'**
  String get tasStage3;

  /// No description provided for @tasStage4.
  ///
  /// In ar, this message translates to:
  /// **'شجرة'**
  String get tasStage4;

  /// No description provided for @tasStage5.
  ///
  /// In ar, this message translates to:
  /// **'شجرة مثمرة'**
  String get tasStage5;

  /// No description provided for @tasStatLevel.
  ///
  /// In ar, this message translates to:
  /// **'المرحلة'**
  String get tasStatLevel;

  /// No description provided for @tasStatLevelValue.
  ///
  /// In ar, this message translates to:
  /// **'{level}/5'**
  String tasStatLevelValue(int level);

  /// No description provided for @tasStatTotal.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي التسبيح'**
  String get tasStatTotal;

  /// No description provided for @tasStatStreak.
  ///
  /// In ar, this message translates to:
  /// **'السلسلة'**
  String get tasStatStreak;

  /// No description provided for @tasStatFlowers.
  ///
  /// In ar, this message translates to:
  /// **'الورد'**
  String get tasStatFlowers;

  /// No description provided for @tasStatSession.
  ///
  /// In ar, this message translates to:
  /// **'في الجلسة دي'**
  String get tasStatSession;

  /// No description provided for @tasNext.
  ///
  /// In ar, this message translates to:
  /// **'{score} / {next} للمرحلة التالية'**
  String tasNext(int score, int next);

  /// No description provided for @tasComplete.
  ///
  /// In ar, this message translates to:
  /// **'اكتملت!'**
  String get tasComplete;

  /// No description provided for @tasStreakDays.
  ///
  /// In ar, this message translates to:
  /// **'{days} يوم ورا بعض'**
  String tasStreakDays(int days);

  /// No description provided for @tasTapLabel.
  ///
  /// In ar, this message translates to:
  /// **'سبّح'**
  String get tasTapLabel;

  /// No description provided for @tasReset.
  ///
  /// In ar, this message translates to:
  /// **'تصفير'**
  String get tasReset;

  /// No description provided for @tasCycle.
  ///
  /// In ar, this message translates to:
  /// **'الدورة'**
  String get tasCycle;

  /// No description provided for @tasLevelUp.
  ///
  /// In ar, this message translates to:
  /// **'مبروك! شجرتك كبرت!'**
  String get tasLevelUp;

  /// No description provided for @tasBloom.
  ///
  /// In ar, this message translates to:
  /// **'وردة جديدة فتّحت!'**
  String get tasBloom;

  /// No description provided for @tasSeedsGranted.
  ///
  /// In ar, this message translates to:
  /// **'+{seeds} بذور'**
  String tasSeedsGranted(int seeds);

  /// No description provided for @tasMyTrees.
  ///
  /// In ar, this message translates to:
  /// **'أشجاري ({count})'**
  String tasMyTrees(int count);

  /// No description provided for @tasNewTree.
  ///
  /// In ar, this message translates to:
  /// **'شجرة جديدة'**
  String get tasNewTree;

  /// No description provided for @tasNoTreeTitle.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش شجرة'**
  String get tasNoTreeTitle;

  /// No description provided for @tasNoTreeMsg.
  ///
  /// In ar, this message translates to:
  /// **'ازرع أول شجرة وابدأ التسبيح.'**
  String get tasNoTreeMsg;

  /// No description provided for @tasTreeNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم الشجرة'**
  String get tasTreeNameLabel;

  /// No description provided for @tasRenameTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسمية الشجرة'**
  String get tasRenameTitle;

  /// No description provided for @tasNewTreeHint.
  ///
  /// In ar, this message translates to:
  /// **'أضف شجرة جديدة لبستانك!'**
  String get tasNewTreeHint;

  /// No description provided for @tasTreeNameExample.
  ///
  /// In ar, this message translates to:
  /// **'مثال: شجرة التفاح'**
  String get tasTreeNameExample;

  /// No description provided for @tasCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get tasCancel;

  /// No description provided for @tasSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get tasSave;

  /// No description provided for @tasAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة'**
  String get tasAdd;

  /// No description provided for @tasLeaderboard.
  ///
  /// In ar, this message translates to:
  /// **'لوحة المتصدرين'**
  String get tasLeaderboard;

  /// No description provided for @tasShare.
  ///
  /// In ar, this message translates to:
  /// **'شارك الترتيب'**
  String get tasShare;

  /// No description provided for @tasNoTreesTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أشجار بعد'**
  String get tasNoTreesTitle;

  /// No description provided for @tasNoTreesMsg.
  ///
  /// In ar, this message translates to:
  /// **'أول ما حد من العيلة يسبّح، شجرته هتظهر هنا.'**
  String get tasNoTreesMsg;

  /// No description provided for @tasMemberTrees.
  ///
  /// In ar, this message translates to:
  /// **'{trees} أشجار | {mature} مثمرة'**
  String tasMemberTrees(int trees, int mature);

  /// No description provided for @tasUnit.
  ///
  /// In ar, this message translates to:
  /// **'تسبيحة'**
  String get tasUnit;

  /// No description provided for @tasChallengesTitle.
  ///
  /// In ar, this message translates to:
  /// **'التحديات العائلية'**
  String get tasChallengesTitle;

  /// No description provided for @tasChallengesTagline.
  ///
  /// In ar, this message translates to:
  /// **'تحدَ أفراد عائلتك في التسبيحة!'**
  String get tasChallengesTagline;

  /// No description provided for @tasNewChallenge.
  ///
  /// In ar, this message translates to:
  /// **'تحدي جديد'**
  String get tasNewChallenge;

  /// No description provided for @tasNoChallengesTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تحديات حالياً'**
  String get tasNoChallengesTitle;

  /// No description provided for @tasNoChallengesAdmin.
  ///
  /// In ar, this message translates to:
  /// **'اضغط + وابدأ أول تحدي للعيلة.'**
  String get tasNoChallengesAdmin;

  /// No description provided for @tasNoChallengesMember.
  ///
  /// In ar, this message translates to:
  /// **'اطلب من المدير إنشاء تحدي جديد!'**
  String get tasNoChallengesMember;

  /// No description provided for @tasOngoing.
  ///
  /// In ar, this message translates to:
  /// **'مستمر'**
  String get tasOngoing;

  /// No description provided for @tasChallengeTitleLabel.
  ///
  /// In ar, this message translates to:
  /// **'عنوان التحدي'**
  String get tasChallengeTitleLabel;

  /// No description provided for @tasChallengeDescLabel.
  ///
  /// In ar, this message translates to:
  /// **'الوصف (اختياري)'**
  String get tasChallengeDescLabel;

  /// No description provided for @tasChallengeTargetLabel.
  ///
  /// In ar, this message translates to:
  /// **'الهدف (عدد التسبيحات)'**
  String get tasChallengeTargetLabel;

  /// No description provided for @tasNightSky.
  ///
  /// In ar, this message translates to:
  /// **'ليل البستان'**
  String get tasNightSky;

  /// No description provided for @tasDaySky.
  ///
  /// In ar, this message translates to:
  /// **'نهار البستان'**
  String get tasDaySky;

  /// Transactions world: the count above the title.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{لسه مفيش معاملات} =1{معاملة واحدة} =2{معاملتين} few{{count} معاملات} other{{count} معاملة}}'**
  String txWorldEyebrow(int count);

  /// Transactions world: the state line — how many rows the app wrote by itself today (bank message, receipt, voice, statement).
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{لسه مفيش حاجة اتسجلت لوحدها النهارده} =1{واحدة اتسجلت لوحدها النهارده} =2{اتنين اتسجلوا لوحدهم النهارده} few{{count} اتسجلوا لوحدهم النهارده} other{{count} اتسجلوا لوحدهم النهارده}}'**
  String txWorldState(int count);

  /// Transaction source: a bank message, bank unknown.
  ///
  /// In ar, this message translates to:
  /// **'رسالة من البنك'**
  String get txSourceBank;

  /// Transaction source: a message from a named bank.
  ///
  /// In ar, this message translates to:
  /// **'{bank} · رسالة'**
  String txSourceBankNamed(String bank);

  /// Transaction source: a receipt photo.
  ///
  /// In ar, this message translates to:
  /// **'فاتورة اتصورت'**
  String get txSourceReceipt;

  /// Transaction source: voice.
  ///
  /// In ar, this message translates to:
  /// **'قولتها بصوتك'**
  String get txSourceVoice;

  /// Transaction source: an imported statement.
  ///
  /// In ar, this message translates to:
  /// **'من كشف الحساب'**
  String get txSourceStatement;

  /// Transaction source: a pharmacy restock the app logged.
  ///
  /// In ar, this message translates to:
  /// **'تعبئة الصيدلية'**
  String get txSourcePharmacy;

  /// Transaction source: entered by hand.
  ///
  /// In ar, this message translates to:
  /// **'كتبتها بإيدك'**
  String get txSourceManual;

  /// Budget world: the eyebrow — the day the cycle ends (payday).
  ///
  /// In ar, this message translates to:
  /// **'لحد يوم {day}'**
  String budgetWorldUntil(int day);

  /// Budget world: the eyebrow when the cycle end date is unknown.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{آخر يوم} =1{فاضل يوم واحد} =2{فاضل يومين} few{فاضل {count} أيام} other{فاضل {count} يوم}}'**
  String budgetWorldDaysLeft(int count);

  /// Budget world: the state line — the real available amount and what it allows per day until payday.
  ///
  /// In ar, this message translates to:
  /// **'متاح {amount} · {perDay} في اليوم'**
  String budgetWorldState(String amount, String perDay);

  /// Budget world: the state line when nothing is left per day.
  ///
  /// In ar, this message translates to:
  /// **'متاح {amount}'**
  String budgetWorldAvailable(String amount);

  /// Statement world: the state line when this month is running under last month at the same day.
  ///
  /// In ar, this message translates to:
  /// **'صرفت {pct}% أقل من نفس الفترة الشهر اللي فات'**
  String statementWorldStateLess(int pct);

  /// Statement world: the state line when this month is running over last month at the same day.
  ///
  /// In ar, this message translates to:
  /// **'صرفت {pct}% أكتر من نفس الفترة الشهر اللي فات'**
  String statementWorldStateMore(int pct);

  /// Statement world: the state line when the two months are level.
  ///
  /// In ar, this message translates to:
  /// **'صرفك زي الشهر اللي فات'**
  String get statementWorldStateSame;

  /// Statement world: the state line when there is no earlier month to compare with.
  ///
  /// In ar, this message translates to:
  /// **'استورد كشفك وشوف فلوسك رايحة فين'**
  String get statementWorldStateNone;

  /// Statement world: the title of the money in/out card.
  ///
  /// In ar, this message translates to:
  /// **'فلوسك داخلة منين وخارجة فين'**
  String get statementWorldBreakdownTitle;

  /// Statement world: the income bar.
  ///
  /// In ar, this message translates to:
  /// **'الدخل'**
  String get statementWorldIn;

  /// Statement world: empty breakdown title.
  ///
  /// In ar, this message translates to:
  /// **'مفيش حركات الشهر ده لسه'**
  String get statementWorldEmptyTitle;

  /// Statement world: empty breakdown guidance.
  ///
  /// In ar, this message translates to:
  /// **'استورد كشفك أو سجّل معاملة، وهتلاقي هنا الدخل والمصروف حسب الفئة.'**
  String get statementWorldEmptyBody;

  /// Statement import: pick step guidance.
  ///
  /// In ar, this message translates to:
  /// **'اختار كشف حسابك: PDF من تطبيق البنك، أو صورة، أو ملف CSV. زاد بيقرا الحركات ويراجعها على رصيد الكشف، ومفيش حاجة بتتسجل غير بعد ما تراجعها.'**
  String get statementPickBody;

  /// Statement import: shown while the server reads.
  ///
  /// In ar, this message translates to:
  /// **'بقرا الكشف… الكشف الطويل بياخد دقيقة'**
  String get statementReading;

  /// Statement import: pick button.
  ///
  /// In ar, this message translates to:
  /// **'اختيار الكشف'**
  String get statementPickButton;

  /// Statement import: column mapping intro.
  ///
  /// In ar, this message translates to:
  /// **'حدد أي عمود من الملف يمثل كل بيانة — الملف مختلف من بنك لبنك'**
  String get statementMapIntro;

  /// Statement import: date column picker.
  ///
  /// In ar, this message translates to:
  /// **'عمود التاريخ'**
  String get statementMapDate;

  /// Statement import: description column picker.
  ///
  /// In ar, this message translates to:
  /// **'عمود الوصف/العنوان'**
  String get statementMapTitle;

  /// Statement import: amount column picker.
  ///
  /// In ar, this message translates to:
  /// **'عمود المبلغ'**
  String get statementMapAmount;

  /// Statement import: category column picker.
  ///
  /// In ar, this message translates to:
  /// **'عمود التصنيف (اختياري)'**
  String get statementMapCategory;

  /// Statement import: sign switch.
  ///
  /// In ar, this message translates to:
  /// **'اعكس إشارة المبلغ (لو السالب هنا معناه دخل مش مصروف)'**
  String get statementMapInvert;

  /// Statement import: go to review.
  ///
  /// In ar, this message translates to:
  /// **'متابعة للمراجعة'**
  String get statementMapContinue;

  /// Statement import: optional column left empty.
  ///
  /// In ar, this message translates to:
  /// **'بدون'**
  String get statementMapNone;

  /// Statement import: a header-less column.
  ///
  /// In ar, this message translates to:
  /// **'عمود {n}'**
  String statementMapColumnN(int n);

  /// Statement import: review count.
  ///
  /// In ar, this message translates to:
  /// **'{rows} صف — {checked} محدد للاستيراد'**
  String statementPreviewCount(int rows, int checked);

  /// Statement import: empty review title.
  ///
  /// In ar, this message translates to:
  /// **'ما لقيتش أي معاملة في الملف'**
  String get statementPreviewEmptyTitle;

  /// Statement import: empty review guidance.
  ///
  /// In ar, this message translates to:
  /// **'الملف اتقرا لكن مفيهوش صفوف أقدر أستوردها — اتأكد إنه كشف حساب وإن صيغته CSV أو PDF مقروء.'**
  String get statementPreviewEmptyBody;

  /// Statement import: row error.
  ///
  /// In ar, this message translates to:
  /// **'تعذّرت قراءة التاريخ أو المبلغ في هذا الصف'**
  String get statementRowUnreadable;

  /// Statement import: row balance mismatch.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد في الكشف مش متطابق مع الصف ده — راجع المبلغ'**
  String get statementRowBalance;

  /// Statement import: balance check ok.
  ///
  /// In ar, this message translates to:
  /// **'الأرقام متطابقة مع رصيد الكشف'**
  String get statementCheckBalanced;

  /// Statement import: balance check mismatch.
  ///
  /// In ar, this message translates to:
  /// **'في أرقام مش متطابقة مع رصيد الكشف — الصفوف دي مش متعلّمة، راجعها'**
  String get statementCheckMismatch;

  /// Statement import: no balance to check.
  ///
  /// In ar, this message translates to:
  /// **'الكشف مفيهوش رصيد أراجع عليه — راجع كل صف قبل الاستيراد'**
  String get statementCheckUnknown;

  /// Statement import: banner with unread rows.
  ///
  /// In ar, this message translates to:
  /// **'{text}. وفي {n} صف ماقدرتش أقراه.'**
  String statementDropped(String text, int n);

  /// Places world: outings count above the title.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{لسه مفيش خروجات} =1{خروجة واحدة} =2{خروجتين} few{{count} خروجات} other{{count} خروجة}}'**
  String placesWorldEyebrow(int count);

  /// Places world state line: saved places and whether street alerts are on.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{مفيش أماكن} =1{مكان واحد} =2{مكانين} few{{count} أماكن} other{{count} مكان}} · {alerts, select, on{تنبيهات الشارع شغالة} other{تنبيهات الشارع مقفولة}}'**
  String placesWorldState(int count, String alerts);

  /// Documents world: the count above the title.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{مستند واحد} =2{مستندين} few{{count} مستندات} other{{count} مستند}}'**
  String docsEyebrowCount(int count);

  /// Documents world state line with no documents.
  ///
  /// In ar, this message translates to:
  /// **'الدرج فاضي — ضيف أول مستند'**
  String get docsStateEmpty;

  /// Documents world state line: the document that expires first.
  ///
  /// In ar, this message translates to:
  /// **'الأقرب: {name} — {status}'**
  String docsStateNearest(String name, String status);

  /// Documents world: what is stored.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيحفظ نوع المستند وتاريخ انتهائه بس — من غير رقم ولا صورة — ويفكّرك قبلها.'**
  String get docsPrivacy;

  /// Documents world: how many are near expiry.
  ///
  /// In ar, this message translates to:
  /// **'مستند واحد محتاج تجديد قريب'**
  String get docsDueOne;

  /// Documents world: how many are near expiry.
  ///
  /// In ar, this message translates to:
  /// **'{count} مستندات محتاجة تجديد قريب'**
  String docsDueMany(int count);

  /// Documents world empty state title.
  ///
  /// In ar, this message translates to:
  /// **'مفيش مستندات متسجلة'**
  String get docsEmptyTitle;

  /// Documents world empty state guidance.
  ///
  /// In ar, this message translates to:
  /// **'ضيف الجواز أو البطاقة أو الرخصة بتاريخ انتهائها، وزاد يفكّرك قبلها بوقت كفاية للتجديد. أو قول لزاد في الشات: «جوازي بينتهي ١٥ مارس ٢٠٢٧».'**
  String get docsEmptyMessage;

  /// Documents world: the docked add button.
  ///
  /// In ar, this message translates to:
  /// **'إضافة مستند'**
  String get docsAdd;

  /// Tooltip of a delete button.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get docsDelete;

  /// A document's expiry date.
  ///
  /// In ar, this message translates to:
  /// **'بينتهي {date}'**
  String docsExpires(String date);

  /// Snackbar when an edit fails.
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش — يمكن فيه مستند بنفس النوع والاسم، أو النت مقطوع.'**
  String get docsSaveFailedEdit;

  /// Snackbar when an add fails.
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش — اتأكد من النت.'**
  String get docsSaveFailedAdd;

  /// Snackbar when a delete fails.
  ///
  /// In ar, this message translates to:
  /// **'ماتشالش — اتأكد من النت.'**
  String get docsDeleteFailed;

  /// Maintenance world: the count above the title.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{جهاز واحد} =2{جهازين} few{{count} أجهزة} other{{count} جهاز}}'**
  String maintEyebrowCount(int count);

  /// Maintenance world state line with no items.
  ///
  /// In ar, this message translates to:
  /// **'مفيش جهاز متسجل لسه'**
  String get maintStateNone;

  /// Maintenance world state line when no item has an interval.
  ///
  /// In ar, this message translates to:
  /// **'سجّل دورة الصيانة وزاد يفكّرك'**
  String get maintStateNoSchedule;

  /// Maintenance world state line: the next due task.
  ///
  /// In ar, this message translates to:
  /// **'الجاي: {name} — {status}'**
  String maintStateNext(String name, String status);

  /// Maintenance world state line: an overdue task.
  ///
  /// In ar, this message translates to:
  /// **'{name} متأخر {days} يوم'**
  String maintStateOverdue(String name, int days);

  /// A task's status.
  ///
  /// In ar, this message translates to:
  /// **'متأخر {days} يوم'**
  String maintServiceOverdue(int days);

  /// A task's status.
  ///
  /// In ar, this message translates to:
  /// **'الصيانة خلال {days} يوم'**
  String maintServiceIn(int days);

  /// A task's status when no interval is known.
  ///
  /// In ar, this message translates to:
  /// **'صيانة قريبة'**
  String get maintServiceSoon;

  /// A task's warranty line.
  ///
  /// In ar, this message translates to:
  /// **'الضمان منتهي'**
  String get maintWarrantyEnded;

  /// A task's warranty line.
  ///
  /// In ar, this message translates to:
  /// **'الضمان ينتهي خلال {days} يوم'**
  String maintWarrantyIn(int days);

  /// Maintenance count label.
  ///
  /// In ar, this message translates to:
  /// **'الأجهزة'**
  String get maintStatDevices;

  /// Maintenance count label.
  ///
  /// In ar, this message translates to:
  /// **'صيانة قريبة'**
  String get maintStatSoon;

  /// Maintenance count label.
  ///
  /// In ar, this message translates to:
  /// **'ضمان قارب'**
  String get maintStatWarranty;

  /// Maintenance overdue banner.
  ///
  /// In ar, this message translates to:
  /// **'{count} جهاز متأخر عن موعد الصيانة'**
  String maintOverdueBanner(int count);

  /// Maintenance empty state title.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد أجهزة مسجلة بعد'**
  String get maintEmptyTitle;

  /// Maintenance empty state guidance.
  ///
  /// In ar, this message translates to:
  /// **'سجّل التكييف أو السخان أو العربية، وزاد يفكّرك بميعاد صيانتها وضمانها.'**
  String get maintEmptyMessage;

  /// Maintenance: the docked add button.
  ///
  /// In ar, this message translates to:
  /// **'إضافة جهاز'**
  String get maintAdd;

  /// Maintenance: mark a task done.
  ///
  /// In ar, this message translates to:
  /// **'تمت الصيانة اليوم'**
  String get maintServicedToday;

  /// Tooltip of a delete button.
  ///
  /// In ar, this message translates to:
  /// **'حذف'**
  String get maintDelete;

  /// Maintenance: opens the trusted technicians sheet.
  ///
  /// In ar, this message translates to:
  /// **'فنيين بثق فيهم'**
  String get maintTechnicians;

  /// Maintenance: hint under the technicians row.
  ///
  /// In ar, this message translates to:
  /// **'اتصل أو ابعت واتساب لفني اتجرّبته'**
  String get maintTechniciansHint;

  /// Snackbar when an add fails.
  ///
  /// In ar, this message translates to:
  /// **'ماتسجلش الجهاز — اتأكد من النت.'**
  String get maintAddFailed;

  /// Notifications / achievements world.
  ///
  /// In ar, this message translates to:
  /// **'علّم الكل مقروء'**
  String get notifMarkAllRead;

  /// Notifications / achievements world.
  ///
  /// In ar, this message translates to:
  /// **'كله مقروء'**
  String get notifAllRead;

  /// Notifications / achievements world.
  ///
  /// In ar, this message translates to:
  /// **'{done} من {total} إنجاز'**
  String achWorldState(int done, int total);

  /// Notifications / achievements world.
  ///
  /// In ar, this message translates to:
  /// **'المستوى {level}'**
  String achLevel(int level);

  /// Notifications / achievements world.
  ///
  /// In ar, this message translates to:
  /// **'{points} من {next} نقطة'**
  String achLevelPoints(int points, int next);

  /// Notifications / achievements world.
  ///
  /// In ar, this message translates to:
  /// **'أنت على الطريق الصحيح!'**
  String get achOnTrack;

  /// Notifications / achievements world.
  ///
  /// In ar, this message translates to:
  /// **'المساهمات'**
  String get achContributions;

  /// Notifications / achievements world.
  ///
  /// In ar, this message translates to:
  /// **'التسلسل'**
  String get achStreak;

  /// Notifications / achievements world.
  ///
  /// In ar, this message translates to:
  /// **'الإنجازات'**
  String get achShelf;

  /// Notifications / achievements world.
  ///
  /// In ar, this message translates to:
  /// **'الإنجاز التالي'**
  String get achNext;

  /// Notifications / achievements world.
  ///
  /// In ar, this message translates to:
  /// **'مقفول'**
  String get achLocked;

  /// Notifications / achievements world.
  ///
  /// In ar, this message translates to:
  /// **'مش قادرين نجيب الإنجازات دلوقتي'**
  String get achLoadFailed;

  /// Notifications / achievements world.
  ///
  /// In ar, this message translates to:
  /// **'اتأكد من النت وجرّب تاني'**
  String get achLoadFailedHint;

  /// Notifications / achievements world.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تاني'**
  String get achRetry;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'لوحة الأسعار'**
  String get pricesEyebrow;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'أسعار السوق من بلاغات الناس'**
  String get pricesWorldNeutral;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'الأسعار ثابتة النهارده'**
  String get pricesWorldFlat;

  /// No description provided for @pricesWorldUp.
  ///
  /// In ar, this message translates to:
  /// **'{name} طالع'**
  String pricesWorldUp(String name);

  /// No description provided for @pricesWorldDown.
  ///
  /// In ar, this message translates to:
  /// **'{name} نازل'**
  String pricesWorldDown(String name);

  /// No description provided for @pricesWorldUpDown.
  ///
  /// In ar, this message translates to:
  /// **'{up} طالع، {down} نازل'**
  String pricesWorldUpDown(String up, String down);

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'مساهماتك'**
  String get pricesMine;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'سجّل سعر جديد'**
  String get pricesReportNew;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'أرخص سعر حواليك'**
  String get pricesCheapestTitle;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'من بلاغات مجتمع زاد آخر ١٤ يوم — مش أسعار رسمية'**
  String get pricesCheapestNote;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'المدينة أو المنطقة (اختياري)'**
  String get pricesCityLabel;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'دوّر'**
  String get pricesSearch;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'مقدرناش نجيب الأسعار دلوقتي'**
  String get pricesFetchFailed;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'اتأكد من النت وجرّب تاني'**
  String get pricesFetchFailedHint;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تاني'**
  String get pricesRetry;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش بلاغات هنا'**
  String get pricesNoReportsTitle;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'كن أول واحد يبلّغ عن سعر — جيرانك هيشكروك'**
  String get pricesNoReportsHint;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'سجّل أول سعر'**
  String get pricesFirstReport;

  /// No description provided for @pricesRowMeta.
  ///
  /// In ar, this message translates to:
  /// **'{where} · {count} بلاغ'**
  String pricesRowMeta(String where, int count);

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'ترندات سوقك'**
  String get pricesTrendsTitle;

  /// No description provided for @pricesTrendsNote.
  ///
  /// In ar, this message translates to:
  /// **'اللي بيوت كتير في بلدك اشترته أو حطّته في قايمة التسوق آخر {days} يوم — من غير أسماء ولا محلات'**
  String pricesTrendsNote(int days);

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'اختار بلدك الأول'**
  String get pricesTrendsNoMarket;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'الترندات بتتحسب لكل بلد لوحده.'**
  String get pricesTrendsNoMarketHint;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش ترند في سوقك'**
  String get pricesTrendsEmpty;

  /// No description provided for @pricesTrendsEmptyHint.
  ///
  /// In ar, this message translates to:
  /// **'الصنف بيظهر هنا لما {homes} بيوت مختلفة على الأقل يشتروه أو يحطّوه في قايمتهم — عشان محدش يتعرف من مشترياته. كل فاتورة بتصوّرها بتقرّب اليوم ده.'**
  String pricesTrendsEmptyHint(int homes);

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'بيزيد'**
  String get pricesTrendUp;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'بيقل'**
  String get pricesTrendDown;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'ثابت'**
  String get pricesTrendFlat;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'جديد'**
  String get pricesTrendFresh;

  /// No description provided for @pricesHomes.
  ///
  /// In ar, this message translates to:
  /// **'{n} بيوت'**
  String pricesHomes(int n);

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'أكثر المشاركين'**
  String get pricesTopTitle;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش مساهمات'**
  String get pricesTopNone;

  /// The prices world.
  ///
  /// In ar, this message translates to:
  /// **'سجّل أول سعر شفته في السوق — مساهمتك بتظهر هنا وبتساعد جيرانك يلاقوا أرخص مكان.'**
  String get pricesTopNoneHint;

  /// No description provided for @pricesContributor.
  ///
  /// In ar, this message translates to:
  /// **'المساهم {rank}'**
  String pricesContributor(int rank);

  /// No description provided for @pricesContribCount.
  ///
  /// In ar, this message translates to:
  /// **'{n} مساهمات'**
  String pricesContribCount(int n);

  /// No description provided for @profileGroupMe.
  ///
  /// In ar, this message translates to:
  /// **'أنا وزاد'**
  String get profileGroupMe;

  /// No description provided for @profileGroupAccount.
  ///
  /// In ar, this message translates to:
  /// **'الحساب والعيلة'**
  String get profileGroupAccount;

  /// No description provided for @profileGroupMoney.
  ///
  /// In ar, this message translates to:
  /// **'الفلوس'**
  String get profileGroupMoney;

  /// No description provided for @profileGroupPlan.
  ///
  /// In ar, this message translates to:
  /// **'رفيق زاد والاشتراك'**
  String get profileGroupPlan;

  /// No description provided for @profilePlanFree.
  ///
  /// In ar, this message translates to:
  /// **'المجانية'**
  String get profilePlanFree;

  /// No description provided for @profilePlanBasic.
  ///
  /// In ar, this message translates to:
  /// **'الأساسية'**
  String get profilePlanBasic;

  /// No description provided for @profilePlanPlus.
  ///
  /// In ar, this message translates to:
  /// **'المتقدمة'**
  String get profilePlanPlus;

  /// No description provided for @profilePlanUltra.
  ///
  /// In ar, this message translates to:
  /// **'العيلة'**
  String get profilePlanUltra;

  /// No description provided for @profileSettingsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get profileSettingsTitle;

  /// No description provided for @profileSettingsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'السقف، الأصوات، الإعلانات والخصوصية'**
  String get profileSettingsSubtitle;

  /// No description provided for @settingsWorldTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات'**
  String get settingsWorldTitle;

  /// No description provided for @settingsGroupMoney.
  ///
  /// In ar, this message translates to:
  /// **'الفلوس'**
  String get settingsGroupMoney;

  /// No description provided for @settingsGroupCompanion.
  ///
  /// In ar, this message translates to:
  /// **'رفيق زاد'**
  String get settingsGroupCompanion;

  /// No description provided for @settingsGroupSounds.
  ///
  /// In ar, this message translates to:
  /// **'الأصوات واللغة'**
  String get settingsGroupSounds;

  /// No description provided for @settingsGroupPrivacy.
  ///
  /// In ar, this message translates to:
  /// **'الإعلانات والخصوصية'**
  String get settingsGroupPrivacy;

  /// No description provided for @settingsGroupAccount.
  ///
  /// In ar, this message translates to:
  /// **'الحساب'**
  String get settingsGroupAccount;

  /// No description provided for @settingsVersion.
  ///
  /// In ar, this message translates to:
  /// **'الإصدار {version}'**
  String settingsVersion(String version);

  /// No description provided for @settingsSupportOpen.
  ///
  /// In ar, this message translates to:
  /// **'وضع التشخيص اتفتح: «تشخيص الأتمتة» في «حسابي»، واختبار البنك مع قراءة إشعارات البنك'**
  String get settingsSupportOpen;

  /// No description provided for @settingsAdsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإعلانات'**
  String get settingsAdsTitle;

  /// No description provided for @settingsAdsBody.
  ///
  /// In ar, this message translates to:
  /// **'مخصّصة ليك؟ تقدر تغيّر اختيارك في أي وقت'**
  String get settingsAdsBody;

  /// No description provided for @settingsAdsUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'مفيش اختيارات خصوصية متاحة دلوقتي'**
  String get settingsAdsUnavailable;

  /// Privacy row on settings: switch that lets the prices the customer reports, and their shopping-list items, feed the shared cheapest-price and trend numbers.
  ///
  /// In ar, this message translates to:
  /// **'شارك أسعارك في الأسعار المجمّعة'**
  String get crowdSharingTitle;

  /// Subtitle of crowdSharingTitle. Says what is shared, what never is, and what turning it off does. Nothing is deleted.
  ///
  /// In ar, this message translates to:
  /// **'الأسعار اللي بتبلّغ عنها وأصناف قايمة شرايك بتدخل في أرخص الأسعار والترندات. الدوا والصحة مابيدخلوش أبداً. لو قفلته، بياناتك بتختفي من الأرقام المجمّعة من أول تحديث، ومابتتمسحش.'**
  String get crowdSharingBody;

  /// Snackbar when the crowd-sharing switch could not be saved on the server. The switch stays where the server left it.
  ///
  /// In ar, this message translates to:
  /// **'مقدرناش نحفظ الاختيار ده دلوقتي. جرّب تاني لما يبقى فيه نت.'**
  String get crowdSharingSaveFailed;

  /// No description provided for @settingsTermsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الشروط والأحكام'**
  String get settingsTermsTitle;

  /// No description provided for @settingsTermsBody.
  ///
  /// In ar, this message translates to:
  /// **'سياسة الاستخدام والخصوصية'**
  String get settingsTermsBody;

  /// No description provided for @worldLabelHome.
  ///
  /// In ar, this message translates to:
  /// **'الرئيسية'**
  String get worldLabelHome;

  /// No description provided for @homeGreetDawn.
  ///
  /// In ar, this message translates to:
  /// **'صباح الخير يا {name}'**
  String homeGreetDawn(String name);

  /// No description provided for @homeGreetMorning.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً يا {name}'**
  String homeGreetMorning(String name);

  /// No description provided for @homeGreetNoon.
  ///
  /// In ar, this message translates to:
  /// **'نهارك سعيد يا {name}'**
  String homeGreetNoon(String name);

  /// No description provided for @homeGreetEvening.
  ///
  /// In ar, this message translates to:
  /// **'مساء الخير يا {name}'**
  String homeGreetEvening(String name);

  /// No description provided for @homeGreetNight.
  ///
  /// In ar, this message translates to:
  /// **'ليلة هادية يا {name}'**
  String homeGreetNight(String name);

  /// No description provided for @homeStateMoney.
  ///
  /// In ar, this message translates to:
  /// **'متاح {amount} {currency} · {days}'**
  String homeStateMoney(String amount, String currency, String days);

  /// No description provided for @homeStateIdle.
  ///
  /// In ar, this message translates to:
  /// **'بيتك كله قدامك'**
  String get homeStateIdle;

  /// No description provided for @homeWorldsTitle.
  ///
  /// In ar, this message translates to:
  /// **'عوالمك'**
  String get homeWorldsTitle;

  /// No description provided for @homeWorldsHint.
  ///
  /// In ar, this message translates to:
  /// **'كل جزء من بيتك في مكانه'**
  String get homeWorldsHint;

  /// No description provided for @homeNowTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأهم دلوقتي'**
  String get homeNowTitle;

  /// No description provided for @homeFigureMoney.
  ///
  /// In ar, this message translates to:
  /// **'متاح للصرف'**
  String get homeFigureMoney;

  /// No description provided for @homeFigureDoses.
  ///
  /// In ar, this message translates to:
  /// **'جرعات باقية'**
  String get homeFigureDoses;

  /// No description provided for @homeTodayTitle.
  ///
  /// In ar, this message translates to:
  /// **'النهارده في بيتك'**
  String get homeTodayTitle;

  /// No description provided for @homeTodayEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش نواقص ولا جرعات ولا تجديدات قريبة'**
  String get homeTodayEmpty;

  /// No description provided for @homeTodayEmptyHint.
  ///
  /// In ar, this message translates to:
  /// **'اليوم هادي. أي حاجة تحتاج انتباهك هتظهر هنا.'**
  String get homeTodayEmptyHint;

  /// No description provided for @homeTodayShortTitle.
  ///
  /// In ar, this message translates to:
  /// **'نواقص بتتجاب'**
  String get homeTodayShortTitle;

  /// No description provided for @homeTodayShortSub.
  ///
  /// In ar, this message translates to:
  /// **'{count} صنف · أولهم {name}'**
  String homeTodayShortSub(String name, int count);

  /// No description provided for @homeGreetDawnAnon.
  ///
  /// In ar, this message translates to:
  /// **'صباح الخير'**
  String get homeGreetDawnAnon;

  /// No description provided for @homeGreetMorningAnon.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً بيك'**
  String get homeGreetMorningAnon;

  /// No description provided for @homeGreetNoonAnon.
  ///
  /// In ar, this message translates to:
  /// **'نهارك سعيد'**
  String get homeGreetNoonAnon;

  /// No description provided for @homeGreetEveningAnon.
  ///
  /// In ar, this message translates to:
  /// **'مساء الخير'**
  String get homeGreetEveningAnon;

  /// No description provided for @homeGreetNightAnon.
  ///
  /// In ar, this message translates to:
  /// **'ليلة هادية'**
  String get homeGreetNightAnon;

  /// No description provided for @tasbihaHomeStart.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ بستانك بأول تسبيحة'**
  String get tasbihaHomeStart;

  /// No description provided for @tasbihaHomeMature.
  ///
  /// In ar, this message translates to:
  /// **'الشجرة كبرت · {score} تسبيحة'**
  String tasbihaHomeMature(int score);

  /// No description provided for @amazonShopEmoji.
  ///
  /// In ar, this message translates to:
  /// **'تسوق من أمازون'**
  String get amazonShopEmoji;

  /// No description provided for @homeCareTitle.
  ///
  /// In ar, this message translates to:
  /// **'اشتراكاتك وأدويتك'**
  String get homeCareTitle;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'المستوى {level}'**
  String compEyebrow(int level);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'{name} نايم — ربّت عليه يصحى'**
  String compStateAsleep(String name);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'فاضل {n} من مهام النهارده'**
  String compStateMissions(int n);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'{name} فرحان — خلّصت مهام النهارده'**
  String compStateAllDone(String name);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'زززز… ربّت عليّ أصحى.'**
  String get compAsleepLine;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'ربّت على {name}'**
  String compPet(String name);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'الرفيق مش قادر يوصل'**
  String get compUnreachableTitle;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'اتأكد إنك مسجل دخول وفيه نت، وبعدين ارجع هنا.'**
  String get compUnreachableMsg;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تاني'**
  String get compRetry;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'لفل {level}'**
  String compLevel(int level);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'{xp} / {need}'**
  String compXpOf(int xp, int need);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'يوم ورا بعض'**
  String get compStatStreak;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'بذرة'**
  String get compStatSeeds;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'نقاط النهارده'**
  String get compStatToday;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'مهام النهارده'**
  String get compMissionsTitle;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'سجّل مصروف أو دخل'**
  String get compMissionLog;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'حدّث المخزن أو قائمة التسوق'**
  String get compMissionHome;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'صوّر فاتورة'**
  String get compMissionScan;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'+{n}'**
  String compXpGain(int n);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'خلّصت التلاتة! خدت {n} بذرة النهارده.'**
  String compMissionsAllDone(int n);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'خلّص التلاتة وخد {n} بذرة هدية.'**
  String compMissionsReward(int n);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'تحدي الأسبوع'**
  String get compWeekTitle;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'خلّصته! سجّلت {days} أيام الأسبوع ده'**
  String compWeekDone(int days);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'سجّل مصروف في {goal} أيام من ٧ — فاضلك {left}.'**
  String compWeekLeft(int goal, int left);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'رحلة {name}'**
  String compJourney(String name);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'{name} وصل لأعلى مرحلة: حكيم البيت.'**
  String compMaxStage(String name);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'هيكبر ويبقى {next} قريب جداً!'**
  String compSoon(String next);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'عشان يبقى {next}: {what}.'**
  String compNeeds(String next, String what);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'لفل {n}'**
  String compNeedLevel(int n);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'عمره {n} يوم (فاضل {left})'**
  String compNeedAge(int n, int left);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **' و'**
  String get compNeedJoin;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'الدولاب'**
  String get compWardrobe;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'الشخصيات'**
  String get compTabPersona;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'اللبس'**
  String get compTabOutfit;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'الخلفيات'**
  String get compTabBackground;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'اقلع {outfit}'**
  String compTakeOff(String outfit);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'لابسه'**
  String get compWorn;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'البسه'**
  String get compWear;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'مقفول'**
  String get compLocked;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'أو {price}'**
  String compOrUsd(String price);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'تاخد {name}؟'**
  String compBuyTitle(String name);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'هيتخصم {price} بذرة من بذورك، ويفضل معاك على طول.'**
  String compBuyBody(int price);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'مش دلوقتي'**
  String get compBuyNo;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'خده'**
  String get compBuyYes;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'مبروك! {name} بقى بتاعك'**
  String compBought(String name);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'ناقصك {n} بذرة — كمّل مهام اليوم وهتوصل.'**
  String compMissing(String n);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'كود صاحبك'**
  String get compCodeTitle;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get compCancel;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get compConfirm;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'عندك كود صاحبك؟ اكتبه هنا'**
  String get compEnterCode;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'تمام! سجّل أول مصروف وانت وصاحبك هتاخدوا بذور'**
  String get compCodeOk;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'لسه مش معاك — افتحه الأول.'**
  String get compReasonNotOwned;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'ده معاك بالفعل.'**
  String get compReasonOwned;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'ده بيظهر في موسمه بس.'**
  String get compReasonSeason;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'ده مش للبيع بالبذور.'**
  String get compReasonNotForSeeds;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'الكود ده مش مظبوط، راجعه تاني.'**
  String get compReasonWrongCode;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'انت كتبت كود صاحب قبل كده.'**
  String get compReasonClaimed;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'كود الصاحب بيتكتب في أول ١٤ يوم بس.'**
  String get compReasonTooLate;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'محاولات كتير — جرّب بعد ساعة.'**
  String get compReasonTooMany;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'مفيش اتصال دلوقتي — جرّب تاني.'**
  String get compReasonOffline;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'Google Play مش متاح على الموبايل ده.'**
  String get compPlayUnavailable;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'ده لسه مش متاح على Google Play — جرّب بالبذور.'**
  String get compPlayNotOnPlay;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'الشراء ماتمّش — جرّب تاني.'**
  String get compPlayFailed;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'مستعجل؟ اشحن بذور'**
  String get compSeedShopTitle;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'البذور بتتجمع ببلاش من عاداتك، وده للي مش عايز يستنى.'**
  String get compSeedShopBody;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'كل الشخصيات مرة واحدة · {price}'**
  String compAllCharacters(String price);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'ادعي صحابك'**
  String get compInviteTitle;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'كل صاحب يسجّل أول مصروف = ٢٠٠ بذرة ليك و١٠٠ ليه. صاحب واحد يفتح «فلة»، وتلاتة يفتحوا طاقية التخرج وخلفية «الشلة».'**
  String get compInviteBody;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'انسخ الكود'**
  String get compInviteCopy;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'اتنسخ الكود'**
  String get compInviteCopied;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'ابعته'**
  String get compInviteSend;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'جرّب زاد'**
  String get compInviteSubject;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'سجّلوا: {n}'**
  String compInviteCount(int n);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'مستنيين أول مصروف: {n}'**
  String compInvitePending(int n);

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'الرفيق بيكبر إزاي؟'**
  String get compHowTitle;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'النقاط بتيجي من عاداتك بس: مصروف +١٠، فاتورة +٢٠، المخزن أو القائمة +٥، يوم في السلسلة +٢٥، فرد عيلة جديد +٢٠٠.'**
  String get compHowXp;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'البذور: كل لفل جديد +٣٠، مهام اليوم التلاتة +١٥، ٧ أيام ورا بعض +٦٠، و٣٠ يوم +٢٠٠.'**
  String get compHowSeeds;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'البذور للدولاب بس — مش بتتحول لمحاولات ذكاء اصطناعي.'**
  String get compHowAi;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'لو غبت يومين بينام. ارجع وهيصحى فرحان ومعاه هدية.'**
  String get compHowSleep;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'عمره ما يزعل منك ولا ينزل لفل.'**
  String get compHowKind;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'لسه ما لعبتش النهارده'**
  String get gamesWorldEmpty;

  /// World text.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ بأي لعبة — أول جولة بتبدأ سلسلتك وبتكسب بذور.'**
  String get gamesWorldEmptyHint;

  /// Offers world eyebrow: how many of the live offers came from the customer's notifications.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{واحد من إشعاراتك} =2{اتنين من إشعاراتك} few{{count} من إشعاراتك} other{{count} من إشعاراتك}}'**
  String offersEyebrowMine(int count);

  /// Offers world state line: the number of live offers.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{عرض واحد شغال} =2{عرضين شغالين} few{{count} عروض شغالة} other{{count} عرض شغال}}'**
  String offersStateCount(int count);

  /// Offers world state line with nothing live.
  ///
  /// In ar, this message translates to:
  /// **'مفيش عروض شغالة دلوقتي'**
  String get offersStateEmpty;

  /// Section: offers seen in the customer's notifications.
  ///
  /// In ar, this message translates to:
  /// **'من إشعاراتك'**
  String get offersMineTitle;

  /// Section: partner coupons for the customer's country.
  ///
  /// In ar, this message translates to:
  /// **'كوبونات لبلدك'**
  String get offersPartnerTitle;

  /// Button: copy the promo code.
  ///
  /// In ar, this message translates to:
  /// **'انسخ'**
  String get offersCopy;

  /// Snackbar after the code was copied.
  ///
  /// In ar, this message translates to:
  /// **'اتنسخ الكود {code}'**
  String offersCopied(String code);

  /// Label of an offer that needs no code.
  ///
  /// In ar, this message translates to:
  /// **'من غير كود'**
  String get offersNoCode;

  /// Offer ends today.
  ///
  /// In ar, this message translates to:
  /// **'بينتهي النهارده'**
  String get offersExpiresToday;

  /// Offer ends in some days.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{بينتهي بكرة} =2{بينتهي بعد يومين} few{بينتهي بعد {count} أيام} other{بينتهي بعد {count} يوم}}'**
  String offersExpiresInDays(int count);

  /// Discount in percent.
  ///
  /// In ar, this message translates to:
  /// **'خصم {percent}%'**
  String offersPercentOff(String percent);

  /// Discount as an amount.
  ///
  /// In ar, this message translates to:
  /// **'خصم {amount} {currency}'**
  String offersAmountOff(String amount, String currency);

  /// Title of an offer the source gave no words for.
  ///
  /// In ar, this message translates to:
  /// **'عرض خاص'**
  String get offersFallbackTitle;

  /// Empty state title of the offers world.
  ///
  /// In ar, this message translates to:
  /// **'مفيش عروض شغالة'**
  String get offersEmptyTitle;

  /// Empty state guidance of the offers world.
  ///
  /// In ar, this message translates to:
  /// **'أول ما يظهر كوبون لبلدك أو يوصلك إشعار بخصم من تطبيق تسوق، هتلاقيه هنا. اسحب لتحت عشان تحدّث.'**
  String get offersEmptyMessage;

  /// Snackbar when an offer link cannot be opened.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرناش نفتح العرض'**
  String get offersOpenFailed;

  /// No description provided for @worldLabelFamily.
  ///
  /// In ar, this message translates to:
  /// **'العيلة'**
  String get worldLabelFamily;

  /// No description provided for @familyWorldNone.
  ///
  /// In ar, this message translates to:
  /// **'لسه معندكش عيلة'**
  String get familyWorldNone;

  /// No description provided for @familyWorldChores.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{مهمة واحدة قدامكم} =2{مهمتين قدامكم} few{{count} مهام قدامكم} other{{count} مهمة قدامكم}}'**
  String familyWorldChores(num count);

  /// No description provided for @familyWorldRequests.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{طلب مصروف مستني قرارك} =2{طلبين مصروف مستنيين قرارك} few{{count} طلبات مصروف مستنية قرارك} other{{count} طلب مصروف مستني قرارك}}'**
  String familyWorldRequests(num count);

  /// No description provided for @familyLoadingTitle.
  ///
  /// In ar, this message translates to:
  /// **'بنشوف عيلتك'**
  String get familyLoadingTitle;

  /// No description provided for @familyLoadingMessage.
  ///
  /// In ar, this message translates to:
  /// **'أول مرة محتاجة نت. اسحب لتحت لو طوّلت.'**
  String get familyLoadingMessage;

  /// No description provided for @familyRetry.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تاني'**
  String get familyRetry;

  /// No description provided for @familyWelcomeTitle.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً بك في عائلة زاد'**
  String get familyWelcomeTitle;

  /// No description provided for @familyWelcomeBody.
  ///
  /// In ar, this message translates to:
  /// **'يمكنك إنشاء عائلة جديدة لتكون أنت المدير، أو الانضمام لعائلة موجودة عبر كود الدعوة.'**
  String get familyWelcomeBody;

  /// No description provided for @familyCreateButton.
  ///
  /// In ar, this message translates to:
  /// **'إنشاء عيلة جديدة'**
  String get familyCreateButton;

  /// No description provided for @familyJoinButton.
  ///
  /// In ar, this message translates to:
  /// **'الانضمام للعائلة'**
  String get familyJoinButton;

  /// No description provided for @familyAliasCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'اسمك في العيلة'**
  String get familyAliasCardTitle;

  /// No description provided for @familyAliasLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسمك في العيلة (اختياري)'**
  String get familyAliasLabel;

  /// No description provided for @familyAliasHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: الابن أحمد'**
  String get familyAliasHint;

  /// No description provided for @familyJoinCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'عندك كود دعوة؟'**
  String get familyJoinCardTitle;

  /// No description provided for @familyCodeLabel.
  ///
  /// In ar, this message translates to:
  /// **'كود الدعوة'**
  String get familyCodeLabel;

  /// No description provided for @familyCodeHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: ZAD-1234'**
  String get familyCodeHint;

  /// No description provided for @familyJoinPasteLink.
  ///
  /// In ar, this message translates to:
  /// **'عندك رابط دعوة؟ افتح نافذة الانضمام'**
  String get familyJoinPasteLink;

  /// No description provided for @familyJoinSentNotice.
  ///
  /// In ar, this message translates to:
  /// **'طلبك اتبعت، مستني موافقة الأدمن'**
  String get familyJoinSentNotice;

  /// No description provided for @familyJoinReqTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلبات انضمام'**
  String get familyJoinReqTitle;

  /// No description provided for @familyJoinReqApproveAdult.
  ///
  /// In ar, this message translates to:
  /// **'قبول كبير'**
  String get familyJoinReqApproveAdult;

  /// No description provided for @familyJoinReqApproveChild.
  ///
  /// In ar, this message translates to:
  /// **'قبول كطفل'**
  String get familyJoinReqApproveChild;

  /// No description provided for @familyJoinReqReject.
  ///
  /// In ar, this message translates to:
  /// **'رفض'**
  String get familyJoinReqReject;

  /// The family chat card on the family home.
  ///
  /// In ar, this message translates to:
  /// **'شات العيلة'**
  String get familyChatCardTitle;

  /// Chat card when there are no messages yet.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ أول رسالة لعيلتك'**
  String get familyChatCardEmpty;

  /// Prefix of the last message when the viewer sent it.
  ///
  /// In ar, this message translates to:
  /// **'إنت'**
  String get familyChatCardYou;

  /// Chat card preview when the last message has no text.
  ///
  /// In ar, this message translates to:
  /// **'مرفق'**
  String get familyChatCardMedia;

  /// Chat line while a member types.
  ///
  /// In ar, this message translates to:
  /// **'{name} بيكتب…'**
  String familyChatCardTyping(String name);

  /// Chat header: how many members are online.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{واحد متصل دلوقتي} other{{count} متصلين دلوقتي}}'**
  String familyChatOnlineCount(int count);

  /// Title of the add-person sheet.
  ///
  /// In ar, this message translates to:
  /// **'ضيف حد للعيلة'**
  String get familyAddTitle;

  /// Label under the plus circle in the people row.
  ///
  /// In ar, this message translates to:
  /// **'إضافة'**
  String get familyAddLabel;

  /// Heading above the section tiles.
  ///
  /// In ar, this message translates to:
  /// **'أقسام العيلة'**
  String get familySectionsTitle;

  /// No description provided for @familyTabTasks.
  ///
  /// In ar, this message translates to:
  /// **'المهام'**
  String get familyTabTasks;

  /// No description provided for @familyTabMembers.
  ///
  /// In ar, this message translates to:
  /// **'الأعضاء'**
  String get familyTabMembers;

  /// No description provided for @familyTabGroceries.
  ///
  /// In ar, this message translates to:
  /// **'البقالة'**
  String get familyTabGroceries;

  /// No description provided for @familyTabKids.
  ///
  /// In ar, this message translates to:
  /// **'الأبناء'**
  String get familyTabKids;

  /// No description provided for @familyTabGoals.
  ///
  /// In ar, this message translates to:
  /// **'الأهداف'**
  String get familyTabGoals;

  /// No description provided for @familyToolSavings.
  ///
  /// In ar, this message translates to:
  /// **'صناديق التجميع'**
  String get familyToolSavings;

  /// No description provided for @familyToolAchievements.
  ///
  /// In ar, this message translates to:
  /// **'الإنجازات والرتب'**
  String get familyToolAchievements;

  /// No description provided for @familyToolTasbiha.
  ///
  /// In ar, this message translates to:
  /// **'تسبيحة'**
  String get familyToolTasbiha;

  /// No description provided for @familyFollowStarted.
  ///
  /// In ar, this message translates to:
  /// **'بدأت المتابعة.'**
  String get familyFollowStarted;

  /// No description provided for @choreSaved.
  ///
  /// In ar, this message translates to:
  /// **'اتحفظ.'**
  String get choreSaved;

  /// No description provided for @chorePrefNotSaved.
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش. تفضيلات حد تاني بيغيّرها المسؤول بس.'**
  String get chorePrefNotSaved;

  /// No description provided for @chorePlanFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أوزّع المهام دلوقتي.'**
  String get chorePlanFailed;

  /// No description provided for @choreServerUnreachable.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أوصل للسيرفر. جرّب تاني.'**
  String get choreServerUnreachable;

  /// No description provided for @choreAdminsOnly.
  ///
  /// In ar, this message translates to:
  /// **'توزيع المهام للمسؤول بس.'**
  String get choreAdminsOnly;

  /// No description provided for @choreNotOpen.
  ///
  /// In ar, this message translates to:
  /// **'مهمة اتعملت أو اتشالت من ساعتها. وزّع تاني.'**
  String get choreNotOpen;

  /// No description provided for @chorePlanNotApplied.
  ///
  /// In ar, this message translates to:
  /// **'التوزيع ماتطبّقش.'**
  String get chorePlanNotApplied;

  /// No description provided for @choreAssignedCount.
  ///
  /// In ar, this message translates to:
  /// **'اتوزعت {count} مهمة.'**
  String choreAssignedCount(int count);

  /// No description provided for @choreMinutesLabel.
  ///
  /// In ar, this message translates to:
  /// **'المدة بالدقايق (اختياري)'**
  String get choreMinutesLabel;

  /// No description provided for @choreMinutesHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: ٢٠'**
  String get choreMinutesHint;

  /// No description provided for @chorePrefsButton.
  ///
  /// In ar, this message translates to:
  /// **'الوقت والتفضيلات'**
  String get chorePrefsButton;

  /// No description provided for @choreDistributeButton.
  ///
  /// In ar, this message translates to:
  /// **'وزّع المهام'**
  String get choreDistributeButton;

  /// No description provided for @chorePlanTitle.
  ///
  /// In ar, this message translates to:
  /// **'توزيع المهام'**
  String get chorePlanTitle;

  /// No description provided for @chorePlanSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'على مدة كل مهمة ووقت كل فرد واللي بيحبه.'**
  String get chorePlanSubtitle;

  /// No description provided for @chorePlanEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'مفيش مهام مفتوحة تتوزع'**
  String get chorePlanEmptyTitle;

  /// No description provided for @chorePlanEmptyMessage.
  ///
  /// In ar, this message translates to:
  /// **'ضيف مهام الأول، أو زوّد وقت الأفراد.'**
  String get chorePlanEmptyMessage;

  /// No description provided for @choreMinutesValue.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} دقيقة'**
  String choreMinutesValue(int minutes);

  /// No description provided for @choreNoTimeFor.
  ///
  /// In ar, this message translates to:
  /// **'مافيش وقت ليها عند حد: {titles}'**
  String choreNoTimeFor(String titles);

  /// No description provided for @choreLoadLine.
  ///
  /// In ar, this message translates to:
  /// **'{name}: {minutes} من {week} دقيقة في الأسبوع'**
  String choreLoadLine(String name, int minutes, int week);

  /// No description provided for @choreApplyPlan.
  ///
  /// In ar, this message translates to:
  /// **'طبّق التوزيع'**
  String get choreApplyPlan;

  /// No description provided for @chorePrefsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الوقت والتفضيلات'**
  String get chorePrefsTitle;

  /// No description provided for @chorePrefsMember.
  ///
  /// In ar, this message translates to:
  /// **'الفرد'**
  String get chorePrefsMember;

  /// No description provided for @chorePrefsMinutes.
  ///
  /// In ar, this message translates to:
  /// **'دقايق متاحة للمهام في الأسبوع'**
  String get chorePrefsMinutes;

  /// No description provided for @chorePrefsMinutesHelper.
  ///
  /// In ar, this message translates to:
  /// **'من ٠ لـ ٢٠٠٠'**
  String get chorePrefsMinutesHelper;

  /// No description provided for @chorePrefsLikes.
  ///
  /// In ar, this message translates to:
  /// **'مهام بيحبها (افصل بفاصلة)'**
  String get chorePrefsLikes;

  /// No description provided for @chorePrefsLikesHint.
  ///
  /// In ar, this message translates to:
  /// **'كنس الصالة، الطبخ'**
  String get chorePrefsLikesHint;

  /// No description provided for @chorePrefsDislikes.
  ///
  /// In ar, this message translates to:
  /// **'مهام مابيحبهاش (افصل بفاصلة)'**
  String get chorePrefsDislikes;

  /// No description provided for @chorePrefsDislikesHint.
  ///
  /// In ar, this message translates to:
  /// **'غسيل المواعين'**
  String get chorePrefsDislikesHint;

  /// No description provided for @choreCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get choreCancel;

  /// No description provided for @choreSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get choreSave;

  /// No description provided for @guardEventsTitle.
  ///
  /// In ar, this message translates to:
  /// **'صحة العقل'**
  String get guardEventsTitle;

  /// No description provided for @guardEventsEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد مارفضش حاجة لحد دلوقتي'**
  String get guardEventsEmptyTitle;

  /// No description provided for @guardEventsEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'لما زاد يرفض يكتب حاجة (مبلغ غلط، صنف مش موجود…) السبب هيظهر هنا.'**
  String get guardEventsEmptyBody;

  /// No description provided for @guardEventsLast7Days.
  ///
  /// In ar, this message translates to:
  /// **'آخر ٧ أيام'**
  String get guardEventsLast7Days;

  /// No description provided for @guardEventsNone7Days.
  ///
  /// In ar, this message translates to:
  /// **'مفيش رفض في آخر ٧ أيام'**
  String get guardEventsNone7Days;

  /// No description provided for @guardEventsRecent.
  ///
  /// In ar, this message translates to:
  /// **'آخر الرفوض'**
  String get guardEventsRecent;

  /// No description provided for @guardEventsErrorTitle.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجيب الرفوض'**
  String get guardEventsErrorTitle;

  /// No description provided for @guardEventsErrorBody.
  ///
  /// In ar, this message translates to:
  /// **'اسحب لتحت نجرب تاني.'**
  String get guardEventsErrorBody;

  /// No description provided for @settingsGuardEventsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اللي زاد رفض يكتبه، وأسباب الرفض'**
  String get settingsGuardEventsSubtitle;

  /// Settings row that opens the brain health screen: one line under its title.
  ///
  /// In ar, this message translates to:
  /// **'هل زاد شغال زي ما لازم، وإيه اللي واقف'**
  String get settingsBrainHealthSubtitle;

  /// No description provided for @guardReason_item_not_found.
  ///
  /// In ar, this message translates to:
  /// **'السجل ده مش موجود عندك'**
  String get guardReason_item_not_found;

  /// No description provided for @guardReason_member_not_found.
  ///
  /// In ar, this message translates to:
  /// **'مفيش فرد بالاسم ده في البيت'**
  String get guardReason_member_not_found;

  /// No description provided for @guardReason_name_invalid.
  ///
  /// In ar, this message translates to:
  /// **'اسم الصنف لازم يكون من ٢ لـ١٢٠ حرف'**
  String get guardReason_name_invalid;

  /// No description provided for @guardReason_qty_not_positive.
  ///
  /// In ar, this message translates to:
  /// **'الكمية لازم تكون أكبر من صفر'**
  String get guardReason_qty_not_positive;

  /// No description provided for @guardReason_qty_too_large.
  ///
  /// In ar, this message translates to:
  /// **'الكمية كبيرة بشكل مش منطقي — اتأكد من العميل'**
  String get guardReason_qty_too_large;

  /// No description provided for @guardReason_qty_negative.
  ///
  /// In ar, this message translates to:
  /// **'الكمية مينفعش تبقى بالسالب'**
  String get guardReason_qty_negative;

  /// No description provided for @guardReason_category_unknown.
  ///
  /// In ar, this message translates to:
  /// **'الفئة مش من الفئات المعروفة'**
  String get guardReason_category_unknown;

  /// No description provided for @guardReason_expiry_bad_format.
  ///
  /// In ar, this message translates to:
  /// **'الصلاحية لازم تكون YYYY-MM-DD'**
  String get guardReason_expiry_bad_format;

  /// No description provided for @guardReason_expiry_before_purchase.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الصلاحية قبل النهارده — اتأكد من العميل'**
  String get guardReason_expiry_before_purchase;

  /// No description provided for @guardReason_amount_invalid.
  ///
  /// In ar, this message translates to:
  /// **'الكمية المستعملة لازم تكون أكبر من صفر'**
  String get guardReason_amount_invalid;

  /// No description provided for @guardReason_amount_too_large.
  ///
  /// In ar, this message translates to:
  /// **'الكمية المستعملة كبيرة بشكل مش منطقي'**
  String get guardReason_amount_too_large;

  /// No description provided for @guardReason_restock_mode_unknown.
  ///
  /// In ar, this message translates to:
  /// **'النوع يا staple يا occasional'**
  String get guardReason_restock_mode_unknown;

  /// No description provided for @guardReason_already_purchased.
  ///
  /// In ar, this message translates to:
  /// **'السطر ده اتشطب من القايمة قبل كده'**
  String get guardReason_already_purchased;

  /// No description provided for @guardReason_member_not_granted.
  ///
  /// In ar, this message translates to:
  /// **'الفرد ده مش في العيلة أو مش موافق إنك تتابع أدويته'**
  String get guardReason_member_not_granted;

  /// No description provided for @guardReason_patch_empty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش حاجة تتعدل'**
  String get guardReason_patch_empty;

  /// No description provided for @guardReason_patch_field_unknown.
  ///
  /// In ar, this message translates to:
  /// **'الحقل ده مايتعدلش من هنا'**
  String get guardReason_patch_field_unknown;

  /// No description provided for @guardReason_dose_times_invalid.
  ///
  /// In ar, this message translates to:
  /// **'مواعيد الجرعات لازم تكون HH:MM مفصولة بفاصلة'**
  String get guardReason_dose_times_invalid;

  /// No description provided for @guardReason_dose_count_invalid.
  ///
  /// In ar, this message translates to:
  /// **'عدد الجرعات في اليوم من ١ لـ٢٤'**
  String get guardReason_dose_count_invalid;

  /// No description provided for @guardReason_qty_invalid.
  ///
  /// In ar, this message translates to:
  /// **'الكمية لازم تكون رقم صحيح من ٠ لـ١٠٠٠٠'**
  String get guardReason_qty_invalid;

  /// No description provided for @guardReason_dosage_too_long.
  ///
  /// In ar, this message translates to:
  /// **'الجرعة مكتوبة طويلة أوي'**
  String get guardReason_dosage_too_long;

  /// No description provided for @guardReason_dose_already_logged.
  ///
  /// In ar, this message translates to:
  /// **'الجرعة دي متسجلة قبل كده — الكمية ماتخصمتش تاني'**
  String get guardReason_dose_already_logged;

  /// No description provided for @guardReason_amount_not_positive.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ لازم يكون رقم موجب'**
  String get guardReason_amount_not_positive;

  /// No description provided for @guardReason_amount_over_cap.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ ده كبير بشكل غير منطقي — تأكد منه'**
  String get guardReason_amount_over_cap;

  /// No description provided for @guardReason_title_invalid.
  ///
  /// In ar, this message translates to:
  /// **'اكتب وصف قصير للمعاملة (لحد ٨٠ حرف)'**
  String get guardReason_title_invalid;

  /// No description provided for @guardReason_title_guessed.
  ///
  /// In ar, this message translates to:
  /// **'الوصف ده تخمين — اسأل العميل الفلوس دي راحت على إيه قبل ما تسجلها'**
  String get guardReason_title_guessed;

  /// No description provided for @guardReason_txn_kind_unknown.
  ///
  /// In ar, this message translates to:
  /// **'النوع يا expense يا income'**
  String get guardReason_txn_kind_unknown;

  /// No description provided for @guardReason_wallet_unknown.
  ///
  /// In ar, this message translates to:
  /// **'المحفظة يا cash يا card يا bank'**
  String get guardReason_wallet_unknown;

  /// No description provided for @guardReason_transfer_to_missing.
  ///
  /// In ar, this message translates to:
  /// **'التحويل لازم يقول رايح فين'**
  String get guardReason_transfer_to_missing;

  /// No description provided for @guardReason_transfer_change_unsupported.
  ///
  /// In ar, this message translates to:
  /// **'التحويل مايتعملش بالتعديل — سجّله معاملة جديدة'**
  String get guardReason_transfer_change_unsupported;

  /// No description provided for @guardReason_text_too_long.
  ///
  /// In ar, this message translates to:
  /// **'الفئة أو اسم المحل طويل أوي'**
  String get guardReason_text_too_long;

  /// No description provided for @guardReason_for_person_invalid.
  ///
  /// In ar, this message translates to:
  /// **'«لمين» لازم يكون من ١ لـ٤٠ حرف'**
  String get guardReason_for_person_invalid;

  /// No description provided for @guardReason_date_invalid.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ العملية مش مفهوم أو في المستقبل أو أقدم من سنة'**
  String get guardReason_date_invalid;

  /// No description provided for @guardReason_category_invalid.
  ///
  /// In ar, this message translates to:
  /// **'اسم الفئة لازم يكون من ٢ لـ٤٠ حرف'**
  String get guardReason_category_invalid;

  /// No description provided for @guardReason_no_category_budget.
  ///
  /// In ar, this message translates to:
  /// **'مفيش سقف على الفئة دي أصلاً'**
  String get guardReason_no_category_budget;

  /// No description provided for @guardReason_subscription_title_invalid.
  ///
  /// In ar, this message translates to:
  /// **'اسم الاشتراك لازم يكون من ٢ لـ١٢٠ حرف'**
  String get guardReason_subscription_title_invalid;

  /// No description provided for @guardReason_renewal_date_invalid.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ التجديد لازم يكون تاريخ حقيقي بصيغة YYYY-MM-DD'**
  String get guardReason_renewal_date_invalid;

  /// No description provided for @guardReason_billing_cycle_invalid.
  ///
  /// In ar, this message translates to:
  /// **'دورة الدفع يا MONTHLY يا YEARLY'**
  String get guardReason_billing_cycle_invalid;

  /// No description provided for @guardReason_due_day_invalid.
  ///
  /// In ar, this message translates to:
  /// **'يوم الاستحقاق لازم يكون من ١ لـ٣١'**
  String get guardReason_due_day_invalid;

  /// No description provided for @guardReason_is_active_invalid.
  ///
  /// In ar, this message translates to:
  /// **'التفعيل لازم يكون true أو false'**
  String get guardReason_is_active_invalid;

  /// No description provided for @guardReason_debt_name_invalid.
  ///
  /// In ar, this message translates to:
  /// **'اسم الدين لازم يكون من ٢ لـ١٢٠ حرف'**
  String get guardReason_debt_name_invalid;

  /// No description provided for @guardReason_minimum_invalid.
  ///
  /// In ar, this message translates to:
  /// **'الحد الأدنى الشهري لازم يكون رقم مش سالب'**
  String get guardReason_minimum_invalid;

  /// No description provided for @guardReason_interest_invalid.
  ///
  /// In ar, this message translates to:
  /// **'نسبة الفايدة لازم تكون من ٠ لـ١٠٠٠'**
  String get guardReason_interest_invalid;

  /// No description provided for @guardReason_balance_negative.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد المتبقي مينفعش يبقى بالسالب'**
  String get guardReason_balance_negative;

  /// No description provided for @guardReason_obligation_title_invalid.
  ///
  /// In ar, this message translates to:
  /// **'اسم الالتزام لازم يكون من ٢ لـ١٢٠ حرف'**
  String get guardReason_obligation_title_invalid;

  /// No description provided for @guardReason_obligation_kind_invalid.
  ///
  /// In ar, this message translates to:
  /// **'نوع الالتزام يا rent يا installment يا tuition يا utility يا other'**
  String get guardReason_obligation_kind_invalid;

  /// No description provided for @guardReason_recurrence_invalid.
  ///
  /// In ar, this message translates to:
  /// **'التكرار يا monthly يا quarterly يا yearly يا once'**
  String get guardReason_recurrence_invalid;

  /// No description provided for @guardReason_installments_invalid.
  ///
  /// In ar, this message translates to:
  /// **'عدد الأقساط لازم يكون رقم صحيح من ١ لـ٦٠٠'**
  String get guardReason_installments_invalid;

  /// No description provided for @guardReason_already_inactive.
  ///
  /// In ar, this message translates to:
  /// **'الالتزام ده اتلغى قبل كده'**
  String get guardReason_already_inactive;

  /// No description provided for @guardReason_device_name_invalid.
  ///
  /// In ar, this message translates to:
  /// **'اسم الجهاز لازم يكون من ٢ لـ١٢٠ حرف'**
  String get guardReason_device_name_invalid;

  /// No description provided for @guardReason_device_category_invalid.
  ///
  /// In ar, this message translates to:
  /// **'فئة الجهاز طويلة أوي (٦٠ حرف بالكتير)'**
  String get guardReason_device_category_invalid;

  /// No description provided for @guardReason_day_invalid.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ لازم يوم حقيقي بصيغة YYYY-MM-DD'**
  String get guardReason_day_invalid;

  /// No description provided for @guardReason_interval_invalid.
  ///
  /// In ar, this message translates to:
  /// **'الفاصل بين الصيانات لازم عدد أيام صحيح موجب'**
  String get guardReason_interval_invalid;

  /// No description provided for @guardReason_cost_invalid.
  ///
  /// In ar, this message translates to:
  /// **'التكلفة لازم رقم موجب في الحدود المنطقية'**
  String get guardReason_cost_invalid;

  /// No description provided for @guardReason_kind_invalid.
  ///
  /// In ar, this message translates to:
  /// **'النوع مش من الأنواع المعروفة'**
  String get guardReason_kind_invalid;

  /// No description provided for @guardReason_holder_invalid.
  ///
  /// In ar, this message translates to:
  /// **'اسم صاحب المستند لازم يكون من غير مسافات زيادة ولحد ٤٠ حرف'**
  String get guardReason_holder_invalid;

  /// No description provided for @guardReason_label_invalid.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستند لازم يكون من غير مسافات زيادة ولحد ٤٠ حرف'**
  String get guardReason_label_invalid;

  /// No description provided for @guardReason_label_required.
  ///
  /// In ar, this message translates to:
  /// **'مستند «other» محتاج اسم'**
  String get guardReason_label_required;

  /// No description provided for @guardReason_date_out_of_range.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الانتهاء مش معقول (بين ٢٠٠٠ و٢١٠٠)'**
  String get guardReason_date_out_of_range;

  /// No description provided for @guardReason_appt_title_invalid.
  ///
  /// In ar, this message translates to:
  /// **'اسم الميعاد لازم من ٢ لـ١٦٠ حرف'**
  String get guardReason_appt_title_invalid;

  /// No description provided for @guardReason_starts_at_invalid.
  ///
  /// In ar, this message translates to:
  /// **'وقت الميعاد مش مفهوم'**
  String get guardReason_starts_at_invalid;

  /// No description provided for @guardReason_appt_recurrence_invalid.
  ///
  /// In ar, this message translates to:
  /// **'التكرار لازم once أو hourly أو daily أو weekly أو monthly'**
  String get guardReason_appt_recurrence_invalid;

  /// No description provided for @guardReason_source_invalid.
  ///
  /// In ar, this message translates to:
  /// **'مصدر الميعاد مش معروف'**
  String get guardReason_source_invalid;

  /// No description provided for @guardReason_remind_invalid.
  ///
  /// In ar, this message translates to:
  /// **'التذكير قبلها لازم دقايق صحيحة من ٠ لـ١٠٠٨٠'**
  String get guardReason_remind_invalid;

  /// No description provided for @guardReason_place_too_long.
  ///
  /// In ar, this message translates to:
  /// **'اسم المكان طويل أوي (١٢٠ حرف بالكتير)'**
  String get guardReason_place_too_long;

  /// No description provided for @guardReason_status_invalid.
  ///
  /// In ar, this message translates to:
  /// **'الحالة لازم upcoming أو done أو cancelled'**
  String get guardReason_status_invalid;

  /// No description provided for @guardReason_user_not_found.
  ///
  /// In ar, this message translates to:
  /// **'حساب العميل مش موجود'**
  String get guardReason_user_not_found;

  /// No description provided for @guardReason_cycle_day_invalid.
  ///
  /// In ar, this message translates to:
  /// **'يوم بداية الدورة رقم صحيح من ١ لـ٣١'**
  String get guardReason_cycle_day_invalid;

  /// No description provided for @guardReason_currency_invalid.
  ///
  /// In ar, this message translates to:
  /// **'العملة كود ISO من ٣ حروف كابيتال (مثل EGP) — والتحدي عملته لحد ١٠ حروف'**
  String get guardReason_currency_invalid;

  /// No description provided for @guardReason_country_invalid.
  ///
  /// In ar, this message translates to:
  /// **'البلد كود ISO من حرفين كابيتال (مثل EG)'**
  String get guardReason_country_invalid;

  /// No description provided for @guardReason_balance_invalid.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد لازم يكون رقم غير سالب'**
  String get guardReason_balance_invalid;

  /// No description provided for @guardReason_sleep_time_invalid.
  ///
  /// In ar, this message translates to:
  /// **'المواعيد بصيغة HH:MM (٢٤ ساعة)'**
  String get guardReason_sleep_time_invalid;

  /// No description provided for @guardReason_sleep_bed_out_of_range.
  ///
  /// In ar, this message translates to:
  /// **'النوم من ٢٠:٠٠ لـ٠٣:٠٠ — شغل ليلي؟ اسأله وماتحفظش'**
  String get guardReason_sleep_bed_out_of_range;

  /// No description provided for @guardReason_sleep_wake_out_of_range.
  ///
  /// In ar, this message translates to:
  /// **'الصحيان من ٠٤:٠٠ لـ١٢:٠٠'**
  String get guardReason_sleep_wake_out_of_range;

  /// No description provided for @guardReason_setting_unknown.
  ///
  /// In ar, this message translates to:
  /// **'الإعداد ده يا pet_calls يا food_pattern'**
  String get guardReason_setting_unknown;

  /// No description provided for @guardReason_goal_title_invalid.
  ///
  /// In ar, this message translates to:
  /// **'عنوان الهدف من ٤ لـ٢٠٠ حرف'**
  String get guardReason_goal_title_invalid;

  /// No description provided for @guardReason_metric_too_long.
  ///
  /// In ar, this message translates to:
  /// **'وصف المقياس طويل أوي'**
  String get guardReason_metric_too_long;

  /// No description provided for @guardReason_target_invalid.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ المستهدف لازم رقم موجب منطقي'**
  String get guardReason_target_invalid;

  /// No description provided for @guardReason_deadline_invalid.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الهدف مش مفهوم'**
  String get guardReason_deadline_invalid;

  /// No description provided for @guardReason_unit_invalid.
  ///
  /// In ar, this message translates to:
  /// **'unit يا money يا count'**
  String get guardReason_unit_invalid;

  /// No description provided for @guardReason_goal_not_found.
  ///
  /// In ar, this message translates to:
  /// **'مفيش هدف بالاسم ده عند العميل'**
  String get guardReason_goal_not_found;

  /// No description provided for @guardReason_goal_amount_invalid.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ لازم رقم مش صفر وبحدود المنطق'**
  String get guardReason_goal_amount_invalid;

  /// No description provided for @guardReason_goal_not_amount.
  ///
  /// In ar, this message translates to:
  /// **'الهدف ده بيتعد بالمهام مش بالفلوس — تقدمه بيتحسب لوحده.'**
  String get guardReason_goal_not_amount;

  /// No description provided for @guardReason_challenge_already_active.
  ///
  /// In ar, this message translates to:
  /// **'عنده تحدي شغال بالفعل — شجّعه يكمّله أو اسأله لو عايز يقفله الأول (stop_savings_challenge).'**
  String get guardReason_challenge_already_active;

  /// No description provided for @guardReason_no_active_challenge.
  ///
  /// In ar, this message translates to:
  /// **'مفيش تحدي شغال أصلاً'**
  String get guardReason_no_active_challenge;

  /// No description provided for @guardReason_challenge_cap_invalid.
  ///
  /// In ar, this message translates to:
  /// **'السقف اليومي لازم رقم موجب منطقي'**
  String get guardReason_challenge_cap_invalid;

  /// No description provided for @guardReason_challenge_length_invalid.
  ///
  /// In ar, this message translates to:
  /// **'مدة التحدي من ٧ لـ٩٠ يوم'**
  String get guardReason_challenge_length_invalid;

  /// No description provided for @guardReason_challenge_date_invalid.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ بداية التحدي مش مفهوم'**
  String get guardReason_challenge_date_invalid;

  /// No description provided for @guardReason_dose_slot_invalid.
  ///
  /// In ar, this message translates to:
  /// **'ميعاد الجرعة مش تاريخ مفهوم'**
  String get guardReason_dose_slot_invalid;

  /// No description provided for @guardReason_snooze_minutes_invalid.
  ///
  /// In ar, this message translates to:
  /// **'التأجيل من ٥ لـ٢٤٠ دقيقة'**
  String get guardReason_snooze_minutes_invalid;

  /// No description provided for @guardReason_fallback.
  ///
  /// In ar, this message translates to:
  /// **'الكتابة اترفضت'**
  String get guardReason_fallback;

  /// Pantry add dialog: whose it is in the household.
  ///
  /// In ar, this message translates to:
  /// **'لمين؟'**
  String get pantryWhoseField;

  /// Pantry add dialog: the account owner's own entry.
  ///
  /// In ar, this message translates to:
  /// **'أنا'**
  String get pantryWhoseMe;

  /// Pantry edit dialog: the estimate in days.
  ///
  /// In ar, this message translates to:
  /// **'تقديرنا إنه يكفي حوالي {days} يوم'**
  String pantryRateEstimate(String days);

  /// Pantry edit dialog: correction tap, consumption is faster.
  ///
  /// In ar, this message translates to:
  /// **'بيخلص أسرع'**
  String get pantryRateFaster;

  /// Pantry edit dialog: correction tap, consumption is slower.
  ///
  /// In ar, this message translates to:
  /// **'بيخلص أبطأ'**
  String get pantryRateSlower;

  /// Pantry edit dialog: after a correction tap.
  ///
  /// In ar, this message translates to:
  /// **'سجّلنا تصحيحك'**
  String get pantryRateSaved;

  /// No description provided for @permSheetTitle.
  ///
  /// In ar, this message translates to:
  /// **'خلّي زاد يشتغل لبيتك من أول يوم'**
  String get permSheetTitle;

  /// No description provided for @permSheetBody.
  ///
  /// In ar, this message translates to:
  /// **'عشان زاد ينبّهك ويتابع بيتك من غير ما تفتح التطبيق، محتاج الإذون دي. كل واحد منها اختياري، وتقدر تغيّره من إعدادات الموبايل في أي وقت.'**
  String get permSheetBody;

  /// No description provided for @permNotificationsTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get permNotificationsTitle;

  /// No description provided for @permNotificationsWhy.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات الجرعات والمواعيد والفواتير وموجز الصبح.'**
  String get permNotificationsWhy;

  /// No description provided for @permBankTitle.
  ///
  /// In ar, this message translates to:
  /// **'قراءة إشعارات البنك'**
  String get permBankTitle;

  /// No description provided for @permBankWhy.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيقرا إشعارات البنك والدفع عشان يسجّل المشتريات عنك. قبل ما تفعّله هتشوف بالظبط إيه اللي بيتقرا ومين بيوصله.'**
  String get permBankWhy;

  /// No description provided for @permBatteryTitle.
  ///
  /// In ar, this message translates to:
  /// **'الشغل في الخلفية'**
  String get permBatteryTitle;

  /// No description provided for @permBatteryWhy.
  ///
  /// In ar, this message translates to:
  /// **'عشان قراءة الإشعارات والتذكيرات ماتتقفلش لما الموبايل يوفّر البطارية.'**
  String get permBatteryWhy;

  /// No description provided for @permLocationAlwaysTitle.
  ///
  /// In ar, this message translates to:
  /// **'الموقع طول الوقت'**
  String get permLocationAlwaysTitle;

  /// No description provided for @permLocationAlwaysWhy.
  ///
  /// In ar, this message translates to:
  /// **'عشان تنبيهات الشارع ومناطق الأولاد تشتغل والتطبيق مقفول.'**
  String get permLocationAlwaysWhy;

  /// No description provided for @permEnable.
  ///
  /// In ar, this message translates to:
  /// **'فعّل'**
  String get permEnable;

  /// No description provided for @permLater.
  ///
  /// In ar, this message translates to:
  /// **'مش دلوقتي'**
  String get permLater;

  /// No description provided for @permDone.
  ///
  /// In ar, this message translates to:
  /// **'تمام'**
  String get permDone;

  /// No description provided for @permPrivacy.
  ///
  /// In ar, this message translates to:
  /// **'بياناتك عندنا بتتعامل حسب سياسة الخصوصية المنشورة، وزاد مابيوعدش بأكتر منها.'**
  String get permPrivacy;

  /// No description provided for @permCardBody.
  ///
  /// In ar, this message translates to:
  /// **'فعّلها بضغطة عشان تنبيهات زاد توصلك.'**
  String get permCardBody;

  /// No description provided for @permCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{إذن ناقص} other{{count} إذون ناقصة}}'**
  String permCardTitle(int count);

  /// No description provided for @tripTitle.
  ///
  /// In ar, this message translates to:
  /// **'رحلتك في {country}'**
  String tripTitle(String country);

  /// No description provided for @tripSpent.
  ///
  /// In ar, this message translates to:
  /// **'صرفت تقريباً {amount} {currency} من أول الرحلة'**
  String tripSpent(String amount, String currency);

  /// No description provided for @tripLeft.
  ///
  /// In ar, this message translates to:
  /// **'فاضل {amount} {currency} من ميزانية الرحلة'**
  String tripLeft(String amount, String currency);

  /// No description provided for @tripOver.
  ///
  /// In ar, this message translates to:
  /// **'عدّيت ميزانية الرحلة بـ {amount} {currency}'**
  String tripOver(String amount, String currency);

  /// No description provided for @tripSetBudget.
  ///
  /// In ar, this message translates to:
  /// **'حدّد ميزانية الرحلة'**
  String get tripSetBudget;

  /// No description provided for @tripBudgetHint.
  ///
  /// In ar, this message translates to:
  /// **'الميزانية بـ{currency}'**
  String tripBudgetHint(String currency);

  /// No description provided for @tripBudgetSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get tripBudgetSave;

  /// No description provided for @notifReadsSwitchesTitle.
  ///
  /// In ar, this message translates to:
  /// **'قراءة الإشعارات'**
  String get notifReadsSwitchesTitle;

  /// No description provided for @notifReadsPrivacy.
  ///
  /// In ar, this message translates to:
  /// **'كل واحد مقفول لحد ما تفتحه بنفسك. وتقدر تقفله في أي وقت.'**
  String get notifReadsPrivacy;

  /// No description provided for @notifReadsAppointment.
  ///
  /// In ar, this message translates to:
  /// **'حجوزات الدكتور'**
  String get notifReadsAppointment;

  /// No description provided for @notifReadsTrip.
  ///
  /// In ar, this message translates to:
  /// **'الطيران'**
  String get notifReadsTrip;

  /// No description provided for @notifReadsDocument.
  ///
  /// In ar, this message translates to:
  /// **'أبشر والخدمات'**
  String get notifReadsDocument;

  /// No description provided for @notifReadsExplain.
  ///
  /// In ar, this message translates to:
  /// **'بنقرا الإشعار ونطلّع التاريخ والمكان بس، والنص بيتمسح.'**
  String get notifReadsExplain;

  /// No description provided for @notifReadsSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرناش نحفظ التغيير، جرّب تاني'**
  String get notifReadsSaveFailed;

  /// No description provided for @notifReadsTodayTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد قرا إيه النهارده'**
  String get notifReadsTodayTitle;

  /// No description provided for @notifReadsEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش حاجة اتقرت النهارده'**
  String get notifReadsEmptyTitle;

  /// No description provided for @notifReadsEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'أول ما يوصلك إشعار من نوع مفتوح، هتلاقي هنا التاريخ والمكان اللي طلّعناهم منه.'**
  String get notifReadsEmptyBody;

  /// No description provided for @notifReadsLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرناش نحمّل، اضغط للمحاولة تاني'**
  String get notifReadsLoadFailed;

  /// No description provided for @notifReadsDate.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ'**
  String get notifReadsDate;

  /// No description provided for @notifReadsTime.
  ///
  /// In ar, this message translates to:
  /// **'الوقت'**
  String get notifReadsTime;

  /// No description provided for @notifReadsPlace.
  ///
  /// In ar, this message translates to:
  /// **'المكان'**
  String get notifReadsPlace;

  /// No description provided for @stuckNotificationRecord.
  ///
  /// In ar, this message translates to:
  /// **'سجّله'**
  String get stuckNotificationRecord;

  /// No description provided for @wsLowStock.
  ///
  /// In ar, this message translates to:
  /// **'قربت تخلص'**
  String get wsLowStock;

  /// No description provided for @wsOutOfStock.
  ///
  /// In ar, this message translates to:
  /// **'خلص'**
  String get wsOutOfStock;

  /// World status card.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{1 حاجة قربت صلاحيتها الأسبوع ده} =2{2 حاجتين قربت صلاحيتهم الأسبوع ده} few{{count} حاجات قربت صلاحيتها الأسبوع ده} other{{count} حاجة قربت صلاحيتها الأسبوع ده}}'**
  String wsExpiring7d(int count);

  /// World status card.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{حاجة هتخلص خلال ٤٨ ساعة} =2{حاجتين هيخلصوا خلال ٤٨ ساعة} few{{count} حاجات هتخلص خلال ٤٨ ساعة} other{{count} حاجة هتخلص خلال ٤٨ ساعة}}'**
  String wsRunsOut48h(int count);

  /// World status card.
  ///
  /// In ar, this message translates to:
  /// **'باقي {days, plural, =0{أقل من يوم} =1{يوم} =2{يومين} few{{days} أيام} other{{days} يوم}}'**
  String wsDaysLeft(int days);

  /// No description provided for @wsMedicines.
  ///
  /// In ar, this message translates to:
  /// **'أدوية فعّالة'**
  String get wsMedicines;

  /// World status card.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{جرعة فاتت آخر ٧ أيام} =2{جرعتين فاتوا آخر ٧ أيام} few{{count} جرعات فاتت آخر ٧ أيام} other{{count} جرعة فاتت آخر ٧ أيام}}'**
  String wsMissed7d(int count);

  /// World status strip.
  ///
  /// In ar, this message translates to:
  /// **'الجاي: {title}'**
  String wsNextAppointment(String title);

  /// World status card.
  ///
  /// In ar, this message translates to:
  /// **'الجرعة الجاية: {name}'**
  String wsNextDose(String name);

  /// No description provided for @wsAvailable.
  ///
  /// In ar, this message translates to:
  /// **'المتاح'**
  String get wsAvailable;

  /// World status card.
  ///
  /// In ar, this message translates to:
  /// **'{amount} في اليوم'**
  String wsPerDay(String amount);

  /// World status card.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{دين مفتوح} =2{دينين مفتوحين} few{{count} ديون مفتوحة} other{{count} دين مفتوح}}'**
  String wsDebtsRow(int count);

  /// World status card.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{اشتراك} =2{اشتراكين} few{{count} اشتراكات} other{{count} اشتراك}}'**
  String wsSubsRow(int count);

  /// Button on the family card under a member with a missed dose: opens the pharmacy.
  ///
  /// In ar, this message translates to:
  /// **'شوف الجرعة في الصيدلية'**
  String get wsMissedAction;

  /// No description provided for @wsFamilyMembers.
  ///
  /// In ar, this message translates to:
  /// **'أفراد العائلة'**
  String get wsFamilyMembers;

  /// World status card.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{جرعة فاتت} =2{جرعتين فاتوا} few{{count} جرعات فاتت} other{{count} جرعة فاتت}}'**
  String wsMemberMissed(int count);

  /// World status card.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{مفيش مهام مفتوحة} =1{مهمة مفتوحة} =2{مهمتين مفتوحتين} few{{count} مهام مفتوحة} other{{count} مهمة مفتوحة}}'**
  String wsMemberTasks(int count);

  /// No description provided for @wsOnlineNow.
  ///
  /// In ar, this message translates to:
  /// **'متصل دلوقتي'**
  String get wsOnlineNow;

  /// No description provided for @wsLastSeenNever.
  ///
  /// In ar, this message translates to:
  /// **'لسه ماظهرش'**
  String get wsLastSeenNever;

  /// World status card.
  ///
  /// In ar, this message translates to:
  /// **'آخر ظهور {when}'**
  String wsLastSeen(String when);

  /// World status card.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{من دقيقة} =2{من دقيقتين} few{من {count} دقايق} other{من {count} دقيقة}}'**
  String wsAgoMinutes(int count);

  /// World status card.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{من ساعة} =2{من ساعتين} few{من {count} ساعات} other{من {count} ساعة}}'**
  String wsAgoHours(int count);

  /// World status card.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{من يوم} =2{من يومين} few{من {count} أيام} other{من {count} يوم}}'**
  String wsAgoDays(int count);

  /// No description provided for @wsRoleAdmin.
  ///
  /// In ar, this message translates to:
  /// **'مدير'**
  String get wsRoleAdmin;

  /// No description provided for @wsRoleChild.
  ///
  /// In ar, this message translates to:
  /// **'ابن/ابنة'**
  String get wsRoleChild;

  /// No description provided for @wsRoleMember.
  ///
  /// In ar, this message translates to:
  /// **'عضو'**
  String get wsRoleMember;

  /// No description provided for @wsNumSpent30d.
  ///
  /// In ar, this message translates to:
  /// **'مصروفه آخر ٣٠ يوم'**
  String get wsNumSpent30d;

  /// No description provided for @wsNumAppts7d.
  ///
  /// In ar, this message translates to:
  /// **'مواعيد الأسبوع'**
  String get wsNumAppts7d;

  /// No description provided for @wsNumGoals.
  ///
  /// In ar, this message translates to:
  /// **'أهداف شغالة'**
  String get wsNumGoals;

  /// No description provided for @wsNumInventory.
  ///
  /// In ar, this message translates to:
  /// **'أصناف في المخزون'**
  String get wsNumInventory;

  /// No description provided for @wsMemberDetails.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل من زاد'**
  String get wsMemberDetails;

  /// No description provided for @storeTitle.
  ///
  /// In ar, this message translates to:
  /// **'متجري'**
  String get storeTitle;

  /// No description provided for @storeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اختار قسم واتفرج على منتجاته في متجرك على أمازون'**
  String get storeSubtitle;

  /// No description provided for @storeDisclosure.
  ///
  /// In ar, this message translates to:
  /// **'روابط تابعة: زاد ممكن ياخد عمولة صغيرة من مشترياتك من غير ما تدفع أكتر'**
  String get storeDisclosure;

  /// No description provided for @storeOpenError.
  ///
  /// In ar, this message translates to:
  /// **'مقدرناش نفتح المتجر دلوقتي، جرّب بعد شوية'**
  String get storeOpenError;

  /// No description provided for @storeChipClothes.
  ///
  /// In ar, this message translates to:
  /// **'ملابس'**
  String get storeChipClothes;

  /// No description provided for @storeChipHome.
  ///
  /// In ar, this message translates to:
  /// **'أدوات بيت'**
  String get storeChipHome;

  /// No description provided for @storeChipKitchen.
  ///
  /// In ar, this message translates to:
  /// **'مطبخ'**
  String get storeChipKitchen;

  /// No description provided for @storeChipElectronics.
  ///
  /// In ar, this message translates to:
  /// **'إلكترونيات'**
  String get storeChipElectronics;

  /// No description provided for @storeChipBeauty.
  ///
  /// In ar, this message translates to:
  /// **'عناية وجمال'**
  String get storeChipBeauty;

  /// No description provided for @storeChipKids.
  ///
  /// In ar, this message translates to:
  /// **'أطفال'**
  String get storeChipKids;

  /// No description provided for @storeChipGrocery.
  ///
  /// In ar, this message translates to:
  /// **'بقالة'**
  String get storeChipGrocery;

  /// No description provided for @storeChipLabel.
  ///
  /// In ar, this message translates to:
  /// **'تسوق {category} من متجرك'**
  String storeChipLabel(String category);

  /// No description provided for @kidsPlayWithZado.
  ///
  /// In ar, this message translates to:
  /// **'العب مع زادو'**
  String get kidsPlayWithZado;

  /// No description provided for @kidsChoreDone.
  ///
  /// In ar, this message translates to:
  /// **'خلّصتها'**
  String get kidsChoreDone;

  /// No description provided for @kidsSchoolToday.
  ///
  /// In ar, this message translates to:
  /// **'جدول المدرسة النهارده'**
  String get kidsSchoolToday;

  /// No description provided for @familyChatAttachTooBig.
  ///
  /// In ar, this message translates to:
  /// **'الملف أكبر من ١٠ ميجا'**
  String get familyChatAttachTooBig;

  /// No description provided for @familyChatAttachFailed.
  ///
  /// In ar, this message translates to:
  /// **'المرفق ماتبعتش — اتأكد من النت وجرب تاني.'**
  String get familyChatAttachFailed;

  /// No description provided for @familyChatPhoto.
  ///
  /// In ar, this message translates to:
  /// **'صورة'**
  String get familyChatPhoto;

  /// No description provided for @familyChatFile.
  ///
  /// In ar, this message translates to:
  /// **'ملف'**
  String get familyChatFile;

  /// Family chat typing indicator.
  ///
  /// In ar, this message translates to:
  /// **'{name} بيكتب…'**
  String familyChatTypingOne(String name);

  /// Family chat typing indicator.
  ///
  /// In ar, this message translates to:
  /// **'{count} بيكتبوا…'**
  String familyChatTypingMany(int count);

  /// No description provided for @familyChatTickSent.
  ///
  /// In ar, this message translates to:
  /// **'اتبعتت'**
  String get familyChatTickSent;

  /// No description provided for @familyChatTickDelivered.
  ///
  /// In ar, this message translates to:
  /// **'وصلت'**
  String get familyChatTickDelivered;

  /// No description provided for @familyChatTickRead.
  ///
  /// In ar, this message translates to:
  /// **'اتقرت'**
  String get familyChatTickRead;

  /// No description provided for @familyChatReceiptsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفاصيل الرسالة'**
  String get familyChatReceiptsTitle;

  /// No description provided for @familyChatReceiptRead.
  ///
  /// In ar, this message translates to:
  /// **'قرأها'**
  String get familyChatReceiptRead;

  /// No description provided for @familyChatReceiptDelivered.
  ///
  /// In ar, this message translates to:
  /// **'وصلت لـ'**
  String get familyChatReceiptDelivered;

  /// No description provided for @familyChatReceiptNobody.
  ///
  /// In ar, this message translates to:
  /// **'لسه محدش استلمها'**
  String get familyChatReceiptNobody;

  /// No description provided for @familyChatImageFailed.
  ///
  /// In ar, this message translates to:
  /// **'الصورة ماتحمّلتش'**
  String get familyChatImageFailed;

  /// No description provided for @familyChatOpenFile.
  ///
  /// In ar, this message translates to:
  /// **'فتح الملف'**
  String get familyChatOpenFile;

  /// No description provided for @schoolTimetableTitle.
  ///
  /// In ar, this message translates to:
  /// **'جدول المدرسة'**
  String get schoolTimetableTitle;

  /// No description provided for @schoolTimetableEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش حصص'**
  String get schoolTimetableEmpty;

  /// No description provided for @schoolTimetableAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة حصة'**
  String get schoolTimetableAdd;

  /// No description provided for @schoolSubjectLabel.
  ///
  /// In ar, this message translates to:
  /// **'المادة'**
  String get schoolSubjectLabel;

  /// No description provided for @schoolRoomLabel.
  ///
  /// In ar, this message translates to:
  /// **'الفصل (اختياري)'**
  String get schoolRoomLabel;

  /// No description provided for @schoolSlotFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماحفظتش الحصة، جرّب تاني'**
  String get schoolSlotFailed;

  /// No description provided for @schoolDayLabel.
  ///
  /// In ar, this message translates to:
  /// **'اليوم'**
  String get schoolDayLabel;

  /// Home bar of social picks.
  ///
  /// In ar, this message translates to:
  /// **'ترشيحات زاد'**
  String get picksBarTitle;

  /// No description provided for @sheinBarTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسوق من SHEIN'**
  String get sheinBarTitle;

  /// No description provided for @sheinBarSub.
  ///
  /// In ar, this message translates to:
  /// **'الرائج الآن وما يحتاجه بيتك'**
  String get sheinBarSub;

  /// No description provided for @sheinBarTrending.
  ///
  /// In ar, this message translates to:
  /// **'رائج'**
  String get sheinBarTrending;

  /// No description provided for @sheinBarNeeded.
  ///
  /// In ar, this message translates to:
  /// **'تحتاجه'**
  String get sheinBarNeeded;

  /// No description provided for @sheinBarOpen.
  ///
  /// In ar, this message translates to:
  /// **'عرض المنتج'**
  String get sheinBarOpen;

  /// Home: the family strip title.
  ///
  /// In ar, this message translates to:
  /// **'العيلة دلوقتي'**
  String get homeFamilyStripTitle;

  /// Home: critical shortages card title.
  ///
  /// In ar, this message translates to:
  /// **'نواقص ضرورية'**
  String get homeCriticalTitle;

  /// Home: how many pantry items are out or expired.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{حاجة خلصت أو باظت في المخزن} =2{حاجتين خلصوا أو باظوا في المخزن} few{{count} حاجات خلصت أو باظت في المخزن} other{{count} حاجة خلصت أو باظت في المخزن}}'**
  String homeCriticalPantry(int count);

  /// Home: how many medicines are out, running out or expired.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{دوا خلص أو على وشك الخلاص أو منتهي} =2{دوائين خلصوا أو على وشك الخلاص أو منتهيين} few{{count} أدوية خلصت أو على وشك الخلاص أو منتهية} other{{count} دوا خلص أو على وشك الخلاص أو منتهي}}'**
  String homeCriticalMeds(int count);

  /// Zado breaking the fourth wall: RepeatedPetTap, variant 1.
  ///
  /// In ar, this message translates to:
  /// **'كفاية دغدغة، أنا شخصية في تطبيق مش لعبة ضغط.'**
  String get fourthWallRepeatedPetTap1;

  /// Zado breaking the fourth wall: RepeatedPetTap, variant 2.
  ///
  /// In ar, this message translates to:
  /// **'لو فضلت تضغط كده هتلاقي الجزرة زعلانة.'**
  String get fourthWallRepeatedPetTap2;

  /// Zado breaking the fourth wall: RepeatedPetTap, variant 3.
  ///
  /// In ar, this message translates to:
  /// **'أنا حاسس بيك من ورا الشاشة.'**
  String get fourthWallRepeatedPetTap3;

  /// Zado breaking the fourth wall: LongIdle, variant 1.
  ///
  /// In ar, this message translates to:
  /// **'ساكت من بدري، محتاج حاجة؟'**
  String get fourthWallLongIdle1;

  /// Zado breaking the fourth wall: LongIdle, variant 2.
  ///
  /// In ar, this message translates to:
  /// **'أنا هنا، في الشاشة اللي قدامك.'**
  String get fourthWallLongIdle2;

  /// Zado breaking the fourth wall: LongIdle, variant 3.
  ///
  /// In ar, this message translates to:
  /// **'لو مش عارف تبدأ منين، اضغط على المايك وقول أي حاجة.'**
  String get fourthWallLongIdle3;

  /// Zado breaking the fourth wall: PointAtAction, variant 1.
  ///
  /// In ar, this message translates to:
  /// **'الزرار اللي بتدور عليه هنا.'**
  String get fourthWallPointAtAction1;

  /// Zado breaking the fourth wall: PointAtAction, variant 2.
  ///
  /// In ar, this message translates to:
  /// **'ده المكان الصح.'**
  String get fourthWallPointAtAction2;

  /// Zado breaking the fourth wall: PointAtAction, variant 3.
  ///
  /// In ar, this message translates to:
  /// **'اضغط هنا وأنا أكمّل معاك.'**
  String get fourthWallPointAtAction3;

  /// Zado breaking the fourth wall: ReturnAfterAbsence, variant 1.
  ///
  /// In ar, this message translates to:
  /// **'وحشتني، كنت فين؟'**
  String get fourthWallReturnAfterAbsence1;

  /// Zado breaking the fourth wall: ReturnAfterAbsence, variant 2.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً من تاني، البيت مستنيك.'**
  String get fourthWallReturnAfterAbsence2;

  /// Zado breaking the fourth wall: ReturnAfterAbsence, variant 3.
  ///
  /// In ar, this message translates to:
  /// **'رجعت، وأنا لسه هنا.'**
  String get fourthWallReturnAfterAbsence3;

  /// Zado breaking the fourth wall: AwayHours, variant 1.
  ///
  /// In ar, this message translates to:
  /// **'غبت {hours} ساعة، ومش إنك وحشتني ولا حاجة.'**
  String fourthWallAwayHours1(int hours);

  /// Zado breaking the fourth wall: AwayHours, variant 2.
  ///
  /// In ar, this message translates to:
  /// **'رجعت! {hours} ساعة وأنا باصص على الباب.'**
  String fourthWallAwayHours2(int hours);

  /// Zado breaking the fourth wall: AwayHours, variant 3.
  ///
  /// In ar, this message translates to:
  /// **'{hours} ساعة؟ كنت بعدّ البلاط.'**
  String fourthWallAwayHours3(int hours);

  /// Zado breaking the fourth wall: AwayDay, variant 1.
  ///
  /// In ar, this message translates to:
  /// **'بقالك يوم كامل مش هنا، فكرتك نسيتني.'**
  String get fourthWallAwayDay1;

  /// Zado breaking the fourth wall: AwayDay, variant 2.
  ///
  /// In ar, this message translates to:
  /// **'يوم بحاله؟ كنت قاعد أعدّ البلاط.'**
  String get fourthWallAwayDay2;

  /// Zado breaking the fourth wall: AwayDay, variant 3.
  ///
  /// In ar, this message translates to:
  /// **'يوم كامل من غيرك، البيت كان هادي أوي.'**
  String get fourthWallAwayDay3;

  /// Zado breaking the fourth wall: SmallHours, variant 1.
  ///
  /// In ar, this message translates to:
  /// **'الساعة {hour} بالليل! بتعمل إيه صاحي؟'**
  String fourthWallSmallHours1(int hour);

  /// Zado breaking the fourth wall: SmallHours, variant 2.
  ///
  /// In ar, this message translates to:
  /// **'إحنا الاتنين صاحيين الساعة {hour}، سرّنا.'**
  String fourthWallSmallHours2(int hour);

  /// Zado breaking the fourth wall: SmallHours, variant 3.
  ///
  /// In ar, this message translates to:
  /// **'الساعة {hour} والدنيا ساكتة، محتاج حاجة؟'**
  String fourthWallSmallHours3(int hour);

  /// Zado breaking the fourth wall: Dawn, variant 1.
  ///
  /// In ar, this message translates to:
  /// **'صاحي بدري، ولا لسه مانمتش؟'**
  String get fourthWallDawn1;

  /// Zado breaking the fourth wall: Dawn, variant 2.
  ///
  /// In ar, this message translates to:
  /// **'الفجر لسه طالع وإنت هنا؟ برافو.'**
  String get fourthWallDawn2;

  /// Zado breaking the fourth wall: Dawn, variant 3.
  ///
  /// In ar, this message translates to:
  /// **'صباح بدري، أنا جاهز لو إنت جاهز.'**
  String get fourthWallDawn3;

  /// Zado breaking the fourth wall: Peek, variant 1.
  ///
  /// In ar, this message translates to:
  /// **'بخ! كنت مستخبي ورا حافة الشاشة.'**
  String get fourthWallPeek1;

  /// Zado breaking the fourth wall: Peek, variant 2.
  ///
  /// In ar, this message translates to:
  /// **'دورت عليا؟ أنا هنا أهو.'**
  String get fourthWallPeek2;

  /// Zado breaking the fourth wall: Peek, variant 3.
  ///
  /// In ar, this message translates to:
  /// **'طلعت من ورا الشاشة، لقيتك لسه قاعد.'**
  String get fourthWallPeek3;

  /// Zado breaking the fourth wall: PetMoved, variant 1.
  ///
  /// In ar, this message translates to:
  /// **'هنا؟ ماشي، المنظر من هنا أحلى.'**
  String get fourthWallPetMoved1;

  /// Zado breaking the fourth wall: PetMoved, variant 2.
  ///
  /// In ar, this message translates to:
  /// **'بتنقلني؟ طيب قولّي الأول.'**
  String get fourthWallPetMoved2;

  /// Zado breaking the fourth wall: PetMoved, variant 3.
  ///
  /// In ar, this message translates to:
  /// **'تمام، هقعد هنا وأتفرج عليك.'**
  String get fourthWallPetMoved3;

  /// Zado breaking the fourth wall: SpendLogged, variant 1.
  ///
  /// In ar, this message translates to:
  /// **'شفتك وإنت بتسجل، كده الحساب مظبوط.'**
  String get fourthWallSpendLogged1;

  /// Zado breaking the fourth wall: SpendLogged, variant 2.
  ///
  /// In ar, this message translates to:
  /// **'اتسجلت قدامي، برافو عليك.'**
  String get fourthWallSpendLogged2;

  /// Zado breaking the fourth wall: SpendLogged, variant 3.
  ///
  /// In ar, this message translates to:
  /// **'كل ما تسجل بفهم بيتك أكتر.'**
  String get fourthWallSpendLogged3;

  /// Zado breaking the fourth wall: GameInvite, variant 1.
  ///
  /// In ar, this message translates to:
  /// **'تيجي نلعب دور سوا؟ دوس هنا.'**
  String get fourthWallGameInvite1;

  /// Zado breaking the fourth wall: GameInvite, variant 2.
  ///
  /// In ar, this message translates to:
  /// **'أنا فاضي ومستنيك في لعبة، دوس هنا.'**
  String get fourthWallGameInvite2;

  /// Zado breaking the fourth wall: GameInvite, variant 3.
  ///
  /// In ar, this message translates to:
  /// **'عندي لعبة حلوة، تلعب معايا؟ دوس هنا.'**
  String get fourthWallGameInvite3;

  /// Zado breaking the fourth wall: Paywall, variant 1.
  ///
  /// In ar, this message translates to:
  /// **'أنا شايفك بتبص على الأسعار، خد وقتك.'**
  String fourthWallPaywall1(String name);

  /// Zado breaking the fourth wall: Paywall, variant 2.
  ///
  /// In ar, this message translates to:
  /// **'مش هضغط عليك، بس {name} هيفرح أوي.'**
  String fourthWallPaywall2(String name);

  /// Zado breaking the fourth wall: Paywall, variant 3.
  ///
  /// In ar, this message translates to:
  /// **'متقلقش، أنا معاك في الحالتين.'**
  String fourthWallPaywall3(String name);

  /// Game name.
  ///
  /// In ar, this message translates to:
  /// **'مغامرة زادو'**
  String get gameNameQuest;

  /// Game card text.
  ///
  /// In ar, this message translates to:
  /// **'اجري وانط فوق الفجوات والشوك، وادوس على الأعداء وخد البذور'**
  String get gameBlurbQuest;

  /// Quest game: title.
  ///
  /// In ar, this message translates to:
  /// **'مغامرة {name}'**
  String questTitle(String name);

  /// Quest game: before the first touch.
  ///
  /// In ar, this message translates to:
  /// **'المس الشاشة عشان {name} ينط، وكمّل لمس عشان ينط أعلى'**
  String questHint(String name);

  /// Quest game: end card title.
  ///
  /// In ar, this message translates to:
  /// **'{name} خلّص قلوبه'**
  String questOver(String name);

  /// Quest game: banner at the start of a level.
  ///
  /// In ar, this message translates to:
  /// **'المرحلة {level}'**
  String questLevel(int level);

  /// Quest game: lives for TalkBack.
  ///
  /// In ar, this message translates to:
  /// **'قلوب {count}'**
  String questLivesSemantics(int count);

  /// Quest game: hold button that slows Zado.
  ///
  /// In ar, this message translates to:
  /// **'أبطأ'**
  String get questMoveLeft;

  /// Quest game: hold button that speeds Zado.
  ///
  /// In ar, this message translates to:
  /// **'أسرع'**
  String get questMoveRight;

  /// Pet: opens the catch game.
  ///
  /// In ar, this message translates to:
  /// **'العب معاه'**
  String get petPlayButton;

  /// Pet bubble after the catch game.
  ///
  /// In ar, this message translates to:
  /// **'لعبنا وجبت {score}!'**
  String petPlayedLine(int score);

  /// Catch game: title.
  ///
  /// In ar, this message translates to:
  /// **'العب مع {name}'**
  String ballGameTitle(String name);

  /// Catch game: hint line.
  ///
  /// In ar, this message translates to:
  /// **'اصطاد الكورة قبل ما تهرب!'**
  String get ballGameHint;

  /// Catch game: seconds left.
  ///
  /// In ar, this message translates to:
  /// **'{n} ثانية'**
  String ballGameClock(int n);

  /// Catch game: score 0.
  ///
  /// In ar, this message translates to:
  /// **'{name} مستني تلعب معاه تاني'**
  String ballVerdict0(String name);

  /// Catch game: low score.
  ///
  /// In ar, this message translates to:
  /// **'حلو! {name} اتبسط'**
  String ballVerdict1(String name);

  /// Catch game: mid score.
  ///
  /// In ar, this message translates to:
  /// **'برافو! {name} طاير من الفرحة'**
  String ballVerdict2(String name);

  /// Catch game: high score.
  ///
  /// In ar, this message translates to:
  /// **'أسطورة! {name} طار من الفرحة'**
  String ballVerdict3(String name);

  /// Savings scene: funds loading.
  ///
  /// In ar, this message translates to:
  /// **'بجمّع صناديقك لحظة…'**
  String get savingsSceneWaiting;

  /// Savings scene: no funds yet.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش صندوق. افتح أول صندوق وأنا أعدّ معاك.'**
  String get savingsSceneEmpty;

  /// Savings scene: funds complete so far.
  ///
  /// In ar, this message translates to:
  /// **'خلّصنا {done} من {total} صناديق، كمّل.'**
  String savingsSceneProgress(int done, int total);

  /// Savings scene: every fund reached its target.
  ///
  /// In ar, this message translates to:
  /// **'كل صناديقك اكتملت. برافو عليكم!'**
  String get savingsSceneAllDone;

  /// AI scene: the report is being written.
  ///
  /// In ar, this message translates to:
  /// **'بحلّل حركاتك وبكتبلك التقرير، لحظة…'**
  String get aiSceneWaiting;

  /// AI scene: too few expenses to analyse.
  ///
  /// In ar, this message translates to:
  /// **'سجّلت {count} من 3 مصاريف. كمّل وأنا أحلّلهم معاك.'**
  String aiSceneEmpty(int count);

  /// AI scene: the report is in.
  ///
  /// In ar, this message translates to:
  /// **'التقرير جاهز. ده أهم اللي لقيته.'**
  String get aiSceneResult;

  /// Nearby scene: locating / searching.
  ///
  /// In ar, this message translates to:
  /// **'بدوّر على اللي جنبك لحظة…'**
  String get nearbySceneWaiting;

  /// Nearby scene: nothing near, or no location yet or no permission.
  ///
  /// In ar, this message translates to:
  /// **'مفيش حاجة قريبة منك دلوقتي. حدّد مكانك وأنا أدوّر.'**
  String get nearbySceneEmpty;

  /// Nearby scene: shops found within the radius.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{لقيت محل واحد جنبك.} =2{لقيت محلين جنبك.} few{لقيت {count} محلات جنبك.} other{لقيت {count} محل جنبك.}}'**
  String nearbySceneResult(int count);

  /// Scan scene: the AI is reading the receipt.
  ///
  /// In ar, this message translates to:
  /// **'بقرا الفاتورة لحظة…'**
  String get scanSceneWaiting;

  /// Scan scene: nothing could be read.
  ///
  /// In ar, this message translates to:
  /// **'الورقة مش واضحة عندي. صوّرها تاني وأنا معاك.'**
  String get scanSceneEmpty;

  /// Scan scene: the receipt was read, check it before saving.
  ///
  /// In ar, this message translates to:
  /// **'قريتها. راجع المبلغ والفئة وأنا معاك.'**
  String get scanSceneResult;

  /// Support scene: no messages yet.
  ///
  /// In ar, this message translates to:
  /// **'اسألني عن أي حاجة في زاد وأنا معاك.'**
  String get supportSceneWaiting;

  /// Support scene: the chat is going.
  ///
  /// In ar, this message translates to:
  /// **'كمّل معايا. ولو ماوصلناش لحل، كلّم فريق الدعم.'**
  String get supportSceneChatting;

  /// Support scene: a support ticket was sent.
  ///
  /// In ar, this message translates to:
  /// **'رسالتك وصلت لفريق الدعم. هيردوا عليك على إيميلك.'**
  String get supportSceneTicketSent;

  /// Market scene: nothing picked yet.
  ///
  /// In ar, this message translates to:
  /// **'اختار بلدك وأنا أظبط اللهجة والعملة.'**
  String get marketScenePicking;

  /// Market scene: a country is picked.
  ///
  /// In ar, this message translates to:
  /// **'تمام. دوس متابعة وكمّل معايا.'**
  String get marketScenePicked;

  /// Bank scene: notification access is not granted.
  ///
  /// In ar, this message translates to:
  /// **'اسمح لي أقرا إشعارات البنك وأنا أسجّل مصروفك.'**
  String get bankSceneNotGranted;

  /// Bank scene: granted, but nothing was ever captured.
  ///
  /// In ar, this message translates to:
  /// **'مفعّل • في انتظار أول إشعار.'**
  String get bankSceneSilent;

  /// Bank scene: the listener stopped receiving.
  ///
  /// In ar, this message translates to:
  /// **'قراءة رسايل البنك محتاجة تشغيل. اقفل الإذن وافتحه تاني.'**
  String get bankSceneStalled;

  /// Bank scene: the channel works.
  ///
  /// In ar, this message translates to:
  /// **'رسايل البنك واصلة وأنا بسجّل معاك.'**
  String get bankSceneFlowing;

  /// Bank scene: the access guide, steps to follow.
  ///
  /// In ar, this message translates to:
  /// **'خطوة خطوة وأنا معاك. الإذن بيتفعّل مرة واحدة بس.'**
  String get bankSceneGuideStep;

  /// Budget suggestion scene: a new figure is offered.
  ///
  /// In ar, this message translates to:
  /// **'حسبتلك ميزانية أقرب لمصروفك الفعلي. تحب تطبّقها؟'**
  String get budgetSuggestionSceneIdle;

  /// Budget suggestion scene: the figure was applied.
  ///
  /// In ar, this message translates to:
  /// **'اتطبّقت. الميزانية اتحدّثت.'**
  String get budgetSuggestionSceneApplied;

  /// Budget suggestion scene: the figure was dismissed.
  ///
  /// In ar, this message translates to:
  /// **'تمام، سيبناها زي ما هي.'**
  String get budgetSuggestionSceneDismissed;

  /// Affiliate suggestion scene: waiting for the customer's consent.
  ///
  /// In ar, this message translates to:
  /// **'أقدر أقترح عليك بدايل للحاجات اللي خلصت. القرار ليك.'**
  String get affiliateSuggestionSceneConsent;

  /// Affiliate suggestion scene: suggestions are shown.
  ///
  /// In ar, this message translates to:
  /// **'دي بدايل للي خلّصته. اختار اللي يناسبك.'**
  String get affiliateSuggestionSceneBrowsing;

  /// No description provided for @chefSceneToss.
  ///
  /// In ar, this message translates to:
  /// **'هوب! قلبتها في الهوا'**
  String get chefSceneToss;

  /// No description provided for @chefSceneTaste.
  ///
  /// In ar, this message translates to:
  /// **'ممم… محتاجة رشة ملح'**
  String get chefSceneTaste;

  /// No description provided for @chefScenePot.
  ///
  /// In ar, this message translates to:
  /// **'الحلة بتغلي… والريحة تجنن'**
  String get chefScenePot;

  /// No description provided for @chefSceneZadoLabel.
  ///
  /// In ar, this message translates to:
  /// **'زادو الشيف'**
  String get chefSceneZadoLabel;

  /// No description provided for @chefScenePotLabel.
  ///
  /// In ar, this message translates to:
  /// **'حلة الشيف'**
  String get chefScenePotLabel;

  /// No description provided for @chefCookStart.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ الطبخ مع زاد'**
  String get chefCookStart;

  /// No description provided for @chefCookNext.
  ///
  /// In ar, this message translates to:
  /// **'التالي'**
  String get chefCookNext;

  /// No description provided for @chefCookBack.
  ///
  /// In ar, this message translates to:
  /// **'السابق'**
  String get chefCookBack;

  /// No description provided for @chefCookFinish.
  ///
  /// In ar, this message translates to:
  /// **'خلصنا الطبخ'**
  String get chefCookFinish;

  /// No description provided for @chefCookExit.
  ///
  /// In ar, this message translates to:
  /// **'خروج من الطبخ'**
  String get chefCookExit;

  /// No description provided for @chefCookIngredients.
  ///
  /// In ar, this message translates to:
  /// **'جهّز المقادير'**
  String get chefCookIngredients;

  /// No description provided for @chefCookTimerStart.
  ///
  /// In ar, this message translates to:
  /// **'شغّل المؤقت'**
  String get chefCookTimerStart;

  /// No description provided for @chefCookTimerStop.
  ///
  /// In ar, this message translates to:
  /// **'وقّف المؤقت'**
  String get chefCookTimerStop;

  /// No description provided for @chefCookTimerDone.
  ///
  /// In ar, this message translates to:
  /// **'الوقت خلص'**
  String get chefCookTimerDone;

  /// No description provided for @chefCookTimerLeft.
  ///
  /// In ar, this message translates to:
  /// **'فاضل {time}'**
  String chefCookTimerLeft(String time);

  /// No description provided for @chefCookPotLabel.
  ///
  /// In ar, this message translates to:
  /// **'القدر: نزل {n} من {total} من المقادير'**
  String chefCookPotLabel(int n, int total);

  /// No description provided for @chefCookStarsLabel.
  ///
  /// In ar, this message translates to:
  /// **'٣ نجوم للطباخ الشاطر'**
  String get chefCookStarsLabel;

  /// No description provided for @chefCookStepOf.
  ///
  /// In ar, this message translates to:
  /// **'الخطوة {n} من {total}'**
  String chefCookStepOf(int n, int total);

  /// No description provided for @chefPicksTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختيارات الشيف'**
  String get chefPicksTitle;

  /// No description provided for @chefPicksSub.
  ///
  /// In ar, this message translates to:
  /// **'من مخزنك وذوقك وترند النهارده'**
  String get chefPicksSub;

  /// No description provided for @chefPicksFamily.
  ///
  /// In ar, this message translates to:
  /// **'على مقاس عيلة من {n}'**
  String chefPicksFamily(int n);

  /// No description provided for @chefPickExpiring.
  ///
  /// In ar, this message translates to:
  /// **'{items} هيبوظ قريب، الحقه'**
  String chefPickExpiring(String items);

  /// No description provided for @chefPickPantry.
  ///
  /// In ar, this message translates to:
  /// **'عندك {items}'**
  String chefPickPantry(String items);

  /// No description provided for @chefPickTrend.
  ///
  /// In ar, this message translates to:
  /// **'ترند النهارده'**
  String get chefPickTrend;

  /// No description provided for @chefPickTrendItem.
  ///
  /// In ar, this message translates to:
  /// **'الناس بتشتري {item} النهارده'**
  String chefPickTrendItem(String item);

  /// No description provided for @chefPickLiked.
  ///
  /// In ar, this message translates to:
  /// **'عجبتك قبل كده'**
  String get chefPickLiked;

  /// No description provided for @chefPickDefault.
  ///
  /// In ar, this message translates to:
  /// **'اقتراح الشيف النهارده'**
  String get chefPickDefault;

  /// No description provided for @chefPickMissing.
  ///
  /// In ar, this message translates to:
  /// **'ناقص: {items}'**
  String chefPickMissing(String items);

  /// No description provided for @chefChipAdd.
  ///
  /// In ar, this message translates to:
  /// **'ضيف {name} لقايمة التسوق'**
  String chefChipAdd(String name);

  /// No description provided for @chefChipAdded.
  ///
  /// In ar, this message translates to:
  /// **'{name} على القايمة'**
  String chefChipAdded(String name);

  /// No description provided for @chefSecretLocked.
  ///
  /// In ar, this message translates to:
  /// **'اضغط وافتح سر الشيف'**
  String get chefSecretLocked;

  /// No description provided for @chefSecretOpened.
  ///
  /// In ar, this message translates to:
  /// **'سر الشيف اتفتح'**
  String get chefSecretOpened;

  /// No description provided for @chefStuckButton.
  ///
  /// In ar, this message translates to:
  /// **'واقف في حاجة؟'**
  String get chefStuckButton;

  /// No description provided for @chefStuckField.
  ///
  /// In ar, this message translates to:
  /// **'اكتب سؤالك عن الخطوة دي'**
  String get chefStuckField;

  /// No description provided for @chefStuckSend.
  ///
  /// In ar, this message translates to:
  /// **'اسأل زادو'**
  String get chefStuckSend;

  /// No description provided for @chefStuckCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get chefStuckCancel;

  /// No description provided for @chefStuckClose.
  ///
  /// In ar, this message translates to:
  /// **'قفل'**
  String get chefStuckClose;

  /// No description provided for @chefStuckRetry.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تاني'**
  String get chefStuckRetry;

  /// No description provided for @chefStuckFailed.
  ///
  /// In ar, this message translates to:
  /// **'زادو مردّش المرة دي، جرّب تاني.'**
  String get chefStuckFailed;

  /// No description provided for @chefStuckBusy.
  ///
  /// In ar, this message translates to:
  /// **'زادو لسه بيرد على سؤال تاني، استنى ثانية.'**
  String get chefStuckBusy;

  /// No description provided for @chefStuckLocked.
  ///
  /// In ar, this message translates to:
  /// **'وصلت لحد الأسئلة النهارده، نكمّل بكرة.'**
  String get chefStuckLocked;

  /// No description provided for @chefStuckWait1.
  ///
  /// In ar, this message translates to:
  /// **'زادو بيقلّب الحلة وبيفكر…'**
  String get chefStuckWait1;

  /// No description provided for @chefStuckWait2.
  ///
  /// In ar, this message translates to:
  /// **'بيدوّر في كراسة الشيف…'**
  String get chefStuckWait2;

  /// No description provided for @chefStuckWait3.
  ///
  /// In ar, this message translates to:
  /// **'ثواني والرد جاي، متسيبش الطبخة.'**
  String get chefStuckWait3;

  /// No description provided for @chefStuckWait4.
  ///
  /// In ar, this message translates to:
  /// **'بيدوق ويظبط الملح…'**
  String get chefStuckWait4;

  /// No description provided for @chefStuckSaid.
  ///
  /// In ar, this message translates to:
  /// **'زادو بيقول'**
  String get chefStuckSaid;

  /// Zado's one line on the Home tasbih card, before today's first tasbih.
  ///
  /// In ar, this message translates to:
  /// **'لسه ماسبّحتش النهارده، تعالى نسبّح سوا'**
  String get tasbihaHomeNudge;

  /// No description provided for @shopTitle.
  ///
  /// In ar, this message translates to:
  /// **'اشتري اللي ناقصك'**
  String get shopTitle;

  /// No description provided for @shopSub.
  ///
  /// In ar, this message translates to:
  /// **'من أمازون وماركتات جنبك، بضغطة'**
  String get shopSub;

  /// No description provided for @shopOrder.
  ///
  /// In ar, this message translates to:
  /// **'اطلبه'**
  String get shopOrder;

  /// No description provided for @shopNearbyTitle.
  ///
  /// In ar, this message translates to:
  /// **'جنبك'**
  String get shopNearbyTitle;

  /// No description provided for @shopKindMarket.
  ///
  /// In ar, this message translates to:
  /// **'ماركت'**
  String get shopKindMarket;

  /// No description provided for @shopKindPharmacy.
  ///
  /// In ar, this message translates to:
  /// **'صيدلية'**
  String get shopKindPharmacy;

  /// Parent weekly report: section heading in the kids tab.
  ///
  /// In ar, this message translates to:
  /// **'تقرير الأسبوع'**
  String get parentReportTitle;

  /// Parent weekly report: line under the heading.
  ///
  /// In ar, this message translates to:
  /// **'ملخص مجمّع لكل ابن، من غير تفاصيل كل عملية.'**
  String get parentReportSubtitle;

  /// Parent report scene: the reports are loading.
  ///
  /// In ar, this message translates to:
  /// **'بجيب تقارير الأسبوع…'**
  String get parentReportSceneWaiting;

  /// Parent report scene: no report yet, the job runs weekly.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش تقرير. بيطلع مرة كل أسبوع.'**
  String get parentReportSceneEmpty;

  /// Parent report scene: reports are in.
  ///
  /// In ar, this message translates to:
  /// **'تقارير الأسبوع جاهزة.'**
  String get parentReportSceneReady;

  /// Parent report: name used when a child has none.
  ///
  /// In ar, this message translates to:
  /// **'الابن'**
  String get parentReportChildFallback;

  /// Parent report: amount spent that week.
  ///
  /// In ar, this message translates to:
  /// **'صرف {amount}'**
  String parentReportSpent(String amount);

  /// Parent report: number of spendings that week.
  ///
  /// In ar, this message translates to:
  /// **'{count} عملية'**
  String parentReportTxCount(int count);

  /// Parent report: category spent most on.
  ///
  /// In ar, this message translates to:
  /// **'أعلى فئة: {name}'**
  String parentReportTopCategory(String name);

  /// Parent report: spending went up against last week, percent.
  ///
  /// In ar, this message translates to:
  /// **'أكتر بـ{pct}% من الأسبوع اللي فات'**
  String parentReportDeltaUp(String pct);

  /// Parent report: spending went down against last week, percent.
  ///
  /// In ar, this message translates to:
  /// **'أقل بـ{pct}% من الأسبوع اللي فات'**
  String parentReportDeltaDown(String pct);

  /// Parent report: spending equal to last week.
  ///
  /// In ar, this message translates to:
  /// **'زي الأسبوع اللي فات'**
  String get parentReportDeltaFlat;

  /// Parent report: no week before to compare with.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أسبوع قبله للمقارنة'**
  String get parentReportDeltaNone;

  /// Parent report: days over the daily limit.
  ///
  /// In ar, this message translates to:
  /// **'تعدّى الحد اليومي {count} يوم'**
  String parentReportLimitExceeded(int count);

  /// Parent report: the week that starts on a date.
  ///
  /// In ar, this message translates to:
  /// **'أسبوع {date}'**
  String parentReportWeekOf(String date);

  /// Parent report: collapsed list of earlier weeks.
  ///
  /// In ar, this message translates to:
  /// **'أسابيع سابقة'**
  String get parentReportEarlier;

  /// No description provided for @txHeroExpense.
  ///
  /// In ar, this message translates to:
  /// **'اكتب صرفت إيه، والرصيد يتحدّث لوحده'**
  String get txHeroExpense;

  /// No description provided for @txHeroIncome.
  ///
  /// In ar, this message translates to:
  /// **'دخل جديد؟ سجّله والرصيد يزيد'**
  String get txHeroIncome;

  /// No description provided for @txHeroEdit.
  ///
  /// In ar, this message translates to:
  /// **'صحّح اللي محتاج تصحيح'**
  String get txHeroEdit;

  /// No description provided for @groceryHeroLine.
  ///
  /// In ar, this message translates to:
  /// **'اختار اللي اشتريته يدخل المخزن'**
  String get groceryHeroLine;

  /// No description provided for @proposalsTitle.
  ///
  /// In ar, this message translates to:
  /// **'محتاجة تأكيدك'**
  String get proposalsTitle;

  /// No description provided for @proposalsHeroLine.
  ///
  /// In ar, this message translates to:
  /// **'ولا قرش بيتحسب قبل ما تقرر'**
  String get proposalsHeroLine;

  /// No description provided for @proposalsLoading.
  ///
  /// In ar, this message translates to:
  /// **'بشوف الطلبات'**
  String get proposalsLoading;

  /// No description provided for @proposalsLoadingHint.
  ///
  /// In ar, this message translates to:
  /// **'لحظة واحدة.'**
  String get proposalsLoadingHint;

  /// No description provided for @oblHeroLine.
  ///
  /// In ar, this message translates to:
  /// **'سجّله مرة وزاد يفكّرك بميعاده'**
  String get oblHeroLine;

  /// Family tabs, while the first read is out
  ///
  /// In ar, this message translates to:
  /// **'بنجيب بيانات العيلة…'**
  String get familyLoading;

  /// Family screen: heading of the member's morning digest card.
  ///
  /// In ar, this message translates to:
  /// **'موجز الصبح'**
  String get morningDigestTitle;

  /// Morning digest card: the digest is today's.
  ///
  /// In ar, this message translates to:
  /// **'النهارده'**
  String get morningDigestToday;

  /// Morning digest card: the digest is yesterday's.
  ///
  /// In ar, this message translates to:
  /// **'امبارح'**
  String get morningDigestYesterday;

  /// The plans button beside the watch-an-ad button, for a free customer.
  ///
  /// In ar, this message translates to:
  /// **'اشترك بريميوم'**
  String get adOrPremiumSubscribe;

  /// Family screen: title of the living-room card.
  ///
  /// In ar, this message translates to:
  /// **'صالة البيت'**
  String get familyLoungeTitle;

  /// Living-room card: count of shared pantry items.
  ///
  /// In ar, this message translates to:
  /// **'أصناف في المخزن'**
  String get familyLoungeInventory;

  /// Living-room card: count of medicines the viewer may see.
  ///
  /// In ar, this message translates to:
  /// **'أدوية ظاهرة ليك'**
  String get familyLoungeMedicines;

  /// Living-room card: count of unfinished chores.
  ///
  /// In ar, this message translates to:
  /// **'مهام مفتوحة'**
  String get familyLoungeChores;

  /// Living-room card: count of adults in the family.
  ///
  /// In ar, this message translates to:
  /// **'الكبار في البيت'**
  String get familyLoungeAdults;

  /// Living-room card: the family budget total, adults only.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي ميزانية العيلة'**
  String get familyLoungeBudget;

  /// Living-room card (family admin): money available across members who share spending, after reserved commitments.
  ///
  /// In ar, this message translates to:
  /// **'المتاح الحقيقي للعيلة'**
  String get familyLoungeRealAvailable;

  /// Available amount with the reserved commitments in brackets.
  ///
  /// In ar, this message translates to:
  /// **'{available} (محجوز {reserved})'**
  String familyLoungeReservedValue(String available, String reserved);

  /// Profile: the 0–100% score under the member's picture.
  ///
  /// In ar, this message translates to:
  /// **'الإنجاز'**
  String get memberScoreLabel;

  /// Profile: chores done of assigned.
  ///
  /// In ar, this message translates to:
  /// **'المهام'**
  String get memberTasksLabel;

  /// Profile: the member's tasbiha trees.
  ///
  /// In ar, this message translates to:
  /// **'الأشجار'**
  String get memberTreesLabel;

  /// Profile: role line.
  ///
  /// In ar, this message translates to:
  /// **'مدير العائلة'**
  String get memberRoleAdmin;

  /// Profile: role line.
  ///
  /// In ar, this message translates to:
  /// **'ابن/ابنة'**
  String get memberRoleChild;

  /// Profile: role line.
  ///
  /// In ar, this message translates to:
  /// **'عضو'**
  String get memberRoleMember;

  /// Section tile: builds the administrator's PDF.
  ///
  /// In ar, this message translates to:
  /// **'تقرير العائلة'**
  String get familyReportTile;

  /// Add sheet: heading over the kind picker.
  ///
  /// In ar, this message translates to:
  /// **'مين هتضيف؟'**
  String get familyAddWho;

  /// Add sheet: kind.
  ///
  /// In ar, this message translates to:
  /// **'أب'**
  String get familyAddKindDad;

  /// Add sheet: kind.
  ///
  /// In ar, this message translates to:
  /// **'أم'**
  String get familyAddKindMom;

  /// Add sheet: kind.
  ///
  /// In ar, this message translates to:
  /// **'ابن'**
  String get familyAddKindSon;

  /// Add sheet: kind.
  ///
  /// In ar, this message translates to:
  /// **'بنت'**
  String get familyAddKindDaughter;

  /// Add sheet: kind.
  ///
  /// In ar, this message translates to:
  /// **'جد أو جدة'**
  String get familyAddKindElder;

  /// No description provided for @choreAssignMinor.
  ///
  /// In ar, this message translates to:
  /// **'القاصر مايكلّفش حد بمهمة.'**
  String get choreAssignMinor;

  /// No description provided for @choreAssignNotAllowed.
  ///
  /// In ar, this message translates to:
  /// **'التكليف لمسؤول العيلة أو اللي دعا الفرد بس.'**
  String get choreAssignNotAllowed;

  /// No description provided for @choreAssignInvalidTitle.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسم المهمة (لحد ١٢٠ حرف).'**
  String get choreAssignInvalidTitle;

  /// No description provided for @choreAssignFailed.
  ///
  /// In ar, this message translates to:
  /// **'المهمة ماتكلّفتش. جرّب تاني.'**
  String get choreAssignFailed;

  /// No description provided for @choreAssignMessage.
  ///
  /// In ar, this message translates to:
  /// **'{assigner} كلّف {assignee} بمهمة: {title}'**
  String choreAssignMessage(String assigner, String assignee, String title);

  /// No description provided for @choreRespondNotYours.
  ///
  /// In ar, this message translates to:
  /// **'دي مهمة حد تاني.'**
  String get choreRespondNotYours;

  /// No description provided for @choreRespondNotPending.
  ///
  /// In ar, this message translates to:
  /// **'المهمة دي اتردّ عليها قبل كده.'**
  String get choreRespondNotPending;

  /// No description provided for @choreRespondFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أسجّل ردّك. جرّب تاني.'**
  String get choreRespondFailed;

  /// No description provided for @choreSuggestFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجيب اقتراح زاد دلوقتي.'**
  String get choreSuggestFailed;

  /// No description provided for @memberTraitsNotAllowed.
  ///
  /// In ar, this message translates to:
  /// **'تعديل البيانات دي للمسؤول بس.'**
  String get memberTraitsNotAllowed;

  /// No description provided for @memberTraitsFailed.
  ///
  /// In ar, this message translates to:
  /// **'البيانات ماتحفظتش. جرّب تاني.'**
  String get memberTraitsFailed;

  /// No description provided for @memberTraitsSaved.
  ///
  /// In ar, this message translates to:
  /// **'اتحفظت بيانات الفرد.'**
  String get memberTraitsSaved;

  /// No description provided for @choreCardAssignee.
  ///
  /// In ar, this message translates to:
  /// **'المكلّف: {name}'**
  String choreCardAssignee(String name);

  /// No description provided for @choreCardMinutes.
  ///
  /// In ar, this message translates to:
  /// **'{minutes} دقيقة'**
  String choreCardMinutes(String minutes);

  /// No description provided for @choreStatusPending.
  ///
  /// In ar, this message translates to:
  /// **'مستني الرد'**
  String get choreStatusPending;

  /// No description provided for @choreStatusAccepted.
  ///
  /// In ar, this message translates to:
  /// **'اتقبلت'**
  String get choreStatusAccepted;

  /// No description provided for @choreStatusRejected.
  ///
  /// In ar, this message translates to:
  /// **'اترفضت'**
  String get choreStatusRejected;

  /// No description provided for @choreStatusDone.
  ///
  /// In ar, this message translates to:
  /// **'خلصت'**
  String get choreStatusDone;

  /// No description provided for @choreCardGone.
  ///
  /// In ar, this message translates to:
  /// **'المهمة دي اتلغت.'**
  String get choreCardGone;

  /// No description provided for @choreCardReason.
  ///
  /// In ar, this message translates to:
  /// **'السبب: {reason}'**
  String choreCardReason(String reason);

  /// No description provided for @choreAccept.
  ///
  /// In ar, this message translates to:
  /// **'أقبل'**
  String get choreAccept;

  /// No description provided for @choreReject.
  ///
  /// In ar, this message translates to:
  /// **'أرفض'**
  String get choreReject;

  /// No description provided for @choreRejectReasonLabel.
  ///
  /// In ar, this message translates to:
  /// **'سبب الرفض (اختياري)'**
  String get choreRejectReasonLabel;

  /// No description provided for @choreRejectConfirm.
  ///
  /// In ar, this message translates to:
  /// **'ارفض المهمة'**
  String get choreRejectConfirm;

  /// No description provided for @choreUndoAssign.
  ///
  /// In ar, this message translates to:
  /// **'ارجع في التكليف'**
  String get choreUndoAssign;

  /// No description provided for @memberAssignAction.
  ///
  /// In ar, this message translates to:
  /// **'كلّف {name} بمهمة'**
  String memberAssignAction(String name);

  /// No description provided for @memberAssignSheetTitle.
  ///
  /// In ar, this message translates to:
  /// **'تكليف بمهمة'**
  String get memberAssignSheetTitle;

  /// No description provided for @memberAssignTitleLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم المهمة'**
  String get memberAssignTitleLabel;

  /// No description provided for @memberAssignSuggest.
  ///
  /// In ar, this message translates to:
  /// **'اقتراح زاد'**
  String get memberAssignSuggest;

  /// No description provided for @memberAssignSuggestHint.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيرتّب الأفراد حسب الحِمل والتفضيلات، والقرار ليك.'**
  String get memberAssignSuggestHint;

  /// No description provided for @memberAssignNoMembers.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أفراد نرتّبهم.'**
  String get memberAssignNoMembers;

  /// No description provided for @memberAssignWho.
  ///
  /// In ar, this message translates to:
  /// **'المكلّف'**
  String get memberAssignWho;

  /// No description provided for @memberAssignSend.
  ///
  /// In ar, this message translates to:
  /// **'كلّفه'**
  String get memberAssignSend;

  /// No description provided for @memberAssignTitleFirst.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسم المهمة الأول.'**
  String get memberAssignTitleFirst;

  /// No description provided for @memberTraitsAction.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الفرد'**
  String get memberTraitsAction;

  /// No description provided for @memberTraitsKindLabel.
  ///
  /// In ar, this message translates to:
  /// **'صلة القرابة'**
  String get memberTraitsKindLabel;

  /// No description provided for @memberTraitsBirthYear.
  ///
  /// In ar, this message translates to:
  /// **'سنة الميلاد (اختياري)'**
  String get memberTraitsBirthYear;

  /// No description provided for @memberTraitsSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get memberTraitsSave;

  /// No description provided for @memberKindNone.
  ///
  /// In ar, this message translates to:
  /// **'غير محدد'**
  String get memberKindNone;

  /// No description provided for @memberKindParent.
  ///
  /// In ar, this message translates to:
  /// **'أب أو أم'**
  String get memberKindParent;

  /// No description provided for @memberKindSpouse.
  ///
  /// In ar, this message translates to:
  /// **'زوج أو زوجة'**
  String get memberKindSpouse;

  /// No description provided for @memberKindChild.
  ///
  /// In ar, this message translates to:
  /// **'ابن أو بنت'**
  String get memberKindChild;

  /// No description provided for @memberKindElder.
  ///
  /// In ar, this message translates to:
  /// **'جد أو جدة'**
  String get memberKindElder;

  /// No description provided for @memberKindRelative.
  ///
  /// In ar, this message translates to:
  /// **'قريب'**
  String get memberKindRelative;

  /// No description provided for @memberKindOther.
  ///
  /// In ar, this message translates to:
  /// **'آخر'**
  String get memberKindOther;

  /// No description provided for @choreUndoAnswered.
  ///
  /// In ar, this message translates to:
  /// **'التكليف ده اتردّ عليه أو خلص، فمينفعش ترجع فيه.'**
  String get choreUndoAnswered;

  /// No description provided for @choreUndoFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أرجع في التكليف. جرّب تاني.'**
  String get choreUndoFailed;

  /// No description provided for @profileTabTasks.
  ///
  /// In ar, this message translates to:
  /// **'المهام'**
  String get profileTabTasks;

  /// No description provided for @profileTabTrees.
  ///
  /// In ar, this message translates to:
  /// **'الأشجار'**
  String get profileTabTrees;

  /// No description provided for @profileTabAbout.
  ///
  /// In ar, this message translates to:
  /// **'عن الفرد'**
  String get profileTabAbout;

  /// No description provided for @profileDoneTitle.
  ///
  /// In ar, this message translates to:
  /// **'المهام المنجزة ({count})'**
  String profileDoneTitle(String count);

  /// No description provided for @profileUpcomingTitle.
  ///
  /// In ar, this message translates to:
  /// **'المهام القادمة ({count})'**
  String profileUpcomingTitle(String count);

  /// No description provided for @profileDoneEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش مهمة اتنجزت.'**
  String get profileDoneEmpty;

  /// No description provided for @profileUpcomingEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش مهام جاية.'**
  String get profileUpcomingEmpty;

  /// No description provided for @profileTreesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش شجرة تسبيح. أول تسبيحة بتزرع شجرة.'**
  String get profileTreesEmpty;

  /// No description provided for @profileResponsibleBy.
  ///
  /// In ar, this message translates to:
  /// **'مسؤوله: {name}'**
  String profileResponsibleBy(String name);

  /// No description provided for @profileAge.
  ///
  /// In ar, this message translates to:
  /// **'{age} سنة'**
  String profileAge(String age);

  /// No description provided for @profileScoreHint.
  ///
  /// In ar, this message translates to:
  /// **'الإنجاز = المهام والالتزامات، وهدف الادخار للكبار، والتسبيح. مش مقارنة بالفلوس.'**
  String get profileScoreHint;

  /// No description provided for @profileScoreNone.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش حاجة تتحسب. أول مهمة بتبدأ الإنجاز.'**
  String get profileScoreNone;

  /// No description provided for @profileReward.
  ///
  /// In ar, this message translates to:
  /// **'مكافأة: {amount}'**
  String profileReward(String amount);

  /// No description provided for @profileSpendLimit.
  ///
  /// In ar, this message translates to:
  /// **'حد الإنفاق'**
  String get profileSpendLimit;

  /// No description provided for @profileEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get profileEdit;

  /// No description provided for @profileDaily.
  ///
  /// In ar, this message translates to:
  /// **'اليومي'**
  String get profileDaily;

  /// No description provided for @profileWeekly.
  ///
  /// In ar, this message translates to:
  /// **'الأسبوعي'**
  String get profileWeekly;

  /// No description provided for @profileChildModeTitle.
  ///
  /// In ar, this message translates to:
  /// **'وضع الطفل'**
  String get profileChildModeTitle;

  /// No description provided for @profileChildModeNeedsConsent.
  ///
  /// In ar, this message translates to:
  /// **'الشخص ده بالغ، ولازم هو نفسه يوافق على وضع الطفل.'**
  String get profileChildModeNeedsConsent;

  /// No description provided for @profileRoleTitle.
  ///
  /// In ar, this message translates to:
  /// **'الدور في العيلة'**
  String get profileRoleTitle;

  /// No description provided for @profileRemove.
  ///
  /// In ar, this message translates to:
  /// **'شيله من العيلة'**
  String get profileRemove;

  /// No description provided for @profileRemoveAsk.
  ///
  /// In ar, this message translates to:
  /// **'تشيل {name} من العيلة؟'**
  String profileRemoveAsk(String name);

  /// No description provided for @profileRemoveYes.
  ///
  /// In ar, this message translates to:
  /// **'شيله'**
  String get profileRemoveYes;

  /// No description provided for @profileReportAction.
  ///
  /// In ar, this message translates to:
  /// **'تقرير العائلة PDF'**
  String get profileReportAction;

  /// No description provided for @profileRetry.
  ///
  /// In ar, this message translates to:
  /// **'حاول تاني'**
  String get profileRetry;

  /// No description provided for @familyAddBirthYear.
  ///
  /// In ar, this message translates to:
  /// **'سنة الميلاد (اختياري)'**
  String get familyAddBirthYear;

  /// No description provided for @familyAddResponsible.
  ///
  /// In ar, this message translates to:
  /// **'لما يدخل بالكود، بتتسجّل إنت اللي دعيته وتبقى مسؤول عنه، ونوعه وسنه بيتسجلوا معاه تلقائي.'**
  String get familyAddResponsible;

  /// No description provided for @familyAddChildNote.
  ///
  /// In ar, this message translates to:
  /// **'الأطفال بيدخلوا من غير أي بند مالي، وإنت اللي بتتابع.'**
  String get familyAddChildNote;

  /// No description provided for @profilePercent.
  ///
  /// In ar, this message translates to:
  /// **'{value}%'**
  String profilePercent(String value);

  /// No description provided for @familyAddBirthYearBad.
  ///
  /// In ar, this message translates to:
  /// **'السنة دي مش مظبوطة. اكتب أربع أرقام زي 2012.'**
  String get familyAddBirthYearBad;

  /// No description provided for @undoChoreAnswered.
  ///
  /// In ar, this message translates to:
  /// **'المهمة دي اتردّ عليها أو خلصت، فمينفعش ترجع فيها'**
  String get undoChoreAnswered;

  /// No description provided for @undoChoreFinal.
  ///
  /// In ar, this message translates to:
  /// **'قبول المهمة أو رفضها نهائي، فمينفعش ترجع فيه'**
  String get undoChoreFinal;

  /// No description provided for @familyAddPrepareFailed.
  ///
  /// In ar, this message translates to:
  /// **'الدعوة اتبعتت، بس النوع والسنة ماتسجّلوش. تقدر تضيفهم من بروفايله بعد ما يدخل.'**
  String get familyAddPrepareFailed;

  /// No description provided for @brainWeekTitle.
  ///
  /// In ar, this message translates to:
  /// **'اتعلّمت الأسبوع ده'**
  String get brainWeekTitle;

  /// No description provided for @brainWeekSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اللي زاد عرفه عنك في آخر ٧ أيام. أي حاجة غلط، ارجع فيها.'**
  String get brainWeekSubtitle;

  /// No description provided for @brainWeekEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لسه ماتعلّمتش حاجة جديدة'**
  String get brainWeekEmptyTitle;

  /// No description provided for @brainWeekEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'كل ما تكلّم زاد أو تحكيله عن بيتك، هتلاقي اللي فهمه هنا.'**
  String get brainWeekEmptyBody;

  /// No description provided for @brainDecisionsTitle.
  ///
  /// In ar, this message translates to:
  /// **'قرارات تقدر ترجع فيها'**
  String get brainDecisionsTitle;

  /// No description provided for @brainDecisionsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'اللي زاد سجّله أو عدّله في آخر ٧ أيام. الرجوع بيرجّع الحاجة زي ما كانت.'**
  String get brainDecisionsSubtitle;

  /// No description provided for @brainDecisionsEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'مفيش قرارات الأسبوع ده'**
  String get brainDecisionsEmptyTitle;

  /// No description provided for @brainDecisionsEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'أي حاجة زاد يسجّلها أو يعدّلها لك هتظهر هنا، وتقدر ترجع فيها.'**
  String get brainDecisionsEmptyBody;

  /// No description provided for @brainWeekFailedTitle.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجيب أسبوع زاد'**
  String get brainWeekFailedTitle;

  /// No description provided for @brainWeekFailedBody.
  ///
  /// In ar, this message translates to:
  /// **'اتأكد من النت وجرّب تاني.'**
  String get brainWeekFailedBody;

  /// No description provided for @brainWeekRetry.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تاني'**
  String get brainWeekRetry;

  /// No description provided for @brainWeekUndo.
  ///
  /// In ar, this message translates to:
  /// **'ارجع فيها'**
  String get brainWeekUndo;

  /// No description provided for @brainWeekUndone.
  ///
  /// In ar, this message translates to:
  /// **'اترجع فيها'**
  String get brainWeekUndone;

  /// No description provided for @brainWeekNotUndoable.
  ///
  /// In ar, this message translates to:
  /// **'ماتتراجعش'**
  String get brainWeekNotUndoable;

  /// No description provided for @brainWeekUndoConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'ترجع في «{label}»؟'**
  String brainWeekUndoConfirmTitle(String label);

  /// No description provided for @brainWeekUndoConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد هيرجّع الحاجة زي ما كانت قبل التعديل. مش هتقدر ترجع في الرجوع ده بعدين.'**
  String get brainWeekUndoConfirmBody;

  /// No description provided for @brainWeekUndoKeep.
  ///
  /// In ar, this message translates to:
  /// **'استنى'**
  String get brainWeekUndoKeep;

  /// No description provided for @brainWeekUndoDone.
  ///
  /// In ar, this message translates to:
  /// **'رجعت في «{label}»'**
  String brainWeekUndoDone(String label);

  /// No description provided for @brainWeekShowAll.
  ///
  /// In ar, this message translates to:
  /// **'اعرض الكل ({count})'**
  String brainWeekShowAll(int count);

  /// No description provided for @brainWeekShowLess.
  ///
  /// In ar, this message translates to:
  /// **'اعرض أقل'**
  String get brainWeekShowLess;

  /// No description provided for @brainLabCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'معمل زاد'**
  String get brainLabCardTitle;

  /// No description provided for @brainLabCardBody.
  ///
  /// In ar, this message translates to:
  /// **'جرّب قبل ما تقرر: بيتك يستحمل؟ أرخص سلة؟ مين يعمل إيه؟'**
  String get brainLabCardBody;

  /// No description provided for @brainLabEyebrow.
  ///
  /// In ar, this message translates to:
  /// **'تجارب من بياناتك الحقيقية'**
  String get brainLabEyebrow;

  /// No description provided for @brainLabState.
  ///
  /// In ar, this message translates to:
  /// **'حسابات بس، ومفيش حاجة بتتغير'**
  String get brainLabState;

  /// No description provided for @brainLabNotAllowedTitle.
  ///
  /// In ar, this message translates to:
  /// **'المعمل للكبار بس'**
  String get brainLabNotAllowedTitle;

  /// No description provided for @brainLabNotAllowedBody.
  ///
  /// In ar, this message translates to:
  /// **'الأرقام دي بتخص الكبار في البيت.'**
  String get brainLabNotAllowedBody;

  /// No description provided for @brainLabFailedTitle.
  ///
  /// In ar, this message translates to:
  /// **'الحساب ماتمش'**
  String get brainLabFailedTitle;

  /// No description provided for @brainLabFailedBody.
  ///
  /// In ar, this message translates to:
  /// **'اتأكد من النت وجرّب تاني بعد شوية.'**
  String get brainLabFailedBody;

  /// No description provided for @brainLabResTitle.
  ///
  /// In ar, this message translates to:
  /// **'بيتك يستحمل؟'**
  String get brainLabResTitle;

  /// No description provided for @brainLabResBody.
  ///
  /// In ar, this message translates to:
  /// **'اكتب مبلغ هتدفعه مرة واحدة أو كل شهر، وزاد يحسبها على ٦ شهور من تاريخ بيتك الفعلي.'**
  String get brainLabResBody;

  /// No description provided for @brainLabResOneTime.
  ///
  /// In ar, this message translates to:
  /// **'مبلغ مرة واحدة'**
  String get brainLabResOneTime;

  /// No description provided for @brainLabResMonthly.
  ///
  /// In ar, this message translates to:
  /// **'مبلغ كل شهر'**
  String get brainLabResMonthly;

  /// No description provided for @brainLabResRun.
  ///
  /// In ar, this message translates to:
  /// **'احسب'**
  String get brainLabResRun;

  /// No description provided for @brainLabResNeedAmount.
  ///
  /// In ar, this message translates to:
  /// **'اكتب مبلغ الأول'**
  String get brainLabResNeedAmount;

  /// No description provided for @brainLabResNoHistoryTitle.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش حركات كفاية'**
  String get brainLabResNoHistoryTitle;

  /// No description provided for @brainLabResNoHistoryBody.
  ///
  /// In ar, this message translates to:
  /// **'سجّل دخل ومصاريف الأول، وزاد يحسبها لك.'**
  String get brainLabResNoHistoryBody;

  /// No description provided for @brainLabVerdictAffordable.
  ///
  /// In ar, this message translates to:
  /// **'تستحمله براحة'**
  String get brainLabVerdictAffordable;

  /// No description provided for @brainLabVerdictTight.
  ///
  /// In ar, this message translates to:
  /// **'هيضيّق عليك، بس مش هتقع'**
  String get brainLabVerdictTight;

  /// No description provided for @brainLabVerdictNot.
  ///
  /// In ar, this message translates to:
  /// **'مش هتستحمله: الرصيد هينزل تحت الصفر'**
  String get brainLabVerdictNot;

  /// No description provided for @brainLabResFirstNegative.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد يبدأ ينزل تحت الصفر في {month}'**
  String brainLabResFirstNegative(String month);

  /// No description provided for @brainLabResLowest.
  ///
  /// In ar, this message translates to:
  /// **'أقل رصيد: {amount} في {month}'**
  String brainLabResLowest(String amount, String month);

  /// No description provided for @brainLabResPayback.
  ///
  /// In ar, this message translates to:
  /// **'الفايض الشهري يرجّعها في {months} شهر'**
  String brainLabResPayback(int months);

  /// No description provided for @brainLabResDailyCut.
  ///
  /// In ar, this message translates to:
  /// **'محتاج توفّر {amount} في اليوم عشان تتعادل'**
  String brainLabResDailyCut(String amount);

  /// No description provided for @brainLabResLowHistory.
  ///
  /// In ar, this message translates to:
  /// **'التاريخ أقل من شهرين، فالتوقع تقريبي'**
  String get brainLabResLowHistory;

  /// No description provided for @brainLabResFits.
  ///
  /// In ar, this message translates to:
  /// **'على الدورة الحالية: يتحمّل من غير ما تحس'**
  String get brainLabResFits;

  /// No description provided for @brainLabResNoticeable.
  ///
  /// In ar, this message translates to:
  /// **'على الدورة الحالية: هتحس بيه شوية'**
  String get brainLabResNoticeable;

  /// No description provided for @brainLabResHeavy.
  ///
  /// In ar, this message translates to:
  /// **'على الدورة الحالية: تقيل على باقي الدورة'**
  String get brainLabResHeavy;

  /// No description provided for @brainLabResOver.
  ///
  /// In ar, this message translates to:
  /// **'على الدورة الحالية: أكبر من المتاح'**
  String get brainLabResOver;

  /// No description provided for @brainLabBasketTitle.
  ///
  /// In ar, this message translates to:
  /// **'أرخص سلة'**
  String get brainLabBasketTitle;

  /// No description provided for @brainLabBasketBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد يوزّع قايمة مشترياتك على المحلات بأقل إجمالي من الأسعار اللي بلّغ عنها الناس.'**
  String get brainLabBasketBody;

  /// No description provided for @brainLabBasketRun.
  ///
  /// In ar, this message translates to:
  /// **'احسب من قايمتي'**
  String get brainLabBasketRun;

  /// No description provided for @brainLabBasketEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'قايمة المشتريات فاضية'**
  String get brainLabBasketEmptyTitle;

  /// No description provided for @brainLabBasketEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'ضيف حاجات للقايمة وارجع جرّب.'**
  String get brainLabBasketEmptyBody;

  /// No description provided for @brainLabBasketNoPricesTitle.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أسعار موثوقة كفاية'**
  String get brainLabBasketNoPricesTitle;

  /// No description provided for @brainLabBasketNoPricesBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد مابيقولش سعر إلا لما تلات بيوت على الأقل يبلّغوا عنه.'**
  String get brainLabBasketNoPricesBody;

  /// No description provided for @brainLabBasketTotal.
  ///
  /// In ar, this message translates to:
  /// **'الإجمالي: {amount}'**
  String brainLabBasketTotal(String amount);

  /// No description provided for @brainLabBasketLine.
  ///
  /// In ar, this message translates to:
  /// **'{item} × {qty}: {amount}'**
  String brainLabBasketLine(String item, int qty, String amount);

  /// No description provided for @brainLabBasketUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'مالقيناش سعر موثوق لـ{items}'**
  String brainLabBasketUnavailable(String items);

  /// No description provided for @brainLabBasketThin.
  ///
  /// In ar, this message translates to:
  /// **'الأسعار المتاحة قليلة، فالمقارنة تقريبية'**
  String get brainLabBasketThin;

  /// No description provided for @brainLabChoreTitle.
  ///
  /// In ar, this message translates to:
  /// **'مين يعمل إيه'**
  String get brainLabChoreTitle;

  /// No description provided for @brainLabChoreBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد يقترح توزيع المهام المفتوحة حسب وقت كل فرد وذوقه. إنت اللي بتقرر.'**
  String get brainLabChoreBody;

  /// No description provided for @brainLabChoreRun.
  ///
  /// In ar, this message translates to:
  /// **'اقترح توزيع'**
  String get brainLabChoreRun;

  /// No description provided for @brainLabChoreApply.
  ///
  /// In ar, this message translates to:
  /// **'طبّق التوزيع'**
  String get brainLabChoreApply;

  /// No description provided for @brainLabChoreApplied.
  ///
  /// In ar, this message translates to:
  /// **'اتطبّق. لو غيّرت رأيك هتلاقيه في «قرارات تقدر ترجع فيها» فوق.'**
  String get brainLabChoreApplied;

  /// No description provided for @brainLabChoreNoFamily.
  ///
  /// In ar, this message translates to:
  /// **'التوزيع للعيلة. ضيف أفراد الأول من عيلتي.'**
  String get brainLabChoreNoFamily;

  /// No description provided for @agentToolFamilyChorePlanApply.
  ///
  /// In ar, this message translates to:
  /// **'توزيع مهام العيلة'**
  String get agentToolFamilyChorePlanApply;

  /// No description provided for @balanceCardOwnLabel.
  ///
  /// In ar, this message translates to:
  /// **'رصيدك الحالي'**
  String get balanceCardOwnLabel;

  /// No description provided for @balanceCardFreeLine.
  ///
  /// In ar, this message translates to:
  /// **'المتاح للصرف الحر {free} {currency}'**
  String balanceCardFreeLine(String free, String currency);

  /// No description provided for @monthlyLimitSpentCounted.
  ///
  /// In ar, this message translates to:
  /// **'المصروف المحسوب في الرصيد · {amount}'**
  String monthlyLimitSpentCounted(String amount);

  /// No description provided for @monthlyLimitCycleTransactions.
  ///
  /// In ar, this message translates to:
  /// **'معاملات الدورة'**
  String get monthlyLimitCycleTransactions;

  /// No description provided for @balanceCardSemantics.
  ///
  /// In ar, this message translates to:
  /// **'رصيدك {balance} {currency}، المتاح للصرف الحر {free} {currency}، باقي {days} يوم'**
  String balanceCardSemantics(String balance, String free, String currency, int days);

  /// No description provided for @stockSignalsCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'أرقام بيتك'**
  String get stockSignalsCardTitle;

  /// No description provided for @trackRecordCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل زاد'**
  String get trackRecordCardTitle;

  /// No description provided for @trackRecordCardBody.
  ///
  /// In ar, this message translates to:
  /// **'دقة اللي فاكره، وإيه اللي حصل بعد تنبيهاته، والمنتشر في بلدك.'**
  String get trackRecordCardBody;

  /// No description provided for @trackRecordEyebrow.
  ///
  /// In ar, this message translates to:
  /// **'بالأرقام'**
  String get trackRecordEyebrow;

  /// No description provided for @trackRecordTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجل زاد'**
  String get trackRecordTitle;

  /// No description provided for @trackRecordState.
  ///
  /// In ar, this message translates to:
  /// **'أرقام محسوبة من اللي حصل فعلاً'**
  String get trackRecordState;

  /// No description provided for @trackAccuracyTitle.
  ///
  /// In ar, this message translates to:
  /// **'دقة اللي زاد فاكره (آخر ٩٠ يوم)'**
  String get trackAccuracyTitle;

  /// No description provided for @trackAccuracyNone.
  ///
  /// In ar, this message translates to:
  /// **'زاد لسه ماسألكش عن حاجة من اللي فاكرها.'**
  String get trackAccuracyNone;

  /// No description provided for @trackAccuracyFew.
  ///
  /// In ar, this message translates to:
  /// **'جاوبت على {answered} من {asked} سؤال. لسه قليل على نسبة.'**
  String trackAccuracyFew(int answered, int asked);

  /// No description provided for @trackAccuracyScore.
  ///
  /// In ar, this message translates to:
  /// **'{pct}% صح ({yes} من {answered} إجابة)'**
  String trackAccuracyScore(int pct, int yes, int answered);

  /// No description provided for @trackOutcomesTitle.
  ///
  /// In ar, this message translates to:
  /// **'إيه اللي حصل بعد تنبيهات زاد (آخر ٦٠ يوم)'**
  String get trackOutcomesTitle;

  /// No description provided for @trackOutcomesNone.
  ///
  /// In ar, this message translates to:
  /// **'مفيش تنبيهات اتحسبت نتيجتها لسه.'**
  String get trackOutcomesNone;

  /// No description provided for @trackOutcomeCounts.
  ///
  /// In ar, this message translates to:
  /// **'اتبعت {sent} · رديت خلال يوم {replied} · اتعمل بيه {acted} · رفضت {dismissed}'**
  String trackOutcomeCounts(int sent, int replied, int acted, int dismissed);

  /// No description provided for @trackKind.
  ///
  /// In ar, this message translates to:
  /// **'{kind, select, bill_reminder{تذكير فاتورة} car_reminder{تذكير العربية} goal_review{مراجعة هدف} habit_budget{ميزانية عادة} habit_trial{تجربة عادة} habit_trial_result{نتيجة تجربة عادة} home_weekly_digest{ملخص الأسبوع} listener_gap_alert{قراية إشعارات البنك محتاجة تشغيل} med_followup{متابعة دوا} memory_check{مراجعة اللي زاد فاكره} pet_call{نداء رفيق زاد} predicted_shortage{حاجة قربت تخلص} restock_link{لينك شرا ناقص} spend_forecast{توقع المصروف} spending_ahead{الصرف سابق الشهر} warranty_reminder{تذكير ضمان} other{رسايل تانية}}'**
  String trackKind(String kind);

  /// No description provided for @trackTrendsTitle.
  ///
  /// In ar, this message translates to:
  /// **'المنتشر في بلدك'**
  String get trackTrendsTitle;

  /// No description provided for @trackTrendsNone.
  ///
  /// In ar, this message translates to:
  /// **'مفيش فيديوهات منتشرة متأكدين منها دلوقتي.'**
  String get trackTrendsNone;

  /// No description provided for @trackTrendSource.
  ///
  /// In ar, this message translates to:
  /// **'فيديو على {platform}'**
  String trackTrendSource(String platform);

  /// No description provided for @trackTrendOpenFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أفتح اللينك.'**
  String get trackTrendOpenFailed;

  /// No description provided for @trackLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجيبها من السيرفر دلوقتي.'**
  String get trackLoadFailed;

  /// No description provided for @stockSignalsCardBody.
  ///
  /// In ar, this message translates to:
  /// **'المخزن والدوا والأسعار والفواتير، وكل رقم معاه مصدره.'**
  String get stockSignalsCardBody;

  /// No description provided for @stockSignalsEyebrow.
  ///
  /// In ar, this message translates to:
  /// **'أرقام من السيرفر ومعاها مصدرها'**
  String get stockSignalsEyebrow;

  /// No description provided for @stockSignalsState.
  ///
  /// In ar, this message translates to:
  /// **'حسابات بس. مفيش حاجة بتتغير غير اللي تضغط عليه'**
  String get stockSignalsState;

  /// No description provided for @stockSignalsNotAllowedTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأرقام دي للكبار بس'**
  String get stockSignalsNotAllowedTitle;

  /// No description provided for @stockSignalsNotAllowedBody.
  ///
  /// In ar, this message translates to:
  /// **'دي أرقام المخزن والفلوس للكبار في البيت.'**
  String get stockSignalsNotAllowedBody;

  /// No description provided for @stockSignalsFailedTitle.
  ///
  /// In ar, this message translates to:
  /// **'الأرقام ماجتش'**
  String get stockSignalsFailedTitle;

  /// No description provided for @stockSignalsFailedBody.
  ///
  /// In ar, this message translates to:
  /// **'اتأكد من النت وجرّب تاني بعد شوية.'**
  String get stockSignalsFailedBody;

  /// No description provided for @stockSignalsRetry.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تاني'**
  String get stockSignalsRetry;

  /// No description provided for @stockSignalsChannelFailed.
  ///
  /// In ar, this message translates to:
  /// **'القسم ده ماتقراش دلوقتي، وده مش معناه إن مفيش حاجة. جرّب تاني بعد شوية.'**
  String get stockSignalsChannelFailed;

  /// No description provided for @stockSignalsSugTitle.
  ///
  /// In ar, this message translates to:
  /// **'اقتراحات النهارده'**
  String get stockSignalsSugTitle;

  /// No description provided for @stockSignalsSugBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيعرض {count} اقتراحات في اليوم بالكتير عشان ما يزعجكش. الدوا الخالص بيظهر دايماً.'**
  String stockSignalsSugBody(int count);

  /// No description provided for @stockSignalsSugEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش اقتراح النهارده: مفيش حاجة ناقصة.'**
  String get stockSignalsSugEmpty;

  /// No description provided for @stockSignalsSugHeld.
  ///
  /// In ar, this message translates to:
  /// **'{count} اقتراح مستني لبعدين عشان ما نزعجكش'**
  String stockSignalsSugHeld(int count);

  /// No description provided for @stockSignalsSugAdd.
  ///
  /// In ar, this message translates to:
  /// **'ضيفه للقايمة'**
  String get stockSignalsSugAdd;

  /// No description provided for @stockSignalsOnList.
  ///
  /// In ar, this message translates to:
  /// **'على القايمة'**
  String get stockSignalsOnList;

  /// No description provided for @stockSignalsAdded.
  ///
  /// In ar, this message translates to:
  /// **'ضفت {name} للقايمة'**
  String stockSignalsAdded(String name);

  /// No description provided for @stockSignalsAlready.
  ///
  /// In ar, this message translates to:
  /// **'{name} على القايمة أصلاً'**
  String stockSignalsAlready(String name);

  /// No description provided for @stockSignalsUndo.
  ///
  /// In ar, this message translates to:
  /// **'تراجع'**
  String get stockSignalsUndo;

  /// No description provided for @stockSignalsUndone.
  ///
  /// In ar, this message translates to:
  /// **'شلت {name} من القايمة'**
  String stockSignalsUndone(String name);

  /// No description provided for @stockSignalsAddFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أضيفه. جرّب تاني.'**
  String get stockSignalsAddFailed;

  /// No description provided for @stockSignalsOut.
  ///
  /// In ar, this message translates to:
  /// **'خلص'**
  String get stockSignalsOut;

  /// No description provided for @stockSignalsSoon.
  ///
  /// In ar, this message translates to:
  /// **'قرب يخلص'**
  String get stockSignalsSoon;

  /// No description provided for @stockSignalsMedOut.
  ///
  /// In ar, this message translates to:
  /// **'الدوا خلص'**
  String get stockSignalsMedOut;

  /// No description provided for @stockSignalsMedSoon.
  ///
  /// In ar, this message translates to:
  /// **'الدوا قرب يخلص'**
  String get stockSignalsMedSoon;

  /// No description provided for @stockSignalsEssential.
  ///
  /// In ar, this message translates to:
  /// **'ضروري'**
  String get stockSignalsEssential;

  /// No description provided for @stockSignalsRegular.
  ///
  /// In ar, this message translates to:
  /// **'عادي'**
  String get stockSignalsRegular;

  /// No description provided for @stockSignalsStockTitle.
  ///
  /// In ar, this message translates to:
  /// **'المخزن: خلص أو قرب يخلص'**
  String get stockSignalsStockTitle;

  /// No description provided for @stockSignalsStockBody.
  ///
  /// In ar, this message translates to:
  /// **'الحكم من دورة شرا بيتك مش من تخمين. «ضروري» يعني بيتجاب كتير أو انت قلت إنه أساسي، والباقي بيتجاب لما يخطر.'**
  String get stockSignalsStockBody;

  /// No description provided for @stockSignalsStockEmpty.
  ///
  /// In ar, this message translates to:
  /// **'كل أصناف المخزن موجودة. مفيش حاجة قربت تخلص.'**
  String get stockSignalsStockEmpty;

  /// No description provided for @stockSignalsMedTitle.
  ///
  /// In ar, this message translates to:
  /// **'الدوا: بالجرعة والمدة'**
  String get stockSignalsMedTitle;

  /// No description provided for @stockSignalsMedBody.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد ÷ جرعات اليوم × وحدات الجرعة، مش معدل استهلاك عام.'**
  String get stockSignalsMedBody;

  /// No description provided for @stockSignalsMedEmpty.
  ///
  /// In ar, this message translates to:
  /// **'رصيد كل أدويتك يكفي أكتر من أسبوع.'**
  String get stockSignalsMedEmpty;

  /// No description provided for @stockSignalsMedDays.
  ///
  /// In ar, this message translates to:
  /// **'يكفي {days} يوم'**
  String stockSignalsMedDays(int days);

  /// No description provided for @stockSignalsMedNoForecast.
  ///
  /// In ar, this message translates to:
  /// **'من غير توقع'**
  String get stockSignalsMedNoForecast;

  /// No description provided for @stockSignalsMedAsNeeded.
  ///
  /// In ar, this message translates to:
  /// **'عند الطلب ومن غير جدول جرعات، فمابنتوقعش وقت خلاصه.'**
  String get stockSignalsMedAsNeeded;

  /// No description provided for @stockSignalsTrendsTitle.
  ///
  /// In ar, this message translates to:
  /// **'اللي البيوت بتشتريه النهارده'**
  String get stockSignalsTrendsTitle;

  /// No description provided for @stockSignalsTrendsBody.
  ///
  /// In ar, this message translates to:
  /// **'أرقام مجمّعة من ٥ بيوت أو أكتر، وصف مش نصيحة شرا.'**
  String get stockSignalsTrendsBody;

  /// No description provided for @stockSignalsTrendsEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش قفزة في الشرا النهارده.'**
  String get stockSignalsTrendsEmpty;

  /// No description provided for @stockSignalsTrendLine.
  ///
  /// In ar, this message translates to:
  /// **'{item}: {count} مرة النهارده'**
  String stockSignalsTrendLine(String item, int count);

  /// No description provided for @stockSignalsAudTitle.
  ///
  /// In ar, this message translates to:
  /// **'الناقص ده موجود فين؟'**
  String get stockSignalsAudTitle;

  /// No description provided for @stockSignalsAudBody.
  ///
  /// In ar, this message translates to:
  /// **'احتمال إن الصنف موجود في المحل، من ملاحظات الناس آخر ٩٠ يوم.'**
  String get stockSignalsAudBody;

  /// No description provided for @stockSignalsAudEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش ملاحظات كفاية عن الأصناف الناقصة عندك.'**
  String get stockSignalsAudEmpty;

  /// No description provided for @stockSignalsAudLine.
  ///
  /// In ar, this message translates to:
  /// **'{item}: {store} بنسبة {pct}%'**
  String stockSignalsAudLine(String item, String store, int pct);

  /// No description provided for @stockSignalsPriceTitle.
  ///
  /// In ar, this message translates to:
  /// **'أسعار طلعت'**
  String get stockSignalsPriceTitle;

  /// No description provided for @stockSignalsPriceBody.
  ///
  /// In ar, this message translates to:
  /// **'وسيط آخر ١٤ يوم مقابل وسيط ١٥ لـ٦٠ يوم قبلها.'**
  String get stockSignalsPriceBody;

  /// No description provided for @stockSignalsPriceEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش صنف سعره طلع بوضوح.'**
  String get stockSignalsPriceEmpty;

  /// No description provided for @stockSignalsPriceLine.
  ///
  /// In ar, this message translates to:
  /// **'{item}: +{pct}% ({before} ← {recent})'**
  String stockSignalsPriceLine(String item, int pct, String before, String recent);

  /// No description provided for @stockSignalsPriceSource.
  ///
  /// In ar, this message translates to:
  /// **'{recent, plural, few{من {recent} ملاحظات حديثة} other{من {recent} ملاحظة حديثة}} و{before} قبلها (٣ على الأقل في كل جهة)'**
  String stockSignalsPriceSource(int recent, int before);

  /// No description provided for @stockSignalsBillTitle.
  ///
  /// In ar, this message translates to:
  /// **'الفواتير مقابل السنة اللي فاتت'**
  String get stockSignalsBillTitle;

  /// No description provided for @stockSignalsBillBody.
  ///
  /// In ar, this message translates to:
  /// **'نفس الشهر السنة اللي فاتت، بأرقام فعلية. التوقع الموسمي لسه مقفول لحد ما يتقاس.'**
  String get stockSignalsBillBody;

  /// No description provided for @stockSignalsBillEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش فاتورة مرفق الشهر ده أو اللي فات.'**
  String get stockSignalsBillEmpty;

  /// No description provided for @stockSignalsBillLine.
  ///
  /// In ar, this message translates to:
  /// **'{label} {month}: {amount}'**
  String stockSignalsBillLine(String label, String month, String amount);

  /// No description provided for @stockSignalsBillVs.
  ///
  /// In ar, this message translates to:
  /// **'نفس الشهر السنة اللي فاتت {last}: {pct}%'**
  String stockSignalsBillVs(String last, int pct);

  /// No description provided for @stockSignalsBillNoLastYear.
  ///
  /// In ar, this message translates to:
  /// **'مفيش فاتورة من نفس الشهر السنة اللي فاتت نقارن بيها.'**
  String get stockSignalsBillNoLastYear;

  /// No description provided for @agentToolStockSuggestionAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة اقتراح للقايمة'**
  String get agentToolStockSuggestionAdd;

  /// No description provided for @chefJourneyStock.
  ///
  /// In ar, this message translates to:
  /// **'المخزن'**
  String get chefJourneyStock;

  /// No description provided for @chefJourneyAsk.
  ///
  /// In ar, this message translates to:
  /// **'الاقتراحات'**
  String get chefJourneyAsk;

  /// No description provided for @chefJourneyCook.
  ///
  /// In ar, this message translates to:
  /// **'الطبخ'**
  String get chefJourneyCook;

  /// No description provided for @chefJourneyStepLabel.
  ///
  /// In ar, this message translates to:
  /// **'المرحلة {n} من ٣: {name}'**
  String chefJourneyStepLabel(int n, String name);

  /// No description provided for @chefCookNowCount.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{طبق واحد جاهز من مخزنك} =2{طبقان جاهزان من مخزنك} few{{count} أطباق جاهزة من مخزنك} other{{count} طبقاً جاهزاً من مخزنك}}'**
  String chefCookNowCount(int count);

  /// Family screen: title of the household stock card (for the father).
  ///
  /// In ar, this message translates to:
  /// **'مخزن البيت'**
  String get familyStockTitle;

  /// Stock card: all items.
  ///
  /// In ar, this message translates to:
  /// **'أصناف في المخزن'**
  String get familyStockItems;

  /// Stock card: items almost finished.
  ///
  /// In ar, this message translates to:
  /// **'قربت تخلص'**
  String get familyStockLow;

  /// Stock card: items at zero.
  ///
  /// In ar, this message translates to:
  /// **'خلصت'**
  String get familyStockOut;

  /// Stock card: items expiring in 7 days.
  ///
  /// In ar, this message translates to:
  /// **'تنتهي خلال أسبوع'**
  String get familyStockExpiring;

  /// Stock card: heading of the low items list.
  ///
  /// In ar, this message translates to:
  /// **'الأقرب للخلاص'**
  String get familyStockLowListTitle;

  /// Stock card: real empty state.
  ///
  /// In ar, this message translates to:
  /// **'المخزن لسه فاضي. أول ما حد في البيت يضيف صنف هتلاقيه هنا.'**
  String get familyStockEmpty;

  /// Member profile: card title for a member who is away.
  ///
  /// In ar, this message translates to:
  /// **'من بعيد'**
  String get remoteMemberTitle;

  /// Member profile: small tag on a member who is away (student abroad, travelling).
  ///
  /// In ar, this message translates to:
  /// **'بعيد'**
  String get remoteBadge;

  /// Remote member card: ask the member to share the locked parts, through the consent flow.
  ///
  /// In ar, this message translates to:
  /// **'اطلب الإذن'**
  String get remoteAskAction;

  /// Remote member card: a request is waiting for the member's answer.
  ///
  /// In ar, this message translates to:
  /// **'الطلب اتبعت. مستني رده.'**
  String get remoteAskPending;

  /// Snackbar after the consent request was sent.
  ///
  /// In ar, this message translates to:
  /// **'بعتنا طلبك. هيوصله إشعار.'**
  String get remoteAskSent;

  /// Snackbar when the consent request failed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أبعت الطلب. جرّب تاني.'**
  String get remoteAskFailed;

  /// Remote member card: stock section.
  ///
  /// In ar, this message translates to:
  /// **'مخزنه'**
  String get remoteStockTitle;

  /// Remote member card: empty stock.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أصناف مسجلة عنده لسه.'**
  String get remoteStockEmpty;

  /// Remote member card: medicines section.
  ///
  /// In ar, this message translates to:
  /// **'أدويته'**
  String get remoteMedicinesTitle;

  /// Remote member card: spending section.
  ///
  /// In ar, this message translates to:
  /// **'صرفه آخر ٣٠ يوم'**
  String get remoteSpendingTitle;

  /// Remote member card: medicines waiting for consent.
  ///
  /// In ar, this message translates to:
  /// **'أدويته محتاجة موافقته قبل ما تظهر ليك.'**
  String get remoteLockedMedicines;

  /// Remote member card: spending waiting for consent.
  ///
  /// In ar, this message translates to:
  /// **'صرفه محتاج موافقته قبل ما يظهر ليك.'**
  String get remoteLockedSpending;

  /// Stock card: a low item and its quantity.
  ///
  /// In ar, this message translates to:
  /// **'{name}: باقي {qty}'**
  String familyStockLowItem(String name, int qty);

  /// Remote member card: medicines numbers.
  ///
  /// In ar, this message translates to:
  /// **'{active} دوا شغّال، {missed} جرعة فاتت الأسبوع ده'**
  String remoteMedicinesLine(int active, int missed);

  /// Remote member card: medicines running low.
  ///
  /// In ar, this message translates to:
  /// **'{count} دوا قارب على الخلاص'**
  String remoteMedicinesLowLine(int count);

  /// Remote member card: stock numbers.
  ///
  /// In ar, this message translates to:
  /// **'{items} صنف، منها {low} قربت تخلص'**
  String remoteStockLine(int items, int low);

  /// No description provided for @medTaskForPerson.
  ///
  /// In ar, this message translates to:
  /// **'لـ{person}'**
  String medTaskForPerson(String person);

  /// No description provided for @medTaskDaysLeft.
  ///
  /// In ar, this message translates to:
  /// **'الباقي يكفي {count} يوم'**
  String medTaskDaysLeft(int count);

  /// No description provided for @medTaskNotEnoughToday.
  ///
  /// In ar, this message translates to:
  /// **'الباقي مايكفيش جرعات النهارده'**
  String get medTaskNotEnoughToday;

  /// No description provided for @medTaskPharmacyStep.
  ///
  /// In ar, this message translates to:
  /// **'الخطوة اللي بعدها: الصيدلية'**
  String get medTaskPharmacyStep;

  /// No description provided for @medTaskNearest.
  ///
  /// In ar, this message translates to:
  /// **'{name}، على بعد {meters} متر'**
  String medTaskNearest(String name, int meters);

  /// No description provided for @medTaskNoPharmacy.
  ///
  /// In ar, this message translates to:
  /// **'مفيش موقع حديث ليك، فماقترحتش صيدلية.'**
  String get medTaskNoPharmacy;

  /// No description provided for @medTaskDoneButton.
  ///
  /// In ar, this message translates to:
  /// **'سجّل التوريد'**
  String get medTaskDoneButton;

  /// No description provided for @medTaskQtyTitle.
  ///
  /// In ar, this message translates to:
  /// **'الكمية اللي جبتها'**
  String get medTaskQtyTitle;

  /// No description provided for @medTaskQtyLabel.
  ///
  /// In ar, this message translates to:
  /// **'الكمية'**
  String get medTaskQtyLabel;

  /// No description provided for @medTaskQtyInvalid.
  ///
  /// In ar, this message translates to:
  /// **'اكتب رقم من ١ لـ١٠٠٠٠.'**
  String get medTaskQtyInvalid;

  /// No description provided for @medTaskQtyConfirm.
  ///
  /// In ar, this message translates to:
  /// **'سجّل'**
  String get medTaskQtyConfirm;

  /// No description provided for @medTaskQueued.
  ///
  /// In ar, this message translates to:
  /// **'اتسجّل على جهازك وهيتبعت أول ما النت يرجع.'**
  String get medTaskQueued;

  /// No description provided for @medTaskRecorded.
  ///
  /// In ar, this message translates to:
  /// **'اتسجّل التوريد وزاد الدوا في المخزن.'**
  String get medTaskRecorded;

  /// No description provided for @medTaskDoneFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أسجّل التوريد. جرّب تاني.'**
  String get medTaskDoneFailed;

  /// No description provided for @medTaskUndo.
  ///
  /// In ar, this message translates to:
  /// **'ارجع في التوريد'**
  String get medTaskUndo;

  /// No description provided for @medTaskUndone.
  ///
  /// In ar, this message translates to:
  /// **'اترجع التوريد.'**
  String get medTaskUndone;

  /// No description provided for @medTaskUndoFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أرجّع التوريد.'**
  String get medTaskUndoFailed;

  /// No description provided for @medTaskStripTitle.
  ///
  /// In ar, this message translates to:
  /// **'دوا محتاج تجيبه'**
  String get medTaskStripTitle;

  /// No description provided for @medTaskStripEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش دوا محتاج توريد دلوقتي.'**
  String get medTaskStripEmpty;

  /// No description provided for @medTaskUseCard.
  ///
  /// In ar, this message translates to:
  /// **'سجّل التوريد من كارت الدوا عشان الكمية تتضاف للمخزن.'**
  String get medTaskUseCard;

  /// No description provided for @settingsSeasonTitle.
  ///
  /// In ar, this message translates to:
  /// **'شكل المواسم'**
  String get settingsSeasonTitle;

  /// No description provided for @eidDateApprox.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ العيد تقريبي، ويتأكد برؤية الهلال الرسمية.'**
  String get eidDateApprox;

  /// No description provided for @widgetSeasonApprox.
  ///
  /// In ar, this message translates to:
  /// **'{line} (تقريباً، حسب رؤية الهلال)'**
  String widgetSeasonApprox(String line);

  /// No description provided for @settingsAutoAccentTitle.
  ///
  /// In ar, this message translates to:
  /// **'ألوان بتتغير مع الوقت'**
  String get settingsAutoAccentTitle;

  /// No description provided for @settingsAutoAccentBody.
  ///
  /// In ar, this message translates to:
  /// **'لون جديد كل أسبوع، وألوان خاصة لرمضان والعيد واليوم الوطني. اقفله لو عايز الشكل الكلاسيك.'**
  String get settingsAutoAccentBody;

  /// No description provided for @settingsSeasonCountry.
  ///
  /// In ar, this message translates to:
  /// **'مناسبات البلد اللي إنت فيها'**
  String get settingsSeasonCountry;

  /// No description provided for @settingsSeasonBody.
  ///
  /// In ar, this message translates to:
  /// **'ألوان هادية من نفسها: من ٢٥ ديسمبر لـ٧ يناير للكريسماس ورأس السنة، وفي أيام مناسبات البلد اللي إنت فيها. اقفله لو مش عايزه.'**
  String get settingsSeasonBody;

  /// No description provided for @settingsSeasonChristmas.
  ///
  /// In ar, this message translates to:
  /// **'الكريسماس'**
  String get settingsSeasonChristmas;

  /// No description provided for @settingsSeasonNewYear.
  ///
  /// In ar, this message translates to:
  /// **'رأس السنة'**
  String get settingsSeasonNewYear;

  /// No description provided for @purchaseRatingTitle.
  ///
  /// In ar, this message translates to:
  /// **'كانت إزاي «{item}»؟'**
  String purchaseRatingTitle(String item);

  /// No description provided for @purchaseRatingNecessary.
  ///
  /// In ar, this message translates to:
  /// **'ضروري'**
  String get purchaseRatingNecessary;

  /// No description provided for @purchaseRatingImpulse.
  ///
  /// In ar, this message translates to:
  /// **'شهوة أو اشتريته صدفة'**
  String get purchaseRatingImpulse;

  /// No description provided for @purchaseRatingDisliked.
  ///
  /// In ar, this message translates to:
  /// **'ما عجبنيش'**
  String get purchaseRatingDisliked;

  /// No description provided for @purchaseRatingDismiss.
  ///
  /// In ar, this message translates to:
  /// **'مش دلوقتي'**
  String get purchaseRatingDismiss;

  /// No description provided for @purchaseRatingFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماتسجلش — اتأكد من النت.'**
  String get purchaseRatingFailed;

  /// No description provided for @purchaseRatingSaved.
  ///
  /// In ar, this message translates to:
  /// **'اتسجل، شكراً.'**
  String get purchaseRatingSaved;

  /// Home rescue plan card (E28-3).
  ///
  /// In ar, this message translates to:
  /// **'خطة إنقاذ لحد القبض'**
  String get rescuePlanTitle;

  /// Home rescue plan card (E28-3).
  ///
  /// In ar, this message translates to:
  /// **'اقتراح بس. دوس على البند تفتحه وتقرر؛ مفيش حاجة هتتدفع أو تتأجل من نفسها.'**
  String get rescuePlanHint;

  /// Home rescue plan card (E28-3).
  ///
  /// In ar, this message translates to:
  /// **'ادفع دول الأول'**
  String get rescuePlanPayNow;

  /// Home rescue plan card (E28-3).
  ///
  /// In ar, this message translates to:
  /// **'ممكن تتأجل'**
  String get rescuePlanDefer;

  /// Home rescue plan card (E28-3).
  ///
  /// In ar, this message translates to:
  /// **'محتاجة قرار منك'**
  String get rescuePlanUncovered;

  /// Home rescue plan card (E28-3).
  ///
  /// In ar, this message translates to:
  /// **'الناقص: {amount}'**
  String rescuePlanShortfall(String amount);

  /// No description provided for @apptWentYes.
  ///
  /// In ar, this message translates to:
  /// **'أيوه رحت'**
  String get apptWentYes;

  /// No description provided for @apptWentTitle.
  ///
  /// In ar, this message translates to:
  /// **'مواعيدي'**
  String get apptWentTitle;

  /// No description provided for @apptWentDone.
  ///
  /// In ar, this message translates to:
  /// **'تمام، سجلت إن الميعاد تم.'**
  String get apptWentDone;

  /// No description provided for @apptWentGone.
  ///
  /// In ar, this message translates to:
  /// **'الميعاد ده اتلغى أو مش موجود، فماغيرتش حاجة.'**
  String get apptWentGone;

  /// No description provided for @apptWentFailed.
  ///
  /// In ar, this message translates to:
  /// **'معلش، ماقدرتش أسجّل ده — دوس «تم» من مواعيدي.'**
  String get apptWentFailed;

  /// No description provided for @apptWentChildYes.
  ///
  /// In ar, this message translates to:
  /// **'أيوه راح'**
  String get apptWentChildYes;

  /// No description provided for @apptWentChildDone.
  ///
  /// In ar, this message translates to:
  /// **'تمام، سجلت إنه راح الموعد.'**
  String get apptWentChildDone;

  /// No description provided for @apptWentChildFailed.
  ///
  /// In ar, this message translates to:
  /// **'معلش، ماقدرتش أسجّل ده — دوس الزرار تاني بعد شوية.'**
  String get apptWentChildFailed;

  /// No description provided for @familyChatSosAck.
  ///
  /// In ar, this message translates to:
  /// **'أنا شفت النداء وهتابع'**
  String get familyChatSosAck;

  /// No description provided for @familyChatSosAcked.
  ///
  /// In ar, this message translates to:
  /// **'{name} أكد إنه شاف النداء'**
  String familyChatSosAcked(String name);

  /// No description provided for @familyChatSosAckFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أسجّل التأكيد. جرّب تاني.'**
  String get familyChatSosAckFailed;

  /// No description provided for @familyLinksTitle.
  ///
  /// In ar, this message translates to:
  /// **'بيوت مربوطة'**
  String get familyLinksTitle;

  /// No description provided for @familyLinksNote.
  ///
  /// In ar, this message translates to:
  /// **'الربط لوحده مابيفتحش أي بيانات. أدويتك مايشوفهاش غير اللي تختاره باسمه.'**
  String get familyLinksNote;

  /// No description provided for @familyLinksCreate.
  ///
  /// In ar, this message translates to:
  /// **'اعمل كود ربط'**
  String get familyLinksCreate;

  /// No description provided for @familyLinksEnter.
  ///
  /// In ar, this message translates to:
  /// **'عندي كود ربط'**
  String get familyLinksEnter;

  /// No description provided for @familyLinksCodeLabel.
  ///
  /// In ar, this message translates to:
  /// **'كود الربط'**
  String get familyLinksCodeLabel;

  /// No description provided for @familyLinksLink.
  ///
  /// In ar, this message translates to:
  /// **'اربط البيتين'**
  String get familyLinksLink;

  /// No description provided for @familyLinksOtherHome.
  ///
  /// In ar, this message translates to:
  /// **'بيت مربوط'**
  String get familyLinksOtherHome;

  /// No description provided for @familyLinksWithName.
  ///
  /// In ar, this message translates to:
  /// **'بيت {name}'**
  String familyLinksWithName(String name);

  /// No description provided for @familyLinksWaiting.
  ///
  /// In ar, this message translates to:
  /// **'مستني البيت التاني — الكود صالح ٧ أيام ولمرة واحدة'**
  String get familyLinksWaiting;

  /// No description provided for @familyLinksCopy.
  ///
  /// In ar, this message translates to:
  /// **'انسخ الكود'**
  String get familyLinksCopy;

  /// No description provided for @familyLinksCopied.
  ///
  /// In ar, this message translates to:
  /// **'الكود اتنسخ'**
  String get familyLinksCopied;

  /// No description provided for @familyLinksUnlink.
  ///
  /// In ar, this message translates to:
  /// **'فك الربط'**
  String get familyLinksUnlink;

  /// No description provided for @familyLinksDropCode.
  ///
  /// In ar, this message translates to:
  /// **'الغي الكود'**
  String get familyLinksDropCode;

  /// No description provided for @familyLinksUnlinkAsk.
  ///
  /// In ar, this message translates to:
  /// **'تفك الربط مع البيت ده؟'**
  String get familyLinksUnlinkAsk;

  /// No description provided for @familyLinksInvalidCode.
  ///
  /// In ar, this message translates to:
  /// **'الكود ده مش صحيح.'**
  String get familyLinksInvalidCode;

  /// No description provided for @familyLinksUsedCode.
  ///
  /// In ar, this message translates to:
  /// **'الكود ده اتستعمل أو اتلغى. اطلبوا كود جديد.'**
  String get familyLinksUsedCode;

  /// No description provided for @familyLinksExpiredCode.
  ///
  /// In ar, this message translates to:
  /// **'الكود ده انتهى. اطلبوا كود جديد.'**
  String get familyLinksExpiredCode;

  /// No description provided for @familyLinksSelf.
  ///
  /// In ar, this message translates to:
  /// **'ده كود بيتكم. ابعتوه للبيت التاني.'**
  String get familyLinksSelf;

  /// No description provided for @familyLinksAlready.
  ///
  /// In ar, this message translates to:
  /// **'البيتين مربوطين خلاص.'**
  String get familyLinksAlready;

  /// No description provided for @familyLinksTooMany.
  ///
  /// In ar, this message translates to:
  /// **'محاولات كتير. جربوا بعد شوية.'**
  String get familyLinksTooMany;

  /// No description provided for @familyLinksTooManyCodes.
  ///
  /// In ar, this message translates to:
  /// **'فيه أكواد كتير مستنية. الغوا واحد الأول.'**
  String get familyLinksTooManyCodes;

  /// No description provided for @familyLinksFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماتمتش. جرّبوا تاني.'**
  String get familyLinksFailed;

  /// No description provided for @bankDiscloseTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد محتاج يقرا إشعاراتك'**
  String get bankDiscloseTitle;

  /// No description provided for @bankDiscloseBody.
  ///
  /// In ar, this message translates to:
  /// **'إذن «قراءة الإشعارات» بيخلي زاد يشوف إشعارات موبايلك كلها، حتى والتطبيق مقفول. زاد بياخد على الموبايل نص إشعارات تطبيق الرسايل SMS والبنوك اللي يعرفها والتطبيقات اللي تختارها إنت بس، عشان يسجّل مصروفك ويفكّرك باللي يخصك. تطبيقات الشات والتطبيقات اللي ماخترتهاش مابياخدش نصها، وحساب الطفل مابيتقريلوش حاجة.\n\nاللي بيتبعت لسيرفر زاد (العنوان والنص): من اللي بيتقرا ده بس: إشعارات البنك والمحفظة، وأي إشعار فيه مبلغ حتى لو من تطبيق رسايل، وعروض تطبيقات التسوق والتوصيل، وإشعارات المواعيد والمصالح الحكومية والنتايج (ومنها نتايج التحاليل) والشحنات. وبتتحفظ منه نسخة متغطي فيها أرقام الحسابات والكروت ٣٠ يوم بس، وبعدها النص بيتمسح، واللي اتسجّل منه (مصروف أو ميعاد) بيفضل لحد ما تمسحه.\n\nمين بيوصله: سيرفر زاد، والمساعد الذكي (Google Gemini أو Groq) عشان يفهمه، وتيليجرام لو رابطه. مش بنبيعه ولا بنستخدمه في الإعلانات. أكواد التأكيد (OTP) بيتجاهلها.\n\nتقدر تقفل الإذن من إعدادات الموبايل في أي وقت.'**
  String get bankDiscloseBody;

  /// No description provided for @pharmacyNotMedical.
  ///
  /// In ar, this message translates to:
  /// **'زاد منظّم للبيت، مش جهاز طبي: ما بيشخّصش ولا بيعالج ولا بيمنع أي مرض. اسأل الدكتور أو الصيدلي قبل أي قرار يخص الدوا.'**
  String get pharmacyNotMedical;

  /// No description provided for @locationDiscloseTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد محتاج يعرف مكانك'**
  String get locationDiscloseTitle;

  /// No description provided for @locationDiscloseBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد بياخد مكان موبايلك لما تفتح «حواليك» أو تدوس على زرار محتاج المكان، عشان يعرض المحلات والصيدليات القريبة، ويشغّل تنبيهات الشارع، ويحفظ مكان تحدده لأولادك.\n\nمين بيوصله: نقطة تقريبية (حوالي ١٠٠ متر) بتروح لسيرفر زاد وبتتحفظ كآخر مكان ليك، ولخدمات الخرايط (Google Places وLocationIQ وOpenStreetMap)، وللطقس (Open-Meteo). المساعد الذكي (Google Gemini أو Groq) ممكن يوصله اسم مدينتك وأسامي المحلات القريبة. ولو حفظت مكانك كمكان لابنك، النقطة بتتحفظ بدقتها وبتوصل لموبايله.\n\nالإذن ده وانت فاتح التطبيق بس. الخلفية ليها إذن تاني لوحده.'**
  String get locationDiscloseBody;

  /// No description provided for @locationDiscloseBackgroundTitle.
  ///
  /// In ar, this message translates to:
  /// **'الموقع طول الوقت، حتى والتطبيق مقفول'**
  String get locationDiscloseBackgroundTitle;

  /// No description provided for @locationDiscloseBackgroundBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيستخدم مكان موبايلك في الخلفية، حتى والتطبيق مقفول أو مش بتستخدمه، عشان:\n• تنبيهات الشارع: يفكّرك بنواقصك وانت جنب ماركت أو صيدلية، ويعرف إمتى خرجت ورجعت البيت.\n• رادار الصيدليات: لو فعّلت «أساعد غيري يلاقي الدوا»، وصولك لصيدلية بيتشارك كإشارة مجهولة إن حد كان عندها.\n• أماكن الأولاد: لو وافقت على المتابعة، اللي بيتابعك بيعرف إنك دخلت أو خرجت من مكان حدده.\n\nمين بيوصله: سيرفر زاد بياخد اسم ومكان المحل اللي بتعدّي عليه، ووقت خروجك ورجوعك، ونقطة تقريبية (حوالي ١٠٠ متر) لما يدوّر على محلات. خدمات الخرايط (Google Places وLocationIQ وOpenStreetMap) بتاخد النقطة التقريبية، والمساعد الذكي (Google Gemini أو Groq) ممكن يشوف خروجاتك وأسامي المحلات. اللي بيتابعك بيوصله الدخول والخروج بس.\n\nتقدر توقفه من زاد أو من إعدادات الموبايل في أي وقت. في الخطوة الجاية اختار «السماح طول الوقت».'**
  String get locationDiscloseBackgroundBody;

  /// No description provided for @locationDiscloseAccept.
  ///
  /// In ar, this message translates to:
  /// **'موافق'**
  String get locationDiscloseAccept;

  /// No description provided for @locationDiscloseDecline.
  ///
  /// In ar, this message translates to:
  /// **'مش موافق'**
  String get locationDiscloseDecline;

  /// No description provided for @staplesTitle.
  ///
  /// In ar, this message translates to:
  /// **'عادات شرا لاحظها زاد'**
  String get staplesTitle;

  /// No description provided for @staplesBody.
  ///
  /// In ar, this message translates to:
  /// **'من أيام شراك بس، والثقة بتقل لو العادة وقفت.'**
  String get staplesBody;

  /// No description provided for @staplesEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش: محتاج ٣ أيام شرا على الأقل لنفس الصنف وبمسافات متقاربة.'**
  String get staplesEmpty;

  /// No description provided for @staplesFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أقرا العادات دلوقتي.'**
  String get staplesFailed;

  /// No description provided for @staplesLine.
  ///
  /// In ar, this message translates to:
  /// **'بتشتري {item} كل {days} يوم تقريباً'**
  String staplesLine(String item, int days);

  /// No description provided for @staplesWhy.
  ///
  /// In ar, this message translates to:
  /// **'ليه: {count} أيام شرا مختلفة في آخر {window} يوم، وآخر مرة {date}'**
  String staplesWhy(int count, int window, String date);

  /// No description provided for @staplesRight.
  ///
  /// In ar, this message translates to:
  /// **'صح'**
  String get staplesRight;

  /// No description provided for @staplesWrong.
  ///
  /// In ar, this message translates to:
  /// **'غلط'**
  String get staplesWrong;

  /// No description provided for @staplesConfirmed.
  ///
  /// In ar, this message translates to:
  /// **'قلت إنها صح'**
  String get staplesConfirmed;

  /// No description provided for @staplesRightSaid.
  ///
  /// In ar, this message translates to:
  /// **'تمام، سجلتها'**
  String get staplesRightSaid;

  /// No description provided for @staplesWrongTitle.
  ///
  /// In ar, this message translates to:
  /// **'العادة دي غلط؟'**
  String get staplesWrongTitle;

  /// No description provided for @staplesWrongBody.
  ///
  /// In ar, this message translates to:
  /// **'هنخبّيها ٣٠ يوم ومش هنقترح {item}. بعدها ممكن تظهر تاني، وتقدر ترجّعها في أي وقت.'**
  String staplesWrongBody(String item);

  /// No description provided for @staplesWrongYes.
  ///
  /// In ar, this message translates to:
  /// **'أيوه، غلط'**
  String get staplesWrongYes;

  /// No description provided for @staplesWrongSaid.
  ///
  /// In ar, this message translates to:
  /// **'تمام، خبّيتها ٣٠ يوم'**
  String get staplesWrongSaid;

  /// No description provided for @staplesUndo.
  ///
  /// In ar, this message translates to:
  /// **'تراجع'**
  String get staplesUndo;

  /// No description provided for @staplesMutedTitle.
  ///
  /// In ar, this message translates to:
  /// **'متخبّية مؤقتاً'**
  String get staplesMutedTitle;

  /// No description provided for @staplesMutedLine.
  ///
  /// In ar, this message translates to:
  /// **'{item}: ممكن ترجع تظهر من {date}'**
  String staplesMutedLine(String item, String date);

  /// No description provided for @staplesRestore.
  ///
  /// In ar, this message translates to:
  /// **'رجّعها'**
  String get staplesRestore;

  /// No description provided for @staplesRestored.
  ///
  /// In ar, this message translates to:
  /// **'رجّعتها'**
  String get staplesRestored;

  /// No description provided for @staplesNotSaved.
  ///
  /// In ar, this message translates to:
  /// **'ماتسجلتش. جرّب تاني.'**
  String get staplesNotSaved;

  /// No description provided for @twinTitle.
  ///
  /// In ar, this message translates to:
  /// **'حاجات تانية لاحظها زاد'**
  String get twinTitle;

  /// No description provided for @twinBody.
  ///
  /// In ar, this message translates to:
  /// **'من اللي متسجل عندك بس، والثقة بتقل لو العادة اتغيّرت.'**
  String get twinBody;

  /// No description provided for @twinEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش دليل كفاية.'**
  String get twinEmpty;

  /// No description provided for @twinConsumption.
  ///
  /// In ar, this message translates to:
  /// **'{item}: بيخلص منه حوالي {amount} في الأسبوع'**
  String twinConsumption(String item, String amount);

  /// No description provided for @twinWeekly.
  ///
  /// In ar, this message translates to:
  /// **'شرا البيت بيتكرر يوم {day}'**
  String twinWeekly(String day);

  /// No description provided for @twinSeason.
  ///
  /// In ar, this message translates to:
  /// **'صرف البقالة بيزيد حوالي {percent}% في {season, select, winter{الشتا} spring{الربيع} summer{الصيف} other{الخريف}}'**
  String twinSeason(String season, int percent);

  /// No description provided for @twinCommitment.
  ///
  /// In ar, this message translates to:
  /// **'دفعة شهرية متكررة: {name}، حوالي {amount}'**
  String twinCommitment(String name, String amount);

  /// No description provided for @twinTransport.
  ///
  /// In ar, this message translates to:
  /// **'{mode, select, fuel{بتدفع بنزين} ride{بتدفع لتاكسي أو تطبيق عربيات} other{بتدفع مواصلات عامة}} (حوالي {count} في الشهر)'**
  String twinTransport(String mode, int count);

  /// No description provided for @twinWhy.
  ///
  /// In ar, this message translates to:
  /// **'ليه: {evidence} في آخر {window} يوم، وآخر مرة {date}'**
  String twinWhy(String evidence, int window, String date);

  /// No description provided for @twinEvidenceUse.
  ///
  /// In ar, this message translates to:
  /// **'{count} مرات الكمية قلّت في المخزن'**
  String twinEvidenceUse(int count);

  /// No description provided for @twinEvidenceRepurchase.
  ///
  /// In ar, this message translates to:
  /// **'تقدير من {count} مرات شرا ورا بعض'**
  String twinEvidenceRepurchase(int count);

  /// No description provided for @twinEvidenceWeekly.
  ///
  /// In ar, this message translates to:
  /// **'{count} من {total} أيام شرا كانت في اليوم ده'**
  String twinEvidenceWeekly(int count, int total);

  /// No description provided for @twinEvidenceSeason.
  ///
  /// In ar, this message translates to:
  /// **'{count} سنين الموسم ده كان أعلى من المعتاد'**
  String twinEvidenceSeason(int count);

  /// No description provided for @twinEvidenceCommitment.
  ///
  /// In ar, this message translates to:
  /// **'{count} دفعات بينها شهر تقريباً'**
  String twinEvidenceCommitment(int count);

  /// No description provided for @twinEvidenceTransport.
  ///
  /// In ar, this message translates to:
  /// **'{count} أيام اتسجل فيها الصرف ده'**
  String twinEvidenceTransport(int count);

  /// No description provided for @twinWrongBody.
  ///
  /// In ar, this message translates to:
  /// **'هنخبّيها ٣٠ يوم. بعدها ممكن تظهر تاني، وتقدر ترجّعها في أي وقت.'**
  String get twinWrongBody;

  /// No description provided for @sleepDiscloseTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد يتعلّم مواعيد نومك؟'**
  String get sleepDiscloseTitle;

  /// No description provided for @sleepDiscloseBody.
  ///
  /// In ar, this message translates to:
  /// **'لو وافقت، موبايلك هيسجّل أوقات قفل وفتح الشاشة بالليل، وهو مقفول كمان، عشان زاد مايبعتش تنبيهات وإنت نايم. اللحظات دي بتفضل على موبايلك؛ اللي بيروح لسيرفر زاد ساعة النوم وساعة الصحيان وعدد الليالي بس. تقدر تقفله في أي وقت وساعتها بيتمسح اللي اتعلّمه.'**
  String get sleepDiscloseBody;

  /// No description provided for @adSheetWatch.
  ///
  /// In ar, this message translates to:
  /// **'شاهد إعلان وكمّل'**
  String get adSheetWatch;

  /// No description provided for @adSheetBody.
  ///
  /// In ar, this message translates to:
  /// **'إعلان واحد، وطلبك يتبعت لوحده من غير ما تعيده.'**
  String get adSheetBody;

  /// No description provided for @adSheetConfirming.
  ///
  /// In ar, this message translates to:
  /// **'بنأكد المكافأة، وبعدها نبعت طلبك…'**
  String get adSheetConfirming;

  /// No description provided for @adSheetLate.
  ///
  /// In ar, this message translates to:
  /// **'المكافأة لسه ما وصلتش لرصيدك.'**
  String get adSheetLate;

  /// No description provided for @adSheetCheckAgain.
  ///
  /// In ar, this message translates to:
  /// **'اتأكد تاني'**
  String get adSheetCheckAgain;

  /// No description provided for @adCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'شاهد إعلان وخد محاولات'**
  String get adCardTitle;

  /// No description provided for @adCardGives.
  ///
  /// In ar, this message translates to:
  /// **'الإعلان ده بيدّيك {reward}'**
  String adCardGives(String reward);

  /// No description provided for @adCardMore.
  ///
  /// In ar, this message translates to:
  /// **'شاهد أكتر، خد أكتر'**
  String get adCardMore;

  /// No description provided for @pricesPrivateRefused.
  ///
  /// In ar, this message translates to:
  /// **'سعر «{item}» مااتشاركش: أسعار الأدوية ومنتجات الصحة خاصة، ومابتتعرضش لحد.'**
  String pricesPrivateRefused(String item);

  /// No description provided for @familyLinksMeds.
  ///
  /// In ar, this message translates to:
  /// **'مين يشوف أدويتي'**
  String get familyLinksMeds;

  /// No description provided for @familyLinksMedsNote.
  ///
  /// In ar, this message translates to:
  /// **'محدش هيشوف غير اللي تفتحله بإيدك. بيشوف الاسم والجرعة والمواعيد بس، ولا مخزونك ولا صرفك. والدوا الخاص بيفضل خاص.'**
  String get familyLinksMedsNote;

  /// No description provided for @familyLinksMedsShared.
  ///
  /// In ar, this message translates to:
  /// **'أدوية اتفتحتلك'**
  String get familyLinksMedsShared;

  /// No description provided for @familyLinksMedsFrom.
  ///
  /// In ar, this message translates to:
  /// **'من {name}'**
  String familyLinksMedsFrom(String name);

  /// No description provided for @familyLinksMedsNone.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أدوية تتعرض لسه.'**
  String get familyLinksMedsNone;

  /// No description provided for @familyLinksMedsFor.
  ///
  /// In ar, this message translates to:
  /// **'لـ{name}'**
  String familyLinksMedsFor(String name);

  /// No description provided for @familyLinksSomeone.
  ///
  /// In ar, this message translates to:
  /// **'حد من البيت التاني'**
  String get familyLinksSomeone;

  /// No description provided for @urgentRelayTitle.
  ///
  /// In ar, this message translates to:
  /// **'لو نايم، بلّغ حد صاحي كمان بالعاجل'**
  String get urgentRelayTitle;

  /// No description provided for @urgentRelayNote.
  ///
  /// In ar, this message translates to:
  /// **'العاجل بس (جرعة أو ميعاد من غير تأكيد، ونداء طوارئ). بيوصلك زي ما هو، ونسخة لفرد صاحي من العيلة مسموح له يعرف.'**
  String get urgentRelayNote;

  /// No description provided for @urgentRelayFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش. جرّب تاني.'**
  String get urgentRelayFailed;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'العربيات'**
  String get carsTitle;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'زيت وكاوتش وبطارية وتأمين ورخصة، بالتاريخ وبالكيلومتر'**
  String get carsHint;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'عربيات متسجلة: {count}'**
  String carsStateCount(int count);

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'إضافة عربية'**
  String get carAdd;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'اسم العربية'**
  String get carName;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'قراءة العداد دلوقتي (كم)، اختياري'**
  String get carOdometer;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'العداد: {km} كم (يوم {date})'**
  String carReading(int km, String date);

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'العداد: {km} كم'**
  String carReadingNoDate(int km);

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'العداد مش متسجل'**
  String get carReadingUnknown;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'تحديث العداد'**
  String get carUpdateReading;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'حذف العربية'**
  String get carDelete;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'هتتمسح «{name}» وكل بنودها.'**
  String carDeleteConfirm(String name);

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'إضافة بند'**
  String get carAddTask;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'زيت المحرك'**
  String get carTaskOil;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'الكاوتش'**
  String get carTaskTyres;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'البطارية'**
  String get carTaskBattery;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'التأمين'**
  String get carTaskInsurance;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'الرخصة'**
  String get carTaskLicence;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'كل كام يوم، اختياري'**
  String get carIntervalDays;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'كل كام كيلو، اختياري'**
  String get carIntervalKm;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ آخر مرة (YYYY-MM-DD)، اختياري'**
  String get carLastDate;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'العداد وقت آخر مرة (كم)، اختياري'**
  String get carLastKm;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الانتهاء (YYYY-MM-DD)'**
  String get carDueDate;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'اتعملت النهاردة'**
  String get carDoneToday;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'العداد دلوقتي (كم)، من غيره مفيش تنبيه كيلومتر'**
  String get carDoneKm;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get carEdit;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get carSave;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get carCancel;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'ينتهي يوم {date}'**
  String carExpiresOn(String date);

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'انتهى يوم {date}'**
  String carExpiredOn(String date);

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'الميعاد يوم {date}'**
  String carDueOn(String date);

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'فات ميعاده يوم {date}'**
  String carWasDueOn(String date);

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'فاضل {left} كم على {due} كم، حسب آخر قراءة سجلتها ({reading} كم)'**
  String carKmLeft(int left, int due, int reading);

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'عدّى ميعاده ({due} كم)، حسب آخر قراءة سجلتها ({reading} كم)'**
  String carKmOver(int due, int reading);

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'تنبيه الكيلومتر محتاج العداد دلوقتي وعداد آخر مرة'**
  String get carKmNeeds;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'لسه مش معروف، سجّل بياناته'**
  String get carUnknown;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش، اتأكد من النت.'**
  String get carSaveFailed;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'بند العربية مش معروف'**
  String get guardReason_car_task_invalid;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'العربية دي مش متسجلة عندك'**
  String get guardReason_car_not_found;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'البند ده متسجل للعربية قبل كده'**
  String get guardReason_car_task_exists;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'الحقل ده مش بتاع البند ده'**
  String get guardReason_car_field_invalid;

  /// Car maintenance.
  ///
  /// In ar, this message translates to:
  /// **'العداد أو المسافة لازم رقم كيلومترات صحيح'**
  String get guardReason_km_invalid;

  /// No description provided for @pantryMergeAction.
  ///
  /// In ar, this message translates to:
  /// **'ده نفس صنف تاني؟ ادمجهم'**
  String get pantryMergeAction;

  /// No description provided for @pantryMergeTitle.
  ///
  /// In ar, this message translates to:
  /// **'«{item}» هو نفس إيه؟'**
  String pantryMergeTitle(String item);

  /// No description provided for @pantryMergeKeepTitle.
  ///
  /// In ar, this message translates to:
  /// **'تسمّيهم إيه؟'**
  String get pantryMergeKeepTitle;

  /// No description provided for @pantryMergeKeepBody.
  ///
  /// In ar, this message translates to:
  /// **'«{a}» و«{b}» هيبقوا صنف واحد في المخزن وقايمة الشرا، والكميات هتتجمع. مفيش رجوع بعد الدمج.'**
  String pantryMergeKeepBody(String a, String b);

  /// No description provided for @pantryMergeDone.
  ///
  /// In ar, this message translates to:
  /// **'اتدمجوا في «{item}»'**
  String pantryMergeDone(String item);

  /// No description provided for @pantryMergeFailed.
  ///
  /// In ar, this message translates to:
  /// **'الدمج مااتعملش. اتأكد من النت وجرّب تاني.'**
  String get pantryMergeFailed;

  /// No description provided for @pantryMergeNotSame.
  ///
  /// In ar, this message translates to:
  /// **'مش نفس المنتج'**
  String get pantryMergeNotSame;

  /// No description provided for @pantryMergeNotSameDone.
  ///
  /// In ar, this message translates to:
  /// **'تمام، مش هنسألك عنهم تاني'**
  String get pantryMergeNotSameDone;

  /// No description provided for @pantryMergeNotSameFailed.
  ///
  /// In ar, this message translates to:
  /// **'الإجابة مااتسجلتش. اتأكد من النت وجرّب تاني.'**
  String get pantryMergeNotSameFailed;

  /// No description provided for @notifShareTitle.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة اللي اتعلّمته من إشعاراتك'**
  String get notifShareTitle;

  /// No description provided for @notifShareNote.
  ///
  /// In ar, this message translates to:
  /// **'العناوين والمواعيد والعروض بس: من غير نص الإشعار ولا مبالغ ولا أكواد. من غير موافقتك محدش بيشوف حاجة.'**
  String get notifShareNote;

  /// No description provided for @notifShareAsk.
  ///
  /// In ar, this message translates to:
  /// **'تسمح لـ{name} يشوفها؟'**
  String notifShareAsk(String name);

  /// No description provided for @notifShareYes.
  ///
  /// In ar, this message translates to:
  /// **'اسمح'**
  String get notifShareYes;

  /// No description provided for @notifShareNo.
  ///
  /// In ar, this message translates to:
  /// **'لأ'**
  String get notifShareNo;

  /// No description provided for @notifShareAllowed.
  ///
  /// In ar, this message translates to:
  /// **'{name} بيشوفها'**
  String notifShareAllowed(String name);

  /// No description provided for @notifShareStop.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get notifShareStop;

  /// No description provided for @notifShareSaved.
  ///
  /// In ar, this message translates to:
  /// **'اتحفظ اختيارك.'**
  String get notifShareSaved;

  /// No description provided for @notifShareFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش. جرّب تاني.'**
  String get notifShareFailed;

  /// No description provided for @notifShareItemsTitle.
  ///
  /// In ar, this message translates to:
  /// **'من إشعاراته (شاركها معاك)'**
  String get notifShareItemsTitle;

  /// No description provided for @notifShareSomeone.
  ///
  /// In ar, this message translates to:
  /// **'حد من العيلة'**
  String get notifShareSomeone;

  /// No description provided for @familyPantryAlertHint.
  ///
  /// In ar, this message translates to:
  /// **'لما زاد ينبّهه إن حاجة ناقصة، هيوصلك سطر بالأصناف في الإشعارات.'**
  String get familyPantryAlertHint;

  /// No description provided for @familyPantryOpenNotifications.
  ///
  /// In ar, this message translates to:
  /// **'افتح الإشعارات'**
  String get familyPantryOpenNotifications;

  /// No description provided for @familyReportPantry.
  ///
  /// In ar, this message translates to:
  /// **'نواقص المخزون: بتوصلك في الإشعارات'**
  String get familyReportPantry;

  /// No description provided for @familySharePantry.
  ///
  /// In ar, this message translates to:
  /// **'المخزون'**
  String get familySharePantry;

  /// No description provided for @familyShareAskPantry.
  ///
  /// In ar, this message translates to:
  /// **'{name} عايز يعرف مخزون بيتك (موجود ولا ناقص) ويوصله تنبيه لما حاجة تنقص'**
  String familyShareAskPantry(String name);

  /// A weekday's short name under a chart bar; d1 (Monday) .. d7 (Sunday), DateTime.weekday.
  ///
  /// In ar, this message translates to:
  /// **'{day, select, d1{اتنين} d2{تلات} d3{أربع} d4{خميس} d5{جمعة} d6{سبت} d7{حد} other{}}'**
  String weekdayShort(String day);

  /// School timetable card: the week could not be read (not a save failure).
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أحمّل جدول المدرسة'**
  String get schoolLoadFailed;

  /// Button: read again after a failed load.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تاني'**
  String get commonRetry;

  /// A screen whose read failed or timed out.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أحمّل'**
  String get loadFailedTitle;

  /// Under loadFailedTitle.
  ///
  /// In ar, this message translates to:
  /// **'اتأكد من النت وجرّب تاني.'**
  String get loadFailedBody;

  /// No description provided for @traitPromptTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحب مسؤول العيلة يشوف سماتك؟'**
  String get traitPromptTitle;

  /// No description provided for @traitPromptBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيستنتج حاجات من بياناتك إنت، ومحدش غيرك شايفها. تقدر توافق إن مسؤول العيلة يشوفها، أو تسيبها خاصة. وتغيّر رأيك من صفحتك في العيلة.'**
  String get traitPromptBody;

  /// No description provided for @traitPromptKeep.
  ///
  /// In ar, this message translates to:
  /// **'خليها خاصة'**
  String get traitPromptKeep;

  /// No description provided for @traitCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'السمات'**
  String get traitCardTitle;

  /// No description provided for @traitCardPrivate.
  ///
  /// In ar, this message translates to:
  /// **'محسوبة من بياناتك إنت، ومحدش غيرك شايف المستنتج منها غير لو وافقت.'**
  String get traitCardPrivate;

  /// No description provided for @traitCardShared.
  ///
  /// In ar, this message translates to:
  /// **'إنت وافقت إن مسؤول العيلة يشوف اللي تحت.'**
  String get traitCardShared;

  /// No description provided for @traitCardSharedWithYou.
  ///
  /// In ar, this message translates to:
  /// **'اللي تحت وافق إنك تشوف المستنتج من بياناته.'**
  String get traitCardSharedWithYou;

  /// No description provided for @traitCardMinor.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أي استنتاج للأطفال. اللي هنا هو اللي اتكتب بالإيد بس.'**
  String get traitCardMinor;

  /// No description provided for @traitCardNoAccount.
  ///
  /// In ar, this message translates to:
  /// **'مالوش حساب، فمفيش استنتاج. اللي هنا هو اللي اتكتب بس.'**
  String get traitCardNoAccount;

  /// No description provided for @traitCardStopped.
  ///
  /// In ar, this message translates to:
  /// **'وقفت الاستنتاج عنك.'**
  String get traitCardStopped;

  /// No description provided for @traitCardNotApproved.
  ///
  /// In ar, this message translates to:
  /// **'مفيش حاجة مستنتجة هتظهر لك غير لو وافق من حسابه.'**
  String get traitCardNotApproved;

  /// No description provided for @traitCardEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش حاجة.'**
  String get traitCardEmpty;

  /// No description provided for @traitCardAdd.
  ///
  /// In ar, this message translates to:
  /// **'ضيف معلومة'**
  String get traitCardAdd;

  /// No description provided for @traitCardAddHint.
  ///
  /// In ar, this message translates to:
  /// **'مثلاً: بيحب الأكل من غير شطة'**
  String get traitCardAddHint;

  /// No description provided for @traitCardSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get traitCardSave;

  /// No description provided for @traitCardDelete.
  ///
  /// In ar, this message translates to:
  /// **'امسح المعلومة'**
  String get traitCardDelete;

  /// No description provided for @traitCardApprove.
  ///
  /// In ar, this message translates to:
  /// **'خلّي مسؤول العيلة يشوفها'**
  String get traitCardApprove;

  /// No description provided for @traitCardUnshare.
  ///
  /// In ar, this message translates to:
  /// **'بطّل المشاركة'**
  String get traitCardUnshare;

  /// No description provided for @traitCardStop.
  ///
  /// In ar, this message translates to:
  /// **'وقّف الاستنتاج'**
  String get traitCardStop;

  /// No description provided for @traitCardResume.
  ///
  /// In ar, this message translates to:
  /// **'شغّل الاستنتاج تاني'**
  String get traitCardResume;

  /// No description provided for @traitCardSpending.
  ///
  /// In ar, this message translates to:
  /// **'صرف متكرر على «{category}» ({share}% من المرات)'**
  String traitCardSpending(String category, int share);

  /// No description provided for @traitCardInterest.
  ///
  /// In ar, this message translates to:
  /// **'بيتكرر على «{name}»'**
  String traitCardInterest(String name);

  /// No description provided for @traitCardCommitment.
  ///
  /// In ar, this message translates to:
  /// **'التزام متكرر: {title} ({recurrence, select, monthly{شهري} quarterly{كل ٣ شهور} yearly{سنوي} other{متكرر}})'**
  String traitCardCommitment(String title, String recurrence);

  /// No description provided for @traitCardSubscription.
  ///
  /// In ar, this message translates to:
  /// **'مشترك في {title}'**
  String traitCardSubscription(String title);

  /// No description provided for @traitCardAppointment.
  ///
  /// In ar, this message translates to:
  /// **'ميعاد متكرر: {title} ({recurrence, select, daily{يومي} weekly{أسبوعي} monthly{شهري} other{متكرر}})'**
  String traitCardAppointment(String title, String recurrence);

  /// No description provided for @traitCardSource.
  ///
  /// In ar, this message translates to:
  /// **'{source, select, you{إنت كتبتها} member{كتبها بنفسه} holder{من مسؤول العيلة} said{قلتها لزاد في الشات} transactions{من المصاريف} obligations{من الالتزامات} subscriptions{من الاشتراكات} appointments{من المواعيد} other{مصدر تاني}}'**
  String traitCardSource(String source);

  /// No description provided for @traitCardFrom.
  ///
  /// In ar, this message translates to:
  /// **'{source} · {date}'**
  String traitCardFrom(String source, String date);

  /// No description provided for @navMenu.
  ///
  /// In ar, this message translates to:
  /// **'القائمة'**
  String get navMenu;

  /// No description provided for @supportAgentLine.
  ///
  /// In ar, this message translates to:
  /// **'موظف الدعم: {body}'**
  String supportAgentLine(String body);

  /// No description provided for @supportLiveStarted.
  ///
  /// In ar, this message translates to:
  /// **'حوّلتك لموظف دعم. اكتب رسالتك هنا وهتوصله، ورده هيظهر هنا.'**
  String get supportLiveStarted;

  /// No description provided for @supportLiveFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أحولك دلوقتي — جرّب تاني كمان شوية.'**
  String get supportLiveFailed;

  /// No description provided for @supportLiveSendFailed.
  ///
  /// In ar, this message translates to:
  /// **'رسالتك ماوصلتش — ابعتها تاني.'**
  String get supportLiveSendFailed;

  /// No description provided for @supportLiveNow.
  ///
  /// In ar, this message translates to:
  /// **'بتتكلم دلوقتي مع موظف دعم'**
  String get supportLiveNow;

  /// No description provided for @supportLiveEnd.
  ///
  /// In ar, this message translates to:
  /// **'إنهاء المحادثة'**
  String get supportLiveEnd;

  /// No description provided for @supportLiveAsk.
  ///
  /// In ar, this message translates to:
  /// **'موظف دلوقتي'**
  String get supportLiveAsk;

  /// No description provided for @custodyTitle.
  ///
  /// In ar, this message translates to:
  /// **'جدول الإقامة'**
  String get custodyTitle;

  /// No description provided for @custodyNote.
  ///
  /// In ar, this message translates to:
  /// **'البيت التاني لازم يوافق قبل ما الجدول يشتغل. وأي بيت يقدر يوقفه.'**
  String get custodyNote;

  /// No description provided for @custodyPropose.
  ///
  /// In ar, this message translates to:
  /// **'اقترح جدول'**
  String get custodyPropose;

  /// No description provided for @custodyEdit.
  ///
  /// In ar, this message translates to:
  /// **'اقترح تعديل'**
  String get custodyEdit;

  /// No description provided for @custodyOtherHome.
  ///
  /// In ar, this message translates to:
  /// **'البيت التاني'**
  String get custodyOtherHome;

  /// No description provided for @custodyTodayOurs.
  ///
  /// In ar, this message translates to:
  /// **'{child} النهارده في بيتنا'**
  String custodyTodayOurs(String child);

  /// No description provided for @custodyTodayAt.
  ///
  /// In ar, this message translates to:
  /// **'{child} النهارده عند {home}'**
  String custodyTodayAt(String child, String home);

  /// No description provided for @custodyNextOurs.
  ///
  /// In ar, this message translates to:
  /// **'التسليم الجاي لبيتنا: {when}'**
  String custodyNextOurs(String when);

  /// No description provided for @custodyNextTheirs.
  ///
  /// In ar, this message translates to:
  /// **'التسليم الجاي للبيت التاني: {when}'**
  String custodyNextTheirs(String when);

  /// No description provided for @custodyZone.
  ///
  /// In ar, this message translates to:
  /// **'بتوقيت {zone}'**
  String custodyZone(String zone);

  /// No description provided for @custodyWaitingMine.
  ///
  /// In ar, this message translates to:
  /// **'مستني موافقة البيت التاني'**
  String get custodyWaitingMine;

  /// No description provided for @custodyWaitingTheirs.
  ///
  /// In ar, this message translates to:
  /// **'البيت التاني اقترح جدول لـ{child}'**
  String custodyWaitingTheirs(String child);

  /// No description provided for @custodyOldStays.
  ///
  /// In ar, this message translates to:
  /// **'الجدول المعتمد شغال لحد ما التعديل يتوافق عليه.'**
  String get custodyOldStays;

  /// No description provided for @custodyApprove.
  ///
  /// In ar, this message translates to:
  /// **'موافق'**
  String get custodyApprove;

  /// No description provided for @custodyDecline.
  ///
  /// In ar, this message translates to:
  /// **'ارفض'**
  String get custodyDecline;

  /// No description provided for @custodyStop.
  ///
  /// In ar, this message translates to:
  /// **'وقّف الجدول'**
  String get custodyStop;

  /// No description provided for @custodyStopAsk.
  ///
  /// In ar, this message translates to:
  /// **'توقف جدول {child}؟ هيقف للبيتين.'**
  String custodyStopAsk(String child);

  /// No description provided for @custodyMessageCoparent.
  ///
  /// In ar, this message translates to:
  /// **'ابعت للوالد التاني عن {child}'**
  String custodyMessageCoparent(String child);

  /// No description provided for @custodyWhichHome.
  ///
  /// In ar, this message translates to:
  /// **'مع أنهي بيت؟'**
  String get custodyWhichHome;

  /// No description provided for @custodyChild.
  ///
  /// In ar, this message translates to:
  /// **'الطفل'**
  String get custodyChild;

  /// No description provided for @custodyChildTyped.
  ///
  /// In ar, this message translates to:
  /// **'هكتب الاسم'**
  String get custodyChildTyped;

  /// No description provided for @custodyChildName.
  ///
  /// In ar, this message translates to:
  /// **'اسم الطفل'**
  String get custodyChildName;

  /// No description provided for @custodyWeek.
  ///
  /// In ar, this message translates to:
  /// **'أسبوع'**
  String get custodyWeek;

  /// No description provided for @custodyTwoWeeks.
  ///
  /// In ar, this message translates to:
  /// **'أسبوعين'**
  String get custodyTwoWeeks;

  /// No description provided for @custodyDaysHint.
  ///
  /// In ar, this message translates to:
  /// **'دوس على اليوم عشان تبدّله. لازم يوم على الأقل لكل بيت.'**
  String get custodyDaysHint;

  /// No description provided for @custodyWeekOf.
  ///
  /// In ar, this message translates to:
  /// **'أسبوع {date}'**
  String custodyWeekOf(String date);

  /// No description provided for @custodyDayOurs.
  ///
  /// In ar, this message translates to:
  /// **'{day} · عندنا'**
  String custodyDayOurs(String day);

  /// No description provided for @custodyDayTheirs.
  ///
  /// In ar, this message translates to:
  /// **'{day} · عندهم'**
  String custodyDayTheirs(String day);

  /// No description provided for @custodyHandover.
  ///
  /// In ar, this message translates to:
  /// **'ميعاد التسليم: {time}'**
  String custodyHandover(String time);

  /// No description provided for @custodyTimezone.
  ///
  /// In ar, this message translates to:
  /// **'المنطقة الزمنية'**
  String get custodyTimezone;

  /// No description provided for @custodySend.
  ///
  /// In ar, this message translates to:
  /// **'ابعت الاقتراح'**
  String get custodySend;

  /// No description provided for @custodyStale.
  ///
  /// In ar, this message translates to:
  /// **'الاقتراح اتغيّر. شوف آخر نسخة.'**
  String get custodyStale;

  /// No description provided for @custodyChildExists.
  ///
  /// In ar, this message translates to:
  /// **'الطفل ده عنده جدول بالفعل.'**
  String get custodyChildExists;

  /// No description provided for @custodyFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماتمّتش. جرّبوا تاني.'**
  String get custodyFailed;

  /// No description provided for @custodyDelegate.
  ///
  /// In ar, this message translates to:
  /// **'فوّض البيت التاني مؤقتاً'**
  String get custodyDelegate;

  /// No description provided for @custodyDelegateUntil.
  ///
  /// In ar, this message translates to:
  /// **'التفويض لآخر أنهي يوم؟'**
  String get custodyDelegateUntil;

  /// No description provided for @custodyDelegatedOurs.
  ///
  /// In ar, this message translates to:
  /// **'المسؤولية متفوّضة لبيتنا لآخر {date}'**
  String custodyDelegatedOurs(String date);

  /// No description provided for @custodyDelegatedTheirs.
  ///
  /// In ar, this message translates to:
  /// **'المسؤولية متفوّضة للبيت التاني لآخر {date}'**
  String custodyDelegatedTheirs(String date);

  /// No description provided for @custodyDelegationWaiting.
  ///
  /// In ar, this message translates to:
  /// **'مستني البيت التاني يقبل التفويض لآخر {date}'**
  String custodyDelegationWaiting(String date);

  /// No description provided for @custodyDelegationAsk.
  ///
  /// In ar, this message translates to:
  /// **'البيت التاني عايز يفوّضكم بمسؤولية {child} لآخر {date}'**
  String custodyDelegationAsk(String child, String date);

  /// No description provided for @custodyDelegationAccept.
  ///
  /// In ar, this message translates to:
  /// **'أقبل التفويض'**
  String get custodyDelegationAccept;

  /// No description provided for @custodyDelegationDecline.
  ///
  /// In ar, this message translates to:
  /// **'أرفض التفويض'**
  String get custodyDelegationDecline;

  /// No description provided for @custodyDelegationEnd.
  ///
  /// In ar, this message translates to:
  /// **'أنهِ التفويض'**
  String get custodyDelegationEnd;

  /// No description provided for @custodyDelegationWithdraw.
  ///
  /// In ar, this message translates to:
  /// **'اسحب التفويض'**
  String get custodyDelegationWithdraw;

  /// No description provided for @custodyDelegateNotYours.
  ///
  /// In ar, this message translates to:
  /// **'التفويض من البيت المسؤول دلوقتي بس.'**
  String get custodyDelegateNotYours;

  /// Introduce-yourself: the optional car question (zad_customer_profile.has_car).
  ///
  /// In ar, this message translates to:
  /// **'عندكم عربية؟'**
  String get introCarQuestion;

  /// Introduce-yourself: yes, there is a car.
  ///
  /// In ar, this message translates to:
  /// **'أيوه'**
  String get introCarYes;

  /// Introduce-yourself: no car.
  ///
  /// In ar, this message translates to:
  /// **'لأ'**
  String get introCarNo;

  /// No description provided for @scanBankDayQuestion.
  ///
  /// In ar, this message translates to:
  /// **'{amount} من {merchant} يوم {day}: الفاتورة دي هي خصم البنك ده؟'**
  String scanBankDayQuestion(String amount, String merchant, String day);

  /// No description provided for @scanStockOnlySame.
  ///
  /// In ar, this message translates to:
  /// **'المخزن بس (نفس الدفعة)'**
  String get scanStockOnlySame;

  /// No description provided for @scanStockAndExpense.
  ///
  /// In ar, this message translates to:
  /// **'المخزن + مصروف'**
  String get scanStockAndExpense;

  /// No description provided for @cashLeftRecorded.
  ///
  /// In ar, this message translates to:
  /// **'اتسجّل، فاضل معاك {amount} كاش'**
  String cashLeftRecorded(String amount);

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'أمان وخصوصية بيتك'**
  String get discPrivacyTitle;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'بيتك أمانة: إزاي بياناتك محمية'**
  String get discPrivacySubtitle;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'بياناتك معزولة عن أي بيت تاني.'**
  String get discPrivacyIsolated;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'مشفّرة وهي في الطريق بين موبايلك والسيرفر.'**
  String get discPrivacyTransit;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'أي مشاركة مقفولة لحد ما إنت تفتحها.'**
  String get discPrivacySharing;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'مابنبيعش بياناتك لحد.'**
  String get discPrivacyNoSale;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'تنزّلها أو تمسحها وقت ما تحب.'**
  String get discPrivacyControl;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'التنزيل ومسح الحساب موجودين في «حسابي».'**
  String get discPrivacyWhere;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'سياسة الخصوصية كاملة'**
  String get discPrivacyFull;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'جرّب'**
  String get discTry;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'جولة سريعة في زاد'**
  String get discTourTitle;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'أهم ٤ حاجات في دقيقة'**
  String get discTourSubtitle;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'ابعت أي حاجة'**
  String get discTourChat;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'صورة فاتورة، رسالة بنك، فويس أو سؤال، من نفس الخانة.'**
  String get discTourChatBody;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'مصاريف ومخزون البيت'**
  String get discTourHome;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'تعرف عندك إيه، وإيه قرب يخلص، وصرفت كام.'**
  String get discTourHomeBody;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'صحة ودوا العيلة'**
  String get discTourHealth;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'مواعيد الجرعات وتنبيه قبل ما الدوا يخلص.'**
  String get discTourHealthBody;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'عروض وتوفير'**
  String get discTourOffers;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'عروض على اللي بيتك محتاجه.'**
  String get discTourOffersBody;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'أقدر أعمل إيه؟'**
  String get discWhatCanI;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'ابعت أي حاجة هنا (صورة، فويس، رسالة بنك، أو سؤال) وأنا أرتبها في مكانها.'**
  String get discSendAnything;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'🔒 بياناتك معزولة عن أي بيت تاني، وأي مشاركة مقفولة لحد ما تفتحها.'**
  String get discWelcomeSafety;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'جرّب تسجّل مصروف'**
  String get discButtonExpense;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'جولة سريعة'**
  String get discButtonTour;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'صرفت ٥٠ على المواصلات'**
  String get discExampleExpense;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'ضيف لبن وعيش لقايمة التسوق'**
  String get discExampleShopping;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'فكّرني بدوا الضغط كل يوم ٩ الصبح'**
  String get discExampleMedicine;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'أطبخ إيه من اللي عندي؟'**
  String get discExampleMeal;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'عندي ميعاد دكتور الخميس ٦ المغرب'**
  String get discExampleAppointment;

  /// Discovery (item 59).
  ///
  /// In ar, this message translates to:
  /// **'صرفت كام الشهر ده؟'**
  String get discExampleMonth;

  /// Guard: not worth an interruption.
  ///
  /// In ar, this message translates to:
  /// **'ماكنتش متأكد إنها تستاهل أقاطعك'**
  String get heldReasonLowValue;

  /// Guard: waiting for Maghrib.
  ///
  /// In ar, this message translates to:
  /// **'استنيت لحد المغرب وإنت صايم'**
  String get heldReasonFasting;

  /// Spending fingerprint: usual grocery store.
  ///
  /// In ar, this message translates to:
  /// **'أغلب مشتريات البقالة من {name} ({percent}% من أيام الشرا)'**
  String twinSpendStore(String name, int percent);

  /// Weak spot: repeated small payments.
  ///
  /// In ar, this message translates to:
  /// **'مبالغ صغيرة بتتكرر عند {name}: حوالي {amount} في الشهر'**
  String twinSpendSmall(String name, String amount);

  /// Weak spot: a heavy spending weekday.
  ///
  /// In ar, this message translates to:
  /// **'الصرف بيعلى يوم {day}: {percent}% من المصاريف اليومية'**
  String twinSpendDay(String day, int percent);

  /// Evidence behind a spending fingerprint.
  ///
  /// In ar, this message translates to:
  /// **'اتسجل صرف في {count} أيام'**
  String twinEvidenceSpend(int count);

  /// Food tastes card title.
  ///
  /// In ar, this message translates to:
  /// **'الأكل: بيحب ومابيحبش'**
  String get tasteTitle;

  /// Food tastes card explanation.
  ///
  /// In ar, this message translates to:
  /// **'بتتراعى في اقتراحات الأكل بس، من غير أسماء. مفيش أكل ممنوع.'**
  String get tasteBody;

  /// No tastes yet.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش حاجة متسجلة.'**
  String get tasteEmpty;

  /// Tastes read failed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أقرا الأذواق دلوقتي.'**
  String get tasteFailed;

  /// A liked food.
  ///
  /// In ar, this message translates to:
  /// **'بيحب: {item}'**
  String tasteLikes(String item);

  /// A disliked food.
  ///
  /// In ar, this message translates to:
  /// **'مش على ذوقه: {item}'**
  String tasteDislikes(String item);

  /// Add a liked food.
  ///
  /// In ar, this message translates to:
  /// **'ضيف أكلة محبوبة'**
  String get tasteAddLike;

  /// Add a disliked food.
  ///
  /// In ar, this message translates to:
  /// **'ضيف أكلة مش على الذوق'**
  String get tasteAddDislike;

  /// Food name hint.
  ///
  /// In ar, this message translates to:
  /// **'مثلاً: ملوخية'**
  String get tasteHint;

  /// E50: Glucose and insulin
  ///
  /// In ar, this message translates to:
  /// **'السكر والأنسولين'**
  String get glTitle;

  /// E50: Zad is not a medical device and does not replace your doctor or emergency servic
  ///
  /// In ar, this message translates to:
  /// **'زاد مش جهاز طبي ومش بديل عن الدكتور أو الطوارئ.'**
  String get glNotMedical;

  /// E50: Record your readings and doses. Zad watches them with you, alerts you at the lim
  ///
  /// In ar, this message translates to:
  /// **'سجّل قياساتك وجرعاتك، وزاد يراقب معاك وينبهك على الحدود اللي دكتورك قالها، ويجهز البيانات للدكتور. زاد مابيشخّصش ومابيقترحش جرعة.'**
  String get glIntro;

  /// E50: Turn tracking on
  ///
  /// In ar, this message translates to:
  /// **'شغّل المتابعة'**
  String get glTurnOn;

  /// E50: Turn tracking off
  ///
  /// In ar, this message translates to:
  /// **'اقفل المتابعة'**
  String get glTurnOff;

  /// E50: Turn tracking off? Your records stay, and nobody but you can see them.
  ///
  /// In ar, this message translates to:
  /// **'تقفل المتابعة؟ اللي سجلته بيفضل، ومحدش هيشوفه غيرك.'**
  String get glTurnOffAsk;

  /// E50: Your guardian turns this on and sets it up.
  ///
  /// In ar, this message translates to:
  /// **'ولي أمرك هو اللي يشغّل المتابعة ويظبطها.'**
  String get glGuardianOnly;

  /// E50: First choose your meter's unit (mg/dL or mmol/L) in settings.
  ///
  /// In ar, this message translates to:
  /// **'اختار وحدة جهازك (mg/dL أو mmol/L) من الإعدادات الأول.'**
  String get glChooseUnit;

  /// E50: The danger alert is not working. Enter the low and high limits your doctor gave
  ///
  /// In ar, this message translates to:
  /// **'تنبيه الخطر مش شغال. دخّل حد الواطي وحد العالي زي ما دكتورك قال.'**
  String get glAlertOff;

  /// E50: Add reading
  ///
  /// In ar, this message translates to:
  /// **'سجّل قياس'**
  String get glAddReading;

  /// E50: Add dose
  ///
  /// In ar, this message translates to:
  /// **'سجّل جرعة'**
  String get glAddDose;

  /// E50: I ate
  ///
  /// In ar, this message translates to:
  /// **'أكلت'**
  String get glAte;

  /// Shown after the I-ate button saved the meal
  ///
  /// In ar, this message translates to:
  /// **'اتسجّل إنك أكلت.'**
  String get glAteSaved;

  /// 9.3: title of the house workload card in the family tasks tab
  ///
  /// In ar, this message translates to:
  /// **'اللي شال البيت الأسبوع ده'**
  String get choreLoadTitle;

  /// 9.3: one member: chores finished in the last 7 days and chores still open
  ///
  /// In ar, this message translates to:
  /// **'{done} خلصت · {open} لسه'**
  String choreLoadRow(String done, String open);

  /// E50: Readings
  ///
  /// In ar, this message translates to:
  /// **'القياسات'**
  String get glReadings;

  /// E50: Doses
  ///
  /// In ar, this message translates to:
  /// **'الجرعات'**
  String get glDoses;

  /// E50: No readings yet.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش قياسات.'**
  String get glNoReadings;

  /// E50: No doses yet.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش جرعات.'**
  String get glNoDoses;

  /// E50: Insulin from your prescription
  ///
  /// In ar, this message translates to:
  /// **'الأنسولين من الروشتة'**
  String get glRegimen;

  /// E50: Add insulin from the prescription
  ///
  /// In ar, this message translates to:
  /// **'ضيف أنسولين من الروشتة'**
  String get glAddRegimen;

  /// E50: Type what your prescription says, as it is. Zad never calculates or changes a nu
  ///
  /// In ar, this message translates to:
  /// **'اكتب اللي في روشتتك زي ما هو. زاد مابيحسبش ولا بيغيّر أي رقم.'**
  String get glFromPrescription;

  /// E50: Meal-time
  ///
  /// In ar, this message translates to:
  /// **'قبل الأكل'**
  String get glKindMeal;

  /// E50: Long-acting
  ///
  /// In ar, this message translates to:
  /// **'طويل المفعول'**
  String get glKindLong;

  /// E50: Insulin name
  ///
  /// In ar, this message translates to:
  /// **'اسم الأنسولين'**
  String get glInsulinName;

  /// E50: Units on the prescription
  ///
  /// In ar, this message translates to:
  /// **'الوحدات في الروشتة'**
  String get glPrescribedUnits;

  /// E50: Add a time
  ///
  /// In ar, this message translates to:
  /// **'ضيف ميعاد'**
  String get glAddTime;

  /// E50: Pen or vial opened on
  ///
  /// In ar, this message translates to:
  /// **'القلم أو الفيال اتفتح يوم'**
  String get glPenOpened;

  /// E50: Days it keeps once opened (from the leaflet)
  ///
  /// In ar, this message translates to:
  /// **'صلاحيته بعد الفتح بالأيام (من النشرة)'**
  String get glPenValidDays;

  /// E50: {name}: the period you entered after opening has passed. Check the leaflet or as
  ///
  /// In ar, this message translates to:
  /// **'{name}: عدّت المدة اللي كتبتها بعد فتح القلم. راجع النشرة أو الصيدلي.'**
  String glPenExpired(String name);

  /// E50: Pen until {date}
  ///
  /// In ar, this message translates to:
  /// **'القلم لحد {date}'**
  String glPenUntil(String date);

  /// E50: Units you actually took
  ///
  /// In ar, this message translates to:
  /// **'الوحدات اللي أخدتها فعلاً'**
  String get glUnitsTaken;

  /// E50: {units} units
  ///
  /// In ar, this message translates to:
  /// **'{units} وحدة'**
  String glUnitsCount(String units);

  /// E50: Enter the number of units.
  ///
  /// In ar, this message translates to:
  /// **'اكتب عدد الوحدات.'**
  String get glUnitsInvalid;

  /// E50: Injection site
  ///
  /// In ar, this message translates to:
  /// **'مكان الحقن'**
  String get glSite;

  /// E50: Last site you recorded: {site}
  ///
  /// In ar, this message translates to:
  /// **'آخر مكان سجلته: {site}'**
  String glLastSite(String site);

  /// E50: Abdomen, left
  ///
  /// In ar, this message translates to:
  /// **'البطن شمال'**
  String get glSiteAbdomenLeft;

  /// E50: Abdomen, right
  ///
  /// In ar, this message translates to:
  /// **'البطن يمين'**
  String get glSiteAbdomenRight;

  /// E50: Left thigh
  ///
  /// In ar, this message translates to:
  /// **'الفخذ الشمال'**
  String get glSiteThighLeft;

  /// E50: Right thigh
  ///
  /// In ar, this message translates to:
  /// **'الفخذ اليمين'**
  String get glSiteThighRight;

  /// E50: Left arm
  ///
  /// In ar, this message translates to:
  /// **'الدراع الشمال'**
  String get glSiteArmLeft;

  /// E50: Right arm
  ///
  /// In ar, this message translates to:
  /// **'الدراع اليمين'**
  String get glSiteArmRight;

  /// E50: Buttock, left
  ///
  /// In ar, this message translates to:
  /// **'الأرداف شمال'**
  String get glSiteButtockLeft;

  /// E50: Buttock, right
  ///
  /// In ar, this message translates to:
  /// **'الأرداف يمين'**
  String get glSiteButtockRight;

  /// E50: You recorded a dose {minutes} minutes ago. Are you sure?
  ///
  /// In ar, this message translates to:
  /// **'سجّلت جرعة من {minutes} دقيقة، متأكد؟'**
  String glDuplicate(int minutes);

  /// E50: Reading
  ///
  /// In ar, this message translates to:
  /// **'الرقم'**
  String get glValue;

  /// E50: Type the number as the meter shows it.
  ///
  /// In ar, this message translates to:
  /// **'اكتب الرقم زي ما هو على الجهاز.'**
  String get glValueInvalid;

  /// E50: {value} {unit} is outside the usual range. Is that what the meter shows?
  ///
  /// In ar, this message translates to:
  /// **'{value} {unit} رقم بره المعتاد. هو ده اللي على الجهاز؟'**
  String glUnusual(String value, String unit);

  /// E50: Fasting
  ///
  /// In ar, this message translates to:
  /// **'صايم'**
  String get glCtxFasting;

  /// E50: Before a meal
  ///
  /// In ar, this message translates to:
  /// **'قبل الأكل'**
  String get glCtxBeforeMeal;

  /// E50: After a meal
  ///
  /// In ar, this message translates to:
  /// **'بعد الأكل'**
  String get glCtxAfterMeal;

  /// E50: Bedtime
  ///
  /// In ar, this message translates to:
  /// **'قبل النوم'**
  String get glCtxBedtime;

  /// E50: Other
  ///
  /// In ar, this message translates to:
  /// **'وقت تاني'**
  String get glCtxOther;

  /// E50: Confirm the reading
  ///
  /// In ar, this message translates to:
  /// **'أكّد القراءة'**
  String get glConfirmPhotoTitle;

  /// E50: Check the number, unit and time against the meter. Nothing is saved until you co
  ///
  /// In ar, this message translates to:
  /// **'راجع الرقم والوحدة والوقت على الجهاز. مش هيتحفظ غير لما تأكد.'**
  String get glConfirmPhotoBody;

  /// E50: Yes, save
  ///
  /// In ar, this message translates to:
  /// **'أيوه، احفظ'**
  String get glConfirmSave;

  /// E50: Save
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get glSave;

  /// E50: Cancel
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get glCancel;

  /// E50: Yes
  ///
  /// In ar, this message translates to:
  /// **'أيوه'**
  String get glYes;

  /// E50: No
  ///
  /// In ar, this message translates to:
  /// **'لأ'**
  String get glNo;

  /// E50: Delete
  ///
  /// In ar, this message translates to:
  /// **'امسح'**
  String get glRemove;

  /// E50: Delete this record?
  ///
  /// In ar, this message translates to:
  /// **'تمسح التسجيل ده؟'**
  String get glRemoveAsk;

  /// E50: Clear date
  ///
  /// In ar, this message translates to:
  /// **'شيل التاريخ'**
  String get glClear;

  /// E50: Not set
  ///
  /// In ar, this message translates to:
  /// **'مش محدد'**
  String get glNotSet;

  /// E50: Not saved. Check your connection and try again.
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش. اتأكد من النت وجرّب تاني.'**
  String get glSaveFailed;

  /// E50: Could not read the data right now.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أقرا البيانات دلوقتي.'**
  String get glLoadFailed;

  /// E50: This is the copy kept on your phone.
  ///
  /// In ar, this message translates to:
  /// **'دي النسخة اللي على الموبايل.'**
  String get glOfflineCopy;

  /// E50: Tracking settings
  ///
  /// In ar, this message translates to:
  /// **'إعدادات المتابعة'**
  String get glSettings;

  /// E50: Meter unit
  ///
  /// In ar, this message translates to:
  /// **'وحدة الجهاز'**
  String get glUnit;

  /// E50: Take the limits from your doctor. Zad does not set numbers of its own.
  ///
  /// In ar, this message translates to:
  /// **'الحدود تتاخد من دكتورك. زاد مابيحطش أرقام من عنده.'**
  String get glLimitsFromDoctor;

  /// E50: Dangerous low limit
  ///
  /// In ar, this message translates to:
  /// **'حد الهبوط الخطر'**
  String get glLowLimit;

  /// E50: Dangerous high limit
  ///
  /// In ar, this message translates to:
  /// **'حد الارتفاع الخطر'**
  String get glHighLimit;

  /// E50: My doctor's instructions for a low or a high
  ///
  /// In ar, this message translates to:
  /// **'تعليمات دكتوري وقت الهبوط أو الارتفاع'**
  String get glDoctorInstructions;

  /// E50: Doctor's number
  ///
  /// In ar, this message translates to:
  /// **'رقم الدكتور'**
  String get glDoctorPhone;

  /// E50: Emergency number
  ///
  /// In ar, this message translates to:
  /// **'رقم الطوارئ'**
  String get glEmergencyPhone;

  /// E50: My number (for my caregiver to call)
  ///
  /// In ar, this message translates to:
  /// **'رقمي (يتصل بيه المرافق)'**
  String get glContactPhone;

  /// E50: Ask “did you eat?” how many minutes after a meal-time dose (empty = never)
  ///
  /// In ar, this message translates to:
  /// **'اسألني «أكلت؟» بعد جرعة الأكل بكام دقيقة (فاضي = لأ)'**
  String get glMealCheckMinutes;

  /// E50: HbA1c every how many months
  ///
  /// In ar, this message translates to:
  /// **'التحليل التراكمي كل كام شهر'**
  String get glHba1cEvery;

  /// E50: Last HbA1c test
  ///
  /// In ar, this message translates to:
  /// **'آخر تحليل تراكمي'**
  String get glLastHba1c;

  /// E50: Next check-up
  ///
  /// In ar, this message translates to:
  /// **'ميعاد الكشف الجاي'**
  String get glNextCheckup;

  /// E50: Compare readings with my sleep hours
  ///
  /// In ar, this message translates to:
  /// **'قارن القياسات بمواعيد نومي'**
  String get glSleepOptIn;

  /// E50: Check the unit and limits: the high must be above the low.
  ///
  /// In ar, this message translates to:
  /// **'راجع الوحدة والحدود: العالي لازم يكون أكبر من الواطي.'**
  String get glLimitsInvalid;

  /// E50: Minutes are 15 to 360, months 1 to 12.
  ///
  /// In ar, this message translates to:
  /// **'الدقايق من ١٥ لـ٣٦٠، والشهور من ١ لـ١٢.'**
  String get glRemindersInvalid;

  /// E50: Who can see
  ///
  /// In ar, this message translates to:
  /// **'مين يشوف'**
  String get glSharing;

  /// E50: Off until you choose someone by name, and you can revoke it any time. It never a
  ///
  /// In ar, this message translates to:
  /// **'مقفول لحد ما تختار بالاسم، وتقدر تلغي في أي وقت. مابيظهرش في جروب العيلة ولا تليجرام الجماعي.'**
  String get glSharingBody;

  /// E50: The danger alert on your phone works offline; the caregiver notification needs i
  ///
  /// In ar, this message translates to:
  /// **'تنبيه الخطر على موبايلك شغال من غير نت، لكن إشعار المرافق محتاج نت.'**
  String get glAlertNeedsInternet;

  /// E50: No adult in your family has an account yet.
  ///
  /// In ar, this message translates to:
  /// **'مفيش حد بالغ في عيلتك له حساب لسه.'**
  String get glNoOneToChoose;

  /// E50: Family member
  ///
  /// In ar, this message translates to:
  /// **'فرد من العيلة'**
  String get glUnnamed;

  /// E50: Can see my readings and doses
  ///
  /// In ar, this message translates to:
  /// **'يشوف قياساتي وجرعاتي'**
  String get glCanSee;

  /// E50: And is notified when a reading crosses my limit
  ///
  /// In ar, this message translates to:
  /// **'ويجيله إشعار لو قياسي عدّى الحد'**
  String get glGetsAlerts;

  /// E50: Glucose alerts
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات السكر'**
  String get glChannelAlerts;

  /// E50: Your reading is {value}
  ///
  /// In ar, this message translates to:
  /// **'قياسك {value}'**
  String glDangerTitle(String value);

  /// E50: Your doctor's instructions:
  ///
  /// In ar, this message translates to:
  /// **'تعليمات دكتورك:'**
  String get glDoctorSays;

  /// E50: Measure again, and call your doctor or emergency services if needed.
  ///
  /// In ar, this message translates to:
  /// **'قيس تاني، ولو محتاج كلّم دكتورك أو الطوارئ.'**
  String get glMeasureAgainHint;

  /// E50: This reading is at the low limit your doctor gave you. Stay calm.
  ///
  /// In ar, this message translates to:
  /// **'القياس وصل لحد الهبوط اللي دكتورك قاله. خليك هادي.'**
  String get glPastLow;

  /// E50: This reading is at the high limit your doctor gave you. Stay calm.
  ///
  /// In ar, this message translates to:
  /// **'القياس وصل لحد الارتفاع اللي دكتورك قاله. خليك هادي.'**
  String get glPastHigh;

  /// E50: Call the doctor
  ///
  /// In ar, this message translates to:
  /// **'اتصل بالدكتور'**
  String get glCallDoctor;

  /// E50: Call emergency
  ///
  /// In ar, this message translates to:
  /// **'اتصل بالطوارئ'**
  String get glCallEmergency;

  /// E50: Measure again
  ///
  /// In ar, this message translates to:
  /// **'قيس تاني'**
  String get glMeasureAgain;

  /// E50: People I check on
  ///
  /// In ar, this message translates to:
  /// **'اللي بطمّن عليهم'**
  String get glCareTitle;

  /// E50: {name} needs you to check on them
  ///
  /// In ar, this message translates to:
  /// **'{name} محتاج تتأكد منه'**
  String glNeedsCheck(String name);

  /// E50: Call
  ///
  /// In ar, this message translates to:
  /// **'اتصل بيه'**
  String get glCall;

  /// E50: I checked on them
  ///
  /// In ar, this message translates to:
  /// **'اطمنت عليه'**
  String get glCheckedOnThem;

  /// E50: Nobody has shared their readings with you.
  ///
  /// In ar, this message translates to:
  /// **'محدش شاركك قياساته.'**
  String get glNoOneSharedWithMe;

  /// E50: Glucose tracking for my child
  ///
  /// In ar, this message translates to:
  /// **'متابعة السكر لابني'**
  String get glChildTracking;

  /// E50: Did you eat?
  ///
  /// In ar, this message translates to:
  /// **'أكلت؟'**
  String get glAteQuestion;

  /// E50: You recorded a meal-time dose and no meal after it. Without food, sugar can drop
  ///
  /// In ar, this message translates to:
  /// **'سجّلت جرعة قبل الأكل ومفيش أكل متسجل بعدها. من غير أكل ممكن السكر يهبط. لو أكلت دوس «أكلت».'**
  String get glAteQuestionBody;

  /// E50: Glucose tracking reminders
  ///
  /// In ar, this message translates to:
  /// **'تذكيرات متابعة السكر'**
  String get glChannelChecks;

  /// E50: Photograph the meter
  ///
  /// In ar, this message translates to:
  /// **'صوّر الجهاز'**
  String get glPhoto;

  /// E50: The meter photo is read by a paid service only and is not stored; nothing is rec
  ///
  /// In ar, this message translates to:
  /// **'صورة الجهاز بتتقري بخدمة مدفوعة بس ومابتتحفظش، ومفيش حاجة بتتسجل غير لما تأكد.'**
  String get glPhotoPrivacy;

  /// E50: The photo is not clear. Type the number yourself.
  ///
  /// In ar, this message translates to:
  /// **'الصورة مش واضحة. اكتب الرقم بإيدك.'**
  String get glUnclear;

  /// E50: The photo shows a different unit from yours. Check the meter and type the number
  ///
  /// In ar, this message translates to:
  /// **'الوحدة في الصورة غير اللي مختارها. راجع الجهاز واكتب الرقم بإيدك.'**
  String get glOtherUnit;

  /// Item 48: Prayer and Ramadan
  ///
  /// In ar, this message translates to:
  /// **'الصلاة ورمضان'**
  String get prayerTitle;

  /// Item 48: Fajr (fast begins)
  ///
  /// In ar, this message translates to:
  /// **'الفجر (والإمساك)'**
  String get prayerFajr;

  /// Item 48: Sunrise
  ///
  /// In ar, this message translates to:
  /// **'الشروق'**
  String get prayerSunrise;

  /// Item 48: Dhuhr
  ///
  /// In ar, this message translates to:
  /// **'الظهر'**
  String get prayerDhuhr;

  /// Item 48: Asr
  ///
  /// In ar, this message translates to:
  /// **'العصر'**
  String get prayerAsr;

  /// Item 48: Maghrib (iftar)
  ///
  /// In ar, this message translates to:
  /// **'المغرب (الفطار)'**
  String get prayerMaghrib;

  /// Item 48: Isha
  ///
  /// In ar, this message translates to:
  /// **'العشا'**
  String get prayerIsha;

  /// Item 48: Computed on your phone from its location. The location is no
  ///
  /// In ar, this message translates to:
  /// **'محسوبة على موبايلك من مكانه. المكان مابيتبعتش.'**
  String get prayerFromPhone;

  /// Item 48: These are your country capital's times. Allow location in My
  ///
  /// In ar, this message translates to:
  /// **'دي مواقيت عاصمة بلدك. فعّل المكان من «أماكني» عشان تبقى لمكانك.'**
  String get prayerFromCapital;

  /// Item 48: Calculated to the minute. Compare with your mosque and corre
  ///
  /// In ar, this message translates to:
  /// **'الحساب تقريبي بالدقيقة. قارنه بأذان مسجدك وظبطه بالزايد والناقص.'**
  String get prayerCheck;

  /// Item 48: Hanafi Asr
  ///
  /// In ar, this message translates to:
  /// **'العصر على المذهب الحنفي'**
  String get prayerHanafi;

  /// Item 48: Alert me at Maghrib
  ///
  /// In ar, this message translates to:
  /// **'نبّهني على المغرب'**
  String get prayerIftarAlert;

  /// Item 48: Suhoor alert 45 minutes before Fajr
  ///
  /// In ar, this message translates to:
  /// **'نبّهني على السحور (ميعاد البيت، أو قبل الفجر بـ٤٥ دقيقة)'**
  String get prayerSuhoorAlert;

  /// Item 48: To be less thirsty
  ///
  /// In ar, this message translates to:
  /// **'عشان العطش في الصيام'**
  String get prayerThirstTitle;

  /// Item 48: At suhoor go easy on salty and pickled food, caffeine and he
  ///
  /// In ar, this message translates to:
  /// **'في السحور خفّف المالح والمخلل والكافيين والحلو التقيل. المية والزبادي والخيار والفاكهة بيساعدوا. ووزّع المية على فترات من المغرب للفجر. لو عندك مرض مزمن أو دوا أو حمل، اسأل دكتورك عن الصيام ومواعيد الدوا.'**
  String get prayerThirstBody;

  /// Item 48: Next prayer
  ///
  /// In ar, this message translates to:
  /// **'الصلاة الجاية'**
  String get prayerNextTitle;

  /// Item 48: Next prayer in a while
  ///
  /// In ar, this message translates to:
  /// **'{prayer} بعد {left}'**
  String prayerNextIn(String prayer, String left);

  /// Item 48: hours and minutes
  ///
  /// In ar, this message translates to:
  /// **'{hours} ساعة و{minutes} دقيقة'**
  String prayerLeftHM(int hours, int minutes);

  /// Item 48: minutes
  ///
  /// In ar, this message translates to:
  /// **'{minutes} دقيقة'**
  String prayerLeftM(int minutes);

  /// Item 48: Time to Ramadan
  ///
  /// In ar, this message translates to:
  /// **'باقي على رمضان'**
  String get rmCountdownTitle;

  /// Item 48: days and hours to Ramadan
  ///
  /// In ar, this message translates to:
  /// **'{days} يوم و{hours} ساعة'**
  String rmCountdownBody(int days, int hours);

  /// Item 48: Ramadan day
  ///
  /// In ar, this message translates to:
  /// **'رمضان كريم، النهارده اليوم {day}'**
  String rmInProgress(int day);

  /// Item 48: Alert me at each prayer, all year
  ///
  /// In ar, this message translates to:
  /// **'نبّهني على كل صلاة'**
  String get prayerAlertsTitle;

  /// Item 48: Pick the prayers to be alerted for
  ///
  /// In ar, this message translates to:
  /// **'اختار الصلوات اللي عايز تنبيه ليها، طول السنة'**
  String get prayerAlertsHint;

  /// Item 48: It is time for a prayer
  ///
  /// In ar, this message translates to:
  /// **'حان وقت {prayer}'**
  String prayerSalahTitle(String prayer);

  /// Item 48: Prayer on time
  ///
  /// In ar, this message translates to:
  /// **'الصلاة في وقتها'**
  String get prayerSalahBody;

  /// Item 48: Zad — iftar and suhoor
  ///
  /// In ar, this message translates to:
  /// **'زاد — الفطار والسحور'**
  String get prayerChannel;

  /// Item 48: It is Maghrib
  ///
  /// In ar, this message translates to:
  /// **'المغرب أذّن'**
  String get prayerIftarTitle;

  /// Item 48: Start gently with water and dates
  ///
  /// In ar, this message translates to:
  /// **'ابدأ بمية وتمر على مهلك'**
  String get prayerIftarBody;

  /// Item 48: Suhoor time
  ///
  /// In ar, this message translates to:
  /// **'وقت السحور'**
  String get prayerSuhoorTitle;

  /// Item 48: 45 minutes until Fajr
  ///
  /// In ar, this message translates to:
  /// **'كُل قبل ما الفجر يأذّن'**
  String get prayerSuhoorBody;

  /// E50: This month's observations
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات الشهر'**
  String get glPatterns;

  /// E50: Not enough yet. At least {min} readings in the last month are needed; you have {count}.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش كفاية. محتاج {min} قياس على الأقل في آخر شهر، وعندك {count}.'**
  String glPatternsNotEnough(int min, int count);

  /// E50: Nothing repeating shows in this month's readings.
  ///
  /// In ar, this message translates to:
  /// **'مفيش حاجة متكررة ظاهرة في قياسات الشهر ده.'**
  String get glPatternsNone;

  /// E50: night
  ///
  /// In ar, this message translates to:
  /// **'آخر الليل'**
  String get glSlotNight;

  /// E50: morning
  ///
  /// In ar, this message translates to:
  /// **'الصبح'**
  String get glSlotMorning;

  /// E50: midday
  ///
  /// In ar, this message translates to:
  /// **'الضهر'**
  String get glSlotMidday;

  /// E50: evening
  ///
  /// In ar, this message translates to:
  /// **'المغرب والليل'**
  String get glSlotEvening;

  /// E50: Observation ({slot}): your average is {average} over {count} readings.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة ({slot}): متوسط قياساتك {average} من {count} قياس.'**
  String glNoteAverage(String slot, String average, int count);

  /// E50: Observation ({slot}): {high} of {count} readings were at or above your high limit.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة ({slot}): {high} من {count} قياس كانوا عند حد العالي أو فوقه.'**
  String glNoteHigh(String slot, int high, int count);

  /// E50: Observation ({slot}): {low} of {count} readings were at or below your low limit.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة ({slot}): {low} من {count} قياس كانوا عند حد الواطي أو تحته.'**
  String glNoteLow(String slot, int low, int count);

  /// E50: Observation: {inSleep} of {total} readings outside your limits fell within your usual sleep hours.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة: {inSleep} من {total} قياس بره حدودك كانوا في وقت نومك المعتاد.'**
  String glNoteSleep(int inSleep, int total);

  /// E50: Doses recorded in the last month
  ///
  /// In ar, this message translates to:
  /// **'الجرعات المتسجلة في آخر شهر'**
  String get glRegularityTitle;

  /// E50: {name}: {doses} doses recorded on {days} days (prescription: {perDay} a day).
  ///
  /// In ar, this message translates to:
  /// **'{name}: {doses} جرعة متسجلة في {days} يوم (الوصفة: {perDay} في اليوم).'**
  String glRegularity(String name, int doses, int days, int perDay);

  /// E50: {name}: {doses} doses recorded on {days} days.
  ///
  /// In ar, this message translates to:
  /// **'{name}: {doses} جرعة متسجلة في {days} يوم.'**
  String glRegularityNoTimes(String name, int doses, int days);

  /// E50: HbA1c test due
  ///
  /// In ar, this message translates to:
  /// **'ميعاد تحليل السكر التراكمي'**
  String get glHba1cReminder;

  /// E50: Doctor visit
  ///
  /// In ar, this message translates to:
  /// **'ميعاد الكشف عند الدكتور'**
  String get glCheckupReminder;

  /// E50: On {day}.
  ///
  /// In ar, this message translates to:
  /// **'يوم {day}.'**
  String glCareReminderBody(String day);

  /// E50: Next HbA1c test: {day}
  ///
  /// In ar, this message translates to:
  /// **'التحليل التراكمي الجاي: {day}'**
  String glHba1cNext(String day);

  /// E50: The HbA1c test was due on {day}. If you did it, enter its date in the settings.
  ///
  /// In ar, this message translates to:
  /// **'ميعاد التحليل التراكمي كان {day}. لو عملته، سجّل تاريخه في الإعدادات.'**
  String glHba1cOverdue(String day);

  /// E50: Doctor visit: {day}
  ///
  /// In ar, this message translates to:
  /// **'ميعاد الكشف: {day}'**
  String glCheckupOn(String day);

  /// E50: Share the month's report (PDF)
  ///
  /// In ar, this message translates to:
  /// **'شارك تقرير الشهر (PDF)'**
  String get glReportShare;

  /// E50: The report is made on your phone; nobody gets it unless you share it.
  ///
  /// In ar, this message translates to:
  /// **'التقرير بيتعمل على موبايلك، ومحدش بياخده غير لو إنت شاركته.'**
  String get glReportPrivacy;

  /// E50: Glucose and insulin report
  ///
  /// In ar, this message translates to:
  /// **'تقرير السكر والأنسولين'**
  String get glReportTitle;

  /// E50: From {from} to {to}
  ///
  /// In ar, this message translates to:
  /// **'من {from} لحد {to}'**
  String glReportPeriod(String from, String to);

  /// E50: The report could not be made. Try again.
  ///
  /// In ar, this message translates to:
  /// **'التقرير ماتعملش. جرّب تاني.'**
  String get glReportFailed;

  /// E50: My health
  ///
  /// In ar, this message translates to:
  /// **'حالتي الصحية'**
  String get hcTitle;

  /// E50: Tell Zad what to take into account. It only changes which food ideas come first and never blocks anything. Zad infers nothing on its own. The paid model gets a short preference only: no name, diagnosis or history.
  ///
  /// In ar, this message translates to:
  /// **'بيأثر على ترتيب اقتراحات الأكل، وحساسية الأكل بتحط علامة تحذير على قايمة الشرا عندك إنت بس. مابيمنعش حاجة. اللي بيروح للذكاء الاصطناعي تفضيل مختصر من غير اسمك ولا تشخيص ولا تاريخ.'**
  String get hcIntro;

  /// E50: I have diabetes
  ///
  /// In ar, this message translates to:
  /// **'عندي سكر'**
  String get hcDiabetes;

  /// E50: I have high blood pressure
  ///
  /// In ar, this message translates to:
  /// **'عندي ضغط'**
  String get hcHypertension;

  /// E50: I have a food allergy
  ///
  /// In ar, this message translates to:
  /// **'عندي حساسية من أكل'**
  String get hcAllergy;

  /// E50: Pregnancy
  ///
  /// In ar, this message translates to:
  /// **'حمل'**
  String get hcPregnancy;

  /// E50: Allergic to what?
  ///
  /// In ar, this message translates to:
  /// **'من إيه؟'**
  String get hcAllergens;

  /// E50: Milk
  ///
  /// In ar, this message translates to:
  /// **'لبن'**
  String get hcAllergenMilk;

  /// E50: Eggs
  ///
  /// In ar, this message translates to:
  /// **'بيض'**
  String get hcAllergenEggs;

  /// E50: Peanuts
  ///
  /// In ar, this message translates to:
  /// **'فول سوداني'**
  String get hcAllergenPeanuts;

  /// E50: Tree nuts
  ///
  /// In ar, this message translates to:
  /// **'مكسرات'**
  String get hcAllergenNuts;

  /// E50: Wheat and gluten
  ///
  /// In ar, this message translates to:
  /// **'قمح وجلوتين'**
  String get hcAllergenWheat;

  /// E50: Fish
  ///
  /// In ar, this message translates to:
  /// **'سمك'**
  String get hcAllergenFish;

  /// E50: Shellfish
  ///
  /// In ar, this message translates to:
  /// **'جمبري ومأكولات بحرية'**
  String get hcAllergenShellfish;

  /// E50: Sesame
  ///
  /// In ar, this message translates to:
  /// **'سمسم'**
  String get hcAllergenSesame;

  /// E50: Soy
  ///
  /// In ar, this message translates to:
  /// **'صويا'**
  String get hcAllergenSoy;

  /// E50: Suggestions are no guarantee: always check the ingredients yourself.
  ///
  /// In ar, this message translates to:
  /// **'الاقتراحات مش ضمان: راجع المكونات بنفسك دايماً.'**
  String get hcAllergyWarning;

  /// E50: Not saved. This is for adults only and needs the internet.
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش. الخانة دي للكبار بس، ومحتاجة نت.'**
  String get hcSaveFailed;

  /// Item 48: I am fasting
  ///
  /// In ar, this message translates to:
  /// **'أنا صايم'**
  String get rmFasting;

  /// Item 48: Remind me to drink water between Maghrib and Fajr
  ///
  /// In ar, this message translates to:
  /// **'فكّرني أشرب مية من المغرب للفجر'**
  String get rmWaterAlert;

  /// Item 48: Works in Ramadan, or while “I am fasting” is on
  ///
  /// In ar, this message translates to:
  /// **'بتشتغل في رمضان، أو لما «أنا صايم» تبقى مفتوحة'**
  String get rmWaterHint;

  /// Item 48: Time for water
  ///
  /// In ar, this message translates to:
  /// **'اشرب مية'**
  String get rmWaterTitle;

  /// Item 48: A glass, slowly, before Fajr
  ///
  /// In ar, this message translates to:
  /// **'كوباية على مهلك قبل الفجر'**
  String get rmWaterBody;

  /// Item 48: From your pantry, go easy on these at suhoor: {items}
  ///
  /// In ar, this message translates to:
  /// **'من مخزنكم، خففوا منه في السحور: {items}'**
  String rmEasyOn(String items);

  /// Item 48: Good at suhoor from your pantry: {items}
  ///
  /// In ar, this message translates to:
  /// **'ومن مخزنكم، ينفعوا في السحور: {items}'**
  String rmPrefer(String items);

  /// Item 48: Some medicine times fall while fasting
  ///
  /// In ar, this message translates to:
  /// **'عندك مواعيد دوا في وقت الصيام'**
  String get rmMedsTitle;

  /// Item 48: Ask your doctor about them, and do not change a time on your own. Dose reminders stay as they are.
  ///
  /// In ar, this message translates to:
  /// **'اسأل دكتورك عنها، وماتغيّرش ميعاد من نفسك. تذكيرات الدوا زي ما هي.'**
  String get rmMedsBody;

  /// Item 48: Open the pharmacy
  ///
  /// In ar, this message translates to:
  /// **'افتح الصيدلية'**
  String get rmOpenPharmacy;

  /// Item 48: Household suhoor
  ///
  /// In ar, this message translates to:
  /// **'سحور البيت'**
  String get rmFamilyTitle;

  /// Item 48: No time set yet
  ///
  /// In ar, this message translates to:
  /// **'لسه الميعاد ما اتحددش'**
  String get rmFamilyNone;

  /// Item 48: Time: {time}
  ///
  /// In ar, this message translates to:
  /// **'الميعاد: {time}'**
  String rmFamilyTime(String time);

  /// Item 48: Suits the most of you: {time}
  ///
  /// In ar, this message translates to:
  /// **'اقتراح يناسب أكتر ناس: {time}'**
  String rmFamilySuggest(String time);

  /// Item 48: Set the time
  ///
  /// In ar, this message translates to:
  /// **'حدد الميعاد'**
  String get rmFamilySet;

  /// Item 48: Use the suggestion
  ///
  /// In ar, this message translates to:
  /// **'اعتمد الاقتراح'**
  String get rmFamilyUse;

  /// Item 48: This time does not suit {names}
  ///
  /// In ar, this message translates to:
  /// **'الميعاد ده ما يناسبش {names}'**
  String rmNotSuit(String names);

  /// Item 48: Members who have not said when they sleep: {count}. Ask them.
  ///
  /// In ar, this message translates to:
  /// **'أفراد لسه ما قالوش بينامو إمتى: {count}. اسألوهم.'**
  String rmUnknown(int count);

  /// Item 48: Suhoor has to be before Fajr
  ///
  /// In ar, this message translates to:
  /// **'السحور لازم يبقى قبل الفجر'**
  String get rmBeforeFajr;

  /// Item 48: Not saved. It needs the internet.
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش. محتاج نت.'**
  String get rmSaveFailed;

  /// Item 48: Your sleep around suhoor
  ///
  /// In ar, this message translates to:
  /// **'نومك حوالين السحور'**
  String get rmPlanTitle;

  /// Item 48: Tell Zad when you usually sleep and wake. Without that we will not guess.
  ///
  /// In ar, this message translates to:
  /// **'قول لزاد بتنام وتصحى إمتى في العادي. من غير كده مش هنخمّن.'**
  String get rmPlanAsk;

  /// Item 48: Set my sleep times
  ///
  /// In ar, this message translates to:
  /// **'حدد مواعيد نومي'**
  String get rmPlanSet;

  /// Item 48: When do you usually go to bed?
  ///
  /// In ar, this message translates to:
  /// **'بتنام في العادي إمتى؟'**
  String get rmPlanBed;

  /// Item 48: And when do you wake?
  ///
  /// In ar, this message translates to:
  /// **'وبتصحى إمتى؟'**
  String get rmPlanWake;

  /// Item 48: Sleep from {from} to {to}
  ///
  /// In ar, this message translates to:
  /// **'نام من {from} لحد {to}'**
  String rmPlanFirst(String from, String to);

  /// Item 48: After Fajr, from {from} to {to}
  ///
  /// In ar, this message translates to:
  /// **'وبعد الفجر من {from} لحد {to}'**
  String rmPlanSecond(String from, String to);

  /// Item 48: And a nap of about {minutes} minutes after midday
  ///
  /// In ar, this message translates to:
  /// **'وقيلولة حوالي {minutes} دقيقة بعد الضهر'**
  String rmPlanNap(int minutes);

  /// Item 48: Your first thing that morning: {time}
  ///
  /// In ar, this message translates to:
  /// **'أول ميعاد عليك الصبح: {time}'**
  String rmPlanBusy(String time);

  /// Item 48: Bedtime from 8 pm to 3 am, waking from 4 am to noon
  ///
  /// In ar, this message translates to:
  /// **'النوم من ٨ بالليل لـ٣ الفجر، والصحيان من ٤ لـ١٢ الضهر'**
  String get rmSleepRange;

  /// Item 51: Pharmacy radar
  ///
  /// In ar, this message translates to:
  /// **'رادار الصيدليات'**
  String get rxTitle;

  /// Item 51: The nearest open pharmacies around you, also while travelling.
  ///
  /// In ar, this message translates to:
  /// **'أقرب الصيدليات المفتوحة حواليك، حتى وانت مسافر.'**
  String get rxIntro;

  /// Item 51: Travelling? Carry enough medicine for the trip and some spare, with your prescri
  ///
  /// In ar, this message translates to:
  /// **'مسافر؟ خد معاك دوا يكفّي السفرية وزيادة، ومعاك الروشتة. لو بتاخد إنسولين وفيه فرق توقيت، اسأل دكتورك على المواعيد.'**
  String get rxTravel;

  /// Item 51: Medicine name (optional)
  ///
  /// In ar, this message translates to:
  /// **'اسم الدوا (اختياري)'**
  String get rxMedicine;

  /// Item 51: Search around me
  ///
  /// In ar, this message translates to:
  /// **'دوّر حواليا'**
  String get rxFind;

  /// Item 51: Also search web pages for the medicine
  ///
  /// In ar, this message translates to:
  /// **'ودوّر في صفحات الويب عن الدوا'**
  String get rxWebToo;

  /// Item 51: I need your location to find the nearest pharmacy.
  ///
  /// In ar, this message translates to:
  /// **'محتاج مكانك عشان أعرف أقرب صيدلية.'**
  String get rxNoLocation;

  /// Item 51: The search did not work. Try again.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أدوّر دلوقتي. جرّب تاني.'**
  String get rxFailed;

  /// Item 51: No pharmacies found around you.
  ///
  /// In ar, this message translates to:
  /// **'ملقيتش صيدليات حواليك.'**
  String get rxNone;

  /// Item 51: Open 24 hours
  ///
  /// In ar, this message translates to:
  /// **'مفتوحة ٢٤ ساعة'**
  String get rxOpen24;

  /// Item 51: Open now
  ///
  /// In ar, this message translates to:
  /// **'مفتوحة دلوقتي'**
  String get rxOpenNow;

  /// Item 51: Closed now
  ///
  /// In ar, this message translates to:
  /// **'مقفولة دلوقتي'**
  String get rxClosedNow;

  /// Item 51: Hours unknown: call to check before you go
  ///
  /// In ar, this message translates to:
  /// **'المواعيد غير محددة — اتصل للتأكد قبل المشوار'**
  String get rxUnknownHours;

  /// Item 51: Today: hours
  ///
  /// In ar, this message translates to:
  /// **'النهارده: {hours}'**
  String rxToday(String hours);

  /// Item 51: Hours from the pharmacy's website
  ///
  /// In ar, this message translates to:
  /// **'المواعيد من موقع الصيدلية'**
  String get rxSourceOfficial;

  /// Item 51: Hours from OpenStreetMap
  ///
  /// In ar, this message translates to:
  /// **'المواعيد من OpenStreetMap'**
  String get rxSourceOsm;

  /// Item 51: Hours from Google
  ///
  /// In ar, this message translates to:
  /// **'المواعيد من Google'**
  String get rxSourceGoogle;

  /// Item 51: Place data: © OpenStreetMap contributors, some from Google.
  ///
  /// In ar, this message translates to:
  /// **'بيانات الأماكن: © مساهمي OpenStreetMap، وبعضها من Google.'**
  String get rxAttribution;

  /// Item 51: Signal: sold here, week of week (from a customer's receipt)
  ///
  /// In ar, this message translates to:
  /// **'إشارة: اتباع هنا، أسبوع {week} (من فاتورة عميل)'**
  String rxSold(String week);

  /// Item 51: Signal: someone found it here, week of week
  ///
  /// In ar, this message translates to:
  /// **'إشارة: حد لقى الدوا هنا، أسبوع {week}'**
  String rxFound(String week);

  /// Item 51: Signal: someone found it open, week of week
  ///
  /// In ar, this message translates to:
  /// **'إشارة: حد لقاها مفتوحة، أسبوع {week}'**
  String rxSeenOpen(String week);

  /// Item 51: Signal: someone was there, week of week
  ///
  /// In ar, this message translates to:
  /// **'إشارة: حد كان عندها، أسبوع {week}'**
  String rxVisited(String week);

  /// Item 51: Call to check before you go.
  ///
  /// In ar, this message translates to:
  /// **'اتصل للتأكد قبل المشوار.'**
  String get rxCallFirst;

  /// Item 51: Seen for this medicine in your city
  ///
  /// In ar, this message translates to:
  /// **'الدوا ده اتشاف في مدينتك'**
  String get rxSightings;

  /// Item 51: From web search, not a confirmation
  ///
  /// In ar, this message translates to:
  /// **'من البحث، مش تأكيد'**
  String get rxWeb;

  /// Item 51: Zad cannot promise a medicine is in stock and never suggests another one. Ask on
  ///
  /// In ar, this message translates to:
  /// **'زاد مايقدرش يضمن إن الدوا موجود، ومابيقترحش دوا غيره. المادة الفعالة تتسأل للصيدلي بس.'**
  String get rxNeverAvailable;

  /// Item 51: Call
  ///
  /// In ar, this message translates to:
  /// **'اتصل'**
  String get rxCall;

  /// Item 51: Map
  ///
  /// In ar, this message translates to:
  /// **'الخريطة'**
  String get rxMap;

  /// Item 51: I found it open
  ///
  /// In ar, this message translates to:
  /// **'لقيتها مفتوحة'**
  String get rxFoundOpen;

  /// Item 51: I found the medicine
  ///
  /// In ar, this message translates to:
  /// **'لقيت الدوا'**
  String get rxFoundIt;

  /// Item 51: Help others find medicine
  ///
  /// In ar, this message translates to:
  /// **'أساعد غيري يلاقي الدوا'**
  String get rxShareTitle;

  /// Item 51: Off until you turn it on. Shared: a medicine name from a pharmacy receipt, the p
  ///
  /// In ar, this message translates to:
  /// **'مقفولة لحد ما تفتحها. بيتشارك: اسم الدوا من فاتورة الصيدلية، واسم الصيدلية، والمدينة، والأسبوع. ولما تقرب من صيدلية وتنبيهات الشارع شغالة: إن حد كان عندها. من غير اسمك ولا سعر ولا صورة ولا ساعة، وبتظهر بعد كام يوم. الأدوية النفسية وأدوية الإدمان والأمراض المنقولة والخصوبة والإجهاض مابتتشاركش. تقدر تقفلها في أي وقت، واللي اتشارك قبلها مجهول ومابيرجعلكش.'**
  String get rxShareBody;

  /// Item 51: Turn on "Help others find medicine" first.
  ///
  /// In ar, this message translates to:
  /// **'افتح «أساعد غيري يلاقي الدوا» الأول.'**
  String get rxShareFirst;

  /// Item 51: Not saved. It needs the internet.
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش. محتاج نت.'**
  String get rxShareFailed;

  /// Item 51: Thank you. Others will see it in a few days.
  ///
  /// In ar, this message translates to:
  /// **'شكراً. هتظهر لغيرك بعد كام يوم.'**
  String get rxThanks;

  /// Item 51: This medicine is one that is never shared.
  ///
  /// In ar, this message translates to:
  /// **'الدوا ده من الأدوية اللي مابتتشاركش.'**
  String get rxSensitive;

  /// Item 51: It could not be recorded now.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أسجلها دلوقتي.'**
  String get rxNotSaved;

  /// Private space: Just mine
  ///
  /// In ar, this message translates to:
  /// **'حاجتي أنا'**
  String get psTitle;

  /// Private space: Your own notes, things and spending, encrypted
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات وحاجات ومصاريف ليك إنت بس، متشفرة'**
  String get psMenuSubtitle;

  /// Private space: What is in here is only yours. Even we cannot see it
  ///
  /// In ar, this message translates to:
  /// **'اللي هنا ليك إنت بس، حتى إحنا مانقدرش نشوفه'**
  String get psOnlyYou;

  /// Private space: Private notes, your own things and spending, and a cycle log. All of it is encrypted on your phone before it is saved.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات خاصة، حاجاتك، مصاريفك، ومتابعة الدورة. كله بيتشفر على موبايلك قبل ما يتحفظ.'**
  String get psIntro;

  /// Private space: Spending written here is not added to the household budget.
  ///
  /// In ar, this message translates to:
  /// **'المصاريف اللي هنا مابتدخلش ميزانية البيت.'**
  String get psNotInBudget;

  /// Private space: Turn it on
  ///
  /// In ar, this message translates to:
  /// **'فعّل المساحة'**
  String get psStart;

  /// Private space: Recovery key
  ///
  /// In ar, this message translates to:
  /// **'مفتاح الاسترجاع'**
  String get psRecoveryTitle;

  /// Private space: This is the only key that brings your data back on a new phone. Copy it and keep it somewhere safe, away from this phone.
  ///
  /// In ar, this message translates to:
  /// **'ده المفتاح الوحيد اللي يرجّع بياناتك على موبايل جديد. انسخه واحفظه في مكان أمان برّه الموبايل.'**
  String get psRecoveryExplain;

  /// Private space: If you lose both this key and your phone, this data is gone for good. We cannot recover it.
  ///
  /// In ar, this message translates to:
  /// **'لو ضاع المفتاح ومعاه الموبايل، البيانات دي راحت للأبد. إحنا مانقدرش نرجّعها.'**
  String get psRecoveryWarning;

  /// Private space: Copy the key
  ///
  /// In ar, this message translates to:
  /// **'انسخ المفتاح'**
  String get psCopy;

  /// Private space: Copied
  ///
  /// In ar, this message translates to:
  /// **'اتنسخ'**
  String get psCopied;

  /// Private space: I saved the key somewhere safe
  ///
  /// In ar, this message translates to:
  /// **'حفظت المفتاح في مكان أمان'**
  String get psSavedConfirm;

  /// Private space: PIN (4 to 8 digits)
  ///
  /// In ar, this message translates to:
  /// **'رقم سري (٤ إلى ٨ أرقام)'**
  String get psPin;

  /// Private space: PIN again
  ///
  /// In ar, this message translates to:
  /// **'الرقم السري تاني'**
  String get psPinAgain;

  /// Private space: Activate
  ///
  /// In ar, this message translates to:
  /// **'تفعيل'**
  String get psActivate;

  /// Private space: This space is already on for your account. Enter the recovery key and choose a PIN for this phone.
  ///
  /// In ar, this message translates to:
  /// **'المساحة دي متفعلة على حسابك. اكتب مفتاح الاسترجاع وحط رقم سري للموبايل ده.'**
  String get psRestoreExplain;

  /// Private space: Restore
  ///
  /// In ar, this message translates to:
  /// **'استرجاع'**
  String get psRestore;

  /// Private space: The key is incomplete or mistyped
  ///
  /// In ar, this message translates to:
  /// **'المفتاح ناقص أو فيه حرف غلط'**
  String get psMistyped;

  /// Private space: That is not the key of this space
  ///
  /// In ar, this message translates to:
  /// **'ده مش مفتاح المساحة دي'**
  String get psWrongKey;

  /// Private space: Could not connect. Check your internet and try again.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرناش نوصل. اتأكد من النت وجرّب تاني.'**
  String get psFailed;

  /// Private space: Try again
  ///
  /// In ar, this message translates to:
  /// **'جرّب تاني'**
  String get psRetry;

  /// Private space: Open
  ///
  /// In ar, this message translates to:
  /// **'افتح'**
  String get psUnlock;

  /// Private space: Wrong PIN
  ///
  /// In ar, this message translates to:
  /// **'الرقم غلط'**
  String get psWrongPin;

  /// Private space: Wait {seconds} seconds and try again
  ///
  /// In ar, this message translates to:
  /// **'استنى {seconds} ثانية وجرّب تاني'**
  String psPinWait(int seconds);

  /// Private space: I forgot the PIN
  ///
  /// In ar, this message translates to:
  /// **'نسيت الرقم السري'**
  String get psForgotPin;

  /// Private space: I lost my key: delete the space and start over
  ///
  /// In ar, this message translates to:
  /// **'مفتاحي ضاع: امسح المساحة وابدأ من جديد'**
  String get psStartOver;

  /// Private space: Delete the whole space
  ///
  /// In ar, this message translates to:
  /// **'امسح المساحة كلها'**
  String get psDeleteSpace;

  /// Private space: Everything in the space will be permanently deleted from the server and this phone. Continue?
  ///
  /// In ar, this message translates to:
  /// **'كل اللي في المساحة هيتمسح نهائياً من السيرفر ومن الموبايل ده. تكمّل؟'**
  String get psDeleteSpaceConfirm;

  /// Private space: Show the recovery key
  ///
  /// In ar, this message translates to:
  /// **'اعرض مفتاح الاسترجاع'**
  String get psShowKey;

  /// Private space: Lock
  ///
  /// In ar, this message translates to:
  /// **'اقفل'**
  String get psLock;

  /// Private space: Notes
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات'**
  String get psTabNotes;

  /// Private space: My things
  ///
  /// In ar, this message translates to:
  /// **'حاجاتي'**
  String get psTabItems;

  /// Private space: My spending
  ///
  /// In ar, this message translates to:
  /// **'مصاريفي'**
  String get psTabExpenses;

  /// Private space: Cycle
  ///
  /// In ar, this message translates to:
  /// **'الدورة'**
  String get psTabCycle;

  /// Private space: No notes yet
  ///
  /// In ar, this message translates to:
  /// **'مفيش ملاحظات'**
  String get psEmptyNotes;

  /// Private space: No things yet
  ///
  /// In ar, this message translates to:
  /// **'مفيش حاجات متسجلة'**
  String get psEmptyItems;

  /// Private space: No spending yet
  ///
  /// In ar, this message translates to:
  /// **'مفيش مصاريف متسجلة'**
  String get psEmptyExpenses;

  /// Private space: No periods logged yet
  ///
  /// In ar, this message translates to:
  /// **'مفيش دورات متسجلة'**
  String get psEmptyCycle;

  /// Private space: Tap + to add
  ///
  /// In ar, this message translates to:
  /// **'دوس + للإضافة'**
  String get psEmptyHint;

  /// Private space: Add
  ///
  /// In ar, this message translates to:
  /// **'إضافة'**
  String get psAdd;

  /// Private space: Save
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get psSave;

  /// Private space: Cancel
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get psCancel;

  /// Private space: Delete
  ///
  /// In ar, this message translates to:
  /// **'مسح'**
  String get psDelete;

  /// Private space: Delete this entry?
  ///
  /// In ar, this message translates to:
  /// **'تمسح السطر ده؟'**
  String get psDeleteConfirm;

  /// Private space: Note
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة'**
  String get psNote;

  /// Private space: What it is
  ///
  /// In ar, this message translates to:
  /// **'اسم الحاجة'**
  String get psItemName;

  /// Private space: Amount
  ///
  /// In ar, this message translates to:
  /// **'المبلغ'**
  String get psAmount;

  /// Private space: What for
  ///
  /// In ar, this message translates to:
  /// **'في إيه'**
  String get psExpenseWhat;

  /// Private space: This month: {total}
  ///
  /// In ar, this message translates to:
  /// **'المجموع الشهر ده: {total}'**
  String psTotal(String total);

  /// Private space: Start: {day}
  ///
  /// In ar, this message translates to:
  /// **'البداية: {day}'**
  String psPeriodStart(String day);

  /// Private space: End: {day}
  ///
  /// In ar, this message translates to:
  /// **'النهاية: {day}'**
  String psPeriodEnd(String day);

  /// Private space: End: not yet
  ///
  /// In ar, this message translates to:
  /// **'النهاية: لسه'**
  String get psPeriodEndOpen;

  /// Private space: The symptoms are severe
  ///
  /// In ar, this message translates to:
  /// **'الأعراض شديدة'**
  String get psSevere;

  /// Private space: Cramps
  ///
  /// In ar, this message translates to:
  /// **'مغص'**
  String get psSymCramps;

  /// Private space: Headache
  ///
  /// In ar, this message translates to:
  /// **'صداع'**
  String get psSymHeadache;

  /// Private space: Back pain
  ///
  /// In ar, this message translates to:
  /// **'ألم ضهر'**
  String get psSymBack;

  /// Private space: Tiredness
  ///
  /// In ar, this message translates to:
  /// **'تعب'**
  String get psSymFatigue;

  /// Private space: Mood changes
  ///
  /// In ar, this message translates to:
  /// **'تغير المزاج'**
  String get psSymMood;

  /// Private space: Bloating
  ///
  /// In ar, this message translates to:
  /// **'انتفاخ'**
  String get psSymBloating;

  /// Private space: Nausea
  ///
  /// In ar, this message translates to:
  /// **'غثيان'**
  String get psSymNausea;

  /// Private space: Dizziness
  ///
  /// In ar, this message translates to:
  /// **'دوخة'**
  String get psSymDizzy;

  /// Private space: Heavy flow
  ///
  /// In ar, this message translates to:
  /// **'نزيف غزير'**
  String get psSymHeavy;

  /// Private space: Next one (estimate): around {day}
  ///
  /// In ar, this message translates to:
  /// **'الجاية (تقديري): حوالي {day}'**
  String psEstimate(String day);

  /// Private space: Likely range: {from} to {to}
  ///
  /// In ar, this message translates to:
  /// **'المدى المتوقع: من {from} إلى {to}'**
  String psEstimateRange(String from, String to);

  /// Private space: Log at least two starts to see an estimate
  ///
  /// In ar, this message translates to:
  /// **'سجلي بدايتين على الأقل عشان يظهر تقدير'**
  String get psEstimateNeeds;

  /// Private space: This is only an estimate: not contraception, fertility planning or a diagnosis.
  ///
  /// In ar, this message translates to:
  /// **'ده تقدير بس: مش وسيلة منع حمل ولا تخطيط خصوبة ولا تشخيص.'**
  String get psEstimateNote;

  /// Private space: It is better to ask a doctor
  ///
  /// In ar, this message translates to:
  /// **'يستحسن تسألي دكتورة'**
  String get psSeeDoctor;

  /// Private space: Remind me about supplies before then
  ///
  /// In ar, this message translates to:
  /// **'فكّرني بالمستلزمات قبل الميعاد'**
  String get psSupply;

  /// Private space: A reminder on this phone that shows no details
  ///
  /// In ar, this message translates to:
  /// **'تذكير على الموبايل من غير أي تفاصيل على الشاشة'**
  String get psSupplyHint;

  /// Private space: A reminder from Zad
  ///
  /// In ar, this message translates to:
  /// **'تذكير من زاد'**
  String get psReminderText;

  /// Deal beats the price on the customer's own receipt.
  ///
  /// In ar, this message translates to:
  /// **'أرخص من آخر مرة بـ{amount}'**
  String homeDealsCheaperBy(String amount);

  /// What the customer last paid, from their receipts.
  ///
  /// In ar, this message translates to:
  /// **'دفعت {price} في {name}'**
  String homeDealsPaid(String price, String name);

  /// No description provided for @brainCardAnalysisTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحليل زاد'**
  String get brainCardAnalysisTitle;

  /// No description provided for @brainCardAnalysisBody.
  ///
  /// In ar, this message translates to:
  /// **'مصاريفك رايحة فين وإيه اللي اتغير، بالأرقام'**
  String get brainCardAnalysisBody;

  /// No description provided for @brainCardFamilyBody.
  ///
  /// In ar, this message translates to:
  /// **'مواعيد البيت ومهامه ودوا العيلة، في صفحة لوحدها'**
  String get brainCardFamilyBody;

  /// No description provided for @periodReportTitle.
  ///
  /// In ar, this message translates to:
  /// **'تقرير عن مدة'**
  String get periodReportTitle;

  /// No description provided for @periodReportBody.
  ///
  /// In ar, this message translates to:
  /// **'أسبوع أو شهر أو ٣ شهور، للبيت أو لفرد'**
  String get periodReportBody;

  /// No description provided for @periodReportWeek.
  ///
  /// In ar, this message translates to:
  /// **'أسبوع'**
  String get periodReportWeek;

  /// No description provided for @periodReportMonth.
  ///
  /// In ar, this message translates to:
  /// **'شهر'**
  String get periodReportMonth;

  /// No description provided for @periodReportQuarter.
  ///
  /// In ar, this message translates to:
  /// **'٣ شهور'**
  String get periodReportQuarter;

  /// No description provided for @periodReportEveryone.
  ///
  /// In ar, this message translates to:
  /// **'الكل'**
  String get periodReportEveryone;

  /// No description provided for @periodReportTotal.
  ///
  /// In ar, this message translates to:
  /// **'المصروف'**
  String get periodReportTotal;

  /// No description provided for @periodReportCount.
  ///
  /// In ar, this message translates to:
  /// **'عدد العمليات: {count}'**
  String periodReportCount(int count);

  /// No description provided for @periodReportRange.
  ///
  /// In ar, this message translates to:
  /// **'من {from} لحد {to}'**
  String periodReportRange(String from, String to);

  /// No description provided for @periodReportChange.
  ///
  /// In ar, this message translates to:
  /// **'{pct}% عن المدة اللي قبلها'**
  String periodReportChange(String pct);

  /// No description provided for @periodReportTooFew.
  ///
  /// In ar, this message translates to:
  /// **'العمليات قليلة على إني أطلّع منها نسب أو مقارنة.'**
  String get periodReportTooFew;

  /// No description provided for @periodReportByCategory.
  ///
  /// In ar, this message translates to:
  /// **'حسب البند'**
  String get periodReportByCategory;

  /// No description provided for @periodReportByDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم بيوم'**
  String get periodReportByDay;

  /// No description provided for @periodReportShare.
  ///
  /// In ar, this message translates to:
  /// **'تنزيل أو مشاركة PDF'**
  String get periodReportShare;

  /// No description provided for @periodReportFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أعمل الملف، جرّب تاني.'**
  String get periodReportFailed;

  /// Cooking mode scene label.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيغسل'**
  String get chefSceneWash;

  /// Cooking mode scene label.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيقطّع'**
  String get chefSceneChop;

  /// Cooking mode scene label.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيعجن'**
  String get chefSceneKnead;

  /// Cooking mode scene label.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيقلّب'**
  String get chefSceneStir;

  /// Cooking mode scene label.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيضيف'**
  String get chefScenePour;

  /// Cooking mode scene label.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيقلي'**
  String get chefSceneFry;

  /// Cooking mode scene label.
  ///
  /// In ar, this message translates to:
  /// **'على النار'**
  String get chefSceneBoil;

  /// Cooking mode scene label.
  ///
  /// In ar, this message translates to:
  /// **'في الفرن'**
  String get chefSceneBake;

  /// Cooking mode scene label.
  ///
  /// In ar, this message translates to:
  /// **'سيبها ترتاح'**
  String get chefSceneRest;

  /// Cooking mode scene label.
  ///
  /// In ar, this message translates to:
  /// **'وقت التقديم'**
  String get chefSceneServe;

  /// Cooking mode scene label.
  ///
  /// In ar, this message translates to:
  /// **'زاد معاك'**
  String get chefSceneOther;

  /// No description provided for @zadStatusNotOn.
  ///
  /// In ar, this message translates to:
  /// **'مش مفعّلة'**
  String get zadStatusNotOn;

  /// No description provided for @zadStatusStreets.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات قرب المحلات'**
  String get zadStatusStreets;

  /// No description provided for @zadStatusSleep.
  ///
  /// In ar, this message translates to:
  /// **'تعلّم مواعيد النوم'**
  String get zadStatusSleep;

  /// No description provided for @zadStatusBankIdle.
  ///
  /// In ar, this message translates to:
  /// **'زاد مابيقراش إشعارات البنك. لو شغّلتها مشترياتك تتسجل لوحدها.'**
  String get zadStatusBankIdle;

  /// No description provided for @zadStatusStreetsIdle.
  ///
  /// In ar, this message translates to:
  /// **'تذكير بنواقص البيت وانت معدّي جنب ماركت أو صيدلية.'**
  String get zadStatusStreetsIdle;

  /// No description provided for @zadStatusStreetsNoLocation.
  ///
  /// In ar, this message translates to:
  /// **'الموقع مقفول أو مرفوض، فتنبيهات المحلات واقفة.'**
  String get zadStatusStreetsNoLocation;

  /// No description provided for @zadStatusSleepOk.
  ///
  /// In ar, this message translates to:
  /// **'من أوقات قفل الشاشة بالليل، عشان زاد مايبعتش وإنت نايم.'**
  String get zadStatusSleepOk;

  /// No description provided for @zadStatusSleepIdle.
  ///
  /// In ar, this message translates to:
  /// **'من أوقات قفل الشاشة بالليل. محتاج إذن قراءة الإشعارات.'**
  String get zadStatusSleepIdle;

  /// No description provided for @zadStatusSleepNoAccess.
  ///
  /// In ar, this message translates to:
  /// **'مفعّل، بس مابيسجلش حاجة من غير إذن قراءة الإشعارات.'**
  String get zadStatusSleepNoAccess;

  /// No description provided for @zadStatusTurnOn.
  ///
  /// In ar, this message translates to:
  /// **'شغّلها'**
  String get zadStatusTurnOn;

  /// No description provided for @zadStatusTurnOff.
  ///
  /// In ar, this message translates to:
  /// **'اقفلها'**
  String get zadStatusTurnOff;

  /// No description provided for @zadStatusTurnOffSettings.
  ///
  /// In ar, this message translates to:
  /// **'اقفلها من الإعدادات'**
  String get zadStatusTurnOffSettings;

  /// No description provided for @zadStatusYourCall.
  ///
  /// In ar, this message translates to:
  /// **'إنت اللي بتشغّل وبتقفل، في أي وقت.'**
  String get zadStatusYourCall;

  /// No description provided for @activationStreetsFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أشغّلها دلوقتي. جرّب تاني من «أماكني».'**
  String get activationStreetsFailed;

  /// No description provided for @activationReminderTitle.
  ///
  /// In ar, this message translates to:
  /// **'افتح {what}'**
  String activationReminderTitle(String what);

  /// No description provided for @activationReminderBody.
  ///
  /// In ar, this message translates to:
  /// **'كانت شغالة ودلوقتي محتاجة تشغيل. افتح زاد لو عاوزها ترجع.'**
  String get activationReminderBody;

  /// No description provided for @zadStatusApps.
  ///
  /// In ar, this message translates to:
  /// **'قراءة تطبيقاتك'**
  String get zadStatusApps;

  /// No description provided for @zadStatusAppsOk.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيقرا من التطبيقات اللي اخترتها.'**
  String get zadStatusAppsOk;

  /// No description provided for @zadStatusAppsIdle.
  ///
  /// In ar, this message translates to:
  /// **'ولا تطبيق متختار. البنك ورسايل SMS ليهم صفهم فوق.'**
  String get zadStatusAppsIdle;

  /// No description provided for @zadStatusChoose.
  ///
  /// In ar, this message translates to:
  /// **'اختار'**
  String get zadStatusChoose;

  /// No description provided for @appChoiceTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد يقرا من إيه؟'**
  String get appChoiceTitle;

  /// No description provided for @appChoiceAskBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد دلوقتي بيقرا إشعارات تطبيق الرسايل والبنوك اللي يعرفها بس. أي تطبيق تاني (توصيل، متاجر، أبشر، أو بنك مش من اللي يعرفهم) مابيتقريش غير لو اخترته.'**
  String get appChoiceAskBody;

  /// No description provided for @appChoiceAlways.
  ///
  /// In ar, this message translates to:
  /// **'تطبيق الرسايل SMS والبنوك اللي زاد يعرفها بتتقري طول ما الإذن مفتوح. لو بنكك تطبيقه مابيسجلش، اختاره من تحت.'**
  String get appChoiceAlways;

  /// No description provided for @appChoiceOffByDefault.
  ///
  /// In ar, this message translates to:
  /// **'أي تطبيق تاني مقفول لحد ما تفتحه. قايمة التطبيقات بتتقري من موبايلك عشان تتعرض هنا بس، ومابتتبعتش ولا بتتحفظ. اللي بيتحفظ على موبايلك اختيارك وأسامي التطبيقات اللي بعتت إشعار.'**
  String get appChoiceOffByDefault;

  /// No description provided for @appChoiceNeverChat.
  ///
  /// In ar, this message translates to:
  /// **'تطبيقات الشات زي واتساب وتليجرام مابتتقريش خالص، وأكواد التأكيد (OTP) مابتتبعتش.'**
  String get appChoiceNeverChat;

  /// No description provided for @appChoiceWhatIsSent.
  ///
  /// In ar, this message translates to:
  /// **'الفرز على الموبايل: اللي فيه مبلغ أو عملية مرفوضة أو معلقة أو عرض أو موعد أو نتيجة أو شحنة أو ورقة حكومية، وأي رسالة من تطبيق بنك معروف حتى من غير مبلغ، بيتبعت لسيرفر زاد والمساعد الذكي (Google Gemini أو Groq)، وبتتحفظ منه نسخة متغطية الأرقام لحد ما تمسح حسابك.'**
  String get appChoiceWhatIsSent;

  /// No description provided for @appChoiceAbsher.
  ///
  /// In ar, this message translates to:
  /// **'من تطبيق أبشر: النوع والتاريخ بس، من غير أرقام هوية أو لوحة أو كود.'**
  String get appChoiceAbsher;

  /// No description provided for @appChoiceChildNothing.
  ///
  /// In ar, this message translates to:
  /// **'حساب الطفل مابيتقريلوش أي إشعار.'**
  String get appChoiceChildNothing;

  /// No description provided for @appChoiceChild.
  ///
  /// In ar, this message translates to:
  /// **'حساب الطفل مابيتقريلوش أي إشعار.'**
  String get appChoiceChild;

  /// No description provided for @appChoiceNeedsAccess.
  ///
  /// In ar, this message translates to:
  /// **'محتاج إذن قراءة الإشعارات عشان أي اختيار يشتغل.'**
  String get appChoiceNeedsAccess;

  /// No description provided for @appChoiceSuggested.
  ///
  /// In ar, this message translates to:
  /// **'مقترح من اللي عندك'**
  String get appChoiceSuggested;

  /// No description provided for @appChoiceOthers.
  ///
  /// In ar, this message translates to:
  /// **'باقي التطبيقات اللي على موبايلك'**
  String get appChoiceOthers;

  /// No description provided for @appChoiceEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش تطبيقات تتعرض.'**
  String get appChoiceEmpty;

  /// No description provided for @appChoiceSearch.
  ///
  /// In ar, this message translates to:
  /// **'دوّر على تطبيق'**
  String get appChoiceSearch;

  /// No description provided for @bankDiscloseReads.
  ///
  /// In ar, this message translates to:
  /// **'بيتقري، حتى والتطبيق مقفول: إشعارات تطبيق الرسايل SMS، والبنوك اللي زاد يعرفها، والتطبيقات اللي تختارها بس.'**
  String get bankDiscloseReads;

  /// No description provided for @bankDiscloseSends.
  ///
  /// In ar, this message translates to:
  /// **'اللي يخصك منها (مبلغ، عملية، عرض، موعد، شحنة) عنوانه ونصه بيتبعتوا لسيرفر زاد، والمساعد الذكي (Google Gemini أو Groq)، وتيليجرام لو رابطه.'**
  String get bankDiscloseSends;

  /// No description provided for @bankDiscloseWhy.
  ///
  /// In ar, this message translates to:
  /// **'ليه: عشان يسجّل مصروفك ويفكّرك باللي يخصك. مابنبيعوش ولا بنستخدمه في الإعلانات.'**
  String get bankDiscloseWhy;

  /// No description provided for @bankDiscloseOtp.
  ///
  /// In ar, this message translates to:
  /// **'أكواد التأكيد (OTP) بيتجاهلها.'**
  String get bankDiscloseOtp;

  /// No description provided for @bankDiscloseOff.
  ///
  /// In ar, this message translates to:
  /// **'تقدر تقفله في أي وقت من إعدادات الموبايل.'**
  String get bankDiscloseOff;

  /// No description provided for @bankDiscloseMore.
  ///
  /// In ar, this message translates to:
  /// **'التفاصيل كاملة'**
  String get bankDiscloseMore;

  /// No description provided for @bankWaitingFirst.
  ///
  /// In ar, this message translates to:
  /// **'مفعّل • في انتظار أول إشعار'**
  String get bankWaitingFirst;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'مين في البيت'**
  String get presenceTitle;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'شارك حالتي مع العيلة'**
  String get presenceShare;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'في البيت ولا برا بس. موقعك مابيتبعتش لحد.'**
  String get presenceShareNote;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'في البيت 🏠'**
  String get presenceHome;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'برا البيت 🚗'**
  String get presenceAway;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'في البيت — نايم 😴'**
  String get presenceAsleep;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'مش معروف'**
  String get presenceUnknown;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'حد من العيلة'**
  String get presenceSomeone;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'احفظ واي فاي البيت'**
  String get presenceSaveWifi;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'حدّث واي فاي البيت'**
  String get presenceUpdateWifi;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'اتحفظ واي فاي البيت'**
  String get presenceWifiSaved;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'اتوصّل بواي فاي البيت وشغّل الموقع وجرّب تاني'**
  String get presenceNoWifi;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'عشان زاد يعرف إنك في البيت، أندرويد محتاج إذن الموقع أثناء استخدام التطبيق: يقرا واي فاي البيت، ويقارن مكانك على موبايلك بس. مكانك مابيتبعتش.'**
  String get presenceLocationWhy;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'كمّل'**
  String get presenceContinue;

  /// Who is home card.
  ///
  /// In ar, this message translates to:
  /// **'معرفتش أعمل ده، جرّب تاني'**
  String get presenceFailed;

  /// No description provided for @bankDiscloseTls.
  ///
  /// In ar, this message translates to:
  /// **'بياناتك مشفّرة وهي في الطريق بمعيار الأمان العالمي (TLS).'**
  String get bankDiscloseTls;

  /// Brain status card and map tabs.
  ///
  /// In ar, this message translates to:
  /// **'حالة زاد'**
  String get brainStatusTitle;

  /// Brain status card and map tabs.
  ///
  /// In ar, this message translates to:
  /// **'الاتصال شغال'**
  String get brainStatusConnected;

  /// Brain status card and map tabs.
  ///
  /// In ar, this message translates to:
  /// **'مش قادر أوصل لزاد دلوقتي'**
  String get brainStatusOffline;

  /// Brain status card and map tabs.
  ///
  /// In ar, this message translates to:
  /// **'بشوف الحالة…'**
  String get brainStatusChecking;

  /// Brain status card and map tabs.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات'**
  String get brainStatusNotifications;

  /// Brain status card and map tabs.
  ///
  /// In ar, this message translates to:
  /// **'قراية رسايل البنك'**
  String get brainStatusBank;

  /// Brain status card and map tabs.
  ///
  /// In ar, this message translates to:
  /// **'مسموح'**
  String get brainStatusAllowed;

  /// Brain status card and map tabs.
  ///
  /// In ar, this message translates to:
  /// **'اسمح'**
  String get brainStatusAllow;

  /// Brain status card and map tabs.
  ///
  /// In ar, this message translates to:
  /// **'استخدمت {percent}% من رصيد النهارده'**
  String brainStatusQuota(int percent);

  /// Brain status card and map tabs.
  ///
  /// In ar, this message translates to:
  /// **'الأقسام'**
  String get brainMapTabSections;

  /// Brain status card and map tabs.
  ///
  /// In ar, this message translates to:
  /// **'الناس والأماكن'**
  String get brainMapTabNetwork;

  /// How many notes.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =0{مفيش ملاحظات} =1{ملاحظة واحدة} =2{ملاحظتين} few{{count} ملاحظات} many{{count} ملاحظة} other{{count} ملاحظة}}'**
  String brainNotesCount(int count);

  /// Health context badge and menu.
  ///
  /// In ar, this message translates to:
  /// **'سكر'**
  String get hcBadgeDiabetes;

  /// Health context badge and menu.
  ///
  /// In ar, this message translates to:
  /// **'ضغط'**
  String get hcBadgeHypertension;

  /// Health context badge and menu.
  ///
  /// In ar, this message translates to:
  /// **'حساسية أكل'**
  String get hcBadgeAllergy;

  /// Health context badge and menu.
  ///
  /// In ar, this message translates to:
  /// **'حمل'**
  String get hcBadgePregnancy;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'عندي مشكلة في الغدة'**
  String get hcThyroid;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'غدة'**
  String get hcBadgeThyroid;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'عندي دهون عالية'**
  String get hcCholesterol;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'دهون'**
  String get hcBadgeCholesterol;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'عندي ربو'**
  String get hcAsthma;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'ربو'**
  String get hcBadgeAsthma;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'عندي مشكلة في القلب'**
  String get hcHeart;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'قلب'**
  String get hcBadgeHeart;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'عندي مشكلة في الكلى'**
  String get hcKidney;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'كلى'**
  String get hcBadgeKidney;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'متابعاتي'**
  String get careTitle;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'ده تذكير عام مش نصيحة طبية. اسأل دكتورك عن الميعاد المناسب ليك.'**
  String get careAskDoctor;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'لسه ماسجّلتش آخر مرة'**
  String get careNever;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'آخر مرة: {date}'**
  String careLastDone(String date);

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'الميعاد الجاي تقريباً: {date}'**
  String careNextDue(String date);

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'عدّى ميعادها'**
  String get careOverdue;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'عملتها النهارده'**
  String get careMarkDone;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'اتسجّل'**
  String get careSaved;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'التحليل التراكمي'**
  String get careCheckHba1c;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'فحص العين'**
  String get careCheckEye;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'تحليل بول للكلى'**
  String get careCheckKidneyUrine;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'فحص القدم'**
  String get careCheckFoot;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'تحليل الدهون'**
  String get careCheckLipids;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'قياس الضغط في البيت'**
  String get careCheckHomeBp;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'متابعة الكلى'**
  String get careCheckKidney;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'تحليل الغدة'**
  String get careCheckTsh;

  /// 2.10 care plans.
  ///
  /// In ar, this message translates to:
  /// **'وظائف الكلى'**
  String get careCheckKidneyFunction;

  /// Health context badge and menu.
  ///
  /// In ar, this message translates to:
  /// **'اللي زاد ياخده في حسابه في الأكل'**
  String get hcMenuSubtitle;

  /// Photo cap or photo reader down.
  ///
  /// In ar, this message translates to:
  /// **'خلصت صور النهارده'**
  String get photoCapTitle;

  /// Photo cap or photo reader down.
  ///
  /// In ar, this message translates to:
  /// **'خلصت صور النهارده المجانية (٣ في اليوم) — بترجع بكرة. سجّلها بالصوت أو اكتبها بإيدك.'**
  String get photoCapMessage;

  /// Photo cap or photo reader down.
  ///
  /// In ar, this message translates to:
  /// **'القراية مش متاحة دلوقتي'**
  String get photoUnavailableTitle;

  /// Photo cap or photo reader down.
  ///
  /// In ar, this message translates to:
  /// **'معرفتش أقرا الصورة دلوقتي — جرّب كمان شوية أو سجّلها بالصوت.'**
  String get photoUnavailableMessage;

  /// Photo cap or photo reader down.
  ///
  /// In ar, this message translates to:
  /// **'سجّلها بالصوت'**
  String get photoSayIt;

  /// Photo cap or photo reader down.
  ///
  /// In ar, this message translates to:
  /// **'اكتبها بإيدك'**
  String get photoTypeIt;

  /// No description provided for @placesNeedHome.
  ///
  /// In ar, this message translates to:
  /// **'شغال، بس زاد لسه مايعرفش بيتك فين. لو إنت في البيت دلوقتي دوس «ده بيتي»، أو سيبه يعرفه في ليلتين. المكان بيفضل على موبايلك.'**
  String get placesNeedHome;

  /// No description provided for @placesSetHome.
  ///
  /// In ar, this message translates to:
  /// **'ده بيتي'**
  String get placesSetHome;

  /// No description provided for @placesSetHomeFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أحدد مكانك دلوقتي. جرّب تاني.'**
  String get placesSetHomeFailed;

  /// No description provided for @placesNeedAlways.
  ///
  /// In ar, this message translates to:
  /// **'ناقص «السماح طول الوقت» من إعدادات الموقع، ومن غيره مفيش خروجة هتتسجل والتطبيق مقفول.'**
  String get placesNeedAlways;

  /// No description provided for @placesNeedLocation.
  ///
  /// In ar, this message translates to:
  /// **'الموقع مقفول أو مرفوض على موبايلك.'**
  String get placesNeedLocation;

  /// No description provided for @placesOpenSettings.
  ///
  /// In ar, this message translates to:
  /// **'افتح الإعدادات'**
  String get placesOpenSettings;

  /// No description provided for @placesOutingsOff.
  ///
  /// In ar, this message translates to:
  /// **'لما تفعّل تنبيهات الشارع، زاد يعرف إمتى خرجت ورجعت وصرفت كام — من غير ما مكان بيتك يسيب موبايلك.'**
  String get placesOutingsOff;

  /// No description provided for @placesOutingsFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أقرا خروجاتك'**
  String get placesOutingsFailed;

  /// No description provided for @placesRetry.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تاني'**
  String get placesRetry;

  /// No description provided for @placesOutingsFailedBody.
  ///
  /// In ar, this message translates to:
  /// **'خروجاتك موجودة، بس الاتصال ماجابهاش.'**
  String get placesOutingsFailedBody;

  /// What someone in the household last paid.
  ///
  /// In ar, this message translates to:
  /// **'البيت دفع {price} في {name}'**
  String homeDealsPaidHome(String price, String name);

  /// Admin only, a separate line: the household total spending on this item, not what the user paid.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي إنفاق البيت على {name}: {total} (منفصل عن اللي دفعته إنت)'**
  String dealsHouseholdSpent(String total, String name);

  /// A companion wardrobe item sold for seeds.
  ///
  /// In ar, this message translates to:
  /// **'تمرة'**
  String get compItemTamra;

  /// A companion wardrobe item sold for seeds.
  ///
  /// In ar, this message translates to:
  /// **'رمانة'**
  String get compItemRumman;

  /// A companion wardrobe item sold for seeds.
  ///
  /// In ar, this message translates to:
  /// **'غيمة'**
  String get compItemGhayma;

  /// A companion wardrobe item sold for seeds.
  ///
  /// In ar, this message translates to:
  /// **'نضارة مدورة'**
  String get compItemRoundGlasses;

  /// A companion wardrobe item sold for seeds.
  ///
  /// In ar, this message translates to:
  /// **'ببيونة'**
  String get compItemBowTie;

  /// A companion wardrobe item sold for seeds.
  ///
  /// In ar, this message translates to:
  /// **'سماعات'**
  String get compItemHeadphones;

  /// A companion wardrobe item sold for seeds.
  ///
  /// In ar, this message translates to:
  /// **'تاج'**
  String get compItemCrown;

  /// A companion wardrobe item sold for seeds.
  ///
  /// In ar, this message translates to:
  /// **'البحر'**
  String get compItemSea;

  /// A companion wardrobe item sold for seeds.
  ///
  /// In ar, this message translates to:
  /// **'غروب الصحرا'**
  String get compItemDesert;

  /// A companion wardrobe item sold for seeds.
  ///
  /// In ar, this message translates to:
  /// **'الفضا'**
  String get compItemSpace;

  /// A companion wardrobe item sold for seeds.
  ///
  /// In ar, this message translates to:
  /// **'أنا تمرة. حبة حبة، البيت بيتملي خير.'**
  String get compLineTamra;

  /// A companion wardrobe item sold for seeds.
  ///
  /// In ar, this message translates to:
  /// **'أنا رمانة. كل حبة متسجلة ليها مكان.'**
  String get compLineRumman;

  /// A companion wardrobe item sold for seeds.
  ///
  /// In ar, this message translates to:
  /// **'أنا غيمة. خفيفة، وبفكّرك براحة.'**
  String get compLineGhayma;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'المصاريف'**
  String get periodTopicSpending;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'المخزن'**
  String get periodTopicPantry;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'الصيدلية'**
  String get periodTopicPharmacy;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'العيلة'**
  String get periodTopicFamily;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'المخزن زي ما هو دلوقتي.'**
  String get periodPantryNow;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'{total} صنف، منهم {low} خلصوا أو قربوا'**
  String periodPantryCounts(int total, int low);

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'اللي خلص أو قرب'**
  String get periodPantryShare;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'المخزن فاضي.'**
  String get periodPantryEmpty;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أدوية متسجلة.'**
  String get periodPharmacyEmpty;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'الجرعات المسجّلة بس، ومش حكم على الالتزام.'**
  String get periodDosesNote;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'{name}: {count} جرعة مسجّلة'**
  String periodDosesLine(String name, int count);

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'{name} خلص.'**
  String periodMedicineOut(String name);

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'محدش من العيلة شارك مصروفه معاك لسه.'**
  String get periodFamilyEmpty;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'أنا'**
  String get periodFamilyMe;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'آخر ٣٠ يوم. اللي شارك مصروفه معاك بس.'**
  String get periodFamilyNote;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'المجموع: {amount}'**
  String periodFamilyTotal(String amount);

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'المهام'**
  String get periodTopicTasks;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'مفيش مهام في المدة دي.'**
  String get periodTasksEmpty;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'المهام اللي اتحطت في المدة، خلص منها كام.'**
  String get periodTasksNote;

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'{name}: خلص {done} من {total}'**
  String periodTasksLine(String name, int done, int total);

  /// Period report topic.
  ///
  /// In ar, this message translates to:
  /// **'أكتر بنود صرف العيلة'**
  String get periodFamilyCategories;

  /// No description provided for @scanQrFound.
  ///
  /// In ar, this message translates to:
  /// **'الفاتورة فيها QR: {seller}، الإجمالي {total}.'**
  String scanQrFound(String seller, String total);

  /// No description provided for @scanQrTotalOnly.
  ///
  /// In ar, this message translates to:
  /// **'سجّل الإجمالي بس'**
  String get scanQrTotalOnly;

  /// No description provided for @scanQrReadItems.
  ///
  /// In ar, this message translates to:
  /// **'اقرا الأصناف'**
  String get scanQrReadItems;

  /// No description provided for @scanQrTotalRead.
  ///
  /// In ar, this message translates to:
  /// **'الإجمالي اتقرا من الـQR، راجعه وأكّد'**
  String get scanQrTotalRead;

  /// No description provided for @scanMismatch.
  ///
  /// In ar, this message translates to:
  /// **'مجموع الأصناف {sum} مش زي الإجمالي {total}. ممكن ضريبة أو توصيل أو خصم، أو سطر اتقرا غلط. تسجّل أنهي؟'**
  String scanMismatch(String sum, String total);

  /// No description provided for @scanMismatchPrinted.
  ///
  /// In ar, this message translates to:
  /// **'الإجمالي {total}'**
  String scanMismatchPrinted(String total);

  /// No description provided for @scanMismatchSum.
  ///
  /// In ar, this message translates to:
  /// **'مجموع الأصناف {sum}'**
  String scanMismatchSum(String sum);

  /// No description provided for @scanMismatchRetake.
  ///
  /// In ar, this message translates to:
  /// **'صوّر تاني'**
  String get scanMismatchRetake;

  /// No description provided for @profileEditName.
  ///
  /// In ar, this message translates to:
  /// **'غيّر الاسم'**
  String get profileEditName;

  /// No description provided for @profileEditNameFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرناش نحفظ الاسم دلوقتي، جرّب تاني.'**
  String get profileEditNameFailed;

  /// Spending rhythm: weekend against other days.
  ///
  /// In ar, this message translates to:
  /// **'{higher, select, weekend{بتصرف في الويك إند أكتر من باقي الأسبوع بحوالي {percent}%} other{بتصرف في الويك إند أقل من باقي الأسبوع بحوالي {percent}%}}'**
  String twinContextWeekend(String higher, int percent);

  /// Spending rhythm: rainy against dry days.
  ///
  /// In ar, this message translates to:
  /// **'{higher, select, rainy{بتصرف في الأيام الممطرة أكتر من الأيام الجافة بحوالي {percent}%} other{بتصرف في الأيام الممطرة أقل من الأيام الجافة بحوالي {percent}%}}'**
  String twinContextRain(String higher, int percent);

  /// Evidence behind a context rhythm.
  ///
  /// In ar, this message translates to:
  /// **'اتقارنت {count} يوم صرف'**
  String twinEvidenceContext(int count);

  /// Medicine scan (2026-12-06): msDisclaimer
  ///
  /// In ar, this message translates to:
  /// **'ده تعريف بالمعلومات المكتوبة على العلبة أو الروشتة، مش توصية ولا بديل عن الدكتور أو الصيدلي. زاد مش مسؤول عن قرار علاج أو شراء. الأسعار تقريبية وممكن تختلف.'**
  String get msDisclaimer;

  /// Medicine scan (2026-12-06): msEntryBox
  ///
  /// In ar, this message translates to:
  /// **'صوّر علبة الدوا'**
  String get msEntryBox;

  /// Medicine scan (2026-12-06): msEntryRx
  ///
  /// In ar, this message translates to:
  /// **'صوّر الروشتة'**
  String get msEntryRx;

  /// Medicine scan (2026-12-06): msHomeTitle
  ///
  /// In ar, this message translates to:
  /// **'اعرف الدوا'**
  String get msHomeTitle;

  /// Medicine scan (2026-12-06): msHomeIntro
  ///
  /// In ar, this message translates to:
  /// **'صوّر علبة دوا أو روشتة وشوف المكتوب عليها وأسعارها وأقرب صيدلية. تعريف بس، من غير أي توصية.'**
  String get msHomeIntro;

  /// Medicine scan (2026-12-06): msConsentTitle
  ///
  /// In ar, this message translates to:
  /// **'موافقتك على قراية صور الدوا'**
  String get msConsentTitle;

  /// Medicine scan (2026-12-06): msConsentBody
  ///
  /// In ar, this message translates to:
  /// **'الصورة بتتبعت لخدمة ذكاء اصطناعي تقرا المكتوب عليها بس، ومابتتحفظش عندنا. النص المقروء مابيتحفظش إلا لو داست «احفظ» على روشتة. الأسعار بتتدوّر من اسم الدوا بس، من غير اسمك ولا اسم المريض. تقدر تسحب موافقتك في أي وقت.'**
  String get msConsentBody;

  /// Medicine scan (2026-12-06): msConsentAgree
  ///
  /// In ar, this message translates to:
  /// **'موافق، كمّل'**
  String get msConsentAgree;

  /// Medicine scan (2026-12-06): msConsentWithdraw
  ///
  /// In ar, this message translates to:
  /// **'سحب الموافقة'**
  String get msConsentWithdraw;

  /// Medicine scan (2026-12-06): msChildBlocked
  ///
  /// In ar, this message translates to:
  /// **'مسح الدوا مش متاح لحساب الطفل.'**
  String get msChildBlocked;

  /// Medicine scan (2026-12-06): msReading
  ///
  /// In ar, this message translates to:
  /// **'بقرا المكتوب على الصورة...'**
  String get msReading;

  /// Medicine scan (2026-12-06): msUnclear
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أقرا الصورة. جرّب تصوّر أقرب وإضاءة أحسن.'**
  String get msUnclear;

  /// Medicine scan (2026-12-06): msFailed
  ///
  /// In ar, this message translates to:
  /// **'حصلت مشكلة. جرّب تاني.'**
  String get msFailed;

  /// Medicine scan (2026-12-06): msBoxTitle
  ///
  /// In ar, this message translates to:
  /// **'معلومات الدوا'**
  String get msBoxTitle;

  /// Medicine scan (2026-12-06): msRxTitle
  ///
  /// In ar, this message translates to:
  /// **'معلومات الروشتة'**
  String get msRxTitle;

  /// Medicine scan (2026-12-06): msPrinted
  ///
  /// In ar, this message translates to:
  /// **'المكتوب على العلبة'**
  String get msPrinted;

  /// Medicine scan (2026-12-06): msStrength
  ///
  /// In ar, this message translates to:
  /// **'التركيز: {value}'**
  String msStrength(String value);

  /// Medicine scan (2026-12-06): msForm
  ///
  /// In ar, this message translates to:
  /// **'الشكل: {value}'**
  String msForm(String value);

  /// Medicine scan (2026-12-06): msActive
  ///
  /// In ar, this message translates to:
  /// **'المادة الفعالة: {value}'**
  String msActive(String value);

  /// Medicine scan (2026-12-06): msPriceTitle
  ///
  /// In ar, this message translates to:
  /// **'السعر'**
  String get msPriceTitle;

  /// Medicine scan (2026-12-06): msNoPrice
  ///
  /// In ar, this message translates to:
  /// **'مفيش سعر متاح'**
  String get msNoPrice;

  /// Medicine scan (2026-12-06): msYourLast
  ///
  /// In ar, this message translates to:
  /// **'آخر مرة اشتريته: {price} ({date})'**
  String msYourLast(String price, String date);

  /// Medicine scan (2026-12-06): msCrowdLabel
  ///
  /// In ar, this message translates to:
  /// **'سعر مشابه من عملاء زاد القريبين'**
  String get msCrowdLabel;

  /// Medicine scan (2026-12-06): msCrowdLine
  ///
  /// In ar, this message translates to:
  /// **'{price} من {count} بلاغ، آخر بلاغ {date}'**
  String msCrowdLine(String price, int count, String date);

  /// Medicine scan (2026-12-06): msLabelOfficial
  ///
  /// In ar, this message translates to:
  /// **'سعر رسمي'**
  String get msLabelOfficial;

  /// Medicine scan (2026-12-06): msLabelStore
  ///
  /// In ar, this message translates to:
  /// **'سعر المتجر'**
  String get msLabelStore;

  /// Medicine scan (2026-12-06): msSourceLine
  ///
  /// In ar, this message translates to:
  /// **'المصدر: {source}، {date}'**
  String msSourceLine(String source, String date);

  /// Medicine scan (2026-12-06): msNearest
  ///
  /// In ar, this message translates to:
  /// **'أقرب صيدليات'**
  String get msNearest;

  /// Medicine scan (2026-12-06): msNoPharmacies
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أحدد أقرب صيدليات (محتاج الموقع).'**
  String get msNoPharmacies;

  /// Medicine scan (2026-12-06): msAvailTitle
  ///
  /// In ar, this message translates to:
  /// **'متوفر في'**
  String get msAvailTitle;

  /// Medicine scan (2026-12-06): msAvailLine
  ///
  /// In ar, this message translates to:
  /// **'{pharmacy}: حسب بلاغ عميل، أسبوع {week}'**
  String msAvailLine(String pharmacy, String week);

  /// Medicine scan (2026-12-06): msAvailUnknown
  ///
  /// In ar, this message translates to:
  /// **'التوافر مش معروف. اتصل بالصيدلية قبل ما تروح.'**
  String get msAvailUnknown;

  /// Medicine scan (2026-12-06): msForTitle
  ///
  /// In ar, this message translates to:
  /// **'بيتستعمل في إيه'**
  String get msForTitle;

  /// Medicine scan (2026-12-06): msForPrinted
  ///
  /// In ar, this message translates to:
  /// **'حسب النشرة/العبوة: {text}'**
  String msForPrinted(String text);

  /// Medicine scan (2026-12-06): msForUnknown
  ///
  /// In ar, this message translates to:
  /// **'مش مكتوب على اللي اتصوّر. اسأل الصيدلي.'**
  String get msForUnknown;

  /// Medicine scan (2026-12-06): msIllegible
  ///
  /// In ar, this message translates to:
  /// **'مش واضح، اسأل الصيدلي'**
  String get msIllegible;

  /// Medicine scan (2026-12-06): msRxQty
  ///
  /// In ar, this message translates to:
  /// **'الكمية: {value}'**
  String msRxQty(String value);

  /// Medicine scan (2026-12-06): msRxLinePrice
  ///
  /// In ar, this message translates to:
  /// **'السعر المحسوب: {price}'**
  String msRxLinePrice(String price);

  /// Medicine scan (2026-12-06): msRxTotal
  ///
  /// In ar, this message translates to:
  /// **'المجموع التقريبي: {total}'**
  String msRxTotal(String total);

  /// Medicine scan (2026-12-06): msRxNoTotal
  ///
  /// In ar, this message translates to:
  /// **'مفيش مجموع لأن في سطر من غير سعر أو مش واضح.'**
  String get msRxNoTotal;

  /// Medicine scan (2026-12-06): msRxSave
  ///
  /// In ar, this message translates to:
  /// **'احفظ'**
  String get msRxSave;

  /// Medicine scan (2026-12-06): msRxSaved
  ///
  /// In ar, this message translates to:
  /// **'اتحفظ النص المقروء، من غير صورة.'**
  String get msRxSaved;

  /// Medicine scan (2026-12-06): msShareTitle
  ///
  /// In ar, this message translates to:
  /// **'شارك سعر الدوا مع الجيران'**
  String get msShareTitle;

  /// Medicine scan (2026-12-06): msShareBody
  ///
  /// In ar, this message translates to:
  /// **'لو اشتريت دوا من صيدلية وسجّلت سعره، بنشارك اسم الدوا والسعر والمدينة واليوم بس، من غير اسمك ولا عنوانك. مقفولة لحد ما تفتحها.'**
  String get msShareBody;

  /// Medicine scan (2026-12-06): msOpenSource
  ///
  /// In ar, this message translates to:
  /// **'افتح المصدر'**
  String get msOpenSource;

  /// Medicine scan (2026-12-06): msSaveFailed
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش. محتاج نت.'**
  String get msSaveFailed;

  /// E50 scene: Zado holding the meter
  ///
  /// In ar, this message translates to:
  /// **'زادو ماسك جهاز السكر'**
  String get glSceneZadoLabel;

  /// E50 scene: the glucose meter
  ///
  /// In ar, this message translates to:
  /// **'جهاز قياس السكر'**
  String get glSceneMeterLabel;

  /// E50 scene: latest reading
  ///
  /// In ar, this message translates to:
  /// **'آخر قياس {value}'**
  String glSceneLabelReading(String value);

  /// E50 scene: no reading yet
  ///
  /// In ar, this message translates to:
  /// **'مفيش قياس لسه'**
  String get glSceneLabelNone;

  /// E50 scene: long-press adds a reading
  ///
  /// In ar, this message translates to:
  /// **'اضغط مطوّلاً علشان تسجّل قياس جديد'**
  String get glSceneHint;

  /// E50 scene: Zado reads the meter
  ///
  /// In ar, this message translates to:
  /// **'آخر قياس سجّلته {value}'**
  String glSceneMeasured(String value);

  /// E50 scene: nothing yet
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش قياس. اضغط مطوّلاً على زادو وسجّل أول قياس.'**
  String get glSceneNone;

  /// E50 scene: in range
  ///
  /// In ar, this message translates to:
  /// **'قياسك جوه الحدود اللي حطّها دكتورك. عاش!'**
  String get glSceneInRange;

  /// E50 scene: no limits set
  ///
  /// In ar, this message translates to:
  /// **'ده آخر قياس سجّلته. ضيف حدود دكتورك من الإعدادات.'**
  String get glSceneNoLimits;

  /// E50 scene: open the alert page
  ///
  /// In ar, this message translates to:
  /// **'افتح التنبيه'**
  String get glSceneOpenAlert;

  /// No description provided for @learnedTitle.
  ///
  /// In ar, this message translates to:
  /// **'اللي زاد اتعلّمه'**
  String get learnedTitle;

  /// No description provided for @learnedEyebrow.
  ///
  /// In ar, this message translates to:
  /// **'خصوصيتك'**
  String get learnedEyebrow;

  /// No description provided for @learnedState.
  ///
  /// In ar, this message translates to:
  /// **'كل اللي زاد اتعلّمه عنك، وإنت تعرف'**
  String get learnedState;

  /// No description provided for @learnedPendingTitle.
  ///
  /// In ar, this message translates to:
  /// **'اللي مستني تأكيدك'**
  String get learnedPendingTitle;

  /// No description provided for @learnedLogTitle.
  ///
  /// In ar, this message translates to:
  /// **'اللي اتعلّمه'**
  String get learnedLogTitle;

  /// No description provided for @learnedEmpty.
  ///
  /// In ar, this message translates to:
  /// **'زاد لسه ماتعلّمش حاجة عنك.'**
  String get learnedEmpty;

  /// No description provided for @learnedUnnamed.
  ///
  /// In ar, this message translates to:
  /// **'حاجة اتعلّمها'**
  String get learnedUnnamed;

  /// No description provided for @learnedSettingsBody.
  ///
  /// In ar, this message translates to:
  /// **'اللي زاد اتعلّمه عنك وسجله'**
  String get learnedSettingsBody;

  /// Street alerts on, notification permission off
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات مقفولة لزاد، فالتنبيه وإنت عند المحل مش هيظهرلك.'**
  String get placesNeedNotifications;

  /// Button: ask for the notification permission
  ///
  /// In ar, this message translates to:
  /// **'فعّل الإشعارات'**
  String get placesAllowNotifications;

  /// A stored pantry unit as read. Arabic shows the stored word.
  ///
  /// In ar, this message translates to:
  /// **'{stored}'**
  String pantryUnitShown(String unit, String stored);

  /// No description provided for @popularStoresHeader.
  ///
  /// In ar, this message translates to:
  /// **'متاجر مشهورة في بلدك'**
  String get popularStoresHeader;

  /// No description provided for @popularStoresEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد متاجر مسجّلة لبلدك حتى الآن.'**
  String get popularStoresEmpty;

  /// No description provided for @popularStoresOpen.
  ///
  /// In ar, this message translates to:
  /// **'افتح {store}'**
  String popularStoresOpen(String store);

  /// Confirmation after an expense is saved.
  ///
  /// In ar, this message translates to:
  /// **'اتسجّل المصروف'**
  String get quickExpenseSavedToast;

  /// Undo action on the expense saved snackbar.
  ///
  /// In ar, this message translates to:
  /// **'تراجع'**
  String get quickExpenseUndo;

  /// Companion screen when the read failed for a reason other than the network.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش بيانات للرفيق. جرّب تاني بعد شوية.'**
  String get compEmptyMsg;

  /// Household people card title.
  ///
  /// In ar, this message translates to:
  /// **'مين معاك في البيت؟'**
  String get peopleTitle;

  /// Household people hint.
  ///
  /// In ar, this message translates to:
  /// **'اختياري. بتتحفظ في حسابك إنت.'**
  String get peopleHint;

  /// Household people empty state.
  ///
  /// In ar, this message translates to:
  /// **'لسه ماضفتش حد.'**
  String get peopleEmpty;

  /// Add a household person.
  ///
  /// In ar, this message translates to:
  /// **'ضيف فرد'**
  String get peopleAdd;

  /// Person name field.
  ///
  /// In ar, this message translates to:
  /// **'الاسم'**
  String get peopleName;

  /// Person age field.
  ///
  /// In ar, this message translates to:
  /// **'العمر'**
  String get peopleAge;

  /// Confirm adding a person.
  ///
  /// In ar, this message translates to:
  /// **'ضيفه'**
  String get peopleConfirm;

  /// Close the person dialog.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get peopleCancel;

  /// Remove a person.
  ///
  /// In ar, this message translates to:
  /// **'شيله'**
  String get peopleRemove;

  /// Remove confirmation.
  ///
  /// In ar, this message translates to:
  /// **'تشيل {name} من أفراد البيت؟'**
  String peopleRemoveTitle(String name);

  /// Birth year line.
  ///
  /// In ar, this message translates to:
  /// **'مواليد {year}'**
  String peopleBorn(String year);

  /// Duplicate person.
  ///
  /// In ar, this message translates to:
  /// **'الاسم ده متسجل قبل كده.'**
  String get peopleExists;

  /// Person not saved.
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش. جرّب تاني.'**
  String get peopleNotSaved;

  /// Relation: spouse.
  ///
  /// In ar, this message translates to:
  /// **'زوج أو زوجة'**
  String get peopleRelationSpouse;

  /// Relation: brother.
  ///
  /// In ar, this message translates to:
  /// **'أخ'**
  String get peopleRelationBrother;

  /// Relation: sister.
  ///
  /// In ar, this message translates to:
  /// **'أخت'**
  String get peopleRelationSister;

  /// Relation: grandfather.
  ///
  /// In ar, this message translates to:
  /// **'جد'**
  String get peopleRelationGrandfather;

  /// Relation: grandmother.
  ///
  /// In ar, this message translates to:
  /// **'جدة'**
  String get peopleRelationGrandmother;

  /// No description provided for @alarmNoticeTitle.
  ///
  /// In ar, this message translates to:
  /// **'منبه زاد'**
  String get alarmNoticeTitle;

  /// No description provided for @alarmNoticeBody.
  ///
  /// In ar, this message translates to:
  /// **'اضغط عشان أظبط المنبه {time}'**
  String alarmNoticeBody(String time);

  /// No description provided for @navFourToday.
  ///
  /// In ar, this message translates to:
  /// **'النهارده'**
  String get navFourToday;

  /// No description provided for @navFourFamily.
  ///
  /// In ar, this message translates to:
  /// **'العيلة'**
  String get navFourFamily;

  /// No description provided for @navFourHome.
  ///
  /// In ar, this message translates to:
  /// **'البيت'**
  String get navFourHome;

  /// No description provided for @navFourMoney.
  ///
  /// In ar, this message translates to:
  /// **'الفلوس'**
  String get navFourMoney;

  /// No description provided for @navFourAskZad.
  ///
  /// In ar, this message translates to:
  /// **'اسأل زاد'**
  String get navFourAskZad;

  /// No description provided for @settingsNewNavTitle.
  ///
  /// In ar, this message translates to:
  /// **'الشكل الجديد'**
  String get settingsNewNavTitle;

  /// No description provided for @settingsNewNavBody.
  ///
  /// In ar, this message translates to:
  /// **'أربع تبويبات: النهارده والعيلة والبيت والفلوس، وزاد في النص. تقدر ترجع للشكل القديم في أي وقت.'**
  String get settingsNewNavBody;

  /// No description provided for @fdlSosTitle.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد نداء الطوارئ'**
  String get fdlSosTitle;

  /// No description provided for @fdlSosBody.
  ///
  /// In ar, this message translates to:
  /// **'هيتبعت تنبيه فوري لكل أفراد العائلة إنك محتاج مساعدة. متأكد؟'**
  String get fdlSosBody;

  /// No description provided for @fdlSosSend.
  ///
  /// In ar, this message translates to:
  /// **'أرسل النداء'**
  String get fdlSosSend;

  /// No description provided for @fdlShareInviteText.
  ///
  /// In ar, this message translates to:
  /// **'انضم إلى عائلتي في تطبيق زاد!\nكود الدعوة: {code}\nأو افتح الرابط: {link}'**
  String fdlShareInviteText(String code, String link);

  /// No description provided for @fdlShareSubject.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة الدعوة'**
  String get fdlShareSubject;

  /// No description provided for @fdlInviteTitle.
  ///
  /// In ar, this message translates to:
  /// **'دعوة أفراد جدد'**
  String get fdlInviteTitle;

  /// No description provided for @fdlMethodLink.
  ///
  /// In ar, this message translates to:
  /// **'رابط'**
  String get fdlMethodLink;

  /// No description provided for @fdlMethodCode.
  ///
  /// In ar, this message translates to:
  /// **'كود'**
  String get fdlMethodCode;

  /// No description provided for @fdlScanToJoin.
  ///
  /// In ar, this message translates to:
  /// **'مسح الرمز للانضمام:'**
  String get fdlScanToJoin;

  /// No description provided for @fdlInviteLinkLabel.
  ///
  /// In ar, this message translates to:
  /// **'رابط الدعوة:'**
  String get fdlInviteLinkLabel;

  /// No description provided for @fdlInviteCodeLabel.
  ///
  /// In ar, this message translates to:
  /// **'كود الدعوة:'**
  String get fdlInviteCodeLabel;

  /// No description provided for @fdlShareViaWhatsApp.
  ///
  /// In ar, this message translates to:
  /// **'شارك عبر واتساب:'**
  String get fdlShareViaWhatsApp;

  /// No description provided for @fdlAllApps.
  ///
  /// In ar, this message translates to:
  /// **'جميع التطبيقات'**
  String get fdlAllApps;

  /// No description provided for @fdlShareQrText.
  ///
  /// In ar, this message translates to:
  /// **'انضم إلى عائلتي في تطبيق زاد! امسح الرمز: {link}'**
  String fdlShareQrText(String link);

  /// No description provided for @fdlShareLinkText.
  ///
  /// In ar, this message translates to:
  /// **'انضم إلى عائلتي في تطبيق زاد!\nرابط الدعوة: {link}'**
  String fdlShareLinkText(String link);

  /// No description provided for @fdlShareCodeText.
  ///
  /// In ar, this message translates to:
  /// **'انضم إلى عائلتي في تطبيق زاد!\nكود الدعوة: {code}'**
  String fdlShareCodeText(String code);

  /// No description provided for @fdlAliasHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: الابن أحمد'**
  String get fdlAliasHint;

  /// No description provided for @fdlCodeHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: ZAD-1234'**
  String get fdlCodeHint;

  /// No description provided for @fdlPasteInvite.
  ///
  /// In ar, this message translates to:
  /// **'الصق رابط أو كود الدعوة'**
  String get fdlPasteInvite;

  /// No description provided for @fdlChoreAddTitle.
  ///
  /// In ar, this message translates to:
  /// **'إضافة مهمة جديدة'**
  String get fdlChoreAddTitle;

  /// No description provided for @fdlChoreHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: ترتيب الغرفة'**
  String get fdlChoreHint;

  /// No description provided for @fdlRewardLabel.
  ///
  /// In ar, this message translates to:
  /// **'المكافأة'**
  String get fdlRewardLabel;

  /// No description provided for @fdlRewardLabelCurrency.
  ///
  /// In ar, this message translates to:
  /// **'المكافأة ({currency})'**
  String fdlRewardLabelCurrency(String currency);

  /// No description provided for @fdlAssignee.
  ///
  /// In ar, this message translates to:
  /// **'المكلف بالمهمة:'**
  String get fdlAssignee;

  /// No description provided for @fdlDueOptional.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ التسليم (اختياري)'**
  String get fdlDueOptional;

  /// No description provided for @fdlGroceryTitle.
  ///
  /// In ar, this message translates to:
  /// **'نزّلها في التسوق'**
  String get fdlGroceryTitle;

  /// No description provided for @fdlGroceryHint.
  ///
  /// In ar, this message translates to:
  /// **'مثلاً: حليب'**
  String get fdlGroceryHint;

  /// No description provided for @fdlRequestTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلب مصروف أو مشتريات'**
  String get fdlRequestTitle;

  /// No description provided for @fdlRequestWhat.
  ///
  /// In ar, this message translates to:
  /// **'ماذا تريد أن تشتري؟'**
  String get fdlRequestWhat;

  /// No description provided for @fdlRequestAmount.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ المطلوب'**
  String get fdlRequestAmount;

  /// No description provided for @fdlRequestAmountCurrency.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ المطلوب ({currency})'**
  String fdlRequestAmountCurrency(String currency);

  /// No description provided for @fdlRequestSend.
  ///
  /// In ar, this message translates to:
  /// **'إرسال الطلب'**
  String get fdlRequestSend;

  /// No description provided for @fdlLimitBody.
  ///
  /// In ar, this message translates to:
  /// **'حدد أقصى مبلغ يقدر {name} يصرفه يومياً/أسبوعياً. اتركه فارغاً لإلغاء الحد.'**
  String fdlLimitBody(String name);

  /// No description provided for @fdlLimitDaily.
  ///
  /// In ar, this message translates to:
  /// **'الحد اليومي ({currency})'**
  String fdlLimitDaily(String currency);

  /// No description provided for @fdlLimitWeekly.
  ///
  /// In ar, this message translates to:
  /// **'الحد الأسبوعي ({currency})'**
  String fdlLimitWeekly(String currency);

  /// No description provided for @fdlClosingDayAfter.
  ///
  /// In ar, this message translates to:
  /// **'بعد يومين'**
  String get fdlClosingDayAfter;

  /// No description provided for @fdlClosingWeek.
  ///
  /// In ar, this message translates to:
  /// **'بعد أسبوع'**
  String get fdlClosingWeek;

  /// No description provided for @fdlClosingByMe.
  ///
  /// In ar, this message translates to:
  /// **'أنا أقفله'**
  String get fdlClosingByMe;

  /// No description provided for @fdlPollTitle.
  ///
  /// In ar, this message translates to:
  /// **'تصويت عائلي'**
  String get fdlPollTitle;

  /// No description provided for @fdlPollQuestion.
  ///
  /// In ar, this message translates to:
  /// **'السؤال'**
  String get fdlPollQuestion;

  /// No description provided for @fdlPollOption.
  ///
  /// In ar, this message translates to:
  /// **'خيار {n}'**
  String fdlPollOption(int n);

  /// No description provided for @fdlPollAddOption.
  ///
  /// In ar, this message translates to:
  /// **'+ إضافة خيار'**
  String get fdlPollAddOption;

  /// No description provided for @fdlPollCloses.
  ///
  /// In ar, this message translates to:
  /// **'يتقفل إمتى؟'**
  String get fdlPollCloses;

  /// No description provided for @fdlPollSend.
  ///
  /// In ar, this message translates to:
  /// **'إرسال التصويت'**
  String get fdlPollSend;

  /// No description provided for @prfMemorySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيتعلم من صرفك ومخزونك عشان يساعدك — شوف اللي اتعلمه وامسح أي حاجة'**
  String get prfMemorySubtitle;

  /// No description provided for @prfLogSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'كل حاجة زاد سجّلها أو عدّلها لك'**
  String get prfLogSubtitle;

  /// No description provided for @prfAssistantAlertsTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات المساعد الذكي'**
  String get prfAssistantAlertsTitle;

  /// No description provided for @prfAssistantAlertsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'التحكم في التنبيهات الذكية'**
  String get prfAssistantAlertsSubtitle;

  /// No description provided for @prfNewGoalTitle.
  ///
  /// In ar, this message translates to:
  /// **'هدف حياة جديد'**
  String get prfNewGoalTitle;

  /// No description provided for @prfNewGoalSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'خلّي زاد يتابع معاك هدف توفير أو عادة'**
  String get prfNewGoalSubtitle;

  /// No description provided for @prfEditProfileTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الملف الشخصي'**
  String get prfEditProfileTitle;

  /// No description provided for @prfEditProfileSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الاسم أو اللقب'**
  String get prfEditProfileSubtitle;

  /// No description provided for @prfFamilyTitle.
  ///
  /// In ar, this message translates to:
  /// **'إدارة العائلة'**
  String get prfFamilyTitle;

  /// No description provided for @prfFamilySubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الأعضاء والصلاحيات'**
  String get prfFamilySubtitle;

  /// No description provided for @prfRegionalTitle.
  ///
  /// In ar, this message translates to:
  /// **'الإعدادات الإقليمية'**
  String get prfRegionalTitle;

  /// No description provided for @prfRegionalSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'البلد والعملة'**
  String get prfRegionalSubtitle;

  /// No description provided for @prfSupportTitle.
  ///
  /// In ar, this message translates to:
  /// **'الدعم الفني'**
  String get prfSupportTitle;

  /// No description provided for @prfSupportSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'شكوى أو مشكلة؟ كلّم فريق الدعم'**
  String get prfSupportSubtitle;

  /// No description provided for @prfTermsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'سياسة الاستخدام والخصوصية'**
  String get prfTermsSubtitle;

  /// No description provided for @prfDeleteAccountTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف الحساب'**
  String get prfDeleteAccountTitle;

  /// No description provided for @prfDeleteAccountSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'بيتمسح بعد مهلة ١٤ يوم'**
  String get prfDeleteAccountSubtitle;

  /// No description provided for @prfBudgetTitle.
  ///
  /// In ar, this message translates to:
  /// **'الميزانية وطرق الدفع'**
  String get prfBudgetTitle;

  /// No description provided for @prfBudgetSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'الميزانية الشهرية والربط البنكي'**
  String get prfBudgetSubtitle;

  /// No description provided for @prfStatementSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'استورد كشف حساب CSV من البنك'**
  String get prfStatementSubtitle;

  /// No description provided for @prfAchievementsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'نقاطك وإنجازاتك من المساهمة بالأسعار'**
  String get prfAchievementsSubtitle;

  /// No description provided for @prfSignOut.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الخروج'**
  String get prfSignOut;

  /// No description provided for @prfDeleteBody.
  ///
  /// In ar, this message translates to:
  /// **'هنقفل حسابك دلوقتي، وبعد ١٤ يوم هيتمسح هو وكل بياناته نهائياً. لو غيّرت رأيك، ادخل بنفس الحساب قبلها وهتقدر ترجّعه.'**
  String get prfDeleteBody;

  /// No description provided for @prfDeleteConfirm.
  ///
  /// In ar, this message translates to:
  /// **'نعم، احذف الحساب'**
  String get prfDeleteConfirm;

  /// No description provided for @prfDeleteFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حذف الحساب. تحقق من الاتصال وحاول مرة أخرى.'**
  String get prfDeleteFailed;

  /// No description provided for @prfSaved.
  ///
  /// In ar, this message translates to:
  /// **'تم حفظ التغييرات'**
  String get prfSaved;

  /// No description provided for @prfSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ التغييرات — تحقق من الاتصال وحاول مرة أخرى'**
  String get prfSaveFailed;

  /// No description provided for @prfEditNameTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الاسم'**
  String get prfEditNameTitle;

  /// No description provided for @prfGoalName.
  ///
  /// In ar, this message translates to:
  /// **'اسم الهدف'**
  String get prfGoalName;

  /// No description provided for @prfGoalMetricEg.
  ///
  /// In ar, this message translates to:
  /// **'إزاي بنقيسه؟ (مثال: 500 جنيه شهرياً)'**
  String get prfGoalMetricEg;

  /// No description provided for @prfGoalMetricSa.
  ///
  /// In ar, this message translates to:
  /// **'إزاي بنقيسه؟ (مثال: 500 ريال شهرياً)'**
  String get prfGoalMetricSa;

  /// No description provided for @prfGoalDeadline.
  ///
  /// In ar, this message translates to:
  /// **'الاستحقاق (اختياري)'**
  String get prfGoalDeadline;

  /// No description provided for @prfGoalDeadlineHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: 2026-12-31'**
  String get prfGoalDeadlineHint;

  /// No description provided for @prfGoalSave.
  ///
  /// In ar, this message translates to:
  /// **'احفظ'**
  String get prfGoalSave;

  /// No description provided for @prfAliasLabel.
  ///
  /// In ar, this message translates to:
  /// **'الاسم / اللقب'**
  String get prfAliasLabel;

  /// No description provided for @prfAliasHint.
  ///
  /// In ar, this message translates to:
  /// **'مثال: الأب'**
  String get prfAliasHint;

  /// No description provided for @prfSaveChanges.
  ///
  /// In ar, this message translates to:
  /// **'حفظ التغييرات'**
  String get prfSaveChanges;

  /// No description provided for @prfCurrency.
  ///
  /// In ar, this message translates to:
  /// **'العملة'**
  String get prfCurrency;

  /// No description provided for @prfCurrencyAuto.
  ///
  /// In ar, this message translates to:
  /// **'العملة بتتحدد تلقائياً حسب البلد المختار فوق'**
  String get prfCurrencyAuto;

  /// No description provided for @prfChangeCountryTitle.
  ///
  /// In ar, this message translates to:
  /// **'تغيّر البلد لـ {country}؟'**
  String prfChangeCountryTitle(String country);

  /// No description provided for @prfCurrencyWillBe.
  ///
  /// In ar, this message translates to:
  /// **'العملة هتبقى {symbol} ({code}).'**
  String prfCurrencyWillBe(String symbol, String code);

  /// No description provided for @prfLimitConverted.
  ///
  /// In ar, this message translates to:
  /// **'سقفك الشهري هيتحوّل من {from} إلى {to}، وميزانيات الفئات كمان.'**
  String prfLimitConverted(String from, String to);

  /// No description provided for @prfNoRate.
  ///
  /// In ar, this message translates to:
  /// **'مش عارف سعر التحويل، فسقفك الشهري هيفضل بنفس الرقم — راجعه بعد التغيير.'**
  String get prfNoRate;

  /// No description provided for @prfChange.
  ///
  /// In ar, this message translates to:
  /// **'غيّر'**
  String get prfChange;

  /// No description provided for @prfKidsRelockTitle.
  ///
  /// In ar, this message translates to:
  /// **'إعادة قفل وضع الأطفال'**
  String get prfKidsRelockTitle;

  /// No description provided for @prfKidsRelockSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'يرجع الجهاز لوضع الأطفال'**
  String get prfKidsRelockSubtitle;

  /// No description provided for @prfKidsEnterTitle.
  ///
  /// In ar, this message translates to:
  /// **'تبديل لوضع الأطفال'**
  String get prfKidsEnterTitle;

  /// No description provided for @prfKidsEnterSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'لما تدي الجهاز لطفلك مؤقتاً — الخروج محتاج PIN'**
  String get prfKidsEnterSubtitle;

  /// No description provided for @psNoFamily.
  ///
  /// In ar, this message translates to:
  /// **'أنت لست منضماً لأي عائلة حالياً.'**
  String get psNoFamily;

  /// No description provided for @psFamilyInviteCode.
  ///
  /// In ar, this message translates to:
  /// **'كود دعوة العائلة'**
  String get psFamilyInviteCode;

  /// No description provided for @psKickFailed.
  ///
  /// In ar, this message translates to:
  /// **'فشل طرد العضو، يرجى المحاولة لاحقاً.'**
  String get psKickFailed;

  /// No description provided for @psRoleFailed.
  ///
  /// In ar, this message translates to:
  /// **'فشل تغيير الصلاحية، يرجى المحاولة لاحقاً.'**
  String get psRoleFailed;

  /// No description provided for @psPromoteAdmin.
  ///
  /// In ar, this message translates to:
  /// **'ترقية لمدير'**
  String get psPromoteAdmin;

  /// No description provided for @psDemoteMember.
  ///
  /// In ar, this message translates to:
  /// **'إرجاع لعضو (Member)'**
  String get psDemoteMember;

  /// No description provided for @psSetChild.
  ///
  /// In ar, this message translates to:
  /// **'تعيين كابن/ابنة'**
  String get psSetChild;

  /// No description provided for @psKickMember.
  ///
  /// In ar, this message translates to:
  /// **'طرد العضو'**
  String get psKickMember;

  /// No description provided for @psBudgetPageTitle.
  ///
  /// In ar, this message translates to:
  /// **'طرق الدفع والميزانية'**
  String get psBudgetPageTitle;

  /// No description provided for @psCurrentMonthlyBudget.
  ///
  /// In ar, this message translates to:
  /// **'الميزانية الشهرية الحالية'**
  String get psCurrentMonthlyBudget;

  /// No description provided for @psDiagNoPermission.
  ///
  /// In ar, this message translates to:
  /// **'الصلاحية مش ممنوحة — فعّلها من إعدادات الوصول للإشعارات'**
  String get psDiagNoPermission;

  /// No description provided for @psDiagNotBound.
  ///
  /// In ar, this message translates to:
  /// **'السيرفس مش مربوط — اضغط زر إعادة الربط'**
  String get psDiagNotBound;

  /// No description provided for @psDiagNoNotifs.
  ///
  /// In ar, this message translates to:
  /// **'السيرفس مربوط بس مش بيوصلوش إشعارات — جرب requestRebind'**
  String get psDiagNoNotifs;

  /// No description provided for @psDiagWaiting.
  ///
  /// In ar, this message translates to:
  /// **'مستني وصول الإشعار التجريبي للمستمع...'**
  String get psDiagWaiting;

  /// No description provided for @psDiagAllGood.
  ///
  /// In ar, this message translates to:
  /// **'الرصد شغال بالكامل'**
  String get psDiagAllGood;

  /// No description provided for @psDiagFiltering.
  ///
  /// In ar, this message translates to:
  /// **'المستمع مسكه والفلترة شغالة'**
  String get psDiagFiltering;

  /// No description provided for @psDiagUnknown.
  ///
  /// In ar, this message translates to:
  /// **'حالة غير معروفة — جرب تاني'**
  String get psDiagUnknown;

  /// No description provided for @psParseOk.
  ///
  /// In ar, this message translates to:
  /// **'نجح التحليل ✓\nالمبلغ: {amount}\nالتاجر: —\nالنوع: {kind}'**
  String psParseOk(String amount, String kind);

  /// No description provided for @psKindCompleted.
  ///
  /// In ar, this message translates to:
  /// **'عملية مكتملة'**
  String get psKindCompleted;

  /// No description provided for @psKindPending.
  ///
  /// In ar, this message translates to:
  /// **'معلّقة'**
  String get psKindPending;

  /// No description provided for @psKindInfo.
  ///
  /// In ar, this message translates to:
  /// **'معلومة'**
  String get psKindInfo;

  /// No description provided for @psKindAmbiguous.
  ///
  /// In ar, this message translates to:
  /// **'تتأكد على السيرفر'**
  String get psKindAmbiguous;

  /// No description provided for @psKindOffer.
  ///
  /// In ar, this message translates to:
  /// **'عرض لصاحبه'**
  String get psKindOffer;

  /// No description provided for @psParseFail.
  ///
  /// In ar, this message translates to:
  /// **'فشل التحليل — الرسالة العينة معملهاش parser'**
  String get psParseFail;

  /// No description provided for @psTest.
  ///
  /// In ar, this message translates to:
  /// **'اختبار'**
  String get psTest;

  /// No description provided for @psBankReadTitle.
  ///
  /// In ar, this message translates to:
  /// **'الحالة الحقيقية للصلاحيات — لو الصلاحية متسحوبة من إعدادات النظام، هتلاقيها هنا فوراً'**
  String get psBankReadTitle;

  /// No description provided for @psRowReading.
  ///
  /// In ar, this message translates to:
  /// **'اتصال خدمة القراءة'**
  String get psRowReading;

  /// No description provided for @psRowDeviceNotifs.
  ///
  /// In ar, this message translates to:
  /// **'وصول إشعارات للجهاز'**
  String get psRowDeviceNotifs;

  /// No description provided for @psLastConnected.
  ///
  /// In ar, this message translates to:
  /// **'آخر اتصال فعلي: {time}'**
  String psLastConnected(String time);

  /// No description provided for @psNotConnectedYet.
  ///
  /// In ar, this message translates to:
  /// **'الخدمة لم تتصل بعد، حتى لو كانت الصلاحية مفعلة'**
  String get psNotConnectedYet;

  /// No description provided for @psLastSeen.
  ///
  /// In ar, this message translates to:
  /// **'آخر إشعار وصل للخدمة: {time}'**
  String psLastSeen(String time);

  /// No description provided for @psNoneSeen.
  ///
  /// In ar, this message translates to:
  /// **'لم يصل أي إشعار للخدمة بعد'**
  String get psNoneSeen;

  /// No description provided for @psLastParsed.
  ///
  /// In ar, this message translates to:
  /// **'آخر عملية اتقرأت: قبل {minutes} دقيقة'**
  String psLastParsed(int minutes);

  /// No description provided for @psNoneParsed.
  ///
  /// In ar, this message translates to:
  /// **'لسه ما اتقرتش أي عملية'**
  String get psNoneParsed;

  /// No description provided for @psTestNotifButton.
  ///
  /// In ar, this message translates to:
  /// **'اختبار — اختبار زاد — عملية تجريبية'**
  String get psTestNotifButton;

  /// No description provided for @psRejectedTitle.
  ///
  /// In ar, this message translates to:
  /// **'آخر الرسائل اللي اترفضت'**
  String get psRejectedTitle;

  /// No description provided for @psRejectedBody.
  ///
  /// In ar, this message translates to:
  /// **'لو بنك أو محفظة معينة مش بتتسجل، هتلاقي السبب هنا (OTP، رسالة معلّقة، أو نص محصلش فهمه).'**
  String get psRejectedBody;

  /// No description provided for @psStatusOn.
  ///
  /// In ar, this message translates to:
  /// **'{label}: شغالة ✓'**
  String psStatusOn(String label);

  /// No description provided for @psStatusOff.
  ///
  /// In ar, this message translates to:
  /// **'{label}: مش شغالة'**
  String psStatusOff(String label);

  /// No description provided for @psVoiceTitle.
  ///
  /// In ar, this message translates to:
  /// **'النطق الصوتي للإشعارات والجرعات'**
  String get psVoiceTitle;

  /// No description provided for @psVoiceDesc.
  ///
  /// In ar, this message translates to:
  /// **'زاد تقول تذكير الدوا والمواعيد بصوتها لما التطبيق مفتوح، ولما يكون مقفول الإشعار بيبقى عليه «اسمع زاد».'**
  String get psVoiceDesc;

  /// No description provided for @psLowStockTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات نقص المخزون'**
  String get psLowStockTitle;

  /// No description provided for @psLowStockDesc.
  ///
  /// In ar, this message translates to:
  /// **'يرسل إشعاراً عند اقتراب نفاذ منتج أساسي'**
  String get psLowStockDesc;

  /// No description provided for @psOverBudgetTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات تخطي الميزانية'**
  String get psOverBudgetTitle;

  /// No description provided for @psOverBudgetDesc.
  ///
  /// In ar, this message translates to:
  /// **'تحذير مبكر عند صرف جزء كبير من الميزانية'**
  String get psOverBudgetDesc;

  /// No description provided for @psTasbihTitle.
  ///
  /// In ar, this message translates to:
  /// **'تذكير التسبيح'**
  String get psTasbihTitle;

  /// No description provided for @psTasbihDesc.
  ///
  /// In ar, this message translates to:
  /// **'تذكير لطيف الساعة 5 عصراً لو لسه ما سبّحتش النهاردة'**
  String get psTasbihDesc;

  /// No description provided for @psNapTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفيق زاد يناديني لو غبت'**
  String get psNapTitle;

  /// No description provided for @psNapDesc.
  ///
  /// In ar, this message translates to:
  /// **'إشعار واحد لو غبت يومين، وواحد كمان بعد يومين — مش أكتر من مرة في اليوم، ومش بالليل'**
  String get psNapDesc;

  /// No description provided for @psCareTitle.
  ///
  /// In ar, this message translates to:
  /// **'رفيق زاد يفكّرني بأكله ومَيّته'**
  String get psCareTitle;

  /// No description provided for @psCareDesc.
  ///
  /// In ar, this message translates to:
  /// **'إشعار واحد لما يجوع أو يعطش، بيتأجّل كل ما تأكّله أو تسقيه — ومش بالليل'**
  String get psCareDesc;

  /// No description provided for @psSleepTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد يتعلّم مواعيد نومي'**
  String get psSleepTitle;

  /// No description provided for @psSleepDesc.
  ///
  /// In ar, this message translates to:
  /// **'من أوقات قفل وفتح الشاشة بالليل، عشان مايبعتش تنبيهات وإنت نايم. ساعة النوم وساعة الصحيان بس اللي بتتحفظ — مش اللحظات نفسها. الجرعات والطوارئ زي ما هي.'**
  String get psSleepDesc;

  /// No description provided for @psSoundTitle.
  ///
  /// In ar, this message translates to:
  /// **'نغمة المنبّه'**
  String get psSoundTitle;

  /// No description provided for @psSoundDesc.
  ///
  /// In ar, this message translates to:
  /// **'نغمة مواعيد الدوا والسحور، بترن حتى لو الموبايل صامت. باقي الإشعارات صوتها من إعدادات الموبايل.'**
  String get psSoundDesc;

  /// No description provided for @psSoundDefault.
  ///
  /// In ar, this message translates to:
  /// **'الصوت الافتراضي'**
  String get psSoundDefault;

  /// No description provided for @ffLocationDisclosure.
  ///
  /// In ar, this message translates to:
  /// **'زاد هيعرف لما تدخل أو تخرج من الأماكن اللي {asker} يحددها (زي المدرسة) — حتى والتطبيق مقفول — ويقوله لو خرجت في المواعيد اللي حددها. مش هيتبعت مكانك طول الوقت ولا خط سيرك. هيفضل فيه إشعار ظاهر طول ما المشاركة شغالة، وتقدر توقفها من «عيلتي» في أي وقت. في الخطوة الجاية اختار «السماح طول الوقت».'**
  String ffLocationDisclosure(String asker);

  /// No description provided for @ffServerFail.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أوصل للسيرفر. جرّب تاني.'**
  String get ffServerFail;

  /// No description provided for @ffShareTitle.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة دخولك وخروجك'**
  String get ffShareTitle;

  /// No description provided for @ffAgreeContinue.
  ///
  /// In ar, this message translates to:
  /// **'موافق، كمّل'**
  String get ffAgreeContinue;

  /// No description provided for @ffNeedAlways.
  ///
  /// In ar, this message translates to:
  /// **'وافقت، بس محتاج «السماح طول الوقت» للموقع عشان يشتغل والتطبيق مقفول.'**
  String get ffNeedAlways;

  /// No description provided for @ffAgreedZones.
  ///
  /// In ar, this message translates to:
  /// **'وافقت — هيشتغل على الأماكن اللي هيحددها.'**
  String get ffAgreedZones;

  /// No description provided for @ffAgreedOffline.
  ///
  /// In ar, this message translates to:
  /// **'وافقت. هكمّل لما النت يرجع.'**
  String get ffAgreedOffline;

  /// No description provided for @ffRequestsTitle.
  ///
  /// In ar, this message translates to:
  /// **'طلبات متابعة'**
  String get ffRequestsTitle;

  /// No description provided for @ffRequestsNote.
  ///
  /// In ar, this message translates to:
  /// **'محدش بيشوف حاجة غير بموافقتك، وتقدر تلغي في أي وقت.'**
  String get ffRequestsNote;

  /// No description provided for @ffDeclined.
  ///
  /// In ar, this message translates to:
  /// **'تمام، مش هيشوفها.'**
  String get ffDeclined;

  /// No description provided for @ffAccepted.
  ///
  /// In ar, this message translates to:
  /// **'وافقت — يقدر يتابع {scope}.'**
  String ffAccepted(String scope);

  /// No description provided for @ffNo.
  ///
  /// In ar, this message translates to:
  /// **'لأ'**
  String get ffNo;

  /// No description provided for @ffYes.
  ///
  /// In ar, this message translates to:
  /// **'وافق'**
  String get ffYes;

  /// No description provided for @ffWhoFollows.
  ///
  /// In ar, this message translates to:
  /// **'مين بيتابعك'**
  String get ffWhoFollows;

  /// No description provided for @ffFollowCancelled.
  ///
  /// In ar, this message translates to:
  /// **'اتلغت المتابعة.'**
  String get ffFollowCancelled;

  /// No description provided for @ffRequestSent.
  ///
  /// In ar, this message translates to:
  /// **'اتبعت الطلب — هيظهرلك لما يوافق.'**
  String get ffRequestSent;

  /// No description provided for @ffRequestFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أبعت الطلب. جرّب تاني.'**
  String get ffRequestFailed;

  /// No description provided for @ffFollowing.
  ///
  /// In ar, this message translates to:
  /// **'المتابعة'**
  String get ffFollowing;

  /// No description provided for @ffFollowLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجيب المتابعة دلوقتي.'**
  String get ffFollowLoadFailed;

  /// No description provided for @ffFollowLoading.
  ///
  /// In ar, this message translates to:
  /// **'بجيب اللي متشارك…'**
  String get ffFollowLoading;

  /// No description provided for @ffStatusNone.
  ///
  /// In ar, this message translates to:
  /// **'مش متطلبة'**
  String get ffStatusNone;

  /// No description provided for @ffStatusPending.
  ///
  /// In ar, this message translates to:
  /// **'مستني موافقته'**
  String get ffStatusPending;

  /// No description provided for @ffStatusGranted.
  ///
  /// In ar, this message translates to:
  /// **'وافق'**
  String get ffStatusGranted;

  /// No description provided for @ffStatusDeclined.
  ///
  /// In ar, this message translates to:
  /// **'رفض'**
  String get ffStatusDeclined;

  /// No description provided for @ffStatusRevoked.
  ///
  /// In ar, this message translates to:
  /// **'اتلغت'**
  String get ffStatusRevoked;

  /// No description provided for @ffAskFollow.
  ///
  /// In ar, this message translates to:
  /// **'اطلب متابعة'**
  String get ffAskFollow;

  /// No description provided for @ffAskWhat.
  ///
  /// In ar, this message translates to:
  /// **'عايز تتابع إيه؟'**
  String get ffAskWhat;

  /// No description provided for @ffAskLine.
  ///
  /// In ar, this message translates to:
  /// **'هيوصله طلب ويختار هو. مفيش حاجة هتبان قبل موافقته.'**
  String get ffAskLine;

  /// No description provided for @ffAskSend.
  ///
  /// In ar, this message translates to:
  /// **'ابعت الطلب'**
  String get ffAskSend;

  /// No description provided for @ffDoseMissed.
  ///
  /// In ar, this message translates to:
  /// **'فاتت'**
  String get ffDoseMissed;

  /// No description provided for @ffDoseDue.
  ///
  /// In ar, this message translates to:
  /// **'وقتها'**
  String get ffDoseDue;

  /// No description provided for @ffNoSchedule.
  ///
  /// In ar, this message translates to:
  /// **'{name}: من غير مواعيد'**
  String ffNoSchedule(String name);

  /// No description provided for @ffMedsToday.
  ///
  /// In ar, this message translates to:
  /// **'الأدوية النهارده'**
  String get ffMedsToday;

  /// No description provided for @ffNoMeds.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أدوية متسجلة.'**
  String get ffNoMeds;

  /// No description provided for @ffSpend30.
  ///
  /// In ar, this message translates to:
  /// **'المصروف آخر ٣٠ يوم'**
  String get ffSpend30;

  /// No description provided for @ffTasksAppts.
  ///
  /// In ar, this message translates to:
  /// **'المهام والمواعيد'**
  String get ffTasksAppts;

  /// No description provided for @ffNoChoresOpen.
  ///
  /// In ar, this message translates to:
  /// **'مفيش مهام مفتوحة'**
  String get ffNoChoresOpen;

  /// No description provided for @ffChoresStillOpen.
  ///
  /// In ar, this message translates to:
  /// **'{n} مهام لسه مفتوحة'**
  String ffChoresStillOpen(int n);

  /// No description provided for @ffChoresOpen.
  ///
  /// In ar, this message translates to:
  /// **'{n} مهام مفتوحة'**
  String ffChoresOpen(int n);

  /// No description provided for @ffLoadingShort.
  ///
  /// In ar, this message translates to:
  /// **'بجيب…'**
  String get ffLoadingShort;

  /// No description provided for @ffLateDoses.
  ///
  /// In ar, this message translates to:
  /// **' — {n} فاتت'**
  String ffLateDoses(int n);

  /// No description provided for @ffNoDosesToday.
  ///
  /// In ar, this message translates to:
  /// **'مفيش جرعات النهارده'**
  String get ffNoDosesToday;

  /// No description provided for @ffDosesCount.
  ///
  /// In ar, this message translates to:
  /// **'جرعات: {taken} من {total}{late}'**
  String ffDosesCount(int taken, int total, String late);

  /// No description provided for @ffSpent30.
  ///
  /// In ar, this message translates to:
  /// **'صرف ٣٠ يوم: {amount}'**
  String ffSpent30(String amount);

  /// No description provided for @ffZoneInside.
  ///
  /// In ar, this message translates to:
  /// **'جوه {place}'**
  String ffZoneInside(String place);

  /// No description provided for @ffZoneLeft.
  ///
  /// In ar, this message translates to:
  /// **'خرج من {place}'**
  String ffZoneLeft(String place);

  /// No description provided for @ffZoneUnknown.
  ///
  /// In ar, this message translates to:
  /// **'{place}: لسه'**
  String ffZoneUnknown(String place);

  /// No description provided for @ffNothingAgreed.
  ///
  /// In ar, this message translates to:
  /// **'لسه ماوافقش على أي متابعة'**
  String get ffNothingAgreed;

  /// No description provided for @ffNotShared.
  ///
  /// In ar, this message translates to:
  /// **'مش متشارك: {list}'**
  String ffNotShared(String list);

  /// No description provided for @ffReportTitle.
  ///
  /// In ar, this message translates to:
  /// **'تقرير العيلة'**
  String get ffReportTitle;

  /// No description provided for @ffReportLine.
  ///
  /// In ar, this message translates to:
  /// **'اللي كل فرد وافق يشاركه بس — والباقي بيبان بعد موافقته.'**
  String get ffReportLine;

  /// No description provided for @ffReportNobody.
  ///
  /// In ar, this message translates to:
  /// **'لسه محدش انضم للعيلة. ابعت كود الدعوة من «عيلتي».'**
  String get ffReportNobody;

  /// No description provided for @ffFamilyMember.
  ///
  /// In ar, this message translates to:
  /// **'فرد من العيلة'**
  String get ffFamilyMember;

  /// No description provided for @ffWd0.
  ///
  /// In ar, this message translates to:
  /// **'الأحد'**
  String get ffWd0;

  /// No description provided for @ffWd1.
  ///
  /// In ar, this message translates to:
  /// **'الاتنين'**
  String get ffWd1;

  /// No description provided for @ffWd2.
  ///
  /// In ar, this message translates to:
  /// **'التلات'**
  String get ffWd2;

  /// No description provided for @ffWd3.
  ///
  /// In ar, this message translates to:
  /// **'الأربع'**
  String get ffWd3;

  /// No description provided for @ffWd4.
  ///
  /// In ar, this message translates to:
  /// **'الخميس'**
  String get ffWd4;

  /// No description provided for @ffWd5.
  ///
  /// In ar, this message translates to:
  /// **'الجمعة'**
  String get ffWd5;

  /// No description provided for @ffWd6.
  ///
  /// In ar, this message translates to:
  /// **'السبت'**
  String get ffWd6;

  /// No description provided for @ffNoEntryYet.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش دخول ولا خروج'**
  String get ffNoEntryYet;

  /// No description provided for @ffInsideSince.
  ///
  /// In ar, this message translates to:
  /// **'جوه من {day}{time}'**
  String ffInsideSince(String day, String time);

  /// No description provided for @ffLeftAt.
  ///
  /// In ar, this message translates to:
  /// **'خرج {day}{time}'**
  String ffLeftAt(String day, String time);

  /// No description provided for @ffZoneSaved.
  ///
  /// In ar, this message translates to:
  /// **'اتحفظ «{name}» — هيوصله إشعار بيه.'**
  String ffZoneSaved(String name);

  /// No description provided for @ffZoneSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أحفظ النطاق. جرّب تاني.'**
  String get ffZoneSaveFailed;

  /// No description provided for @ffZoneRemoved.
  ///
  /// In ar, this message translates to:
  /// **'اتشال «{name}».'**
  String ffZoneRemoved(String name);

  /// No description provided for @ffZoneRemoveFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أشيله. جرّب تاني.'**
  String get ffZoneRemoveFailed;

  /// No description provided for @ffPlaces.
  ///
  /// In ar, this message translates to:
  /// **'الأماكن'**
  String get ffPlaces;

  /// No description provided for @ffNoZones.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش نطاقات. وانت في المدرسة نفسها، دوس «ضيف نطاق».'**
  String get ffNoZones;

  /// No description provided for @ffRemoveZone.
  ///
  /// In ar, this message translates to:
  /// **'شيل النطاق'**
  String get ffRemoveZone;

  /// No description provided for @ffAddZone.
  ///
  /// In ar, this message translates to:
  /// **'ضيف نطاق'**
  String get ffAddZone;

  /// No description provided for @ffKindSchool.
  ///
  /// In ar, this message translates to:
  /// **'مدرسة'**
  String get ffKindSchool;

  /// No description provided for @ffKindClub.
  ///
  /// In ar, this message translates to:
  /// **'نادي'**
  String get ffKindClub;

  /// No description provided for @ffKindOther.
  ///
  /// In ar, this message translates to:
  /// **'مكان تاني'**
  String get ffKindOther;

  /// No description provided for @ffNoLocation.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أعرف مكانك. شغّل الموقع وجرّب تاني.'**
  String get ffNoLocation;

  /// No description provided for @ffNewZone.
  ///
  /// In ar, this message translates to:
  /// **'نطاق جديد'**
  String get ffNewZone;

  /// No description provided for @ffNewZoneLine.
  ///
  /// In ar, this message translates to:
  /// **'هيوصلك تنبيه لو خرج منه في الأيام والساعات دي. برّاها بيتسجل من غير تنبيه.'**
  String get ffNewZoneLine;

  /// No description provided for @ffZoneName.
  ///
  /// In ar, this message translates to:
  /// **'اسمه'**
  String get ffZoneName;

  /// No description provided for @ffZoneNameHint.
  ///
  /// In ar, this message translates to:
  /// **'مدرسة النيل'**
  String get ffZoneNameHint;

  /// No description provided for @ffUseHere.
  ///
  /// In ar, this message translates to:
  /// **'استخدم المكان اللي أنا فيه دلوقتي'**
  String get ffUseHere;

  /// No description provided for @ffPlaceSet.
  ///
  /// In ar, this message translates to:
  /// **'اتحدد المكان ✓ — دوس تاني لو اتحركت'**
  String get ffPlaceSet;

  /// No description provided for @ffMustBeThere.
  ///
  /// In ar, this message translates to:
  /// **'لازم تكون في المكان نفسه وانت بتحدده.'**
  String get ffMustBeThere;

  /// No description provided for @ffRadius.
  ///
  /// In ar, this message translates to:
  /// **'قد إيه حواليه'**
  String get ffRadius;

  /// No description provided for @ffMeters.
  ///
  /// In ar, this message translates to:
  /// **'{r} م'**
  String ffMeters(int r);

  /// No description provided for @ffAlertDays.
  ///
  /// In ar, this message translates to:
  /// **'أيام التنبيه'**
  String get ffAlertDays;

  /// No description provided for @ffAlertHours.
  ///
  /// In ar, this message translates to:
  /// **'ساعات التنبيه'**
  String get ffAlertHours;

  /// No description provided for @ffFrom.
  ///
  /// In ar, this message translates to:
  /// **'من {time}'**
  String ffFrom(String time);

  /// No description provided for @ffTo.
  ///
  /// In ar, this message translates to:
  /// **'لحد {time}'**
  String ffTo(String time);

  /// No description provided for @ffHoursOrder.
  ///
  /// In ar, this message translates to:
  /// **'ساعة البداية لازم تبقى قبل النهاية.'**
  String get ffHoursOrder;

  /// No description provided for @ffSaveZone.
  ///
  /// In ar, this message translates to:
  /// **'احفظ النطاق'**
  String get ffSaveZone;

  /// No description provided for @ffChatDisclosure.
  ///
  /// In ar, this message translates to:
  /// **'زاد هيقرا رسايلك انت بس في شات العيلة — مش رسايل حد تاني ماوافقش — عشان يفهم طلبات البيت زي «محتاجين عيش» ويرد لو حد من العيلة سأله عن اللي اتقال. الرسايل بتتبعت لموديل ذكاء اصطناعي (Google Gemini) عشان تتفهم. العيلة كلها هتشوف إنك موافق، وتقدر توقف في أي وقت من هنا.'**
  String get ffChatDisclosure;

  /// No description provided for @ffChatReadTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد يقرا رسايلك؟'**
  String get ffChatReadTitle;

  /// No description provided for @ffChatOn.
  ///
  /// In ar, this message translates to:
  /// **'تمام — زاد هيقرا رسايلك.'**
  String get ffChatOn;

  /// No description provided for @ffChatOff.
  ///
  /// In ar, this message translates to:
  /// **'وقفت — زاد مش هيقرا رسايلك.'**
  String get ffChatOff;

  /// No description provided for @ffChatNobody.
  ///
  /// In ar, this message translates to:
  /// **'زاد مش بيقرا رسايل الشات'**
  String get ffChatNobody;

  /// No description provided for @ffChatReaders.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيقرا رسايل: {names}'**
  String ffChatReaders(String names);

  /// No description provided for @ffChatStop.
  ///
  /// In ar, this message translates to:
  /// **'وقّف لرسايلي'**
  String get ffChatStop;

  /// No description provided for @ffChatStart.
  ///
  /// In ar, this message translates to:
  /// **'خلّيه يقرا رسايلي'**
  String get ffChatStart;

  /// No description provided for @ffScopeSpending.
  ///
  /// In ar, this message translates to:
  /// **'المصروف'**
  String get ffScopeSpending;

  /// No description provided for @ffScopeTasks.
  ///
  /// In ar, this message translates to:
  /// **'المهام والمواعيد'**
  String get ffScopeTasks;

  /// No description provided for @ffScopeLocation.
  ///
  /// In ar, this message translates to:
  /// **'الأماكن (المدرسة…)'**
  String get ffScopeLocation;

  /// No description provided for @ffSep.
  ///
  /// In ar, this message translates to:
  /// **'، '**
  String get ffSep;

  /// No description provided for @camTitle.
  ///
  /// In ar, this message translates to:
  /// **'الماسح الذكي'**
  String get camTitle;

  /// No description provided for @camScanMedicine.
  ///
  /// In ar, this message translates to:
  /// **'مسح علبة دواء'**
  String get camScanMedicine;

  /// No description provided for @camScanInventory.
  ///
  /// In ar, this message translates to:
  /// **'مسح المخزون'**
  String get camScanInventory;

  /// No description provided for @camScanReceipt.
  ///
  /// In ar, this message translates to:
  /// **'مسح الفاتورة'**
  String get camScanReceipt;

  /// No description provided for @camManualAdd.
  ///
  /// In ar, this message translates to:
  /// **'إضافة منتجات يدوياً'**
  String get camManualAdd;

  /// No description provided for @camOk.
  ///
  /// In ar, this message translates to:
  /// **'حسناً'**
  String get camOk;

  /// No description provided for @camStatusInitial.
  ///
  /// In ar, this message translates to:
  /// **'التقط صورة للثلاجة أو أكياس البقالة أو الفاتورة وسيستخرجها الذكاء الاصطناعي!'**
  String get camStatusInitial;

  /// No description provided for @camAnalyzingImage.
  ///
  /// In ar, this message translates to:
  /// **'جاري تحليل الصورة بالذكاء الاصطناعي...'**
  String get camAnalyzingImage;

  /// No description provided for @camPermBlocked.
  ///
  /// In ar, this message translates to:
  /// **'صلاحية الكاميرا ممنوعة نهائياً — افتح الإعدادات وفعّلها عشان تقدر تصوّر'**
  String get camPermBlocked;

  /// No description provided for @camPermNeeded.
  ///
  /// In ar, this message translates to:
  /// **'نحتاج صلاحية الكاميرا للمسح. يمكنك الإضافة يدوياً'**
  String get camPermNeeded;

  /// No description provided for @camOpenFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر فتح الكاميرا. ثبّت تطبيق كاميرا أو استخدم الإدخال اليدوي'**
  String get camOpenFailed;

  /// No description provided for @camAnalyzeError.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ أثناء التحليل. جرب مرة أخرى'**
  String get camAnalyzeError;

  /// No description provided for @camRecognized.
  ///
  /// In ar, this message translates to:
  /// **'تم التعرف على: {name}'**
  String camRecognized(String name);

  /// No description provided for @camMedUnclear.
  ///
  /// In ar, this message translates to:
  /// **'تعذر قراءة العلبة بدقة، يرجى المحاولة بزاوية أوضح'**
  String get camMedUnclear;

  /// No description provided for @camItemsExtracted.
  ///
  /// In ar, this message translates to:
  /// **'تم استخراج {n} منتج! راجعها وأكّد'**
  String camItemsExtracted(int n);

  /// No description provided for @camNoItems.
  ///
  /// In ar, this message translates to:
  /// **'لم يتعرف AI على منتجات واضحة. جرب تصوير أقرب أو بإضاءة أفضل، أو أضفها يدوياً'**
  String get camNoItems;

  /// No description provided for @camReceiptExtracted.
  ///
  /// In ar, this message translates to:
  /// **'تم استخراج فاتورة {store}! راجعها وأكّد'**
  String camReceiptExtracted(String store);

  /// No description provided for @camReceiptUnreadable.
  ///
  /// In ar, this message translates to:
  /// **'لم نتمكن من قراءة الفاتورة، يرجى المحاولة بصورة أوضح'**
  String get camReceiptUnreadable;

  /// No description provided for @camAddCancelled.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء الإضافة'**
  String get camAddCancelled;

  /// No description provided for @camInjecting.
  ///
  /// In ar, this message translates to:
  /// **'جاري حقن {n} منتجات في المخزون...'**
  String camInjecting(int n);

  /// No description provided for @camInjected.
  ///
  /// In ar, this message translates to:
  /// **'تم الحقن: {summary}'**
  String camInjected(String summary);

  /// No description provided for @camReceiptErrTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعذّرت قراءة الفاتورة'**
  String get camReceiptErrTitle;

  /// No description provided for @camReceiptCancelled.
  ///
  /// In ar, this message translates to:
  /// **'تم إلغاء الفاتورة'**
  String get camReceiptCancelled;

  /// No description provided for @camSavedPharmacy.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل فاتورة {store} ({total}) في الصيدلية!'**
  String camSavedPharmacy(String store, String total);

  /// No description provided for @camSavedHousehold.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل فاتورة {store} ({total}) وتحديث المخزون!'**
  String camSavedHousehold(String store, String total);

  /// No description provided for @camReceiptSummary.
  ///
  /// In ar, this message translates to:
  /// **'فاتورة {store}: {summary}'**
  String camReceiptSummary(String store, String summary);

  /// No description provided for @camSavedWithTotal.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل فاتورة {store} بقيمة {total} والمنتجات في المخزون!'**
  String camSavedWithTotal(String store, String total);

  /// No description provided for @camReceiptSummaryTotal.
  ///
  /// In ar, this message translates to:
  /// **'فاتورة {store} ({total}): {summary}'**
  String camReceiptSummaryTotal(String store, String total, String summary);

  /// No description provided for @camManualAdded.
  ///
  /// In ar, this message translates to:
  /// **'تمت إضافة {n} منتجات يدوياً!'**
  String camManualAdded(int n);

  /// No description provided for @camCapturedImage.
  ///
  /// In ar, this message translates to:
  /// **'الصورة الملتقطة'**
  String get camCapturedImage;

  /// No description provided for @camPromptCapture.
  ///
  /// In ar, this message translates to:
  /// **'التقط صورة للمخزون أو الفاتورة'**
  String get camPromptCapture;

  /// No description provided for @camPromptAi.
  ///
  /// In ar, this message translates to:
  /// **'سيقوم AI باستخراج المنتجات تلقائياً'**
  String get camPromptAi;

  /// No description provided for @camOpenSettings.
  ///
  /// In ar, this message translates to:
  /// **'افتح إعدادات التطبيق'**
  String get camOpenSettings;

  /// No description provided for @camConfirmInventory.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد المخزون المستخرج'**
  String get camConfirmInventory;

  /// No description provided for @camExtractedList.
  ///
  /// In ar, this message translates to:
  /// **'تم استخراج المنتجات التالية. يمكنك مراجعتها قبل الحفظ:'**
  String get camExtractedList;

  /// No description provided for @camInject.
  ///
  /// In ar, this message translates to:
  /// **'حقن في المخزون'**
  String get camInject;

  /// No description provided for @camSaveToPharmacy.
  ///
  /// In ar, this message translates to:
  /// **'حفظ في الصيدلية'**
  String get camSaveToPharmacy;

  /// No description provided for @camExpiry.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الانتهاء: {date}'**
  String camExpiry(String date);

  /// No description provided for @camConfirmReceipt.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد الفاتورة المستخرجة'**
  String get camConfirmReceipt;

  /// No description provided for @camReviewItems.
  ///
  /// In ar, this message translates to:
  /// **'راجع المنتجات قبل التسجيل في المصروفات والمخزون:'**
  String get camReviewItems;

  /// No description provided for @camReceiptTypeHint.
  ///
  /// In ar, this message translates to:
  /// **'نوع الفاتورة (زاد صنّفها تلقائياً، وتقدر تغيّرها):'**
  String get camReceiptTypeHint;

  /// No description provided for @camTypeGrocery.
  ///
  /// In ar, this message translates to:
  /// **'سوبرماركت'**
  String get camTypeGrocery;

  /// No description provided for @camTypeGeneral.
  ///
  /// In ar, this message translates to:
  /// **'مصاريف عامة'**
  String get camTypeGeneral;

  /// No description provided for @camLess.
  ///
  /// In ar, this message translates to:
  /// **'إنقاص الكمية'**
  String get camLess;

  /// No description provided for @camMore.
  ///
  /// In ar, this message translates to:
  /// **'زيادة الكمية'**
  String get camMore;

  /// No description provided for @camRegisterReceipt.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل الفاتورة'**
  String get camRegisterReceipt;

  /// No description provided for @camAddAnother.
  ///
  /// In ar, this message translates to:
  /// **'إضافة منتج آخر'**
  String get camAddAnother;

  /// No description provided for @camSaveCount.
  ///
  /// In ar, this message translates to:
  /// **'حفظ ({n})'**
  String camSaveCount(int n);

  /// No description provided for @camUnitPiece.
  ///
  /// In ar, this message translates to:
  /// **'قطعة'**
  String get camUnitPiece;

  /// No description provided for @camUnitCarton.
  ///
  /// In ar, this message translates to:
  /// **'كرتون'**
  String get camUnitCarton;

  /// No description provided for @camUnitBottle.
  ///
  /// In ar, this message translates to:
  /// **'زجاجة'**
  String get camUnitBottle;

  /// No description provided for @camCatVeg.
  ///
  /// In ar, this message translates to:
  /// **'خضار'**
  String get camCatVeg;

  /// No description provided for @camCatFruit.
  ///
  /// In ar, this message translates to:
  /// **'فواكه'**
  String get camCatFruit;

  /// No description provided for @camCatDairy.
  ///
  /// In ar, this message translates to:
  /// **'ألبان'**
  String get camCatDairy;

  /// No description provided for @camCatMeat.
  ///
  /// In ar, this message translates to:
  /// **'لحوم'**
  String get camCatMeat;

  /// No description provided for @camCatGrocery.
  ///
  /// In ar, this message translates to:
  /// **'بقالة'**
  String get camCatGrocery;

  /// No description provided for @camCatDrinks.
  ///
  /// In ar, this message translates to:
  /// **'مشروبات'**
  String get camCatDrinks;

  /// No description provided for @camCatCleaning.
  ///
  /// In ar, this message translates to:
  /// **'منظفات'**
  String get camCatCleaning;

  /// No description provided for @camCatCanned.
  ///
  /// In ar, this message translates to:
  /// **'معلبات'**
  String get camCatCanned;

  /// No description provided for @camCatGeneral.
  ///
  /// In ar, this message translates to:
  /// **'عام'**
  String get camCatGeneral;

  /// No description provided for @settingsTimeZoneTitle.
  ///
  /// In ar, this message translates to:
  /// **'المنطقة الزمنية'**
  String get settingsTimeZoneTitle;

  /// No description provided for @settingsTimeZoneDefault.
  ///
  /// In ar, this message translates to:
  /// **'حسب بلد الحساب'**
  String get settingsTimeZoneDefault;

  /// No description provided for @settingsTimeZoneDefaultOption.
  ///
  /// In ar, this message translates to:
  /// **'حسب بلد الحساب (الافتراضي)'**
  String get settingsTimeZoneDefaultOption;

  /// Hint under the zone picker: the phone's own zone name
  ///
  /// In ar, this message translates to:
  /// **'توقيت جهازك الآن: {device}'**
  String settingsTimeZoneDeviceNow(String device);

  /// No description provided for @emergencyCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'كارت الطوارئ'**
  String get emergencyCardTitle;

  /// No description provided for @emergencyBiometricReason.
  ///
  /// In ar, this message translates to:
  /// **'افتح كارت الطوارئ'**
  String get emergencyBiometricReason;

  /// No description provided for @emergencyBiometricTitle.
  ///
  /// In ar, this message translates to:
  /// **'اقفل الكارت بالبصمة أو الوش'**
  String get emergencyBiometricTitle;

  /// No description provided for @emergencyBiometricNote.
  ///
  /// In ar, this message translates to:
  /// **'اختياري، ليك إنت بس على الموبايل ده. الكارت لسه بيفتح من غير نت.'**
  String get emergencyBiometricNote;

  /// No description provided for @emergencyBiometricUnlock.
  ///
  /// In ar, this message translates to:
  /// **'افتح الكارت'**
  String get emergencyBiometricUnlock;

  /// No description provided for @emergencyCardOpen.
  ///
  /// In ar, this message translates to:
  /// **'افتح كارت الطوارئ'**
  String get emergencyCardOpen;

  /// No description provided for @emergencyCardAmbulance.
  ///
  /// In ar, this message translates to:
  /// **'اتصل بالإسعاف {number}'**
  String emergencyCardAmbulance(String number);

  /// No description provided for @emergencyCardAmbulanceNone.
  ///
  /// In ar, this message translates to:
  /// **'اتصل بالإسعاف في بلدك'**
  String get emergencyCardAmbulanceNone;

  /// No description provided for @emergencyCardConditions.
  ///
  /// In ar, this message translates to:
  /// **'حساسية وأمراض مزمنة'**
  String get emergencyCardConditions;

  /// No description provided for @emergencyCardMedicines.
  ///
  /// In ar, this message translates to:
  /// **'الأدوية'**
  String get emergencyCardMedicines;

  /// No description provided for @emergencyCardNothing.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش حاجة متسجلة هنا'**
  String get emergencyCardNothing;

  /// No description provided for @emergencyCardMe.
  ///
  /// In ar, this message translates to:
  /// **'أنا'**
  String get emergencyCardMe;

  /// No description provided for @emergencyCardOffline.
  ///
  /// In ar, this message translates to:
  /// **'من غير نت. دي آخر نسخة محفوظة، آخر تحديث {when}'**
  String emergencyCardOffline(String when);

  /// No description provided for @emergencyCardUnavailable.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجيب الكارت ومفيش نسخة محفوظة. اتصل بالإسعاف.'**
  String get emergencyCardUnavailable;

  /// No description provided for @emergencyCardPhoneEmergency.
  ///
  /// In ar, this message translates to:
  /// **'اتصل برقم الطوارئ'**
  String get emergencyCardPhoneEmergency;

  /// No description provided for @emergencyCardPhoneDoctor.
  ///
  /// In ar, this message translates to:
  /// **'اتصل بالدكتور'**
  String get emergencyCardPhoneDoctor;

  /// No description provided for @emergencyCardCondDiabetes.
  ///
  /// In ar, this message translates to:
  /// **'سكر'**
  String get emergencyCardCondDiabetes;

  /// No description provided for @emergencyCardCondHypertension.
  ///
  /// In ar, this message translates to:
  /// **'ضغط'**
  String get emergencyCardCondHypertension;

  /// No description provided for @emergencyCardCondAllergy.
  ///
  /// In ar, this message translates to:
  /// **'حساسية'**
  String get emergencyCardCondAllergy;

  /// No description provided for @emergencyCardCondPregnancy.
  ///
  /// In ar, this message translates to:
  /// **'حمل'**
  String get emergencyCardCondPregnancy;

  /// Admin card: two people in the household that may be the same person.
  ///
  /// In ar, this message translates to:
  /// **'نفس الشخص؟ «{a}» و«{b}»'**
  String familyPersonMergeTitle(String a, String b);

  /// No description provided for @familyPersonMergeYes.
  ///
  /// In ar, this message translates to:
  /// **'دمج'**
  String get familyPersonMergeYes;

  /// No description provided for @familyPersonMergeNo.
  ///
  /// In ar, this message translates to:
  /// **'مش نفس الشخص'**
  String get familyPersonMergeNo;

  /// No description provided for @ffAskLocation.
  ///
  /// In ar, this message translates to:
  /// **'{name} عايز يعرف لما تدخل أو تخرج من أماكن هو يحددها (زي المدرسة)'**
  String ffAskLocation(String name);

  /// No description provided for @ffAskScope.
  ///
  /// In ar, this message translates to:
  /// **'{name} عايز يتابع {scope}'**
  String ffAskScope(String name, String scope);

  /// No description provided for @marketName.
  ///
  /// In ar, this message translates to:
  /// **'{country, select, SA{السعودية} EG{مصر} AE{الإمارات} KW{الكويت} QA{قطر} BH{البحرين} OM{عُمان} JO{الأردن} LB{لبنان} IQ{العراق} SY{سوريا} YE{اليمن} PS{فلسطين} LY{ليبيا} SD{السودان} MA{المغرب} TN{تونس} DZ{الجزائر} TR{تركيا} other{}}'**
  String marketName(String country);

  /// No description provided for @ftbChoresTitle.
  ///
  /// In ar, this message translates to:
  /// **'المهام العائلية'**
  String get ftbChoresTitle;

  /// No description provided for @ftbChoresDone.
  ///
  /// In ar, this message translates to:
  /// **'{done}/{total} منجزة'**
  String ftbChoresDone(int done, int total);

  /// No description provided for @ftbFilterPending.
  ///
  /// In ar, this message translates to:
  /// **'قادمة'**
  String get ftbFilterPending;

  /// No description provided for @ftbFilterDone.
  ///
  /// In ar, this message translates to:
  /// **'منجزة'**
  String get ftbFilterDone;

  /// No description provided for @ftbNoChores.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد مهام'**
  String get ftbNoChores;

  /// No description provided for @ftbNoChoresBody.
  ///
  /// In ar, this message translates to:
  /// **'ضيف مهمة عشان أفراد العائلة يشاركوا فيها'**
  String get ftbNoChoresBody;

  /// No description provided for @ftbMembersHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط على أي عضو لتفاصيل إنجازاته'**
  String get ftbMembersHint;

  /// No description provided for @ftbDeleteFamilyButton.
  ///
  /// In ar, this message translates to:
  /// **'حذف العائلة وإعادة الإنشاء'**
  String get ftbDeleteFamilyButton;

  /// No description provided for @ftbLeaveFamilyButton.
  ///
  /// In ar, this message translates to:
  /// **'مغادرة العائلة'**
  String get ftbLeaveFamilyButton;

  /// No description provided for @ftbDeleteFamilyTitle.
  ///
  /// In ar, this message translates to:
  /// **'حذف العائلة نهائياً'**
  String get ftbDeleteFamilyTitle;

  /// No description provided for @ftbLeaveFamilyTitle.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد المغادرة'**
  String get ftbLeaveFamilyTitle;

  /// No description provided for @ftbDeleteFamilyBody.
  ///
  /// In ar, this message translates to:
  /// **'إنت آخر فرد في العائلة دي. حذفها هيمسح الشات والمهام وكل البيانات نهائياً ومينفعش ترجعها، وتقدر تنشئ عائلة جديدة بعد كده.'**
  String get ftbDeleteFamilyBody;

  /// No description provided for @ftbLeaveFamilyBody.
  ///
  /// In ar, this message translates to:
  /// **'هتفقد الوصول لشات العائلة والمهام والأرصدة المشتركة. متأكد إنك عايز تغادر العائلة؟'**
  String get ftbLeaveFamilyBody;

  /// No description provided for @ftbDeleteConfirm.
  ///
  /// In ar, this message translates to:
  /// **'حذف نهائي'**
  String get ftbDeleteConfirm;

  /// No description provided for @ftbLeaveConfirm.
  ///
  /// In ar, this message translates to:
  /// **'مغادرة'**
  String get ftbLeaveConfirm;

  /// No description provided for @termsAppBar.
  ///
  /// In ar, this message translates to:
  /// **'الشروط والأحكام'**
  String get termsAppBar;

  /// No description provided for @termsTitle.
  ///
  /// In ar, this message translates to:
  /// **'شروط الاستخدام واتفاقية المستخدم'**
  String get termsTitle;

  /// No description provided for @termsUpdated.
  ///
  /// In ar, this message translates to:
  /// **'آخر تحديث: يوليو 2026\n\nمن فضلك اقرأ شروط الاستخدام دي بعناية قبل ما تستخدم تطبيق زاد.'**
  String get termsUpdated;

  /// No description provided for @termsS1Title.
  ///
  /// In ar, this message translates to:
  /// **'١. الموافقة على الشروط'**
  String get termsS1Title;

  /// No description provided for @termsS1Body.
  ///
  /// In ar, this message translates to:
  /// **'بإنشائك حساب أو استخدامك لتطبيق زاد، فإنك توافق على هذه الشروط. لو مش موافق، من فضلك متستخدمش التطبيق.'**
  String get termsS1Body;

  /// No description provided for @termsS2Title.
  ///
  /// In ar, this message translates to:
  /// **'٢. طبيعة الخدمة — إحنا أداة، مش جهة مسؤولة'**
  String get termsS2Title;

  /// No description provided for @termsS2Body.
  ///
  /// In ar, this message translates to:
  /// **'زاد هو أداة تنظيمية ومساعدة شخصية فقط. إحنا بنوفر برنامج بيساعدك تتابع وتنظم وتعرض بياناتك المالية والمنزلية الخاصة بيك. إحنا مش بندير فلوسك، ولا بناخد قرارات نيابةً عنك، ولا بنحتفظ بأموالك، ولا بنعالج مدفوعات، ولا بنعمل كمؤسسة مالية أو مستشار مالي أو أمين استئماني من أي نوع.\n\nكل ميزة في التطبيق — بما فيها إدارة الميزانية، تتبع المصاريف، مسح الفواتير، متابعة المخزون، تتبع الاشتراكات، اكتشاف المعاملات عن طريق الإشعارات، وأي رؤية \"ذكية\" أو \"مبنية على الذكاء الاصطناعي\" — موجودة فقط عشان تساعدك تنظم معلومات إنت أصلاً عندك أو بتنتجها. إحنا مش بنتحقق من دقة المعلومات دي ولا بنضمنها ولا بنتحمل مسؤوليتها، ولا مسؤولية أي إجراء تتخذه بناءً عليها.\n\nإنت، وإنت بس، المسؤول عن:\n- كل قرار مالي بتاخده؛\n- التأكد من دقة أي بيانات معروضة أو محسوبة أو مكتشَفة أو مقترحة من التطبيق؛\n- نتائج اعتمادك على أي ميزة آلية، بما فيها الرؤى أو التوقعات المولّدة بالذكاء الاصطناعي أو الاكتشاف عن طريق الإشعارات؛\n- كل النتائج المتعلقة بميزانيتك أو إنفاقك أو مدخراتك أو إدارة منزلك، سواء كانت معلومات التطبيق دقيقة أو لأ.\n\nإحنا مش بنتحمل أي مسؤولية أو التزام من أي نوع عن نتائج استخدامك للتطبيق. استخدامك لزاد مش بينشئ أي علاقة استشارية أو التزام أمانة أو ضمان لأي نتيجة بينك وبيننا. التطبيق متاح كأداة تنظيمية وتسهيلية بحتة — مسؤولية إزاي بتستخدم المعلومات اللي بيعرضها بالكامل عليك.'**
  String get termsS2Body;

  /// No description provided for @termsS3Title.
  ///
  /// In ar, this message translates to:
  /// **'٣. الخصوصية والبيانات'**
  String get termsS3Title;

  /// No description provided for @termsS3Body.
  ///
  /// In ar, this message translates to:
  /// **'بنحترم خصوصيتك. بياناتك مخزنة بشكل آمن. إحنا مش بنبيع بياناتك المالية الشخصية لأي طرف تالت.'**
  String get termsS3Body;

  /// No description provided for @termsS4Title.
  ///
  /// In ar, this message translates to:
  /// **'٤. ميزات الذكاء الاصطناعي من أطراف خارجية — مساعدة فقط، مش مرجعية'**
  String get termsS4Title;

  /// No description provided for @termsS4Body.
  ///
  /// In ar, this message translates to:
  /// **'بعض الميزات (مسح الفواتير، توقعات الإنفاق، اكتشاف الاشتراكات، الرؤى السلوكية، اقتراحات الوجبات، الإدخال الصوتي) بتستخدم خدمات ذكاء اصطناعي من أطراف خارجية لمعالجة البيانات وتوليد الاقتراحات. المخرجات دي متاحة كتسهيل فقط، وميتعاملش معاها أبدًا كأنها دقيقة أو كاملة أو موثّقة أو مرجعية. المحتوى المولّد بالذكاء الاصطناعي ممكن يكون غلط أو قديم أو مش مناسب لحالتك.\n\nإحنا مش مالكين ولا متحكمين في نماذج الذكاء الاصطناعي المستخدمة. إحنا مش مسؤولين عن أي حاجة الذكاء الاصطناعي يولدها أو يقترحها أو يتوقعها أو يفشل يكتشفها. لازم تتأكد بنفسك من أي رقم أو تصنيف أو توصية قبل ما تتصرف بناءً عليها. اعتمادك على أي مخرج من الذكاء الاصطناعي كتوجيه مالي بيكون بالكامل على مسؤوليتك الخاصة.'**
  String get termsS4Body;

  /// No description provided for @termsS5Title.
  ///
  /// In ar, this message translates to:
  /// **'٥. مشاركة العائلة'**
  String get termsS5Title;

  /// No description provided for @termsS5Body.
  ///
  /// In ar, this message translates to:
  /// **'لو دعيت أفراد من عائلتك، إنت المسؤول عن وصولهم لبيانات منزلك.'**
  String get termsS5Body;

  /// No description provided for @termsS6Title.
  ///
  /// In ar, this message translates to:
  /// **'٦. السلوك الممنوع'**
  String get termsS6Title;

  /// No description provided for @termsS6Body.
  ///
  /// In ar, this message translates to:
  /// **'ممنوع تعمل هندسة عكسية أو اختراق أو تستخدم زاد في أي نشاط غير قانوني.'**
  String get termsS6Body;

  /// No description provided for @termsS7Title.
  ///
  /// In ar, this message translates to:
  /// **'٧. إحنا بنوفر الأداة — وإنت المسؤول عن النتيجة'**
  String get termsS7Title;

  /// No description provided for @termsS7Body.
  ///
  /// In ar, this message translates to:
  /// **'إحنا مش بنضمن ولا بنتحمل مسؤولية دقة أي رصيد أو فئة مصروف أو حالة اشتراك أو مستوى مخزون أو تنبيه نقص أو توقع ميزانية معروض في التطبيق. وإحنا مش بنضمن إن الاكتشاف التلقائي للمعاملات هيلتقط كل معاملة، ولا إنه هيكون صح دايمًا لما يلتقطها.\n\nباستخدامك لزاد، إنت مقر بإن:\n- إحنا أداة تنظيم معلومات سلبية، مش طرف فاعل في قراراتك المالية؛\n- أي خسارة مالية أو دفعة فاتت أو إسراف في الإنفاق أو تلف مخزون أو خلاف عائلي أو أي نتيجة سلبية تانية ناتجة عن استخدامك أو اعتمادك على التطبيق هي مسؤوليتك وحدك؛\n- إحنا مش هنتحمل أي مسؤولية، مالية أو غيرها، عن النتايج دي، لأقصى حد يسمح بيه القانون.'**
  String get termsS7Body;

  /// No description provided for @rscUnreadableTitle.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أقرا الفاتورة'**
  String get rscUnreadableTitle;

  /// No description provided for @rscUnreadableBody.
  ///
  /// In ar, this message translates to:
  /// **'جرب صورة أوضح — الورقة مفرودة، الإضاءة كويسة، والمبلغ الأخير ظاهر في الصورة.'**
  String get rscUnreadableBody;

  /// No description provided for @rscOfflineTitle.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أوصل للسيرفر'**
  String get rscOfflineTitle;

  /// No description provided for @rscOfflineBody.
  ///
  /// In ar, this message translates to:
  /// **'الصورة لسه معاك. جرب تاني لما النت يرجع.'**
  String get rscOfflineBody;

  /// No description provided for @rscPickTitle.
  ///
  /// In ar, this message translates to:
  /// **'صوّر الفاتورة'**
  String get rscPickTitle;

  /// No description provided for @rscPickBody.
  ///
  /// In ar, this message translates to:
  /// **'هقرا المحل والمبلغ والأصناف، وأوريهملك تتأكد منهم قبل ما أسجّل أي حاجة.'**
  String get rscPickBody;

  /// No description provided for @rscOpenCamera.
  ///
  /// In ar, this message translates to:
  /// **'افتح الكاميرا'**
  String get rscOpenCamera;

  /// No description provided for @rscPickFromGallery.
  ///
  /// In ar, this message translates to:
  /// **'اختار من الصور'**
  String get rscPickFromGallery;

  /// No description provided for @rscPickHint.
  ///
  /// In ar, this message translates to:
  /// **'تقدر كمان تختار صورة إشعار رصيد أو راتب، وهعرض عليك تخليه ميزانيتك.'**
  String get rscPickHint;

  /// No description provided for @rscScanAgain.
  ///
  /// In ar, this message translates to:
  /// **'صوّر تاني'**
  String get rscScanAgain;

  /// No description provided for @rscConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'اتأكد من الفاتورة'**
  String get rscConfirmTitle;

  /// No description provided for @rscNotPurchaseTitle.
  ///
  /// In ar, this message translates to:
  /// **'دي مش فاتورة شراء'**
  String get rscNotPurchaseTitle;

  /// No description provided for @rscConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'راجع المبلغ والفئة قبل ما تحفظ. لسه ماتسجّلش حاجة.'**
  String get rscConfirmBody;

  /// No description provided for @rscNotPurchaseBody.
  ///
  /// In ar, this message translates to:
  /// **'دي شكلها صورة رصيد أو راتب، مش حاجة اتصرفت. أقدر أخلي الرقم ده ميزانيتك بدل ما أسجّله مصروف.'**
  String get rscNotPurchaseBody;

  /// No description provided for @rscDate.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الفاتورة {date} — هتتسجل على يومها وشهرها.'**
  String rscDate(String date);

  /// No description provided for @rscTotalLabel.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ'**
  String get rscTotalLabel;

  /// No description provided for @rscBalanceLabel.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد'**
  String get rscBalanceLabel;

  /// No description provided for @rscCategory.
  ///
  /// In ar, this message translates to:
  /// **'الفئة'**
  String get rscCategory;

  /// No description provided for @rscPaidHow.
  ///
  /// In ar, this message translates to:
  /// **'اتدفعت إزاي؟ (الفاتورة مش مكتوب عليها)'**
  String get rscPaidHow;

  /// No description provided for @rscPaid.
  ///
  /// In ar, this message translates to:
  /// **'اتدفعت'**
  String get rscPaid;

  /// No description provided for @rscDeductTitle.
  ///
  /// In ar, this message translates to:
  /// **'اخصم المبلغ من رصيدي'**
  String get rscDeductTitle;

  /// No description provided for @rscDeductHint.
  ///
  /// In ar, this message translates to:
  /// **'اقفلها لو دفعت كاش وخصمته قبل كده، والأصناف تدخل المخزن بس.'**
  String get rscDeductHint;

  /// No description provided for @rscAddPantry.
  ///
  /// In ar, this message translates to:
  /// **'ضيف الأصناف للمخزن ({n})'**
  String rscAddPantry(int n);

  /// No description provided for @rscPantryHint.
  ///
  /// In ar, this message translates to:
  /// **'اللي موجود هتزيد كميته، واللي في قايمة المشتريات هيتشال منها.'**
  String get rscPantryHint;

  /// No description provided for @rscAddPharmacy.
  ///
  /// In ar, this message translates to:
  /// **'ضيف الأدوية للصيدلية ({n})'**
  String rscAddPharmacy(int n);

  /// No description provided for @rscPharmacyHint.
  ///
  /// In ar, this message translates to:
  /// **'اللي عندك هيزيد رصيده بالحباية مش بالعلبة، والجديد هيتسجل. دوس على العدد لو عايز تعدّله.'**
  String get rscPharmacyHint;

  /// No description provided for @rscItemsReadOnly.
  ///
  /// In ar, this message translates to:
  /// **'الأصناف اللي قريتها ({n}) — للمراجعة بس'**
  String rscItemsReadOnly(int n);

  /// No description provided for @rscSavePantryOnly.
  ///
  /// In ar, this message translates to:
  /// **'ضيف للمخزن بس'**
  String get rscSavePantryOnly;

  /// No description provided for @rscSaveExpense.
  ///
  /// In ar, this message translates to:
  /// **'احفظ كمصروف'**
  String get rscSaveExpense;

  /// No description provided for @rscSaveAndPantry.
  ///
  /// In ar, this message translates to:
  /// **'احفظ وضيف للمخزن'**
  String get rscSaveAndPantry;

  /// No description provided for @rscSaveAndPharmacy.
  ///
  /// In ar, this message translates to:
  /// **'احفظ وضيف للصيدلية'**
  String get rscSaveAndPharmacy;

  /// No description provided for @rscMakeBudget.
  ///
  /// In ar, this message translates to:
  /// **'خليها ميزانيتي'**
  String get rscMakeBudget;

  /// No description provided for @rscSavedQueued.
  ///
  /// In ar, this message translates to:
  /// **'اتسجل المصروف، والأصناف هتدخل أول ما النت يرجع.'**
  String get rscSavedQueued;

  /// No description provided for @rscIntakeNew.
  ///
  /// In ar, this message translates to:
  /// **'{n} جديد'**
  String rscIntakeNew(int n);

  /// No description provided for @rscIntakeToppedUp.
  ///
  /// In ar, this message translates to:
  /// **'{n} زادت كميته'**
  String rscIntakeToppedUp(int n);

  /// No description provided for @rscIntakeTicked.
  ///
  /// In ar, this message translates to:
  /// **'{n} اتشال من المشتريات'**
  String rscIntakeTicked(int n);

  /// No description provided for @rscIntakePillsUp.
  ///
  /// In ar, this message translates to:
  /// **'{n} زاد رصيده'**
  String rscIntakePillsUp(int n);

  /// No description provided for @rscIntakeUncounted.
  ///
  /// In ar, this message translates to:
  /// **'{n} من غير عدد مازادش'**
  String rscIntakeUncounted(int n);

  /// No description provided for @rscPantryDone.
  ///
  /// In ar, this message translates to:
  /// **'اتسجل المصروف — المخزن: {parts}.'**
  String rscPantryDone(String parts);

  /// No description provided for @rscPharmacyDone.
  ///
  /// In ar, this message translates to:
  /// **'اتسجل المصروف — الصيدلية: {parts}.'**
  String rscPharmacyDone(String parts);

  /// No description provided for @rscPharmacyFailed.
  ///
  /// In ar, this message translates to:
  /// **'المصروف اتسجل، بس مش كل الأدوية دخلت الصيدلية. راجعها من البيت.'**
  String get rscPharmacyFailed;

  /// No description provided for @rscListSep.
  ///
  /// In ar, this message translates to:
  /// **'، '**
  String get rscListSep;

  /// No description provided for @rscAddsTo.
  ///
  /// In ar, this message translates to:
  /// **'يزيد: {name}'**
  String rscAddsTo(String name);

  /// No description provided for @rscNewInPharmacy.
  ///
  /// In ar, this message translates to:
  /// **'جديد في الصيدلية'**
  String get rscNewInPharmacy;

  /// No description provided for @rscHowMany.
  ///
  /// In ar, this message translates to:
  /// **'كام {unit}؟'**
  String rscHowMany(String unit);

  /// No description provided for @rscCountHint.
  ///
  /// In ar, this message translates to:
  /// **'{name} — عدد العلب × اللي في العلبة الواحدة.'**
  String rscCountHint(String name);

  /// No description provided for @rscCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get rscCancel;

  /// No description provided for @rscOk.
  ///
  /// In ar, this message translates to:
  /// **'تمام'**
  String get rscOk;

  /// No description provided for @rscWalletCard.
  ///
  /// In ar, this message translates to:
  /// **'فيزا / بطاقة'**
  String get rscWalletCard;

  /// No description provided for @rscWalletCash.
  ///
  /// In ar, this message translates to:
  /// **'كاش'**
  String get rscWalletCash;

  /// No description provided for @intPromptAnalyze.
  ///
  /// In ar, this message translates to:
  /// **'حلل مصاريفي'**
  String get intPromptAnalyze;

  /// No description provided for @intPromptForecast.
  ///
  /// In ar, this message translates to:
  /// **'توقع مصاريف الشهر القادم'**
  String get intPromptForecast;

  /// No description provided for @intPromptMeal.
  ///
  /// In ar, this message translates to:
  /// **'اقترح وجبة للغداء'**
  String get intPromptMeal;

  /// No description provided for @intPromptSafe.
  ///
  /// In ar, this message translates to:
  /// **'هل وضعي المالي آمن؟'**
  String get intPromptSafe;

  /// No description provided for @intSosFrom.
  ///
  /// In ar, this message translates to:
  /// **'نداء طوارئ من {alias}!'**
  String intSosFrom(String alias);

  /// No description provided for @intHeroTitle.
  ///
  /// In ar, this message translates to:
  /// **'عقل زاد الذكي'**
  String get intHeroTitle;

  /// No description provided for @intHeroTyping.
  ///
  /// In ar, this message translates to:
  /// **'زاد يحلل بياناتك الآن'**
  String get intHeroTyping;

  /// No description provided for @intHeroReady.
  ///
  /// In ar, this message translates to:
  /// **'متصل ومستعد لمساعدتك في إدارتك المالية والمنزلية'**
  String get intHeroReady;

  /// No description provided for @intNoReply.
  ///
  /// In ar, this message translates to:
  /// **'زاد مقدرش يرد دلوقتي — جرّب تاني.'**
  String get intNoReply;

  /// No description provided for @intAnalysing.
  ///
  /// In ar, this message translates to:
  /// **'زاد يقوم بالتحليل...'**
  String get intAnalysing;

  /// No description provided for @intExplainAi.
  ///
  /// In ar, this message translates to:
  /// **'اشرح بالذكاء الاصطناعي'**
  String get intExplainAi;

  /// No description provided for @intNeedThree.
  ///
  /// In ar, this message translates to:
  /// **'يحتاج عقل زاد إلى 3 مصاريف على الأقل لتحليل سلوكك المالي بدقة وتوليد تقارير الصمود المالي.'**
  String get intNeedThree;

  /// No description provided for @intExpensesLogged.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل {count} من 3 مصاريف'**
  String intExpensesLogged(int count);

  /// No description provided for @intTalkNow.
  ///
  /// In ar, this message translates to:
  /// **'تحدث مع زاد الآن'**
  String get intTalkNow;

  /// No description provided for @intReportTitle.
  ///
  /// In ar, this message translates to:
  /// **'توليد تقرير الذكاء الاصطناعي الشامل'**
  String get intReportTitle;

  /// No description provided for @intReportSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تحليل فوري دقيق لجميع حركاتك ومصروفاتك عبر نماذج الذكاء الاصطناعي'**
  String get intReportSubtitle;

  /// No description provided for @intShareReport.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة التقرير PDF'**
  String get intShareReport;

  /// No description provided for @intSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'تعذر حفظ التغييرات — تحقق من الاتصال وحاول مرة أخرى'**
  String get intSaveFailed;

  /// No description provided for @intRetry.
  ///
  /// In ar, this message translates to:
  /// **'إعادة المحاولة'**
  String get intRetry;

  /// No description provided for @intRefreshReport.
  ///
  /// In ar, this message translates to:
  /// **'تحديث التقرير'**
  String get intRefreshReport;

  /// No description provided for @intUpdateBalance.
  ///
  /// In ar, this message translates to:
  /// **'تحديث الرصيد'**
  String get intUpdateBalance;

  /// No description provided for @intFundLabel.
  ///
  /// In ar, this message translates to:
  /// **'رصيد صندوق الطوارئ'**
  String get intFundLabel;

  /// No description provided for @intCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get intCancel;

  /// No description provided for @intSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get intSave;

  /// No description provided for @intLevelCritical.
  ///
  /// In ar, this message translates to:
  /// **'حرج'**
  String get intLevelCritical;

  /// No description provided for @intLevelLow.
  ///
  /// In ar, this message translates to:
  /// **'منخفض'**
  String get intLevelLow;

  /// No description provided for @intLevelHealthy.
  ///
  /// In ar, this message translates to:
  /// **'صحي'**
  String get intLevelHealthy;

  /// No description provided for @intStressTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختبار الصمود المالي'**
  String get intStressTitle;

  /// No description provided for @intStressQuestion.
  ///
  /// In ar, this message translates to:
  /// **'كم يوماً تستطيع الصمود لو توقف دخلك؟'**
  String get intStressQuestion;

  /// No description provided for @intStressNotEnough.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش مصروفات كفاية للحساب: محتاج ٥ على الأقل على مدى أسبوع.'**
  String get intStressNotEnough;

  /// No description provided for @intCoverageDays.
  ///
  /// In ar, this message translates to:
  /// **'{days} يوم تغطية'**
  String intCoverageDays(int days);

  /// No description provided for @intTargetDays.
  ///
  /// In ar, this message translates to:
  /// **'الهدف: {days} يوم'**
  String intTargetDays(int days);

  /// No description provided for @intUsingAvailable.
  ///
  /// In ar, this message translates to:
  /// **'رصيدك المتاح حالياً (لسه محددتش صندوق طوارئ)'**
  String get intUsingAvailable;

  /// No description provided for @intFundBalance.
  ///
  /// In ar, this message translates to:
  /// **'رصيد صندوق الطوارئ'**
  String get intFundBalance;

  /// No description provided for @intDailyAvg.
  ///
  /// In ar, this message translates to:
  /// **'متوسط الصرف اليومي'**
  String get intDailyAvg;

  /// No description provided for @intSaveMonthly.
  ///
  /// In ar, this message translates to:
  /// **'وفّر {amount} شهرياً للوصول للهدف'**
  String intSaveMonthly(String amount);

  /// No description provided for @intDistTitle.
  ///
  /// In ar, this message translates to:
  /// **'توزيع المصروفات والملاحظات السلوكية'**
  String get intDistTitle;

  /// No description provided for @intDistSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'تحليل نسب الصرف على الفئات والملاحظات السلوكية الذكية'**
  String get intDistSubtitle;

  /// No description provided for @intTopCategory.
  ///
  /// In ar, this message translates to:
  /// **'أعلى استهلاك في فئة {category} بنسبة {percent}% من إجمالي مصروفاتك'**
  String intTopCategory(String category, int percent);

  /// No description provided for @bhDays.
  ///
  /// In ar, this message translates to:
  /// **'{n, plural, =1{يوم واحد} =2{يومين} few{{n} أيام} other{{n} يوم}}'**
  String bhDays(int n);

  /// No description provided for @bhHours.
  ///
  /// In ar, this message translates to:
  /// **'{n, plural, =1{ساعة واحدة} =2{ساعتين} few{{n} ساعات} other{{n} ساعة}}'**
  String bhHours(int n);

  /// No description provided for @bhNever.
  ///
  /// In ar, this message translates to:
  /// **'ولا مرة'**
  String get bhNever;

  /// No description provided for @bhNow.
  ///
  /// In ar, this message translates to:
  /// **'دلوقتي'**
  String get bhNow;

  /// No description provided for @bhReasonNoProactive.
  ///
  /// In ar, this message translates to:
  /// **'زاد لسه بيتعرف عليك، وهيبدأ يبعتلك تنبيهات استباقية بعد شوية استخدام'**
  String get bhReasonNoProactive;

  /// No description provided for @bhReasonSilent.
  ///
  /// In ar, this message translates to:
  /// **'زاد بطّل يبعت تنبيهات استباقية من {since}'**
  String bhReasonSilent(String since);

  /// No description provided for @bhReasonTasksBackedUp.
  ///
  /// In ar, this message translates to:
  /// **'عدد المهام الواقفة أو المتأخرة: {n}'**
  String bhReasonTasksBackedUp(int n);

  /// No description provided for @bhReasonRunsFailing.
  ///
  /// In ar, this message translates to:
  /// **'عدد التشغيلات الفاشلة: {failed} من {total}'**
  String bhReasonRunsFailing(int failed, int total);

  /// No description provided for @bhReasonTasksFailed.
  ///
  /// In ar, this message translates to:
  /// **'عدد المهام اللي فشلت: {n}'**
  String bhReasonTasksFailed(int n);

  /// No description provided for @bhReasonNotRetried.
  ///
  /// In ar, this message translates to:
  /// **'عدد الطلبات اللي ماتعادتش: {n}'**
  String bhReasonNotRetried(int n);

  /// No description provided for @bhReasonQuota.
  ///
  /// In ar, this message translates to:
  /// **'استخدام الشات قرب من الحد اليومي ({percent}%) — ممكن الردود تقف لحد بكرة'**
  String bhReasonQuota(int percent);

  /// No description provided for @bhCannotSee.
  ///
  /// In ar, this message translates to:
  /// **'معرفتش أقرا حالة العقل دلوقتي. ده مش معناه إن كل حاجة تمام — معناه إني مش شايف.'**
  String get bhCannotSee;

  /// No description provided for @bhTitle.
  ///
  /// In ar, this message translates to:
  /// **'صحة عقل زاد'**
  String get bhTitle;

  /// No description provided for @bhRefresh.
  ///
  /// In ar, this message translates to:
  /// **'حدّث'**
  String get bhRefresh;

  /// No description provided for @bhCannotSeeTitle.
  ///
  /// In ar, this message translates to:
  /// **'مش شايف العقل دلوقتي'**
  String get bhCannotSeeTitle;

  /// No description provided for @bhTryAgain.
  ///
  /// In ar, this message translates to:
  /// **'جرب تاني'**
  String get bhTryAgain;

  /// No description provided for @bhActivity.
  ///
  /// In ar, this message translates to:
  /// **'النشاط'**
  String get bhActivity;

  /// No description provided for @bhLastProactive.
  ///
  /// In ar, this message translates to:
  /// **'آخر تنبيه استباقي'**
  String get bhLastProactive;

  /// No description provided for @bhRuns7.
  ///
  /// In ar, this message translates to:
  /// **'تشغيلات آخر ٧ أيام'**
  String get bhRuns7;

  /// No description provided for @bhRunsFailed.
  ///
  /// In ar, this message translates to:
  /// **'منها فشلت'**
  String get bhRunsFailed;

  /// No description provided for @bhInsights7.
  ///
  /// In ar, this message translates to:
  /// **'رؤى آخر ٧ أيام'**
  String get bhInsights7;

  /// No description provided for @bhInsightsPending.
  ///
  /// In ar, this message translates to:
  /// **'رؤى لسه مشوفتهاش'**
  String get bhInsightsPending;

  /// No description provided for @bhLastFailureKind.
  ///
  /// In ar, this message translates to:
  /// **'نوع آخر عطل'**
  String get bhLastFailureKind;

  /// No description provided for @bhFailProviderBusy.
  ///
  /// In ar, this message translates to:
  /// **'المزوّد مشغول'**
  String get bhFailProviderBusy;

  /// No description provided for @bhFailConfig.
  ///
  /// In ar, this message translates to:
  /// **'مشكلة إعداد'**
  String get bhFailConfig;

  /// No description provided for @bhFailUnknown.
  ///
  /// In ar, this message translates to:
  /// **'غير معروف'**
  String get bhFailUnknown;

  /// No description provided for @bhTasksAndQueue.
  ///
  /// In ar, this message translates to:
  /// **'المهام والطابور'**
  String get bhTasksAndQueue;

  /// No description provided for @bhTasksBackedUp.
  ///
  /// In ar, this message translates to:
  /// **'مهام واقفة أو متأخرة'**
  String get bhTasksBackedUp;

  /// No description provided for @bhTasksWaiting.
  ///
  /// In ar, this message translates to:
  /// **'مهام مستنية دورها'**
  String get bhTasksWaiting;

  /// No description provided for @bhTasksFailed7.
  ///
  /// In ar, this message translates to:
  /// **'مهام فشلت آخر ٧ أيام'**
  String get bhTasksFailed7;

  /// No description provided for @bhNotRetried.
  ///
  /// In ar, this message translates to:
  /// **'طلبات ماتعادتش'**
  String get bhNotRetried;

  /// No description provided for @bhChatUse.
  ///
  /// In ar, this message translates to:
  /// **'استخدام الشات'**
  String get bhChatUse;

  /// No description provided for @bhRequests.
  ///
  /// In ar, this message translates to:
  /// **'الطلبات'**
  String get bhRequests;

  /// No description provided for @bhReplySize.
  ///
  /// In ar, this message translates to:
  /// **'حجم الردود'**
  String get bhReplySize;

  /// No description provided for @bhOfLimit.
  ///
  /// In ar, this message translates to:
  /// **'{used} من {limit}'**
  String bhOfLimit(int used, int limit);

  /// No description provided for @bhQuotaNote.
  ///
  /// In ar, this message translates to:
  /// **'الرصيد ده بتاع ردود الشات بس، وبيتصفّر كل يوم بتوقيت جرينتش — مالوش علاقة بشغل زاد في الخلفية'**
  String get bhQuotaNote;

  /// No description provided for @bhLearning.
  ///
  /// In ar, this message translates to:
  /// **'التعلّم'**
  String get bhLearning;

  /// No description provided for @bhActiveGoals.
  ///
  /// In ar, this message translates to:
  /// **'أهداف زاد شغال عليها'**
  String get bhActiveGoals;

  /// No description provided for @bhDrift7.
  ///
  /// In ar, this message translates to:
  /// **'تصرفات غير متوقعة من زاد آخر ٧ أيام'**
  String get bhDrift7;

  /// No description provided for @bhStatusHealthy.
  ///
  /// In ar, this message translates to:
  /// **'العقل شغال تمام'**
  String get bhStatusHealthy;

  /// No description provided for @bhStatusQuiet.
  ///
  /// In ar, this message translates to:
  /// **'فيه حاجة تستاهل نظرة'**
  String get bhStatusQuiet;

  /// No description provided for @bhStatusStalled.
  ///
  /// In ar, this message translates to:
  /// **'العقل واقف ومحتاج تدخّل'**
  String get bhStatusStalled;

  /// No description provided for @bhNoProblem.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أي مشكلة مرصودة. زاد بيشتغل في الخلفية وبيسجّل كل خطوة.'**
  String get bhNoProblem;

  /// No description provided for @memWait.
  ///
  /// In ar, this message translates to:
  /// **'استنى'**
  String get memWait;

  /// No description provided for @memForgetTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنسى الملاحظة دي؟'**
  String get memForgetTitle;

  /// No description provided for @memForgetBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد مش هيفتكرها تاني في أي رد جاي.'**
  String get memForgetBody;

  /// No description provided for @memForgetYes.
  ///
  /// In ar, this message translates to:
  /// **'انساها'**
  String get memForgetYes;

  /// No description provided for @memForgotten.
  ///
  /// In ar, this message translates to:
  /// **'اتنسيت'**
  String get memForgotten;

  /// No description provided for @memClearTitle.
  ///
  /// In ar, this message translates to:
  /// **'تمسح خروجاتك؟'**
  String get memClearTitle;

  /// No description provided for @memClearBody.
  ///
  /// In ar, this message translates to:
  /// **'هنمسح كل الخروجات المتسجلة (أوقات وصرف ومحلات). المصاريف نفسها مش هتتمسح.'**
  String get memClearBody;

  /// No description provided for @memClearYes.
  ///
  /// In ar, this message translates to:
  /// **'امسحها'**
  String get memClearYes;

  /// No description provided for @memCleared.
  ///
  /// In ar, this message translates to:
  /// **'اتمسحت خروجاتك'**
  String get memCleared;

  /// No description provided for @memSaved.
  ///
  /// In ar, this message translates to:
  /// **'اتحفظ'**
  String get memSaved;

  /// No description provided for @memTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد عارف عني إيه'**
  String get memTitle;

  /// No description provided for @memStale.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجيب آخر نسخة — اللي قدامك آخر حاجة اتحفظت هنا.'**
  String get memStale;

  /// No description provided for @memRemembers.
  ///
  /// In ar, this message translates to:
  /// **'اللي زاد فاكره عنك'**
  String get memRemembers;

  /// No description provided for @memNoneTitle.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش ذكريات'**
  String get memNoneTitle;

  /// No description provided for @memNoneBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد هيتعلم عنك تدريجيًا من كلامك واستخدامك للتطبيق.'**
  String get memNoneBody;

  /// No description provided for @memUnknown.
  ///
  /// In ar, this message translates to:
  /// **'لسه مش عارفاه'**
  String get memUnknown;

  /// No description provided for @memPeople.
  ///
  /// In ar, this message translates to:
  /// **'{n} أفراد'**
  String memPeople(int n);

  /// No description provided for @memKids.
  ///
  /// In ar, this message translates to:
  /// **'{n} عيال'**
  String memKids(int n);

  /// No description provided for @memPayDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم {day}'**
  String memPayDay(int day);

  /// No description provided for @memWho.
  ///
  /// In ar, this message translates to:
  /// **'إنت مين عند زاد'**
  String get memWho;

  /// No description provided for @memWhoSub.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيكلمك على أساس ده — عدّله براحتك'**
  String get memWhoSub;

  /// No description provided for @memEdit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل'**
  String get memEdit;

  /// No description provided for @memLineName.
  ///
  /// In ar, this message translates to:
  /// **'بتحب أناديك'**
  String get memLineName;

  /// No description provided for @memLineGender.
  ///
  /// In ar, this message translates to:
  /// **'النوع'**
  String get memLineGender;

  /// No description provided for @memLineRole.
  ///
  /// In ar, this message translates to:
  /// **'دورك في البيت'**
  String get memLineRole;

  /// No description provided for @memLineAge.
  ///
  /// In ar, this message translates to:
  /// **'العمر'**
  String get memLineAge;

  /// No description provided for @memLineJob.
  ///
  /// In ar, this message translates to:
  /// **'شغلك'**
  String get memLineJob;

  /// No description provided for @memLinePay.
  ///
  /// In ar, this message translates to:
  /// **'القبض'**
  String get memLinePay;

  /// No description provided for @memLineHome.
  ///
  /// In ar, this message translates to:
  /// **'البيت'**
  String get memLineHome;

  /// No description provided for @memLineCity.
  ///
  /// In ar, this message translates to:
  /// **'المدينة'**
  String get memLineCity;

  /// No description provided for @memLineDialect.
  ///
  /// In ar, this message translates to:
  /// **'اللهجة'**
  String get memLineDialect;

  /// No description provided for @memDialectDefault.
  ///
  /// In ar, this message translates to:
  /// **'زي بلدك وكلامك'**
  String get memDialectDefault;

  /// No description provided for @memLineVoice.
  ///
  /// In ar, this message translates to:
  /// **'صوت زاد'**
  String get memLineVoice;

  /// No description provided for @memHabitsTitle.
  ///
  /// In ar, this message translates to:
  /// **'عاداتك وتحركاتك'**
  String get memHabitsTitle;

  /// No description provided for @memHabitsSub.
  ///
  /// In ar, this message translates to:
  /// **'من صرفك وخروجاتك — من غير أماكن ولا إحداثيات'**
  String get memHabitsSub;

  /// No description provided for @memHabitsLearning.
  ///
  /// In ar, this message translates to:
  /// **'لسه بيتعلم عاداتك — سجّل مصاريفك وهتبان هنا.'**
  String get memHabitsLearning;

  /// No description provided for @memHabitWeekly.
  ///
  /// In ar, this message translates to:
  /// **'متوسط صرفك في الأسبوع'**
  String get memHabitWeekly;

  /// No description provided for @memHabitTopCats.
  ///
  /// In ar, this message translates to:
  /// **'أكتر حاجات بتصرف عليها'**
  String get memHabitTopCats;

  /// No description provided for @memHabitBusyDay.
  ///
  /// In ar, this message translates to:
  /// **'أكتر يوم بتصرف فيه'**
  String get memHabitBusyDay;

  /// No description provided for @memHabitSubs.
  ///
  /// In ar, this message translates to:
  /// **'اشتراكاتك في الشهر'**
  String get memHabitSubs;

  /// No description provided for @memHabitOutings30.
  ///
  /// In ar, this message translates to:
  /// **'خروجاتك آخر ٣٠ يوم'**
  String get memHabitOutings30;

  /// No description provided for @memOutingsCount.
  ///
  /// In ar, this message translates to:
  /// **'{n} خروجة'**
  String memOutingsCount(int n);

  /// No description provided for @memHabitPerOuting.
  ///
  /// In ar, this message translates to:
  /// **'متوسط صرف الخروجة'**
  String get memHabitPerOuting;

  /// No description provided for @memHabitPlaces.
  ///
  /// In ar, this message translates to:
  /// **'أكتر أماكن بتروحها'**
  String get memHabitPlaces;

  /// No description provided for @memClearOutings.
  ///
  /// In ar, this message translates to:
  /// **'امسح خروجاتي'**
  String get memClearOutings;

  /// No description provided for @memListSep.
  ///
  /// In ar, this message translates to:
  /// **'، '**
  String get memListSep;

  /// No description provided for @memUntil.
  ///
  /// In ar, this message translates to:
  /// **'لحد {date}'**
  String memUntil(String date);

  /// No description provided for @memConfirmedTimes.
  ///
  /// In ar, this message translates to:
  /// **'اتأكدت {n} مرة'**
  String memConfirmedTimes(int n);

  /// No description provided for @memAbout.
  ///
  /// In ar, this message translates to:
  /// **'عن: {names}'**
  String memAbout(String names);

  /// No description provided for @memForgetThis.
  ///
  /// In ar, this message translates to:
  /// **'انسى دي'**
  String get memForgetThis;

  /// No description provided for @memSince.
  ///
  /// In ar, this message translates to:
  /// **'من {date}'**
  String memSince(String date);

  /// No description provided for @memChanged.
  ///
  /// In ar, this message translates to:
  /// **'اتصحّحت {date}'**
  String memChanged(String date);

  /// No description provided for @memCorrectThis.
  ///
  /// In ar, this message translates to:
  /// **'مش صح، صحّحها'**
  String get memCorrectThis;

  /// No description provided for @memCorrectTitle.
  ///
  /// In ar, this message translates to:
  /// **'صحّح المعلومة دي'**
  String get memCorrectTitle;

  /// No description provided for @memCorrectHint.
  ///
  /// In ar, this message translates to:
  /// **'المعلومة الصح'**
  String get memCorrectHint;

  /// No description provided for @memFreezeThis.
  ///
  /// In ar, this message translates to:
  /// **'ثبّتها'**
  String get memFreezeThis;

  /// No description provided for @memUnfreezeThis.
  ///
  /// In ar, this message translates to:
  /// **'فك التثبيت'**
  String get memUnfreezeThis;

  /// No description provided for @memFrozenTag.
  ///
  /// In ar, this message translates to:
  /// **'مثبّتة'**
  String get memFrozenTag;

  /// No description provided for @memCorrected.
  ///
  /// In ar, this message translates to:
  /// **'اتصحّحت'**
  String get memCorrected;

  /// No description provided for @memFrozenDone.
  ///
  /// In ar, this message translates to:
  /// **'اتثبّتت. زاد مش هيغيّرها لوحده'**
  String get memFrozenDone;

  /// No description provided for @memUnfrozenDone.
  ///
  /// In ar, this message translates to:
  /// **'اتفك التثبيت'**
  String get memUnfrozenDone;

  /// No description provided for @modesBrokeTitle.
  ///
  /// In ar, this message translates to:
  /// **'مفلس لآخر الشهر؟'**
  String get modesBrokeTitle;

  /// No description provided for @modesBrokeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد تقسّم اللي معاك على الأيام الباقية وتوقف أي اقتراح شراء'**
  String get modesBrokeSubtitle;

  /// No description provided for @modesBrokeAction.
  ///
  /// In ar, this message translates to:
  /// **'فعّل وضع الطوارئ'**
  String get modesBrokeAction;

  /// No description provided for @modesEmergencyActive.
  ///
  /// In ar, this message translates to:
  /// **'وضع الطوارئ شغال'**
  String get modesEmergencyActive;

  /// No description provided for @modesBrokePrompt.
  ///
  /// In ar, this message translates to:
  /// **'قولي معاك كام لآخر الشهر وأنا أقسّمهم على الأيام'**
  String get modesBrokePrompt;

  /// No description provided for @modesBrokeAllowance.
  ///
  /// In ar, this message translates to:
  /// **'مصروفك النهارده {money} بالظبط — فاضل {days} يوم'**
  String modesBrokeAllowance(String money, int days);

  /// No description provided for @modesBrokeBannerHint.
  ///
  /// In ar, this message translates to:
  /// **'وقفت اقتراحات الشراء، والوصفات من اللي في البيت بس. هنعدّيها سوا.'**
  String get modesBrokeBannerHint;

  /// No description provided for @modesHowMuchHave.
  ///
  /// In ar, this message translates to:
  /// **'معايا كام؟'**
  String get modesHowMuchHave;

  /// No description provided for @modesGotPaidEndMode.
  ///
  /// In ar, this message translates to:
  /// **'قبضت — اقفل الوضع'**
  String get modesGotPaidEndMode;

  /// No description provided for @modesEmergencyTitle.
  ///
  /// In ar, this message translates to:
  /// **'وضع الطوارئ'**
  String get modesEmergencyTitle;

  /// No description provided for @modesBrokeDialogHint.
  ///
  /// In ar, this message translates to:
  /// **'فاضل {days} يوم. اكتب اللي معاك فعلاً، أو سيبه فاضي وأحسب من رصيدك.'**
  String modesBrokeDialogHint(int days);

  /// No description provided for @modesHowMuchMonthEnd.
  ///
  /// In ar, this message translates to:
  /// **'معاك كام لآخر الشهر؟'**
  String get modesHowMuchMonthEnd;

  /// No description provided for @modesChallengeTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحدي ٣٠ يوم توفير'**
  String get modesChallengeTitle;

  /// No description provided for @modesChallengeSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'سقف يومي، سلسلة أيام، وزاد تحتفل معاك بصوتها في كل محطة'**
  String get modesChallengeSubtitle;

  /// No description provided for @modesStartChallenge.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ التحدي'**
  String get modesStartChallenge;

  /// No description provided for @modesStopChallenge.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف التحدي'**
  String get modesStopChallenge;

  /// No description provided for @modesChallengeDays.
  ///
  /// In ar, this message translates to:
  /// **'تحدي {days} يوم توفير'**
  String modesChallengeDays(int days);

  /// No description provided for @modesChallengeDayOf.
  ///
  /// In ar, this message translates to:
  /// **'اليوم {day} من {total}'**
  String modesChallengeDayOf(int day, int total);

  /// No description provided for @modesShareText.
  ///
  /// In ar, this message translates to:
  /// **'أنا في اليوم {day} من تحدي {days} يوم توفير مع زاد وسلسلتي {streak} يوم ورا بعض! تيجي تتحداني؟'**
  String modesShareText(int day, int days, int streak);

  /// No description provided for @modesShareChallenge.
  ///
  /// In ar, this message translates to:
  /// **'شارك التحدي'**
  String get modesShareChallenge;

  /// No description provided for @modesStreak.
  ///
  /// In ar, this message translates to:
  /// **'ورا بعض'**
  String get modesStreak;

  /// No description provided for @modesDaysWon.
  ///
  /// In ar, this message translates to:
  /// **'يوم كسبته'**
  String get modesDaysWon;

  /// No description provided for @modesBestStreak.
  ///
  /// In ar, this message translates to:
  /// **'أطول سلسلة'**
  String get modesBestStreak;

  /// No description provided for @modesSpentToday.
  ///
  /// In ar, this message translates to:
  /// **'صرفت النهارده {spent} من {cap}'**
  String modesSpentToday(String spent, String cap);

  /// No description provided for @modesCapSuggestion.
  ///
  /// In ar, this message translates to:
  /// **'اقترحت سقف أقل شوية من متوسط صرفك — عدّله براحتك.'**
  String get modesCapSuggestion;

  /// No description provided for @modesCapSpecify.
  ///
  /// In ar, this message translates to:
  /// **'حدد أقصى مبلغ هتصرفه في اليوم.'**
  String get modesCapSpecify;

  /// No description provided for @modesDailyCap.
  ///
  /// In ar, this message translates to:
  /// **'السقف اليومي'**
  String get modesDailyCap;

  /// No description provided for @modesDaysChoice.
  ///
  /// In ar, this message translates to:
  /// **'{d} يوم'**
  String modesDaysChoice(int d);

  /// No description provided for @modesStopConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'توقف التحدي؟'**
  String get modesStopConfirmTitle;

  /// No description provided for @modesStopConfirmBody.
  ///
  /// In ar, this message translates to:
  /// **'السلسلة هتقف والأيام اللي كسبتها هتفضل محسوبة. تقدر تبدأ تاني وقت ما تحب.'**
  String get modesStopConfirmBody;

  /// No description provided for @docScanNotClear.
  ///
  /// In ar, this message translates to:
  /// **'مش واضحة في الصورة — صحّحها أو شيلها'**
  String get docScanNotClear;

  /// No description provided for @docScanAsNeeded.
  ///
  /// In ar, this message translates to:
  /// **'عند اللزوم — من غير مواعيد'**
  String get docScanAsNeeded;

  /// No description provided for @docScanTimesPerDay.
  ///
  /// In ar, this message translates to:
  /// **'{n} مرات في اليوم'**
  String docScanTimesPerDay(int n);

  /// No description provided for @docScanDurationDays.
  ///
  /// In ar, this message translates to:
  /// **'لمدة {d} يوم'**
  String docScanDurationDays(int d);

  /// No description provided for @docScanTimesNotWritten.
  ///
  /// In ar, this message translates to:
  /// **'المرات مش مكتوبة — حددها في الصيدلية'**
  String get docScanTimesNotWritten;

  /// No description provided for @famSavRamadan.
  ///
  /// In ar, this message translates to:
  /// **'رمضان'**
  String get famSavRamadan;

  /// No description provided for @famSavEidAlFitr.
  ///
  /// In ar, this message translates to:
  /// **'عيد الفطر'**
  String get famSavEidAlFitr;

  /// No description provided for @famSavEidAlAdha.
  ///
  /// In ar, this message translates to:
  /// **'عيد الأضحى'**
  String get famSavEidAlAdha;

  /// No description provided for @famSavBackToSchool.
  ///
  /// In ar, this message translates to:
  /// **'العودة للمدارس'**
  String get famSavBackToSchool;

  /// No description provided for @famSavErrClosed.
  ///
  /// In ar, this message translates to:
  /// **'التحدي ده خلص وقته.'**
  String get famSavErrClosed;

  /// No description provided for @famSavErrNoAccount.
  ///
  /// In ar, this message translates to:
  /// **'العضو ده مالوش حساب يتسجل عليه.'**
  String get famSavErrNoAccount;

  /// No description provided for @famSavErrRecord.
  ///
  /// In ar, this message translates to:
  /// **'ماتسجلش — جرّب تاني.'**
  String get famSavErrRecord;

  /// No description provided for @famSavErrChallengeRecord.
  ///
  /// In ar, this message translates to:
  /// **'ماتسجلش التحدي — جرّب تاني.'**
  String get famSavErrChallengeRecord;

  /// No description provided for @famSavChallengeRewardAdded.
  ///
  /// In ar, this message translates to:
  /// **'تحدي مكتمل! اتضافت المكافأة لرصيدك.'**
  String get famSavChallengeRewardAdded;

  /// No description provided for @famSavErrNet.
  ///
  /// In ar, this message translates to:
  /// **'ماتسجلش — اتأكد من النت.'**
  String get famSavErrNet;

  /// No description provided for @famSavSeasonChallengeTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحدي {eventName} {badge}'**
  String famSavSeasonChallengeTitle(String eventName, String badge);

  /// No description provided for @famSavAdminRewardOnly.
  ///
  /// In ar, this message translates to:
  /// **'المكافأة يحددها مسؤول العيلة بس.'**
  String get famSavAdminRewardOnly;

  /// No description provided for @famSavChallengesTitle.
  ///
  /// In ar, this message translates to:
  /// **'تحديات العائلة المالية'**
  String get famSavChallengesTitle;

  /// No description provided for @famSavNewChallenge.
  ///
  /// In ar, this message translates to:
  /// **'تحدٍ جديد'**
  String get famSavNewChallenge;

  /// No description provided for @famSavNoActiveChallenges.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد تحديات نشطة حالياً'**
  String get famSavNoActiveChallenges;

  /// No description provided for @famSavBadgeSemantics.
  ///
  /// In ar, this message translates to:
  /// **'{title}، وسامه {badge}'**
  String famSavBadgeSemantics(String title, String badge);

  /// No description provided for @famSavEarnedBadge.
  ///
  /// In ar, this message translates to:
  /// **'كسبت وسام {badge}'**
  String famSavEarnedBadge(String badge);

  /// No description provided for @famSavFundDone.
  ///
  /// In ar, this message translates to:
  /// **'تم إنجاز التحدي!'**
  String get famSavFundDone;

  /// No description provided for @famSavCompleteChallenge.
  ///
  /// In ar, this message translates to:
  /// **'إتمام التحدي'**
  String get famSavCompleteChallenge;

  /// No description provided for @famSavProgress.
  ///
  /// In ar, this message translates to:
  /// **'{current} من {target}'**
  String famSavProgress(String current, String target);

  /// No description provided for @famSavReward.
  ///
  /// In ar, this message translates to:
  /// **'المكافأة: {amount}'**
  String famSavReward(String amount);

  /// No description provided for @famSavNewFund.
  ///
  /// In ar, this message translates to:
  /// **'صندوق جديد'**
  String get famSavNewFund;

  /// No description provided for @famSavNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'اسم الصندوق'**
  String get famSavNameLabel;

  /// No description provided for @famSavTargetLabel.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ المستهدف'**
  String get famSavTargetLabel;

  /// No description provided for @famSavLinkSeason.
  ///
  /// In ar, this message translates to:
  /// **'ربط بمناسبة (اختياري)'**
  String get famSavLinkSeason;

  /// No description provided for @famSavAddAmount.
  ///
  /// In ar, this message translates to:
  /// **'إضافة مبلغ'**
  String get famSavAddAmount;

  /// No description provided for @famSavAmount.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ'**
  String get famSavAmount;

  /// No description provided for @famSavFundsTitle.
  ///
  /// In ar, this message translates to:
  /// **'صناديق التجميع'**
  String get famSavFundsTitle;

  /// No description provided for @famSavJoinFamily.
  ///
  /// In ar, this message translates to:
  /// **'انضم إلى عائلة لتتمكن من المشاركة في التحديات'**
  String get famSavJoinFamily;

  /// No description provided for @famSavSeasonOffer.
  ///
  /// In ar, this message translates to:
  /// **'تحدي {name}: وفّروا سوا، واللي يخلّصه ياخد الوسام'**
  String famSavSeasonOffer(String name);

  /// No description provided for @famSavStartIt.
  ///
  /// In ar, this message translates to:
  /// **'ابدأه'**
  String get famSavStartIt;

  /// No description provided for @famSavChallengeTitleLabel.
  ///
  /// In ar, this message translates to:
  /// **'عنوان التحدي'**
  String get famSavChallengeTitleLabel;

  /// No description provided for @famSavRewardLabel.
  ///
  /// In ar, this message translates to:
  /// **'قيمة المكافأة'**
  String get famSavRewardLabel;

  /// No description provided for @famSavDurationDays.
  ///
  /// In ar, this message translates to:
  /// **'المدة بالأيام'**
  String get famSavDurationDays;

  /// No description provided for @homeModeTitle.
  ///
  /// In ar, this message translates to:
  /// **'شكل زاد'**
  String get homeModeTitle;

  /// No description provided for @homeModeBody.
  ///
  /// In ar, this message translates to:
  /// **'اختر الشكل الذي يريحك. الحالي كما هو، والذكي يقدّم الأهم الآن، والبسيط أيقونات كبيرة وصوت أولاً.'**
  String get homeModeBody;

  /// No description provided for @homeModeCurrent.
  ///
  /// In ar, this message translates to:
  /// **'الحالي'**
  String get homeModeCurrent;

  /// No description provided for @homeModeSmart.
  ///
  /// In ar, this message translates to:
  /// **'الذكي'**
  String get homeModeSmart;

  /// No description provided for @homeModeSimple.
  ///
  /// In ar, this message translates to:
  /// **'البسيط'**
  String get homeModeSimple;

  /// No description provided for @homeModeSuggestBody.
  ///
  /// In ar, this message translates to:
  /// **'هل تفضّل شكلاً أبسط؟ أيقونات أكبر وخطوات أقل، والصوت أولاً.'**
  String get homeModeSuggestBody;

  /// No description provided for @homeModeSuggestTry.
  ///
  /// In ar, this message translates to:
  /// **'جرّب البسيط'**
  String get homeModeSuggestTry;

  /// No description provided for @homeModeSuggestNo.
  ///
  /// In ar, this message translates to:
  /// **'لا، شكراً'**
  String get homeModeSuggestNo;

  /// Home: parent quick-look card.
  ///
  /// In ar, this message translates to:
  /// **'نظرة سريعة'**
  String get homeGlanceTitle;

  /// Home: parent quick-look card.
  ///
  /// In ar, this message translates to:
  /// **'الفلوس'**
  String get homeGlanceMoney;

  /// Home: parent quick-look card.
  ///
  /// In ar, this message translates to:
  /// **'الصحة'**
  String get homeGlanceHealth;

  /// Home: parent quick-look card.
  ///
  /// In ar, this message translates to:
  /// **'البيت'**
  String get homeGlanceHouse;

  /// Home: parent quick-look card.
  ///
  /// In ar, this message translates to:
  /// **'لسه بيحمّل...'**
  String get homeGlanceLoading;

  /// Home: parent quick-look card.
  ///
  /// In ar, this message translates to:
  /// **'مش متاح دلوقتي'**
  String get homeGlanceUnknown;

  /// Home: parent quick-look card.
  ///
  /// In ar, this message translates to:
  /// **'ناقص {amount}'**
  String homeGlanceMoneyNeg(String amount);

  /// Home: parent quick-look card.
  ///
  /// In ar, this message translates to:
  /// **'فاضل {amount} بس'**
  String homeGlanceMoneyLow(String amount);

  /// Home: parent quick-look card.
  ///
  /// In ar, this message translates to:
  /// **'متاح {amount}'**
  String homeGlanceMoneyOk(String amount);

  /// Home: parent quick-look card.
  ///
  /// In ar, this message translates to:
  /// **'جرعات فاتت: {count}'**
  String homeGlanceHealthMissed(int count);

  /// Home: parent quick-look card.
  ///
  /// In ar, this message translates to:
  /// **'كل الجرعات ماشية'**
  String get homeGlanceHealthOk;

  /// Home: parent quick-look card.
  ///
  /// In ar, this message translates to:
  /// **'{count} حاجة بتخلص أو قربت تفسد'**
  String homeGlanceHouseSome(int count);

  /// Home: parent quick-look card.
  ///
  /// In ar, this message translates to:
  /// **'المخزن تمام'**
  String get homeGlanceHouseOk;

  /// No description provided for @goBubblePharmacy.
  ///
  /// In ar, this message translates to:
  /// **'تعالى نروح الصيدلية'**
  String get goBubblePharmacy;

  /// No description provided for @goBubbleBudget.
  ///
  /// In ar, this message translates to:
  /// **'تعالى نروح الميزانية'**
  String get goBubbleBudget;

  /// No description provided for @goBubbleShopping.
  ///
  /// In ar, this message translates to:
  /// **'تعالى نروح قائمة الشراء'**
  String get goBubbleShopping;

  /// No description provided for @goBubbleInventory.
  ///
  /// In ar, this message translates to:
  /// **'تعالى نروح المخزون'**
  String get goBubbleInventory;

  /// No description provided for @goBubbleRecipes.
  ///
  /// In ar, this message translates to:
  /// **'تعالى نروح شيف زاد'**
  String get goBubbleRecipes;

  /// No description provided for @goBubbleSubscriptions.
  ///
  /// In ar, this message translates to:
  /// **'تعالى نروح الاشتراكات'**
  String get goBubbleSubscriptions;

  /// No description provided for @goBubbleDocuments.
  ///
  /// In ar, this message translates to:
  /// **'تعالى نروح مستنداتي'**
  String get goBubbleDocuments;

  /// No description provided for @goBubbleInsights.
  ///
  /// In ar, this message translates to:
  /// **'تعالى نروح تحليلات زاد'**
  String get goBubbleInsights;

  /// No description provided for @goBubbleDismiss.
  ///
  /// In ar, this message translates to:
  /// **'قفّل'**
  String get goBubbleDismiss;

  /// No description provided for @goBubbleBank.
  ///
  /// In ar, this message translates to:
  /// **'البنك وقف، تعالى نفعّله'**
  String get goBubbleBank;

  /// No description provided for @goBubbleBankAction.
  ///
  /// In ar, this message translates to:
  /// **'فعّله'**
  String get goBubbleBankAction;

  /// No description provided for @goBubbleBattery.
  ///
  /// In ar, this message translates to:
  /// **'استثني زاد من توفير البطارية'**
  String get goBubbleBattery;

  /// No description provided for @deadLetterTitle.
  ///
  /// In ar, this message translates to:
  /// **'ماتسجلش — حاول تاني'**
  String get deadLetterTitle;

  /// No description provided for @deadLetterRetry.
  ///
  /// In ar, this message translates to:
  /// **'حاول تاني'**
  String get deadLetterRetry;

  /// No description provided for @deadLetterDiscard.
  ///
  /// In ar, this message translates to:
  /// **'شيله'**
  String get deadLetterDiscard;

  /// No description provided for @staffMyTripsTitle.
  ///
  /// In ar, this message translates to:
  /// **'مشاويري'**
  String get staffMyTripsTitle;

  /// No description provided for @staffNoTrips.
  ///
  /// In ar, this message translates to:
  /// **'مفيش مشاوير دلوقتي.'**
  String get staffNoTrips;

  /// No description provided for @staffTripDone.
  ///
  /// In ar, this message translates to:
  /// **'خلصت'**
  String get staffTripDone;

  /// No description provided for @staffTripReopen.
  ///
  /// In ar, this message translates to:
  /// **'رجّعها'**
  String get staffTripReopen;

  /// No description provided for @staffAdminTitle.
  ///
  /// In ar, this message translates to:
  /// **'الطاقم والمشاوير'**
  String get staffAdminTitle;

  /// No description provided for @staffAddDriver.
  ///
  /// In ar, this message translates to:
  /// **'إضافة سواق'**
  String get staffAddDriver;

  /// No description provided for @staffDriverLabel.
  ///
  /// In ar, this message translates to:
  /// **'سواق'**
  String get staffDriverLabel;

  /// No description provided for @staffMaidLabel.
  ///
  /// In ar, this message translates to:
  /// **'مساعدة'**
  String get staffMaidLabel;

  /// No description provided for @staffOtherLabel.
  ///
  /// In ar, this message translates to:
  /// **'طاقم'**
  String get staffOtherLabel;

  /// No description provided for @staffNameLabel.
  ///
  /// In ar, this message translates to:
  /// **'الاسم (اختياري)'**
  String get staffNameLabel;

  /// No description provided for @staffInviteTitle.
  ///
  /// In ar, this message translates to:
  /// **'كود الدعوة'**
  String get staffInviteTitle;

  /// No description provided for @staffInviteBody.
  ///
  /// In ar, this message translates to:
  /// **'اديه الكود ده، وهيشتغل 7 أيام ومرة واحدة: {code}'**
  String staffInviteBody(String code);

  /// No description provided for @staffUnclaimed.
  ///
  /// In ar, this message translates to:
  /// **'لسه ماستخدمش الكود: {code}'**
  String staffUnclaimed(String code);

  /// No description provided for @staffTripAdd.
  ///
  /// In ar, this message translates to:
  /// **'مشوار جديد'**
  String get staffTripAdd;

  /// No description provided for @staffTripTitleLabel.
  ///
  /// In ar, this message translates to:
  /// **'المشوار'**
  String get staffTripTitleLabel;

  /// No description provided for @staffTripPlaceLabel.
  ///
  /// In ar, this message translates to:
  /// **'المكان (اختياري)'**
  String get staffTripPlaceLabel;

  /// No description provided for @staffTripCancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء المشوار'**
  String get staffTripCancel;

  /// No description provided for @staffRemove.
  ///
  /// In ar, this message translates to:
  /// **'شيل من الطاقم'**
  String get staffRemove;

  /// No description provided for @staffClaimTitle.
  ///
  /// In ar, this message translates to:
  /// **'عندك كود من البيت؟'**
  String get staffClaimTitle;

  /// No description provided for @staffClaimLabel.
  ///
  /// In ar, this message translates to:
  /// **'كود الطاقم'**
  String get staffClaimLabel;

  /// No description provided for @staffClaimButton.
  ///
  /// In ar, this message translates to:
  /// **'استخدم الكود'**
  String get staffClaimButton;

  /// No description provided for @staffTripStatusCancelled.
  ///
  /// In ar, this message translates to:
  /// **'اتلغى'**
  String get staffTripStatusCancelled;

  /// No description provided for @staffFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماتمّتش. اتأكد من الكود أو جرّب تاني.'**
  String get staffFailed;

  /// No description provided for @staffSave.
  ///
  /// In ar, this message translates to:
  /// **'حفظ'**
  String get staffSave;

  /// No description provided for @staffClose.
  ///
  /// In ar, this message translates to:
  /// **'تمام'**
  String get staffClose;

  /// No description provided for @prayerModeAskBody.
  ///
  /// In ar, this message translates to:
  /// **'تحب أفعّل وضع الصلاة؟ (مواعيد الصلاة والأذكار والتسبيح)'**
  String get prayerModeAskBody;

  /// No description provided for @prayerModeAskYes.
  ///
  /// In ar, this message translates to:
  /// **'أيوه، فعّله'**
  String get prayerModeAskYes;

  /// No description provided for @prayerModeAskNo.
  ///
  /// In ar, this message translates to:
  /// **'مش دلوقتي'**
  String get prayerModeAskNo;

  /// No description provided for @settingsPrayerModeTitle.
  ///
  /// In ar, this message translates to:
  /// **'وضع الصلاة'**
  String get settingsPrayerModeTitle;

  /// No description provided for @settingsPrayerModeBody.
  ///
  /// In ar, this message translates to:
  /// **'مواعيد الصلاة والأذكار والتسبيح. اقفله في أي وقت.'**
  String get settingsPrayerModeBody;

  /// No description provided for @prayerSalahPreBody.
  ///
  /// In ar, this message translates to:
  /// **'بعد ١٠ دقايق'**
  String get prayerSalahPreBody;

  /// No description provided for @prayerLevelFullTitle.
  ///
  /// In ar, this message translates to:
  /// **'مستوى التنبيه الكامل'**
  String get prayerLevelFullTitle;

  /// No description provided for @prayerLevelFullHint.
  ///
  /// In ar, this message translates to:
  /// **'صوت عند الوقت وتنبيه هادي قبلها بـ١٠ دقايق (الفجر يفضل هادي)'**
  String get prayerLevelFullHint;

  /// No description provided for @councilTitle.
  ///
  /// In ar, this message translates to:
  /// **'مجلس العيلة'**
  String get councilTitle;

  /// No description provided for @councilNote.
  ///
  /// In ar, this message translates to:
  /// **'كل واحد يقول رأيه والقرار يطلع من الكل. محدش بيشوف صوت التاني.'**
  String get councilNote;

  /// No description provided for @councilOpen.
  ///
  /// In ar, this message translates to:
  /// **'افتح مجلس'**
  String get councilOpen;

  /// No description provided for @councilEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش مجلس مفتوح دلوقتي.'**
  String get councilEmpty;

  /// No description provided for @councilTopicLabel.
  ///
  /// In ar, this message translates to:
  /// **'السؤال'**
  String get councilTopicLabel;

  /// No description provided for @councilTopicHint.
  ///
  /// In ar, this message translates to:
  /// **'مثلاً: نروح فين في الإجازة؟'**
  String get councilTopicHint;

  /// No description provided for @councilOptionLabel.
  ///
  /// In ar, this message translates to:
  /// **'الاختيار {n}'**
  String councilOptionLabel(int n);

  /// No description provided for @councilAddOption.
  ///
  /// In ar, this message translates to:
  /// **'زوّد اختيار'**
  String get councilAddOption;

  /// No description provided for @councilDomainLabel.
  ///
  /// In ar, this message translates to:
  /// **'النوع'**
  String get councilDomainLabel;

  /// No description provided for @councilDomainGeneral.
  ///
  /// In ar, this message translates to:
  /// **'عام'**
  String get councilDomainGeneral;

  /// No description provided for @councilDomainMoney.
  ///
  /// In ar, this message translates to:
  /// **'فلوس'**
  String get councilDomainMoney;

  /// No description provided for @councilDomainHealth.
  ///
  /// In ar, this message translates to:
  /// **'صحة'**
  String get councilDomainHealth;

  /// No description provided for @councilDurationLabel.
  ///
  /// In ar, this message translates to:
  /// **'المدة'**
  String get councilDurationLabel;

  /// No description provided for @councilDurationHours.
  ///
  /// In ar, this message translates to:
  /// **'{hours} ساعة'**
  String councilDurationHours(int hours);

  /// No description provided for @councilOpenAction.
  ///
  /// In ar, this message translates to:
  /// **'افتح'**
  String get councilOpenAction;

  /// No description provided for @councilLeftDays.
  ///
  /// In ar, this message translates to:
  /// **'باقي {n} يوم'**
  String councilLeftDays(int n);

  /// No description provided for @councilLeftHours.
  ///
  /// In ar, this message translates to:
  /// **'باقي {n} ساعة'**
  String councilLeftHours(int n);

  /// No description provided for @councilLeftMinutes.
  ///
  /// In ar, this message translates to:
  /// **'باقي {n} دقيقة'**
  String councilLeftMinutes(int n);

  /// No description provided for @councilTimeUp.
  ///
  /// In ar, this message translates to:
  /// **'الوقت خلص'**
  String get councilTimeUp;

  /// No description provided for @councilVoted.
  ///
  /// In ar, this message translates to:
  /// **'صوّت {voted} من {members}'**
  String councilVoted(int voted, int members);

  /// No description provided for @councilWant.
  ///
  /// In ar, this message translates to:
  /// **'عايزه'**
  String get councilWant;

  /// No description provided for @councilOkay.
  ///
  /// In ar, this message translates to:
  /// **'عادي'**
  String get councilOkay;

  /// No description provided for @councilNo.
  ///
  /// In ar, this message translates to:
  /// **'مش مناسب'**
  String get councilNo;

  /// No description provided for @councilVeto.
  ///
  /// In ar, this message translates to:
  /// **'مرفوض تمامًا'**
  String get councilVeto;

  /// No description provided for @councilVetoClear.
  ///
  /// In ar, this message translates to:
  /// **'شيل الرفض'**
  String get councilVetoClear;

  /// No description provided for @councilMoreFor.
  ///
  /// In ar, this message translates to:
  /// **'خيارات تانية لـ{option}'**
  String councilMoreFor(String option);

  /// No description provided for @councilChoiceSemantics.
  ///
  /// In ar, this message translates to:
  /// **'{option}: {choice}'**
  String councilChoiceSemantics(String option, String choice);

  /// No description provided for @councilResolve.
  ///
  /// In ar, this message translates to:
  /// **'احسم'**
  String get councilResolve;

  /// No description provided for @councilDecided.
  ///
  /// In ar, this message translates to:
  /// **'القرار: {option}'**
  String councilDecided(String option);

  /// No description provided for @councilNoDecision.
  ///
  /// In ar, this message translates to:
  /// **'اتقفل من غير قرار'**
  String get councilNoDecision;

  /// No description provided for @councilCancelled.
  ///
  /// In ar, this message translates to:
  /// **'اتلغى'**
  String get councilCancelled;

  /// No description provided for @councilGaveWay.
  ///
  /// In ar, this message translates to:
  /// **'شكراً إنك اتنازلت، رأيك ليه أولوية المرة الجاية.'**
  String get councilGaveWay;

  /// No description provided for @councilRateAsk.
  ///
  /// In ar, this message translates to:
  /// **'القرار ده نفع؟'**
  String get councilRateAsk;

  /// No description provided for @councilRateYes.
  ///
  /// In ar, this message translates to:
  /// **'أيوه نفع'**
  String get councilRateYes;

  /// No description provided for @councilRateNo.
  ///
  /// In ar, this message translates to:
  /// **'لأ مانفعش'**
  String get councilRateNo;

  /// No description provided for @councilRatedYes.
  ///
  /// In ar, this message translates to:
  /// **'سجّلنا إنه نفع.'**
  String get councilRatedYes;

  /// No description provided for @councilRatedNo.
  ///
  /// In ar, this message translates to:
  /// **'سجّلنا إنه مانفعش.'**
  String get councilRatedNo;

  /// No description provided for @councilNeedVotes.
  ///
  /// In ar, this message translates to:
  /// **'لسه محتاجين أصوات: {have} من {need}. استنوا باقي العيلة يصوّتوا.'**
  String councilNeedVotes(int have, int need);

  /// No description provided for @councilNeedVotesPlain.
  ///
  /// In ar, this message translates to:
  /// **'لسه محتاجين أصوات أكتر. استنوا باقي العيلة يصوّتوا.'**
  String get councilNeedVotesPlain;

  /// No description provided for @councilTie.
  ///
  /// In ar, this message translates to:
  /// **'الأصوات متعادلة. ناقشوها مع بعض، ولو حد غيّر رأيه احسموا تاني.'**
  String get councilTie;

  /// No description provided for @councilNoAgreement.
  ///
  /// In ar, this message translates to:
  /// **'مفيش اختيار الكل موافق عليه. افتحوا مجلس جديد باختيارات تانية.'**
  String get councilNoAgreement;

  /// No description provided for @councilNotAllowed.
  ///
  /// In ar, this message translates to:
  /// **'مش مسموح لك تحسم المجلس ده.'**
  String get councilNotAllowed;

  /// No description provided for @councilClosed.
  ///
  /// In ar, this message translates to:
  /// **'المجلس ده اتقفل.'**
  String get councilClosed;

  /// No description provided for @councilMinorVeto.
  ///
  /// In ar, this message translates to:
  /// **'الرفض التام في الفلوس والصحة للكبار بس. تقدر تقول «مش مناسب».'**
  String get councilMinorVeto;

  /// No description provided for @councilTooMany.
  ///
  /// In ar, this message translates to:
  /// **'عندكم مجالس مفتوحة كتير. احسموا واحد الأول.'**
  String get councilTooMany;

  /// No description provided for @councilBadTopic.
  ///
  /// In ar, this message translates to:
  /// **'اكتب السؤال في حرفين على الأقل.'**
  String get councilBadTopic;

  /// No description provided for @councilBadOptions.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اختيارين على الأقل، من غير تكرار.'**
  String get councilBadOptions;

  /// No description provided for @councilMinorNotAllowed.
  ///
  /// In ar, this message translates to:
  /// **'قرارات الفلوس والصحة بيفتحها الكبار.'**
  String get councilMinorNotAllowed;

  /// No description provided for @councilFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرناش نكمل. جرّب تاني.'**
  String get councilFailed;

  /// No description provided for @twoOkTitle.
  ///
  /// In ar, this message translates to:
  /// **'موافقة اتنين على الصرف الكبير'**
  String get twoOkTitle;

  /// No description provided for @twoOkOff.
  ///
  /// In ar, this message translates to:
  /// **'مقفولة. أي مسؤول يوافق لوحده.'**
  String get twoOkOff;

  /// No description provided for @twoOkOn.
  ///
  /// In ar, this message translates to:
  /// **'من {amount} {currency} وطالع لازم مسؤولين اتنين يوافقوا.'**
  String twoOkOn(String amount, String currency);

  /// No description provided for @twoOkAmount.
  ///
  /// In ar, this message translates to:
  /// **'من مبلغ ({currency})'**
  String twoOkAmount(String currency);

  /// No description provided for @twoOkHelp.
  ///
  /// In ar, this message translates to:
  /// **'طلب الشرا أو المصروف من المبلغ ده وطالع يستنى موافقة تانية. الرفض من واحد يكفي.'**
  String get twoOkHelp;

  /// No description provided for @twoOkTurnOff.
  ///
  /// In ar, this message translates to:
  /// **'اقفل القاعدة'**
  String get twoOkTurnOff;

  /// No description provided for @twoOkNeedAdmins.
  ///
  /// In ar, this message translates to:
  /// **'القاعدة دي محتاجة مسؤولين اتنين في العيلة.'**
  String get twoOkNeedAdmins;

  /// No description provided for @twoOkAdminOnly.
  ///
  /// In ar, this message translates to:
  /// **'القاعدة دي للمسؤول بس.'**
  String get twoOkAdminOnly;

  /// No description provided for @twoOkFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أغيّر القاعدة. جرّب تاني.'**
  String get twoOkFailed;

  /// No description provided for @twoOkWaiting.
  ///
  /// In ar, this message translates to:
  /// **'موافقتك اتسجلت. فاضل موافقة مسؤول تاني.'**
  String get twoOkWaiting;

  /// No description provided for @vaultTitle.
  ///
  /// In ar, this message translates to:
  /// **'خزنة العيلة'**
  String get vaultTitle;

  /// No description provided for @vaultMenuSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'مستندات وكارت الطوارئ مشفّرة، وبالغين العيلة بس هم اللي يقروها'**
  String get vaultMenuSubtitle;

  /// No description provided for @vaultFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرناش نفتح الخزنة. اتأكد من الاتصال وجرّب تاني.'**
  String get vaultFailed;

  /// No description provided for @vaultRetry.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تاني'**
  String get vaultRetry;

  /// No description provided for @vaultSetupTitle.
  ///
  /// In ar, this message translates to:
  /// **'صندوق مقفول لبالغين العيلة'**
  String get vaultSetupTitle;

  /// No description provided for @vaultSetupBody.
  ///
  /// In ar, this message translates to:
  /// **'المستندات وكارت الطوارئ بتتشفّر على الموبايل ده قبل ما تسيبه. سيرفرات زاد بتحتفظ ببيانات مبعثرة بس ومابتقدرش تقراها.'**
  String get vaultSetupBody;

  /// No description provided for @vaultLossWarning.
  ///
  /// In ar, this message translates to:
  /// **'لو كل الموبايلات وكود الاسترجاع ضاعوا، مفيش حد يقدر يرجّع المحتوى، ولا حتى إحنا.'**
  String get vaultLossWarning;

  /// No description provided for @vaultCreate.
  ///
  /// In ar, this message translates to:
  /// **'اعمل الخزنة'**
  String get vaultCreate;

  /// No description provided for @vaultCodeTitle.
  ///
  /// In ar, this message translates to:
  /// **'كود الاسترجاع بتاعك'**
  String get vaultCodeTitle;

  /// No description provided for @vaultCodeBody.
  ///
  /// In ar, this message translates to:
  /// **'اكتب الكود ده على ورقة واحتفظ بيها في مكان آمن. بيظهر مرة واحدة بس. أي بالغ تاني في العيلة محتاجه عشان يفتح الخزنة على موبايله.'**
  String get vaultCodeBody;

  /// No description provided for @vaultCodeSaved.
  ///
  /// In ar, this message translates to:
  /// **'كتبت الكود وحفظته'**
  String get vaultCodeSaved;

  /// No description provided for @vaultContinue.
  ///
  /// In ar, this message translates to:
  /// **'كمّل'**
  String get vaultContinue;

  /// No description provided for @vaultJoinTitle.
  ///
  /// In ar, this message translates to:
  /// **'افتح خزنة العيلة على الموبايل ده'**
  String get vaultJoinTitle;

  /// No description provided for @vaultJoinBody.
  ///
  /// In ar, this message translates to:
  /// **'اكتب كود الاسترجاع. اتعرض مرة واحدة لما اتعملت الخزنة.'**
  String get vaultJoinBody;

  /// No description provided for @vaultCodeLabel.
  ///
  /// In ar, this message translates to:
  /// **'كود الاسترجاع'**
  String get vaultCodeLabel;

  /// No description provided for @vaultOpen.
  ///
  /// In ar, this message translates to:
  /// **'افتح'**
  String get vaultOpen;

  /// No description provided for @vaultWrongCode.
  ///
  /// In ar, this message translates to:
  /// **'ده مش كود استرجاع العيلة. راجعه وجرّب تاني.'**
  String get vaultWrongCode;

  /// No description provided for @vaultJoinFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرناش نوصل للخزنة. جرّب تاني.'**
  String get vaultJoinFailed;

  /// No description provided for @vaultEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش حاجة. ضيف مستند أو كارت الطوارئ.'**
  String get vaultEmpty;

  /// No description provided for @vaultOfflineNote.
  ///
  /// In ar, this message translates to:
  /// **'بنعرض النسخة المحفوظة على الموبايل.'**
  String get vaultOfflineNote;

  /// No description provided for @vaultAdd.
  ///
  /// In ar, this message translates to:
  /// **'ضيف'**
  String get vaultAdd;

  /// No description provided for @vaultItemTitle.
  ///
  /// In ar, this message translates to:
  /// **'العنوان'**
  String get vaultItemTitle;

  /// No description provided for @vaultItemBody.
  ///
  /// In ar, this message translates to:
  /// **'التفاصيل'**
  String get vaultItemBody;

  /// No description provided for @vaultItemEmergency.
  ///
  /// In ar, this message translates to:
  /// **'ده كارت الطوارئ'**
  String get vaultItemEmergency;

  /// No description provided for @vaultAddPhoto.
  ///
  /// In ar, this message translates to:
  /// **'ضيف صورة'**
  String get vaultAddPhoto;

  /// No description provided for @vaultPhotoTooBig.
  ///
  /// In ar, this message translates to:
  /// **'الصورة كبيرة. اختار واحدة أصغر.'**
  String get vaultPhotoTooBig;

  /// No description provided for @vaultSave.
  ///
  /// In ar, this message translates to:
  /// **'احفظ'**
  String get vaultSave;

  /// No description provided for @vaultDelete.
  ///
  /// In ar, this message translates to:
  /// **'امسح'**
  String get vaultDelete;

  /// No description provided for @vaultSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش. الحفظ محتاج اتصال.'**
  String get vaultSaveFailed;

  /// No description provided for @vaultNewCode.
  ///
  /// In ar, this message translates to:
  /// **'اعمل كود استرجاع جديد'**
  String get vaultNewCode;

  /// No description provided for @vaultNewCodeNote.
  ///
  /// In ar, this message translates to:
  /// **'الكود القديم بيبطّل يشتغل.'**
  String get vaultNewCodeNote;

  /// No description provided for @vaultSignOutUnsaved.
  ///
  /// In ar, this message translates to:
  /// **'لسه ماأكدتش إنك حفظت كود استرجاع خزنة العيلة. تسجيل الخروج بيمسح مفتاح الخزنة من الموبايل ده، ومن غير الكود أو موبايل تاني مسجّل ماتقدرش تفتحها تاني.'**
  String get vaultSignOutUnsaved;

  /// No description provided for @vaultSaveCopy.
  ///
  /// In ar, this message translates to:
  /// **'احفظ نسخة في خزنة العيلة'**
  String get vaultSaveCopy;

  /// No description provided for @vaultSaved.
  ///
  /// In ar, this message translates to:
  /// **'اتحفظت في خزنة العيلة.'**
  String get vaultSaved;

  /// No description provided for @vaultNeedsOpen.
  ///
  /// In ar, this message translates to:
  /// **'افتح خزنة العيلة الأول من الحساب.'**
  String get vaultNeedsOpen;

  /// No description provided for @vaultEmergencyKind.
  ///
  /// In ar, this message translates to:
  /// **'كارت طوارئ'**
  String get vaultEmergencyKind;

  /// No description provided for @acctMyDetails.
  ///
  /// In ar, this message translates to:
  /// **'بياناتي'**
  String get acctMyDetails;

  /// No description provided for @acctMyDetailsSub.
  ///
  /// In ar, this message translates to:
  /// **'الاسم والصورة والعيلة وأهدافي'**
  String get acctMyDetailsSub;

  /// No description provided for @acctSubscription.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراك والمحاولات'**
  String get acctSubscription;

  /// No description provided for @acctSubscriptionSub.
  ///
  /// In ar, this message translates to:
  /// **'باقتك ومميزاتك ومحاولاتك'**
  String get acctSubscriptionSub;

  /// No description provided for @acctNotifications.
  ///
  /// In ar, this message translates to:
  /// **'الإشعارات والأذونات'**
  String get acctNotifications;

  /// No description provided for @acctNotificationsSub.
  ///
  /// In ar, this message translates to:
  /// **'تنبيهات المساعد وبوت تليجرام'**
  String get acctNotificationsSub;

  /// No description provided for @acctPrivacy.
  ///
  /// In ar, this message translates to:
  /// **'الخصوصية والأمان'**
  String get acctPrivacy;

  /// No description provided for @acctPrivacySub.
  ///
  /// In ar, this message translates to:
  /// **'ما يعرفه زاد عنك وبياناتك وحذف الحساب'**
  String get acctPrivacySub;

  /// No description provided for @acctKnow.
  ///
  /// In ar, this message translates to:
  /// **'تعرّف على زاد'**
  String get acctKnow;

  /// No description provided for @acctKnowSub.
  ///
  /// In ar, this message translates to:
  /// **'فيديو الشرح والجولة'**
  String get acctKnowSub;

  /// No description provided for @acctSettingsSub.
  ///
  /// In ar, this message translates to:
  /// **'اللغة والمنطقة وشكل الرئيسية وغيرها'**
  String get acctSettingsSub;

  /// No description provided for @acctGroupGoals.
  ///
  /// In ar, this message translates to:
  /// **'أهدافي وإنجازاتي'**
  String get acctGroupGoals;

  /// No description provided for @acctGroupAlerts.
  ///
  /// In ar, this message translates to:
  /// **'التنبيهات'**
  String get acctGroupAlerts;

  /// No description provided for @acctGroupKnows.
  ///
  /// In ar, this message translates to:
  /// **'ما يعرفه زاد'**
  String get acctGroupKnows;

  /// No description provided for @acctGroupData.
  ///
  /// In ar, this message translates to:
  /// **'بياناتك'**
  String get acctGroupData;

  /// No description provided for @acctGroupLearn.
  ///
  /// In ar, this message translates to:
  /// **'شاهد وتعلّم'**
  String get acctGroupLearn;

  /// No description provided for @acctGroupHelp.
  ///
  /// In ar, this message translates to:
  /// **'المساعدة'**
  String get acctGroupHelp;

  /// No description provided for @acctGroupApp.
  ///
  /// In ar, this message translates to:
  /// **'التطبيق'**
  String get acctGroupApp;

  /// No description provided for @acctAllSettings.
  ///
  /// In ar, this message translates to:
  /// **'كل الإعدادات'**
  String get acctAllSettings;

  /// No description provided for @voiceBargeInMicOn.
  ///
  /// In ar, this message translates to:
  /// **'الميكروفون مفتوح: اتكلم وزاد هيسكت'**
  String get voiceBargeInMicOn;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'الأجهزة'**
  String get smartHomeChip;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'أجهزة البيت'**
  String get smartHomeTitle;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'اربط Home Assistant بتاعك عشان تتحكم في أجهزة البيت وإنت جوه البيت. العنوان والمفتاح بيتخزنوا على موبايلك بس، وماينزلوش لسيرفرات زاد.'**
  String get smartHomeIntro;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'عنوان Home Assistant'**
  String get smartHomeAddressLabel;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'مثال: http://192.168.1.10:8123'**
  String get smartHomeAddressHint;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'مفتاح الوصول الطويل'**
  String get smartHomeTokenLabel;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'اربط'**
  String get smartHomeConnect;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'بنتصل…'**
  String get smartHomeConnecting;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'العنوان مش مقبول. استخدم https، أو http لعنوان جوه بيتك بس (192.168… أو 10… أو اسم ينتهي بـ .local).'**
  String get smartHomeErrAddress;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'المفتاح مرفوض. اعمل مفتاح وصول طويل جديد من ملفك الشخصي في Home Assistant.'**
  String get smartHomeErrToken;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'مش قادر أوصل للجهاز. اتأكد إنك على شبكة البيت وإن العنوان صح.'**
  String get smartHomeErrUnreachable;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'جرّب تاني'**
  String get smartHomeRetry;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'افصل الربط'**
  String get smartHomeDisconnect;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أجهزة'**
  String get smartHomeEmptyTitle;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'مفيش أنوار ولا مفاتيح ولا مراوح ولا تكييف ولا ستاير ولا أقفال في Home Assistant بتاعك.'**
  String get smartHomeEmptyBody;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'الأنوار'**
  String get smartHomeKindLight;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'المفاتيح'**
  String get smartHomeKindSwitch;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'المراوح'**
  String get smartHomeKindFan;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'التكييف'**
  String get smartHomeKindClimate;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'الستاير'**
  String get smartHomeKindCover;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'الأقفال'**
  String get smartHomeKindLock;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'شغّال'**
  String get smartHomeStateOn;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'مطفي'**
  String get smartHomeStateOff;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'مش متاح'**
  String get smartHomeStateUnavailable;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'اقفل'**
  String get smartHomeLock;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'افتح القفل'**
  String get smartHomeUnlock;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'افتح'**
  String get smartHomeOpen;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'اقفل'**
  String get smartHomeClose;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'هتنفّذ «{action}» على «{name}». متأكد؟'**
  String smartHomeConfirmBody(String action, String name);

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'«{name}» ما ردّش على الأمر، وحالته لسه زي ما هي.'**
  String smartHomeNotConfirmed(String name);

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'المطلوب {temp}°'**
  String smartHomeTarget(String temp);

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'زوّد الحرارة'**
  String get smartHomeTempUp;

  /// Smart home (Home Assistant) screen.
  ///
  /// In ar, this message translates to:
  /// **'قلّل الحرارة'**
  String get smartHomeTempDown;

  /// No description provided for @prfGoalMetricOther.
  ///
  /// In ar, this message translates to:
  /// **'إزاي بنقيسه؟ (مثال: 500 كل شهر)'**
  String get prfGoalMetricOther;

  /// No description provided for @bankMarketUnverifiedNote.
  ///
  /// In ar, this message translates to:
  /// **'قراية رسايل البنك في بلدك لسه ما اتجرّبتش على رسايل بنوكه، فممكن تفوتها بعض الرسايل.'**
  String get bankMarketUnverifiedNote;

  /// No description provided for @familySendTitle.
  ///
  /// In ar, this message translates to:
  /// **'ابعت رسالة'**
  String get familySendTitle;

  /// No description provided for @familySendTo.
  ///
  /// In ar, this message translates to:
  /// **'لمين؟'**
  String get familySendTo;

  /// No description provided for @familySendToAll.
  ///
  /// In ar, this message translates to:
  /// **'العيلة كلها'**
  String get familySendToAll;

  /// No description provided for @familySendHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب رسالتك'**
  String get familySendHint;

  /// No description provided for @familySendNote.
  ///
  /// In ar, this message translates to:
  /// **'الرسالة بتظهر في شات العيلة لكل أفرادها.'**
  String get familySendNote;

  /// No description provided for @familySendAction.
  ///
  /// In ar, this message translates to:
  /// **'ابعت'**
  String get familySendAction;

  /// No description provided for @familySendDone.
  ///
  /// In ar, this message translates to:
  /// **'الرسالة وصلت شات العيلة'**
  String get familySendDone;

  /// No description provided for @familySendFailed.
  ///
  /// In ar, this message translates to:
  /// **'الرسالة ماتبعتتش. اتأكد من النت وجرّب تاني.'**
  String get familySendFailed;

  /// No description provided for @familyActivityTitle.
  ///
  /// In ar, this message translates to:
  /// **'اللي بيحصل'**
  String get familyActivityTitle;

  /// No description provided for @familyActivitySeeAll.
  ///
  /// In ar, this message translates to:
  /// **'شوف الكل'**
  String get familyActivitySeeAll;

  /// Family tab.
  ///
  /// In ar, this message translates to:
  /// **'{name} خلّص «{title}»'**
  String familyActivityChoreDone(String name, String title);

  /// Family tab.
  ///
  /// In ar, this message translates to:
  /// **'{name}: {text}'**
  String familyActivityMessage(String name, String text);

  /// No description provided for @familyActivityNow.
  ///
  /// In ar, this message translates to:
  /// **'دلوقتي'**
  String get familyActivityNow;

  /// No description provided for @familyNeedsTitle.
  ///
  /// In ar, this message translates to:
  /// **'العيلة محتاجاك'**
  String get familyNeedsTitle;

  /// Family tab.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{تصويت مفتوح مستنيك} =2{تصويتين مفتوحين} few{{count} تصويتات مفتوحة} other{{count} تصويت مفتوح}}'**
  String familyNeedsVotes(int count);

  /// No description provided for @familyGroupDaily.
  ///
  /// In ar, this message translates to:
  /// **'يوم العيلة'**
  String get familyGroupDaily;

  /// No description provided for @familyGroupHome.
  ///
  /// In ar, this message translates to:
  /// **'البيت'**
  String get familyGroupHome;

  /// No description provided for @familyGroupMoney.
  ///
  /// In ar, this message translates to:
  /// **'الفلوس والأولاد'**
  String get familyGroupMoney;

  /// No description provided for @familyGroupManage.
  ///
  /// In ar, this message translates to:
  /// **'الإدارة'**
  String get familyGroupManage;

  /// No description provided for @familyNoneInvite.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ عيلتك وادعي حد'**
  String get familyNoneInvite;

  /// No description provided for @familyNoneJoin.
  ///
  /// In ar, this message translates to:
  /// **'عندي كود دعوة'**
  String get familyNoneJoin;

  /// Lg9v budget card on Home.
  ///
  /// In ar, this message translates to:
  /// **'النهارده'**
  String get budgetCardToday;

  /// Lg9v budget card on Home.
  ///
  /// In ar, this message translates to:
  /// **'اتصرف'**
  String get budgetCardSpent;

  /// Lg9v budget card on Home.
  ///
  /// In ar, this message translates to:
  /// **'محجوز'**
  String get budgetCardReserved;

  /// Lg9v budget card on Home.
  ///
  /// In ar, this message translates to:
  /// **'يوم فاضل'**
  String get budgetCardDaysLeft;

  /// Lg9v budget card on Home.
  ///
  /// In ar, this message translates to:
  /// **'سجّل مصروف'**
  String get budgetCardLog;

  /// Lg9v budget card on Home.
  ///
  /// In ar, this message translates to:
  /// **'التفاصيل'**
  String get budgetCardDetails;

  /// No description provided for @allSectionsTitle.
  ///
  /// In ar, this message translates to:
  /// **'كل الأقسام'**
  String get allSectionsTitle;

  /// No description provided for @sectionGroupMoney.
  ///
  /// In ar, this message translates to:
  /// **'الفلوس'**
  String get sectionGroupMoney;

  /// No description provided for @sectionGroupKitchen.
  ///
  /// In ar, this message translates to:
  /// **'الأكل'**
  String get sectionGroupKitchen;

  /// No description provided for @sectionGroupShopping.
  ///
  /// In ar, this message translates to:
  /// **'التسوق'**
  String get sectionGroupShopping;

  /// No description provided for @sectionGroupHealth.
  ///
  /// In ar, this message translates to:
  /// **'الصحة'**
  String get sectionGroupHealth;

  /// No description provided for @sectionGroupFamily.
  ///
  /// In ar, this message translates to:
  /// **'العيلة'**
  String get sectionGroupFamily;

  /// No description provided for @sectionGroupHome.
  ///
  /// In ar, this message translates to:
  /// **'البيت'**
  String get sectionGroupHome;

  /// No description provided for @sectionGroupCalm.
  ///
  /// In ar, this message translates to:
  /// **'هدوء'**
  String get sectionGroupCalm;

  /// No description provided for @sectionGroupZad.
  ///
  /// In ar, this message translates to:
  /// **'زاد وحسابي'**
  String get sectionGroupZad;

  /// Tile on «كل الأقسام» that opens the bank-reading guide.
  ///
  /// In ar, this message translates to:
  /// **'ربط البنك'**
  String get sectionBankLink;

  /// Link on the empty pantry card that opens the shelf photo sheet
  ///
  /// In ar, this message translates to:
  /// **'أو صوّر رف المطبخ'**
  String get pantryStarterShelf;

  /// Accept a family request
  ///
  /// In ar, this message translates to:
  /// **'هعملها'**
  String get errandAccept;

  /// Decline a family request
  ///
  /// In ar, this message translates to:
  /// **'مش هقدر'**
  String get errandDecline;

  /// Report that the requested item was bought
  ///
  /// In ar, this message translates to:
  /// **'جبته'**
  String get errandBought;

  /// Approve paying from the house budget
  ///
  /// In ar, this message translates to:
  /// **'موافق'**
  String get errandApprove;

  /// Refuse paying from the house budget
  ///
  /// In ar, this message translates to:
  /// **'لأ'**
  String get errandReject;

  /// Status of a request nobody answered yet
  ///
  /// In ar, this message translates to:
  /// **'مستني رد'**
  String get errandStWaiting;

  /// Status of an accepted request
  ///
  /// In ar, this message translates to:
  /// **'هيجيبها'**
  String get errandStAccepted;

  /// Status of a request whose house money awaits approval
  ///
  /// In ar, this message translates to:
  /// **'مستني موافقة على فلوس البيت'**
  String get errandStAwaitApproval;

  /// Status of a bought request
  ///
  /// In ar, this message translates to:
  /// **'اتجاب ✓'**
  String get errandStDone;

  /// Status of a request everyone declined
  ///
  /// In ar, this message translates to:
  /// **'محدش قدر'**
  String get errandStDeclined;

  /// Status when the house budget payment was refused
  ///
  /// In ar, this message translates to:
  /// **'فلوس البيت اترفضت، ادفع من جيبك'**
  String get errandStApprovalDeclined;

  /// Approval card: what remains after the purchase and for how many days
  ///
  /// In ar, this message translates to:
  /// **'بعد الشرا يفضل {after} {currency} لـ{days} يوم'**
  String errandHeadroomLeft(String after, String currency, int days);

  /// Approval card: what remains after the purchase
  ///
  /// In ar, this message translates to:
  /// **'بعد الشرا يفضل {after} {currency}'**
  String errandHeadroomLeftNoDays(String after, String currency);

  /// Approval card: the purchase is more than what is available
  ///
  /// In ar, this message translates to:
  /// **'المبلغ ده أكتر من المتاح بـ{over} {currency}'**
  String errandHeadroomOver(String over, String currency);

  /// Approver line: who wants house money and how much
  ///
  /// In ar, this message translates to:
  /// **'{who} هيدفع {amount} من فلوس البيت'**
  String errandApproveAsk(String who, String amount);

  /// Amount field of the bought sheet
  ///
  /// In ar, this message translates to:
  /// **'المبلغ'**
  String get errandAmount;

  /// Item field of the bought sheet
  ///
  /// In ar, this message translates to:
  /// **'الصنف'**
  String get errandItem;

  /// Paid personally
  ///
  /// In ar, this message translates to:
  /// **'من جيبي'**
  String get errandOwn;

  /// Paid from the house budget
  ///
  /// In ar, this message translates to:
  /// **'من فلوس البيت'**
  String get errandHouse;

  /// Submit the bought sheet
  ///
  /// In ar, this message translates to:
  /// **'تأكيد'**
  String get errandSubmit;

  /// Shown when an errand action fails
  ///
  /// In ar, this message translates to:
  /// **'ماحصلش، جرّب تاني'**
  String get errandFailed;

  /// Runner: the item is not available
  ///
  /// In ar, this message translates to:
  /// **'مش لاقيه'**
  String get errandUnavailable;

  /// Optional alternative text
  ///
  /// In ar, this message translates to:
  /// **'بديل (لو فيه)'**
  String get errandAltHint;

  /// Status: alternative proposed
  ///
  /// In ar, this message translates to:
  /// **'مستني رده على البديل'**
  String get errandStAltProposed;

  /// Status: alternative accepted
  ///
  /// In ar, this message translates to:
  /// **'وافق على البديل، هيجيبه'**
  String get errandStAltAccepted;

  /// Status: closed, item not available
  ///
  /// In ar, this message translates to:
  /// **'مش موجود'**
  String get errandStUnavailable;

  /// Status: request expired
  ///
  /// In ar, this message translates to:
  /// **'محدش رد والطلب انتهى'**
  String get errandStExpired;

  /// Requester: the alternative the runner found
  ///
  /// In ar, this message translates to:
  /// **'لقى بدله: {alt}'**
  String errandAltAsk(String alt);

  /// Accept the alternative
  ///
  /// In ar, this message translates to:
  /// **'ماشي'**
  String get errandAltYes;

  /// Refuse the alternative
  ///
  /// In ar, this message translates to:
  /// **'لأ'**
  String get errandAltNo;

  /// Validation: amount
  ///
  /// In ar, this message translates to:
  /// **'اكتب مبلغ أكبر من صفر وأقل من مليون'**
  String get errandErrAmount;

  /// Validation: item
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسم الصنف'**
  String get errandErrItem;

  /// Reason no_house_money_holder
  ///
  /// In ar, this message translates to:
  /// **'مفيش حد مسؤول عن فلوس البيت، ادفع من جيبك'**
  String get errandErrNoHouseMoney;

  /// Reason not_accepted
  ///
  /// In ar, this message translates to:
  /// **'الطلب مش في مرحلة تسمح بكده دلوقتي'**
  String get errandErrNotAccepted;

  /// Reason minor
  ///
  /// In ar, this message translates to:
  /// **'ده مش متاح للأطفال'**
  String get errandErrMinor;

  /// Reasons store_down/purchase_failed
  ///
  /// In ar, this message translates to:
  /// **'الشرا ماكملش، مفيش حاجة اتخصمت، جرّب تاني'**
  String get errandErrStore;

  /// Reason invalid_input
  ///
  /// In ar, this message translates to:
  /// **'البيانات مش مظبوطة، راجعها'**
  String get errandErrInvalid;

  /// Reason not_found
  ///
  /// In ar, this message translates to:
  /// **'الطلب مابقاش موجود'**
  String get errandErrNotFound;

  /// Reason offline
  ///
  /// In ar, this message translates to:
  /// **'مفيش نت، جرّب تاني'**
  String get errandErrOffline;

  /// No description provided for @zadLookTitle.
  ///
  /// In ar, this message translates to:
  /// **'شكل زاد'**
  String get zadLookTitle;

  /// No description provided for @zadLookCalm.
  ///
  /// In ar, this message translates to:
  /// **'هادي'**
  String get zadLookCalm;

  /// No description provided for @zadLookLuxe.
  ///
  /// In ar, this message translates to:
  /// **'فاخر'**
  String get zadLookLuxe;

  /// No description provided for @zadLookLiving.
  ///
  /// In ar, this message translates to:
  /// **'بيت حي'**
  String get zadLookLiving;

  /// No description provided for @savedCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد وفّرلك الشهر ده'**
  String get savedCardTitle;

  /// No description provided for @savedReasonCheaperPrice.
  ///
  /// In ar, this message translates to:
  /// **'لقينا سعر أرخص'**
  String get savedReasonCheaperPrice;

  /// No description provided for @savedReasonAvoidedWaste.
  ///
  /// In ar, this message translates to:
  /// **'منعنا هدر'**
  String get savedReasonAvoidedWaste;

  /// No description provided for @savedReasonCancelledSub.
  ///
  /// In ar, this message translates to:
  /// **'اشتراك اتلغى'**
  String get savedReasonCancelledSub;

  /// No description provided for @savedReasonAvoidedDuplicate.
  ///
  /// In ar, this message translates to:
  /// **'منعنا تكرار'**
  String get savedReasonAvoidedDuplicate;

  /// No description provided for @calendarDiscloseTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد يقرا مواعيد تقويمك؟'**
  String get calendarDiscloseTitle;

  /// No description provided for @calendarDiscloseReads.
  ///
  /// In ar, this message translates to:
  /// **'بنقرا عناوين ومواعيد وأماكن مواعيد تقويمك لمدة ١٤ يوم قدام، ومش بنقرا أي حاجة غير كده.'**
  String get calendarDiscloseReads;

  /// No description provided for @calendarDiscloseSends.
  ///
  /// In ar, this message translates to:
  /// **'بتتبعت لسيرفر زاد عشان نفكّرك بيها وننبّهك لو في ميعادين على بعض.'**
  String get calendarDiscloseSends;

  /// No description provided for @calendarDiscloseNotShared.
  ///
  /// In ar, this message translates to:
  /// **'مابنشاركهاش مع حد.'**
  String get calendarDiscloseNotShared;

  /// No description provided for @calendarDiscloseOff.
  ///
  /// In ar, this message translates to:
  /// **'تقدر تقفلها في أي وقت، ولما تقفلها زاد بيمسح اللي نسخه.'**
  String get calendarDiscloseOff;

  /// No description provided for @permCalendarTitle.
  ///
  /// In ar, this message translates to:
  /// **'مواعيد التقويم'**
  String get permCalendarTitle;

  /// No description provided for @permCalendarWhy.
  ///
  /// In ar, this message translates to:
  /// **'عشان زاد يفكّرك بمواعيدك وينبّهك لو في ميعادين على بعض.'**
  String get permCalendarWhy;

  /// No description provided for @houseMapOnline.
  ///
  /// In ar, this message translates to:
  /// **'{count} متصل دلوقتي'**
  String houseMapOnline(int count);

  /// No description provided for @houseMapNoneOnline.
  ///
  /// In ar, this message translates to:
  /// **'مفيش حد متصل'**
  String get houseMapNoneOnline;

  /// No description provided for @houseMapOpenFamily.
  ///
  /// In ar, this message translates to:
  /// **'افتح العيلة'**
  String get houseMapOpenFamily;

  /// No description provided for @houseMapTasbih.
  ///
  /// In ar, this message translates to:
  /// **'سبّح شوية'**
  String get houseMapTasbih;

  /// No description provided for @houseNeedDoses.
  ///
  /// In ar, this message translates to:
  /// **'فيه {count} جرعة جه ميعادها'**
  String houseNeedDoses(int count);

  /// No description provided for @houseNeedKitchen.
  ///
  /// In ar, this message translates to:
  /// **'المطبخ ناقصه {count}'**
  String houseNeedKitchen(int count);

  /// No description provided for @houseNeedShopping.
  ///
  /// In ar, this message translates to:
  /// **'محتاجين نشتري {count}'**
  String houseNeedShopping(int count);

  /// No description provided for @houseNeedBudget.
  ///
  /// In ar, this message translates to:
  /// **'حدد ميزانية البيت'**
  String get houseNeedBudget;

  /// No description provided for @houseNeedGo.
  ///
  /// In ar, this message translates to:
  /// **'يلا نشوف'**
  String get houseNeedGo;

  /// No description provided for @houseMapNeedSomething.
  ///
  /// In ar, this message translates to:
  /// **'محتاج حاجة؟'**
  String get houseMapNeedSomething;

  /// No description provided for @houseMapAllGood.
  ///
  /// In ar, this message translates to:
  /// **'كله تمام'**
  String get houseMapAllGood;

  /// No description provided for @houseMapMissing.
  ///
  /// In ar, this message translates to:
  /// **'{count} ناقص'**
  String houseMapMissing(int count);

  /// No description provided for @houseMapItems.
  ///
  /// In ar, this message translates to:
  /// **'{count} عناصر'**
  String houseMapItems(int count);

  /// No description provided for @houseMapDoses.
  ///
  /// In ar, this message translates to:
  /// **'{count} جرعة'**
  String houseMapDoses(int count);

  /// No description provided for @houseMapNoDoseNow.
  ///
  /// In ar, this message translates to:
  /// **'مفيش جرعة دلوقتي'**
  String get houseMapNoDoseNow;

  /// No description provided for @houseMapSetBudget.
  ///
  /// In ar, this message translates to:
  /// **'حدد الميزانية'**
  String get houseMapSetBudget;

  /// No description provided for @houseMapOpenGarage.
  ///
  /// In ar, this message translates to:
  /// **'افتح الجراج'**
  String get houseMapOpenGarage;

  /// No description provided for @houseMapOffice.
  ///
  /// In ar, this message translates to:
  /// **'المكتب'**
  String get houseMapOffice;

  /// No description provided for @houseMapLivingRoom.
  ///
  /// In ar, this message translates to:
  /// **'الصالة'**
  String get houseMapLivingRoom;

  /// No description provided for @houseMapHealth.
  ///
  /// In ar, this message translates to:
  /// **'الصحة'**
  String get houseMapHealth;

  /// No description provided for @houseMapKitchen.
  ///
  /// In ar, this message translates to:
  /// **'المطبخ'**
  String get houseMapKitchen;

  /// No description provided for @houseMapShopping.
  ///
  /// In ar, this message translates to:
  /// **'التسوق'**
  String get houseMapShopping;

  /// No description provided for @houseMapGarage.
  ///
  /// In ar, this message translates to:
  /// **'الجراج'**
  String get houseMapGarage;

  /// No description provided for @houseMapGarden.
  ///
  /// In ar, this message translates to:
  /// **'الجنينة'**
  String get houseMapGarden;

  /// No description provided for @homeAllZadSections.
  ///
  /// In ar, this message translates to:
  /// **'كل أقسام زاد'**
  String get homeAllZadSections;

  /// No description provided for @homeMostUsed.
  ///
  /// In ar, this message translates to:
  /// **'بتستخدمهم كتير'**
  String get homeMostUsed;

  /// No description provided for @learnedConfirm.
  ///
  /// In ar, this message translates to:
  /// **'صح، سجّلها'**
  String get learnedConfirm;

  /// No description provided for @learnedReject.
  ///
  /// In ar, this message translates to:
  /// **'لأ، غلط'**
  String get learnedReject;

  /// No description provided for @learnedAnswerFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماتسجّلش ردك. جرّب تاني.'**
  String get learnedAnswerFailed;

  /// No description provided for @familyAskSomeone.
  ///
  /// In ar, this message translates to:
  /// **'اطلب من حد'**
  String get familyAskSomeone;

  /// No description provided for @familyAskStarter.
  ///
  /// In ar, this message translates to:
  /// **'محتاجين لبن، حد يجيبه وهو راجع'**
  String get familyAskStarter;

  /// No description provided for @familyRotateCode.
  ///
  /// In ar, this message translates to:
  /// **'غيّر كود العيلة'**
  String get familyRotateCode;

  /// No description provided for @familyRotateCodeBody.
  ///
  /// In ar, this message translates to:
  /// **'الكود القديم واللينك بتاعه هيبطلوا يشتغلوا. اللي في العيلة دلوقتي مش هيتأثروا.'**
  String get familyRotateCodeBody;

  /// No description provided for @familyRotateCodeDone.
  ///
  /// In ar, this message translates to:
  /// **'الكود اتغيّر. ابعت الجديد من «ادعي».'**
  String get familyRotateCodeDone;

  /// No description provided for @familyRotateCodeFailed.
  ///
  /// In ar, this message translates to:
  /// **'الكود ماتغيّرش. جرّب تاني.'**
  String get familyRotateCodeFailed;

  /// No description provided for @trashTitle.
  ///
  /// In ar, this message translates to:
  /// **'المحذوفات'**
  String get trashTitle;

  /// No description provided for @trashNote.
  ///
  /// In ar, this message translates to:
  /// **'أي حاجة بتتمسح بتفضل هنا ٣٠ يوم.'**
  String get trashNote;

  /// No description provided for @trashEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش حاجة اتمسحت في آخر ٣٠ يوم.'**
  String get trashEmpty;

  /// No description provided for @trashRestore.
  ///
  /// In ar, this message translates to:
  /// **'رجّعها'**
  String get trashRestore;

  /// No description provided for @trashRestored.
  ///
  /// In ar, this message translates to:
  /// **'رجعت مكانها.'**
  String get trashRestored;

  /// No description provided for @trashRestoreFailed.
  ///
  /// In ar, this message translates to:
  /// **'مارجعتش. جرّب تاني.'**
  String get trashRestoreFailed;

  /// No description provided for @trashKind.
  ///
  /// In ar, this message translates to:
  /// **'{table, select, zad_transactions{حركة فلوس} zad_inventory{صنف من المخزن} zad_pharmacy_items{دوا} zad_shopping_list{صنف من القايمة} zad_subscriptions{اشتراك} zad_debts{دين} zad_obligations{التزام} zad_maintenance_items{صيانة} zad_documents{مستند} zad_appointments{ميعاد} zad_category_budgets{ميزانية فئة} other{حاجة}}'**
  String trashKind(String table);

  /// No description provided for @weekCardTitle.
  ///
  /// In ar, this message translates to:
  /// **'أسبوعي مع زاد'**
  String get weekCardTitle;

  /// No description provided for @weekLess.
  ///
  /// In ar, this message translates to:
  /// **'صرفت أقل بـ{pct}٪ من الأسبوع اللي فات'**
  String weekLess(int pct);

  /// No description provided for @weekMore.
  ///
  /// In ar, this message translates to:
  /// **'صرفت أكتر بـ{pct}٪ من الأسبوع اللي فات'**
  String weekMore(int pct);

  /// No description provided for @weekSame.
  ///
  /// In ar, this message translates to:
  /// **'نفس صرف الأسبوع اللي فات'**
  String get weekSame;

  /// No description provided for @weekFirst.
  ///
  /// In ar, this message translates to:
  /// **'أول أسبوع مع زاد'**
  String get weekFirst;

  /// No description provided for @weekTop.
  ///
  /// In ar, this message translates to:
  /// **'أكتر حاجة صرفت عليها: {category}'**
  String weekTop(String category);

  /// No description provided for @weekShare.
  ///
  /// In ar, this message translates to:
  /// **'شارك أسبوعك'**
  String get weekShare;

  /// No description provided for @houseMoneyTitle.
  ///
  /// In ar, this message translates to:
  /// **'مين يدفع من فلوس البيت'**
  String get houseMoneyTitle;

  /// No description provided for @houseMoneyNote.
  ///
  /// In ar, this message translates to:
  /// **'لما حد يخلّص مشوار، اللي هنا بس يقدر يحسبه على فلوس البيت.'**
  String get houseMoneyNote;

  /// No description provided for @houseMoneySaved.
  ///
  /// In ar, this message translates to:
  /// **'اتحفظت.'**
  String get houseMoneySaved;

  /// No description provided for @houseMoneyFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماتحفظش. جرّب تاني.'**
  String get houseMoneyFailed;

  /// No description provided for @itemPrefTitle.
  ///
  /// In ar, this message translates to:
  /// **'ماركات بيتك'**
  String get itemPrefTitle;

  /// No description provided for @itemPrefEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش. قول لزاد مثلاً: «بنجيب لبن جهينة».'**
  String get itemPrefEmpty;

  /// No description provided for @itemPrefLine.
  ///
  /// In ar, this message translates to:
  /// **'{kind, select, preferred_brand{{item}: بتجيبوا {brand}} rejected_brand{{item}: مش عايزين {brand}} other{{item}: مرة وعدّت}}'**
  String itemPrefLine(String kind, String item, String brand);

  /// No description provided for @itemPrefClear.
  ///
  /// In ar, this message translates to:
  /// **'امسح'**
  String get itemPrefClear;

  /// No description provided for @itemPrefCleared.
  ///
  /// In ar, this message translates to:
  /// **'اتمسحت.'**
  String get itemPrefCleared;

  /// No description provided for @itemPrefClearFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماتمسحتش. جرّب تاني.'**
  String get itemPrefClearFailed;

  /// Shared name: Groceries
  ///
  /// In ar, this message translates to:
  /// **'البقالة'**
  String get txCatGrocery;

  /// Shared name: Restaurants
  ///
  /// In ar, this message translates to:
  /// **'المطاعم'**
  String get txCatRestaurants;

  /// Shared name: Transport
  ///
  /// In ar, this message translates to:
  /// **'المواصلات'**
  String get txCatTransport;

  /// Shared name: Fuel
  ///
  /// In ar, this message translates to:
  /// **'الوقود'**
  String get txCatFuel;

  /// Shared name: Bills
  ///
  /// In ar, this message translates to:
  /// **'الفواتير'**
  String get txCatBills;

  /// Shared name: Subscriptions
  ///
  /// In ar, this message translates to:
  /// **'الاشتراكات'**
  String get txCatSubscriptions;

  /// Shared name: Health
  ///
  /// In ar, this message translates to:
  /// **'الرعاية الصحية'**
  String get txCatHealth;

  /// Shared name: Education
  ///
  /// In ar, this message translates to:
  /// **'التعليم'**
  String get txCatEducation;

  /// Shared name: Entertainment
  ///
  /// In ar, this message translates to:
  /// **'الترفيه'**
  String get txCatFun;

  /// Shared name: Clothes
  ///
  /// In ar, this message translates to:
  /// **'الملابس'**
  String get txCatClothes;

  /// Shared name: Installments
  ///
  /// In ar, this message translates to:
  /// **'الأقساط'**
  String get txCatInstallments;

  /// Shared name: Other
  ///
  /// In ar, this message translates to:
  /// **'أخرى'**
  String get txCatOther;

  /// Shared name: Income
  ///
  /// In ar, this message translates to:
  /// **'دخل'**
  String get txCatIncome;

  /// Shared name: tablet
  ///
  /// In ar, this message translates to:
  /// **'قرص'**
  String get phUnitTablet;

  /// Shared name: capsule
  ///
  /// In ar, this message translates to:
  /// **'كبسولة'**
  String get phUnitCapsule;

  /// Shared name: ml
  ///
  /// In ar, this message translates to:
  /// **'مل'**
  String get phUnitMl;

  /// Shared name: spray
  ///
  /// In ar, this message translates to:
  /// **'بخاخ'**
  String get phUnitSpray;

  /// Shared name: drop
  ///
  /// In ar, this message translates to:
  /// **'نقطة'**
  String get phUnitDrop;

  /// Shared name: cream
  ///
  /// In ar, this message translates to:
  /// **'دهان'**
  String get phUnitCream;

  /// Shared name: sachet
  ///
  /// In ar, this message translates to:
  /// **'كيس'**
  String get phUnitSachet;

  /// Shared name: ampoule
  ///
  /// In ar, this message translates to:
  /// **'أمبول'**
  String get phUnitAmpoule;

  /// Shared name: box
  ///
  /// In ar, this message translates to:
  /// **'علبة'**
  String get phUnitBox;

  /// Shared name: Seed
  ///
  /// In ar, this message translates to:
  /// **'بذرة'**
  String get petStageSeed;

  /// Shared name: Sprout
  ///
  /// In ar, this message translates to:
  /// **'بُرعم'**
  String get petStageSprout;

  /// Shared name: Little one
  ///
  /// In ar, this message translates to:
  /// **'صغيّر'**
  String get petStageLittle;

  /// Shared name: Companion
  ///
  /// In ar, this message translates to:
  /// **'رفيق'**
  String get petStageCompanion;

  /// Shared name: Sage
  ///
  /// In ar, this message translates to:
  /// **'حكيم'**
  String get petStageSage;

  /// Shared name: Still in its shell, with big eyes.
  ///
  /// In ar, this message translates to:
  /// **'لسه في قشرته، وعينيه كبيرة.'**
  String get petStageSeedLine;

  /// Shared name: Out of the shell, with two little hands.
  ///
  /// In ar, this message translates to:
  /// **'خرج من القشرة وطلع له إيدين.'**
  String get petStageSproutLine;

  /// Shared name: It has feet now and can wear everything.
  ///
  /// In ar, this message translates to:
  /// **'طلع له رجلين، وبقى يلبس كل حاجة.'**
  String get petStageLittleLine;

  /// Shared name: A soft light around it, and it dances when you are happy.
  ///
  /// In ar, this message translates to:
  /// **'هالة نور حواليه، وبيرقص لما تفرح.'**
  String get petStageCompanionLine;

  /// Shared name: A gold halo, with stars circling it.
  ///
  /// In ar, this message translates to:
  /// **'هالة دهب ونجوم بتلف حواليه.'**
  String get petStageSageLine;

  /// Shared name: calm
  ///
  /// In ar, this message translates to:
  /// **'هادئ'**
  String get petMoodIdle;

  /// Shared name: listening
  ///
  /// In ar, this message translates to:
  /// **'بيسمع'**
  String get petMoodListening;

  /// Shared name: thinking
  ///
  /// In ar, this message translates to:
  /// **'بيفكر'**
  String get petMoodFocused;

  /// Shared name: speaking
  ///
  /// In ar, this message translates to:
  /// **'بيتكلم'**
  String get petMoodSpeaking;

  /// Shared name: happy
  ///
  /// In ar, this message translates to:
  /// **'مبسوط'**
  String get petMoodHappy;

  /// Shared name: alert
  ///
  /// In ar, this message translates to:
  /// **'تنبيه'**
  String get petMoodAlert;

  /// Shared name: celebrating
  ///
  /// In ar, this message translates to:
  /// **'بيحتفل'**
  String get petMoodCelebrating;

  /// Shared name: sad
  ///
  /// In ar, this message translates to:
  /// **'زعلان'**
  String get petMoodSad;

  /// Shared name: hungry
  ///
  /// In ar, this message translates to:
  /// **'جعان'**
  String get petMoodHungry;

  /// Shared name: thirsty
  ///
  /// In ar, this message translates to:
  /// **'عطشان'**
  String get petMoodThirsty;

  /// Shared name: sleepy
  ///
  /// In ar, this message translates to:
  /// **'نعسان'**
  String get petMoodSleepy;

  /// Shared name: Saved ✓ but I am already full
  ///
  /// In ar, this message translates to:
  /// **'اتسجّل ✓ بس أنا شبعان خلاص'**
  String get petLoggedFull;

  /// Shared name: Saved ✓ Yum!
  ///
  /// In ar, this message translates to:
  /// **'اتسجّل ✓ يمّ يمّ!'**
  String get petLoggedYum;

  /// Shared name: {name} — {mood}. Tap to feed it and give it water
  ///
  /// In ar, this message translates to:
  /// **'{name} — {mood}. اضغط علشان تأكّله وتسقيه'**
  String petCareSemantics(String name, String mood);

  /// Shared name: {n, plural, =1{1 day of care} other{{n} days of care}}
  ///
  /// In ar, this message translates to:
  /// **'{n, plural, =1{يوم رعاية} =2{يومين رعاية} few{{n} أيام رعاية} other{{n} يوم رعاية}}'**
  String petCareStreak(int n);

  /// Shared name: Food
  ///
  /// In ar, this message translates to:
  /// **'الشبع'**
  String get petMeterFood;

  /// Shared name: Water
  ///
  /// In ar, this message translates to:
  /// **'الريّ'**
  String get petMeterWater;

  /// Shared name: Happiness
  ///
  /// In ar, this message translates to:
  /// **'السعادة'**
  String get petMeterJoy;

  /// Shared name: Tap {name} to pat it
  ///
  /// In ar, this message translates to:
  /// **'اضغط على {name} علشان تدلّعه'**
  String petPatHint(String name);

  /// Shared name: Feed
  ///
  /// In ar, this message translates to:
  /// **'أكّله'**
  String get petFeed;

  /// Shared name: Give water
  ///
  /// In ar, this message translates to:
  /// **'اسقيه'**
  String get petWater;

  /// Shared name: Companion studio
  ///
  /// In ar, this message translates to:
  /// **'استوديو الرفيق'**
  String get petStudio;

  /// Shared name: I missed you!
  ///
  /// In ar, this message translates to:
  /// **'وحشتني!'**
  String get petMissedYou;

  /// Shared name: {name} was asleep, waiting for you…
  ///
  /// In ar, this message translates to:
  /// **'{name} كان نايم مستنيك…'**
  String petWasAsleep(String name);

  /// Shared name: I brought you {n} seeds for coming back. Let’s go on together!
  ///
  /// In ar, this message translates to:
  /// **'جبت لك {n} بذرة هدية رجوعك. يلا نكمّل سوا!'**
  String petWelcomeSeeds(int n);

  /// Shared name: Let’s go on together!
  ///
  /// In ar, this message translates to:
  /// **'يلا نكمّل سوا!'**
  String get petGoOn;

  /// Shared name: You were away {n} days, so it fell asleep under the blanket. Tap it to wake it.
  ///
  /// In ar, this message translates to:
  /// **'بقالك {n} أيام مش هنا، فنام تحت البطانية. دوس عليه يصحى.'**
  String petAwayDays(int n);

  /// Shared name: Tap it to wake it.
  ///
  /// In ar, this message translates to:
  /// **'دوس عليه يصحى.'**
  String get petTapWake;

  /// Shared name: Let’s go
  ///
  /// In ar, this message translates to:
  /// **'يلا بينا'**
  String get petLetsGo;

  /// Shared name: Wake it
  ///
  /// In ar, this message translates to:
  /// **'صحّيه'**
  String get petWakeUp;

  /// Shared name: {name} grew! Now: {stage}
  ///
  /// In ar, this message translates to:
  /// **'{name} كبر! بقى {stage}'**
  String petGrew(String name, String stage);

  /// Shared name: {name} is changing…
  ///
  /// In ar, this message translates to:
  /// **'{name} بيتحوّل…'**
  String petChanging(String name);

  /// Shared name: Level {n}!
  ///
  /// In ar, this message translates to:
  /// **'لفل {n}!'**
  String petLevel(int n);

  /// Shared name: Wait… something is happening!
  ///
  /// In ar, this message translates to:
  /// **'استنى… فيه حاجة بتحصل!'**
  String get petWait;

  /// Shared name: Everything you logged helped {name} grow.
  ///
  /// In ar, this message translates to:
  /// **'كل حاجة سجّلتها كبّرت {name}.'**
  String petLevelBody(String name);

  /// Shared name: Wonderful!
  ///
  /// In ar, this message translates to:
  /// **'يا سلام!'**
  String get petWow;

  /// No description provided for @alarmSetCta.
  ///
  /// In ar, this message translates to:
  /// **'اظبط منبّه'**
  String get alarmSetCta;

  /// No description provided for @alarmLabelTitle.
  ///
  /// In ar, this message translates to:
  /// **'المنبّه ده لإيه؟'**
  String get alarmLabelTitle;

  /// No description provided for @alarmLabelHint.
  ///
  /// In ar, this message translates to:
  /// **'مثلاً: صلاة الفجر'**
  String get alarmLabelHint;

  /// No description provided for @alarmSetDone.
  ///
  /// In ar, this message translates to:
  /// **'المنبّه اتظبط الساعة {time} في تطبيق الساعة.'**
  String alarmSetDone(String time);

  /// No description provided for @alarmSetFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرتش أظبط المنبّه. اظبطه من تطبيق الساعة.'**
  String get alarmSetFailed;

  /// No description provided for @scanOpenCamera.
  ///
  /// In ar, this message translates to:
  /// **'افتح الكاميرا'**
  String get scanOpenCamera;

  /// No description provided for @scanFromGallery.
  ///
  /// In ar, this message translates to:
  /// **'اختار من الصور'**
  String get scanFromGallery;

  /// No description provided for @scanAgain.
  ///
  /// In ar, this message translates to:
  /// **'صوّر تاني'**
  String get scanAgain;

  /// No description provided for @scanOtherPhoto.
  ///
  /// In ar, this message translates to:
  /// **'اختار صورة تانية'**
  String get scanOtherPhoto;

  /// No description provided for @docScanRxUnreadable.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أقرا الروشتة'**
  String get docScanRxUnreadable;

  /// No description provided for @docScanTableUnreadable.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أقرا الجدول'**
  String get docScanTableUnreadable;

  /// No description provided for @docScanUnreadableHint.
  ///
  /// In ar, this message translates to:
  /// **'صوّر الورقة كلها قريب، من غير لمعة وفي إضاءة كويسة.'**
  String get docScanUnreadableHint;

  /// No description provided for @docScanFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أكمّل'**
  String get docScanFailed;

  /// No description provided for @docScanFailedHint.
  ///
  /// In ar, this message translates to:
  /// **'النت أو السيرفر — جرب تاني كمان شوية.'**
  String get docScanFailedHint;

  /// No description provided for @docScanRxTitle.
  ///
  /// In ar, this message translates to:
  /// **'صوّر الروشتة'**
  String get docScanRxTitle;

  /// No description provided for @docScanTableTitle.
  ///
  /// In ar, this message translates to:
  /// **'صوّر جدول الحصص'**
  String get docScanTableTitle;

  /// No description provided for @docScanRxLine.
  ///
  /// In ar, this message translates to:
  /// **'هنقل الأدوية والجرعات زي ما هي مكتوبة، وتراجعها قبل ما تدخل الصيدلية بمواعيدها.'**
  String get docScanRxLine;

  /// No description provided for @docScanTableLine.
  ///
  /// In ar, this message translates to:
  /// **'هقرا الأيام والحصص، وتراجعها قبل ما أحفظها — وبالليل أفكّرك بشنطة بكرة.'**
  String get docScanTableLine;

  /// No description provided for @docScanReading.
  ///
  /// In ar, this message translates to:
  /// **'بقرا الورقة…'**
  String get docScanReading;

  /// No description provided for @docScanRxFound.
  ///
  /// In ar, this message translates to:
  /// **'لقيت {n} دوا'**
  String docScanRxFound(int n);

  /// No description provided for @docScanRxNote.
  ///
  /// In ar, this message translates to:
  /// **'زاد بينقل اللي مكتوب في الروشتة بس — راجع الجرعات والمواعيد مع الصيدلي أو الدكتور.'**
  String get docScanRxNote;

  /// No description provided for @docScanRxWho.
  ///
  /// In ar, this message translates to:
  /// **'الروشتة لمين؟'**
  String get docScanRxWho;

  /// No description provided for @docScanRxWhoPrinted.
  ///
  /// In ar, this message translates to:
  /// **'مكتوب عليها: {name} — فاضي = ليك'**
  String docScanRxWhoPrinted(String name);

  /// No description provided for @docScanRxWhoEmpty.
  ///
  /// In ar, this message translates to:
  /// **'فاضي = ليك'**
  String get docScanRxWhoEmpty;

  /// No description provided for @docScanRxSave.
  ///
  /// In ar, this message translates to:
  /// **'ضيف للصيدلية ({n})'**
  String docScanRxSave(int n);

  /// No description provided for @docScanTableFound.
  ///
  /// In ar, this message translates to:
  /// **'جدول {n} أيام'**
  String docScanTableFound(int n);

  /// No description provided for @docScanTableWho.
  ///
  /// In ar, this message translates to:
  /// **'الجدول ده لمين؟'**
  String get docScanTableWho;

  /// No description provided for @docScanTableClass.
  ///
  /// In ar, this message translates to:
  /// **'فصل {name}'**
  String docScanTableClass(String name);

  /// No description provided for @docScanChildName.
  ///
  /// In ar, this message translates to:
  /// **'اسم الطفل'**
  String get docScanChildName;

  /// No description provided for @docScanNameFirst.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسمه الأول'**
  String get docScanNameFirst;

  /// No description provided for @docScanTableSave.
  ///
  /// In ar, this message translates to:
  /// **'احفظ جدول {name}'**
  String docScanTableSave(String name);

  /// No description provided for @docScanRxSaved.
  ///
  /// In ar, this message translates to:
  /// **'اتضاف {n} دوا للصيدلية بمواعيدهم.'**
  String docScanRxSaved(int n);

  /// No description provided for @docScanRxNotSaved.
  ///
  /// In ar, this message translates to:
  /// **'مااتضافش حاجة — راجع الصيدلية وضيف بإيدك.'**
  String get docScanRxNotSaved;

  /// No description provided for @docScanTableSaved.
  ///
  /// In ar, this message translates to:
  /// **'اتحفظ الجدول ({n} حصة) — هفكّرك بشنطة بكرة بالليل.'**
  String docScanTableSaved(int n);

  /// No description provided for @docScanTableNotSaved.
  ///
  /// In ar, this message translates to:
  /// **'مااتحفظش الجدول — جرب تاني.'**
  String get docScanTableNotSaved;

  /// No description provided for @photoScanNoItems.
  ///
  /// In ar, this message translates to:
  /// **'مالقيتش أصناف في الصورة'**
  String get photoScanNoItems;

  /// No description provided for @photoScanBoxUnreadable.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أقرا العلبة'**
  String get photoScanBoxUnreadable;

  /// No description provided for @photoScanNoItemsHint.
  ///
  /// In ar, this message translates to:
  /// **'قرّب أكتر وخلّي الأصناف والكلام اللي عليها باين، والإضاءة كويسة.'**
  String get photoScanNoItemsHint;

  /// No description provided for @photoScanBoxHint.
  ///
  /// In ar, this message translates to:
  /// **'صوّر وش العلبة اللي عليه اسم الدواء، قريب ومن غير لمعة.'**
  String get photoScanBoxHint;

  /// No description provided for @photoScanNoServer.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أوصل للسيرفر'**
  String get photoScanNoServer;

  /// No description provided for @photoScanNoServerHint.
  ///
  /// In ar, this message translates to:
  /// **'جرب تاني لما النت يرجع.'**
  String get photoScanNoServerHint;

  /// No description provided for @photoScanPantryTitle.
  ///
  /// In ar, this message translates to:
  /// **'صوّر المخزن'**
  String get photoScanPantryTitle;

  /// No description provided for @photoScanBoxTitle.
  ///
  /// In ar, this message translates to:
  /// **'صوّر علبة الدواء'**
  String get photoScanBoxTitle;

  /// No description provided for @photoScanPantryLine.
  ///
  /// In ar, this message translates to:
  /// **'الرف أو التلاجة أو شنطة المشتريات — هقرا الأصناف وكمياتها، وأوريهالك تختار منها قبل ما تدخل المخزن.'**
  String get photoScanPantryLine;

  /// No description provided for @photoScanBoxLine.
  ///
  /// In ar, this message translates to:
  /// **'هقرا الاسم والعدد والجرعة والانتهاء، وأفتحلك فورم الإضافة متعبّي تراجعه قبل الحفظ.'**
  String get photoScanBoxLine;

  /// No description provided for @photoScanReading.
  ///
  /// In ar, this message translates to:
  /// **'بقرا الصورة…'**
  String get photoScanReading;

  /// No description provided for @photoScanFound.
  ///
  /// In ar, this message translates to:
  /// **'لقيت {n} صنف'**
  String photoScanFound(int n);

  /// No description provided for @photoScanFoundLine.
  ///
  /// In ar, this message translates to:
  /// **'شيل علامة أي حاجة غلط. اللي موجود هتزيد كميته، واللي في قايمة المشتريات هيتشال منها.'**
  String get photoScanFoundLine;

  /// No description provided for @photoScanSave.
  ///
  /// In ar, this message translates to:
  /// **'ضيف للمخزن ({n})'**
  String photoScanSave(int n);

  /// No description provided for @photoScanPartial.
  ///
  /// In ar, this message translates to:
  /// **'الأصناف مادخلتش المخزن كلها — راجع المخزن وضيف الناقص بإيدك.'**
  String get photoScanPartial;

  /// No description provided for @photoScanAdded.
  ///
  /// In ar, this message translates to:
  /// **'{n} جديد'**
  String photoScanAdded(int n);

  /// No description provided for @photoScanTopped.
  ///
  /// In ar, this message translates to:
  /// **'{n} زادت كميته'**
  String photoScanTopped(int n);

  /// No description provided for @photoScanTicked.
  ///
  /// In ar, this message translates to:
  /// **'{n} اتشال من المشتريات'**
  String photoScanTicked(int n);

  /// No description provided for @photoScanDone.
  ///
  /// In ar, this message translates to:
  /// **'المخزن: {what}.'**
  String photoScanDone(String what);

  /// No description provided for @docStatusExpired.
  ///
  /// In ar, this message translates to:
  /// **'منتهي من {n} يوم'**
  String docStatusExpired(int n);

  /// No description provided for @docStatusToday.
  ///
  /// In ar, this message translates to:
  /// **'بينتهي النهارده'**
  String get docStatusToday;

  /// No description provided for @docStatusIn.
  ///
  /// In ar, this message translates to:
  /// **'خلال {n} يوم'**
  String docStatusIn(int n);

  /// No description provided for @docStatusValid.
  ///
  /// In ar, this message translates to:
  /// **'ساري'**
  String get docStatusValid;

  /// No description provided for @docExpiry.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الانتهاء'**
  String get docExpiry;

  /// No description provided for @docAddTitle.
  ///
  /// In ar, this message translates to:
  /// **'إضافة مستند'**
  String get docAddTitle;

  /// No description provided for @docEditTitle.
  ///
  /// In ar, this message translates to:
  /// **'تعديل المستند'**
  String get docEditTitle;

  /// No description provided for @docName.
  ///
  /// In ar, this message translates to:
  /// **'اسم المستند'**
  String get docName;

  /// No description provided for @docNameHint.
  ///
  /// In ar, this message translates to:
  /// **'كارنيه النادي'**
  String get docNameHint;

  /// No description provided for @docWhose.
  ///
  /// In ar, this message translates to:
  /// **'لمين؟'**
  String get docWhose;

  /// No description provided for @docWhoseHint.
  ///
  /// In ar, this message translates to:
  /// **'فاضي لو بتاعك'**
  String get docWhoseHint;

  /// No description provided for @docExpiresOn.
  ///
  /// In ar, this message translates to:
  /// **'بينتهي {date}'**
  String docExpiresOn(String date);

  /// No description provided for @docMissingBoth.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسم المستند واختار تاريخ انتهائه.'**
  String get docMissingBoth;

  /// No description provided for @docMissingDate.
  ///
  /// In ar, this message translates to:
  /// **'اختار تاريخ الانتهاء.'**
  String get docMissingDate;

  /// No description provided for @maintAddTitle.
  ///
  /// In ar, this message translates to:
  /// **'إضافة جهاز'**
  String get maintAddTitle;

  /// No description provided for @maintName.
  ///
  /// In ar, this message translates to:
  /// **'اسم الجهاز'**
  String get maintName;

  /// No description provided for @maintBought.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الشراء (YYYY-MM-DD)'**
  String get maintBought;

  /// No description provided for @maintWarrantyDate.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ انتهاء الضمان (YYYY-MM-DD)'**
  String get maintWarrantyDate;

  /// No description provided for @maintEvery.
  ///
  /// In ar, this message translates to:
  /// **'دورة الصيانة (كل كام يوم)'**
  String get maintEvery;

  /// No description provided for @maintCost.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ ({currency})'**
  String maintCost(String currency);

  /// No description provided for @maintCategory.
  ///
  /// In ar, this message translates to:
  /// **'التصنيف'**
  String get maintCategory;

  /// No description provided for @maintCat.
  ///
  /// In ar, this message translates to:
  /// **'{cat, select, ac{تكييف} heater{سخان} washer{غسالة} car{سيارة} filter{فلتر مياه} other{عام}}'**
  String maintCat(String cat);

  /// No description provided for @techCallNumber.
  ///
  /// In ar, this message translates to:
  /// **'اتصل على {phone}'**
  String techCallNumber(String phone);

  /// No description provided for @techLoadFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجيب القايمة'**
  String get techLoadFailed;

  /// No description provided for @techLoadFailedHint.
  ///
  /// In ar, this message translates to:
  /// **'اتأكد من النت وافتحها تاني.'**
  String get techLoadFailedHint;

  /// No description provided for @techEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش فنيين لسه'**
  String get techEmpty;

  /// No description provided for @techEmptyHint.
  ///
  /// In ar, this message translates to:
  /// **'ضيف السباك والكهربائي اللي بتثق فيهم — وقت الطوارئ هيبقوا قدامك بنقرة من الشات.'**
  String get techEmptyHint;

  /// No description provided for @techCall.
  ///
  /// In ar, this message translates to:
  /// **'اتصل بـ{name}'**
  String techCall(String name);

  /// No description provided for @techAdd.
  ///
  /// In ar, this message translates to:
  /// **'ضيف فني'**
  String get techAdd;

  /// No description provided for @techSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماتسجلش — يمكن الرقم ده متسجل قبل كده. جرّب تاني.'**
  String get techSaveFailed;

  /// No description provided for @techNew.
  ///
  /// In ar, this message translates to:
  /// **'فني جديد'**
  String get techNew;

  /// No description provided for @techName.
  ///
  /// In ar, this message translates to:
  /// **'الاسم'**
  String get techName;

  /// No description provided for @techPhone.
  ///
  /// In ar, this message translates to:
  /// **'الرقم'**
  String get techPhone;

  /// No description provided for @techNote.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة (اختياري)'**
  String get techNote;

  /// No description provided for @techNoteHint.
  ///
  /// In ar, this message translates to:
  /// **'بييجي بالليل، شاطر في السخانات…'**
  String get techNoteHint;

  /// No description provided for @techTrade.
  ///
  /// In ar, this message translates to:
  /// **'{trade, select, plumber{سباك} electrician{كهربائي} gas{فني غاز} ac{تكييف} carpenter{نجار} locksmith{كوالين ومفاتيح} appliances{أجهزة} other{تاني}}'**
  String techTrade(String trade);

  /// No description provided for @gasSafetyLine.
  ///
  /// In ar, this message translates to:
  /// **'ريحة غاز؟ اقفل المحبس وافتح الشبابيك وماتشغّلش ولا تطفّي أي كهربا — وبعدين اتصل.'**
  String get gasSafetyLine;

  /// No description provided for @docKind.
  ///
  /// In ar, this message translates to:
  /// **'{kind, select, passport{جواز السفر} national_id{البطاقة الشخصية} residence{الإقامة} driving_license{رخصة القيادة} vehicle_license{رخصة العربية} other{مستند تاني}}'**
  String docKind(String kind);

  /// No description provided for @bankCardAskTitle.
  ///
  /// In ar, this message translates to:
  /// **'خلّي زاد يقرا رسايل البنك'**
  String get bankCardAskTitle;

  /// No description provided for @bankCardAskBody.
  ///
  /// In ar, this message translates to:
  /// **'لما تسمح لزاد يشوف الإشعارات، هيسجّل مصاريفك من رسايل البنك من غير ما تكتب حاجة. زاد بيقرا الإشعار بس — مش بيبعت ولا بيكتب رسايل.'**
  String get bankCardAskBody;

  /// No description provided for @bankCardOpenSettings.
  ///
  /// In ar, this message translates to:
  /// **'افتح الإعدادات'**
  String get bankCardOpenSettings;

  /// No description provided for @bankCardStalledTitle.
  ///
  /// In ar, this message translates to:
  /// **'زاد بطّل يشوف رسايل البنك'**
  String get bankCardStalledTitle;

  /// No description provided for @bankCardStalledBody.
  ///
  /// In ar, this message translates to:
  /// **'من يومين أو أكتر ماوصلش ولا إشعار، يعني أندرويد وقّف الخدمة. اقفل السماح لزاد وافتحه تاني من الإعدادات، والمصاريف هترجع تتسجّل لوحدها.'**
  String get bankCardStalledBody;

  /// No description provided for @bankCardRecheck.
  ///
  /// In ar, this message translates to:
  /// **'تحقق تاني'**
  String get bankCardRecheck;

  /// No description provided for @bankKeepAlways.
  ///
  /// In ar, this message translates to:
  /// **'خلّي زاد شغال على طول'**
  String get bankKeepAlways;

  /// No description provided for @bankKeepTitle.
  ///
  /// In ar, this message translates to:
  /// **'خلّي زاد شغال'**
  String get bankKeepTitle;

  /// No description provided for @bankGuideTitle.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل قراءة إشعارات البنك'**
  String get bankGuideTitle;

  /// No description provided for @bankGuideIntro.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيقرا إشعار البنك عشان يسجّل مصروفك لوحده. أندرويد مابيسمحش لأي تطبيق يطلب الإذن ده، فلازم تفعّله بإيدك مرة واحدة.'**
  String get bankGuideIntro;

  /// No description provided for @bankGuideStep1.
  ///
  /// In ar, this message translates to:
  /// **'افتح إذن قراءة الإشعارات واضغط على «زاد»'**
  String get bankGuideStep1;

  /// No description provided for @bankGuideStep1Restricted.
  ///
  /// In ar, this message translates to:
  /// **'لو ظهرتلك رسالة «إعداد مقيَّد» أو المفتاح رمادي، دوس «حسناً» وكمّل الخطوة ٢.'**
  String get bankGuideStep1Restricted;

  /// No description provided for @bankGuideStep1Plain.
  ///
  /// In ar, this message translates to:
  /// **'فعّل «زاد — قراءة إشعارات البنك» وارجع هنا.'**
  String get bankGuideStep1Plain;

  /// No description provided for @bankGuideOpenAccess.
  ///
  /// In ar, this message translates to:
  /// **'افتح الإذن'**
  String get bankGuideOpenAccess;

  /// No description provided for @bankGuideStep2.
  ///
  /// In ar, this message translates to:
  /// **'اسمح بالإعدادات المقيدة'**
  String get bankGuideStep2;

  /// No description provided for @bankGuideStep2Body.
  ///
  /// In ar, this message translates to:
  /// **'من «معلومات التطبيق» دوس ⋮ فوق، واختار «السماح بالإعدادات المقيدة»، وأكّد برقمك السري. الخطوة دي مطلوبة لأن زاد متثبت من ملف مش من المتجر.'**
  String get bankGuideStep2Body;

  /// No description provided for @bankGuideOpenInfo.
  ///
  /// In ar, this message translates to:
  /// **'افتح معلومات التطبيق'**
  String get bankGuideOpenInfo;

  /// No description provided for @bankGuideStep3.
  ///
  /// In ar, this message translates to:
  /// **'ارجع للإذن وفعّله'**
  String get bankGuideStep3;

  /// No description provided for @bankGuideStep3Body.
  ///
  /// In ar, this message translates to:
  /// **'المفتاح هيبقى شغال دلوقتي. فعّل «زاد — قراءة إشعارات البنك» وارجع هنا.'**
  String get bankGuideStep3Body;

  /// No description provided for @bankGuideOnlyReads.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيقرا الإشعار بس عشان يسجّل المصروف — مابيبعتش رسايل ولا بيكتب حاجة.'**
  String get bankGuideOnlyReads;

  /// No description provided for @bankGuideSketch.
  ///
  /// In ar, this message translates to:
  /// **'رسم لشاشة معلومات التطبيق، والقائمة مفتوحة من ⋮ وعليها «السماح بالإعدادات المقيدة»'**
  String get bankGuideSketch;

  /// No description provided for @bankGuideAppInfo.
  ///
  /// In ar, this message translates to:
  /// **'معلومات التطبيق'**
  String get bankGuideAppInfo;

  /// No description provided for @bankGuideMenuUninstall.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء التثبيت للكل'**
  String get bankGuideMenuUninstall;

  /// No description provided for @bankGuideMenuAllow.
  ///
  /// In ar, this message translates to:
  /// **'السماح بالإعدادات المقيدة'**
  String get bankGuideMenuAllow;

  /// No description provided for @bankBatteryTitle.
  ///
  /// In ar, this message translates to:
  /// **'عشان القراءة ماتقفش لوحدها'**
  String get bankBatteryTitle;

  /// No description provided for @bankBatteryBody.
  ///
  /// In ar, this message translates to:
  /// **'أجهزة شاومي وأوبو وريلمي وسامسونج بتقفل التطبيقات وتسحب الإذن لتوفير البطارية. من «معلومات التطبيق ← البطارية» اختار «بدون قيود»، ولو فيه «تشغيل تلقائي» فعّله.'**
  String get bankBatteryBody;

  /// No description provided for @bankGuideDone.
  ///
  /// In ar, this message translates to:
  /// **'تمام، زاد بيقرا إشعارات البنك دلوقتي'**
  String get bankGuideDone;

  /// No description provided for @bankGuideDoneBody.
  ///
  /// In ar, this message translates to:
  /// **'أي خصم أو إيداع يوصلك هيتسجّل لوحده، ولو مش متأكد منه هيسألك.'**
  String get bankGuideDoneBody;

  /// No description provided for @bankGuideBack.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get bankGuideBack;

  /// No description provided for @stuckTitle.
  ///
  /// In ar, this message translates to:
  /// **'إشعار ما وصلش لزاد'**
  String get stuckTitle;

  /// No description provided for @stuckWithAmount.
  ///
  /// In ar, this message translates to:
  /// **'وصل إشعار بمبلغ {amount} ({title}) بس ما قدرناش نوصّله. أسجّله؟'**
  String stuckWithAmount(String amount, String title);

  /// No description provided for @stuckNoAmount.
  ///
  /// In ar, this message translates to:
  /// **'وصل إشعار ({title}) وما قدرناش نقرا مبلغ منه. راجعه وضيفه يدوي لو معاملة.'**
  String stuckNoAmount(String title);

  /// No description provided for @affAltTitle.
  ///
  /// In ar, this message translates to:
  /// **'اقتراح: بديل من أمازون'**
  String get affAltTitle;

  /// No description provided for @affClicks.
  ///
  /// In ar, this message translates to:
  /// **'زاد سجّل {n} نقرة على ترشيحات أمازون'**
  String affClicks(int n);

  /// No description provided for @affStop.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف الترشيحات'**
  String get affStop;

  /// No description provided for @affConsentTitle.
  ///
  /// In ar, this message translates to:
  /// **'ترشيحات الشراء من أمازون'**
  String get affConsentTitle;

  /// No description provided for @affConsentBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيقترح عليك منتجات من أمازون تناسب احتياجاتك. قد نحصل على عمولة من المشتريات.'**
  String get affConsentBody;

  /// No description provided for @affStart.
  ///
  /// In ar, this message translates to:
  /// **'تفعيل الترشيحات'**
  String get affStart;

  /// No description provided for @affAmazon.
  ///
  /// In ar, this message translates to:
  /// **'أمازون'**
  String get affAmazon;

  /// No description provided for @affBuy.
  ///
  /// In ar, this message translates to:
  /// **'اشترِ من أمازون'**
  String get affBuy;

  /// No description provided for @affNone.
  ///
  /// In ar, this message translates to:
  /// **'لسه بنجهز ترشيحات لـ \"{term}\"'**
  String affNone(String term);

  /// No description provided for @affNoneHint.
  ///
  /// In ar, this message translates to:
  /// **'دوّر على المنتج مباشرة في أمازون'**
  String get affNoneHint;

  /// No description provided for @affSearch.
  ///
  /// In ar, this message translates to:
  /// **'ابحث في أمازون'**
  String get affSearch;

  /// No description provided for @attCount.
  ///
  /// In ar, this message translates to:
  /// **'{n, plural, =0{ولا محاولة} =1{محاولة واحدة} =2{محاولتين} few{{n} محاولات} other{{n} محاولة}}'**
  String attCount(int n);

  /// No description provided for @attBalance.
  ///
  /// In ar, this message translates to:
  /// **'رصيدك {what}'**
  String attBalance(String what);

  /// No description provided for @attTitle.
  ///
  /// In ar, this message translates to:
  /// **'طاقة زاد'**
  String get attTitle;

  /// No description provided for @attYouHave.
  ///
  /// In ar, this message translates to:
  /// **'معاك {what}'**
  String attYouHave(String what);

  /// No description provided for @attCostRecord.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل مصروف أو دخل'**
  String get attCostRecord;

  /// No description provided for @attFree.
  ///
  /// In ar, this message translates to:
  /// **'مجاني'**
  String get attFree;

  /// No description provided for @attCostChat.
  ///
  /// In ar, this message translates to:
  /// **'رسالة شات'**
  String get attCostChat;

  /// No description provided for @attCostScan.
  ///
  /// In ar, this message translates to:
  /// **'مسح فاتورة أو صورة'**
  String get attCostScan;

  /// No description provided for @attCostBrain.
  ///
  /// In ar, this message translates to:
  /// **'تحليل عميق أو خطة'**
  String get attCostBrain;

  /// No description provided for @attPlan.
  ///
  /// In ar, this message translates to:
  /// **'باقتك {plan}'**
  String attPlan(String plan);

  /// No description provided for @attPlanRenews.
  ///
  /// In ar, this message translates to:
  /// **'باقتك {plan} — بتتجدد يوم {day}'**
  String attPlanRenews(String plan, String day);

  /// No description provided for @attFull.
  ///
  /// In ar, this message translates to:
  /// **'رصيدك كامل'**
  String get attFull;

  /// No description provided for @attNow.
  ///
  /// In ar, this message translates to:
  /// **'رصيدك بيرجع دلوقتي'**
  String get attNow;

  /// No description provided for @attAm.
  ///
  /// In ar, this message translates to:
  /// **'ص'**
  String get attAm;

  /// No description provided for @attPm.
  ///
  /// In ar, this message translates to:
  /// **'م'**
  String get attPm;

  /// No description provided for @attBackToday.
  ///
  /// In ar, this message translates to:
  /// **'بيرجع {many} الساعة {time}'**
  String attBackToday(String many, String time);

  /// No description provided for @attBackTomorrow.
  ///
  /// In ar, this message translates to:
  /// **'بيرجع {many} بكرة الساعة {time}'**
  String attBackTomorrow(String many, String time);

  /// No description provided for @irPercent.
  ///
  /// In ar, this message translates to:
  /// **'{value}%'**
  String irPercent(String value);

  /// No description provided for @irGroupHouse.
  ///
  /// In ar, this message translates to:
  /// **'مصاريف البيت'**
  String get irGroupHouse;

  /// No description provided for @irGroupKids.
  ///
  /// In ar, this message translates to:
  /// **'مستلزمات الأطفال'**
  String get irGroupKids;

  /// No description provided for @irGroupPharmacy.
  ///
  /// In ar, this message translates to:
  /// **'الأدوية والصيدلية'**
  String get irGroupPharmacy;

  /// No description provided for @irGroupActivities.
  ///
  /// In ar, this message translates to:
  /// **'الأنشطة والخروجات العائلية'**
  String get irGroupActivities;

  /// No description provided for @irTimes.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =2{مرتين} other{{count} مرات}}'**
  String irTimes(int count);

  /// No description provided for @irStepDuplicate.
  ///
  /// In ar, this message translates to:
  /// **'«{title}» اتشرى {times} في أسبوع واحد بـ {amount} — اكتب قائمة المشتريات قبل ما تنزل واشتري مرة واحدة في الأسبوع.'**
  String irStepDuplicate(String title, String times, String amount);

  /// No description provided for @irStepTransport.
  ///
  /// In ar, this message translates to:
  /// **'المواصلات أخدت {share} من مصروف الشهر ({trips} مشوار، متوسط {amount}) — جمّع المشاوير في يوم واحد وقارن سعر الرحلة قبل ما تطلبها.'**
  String irStepTransport(String share, int trips, String amount);

  /// No description provided for @irStepSmall.
  ///
  /// In ar, this message translates to:
  /// **'{count} مشترى صغير (كل واحد {threshold} أو أقل) وصلوا {total} — حدد مبلغ أسبوعي ثابت للحاجات الصغيرة.'**
  String irStepSmall(int count, String threshold, String total);

  /// No description provided for @irStepCaps.
  ///
  /// In ar, this message translates to:
  /// **'لو التزمت بالسقوف المقترحة في الجدول هتوفر حوالي {amount} الشهر الجاي.'**
  String irStepCaps(String amount);

  /// No description provided for @irHealthExcellent.
  ///
  /// In ar, this message translates to:
  /// **'ممتاز'**
  String get irHealthExcellent;

  /// No description provided for @irHealthGood.
  ///
  /// In ar, this message translates to:
  /// **'جيد'**
  String get irHealthGood;

  /// No description provided for @irHealthAttention.
  ///
  /// In ar, this message translates to:
  /// **'يحتاج انتباه'**
  String get irHealthAttention;

  /// No description provided for @irHealthDanger.
  ///
  /// In ar, this message translates to:
  /// **'خطر'**
  String get irHealthDanger;

  /// No description provided for @irPowerUnknown.
  ///
  /// In ar, this message translates to:
  /// **'غير محدد'**
  String get irPowerUnknown;

  /// No description provided for @irPowerStrong.
  ///
  /// In ar, this message translates to:
  /// **'قوي'**
  String get irPowerStrong;

  /// No description provided for @irPowerBalanced.
  ///
  /// In ar, this message translates to:
  /// **'متوازن'**
  String get irPowerBalanced;

  /// No description provided for @irPowerWeak.
  ///
  /// In ar, this message translates to:
  /// **'ضعيف'**
  String get irPowerWeak;

  /// No description provided for @irWeekdayFull.
  ///
  /// In ar, this message translates to:
  /// **'{day, select, d1{الاثنين} d2{الثلاثاء} d3{الأربعاء} d4{الخميس} d5{الجمعة} d6{السبت} d7{الأحد} other{}}'**
  String irWeekdayFull(String day);

  /// No description provided for @irWeekdayCasual.
  ///
  /// In ar, this message translates to:
  /// **'{day, select, d1{الاتنين} d2{التلات} d3{الأربع} d4{الخميس} d5{الجمعة} d6{السبت} d7{الأحد} other{}}'**
  String irWeekdayCasual(String day);

  /// No description provided for @irDayUnknown.
  ///
  /// In ar, this message translates to:
  /// **'غير معروف'**
  String get irDayUnknown;

  /// No description provided for @irInsightTop.
  ///
  /// In ar, this message translates to:
  /// **'أعلى إنفاقك هذا الشهر: {category} ({amount})'**
  String irInsightTop(String category, String amount);

  /// No description provided for @irInsightOverBudget.
  ///
  /// In ar, this message translates to:
  /// **'تجاوزت ميزانية {category} بـ{amount}'**
  String irInsightOverBudget(String category, String amount);

  /// No description provided for @irInsightSubs.
  ///
  /// In ar, this message translates to:
  /// **'اشتراكاتك النشطة تكلفك {monthly} شهرياً ({yearly} سنوياً)'**
  String irInsightSubs(String monthly, String yearly);

  /// No description provided for @irInsightSubsShare.
  ///
  /// In ar, this message translates to:
  /// **'اشتراكاتك {pct}% من ميزانيتك — راجع {title} ({amount}) لو مش مستخدمه'**
  String irInsightSubsShare(int pct, String title, String amount);

  /// No description provided for @irInsightStreams.
  ///
  /// In ar, this message translates to:
  /// **'عندك {count} خدمات بث — إلغاء واحدة يوفر لك {amount} شهرياً'**
  String irInsightStreams(int count, String amount);

  /// No description provided for @irInsightRunsOut.
  ///
  /// In ar, this message translates to:
  /// **'{name} متوقع يخلص خلال {days} يوم'**
  String irInsightRunsOut(String name, int days);

  /// No description provided for @irInsightBalanceLasts.
  ///
  /// In ar, this message translates to:
  /// **'بمعدل إنفاقك الحالي ({amount}/يوم)، الرصيد يكفي {days} يوم'**
  String irInsightBalanceLasts(String amount, int days);

  /// No description provided for @irInsightDailyHigh.
  ///
  /// In ar, this message translates to:
  /// **'معدل صرفك اليومي ({avg}) أعلى من الآمن ({safe}) — خفف شوية'**
  String irInsightDailyHigh(String avg, String safe);

  /// No description provided for @irInsightSaved.
  ///
  /// In ar, this message translates to:
  /// **'صرفت {pct}% أقل من نفس الفترة الشهر الماضي — وفرت {amount}!'**
  String irInsightSaved(int pct, String amount);

  /// No description provided for @irInsightSpentMore.
  ///
  /// In ar, this message translates to:
  /// **'صرفك زاد {pct}% عن نفس الفترة الشهر الماضي'**
  String irInsightSpentMore(int pct);

  /// No description provided for @irInsightImpulse.
  ///
  /// In ar, this message translates to:
  /// **'{count} مشتريات اندفاعية آخر 30 يوم (أكبر من ضعف متوسطك)'**
  String irInsightImpulse(int count);

  /// No description provided for @irExportTitle.
  ///
  /// In ar, this message translates to:
  /// **'تقرير زاد المالي — {month}/{year}'**
  String irExportTitle(int month, int year);

  /// No description provided for @irExportUnknown.
  ///
  /// In ar, this message translates to:
  /// **'لسه غير محدد'**
  String get irExportUnknown;

  /// No description provided for @irExportHealth.
  ///
  /// In ar, this message translates to:
  /// **'الصحة المالية: {score}/100 ({label})'**
  String irExportHealth(int score, String label);

  /// No description provided for @irExportPower.
  ///
  /// In ar, this message translates to:
  /// **'قوة الصرف: {status} — الآمن يومياً: {safe}'**
  String irExportPower(String status, String safe);

  /// No description provided for @irExportNumbers.
  ///
  /// In ar, this message translates to:
  /// **'الأرقام:'**
  String get irExportNumbers;

  /// No description provided for @irExportBudget.
  ///
  /// In ar, this message translates to:
  /// **'• الميزانية: {amount}'**
  String irExportBudget(String amount);

  /// No description provided for @irExportSpent.
  ///
  /// In ar, this message translates to:
  /// **'• المصروف: {amount}'**
  String irExportSpent(String amount);

  /// No description provided for @irExportIncome.
  ///
  /// In ar, this message translates to:
  /// **'• الدخل: {amount}'**
  String irExportIncome(String amount);

  /// No description provided for @irExportRemaining.
  ///
  /// In ar, this message translates to:
  /// **'• المتبقي: {amount}'**
  String irExportRemaining(String amount);

  /// No description provided for @irExportSubs.
  ///
  /// In ar, this message translates to:
  /// **'• الاشتراكات: {amount}/شهر'**
  String irExportSubs(String amount);

  /// No description provided for @irExportCompare.
  ///
  /// In ar, this message translates to:
  /// **'مقارنة بالشهر الماضي (نفس الفترة):'**
  String get irExportCompare;

  /// No description provided for @irExportThisLast.
  ///
  /// In ar, this message translates to:
  /// **'• هذا الشهر: {now} | الماضي: {last} ({delta})'**
  String irExportThisLast(String now, String last, String delta);

  /// No description provided for @irExportByCategory.
  ///
  /// In ar, this message translates to:
  /// **'حسب الفئة:'**
  String get irExportByCategory;

  /// No description provided for @irExportOf.
  ///
  /// In ar, this message translates to:
  /// **' من {amount} ({pct})'**
  String irExportOf(String amount, String pct);

  /// No description provided for @irExportTop.
  ///
  /// In ar, this message translates to:
  /// **'أعلى الجهات:'**
  String get irExportTop;

  /// No description provided for @irExportBehavior.
  ///
  /// In ar, this message translates to:
  /// **'سلوكك المالي:'**
  String get irExportBehavior;

  /// No description provided for @irExportTopDay.
  ///
  /// In ar, this message translates to:
  /// **'• أكثر يوم صرف: {day}'**
  String irExportTopDay(String day);

  /// No description provided for @irExportWeekend.
  ///
  /// In ar, this message translates to:
  /// **'• صرف الويكند: {pct} من الإجمالي'**
  String irExportWeekend(String pct);

  /// No description provided for @irExportAvg.
  ///
  /// In ar, this message translates to:
  /// **'• متوسط المعاملة: {amount}'**
  String irExportAvg(String amount);

  /// No description provided for @irExportImpulse.
  ///
  /// In ar, this message translates to:
  /// **'• مشتريات اندفاعية (30 يوم): {count}'**
  String irExportImpulse(int count);

  /// No description provided for @irExportNotes.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات زاد:'**
  String get irExportNotes;

  /// No description provided for @irExportSignature.
  ///
  /// In ar, this message translates to:
  /// **'— تقرير من تطبيق زاد'**
  String get irExportSignature;

  /// No description provided for @irReportTitle.
  ///
  /// In ar, this message translates to:
  /// **'تقرير زاد الشهري'**
  String get irReportTitle;

  /// No description provided for @irShareSubject.
  ///
  /// In ar, this message translates to:
  /// **'تقرير زاد المالي'**
  String get irShareSubject;

  /// No description provided for @irShareReportTitle.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة تقرير زاد'**
  String get irShareReportTitle;

  /// No description provided for @irShareFamily.
  ///
  /// In ar, this message translates to:
  /// **'شارك مع العيلة'**
  String get irShareFamily;

  /// No description provided for @irHealthTitle.
  ///
  /// In ar, this message translates to:
  /// **'الصحة المالية'**
  String get irHealthTitle;

  /// No description provided for @irMonthlyReport.
  ///
  /// In ar, this message translates to:
  /// **'التقرير الشهري'**
  String get irMonthlyReport;

  /// No description provided for @irExportMonthly.
  ///
  /// In ar, this message translates to:
  /// **'تصدير التقرير الشهري'**
  String get irExportMonthly;

  /// No description provided for @irStrategic.
  ///
  /// In ar, this message translates to:
  /// **'التقرير الاستراتيجي'**
  String get irStrategic;

  /// No description provided for @irPrepareFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجهّز التقرير دلوقتي'**
  String get irPrepareFailed;

  /// No description provided for @irWhereWent.
  ///
  /// In ar, this message translates to:
  /// **'صرفك راح فين (آخر شهر)'**
  String get irWhereWent;

  /// No description provided for @irSummaryHeading.
  ///
  /// In ar, this message translates to:
  /// **'الملخص'**
  String get irSummaryHeading;

  /// No description provided for @irNotesHeading.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات زاد'**
  String get irNotesHeading;

  /// No description provided for @irAdviceHeading.
  ///
  /// In ar, this message translates to:
  /// **'نصايح زاد'**
  String get irAdviceHeading;

  /// No description provided for @irOverviewHeading.
  ///
  /// In ar, this message translates to:
  /// **'نظرة عامة على الشهر'**
  String get irOverviewHeading;

  /// No description provided for @irFamilyHeading.
  ///
  /// In ar, this message translates to:
  /// **'تفكيك مصاريف الأسرة والأطفال'**
  String get irFamilyHeading;

  /// No description provided for @irHabitsHeading.
  ///
  /// In ar, this message translates to:
  /// **'رصد العادات المالية الخاطئة وتنبيهات الاستهلاك'**
  String get irHabitsHeading;

  /// No description provided for @irSavingsHeading.
  ///
  /// In ar, this message translates to:
  /// **'نصائح زاد الذكية وتوصيات التوفير'**
  String get irSavingsHeading;

  /// No description provided for @irTableHeading.
  ///
  /// In ar, this message translates to:
  /// **'مقارنة البنود والسقف المقترح للشهر الجاي'**
  String get irTableHeading;

  /// No description provided for @irStampCaption.
  ///
  /// In ar, this message translates to:
  /// **'معتمد من عقل زاد'**
  String get irStampCaption;

  /// No description provided for @irIssuedLine.
  ///
  /// In ar, this message translates to:
  /// **'صادر بتاريخ {date} — تحليل عقل زاد لسلوكك المالي'**
  String irIssuedLine(String date);

  /// No description provided for @irPageOf.
  ///
  /// In ar, this message translates to:
  /// **'صفحة {page} من {total}'**
  String irPageOf(int page, String total);

  /// No description provided for @irKpiSpent.
  ///
  /// In ar, this message translates to:
  /// **'إجمالي المصروف'**
  String get irKpiSpent;

  /// No description provided for @irKpiIncome.
  ///
  /// In ar, this message translates to:
  /// **'الدخل'**
  String get irKpiIncome;

  /// No description provided for @irLeft.
  ///
  /// In ar, this message translates to:
  /// **'فاضل {amount}'**
  String irLeft(String amount);

  /// No description provided for @irDeficit.
  ///
  /// In ar, this message translates to:
  /// **'عجز {amount}'**
  String irDeficit(String amount);

  /// No description provided for @irKpiUsage.
  ///
  /// In ar, this message translates to:
  /// **'استهلاك الميزانية'**
  String get irKpiUsage;

  /// No description provided for @irNoBudget.
  ///
  /// In ar, this message translates to:
  /// **'بدون ميزانية'**
  String get irNoBudget;

  /// No description provided for @irKpiCount.
  ///
  /// In ar, this message translates to:
  /// **'عدد العمليات'**
  String get irKpiCount;

  /// No description provided for @irShareOfSpend.
  ///
  /// In ar, this message translates to:
  /// **'{share} من المصروف · {count} عملية'**
  String irShareOfSpend(String share, int count);

  /// No description provided for @irGroupEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش مصاريف متسجلة هنا الشهر ده'**
  String get irGroupEmpty;

  /// No description provided for @irOtherSpend.
  ///
  /// In ar, this message translates to:
  /// **'باقي المصاريف خارج البنود دي: {amount} ({share})'**
  String irOtherSpend(String amount, String share);

  /// No description provided for @irTransportLine.
  ///
  /// In ar, this message translates to:
  /// **'المواصلات: {amount} على {trips} مشوار ({share} من المصروف، متوسط المشوار {median})'**
  String irTransportLine(String amount, int trips, String share, String median);

  /// No description provided for @irSmallLine.
  ///
  /// In ar, this message translates to:
  /// **'{count} عملية كل واحدة {threshold} أو أقل، مجموعها {total} ({share} من المصروف)'**
  String irSmallLine(int count, String threshold, String total, String share);

  /// No description provided for @irAllClear.
  ///
  /// In ar, this message translates to:
  /// **'مالقيناش مشتريات مكررة ولا تنقلات مكلفة ولا مشتريات صغيرة متراكمة — كمّل كده.'**
  String get irAllClear;

  /// No description provided for @irDuplicatesTitle.
  ///
  /// In ar, this message translates to:
  /// **'مشتريات مكررة في نفس الأسبوع'**
  String get irDuplicatesTitle;

  /// No description provided for @irDuplicateLine.
  ///
  /// In ar, this message translates to:
  /// **'«{title}» — {times} بإجمالي {amount}'**
  String irDuplicateLine(String title, String times, String amount);

  /// No description provided for @irTransportTitle.
  ///
  /// In ar, this message translates to:
  /// **'تنقلات مكلفة'**
  String get irTransportTitle;

  /// No description provided for @irTripLine.
  ///
  /// In ar, this message translates to:
  /// **'مشوار أغلى من المعتاد: «{title}» بـ {amount}'**
  String irTripLine(String title, String amount);

  /// No description provided for @irSmallTitle.
  ///
  /// In ar, this message translates to:
  /// **'مشتريات صغيرة بتتراكم'**
  String get irSmallTitle;

  /// No description provided for @irNoAlerts.
  ///
  /// In ar, this message translates to:
  /// **'مفيش عادات مقلقة الشهر ده'**
  String get irNoAlerts;

  /// No description provided for @irTransportOk.
  ///
  /// In ar, this message translates to:
  /// **'المواصلات في الحدود: {amount} على {trips} مشوار ({share} من المصروف).'**
  String irTransportOk(String amount, int trips, String share);

  /// No description provided for @irProjected.
  ///
  /// In ar, this message translates to:
  /// **'التوفير المتوقع الشهر الجاي'**
  String get irProjected;

  /// No description provided for @irProjectedNote.
  ///
  /// In ar, this message translates to:
  /// **'لو التزمت بسقف كل بند في الجدول، من غير ما نقرب من الأساسيات (الدواء، الفواتير، الإيجار، الأقساط، المدارس).'**
  String get irProjectedNote;

  /// No description provided for @irNoLines.
  ///
  /// In ar, this message translates to:
  /// **'مفيش بنود كفاية للمقارنة الشهر ده.'**
  String get irNoLines;

  /// No description provided for @irColItem.
  ///
  /// In ar, this message translates to:
  /// **'البند'**
  String get irColItem;

  /// No description provided for @irColThis.
  ///
  /// In ar, this message translates to:
  /// **'الشهر ده'**
  String get irColThis;

  /// No description provided for @irColLast.
  ///
  /// In ar, this message translates to:
  /// **'الشهر اللي فات'**
  String get irColLast;

  /// No description provided for @irColChange.
  ///
  /// In ar, this message translates to:
  /// **'التغيير'**
  String get irColChange;

  /// No description provided for @irColCap.
  ///
  /// In ar, this message translates to:
  /// **'السقف المقترح'**
  String get irColCap;

  /// No description provided for @irColSaving.
  ///
  /// In ar, this message translates to:
  /// **'التوفير'**
  String get irColSaving;

  /// No description provided for @irEssential.
  ///
  /// In ar, this message translates to:
  /// **'أساسي'**
  String get irEssential;

  /// No description provided for @irNew.
  ///
  /// In ar, this message translates to:
  /// **'جديد'**
  String get irNew;

  /// No description provided for @irStable.
  ///
  /// In ar, this message translates to:
  /// **'ثابت'**
  String get irStable;

  /// No description provided for @irStepsHeading.
  ///
  /// In ar, this message translates to:
  /// **'خطوات عملية للشهر الجاي'**
  String get irStepsHeading;

  /// No description provided for @irChangeNew.
  ///
  /// In ar, this message translates to:
  /// **'{name}: جديد الشهر ده ({amount})'**
  String irChangeNew(String name, String amount);

  /// No description provided for @irChangeUp.
  ///
  /// In ar, this message translates to:
  /// **'{name}: زادت {pct}٪ ({before} ← {now})'**
  String irChangeUp(String name, int pct, String before, String now);

  /// No description provided for @irChangeDown.
  ///
  /// In ar, this message translates to:
  /// **'{name}: قلّت {pct}٪ ({before} ← {now})'**
  String irChangeDown(String name, int pct, String before, String now);

  /// No description provided for @irBehaviorTitle.
  ///
  /// In ar, this message translates to:
  /// **'سلوكك في الصرف'**
  String get irBehaviorTitle;

  /// No description provided for @irPeakDay.
  ///
  /// In ar, this message translates to:
  /// **'أكتر يوم بتصرف فيه: {day} — متوسط {amount} {currency}'**
  String irPeakDay(String day, String amount, String currency);

  /// No description provided for @irTopPlaces.
  ///
  /// In ar, this message translates to:
  /// **'أكتر أماكن بتصرف فيها'**
  String get irTopPlaces;

  /// No description provided for @irPlaceTotal.
  ///
  /// In ar, this message translates to:
  /// **'{total} {currency} · {count} مرة'**
  String irPlaceTotal(String total, String currency, int count);

  /// No description provided for @irWhatChanged.
  ///
  /// In ar, this message translates to:
  /// **'اتغيّر إيه عن الشهر اللي فات'**
  String get irWhatChanged;

  /// No description provided for @irDossierTitle.
  ///
  /// In ar, this message translates to:
  /// **'التقرير الاستراتيجي الشامل لعقل زاد'**
  String get irDossierTitle;

  /// No description provided for @irDossierIssued.
  ///
  /// In ar, this message translates to:
  /// **'تاريخ الإصدار: {date}'**
  String irDossierIssued(String date);

  /// No description provided for @irDossierDailyUnknown.
  ///
  /// In ar, this message translates to:
  /// **'• معدل الصرف اليومي الآمن: محتاج ميزانية ورصيد محدّدين عشان يتحسب.'**
  String get irDossierDailyUnknown;

  /// No description provided for @irDossierDaily.
  ///
  /// In ar, this message translates to:
  /// **'• معدل الصرف اليومي الآمن الموصى به: {amount}/يوم.'**
  String irDossierDaily(String amount);

  /// No description provided for @irDossierSpent.
  ///
  /// In ar, this message translates to:
  /// **'• إجمالي الصرف الفعلي للدورة الحالية: {amount}.'**
  String irDossierSpent(String amount);

  /// No description provided for @irDossierFamily.
  ///
  /// In ar, this message translates to:
  /// **'• عقل العائلة المشترك: {count} أفراد متصلين ومزامنين لحظياً.'**
  String irDossierFamily(int count);

  /// No description provided for @irDossierLowStock.
  ///
  /// In ar, this message translates to:
  /// **'• أصناف قاربت على النفاد في المخزون: {count} صنف.'**
  String irDossierLowStock(int count);

  /// No description provided for @irDossierAdherence.
  ///
  /// In ar, this message translates to:
  /// **'• الالتزام الدوائي هذا الأسبوع: {percent}.'**
  String irDossierAdherence(String percent);

  /// No description provided for @irDossierNoAdherence.
  ///
  /// In ar, this message translates to:
  /// **'• الالتزام الدوائي: لسه مفيش جرعات كفاية مسجّلة لحساب نسبة.'**
  String get irDossierNoAdherence;

  /// No description provided for @irDossierShareHead.
  ///
  /// In ar, this message translates to:
  /// **'تقرير عقل زاد:'**
  String get irDossierShareHead;

  /// No description provided for @irDossierShareSpent.
  ///
  /// In ar, this message translates to:
  /// **'• إجمالي الصرف: {amount}'**
  String irDossierShareSpent(String amount);

  /// No description provided for @irDossierShareAdherence.
  ///
  /// In ar, this message translates to:
  /// **'• الالتزام الدوائي: {percent}'**
  String irDossierShareAdherence(String percent);

  /// No description provided for @irDossierSection1.
  ///
  /// In ar, this message translates to:
  /// **'1. التنبؤات والتدفق المالي للشهر القادم'**
  String get irDossierSection1;

  /// No description provided for @irDossierSection2.
  ///
  /// In ar, this message translates to:
  /// **'2. كفاءة إدارة المنزل والعائلة'**
  String get irDossierSection2;

  /// No description provided for @irDossierShareTitle.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة تقرير عقل زاد'**
  String get irDossierShareTitle;

  /// No description provided for @irDossierShare.
  ///
  /// In ar, this message translates to:
  /// **'مشاركة التقرير'**
  String get irDossierShare;

  /// No description provided for @irDossierClose.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق التقرير'**
  String get irDossierClose;

  /// No description provided for @brToolLogTransaction.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل معاملة'**
  String get brToolLogTransaction;

  /// No description provided for @brToolUpdateTransaction.
  ///
  /// In ar, this message translates to:
  /// **'تعديل معاملة'**
  String get brToolUpdateTransaction;

  /// No description provided for @brToolDeleteTransaction.
  ///
  /// In ar, this message translates to:
  /// **'حذف معاملة'**
  String get brToolDeleteTransaction;

  /// No description provided for @brToolSetTransactionCategory.
  ///
  /// In ar, this message translates to:
  /// **'تصنيف معاملة'**
  String get brToolSetTransactionCategory;

  /// No description provided for @brToolMergeDuplicateExpense.
  ///
  /// In ar, this message translates to:
  /// **'دمج معاملة مكررة'**
  String get brToolMergeDuplicateExpense;

  /// No description provided for @brToolReconcileCashBalance.
  ///
  /// In ar, this message translates to:
  /// **'تسوية الكاش'**
  String get brToolReconcileCashBalance;

  /// No description provided for @brToolParseNotificationPayload.
  ///
  /// In ar, this message translates to:
  /// **'قراءة رسالة بنك'**
  String get brToolParseNotificationPayload;

  /// No description provided for @brToolSetMonthlyLimit.
  ///
  /// In ar, this message translates to:
  /// **'تعديل سقف الميزانية'**
  String get brToolSetMonthlyLimit;

  /// No description provided for @brToolConfirmCycleStart.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد دورة الراتب'**
  String get brToolConfirmCycleStart;

  /// No description provided for @brToolSetMarket.
  ///
  /// In ar, this message translates to:
  /// **'تعديل البلد والعملة'**
  String get brToolSetMarket;

  /// No description provided for @brToolAddObligation.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل التزام'**
  String get brToolAddObligation;

  /// No description provided for @brToolConfirmObligation.
  ///
  /// In ar, this message translates to:
  /// **'تأكيد التزام'**
  String get brToolConfirmObligation;

  /// No description provided for @brToolUpdateObligation.
  ///
  /// In ar, this message translates to:
  /// **'تعديل التزام'**
  String get brToolUpdateObligation;

  /// No description provided for @brToolDeleteObligation.
  ///
  /// In ar, this message translates to:
  /// **'حذف التزام'**
  String get brToolDeleteObligation;

  /// No description provided for @brToolAddSubscription.
  ///
  /// In ar, this message translates to:
  /// **'إضافة اشتراك'**
  String get brToolAddSubscription;

  /// No description provided for @brToolUpdateSubscription.
  ///
  /// In ar, this message translates to:
  /// **'تعديل اشتراك'**
  String get brToolUpdateSubscription;

  /// No description provided for @brToolDeleteSubscription.
  ///
  /// In ar, this message translates to:
  /// **'حذف اشتراك'**
  String get brToolDeleteSubscription;

  /// No description provided for @brToolAddDebt.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل دين'**
  String get brToolAddDebt;

  /// No description provided for @brToolUpdateDebt.
  ///
  /// In ar, this message translates to:
  /// **'تعديل دين'**
  String get brToolUpdateDebt;

  /// No description provided for @brToolDeleteDebt.
  ///
  /// In ar, this message translates to:
  /// **'حذف دين'**
  String get brToolDeleteDebt;

  /// No description provided for @brToolAddInventoryItem.
  ///
  /// In ar, this message translates to:
  /// **'إضافة صنف للمخزون'**
  String get brToolAddInventoryItem;

  /// No description provided for @brToolUpdateInventoryQty.
  ///
  /// In ar, this message translates to:
  /// **'تعديل كمية مخزون'**
  String get brToolUpdateInventoryQty;

  /// No description provided for @brToolDeleteInventoryItem.
  ///
  /// In ar, this message translates to:
  /// **'حذف صنف من المخزون'**
  String get brToolDeleteInventoryItem;

  /// No description provided for @brToolAddShoppingItem.
  ///
  /// In ar, this message translates to:
  /// **'إضافة لقايمة المشتريات'**
  String get brToolAddShoppingItem;

  /// No description provided for @brToolCompleteShoppingItem.
  ///
  /// In ar, this message translates to:
  /// **'شطب من قايمة المشتريات'**
  String get brToolCompleteShoppingItem;

  /// No description provided for @brToolDeleteShoppingItem.
  ///
  /// In ar, this message translates to:
  /// **'حذف من قايمة المشتريات'**
  String get brToolDeleteShoppingItem;

  /// No description provided for @brToolAddPharmacyItem.
  ///
  /// In ar, this message translates to:
  /// **'إضافة دواء'**
  String get brToolAddPharmacyItem;

  /// No description provided for @brToolUpdatePharmacyItem.
  ///
  /// In ar, this message translates to:
  /// **'تعديل دواء'**
  String get brToolUpdatePharmacyItem;

  /// No description provided for @brToolDeletePharmacyItem.
  ///
  /// In ar, this message translates to:
  /// **'حذف دواء'**
  String get brToolDeletePharmacyItem;

  /// No description provided for @brToolLogPharmacyDose.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل جرعة دواء'**
  String get brToolLogPharmacyDose;

  /// No description provided for @brToolAddMaintenanceItem.
  ///
  /// In ar, this message translates to:
  /// **'إضافة جهاز للصيانة'**
  String get brToolAddMaintenanceItem;

  /// No description provided for @brToolUpdateMaintenanceItem.
  ///
  /// In ar, this message translates to:
  /// **'تعديل جهاز'**
  String get brToolUpdateMaintenanceItem;

  /// No description provided for @brToolDeleteMaintenanceItem.
  ///
  /// In ar, this message translates to:
  /// **'حذف جهاز'**
  String get brToolDeleteMaintenanceItem;

  /// No description provided for @brToolSaveDocument.
  ///
  /// In ar, this message translates to:
  /// **'تسجيل مستند'**
  String get brToolSaveDocument;

  /// No description provided for @brToolDeleteDocument.
  ///
  /// In ar, this message translates to:
  /// **'شيل مستند'**
  String get brToolDeleteDocument;

  /// No description provided for @brToolAddGatheringToList.
  ///
  /// In ar, this message translates to:
  /// **'سطور عزومة للقايمة'**
  String get brToolAddGatheringToList;

  /// No description provided for @brToolAddAppointment.
  ///
  /// In ar, this message translates to:
  /// **'إضافة ميعاد'**
  String get brToolAddAppointment;

  /// No description provided for @brToolUpdateAppointment.
  ///
  /// In ar, this message translates to:
  /// **'تعديل ميعاد'**
  String get brToolUpdateAppointment;

  /// No description provided for @brToolAddPlaceReminder.
  ///
  /// In ar, this message translates to:
  /// **'تذكير عند مكان'**
  String get brToolAddPlaceReminder;

  /// No description provided for @brToolCancelPlaceReminder.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء تذكير مكان'**
  String get brToolCancelPlaceReminder;

  /// No description provided for @brToolScheduleTask.
  ///
  /// In ar, this message translates to:
  /// **'جدولة تذكير'**
  String get brToolScheduleTask;

  /// No description provided for @brToolRemember.
  ///
  /// In ar, this message translates to:
  /// **'حفظ ملاحظة عنك'**
  String get brToolRemember;

  /// No description provided for @brToolLinkMemory.
  ///
  /// In ar, this message translates to:
  /// **'ربط ملاحظات'**
  String get brToolLinkMemory;

  /// No description provided for @brToolUpdateCustomerProfile.
  ///
  /// In ar, this message translates to:
  /// **'تحديث ملفك'**
  String get brToolUpdateCustomerProfile;

  /// No description provided for @brToolSetLifeGoal.
  ///
  /// In ar, this message translates to:
  /// **'هدف جديد'**
  String get brToolSetLifeGoal;

  /// No description provided for @brToolSetBrokeMode.
  ///
  /// In ar, this message translates to:
  /// **'وضع التقشف'**
  String get brToolSetBrokeMode;

  /// No description provided for @brToolStartSavingsChallenge.
  ///
  /// In ar, this message translates to:
  /// **'بدء تحدي توفير'**
  String get brToolStartSavingsChallenge;

  /// No description provided for @brToolStopSavingsChallenge.
  ///
  /// In ar, this message translates to:
  /// **'إيقاف تحدي توفير'**
  String get brToolStopSavingsChallenge;

  /// No description provided for @brToolUpdateEmergencyFundBalance.
  ///
  /// In ar, this message translates to:
  /// **'تحديث صندوق الطوارئ'**
  String get brToolUpdateEmergencyFundBalance;

  /// No description provided for @brToolAllocateIncome.
  ///
  /// In ar, this message translates to:
  /// **'توزيع الدخل'**
  String get brToolAllocateIncome;

  /// No description provided for @brToolSetSleepWindow.
  ///
  /// In ar, this message translates to:
  /// **'مواعيد نومك'**
  String get brToolSetSleepWindow;

  /// No description provided for @brToolLearnSkill.
  ///
  /// In ar, this message translates to:
  /// **'تعلّم مهارة'**
  String get brToolLearnSkill;

  /// No description provided for @brToolSaveTrustedTechnician.
  ///
  /// In ar, this message translates to:
  /// **'حفظ صنايعي'**
  String get brToolSaveTrustedTechnician;

  /// No description provided for @brToolOpenSupportTicket.
  ///
  /// In ar, this message translates to:
  /// **'فتح طلب دعم'**
  String get brToolOpenSupportTicket;

  /// No description provided for @brToolAnswerSameProduct.
  ///
  /// In ar, this message translates to:
  /// **'مطابقة منتج'**
  String get brToolAnswerSameProduct;

  /// No description provided for @brToolOther.
  ///
  /// In ar, this message translates to:
  /// **'تعديل من زاد'**
  String get brToolOther;

  /// No description provided for @brSourceChat.
  ///
  /// In ar, this message translates to:
  /// **'شات التطبيق'**
  String get brSourceChat;

  /// No description provided for @brSourceTelegram.
  ///
  /// In ar, this message translates to:
  /// **'تليجرام'**
  String get brSourceTelegram;

  /// No description provided for @brSourceVoice.
  ///
  /// In ar, this message translates to:
  /// **'رسالة صوتية'**
  String get brSourceVoice;

  /// No description provided for @brSourceConfirm.
  ///
  /// In ar, this message translates to:
  /// **'بتأكيد منك'**
  String get brSourceConfirm;

  /// No description provided for @brSourceDaily.
  ///
  /// In ar, this message translates to:
  /// **'مراجعة يومية'**
  String get brSourceDaily;

  /// No description provided for @brSourceEvent.
  ///
  /// In ar, this message translates to:
  /// **'حدث تلقائي'**
  String get brSourceEvent;

  /// No description provided for @brUndoNewer.
  ///
  /// In ar, this message translates to:
  /// **'فيه تعديل أحدث على نفس الحاجة — ارجع فيه هو الأول'**
  String get brUndoNewer;

  /// No description provided for @brUndoAlready.
  ///
  /// In ar, this message translates to:
  /// **'ده اترجع فيه قبل كده'**
  String get brUndoAlready;

  /// No description provided for @brUndoNever.
  ///
  /// In ar, this message translates to:
  /// **'ده ماتنفذش أصلاً، فمفيش حاجة ترجع فيها'**
  String get brUndoNever;

  /// No description provided for @brUndoNot.
  ///
  /// In ar, this message translates to:
  /// **'ده مينفعش يترجع فيه'**
  String get brUndoNot;

  /// No description provided for @brUndoMissing.
  ///
  /// In ar, this message translates to:
  /// **'الحاجة دي اتمسحت أو مش موجودة دلوقتي'**
  String get brUndoMissing;

  /// No description provided for @brUndoNotAllowed.
  ///
  /// In ar, this message translates to:
  /// **'فيه مشكلة في الدخول — اطلع وادخل تاني'**
  String get brUndoNotAllowed;

  /// No description provided for @brUndoOffline.
  ///
  /// In ar, this message translates to:
  /// **'مفيش اتصال دلوقتي — جرب لما النت يرجع'**
  String get brUndoOffline;

  /// No description provided for @brUndoUnknown.
  ///
  /// In ar, this message translates to:
  /// **'معرفتش أرجع فيه، جرب تاني'**
  String get brUndoUnknown;

  /// No description provided for @brFieldAmount.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ'**
  String get brFieldAmount;

  /// No description provided for @brFieldQuantity.
  ///
  /// In ar, this message translates to:
  /// **'الكمية'**
  String get brFieldQuantity;

  /// No description provided for @brFieldRemainingQty.
  ///
  /// In ar, this message translates to:
  /// **'الكمية المتبقية'**
  String get brFieldRemainingQty;

  /// No description provided for @brFieldRemaining.
  ///
  /// In ar, this message translates to:
  /// **'المتبقي'**
  String get brFieldRemaining;

  /// No description provided for @brFieldPrice.
  ///
  /// In ar, this message translates to:
  /// **'السعر'**
  String get brFieldPrice;

  /// No description provided for @brFieldUnit.
  ///
  /// In ar, this message translates to:
  /// **'الوحدة'**
  String get brFieldUnit;

  /// No description provided for @brFieldCategory.
  ///
  /// In ar, this message translates to:
  /// **'الفئة'**
  String get brFieldCategory;

  /// No description provided for @brFieldKind.
  ///
  /// In ar, this message translates to:
  /// **'النوع'**
  String get brFieldKind;

  /// No description provided for @brFieldStatus.
  ///
  /// In ar, this message translates to:
  /// **'الحالة'**
  String get brFieldStatus;

  /// No description provided for @brFieldWhen.
  ///
  /// In ar, this message translates to:
  /// **'الميعاد'**
  String get brFieldWhen;

  /// No description provided for @brFieldReminder.
  ///
  /// In ar, this message translates to:
  /// **'التذكير'**
  String get brFieldReminder;

  /// No description provided for @brFieldRecurrence.
  ///
  /// In ar, this message translates to:
  /// **'التكرار'**
  String get brFieldRecurrence;

  /// No description provided for @brFieldDosage.
  ///
  /// In ar, this message translates to:
  /// **'الجرعة'**
  String get brFieldDosage;

  /// No description provided for @brFieldDoseTimes.
  ///
  /// In ar, this message translates to:
  /// **'مواعيد الجرعات'**
  String get brFieldDoseTimes;

  /// No description provided for @brFieldDosesToday.
  ///
  /// In ar, this message translates to:
  /// **'جرعات اليوم'**
  String get brFieldDosesToday;

  /// No description provided for @brFieldExpiry.
  ///
  /// In ar, this message translates to:
  /// **'الصلاحية'**
  String get brFieldExpiry;

  /// No description provided for @brFieldRenewal.
  ///
  /// In ar, this message translates to:
  /// **'التجديد'**
  String get brFieldRenewal;

  /// No description provided for @brFieldDueDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم الاستحقاق'**
  String get brFieldDueDay;

  /// No description provided for @brFieldCycle.
  ///
  /// In ar, this message translates to:
  /// **'الدورة'**
  String get brFieldCycle;

  /// No description provided for @brFieldActive.
  ///
  /// In ar, this message translates to:
  /// **'شغّال'**
  String get brFieldActive;

  /// No description provided for @brFieldForPerson.
  ///
  /// In ar, this message translates to:
  /// **'لمين'**
  String get brFieldForPerson;

  /// No description provided for @brFieldPlace.
  ///
  /// In ar, this message translates to:
  /// **'المكان'**
  String get brFieldPlace;

  /// No description provided for @brFieldNote.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظة'**
  String get brFieldNote;

  /// No description provided for @brFieldNotes.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات'**
  String get brFieldNotes;

  /// No description provided for @brFieldExpectedCost.
  ///
  /// In ar, this message translates to:
  /// **'التكلفة المتوقعة'**
  String get brFieldExpectedCost;

  /// No description provided for @brFieldCurrency.
  ///
  /// In ar, this message translates to:
  /// **'العملة'**
  String get brFieldCurrency;

  /// No description provided for @brFieldCountry.
  ///
  /// In ar, this message translates to:
  /// **'البلد'**
  String get brFieldCountry;

  /// No description provided for @brFieldPayDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم القبض'**
  String get brFieldPayDay;

  /// No description provided for @brFieldBed.
  ///
  /// In ar, this message translates to:
  /// **'النوم'**
  String get brFieldBed;

  /// No description provided for @brFieldWake.
  ///
  /// In ar, this message translates to:
  /// **'الصحيان'**
  String get brFieldWake;

  /// No description provided for @brFieldDailyCap.
  ///
  /// In ar, this message translates to:
  /// **'سقف اليوم'**
  String get brFieldDailyCap;

  /// No description provided for @brFieldLengthDays.
  ///
  /// In ar, this message translates to:
  /// **'المدة بالأيام'**
  String get brFieldLengthDays;

  /// No description provided for @brFieldTrade.
  ///
  /// In ar, this message translates to:
  /// **'الصنعة'**
  String get brFieldTrade;

  /// No description provided for @brFieldMetric.
  ///
  /// In ar, this message translates to:
  /// **'المقياس'**
  String get brFieldMetric;

  /// No description provided for @brStatusUpcoming.
  ///
  /// In ar, this message translates to:
  /// **'جاي'**
  String get brStatusUpcoming;

  /// No description provided for @brStatusDone.
  ///
  /// In ar, this message translates to:
  /// **'خلص'**
  String get brStatusDone;

  /// No description provided for @brStatusCancelled.
  ///
  /// In ar, this message translates to:
  /// **'اتلغى'**
  String get brStatusCancelled;

  /// No description provided for @brStatusActive.
  ///
  /// In ar, this message translates to:
  /// **'شغّال'**
  String get brStatusActive;

  /// No description provided for @brStatusAbandoned.
  ///
  /// In ar, this message translates to:
  /// **'اتوقف'**
  String get brStatusAbandoned;

  /// No description provided for @brChange.
  ///
  /// In ar, this message translates to:
  /// **'{from} ← {to}'**
  String brChange(String from, String to);

  /// No description provided for @brEdited.
  ///
  /// In ar, this message translates to:
  /// **'اتعدّل'**
  String get brEdited;

  /// No description provided for @brRemoved.
  ///
  /// In ar, this message translates to:
  /// **'اتشال'**
  String get brRemoved;

  /// No description provided for @brYes.
  ///
  /// In ar, this message translates to:
  /// **'أيوه'**
  String get brYes;

  /// No description provided for @brNo.
  ///
  /// In ar, this message translates to:
  /// **'لأ'**
  String get brNo;

  /// No description provided for @brMore.
  ///
  /// In ar, this message translates to:
  /// **'{shown} • و{more} كمان'**
  String brMore(String shown, int more);

  /// No description provided for @brItems.
  ///
  /// In ar, this message translates to:
  /// **'{count} عناصر'**
  String brItems(int count);

  /// No description provided for @brKindPeople.
  ///
  /// In ar, this message translates to:
  /// **'الناس'**
  String get brKindPeople;

  /// No description provided for @brKindPerson.
  ///
  /// In ar, this message translates to:
  /// **'شخص'**
  String get brKindPerson;

  /// No description provided for @brKindPlaces.
  ///
  /// In ar, this message translates to:
  /// **'الأماكن'**
  String get brKindPlaces;

  /// No description provided for @brKindPlace.
  ///
  /// In ar, this message translates to:
  /// **'مكان'**
  String get brKindPlace;

  /// No description provided for @brKindItems.
  ///
  /// In ar, this message translates to:
  /// **'الأصناف'**
  String get brKindItems;

  /// No description provided for @brKindItem.
  ///
  /// In ar, this message translates to:
  /// **'صنف'**
  String get brKindItem;

  /// No description provided for @brKindOrgs.
  ///
  /// In ar, this message translates to:
  /// **'الجهات'**
  String get brKindOrgs;

  /// No description provided for @brKindOrg.
  ///
  /// In ar, this message translates to:
  /// **'جهة'**
  String get brKindOrg;

  /// No description provided for @brNoName.
  ///
  /// In ar, this message translates to:
  /// **'بدون اسم'**
  String get brNoName;

  /// No description provided for @brNoNotesYet.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش ملاحظات عن {name}.'**
  String brNoNotesYet(String name);

  /// No description provided for @brVaultFrom.
  ///
  /// In ar, this message translates to:
  /// **'من [[{index}]].'**
  String brVaultFrom(String index);

  /// No description provided for @brRelLeadsTo.
  ///
  /// In ar, this message translates to:
  /// **'بتؤدي لـ'**
  String get brRelLeadsTo;

  /// No description provided for @brRelCoOccurs.
  ///
  /// In ar, this message translates to:
  /// **'بتحصل مع'**
  String get brRelCoOccurs;

  /// No description provided for @brRelExplains.
  ///
  /// In ar, this message translates to:
  /// **'بتفسّر'**
  String get brRelExplains;

  /// No description provided for @brRelContradicts.
  ///
  /// In ar, this message translates to:
  /// **'بتناقض'**
  String get brRelContradicts;

  /// No description provided for @brRelOther.
  ///
  /// In ar, this message translates to:
  /// **'مرتبطة بـ'**
  String get brRelOther;

  /// No description provided for @brVaultTitle.
  ///
  /// In ar, this message translates to:
  /// **'اللي زاد عارفه'**
  String get brVaultTitle;

  /// No description provided for @brVaultExported.
  ///
  /// In ar, this message translates to:
  /// **'نسخة اتصدّرت من زاد يوم {date}'**
  String brVaultExported(String date);

  /// No description provided for @brVaultOriginal.
  ///
  /// In ar, this message translates to:
  /// **'الأصل في التطبيق — التعديل هنا مابيرجعش لزاد.'**
  String get brVaultOriginal;

  /// No description provided for @brVaultLoose.
  ///
  /// In ar, this message translates to:
  /// **'ملاحظات من غير كيان'**
  String get brVaultLoose;

  /// No description provided for @brVaultLinks.
  ///
  /// In ar, this message translates to:
  /// **'روابط بين الملاحظات'**
  String get brVaultLinks;

  /// No description provided for @brMapBudget.
  ///
  /// In ar, this message translates to:
  /// **'الميزانية'**
  String get brMapBudget;

  /// No description provided for @brMapObligations.
  ///
  /// In ar, this message translates to:
  /// **'الالتزامات'**
  String get brMapObligations;

  /// No description provided for @brMapSubscriptions.
  ///
  /// In ar, this message translates to:
  /// **'الاشتراكات والأقساط'**
  String get brMapSubscriptions;

  /// No description provided for @brMapDebts.
  ///
  /// In ar, this message translates to:
  /// **'الديون'**
  String get brMapDebts;

  /// No description provided for @brMapPantry.
  ///
  /// In ar, this message translates to:
  /// **'المخزون'**
  String get brMapPantry;

  /// No description provided for @brMapShopping.
  ///
  /// In ar, this message translates to:
  /// **'قائمة التسوق'**
  String get brMapShopping;

  /// No description provided for @brMapPharmacy.
  ///
  /// In ar, this message translates to:
  /// **'صيدلية العيلة'**
  String get brMapPharmacy;

  /// No description provided for @brMapMaintenance.
  ///
  /// In ar, this message translates to:
  /// **'الصيانة'**
  String get brMapMaintenance;

  /// No description provided for @brPerMonth.
  ///
  /// In ar, this message translates to:
  /// **'{amount}/شهر'**
  String brPerMonth(String amount);

  /// No description provided for @brAskMore.
  ///
  /// In ar, this message translates to:
  /// **'وضّحلي أكتر عن {label}'**
  String brAskMore(String label);

  /// No description provided for @brLegendSolid.
  ///
  /// In ar, this message translates to:
  /// **'علاقة محسوبة فعليًا'**
  String get brLegendSolid;

  /// No description provided for @brLegendDashed.
  ///
  /// In ar, this message translates to:
  /// **'لسه برا الحساب'**
  String get brLegendDashed;

  /// No description provided for @brLegendLive.
  ///
  /// In ar, this message translates to:
  /// **'فيه رؤية حية من زاد الآن'**
  String get brLegendLive;

  /// No description provided for @brReserved.
  ///
  /// In ar, this message translates to:
  /// **'محجوز'**
  String get brReserved;

  /// No description provided for @brAvailable.
  ///
  /// In ar, this message translates to:
  /// **'متاح'**
  String get brAvailable;

  /// No description provided for @brNoItemsHere.
  ///
  /// In ar, this message translates to:
  /// **'لا يوجد عناصر هنا حالياً'**
  String get brNoItemsHere;

  /// No description provided for @brOpenScreen.
  ///
  /// In ar, this message translates to:
  /// **'فتح الشاشة'**
  String get brOpenScreen;

  /// No description provided for @brVaultSubject.
  ///
  /// In ar, this message translates to:
  /// **'شبكة زاد — أوبسيديان'**
  String get brVaultSubject;

  /// No description provided for @brVaultShare.
  ///
  /// In ar, this message translates to:
  /// **'صدّر شبكة زاد'**
  String get brVaultShare;

  /// No description provided for @brGraphTitle.
  ///
  /// In ar, this message translates to:
  /// **'شبكة زاد'**
  String get brGraphTitle;

  /// No description provided for @brExportObsidian.
  ///
  /// In ar, this message translates to:
  /// **'صدّر لأوبسيديان'**
  String get brExportObsidian;

  /// No description provided for @brExportFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجهّز الملفات. جرّب تاني.'**
  String get brExportFailed;

  /// No description provided for @brGraphEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش شبكة'**
  String get brGraphEmptyTitle;

  /// No description provided for @brGraphEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'كل ما تكلّم زاد عن ناسك وأماكنك وحاجاتك، هيظهروا هنا ويترابطوا ببعض.'**
  String get brGraphEmptyBody;

  /// No description provided for @brGraphFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجيب الشبكة'**
  String get brGraphFailed;

  /// No description provided for @brCheckNet.
  ///
  /// In ar, this message translates to:
  /// **'اتأكد من النت وجرّب تاني.'**
  String get brCheckNet;

  /// No description provided for @brGraphSemantics.
  ///
  /// In ar, this message translates to:
  /// **'شبكة فيها {count} — القايمة تحتها فيها نفس الحاجات'**
  String brGraphSemantics(int count);

  /// No description provided for @brProfileTitle.
  ///
  /// In ar, this message translates to:
  /// **'إنت مين عند زاد'**
  String get brProfileTitle;

  /// No description provided for @brProfileName.
  ///
  /// In ar, this message translates to:
  /// **'بتحب أناديك'**
  String get brProfileName;

  /// No description provided for @brProfileRole.
  ///
  /// In ar, this message translates to:
  /// **'دورك في البيت'**
  String get brProfileRole;

  /// No description provided for @brProfileAge.
  ///
  /// In ar, this message translates to:
  /// **'العمر'**
  String get brProfileAge;

  /// No description provided for @brProfileJob.
  ///
  /// In ar, this message translates to:
  /// **'شغلك'**
  String get brProfileJob;

  /// No description provided for @brProfilePayDay.
  ///
  /// In ar, this message translates to:
  /// **'بتقبض يوم كام في الشهر؟'**
  String get brProfilePayDay;

  /// No description provided for @brProfilePayEvery.
  ///
  /// In ar, this message translates to:
  /// **'بتقبض كل قد إيه'**
  String get brProfilePayEvery;

  /// No description provided for @brProfileHousehold.
  ///
  /// In ar, this message translates to:
  /// **'عدد اللي في البيت'**
  String get brProfileHousehold;

  /// No description provided for @brProfileKids.
  ///
  /// In ar, this message translates to:
  /// **'عدد العيال'**
  String get brProfileKids;

  /// No description provided for @brProfileCity.
  ///
  /// In ar, this message translates to:
  /// **'المدينة'**
  String get brProfileCity;

  /// No description provided for @brProfileDialect.
  ///
  /// In ar, this message translates to:
  /// **'اللهجة'**
  String get brProfileDialect;

  /// No description provided for @brProfileVoice.
  ///
  /// In ar, this message translates to:
  /// **'صوت زاد'**
  String get brProfileVoice;

  /// No description provided for @brStaffPantry.
  ///
  /// In ar, this message translates to:
  /// **'أمين المخزن'**
  String get brStaffPantry;

  /// No description provided for @brStaffNurse.
  ///
  /// In ar, this message translates to:
  /// **'الممرضة'**
  String get brStaffNurse;

  /// No description provided for @brStaffAccountant.
  ///
  /// In ar, this message translates to:
  /// **'المحاسب'**
  String get brStaffAccountant;

  /// No description provided for @brStaffSecretary.
  ///
  /// In ar, this message translates to:
  /// **'سكرتير العيلة'**
  String get brStaffSecretary;

  /// No description provided for @brStaffHome.
  ///
  /// In ar, this message translates to:
  /// **'مسؤول البيت'**
  String get brStaffHome;

  /// No description provided for @brStaffResearcher.
  ///
  /// In ar, this message translates to:
  /// **'الباحث'**
  String get brStaffResearcher;

  /// No description provided for @brStaffCoach.
  ///
  /// In ar, this message translates to:
  /// **'مدرّب الإعداد'**
  String get brStaffCoach;

  /// No description provided for @brStaffIntro.
  ///
  /// In ar, this message translates to:
  /// **'كل صبح الفريق بيلف على بيتك: المخزن، الصيدلية، الفلوس، العيلة، والإعدادات — ويبلّغ زاد باللي محتاج انتباه.'**
  String get brStaffIntro;

  /// No description provided for @brStaffEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'الفريق مالقاش حاجة تستاهل'**
  String get brStaffEmptyTitle;

  /// No description provided for @brStaffEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'الجولة الجاية الصبح — لو لقوا حاجة هتلاقيها هنا.'**
  String get brStaffEmptyBody;

  /// No description provided for @brStaffFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجيب ملاحظات الفريق'**
  String get brStaffFailed;

  /// No description provided for @brPullRetry.
  ///
  /// In ar, this message translates to:
  /// **'اسحب لتحت نجرب تاني.'**
  String get brPullRetry;

  /// No description provided for @brUndoAsk.
  ///
  /// In ar, this message translates to:
  /// **'ترجع في «{action}»؟'**
  String brUndoAsk(String action);

  /// No description provided for @brUndoBody.
  ///
  /// In ar, this message translates to:
  /// **'زاد هيرجّع الحاجة دي زي ما كانت قبل التعديل. مش هتقدر ترجع في الرجوع ده بعدين.'**
  String get brUndoBody;

  /// No description provided for @brUndoDone.
  ///
  /// In ar, this message translates to:
  /// **'رجعت في «{action}»'**
  String brUndoDone(String action);

  /// No description provided for @brLogFailed.
  ///
  /// In ar, this message translates to:
  /// **'مقدرتش أجيب السجل'**
  String get brLogFailed;

  /// No description provided for @brLogEmpty.
  ///
  /// In ar, this message translates to:
  /// **'لسه مفيش تعديلات'**
  String get brLogEmpty;

  /// No description provided for @brLogEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'أي حاجة زاد يسجّلها أو يعدّلها لك هتظهر هنا.'**
  String get brLogEmptyBody;

  /// No description provided for @brApplied.
  ///
  /// In ar, this message translates to:
  /// **'اتنفذ'**
  String get brApplied;

  /// No description provided for @brReverted.
  ///
  /// In ar, this message translates to:
  /// **'اترجع فيه'**
  String get brReverted;

  /// No description provided for @brRejected.
  ///
  /// In ar, this message translates to:
  /// **'اترفض'**
  String get brRejected;

  /// No description provided for @brWhyTitle.
  ///
  /// In ar, this message translates to:
  /// **'آخر التغييرات'**
  String get brWhyTitle;

  /// No description provided for @brWhyLine.
  ///
  /// In ar, this message translates to:
  /// **'تعديلات زاد الآلية على بياناتك — إيه اتغيّر، وإمتى'**
  String get brWhyLine;

  /// No description provided for @brWhyEmpty.
  ///
  /// In ar, this message translates to:
  /// **'مفيش تعديلات آلية مسجلة لسه'**
  String get brWhyEmpty;

  /// No description provided for @brAgoNow.
  ///
  /// In ar, this message translates to:
  /// **'الآن'**
  String get brAgoNow;

  /// No description provided for @brAgoMin.
  ///
  /// In ar, this message translates to:
  /// **'منذ {count} د'**
  String brAgoMin(int count);

  /// No description provided for @brAgoHour.
  ///
  /// In ar, this message translates to:
  /// **'منذ {count} س'**
  String brAgoHour(int count);

  /// No description provided for @brAgoDay.
  ///
  /// In ar, this message translates to:
  /// **'منذ {count} يوم'**
  String brAgoDay(int count);

  /// No description provided for @brPvFemale.
  ///
  /// In ar, this message translates to:
  /// **'أنثى'**
  String get brPvFemale;

  /// No description provided for @brPvMale.
  ///
  /// In ar, this message translates to:
  /// **'ذكر'**
  String get brPvMale;

  /// No description provided for @brPvVoiceBoy.
  ///
  /// In ar, this message translates to:
  /// **'صوت ولد'**
  String get brPvVoiceBoy;

  /// No description provided for @brPvVoiceGirl.
  ///
  /// In ar, this message translates to:
  /// **'صوت بنت'**
  String get brPvVoiceGirl;

  /// No description provided for @brPvFather.
  ///
  /// In ar, this message translates to:
  /// **'أب'**
  String get brPvFather;

  /// No description provided for @brPvMother.
  ///
  /// In ar, this message translates to:
  /// **'أم'**
  String get brPvMother;

  /// No description provided for @brPvHusband.
  ///
  /// In ar, this message translates to:
  /// **'زوج'**
  String get brPvHusband;

  /// No description provided for @brPvWife.
  ///
  /// In ar, this message translates to:
  /// **'زوجة'**
  String get brPvWife;

  /// No description provided for @brPvSon.
  ///
  /// In ar, this message translates to:
  /// **'ابن'**
  String get brPvSon;

  /// No description provided for @brPvDaughter.
  ///
  /// In ar, this message translates to:
  /// **'بنت'**
  String get brPvDaughter;

  /// No description provided for @brPvSingle.
  ///
  /// In ar, this message translates to:
  /// **'عايش لوحدي'**
  String get brPvSingle;

  /// No description provided for @brPvStudent.
  ///
  /// In ar, this message translates to:
  /// **'طالب'**
  String get brPvStudent;

  /// No description provided for @brPvGrandparent.
  ///
  /// In ar, this message translates to:
  /// **'جد/جدة'**
  String get brPvGrandparent;

  /// No description provided for @brPvRoleOther.
  ///
  /// In ar, this message translates to:
  /// **'غير كده'**
  String get brPvRoleOther;

  /// No description provided for @brPvAgeUnder18.
  ///
  /// In ar, this message translates to:
  /// **'أقل من ١٨'**
  String get brPvAgeUnder18;

  /// No description provided for @brPvAge18.
  ///
  /// In ar, this message translates to:
  /// **'١٨–٢٤'**
  String get brPvAge18;

  /// No description provided for @brPvAge25.
  ///
  /// In ar, this message translates to:
  /// **'٢٥–٣٤'**
  String get brPvAge25;

  /// No description provided for @brPvAge35.
  ///
  /// In ar, this message translates to:
  /// **'٣٥–٤٤'**
  String get brPvAge35;

  /// No description provided for @brPvAge45.
  ///
  /// In ar, this message translates to:
  /// **'٤٥–٥٤'**
  String get brPvAge45;

  /// No description provided for @brPvAge55.
  ///
  /// In ar, this message translates to:
  /// **'٥٥ وأكبر'**
  String get brPvAge55;

  /// No description provided for @brPvWeekly.
  ///
  /// In ar, this message translates to:
  /// **'أسبوعي'**
  String get brPvWeekly;

  /// No description provided for @brPvBiweekly.
  ///
  /// In ar, this message translates to:
  /// **'كل أسبوعين'**
  String get brPvBiweekly;

  /// No description provided for @brPvDaily.
  ///
  /// In ar, this message translates to:
  /// **'يومي'**
  String get brPvDaily;

  /// No description provided for @brPvIrregular.
  ///
  /// In ar, this message translates to:
  /// **'مش ثابت'**
  String get brPvIrregular;

  /// No description provided for @brPvMonthly.
  ///
  /// In ar, this message translates to:
  /// **'شهري'**
  String get brPvMonthly;

  /// No description provided for @brPvChildren.
  ///
  /// In ar, this message translates to:
  /// **'أولادي'**
  String get brPvChildren;

  /// No description provided for @brPvParents.
  ///
  /// In ar, this message translates to:
  /// **'أبويا أو أمي'**
  String get brPvParents;

  /// No description provided for @brPvSpouse.
  ///
  /// In ar, this message translates to:
  /// **'زوجي أو زوجتي'**
  String get brPvSpouse;

  /// No description provided for @brPvSiblings.
  ///
  /// In ar, this message translates to:
  /// **'إخواتي'**
  String get brPvSiblings;

  /// No description provided for @brPvGrandparents.
  ///
  /// In ar, this message translates to:
  /// **'جدي أو جدتي'**
  String get brPvGrandparents;

  /// No description provided for @brPvDialectSA.
  ///
  /// In ar, this message translates to:
  /// **'سعودي'**
  String get brPvDialectSA;

  /// No description provided for @brPvDialectGulf.
  ///
  /// In ar, this message translates to:
  /// **'خليجي'**
  String get brPvDialectGulf;

  /// No description provided for @brPvDialectLevant.
  ///
  /// In ar, this message translates to:
  /// **'شامي'**
  String get brPvDialectLevant;

  /// No description provided for @brPvDialectIQ.
  ///
  /// In ar, this message translates to:
  /// **'عراقي'**
  String get brPvDialectIQ;

  /// No description provided for @brPvDialectMA.
  ///
  /// In ar, this message translates to:
  /// **'مغربي'**
  String get brPvDialectMA;

  /// No description provided for @brPvDialectTN.
  ///
  /// In ar, this message translates to:
  /// **'تونسي'**
  String get brPvDialectTN;

  /// No description provided for @brPvDialectDZ.
  ///
  /// In ar, this message translates to:
  /// **'جزائري'**
  String get brPvDialectDZ;

  /// No description provided for @brPvDialectLY.
  ///
  /// In ar, this message translates to:
  /// **'ليبي'**
  String get brPvDialectLY;

  /// No description provided for @brPvDialectSD.
  ///
  /// In ar, this message translates to:
  /// **'سوداني'**
  String get brPvDialectSD;

  /// No description provided for @brPvDialectYE.
  ///
  /// In ar, this message translates to:
  /// **'يمني'**
  String get brPvDialectYE;

  /// No description provided for @brPvDialectEG.
  ///
  /// In ar, this message translates to:
  /// **'مصري'**
  String get brPvDialectEG;

  /// No description provided for @kidsSaveFailed.
  ///
  /// In ar, this message translates to:
  /// **'ماقدرناش نحفظ دلوقتي — جرّب تاني'**
  String get kidsSaveFailed;

  /// No description provided for @kidsLoadingFamily.
  ///
  /// In ar, this message translates to:
  /// **'جار تحميل بيانات العائلة...'**
  String get kidsLoadingFamily;

  /// No description provided for @kidsGreeting.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً يا {name}!'**
  String kidsGreeting(String name);

  /// No description provided for @kidsNiceDay.
  ///
  /// In ar, this message translates to:
  /// **'يوم حلو وميزانية أحلى'**
  String get kidsNiceDay;

  /// No description provided for @kidsChoresTitle.
  ///
  /// In ar, this message translates to:
  /// **'مهامي'**
  String get kidsChoresTitle;

  /// No description provided for @kidsNoChoresToday.
  ///
  /// In ar, this message translates to:
  /// **'مفيش مهام دلوقتي — استمتع بيومك!'**
  String get kidsNoChoresToday;

  /// No description provided for @kidsFamilyMessagesTitle.
  ///
  /// In ar, this message translates to:
  /// **'آخر رسائل العائلة'**
  String get kidsFamilyMessagesTitle;

  /// No description provided for @kidsOpenChat.
  ///
  /// In ar, this message translates to:
  /// **'فتح الشات'**
  String get kidsOpenChat;

  /// No description provided for @kidsNoMessagesYet.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد رسائل بعد'**
  String get kidsNoMessagesYet;

  /// No description provided for @kidsFirstMessageHint.
  ///
  /// In ar, this message translates to:
  /// **'أول رسالة في شات العيلة هتظهر هنا.'**
  String get kidsFirstMessageHint;

  /// No description provided for @kidsAvailableAllowance.
  ///
  /// In ar, this message translates to:
  /// **'مصروفك المتاح'**
  String get kidsAvailableAllowance;

  /// No description provided for @kidsSavingsGoal.
  ///
  /// In ar, this message translates to:
  /// **'هدف التوفير: {amount}'**
  String kidsSavingsGoal(String amount);

  /// No description provided for @kidsSpentOfLimit.
  ///
  /// In ar, this message translates to:
  /// **'مصروف اليوم: {spent} من {limit}'**
  String kidsSpentOfLimit(String spent, String limit);

  /// No description provided for @kidsAskMoreAllowance.
  ///
  /// In ar, this message translates to:
  /// **'محتاج مصروف زيادة؟'**
  String get kidsAskMoreAllowance;

  /// No description provided for @kidsBadgeThreeChores.
  ///
  /// In ar, this message translates to:
  /// **'3 مهام'**
  String get kidsBadgeThreeChores;

  /// No description provided for @kidsBadgeFullWeek.
  ///
  /// In ar, this message translates to:
  /// **'أسبوع كامل'**
  String get kidsBadgeFullWeek;

  /// No description provided for @kidsBadgeHalfGoal.
  ///
  /// In ar, this message translates to:
  /// **'نص الهدف'**
  String get kidsBadgeHalfGoal;

  /// No description provided for @kidsTasbihaGarden.
  ///
  /// In ar, this message translates to:
  /// **'بستان التسبيحة'**
  String get kidsTasbihaGarden;

  /// No description provided for @kidsTreeScore.
  ///
  /// In ar, this message translates to:
  /// **'شجرتك: {score} تسبيحة'**
  String kidsTreeScore(int score);

  /// No description provided for @kidsPlantTree.
  ///
  /// In ar, this message translates to:
  /// **'ازرع شجرتك!'**
  String get kidsPlantTree;

  /// No description provided for @kidsEnterAmount.
  ///
  /// In ar, this message translates to:
  /// **'اكتب المبلغ'**
  String get kidsEnterAmount;

  /// No description provided for @kidsEnterWhatYouWant.
  ///
  /// In ar, this message translates to:
  /// **'اكتب عايز تشتري إيه'**
  String get kidsEnterWhatYouWant;

  /// No description provided for @kidsRequestMoney.
  ///
  /// In ar, this message translates to:
  /// **'طلب فلوس'**
  String get kidsRequestMoney;

  /// No description provided for @kidsAllowanceChoice.
  ///
  /// In ar, this message translates to:
  /// **'مصروف'**
  String get kidsAllowanceChoice;

  /// No description provided for @kidsBuyThing.
  ///
  /// In ar, this message translates to:
  /// **'أشتري حاجة'**
  String get kidsBuyThing;

  /// No description provided for @kidsAllowanceHint.
  ///
  /// In ar, this message translates to:
  /// **'لو اتوافق، المبلغ يتضاف لرصيدك.'**
  String get kidsAllowanceHint;

  /// No description provided for @kidsPurchaseHint.
  ///
  /// In ar, this message translates to:
  /// **'لو اتوافق، المبلغ يتخصم من رصيدك.'**
  String get kidsPurchaseHint;

  /// No description provided for @kidsWhyLabel.
  ///
  /// In ar, this message translates to:
  /// **'ليه؟ (اختياري)'**
  String get kidsWhyLabel;

  /// No description provided for @kidsWhatToBuyLabel.
  ///
  /// In ar, this message translates to:
  /// **'عايز تشتري إيه؟'**
  String get kidsWhatToBuyLabel;

  /// No description provided for @kidsAmountLabel.
  ///
  /// In ar, this message translates to:
  /// **'المبلغ ({currency})'**
  String kidsAmountLabel(String currency);

  /// No description provided for @kidsWriteYourName.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسمك'**
  String get kidsWriteYourName;

  /// No description provided for @kidsChangePhotoAndName.
  ///
  /// In ar, this message translates to:
  /// **'غيّر صورتك واسمك'**
  String get kidsChangePhotoAndName;

  /// No description provided for @kidsYourName.
  ///
  /// In ar, this message translates to:
  /// **'اسمك'**
  String get kidsYourName;

  /// No description provided for @kidsPinMinDigits.
  ///
  /// In ar, this message translates to:
  /// **'أدخل 4 أرقام على الأقل'**
  String get kidsPinMinDigits;

  /// No description provided for @kidsPinWrong.
  ///
  /// In ar, this message translates to:
  /// **'PIN غلط، حاول تاني'**
  String get kidsPinWrong;

  /// No description provided for @kidsPinMismatch.
  ///
  /// In ar, this message translates to:
  /// **'الرقمين مش متطابقين، من الأول'**
  String get kidsPinMismatch;

  /// No description provided for @kidsExitNeedsParent.
  ///
  /// In ar, this message translates to:
  /// **'الخروج من وضع الأطفال محتاج PIN من ولي الأمر. اطلب من بابا أو ماما يفتحوه لك.'**
  String get kidsExitNeedsParent;

  /// No description provided for @kidsPinVerifyTitle.
  ///
  /// In ar, this message translates to:
  /// **'PIN وضع الأطفال'**
  String get kidsPinVerifyTitle;

  /// No description provided for @kidsPinSetupTitle.
  ///
  /// In ar, this message translates to:
  /// **'حدّد PIN للخروج من وضع الأطفال'**
  String get kidsPinSetupTitle;

  /// No description provided for @kidsPinConfirmTitle.
  ///
  /// In ar, this message translates to:
  /// **'أكّد الـ PIN'**
  String get kidsPinConfirmTitle;

  /// No description provided for @kidsPinNeededEachTime.
  ///
  /// In ar, this message translates to:
  /// **'هتحتاجه في كل مرة تحب تخرج من وضع الأطفال على الجهاز ده'**
  String get kidsPinNeededEachTime;

  /// No description provided for @kidsWaitAndRetry.
  ///
  /// In ar, this message translates to:
  /// **'استنى ثانية وحاول تاني'**
  String get kidsWaitAndRetry;

  /// No description provided for @settingsLimitUnset.
  ///
  /// In ar, this message translates to:
  /// **'لسه متحددش'**
  String get settingsLimitUnset;

  /// No description provided for @settingsMonthlyLimitTitle.
  ///
  /// In ar, this message translates to:
  /// **'السقف الشهري'**
  String get settingsMonthlyLimitTitle;

  /// No description provided for @settingsSalaryDayTitle.
  ///
  /// In ar, this message translates to:
  /// **'يوم الراتب'**
  String get settingsSalaryDayTitle;

  /// No description provided for @settingsUiSoundsTitle.
  ///
  /// In ar, this message translates to:
  /// **'أصوات الواجهة'**
  String get settingsUiSoundsTitle;

  /// No description provided for @settingsUiSoundsSubtitle.
  ///
  /// In ar, this message translates to:
  /// **'نغمة قصيرة لما تسجل مصروف، أو تمسح فاتورة، أو تحقق هدف'**
  String get settingsUiSoundsSubtitle;

  /// No description provided for @settingsPendingOne.
  ///
  /// In ar, this message translates to:
  /// **'فيه تعديل محفوظ على تليفونك ولسه ما اتبعتش. هيروح لوحده أول ما يبقى في نت.'**
  String get settingsPendingOne;

  /// No description provided for @settingsPendingMany.
  ///
  /// In ar, this message translates to:
  /// **'فيه {count} تعديلات محفوظة على تليفونك ولسه ما اتبعتش. هيروحوا لوحدهم أول ما يبقى في نت.'**
  String settingsPendingMany(int count);

  /// No description provided for @settingsNotificationsTitle.
  ///
  /// In ar, this message translates to:
  /// **'السماح بقراءة الإشعارات'**
  String get settingsNotificationsTitle;

  /// No description provided for @settingsCheckAgain.
  ///
  /// In ar, this message translates to:
  /// **'تحقق تاني'**
  String get settingsCheckAgain;

  /// No description provided for @settingsBankNotGranted.
  ///
  /// In ar, this message translates to:
  /// **'مش مسموح — زاد مش بيشوف رسايل البنك'**
  String get settingsBankNotGranted;

  /// No description provided for @settingsBankStalled.
  ///
  /// In ar, this message translates to:
  /// **'محتاجة تشغيل — مفيش ولا إشعار وصل من يومين'**
  String get settingsBankStalled;

  /// No description provided for @settingsBankFlowing.
  ///
  /// In ar, this message translates to:
  /// **'شغّال، والرسايل بتوصل'**
  String get settingsBankFlowing;

  /// No description provided for @settingsBankReassure.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيقرا الإشعار بس عشان يسجّل المصروف — مش بيبعت رسايل ولا بيكتب حاجة.'**
  String get settingsBankReassure;

  /// No description provided for @settingsOpenSystemSettings.
  ///
  /// In ar, this message translates to:
  /// **'افتح إعدادات النظام'**
  String get settingsOpenSystemSettings;

  /// No description provided for @settingsEnableStepByStep.
  ///
  /// In ar, this message translates to:
  /// **'فعّلها خطوة بخطوة'**
  String get settingsEnableStepByStep;

  /// No description provided for @settingsSalaryDayPrompt.
  ///
  /// In ar, this message translates to:
  /// **'الراتب بينزل إمتى؟'**
  String get settingsSalaryDayPrompt;

  /// No description provided for @settingsCycleExplainer.
  ///
  /// In ar, this message translates to:
  /// **'زاد بيحسب الدورة من اليوم ده لحد اليوم اللي قبله الشهر اللي بعده — مش من أول الشهر التقويمي.'**
  String get settingsCycleExplainer;

  /// No description provided for @settingsFromMonthStart.
  ///
  /// In ar, this message translates to:
  /// **'من أول الشهر'**
  String get settingsFromMonthStart;

  /// No description provided for @settingsCalendarUnset.
  ///
  /// In ar, this message translates to:
  /// **'من أول الشهر (لسه مش متحدد)'**
  String get settingsCalendarUnset;

  /// No description provided for @settingsDayN.
  ///
  /// In ar, this message translates to:
  /// **'يوم {day}'**
  String settingsDayN(int day);

  /// No description provided for @settingsDayOfMonth.
  ///
  /// In ar, this message translates to:
  /// **'يوم {day} من كل شهر'**
  String settingsDayOfMonth(int day);

  /// No description provided for @settingsShortMonthNote.
  ///
  /// In ar, this message translates to:
  /// **'الشهور القصيرة بتتحسب من آخر يوم فيها'**
  String get settingsShortMonthNote;

  /// No description provided for @limitEditBalanceLine.
  ///
  /// In ar, this message translates to:
  /// **'اكتب رصيدك الحالي وزاد يمشي عليه: كل دخل بيزوّده وكل مصروف بينقّصه.'**
  String get limitEditBalanceLine;

  /// No description provided for @limitFinalWord.
  ///
  /// In ar, this message translates to:
  /// **'الرقم ده كلمتك الأخيرة — لو زاد حسب غلط، صحّحه من هنا وهو هيمشي عليه.'**
  String get limitFinalWord;

  /// No description provided for @limitSavedLocally.
  ///
  /// In ar, this message translates to:
  /// **'هيتسجّل على تليفونك على طول، وهيتبعت أول ما يبقى في نت.'**
  String get limitSavedLocally;

  /// No description provided for @limitSavedNotSynced.
  ///
  /// In ar, this message translates to:
  /// **'اتسجل على التليفون، بس لسه ماوصلش للسيرفر. هنعيد المحاولة.'**
  String get limitSavedNotSynced;

  /// No description provided for @limitStartLogging.
  ///
  /// In ar, this message translates to:
  /// **'ابدأ بتسجيل أول مصروف — صوّر فاتورة أو اطلب من زاد'**
  String get limitStartLogging;

  /// No description provided for @limitEditCategory.
  ///
  /// In ar, this message translates to:
  /// **'تعديل التصنيف'**
  String get limitEditCategory;

  /// No description provided for @limitRemainingCommitted.
  ///
  /// In ar, this message translates to:
  /// **'متبقي {balance} {currency} · محجوز {committed} {currency}'**
  String limitRemainingCommitted(String balance, String currency, String committed);

  /// No description provided for @limitAvailable.
  ///
  /// In ar, this message translates to:
  /// **'متاح: {amount} {currency}'**
  String limitAvailable(String amount, String currency);

  /// No description provided for @balNoBudget.
  ///
  /// In ar, this message translates to:
  /// **'لسه محددتش ميزانيتك'**
  String get balNoBudget;

  /// No description provided for @balAvailableDays.
  ///
  /// In ar, this message translates to:
  /// **'المتاح {amount} {currency}، باقي {n} يوم'**
  String balAvailableDays(String amount, String currency, int n);

  /// No description provided for @balSpentPeriod.
  ///
  /// In ar, this message translates to:
  /// **'اتصرف الفترة دي'**
  String get balSpentPeriod;

  /// No description provided for @balAskBudget.
  ///
  /// In ar, this message translates to:
  /// **'قوللي ميزانيتك الشهرية، وأقدر أقولك المتاح ليك كل يوم.'**
  String get balAskBudget;

  /// No description provided for @balThisMonth.
  ///
  /// In ar, this message translates to:
  /// **'المتاح هذا الشهر'**
  String get balThisMonth;

  /// No description provided for @balThisCycle.
  ///
  /// In ar, this message translates to:
  /// **'المتاح في دورة الراتب'**
  String get balThisCycle;

  /// No description provided for @balSpent.
  ///
  /// In ar, this message translates to:
  /// **'المصروف {amount} {currency}'**
  String balSpent(String amount, String currency);

  /// No description provided for @balReserved.
  ///
  /// In ar, this message translates to:
  /// **'محجوز {amount} {currency}'**
  String balReserved(String amount, String currency);

  /// No description provided for @balQuick.
  ///
  /// In ar, this message translates to:
  /// **'خصم سريع'**
  String get balQuick;

  /// No description provided for @balEditBudget.
  ///
  /// In ar, this message translates to:
  /// **'تعديل الميزانية'**
  String get balEditBudget;

  /// No description provided for @balOnPace.
  ///
  /// In ar, this message translates to:
  /// **'ماشي صح مع الميزانية، عدّى {n}٪ من الفترة'**
  String balOnPace(int n);

  /// No description provided for @balAhead.
  ///
  /// In ar, this message translates to:
  /// **'الصرف أسرع من الأيام'**
  String get balAhead;

  /// No description provided for @priceSent.
  ///
  /// In ar, this message translates to:
  /// **'تم تسجيل السعر بنجاح! شكراً على مساهمتك.'**
  String get priceSent;

  /// No description provided for @priceTitle.
  ///
  /// In ar, this message translates to:
  /// **'سجّل السعر'**
  String get priceTitle;

  /// No description provided for @priceIntro.
  ///
  /// In ar, this message translates to:
  /// **'ساهم في تحديث أسعار السوق الحية. بيانات العائلة تساعد تنبؤات أفضل.'**
  String get priceIntro;

  /// No description provided for @priceItem.
  ///
  /// In ar, this message translates to:
  /// **'اسم السلعة'**
  String get priceItem;

  /// No description provided for @priceItemHint.
  ///
  /// In ar, this message translates to:
  /// **'مثل: خبز، لبن، بيض'**
  String get priceItemHint;

  /// No description provided for @priceErrItem.
  ///
  /// In ar, this message translates to:
  /// **'اكتب اسم الصنف'**
  String get priceErrItem;

  /// No description provided for @priceErrLong.
  ///
  /// In ar, this message translates to:
  /// **'الاسم طويل أوي'**
  String get priceErrLong;

  /// No description provided for @priceCategory.
  ///
  /// In ar, this message translates to:
  /// **'الفئة'**
  String get priceCategory;

  /// No description provided for @priceCat.
  ///
  /// In ar, this message translates to:
  /// **'{cat, select, bread{خبز ومخبوزات} milk{لبن وألبان} eggs{بيض} oil{زيوت} vegetables{خضار} fruits{فاكهة} other{عام}}'**
  String priceCat(String cat);

  /// No description provided for @pricePrice.
  ///
  /// In ar, this message translates to:
  /// **'السعر'**
  String get pricePrice;

  /// No description provided for @pricePriceHint.
  ///
  /// In ar, this message translates to:
  /// **'مثل: 15.50'**
  String get pricePriceHint;

  /// No description provided for @priceErrNone.
  ///
  /// In ar, this message translates to:
  /// **'اكتب السعر'**
  String get priceErrNone;

  /// No description provided for @priceErrHigh.
  ///
  /// In ar, this message translates to:
  /// **'الرقم ده كبير أوي'**
  String get priceErrHigh;

  /// No description provided for @priceArea.
  ///
  /// In ar, this message translates to:
  /// **'المنطقة'**
  String get priceArea;

  /// No description provided for @priceStore.
  ///
  /// In ar, this message translates to:
  /// **'اسم المتجر (اختياري)'**
  String get priceStore;

  /// No description provided for @priceSend.
  ///
  /// In ar, this message translates to:
  /// **'أرسل السعر'**
  String get priceSend;

  /// No description provided for @compNone.
  ///
  /// In ar, this message translates to:
  /// **'من غير'**
  String get compNone;

  /// No description provided for @compAccBow.
  ///
  /// In ar, this message translates to:
  /// **'فيونكة'**
  String get compAccBow;

  /// No description provided for @compAccGlasses.
  ///
  /// In ar, this message translates to:
  /// **'نضارة'**
  String get compAccGlasses;

  /// No description provided for @compAccFlower.
  ///
  /// In ar, this message translates to:
  /// **'وردة'**
  String get compAccFlower;

  /// No description provided for @compItemSunglasses.
  ///
  /// In ar, this message translates to:
  /// **'نضارة شمس'**
  String get compItemSunglasses;

  /// No description provided for @compItemWinterHat.
  ///
  /// In ar, this message translates to:
  /// **'طاقية شتوي'**
  String get compItemWinterHat;

  /// No description provided for @compItemChefHat.
  ///
  /// In ar, this message translates to:
  /// **'طاقية الشيف'**
  String get compItemChefHat;

  /// No description provided for @compItemShemagh.
  ///
  /// In ar, this message translates to:
  /// **'شماغ'**
  String get compItemShemagh;

  /// No description provided for @compItemGradCap.
  ///
  /// In ar, this message translates to:
  /// **'طاقية التخرج'**
  String get compItemGradCap;

  /// No description provided for @compItemMorning.
  ///
  /// In ar, this message translates to:
  /// **'الصبح'**
  String get compItemMorning;

  /// No description provided for @compItemNight.
  ///
  /// In ar, this message translates to:
  /// **'بالليل'**
  String get compItemNight;

  /// No description provided for @compItemGarden.
  ///
  /// In ar, this message translates to:
  /// **'الجنينة'**
  String get compItemGarden;

  /// No description provided for @compItemKitchen.
  ///
  /// In ar, this message translates to:
  /// **'المطبخ'**
  String get compItemKitchen;

  /// No description provided for @compItemStars.
  ///
  /// In ar, this message translates to:
  /// **'سما النجوم'**
  String get compItemStars;

  /// No description provided for @compItemShilla.
  ///
  /// In ar, this message translates to:
  /// **'الشلة'**
  String get compItemShilla;

  /// No description provided for @compOpenLevel.
  ///
  /// In ar, this message translates to:
  /// **'يتفتح عند لفل {n}'**
  String compOpenLevel(int n);

  /// No description provided for @compOpenInvite.
  ///
  /// In ar, this message translates to:
  /// **'{n, plural, =1{يتفتح لما صاحب يسجّل} other{يتفتح لما {n} صحاب يسجّلوا}}'**
  String compOpenInvite(int n);

  /// No description provided for @compOpenPlus.
  ///
  /// In ar, this message translates to:
  /// **'هدية مع اشتراك بلس'**
  String get compOpenPlus;

  /// No description provided for @compOpenRamadan.
  ///
  /// In ar, this message translates to:
  /// **'في رمضان بس'**
  String get compOpenRamadan;

  /// No description provided for @compOpenEid.
  ///
  /// In ar, this message translates to:
  /// **'في العيد بس'**
  String get compOpenEid;

  /// No description provided for @compLineZado.
  ///
  /// In ar, this message translates to:
  /// **'أهلاً! أنا زادو، معاك في أي حاجة تخص البيت.'**
  String get compLineZado;

  /// No description provided for @compLineBasbous.
  ///
  /// In ar, this message translates to:
  /// **'وفّرنا النهارده؟ يبقى نستاهل حتة بسبوسة.'**
  String get compLineBasbous;

  /// No description provided for @compLineFella.
  ///
  /// In ar, this message translates to:
  /// **'البيت ريحته فل لما كل حاجة متسجلة في مكانها.'**
  String get compLineFella;

  /// No description provided for @compLineFelfool.
  ///
  /// In ar, this message translates to:
  /// **'يلا يا بطل! تحدي الأسبوع: نوفّر ١٠٠ ونكسب.'**
  String get compLineFelfool;

  /// No description provided for @compLineMishmish.
  ///
  /// In ar, this message translates to:
  /// **'التلاجة مليانة والبيت دافي؟ يبقى أنا مبسوط.'**
  String get compLineMishmish;

  /// No description provided for @compLineToota.
  ///
  /// In ar, this message translates to:
  /// **'تعالى نرسم خطة الشهر سوا.'**
  String get compLineToota;

  /// No description provided for @compLineFanoos.
  ///
  /// In ar, this message translates to:
  /// **'رمضان كريم! جهزت لك قائمة السحور.'**
  String get compLineFanoos;

  /// No description provided for @compLineMaamoul.
  ///
  /// In ar, this message translates to:
  /// **'عيدكم مبارك! العيدية اتسجلت؟'**
  String get compLineMaamoul;

  /// No description provided for @compInviteText.
  ///
  /// In ar, this message translates to:
  /// **'جرّب زاد — بيرتب لك فلوس البيت ومعاك رفيق بيكبر معاك.\n\nلما تسجّل اكتب كود صاحبك: {code}\nوهتاخد ١٠٠ بذرة هدية أول ما تسجل أول مصروف.'**
  String compInviteText(String code);

  /// No description provided for @petDreamTalked.
  ///
  /// In ar, this message translates to:
  /// **'حلمت بالليل إن «{what}» قعد يحكيلي عن امبارح… وفهمت إنك كنت محتاجه'**
  String petDreamTalked(String what);

  /// No description provided for @petDreamMarket.
  ///
  /// In ar, this message translates to:
  /// **'حلمت إني ماشي في سوق كبير، وكل محل اسمه «{what}» امبارح كان يومه'**
  String petDreamMarket(String what);

  /// No description provided for @petDreamChase.
  ///
  /// In ar, this message translates to:
  /// **'حلمت بالليل إن «{what}» بيجري ورايا'**
  String petDreamChase(String what);

  /// No description provided for @petDreamPlay.
  ///
  /// In ar, this message translates to:
  /// **'حلمت إني بلعب مع «{what}». هو كان أكبر حاجة امبارح'**
  String petDreamPlay(String what);

  /// No description provided for @petWeekDoneGrown.
  ///
  /// In ar, this message translates to:
  /// **'{n} أيام من ٧ الأسبوع ده… ده بيت بيعرف طريقه'**
  String petWeekDoneGrown(int n);

  /// No description provided for @petWeekDoneYoung.
  ///
  /// In ar, this message translates to:
  /// **'{n} أيام الأسبوع ده! أنا كبرت من الفرحة'**
  String petWeekDoneYoung(int n);

  /// No description provided for @petWeekSomeGrown.
  ///
  /// In ar, this message translates to:
  /// **'سجّلنا {n} أيام الأسبوع ده. خطوة خطوة بنوصل'**
  String petWeekSomeGrown(int n);

  /// No description provided for @petWeekSomeYoung.
  ///
  /// In ar, this message translates to:
  /// **'{n} أيام سجّلناهم سوا! نكمّل؟'**
  String petWeekSomeYoung(int n);

  /// No description provided for @petWeekNewGrown.
  ///
  /// In ar, this message translates to:
  /// **'أسبوع جديد، صفحة بيضا. أنا هنا لما تحب'**
  String get petWeekNewGrown;

  /// No description provided for @petWeekNewYoung.
  ///
  /// In ar, this message translates to:
  /// **'أسبوع جديد! نلعب لعبة «سجّل مصروف»؟'**
  String get petWeekNewYoung;

  /// No description provided for @camSumAdded.
  ///
  /// In ar, this message translates to:
  /// **'{n} منتج جديد'**
  String camSumAdded(int n);

  /// No description provided for @camSumTopped.
  ///
  /// In ar, this message translates to:
  /// **'تحديث كمية {n}'**
  String camSumTopped(int n);

  /// No description provided for @camSumTicked.
  ///
  /// In ar, this message translates to:
  /// **'شُطب {n} من النواقص'**
  String camSumTicked(int n);

  /// No description provided for @camSumNone.
  ///
  /// In ar, this message translates to:
  /// **'لا تغييرات'**
  String get camSumNone;

  /// No description provided for @camSumOffline.
  ///
  /// In ar, this message translates to:
  /// **'الأصناف هتدخل المخزن أول ما النت يرجع'**
  String get camSumOffline;

  /// No description provided for @camReceiptName.
  ///
  /// In ar, this message translates to:
  /// **'فاتورة'**
  String get camReceiptName;

  /// No description provided for @camPharmacyName.
  ///
  /// In ar, this message translates to:
  /// **'صيدلية'**
  String get camPharmacyName;
}

class _ZadL10nDelegate extends LocalizationsDelegate<ZadL10n> {
  const _ZadL10nDelegate();

  @override
  Future<ZadL10n> load(Locale locale) {
    return SynchronousFuture<ZadL10n>(lookupZadL10n(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>['ar', 'en', 'tr'].contains(locale.languageCode);

  @override
  bool shouldReload(_ZadL10nDelegate old) => false;
}

ZadL10n lookupZadL10n(Locale locale) {

  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'ar': {
  switch (locale.countryCode) {
    case 'SA': return ZadL10nArSa();
   }
  break;
   }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar': return ZadL10nAr();
    case 'en': return ZadL10nEn();
    case 'tr': return ZadL10nTr();
  }

  throw FlutterError(
    'ZadL10n.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.'
  );
}
