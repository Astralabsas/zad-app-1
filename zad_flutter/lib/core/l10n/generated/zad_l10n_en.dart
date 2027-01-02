// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'zad_l10n.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class ZadL10nEn extends ZadL10n {
  ZadL10nEn([String locale = 'en']) : super(locale);

  @override
  String get purchaseOtherAccount => 'A Google Play purchase was made from another Zad account. Sign in with the account you paid from to activate it.';

  @override
  String get appTitle => 'Zad';

  @override
  String get splashSlogan => 'Smart planning for a calm home';

  @override
  String get splashPrivacy => 'Your data privacy always comes first';

  @override
  String get settingsLanguageSection => 'Language';

  @override
  String get languageSystem => 'Same as phone';

  @override
  String get languageArabic => 'العربية';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageTurkish => 'Türkçe';

  @override
  String get authTagline => 'Smart running for a calm home';

  @override
  String get authSignInTitle => 'Sign in';

  @override
  String get authSignInSubtitle => 'Enter your email and password';

  @override
  String get authEmail => 'Email';

  @override
  String get authPassword => 'Password';

  @override
  String get authTogglePassword => 'Show or hide password';

  @override
  String get authForgotPassword => 'Forgot your password?';

  @override
  String get authSignInButton => 'Sign in';

  @override
  String get authNoAccount => 'Don\'t have an account? ';

  @override
  String get authSignUpNow => 'Sign up now';

  @override
  String get authResetTitle => 'Reset password';

  @override
  String get authResetBody => 'Enter your email. We\'ll send you a link to reset your password.';

  @override
  String get authResetSent => 'Link sent!';

  @override
  String get authNewPasswordTitle => 'New password';

  @override
  String get authNewPasswordBody => 'Type the new password for your account.';

  @override
  String get authNewPasswordSave => 'Save';

  @override
  String get authNewPasswordDone => 'Your password was changed.';

  @override
  String get authResetLinkDead => 'This password reset link no longer works. Ask for a new one and open it on this phone.';

  @override
  String get commonClose => 'Close';

  @override
  String get commonSend => 'Send';

  @override
  String get authTermsDecline => 'Decline';

  @override
  String get authTermsAccept => 'Agree and continue';

  @override
  String get authCountry => 'Country';

  @override
  String get authPickCountry => 'Choose your country';

  @override
  String get authSignUpTitle => 'Create account';

  @override
  String get authSignUpSubtitle => 'Enter your details to continue';

  @override
  String get authName => 'Your name';

  @override
  String get authNameHint => 'Sara Ahmed';

  @override
  String get authAgreeTo => 'I agree to ';

  @override
  String get authTermsLink => 'the terms and privacy policy';

  @override
  String get authSignUpDone => 'You\'re signed up! Taking you in…';

  @override
  String get authHaveAccount => 'Already have an account? ';

  @override
  String get authSignOut => 'Sign out';

  @override
  String get authSignOutTitle => 'Sign out?';

  @override
  String get authSignOutBody => 'You\'ll need to sign in again to reach your accounts.';

  @override
  String get commonWait => 'Wait';

  @override
  String get adInlineLabel => 'Ad';

  @override
  String get authSignOutConfirm => 'Sign out';

  @override
  String get authErrorInvalidCredentials => 'The email or password is wrong.';

  @override
  String get authErrorEmailTaken => 'This email already has an account. Try signing in with it, or reset the password.';

  @override
  String get authErrorWeakPassword => 'The password is too short — use at least 6 characters.';

  @override
  String get authErrorInvalidEmail => 'This email doesn\'t look right.';

  @override
  String get authErrorEmailNotConfirmed => 'You still need to confirm your email. Check your inbox for the link we sent.';

  @override
  String get authErrorRateLimited => 'Too many tries in a short time. Wait a little and try again.';

  @override
  String get authErrorSignupDisabled => 'Sign-up is closed right now.';

  @override
  String get authErrorUserBanned => 'This account is suspended.';

  @override
  String get authErrorOffline => 'No internet connection — signing in needs one.';

  @override
  String get authErrorServer => 'The service isn\'t answering right now. Try again in a bit.';

  @override
  String get authErrorUnknown => 'Something unexpected went wrong. Try again.';

  @override
  String authSignOutPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes haven\'t reached the server yet. If you sign out now they won\'t be sent. Better to wait until you\'re back online.',
      one: 'One change hasn\'t reached the server yet. If you sign out now it won\'t be sent. Better to wait until you\'re back online.',
    );
    return '$_temp0';
  }

  @override
  String get paywallBasicTitle => 'Basic';

  @override
  String get paywallBasicBadge => 'Best value';

  @override
  String get paywallBasicPerkNoAds => 'No ads at all';

  @override
  String get paywallBasicPerkAttempts => '3,000 attempts a month (about 100 a day)';

  @override
  String get paywallBasicPerkPriority => 'Priority at busy times, and Zad remembers your conversations longer';

  @override
  String get paywallBasicPerkTelegram => 'Photos and voice notes in the Telegram bot';

  @override
  String get paywallPlusTitle => 'Plus';

  @override
  String get paywallPlusBadge => 'Most popular';

  @override
  String get paywallAllBasicPerks => 'Everything in Basic';

  @override
  String get paywallPlusPerkAttempts => '6,000 attempts a month (about 200 a day)';

  @override
  String get paywallPlusPerkDaily => 'Enough for receipt scans and a deep analysis every day';

  @override
  String get paywallFamilyTitle => 'Family';

  @override
  String get paywallFamilyBadge => 'Biggest allowance';

  @override
  String get paywallFamilyPerkAttempts => '9,000 attempts a month (about 300 a day)';

  @override
  String get paywallFamilyPerkHeavy => 'For whoever leans on Zad most at home';

  @override
  String get paywallNoPlayTitle => 'Google Play isn\'t available';

  @override
  String get paywallNoPlayBody => 'Subscriptions go through Google Play. If Zad was installed from a file rather than the store, install it from Google Play and subscribe here.';

  @override
  String get paywallNotOnPlayTitle => 'This plan isn\'t in the store yet';

  @override
  String get paywallNotOnPlayBody => 'This plan isn\'t live on Google Play yet. Try again soon.';

  @override
  String get paywallFailedTitle => 'We couldn\'t open Google Play';

  @override
  String get paywallFailedBody => 'Something went wrong opening the payment. Check your connection and try again.';

  @override
  String get commonOk => 'OK';

  @override
  String get paywallTitle => 'Zad Premium (Zad VIP)';

  @override
  String get paywallHeadline => 'Choose the Zad plan that fits your family';

  @override
  String get paywallSubhead => 'No ads, more attempts, priority at busy times — paid through the official Google Play store.';

  @override
  String get paywallSafePayment => 'Safe, secure payment';

  @override
  String get paywallBillingNote => 'Payment and renewal go securely through your Google Play account, and you can cancel any time from the store.';

  @override
  String get paywallStayFree => 'Or stay on the free plan';

  @override
  String get paywallFreeTerms => 'Every day: 30 messages. Every 2 hours: 3 voice questions and 2 images. Logging expenses is always free. A deep analysis costs 3 messages.';

  @override
  String get paywallFromPlay => 'From Google Play';

  @override
  String get paywallAutoRenew => 'Monthly, renews automatically';

  @override
  String paywallSubscribeTo(String plan) {
    return 'Subscribe to $plan on Google Play';
  }

  @override
  String paywallAttemptsPerMonth(int count) {
    return '$count attempts a month';
  }

  @override
  String get paywallPeriodMonthly => 'Monthly';

  @override
  String get paywallPeriodYearly => 'Yearly';

  @override
  String get paywallAutoRenewYearly => 'Yearly, renews automatically';

  @override
  String paywallPricePerYear(String price) {
    return '$price a year';
  }

  @override
  String paywallPricePerMonth(String price) {
    return '$price a month';
  }

  @override
  String paywallStatePlan(String plan) {
    return 'Your plan now: $plan';
  }

  @override
  String get paywallStateInvite => 'Pick the plan that fits your home';

  @override
  String get navHome => 'Home';

  @override
  String get navHomeStock => 'My home';

  @override
  String get navMore => 'More';

  @override
  String get navFamily => 'Family';

  @override
  String get navVoiceAssistant => 'Zad — voice assistant';

  @override
  String get navCamera => 'Photograph receipts and products';

  @override
  String get pulseOneSaved => 'one thing saved';

  @override
  String get pulseTwoSaved => 'two things saved';

  @override
  String pulseFewSaved(int n) {
    return '$n things saved';
  }

  @override
  String pulseManySaved(int n) {
    return '$n things saved';
  }

  @override
  String pulseOffline(String what) {
    return 'No internet — $what, sent as soon as you\'re back online';
  }

  @override
  String get pulseThinking => 'Zad is thinking…';

  @override
  String get pulseSyncing => 'Syncing…';

  @override
  String get authPreparingAccount => 'Getting your account ready…';

  @override
  String get shareTooLarge => 'The file is too big for Zad to read in one go — send a smaller one';

  @override
  String get shareUnsupported => 'Zad reads text, pictures, PDF and CSV files only';

  @override
  String get shareUnreadable => 'I couldn\'t open what was shared — try sending it again';

  @override
  String get shareWhatImage => 'What is this picture?';

  @override
  String get shareWhatImageHint => 'Zad will read it and show you what it found before saving anything';

  @override
  String get shareReceipt => 'A shopping receipt';

  @override
  String get shareStatement => 'A bank statement';

  @override
  String get drawerCompanion => 'Zad\'s companion';

  @override
  String get drawerBrain => 'Zad\'s brain';

  @override
  String get drawerAppointments => 'My appointments';

  @override
  String get drawerPlaces => 'My places';

  @override
  String get drawerObligations => 'My commitments';

  @override
  String get drawerPlans => 'Zad\'s monthly plans';

  @override
  String get drawerShopping => 'Shopping list';

  @override
  String get drawerPharmacy => 'Family pharmacy';

  @override
  String get drawerMaintenance => 'Home maintenance';

  @override
  String get drawerDocuments => 'My documents';

  @override
  String get drawerNearby => 'Shops nearby';

  @override
  String get drawerTips => 'Zad\'s tips';

  @override
  String get drawerTasbiha => 'Tasbiha';

  @override
  String get drawerNotifications => 'Notifications';

  @override
  String get drawerAccount => 'My account';

  @override
  String get drawerGroupZad => 'Zad';

  @override
  String get drawerGroupMoney => 'Money';

  @override
  String get drawerRoomHome => 'Home';

  @override
  String get drawerFamilyMembers => 'Members';

  @override
  String get drawerReceipt => 'Receipt';

  @override
  String get drawerSavings => 'Savings';

  @override
  String get apptAddCta => 'Add an appointment';

  @override
  String get apptAskZad => 'Tell Zad';

  @override
  String get subsAddFirst => 'Add the first one';

  @override
  String get placesOrbitHome => 'Home';

  @override
  String get placesOrbitCaption => 'Closest to home means you go most often, not the real distance.';

  @override
  String placesHabitVisits(int count) {
    return '$count visits';
  }

  @override
  String placesHabitVisitsOn(int count, String day) {
    return '$count visits · usually $day';
  }

  @override
  String placesOrbitNode(String name, int count) {
    return '$name, $count visits';
  }

  @override
  String get memoryGraphResetView => 'Put the graph back';

  @override
  String get drawerKidsMode => 'Kids mode';

  @override
  String get drawerFullMode => 'Full mode';

  @override
  String get shellOpenProfile => 'Tap to see your profile';

  @override
  String get shellZadUser => 'Zad user';

  @override
  String get shellHello => 'Welcome';

  @override
  String shellHelloName(String name) {
    return 'Hello, $name';
  }

  @override
  String shellCompanionTag(String name, int level) {
    return '$name · level $level';
  }

  @override
  String widgetSeasonTomorrow(String name) {
    return '$name is tomorrow';
  }

  @override
  String widgetSeasonTwoDays(String name) {
    return 'Two days to $name';
  }

  @override
  String widgetSeasonDays(int n, String name) {
    return '$n days to $name';
  }

  @override
  String homeFxExcluded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions left out of the total — their currency has no exchange rate',
      one: 'One transaction left out of the total — its currency has no exchange rate',
    );
    return '$_temp0';
  }

  @override
  String get homeBankListening => 'Listening to bank messages and updating your balance';

  @override
  String get homeBankStopped => 'Bank message reading needs turning on — tap to fix';

  @override
  String get homeBirthday => 'Happy birthday!';

  @override
  String homeBirthdayName(String who) {
    return 'Happy birthday, $who!';
  }

  @override
  String get homeBirthdayWish => 'Zad wishes you a lovely year full of good things and peace of mind.';

  @override
  String get homeBirthdayThanks => 'Thank you, Zad';

  @override
  String get commonHide => 'Hide';

  @override
  String homeStoriesLabel(String name) {
    return 'Zad\'s stories: $name';
  }

  @override
  String get homeStories => 'Zad\'s stories';

  @override
  String get homeCloseDay => 'Close your day';

  @override
  String get homeCloseDayHint => 'Ten seconds: did you pay cash for anything today? And your companion gets dinner';

  @override
  String get coverageBlind => 'I can\'t see any spending this cycle yet';

  @override
  String get coverageBlindHint => 'Close your day or link your bank so I can see';

  @override
  String get coverageFull => 'I can see nearly all your spending';

  @override
  String get coverageFullHint => 'Keep it up — the numbers above are real';

  @override
  String coveragePartial(String share) {
    return 'I can see about $share of your spending';
  }

  @override
  String get coveragePartialHint => 'Close your day or link your bank so I can see more';

  @override
  String get briefTitle => 'Zad\'s brief for today';

  @override
  String get briefAllGood => 'All good — nothing urgent today.';

  @override
  String get briefAskZad => 'Ask Zad anything';

  @override
  String get glanceStockTitle => 'Stock health and shortages';

  @override
  String get glanceStockSubtitle => 'Watching spoilage and what you really need';

  @override
  String get glanceOpenStock => 'Open the pantry →';

  @override
  String get glanceStockHealth => 'Pantry health';

  @override
  String glanceStockPercent(int percent) {
    return '$percent% stocked';
  }

  @override
  String get glanceStockEmpty => 'The pantry is empty';

  @override
  String get glanceStockEmptyHint => 'Photograph a supermarket receipt or add your items, and Zad tells you what\'s running out before you need it';

  @override
  String glanceLowCount(int count) {
    return '$count running low';
  }

  @override
  String get glanceExpired => 'Expired';

  @override
  String glanceDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '1 day left',
    );
    return '$_temp0';
  }

  @override
  String glanceQtyLeft(String qty) {
    return '$qty left';
  }

  @override
  String get glanceRunningOut => 'Running out';

  @override
  String get glanceAddToCart => 'Add to the list';

  @override
  String get glancePharmacyEmptyLabel => 'No medicines yet';

  @override
  String glanceAdherence(int percent, String verdict) {
    return 'Doses taken: $percent% • $verdict';
  }

  @override
  String get glanceAdherenceGood => 'on track';

  @override
  String get glanceAdherenceLow => 'needs attention';

  @override
  String glanceActiveMedicines(int count) {
    return '$count active medicines • still gathering how doses go';
  }

  @override
  String get glancePharmacyTitle => 'Family pharmacy and doses';

  @override
  String get glanceOpenPharmacy => 'Open the pharmacy →';

  @override
  String get glancePharmacyEmpty => 'The pharmacy is empty';

  @override
  String get glancePharmacyEmptyHint => 'Photograph a medicine strip or add it by hand, and Zad reminds you of doses and warns you before it runs out';

  @override
  String get glanceNextDose => 'Next dose';

  @override
  String get glanceTookDose => 'I took it';

  @override
  String glanceDosesPerDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count doses a day',
      one: '1 dose a day',
    );
    return '$_temp0';
  }

  @override
  String get glanceSubsTitle => 'Monthly subscriptions';

  @override
  String get glanceSubsNone => 'No subscriptions yet';

  @override
  String glanceSubsTotal(String amount) {
    return 'Monthly total: $amount';
  }

  @override
  String get glanceSeeAll => 'See all →';

  @override
  String get glanceSubsEmpty => 'No subscriptions yet';

  @override
  String get glanceSubsEmptyHint => 'Add your monthly subscriptions so Zad counts them in what\'s available and reminds you of renewals';

  @override
  String glanceNextRenewal(String title) {
    return 'Next renewal: $title';
  }

  @override
  String glanceInstalment(String amount) {
    return 'Payment: $amount';
  }

  @override
  String groceryWhatToAdd(String shop, String amount) {
    return 'You bought from $shop for $amount — what goes in the pantry?';
  }

  @override
  String get groceryOtherItem => 'Another item\'s name…';

  @override
  String get commonAdd => 'Add';

  @override
  String groceryAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $count items',
      one: 'Added 1 item',
    );
    return '$_temp0';
  }

  @override
  String get commonDone => 'Done';

  @override
  String get activationTitle => 'Set Zad up for your home';

  @override
  String get activationSubtitle => 'Four steps that make the balance, alerts and forecasts useful from day one';

  @override
  String activationProgress(int done, int total) {
    return '$done of $total';
  }

  @override
  String get activationBalance => 'Set your starting balance';

  @override
  String get activationBalanceHint => 'Enter what you have now so Zad tracks money in and out accurately';

  @override
  String get activationBank => 'Turn on bank notification reading';

  @override
  String get activationBankHint => 'Let Zad pick up transactions and show them for you to confirm';

  @override
  String get activationFirstItem => 'Add your first home item';

  @override
  String get activationFirstItemHint => 'Start with something you buy often so Zad learns how fast you use it';

  @override
  String get activationGoal => 'Set your home\'s first goal';

  @override
  String get activationGoalHint => 'Zad follows it with you every week';

  @override
  String get activationAllSet => 'All set! Try telling Zad \"spent 50 on groceries\" by voice or in the Telegram bot — it asks you to confirm and records it.';

  @override
  String get commonOpen => 'Open';

  @override
  String get amazonOutOfStock => 'Out of your pantry';

  @override
  String get amazonRunningLow => 'Running low';

  @override
  String get amazonOnList => 'On your shopping list';

  @override
  String get amazonSuggestion => 'A suggestion for your home';

  @override
  String get amazonShop => 'Shop on Amazon';

  @override
  String get amazonApproxPrice => 'Approximate price';

  @override
  String get amazonUpdatedToday => 'Updated today';

  @override
  String amazonPriceAge(int days) {
    return 'Price from $days days ago';
  }

  @override
  String get amazonName => 'Amazon';

  @override
  String get amazonDisclosure => 'Affiliate link — Zad earns a commission at no extra cost to you';

  @override
  String get amazonOut => 'Ran out';

  @override
  String get shopPlanButton => 'Shopping plan: what to buy and where';

  @override
  String get shopPlanAsk => 'Make me a shopping plan: what do I need to buy, where, and where is it cheapest?';

  @override
  String get shopPhotoCredit => 'Photos provided by Pexels';

  @override
  String get sheinUnsplashCredit => 'Illustrative photos from Unsplash, not the item itself';

  @override
  String get sheinPexelsCredit => 'Illustrative photos from Pexels, not the item itself';

  @override
  String get amazonLow => 'Running low';

  @override
  String get amazonNoNeeds => 'Add what you\'re missing, or see today\'s deals';

  @override
  String amazonOneNeed(String name) {
    return 'You\'re out of $name — order it from Amazon';
  }

  @override
  String amazonManyNeeds(int count) {
    return 'You\'re missing $count things — order each with a tap';
  }

  @override
  String get amazonSuggest => 'Suggestion';

  @override
  String get amazonDeals => 'Deals';

  @override
  String get amazonOrder => 'Order it';

  @override
  String get amazonBuyChip => 'From Amazon';

  @override
  String amazonBuyChipLabel(String name) {
    return 'Order $name from Amazon';
  }

  @override
  String get amazonChipsNote => 'Amazon links · Zad may earn a commission';

  @override
  String get homeOffline => 'No internet connection';

  @override
  String get homeOfflineHint => 'Your data is saved on the phone and syncs as soon as you\'re back online';

  @override
  String get homeTalkToZad => 'Talk to Zad';

  @override
  String homeHello(String name) {
    return 'Hello, $name!';
  }

  @override
  String get homeBrainActive => 'Zad\'s brain is on';

  @override
  String get homeScanPantry => 'Scan the pantry';

  @override
  String get commonSeeAll => 'See all';

  @override
  String get dayToday => 'Today';

  @override
  String get dayYesterday => 'Yesterday';

  @override
  String dayAgo(int days) {
    return '$days days ago';
  }

  @override
  String checkInFinished(String item) {
    return 'Is the $item finished?';
  }

  @override
  String get checkInHint => 'By how fast you use it, it should be nearly gone';

  @override
  String get checkInDone => 'Finished';

  @override
  String get checkInNotYet => 'Not yet';

  @override
  String get metricsSafeDaily => 'Safe daily spend';

  @override
  String get metricsToMonthEnd => 'To the end of the month';

  @override
  String get metricsToPayday => 'To payday';

  @override
  String metricsDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get commonNotNow => 'Not now';

  @override
  String get quietRestoreFailed => 'I couldn\'t bring the alerts back. Try again.';

  @override
  String get quietRestore => 'Bring the alerts back';

  @override
  String metricsPaydayOn(int day, String month) {
    return '$month $day';
  }

  @override
  String get sectionPantry => 'Pantry';

  @override
  String get sectionBudget => 'Budget';

  @override
  String get sectionSubscriptions => 'Subscriptions';

  @override
  String get sectionStatement => 'Import a statement';

  @override
  String get sectionPlans => 'Zad\'s smart monthly plans';

  @override
  String sectionWithBadge(String name, int count) {
    return '$name, $count';
  }

  @override
  String get tasbihaGarden => 'The tasbih garden';

  @override
  String tasbihaProgress(int clicks, int target) {
    return '$clicks of $target tasbih';
  }

  @override
  String travelSwitch(String country, String currency) {
    return 'Looks like you\'re in $country — switch to $currency?';
  }

  @override
  String get travelSwitchButton => 'Switch';

  @override
  String get commonDismiss => 'Dismiss';

  @override
  String recipeAskSpoil(String items) {
    return 'Suggest recipes with $items before they spoil';
  }

  @override
  String recipeAskRunOut(String items) {
    return 'Suggest recipes with $items before they run out';
  }

  @override
  String get listSeparator => ', ';

  @override
  String recipeStagnant(String names) {
    return 'You\'ve had $names a while and haven\'t used it';
  }

  @override
  String recipeRunningOut(String names) {
    return 'Your $names will run out soon';
  }

  @override
  String get recipeStagnantHint => 'Recipes to use it before it spoils';

  @override
  String get recipeRunningOutHint => 'Recipes with it before it goes to waste';

  @override
  String get recipeOpenChat => 'Tap for more in Zad\'s chat →';

  @override
  String get profileSaveFailed => 'We couldn\'t save your profile — try again';

  @override
  String get whoTitle => 'Introduce yourself';

  @override
  String get whoBody => 'Your name, how you\'d like to be addressed, your work and payday — so I talk to you right and remember you.';

  @override
  String get whoGo => 'Let\'s get acquainted';

  @override
  String get commonLater => 'Later';

  @override
  String monthName(String month) {
    String _temp0 = intl.Intl.selectLogic(
      month,
      {
        'm1': 'January',
        'm2': 'February',
        'm3': 'March',
        'm4': 'April',
        'm5': 'May',
        'm6': 'June',
        'm7': 'July',
        'm8': 'August',
        'm9': 'September',
        'm10': 'October',
        'm11': 'November',
        'm12': 'December',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String get chatVoiceUnavailable => 'Voice isn\'t available right now — the reply is written in front of you';

  @override
  String get chatNewTooltip => 'Start a new conversation';

  @override
  String get chatNewTitle => 'Start a new conversation?';

  @override
  String get chatNewBody => 'The conversation so far is cleared from this phone. What Zad has learned about you stays as it is.';

  @override
  String get chatClear => 'Clear';

  @override
  String get chatWelcome => 'Welcome! I\'m Zad, your smart family assistant. How can I help you today?\nAsk me about recipes, check your fridge, or add what\'s missing to the shopping list!';

  @override
  String get chatBusy => 'The AI is a bit busy right now Try again in a moment.';

  @override
  String get chatUnexpected => 'Something unexpected went wrong.';

  @override
  String get chatResend => 'Didn\'t arrive — send it again';

  @override
  String get chatUndo => 'Undo';

  @override
  String get chatUndone => 'Undone';

  @override
  String get chatUndoFailed => 'Couldn\'t undo it, nothing changed';

  @override
  String get chatCardAlreadyHandled => 'This request was already done';

  @override
  String get chatCardExpired => 'This request is too old, send it again if you still want it';

  @override
  String get chatCardMissing => 'Couldn\'t find this request, send it again if you still want it';

  @override
  String get chatStopVoice => 'Stop the voice';

  @override
  String get chatListen => 'Hear the reply';

  @override
  String get chatReport => 'Report this reply';

  @override
  String get chatReportTitle => 'What\'s wrong with this reply?';

  @override
  String get chatReportOffensive => 'Offensive or inappropriate';

  @override
  String get chatReportWrong => 'Wrong or misleading';

  @override
  String get chatReportHarmful => 'Advice that could cause harm';

  @override
  String get chatReportOther => 'Something else';

  @override
  String get chatReportSent => 'Thanks — we got your report and will review this reply.';

  @override
  String get chatReportFailed => 'The report didn\'t go through — try again';

  @override
  String get chatWorldEyebrow => 'Ask anything';

  @override
  String get chatStateThinking => 'Thinking…';

  @override
  String get chatStateListening => 'Listening…';

  @override
  String get chatStateSpeaking => 'Speaking…';

  @override
  String get chatStateEmpty => 'I\'m listening';

  @override
  String chatStateCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count messages',
      one: '1 message',
    );
    return '$_temp0';
  }

  @override
  String get chatThinking => 'Thinking…';

  @override
  String get chatChecking => 'Checking…';

  @override
  String get refillBack => 'Your attempts are back — send your message again';

  @override
  String refillDays(int days) {
    return 'Your attempts refill in $days days';
  }

  @override
  String get refillHour => 'an hour';

  @override
  String get refillTwoHours => 'two hours';

  @override
  String refillFewHours(int h) {
    return '$h hours';
  }

  @override
  String refillManyHours(int h) {
    return '$h hours';
  }

  @override
  String refillMinutes(int m) {
    return '$m minutes';
  }

  @override
  String get refillAnd => ' and ';

  @override
  String refillIn(String span) {
    return 'Your attempts refill in $span';
  }

  @override
  String get chatSubscribeFeature => 'Subscribe to turn this on';

  @override
  String get chatSubscribeMore => 'Subscribe for more attempts';

  @override
  String get chatNotDone => 'Not done yet.';

  @override
  String get chatDoIt => 'Do it';

  @override
  String get chatBundleConfirm => 'Done';

  @override
  String get chatBundleRemoveLine => 'Remove this line';

  @override
  String get chatTranscribing => 'Turning speech into text…';

  @override
  String get chatHint => 'Write to Zad…';

  @override
  String get chatSend => 'Send';

  @override
  String get chatBackupReply => 'Short reply: Zad will be back at full focus soon';

  @override
  String get voiceTooShort => 'That was a quick tap — press, start talking, then stop.';

  @override
  String get voiceDenied => 'I need microphone permission. Open the app\'s settings and allow recording.';

  @override
  String get voiceFailed => 'I couldn\'t turn the speech into text. Try again.';

  @override
  String get subscribePulseTitle => 'Subscribe and keep Zad with you';

  @override
  String get subscribePulseBody => 'No ads, more attempts, and voice without a limit.';

  @override
  String get subscribePulseClose => 'Close';

  @override
  String get voiceOutToday => 'That\'s your voice questions (3 every 2 hours) — they come back on their own, or watch an ad for one more. Type your question, or subscribe to talk to Zad without a limit.';

  @override
  String get voiceRecord => 'Record voice';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get voiceDone => 'Done';

  @override
  String chatEmergency(String trade) {
    return 'An emergency at home? Your $trade is one tap away.';
  }

  @override
  String get chatTechnicians => 'My technicians';

  @override
  String get intChatTitle => 'Chat with Zad';

  @override
  String get intChatSubtitle => 'Ask about your spending, your pantry, or anything';

  @override
  String get intChatHide => 'Hide the chat';

  @override
  String get intChatOpen => 'Open the chat';

  @override
  String get intPromptRecipe => 'Suggest a recipe from the fridge';

  @override
  String get intPromptSpending => 'Analyse my spending this month';

  @override
  String get intPromptShopping => 'What am I missing for shopping?';

  @override
  String get intPromptSave => 'How can I save more this month?';

  @override
  String get intPromptSubs => 'Find my subscriptions';

  @override
  String get intPromptHealthy => 'A quick healthy meal';

  @override
  String get intChatClear => 'Clear the chat';

  @override
  String get intChatClearBody => 'We\'ll clear every message in the chat with Zad\'s brain. Your money data and pantry aren\'t affected.';

  @override
  String get intChatEmpty => 'Ask Zad anything';

  @override
  String get intChatInputHint => 'Ask Zad about your fridge or your budget...';

  @override
  String get intChatListen => 'Listen';

  @override
  String intChatMemoryUsed(int count) {
    return 'Built on $count things Zad remembers about you';
  }

  @override
  String get meshThinking => 'The neural network is working...';

  @override
  String get meshFinance => 'Money agent connected';

  @override
  String get meshPantry => 'Kitchen and pantry agent connected';

  @override
  String get meshPharmacy => 'Pharmacy agent connected';

  @override
  String get meshFamily => 'Family agent connected';

  @override
  String get meshDefault => 'Zad\'s agent network';

  @override
  String get voiceChipSpending => 'Analyse my spending';

  @override
  String get voiceChipMeal => 'Suggest a meal';

  @override
  String get voiceChipLeft => 'How much is left in the budget?';

  @override
  String get voiceChipCoffee => 'I spent 50 on coffee';

  @override
  String get voiceSheetDenied => 'Give the app permission to use the microphone';

  @override
  String get voiceSheetFailed => 'Something went wrong recognising your voice';

  @override
  String get voiceSheetOutToday => 'That\'s your voice questions — 3 every 2 hours, back on their own';

  @override
  String get voiceOutOfAttempts => 'You\'re out of attempts — watch an ad and I\'ll transcribe your recording without you repeating it.';

  @override
  String get voiceSheetOutOfAttempts => 'You\'re out of attempts — watch an ad and I\'ll carry on';

  @override
  String get voiceSheetTooShort => 'I didn\'t hear anything clear — try again';

  @override
  String get voiceSheetBrainDown => 'I couldn\'t reach Zad\'s brain right now';

  @override
  String get voiceSpeaking => 'Zad is speaking…';

  @override
  String get voiceWriting => 'Writing down what you said…';

  @override
  String get voiceThinking => 'Thinking…';

  @override
  String get voicePreparing => 'Getting the voice ready…';

  @override
  String get voiceTitle => 'Zad\'s voice assistant';

  @override
  String voiceErrorRetry(String error) {
    return '$error\nTap the mic and try again';
  }

  @override
  String get voiceWorking => 'Zad\'s brain is thinking and doing what you asked…';

  @override
  String get voiceListening => 'Zad is listening — take your time';

  @override
  String get voiceTapMic => 'Tap the mic and talk to Zad';

  @override
  String get voiceHoldToTalk => 'Tap and talk, tap again to send';

  @override
  String get voiceReleaseToReply => 'I\'m listening… let go or tap again to send';

  @override
  String get voicePressToInterrupt => 'Press and talk to interrupt me';

  @override
  String get voiceOrPick => 'Or pick a ready question:';

  @override
  String budgetSuggest(String amount) {
    return 'Zad suggests changing your budget to $amount, based on the last two months\' average';
  }

  @override
  String get commonApply => 'Apply';

  @override
  String get txFilterAll => 'All';

  @override
  String get txFilterExpenses => 'Expenses';

  @override
  String get txFilterIncome => 'Income';

  @override
  String get txFilterBank => 'Bank';

  @override
  String get budgetThisMonth => 'This month';

  @override
  String get budgetNoTransactions => 'No transactions yet.';

  @override
  String get budgetNoTransactionsHint => 'Add a transaction or link your bank to track spending automatically';

  @override
  String get txEdit => 'Edit transaction';

  @override
  String get txDelete => 'Delete transaction';

  @override
  String get financesTitle => 'Budget and commitments';

  @override
  String get financesTabMoves => 'Movements and budget';

  @override
  String get financesAddTx => 'Transaction';

  @override
  String get financesCategoryBudgets => 'Category budgets';

  @override
  String get financesSetCategory => 'Set a category';

  @override
  String get financesNoCategories => 'You haven\'t set a budget for any category yet. Tap \"Set a category\" so Zad follows each one on its own.';

  @override
  String get financesAvailable => 'You have';

  @override
  String get financesEditBalance => 'Edit balance';

  @override
  String get financesNoBudget => 'You haven\'t set your budget yet';

  @override
  String financesRemainingCommitted(String remaining, String committed) {
    return '$committed reserved · $remaining left once paid';
  }

  @override
  String financesNoLimit(String amount) {
    return '$amount — no limit';
  }

  @override
  String get financesSmartAnalysis => 'Smart analysis';

  @override
  String get financesSetCategoryBudget => 'Set a category budget';

  @override
  String financesEditCategoryBudget(String category) {
    return 'Edit the $category budget';
  }

  @override
  String get financesCategory => 'Category';

  @override
  String get financesMonthlyBudget => 'Monthly budget';

  @override
  String get commonSave => 'Save';

  @override
  String financesInsightTitle(String category) {
    return 'Smart analysis: $category';
  }

  @override
  String get financesAnalysing => 'Analysing...';

  @override
  String get financesInsightEmpty => 'Not enough data to analyse this category yet.';

  @override
  String financesPredictedNext(String amount) {
    return 'Expected next month: $amount';
  }

  @override
  String get gateTitle => 'Before we start, how much do you have this month?';

  @override
  String get gateBody => 'Zad doesn\'t make numbers up. This is what \"available\" and \"left\" are worked out from each day, and you can change it any time.';

  @override
  String get gateMarket => 'Country and currency';

  @override
  String get commonChange => 'Change';

  @override
  String get gateCeiling => 'Your balance for this month';

  @override
  String get gateStart => 'Let\'s start';

  @override
  String get budgetOver => 'Over budget! Try to cut back';

  @override
  String budgetNear(int pct) {
    return 'You\'ve reached $pct% of your budget. Be careful';
  }

  @override
  String budgetFine(int pct) {
    return 'You\'ve spent $pct% of your budget. Doing well';
  }

  @override
  String budgetGreat(int pct) {
    return 'Great! You\'re on track — only $pct% spent';
  }

  @override
  String get trendUp => 'Rising';

  @override
  String get trendDown => 'Falling';

  @override
  String get trendFlat => 'Steady';

  @override
  String eventToday(String title) {
    return 'Raised for «$title» today';
  }

  @override
  String eventAhead(String title, String when) {
    return 'Keeping some aside for «$title» $when';
  }

  @override
  String get eventTomorrow => 'tomorrow';

  @override
  String eventOnDay(String day) {
    return 'on $day';
  }

  @override
  String weekdayName(String day) {
    String _temp0 = intl.Intl.selectLogic(
      day,
      {
        'd1': 'Monday',
        'd2': 'Tuesday',
        'd3': 'Wednesday',
        'd4': 'Thursday',
        'd5': 'Friday',
        'd6': 'Saturday',
        'd7': 'Sunday',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String get eventOuting => 'an outing';

  @override
  String get txNoTitle => 'No description';

  @override
  String get txAddExpense => 'Add an expense';

  @override
  String get txAddIncome => 'Add income or salary';

  @override
  String get txKindExpense => 'Debit (expense)';

  @override
  String get txKindIncome => 'Credit (salary)';

  @override
  String get txDescriptionExample => 'Description (e.g. salary, rent)';

  @override
  String get txAmount => 'Amount';

  @override
  String get txDebit => 'Deduct the amount';

  @override
  String get txCredit => 'Add the amount';

  @override
  String get commonDelete => 'Delete';

  @override
  String txDeleteConfirm(String title) {
    return 'Are you sure you want to delete \"$title\"?';
  }

  @override
  String get txDescription => 'Description';

  @override
  String get txForPerson => 'For whom? (leave empty if for you or the whole house)';

  @override
  String get txForPersonHint => 'Mum, Dad, Youssef…';

  @override
  String txForPersonTag(String person) {
    return 'for $person';
  }

  @override
  String get habitTrialTitle => 'Two-week trial';

  @override
  String get habitTrialTry => 'Try for two weeks';

  @override
  String get habitTrialNo => 'No thanks';

  @override
  String get habitTrialKeep => 'Keep it';

  @override
  String get habitTrialDrop => 'Drop it';

  @override
  String get habitTrialStarted => 'Let\'s go. The trial starts today for two weeks, then I\'ll tell you how it went in numbers.';

  @override
  String get habitTrialDeclined => 'OK, I won\'t suggest it again for a while.';

  @override
  String get habitTrialKept => 'Done. It\'s kept — I\'ll remember it and build on it.';

  @override
  String get habitTrialDropped => 'OK, dropped. Thanks for trying.';

  @override
  String get habitTrialAlready => 'OK, your answer was already recorded.';

  @override
  String get habitTrialGone => 'That trial no longer exists.';

  @override
  String get habitTrialFailed => 'Sorry, I couldn\'t record your answer right now — try again in a bit.';

  @override
  String get learningTitle => 'I\'ve learned';

  @override
  String get learningRight => 'Right';

  @override
  String get learningWrong => 'Not right';

  @override
  String get openOfferSource => 'Open the offer';

  @override
  String get learningKept => 'Got it. I\'ll remember that.';

  @override
  String get learningCorrected => 'OK, thanks for correcting me — I won\'t say it again.';

  @override
  String get learningAlready => 'OK, your answer was already recorded.';

  @override
  String get learningGone => 'That note no longer exists.';

  @override
  String get learningFailed => 'Sorry, I couldn\'t record your answer right now — try again in a bit.';

  @override
  String get txType => 'Type';

  @override
  String get txExpense => 'Expense';

  @override
  String get txIncome => 'Income';

  @override
  String get quickCash => 'Cash expense';

  @override
  String get quickExpense => 'Quick expense';

  @override
  String get quickSubtitle => 'Log your expense in seconds';

  @override
  String get quickName => 'Name';

  @override
  String get quickNameHint => 'e.g. haircut, groceries';

  @override
  String get quickCategory => 'Category';

  @override
  String get txScanReceipt => 'Receipt photo';

  @override
  String get txLog => 'Log a transaction';

  @override
  String get txTitle => 'Transactions';

  @override
  String get txNoneHere => 'No transactions here';

  @override
  String get txTryFilter => 'Try another filter.';

  @override
  String get commonEdit => 'Edit';

  @override
  String get walletCash => 'Cash';

  @override
  String get walletCard => 'Card';

  @override
  String get walletBank => 'Bank';

  @override
  String get txPendingOne => 'Still saved here';

  @override
  String txPendingCount(int count) {
    return '$count still saved here';
  }

  @override
  String get txLoadFailed => 'I couldn\'t load the transactions';

  @override
  String get txNonePeriod => 'No transactions this period';

  @override
  String get txPullToRetry => 'Pull the screen down to try again.';

  @override
  String get txNoneHint => 'As soon as you log an expense — or a bank message arrives — you\'ll find it here.';

  @override
  String get dateDayHeader => 'EEEE, d MMMM';

  @override
  String get cycleYearly => 'Yearly';

  @override
  String get cycleWeekly => 'Weekly';

  @override
  String get cycleMonthly => 'Monthly';

  @override
  String get subsTabAll => 'All';

  @override
  String get subsTabSubs => 'Subscriptions';

  @override
  String get subsTabBills => 'Bills';

  @override
  String get subsTabInstalments => 'Instalments';

  @override
  String get subsTabLoans => 'Loans';

  @override
  String get subsNone => 'No subscriptions';

  @override
  String get subsNoneInTab => 'Nothing in this category';

  @override
  String get subsActive => 'Active';

  @override
  String get subsMonthlyTotal => 'Monthly subscriptions total';

  @override
  String get subsActiveCount => 'Active subscriptions';

  @override
  String subsDetected(int count) {
    return '$count found automatically';
  }

  @override
  String get subsClearAll => 'Clear all';

  @override
  String get subsBnpl => 'Buy now, pay later';

  @override
  String get subsLoans => 'Instalments, loans and rent';

  @override
  String subsPaid(String title) {
    return 'Recorded the payment for $title and moved the date to next month';
  }

  @override
  String get subsFixed => 'Fixed commitments';

  @override
  String get subsTitle => 'Subscriptions, bills, instalments';

  @override
  String get subsWorldNone => 'No subscriptions yet';

  @override
  String subsWorldTotal(String amount) {
    return '$amount a month';
  }

  @override
  String subsWorldNextToday(String amount, String title) {
    return '$amount a month · $title renews today';
  }

  @override
  String subsWorldNext(String amount, String title, int days) {
    return '$amount a month · $title in $days days';
  }

  @override
  String get subsEmptyHint => 'Tap Add and Zad will track the next renewal.';

  @override
  String subsBnplTag(String name) {
    return 'Buy now pay later · $name';
  }

  @override
  String get subsRenewsToday => 'Renews today';

  @override
  String subsExpiredAgo(int days) {
    return 'Ended $days days ago';
  }

  @override
  String subsRenewsIn(int days) {
    return 'Renews in $days days';
  }

  @override
  String subsPerYear(String amount) {
    return '≈ $amount/year';
  }

  @override
  String get subsPaidMark => 'Paid';

  @override
  String get subsToggleAuto => 'Turn auto-debit on or off';

  @override
  String get subsDisable => 'Disable';

  @override
  String get subsEnable => 'Enable';

  @override
  String get subsAdd => 'Add a new subscription';

  @override
  String get subsEdit => 'Edit subscription';

  @override
  String get commonConfirm => 'Confirm';

  @override
  String get subsSuggested => 'Suggested services and subscriptions:';

  @override
  String get subsKind => 'Kind of commitment:';

  @override
  String get subsKindSub => 'Monthly subscription';

  @override
  String get subsKindInstalment => 'Instalment';

  @override
  String get subsKindBill => 'Bill';

  @override
  String get subsKindRent => 'Commitment';

  @override
  String get subsTotalAmount => 'Total amount';

  @override
  String get subsRemaining => 'Instalments left';

  @override
  String get subsNameHint => 'Subscription name (e.g. Netflix)';

  @override
  String subsAmount(String symbol) {
    return 'Amount ($symbol)';
  }

  @override
  String get subsProvider => 'Provider';

  @override
  String get subsRenewalDate => 'Renewal date (YYYY-MM-DD)';

  @override
  String get commonPickDate => 'Pick a date';

  @override
  String get subsCycle => 'Billing cycle';

  @override
  String subsSuggestedCategory(String category) {
    return 'Suggested category: $category';
  }

  @override
  String get oblKindRent => 'Rent';

  @override
  String get oblKindInstallment => 'Instalment';

  @override
  String get oblKindDebt => 'Debt';

  @override
  String get oblKindTuition => 'School fees';

  @override
  String get oblKindUtility => 'Utility bill';

  @override
  String get oblKindOther => 'Other';

  @override
  String get recurMonthly => 'Monthly';

  @override
  String get recurQuarterly => 'Quarterly';

  @override
  String get recurYearly => 'Yearly';

  @override
  String get recurOnce => 'Once';

  @override
  String get oblStatusPaid => 'Paid';

  @override
  String get oblStatusPending => 'Due';

  @override
  String get oblStatusScheduled => 'Scheduled';

  @override
  String oblInDays(int days) {
    return 'In $days days';
  }

  @override
  String get oblTotal => 'Total commitments';

  @override
  String get oblAdd => 'Add a commitment';

  @override
  String get oblNone => 'No commitments';

  @override
  String get oblNoneHint => 'Fixed instalments and bills show here as soon as they\'re recorded';

  @override
  String oblDeleteConfirm(String title) {
    return 'Remove «$title» from your commitments?';
  }

  @override
  String get oblAddNew => 'Add a new commitment';

  @override
  String get oblEdit => 'Edit commitment';

  @override
  String get oblNameHint => 'Commitment name (rent, electricity...)';

  @override
  String oblAmountIn(String currency) {
    return 'Amount ($currency)';
  }

  @override
  String get oblDueDay => 'Monthly due day (1-31)';

  @override
  String get oblDayRange => 'From 1 to 31';

  @override
  String get oblRecurrence => 'Repeats';

  @override
  String get debtSaveFailed => 'Not saved — check your connection.';

  @override
  String debtPaymentOn(String name) {
    return 'A payment on $name';
  }

  @override
  String debtRemaining(String amount) {
    return 'Left: $amount';
  }

  @override
  String get debtPaidAmount => 'Amount paid';

  @override
  String get debtDelete => 'Delete the debt';

  @override
  String debtDeleteConfirm(String name) {
    return 'Remove «$name» from your debts?';
  }

  @override
  String get debtPlanner => 'Debt payoff planner';

  @override
  String get debtAdd => 'Add a debt';

  @override
  String get debtPickStrategy => 'Pick the payoff strategy that suits you';

  @override
  String get debtNone => 'No debts recorded';

  @override
  String get debtNoneHint => 'Add your debts and we\'ll help you plan the payoff';

  @override
  String get debtSnowball => 'Snowball (smallest first)';

  @override
  String get debtAvalanche => 'Avalanche (highest interest first)';

  @override
  String debtMonths(int months) {
    return '$months months';
  }

  @override
  String get debtLogPayment => 'Log a payment';

  @override
  String debtMonthsToPayoff(int months) {
    return '$months months to pay it all';
  }

  @override
  String debtTotalInterest(String amount) {
    return 'Total interest: $amount';
  }

  @override
  String get debtAnalysing => 'Zad is analysing...';

  @override
  String get debtExplain => 'Explain with AI';

  @override
  String get debtName => 'Debt name';

  @override
  String get debtLeft => 'Amount left';

  @override
  String get debtRate => 'Annual interest rate %';

  @override
  String get debtMinimum => 'Minimum monthly payment';

  @override
  String dealDiscount(String pct) {
    return '$pct% off';
  }

  @override
  String dealAt(String price, String store) {
    return '$price at $store';
  }

  @override
  String dealCached(String when) {
    return 'Search is busy right now — these are the last deals we found$when';
  }

  @override
  String get dealTitle => 'Deals on what you\'re missing';

  @override
  String get dealLive => 'Live search result';

  @override
  String get dealSubtitle => 'Real deals on the items you\'re short of';

  @override
  String get dealTapRefresh => 'Tap to refresh the results from the web';

  @override
  String get dealSearching => 'Searching the web...';

  @override
  String get dealFailed => 'Couldn\'t search right now — try refreshing in a bit';

  @override
  String get dealFailedHint => 'The search service is busy. Tap refresh again in a bit — and if it keeps happening, check your connection.';

  @override
  String get dealNone => 'No specific results right now';

  @override
  String get dealRefresh => 'Refresh from the web';

  @override
  String get goalTitle => 'What\'s your home\'s most important goal right now?';

  @override
  String get goalBody => 'Pick one — Zad follows it with you every week for 3 months, and you can cancel any time.';

  @override
  String get goalSave => 'Save an amount every month';

  @override
  String get goalSaveHint => 'Set the amount, and Zad watches your spending so you reach it';

  @override
  String get goalMonthly => 'Monthly amount';

  @override
  String get goalBudget => 'Stay within the month\'s budget';

  @override
  String get goalBudgetHint => 'Zad warns you before spending outruns the budget';

  @override
  String get goalDebts => 'Pay off my debts';

  @override
  String get goalDebtsHint => 'Zad follows what\'s left and the next instalment with you';

  @override
  String get goalWaste => 'Waste less food';

  @override
  String get goalWasteHint => 'Zad reminds you of items before they spoil';

  @override
  String get goalOwn => 'Another goal, in my words';

  @override
  String get goalOwnHint => 'Write it the way you\'d say it';

  @override
  String get goalWrite => 'Write your goal';

  @override
  String get goalTooMany => 'You have 5 goals running — finish or cancel one first';

  @override
  String get goalSaveFailed => 'I couldn\'t save the goal — try again';

  @override
  String get goalStart => 'Start the goal';

  @override
  String get heldTitle => 'What I held back, and why';

  @override
  String get heldNone => 'Nothing held back this week — everything worth saying was said.';

  @override
  String get heldFailed => 'I can\'t read what I held back right now.';

  @override
  String get heldLoading => 'Reading…';

  @override
  String get heldAskHint => 'You can ask me «what didn\'t you tell me?» in the chat for the details.';

  @override
  String heldTimes(int count) {
    return '$count times';
  }

  @override
  String get heldActionDropped => 'not sent';

  @override
  String get heldActionWaiting => 'still waiting';

  @override
  String get heldActionPostponed => 'sent later';

  @override
  String get heldReasonMuted => 'you asked me to stop this kind for a while';

  @override
  String get heldReasonLearnedQuiet => 'I noticed you rarely act on this kind, so I send it less';

  @override
  String get heldReasonQuietHours => 'it was your sleeping time';

  @override
  String get heldReasonReplyHour => 'I waited for the hour you usually reply in';

  @override
  String get heldReasonPacing => 'something had just reached you';

  @override
  String get heldReasonDailyCap => 'the day\'s messages were used up';

  @override
  String get heldReasonBusyDay => 'your day was full of appointments';

  @override
  String get heldReasonCircumstance => 'I was giving you space';

  @override
  String get heldReasonDuplicate => 'I had said it a little before';

  @override
  String get heldReasonExpired => 'it went stale before a good moment came';

  @override
  String get heldReasonNotRelevant => 'it no longer mattered (done or changed)';

  @override
  String get heldReasonNothingNew => 'there was nothing new to say';

  @override
  String get heldReasonOther => 'another reason';

  @override
  String get heldKindGoodNight => 'Good night';

  @override
  String get heldKindCloseDay => '«Close your day»';

  @override
  String get heldKindMorning => 'Good morning';

  @override
  String get heldKindWeeklyStory => 'The week\'s money story';

  @override
  String get heldKindNewcomer => 'The getting-to-know-you question';

  @override
  String get heldKindSalary => '«Is this the salary?»';

  @override
  String get heldKindVoice => 'A voice message';

  @override
  String get heldKindDigest => 'The home digest';

  @override
  String get heldKindForecast => 'The week\'s spending forecast';

  @override
  String get heldKindSpendingAhead => 'Spending ahead of the budget';

  @override
  String get heldKindBill => 'A bill reminder';

  @override
  String get heldKindWarranty => 'A warranty about to end';

  @override
  String get heldKindGoal => 'Your goal follow-up';

  @override
  String get heldKindHabit => 'A repeating habit';

  @override
  String get heldKindShortage => 'Things running out soon';

  @override
  String get heldKindRestock => 'An essential ran out';

  @override
  String get heldKindPet => 'Your companion\'s call';

  @override
  String get heldKindNote => 'A note from Zad';

  @override
  String get exampleCityEg => 'e.g. Cairo, Giza';

  @override
  String get exampleCitySa => 'e.g. Riyadh, Jeddah';

  @override
  String get exampleCityOther => 'e.g. your city';

  @override
  String get exampleStoreEg => 'e.g. Carrefour, Spinneys';

  @override
  String get exampleStoreSa => 'e.g. Panda, Othaim';

  @override
  String get exampleStoreOther => 'e.g. the supermarket\'s name';

  @override
  String get walletBankEg => 'Wallet / InstaPay';

  @override
  String get walletBankSa => 'Wallet / STC Pay';

  @override
  String get walletBankOther => 'Wallet / transfer';

  @override
  String get keepAliveAllow => 'Keep Zad running';

  @override
  String get diagTitle => 'Automation check';

  @override
  String get diagMenuSubtitle => 'Bank notifications and Zad\'s messages — where exactly they stop';

  @override
  String get diagRefresh => 'Refresh';

  @override
  String get diagBankTitle => 'What reached the server from bank notifications';

  @override
  String get diagBankNote => 'The last 14 days: every notification the phone sent, and what Zad did with it and why.';

  @override
  String get diagReadFailedTitle => 'Couldn\'t read from the server';

  @override
  String get diagReadFailedBody => 'Check your connection and pull down to refresh.';

  @override
  String get diagBankEmptyTitle => 'No notification reached the server';

  @override
  String get diagBankEmptyBody => 'If you paid by card lately, the break is on the phone — see the section above.';

  @override
  String get diagNotification => 'Notification';

  @override
  String get diagBankNoAccess => 'Stopped at the first step: notification access is off. Turn it on in the section above.';

  @override
  String get diagBankNotBound => 'Access is on but the reading service never connected. Turn access off and on again.';

  @override
  String get diagBankSilent => 'The reading service has seen nothing for two days — Android stopped it. Turn access off and on, and take Zad out of battery saving.';

  @override
  String get diagBankStuck => 'Some notifications were read on the phone but not sent yet. Go online and keep Zad open for a minute.';

  @override
  String get diagBankNothing => 'The phone is working but no bank notification reached the server. If you paid by card, your bank sends from an app we don\'t follow — tell us its name.';

  @override
  String get diagBankSetAside => 'Notifications reached the server but all were set aside — the reason is next to each one below.';

  @override
  String get diagBankWaiting => 'Some transactions are waiting for you. Confirm them from the notification or the home screen so they are recorded.';

  @override
  String get diagBankOk => 'Working: notifications arrive and are recorded.';

  @override
  String get diagProTitle => 'Messages Zad starts';

  @override
  String get diagProNote => 'Good morning, doses, appointments, «close your day» — whether they arrived and why.';

  @override
  String get diagTelegram => 'Telegram';

  @override
  String get diagPush => 'App notifications';

  @override
  String get diagUnknown => 'Unknown';

  @override
  String get diagLinked => 'Linked';

  @override
  String get diagNotLinked => 'Not linked';

  @override
  String get diagPushOff => 'This phone is not registered for Zad\'s notifications';

  @override
  String get diagProEmptyTitle => 'Zad started no message in the last 14 days';

  @override
  String get diagProEmptyBody => 'The first good-morning arrives next morning if there is a way to reach you.';

  @override
  String get diagProNoChannel => 'Zad has no way to reach you: no Telegram linked and this phone isn\'t registered for notifications. Link Telegram in settings, or open the app and allow notifications.';

  @override
  String get diagProNothing => 'The server sent nothing in 14 days. That isn\'t normal — send us a screenshot of this.';

  @override
  String get diagProFailing => 'Most messages failed — the reason is next to each one below.';

  @override
  String get diagProOk => 'Working: Zad starts messages and they reach you.';

  @override
  String get diagMomentMorning => 'Good morning';

  @override
  String get diagMomentNight => 'Good night';

  @override
  String get diagMomentCloseDay => 'Close your day';

  @override
  String get diagMomentDoseDue => 'Dose time';

  @override
  String get diagMomentDoseMissed => 'Missed dose';

  @override
  String get diagMomentDoseNudge => 'Dose reminder';

  @override
  String get diagMomentAppointment => 'Appointment soon';

  @override
  String get diagMomentWeekly => 'Weekly summary';

  @override
  String get diagMomentMonthly => 'Monthly story';

  @override
  String get diagIngestRecorded => 'Recorded as an expense';

  @override
  String get diagIngestWaiting => 'Waiting for you to confirm';

  @override
  String get diagIngestPromo => 'Judged an advert, not money moving';

  @override
  String get diagIngestOtp => 'A verification code or security alert';

  @override
  String get diagIngestOrder => 'An order or delivery status';

  @override
  String get diagIngestPersonal => 'A personal message';

  @override
  String get diagIngestNonFinancial => 'Not about money';

  @override
  String get diagIngestUnavailable => 'The brain didn\'t answer and the sender is unknown';

  @override
  String get diagIngestInfo => 'An information message (balance or alert)';

  @override
  String get diagIngestFailedTxn => 'A failed or pending transaction';

  @override
  String get diagIngestMerged => 'The same transaction arrived elsewhere and was merged';

  @override
  String get diagIngestServerError => 'A server error — it will be retried';

  @override
  String get diagIngestReviewing => 'Arrived, still being reviewed';

  @override
  String get diagMomentNoChannel => 'No way to reach you: no Telegram and no app notifications';

  @override
  String get diagMomentSkipped => 'Postponed or dropped (quiet hours or the daily cap)';

  @override
  String get diagMomentSent => 'Delivered';

  @override
  String get diagMomentPending => 'Waiting for its time';

  @override
  String diagPushOn(int count) {
    return 'This phone is registered ($count)';
  }

  @override
  String diagIngestKind(String kind) {
    return 'Classified as $kind';
  }

  @override
  String get introTagline => 'Smart care for a calm home';

  @override
  String get introPantryTitle => 'Your pantry';

  @override
  String get introPantryBody => 'Keep track of everything in your kitchen and home';

  @override
  String get introFamilyTitle => 'The whole family';

  @override
  String get introFamilyBody => 'Share the budget and chores with your family';

  @override
  String get introAssistantTitle => 'A smart assistant';

  @override
  String get introAssistantBody => 'AI that sees what you need and learns from you';

  @override
  String get introBudgetTitle => 'A smarter budget';

  @override
  String get introBudgetBody => 'See where your money goes and save more';

  @override
  String get introNext => 'Next';

  @override
  String get introStart => 'Start with Zad';

  @override
  String get introSkip => 'Skip';

  @override
  String get introSignUp => 'No account? Create one';

  @override
  String get introLogoLabel => 'Zad logo';

  @override
  String get appointmentGuardTitle => 'Before I save it:';

  @override
  String get appointmentGuardAsk => 'Save it like this, or change the time?';

  @override
  String get appointmentGuardKeep => 'Save anyway';

  @override
  String get appointmentMemberLabel => 'Family member (optional)';

  @override
  String get qtyLeftLittle => 'A little left';

  @override
  String get qtyLeftHalf => 'About half left';

  @override
  String get qtyLeftMost => 'Most of it left';

  @override
  String get scanLineToPharmacy => 'To pharmacy';

  @override
  String get scanPantryWithMedicines => 'What you have goes up, what\'s on the shopping list comes off it, and medicines go to the pharmacy.';

  @override
  String scanBankQuestion(String amount, String merchant) {
    return 'The bank already recorded $amount at $merchant. Is this receipt the same payment?';
  }

  @override
  String get scanBankSame => 'Same payment (no second deduction)';

  @override
  String get scanBankCash => 'I paid in cash';

  @override
  String get scanModeDeductStock => 'Deduct + stock';

  @override
  String get scanModeStockOnly => 'Stock only (already deducted)';

  @override
  String get scanModeDeductOnly => 'Deduct only';

  @override
  String get scanModePrompt => 'Paid cash and already deducted it? Choose:';

  @override
  String get scanDeductOnlyDone => 'The expense was recorded and the pantry was left unchanged';

  @override
  String get scanBankOther => 'Something else (record both)';

  @override
  String get scanBankCashHint => 'That bank record will count as a cash withdrawal, and this receipt comes out of your cash.';

  @override
  String scanDeductQuestion(String amount) {
    return 'Deduct $amount from the balance and record the receipt, or record the items in the pantry/log only, with no deduction?';
  }

  @override
  String get scanDeductYes => 'Stock + expense';

  @override
  String get scanDeductLinesOnly => 'Stock only';

  @override
  String get dealsTabNearby => 'Shops nearby';

  @override
  String get dealsFailedTitle => 'Couldn\'t load the deals';

  @override
  String get dealsFailedBody => 'Check your connection and pull down to try again.';

  @override
  String get dealsCodesHeader => 'Discount codes';

  @override
  String get dealsStoresHeader => 'Store deals';

  @override
  String get dealsFootnote => 'Deals come from their sources with their dates — a deal may have ended. The Amazon button opens a search in your country\'s store, and Zad earns a small commission from it.';

  @override
  String get dealsOnAmazon => 'On Amazon';

  @override
  String dealsCopied(String code) {
    return 'Copied $code';
  }

  @override
  String dealsCodeTitle(String store, String off) {
    return '$store — $off off';
  }

  @override
  String dealsPercent(String n) {
    return '$n%';
  }

  @override
  String dealsPrice(String store, String price, String currency) {
    return '$store · $price $currency';
  }

  @override
  String dealsWasPrice(String price) {
    return 'instead of $price';
  }

  @override
  String dealsMinOrder(String amount) {
    return 'on orders of $amount or more';
  }

  @override
  String dealsUntil(String date) {
    return 'until $date';
  }

  @override
  String get dealsSourceVideo => 'Store\'s video';

  @override
  String get dealsSourcePost => 'Store\'s post';

  @override
  String get dealsSourcePage => 'Store\'s page';

  @override
  String get dealsSourceFlyer => 'Store\'s flyer';

  @override
  String get dealsSourceReceipts => 'Receipts from homes near you';

  @override
  String get dealsSourcePartner => 'Partner link';

  @override
  String get dealsSourceOther => 'Source';

  @override
  String get homeDealsTitle => 'Deals on what you\'re out of';

  @override
  String get recipesWeekGroup => 'This week\'s plan';

  @override
  String get recipesWeekAction => 'Week plan';

  @override
  String get recipesAddToPantry => 'Add to the pantry';

  @override
  String recipesWeekDay(int day) {
    return 'Day $day';
  }

  @override
  String get recipesChefSecret => 'Chef\'s secret';

  @override
  String get recipesOnDeal => 'On offer now';

  @override
  String recipesFromCreator(String handle) {
    return 'From @$handle\'s video';
  }

  @override
  String get recipesTrendingGroup => 'Trending now';

  @override
  String chefWorldState(int total, int ready) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total recipes',
      one: '1 recipe',
    );
    return '$_temp0 · $ready complete';
  }

  @override
  String get chefStateEmpty => 'The pantry is empty — add food and I will suggest';

  @override
  String get chefStateReady => 'Ready to suggest a dish from your pantry';

  @override
  String get chefStateThinking => 'Thinking of a dish from your pantry…';

  @override
  String get chefError => 'I could not reach Chef Zad. Try again in a moment.';

  @override
  String get chefStale => 'Your pantry has changed since the last suggestions — ask for new ones if you like.';

  @override
  String get chefReadyTitle => 'Chef Zad is ready';

  @override
  String get chefReadyBody => 'Tap \"Recipes from my pantry\" and Chef Zad tells you what to cook from what you have, and what is only missing a little.';

  @override
  String get chefEmptyTitle => 'The pantry is empty';

  @override
  String get chefEmptyBody => 'Add what you have to the pantry and Chef Zad suggests dishes from it.';

  @override
  String get chefAskCta => 'Recipes from my pantry';

  @override
  String get chefAsking => 'Chef Zad is thinking…';

  @override
  String get chefAskAgain => 'New suggestions';

  @override
  String get chefGroupPantry => 'From your pantry';

  @override
  String get chefGroupMore => 'More meals';

  @override
  String get chefComplete => 'Complete';

  @override
  String chefMissingCount(int count) {
    return 'Missing $count';
  }

  @override
  String chefMinutes(int count) {
    return '$count min';
  }

  @override
  String get chefHaveHeading => 'You have';

  @override
  String get chefMissingHeading => 'Missing';

  @override
  String get chefMethodHeading => 'Method';

  @override
  String get chefStepByStep => 'Full recipe, step by step';

  @override
  String chefAddMissing(int count) {
    return 'Add the missing to the shopping list ($count)';
  }

  @override
  String chefPhotoCredit(String photographer) {
    return 'Photo by $photographer on Pexels';
  }

  @override
  String get chefAddedOne => 'Added 1 item to the shopping list.';

  @override
  String chefAddedMany(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return 'Added $_temp0 to the shopping list.';
  }

  @override
  String get chefNothingToAdd => 'Everything missing is already on the list or in the pantry.';

  @override
  String get chefRatePrompt => 'Did you like it? Chef Zad remembers.';

  @override
  String get chefLike => 'I liked it';

  @override
  String get chefDislike => 'Not for me';

  @override
  String get chefDetailIngredients => 'Ingredients';

  @override
  String get chefDetailSteps => 'Method';

  @override
  String get chefDetailAddToShopping => 'Add missing to the list';

  @override
  String get chefDetailClose => 'Close';

  @override
  String get chefDetailRetry => 'Try again';

  @override
  String get chefDetailLoading => 'Chef Zad is preparing the recipe…';

  @override
  String get chefDetailEmpty => 'Chef Zad did not send this recipe — try again';

  @override
  String get chefDetailSlow => 'Chef Zad is slow to answer — try again';

  @override
  String get chefDetailFailed => 'Sorry, something went wrong loading the recipe';

  @override
  String get homeDealsSeeAll => 'All deals';

  @override
  String get homeDealsSearching => 'Looking for deals in your stores — tap to see what we found';

  @override
  String get sheinShop => 'Shop on SHEIN';

  @override
  String get sheinDisclosure => 'Zad earns a commission from SHEIN on purchases through these links, at no extra cost to you.';

  @override
  String get homeNearbyTitle => 'Shops near you';

  @override
  String get homeNearbySeeAll => 'My places';

  @override
  String get homeNearbyFind => 'See the supermarkets and pharmacies near you — tap to set your location';

  @override
  String get homeDealsOrderOnAmazon => 'Order it on Amazon — fast delivery';

  @override
  String get amazonAssociatesDisclosure => 'As an Amazon Associate, Zad earns from qualifying purchases — at no extra cost to you.';

  @override
  String get homeDealsWhyNeed => 'You\'re out';

  @override
  String get homeDealsWhyFavorite => 'Your store';

  @override
  String get homeDealsWhyFire => 'Big discount';

  @override
  String get homeDealsWhyWant => 'You asked about it';

  @override
  String get homeDealsWhySeason => 'Ahead of the season';

  @override
  String get homeDealsWhyTop => 'Top discount';

  @override
  String homeDealsCode(String code) {
    return 'Code $code';
  }

  @override
  String get bankTestLifeEvent => 'An appointment or event';

  @override
  String get outOfAttemptsTitle => 'You\'re out of attempts';

  @override
  String get lowAttemptsTitle => 'You\'re almost out of attempts';

  @override
  String get outOfAttemptsBody => 'Watch an ad for 5 messages, or subscribe.';

  @override
  String get outOfAttemptsPlans => 'See the plans';

  @override
  String get patternTitle => 'Your shopping pattern';

  @override
  String get patternMenuSubtitle => 'Your stores, when you shop, and each item\'s cycle';

  @override
  String get patternLearningTitle => 'Still learning';

  @override
  String get patternLearningMessage => 'Zad works out your pattern every night from your receipts and spending. Scan a receipt or log a purchase and check back tomorrow.';

  @override
  String get patternReadFailed => 'Couldn\'t read your pattern right now. Pull down to try again.';

  @override
  String get patternWeekly => 'Your average weekly spending';

  @override
  String get patternStores => 'Your stores';

  @override
  String patternStoreLine(String visits, String share) {
    return '$visits visits · $share% of your store spending';
  }

  @override
  String get patternWhen => 'When you shop';

  @override
  String patternWhenLine(String day, String part) {
    return 'Usually on $day, $part';
  }

  @override
  String patternEvery(String days) {
    return 'A shopping trip about every $days days';
  }

  @override
  String get patternWhenUnknown => 'I need at least 4 shopping trips to know when you shop';

  @override
  String get patternPartMorning => 'in the morning';

  @override
  String get patternPartNoon => 'at midday';

  @override
  String get patternPartEvening => 'in the evening';

  @override
  String get patternPartNight => 'at night';

  @override
  String get patternItems => 'Each item\'s cycle';

  @override
  String get patternItemsHint => 'Tap an item to tell Zad how often you buy it';

  @override
  String patternItemEvery(String days) {
    return 'Every $days days';
  }

  @override
  String get patternSourceCustomer => 'Set by you';

  @override
  String get patternSourceLearned => 'From your purchases';

  @override
  String get patternSourceEstimate => 'First estimate';

  @override
  String get patternDueNow => 'Time to buy';

  @override
  String patternDueIn(String days) {
    return 'Next purchase in $days days';
  }

  @override
  String patternEditTitle(String item) {
    return 'How often do you buy $item?';
  }

  @override
  String get patternEditField => 'Days';

  @override
  String get patternEditInvalid => 'Enter a number from 1 to 365';

  @override
  String get patternEditSave => 'Save';

  @override
  String get patternEditReset => 'Let Zad decide';

  @override
  String get patternEditNotInPantry => 'This item isn\'t in your pantry right now';

  @override
  String patternEditSaved(String item) {
    return 'Saved — Zad will plan $item by that';
  }

  @override
  String get homeBankOffBanner => 'Bank message reading needs turning on. Tap here to turn it back on so your balance and spending update by themselves.';

  @override
  String get homeBankStalledHint => 'If it is already on: switch it off and on again on the screen that opens.';

  @override
  String get homeLocationOffBanner => 'Your location is off. Turn it on so Zad can match supermarket deals and nearby shops and do its job properly.';

  @override
  String get homeLocationLater => 'Not now';

  @override
  String get channelCardTitle => 'Zad has no way to reach you';

  @override
  String get channelCardBody => 'Notifications are off and Telegram isn\'t linked, so medicine times, bills and budget alerts won\'t reach you. Either one is enough.';

  @override
  String get channelCardNotifications => 'Turn on notifications';

  @override
  String get channelCardTelegram => 'Link Telegram';

  @override
  String get briefWhy => 'Why?';

  @override
  String briefWhyDose(String name, String time) {
    return 'From $name\'s schedule: the $time dose, with nothing recorded yet.';
  }

  @override
  String briefWhyMissed(String count) {
    return 'Today\'s doses past their time with nothing recorded: $count.';
  }

  @override
  String get briefWhyOverspent => 'This period\'s available money is below zero: the opening balance minus what was spent and the fixed commitments.';

  @override
  String briefWhyRenewal(String name) {
    return '«$name» is in your subscriptions, and this is its next renewal.';
  }

  @override
  String briefWhyShortage(String name, String left, String threshold) {
    return '$name: $left left, which is where it counts as low ($threshold).';
  }

  @override
  String briefWhyRunningOut(String name, String left, String perDay) {
    return '$name: $left left, and you use about $perDay a day.';
  }

  @override
  String briefWhyRunningOutApprox(String name, String left, String perDay) {
    return '$name: $left left; your usage is still being measured — about $perDay a day, so this is an estimate.';
  }

  @override
  String get briefWhyFamily => 'Someone in the family chat said it\'s needed, and Zad picked it up reviewing the chat.';

  @override
  String briefMedicineLow(String name, String days) {
    return '$name runs out in $days days';
  }

  @override
  String get briefMedicineLowDetail => 'Get a new box before it runs out';

  @override
  String briefBudgetDanger(String daily, String days) {
    return 'Budget at risk: $daily a day left for $days days';
  }

  @override
  String get briefBudgetDangerDetail => 'Open money — there\'s still time to catch up';

  @override
  String briefSeasonRamadan(String days) {
    return 'Ramadan in $days days';
  }

  @override
  String briefSeasonHijjah(String days) {
    return 'The first ten days of Dhul Hijjah in $days days';
  }

  @override
  String get briefSeasonDetail => 'Get the basics in before prices go up';

  @override
  String briefWhyMedicineLow(String name, String days) {
    return '$name: pills left ÷ doses a day = $days days.';
  }

  @override
  String briefWhyBudgetDanger(String available, String days, String daily) {
    return '$available available over $days days = $daily a day, and your spending so far says it won\'t last.';
  }

  @override
  String get briefWhySeason => 'From the Umm al-Qura calendar in your country\'s time — prices rise before the season.';

  @override
  String get accountRestoreTitle => 'Your account is scheduled for deletion';

  @override
  String accountRestoreBody(int days) {
    return 'You asked to delete your account. It and all its data will be erased in $days days. Restore it?';
  }

  @override
  String get accountRestoreLeave => 'Sign out';

  @override
  String get accountRestoreYes => 'Restore my account';

  @override
  String get accountRestoreFailed => 'Couldn\'t restore the account right now. Reopen the app and try again.';

  @override
  String get settingsCompanionSection => 'Your companion';

  @override
  String get settingsFoodPatternTitle => 'Your home\'s food picture';

  @override
  String get settingsFoodPatternBody => 'At most once a month, Zad describes your home\'s food from recorded purchases and suggests additions. A description of purchases, not medical advice.';

  @override
  String get commuteTitle => 'Learn when I leave and come back';

  @override
  String get commuteBody => 'Optional. Times only, no places or routes.';

  @override
  String get commuteConsentTitle => 'Let Zad learn your daily times?';

  @override
  String get commuteConsentBody => 'Zad works out when you usually leave home and return, from your leaving and coming home, so it can fit reminders to your day and reach you at the right time.\n\nThis is worked out on your phone. Only a summary of times and weekdays goes to the server: no coordinates, workplace or route. Nobody in your family sees it. Turning this off erases it from your phone and the server.';

  @override
  String get commuteConsentAgree => 'I agree';

  @override
  String get commuteConsentDecline => 'Not now';

  @override
  String get settingsPetCallsTitle => 'Zado\'s calls';

  @override
  String get settingsPetCallsBody => 'Zado messages you when it\'s hungry or thirsty, on Telegram and by notification. Turning this off doesn\'t stop the morning greeting or the deals.';

  @override
  String get settingsFourthWallTitle => 'Zado\'s chatter';

  @override
  String get settingsFourthWallBody => 'Zado sometimes comments on taps or on you being away. Turn it off and he stays quiet; everything else works as before.';

  @override
  String get homeWidgetSubs => 'Subscriptions';

  @override
  String get homeWidgetSubsEmpty => 'Add one';

  @override
  String get homeWidgetSubsToday => 'Today';

  @override
  String get homeWidgetSubsTomorrow => 'Tomorrow';

  @override
  String homeWidgetSubsInDays(Object days) {
    return 'In $days days';
  }

  @override
  String get homeWidgetPantry => 'Pantry';

  @override
  String homeWidgetPantryShort(Object count) {
    return '$count low';
  }

  @override
  String get homeWidgetPantryFine => 'All good';

  @override
  String homeWidgetPantryCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get homeWidgetPantryEmpty => 'Add items';

  @override
  String get homeWidgetPharmacy => 'Pharmacy';

  @override
  String get homeWidgetPharmacyNone => 'No doses left';

  @override
  String homeWidgetPharmacyActive(Object count) {
    return '$count medicines';
  }

  @override
  String get homeWidgetPharmacyEmpty => 'Add one';

  @override
  String get homeWidgetShortages => 'To buy';

  @override
  String homeWidgetShortagesCount(int count) {
    return '$count to get';
  }

  @override
  String get homeWidgetShortagesEmpty => 'Nothing missing';

  @override
  String get placesOffersTitle => 'My places and offers';

  @override
  String get placesTabMine => 'My places';

  @override
  String get placesOutingsTurnOn => 'Start recording my outings';

  @override
  String placesOutingsWaiting(int minMinutes, int maxHours) {
    return 'It\'s on. Your next trip out and back will appear here. An outing is recorded when you are away from home between $minMinutes minutes and $maxHours hours.';
  }

  @override
  String get familyHeaderTitle => 'My family';

  @override
  String get chefFullRecipe => 'Full recipe and chef\'s secrets';

  @override
  String get chefSecrets => 'Chef\'s secrets';

  @override
  String get chefSourceLink => 'See the recipe at its source';

  @override
  String chefSourceHandle(Object handle) {
    return 'See it at @$handle';
  }

  @override
  String get chefAsk => 'Ask the chef about this dish';

  @override
  String chefAskPrefill(Object name) {
    return 'Chef, about $name: ';
  }

  @override
  String familyTitleOf(Object name) {
    return '$name\'s family';
  }

  @override
  String familyMembersCount(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '$_temp0';
  }

  @override
  String get familyActionInvite => 'Invite';

  @override
  String get familyActionShare => 'Share';

  @override
  String get familyActionSos => 'SOS';

  @override
  String get familyChatTools => 'Chat tools';

  @override
  String get familyChatQuickReplies => 'Quick replies';

  @override
  String get familyChatRequest => 'Money request';

  @override
  String get familyChatPoll => 'Poll';

  @override
  String get familyChatTask => 'New task';

  @override
  String get familyChatGrocery => 'Grocery request';

  @override
  String get familyChatSos => 'Emergency call';

  @override
  String get pulseTitle => 'Your money\'s pulse';

  @override
  String pulseLastDays(num days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Last $days days',
    );
    return '$_temp0';
  }

  @override
  String pulseLess(Object pct) {
    return '$pct% less than the period before';
  }

  @override
  String pulseMore(Object pct) {
    return '$pct% more than the period before';
  }

  @override
  String get pulseDaily => 'Daily average';

  @override
  String get pulsePeak => 'Highest day';

  @override
  String get pulseTop => 'Biggest category';

  @override
  String pulseAskPrompt(Object category) {
    return 'Analyse my spending on $category';
  }

  @override
  String get profileLanguageSubtitle => 'Arabic, English or Türkçe';

  @override
  String get profileCompanionTitle => 'Zad\'s companion';

  @override
  String get profileCompanionSubtitle => 'Zado, outfits, games and level';

  @override
  String get profilePremiumTitle => 'Zad Premium';

  @override
  String get profilePremiumSubtitle => 'Your plan, perks and balance';

  @override
  String get tourOpen => 'Tour of Zad';

  @override
  String get tourVideo => 'Zad in a video';

  @override
  String get tourVideoBody => 'One minute, in Arabic: what Zad does for your home';

  @override
  String get tourVideoFailed => 'The video did not play on this phone';

  @override
  String get profileTourSubtitle => 'A quick walk through every part of the app';

  @override
  String get tourNext => 'Next';

  @override
  String get tourSkip => 'Skip';

  @override
  String get tourDone => 'Let\'s start';

  @override
  String tourStepOf(Object step, Object total) {
    return '$step of $total';
  }

  @override
  String get tourWelcomeTitle => 'Welcome to Zad';

  @override
  String get tourWelcomeBody => 'In half a minute you\'ll know where everything is.';

  @override
  String get tourHomeTitle => 'Today';

  @override
  String get tourHomeBody => 'Your available money, and what matters most today.';

  @override
  String get tourSceneTitle => 'Your living home';

  @override
  String get tourSceneBody => 'Tap any room to walk in: kitchen, pharmacy, pantry. Zado lives here, so feed and care for him.';

  @override
  String get tourMoneyTitle => 'Money';

  @override
  String get tourMoneyBody => 'Your budget, spending and monthly commitments, in one place.';

  @override
  String get tourMicTitle => 'Talk to Zad';

  @override
  String get tourMicBody => 'Say \"log 50 for coffee\" or ask anything, and Zad answers.';

  @override
  String get tourCameraTitle => 'Scan a receipt';

  @override
  String get tourCameraBody => 'Snap a receipt and Zad logs the spending and fills the pantry.';

  @override
  String get tourHouseTitle => 'Home';

  @override
  String get tourHouseBody => 'Pantry, shopping list, pharmacy and the chef\'s recipes.';

  @override
  String get tourMoreTitle => 'More';

  @override
  String get tourMoreBody => 'Zad\'s brain, your account and every feature.';

  @override
  String get tourFamilyTitle => 'Family';

  @override
  String get tourFamilyBody => 'Family members, shared spending and tasks in one place.';

  @override
  String get tourBellTitle => 'Notifications';

  @override
  String get tourBellBody => 'All of Zad\'s alerts and reminders in one place.';

  @override
  String get shoppingBasketEmpty => 'The basket is empty — add what you need';

  @override
  String get rewardVoiceOne => 'a voice question';

  @override
  String rewardVoiceMany(String n) {
    return '$n voice questions';
  }

  @override
  String get rewardImageOne => 'an image';

  @override
  String rewardImageMany(String n) {
    return '$n images';
  }

  @override
  String get messagesOne => '1 message';

  @override
  String get messagesTwo => '2 messages';

  @override
  String messagesFew(String n) {
    return '$n messages';
  }

  @override
  String messagesMany(String n) {
    return '$n messages';
  }

  @override
  String get quotaKindMessages => 'Messages';

  @override
  String get quotaKindVoice => 'Voice questions';

  @override
  String get quotaKindImages => 'Images';

  @override
  String quotaOfTotal(String left, String total) {
    return '$left of $total';
  }

  @override
  String get quotaScanFromImages => '1 image from your images';

  @override
  String get tickerLoading => 'Fetching prices...';

  @override
  String get tickerError => 'Couldn\'t fetch live prices right now — try again';

  @override
  String get tickerEmpty => 'No live prices for your country yet — tap to refresh';

  @override
  String get tickerRefresh => 'Refresh prices';

  @override
  String get tickerContribute => 'Add a price';

  @override
  String get householdTitle => 'Home';

  @override
  String get householdPrices => 'Prices';

  @override
  String get householdFamily => 'Family';

  @override
  String get householdPantry => 'Pantry';

  @override
  String get householdShopping => 'Shopping';

  @override
  String get householdPharmacy => 'Pharmacy';

  @override
  String get householdRecipes => 'Recipes';

  @override
  String get notifTitle => 'Notifications';

  @override
  String notifUnread(int count) {
    return '$count unread';
  }

  @override
  String get notifReadAloud => 'Read notifications aloud';

  @override
  String get notifEmptyTitle => 'No notifications right now.';

  @override
  String get notifEmptyBody => 'We\'ll let you know as soon as something needs your attention';

  @override
  String get notifBankSection => 'Bank transactions waiting for you';

  @override
  String get notifInsightsSection => 'Zad\'s insights';

  @override
  String get notifBrainSection => 'Zad\'s brain alerts';

  @override
  String get notifAppSection => 'App notifications';

  @override
  String get notifNotImportant => 'Not important';

  @override
  String get notifWrongNumber => 'The number is wrong';

  @override
  String get notifAlreadyKnew => 'I already knew';

  @override
  String notifOnAmazon(String name) {
    return '$name on Amazon';
  }

  @override
  String get notifBell => 'Notifications';

  @override
  String notifBellUnread(int count) {
    return 'Notifications — $count unread';
  }

  @override
  String get shopNoReach => 'Couldn\'t reach Zad right now. Try again.';

  @override
  String get shopAddHint => 'What do you need to buy?';

  @override
  String get shopAddTooltip => 'Add';

  @override
  String get shopAddProduct => 'Add a product to the list';

  @override
  String get shopSmartFill => 'Smart fill';

  @override
  String get shopWhatsApp => 'WhatsApp';

  @override
  String get shopPriorityHigh => 'Urgent';

  @override
  String get shopPriorityMedium => 'Medium';

  @override
  String get shopPriorityLow => 'Low';

  @override
  String get shopEmptyTitle => 'Nothing missing right now';

  @override
  String get shopEmptyBody => 'Add what you need to the shopping list and it shows up here with its picture';

  @override
  String get shopFilterEmptyTitle => 'Nothing with this priority';

  @override
  String get shopFilterEmptyBody => 'Try another priority.';

  @override
  String get shopBought => 'Bought';

  @override
  String get shopBasketTitle => 'Zad\'s smart basket';

  @override
  String shopBasketPartial(int priced, int lines) {
    String _temp0 = intl.Intl.pluralLogic(
      lines,
      locale: localeName,
      other: '$lines items',
      one: '1 item',
    );
    return 'Estimate for $priced of $_temp0 — «Smart fill» estimates the rest';
  }

  @override
  String get shopBudgetLeftUnknown => 'Budget left: —';

  @override
  String shopBudgetLeft(String amount) {
    return 'Budget left: $amount';
  }

  @override
  String shopBudgetPct(int pct) {
    return '$pct% of the budget';
  }

  @override
  String get shopOverBudget => 'This list is over the budget you have left!';

  @override
  String get shopCanWait => 'Can wait';

  @override
  String shopAddedBy(String name) {
    return 'Added by $name';
  }

  @override
  String get shopMayNeed => 'You may also need';

  @override
  String get shopAddToList => 'Add to list';

  @override
  String shopStockLow(String qty) {
    return 'Only $qty at home';
  }

  @override
  String shopStockEnough(String qty) {
    return '$qty at home — not short';
  }

  @override
  String shopRunsOutIn(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'Runs out in $days days',
      one: 'Runs out in 1 day',
    );
    return '$_temp0';
  }

  @override
  String shopAllergyBadge(String allergen) {
    return 'Allergy warning: $allergen';
  }

  @override
  String shopAllergySemantics(String allergen, String item) {
    return 'Allergy warning: $allergen in $item';
  }

  @override
  String shopBoughtItem(String name) {
    return 'Bought $name';
  }

  @override
  String shopRemoveGroupTitle(String name) {
    return 'Remove $name from the list?';
  }

  @override
  String shopRemoveGroupBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lines will be removed together.',
      one: '1 line will be removed.',
    );
    return '$_temp0';
  }

  @override
  String get shopRemoveThem => 'Remove them';

  @override
  String shopGroupKinds(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$name · $count kinds',
      one: '$name · 1 kind',
    );
    return '$_temp0';
  }

  @override
  String get shopHideKinds => 'Hide kinds';

  @override
  String get shopShowKinds => 'Show kinds';

  @override
  String get shopFieldName => 'Product name';

  @override
  String get shopFieldQty => 'Quantity';

  @override
  String get shopFieldPrice => 'Estimated price';

  @override
  String get shopFieldStore => 'Store (optional)';

  @override
  String get pantryEmptyTitle => 'Your pantry is empty';

  @override
  String get pantryEmptyBody => 'Start adding products to organise your home\'s pantry';

  @override
  String get pantryScan => 'Scan';

  @override
  String get pantrySearchEmptyTitle => 'No results';

  @override
  String get pantrySearchEmptyBody => 'Try a different word';

  @override
  String get pantryAllOutTitle => 'What ran out is on your shopping list';

  @override
  String get pantryAllOutBody => 'Tick it there when you buy it and it comes back here';

  @override
  String get pantryScanTooltip => 'Scan the pantry';

  @override
  String get pantryAddManual => 'Add by hand';

  @override
  String pantryLowBanner(int count) {
    return 'Running low ($count)';
  }

  @override
  String get pantryUnspecified => ' (unspecified)';

  @override
  String get pantryToShopping => 'Add to shopping';

  @override
  String get pantryExpiringSoon => 'Expiring soon';

  @override
  String get pantrySuggestRecipe => 'Suggest a recipe';

  @override
  String get pantryExpired => 'Expired';

  @override
  String pantryRunsOutIn(int days) {
    return 'Runs out in $days days';
  }

  @override
  String get pantryShouldBeOut => 'Should be out by now';

  @override
  String pantryDaysLeft(String days) {
    return '$days days left';
  }

  @override
  String get pantryLow => 'Low';

  @override
  String get pantryExpiredShort => 'Expired';

  @override
  String pantryDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get pantryUseOne => 'Use one';

  @override
  String get pantryAddOne => 'Add one';

  @override
  String get pantryEditItem => 'Edit item';

  @override
  String get pantryOut => 'Out';

  @override
  String pantryKinds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count kinds',
      one: '1 kind',
    );
    return '$_temp0';
  }

  @override
  String get pantryShowKinds => 'Show kinds';

  @override
  String get pantryUsedOne => 'Used one';

  @override
  String get pantryIncreaseOne => 'Add one';

  @override
  String pantryQty(String qty) {
    return 'Quantity: $qty';
  }

  @override
  String get pantryAdded => 'Added';

  @override
  String get pantryAddTitle => 'Add a new product';

  @override
  String get pantryClose => 'Close';

  @override
  String get pantryNameHint => 'e.g. milk';

  @override
  String get pantryUnit => 'Unit';

  @override
  String get pantryCategory => 'Section';

  @override
  String get pantryExpiryField => 'Expiry date (optional)';

  @override
  String get necessityEssential => 'Essential';

  @override
  String get necessityImportant => 'Important';

  @override
  String get necessityLuxury => 'Luxury';

  @override
  String get necessityAuto => 'Auto';

  @override
  String get pantryNecessityHelp => 'Auto lets Zad decide. A luxury never counts as short.';

  @override
  String get pantryExpiryPick => 'Pick a date';

  @override
  String pantryExpiryEstimate(String date) {
    return 'Estimated: $date';
  }

  @override
  String get pantryExpiryEstimateNote => 'Leave it and I\'ll save this estimate; change it if you know the real date';

  @override
  String get pantryExpiryIn3Days => '3 days';

  @override
  String get pantryExpiryInWeek => 'A week';

  @override
  String get pantryExpiryInMonth => 'A month';

  @override
  String get pantryExpiryClear => 'Clear the date';

  @override
  String get notifNoneNew => 'No new notifications';

  @override
  String get pantryFinish => 'Used up';

  @override
  String pantryFinishedSnack(String name) {
    return '$name is used up';
  }

  @override
  String get pantryUndo => 'Undo';

  @override
  String get pantryDeleteItem => 'Delete item';

  @override
  String get pantryStarterTitle => 'Add your home\'s basics in one tap';

  @override
  String get pantryStarterBody => 'Tick what you have now; Zad keeps track and tells you before it runs out.';

  @override
  String pantryStarterAdd(int count) {
    return 'Add $count';
  }

  @override
  String get pantryStarterReceipt => 'Or photograph a receipt';

  @override
  String get introTitle => 'Tell me about you';

  @override
  String get introLead => 'Five questions and one optional, so I talk to you right and look after the people you care for.';

  @override
  String get introNameQuestion => 'What should I call you?';

  @override
  String get introNameHint => 'Your name or a nickname';

  @override
  String get introGenderQuestion => 'How should I address you?';

  @override
  String get introGenderMale => 'A man';

  @override
  String get introGenderFemale => 'A woman';

  @override
  String get introRoleQuestion => 'Who are you at home?';

  @override
  String get introRoleFather => 'Father';

  @override
  String get introRoleMother => 'Mother';

  @override
  String get introRoleHusband => 'Husband';

  @override
  String get introRoleWife => 'Wife';

  @override
  String get introRoleSon => 'Son';

  @override
  String get introRoleDaughter => 'Daughter';

  @override
  String get introRoleSingle => 'I live alone';

  @override
  String get introRoleStudent => 'Student';

  @override
  String get introRoleGrandparent => 'Grandparent';

  @override
  String get introRoleOther => 'Something else';

  @override
  String get introCaresQuestion => 'Who do you look after?';

  @override
  String get introCaresHint => 'Pick all that apply.';

  @override
  String get introCaresChildren => 'My children';

  @override
  String get introCaresParents => 'My parents';

  @override
  String get introCaresSpouse => 'My spouse';

  @override
  String get introCaresSiblings => 'My siblings';

  @override
  String get introCaresGrandparents => 'My grandparents';

  @override
  String get introCaresNobody => 'Nobody — just myself';

  @override
  String get introHouseholdQuestion => 'How many people live at home?';

  @override
  String get introHouseholdHint => 'Counting you. So I can work out what the home uses.';

  @override
  String get introHouseholdMany => '7 or more';

  @override
  String get introTraitsQuestion => 'What describes your home?';

  @override
  String get introTraitsHint => 'Optional. Pick what applies, or skip it.';

  @override
  String get introTraitNewlywed => 'Newly married';

  @override
  String get introTraitStudentAbroad => 'Studying abroad';

  @override
  String get introTraitSingleParent => 'Single parent';

  @override
  String get introTraitAlone => 'Just me at home';

  @override
  String get introPayDayQuestion => 'Which day of the month are you paid?';

  @override
  String get introPayDayHint => 'Optional — so I count your month from payday.';

  @override
  String get introPayDayNone => 'It varies / I\'d rather not say';

  @override
  String introPayDay(int day) {
    return 'Day $day';
  }

  @override
  String get introSave => 'Let\'s go';

  @override
  String get introSaveFailed => 'I couldn\'t save — check your connection and try again.';

  @override
  String get firstStepsTitle => 'First steps';

  @override
  String get firstStepsLead => 'Three steps in two minutes, and Zad starts working with you today.';

  @override
  String get firstStepsSpendTitle => 'Log your first expense';

  @override
  String get firstStepsSpendBody => 'Anything you spent today — coffee, a ride, bread. That\'s where Zad starts to understand your month.';

  @override
  String get firstStepsSpendDone => 'Logged ✓';

  @override
  String get firstStepsSpendAction => 'Log an expense';

  @override
  String get firstStepsAlertsTitle => 'Turn on notifications';

  @override
  String get firstStepsAlertsBody => 'So I can tell you when the budget is running low, and remind you of medicine and bills on time.';

  @override
  String get firstStepsAlertsDone => 'On ✓';

  @override
  String get firstStepsAlertsAction => 'Turn on';

  @override
  String get firstStepsTelegramTitle => 'Connect the Telegram bot';

  @override
  String get firstStepsTelegramBody => 'Without it, reminders and the «close your day» question won\'t reach you outside the app.';

  @override
  String get firstStepsGo => 'On to Zad';

  @override
  String get firstStepsLater => 'Finish later — open Zad';

  @override
  String get petLinesHungry => 'My tummy\'s rumbling… feed me?\nSo hungry, just a little something\nSmell food? No, that\'s me being hungry';

  @override
  String get petLinesThirsty => 'Thirsty… a little water?\nMy mouth is dry, water me\nOne glass of water and I\'m perfect';

  @override
  String get petLinesSleepy => 'Sleepy… good night\nYaaawn, carry on tomorrow?\nMy eyes are closing on their own…';

  @override
  String petLinesSad(String name) {
    return 'I missed you… and you forgot my food and water\n$name is a little sad… come sit with me';
  }

  @override
  String get petLinesHappy => 'I\'m happy with you\nThanks for remembering me\nYou\'re the best friend';

  @override
  String get petFirstMicHint => 'Try saying: “add an expense of 50”\nTap here and talk to me';

  @override
  String get petLinesIdleLogged => 'How\'s your day?\nI\'m here if you need me\nYou logged today — well done';

  @override
  String get petLinesIdleNotLogged => 'Logged your spending today?\nJust one expense and I\'ll be proud of you';

  @override
  String get petLinesFed => 'Yum yum!\nThank you\nBest meal ever';

  @override
  String get petLinesFull => 'I\'m full\nI can\'t eat any more';

  @override
  String get petLinesWatered => 'Ahh, refreshed!\nMuch better';

  @override
  String get petLinesNotThirsty => 'I don\'t want water now\nI\'ve had enough';

  @override
  String get petLinesPetted => 'Hehe, that tickles\nMore! More!\nLove you';

  @override
  String get cookDone => 'Cooked it';

  @override
  String get cookSheetTitle => 'Take what you used off the pantry';

  @override
  String get cookSheetHint => 'These are my guesses — change them if you used more or less.';

  @override
  String cookConfirm(int count) {
    return 'Take off $count';
  }

  @override
  String get cookNothing => 'None of this recipe\'s ingredients are in your pantry.';

  @override
  String cookDoneSnack(int count) {
    return 'Took $count off the pantry';
  }

  @override
  String get cookLess => 'Less';

  @override
  String get cookMore => 'More';

  @override
  String get profileRegionTitle => 'Your region';

  @override
  String get profileRegionHijazi => 'Hijazi';

  @override
  String get profileRegionNajdi => 'Najdi';

  @override
  String get profileRegionEast => 'Eastern';

  @override
  String get profileRegionSouth => 'Southern';

  @override
  String get profileRegionGeneral => 'General';

  @override
  String get pantryCatAll => 'All';

  @override
  String get pantryCatGrocery => 'Grocery';

  @override
  String get pantryCatVegetables => 'Vegetables';

  @override
  String get pantryCatFruit => 'Fruit';

  @override
  String get pantryCatMeat => 'Meat';

  @override
  String get pantryCatDairy => 'Dairy';

  @override
  String get pantryCatDrinks => 'Drinks';

  @override
  String get pantryCatCare => 'Personal care';

  @override
  String get pantryCatOther => 'Other';

  @override
  String get pantryUnitPiece => 'Piece';

  @override
  String get pantryUnitKilo => 'kg';

  @override
  String get pantryUnitGram => 'g';

  @override
  String get pantryUnitLitre => 'Litre';

  @override
  String get pantryUnitCan => 'Can / box';

  @override
  String get pantryUnitBag => 'Bag';

  @override
  String get pantryUnitBottle => 'Bottle';

  @override
  String get pantryUnitCrate => 'Crate';

  @override
  String get shopShareHeader => 'Zad shopping list:';

  @override
  String shopShareTotal(String total, String currency) {
    return 'Total: $total $currency';
  }

  @override
  String shopShareEstimate(int priced, int all) {
    String _temp0 = intl.Intl.pluralLogic(
      all,
      locale: localeName,
      other: '$all items',
      one: '1 item',
    );
    return '(estimate for $priced of $_temp0)';
  }

  @override
  String get agentToolSetAppSetting => 'Changed a setting';

  @override
  String get agentToolDeleteMemory => 'Forgot a note';

  @override
  String get agentToolRestoreDeleted => 'Brought back something deleted';

  @override
  String get agentToolMarkSubscriptionPaid => 'Paid a subscription';

  @override
  String get agentToolAddShortages => 'Shortages to the list';

  @override
  String get agentToolSnoozeDose => 'Put a dose off';

  @override
  String get agentToolReportPrice => 'Reported a price';

  @override
  String get agentToolClearPlaceVisits => 'Cleared places visited';

  @override
  String get agentToolRateRecipe => 'Rated a recipe';

  @override
  String get agentToolDismissInsight => 'Closed an insight';

  @override
  String get rewardsCardTitle => 'Zad rewards';

  @override
  String get rewardsCardBody => 'Watch an ad for extra messages, or subscribe and skip the ads.';

  @override
  String get rewardsSubscribe => 'Go Zad Premium';

  @override
  String get rewardsTelegram => 'Zad bot on Telegram';

  @override
  String get profileTelegramSubtitle => 'Link your account so reminders reach you';

  @override
  String get profileExportTitle => 'Export my data';

  @override
  String get profileExportSubtitle => 'A copy of everything Zad knows about you';

  @override
  String get profileExportFailed => 'Couldn\'t prepare the file, try again';

  @override
  String get profileExportSubject => 'My data from Zad';

  @override
  String get homeCareRenewsToday => 'Renews today';

  @override
  String get homeCareRenewsTomorrow => 'Renews tomorrow';

  @override
  String homeCareRenewsInDays(Object days) {
    return 'Renews in $days days';
  }

  @override
  String homeCareDoseAt(Object time) {
    return 'Dose at $time';
  }

  @override
  String get homeCareDoseNow => 'Dose due now';

  @override
  String get introSayPantry => 'This fridge is mine!';

  @override
  String get introSayFamily => 'The whole house in one hand';

  @override
  String get introSayAssistant => 'I learn from you every day';

  @override
  String get introSayBudget => 'And we save together';

  @override
  String get authZadoWatching => 'Zado watches what you type… except the password.';

  @override
  String get authZadoNotLooking => 'Not looking, promise';

  @override
  String authZadoHello(String name) {
    return 'Hi $name!';
  }

  @override
  String get consentTitle => 'Before we start, here is our deal';

  @override
  String consentVersionLine(String terms, String updated) {
    return 'Terms $terms and Privacy Policy 4.0 · $updated';
  }

  @override
  String get consentPoint1Lead => 'We only keep what you enter.';

  @override
  String get consentPoint1Body => 'Your account, money, pantry, medicines, appointments and family chat, so Zad can help you with them.';

  @override
  String get consentPoint2Lead => 'Every permission is yours to give.';

  @override
  String get consentPoint2Body => 'Bank notifications, location, camera and microphone: each one is asked for when you use the feature, and you can switch it off at any time.';

  @override
  String get consentPoint3Lead => 'We never sell your data.';

  @override
  String get consentPoint3Body => 'And we never read bank passwords, card numbers or OTP codes.';

  @override
  String get consentPointAiLead => 'What you send goes to outside AI providers.';

  @override
  String get consentPointAiBody => 'To understand you and answer, what you type or say, your bank messages and your receipts are sent to third-party AI providers (such as Google and Groq) to be processed, and for nothing else.';

  @override
  String get consentPoint4Lead => 'The AI helps, and it can be wrong.';

  @override
  String get consentPoint4Body => 'Check the numbers before any decision; Zad is not a bank or a financial adviser.';

  @override
  String get consentPoint5Lead => 'The free plan has ads';

  @override
  String get consentPoint5Body => ' from Google. Children\'s accounts have no ads at all.';

  @override
  String get consentPoint6Lead => 'Your data is yours.';

  @override
  String get consentPoint6Body => 'Export it at any time, or delete your account; deletion completes after 14 days, during which you can come back.';

  @override
  String get consentPoint7Lead => 'Zad is for adults, 18 and over.';

  @override
  String get consentPoint7Body => 'Children join as members of their guardian\'s family.';

  @override
  String get consentLegalToggle => 'Full legal text (in English)';

  @override
  String get consentPrivacyLink => 'Privacy Policy';

  @override
  String get consentTermsLink => 'Terms of Use';

  @override
  String get consentTermsVersion => '2.2';

  @override
  String get consentTermsUpdated => 'November 2026';

  @override
  String get worldLabelBrain => 'Zad\'s brain';

  @override
  String get worldLabelChef => 'Chef Zad';

  @override
  String get worldLabelInv => 'Pantry';

  @override
  String get worldLabelShop => 'Shopping';

  @override
  String get worldLabelTx => 'Transactions';

  @override
  String get worldLabelBudget => 'Money';

  @override
  String get worldLabelStmt => 'Statement';

  @override
  String get worldLabelSubs => 'Commitments';

  @override
  String get worldLabelPh => 'Pharmacy';

  @override
  String get worldLabelAppt => 'Appointments';

  @override
  String get worldLabelMaint => 'Maintenance';

  @override
  String get worldLabelDocs => 'Documents';

  @override
  String get worldLabelPlaces => 'My places';

  @override
  String get worldLabelComp => 'Zad\'s companion';

  @override
  String get worldLabelChat => 'Chat';

  @override
  String get worldLabelNotif => 'Notifications';

  @override
  String get worldLabelProfile => 'My account';

  @override
  String get worldLabelPrem => 'Zad plans';

  @override
  String get worldLabelTas => 'Tasbih garden';

  @override
  String get worldLabelGames => 'Zado\'s games';

  @override
  String get worldLabelPrices => 'Today\'s prices';

  @override
  String get worldLabelOffers => 'My offers';

  @override
  String get worldLabelAch => 'Achievements';

  @override
  String get worldLinksTitle => 'Connected to';

  @override
  String get worldLinksHint => 'What happens here affects:';

  @override
  String get worldBack => 'Back';

  @override
  String pantryWorldEyebrow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
      zero: 'No items yet',
    );
    return '$_temp0';
  }

  @override
  String pantryWorldState(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things are running out',
      one: '1 thing is running out',
      zero: 'Nothing is running out',
    );
    return '$_temp0';
  }

  @override
  String pantryLegendLow(int count) {
    return '$count running out';
  }

  @override
  String pantryLegendExpiring(int count) {
    return '$count expiring soon';
  }

  @override
  String pantryLegendOk(int count) {
    return '$count fine';
  }

  @override
  String get brainWorldState => 'Connected and learning';

  @override
  String brainWorldEyebrow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items connected',
      one: '1 item connected',
      zero: 'Nothing connected yet',
    );
    return '$_temp0';
  }

  @override
  String get brainFilterAll => 'All';

  @override
  String get brainFilterLabel => 'Area filters';

  @override
  String get brainNetworkEmptyTitle => 'Zad is still learning about you';

  @override
  String get brainNetworkEmptyMessage => 'Log your spending or add pantry items and medicines, and this network grows.';

  @override
  String get brainCardStaffTitle => 'Zad\'s team';

  @override
  String get brainCardStaffBody => 'What the morning round noticed';

  @override
  String get brainCardMemoryTitle => 'What Zad knows about me';

  @override
  String get brainCardMemoryBody => 'Correct it or let it forget';

  @override
  String get brainCardGraphTitle => 'Zad\'s network';

  @override
  String get brainCardGraphBody => 'The people, places and things Zad knows and how they connect — export to Obsidian';

  @override
  String get brainCardMapTitle => 'Zad\'s map';

  @override
  String get brainCardMapBody => 'How your budget and home connect';

  @override
  String get brainCardLogTitle => 'What Zad did for you';

  @override
  String get brainCardLogBody => 'All it recorded or changed, with undo';

  @override
  String get brainCardHealthTitle => 'Zad\'s brain health';

  @override
  String get brainCardHealthBody => 'Whether Zad is working in the background or stopped, and why';

  @override
  String brainTelemetryLinks(int active, int total) {
    return 'Links: $active/$total';
  }

  @override
  String get brainTelemetryDecisions => 'Decisions today';

  @override
  String get brainTelemetryGauge => 'Stability';

  @override
  String get brainTelemetryStable => 'Stable';

  @override
  String get brainTelemetryAlert => 'Alert';

  @override
  String get zadStatusTitle => 'Zad status';

  @override
  String get zadStatusAllGood => 'Zad is working and watching';

  @override
  String get zadStatusNeedsFix => 'Something needs one step from you';

  @override
  String zadStatusAllButOne(String what) {
    return 'All working except: $what';
  }

  @override
  String get zadStatusWorking => 'Working';

  @override
  String get zadStatusStopped => 'Needs turning on';

  @override
  String get zadStatusMaybe => 'May stop';

  @override
  String get zadStatusBank => 'Bank message reading';

  @override
  String get zadStatusBankOk => 'Zad is reading your bank messages and logging them.';

  @override
  String get zadStatusBankOff => 'Bank message reading is off. Turn it on so your balance and spending update by themselves.';

  @override
  String get zadStatusBankStalled => 'The service has not seen a notification for a while. If it is on: switch it off and on again on the screen that opens.';

  @override
  String get zadStatusBankSilent => 'On, but no message has arrived yet. If you expect a bank message and it did not come: switch it off and on again.';

  @override
  String get zadStatusNotifications => 'Notifications';

  @override
  String get zadStatusNotificationsOk => 'Dose, bill and budget alerts reach you.';

  @override
  String get zadStatusNotificationsOff => 'Notifications are off, so dose and bill alerts will not reach you.';

  @override
  String get zadStatusLocation => 'Location';

  @override
  String get zadStatusLocationOk => 'Location is on; deals and nearby shops are worked out from where you are.';

  @override
  String get zadStatusLocationServiceOff => 'Location is switched off on the phone, so readings will not be from where you really are.';

  @override
  String get zadStatusLocationDenied => 'Zad is not allowed to know where you are, so deals and nearby shops will not work.';

  @override
  String get zadStatusBackground => 'Location all the time';

  @override
  String get zadStatusBackgroundOk => 'Street alerts work even with the app closed.';

  @override
  String get zadStatusBackgroundOff => 'Without \"all the time\", street alerts will not work while the app is closed.';

  @override
  String get zadStatusBattery => 'Battery saver';

  @override
  String get zadStatusBatteryOk => 'The phone is not restricting Zad in the background.';

  @override
  String get zadStatusBatteryWarn => 'The phone may stop Zad in the background. Choose \"Unrestricted\" so reading does not cut out.';

  @override
  String get zadStatusFixOpenSettings => 'Open settings';

  @override
  String get zadStatusFixAllow => 'Allow';

  @override
  String get zadStatusFixLocationOn => 'Turn location on';

  @override
  String get zadStatusFixBattery => 'Remove limits';

  @override
  String get zadStatusFixPaste => 'Share or paste the message here';

  @override
  String get pasteMessageTitle => 'Paste the bank message';

  @override
  String get pasteMessageBody => 'Copy the bank or bill message and paste it here, or share it to Zad from your messages. Zad asks you before saving anything.';

  @override
  String get pasteMessageHint => 'Paste the message here';

  @override
  String get pasteMessageSend => 'Send to Zad';

  @override
  String get pasteMessageSent => 'Zad got it — it will ask you before saving anything';

  @override
  String get pasteMessageFailed => 'It was not sent — try again';

  @override
  String get rescueBankTitle => 'Bank message reading needs turning on';

  @override
  String get rescueBankBody => 'The phone shut Zad down in the background, so new payments are not being recorded. Turn notification access back on and remove the battery limits.';

  @override
  String get rescueLocationTitle => 'Location was switched off for Zad';

  @override
  String get rescueLocationBody => 'Without location, store and area alerts do not work. Allow it again.';

  @override
  String get rescueOpenListener => 'Notification access';

  @override
  String get rescueBattery => 'Battery limits';

  @override
  String get rescueAutostart => 'Autostart';

  @override
  String get gamesHubButton => 'Zado\'s games';

  @override
  String get gamesHubTitle => 'Zado\'s games';

  @override
  String get gamesBackTooltip => 'Back';

  @override
  String get gamesHubIntro => 'Play, keep the streak, earn seeds';

  @override
  String gamesHubToday(int target, String game) {
    return 'Today\'s challenge: $target points in \"$game\"';
  }

  @override
  String gamesHubWeekly(int days, int goal) {
    return 'Weekly box: $days of $goal days in a row';
  }

  @override
  String gamesHubStreak(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days in a row',
      one: '1 day',
      zero: 'Start your streak today',
    );
    return '$_temp0';
  }

  @override
  String gamesHubBest(int score) {
    return 'Best: $score';
  }

  @override
  String get gamesHubNotPlayed => 'Not played yet';

  @override
  String get gamesHubPlay => 'Play';

  @override
  String get gamesHubChallengeDone => 'Today\'s challenge done';

  @override
  String get gameNameBall => 'Catch the ball';

  @override
  String get gameNameRun => 'Zado\'s Hop';

  @override
  String get gameNameSort => 'Zado Sorts';

  @override
  String get gameNameStar => 'Catch the Stars';

  @override
  String get gameBlurbBall => 'A ball keeps dodging: catch it fast and build a combo';

  @override
  String get gameBlurbRun => 'Jump the crates, grab seeds, the pace keeps rising';

  @override
  String get gameBlurbSort => 'Merge matching seeds, a new puzzle every day';

  @override
  String get gameBlurbStar => 'Move Zado and catch the stars before they land';

  @override
  String gameBest(int score) {
    return 'Best: $score';
  }

  @override
  String get gameNewBest => 'New best!';

  @override
  String get gameEndTitle => 'Round over';

  @override
  String gameEndScore(int score) {
    return '$score points';
  }

  @override
  String gameChallenge(int target) {
    return 'Today\'s challenge: reach $target points';
  }

  @override
  String gameChallengeProgress(int done, int target) {
    return '$done of $target';
  }

  @override
  String get gameChallengeDone => 'Challenge done today, well played!';

  @override
  String gameSeedsGranted(int count) {
    return '+$count seeds';
  }

  @override
  String gameSeedsLeft(int count) {
    return '$count seeds left today';
  }

  @override
  String get gameSeedsCapped => 'Daily seed limit reached';

  @override
  String get gameDouble => 'Double the seeds';

  @override
  String get gameDoubleHint => 'With a short ad';

  @override
  String get gameContinue => 'Continue from here';

  @override
  String get gameContinueHint => 'With a short ad, once per round';

  @override
  String get gameAdUnavailable => 'No ad available right now';

  @override
  String get gameAdDismissed => 'The ad was closed early. Watch it to the end to double the seeds';

  @override
  String get gameAdFailed => 'The ad didn\'t load. Try again in a moment';

  @override
  String get gameAgain => 'Play again';

  @override
  String get gameDone => 'Done';

  @override
  String get gamePaused => 'Game paused';

  @override
  String get gameResume => 'Resume';

  @override
  String gameScoreSemantics(int score) {
    return 'Score $score';
  }

  @override
  String gameCombo(int n) {
    return 'Combo ×$n';
  }

  @override
  String gameLevel(int n) {
    return 'Level $n';
  }

  @override
  String gameLives(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count lives',
      one: '1 life',
      zero: 'No lives left',
    );
    return '$_temp0';
  }

  @override
  String runGameTitle(String name) {
    return '$name\'s Hop';
  }

  @override
  String runGameHint(String name) {
    return 'Tap the screen to make $name jump';
  }

  @override
  String runGameHit(String name) {
    return '$name bumped!';
  }

  @override
  String runGameSeedsSemantics(int count) {
    return 'Seeds $count';
  }

  @override
  String get sortGameTitle => 'Zado Sorts';

  @override
  String get sortGameHint => 'Swipe any way or use the arrows, and merge matching seeds';

  @override
  String get sortGameDaily => 'Today\'s puzzle';

  @override
  String get sortGameStuck => 'No moves left';

  @override
  String get sortGameLeft => 'Left';

  @override
  String get sortGameRight => 'Right';

  @override
  String get sortGameUp => 'Up';

  @override
  String get sortGameDown => 'Down';

  @override
  String sortGameTile(int value) {
    return 'Seed of level $value';
  }

  @override
  String sortGameStage(int stage) {
    return 'Stage $stage';
  }

  @override
  String get starGameTitle => 'Catch the Stars';

  @override
  String starGameHint(String name) {
    return 'Drag $name left and right to catch the stars';
  }

  @override
  String get starGameOver => 'The stars got away';

  @override
  String shopWorldEyebrow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things missing',
      one: '1 thing missing',
      zero: 'Nothing missing',
    );
    return '$_temp0';
  }

  @override
  String shopWorldStores(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'From $count shops',
      one: 'From 1 shop',
    );
    return '$_temp0';
  }

  @override
  String get shopWorldAnyStore => 'From any shop';

  @override
  String get shopWorldDone => 'The list is empty';

  @override
  String get shopGroupAnyStore => 'Any shop';

  @override
  String shopPantryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items in the pantry',
      one: '1 item in the pantry',
      zero: 'The pantry is empty',
    );
    return '$_temp0';
  }

  @override
  String apptWorldToday(String weekday) {
    return 'Today is $weekday';
  }

  @override
  String apptWorldNext(String title, String when) {
    return '$title $when';
  }

  @override
  String get apptWorldNone => 'Nothing coming up';

  @override
  String get apptNextLabel => 'Next up';

  @override
  String get apptInNow => 'now';

  @override
  String apptInMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'in $count minutes',
      one: 'in 1 minute',
    );
    return '$_temp0';
  }

  @override
  String apptInHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'in $count hours',
      one: 'in 1 hour',
    );
    return '$_temp0';
  }

  @override
  String apptInDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'in $count days',
      one: 'in 1 day',
    );
    return '$_temp0';
  }

  @override
  String phEyebrowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count medicines',
      one: '1 medicine',
    );
    return '$_temp0';
  }

  @override
  String get phFamilyEyebrow => 'Family pharmacy';

  @override
  String phMemberState(String name) {
    return '$name\'s schedule';
  }

  @override
  String get phNoDosesToday => 'No doses today';

  @override
  String phDoseDueNow(String name) {
    return '$name is due now';
  }

  @override
  String phNextDose(String when) {
    return 'Next dose $when';
  }

  @override
  String phDoseMissedLine(String name) {
    return 'You missed $name';
  }

  @override
  String get phDosesDone => 'Today\'s doses are done';

  @override
  String get phPeriodMorning => 'in the morning';

  @override
  String get phPeriodNoon => 'at noon';

  @override
  String get phPeriodAfternoon => 'in the afternoon';

  @override
  String get phPeriodNight => 'at night';

  @override
  String phClockWords(String hour, String minutes, String period) {
    return '$hour$minutes $period';
  }

  @override
  String get phDoseTaken => 'Taken';

  @override
  String get phDoseDue => 'Due now';

  @override
  String get phDoseMissed => 'Missed';

  @override
  String get phDoseUpcoming => 'Coming up';

  @override
  String get phDoseSnoozed => 'Snoozed';

  @override
  String get phDosePassed => 'Time passed';

  @override
  String get phSnooze => 'Later';

  @override
  String get phTake => 'Take';

  @override
  String get phTakeFor => 'Mark taken';

  @override
  String phForPerson(String name) {
    return 'For $name';
  }

  @override
  String get phCourseDone => 'Course finished';

  @override
  String phExpiredAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Expired $count days ago',
      one: 'Expired 1 day ago',
    );
    return '$_temp0';
  }

  @override
  String phExpiresIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Expires in $count days',
      one: 'Expires in 1 day',
    );
    return '$_temp0';
  }

  @override
  String phRemaining(int count, String unit) {
    return '$count $unit left';
  }

  @override
  String phSupplyDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Lasts $count days',
      one: 'Lasts 1 day',
      zero: 'Lasts under a day',
    );
    return '$_temp0';
  }

  @override
  String get phDelete => 'Delete';

  @override
  String get phBadDoseTime => 'A dose time is not understood — fix it';

  @override
  String get phNoSchedule => 'No times — I won\'t remind you';

  @override
  String get phSetTimes => 'Set dose times';

  @override
  String get phConfirmQtyBadge => 'Quantity needs confirming';

  @override
  String get phTakeDose => 'Take a dose';

  @override
  String get phRefill => 'Reorder';

  @override
  String get phToShopping => 'Add to shopping';

  @override
  String get phHowMuchLeft => 'Update the amount left';

  @override
  String phAddedToShopping(String name) {
    return 'Added $name to the shopping list';
  }

  @override
  String get phDosesToday => 'Today\'s doses';

  @override
  String get phNoDosesLeft => 'No doses left today.';

  @override
  String get phNoTimesYet => 'No medicine has times yet — set times on one below and I will remind you.';

  @override
  String get phLoadFailed => 'Couldn\'t load the medicines';

  @override
  String get phEmptyTitle => 'No medicines yet';

  @override
  String get phPullRetry => 'Pull down to try again.';

  @override
  String get phEmptyGuide => 'Add it with the button, photograph the box, or tell Zad: \"I take Concor one tablet morning and night\" and it will log it with its times.';

  @override
  String get phMedicines => 'Medicines';

  @override
  String phTimesTitle(String name) {
    return '$name times';
  }

  @override
  String get phTimesHint => 'I will remind you at each time, and you can log the dose in one tap.';

  @override
  String get phSaveTimes => 'Save times';

  @override
  String get phAdherence => 'Dose adherence';

  @override
  String get phAdherenceWaiting => 'Waiting for the first dose';

  @override
  String get phCountTotal => 'Medicines';

  @override
  String get phCountExpiring => 'Expiring soon';

  @override
  String get phCountLow => 'Low stock';

  @override
  String phExpiredBanner(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count expired medicines — dispose of them safely',
      one: '1 expired medicine — dispose of it safely',
    );
    return '$_temp0';
  }

  @override
  String get phExpiringHeading => 'Expiring soon — dispose of them safely';

  @override
  String get phCostSpending => 'Health spending this month';

  @override
  String get phCostBoxes => 'Medicine box prices';

  @override
  String get phTabMe => 'Me';

  @override
  String get phTabMember => 'Member';

  @override
  String get phMemberFallback => 'the member';

  @override
  String phHeadNote(String name) {
    return 'You are the family head — you see $name\'s schedule, edit it and mark a dose if you helped';
  }

  @override
  String phReadOnlyNote(String name) {
    return '$name\'s schedule is for following only — the family head edits';
  }

  @override
  String phAddFor(String name) {
    return 'Medicine for $name';
  }

  @override
  String phMemberLoadFailed(String name) {
    return 'Couldn\'t load $name\'s medicines';
  }

  @override
  String get phMemberEmptyTitle => 'No medicines you can see yet';

  @override
  String get phMemberEmptyGuide => 'Each person\'s medicines show here once they agree — ask to follow from their page in My Family';

  @override
  String phMemberDoses(String name) {
    return '$name\'s doses today';
  }

  @override
  String get phEdit => 'Edit';

  @override
  String phEditTitle(String name) {
    return 'Edit $name';
  }

  @override
  String get phPhoto => 'Medicine photo';

  @override
  String get phAdd => 'Add';

  @override
  String get phScanUnclear => 'Couldn\'t read the box clearly — try a better angle';

  @override
  String get phScanOk => 'Medicine details read';

  @override
  String get phScanReading => 'Reading the medicine box with AI...';

  @override
  String get phScanBtn => 'Scan the box with the camera';

  @override
  String get phAddTitle => 'Add a medicine';

  @override
  String get phReviewTitle => 'Review the medicine';

  @override
  String get phReadFromBox => 'Read from the box — fix anything wrong before you save.';

  @override
  String get phFieldName => 'Medicine name';

  @override
  String get phCareTitle => 'Who gets the reminders?';

  @override
  String get phCareHint => 'Dose and missed-dose reminders go to that person and say whose medicine it is. With no choice they stay with you.';

  @override
  String phCareFor(String person) {
    return '$person\'s medicines';
  }

  @override
  String get phCarePending => 'Waiting for a yes — reminders stay with you until then';

  @override
  String get phCareAccepted => 'Accepted — reminders go there';

  @override
  String get phCareDeclined => 'Declined — reminders stay with you';

  @override
  String phCareRequest(String owner, String person) {
    return '$owner asked you to look after the reminders for $person\'s medicines';
  }

  @override
  String phCareMine(String person) {
    return 'You look after the reminders for $person\'s medicines';
  }

  @override
  String get phCareOwner => 'The head of the family';

  @override
  String get phCareAccept => 'Accept';

  @override
  String get phCareReject => 'I can\'t';

  @override
  String get phCareStop => 'Stop looking after it';

  @override
  String get phCareFailed => 'Not saved — check the connection and try again';

  @override
  String get phFieldForWhom => 'For whom? (leave empty if it is yours)';

  @override
  String get phHintPeople => 'Mum, Dad, Youssef…';

  @override
  String get phFieldDosageNote => 'Dosage (e.g. after food)';

  @override
  String get phFieldTimesOptional => 'Dose times (optional)';

  @override
  String get phTimesNone => 'No times, no reminders — pick the times yourself.';

  @override
  String get phFieldAmount => 'Amount';

  @override
  String phFieldAmountCur(String currency) {
    return 'Amount ($currency)';
  }

  @override
  String get phMoreDetails => 'More details (optional)';

  @override
  String get phSave => 'Save';

  @override
  String get phCancel => 'Cancel';

  @override
  String get phConfirm => 'Confirm';

  @override
  String get phPickTime => 'Pick a dose time';

  @override
  String get phAddTime => 'Add a time';

  @override
  String get phPickExpiry => 'Expiry date — tap to pick';

  @override
  String get phFieldQty => 'Quantity left';

  @override
  String get phFieldUnit => 'Unit';

  @override
  String get phFieldDailyCount => 'Doses a day';

  @override
  String phFieldPerDose(String unit) {
    return 'How many $unit per dose?';
  }

  @override
  String get phPresetMorning => 'Morning';

  @override
  String get phPresetNoon => 'Noon';

  @override
  String get phPresetEvening => 'Evening';

  @override
  String get phPresetBed => 'Bedtime';

  @override
  String get phFieldIngredient => 'Active ingredient';

  @override
  String get phFieldDosageFreq => 'Dosage (e.g. a tablet every 8 hours)';

  @override
  String get phChronic => 'Chronic medicine / monthly repeat prescription';

  @override
  String get phForFamilyMember => 'For which family member';

  @override
  String get phNone => 'None';

  @override
  String phDeleteBody(String name) {
    return 'Delete \"$name\" from the pharmacy?';
  }

  @override
  String phQtyCurrent(String name, int count, String unit) {
    return '$name — recorded quantity: $count $unit';
  }

  @override
  String get phPerDoseHelp => 'Without this I can\'t work out how many days the stock lasts';

  @override
  String phRefillTitle(String name) {
    return 'Reorder $name';
  }

  @override
  String phAddedQty(String unit) {
    return 'Quantity added ($unit)';
  }

  @override
  String get phPrice => 'Price';

  @override
  String get phExpiryDate => 'Expiry date';

  @override
  String get phAlarmHint => 'Turn on \"Exact alarms\" in Settings so dose reminders ring on time';

  @override
  String get phErrNotHead => 'Only the family head can edit a family member\'s medicines.';

  @override
  String get phErrOffline => 'No internet right now — nothing was saved. Try again when it is back.';

  @override
  String get phErrNotFound => 'That medicine is no longer there — refresh the page.';

  @override
  String get phErrDuplicate => 'This member already has a medicine with that name.';

  @override
  String get phErrRejected => 'The server refused to save. Try again.';

  @override
  String get tasEyebrow => 'A flower every 33 · a new tree stage every 99';

  @override
  String tasStateLine(int count, int flowers) {
    return '$count tasbih · $flowers flowers';
  }

  @override
  String get tasStateEmpty => 'Say your first tasbih and flowers will bloom';

  @override
  String get tasTabMine => 'My garden';

  @override
  String get tasTabFamily => 'Family trees';

  @override
  String get tasTabChallenges => 'Challenges';

  @override
  String get tasStage1 => 'Seed';

  @override
  String get tasStage2 => 'Sprout';

  @override
  String get tasStage3 => 'Sapling';

  @override
  String get tasStage4 => 'Tree';

  @override
  String get tasStage5 => 'Fruiting tree';

  @override
  String get tasStatLevel => 'Stage';

  @override
  String tasStatLevelValue(int level) {
    return '$level/5';
  }

  @override
  String get tasStatTotal => 'All-time';

  @override
  String get tasStatStreak => 'Streak';

  @override
  String get tasStatFlowers => 'Flowers';

  @override
  String get tasStatSession => 'This session';

  @override
  String tasNext(int score, int next) {
    return '$score / $next to the next stage';
  }

  @override
  String get tasComplete => 'Complete!';

  @override
  String tasStreakDays(int days) {
    return '$days days in a row';
  }

  @override
  String get tasTapLabel => 'Count';

  @override
  String get tasReset => 'Reset';

  @override
  String get tasCycle => 'Cycle';

  @override
  String get tasLevelUp => 'Your tree grew!';

  @override
  String get tasBloom => 'A new flower bloomed!';

  @override
  String tasSeedsGranted(int seeds) {
    return '+$seeds seeds';
  }

  @override
  String tasMyTrees(int count) {
    return 'My trees ($count)';
  }

  @override
  String get tasNewTree => 'New tree';

  @override
  String get tasNoTreeTitle => 'No tree yet';

  @override
  String get tasNoTreeMsg => 'Plant your first tree and start counting.';

  @override
  String get tasTreeNameLabel => 'Tree name';

  @override
  String get tasRenameTitle => 'Name the tree';

  @override
  String get tasNewTreeHint => 'Add a new tree to your garden!';

  @override
  String get tasTreeNameExample => 'e.g. the apple tree';

  @override
  String get tasCancel => 'Cancel';

  @override
  String get tasSave => 'Save';

  @override
  String get tasAdd => 'Add';

  @override
  String get tasLeaderboard => 'Leaderboard';

  @override
  String get tasShare => 'Share the ranking';

  @override
  String get tasNoTreesTitle => 'No trees yet';

  @override
  String get tasNoTreesMsg => 'As soon as someone in the family counts, their tree shows up here.';

  @override
  String tasMemberTrees(int trees, int mature) {
    return '$trees trees | $mature fruiting';
  }

  @override
  String get tasUnit => 'tasbih';

  @override
  String get tasChallengesTitle => 'Family challenges';

  @override
  String get tasChallengesTagline => 'Challenge your family to count!';

  @override
  String get tasNewChallenge => 'New challenge';

  @override
  String get tasNoChallengesTitle => 'No challenges right now';

  @override
  String get tasNoChallengesAdmin => 'Tap + to start the family\'s first challenge.';

  @override
  String get tasNoChallengesMember => 'Ask the admin to start a new challenge!';

  @override
  String get tasOngoing => 'Ongoing';

  @override
  String get tasChallengeTitleLabel => 'Challenge title';

  @override
  String get tasChallengeDescLabel => 'Description (optional)';

  @override
  String get tasChallengeTargetLabel => 'Goal (number of tasbih)';

  @override
  String get tasNightSky => 'The garden at night';

  @override
  String get tasDaySky => 'The garden by day';

  @override
  String txWorldEyebrow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
      zero: 'No transactions yet',
    );
    return '$_temp0';
  }

  @override
  String txWorldState(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count logged themselves today',
      one: '1 logged itself today',
      zero: 'Nothing logged itself today',
    );
    return '$_temp0';
  }

  @override
  String get txSourceBank => 'A bank message';

  @override
  String txSourceBankNamed(String bank) {
    return '$bank · message';
  }

  @override
  String get txSourceReceipt => 'A photographed receipt';

  @override
  String get txSourceVoice => 'You said it';

  @override
  String get txSourceStatement => 'From a statement';

  @override
  String get txSourcePharmacy => 'Pharmacy refill';

  @override
  String get txSourceManual => 'Typed by you';

  @override
  String budgetWorldUntil(int day) {
    return 'Until day $day';
  }

  @override
  String budgetWorldDaysLeft(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days left',
      one: '1 day left',
      zero: 'Last day',
    );
    return '$_temp0';
  }

  @override
  String budgetWorldState(String amount, String perDay) {
    return 'You have $amount · $perDay a day';
  }

  @override
  String budgetWorldAvailable(String amount) {
    return 'You have $amount';
  }

  @override
  String statementWorldStateLess(int pct) {
    return 'You spent $pct% less than the same days last month';
  }

  @override
  String statementWorldStateMore(int pct) {
    return 'You spent $pct% more than the same days last month';
  }

  @override
  String get statementWorldStateSame => 'Your spending is level with last month';

  @override
  String get statementWorldStateNone => 'Import a statement to see where your money goes';

  @override
  String get statementWorldBreakdownTitle => 'Where your money comes from and goes';

  @override
  String get statementWorldIn => 'Income';

  @override
  String get statementWorldEmptyTitle => 'Nothing this month yet';

  @override
  String get statementWorldEmptyBody => 'Import a statement or log a transaction and your income and spending by category show up here.';

  @override
  String get statementPickBody => 'Choose your statement: a PDF from your bank app, a photo, or a CSV file. Zad reads the entries and checks them against the statement balance, and nothing is saved until you review it.';

  @override
  String get statementReading => 'Reading the statement… a long one takes a minute';

  @override
  String get statementPickButton => 'Choose statement';

  @override
  String get statementMapIntro => 'Say which column of the file is which — files differ from bank to bank';

  @override
  String get statementMapDate => 'Date column';

  @override
  String get statementMapTitle => 'Description column';

  @override
  String get statementMapAmount => 'Amount column';

  @override
  String get statementMapCategory => 'Category column (optional)';

  @override
  String get statementMapInvert => 'Flip the amount sign (if negative means money in here)';

  @override
  String get statementMapContinue => 'Continue to review';

  @override
  String get statementMapNone => 'None';

  @override
  String statementMapColumnN(int n) {
    return 'Column $n';
  }

  @override
  String statementPreviewCount(int rows, int checked) {
    return '$rows rows — $checked selected to import';
  }

  @override
  String get statementPreviewEmptyTitle => 'No transactions found in the file';

  @override
  String get statementPreviewEmptyBody => 'The file was read but has no rows I can import — make sure it is a statement in CSV or readable PDF form.';

  @override
  String get statementRowUnreadable => 'The date or amount of this row could not be read';

  @override
  String get statementRowBalance => 'The statement balance does not match this row — check the amount';

  @override
  String get statementCheckBalanced => 'The numbers match the statement balance';

  @override
  String get statementCheckMismatch => 'Some numbers do not match the statement balance — those rows are left unticked, review them';

  @override
  String get statementCheckUnknown => 'The statement has no balance to check against — review every row before importing';

  @override
  String statementDropped(String text, int n) {
    return '$text. $n rows could not be read.';
  }

  @override
  String placesWorldEyebrow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count outings',
      one: '1 outing',
      zero: 'No outings yet',
    );
    return '$_temp0';
  }

  @override
  String placesWorldState(int count, String alerts) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places',
      one: '1 place',
      zero: 'No places',
    );
    String _temp1 = intl.Intl.selectLogic(
      alerts,
      {
        'on': 'street alerts on',
        'other': 'street alerts off',
      },
    );
    return '$_temp0 · $_temp1';
  }

  @override
  String docsEyebrowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count documents',
      one: '1 document',
    );
    return '$_temp0';
  }

  @override
  String get docsStateEmpty => 'The drawer is empty — add your first document';

  @override
  String docsStateNearest(String name, String status) {
    return 'Nearest: $name — $status';
  }

  @override
  String get docsPrivacy => 'Zad keeps only the kind of document and its expiry date — no number, no photo — and reminds you before it expires.';

  @override
  String get docsDueOne => 'One document needs renewing soon';

  @override
  String docsDueMany(int count) {
    return '$count documents need renewing soon';
  }

  @override
  String get docsEmptyTitle => 'No documents yet';

  @override
  String get docsEmptyMessage => 'Add your passport, ID or licence with its expiry date and Zad reminds you in good time to renew. Or tell Zad in chat: \"my passport expires 15 March 2027\".';

  @override
  String get docsAdd => 'Add a document';

  @override
  String get docsDelete => 'Delete';

  @override
  String docsExpires(String date) {
    return 'Expires $date';
  }

  @override
  String get docsSaveFailedEdit => 'Not saved — a document with the same kind and name may exist, or you are offline.';

  @override
  String get docsSaveFailedAdd => 'Not saved — check your connection.';

  @override
  String get docsDeleteFailed => 'Not removed — check your connection.';

  @override
  String maintEyebrowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count appliances',
      one: '1 appliance',
    );
    return '$_temp0';
  }

  @override
  String get maintStateNone => 'Nothing registered yet';

  @override
  String get maintStateNoSchedule => 'Set a service interval and Zad reminds you';

  @override
  String maintStateNext(String name, String status) {
    return 'Next: $name — $status';
  }

  @override
  String maintStateOverdue(String name, int days) {
    return '$name is $days days late';
  }

  @override
  String maintServiceOverdue(int days) {
    return '$days days late';
  }

  @override
  String maintServiceIn(int days) {
    return 'Service in $days days';
  }

  @override
  String get maintServiceSoon => 'Service soon';

  @override
  String get maintWarrantyEnded => 'Warranty ended';

  @override
  String maintWarrantyIn(int days) {
    return 'Warranty ends in $days days';
  }

  @override
  String get maintStatDevices => 'Appliances';

  @override
  String get maintStatSoon => 'Service soon';

  @override
  String get maintStatWarranty => 'Warranty ending';

  @override
  String maintOverdueBanner(int count) {
    return '$count appliances are past their service date';
  }

  @override
  String get maintEmptyTitle => 'No appliances yet';

  @override
  String get maintEmptyMessage => 'Add the AC, the water heater or the car and Zad reminds you of its service and warranty.';

  @override
  String get maintAdd => 'Add an appliance';

  @override
  String get maintServicedToday => 'Serviced today';

  @override
  String get maintDelete => 'Delete';

  @override
  String get maintTechnicians => 'Technicians I trust';

  @override
  String get maintTechniciansHint => 'Call or WhatsApp a technician you have tried';

  @override
  String get maintAddFailed => 'The appliance was not saved — check your connection.';

  @override
  String get notifMarkAllRead => 'Mark all read';

  @override
  String get notifAllRead => 'All read';

  @override
  String achWorldState(int done, int total) {
    return '$done of $total achievements';
  }

  @override
  String achLevel(int level) {
    return 'Level $level';
  }

  @override
  String achLevelPoints(int points, int next) {
    return '$points of $next points';
  }

  @override
  String get achOnTrack => 'You are on the right track!';

  @override
  String get achContributions => 'Contributions';

  @override
  String get achStreak => 'Streak';

  @override
  String get achShelf => 'Achievements';

  @override
  String get achNext => 'Next achievement';

  @override
  String get achLocked => 'Locked';

  @override
  String get achLoadFailed => 'Could not load the achievements';

  @override
  String get achLoadFailedHint => 'Check your connection and try again';

  @override
  String get achRetry => 'Try again';

  @override
  String get pricesEyebrow => 'Price board';

  @override
  String get pricesWorldNeutral => 'Market prices, reported by people';

  @override
  String get pricesWorldFlat => 'Prices are steady today';

  @override
  String pricesWorldUp(String name) {
    return '$name is rising';
  }

  @override
  String pricesWorldDown(String name) {
    return '$name is falling';
  }

  @override
  String pricesWorldUpDown(String up, String down) {
    return '$up rising, $down falling';
  }

  @override
  String get pricesMine => 'Your reports';

  @override
  String get pricesReportNew => 'Report a price';

  @override
  String get pricesCheapestTitle => 'Cheapest near you';

  @override
  String get pricesCheapestNote => 'From Zad community reports in the last 14 days — not official prices';

  @override
  String get pricesCityLabel => 'City or area (optional)';

  @override
  String get pricesSearch => 'Search';

  @override
  String get pricesFetchFailed => 'Couldn\'t get prices right now';

  @override
  String get pricesFetchFailedHint => 'Check your connection and try again';

  @override
  String get pricesRetry => 'Try again';

  @override
  String get pricesNoReportsTitle => 'No reports here yet';

  @override
  String get pricesNoReportsHint => 'Be the first to report a price — your neighbours will thank you';

  @override
  String get pricesFirstReport => 'Report the first price';

  @override
  String pricesRowMeta(String where, int count) {
    return '$where · $count reports';
  }

  @override
  String get pricesTrendsTitle => 'Your market\'s trends';

  @override
  String pricesTrendsNote(int days) {
    return 'What many homes in your country bought or listed in the last $days days — no names, no stores';
  }

  @override
  String get pricesTrendsNoMarket => 'Pick your country first';

  @override
  String get pricesTrendsNoMarketHint => 'Trends are worked out per country.';

  @override
  String get pricesTrendsEmpty => 'No trend in your market yet';

  @override
  String pricesTrendsEmptyHint(int homes) {
    return 'An item shows here once at least $homes different homes buy or list it — so nobody can be recognised from their purchases. Every receipt you scan brings that day closer.';
  }

  @override
  String get pricesTrendUp => 'Rising';

  @override
  String get pricesTrendDown => 'Falling';

  @override
  String get pricesTrendFlat => 'Steady';

  @override
  String get pricesTrendFresh => 'New';

  @override
  String pricesHomes(int n) {
    return '$n homes';
  }

  @override
  String get pricesTopTitle => 'Top contributors';

  @override
  String get pricesTopNone => 'No contributions yet';

  @override
  String get pricesTopNoneHint => 'Report the first price you saw in the market — your report shows here and helps neighbours find the cheapest place.';

  @override
  String pricesContributor(int rank) {
    return 'Contributor $rank';
  }

  @override
  String pricesContribCount(int n) {
    return '$n reports';
  }

  @override
  String get profileGroupMe => 'Me and Zad';

  @override
  String get profileGroupAccount => 'Account and family';

  @override
  String get profileGroupMoney => 'Money';

  @override
  String get profileGroupPlan => 'Companion and plan';

  @override
  String get profilePlanFree => 'Free';

  @override
  String get profilePlanBasic => 'Basic';

  @override
  String get profilePlanPlus => 'Plus';

  @override
  String get profilePlanUltra => 'Family';

  @override
  String get profileSettingsTitle => 'Settings';

  @override
  String get profileSettingsSubtitle => 'Limit, sounds, ads and privacy';

  @override
  String get settingsWorldTitle => 'Settings';

  @override
  String get settingsGroupMoney => 'Money';

  @override
  String get settingsGroupCompanion => 'Companion, sounds and prayer';

  @override
  String get settingsGroupSounds => 'What Zad reads and knows';

  @override
  String get settingsGroupPrivacy => 'Privacy and ads';

  @override
  String get settingsGroupAccount => 'Look and language';

  @override
  String settingsVersion(String version) {
    return 'Version $version';
  }

  @override
  String get settingsSupportOpen => 'Diagnostics are open: automation diagnostics in your account, and the bank test beside bank reading';

  @override
  String get settingsAdsTitle => 'Ads';

  @override
  String get settingsAdsBody => 'Personalised for you? Change your choice any time';

  @override
  String get settingsAdsUnavailable => 'No privacy choices are available right now';

  @override
  String get crowdSharingTitle => 'Share your prices with the crowd';

  @override
  String get crowdSharingBody => 'The prices you report and items on your shopping list feed the cheapest prices and the trends. Medicine and health items never do. If you turn it off, your data drops out of the shared numbers from the next refresh. Nothing is deleted.';

  @override
  String get crowdSharingSaveFailed => 'Couldn\'t save that just now. Try again when you\'re online.';

  @override
  String get settingsTermsTitle => 'Terms and conditions';

  @override
  String get settingsTermsBody => 'Usage and privacy policy';

  @override
  String get worldLabelHome => 'Today';

  @override
  String homeGreetDawn(String name) {
    return 'Good morning, $name';
  }

  @override
  String homeGreetMorning(String name) {
    return 'Hello, $name';
  }

  @override
  String homeGreetNoon(String name) {
    return 'Good day, $name';
  }

  @override
  String homeGreetEvening(String name) {
    return 'Good evening, $name';
  }

  @override
  String homeGreetNight(String name) {
    return 'A quiet night, $name';
  }

  @override
  String get homeNowTitle => 'Most important now';

  @override
  String get homeFigureMoney => 'You have';

  @override
  String get homeFigureDoses => 'Doses left';

  @override
  String get homeTodayTitle => 'Today in your home';

  @override
  String get homeTodayEmpty => 'No shortages, doses or renewals coming up';

  @override
  String get homeTodayEmptyHint => 'A calm day. Anything that needs you will show here.';

  @override
  String get homeTodayShortTitle => 'Running short';

  @override
  String homeTodayShortSub(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items · first $name',
      one: '1 item · first $name',
    );
    return '$_temp0';
  }

  @override
  String get homeGreetDawnAnon => 'Good morning';

  @override
  String get homeGreetMorningAnon => 'Hello';

  @override
  String get homeGreetNoonAnon => 'Good day';

  @override
  String get homeGreetEveningAnon => 'Good evening';

  @override
  String get homeGreetNightAnon => 'A quiet night';

  @override
  String get tasbihaHomeStart => 'Plant your garden with a first tasbih';

  @override
  String tasbihaHomeMature(int score) {
    return 'Fully grown · $score tasbihs';
  }

  @override
  String get amazonShopEmoji => 'Shop on Amazon';

  @override
  String get homeCareTitle => 'Your subscriptions and medicines';

  @override
  String compEyebrow(int level) {
    return 'Level $level';
  }

  @override
  String compStateAsleep(String name) {
    return '$name is asleep — pat to wake';
  }

  @override
  String compStateMissions(int n) {
    return '$n of today\'s tasks left';
  }

  @override
  String compStateAllDone(String name) {
    return '$name is happy — all of today\'s tasks done';
  }

  @override
  String get compAsleepLine => 'Zzz… pat me to wake up.';

  @override
  String compPet(String name) {
    return 'Pat $name';
  }

  @override
  String get compUnreachableTitle => 'Your companion cannot be reached';

  @override
  String get compUnreachableMsg => 'Make sure you are signed in and online, then come back.';

  @override
  String get compRetry => 'Try again';

  @override
  String compLevel(int level) {
    return 'Level $level';
  }

  @override
  String compXpOf(int xp, int need) {
    return '$xp / $need';
  }

  @override
  String get compStatStreak => 'days in a row';

  @override
  String get compStatSeeds => 'seeds';

  @override
  String get compStatToday => 'points today';

  @override
  String get compMissionsTitle => 'Today\'s tasks';

  @override
  String get compMissionLog => 'Log an expense or income';

  @override
  String get compMissionHome => 'Update the pantry or shopping list';

  @override
  String get compMissionScan => 'Scan a receipt';

  @override
  String compXpGain(int n) {
    return '+$n';
  }

  @override
  String compMissionsAllDone(int n) {
    return 'All three done! You earned $n seeds today.';
  }

  @override
  String compMissionsReward(int n) {
    return 'Finish all three and get $n seeds.';
  }

  @override
  String get compWeekTitle => 'This week\'s challenge';

  @override
  String compWeekDone(int days) {
    return 'Done! You logged on $days days this week';
  }

  @override
  String compWeekLeft(int goal, int left) {
    return 'Log an expense on $goal of 7 days — $left to go.';
  }

  @override
  String compJourney(String name) {
    return '$name\'s journey';
  }

  @override
  String compMaxStage(String name) {
    return '$name reached the top stage: the house sage.';
  }

  @override
  String compSoon(String next) {
    return 'Soon it will grow into $next!';
  }

  @override
  String compNeeds(String next, String what) {
    return 'To become $next: $what.';
  }

  @override
  String compNeedLevel(int n) {
    return 'level $n';
  }

  @override
  String compNeedAge(int n, int left) {
    return '$n days old ($left to go)';
  }

  @override
  String get compNeedJoin => '  and ';

  @override
  String get compWardrobe => 'Wardrobe';

  @override
  String get compTabPersona => 'Characters';

  @override
  String get compTabOutfit => 'Outfits';

  @override
  String get compTabBackground => 'Backgrounds';

  @override
  String compTakeOff(String outfit) {
    return 'Take off $outfit';
  }

  @override
  String get compWorn => 'Wearing';

  @override
  String get compWear => 'Wear';

  @override
  String get compLocked => 'Locked';

  @override
  String compOrUsd(String price) {
    return 'or $price';
  }

  @override
  String compBuyTitle(String name) {
    return 'Get $name?';
  }

  @override
  String compBuyBody(int price) {
    return '$price seeds will be spent, and it stays yours for good.';
  }

  @override
  String get compBuyNo => 'Not now';

  @override
  String get compBuyYes => 'Get it';

  @override
  String compBought(String name) {
    return 'Congratulations! $name is yours';
  }

  @override
  String compMissing(String n) {
    return 'You are $n seeds short — finish today\'s tasks to get there.';
  }

  @override
  String get compCodeTitle => 'Your friend\'s code';

  @override
  String get compCancel => 'Cancel';

  @override
  String get compConfirm => 'Confirm';

  @override
  String get compEnterCode => 'Have a friend\'s code? Enter it here';

  @override
  String get compCodeOk => 'Done! Log your first expense and you and your friend both get seeds';

  @override
  String get compReasonNotOwned => 'You do not own it yet — unlock it first.';

  @override
  String get compReasonOwned => 'You already own it.';

  @override
  String get compReasonSeason => 'It only shows up in its season.';

  @override
  String get compReasonNotForSeeds => 'It is not sold for seeds.';

  @override
  String get compReasonWrongCode => 'That code is not right — check it again.';

  @override
  String get compReasonClaimed => 'You already entered a friend\'s code.';

  @override
  String get compReasonTooLate => 'A friend\'s code can only be entered in the first 14 days.';

  @override
  String get compReasonTooMany => 'Too many tries — try again in an hour.';

  @override
  String get compReasonOffline => 'No connection right now — try again.';

  @override
  String get compPlayUnavailable => 'Google Play is not available on this phone.';

  @override
  String get compPlayNotOnPlay => 'Not on Google Play yet — try seeds.';

  @override
  String get compPlayFailed => 'The purchase did not go through — try again.';

  @override
  String get compSeedShopTitle => 'In a hurry? Top up seeds';

  @override
  String get compSeedShopBody => 'Seeds are free from your habits; this is for those who do not want to wait.';

  @override
  String compAllCharacters(String price) {
    return 'All characters at once · $price';
  }

  @override
  String get compInviteTitle => 'Invite your friends';

  @override
  String get compInviteBody => 'Each friend who logs a first expense = 200 seeds for you and 100 for them. One friend unlocks Felfool, three unlock the graduation cap and the crew background.';

  @override
  String get compInviteCopy => 'Copy the code';

  @override
  String get compInviteCopied => 'Code copied';

  @override
  String get compInviteSend => 'Send it';

  @override
  String get compInviteSubject => 'Try Zad';

  @override
  String compInviteCount(int n) {
    return 'Signed up: $n';
  }

  @override
  String compInvitePending(int n) {
    return 'Waiting for a first expense: $n';
  }

  @override
  String get compHowTitle => 'How does the companion grow?';

  @override
  String get compHowXp => 'Points come from your habits only: expense +10, receipt +20, pantry or list +5, a streak day +25, a new family member +200.';

  @override
  String get compHowSeeds => 'Seeds: each new level +30, the three daily tasks +15, 7 days in a row +60, and 30 days +200.';

  @override
  String get compHowAi => 'Seeds are for the wardrobe only — they do not turn into AI attempts.';

  @override
  String get compHowSleep => 'If you are away two days it sleeps. Come back and it wakes up happy with a gift.';

  @override
  String get compHowKind => 'It never gets upset with you and never drops a level.';

  @override
  String get gamesWorldEmpty => 'You have not played yet';

  @override
  String get gamesWorldEmptyHint => 'Start with any game — your first round begins your streak and earns seeds.';

  @override
  String offersEyebrowMine(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count from your notifications',
      one: '1 from your notifications',
    );
    return '$_temp0';
  }

  @override
  String offersStateCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count live offers',
      one: '1 live offer',
    );
    return '$_temp0';
  }

  @override
  String get offersStateEmpty => 'No live offers right now';

  @override
  String get offersMineTitle => 'From your notifications';

  @override
  String get offersPartnerTitle => 'Coupons for your country';

  @override
  String get offersCopy => 'Copy';

  @override
  String offersCopied(String code) {
    return 'Code $code copied';
  }

  @override
  String get offersNoCode => 'No code needed';

  @override
  String get offersExpiresToday => 'Ends today';

  @override
  String offersExpiresInDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ends in $count days',
      one: 'Ends tomorrow',
    );
    return '$_temp0';
  }

  @override
  String offersPercentOff(String percent) {
    return '$percent% off';
  }

  @override
  String offersAmountOff(String amount, String currency) {
    return '$amount $currency off';
  }

  @override
  String get offersFallbackTitle => 'Special offer';

  @override
  String get offersEmptyTitle => 'No live offers';

  @override
  String get offersEmptyMessage => 'When a coupon for your country shows up, or a shopping app sends you a discount notification, it lands here. Pull down to refresh.';

  @override
  String get offersOpenFailed => 'Could not open the offer';

  @override
  String get worldLabelFamily => 'Family';

  @override
  String get familyWorldNone => 'No family yet';

  @override
  String familyWorldChores(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks ahead',
      one: '1 task ahead',
    );
    return '$_temp0';
  }

  @override
  String familyWorldRequests(num count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count money requests waiting on you',
      one: '1 money request waiting on you',
    );
    return '$_temp0';
  }

  @override
  String get familyLoadingTitle => 'Looking for your family';

  @override
  String get familyLoadingMessage => 'The first time needs internet. Pull down if it takes long.';

  @override
  String get familyRetry => 'Try again';

  @override
  String get familyWelcomeTitle => 'Welcome to your Zad family';

  @override
  String get familyWelcomeBody => 'Create a new family and be its admin, or join an existing one with an invite code.';

  @override
  String get familyCreateButton => 'Create a new family';

  @override
  String get familyJoinButton => 'Join the family';

  @override
  String get familyAliasCardTitle => 'Your name in the family';

  @override
  String get familyAliasLabel => 'Your name in the family (optional)';

  @override
  String get familyAliasHint => 'For example: Ahmed';

  @override
  String get familyJoinCardTitle => 'Have an invite code?';

  @override
  String get familyCodeLabel => 'Invite code';

  @override
  String get familyCodeHint => 'For example: ZAD-1234';

  @override
  String get familyJoinPasteLink => 'Have an invite link? Open the join window';

  @override
  String get familyJoinSentNotice => 'Your request was sent. Waiting for the admin\'s approval';

  @override
  String get familyJoinReqTitle => 'Join requests';

  @override
  String get familyJoinReqApproveAdult => 'Accept as adult';

  @override
  String get familyJoinReqApproveChild => 'Accept as child';

  @override
  String get familyJoinReqReject => 'Decline';

  @override
  String get familyChatCardTitle => 'Family chat';

  @override
  String get familyChatCardEmpty => 'Start the family\'s first message';

  @override
  String get familyChatCardYou => 'You';

  @override
  String get familyChatCardMedia => 'Attachment';

  @override
  String familyChatCardTyping(String name) {
    return '$name is typing…';
  }

  @override
  String familyChatOnlineCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count online now',
      one: '1 online now',
    );
    return '$_temp0';
  }

  @override
  String get familyAddTitle => 'Add someone to the family';

  @override
  String get familyAddLabel => 'Add';

  @override
  String get familySectionsTitle => 'Family sections';

  @override
  String get familyTabTasks => 'Tasks';

  @override
  String get familyTabMembers => 'Members';

  @override
  String get familyTabGroceries => 'Groceries';

  @override
  String get familyTabKids => 'Kids';

  @override
  String get familyTabGoals => 'Goals';

  @override
  String get familyToolSavings => 'Savings funds';

  @override
  String get familyToolAchievements => 'Achievements and ranks';

  @override
  String get familyToolTasbiha => 'Tasbiha';

  @override
  String get familyFollowStarted => 'Following started.';

  @override
  String get choreSaved => 'Saved.';

  @override
  String get chorePrefNotSaved => 'Not saved. Only an admin can change someone else\'s preferences.';

  @override
  String get chorePlanFailed => 'Couldn\'t distribute the chores right now.';

  @override
  String get choreServerUnreachable => 'Couldn\'t reach the server. Try again.';

  @override
  String get choreAdminsOnly => 'Only an admin can distribute chores.';

  @override
  String get choreNotOpen => 'A chore was done or removed since. Distribute again.';

  @override
  String get chorePlanNotApplied => 'The distribution wasn\'t applied.';

  @override
  String choreAssignedCount(int count) {
    return '$count chores assigned.';
  }

  @override
  String get choreMinutesLabel => 'Duration in minutes (optional)';

  @override
  String get choreMinutesHint => 'e.g. 20';

  @override
  String get chorePrefsButton => 'Time & preferences';

  @override
  String get choreDistributeButton => 'Distribute chores';

  @override
  String get chorePlanTitle => 'Chore distribution';

  @override
  String get chorePlanSubtitle => 'By each chore\'s duration and each member\'s time and taste.';

  @override
  String get chorePlanEmptyTitle => 'No open chores to distribute';

  @override
  String get chorePlanEmptyMessage => 'Add chores first, or give members more time.';

  @override
  String choreMinutesValue(int minutes) {
    return '$minutes min';
  }

  @override
  String choreNoTimeFor(String titles) {
    return 'Nobody has time for: $titles';
  }

  @override
  String choreLoadLine(String name, int minutes, int week) {
    return '$name: $minutes of $week minutes a week';
  }

  @override
  String get choreApplyPlan => 'Apply';

  @override
  String get chorePrefsTitle => 'Time & preferences';

  @override
  String get chorePrefsMember => 'Member';

  @override
  String get chorePrefsMinutes => 'Minutes a week for chores';

  @override
  String get chorePrefsMinutesHelper => '0 to 2000';

  @override
  String get chorePrefsLikes => 'Chores they like (comma separated)';

  @override
  String get chorePrefsLikesHint => 'Sweeping, cooking';

  @override
  String get chorePrefsDislikes => 'Chores they dislike (comma separated)';

  @override
  String get chorePrefsDislikesHint => 'Dishes';

  @override
  String get choreCancel => 'Cancel';

  @override
  String get choreSave => 'Save';

  @override
  String get guardEventsTitle => 'What Zad refused to write';

  @override
  String get guardEventsEmptyTitle => 'Zad hasn\'t refused anything yet';

  @override
  String get guardEventsEmptyBody => 'When Zad refuses to write something (a wrong amount, an item that doesn\'t exist…) the reason will show here.';

  @override
  String get guardEventsLast7Days => 'Last 7 days';

  @override
  String get guardEventsNone7Days => 'No refusals in the last 7 days';

  @override
  String get guardEventsRecent => 'Latest refusals';

  @override
  String get guardEventsErrorTitle => 'Couldn\'t load the refusals';

  @override
  String get guardEventsErrorBody => 'Pull down to try again.';

  @override
  String get settingsGuardEventsSubtitle => 'And why';

  @override
  String get settingsBrainHealthSubtitle => 'Whether Zad is working as it should, and what is stuck';

  @override
  String get guardReason_item_not_found => 'This record isn’t in your account';

  @override
  String get guardReason_member_not_found => 'That person isn’t in your household';

  @override
  String get guardReason_name_invalid => 'The item name must be 2 to 120 characters';

  @override
  String get guardReason_qty_not_positive => 'The quantity must be more than zero';

  @override
  String get guardReason_qty_too_large => 'The quantity is unreasonably large — check with the customer';

  @override
  String get guardReason_qty_negative => 'The quantity can’t be negative';

  @override
  String get guardReason_category_unknown => 'The category isn’t one of the known categories';

  @override
  String get guardReason_expiry_bad_format => 'The expiry date must be YYYY-MM-DD';

  @override
  String get guardReason_expiry_before_purchase => 'The expiry date is before today — check with the customer';

  @override
  String get guardReason_amount_invalid => 'The amount used must be more than zero';

  @override
  String get guardReason_amount_too_large => 'The amount used is unreasonably large';

  @override
  String get guardReason_restock_mode_unknown => 'The type must be staple or occasional';

  @override
  String get guardReason_already_purchased => 'This line was already crossed off the list';

  @override
  String get guardReason_member_not_granted => 'This person isn’t in the family, or hasn’t agreed to let you follow their medicines';

  @override
  String get guardReason_patch_empty => 'There’s nothing to change';

  @override
  String get guardReason_patch_field_unknown => 'This field can’t be changed from here';

  @override
  String get guardReason_dose_times_invalid => 'Dose times must be HH:MM, separated by commas';

  @override
  String get guardReason_dose_count_invalid => 'The number of doses a day must be 1 to 24';

  @override
  String get guardReason_qty_invalid => 'The quantity must be a whole number from 0 to 10,000';

  @override
  String get guardReason_dosage_too_long => 'The dosage text is too long';

  @override
  String get guardReason_dose_already_logged => 'This dose was already logged — the quantity wasn’t deducted again';

  @override
  String get guardReason_amount_not_positive => 'The amount must be a positive number';

  @override
  String get guardReason_amount_over_cap => 'This amount is unreasonably large — please double-check it';

  @override
  String get guardReason_title_invalid => 'Write a short description for the transaction (up to 80 characters)';

  @override
  String get guardReason_title_guessed => 'This description is a guess — ask the customer what the money was spent on before you record it';

  @override
  String get guardReason_txn_kind_unknown => 'The type must be expense or income';

  @override
  String get guardReason_wallet_unknown => 'The wallet must be cash, card or bank';

  @override
  String get guardReason_transfer_to_missing => 'The transfer must say where it’s going';

  @override
  String get guardReason_transfer_change_unsupported => 'A transfer can’t be edited — record it as a new transaction';

  @override
  String get guardReason_text_too_long => 'The category or shop name is too long';

  @override
  String get guardReason_for_person_invalid => '“For whom” must be 1 to 40 characters';

  @override
  String get guardReason_date_invalid => 'The transaction date isn’t valid, is in the future, or is more than a year old';

  @override
  String get guardReason_category_invalid => 'The category name must be 2 to 40 characters';

  @override
  String get guardReason_no_category_budget => 'This category has no budget limit to begin with';

  @override
  String get guardReason_subscription_title_invalid => 'The subscription name must be 2 to 120 characters';

  @override
  String get guardReason_renewal_date_invalid => 'The renewal date must be a real date in YYYY-MM-DD format';

  @override
  String get guardReason_billing_cycle_invalid => 'The billing cycle must be MONTHLY or YEARLY';

  @override
  String get guardReason_due_day_invalid => 'The due day must be 1 to 31';

  @override
  String get guardReason_is_active_invalid => 'Active must be true or false';

  @override
  String get guardReason_debt_name_invalid => 'The debt name must be 2 to 120 characters';

  @override
  String get guardReason_minimum_invalid => 'The monthly minimum must be a non-negative number';

  @override
  String get guardReason_interest_invalid => 'The interest rate must be 0 to 1,000';

  @override
  String get guardReason_balance_negative => 'The remaining balance can’t be negative';

  @override
  String get guardReason_obligation_title_invalid => 'The obligation name must be 2 to 120 characters';

  @override
  String get guardReason_obligation_kind_invalid => 'The obligation type must be rent, instalment, tuition, utility or other';

  @override
  String get guardReason_recurrence_invalid => 'The recurrence must be monthly, quarterly, yearly or once';

  @override
  String get guardReason_installments_invalid => 'The number of instalments must be a whole number from 1 to 600';

  @override
  String get guardReason_already_inactive => 'This obligation was already cancelled';

  @override
  String get guardReason_device_name_invalid => 'The device name must be 2 to 120 characters';

  @override
  String get guardReason_device_category_invalid => 'The device category is too long (60 characters at most)';

  @override
  String get guardReason_day_invalid => 'The date must be a real day in YYYY-MM-DD format';

  @override
  String get guardReason_interval_invalid => 'The gap between maintenance visits must be a positive whole number of days';

  @override
  String get guardReason_cost_invalid => 'The cost must be a positive number within a reasonable range';

  @override
  String get guardReason_kind_invalid => 'The type isn’t one of the known types';

  @override
  String get guardReason_holder_invalid => 'The document holder’s name must have no extra spaces and be up to 40 characters';

  @override
  String get guardReason_label_invalid => 'The document name must have no extra spaces and be up to 40 characters';

  @override
  String get guardReason_label_required => 'A document marked “other” needs a name';

  @override
  String get guardReason_date_out_of_range => 'The expiry date isn’t reasonable (between 2000 and 2100)';

  @override
  String get guardReason_appt_title_invalid => 'The appointment name must be 2 to 160 characters';

  @override
  String get guardReason_starts_at_invalid => 'The appointment time isn’t clear';

  @override
  String get guardReason_appt_recurrence_invalid => 'The recurrence must be once, hourly, daily, weekly or monthly';

  @override
  String get guardReason_source_invalid => 'The appointment’s source isn’t known';

  @override
  String get guardReason_remind_invalid => 'The reminder before it must be a whole number of minutes from 0 to 10,080';

  @override
  String get guardReason_place_too_long => 'The place name is too long (120 characters at most)';

  @override
  String get guardReason_status_invalid => 'The status must be upcoming, done or cancelled';

  @override
  String get guardReason_user_not_found => 'The customer’s account wasn’t found';

  @override
  String get guardReason_cycle_day_invalid => 'The cycle start day must be a whole number from 1 to 31';

  @override
  String get guardReason_currency_invalid => 'The currency must be a 3-letter uppercase ISO code (such as EGP)';

  @override
  String get guardReason_country_invalid => 'The country must be a 2-letter uppercase ISO code (such as EG)';

  @override
  String get guardReason_balance_invalid => 'The balance must be a non-negative number';

  @override
  String get guardReason_sleep_time_invalid => 'Times must be in HH:MM format (24-hour)';

  @override
  String get guardReason_sleep_bed_out_of_range => 'Bedtime must be between 20:00 and 03:00 — night shift? Ask, and don’t save it';

  @override
  String get guardReason_sleep_wake_out_of_range => 'Wake-up must be between 04:00 and 12:00';

  @override
  String get guardReason_setting_unknown => 'The setting must be pet_calls or food_pattern';

  @override
  String get guardReason_goal_title_invalid => 'The goal title must be 4 to 200 characters';

  @override
  String get guardReason_metric_too_long => 'The measure description is too long';

  @override
  String get guardReason_target_invalid => 'The target amount must be a reasonable positive number';

  @override
  String get guardReason_deadline_invalid => 'The goal date isn’t clear';

  @override
  String get guardReason_unit_invalid => 'The unit must be money or count';

  @override
  String get guardReason_goal_not_found => 'The customer has no goal with that name';

  @override
  String get guardReason_goal_amount_invalid => 'The amount must be a non-zero number within reason';

  @override
  String get guardReason_goal_not_amount => 'This goal is counted by tasks, not money — its progress is worked out on its own.';

  @override
  String get guardReason_challenge_already_active => 'They already have a challenge running — encourage them to finish it, or ask if they want to stop it first (stop_savings_challenge).';

  @override
  String get guardReason_no_active_challenge => 'There’s no challenge running to begin with';

  @override
  String get guardReason_challenge_cap_invalid => 'The daily cap must be a reasonable positive number';

  @override
  String get guardReason_challenge_length_invalid => 'The challenge length must be 7 to 90 days';

  @override
  String get guardReason_challenge_date_invalid => 'The challenge start date isn’t clear';

  @override
  String get guardReason_dose_slot_invalid => 'The dose time isn’t a clear date';

  @override
  String get guardReason_snooze_minutes_invalid => 'The snooze must be 5 to 240 minutes';

  @override
  String get guardReason_fallback => 'The write was refused';

  @override
  String get pantryWhoseField => 'Whose is it?';

  @override
  String get pantryWhoseMe => 'Me';

  @override
  String pantryRateEstimate(String days) {
    return 'We estimate it lasts about $days days';
  }

  @override
  String get pantryRateFaster => 'Runs out faster';

  @override
  String get pantryRateSlower => 'Runs out slower';

  @override
  String get pantryRateSaved => 'Your correction is saved';

  @override
  String get permSheetTitle => 'Let Zad work for your home from day one';

  @override
  String get permSheetBody => 'So Zad can alert you and follow your home without opening the app, it needs these permissions. Each is optional and you can change it in phone settings any time.';

  @override
  String get permNotificationsTitle => 'Notifications';

  @override
  String get permNotificationsWhy => 'Alerts for doses, appointments, bills and the morning brief.';

  @override
  String get permBankTitle => 'Reading bank notifications';

  @override
  String get permBankWhy => 'Zad reads bank and payment notifications to record purchases for you. Before you turn it on you will see exactly what is read and who receives it.';

  @override
  String get permBatteryTitle => 'Background work';

  @override
  String get permBatteryWhy => 'So notification reading and reminders are not stopped when the phone saves battery.';

  @override
  String get permLocationAlwaysTitle => 'Location all the time';

  @override
  String get permLocationAlwaysWhy => 'So street alerts and the kids\' zones work while the app is closed.';

  @override
  String get permEnable => 'Enable';

  @override
  String get permLater => 'Not now';

  @override
  String get permDone => 'Done';

  @override
  String get permPrivacy => 'Your data is handled as the published privacy policy says; Zad promises nothing beyond it.';

  @override
  String get permCardBody => 'Turn them on in one tap so Zad\'s alerts reach you.';

  @override
  String permCardTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count permissions missing',
      one: 'One permission missing',
    );
    return '$_temp0';
  }

  @override
  String tripTitle(String country) {
    return 'Your trip to $country';
  }

  @override
  String tripSpent(String amount, String currency) {
    return 'You\'ve spent about $amount $currency since the trip began';
  }

  @override
  String tripLeft(String amount, String currency) {
    return '$amount $currency left of the trip budget';
  }

  @override
  String tripOver(String amount, String currency) {
    return 'Over the trip budget by $amount $currency';
  }

  @override
  String get tripSetBudget => 'Set a trip budget';

  @override
  String tripBudgetHint(String currency) {
    return 'Budget in $currency';
  }

  @override
  String get tripBudgetSave => 'Save';

  @override
  String get notifReadsSwitchesTitle => 'Notification reading';

  @override
  String get notifReadsPrivacy => 'Each one stays off until you turn it on yourself. You can turn it off any time.';

  @override
  String get notifReadsAppointment => 'Doctor bookings';

  @override
  String get notifReadsTrip => 'Flights';

  @override
  String get notifReadsDocument => 'Absher and services';

  @override
  String get notifReadsExplain => 'We read the notification and pull out only the date and place; the text is deleted.';

  @override
  String get notifReadsSaveFailed => 'Could not save the change, try again';

  @override
  String get notifReadsTodayTitle => 'What Zad read today';

  @override
  String get notifReadsEmptyTitle => 'Nothing read yet today';

  @override
  String get notifReadsEmptyBody => 'When a notification of a kind you turned on arrives, the date and place we pulled out of it will show here.';

  @override
  String get notifReadsLoadFailed => 'Could not load, tap to try again';

  @override
  String get notifReadsDate => 'Date';

  @override
  String get notifReadsTime => 'Time';

  @override
  String get notifReadsPlace => 'Place';

  @override
  String get stuckNotificationRecord => 'Record it';

  @override
  String get wsLowStock => 'Running low';

  @override
  String get wsOutOfStock => 'Out';

  @override
  String wsExpiring7d(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items expire this week',
      one: '1 item expires this week',
    );
    return '$_temp0';
  }

  @override
  String wsRunsOut48h(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items run out within 48 hours',
      one: '1 item runs out within 48 hours',
    );
    return '$_temp0';
  }

  @override
  String wsDaysLeft(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days left',
      one: '1 day left',
      zero: 'Under a day left',
    );
    return '$_temp0';
  }

  @override
  String get wsMedicines => 'Active medicines';

  @override
  String wsMissed7d(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count doses missed in the last 7 days',
      one: '1 dose missed in the last 7 days',
    );
    return '$_temp0';
  }

  @override
  String wsNextAppointment(String title) {
    return 'Next: $title';
  }

  @override
  String wsNextDose(String name) {
    return 'Next dose: $name';
  }

  @override
  String get wsAvailable => 'You have';

  @override
  String wsPerDay(String amount) {
    return '$amount a day';
  }

  @override
  String wsDebtsRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open debts',
      one: '1 open debt',
    );
    return '$_temp0';
  }

  @override
  String wsSubsRow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count subscriptions',
      one: '1 subscription',
    );
    return '$_temp0';
  }

  @override
  String get wsMissedAction => 'See the dose in the pharmacy';

  @override
  String get wsFamilyMembers => 'Family members';

  @override
  String wsMemberMissed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count missed doses',
      one: '1 missed dose',
    );
    return '$_temp0';
  }

  @override
  String wsMemberTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open tasks',
      one: '1 open task',
      zero: 'No open tasks',
    );
    return '$_temp0';
  }

  @override
  String get wsOnlineNow => 'Online now';

  @override
  String get wsLastSeenNever => 'Not seen yet';

  @override
  String wsLastSeen(String when) {
    return 'Last seen $when';
  }

  @override
  String wsAgoMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count minutes ago',
      one: '1 minute ago',
    );
    return '$_temp0';
  }

  @override
  String wsAgoHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count hours ago',
      one: '1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String wsAgoDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get wsRoleAdmin => 'Admin';

  @override
  String get wsRoleChild => 'Child';

  @override
  String get wsRoleMember => 'Member';

  @override
  String get wsNumSpent30d => 'Spent, last 30 days';

  @override
  String get wsNumAppts7d => 'Appointments this week';

  @override
  String get wsNumGoals => 'Active goals';

  @override
  String get wsNumInventory => 'Pantry items';

  @override
  String get wsMemberDetails => 'From Zad';

  @override
  String get storeTitle => 'My store';

  @override
  String get storeSubtitle => 'Pick a category and browse it in your Amazon store';

  @override
  String get storeDisclosure => 'Affiliate links: Zad may earn a small commission at no extra cost to you';

  @override
  String get storeOpenError => 'Couldn\'t open the store right now, try again shortly';

  @override
  String get storeChipClothes => 'Clothes';

  @override
  String get storeChipHome => 'Home items';

  @override
  String get storeChipKitchen => 'Kitchen';

  @override
  String get storeChipElectronics => 'Electronics';

  @override
  String get storeChipBeauty => 'Beauty & care';

  @override
  String get storeChipKids => 'Kids';

  @override
  String get storeChipGrocery => 'Grocery';

  @override
  String storeChipLabel(String category) {
    return 'Shop $category in your store';
  }

  @override
  String get kidsPlayWithZado => 'Play with Zado';

  @override
  String get kidsChoreDone => 'Done';

  @override
  String get kidsSchoolToday => 'Today\'s school timetable';

  @override
  String get familyChatAttachTooBig => 'The file is over 10 MB';

  @override
  String get familyChatAttachFailed => 'The attachment was not sent. Check your connection and try again.';

  @override
  String get familyChatPhoto => 'Photo';

  @override
  String get familyChatFile => 'File';

  @override
  String familyChatTypingOne(String name) {
    return '$name is typing…';
  }

  @override
  String familyChatTypingMany(int count) {
    return '$count people are typing…';
  }

  @override
  String get familyChatTickSent => 'Sent';

  @override
  String get familyChatTickDelivered => 'Delivered';

  @override
  String get familyChatTickRead => 'Read';

  @override
  String get familyChatReceiptsTitle => 'Message details';

  @override
  String get familyChatReceiptRead => 'Read by';

  @override
  String get familyChatReceiptDelivered => 'Delivered to';

  @override
  String get familyChatReceiptNobody => 'Nobody has it yet';

  @override
  String get familyChatImageFailed => 'The picture did not load';

  @override
  String get familyChatOpenFile => 'Open file';

  @override
  String get schoolTimetableTitle => 'School timetable';

  @override
  String get schoolTimetableEmpty => 'No lessons yet';

  @override
  String get schoolTimetableAdd => 'Add a lesson';

  @override
  String get schoolSubjectLabel => 'Subject';

  @override
  String get schoolRoomLabel => 'Room (optional)';

  @override
  String get schoolSlotFailed => 'The lesson was not saved, try again';

  @override
  String get schoolDayLabel => 'Day';

  @override
  String get picksBarTitle => 'Picks from Zad';

  @override
  String get picksKitchenBadge => 'Kitchen';

  @override
  String get sheinBarTitle => 'Shop on SHEIN';

  @override
  String get sheinBarSub => 'Trending now and what your home needs';

  @override
  String get sheinBarTrending => 'Trending';

  @override
  String get sheinBarNeeded => 'You need it';

  @override
  String get sheinBarLiked => 'Your taste';

  @override
  String get sheinBarOpen => 'See on SHEIN';

  @override
  String get sheinBarSection => 'Section';

  @override
  String get sheinBarOpenStore => 'Open SHEIN';

  @override
  String get sheinBarOpenStoreLabel => 'Opens the SHEIN store';

  @override
  String get homeFamilyStripTitle => 'Family right now';

  @override
  String homeCriticalMeds(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count medicines are out, running out or expired',
      one: '1 medicine is out, running out or expired',
    );
    return '$_temp0';
  }

  @override
  String get fourthWallRepeatedPetTap1 => 'Enough tickling, I am a character in an app, not a tapping game.';

  @override
  String get fourthWallRepeatedPetTap2 => 'Keep tapping like that and the carrot will get upset.';

  @override
  String get fourthWallRepeatedPetTap3 => 'I can feel you from behind the screen.';

  @override
  String get fourthWallLongIdle1 => 'You have been quiet for a while, need anything?';

  @override
  String get fourthWallLongIdle2 => 'I am right here, on the screen in front of you.';

  @override
  String get fourthWallLongIdle3 => 'If you do not know where to start, tap the mic and say anything.';

  @override
  String get fourthWallPointAtAction1 => 'The button you are looking for is here.';

  @override
  String get fourthWallPointAtAction2 => 'This is the right place.';

  @override
  String get fourthWallPointAtAction3 => 'Tap here and I will go on with you.';

  @override
  String get fourthWallReturnAfterAbsence1 => 'I missed you, where were you?';

  @override
  String get fourthWallReturnAfterAbsence2 => 'Welcome back, home was waiting for you.';

  @override
  String get fourthWallReturnAfterAbsence3 => 'You came back, and I am still here.';

  @override
  String fourthWallAwayHours1(int hours) {
    return 'You were gone $hours hours, not that I missed you or anything.';
  }

  @override
  String fourthWallAwayHours2(int hours) {
    return 'You are back! $hours hours of me staring at the door.';
  }

  @override
  String fourthWallAwayHours3(int hours) {
    return '$hours hours? I was counting tiles.';
  }

  @override
  String get fourthWallAwayDay1 => 'A whole day without you, I thought you forgot me.';

  @override
  String get fourthWallAwayDay2 => 'A full day? I was sitting here counting tiles.';

  @override
  String get fourthWallAwayDay3 => 'A whole day without you, the house was very quiet.';

  @override
  String fourthWallSmallHours1(int hour) {
    return 'It is $hour at night! What are you doing up?';
  }

  @override
  String fourthWallSmallHours2(int hour) {
    return 'We are both awake at $hour, our secret.';
  }

  @override
  String fourthWallSmallHours3(int hour) {
    return 'It is $hour and everything is quiet, need anything?';
  }

  @override
  String get fourthWallDawn1 => 'Up early, or have you not slept yet?';

  @override
  String get fourthWallDawn2 => 'Dawn has only just come up and you are here? Well done.';

  @override
  String get fourthWallDawn3 => 'An early morning, I am ready if you are.';

  @override
  String get fourthWallPeek1 => 'Boo! I was hiding behind the edge of the screen.';

  @override
  String get fourthWallPeek2 => 'Looking for me? Right here.';

  @override
  String get fourthWallPeek3 => 'Back from behind the screen, and you are still here.';

  @override
  String get fourthWallPetMoved1 => 'Here? Fine, the view is better from here.';

  @override
  String get fourthWallPetMoved2 => 'Moving me? Warn me first.';

  @override
  String get fourthWallPetMoved3 => 'Okay, I will sit here and watch you.';

  @override
  String get fourthWallSpendLogged1 => 'I saw you log that, the numbers are straight.';

  @override
  String get fourthWallSpendLogged2 => 'Logged right in front of me, well done.';

  @override
  String get fourthWallSpendLogged3 => 'Every entry helps me know your home better.';

  @override
  String get fourthWallGameInvite1 => 'Fancy a quick game with me? Tap here.';

  @override
  String get fourthWallGameInvite2 => 'I am free and a game is waiting, tap here.';

  @override
  String get fourthWallGameInvite3 => 'I have a fun game, will you play? Tap here.';

  @override
  String fourthWallPaywall1(String name) {
    return 'I see you looking at the prices, take your time.';
  }

  @override
  String fourthWallPaywall2(String name) {
    return 'I will not push you, but $name would be very happy.';
  }

  @override
  String fourthWallPaywall3(String name) {
    return 'Do not worry, I am with you either way.';
  }

  @override
  String get gameNameQuest => 'Zado\'s Quest';

  @override
  String get gameBlurbQuest => 'Run and jump over gaps and spikes, stomp enemies, collect seeds';

  @override
  String questTitle(String name) {
    return '$name\'s Quest';
  }

  @override
  String questHint(String name) {
    return 'Tap to make $name jump. Hold to jump higher.';
  }

  @override
  String questOver(String name) {
    return '$name ran out of hearts';
  }

  @override
  String questLevel(int level) {
    return 'Level $level';
  }

  @override
  String questLivesSemantics(int count) {
    return 'Hearts $count';
  }

  @override
  String get questMoveLeft => 'Slower';

  @override
  String get questMoveRight => 'Faster';

  @override
  String get petPlayButton => 'Play with it';

  @override
  String petPlayedLine(int score) {
    return 'We played and I caught $score!';
  }

  @override
  String ballGameTitle(String name) {
    return 'Play with $name';
  }

  @override
  String get ballGameHint => 'Catch the ball before it gets away!';

  @override
  String ballGameClock(int n) {
    return '$n s';
  }

  @override
  String ballVerdict0(String name) {
    return '$name is waiting to play again';
  }

  @override
  String ballVerdict1(String name) {
    return 'Nice! $name is happy';
  }

  @override
  String ballVerdict2(String name) {
    return 'Bravo! $name is over the moon';
  }

  @override
  String ballVerdict3(String name) {
    return 'Legend! $name can\'t believe it';
  }

  @override
  String get savingsSceneWaiting => 'Gathering your funds, one moment…';

  @override
  String get savingsSceneEmpty => 'No fund yet. Open the first one and I will count with you.';

  @override
  String savingsSceneProgress(int done, int total) {
    return '$done of $total funds complete, keep going.';
  }

  @override
  String get savingsSceneAllDone => 'Every fund is complete. Well done, all of you!';

  @override
  String get aiSceneWaiting => 'Reading your transactions and writing the report, one moment…';

  @override
  String aiSceneEmpty(int count) {
    return '$count of 3 expenses logged. Keep going and I will analyse them with you.';
  }

  @override
  String get aiSceneResult => 'The report is ready. Here is what I found.';

  @override
  String get nearbySceneWaiting => 'Looking around you, one moment…';

  @override
  String get nearbySceneEmpty => 'Nothing near you right now. Set your location and I will look.';

  @override
  String nearbySceneResult(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Found $count shops near you.',
      one: 'Found 1 shop near you.',
    );
    return '$_temp0';
  }

  @override
  String get scanSceneWaiting => 'Reading your receipt, one moment…';

  @override
  String get scanSceneEmpty => 'I can\'t make the paper out. Photograph it again and I\'m with you.';

  @override
  String get scanSceneResult => 'Read it. Check the amount and category, I\'m right here.';

  @override
  String get supportSceneWaiting => 'Ask me anything about Zad. I\'m here to help.';

  @override
  String get supportSceneChatting => 'Keep going with me. If we get nowhere, talk to the support team.';

  @override
  String get supportSceneTicketSent => 'Your message reached the support team. They will reply by email.';

  @override
  String get marketScenePicking => 'Pick your country and I\'ll set the dialect and currency.';

  @override
  String get marketScenePicked => 'Done. Tap continue and I\'m with you.';

  @override
  String get bankSceneNotGranted => 'Let me read your bank notifications and I\'ll log your spending.';

  @override
  String get bankSceneSilent => 'On • waiting for the first notification.';

  @override
  String get bankSceneStalled => 'Bank message reading needs turning on again. Switch the access off and on.';

  @override
  String get bankSceneFlowing => 'Bank messages are coming in and I\'m logging them with you.';

  @override
  String get bankSceneGuideStep => 'One step at a time, I\'m with you. You only turn this on once.';

  @override
  String get budgetSuggestionSceneIdle => 'I worked out a budget closer to what you really spend. Want to apply it?';

  @override
  String get budgetSuggestionSceneApplied => 'Applied. Your budget is updated.';

  @override
  String get budgetSuggestionSceneDismissed => 'Okay, we left it as it is.';

  @override
  String get affiliateSuggestionSceneConsent => 'I can suggest alternatives for what you ran out of. Your call.';

  @override
  String get affiliateSuggestionSceneBrowsing => 'These are alternatives for what you finished. Pick what suits you.';

  @override
  String get chefSceneToss => 'Hup! Flipped it in the air';

  @override
  String get chefSceneTaste => 'Mmm... needs a pinch of salt';

  @override
  String get chefScenePot => 'The pot is bubbling... smells amazing';

  @override
  String get chefSceneZadoLabel => 'Zado the chef';

  @override
  String get chefScenePotLabel => 'The chef\'s pot';

  @override
  String get chefCookStart => 'Cook along with Zado';

  @override
  String get chefCookNext => 'Next';

  @override
  String get chefCookBack => 'Back';

  @override
  String get chefCookFinish => 'We\'re done cooking';

  @override
  String get chefCookExit => 'Leave cooking';

  @override
  String get chefCookIngredients => 'Get the ingredients ready';

  @override
  String get chefCookTimerStart => 'Start timer';

  @override
  String get chefCookTimerStop => 'Stop timer';

  @override
  String get chefCookTimerDone => 'Time is up';

  @override
  String chefCookTimerLeft(String time) {
    return '$time left';
  }

  @override
  String chefCookPotLabel(int n, int total) {
    return 'Pot: $n of $total ingredients in';
  }

  @override
  String get chefCookStarsLabel => 'Three stars for the cook';

  @override
  String chefCookStepOf(int n, int total) {
    return 'Step $n of $total';
  }

  @override
  String get chefPicksTitle => 'Chef\'s picks';

  @override
  String get chefPicksSub => 'From your pantry, your taste and today\'s trends';

  @override
  String chefPicksFamily(int n) {
    return 'Sized for a household of $n';
  }

  @override
  String chefPickExpiring(String items) {
    return '$items will spoil soon, use it up';
  }

  @override
  String chefPickPantry(String items) {
    return 'You have $items';
  }

  @override
  String get chefPickTrend => 'Trending today';

  @override
  String chefPickTrendItem(String item) {
    return 'Everyone is buying $item today';
  }

  @override
  String get chefPickLiked => 'You liked it before';

  @override
  String get chefPickDefault => 'The chef\'s pick today';

  @override
  String chefPickMissing(String items) {
    return 'Missing: $items';
  }

  @override
  String chefChipAdd(String name) {
    return 'Add $name to the shopping list';
  }

  @override
  String chefChipAdded(String name) {
    return '$name is on the list';
  }

  @override
  String get chefSecretLocked => 'Tap to open the chef\'s secret';

  @override
  String get chefSecretOpened => 'The chef\'s secret is open';

  @override
  String get chefStuckButton => 'Stuck on something?';

  @override
  String get chefStuckField => 'Ask about this step';

  @override
  String get chefStuckSend => 'Ask Zado';

  @override
  String get chefStuckCancel => 'Cancel';

  @override
  String get chefStuckClose => 'Close';

  @override
  String get chefStuckRetry => 'Try again';

  @override
  String get chefStuckFailed => 'Zado could not answer this time. Try again.';

  @override
  String get chefStuckBusy => 'Zado is still answering another question. Wait a moment.';

  @override
  String get chefStuckLocked => 'You reached today\'s question limit. We continue tomorrow.';

  @override
  String get chefStuckWait1 => 'Zado is stirring the pot and thinking…';

  @override
  String get chefStuckWait2 => 'Looking through the chef\'s notebook…';

  @override
  String get chefStuckWait3 => 'A moment, the answer is coming. Keep an eye on the pot.';

  @override
  String get chefStuckWait4 => 'Tasting and adjusting the salt…';

  @override
  String get chefStuckSaid => 'Zado says';

  @override
  String get tasbihaHomeNudge => 'No tasbih yet today, let us say one together';

  @override
  String get shopTitle => 'Buy what you\'re missing';

  @override
  String get shopSub => 'From Amazon and shops near you, in one tap';

  @override
  String get shopOrder => 'Order it';

  @override
  String get shopNearbyTitle => 'Near you';

  @override
  String get shopKindMarket => 'Market';

  @override
  String get shopKindPharmacy => 'Pharmacy';

  @override
  String get parentReportTitle => 'Weekly report';

  @override
  String get parentReportSubtitle => 'A summary for each child, not each purchase.';

  @override
  String get parentReportSceneWaiting => 'Fetching the weekly reports…';

  @override
  String get parentReportSceneEmpty => 'No report yet. One arrives every week.';

  @override
  String get parentReportSceneReady => 'The weekly reports are in.';

  @override
  String get parentReportChildFallback => 'Child';

  @override
  String parentReportSpent(String amount) {
    return 'Spent $amount';
  }

  @override
  String parentReportTxCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count purchases',
      one: '1 purchase',
    );
    return '$_temp0';
  }

  @override
  String parentReportTopCategory(String name) {
    return 'Top category: $name';
  }

  @override
  String parentReportDeltaUp(String pct) {
    return '$pct% more than last week';
  }

  @override
  String parentReportDeltaDown(String pct) {
    return '$pct% less than last week';
  }

  @override
  String get parentReportDeltaFlat => 'Same as last week';

  @override
  String get parentReportDeltaNone => 'No earlier week to compare with';

  @override
  String parentReportLimitExceeded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Went over the daily limit on $count days',
      one: 'Went over the daily limit on 1 day',
    );
    return '$_temp0';
  }

  @override
  String parentReportWeekOf(String date) {
    return 'Week of $date';
  }

  @override
  String get parentReportEarlier => 'Earlier weeks';

  @override
  String get txHeroExpense => 'Say what you spent and the balance follows';

  @override
  String get txHeroIncome => 'New income? Log it and the balance grows';

  @override
  String get txHeroEdit => 'Fix whatever needs fixing';

  @override
  String get groceryHeroLine => 'Pick what you bought to stock the pantry';

  @override
  String get proposalsTitle => 'Needs your confirmation';

  @override
  String get proposalsHeroLine => 'Nothing counts until you decide';

  @override
  String get proposalsLoading => 'Checking for requests';

  @override
  String get proposalsLoadingHint => 'One moment.';

  @override
  String get oblHeroLine => 'Add it once and Zad keeps its date in view';

  @override
  String get familyLoading => 'Loading your family\'s data…';

  @override
  String get morningDigestTitle => 'Morning digest';

  @override
  String get morningDigestToday => 'Today';

  @override
  String get morningDigestYesterday => 'Yesterday';

  @override
  String get adOrPremiumSubscribe => 'Go Premium';

  @override
  String get familyLoungeTitle => 'Family living room';

  @override
  String get familyLoungeInventory => 'Pantry items';

  @override
  String get familyLoungeMedicines => 'Medicines you can see';

  @override
  String get familyLoungeChores => 'Open chores';

  @override
  String get familyLoungeAdults => 'Adults at home';

  @override
  String get familyLoungeBudget => 'Family budget total';

  @override
  String get familyLoungeRealAvailable => 'What the family has';

  @override
  String familyLoungeReservedValue(String available, String reserved) {
    return '$available ($reserved reserved)';
  }

  @override
  String get memberScoreLabel => 'Done';

  @override
  String get memberTasksLabel => 'Chores';

  @override
  String get memberTreesLabel => 'Trees';

  @override
  String get memberRoleAdmin => 'Family admin';

  @override
  String get memberRoleChild => 'Child';

  @override
  String get memberRoleMember => 'Member';

  @override
  String get familyReportTile => 'Family report';

  @override
  String get familyAddWho => 'Who are you adding?';

  @override
  String get familyAddKindDad => 'Dad';

  @override
  String get familyAddKindMom => 'Mom';

  @override
  String get familyAddKindSon => 'Son';

  @override
  String get familyAddKindDaughter => 'Daughter';

  @override
  String get familyAddKindElder => 'Grandparent';

  @override
  String get choreAssignMinor => 'A minor can\'t hand out chores.';

  @override
  String get choreAssignNotAllowed => 'Only a family admin or whoever invited the member can assign a chore.';

  @override
  String get choreAssignInvalidTitle => 'Write the chore\'s name (up to 120 characters).';

  @override
  String get choreAssignFailed => 'The chore wasn\'t assigned. Try again.';

  @override
  String choreAssignMessage(String assigner, String assignee, String title) {
    return '$assigner asked $assignee to do: $title';
  }

  @override
  String get choreRespondNotYours => 'This chore is someone else\'s.';

  @override
  String get choreRespondNotPending => 'This chore was already answered.';

  @override
  String get choreRespondFailed => 'Couldn\'t save your answer. Try again.';

  @override
  String get choreSuggestFailed => 'Couldn\'t get Zad\'s suggestion right now.';

  @override
  String get memberTraitsNotAllowed => 'Only the admin or the member\'s inviter can edit this.';

  @override
  String get memberTraitsFailed => 'Couldn\'t save. Try again.';

  @override
  String get memberTraitsSaved => 'Member details saved.';

  @override
  String choreCardAssignee(String name) {
    return 'Assigned to: $name';
  }

  @override
  String choreCardMinutes(String minutes) {
    return '$minutes min';
  }

  @override
  String get choreStatusPending => 'Waiting for an answer';

  @override
  String get choreStatusAccepted => 'Accepted';

  @override
  String get choreStatusRejected => 'Declined';

  @override
  String get choreStatusDone => 'Done';

  @override
  String get choreCardGone => 'This chore was cancelled.';

  @override
  String choreCardReason(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get choreAccept => 'Accept';

  @override
  String get choreReject => 'Decline';

  @override
  String get choreRejectReasonLabel => 'Reason (optional)';

  @override
  String get choreRejectConfirm => 'Decline the chore';

  @override
  String get choreUndoAssign => 'Take the assignment back';

  @override
  String memberAssignAction(String name) {
    return 'Give $name a chore';
  }

  @override
  String get memberAssignSheetTitle => 'Assign a chore';

  @override
  String get memberAssignTitleLabel => 'Chore name';

  @override
  String get memberAssignSuggest => 'Zad suggests';

  @override
  String get memberAssignSuggestHint => 'Zad ranks members by load and taste; you decide.';

  @override
  String get memberAssignNoMembers => 'No members to rank.';

  @override
  String get memberAssignWho => 'Assigned to';

  @override
  String get memberAssignSend => 'Assign';

  @override
  String get memberAssignTitleFirst => 'Write the chore\'s name first.';

  @override
  String get memberTraitsAction => 'Member details';

  @override
  String get memberTraitsKindLabel => 'Relation';

  @override
  String get memberTraitsBirthYear => 'Birth year (optional)';

  @override
  String get memberTraitsSave => 'Save';

  @override
  String get memberKindNone => 'Not set';

  @override
  String get memberKindParent => 'Parent';

  @override
  String get memberKindSpouse => 'Spouse';

  @override
  String get memberKindChild => 'Child';

  @override
  String get memberKindElder => 'Grandparent';

  @override
  String get memberKindRelative => 'Relative';

  @override
  String get memberKindOther => 'Other';

  @override
  String get choreUndoAnswered => 'This assignment was answered or is done, so it can\'t be taken back.';

  @override
  String get choreUndoFailed => 'Couldn\'t take the assignment back. Try again.';

  @override
  String get profileTabTasks => 'Tasks';

  @override
  String get profileTabTrees => 'Trees';

  @override
  String get profileTabAbout => 'About';

  @override
  String profileDoneTitle(String count) {
    return 'Done ($count)';
  }

  @override
  String profileUpcomingTitle(String count) {
    return 'Upcoming ($count)';
  }

  @override
  String get profileDoneEmpty => 'Nothing done yet.';

  @override
  String get profileUpcomingEmpty => 'Nothing coming up.';

  @override
  String profileTasksWithZad(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'and $count more tasks with Zad',
      one: 'and 1 more task with Zad',
    );
    return '$_temp0';
  }

  @override
  String get profileTreesEmpty => 'No tasbiha tree yet. The first tasbiha plants one.';

  @override
  String profileResponsibleBy(String name) {
    return 'Looked after by $name';
  }

  @override
  String profileAge(String age) {
    return '$age years old';
  }

  @override
  String get profileScoreHint => 'Score = tasks and commitments, an adult\'s savings goal, and tasbiha. Never compared by money.';

  @override
  String get profileScoreNone => 'Nothing to count yet. The first task starts the score.';

  @override
  String profileReward(String amount) {
    return 'Reward: $amount';
  }

  @override
  String get profileSpendLimit => 'Spending limit';

  @override
  String get profileEdit => 'Edit';

  @override
  String get profileDaily => 'Daily';

  @override
  String get profileWeekly => 'Weekly';

  @override
  String get profileChildModeTitle => 'Child mode';

  @override
  String get profileChildModeNeedsConsent => 'This person is an adult; only they can agree to child mode.';

  @override
  String get profileRoleTitle => 'Role in the family';

  @override
  String get profileRemove => 'Remove from the family';

  @override
  String profileRemoveAsk(String name) {
    return 'Remove $name from the family?';
  }

  @override
  String get profileRemoveYes => 'Remove';

  @override
  String get profileReportAction => 'Family report PDF';

  @override
  String get profileRetry => 'Try again';

  @override
  String get familyAddBirthYear => 'Birth year (optional)';

  @override
  String get familyAddResponsible => 'When they join with the code, you are recorded as the one who invited them and look after them, and their kind and age are saved with them.';

  @override
  String get familyAddChildNote => 'Children join with no money items, and you do the following.';

  @override
  String profilePercent(String value) {
    return '$value%';
  }

  @override
  String get familyAddBirthYearBad => 'That year is not valid. Use four digits like 2012.';

  @override
  String get undoChoreAnswered => 'This chore was already answered or finished, so it cannot be taken back.';

  @override
  String get undoChoreFinal => 'Accepting or declining a chore is final, so it cannot be taken back.';

  @override
  String get familyAddPrepareFailed => 'The invite went out, but the kind and year were not saved. You can add them from the profile after they join.';

  @override
  String get brainWeekTitle => 'What I learned this week';

  @override
  String get brainWeekSubtitle => 'What Zad found out about you in the last 7 days. Anything wrong, take it back.';

  @override
  String get brainWeekEmptyTitle => 'Nothing new learned yet';

  @override
  String get brainWeekEmptyBody => 'Whenever you talk to Zad or tell it about your home, what it understood shows up here.';

  @override
  String get brainDecisionsTitle => 'Decisions you can undo';

  @override
  String get brainDecisionsSubtitle => 'What Zad recorded or changed in the last 7 days. Undoing puts it back as it was.';

  @override
  String get brainDecisionsEmptyTitle => 'No decisions this week';

  @override
  String get brainDecisionsEmptyBody => 'Anything Zad records or changes for you shows up here, and you can undo it.';

  @override
  String get brainWeekFailedTitle => 'Couldn\'t load Zad\'s week';

  @override
  String get brainWeekFailedBody => 'Check your connection and try again.';

  @override
  String get brainWeekRetry => 'Try again';

  @override
  String get brainWeekUndo => 'Undo';

  @override
  String get brainWeekUndone => 'Undone';

  @override
  String get brainWeekNotUndoable => 'Can\'t be undone';

  @override
  String brainWeekUndoConfirmTitle(String label) {
    return 'Undo \"$label\"?';
  }

  @override
  String get brainWeekUndoConfirmBody => 'Zad will put it back as it was before the change. You won\'t be able to undo the undo.';

  @override
  String get brainWeekUndoKeep => 'Wait';

  @override
  String brainWeekUndoDone(String label) {
    return 'Undid \"$label\"';
  }

  @override
  String brainWeekShowAll(int count) {
    return 'Show all ($count)';
  }

  @override
  String get brainWeekShowLess => 'Show less';

  @override
  String get brainLabCardTitle => 'Zad\'s lab';

  @override
  String get brainLabCardBody => 'Try it before you decide';

  @override
  String get brainLabEyebrow => 'Experiments on your real data';

  @override
  String get brainLabState => 'Calculations only, nothing changes';

  @override
  String get brainLabNotAllowedTitle => 'The lab is for adults';

  @override
  String get brainLabNotAllowedBody => 'These numbers belong to the adults of the home.';

  @override
  String get brainLabFailedTitle => 'Couldn\'t calculate';

  @override
  String get brainLabFailedBody => 'Check your connection and try again shortly.';

  @override
  String get brainLabResTitle => 'Can your home afford it?';

  @override
  String get brainLabResBody => 'Enter an amount you will pay once or every month, and Zad works it out over 6 months from your home\'s real history.';

  @override
  String get brainLabResOneTime => 'One-time amount';

  @override
  String get brainLabResMonthly => 'Monthly amount';

  @override
  String get brainLabResRun => 'Calculate';

  @override
  String get brainLabResNeedAmount => 'Enter an amount first';

  @override
  String get brainLabResNoHistoryTitle => 'Not enough activity yet';

  @override
  String get brainLabResNoHistoryBody => 'Record some income and spending first, and Zad will calculate it.';

  @override
  String get brainLabVerdictAffordable => 'You can afford it comfortably';

  @override
  String get brainLabVerdictTight => 'It will be tight, but you will not go under';

  @override
  String get brainLabVerdictNot => 'You can\'t afford it: the balance goes below zero';

  @override
  String brainLabResFirstNegative(String month) {
    return 'The balance first goes below zero in $month';
  }

  @override
  String brainLabResLowest(String amount, String month) {
    return 'Lowest balance: $amount in $month';
  }

  @override
  String brainLabResPayback(int months) {
    return 'The monthly surplus pays it back in $months months';
  }

  @override
  String brainLabResDailyCut(String amount) {
    return 'You would need to save $amount a day to break even';
  }

  @override
  String get brainLabResLowHistory => 'Under two months of history, so this is approximate';

  @override
  String get brainLabResFits => 'This cycle: absorbed without you noticing';

  @override
  String get brainLabResNoticeable => 'This cycle: you will feel it a little';

  @override
  String get brainLabResHeavy => 'This cycle: heavy on what is left';

  @override
  String get brainLabResOver => 'This cycle: more than what is available';

  @override
  String get brainLabBasketTitle => 'Cheapest basket';

  @override
  String get brainLabBasketBody => 'Zad splits your shopping list across the stores for the lowest total from prices people reported.';

  @override
  String get brainLabBasketRun => 'Calculate from my list';

  @override
  String get brainLabBasketEmptyTitle => 'Your shopping list is empty';

  @override
  String get brainLabBasketEmptyBody => 'Add things to the list and come back.';

  @override
  String get brainLabBasketNoPricesTitle => 'Not enough trusted prices';

  @override
  String get brainLabBasketNoPricesBody => 'Zad only quotes a price once at least three homes reported it.';

  @override
  String brainLabBasketTotal(String amount) {
    return 'Total: $amount';
  }

  @override
  String brainLabBasketLine(String item, int qty, String amount) {
    return '$item x $qty: $amount';
  }

  @override
  String brainLabBasketUnavailable(String items) {
    return 'No trusted price for $items';
  }

  @override
  String get brainLabBasketThin => 'Few prices are available, so the comparison is approximate';

  @override
  String get brainLabChoreTitle => 'Who does what';

  @override
  String get brainLabChoreBody => 'Zad proposes how to share the open chores by each person\'s time and taste. You decide.';

  @override
  String get brainLabChoreRun => 'Propose a split';

  @override
  String get brainLabChoreApply => 'Apply the split';

  @override
  String get brainLabChoreApplied => 'Applied. If you change your mind, find it under \"Decisions you can undo\" above.';

  @override
  String get brainLabChoreNoFamily => 'The split is for a family. Add members from My family first.';

  @override
  String get agentToolFamilyChorePlanApply => 'Family chore split';

  @override
  String get balanceCardOwnLabel => 'Your balance now';

  @override
  String balanceCardFreeLine(String free, String currency) {
    return 'Free to spend $free $currency';
  }

  @override
  String monthlyLimitSpentCounted(String amount) {
    return 'Spent, counted in the balance · $amount';
  }

  @override
  String get monthlyLimitCycleTransactions => 'This cycle\'s transactions';

  @override
  String balanceCardSemantics(String balance, String free, String currency, int days) {
    return 'Your balance $balance $currency, free to spend $free $currency, $days days left';
  }

  @override
  String get stockSignalsCardTitle => 'Your home in numbers';

  @override
  String get trackRecordCardTitle => 'How often Zad was right';

  @override
  String get trackRecordCardBody => 'How accurate it is, and what followed';

  @override
  String get trackRecordEyebrow => 'In numbers';

  @override
  String get trackRecordTitle => 'How often Zad was right';

  @override
  String get trackRecordState => 'Counted from what actually happened';

  @override
  String get trackAccuracyTitle => 'Memory accuracy (last 90 days)';

  @override
  String get trackAccuracyNone => 'Zad has not asked you to check anything it remembers yet.';

  @override
  String trackAccuracyFew(int answered, int asked) {
    return 'You answered $answered of $asked questions. Too few for a percentage.';
  }

  @override
  String trackAccuracyScore(int pct, int yes, int answered) {
    return '$pct% right ($yes of $answered answers)';
  }

  @override
  String get trackOutcomesTitle => 'What followed Zad\'s messages (last 60 days)';

  @override
  String get trackOutcomesNone => 'No message has a counted outcome yet.';

  @override
  String trackOutcomeCounts(int sent, int replied, int acted, int dismissed) {
    return 'Sent $sent · replied within a day $replied · acted on $acted · dismissed $dismissed';
  }

  @override
  String trackKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(
      kind,
      {
        'bill_reminder': 'Bill reminder',
        'car_reminder': 'Car reminder',
        'goal_review': 'Goal review',
        'habit_budget': 'Habit budget',
        'habit_trial': 'Habit trial',
        'habit_trial_result': 'Habit trial result',
        'home_weekly_digest': 'Weekly summary',
        'listener_gap_alert': 'Bank notifications need turning on',
        'med_followup': 'Medicine follow-up',
        'memory_check': 'Memory check',
        'pet_call': 'Companion call',
        'predicted_shortage': 'Running out soon',
        'restock_link': 'Restock link',
        'spend_forecast': 'Spending forecast',
        'spending_ahead': 'Spending ahead of the month',
        'warranty_reminder': 'Warranty reminder',
        'other': 'Other messages',
      },
    );
    return '$_temp0';
  }

  @override
  String get trackTrendsTitle => 'Trending in your country';

  @override
  String get trackTrendsNone => 'No verified trending videos right now.';

  @override
  String trackTrendSource(String platform) {
    return 'A video on $platform';
  }

  @override
  String get trackTrendOpenFailed => 'Could not open the link.';

  @override
  String get trackLoadFailed => 'Could not load this from the server.';

  @override
  String get stockSignalsCardBody => 'Pantry, medicine, prices and bills';

  @override
  String get stockSignalsEyebrow => 'Numbers from the server, with their source';

  @override
  String get stockSignalsState => 'Calculations only. Nothing changes unless you tap it';

  @override
  String get stockSignalsNotAllowedTitle => 'These numbers are for adults';

  @override
  String get stockSignalsNotAllowedBody => 'These are the pantry and money numbers of the adults in the home.';

  @override
  String get stockSignalsFailedTitle => 'The numbers did not come';

  @override
  String get stockSignalsFailedBody => 'Check your connection and try again shortly.';

  @override
  String get stockSignalsRetry => 'Try again';

  @override
  String get stockSignalsChannelFailed => 'This section could not be read, which is not the same as nothing to show. Try again shortly.';

  @override
  String get stockSignalsSugTitle => 'Today\'s suggestions';

  @override
  String stockSignalsSugBody(int count) {
    return 'Zad shows at most $count suggestions a day so it does not nag. Medicine that ran out always shows.';
  }

  @override
  String get stockSignalsSugEmpty => 'No suggestion today: nothing is running short.';

  @override
  String stockSignalsSugHeld(int count) {
    return '$count more suggestions held for later so we do not nag';
  }

  @override
  String get stockSignalsSugAdd => 'Add to the list';

  @override
  String get stockSignalsOnList => 'On the list';

  @override
  String stockSignalsAdded(String name) {
    return 'Added $name to the list';
  }

  @override
  String stockSignalsAlready(String name) {
    return '$name is already on the list';
  }

  @override
  String get stockSignalsUndo => 'Undo';

  @override
  String stockSignalsUndone(String name) {
    return 'Took $name off the list';
  }

  @override
  String get stockSignalsAddFailed => 'Could not add it. Try again.';

  @override
  String get stockSignalsOut => 'Out';

  @override
  String get stockSignalsSoon => 'Running out';

  @override
  String get stockSignalsMedOut => 'Medicine is out';

  @override
  String get stockSignalsMedSoon => 'Medicine is running out';

  @override
  String get stockSignalsEssential => 'Needed';

  @override
  String get stockSignalsRegular => 'Regular';

  @override
  String get stockSignalsStockTitle => 'Pantry: out or running out';

  @override
  String get stockSignalsStockBody => 'Judged from your home\'s buying cycle, not a guess. Needed means you buy it often or marked it a staple; the rest is bought when it comes to mind.';

  @override
  String get stockSignalsStockEmpty => 'Everything in the pantry is there. Nothing is running out.';

  @override
  String get stockSignalsMedTitle => 'Medicine: by dose and duration';

  @override
  String get stockSignalsMedBody => 'Stock ÷ doses a day × units per dose, not a general consumption rate.';

  @override
  String get stockSignalsMedEmpty => 'Every medicine has more than a week of stock.';

  @override
  String stockSignalsMedDays(int days) {
    return 'Lasts $days days';
  }

  @override
  String get stockSignalsMedNoForecast => 'No forecast';

  @override
  String get stockSignalsMedAsNeeded => 'As needed with no dose schedule, so we do not forecast when it runs out.';

  @override
  String get stockSignalsTrendsTitle => 'What homes are buying today';

  @override
  String get stockSignalsTrendsBody => 'Pooled numbers from 5 homes or more. A description, not buying advice.';

  @override
  String get stockSignalsTrendsEmpty => 'No jump in buying today.';

  @override
  String stockSignalsTrendLine(String item, int count) {
    return '$item: $count purchases today';
  }

  @override
  String get stockSignalsAudTitle => 'Where is what you are short of?';

  @override
  String get stockSignalsAudBody => 'The chance the item is in stock at the store, from people\'s reports over the last 90 days.';

  @override
  String get stockSignalsAudEmpty => 'Not enough reports yet about the items you are short of.';

  @override
  String stockSignalsAudLine(String item, String store, int pct) {
    return '$item: $store, $pct%';
  }

  @override
  String get stockSignalsPriceTitle => 'Prices that rose';

  @override
  String get stockSignalsPriceBody => 'Median of the last 14 days against the median of the 15 to 60 days before.';

  @override
  String get stockSignalsPriceEmpty => 'No item has clearly risen in price.';

  @override
  String stockSignalsPriceLine(String item, int pct, String before, String recent) {
    return '$item: +$pct% ($before → $recent)';
  }

  @override
  String stockSignalsPriceSource(int recent, int before) {
    return 'From $recent recent reports and $before before (at least 3 on each side)';
  }

  @override
  String get stockSignalsBillTitle => 'Bills against last year';

  @override
  String get stockSignalsBillBody => 'The same month last year, actual numbers. The seasonal forecast stays off until it is measured.';

  @override
  String get stockSignalsBillEmpty => 'No utility bill this month or last.';

  @override
  String stockSignalsBillLine(String label, String month, String amount) {
    return '$label $month: $amount';
  }

  @override
  String stockSignalsBillVs(String last, int pct) {
    return 'Same month last year $last: $pct%';
  }

  @override
  String get stockSignalsBillNoLastYear => 'No bill from the same month last year to compare with.';

  @override
  String get agentToolStockSuggestionAdd => 'Added a suggestion to the list';

  @override
  String get chefJourneyStock => 'Pantry';

  @override
  String get chefJourneyAsk => 'Ideas';

  @override
  String get chefJourneyCook => 'Cook';

  @override
  String chefJourneyStepLabel(int n, String name) {
    return 'Stage $n of 3: $name';
  }

  @override
  String chefCookNowCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dishes ready from your pantry',
      one: '1 dish ready from your pantry',
    );
    return '$_temp0';
  }

  @override
  String get familyStockTitle => 'Household stock';

  @override
  String get familyStockItems => 'Items in stock';

  @override
  String get familyStockLow => 'Running low';

  @override
  String get familyStockOut => 'Finished';

  @override
  String get familyStockExpiring => 'Expire within a week';

  @override
  String get familyStockLowListTitle => 'Closest to running out';

  @override
  String get familyStockEmpty => 'The stock is still empty. The first item anyone at home adds will show here.';

  @override
  String get remoteMemberTitle => 'From afar';

  @override
  String get remoteBadge => 'Away';

  @override
  String get remoteAskAction => 'Ask permission';

  @override
  String get remoteAskPending => 'Request sent. Waiting for their answer.';

  @override
  String get remoteAskSent => 'Your request was sent. They will get a notification.';

  @override
  String get remoteAskFailed => 'Could not send the request. Try again.';

  @override
  String get remoteStockTitle => 'Their stock';

  @override
  String get remoteStockEmpty => 'No items recorded on their side yet.';

  @override
  String get remoteMedicinesTitle => 'Their medicines';

  @override
  String get remoteSpendingTitle => 'Their spending, last 30 days';

  @override
  String get remoteLockedMedicines => 'Their medicines need their consent before you can see them.';

  @override
  String get remoteLockedSpending => 'Their spending needs their consent before you can see it.';

  @override
  String familyStockLowItem(String name, int qty) {
    return '$name: $qty left';
  }

  @override
  String remoteMedicinesLine(int active, int missed) {
    return '$active medicines in use, $missed doses missed this week';
  }

  @override
  String remoteMedicinesLowLine(int count) {
    return '$count medicines nearly finished';
  }

  @override
  String remoteStockLine(int items, int low) {
    String _temp0 = intl.Intl.pluralLogic(
      items,
      locale: localeName,
      other: '$items items',
      one: '1 item',
    );
    return '$_temp0, $low running low';
  }

  @override
  String medTaskForPerson(String person) {
    return 'For $person';
  }

  @override
  String medTaskDaysLeft(int count) {
    return 'What is left lasts $count days';
  }

  @override
  String get medTaskNotEnoughToday => 'What is left will not cover today\'s doses';

  @override
  String get medTaskPharmacyStep => 'Next step: the pharmacy';

  @override
  String medTaskNearest(String name, int meters) {
    return '$name, $meters m away';
  }

  @override
  String get medTaskNoPharmacy => 'No recent location, so no pharmacy is suggested.';

  @override
  String get medTaskDoneButton => 'Record the refill';

  @override
  String get medTaskQtyTitle => 'How much did you get';

  @override
  String get medTaskQtyLabel => 'Quantity';

  @override
  String get medTaskQtyInvalid => 'Enter a number from 1 to 10000.';

  @override
  String get medTaskQtyConfirm => 'Record';

  @override
  String get medTaskQueued => 'Saved on your phone; it is sent as soon as you are back online.';

  @override
  String get medTaskRecorded => 'Refill recorded and the stock went up.';

  @override
  String get medTaskDoneFailed => 'Could not record the refill. Try again.';

  @override
  String get medTaskUndo => 'Take the refill back';

  @override
  String get medTaskUndone => 'The refill was taken back.';

  @override
  String get medTaskUndoFailed => 'Could not take the refill back.';

  @override
  String get medTaskStripTitle => 'Medicine to pick up';

  @override
  String get medTaskStripEmpty => 'No medicine needs a refill right now.';

  @override
  String get medTaskUseCard => 'Record the refill from the medicine card so the stock goes up.';

  @override
  String get settingsSeasonTitle => 'Seasonal look';

  @override
  String get eidDateApprox => 'The Eid date is approximate, subject to the official moon sighting.';

  @override
  String widgetSeasonApprox(String line) {
    return '$line (approx., pending moon sighting)';
  }

  @override
  String get settingsAutoAccentTitle => 'Colours that change over time';

  @override
  String get settingsAutoAccentBody => 'A new accent colour each week, and special ones for Ramadan, Eid and National Day. Turn it off for the classic look.';

  @override
  String get settingsSeasonCountry => 'Occasions of the country you are in';

  @override
  String get settingsSeasonBody => 'Seasonal colours switch on by themselves: Christmas and New Year from Dec 25 to Jan 7, and the occasion days of the country you are in. Turn it off if you prefer.';

  @override
  String get settingsSeasonChristmas => 'Christmas';

  @override
  String get settingsSeasonNewYear => 'New Year';

  @override
  String purchaseRatingTitle(String item) {
    return 'How was \"$item\"?';
  }

  @override
  String get purchaseRatingNecessary => 'Needed it';

  @override
  String get purchaseRatingImpulse => 'Impulse or by chance';

  @override
  String get purchaseRatingDisliked => 'Did not like it';

  @override
  String get purchaseRatingDismiss => 'Not now';

  @override
  String get purchaseRatingFailed => 'Not saved — check your connection.';

  @override
  String get purchaseRatingSaved => 'Saved, thanks.';

  @override
  String get rescuePlanTitle => 'Rescue plan until payday';

  @override
  String get rescuePlanHint => 'A suggestion only. Tap an item to open it and decide. Nothing is paid or postponed on its own.';

  @override
  String get rescuePlanPayNow => 'Pay these first';

  @override
  String get rescuePlanDefer => 'Can wait';

  @override
  String get rescuePlanUncovered => 'Needs your decision';

  @override
  String rescuePlanShortfall(String amount) {
    return 'Short by $amount';
  }

  @override
  String get apptWentYes => 'Yes, done';

  @override
  String get apptWentTitle => 'My appointments';

  @override
  String get apptWentDone => 'Done, the appointment is marked as attended.';

  @override
  String get apptWentGone => 'This appointment was cancelled or no longer exists, so nothing changed.';

  @override
  String get apptWentFailed => 'Sorry, I couldn\'t record that — press “Done” in My appointments.';

  @override
  String get apptWentChildYes => 'Yes, they went';

  @override
  String get apptWentChildDone => 'Done, recorded that they went.';

  @override
  String get apptWentChildFailed => 'Sorry, I couldn\'t record that — try again in a little while.';

  @override
  String get familyChatSosAck => 'I saw it, I\'m on it';

  @override
  String familyChatSosAcked(String name) {
    return '$name confirmed seeing the call';
  }

  @override
  String get familyChatSosAckFailed => 'Couldn\'t record that. Try again.';

  @override
  String get familyLinksTitle => 'Linked homes';

  @override
  String get familyLinksNote => 'Linking alone opens no data. Only the people you pick by name can see your medicines.';

  @override
  String get familyLinksCreate => 'Create a link code';

  @override
  String get familyLinksEnter => 'I have a link code';

  @override
  String get familyLinksCodeLabel => 'Link code';

  @override
  String get familyLinksLink => 'Link the two homes';

  @override
  String get familyLinksOtherHome => 'A linked home';

  @override
  String familyLinksWithName(String name) {
    return '$name\'s home';
  }

  @override
  String get familyLinksWaiting => 'Waiting for the other home. The code works once, for 7 days.';

  @override
  String get familyLinksCopy => 'Copy the code';

  @override
  String get familyLinksCopied => 'Code copied';

  @override
  String get familyLinksUnlink => 'Unlink';

  @override
  String get familyLinksDropCode => 'Cancel the code';

  @override
  String get familyLinksUnlinkAsk => 'Unlink from this home?';

  @override
  String get familyLinksInvalidCode => 'That code isn\'t right.';

  @override
  String get familyLinksUsedCode => 'That code was already used or cancelled. Ask for a new one.';

  @override
  String get familyLinksExpiredCode => 'That code has expired. Ask for a new one.';

  @override
  String get familyLinksSelf => 'That\'s your own home\'s code. Send it to the other home.';

  @override
  String get familyLinksAlready => 'These two homes are already linked.';

  @override
  String get familyLinksTooMany => 'Too many tries. Try again later.';

  @override
  String get familyLinksTooManyCodes => 'Too many codes are waiting. Cancel one first.';

  @override
  String get familyLinksFailed => 'That didn\'t go through. Try again.';

  @override
  String get bankDiscloseTitle => 'Zad needs to read your notifications';

  @override
  String get bankDiscloseBody => '\"Notification access\" lets Zad see all notifications on your phone, even when the app is closed. On the phone, Zad takes the text only from your SMS app, the banks it knows and the apps you choose, to record your spending and remind you of what concerns you. It does not take the text of chat apps or of apps you did not choose, and nothing is read on a child\'s account.\n\nSent to Zad\'s server (title and text): from those only: bank and wallet notifications, any notification that carries an amount (even from a messaging app), offers from shopping and delivery apps, and notices about appointments, government paperwork, results (including lab results) and parcels. A copy with account and card numbers masked is kept for 30 days, then the text is erased; what was recorded from it (an expense or an appointment) stays until you delete it.\n\nWho receives it: Zad\'s server, the AI service (Google Gemini or Groq) to understand it, and Telegram if you linked it. We do not sell it or use it for ads. One-time passcodes (OTP) are ignored.\n\nYou can turn the access off in your phone\'s settings at any time.';

  @override
  String get pharmacyNotMedical => 'Zad is a household organiser, not a medical device: it does not diagnose, treat, cure or prevent any condition. Ask your doctor or pharmacist before any decision about medicine.';

  @override
  String get locationDiscloseTitle => 'Zad needs your location';

  @override
  String get locationDiscloseBody => 'Zad reads your phone\'s location when you open \"Near you\" or tap a button that needs it, to show nearby shops and pharmacies, to turn on street alerts, and to save a place you set for your children.\n\nWho receives it: an approximate point (about 100 m) goes to Zad\'s server and is kept as your last location, to map services (Google Places, LocationIQ, OpenStreetMap) and to a weather service (Open-Meteo). The AI assistant (Google Gemini or Groq) may receive your city and the names of nearby shops. If you save where you are as a place for your child, the exact point is stored and sent to their phone.\n\nThis permission is only while the app is open. Background use has its own separate permission.';

  @override
  String get locationDiscloseBackgroundTitle => 'Location all the time, even when the app is closed';

  @override
  String get locationDiscloseBackgroundBody => 'Zad uses your phone\'s location in the background, even when the app is closed or not in use, for:\n• Street alerts: reminding you of what you are missing near a supermarket or pharmacy, and noticing when you leave home and come back.\n• Pharmacy radar: if you turned on \"Help others find medicine\", reaching a pharmacy is shared as an anonymous signal that someone was there.\n• Children\'s places: if you agreed to be followed, the person following learns that you entered or left a place they set.\n\nWho receives it: Zad\'s server gets the name and position of a shop you pass, the times you left and returned, and an approximate point (about 100 m) when it looks for shops. Map services (Google Places, LocationIQ, OpenStreetMap) get the approximate point, and the AI assistant (Google Gemini or Groq) may see your outings and shop names. The person following you gets entered and left only.\n\nYou can stop it in Zad or in Android settings at any time. On the next step, choose \"Allow all the time\".';

  @override
  String get locationDiscloseAccept => 'I agree';

  @override
  String get locationDiscloseDecline => 'No thanks';

  @override
  String get staplesTitle => 'Buying habits Zad noticed';

  @override
  String get staplesBody => 'From your purchase days only. Confidence drops if the habit stops.';

  @override
  String get staplesEmpty => 'None yet: it takes at least 3 purchase days of the same item, evenly spaced.';

  @override
  String get staplesFailed => 'Could not read the habits right now.';

  @override
  String staplesLine(String item, int days) {
    return 'You buy $item about every $days days';
  }

  @override
  String staplesWhy(int count, int window, String date) {
    return 'Why: $count different purchase days in the last $window days, last on $date';
  }

  @override
  String get staplesRight => 'Right';

  @override
  String get staplesWrong => 'Wrong';

  @override
  String get staplesConfirmed => 'You said this is right';

  @override
  String get staplesRightSaid => 'Noted';

  @override
  String get staplesWrongTitle => 'Is this habit wrong?';

  @override
  String staplesWrongBody(String item) {
    return 'It will be hidden for 30 days and $item will not be suggested. It may show again after that, and you can bring it back any time.';
  }

  @override
  String get staplesWrongYes => 'Yes, wrong';

  @override
  String get staplesWrongSaid => 'Hidden for 30 days';

  @override
  String get staplesUndo => 'Undo';

  @override
  String get staplesMutedTitle => 'Hidden for now';

  @override
  String staplesMutedLine(String item, String date) {
    return '$item: may show again from $date';
  }

  @override
  String get staplesRestore => 'Bring back';

  @override
  String get staplesRestored => 'Brought back';

  @override
  String get staplesNotSaved => 'That was not saved. Try again.';

  @override
  String get twinTitle => 'Other things Zad noticed';

  @override
  String get twinBody => 'From what you have recorded only. Confidence drops if the habit changes.';

  @override
  String get twinEmpty => 'Not enough evidence yet.';

  @override
  String twinConsumption(String item, String amount) {
    return '$item: about $amount used a week';
  }

  @override
  String twinWeekly(String day) {
    return 'Home shopping repeats on $day';
  }

  @override
  String twinSeason(String season, int percent) {
    String _temp0 = intl.Intl.selectLogic(
      season,
      {
        'winter': 'winter',
        'spring': 'spring',
        'summer': 'summer',
        'other': 'autumn',
      },
    );
    return 'Grocery spending rises about $percent% in $_temp0';
  }

  @override
  String twinCommitment(String name, String amount) {
    return 'A monthly payment: $name, about $amount';
  }

  @override
  String twinTransport(String mode, int count) {
    String _temp0 = intl.Intl.selectLogic(
      mode,
      {
        'fuel': 'You pay for fuel',
        'ride': 'You pay for taxis or ride apps',
        'other': 'You pay for public transport',
      },
    );
    return '$_temp0 (about $count a month)';
  }

  @override
  String twinWhy(String evidence, int window, String date) {
    return 'Why: $evidence in the last $window days, last on $date';
  }

  @override
  String twinEvidenceUse(int count) {
    return 'the stock went down $count times';
  }

  @override
  String twinEvidenceRepurchase(int count) {
    return 'an estimate from $count repeat purchases';
  }

  @override
  String twinEvidenceWeekly(int count, int total) {
    return '$count of $total shopping days fell on this day';
  }

  @override
  String twinEvidenceSeason(int count) {
    return 'this season ran above usual in $count years';
  }

  @override
  String twinEvidenceCommitment(int count) {
    return '$count payments about a month apart';
  }

  @override
  String twinEvidenceTransport(int count) {
    return 'this spend was recorded on $count days';
  }

  @override
  String get twinWrongBody => 'It will be hidden for 30 days. It may show again after that, and you can bring it back any time.';

  @override
  String get sleepDiscloseTitle => 'Let Zad learn your sleep times?';

  @override
  String get sleepDiscloseBody => 'If you agree, your phone records when the screen is locked and unlocked at night, even while the app is closed, so Zad stays quiet while you sleep. Those moments stay on your phone; only your bedtime, wake time and the number of nights are sent to Zad\'s server. You can turn it off at any time, which clears what was learned.';

  @override
  String get adSheetWatch => 'Watch an ad and carry on';

  @override
  String get adSheetBody => 'One ad, and your request is sent again by itself.';

  @override
  String get adSheetConfirming => 'Confirming the reward, then sending your request…';

  @override
  String get adSheetLate => 'The reward has not reached your balance yet.';

  @override
  String get adSheetCheckAgain => 'Check again';

  @override
  String get adCardTitle => 'Watch an ad, get attempts';

  @override
  String adCardGives(String reward) {
    return 'This ad gives you $reward';
  }

  @override
  String get adCardMore => 'Watch more, get more';

  @override
  String pricesPrivateRefused(String item) {
    return 'The price for “$item” was not shared: medicine and health prices are private and are never shown to others.';
  }

  @override
  String get familyLinksMeds => 'Who sees my medicines';

  @override
  String get familyLinksMedsNote => 'Nobody until you switch them on. They see names, doses and times only, never your stock or spending. Private medicines stay private.';

  @override
  String get familyLinksMedsShared => 'Medicines opened to you';

  @override
  String familyLinksMedsFrom(String name) {
    return 'From $name';
  }

  @override
  String get familyLinksMedsNone => 'No medicines to show yet.';

  @override
  String familyLinksMedsFor(String name) {
    return 'For $name';
  }

  @override
  String get familyLinksSomeone => 'Someone from the other home';

  @override
  String get urgentRelayTitle => 'If I\'m asleep, also tell someone awake';

  @override
  String get urgentRelayNote => 'Urgent only (an unconfirmed dose or appointment, an SOS). You still get it; a copy goes to an awake family member who is allowed to know.';

  @override
  String get urgentRelayFailed => 'That wasn\'t saved. Try again.';

  @override
  String get carsTitle => 'Cars';

  @override
  String get carsHint => 'Oil, tyres, battery, insurance and licence, by date and by km';

  @override
  String carsStateCount(int count) {
    return 'Cars saved: $count';
  }

  @override
  String get carAdd => 'Add a car';

  @override
  String get carName => 'Car name';

  @override
  String get carOdometer => 'Odometer now (km), optional';

  @override
  String carReading(int km, String date) {
    return 'Odometer: $km km (on $date)';
  }

  @override
  String carReadingNoDate(int km) {
    return 'Odometer: $km km';
  }

  @override
  String get carReadingUnknown => 'Odometer not entered';

  @override
  String get carUpdateReading => 'Update odometer';

  @override
  String get carDelete => 'Delete car';

  @override
  String carDeleteConfirm(String name) {
    return '\"$name\" and all its items will be deleted.';
  }

  @override
  String get carAddTask => 'Add item';

  @override
  String get carTaskOil => 'Engine oil';

  @override
  String get carTaskTyres => 'Tyres';

  @override
  String get carTaskBattery => 'Battery';

  @override
  String get carTaskInsurance => 'Insurance';

  @override
  String get carTaskLicence => 'Licence';

  @override
  String get carIntervalDays => 'Every how many days, optional';

  @override
  String get carIntervalKm => 'Every how many km, optional';

  @override
  String get carLastDate => 'Last time (YYYY-MM-DD), optional';

  @override
  String get carLastKm => 'Odometer last time (km), optional';

  @override
  String get carDueDate => 'Expiry date (YYYY-MM-DD)';

  @override
  String get carDoneToday => 'Done today';

  @override
  String get carDoneKm => 'Odometer now (km); without it there is no km reminder';

  @override
  String get carEdit => 'Edit';

  @override
  String get carSave => 'Save';

  @override
  String get carCancel => 'Cancel';

  @override
  String carExpiresOn(String date) {
    return 'Expires on $date';
  }

  @override
  String carExpiredOn(String date) {
    return 'Expired on $date';
  }

  @override
  String carDueOn(String date) {
    return 'Due on $date';
  }

  @override
  String carWasDueOn(String date) {
    return 'Was due on $date';
  }

  @override
  String carKmLeft(int left, int due, int reading) {
    return '$left km left until $due km, from your last reading ($reading km)';
  }

  @override
  String carKmOver(int due, int reading) {
    return 'Past due ($due km), from your last reading ($reading km)';
  }

  @override
  String get carKmNeeds => 'A km reminder needs the odometer now and at the last time';

  @override
  String get carUnknown => 'Unknown yet, add its details';

  @override
  String get carSaveFailed => 'Not saved, check your connection.';

  @override
  String get guardReason_car_task_invalid => 'Unknown car item';

  @override
  String get guardReason_car_not_found => 'That car is not saved in your account';

  @override
  String get guardReason_car_task_exists => 'That item is already saved for this car';

  @override
  String get guardReason_car_field_invalid => 'That field does not belong to this item';

  @override
  String get guardReason_km_invalid => 'Odometer or distance must be a whole number of km';

  @override
  String get pantryMergeAction => 'Same as another item? Merge';

  @override
  String pantryMergeTitle(String item) {
    return 'Which item is “$item” the same as?';
  }

  @override
  String get pantryMergeKeepTitle => 'Which name should stay?';

  @override
  String pantryMergeKeepBody(String a, String b) {
    return '“$a” and “$b” become one item in the pantry and shopping list, and their quantities add up. Merging cannot be undone.';
  }

  @override
  String pantryMergeDone(String item) {
    return 'Merged into “$item”';
  }

  @override
  String get pantryMergeFailed => 'Nothing was merged. Check your connection and try again.';

  @override
  String get pantryMergeNotSame => 'Not the same product';

  @override
  String get pantryMergeNotSameDone => 'Got it, we won\'t ask about these two again';

  @override
  String get pantryMergeNotSameFailed => 'The answer was not saved. Check your connection and try again.';

  @override
  String get notifShareTitle => 'Sharing what was learned from your notifications';

  @override
  String get notifShareNote => 'Titles, dates and offers only: no notification text, amounts or codes. Without your yes nobody sees anything.';

  @override
  String notifShareAsk(String name) {
    return 'Let $name see them?';
  }

  @override
  String get notifShareYes => 'Allow';

  @override
  String get notifShareNo => 'No';

  @override
  String notifShareAllowed(String name) {
    return '$name can see them';
  }

  @override
  String get notifShareStop => 'Stop';

  @override
  String get notifShareSaved => 'Your choice is saved.';

  @override
  String get notifShareFailed => 'Not saved. Try again.';

  @override
  String get notifShareItemsTitle => 'From their notifications (shared with you)';

  @override
  String get notifShareSomeone => 'A family member';

  @override
  String get familyPantryAlertHint => 'When Zad tells them something is running out, you get a line with the items in Notifications.';

  @override
  String get familyPantryOpenNotifications => 'Open notifications';

  @override
  String get familyReportPantry => 'Pantry shortages: sent to your notifications';

  @override
  String get familySharePantry => 'Pantry';

  @override
  String familyShareAskPantry(String name) {
    return '$name wants to see whether things are in your pantry and be alerted when something runs low';
  }

  @override
  String weekdayShort(String day) {
    String _temp0 = intl.Intl.selectLogic(
      day,
      {
        'd1': 'Mon',
        'd2': 'Tue',
        'd3': 'Wed',
        'd4': 'Thu',
        'd5': 'Fri',
        'd6': 'Sat',
        'd7': 'Sun',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String get schoolLoadFailed => 'Could not load the school timetable';

  @override
  String get commonRetry => 'Try again';

  @override
  String get loadFailedTitle => 'Could not load';

  @override
  String get loadFailedBody => 'Check your connection and try again.';

  @override
  String get traitPromptTitle => 'Let the family admin see your traits?';

  @override
  String get traitPromptBody => 'Zad works some things out from your own data, and only you see them. You can let the family admin see them, or keep them private. You can change this from your own page in Family.';

  @override
  String get traitPromptKeep => 'Keep private';

  @override
  String get traitCardTitle => 'Traits';

  @override
  String get traitCardPrivate => 'Worked out from your own data. No one else sees what was inferred unless you approve.';

  @override
  String get traitCardShared => 'You approved: the family admin can see what is below.';

  @override
  String get traitCardSharedWithYou => 'This person approved you seeing what was inferred from their data.';

  @override
  String get traitCardMinor => 'Nothing is inferred about a child. Only what was typed in is here.';

  @override
  String get traitCardNoAccount => 'No account of their own, so nothing is inferred. Only what was typed in is here.';

  @override
  String get traitCardStopped => 'You stopped inference about you.';

  @override
  String get traitCardNotApproved => 'Nothing inferred is shown to you until they approve it from their account.';

  @override
  String get traitCardEmpty => 'Nothing yet.';

  @override
  String get traitCardAdd => 'Add a note';

  @override
  String get traitCardAddHint => 'For example: likes food without chilli';

  @override
  String get traitCardSave => 'Save';

  @override
  String get traitCardDelete => 'Delete this note';

  @override
  String get traitCardApprove => 'Let the family admin see them';

  @override
  String get traitCardUnshare => 'Stop sharing';

  @override
  String get traitCardStop => 'Stop inference';

  @override
  String get traitCardResume => 'Turn inference back on';

  @override
  String traitCardSpending(String category, int share) {
    return 'Often spends on «$category» ($share% of purchases)';
  }

  @override
  String traitCardInterest(String name) {
    return 'Keeps going back to «$name»';
  }

  @override
  String traitCardCommitment(String title, String recurrence) {
    String _temp0 = intl.Intl.selectLogic(
      recurrence,
      {
        'monthly': 'monthly',
        'quarterly': 'quarterly',
        'yearly': 'yearly',
        'other': 'recurring',
      },
    );
    return 'Recurring commitment: $title ($_temp0)';
  }

  @override
  String traitCardSubscription(String title) {
    return 'Subscribes to $title';
  }

  @override
  String traitCardAppointment(String title, String recurrence) {
    String _temp0 = intl.Intl.selectLogic(
      recurrence,
      {
        'daily': 'daily',
        'weekly': 'weekly',
        'monthly': 'monthly',
        'other': 'recurring',
      },
    );
    return 'Recurring appointment: $title ($_temp0)';
  }

  @override
  String traitCardSource(String source) {
    String _temp0 = intl.Intl.selectLogic(
      source,
      {
        'you': 'You wrote it',
        'member': 'They wrote it',
        'holder': 'From the family admin',
        'said': 'You told Zad in chat',
        'transactions': 'From spending',
        'obligations': 'From commitments',
        'subscriptions': 'From subscriptions',
        'appointments': 'From appointments',
        'other': 'Another source',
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
    return 'Support: $body';
  }

  @override
  String get supportLiveStarted => 'You are now with a support agent. Write here and they will get it; their reply shows here.';

  @override
  String get supportLiveFailed => 'I couldn\'t connect you just now — try again in a little while.';

  @override
  String get supportLiveSendFailed => 'Your message didn\'t arrive — send it again.';

  @override
  String get supportLiveNow => 'You\'re talking to a support agent';

  @override
  String get supportLiveEnd => 'End chat';

  @override
  String get supportLiveAsk => 'Live chat';

  @override
  String get custodyTitle => 'Where the child stays';

  @override
  String get custodyNote => 'The other home must approve before a schedule works. Either home can stop it.';

  @override
  String get custodyPropose => 'Propose a schedule';

  @override
  String get custodyEdit => 'Propose a change';

  @override
  String get custodyOtherHome => 'the other home';

  @override
  String custodyTodayOurs(String child) {
    return '$child is at our home today';
  }

  @override
  String custodyTodayAt(String child, String home) {
    return '$child is at $home today';
  }

  @override
  String custodyNextOurs(String when) {
    return 'Next handover to our home: $when';
  }

  @override
  String custodyNextTheirs(String when) {
    return 'Next handover to the other home: $when';
  }

  @override
  String custodyZone(String zone) {
    return '$zone time';
  }

  @override
  String get custodyWaitingMine => 'Waiting for the other home to approve';

  @override
  String custodyWaitingTheirs(String child) {
    return 'The other home proposed a schedule for $child';
  }

  @override
  String get custodyOldStays => 'The approved schedule keeps working until the change is approved.';

  @override
  String get custodyApprove => 'Approve';

  @override
  String get custodyDecline => 'Decline';

  @override
  String get custodyStop => 'Stop the schedule';

  @override
  String custodyStopAsk(String child) {
    return 'Stop $child\'s schedule? It stops for both homes.';
  }

  @override
  String custodyMessageCoparent(String child) {
    return 'Message the other parent about $child';
  }

  @override
  String get custodyWhichHome => 'With which home?';

  @override
  String get custodyChild => 'Child';

  @override
  String get custodyChildTyped => 'I\'ll type the name';

  @override
  String get custodyChildName => 'Child\'s name';

  @override
  String get custodyWeek => 'One week';

  @override
  String get custodyTwoWeeks => 'Two weeks';

  @override
  String get custodyDaysHint => 'Tap a day to switch it. Each home needs at least one day.';

  @override
  String custodyWeekOf(String date) {
    return 'Week of $date';
  }

  @override
  String custodyDayOurs(String day) {
    return '$day · ours';
  }

  @override
  String custodyDayTheirs(String day) {
    return '$day · theirs';
  }

  @override
  String custodyHandover(String time) {
    return 'Handover time: $time';
  }

  @override
  String get custodyTimezone => 'Time zone';

  @override
  String get custodySend => 'Send the proposal';

  @override
  String get custodyStale => 'The proposal changed. Look at the latest one.';

  @override
  String get custodyChildExists => 'This child already has a schedule.';

  @override
  String get custodyFailed => 'That didn\'t go through. Try again.';

  @override
  String get custodyDelegate => 'Hand responsibility to the other home';

  @override
  String get custodyDelegateUntil => 'Until the end of which day?';

  @override
  String custodyDelegatedOurs(String date) {
    return 'Delegated to our home to the end of $date';
  }

  @override
  String custodyDelegatedTheirs(String date) {
    return 'Delegated to the other home to the end of $date';
  }

  @override
  String custodyDelegationWaiting(String date) {
    return 'Waiting for the other home to accept, to the end of $date';
  }

  @override
  String custodyDelegationAsk(String child, String date) {
    return 'The other home asks you to be responsible for $child to the end of $date';
  }

  @override
  String get custodyDelegationAccept => 'Take it on';

  @override
  String get custodyDelegationDecline => 'Turn it down';

  @override
  String get custodyDelegationEnd => 'End the delegation';

  @override
  String get custodyDelegationWithdraw => 'Withdraw the offer';

  @override
  String get custodyDelegateNotYours => 'Only the home responsible right now can delegate.';

  @override
  String get introCarQuestion => 'Do you have a car?';

  @override
  String get introCarYes => 'Yes';

  @override
  String get introCarNo => 'No';

  @override
  String scanBankDayQuestion(String amount, String merchant, String day) {
    return '$amount at $merchant on $day: is this receipt that bank charge?';
  }

  @override
  String get scanStockOnlySame => 'Stock only (same payment)';

  @override
  String get scanStockAndExpense => 'Stock + expense';

  @override
  String cashLeftRecorded(String amount) {
    return 'Recorded, $amount cash left';
  }

  @override
  String get discPrivacyTitle => 'Your home’s safety and privacy';

  @override
  String get discPrivacySubtitle => 'Your home is a trust: how your data is protected';

  @override
  String get discPrivacyIsolated => 'Your data is kept apart from every other home.';

  @override
  String get discPrivacyTransit => 'Encrypted on the way between your phone and our server.';

  @override
  String get discPrivacySharing => 'Optional sharing stays off until you turn it on.';

  @override
  String get discPrivacyNoSale => 'We do not sell your data.';

  @override
  String get discPrivacyControl => 'Download or delete it whenever you like.';

  @override
  String get discPrivacyWhere => 'Download and account deletion are in your account screen.';

  @override
  String get discPrivacyFull => 'The full privacy policy';

  @override
  String get discTry => 'Try';

  @override
  String get discTourTitle => 'A quick tour of Zad';

  @override
  String get discTourSubtitle => 'The four main things in a minute';

  @override
  String get discTourChat => 'Send anything';

  @override
  String get discTourChatBody => 'A receipt photo, a bank message, a voice note or a question, in one box.';

  @override
  String get discTourHome => 'Spending and the pantry';

  @override
  String get discTourHomeBody => 'What you have, what is running out, what you spent.';

  @override
  String get discTourHealth => 'Family health and medicines';

  @override
  String get discTourHealthBody => 'Dose times and a warning before a medicine runs out.';

  @override
  String get discTourOffers => 'Offers and saving';

  @override
  String get discTourOffersBody => 'Offers on what your home needs.';

  @override
  String get discWhatCanI => 'What can I do?';

  @override
  String get discSendAnything => 'Send anything here (photo, voice, bank message or a question) and I will file it.';

  @override
  String get discWelcomeSafety => '🔒 Your data is kept apart from other homes, and sharing is off until you turn it on.';

  @override
  String get discButtonExpense => 'Try recording an expense';

  @override
  String get discButtonTour => 'Quick tour';

  @override
  String get discExampleExpense => 'I spent 50 on transport';

  @override
  String get discExampleShopping => 'Add milk and bread to the shopping list';

  @override
  String get discExampleMedicine => 'Remind me of my medicine daily at 9 am';

  @override
  String get discExampleMeal => 'What can I cook with what I have?';

  @override
  String get discExampleAppointment => 'I have a doctor’s appointment Thursday at 6 pm';

  @override
  String get homePlanStartBody => 'Tell Zad who does what. It tells each person and follows up until it is done.';

  @override
  String get homePlanStart => 'Share the home’s work';

  @override
  String get discExampleShare => 'Dad gets bread and milk, and Sara takes Mum to the doctor tomorrow at 5';

  @override
  String get discForFamily => 'For the family';

  @override
  String get discExampleLeft => 'What’s left, and who has what?';

  @override
  String get discExampleBillPaid => 'I paid the car instalment';

  @override
  String get discExampleMonth => 'How much did I spend this month?';

  @override
  String get heldReasonLowValue => 'I was not sure it was worth interrupting you';

  @override
  String get heldReasonFasting => 'I waited for Maghrib while you were fasting';

  @override
  String twinSpendStore(String name, int percent) {
    return 'Most grocery shopping is at $name ($percent% of shopping days)';
  }

  @override
  String twinSpendSmall(String name, String amount) {
    return 'Small payments add up at $name: about $amount a month';
  }

  @override
  String twinSpendDay(String day, int percent) {
    return 'Spending runs high on $day: $percent% of everyday spending';
  }

  @override
  String twinEvidenceSpend(int count) {
    return 'this spend was recorded on $count days';
  }

  @override
  String get tasteTitle => 'Food likes and dislikes';

  @override
  String get tasteBody => 'Used only for meal suggestions, without names. No food is ruled out.';

  @override
  String get tasteEmpty => 'Nothing recorded yet.';

  @override
  String get tasteFailed => 'Could not read the food tastes right now.';

  @override
  String tasteLikes(String item) {
    return 'Likes: $item';
  }

  @override
  String tasteDislikes(String item) {
    return 'Not to their taste: $item';
  }

  @override
  String get tasteAddLike => 'Add a favourite';

  @override
  String get tasteAddDislike => 'Add a dislike';

  @override
  String get tasteHint => 'For example: okra';

  @override
  String get glTitle => 'Glucose and insulin';

  @override
  String get glNotMedical => 'Zad is not a medical device and does not replace your doctor or emergency services.';

  @override
  String get glIntro => 'Record your readings and doses. Zad watches them with you, alerts you at the limits your doctor gave you and prepares them for your visit. Zad does not diagnose and never suggests a dose.';

  @override
  String get glTurnOn => 'Turn tracking on';

  @override
  String get glTurnOff => 'Turn tracking off';

  @override
  String get glTurnOffAsk => 'Turn tracking off? Your records stay, and nobody but you can see them.';

  @override
  String get glGuardianOnly => 'Your guardian turns this on and sets it up.';

  @override
  String get glAlertOff => 'The danger alert is not working. Enter the low and high limits your doctor gave you.';

  @override
  String get glAddReading => 'Add reading';

  @override
  String get glAddDose => 'Add dose';

  @override
  String get glAte => 'I ate';

  @override
  String get glAteSaved => 'Meal logged.';

  @override
  String get choreLoadTitle => 'Who carried the house this week';

  @override
  String choreLoadRow(String done, String open) {
    return '$done done · $open left';
  }

  @override
  String get glReadings => 'Readings';

  @override
  String get glDoses => 'Doses';

  @override
  String get glNoReadings => 'No readings yet. The first one you type, or photograph and confirm, will stay here.';

  @override
  String get glShowOlder => 'Show older';

  @override
  String get glNoDoses => 'No doses yet.';

  @override
  String get glRegimen => 'Insulin from your prescription';

  @override
  String get glAddRegimen => 'Add insulin from the prescription';

  @override
  String get glFromPrescription => 'Type what your prescription says, as it is. Zad never calculates or changes a number.';

  @override
  String get glKindMeal => 'Meal-time';

  @override
  String get glKindLong => 'Long-acting';

  @override
  String get glInsulinName => 'Insulin name';

  @override
  String get glPrescribedUnits => 'Units on the prescription';

  @override
  String get glAddTime => 'Add a time';

  @override
  String get glPenOpened => 'Pen or vial opened on';

  @override
  String get glPenValidDays => 'Days it keeps once opened (from the leaflet)';

  @override
  String glPenExpired(String name) {
    return '$name: the period you entered after opening has passed. Check the leaflet or ask a pharmacist.';
  }

  @override
  String glPenUntil(String date) {
    return 'Pen until $date';
  }

  @override
  String get glUnitsTaken => 'Units you actually took';

  @override
  String glUnitsCount(String units) {
    return '$units units';
  }

  @override
  String get glUnitsInvalid => 'Enter the number of units.';

  @override
  String get glSite => 'Injection site';

  @override
  String glLastSite(String site) {
    return 'Last site you recorded: $site';
  }

  @override
  String get glSiteAbdomenLeft => 'Abdomen, left';

  @override
  String get glSiteAbdomenRight => 'Abdomen, right';

  @override
  String get glSiteThighLeft => 'Left thigh';

  @override
  String get glSiteThighRight => 'Right thigh';

  @override
  String get glSiteArmLeft => 'Left arm';

  @override
  String get glSiteArmRight => 'Right arm';

  @override
  String get glSiteButtockLeft => 'Buttock, left';

  @override
  String get glSiteButtockRight => 'Buttock, right';

  @override
  String glDuplicate(int minutes) {
    return 'You recorded a dose $minutes minutes ago. Are you sure?';
  }

  @override
  String get glValue => 'Reading';

  @override
  String get glValueInvalid => 'Type the number as the meter shows it.';

  @override
  String glUnusual(String value, String unit) {
    return '$value $unit is outside the usual range. Is that what the meter shows?';
  }

  @override
  String get glCtxFasting => 'Fasting';

  @override
  String get glCtxBeforeMeal => 'Before a meal';

  @override
  String get glCtxAfterMeal => 'After a meal';

  @override
  String get glCtxBedtime => 'Bedtime';

  @override
  String get glCtxOther => 'Other';

  @override
  String get glConfirmPhotoTitle => 'Confirm the reading';

  @override
  String get glConfirmPhotoBody => 'Check the number, unit and time against the meter. Nothing is saved until you confirm.';

  @override
  String get glConfirmSave => 'Yes, save';

  @override
  String get glSave => 'Save';

  @override
  String get glCancel => 'Cancel';

  @override
  String get glYes => 'Yes';

  @override
  String get glNo => 'No';

  @override
  String get glRemove => 'Delete';

  @override
  String get glRemoveAsk => 'Delete this record?';

  @override
  String get glClear => 'Clear date';

  @override
  String get glNotSet => 'Not set';

  @override
  String get glSaveFailed => 'Not saved. Check your connection and try again.';

  @override
  String get glLoadFailed => 'Could not read the data right now.';

  @override
  String get glOfflineCopy => 'This is the copy kept on your phone.';

  @override
  String get glSettings => 'Tracking settings';

  @override
  String get glUnit => 'Meter unit';

  @override
  String get glLimitsFromDoctor => 'Take the limits from your doctor. Zad does not set numbers of its own.';

  @override
  String get glLowLimit => 'Dangerous low limit';

  @override
  String get glHighLimit => 'Dangerous high limit';

  @override
  String get glDoctorInstructions => 'My doctor\'s instructions for a low or a high';

  @override
  String get glDoctorPhone => 'Doctor\'s number';

  @override
  String get glEmergencyPhone => 'Emergency number';

  @override
  String get glContactPhone => 'My number (for my caregiver to call)';

  @override
  String get glMealCheckMinutes => 'Ask “did you eat?” how many minutes after a meal-time dose (empty = never)';

  @override
  String get glHba1cEvery => 'HbA1c every how many months';

  @override
  String get glLastHba1c => 'Last HbA1c test';

  @override
  String get glNextCheckup => 'Next check-up';

  @override
  String get glSleepOptIn => 'Compare readings with my sleep hours';

  @override
  String get glLimitsInvalid => 'Check the unit and limits: the high must be above the low.';

  @override
  String get glRemindersInvalid => 'Minutes are 15 to 360, months 1 to 12.';

  @override
  String get glSharing => 'Who can see';

  @override
  String get glSharingBody => 'Off until you choose someone by name, and you can revoke it any time. It never appears in the family group or a Telegram group.';

  @override
  String get glAlertNeedsInternet => 'The danger alert on your phone works offline; the caregiver notification needs internet.';

  @override
  String get glNoOneToChoose => 'No adult in your family has an account yet.';

  @override
  String get glUnnamed => 'Family member';

  @override
  String get glCanSee => 'Can see my readings and doses';

  @override
  String get glGetsAlerts => 'And is notified when a reading crosses my limit';

  @override
  String get glChannelAlerts => 'Glucose alerts';

  @override
  String glDangerTitle(String value) {
    return 'Your reading is $value';
  }

  @override
  String get glDoctorSays => 'Your doctor\'s instructions:';

  @override
  String get glMeasureAgainHint => 'Measure again, and call your doctor or emergency services if needed.';

  @override
  String get glPastLow => 'This reading is at the low limit your doctor gave you. Stay calm.';

  @override
  String get glPastHigh => 'This reading is at the high limit your doctor gave you. Stay calm.';

  @override
  String get glCallDoctor => 'Call the doctor';

  @override
  String get glCallEmergency => 'Call emergency';

  @override
  String get glMeasureAgain => 'Measure again';

  @override
  String get glCareTitle => 'People I check on';

  @override
  String glNeedsCheck(String name) {
    return '$name needs you to check on them';
  }

  @override
  String get glCall => 'Call';

  @override
  String get glCheckedOnThem => 'I checked on them';

  @override
  String get glNoOneSharedWithMe => 'Nobody has shared their readings with you.';

  @override
  String get glChildTracking => 'Glucose tracking for my child';

  @override
  String get glAteQuestion => 'Did you eat?';

  @override
  String get glAteQuestionBody => 'You recorded a meal-time dose and no meal after it. Without food, sugar can drop. If you ate, tap “I ate”.';

  @override
  String get glChannelChecks => 'Glucose tracking reminders';

  @override
  String get glPhoto => 'Meter photo';

  @override
  String get glPhotoPrivacy => 'The reading is saved here under «Readings» after you confirm it, and you can come back to it any time. The meter photo itself is not stored.';

  @override
  String get glUnclear => 'The photo is not clear. Type the number yourself.';

  @override
  String get glOtherUnit => 'The photo shows a different unit from yours. Check the meter and type the number.';

  @override
  String get prayerTitle => 'Prayer and Ramadan';

  @override
  String get prayerFajr => 'Fajr (fast begins)';

  @override
  String get prayerSunrise => 'Sunrise';

  @override
  String get prayerDhuhr => 'Dhuhr';

  @override
  String get prayerAsr => 'Asr';

  @override
  String get prayerMaghrib => 'Maghrib (iftar)';

  @override
  String get prayerIsha => 'Isha';

  @override
  String get prayerFromPhone => 'Computed on your phone from its location. The location is not sent.';

  @override
  String get prayerFromCapital => 'These are your country capital\'s times. Allow location in My places for your own.';

  @override
  String get prayerCheck => 'Calculated to the minute. Compare with your mosque and correct with plus and minus.';

  @override
  String get prayerHanafi => 'Hanafi Asr';

  @override
  String get prayerIftarAlert => 'Alert me at Maghrib';

  @override
  String get prayerSuhoorAlert => 'Suhoor alert (household time, or 45 minutes before Fajr)';

  @override
  String get prayerThirstTitle => 'To be less thirsty';

  @override
  String get prayerThirstBody => 'At suhoor go easy on salty and pickled food, caffeine and heavy sweets. Water, yoghurt, cucumber and fruit help. Spread your water between Maghrib and Fajr. With a chronic condition, medicine or pregnancy, ask your doctor about fasting and dose times.';

  @override
  String get prayerNextTitle => 'Next prayer';

  @override
  String prayerNextIn(String prayer, String left) {
    return '$prayer in $left';
  }

  @override
  String prayerLeftHM(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String prayerLeftM(int minutes) {
    return '$minutes min';
  }

  @override
  String get rmCountdownTitle => 'Until Ramadan';

  @override
  String rmCountdownBody(int days, int hours) {
    return '$days days and $hours hours';
  }

  @override
  String rmInProgress(int day) {
    return 'Ramadan Kareem, today is day $day';
  }

  @override
  String get prayerAlertsTitle => 'Alert me at each prayer';

  @override
  String get prayerAlertsHint => 'Pick the prayers you want an alert for, all year round';

  @override
  String prayerSalahTitle(String prayer) {
    return 'Time for $prayer';
  }

  @override
  String get prayerSalahBody => 'Prayer on time';

  @override
  String get prayerChannel => 'Zad — iftar and suhoor';

  @override
  String get prayerIftarTitle => 'It is Maghrib';

  @override
  String get prayerIftarBody => 'Start gently with water and dates';

  @override
  String get prayerSuhoorTitle => 'Suhoor time';

  @override
  String get prayerSuhoorBody => 'Eat before Fajr';

  @override
  String get glPatterns => 'This month\'s observations';

  @override
  String glPatternsNotEnough(int min, int count) {
    return 'Not enough yet. At least $min readings in the last month are needed; you have $count.';
  }

  @override
  String get glPatternsNone => 'Nothing repeating shows in this month\'s readings.';

  @override
  String get glSlotNight => 'night';

  @override
  String get glSlotMorning => 'morning';

  @override
  String get glSlotMidday => 'midday';

  @override
  String get glSlotEvening => 'evening';

  @override
  String glNoteAverage(String slot, String average, int count) {
    return 'Observation ($slot): your average is $average over $count readings.';
  }

  @override
  String glNoteHigh(String slot, int high, int count) {
    return 'Observation ($slot): $high of $count readings were at or above your high limit.';
  }

  @override
  String glNoteLow(String slot, int low, int count) {
    return 'Observation ($slot): $low of $count readings were at or below your low limit.';
  }

  @override
  String glNoteSleep(int inSleep, int total) {
    return 'Observation: $inSleep of $total readings outside your limits fell within your usual sleep hours.';
  }

  @override
  String get glRegularityTitle => 'Doses recorded in the last month';

  @override
  String glRegularity(String name, int doses, int days, int perDay) {
    return '$name: $doses doses recorded on $days days (prescription: $perDay a day).';
  }

  @override
  String glRegularityNoTimes(String name, int doses, int days) {
    return '$name: $doses doses recorded on $days days.';
  }

  @override
  String get glHba1cReminder => 'HbA1c test due';

  @override
  String get glCheckupReminder => 'Doctor visit';

  @override
  String glCareReminderBody(String day) {
    return 'On $day.';
  }

  @override
  String glHba1cNext(String day) {
    return 'Next HbA1c test: $day';
  }

  @override
  String glHba1cOverdue(String day) {
    return 'The HbA1c test was due on $day. If you did it, enter its date in the settings.';
  }

  @override
  String glCheckupOn(String day) {
    return 'Doctor visit: $day';
  }

  @override
  String get glReportShare => 'Share the month\'s report (PDF)';

  @override
  String get glReportPrivacy => 'The report is made on your phone; nobody gets it unless you share it.';

  @override
  String get glReportTitle => 'Glucose and insulin report';

  @override
  String glReportPeriod(String from, String to) {
    return 'From $from to $to';
  }

  @override
  String get glReportFailed => 'The report could not be made. Try again.';

  @override
  String get hcTitle => 'My health';

  @override
  String get hcIntro => 'Changes the order of food suggestions, and a food allergy puts a warning on your shopping list, for you only. Nothing is blocked. The AI gets a short preference without your name, diagnosis or history.';

  @override
  String get hcDiabetes => 'I have diabetes';

  @override
  String get hcHypertension => 'I have high blood pressure';

  @override
  String get hcAllergy => 'I have a food allergy';

  @override
  String get hcPregnancy => 'Pregnancy';

  @override
  String get hcAllergens => 'Allergic to what?';

  @override
  String get hcAllergenMilk => 'Milk';

  @override
  String get hcAllergenEggs => 'Eggs';

  @override
  String get hcAllergenPeanuts => 'Peanuts';

  @override
  String get hcAllergenNuts => 'Tree nuts';

  @override
  String get hcAllergenWheat => 'Wheat and gluten';

  @override
  String get hcAllergenFish => 'Fish';

  @override
  String get hcAllergenShellfish => 'Shellfish';

  @override
  String get hcAllergenSesame => 'Sesame';

  @override
  String get hcAllergenSoy => 'Soy';

  @override
  String get hcAllergyWarning => 'Suggestions are no guarantee: always check the ingredients yourself.';

  @override
  String get hcSaveFailed => 'Not saved. This is for adults only and needs the internet.';

  @override
  String get rmFasting => 'I am fasting';

  @override
  String get rmWaterAlert => 'Remind me to drink water between Maghrib and Fajr';

  @override
  String get rmWaterHint => 'Works in Ramadan, or while “I am fasting” is on';

  @override
  String get rmWaterTitle => 'Time for water';

  @override
  String get rmWaterBody => 'A glass, slowly, before Fajr';

  @override
  String rmEasyOn(String items) {
    return 'From your pantry, go easy on these at suhoor: $items';
  }

  @override
  String rmPrefer(String items) {
    return 'Good at suhoor from your pantry: $items';
  }

  @override
  String get rmMedsTitle => 'Some medicine times fall while fasting';

  @override
  String get rmMedsBody => 'Ask your doctor about them, and do not change a time on your own. Dose reminders stay as they are.';

  @override
  String get rmOpenPharmacy => 'Open the pharmacy';

  @override
  String get rmFamilyTitle => 'Household suhoor';

  @override
  String get rmFamilyNone => 'No time set yet';

  @override
  String rmFamilyTime(String time) {
    return 'Time: $time';
  }

  @override
  String rmFamilySuggest(String time) {
    return 'Suits the most of you: $time';
  }

  @override
  String get rmFamilySet => 'Set the time';

  @override
  String get rmFamilyUse => 'Use the suggestion';

  @override
  String rmNotSuit(String names) {
    return 'This time does not suit $names';
  }

  @override
  String rmUnknown(int count) {
    return 'Members who have not said when they sleep: $count. Ask them.';
  }

  @override
  String get rmBeforeFajr => 'Suhoor has to be before Fajr';

  @override
  String get rmSaveFailed => 'Not saved. It needs the internet.';

  @override
  String get rmPlanTitle => 'Your sleep around suhoor';

  @override
  String get rmPlanAsk => 'Tell Zad when you usually sleep and wake. Without that we will not guess.';

  @override
  String get rmPlanSet => 'Set my sleep times';

  @override
  String get rmPlanBed => 'When do you usually go to bed?';

  @override
  String get rmPlanWake => 'And when do you wake?';

  @override
  String rmPlanFirst(String from, String to) {
    return 'Sleep from $from to $to';
  }

  @override
  String rmPlanSecond(String from, String to) {
    return 'After Fajr, from $from to $to';
  }

  @override
  String rmPlanNap(int minutes) {
    return 'And a nap of about $minutes minutes after midday';
  }

  @override
  String rmPlanBusy(String time) {
    return 'Your first thing that morning: $time';
  }

  @override
  String get rmSleepRange => 'Bedtime from 8 pm to 3 am, waking from 4 am to noon';

  @override
  String get rxTitle => 'Pharmacy radar';

  @override
  String get rxIntro => 'The nearest open pharmacies around you, also while travelling.';

  @override
  String get rxTravel => 'Travelling? Carry enough medicine for the trip and some spare, with your prescription. If you take insulin and the time zone changes, ask your doctor about the timing.';

  @override
  String get rxMedicine => 'Medicine name (optional)';

  @override
  String get rxFind => 'Search around me';

  @override
  String get rxWebToo => 'Also search web pages for the medicine';

  @override
  String get rxNoLocation => 'I need your location to find the nearest pharmacy.';

  @override
  String get rxFailed => 'The search did not work. Try again.';

  @override
  String get rxNone => 'No pharmacies found around you.';

  @override
  String get rxOpen24 => 'Open 24 hours';

  @override
  String get rxOpenNow => 'Open now';

  @override
  String get rxClosedNow => 'Closed now';

  @override
  String get rxUnknownHours => 'Hours unknown: call to check before you go';

  @override
  String rxToday(String hours) {
    return 'Today: $hours';
  }

  @override
  String get rxSourceOfficial => 'Hours from the pharmacy\'s website';

  @override
  String get rxSourceOsm => 'Hours from OpenStreetMap';

  @override
  String get rxSourceGoogle => 'Hours from Google';

  @override
  String get rxAttribution => 'Place data: © OpenStreetMap contributors, some from Google.';

  @override
  String rxSold(String week) {
    return 'Signal: sold here, week of $week (from a customer\'s receipt)';
  }

  @override
  String rxFound(String week) {
    return 'Signal: someone found it here, week of $week';
  }

  @override
  String rxSeenOpen(String week) {
    return 'Signal: someone found it open, week of $week';
  }

  @override
  String rxVisited(String week) {
    return 'Signal: someone was there, week of $week';
  }

  @override
  String get rxCallFirst => 'Call to check before you go.';

  @override
  String get rxSightings => 'Seen for this medicine in your city';

  @override
  String get rxWeb => 'From web search, not a confirmation';

  @override
  String get rxNeverAvailable => 'Zad cannot promise a medicine is in stock and never suggests another one. Ask only a pharmacist about the active ingredient.';

  @override
  String get rxCall => 'Call';

  @override
  String get rxMap => 'Map';

  @override
  String get rxFoundOpen => 'I found it open';

  @override
  String get rxFoundIt => 'I found the medicine';

  @override
  String get rxShareTitle => 'Help others find medicine';

  @override
  String get rxShareBody => 'Off until you turn it on. Shared: a medicine name from a pharmacy receipt, the pharmacy, the city and the week. If street alerts are on and you reach a pharmacy: that someone was there. No name, price, photo or time of day, and it appears days later. Psychiatric, addiction, sexually transmitted disease, fertility and abortion medicines are never shared. Turn it off at any time; what was shared before is anonymous and cannot be traced to you.';

  @override
  String get rxShareFirst => 'Turn on \"Help others find medicine\" first.';

  @override
  String get rxShareFailed => 'Not saved. It needs the internet.';

  @override
  String get rxThanks => 'Thank you. Others will see it in a few days.';

  @override
  String get rxSensitive => 'This medicine is one that is never shared.';

  @override
  String get rxNotSaved => 'It could not be recorded now.';

  @override
  String get psTitle => 'Just mine';

  @override
  String get psMenuSubtitle => 'Your own notes, things and spending, encrypted';

  @override
  String get psOnlyYou => 'What is in here is only yours. Even we cannot see it';

  @override
  String get psIntro => 'Private notes, your own things and spending, and a cycle log. All of it is encrypted on your phone before it is saved.';

  @override
  String get psNotInBudget => 'Spending written here is not added to the household budget.';

  @override
  String get psStart => 'Turn it on';

  @override
  String get psRecoveryTitle => 'Recovery key';

  @override
  String get psRecoveryExplain => 'This is the only key that brings your data back on a new phone. Copy it and keep it somewhere safe, away from this phone.';

  @override
  String get psRecoveryWarning => 'If you lose both this key and your phone, this data is gone for good. We cannot recover it.';

  @override
  String get psCopy => 'Copy the key';

  @override
  String get psCopied => 'Copied';

  @override
  String get psSavedConfirm => 'I saved the key somewhere safe';

  @override
  String get psPin => 'PIN (4 to 8 digits)';

  @override
  String get psPinAgain => 'PIN again';

  @override
  String get psActivate => 'Activate';

  @override
  String get psRestoreExplain => 'This space is already on for your account. Enter the recovery key and choose a PIN for this phone.';

  @override
  String get psRestore => 'Restore';

  @override
  String get psMistyped => 'The key is incomplete or mistyped';

  @override
  String get psWrongKey => 'That is not the key of this space';

  @override
  String get psFailed => 'Could not connect. Check your internet and try again.';

  @override
  String get psRetry => 'Try again';

  @override
  String get psUnlock => 'Open';

  @override
  String get psWrongPin => 'Wrong PIN';

  @override
  String psPinWait(int seconds) {
    return 'Wait $seconds seconds and try again';
  }

  @override
  String get psForgotPin => 'I forgot the PIN';

  @override
  String get psStartOver => 'I lost my key: delete the space and start over';

  @override
  String get psDeleteSpace => 'Delete the whole space';

  @override
  String get psDeleteSpaceConfirm => 'Everything in the space will be permanently deleted from the server and this phone. Continue?';

  @override
  String get psShowKey => 'Show the recovery key';

  @override
  String get psLock => 'Lock';

  @override
  String get psTabNotes => 'Notes';

  @override
  String get psTabItems => 'My things';

  @override
  String get psTabExpenses => 'My spending';

  @override
  String get psTabCycle => 'Cycle';

  @override
  String get psEmptyNotes => 'No notes yet';

  @override
  String get psEmptyItems => 'No things yet';

  @override
  String get psEmptyExpenses => 'No spending yet';

  @override
  String get psEmptyCycle => 'No periods logged yet';

  @override
  String get psEmptyHint => 'Tap + to add';

  @override
  String get psAdd => 'Add';

  @override
  String get psSave => 'Save';

  @override
  String get psCancel => 'Cancel';

  @override
  String get psDelete => 'Delete';

  @override
  String get psDeleteConfirm => 'Delete this entry?';

  @override
  String get psNote => 'Note';

  @override
  String get psItemName => 'What it is';

  @override
  String get psAmount => 'Amount';

  @override
  String get psExpenseWhat => 'What for';

  @override
  String psTotal(String total) {
    return 'This month: $total';
  }

  @override
  String psPeriodStart(String day) {
    return 'Start: $day';
  }

  @override
  String psPeriodEnd(String day) {
    return 'End: $day';
  }

  @override
  String get psPeriodEndOpen => 'End: not yet';

  @override
  String get psSevere => 'The symptoms are severe';

  @override
  String get psSymCramps => 'Cramps';

  @override
  String get psSymHeadache => 'Headache';

  @override
  String get psSymBack => 'Back pain';

  @override
  String get psSymFatigue => 'Tiredness';

  @override
  String get psSymMood => 'Mood changes';

  @override
  String get psSymBloating => 'Bloating';

  @override
  String get psSymNausea => 'Nausea';

  @override
  String get psSymDizzy => 'Dizziness';

  @override
  String get psSymHeavy => 'Heavy flow';

  @override
  String psEstimate(String day) {
    return 'Next one (estimate): around $day';
  }

  @override
  String psEstimateRange(String from, String to) {
    return 'Likely range: $from to $to';
  }

  @override
  String get psEstimateNeeds => 'Log at least two starts to see an estimate';

  @override
  String get psEstimateNote => 'This is only an estimate: not contraception, fertility planning or a diagnosis.';

  @override
  String get psSeeDoctor => 'It is better to ask a doctor';

  @override
  String get psSupply => 'Remind me about supplies before then';

  @override
  String get psSupplyHint => 'A reminder on this phone that shows no details';

  @override
  String get psReminderText => 'A reminder from Zad';

  @override
  String homeDealsCheaperBy(String amount) {
    return '$amount less than you paid';
  }

  @override
  String homeDealsPaid(String price, String name) {
    return 'You paid $price for $name';
  }

  @override
  String get brainCardAnalysisTitle => 'Zad analysis';

  @override
  String get brainCardAnalysisBody => 'Your money, home, health and family on one line, and what Zad found';

  @override
  String get brainCardFamilyBody => 'Dates, tasks and the family\'s medicine';

  @override
  String get periodReportTitle => 'Report for a period';

  @override
  String get periodReportBody => 'A week, a month or three, for the home or one person';

  @override
  String get periodReportWeek => 'Week';

  @override
  String get periodReportMonth => 'Month';

  @override
  String get periodReportQuarter => '3 months';

  @override
  String get periodReportEveryone => 'Everyone';

  @override
  String get periodReportTotal => 'Spent';

  @override
  String periodReportCount(int count) {
    return 'Transactions: $count';
  }

  @override
  String periodReportRange(String from, String to) {
    return '$from to $to';
  }

  @override
  String periodReportChange(String pct) {
    return '$pct% against the period before';
  }

  @override
  String get periodReportTooFew => 'Too few transactions to draw shares or a comparison.';

  @override
  String get periodReportByCategory => 'By category';

  @override
  String get periodReportByDay => 'Day by day';

  @override
  String get periodReportShare => 'Save or share PDF';

  @override
  String get periodReportFailed => 'Could not build the file, try again.';

  @override
  String get chefSceneWash => 'Zado is washing';

  @override
  String get chefSceneChop => 'Zado is chopping';

  @override
  String get chefSceneKnead => 'Zado is kneading';

  @override
  String get chefSceneStir => 'Zado is stirring';

  @override
  String get chefScenePour => 'Zado is adding';

  @override
  String get chefSceneFry => 'Zado is frying';

  @override
  String get chefSceneBoil => 'On the stove';

  @override
  String get chefSceneBake => 'In the oven';

  @override
  String get chefSceneRest => 'Let it rest';

  @override
  String get chefSceneServe => 'Time to serve';

  @override
  String get chefSceneOther => 'Zado is with you';

  @override
  String get zadStatusNotOn => 'Not on';

  @override
  String get zadStatusStreets => 'Alerts near shops';

  @override
  String get zadStatusSleep => 'Sleep time learning';

  @override
  String get zadStatusBankIdle => 'Zad is not reading bank notifications. Turn it on to record purchases automatically.';

  @override
  String get zadStatusStreetsIdle => 'A reminder of what home is missing when you pass a shop or pharmacy.';

  @override
  String get zadStatusStreetsNoLocation => 'Location is off or refused, so shop alerts are stopped.';

  @override
  String get zadStatusSleepOk => 'Learned from screen lock times at night, so Zad stays quiet while you sleep.';

  @override
  String get zadStatusSleepIdle => 'Uses screen lock times at night. Needs notification access.';

  @override
  String get zadStatusSleepNoAccess => 'On, but nothing is recorded without notification access.';

  @override
  String get zadStatusTurnOn => 'Turn on';

  @override
  String get zadStatusTurnOff => 'Turn off';

  @override
  String get zadStatusTurnOffSettings => 'Turn off in settings';

  @override
  String get zadStatusYourCall => 'You decide what is on, and can change it any time.';

  @override
  String get activationStreetsFailed => 'Could not turn it on just now. Try again from “My places”.';

  @override
  String activationReminderTitle(String what) {
    return 'Turn on: $what';
  }

  @override
  String get activationReminderBody => 'It was on and now needs turning on again. Open Zad if you want it back.';

  @override
  String get zadStatusApps => 'Your apps';

  @override
  String get zadStatusAppsOk => 'Zad reads the apps you chose.';

  @override
  String get zadStatusAppsIdle => 'No app chosen. Banks and SMS are covered by bank reading.';

  @override
  String get zadStatusChoose => 'Choose';

  @override
  String get appChoiceTitle => 'What does Zad read?';

  @override
  String get appChoiceAskBody => 'Zad now reads only your SMS app and the banks it knows. Any other app (delivery, shops, Absher, or a bank it does not know) is not read unless you choose it.';

  @override
  String get appChoiceAlways => 'Your SMS app and the banks Zad knows are read while access is on. If your bank\'s app is not being recorded, choose it below.';

  @override
  String get appChoiceOffByDefault => 'Every other app is off until you turn it on. The app list is read from your phone only to show it here; it is not sent or stored. What your phone keeps is your choice and the names of apps that sent a notification.';

  @override
  String get appChoiceNeverChat => 'Chat apps such as WhatsApp and Telegram are never read, and one-time passcodes (OTP) are not sent.';

  @override
  String get appChoiceWhatIsSent => 'Sorting happens on the phone: what carries an amount, a declined or pending payment, an offer, an appointment, a result, a parcel or government paperwork, and any message from a bank app Zad knows even without an amount, is sent to Zad\'s server and its AI service (Google Gemini or Groq), and a copy with numbers masked is kept until you delete your account.';

  @override
  String get appChoiceAbsher => 'From the Absher app: only the type and the date, no ID numbers, plates or codes.';

  @override
  String get appChoiceChildNothing => 'Nothing is read on a child\'s account.';

  @override
  String get appChoiceChild => 'Nothing is read on a child\'s account.';

  @override
  String get appChoiceNeedsAccess => 'Notification access is needed for any choice to work.';

  @override
  String get appChoiceSuggested => 'Suggested, from your phone';

  @override
  String get appChoiceOthers => 'Other apps on your phone';

  @override
  String get appChoiceEmpty => 'No apps to show yet.';

  @override
  String get appChoiceSearch => 'Search for an app';

  @override
  String get bankDiscloseReads => 'Read, even when the app is closed: notifications of your SMS app, the banks Zad knows, and only the apps you choose.';

  @override
  String get bankDiscloseSends => 'For what concerns you (an amount, a payment, an offer, an appointment, a parcel), the title and text are sent to Zad\'s server, its AI service (Google Gemini or Groq), and Telegram if you linked it.';

  @override
  String get bankDiscloseWhy => 'Why: to record your spending and remind you. We do not sell it or use it for ads.';

  @override
  String get bankDiscloseOtp => 'One-time passcodes (OTP) are ignored.';

  @override
  String get bankDiscloseOff => 'You can switch it off any time in your phone\'s settings.';

  @override
  String get bankDiscloseMore => 'Full details';

  @override
  String get bankWaitingFirst => 'On • waiting for the first notification';

  @override
  String get presenceTitle => 'Who\'s home';

  @override
  String get presenceShare => 'Share my status with the family';

  @override
  String get presenceShareNote => 'Only at home or out. Your location is not sent to anyone.';

  @override
  String get presenceHome => 'Home 🏠';

  @override
  String get presenceAway => 'Out 🚗';

  @override
  String get presenceAsleep => 'Home — asleep 😴';

  @override
  String get presenceUnknown => 'Unknown';

  @override
  String get presenceSomeone => 'A family member';

  @override
  String get presenceSaveWifi => 'Save the home Wi-Fi';

  @override
  String get presenceUpdateWifi => 'Update the home Wi-Fi';

  @override
  String get presenceWifiSaved => 'Home Wi-Fi saved';

  @override
  String get presenceNoWifi => 'Connect to the home Wi-Fi, turn location on and try again';

  @override
  String get presenceLocationWhy => 'So Zad can tell you are home, Android needs location permission while you use the app: to read the home Wi-Fi, and to compare where you are on your phone only. Your location is not sent.';

  @override
  String get presenceContinue => 'Continue';

  @override
  String get presenceFailed => 'That didn\'t work, try again';

  @override
  String get bankDiscloseTls => 'Your data is encrypted in transit with the global security standard (TLS).';

  @override
  String get brainStatusTitle => 'Zad\'s status';

  @override
  String get brainStatusConnected => 'Connected';

  @override
  String get brainStatusOffline => 'Can\'t reach Zad right now';

  @override
  String get brainStatusChecking => 'Checking…';

  @override
  String get brainStatusNotifications => 'Notifications';

  @override
  String get brainStatusBank => 'Reading bank messages';

  @override
  String get brainStatusAllowed => 'Allowed';

  @override
  String get brainStatusAllow => 'Allow';

  @override
  String brainStatusQuota(int percent) {
    return 'You\'ve used $percent% of today\'s allowance';
  }

  @override
  String get brainMapTabSections => 'Sections';

  @override
  String get brainMapTabNetwork => 'People and places';

  @override
  String brainNotesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count notes',
      one: '1 note',
      zero: 'no notes',
    );
    return '$_temp0';
  }

  @override
  String get hcBadgeDiabetes => 'Diabetes';

  @override
  String get hcBadgeHypertension => 'Blood pressure';

  @override
  String get hcBadgeAllergy => 'Food allergy';

  @override
  String get hcBadgePregnancy => 'Pregnancy';

  @override
  String get hcThyroid => 'I have a thyroid condition';

  @override
  String get hcBadgeThyroid => 'Thyroid';

  @override
  String get hcCholesterol => 'I have high cholesterol';

  @override
  String get hcBadgeCholesterol => 'Cholesterol';

  @override
  String get hcAsthma => 'I have asthma';

  @override
  String get hcBadgeAsthma => 'Asthma';

  @override
  String get hcHeart => 'I have a heart condition';

  @override
  String get hcBadgeHeart => 'Heart';

  @override
  String get hcKidney => 'I have a kidney condition';

  @override
  String get hcBadgeKidney => 'Kidney';

  @override
  String get careTitle => 'My check-ups';

  @override
  String get careAskDoctor => 'A general reminder, not medical advice. Ask your doctor what timing suits you.';

  @override
  String get careNever => 'No date yet';

  @override
  String careLastDone(String date) {
    return 'Last time: $date';
  }

  @override
  String careNextDue(String date) {
    return 'Next around: $date';
  }

  @override
  String get careOverdue => 'Overdue';

  @override
  String get careMarkDone => 'I did it today';

  @override
  String get careSaved => 'Saved';

  @override
  String get careCheckHba1c => 'HbA1c blood test';

  @override
  String get careCheckEye => 'Eye exam';

  @override
  String get careCheckKidneyUrine => 'Urine test for kidneys';

  @override
  String get careCheckFoot => 'Foot exam';

  @override
  String get careCheckLipids => 'Lipids test';

  @override
  String get careCheckHomeBp => 'Home blood pressure';

  @override
  String get careCheckKidney => 'Kidney check';

  @override
  String get careCheckTsh => 'Thyroid test';

  @override
  String get careCheckKidneyFunction => 'Kidney function test';

  @override
  String get hcMenuSubtitle => 'What Zad takes into account with food';

  @override
  String get photoCapTitle => 'Today\'s photos are used';

  @override
  String get photoCapMessage => 'You\'ve used today\'s free photos (3 a day). They come back tomorrow. Say it by voice or type it.';

  @override
  String get photoUnavailableTitle => 'Photo reading is unavailable';

  @override
  String get photoUnavailableMessage => 'I couldn\'t read the photo just now. Try again in a while, or say it by voice.';

  @override
  String get photoSayIt => 'Say it by voice';

  @override
  String get photoTypeIt => 'Type it';

  @override
  String get placesNeedHome => 'On, but Zad does not know where home is yet. If you are home now, tap “This is my home”, or let it learn over two nights. The place stays on your phone.';

  @override
  String get placesSetHome => 'This is my home';

  @override
  String get placesSetHomeFailed => 'Could not get your position now. Try again.';

  @override
  String get placesNeedAlways => '“Allow all the time” is missing in location settings; without it no outing is recorded while the app is closed.';

  @override
  String get placesNeedLocation => 'Location is off or refused on your phone.';

  @override
  String get placesOpenSettings => 'Open settings';

  @override
  String get placesOutingsOff => 'With street alerts on, Zad knows when you left, came back and what you spent — without your home’s location leaving your phone.';

  @override
  String get placesOutingsFailed => 'Could not read your outings';

  @override
  String get placesRetry => 'Try again';

  @override
  String get placesOutingsFailedBody => 'Your outings are there, the connection did not bring them.';

  @override
  String homeDealsPaidHome(String price, String name) {
    return 'Your household paid $price for $name';
  }

  @override
  String dealsHouseholdSpent(String total, String name) {
    return 'Household total spent on $name: $total (separate from what you paid)';
  }

  @override
  String get compItemTamra => 'Tamra';

  @override
  String get compItemRumman => 'Rumman';

  @override
  String get compItemGhayma => 'Ghayma';

  @override
  String get compItemRoundGlasses => 'Round glasses';

  @override
  String get compItemBowTie => 'Bow tie';

  @override
  String get compItemHeadphones => 'Headphones';

  @override
  String get compItemCrown => 'Crown';

  @override
  String get compItemSea => 'The sea';

  @override
  String get compItemDesert => 'Desert sunset';

  @override
  String get compItemSpace => 'Space';

  @override
  String get compLineTamra => 'I am Tamra. Date by date, the home fills up.';

  @override
  String get compLineRumman => 'I am Rumman. Every seed noted has its place.';

  @override
  String get compLineGhayma => 'I am Ghayma. Light, and I remind you gently.';

  @override
  String get periodTopicSpending => 'Spending';

  @override
  String get periodTopicPantry => 'Pantry';

  @override
  String get periodTopicPharmacy => 'Pharmacy';

  @override
  String get periodTopicFamily => 'Family';

  @override
  String get periodPantryNow => 'The pantry as it stands now.';

  @override
  String periodPantryCounts(int total, int low) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total items',
      one: '1 item',
    );
    return '$_temp0, $low out or running low';
  }

  @override
  String get periodPantryShare => 'Out or running low';

  @override
  String get periodPantryEmpty => 'The pantry is empty.';

  @override
  String get periodPharmacyEmpty => 'No medicines recorded.';

  @override
  String get periodDosesNote => 'Recorded doses only; this is not a judgement of adherence.';

  @override
  String periodDosesLine(String name, int count) {
    return '$name: $count doses recorded';
  }

  @override
  String periodMedicineOut(String name) {
    return '$name is out.';
  }

  @override
  String get periodFamilyEmpty => 'No family member shares their spending with you yet.';

  @override
  String get periodFamilyMe => 'Me';

  @override
  String get periodFamilyNote => 'Last 30 days. Only members who share their spending with you.';

  @override
  String periodFamilyTotal(String amount) {
    return 'Total: $amount';
  }

  @override
  String get periodTopicTasks => 'Tasks';

  @override
  String get periodTasksEmpty => 'No tasks in this period.';

  @override
  String get periodTasksNote => 'Tasks set over the period, and how many are done.';

  @override
  String periodTasksLine(String name, int done, int total) {
    return '$name: $done of $total done';
  }

  @override
  String get periodFamilyCategories => 'Where the family spends most';

  @override
  String scanQrFound(String seller, String total) {
    return 'This invoice has a QR: $seller, total $total.';
  }

  @override
  String get scanQrTotalOnly => 'Record the total only';

  @override
  String get scanQrReadItems => 'Read the items';

  @override
  String get scanQrTotalRead => 'Total read from the QR. Check it and confirm';

  @override
  String scanMismatch(String sum, String total) {
    return 'The items add up to $sum, not the total $total. It may be tax, delivery or a discount, or a misread line. Which one to record?';
  }

  @override
  String scanMismatchPrinted(String total) {
    return 'Total $total';
  }

  @override
  String scanMismatchSum(String sum) {
    return 'Items $sum';
  }

  @override
  String get scanMismatchRetake => 'Take it again';

  @override
  String get profileEditName => 'Change the name';

  @override
  String get profileEditNameFailed => 'Could not save the name right now. Try again.';

  @override
  String twinContextWeekend(String higher, int percent) {
    String _temp0 = intl.Intl.selectLogic(
      higher,
      {
        'weekend': 'You spend about $percent% more at the weekend than on other days',
        'other': 'You spend about $percent% less at the weekend than on other days',
      },
    );
    return '$_temp0';
  }

  @override
  String twinContextRain(String higher, int percent) {
    String _temp0 = intl.Intl.selectLogic(
      higher,
      {
        'rainy': 'You spend about $percent% more on rainy days than on dry ones',
        'other': 'You spend about $percent% less on rainy days than on dry ones',
      },
    );
    return '$_temp0';
  }

  @override
  String twinEvidenceContext(int count) {
    return '$count days of spending were compared';
  }

  @override
  String get msDisclaimer => 'This only identifies what is written on the box or the prescription. It is not a recommendation and not a substitute for your doctor or pharmacist. Zad is not responsible for any treatment or purchase decision. Prices are approximate and may differ.';

  @override
  String get msEntryBox => 'Scan a medicine box';

  @override
  String get msEntryRx => 'Scan a prescription';

  @override
  String get msHomeTitle => 'Know your medicine';

  @override
  String get msHomeIntro => 'Photograph a box or a prescription to see what is written on it, its prices and the nearest pharmacies. Information only, never a recommendation.';

  @override
  String get msConsentTitle => 'Your consent to read medicine photos';

  @override
  String get msConsentBody => 'The photo is sent to an AI service that reads only what is written on it, and we do not store it. The text it reads is kept only if you tap Save on a prescription. Prices are searched by the medicine name only, never your name or the patient\'s. You can withdraw your consent at any time.';

  @override
  String get msConsentAgree => 'I agree, continue';

  @override
  String get msConsentWithdraw => 'Withdraw consent';

  @override
  String get msChildBlocked => 'Medicine scanning is not available on a child account.';

  @override
  String get msReading => 'Reading what is written on the photo...';

  @override
  String get msUnclear => 'Could not read the photo. Try closer and with better light.';

  @override
  String get msFailed => 'Something went wrong. Try again.';

  @override
  String get msBoxTitle => 'Medicine information';

  @override
  String get msRxTitle => 'Prescription information';

  @override
  String get msPrinted => 'Printed on the box';

  @override
  String msStrength(String value) {
    return 'Strength: $value';
  }

  @override
  String msForm(String value) {
    return 'Form: $value';
  }

  @override
  String msActive(String value) {
    return 'Active ingredient: $value';
  }

  @override
  String get msPriceTitle => 'Price';

  @override
  String get msNoPrice => 'No price available';

  @override
  String msYourLast(String price, String date) {
    return 'You last bought it for $price ($date)';
  }

  @override
  String get msCrowdLabel => 'Similar price from nearby Zad customers';

  @override
  String msCrowdLine(String price, int count, String date) {
    return '$price from $count reports, latest $date';
  }

  @override
  String get msLabelOfficial => 'Official price';

  @override
  String get msLabelStore => 'Store price';

  @override
  String msSourceLine(String source, String date) {
    return 'Source: $source, $date';
  }

  @override
  String get msNearest => 'Nearest pharmacies';

  @override
  String get msNoPharmacies => 'Could not find the nearest pharmacies (location needed).';

  @override
  String get msAvailTitle => 'Available at';

  @override
  String msAvailLine(String pharmacy, String week) {
    return '$pharmacy: per a customer report, week of $week';
  }

  @override
  String get msAvailUnknown => 'Availability is unknown. Call the pharmacy before you go.';

  @override
  String get msForTitle => 'What it is for';

  @override
  String msForPrinted(String text) {
    return 'Per the leaflet/box: $text';
  }

  @override
  String get msForUnknown => 'Not written on what was photographed. Ask the pharmacist.';

  @override
  String get msIllegible => 'Not legible, ask the pharmacist';

  @override
  String msRxQty(String value) {
    return 'Quantity: $value';
  }

  @override
  String msRxLinePrice(String price) {
    return 'Price used: $price';
  }

  @override
  String msRxTotal(String total) {
    return 'Approximate total: $total';
  }

  @override
  String get msRxNoTotal => 'No total because a line has no price or is not legible.';

  @override
  String get msRxSave => 'Save';

  @override
  String get msRxSaved => 'The text was saved, without the photo.';

  @override
  String get msShareTitle => 'Share medicine prices with neighbours';

  @override
  String get msShareBody => 'When you record a pharmacy purchase, we share only the medicine, price, city and day, never your name or address. Off until you turn it on.';

  @override
  String get msOpenSource => 'Open the source';

  @override
  String get msSaveFailed => 'Not saved. It needs the internet.';

  @override
  String get glSceneZadoLabel => 'Zado holding the glucose meter';

  @override
  String get glSceneMeterLabel => 'Glucose meter';

  @override
  String glSceneLabelReading(String value) {
    return 'Latest reading $value';
  }

  @override
  String get glSceneLabelNone => 'No reading yet';

  @override
  String get glSceneHint => 'Long-press to add a new reading';

  @override
  String glSceneMeasured(String value) {
    return 'Your latest reading is $value';
  }

  @override
  String get glSceneNone => 'No reading yet. Long-press Zado to add your first one.';

  @override
  String get glSceneInRange => 'Your reading is within the limits your doctor set. Nice!';

  @override
  String get glSceneNoLimits => 'That is the latest reading you logged. Add your doctor\'s limits in settings.';

  @override
  String get glSceneOpenAlert => 'Open the alert';

  @override
  String get learnedTitle => 'What Zad learned';

  @override
  String get learnedEyebrow => 'Your privacy';

  @override
  String get learnedState => 'Everything Zad learned about you, in the open';

  @override
  String get learnedPendingTitle => 'Waiting for your confirmation';

  @override
  String get learnedLogTitle => 'What it learned';

  @override
  String get learnedEmpty => 'Zad has not learned anything about you yet.';

  @override
  String get learnedUnnamed => 'Something it learned';

  @override
  String get learnedPlansTitle => 'Finished plans';

  @override
  String get learnedPlanAll => 'All done';

  @override
  String learnedPlanPart(int percent) {
    return '$percent% done';
  }

  @override
  String get learnedPlanChanged => 'Changed';

  @override
  String get learnedSettingsBody => 'What Zad learned about you and its log';

  @override
  String get placesNeedNotifications => 'Notifications are off for Zad, so the alert will not appear when you reach a shop.';

  @override
  String get placesAllowNotifications => 'Turn on notifications';

  @override
  String pantryUnitShown(String unit, String stored) {
    String _temp0 = intl.Intl.selectLogic(
      unit,
      {
        'piece': 'pcs',
        'kilo': 'kg',
        'gram': 'g',
        'litre': 'L',
        'box': 'box',
        'bag': 'bag',
        'bottle': 'bottle',
        'crate': 'crate',
        'other': '$stored',
      },
    );
    return '$_temp0';
  }

  @override
  String get popularStoresHeader => 'Popular stores in your country';

  @override
  String get popularStoresEmpty => 'No stores listed for your country yet.';

  @override
  String popularStoresOpen(String store) {
    return 'Open $store';
  }

  @override
  String get quickExpenseSavedToast => 'Expense saved';

  @override
  String get quickExpenseUndo => 'Undo';

  @override
  String get compEmptyMsg => 'No companion data yet. Try again in a moment.';

  @override
  String get peopleTitle => 'Who lives with you?';

  @override
  String get peopleHint => 'Optional. Saved to your account.';

  @override
  String get peopleEmpty => 'No one added yet.';

  @override
  String get peopleAdd => 'Add a person';

  @override
  String get peopleName => 'Name';

  @override
  String get peopleAge => 'Age';

  @override
  String get peopleConfirm => 'Add';

  @override
  String get peopleCancel => 'Back';

  @override
  String get peopleRemove => 'Remove';

  @override
  String peopleRemoveTitle(String name) {
    return 'Remove $name from your home?';
  }

  @override
  String peopleBorn(String year) {
    return 'born $year';
  }

  @override
  String get peopleExists => 'That name is already there.';

  @override
  String get peopleNotSaved => 'Not saved. Try again.';

  @override
  String get peopleRelationSpouse => 'Spouse';

  @override
  String get peopleRelationBrother => 'Brother';

  @override
  String get peopleRelationSister => 'Sister';

  @override
  String get peopleRelationGrandfather => 'Grandfather';

  @override
  String get peopleRelationGrandmother => 'Grandmother';

  @override
  String get alarmNoticeTitle => 'Zad alarm';

  @override
  String alarmNoticeBody(String time) {
    return 'Tap to set the alarm for $time';
  }

  @override
  String get navFourToday => 'Today';

  @override
  String get navFourFamily => 'Family';

  @override
  String get navFourHome => 'Home';

  @override
  String get navFourMoney => 'Money';

  @override
  String get navFourAskZad => 'Ask Zad';

  @override
  String get fdlSosTitle => 'Confirm emergency call';

  @override
  String get fdlSosBody => 'An instant alert will go to everyone in the family saying you need help. Sure?';

  @override
  String get fdlSosSend => 'Send the call';

  @override
  String fdlShareInviteText(String code, String link) {
    return 'Join my family on the Zad app!\nInvite code: $code\nOr open the link: $link';
  }

  @override
  String get fdlShareSubject => 'Share the invite';

  @override
  String get fdlInviteTitle => 'Invite new members';

  @override
  String get fdlMethodLink => 'Link';

  @override
  String get fdlMethodCode => 'Code';

  @override
  String get fdlScanToJoin => 'Scan the code to join:';

  @override
  String get fdlInviteLinkLabel => 'Invite link:';

  @override
  String get fdlInviteCodeLabel => 'Invite code:';

  @override
  String get fdlShareViaWhatsApp => 'Share via WhatsApp:';

  @override
  String get fdlAllApps => 'All apps';

  @override
  String fdlShareQrText(String link) {
    return 'Join my family on the Zad app! Scan the code: $link';
  }

  @override
  String fdlShareLinkText(String link) {
    return 'Join my family on the Zad app!\nInvite link: $link';
  }

  @override
  String fdlShareCodeText(String code) {
    return 'Join my family on the Zad app!\nInvite code: $code';
  }

  @override
  String get fdlAliasHint => 'e.g. Son Ahmed';

  @override
  String get fdlCodeHint => 'e.g. ZAD-1234';

  @override
  String get fdlPasteInvite => 'Paste an invite link or code';

  @override
  String get fdlChoreAddTitle => 'Add a new chore';

  @override
  String get fdlChoreHint => 'e.g. Tidy the room';

  @override
  String get fdlRewardLabel => 'Reward';

  @override
  String fdlRewardLabelCurrency(String currency) {
    return 'Reward ($currency)';
  }

  @override
  String get fdlAssignee => 'Assigned to:';

  @override
  String get fdlDueOptional => 'Due date (optional)';

  @override
  String get fdlGroceryTitle => 'Add it to shopping';

  @override
  String get fdlGroceryHint => 'e.g. milk';

  @override
  String get fdlRequestTitle => 'Request money or purchases';

  @override
  String get fdlRequestWhat => 'What do you want to buy?';

  @override
  String get fdlRequestAmount => 'Amount requested';

  @override
  String fdlRequestAmountCurrency(String currency) {
    return 'Amount requested ($currency)';
  }

  @override
  String get fdlRequestSend => 'Send the request';

  @override
  String fdlLimitBody(String name) {
    return 'Set the most $name can spend daily/weekly. Leave it empty to remove the limit.';
  }

  @override
  String fdlLimitDaily(String currency) {
    return 'Daily limit ($currency)';
  }

  @override
  String fdlLimitWeekly(String currency) {
    return 'Weekly limit ($currency)';
  }

  @override
  String get fdlClosingDayAfter => 'In two days';

  @override
  String get fdlClosingWeek => 'In a week';

  @override
  String get fdlClosingByMe => 'I will close it';

  @override
  String get fdlPollTitle => 'Family poll';

  @override
  String get fdlPollQuestion => 'Question';

  @override
  String fdlPollOption(int n) {
    return 'Option $n';
  }

  @override
  String get fdlPollAddOption => '+ Add an option';

  @override
  String get fdlPollCloses => 'When does it close?';

  @override
  String get fdlPollSend => 'Send the poll';

  @override
  String get prfMemorySubtitle => 'Zad learns from your spending and stock to help you — see what it learnt and delete anything';

  @override
  String get prfLogSubtitle => 'Everything Zad recorded or changed for you';

  @override
  String get prfAssistantAlertsTitle => 'Smart assistant alerts';

  @override
  String get prfAssistantAlertsSubtitle => 'Control the smart alerts';

  @override
  String get prfNewGoalTitle => 'New life goal';

  @override
  String get prfNewGoalSubtitle => 'Let Zad follow a saving goal or a habit with you';

  @override
  String get prfEditProfileTitle => 'Edit profile';

  @override
  String get prfEditProfileSubtitle => 'Name or nickname';

  @override
  String get prfFamilyTitle => 'Manage the family';

  @override
  String get prfFamilySubtitle => 'Members and permissions';

  @override
  String get prfRegionalTitle => 'Regional settings';

  @override
  String get prfRegionalSubtitle => 'Country and currency';

  @override
  String get prfSupportTitle => 'Support';

  @override
  String get prfSupportSubtitle => 'A complaint or a problem? Talk to the support team';

  @override
  String get prfTermsSubtitle => 'Usage and privacy policy';

  @override
  String get prfDeleteAccountTitle => 'Delete account';

  @override
  String get prfDeleteAccountSubtitle => 'Deleted after a 14-day grace period';

  @override
  String get prfBudgetTitle => 'Budget and payment methods';

  @override
  String get prfBudgetSubtitle => 'Monthly budget and bank link';

  @override
  String get prfStatementSubtitle => 'Import a CSV statement from the bank';

  @override
  String get prfAchievementsSubtitle => 'Your points and achievements from contributing prices';

  @override
  String get prfSignOut => 'Sign out';

  @override
  String get prfDeleteBody => 'We will close your account now, and after 14 days it and all its data are deleted for good. If you change your mind, sign in to the same account before then and you can restore it.';

  @override
  String get prfDeleteConfirm => 'Yes, delete the account';

  @override
  String get prfDeleteFailed => 'Could not delete the account. Check your connection and try again.';

  @override
  String get prfSaved => 'Changes saved';

  @override
  String get prfSaveFailed => 'Could not save the changes — check your connection and try again';

  @override
  String get prfEditNameTitle => 'Edit name';

  @override
  String get prfGoalName => 'Goal name';

  @override
  String get prfGoalMetricEg => 'How do we measure it? (e.g. 500 EGP a month)';

  @override
  String get prfGoalMetricSa => 'How do we measure it? (e.g. 500 SAR a month)';

  @override
  String get prfGoalDeadline => 'Due date (optional)';

  @override
  String get prfGoalDeadlineHint => 'e.g. 2026-12-31';

  @override
  String get prfGoalSave => 'Save';

  @override
  String get prfAliasLabel => 'Name / nickname';

  @override
  String get prfAliasHint => 'e.g. Dad';

  @override
  String get prfSaveChanges => 'Save changes';

  @override
  String get prfCurrency => 'Currency';

  @override
  String get prfCurrencyAuto => 'The currency follows the country you picked above';

  @override
  String prfChangeCountryTitle(String country) {
    return 'Change the country to $country?';
  }

  @override
  String prfCurrencyWillBe(String symbol, String code) {
    return 'The currency will become $code.';
  }

  @override
  String prfLimitConverted(String from, String to) {
    return 'Your monthly limit will change from $from to $to, and so will the category budgets.';
  }

  @override
  String get prfNoRate => 'I do not know the exchange rate, so your monthly limit stays at the same number — review it after the change.';

  @override
  String get prfChange => 'Change';

  @override
  String get prfKidsRelockTitle => 'Lock kids mode again';

  @override
  String get prfKidsRelockSubtitle => 'Puts the device back in kids mode';

  @override
  String get prfKidsEnterTitle => 'Switch to kids mode';

  @override
  String get prfKidsEnterSubtitle => 'For when you hand the device to your child for a while — leaving needs the PIN';

  @override
  String get psNoFamily => 'You have not joined any family yet.';

  @override
  String get psFamilyInviteCode => 'Family invite code';

  @override
  String get psKickFailed => 'Could not remove the member, please try again later.';

  @override
  String get psRoleFailed => 'Could not change the role, please try again later.';

  @override
  String get psPromoteAdmin => 'Promote to admin';

  @override
  String get psDemoteMember => 'Back to member';

  @override
  String get psSetChild => 'Set as child';

  @override
  String get psKickMember => 'Remove member';

  @override
  String get psBudgetPageTitle => 'Payment methods and budget';

  @override
  String get psCurrentMonthlyBudget => 'Current monthly budget';

  @override
  String get psDiagNoPermission => 'Permission is not granted — turn it on in the notification access settings';

  @override
  String get psDiagNotBound => 'The service is not bound — tap the rebind button';

  @override
  String get psDiagNoNotifs => 'The service is bound but no notifications reach it — try requestRebind';

  @override
  String get psDiagWaiting => 'Waiting for the test notification to reach the listener...';

  @override
  String get psDiagAllGood => 'Monitoring works end to end';

  @override
  String get psDiagFiltering => 'The listener caught it and filtering works';

  @override
  String get psDiagUnknown => 'Unknown state — try again';

  @override
  String psParseOk(String amount, String kind) {
    return 'Parsing worked ✓\nAmount: $amount\nMerchant: —\nType: $kind';
  }

  @override
  String get psKindCompleted => 'Completed transaction';

  @override
  String get psKindPending => 'Pending';

  @override
  String get psKindInfo => 'Information';

  @override
  String get psKindAmbiguous => 'Confirmed on the server';

  @override
  String get psKindOffer => 'An offer for its owner';

  @override
  String get psParseFail => 'Parsing failed — the sample message has no parser';

  @override
  String get psTest => 'Test';

  @override
  String get psBankReadTitle => 'The real state of the permissions — if one is withdrawn in system settings, you see it here at once';

  @override
  String get psRowReading => 'Reading service connection';

  @override
  String get psRowDeviceNotifs => 'Notifications reaching the device';

  @override
  String psLastConnected(String time) {
    return 'Last real connection: $time';
  }

  @override
  String get psNotConnectedYet => 'The service has not connected yet, even if the permission is on';

  @override
  String psLastSeen(String time) {
    return 'Last notification that reached the service: $time';
  }

  @override
  String get psNoneSeen => 'No notification has reached the service yet';

  @override
  String psLastParsed(int minutes) {
    return 'Last transaction read: $minutes min ago';
  }

  @override
  String get psNoneParsed => 'No transaction read yet';

  @override
  String get psTestNotifButton => 'Test — Zad test — sample transaction';

  @override
  String get psRejectedTitle => 'Latest rejected messages';

  @override
  String get psRejectedBody => 'If a bank or wallet is not being recorded, you will find the reason here (OTP, a pending message, or text that was not understood).';

  @override
  String psStatusOn(String label) {
    return '$label: working ✓';
  }

  @override
  String psStatusOff(String label) {
    return '$label: not working';
  }

  @override
  String get psVoiceTitle => 'Spoken notifications and doses';

  @override
  String get psVoiceDesc => 'Zad says medicine, prayer, shortages and appointments aloud, even with the app closed. Medicine and prayer stay quiet in your sleep hours.';

  @override
  String get psSayMedicineTitle => 'Say the medicine\'s name';

  @override
  String get psSayMedicineDesc => 'At dose time the phone says the name aloud. Off, it only says that it is medicine time.';

  @override
  String get psLowStockTitle => 'Low stock alerts';

  @override
  String get psLowStockDesc => 'Sends a notification when a staple product is about to run out';

  @override
  String get psOverBudgetTitle => 'Over-budget alerts';

  @override
  String get psOverBudgetDesc => 'An early warning when a large part of the budget is spent';

  @override
  String get psTasbihTitle => 'Tasbih reminder';

  @override
  String get psTasbihDesc => 'A gentle reminder at 5 pm if you have not done your tasbih today';

  @override
  String get psNapTitle => 'My Zad companion calls me when I am away';

  @override
  String get psNapDesc => 'One notification if you are away two days, and one more two days later — no more than once a day, never at night';

  @override
  String get psCareTitle => 'My Zad companion reminds me to feed and water it';

  @override
  String get psCareDesc => 'One notification when it is hungry or thirsty, pushed back each time you feed or water it — never at night';

  @override
  String get psSleepTitle => 'Zad learns my sleep times';

  @override
  String get psSleepDesc => 'From when the screen locks and unlocks at night, so it does not send alerts while you sleep. Only the bedtime and wake-up time are kept — not the moments themselves. Doses and emergencies stay as they are.';

  @override
  String get psSoundTitle => 'Alarm tone';

  @override
  String get psSoundDesc => 'Rings for medicine doses and suhoor, even when the phone is on silent. Other notifications use your phone settings.';

  @override
  String get psSoundDefault => 'Default sound';

  @override
  String ffLocationDisclosure(String asker) {
    return 'Zad will know when you enter or leave the places $asker sets (like school) — even with the app closed — and tell them if you leave during the hours they set. Your location is not sent all the time, and neither is your route. A notice stays visible as long as sharing is on, and you can stop it from «My family» at any time. On the next step choose «Allow all the time».';
  }

  @override
  String get ffServerFail => 'I could not reach the server. Try again.';

  @override
  String get ffShareTitle => 'Share when you come and go';

  @override
  String get ffAgreeContinue => 'I agree, continue';

  @override
  String get ffNeedAlways => 'Agreed, but location needs «Allow all the time» to work with the app closed.';

  @override
  String get ffAgreedZones => 'Agreed — it will work on the places they set.';

  @override
  String get ffAgreedOffline => 'Agreed. I will finish when the internet is back.';

  @override
  String get ffRequestsTitle => 'Follow requests';

  @override
  String get ffRequestsNote => 'Nobody sees anything without your yes, and you can cancel any time.';

  @override
  String get ffDeclined => 'OK, they will not see it.';

  @override
  String ffAccepted(String scope) {
    return 'Agreed — they can follow $scope.';
  }

  @override
  String get ffNo => 'No';

  @override
  String get ffYes => 'Agree';

  @override
  String get ffWhoFollows => 'Who follows you';

  @override
  String get ffFollowCancelled => 'Following was cancelled.';

  @override
  String get ffRequestSent => 'Request sent — you will see it when they agree.';

  @override
  String get ffRequestFailed => 'I could not send the request. Try again.';

  @override
  String get ffFollowing => 'Following';

  @override
  String get ffFollowLoadFailed => 'I could not load the following now.';

  @override
  String get ffFollowLoading => 'Loading what is shared…';

  @override
  String get ffStatusNone => 'Not requested';

  @override
  String get ffStatusPending => 'Waiting for their yes';

  @override
  String get ffStatusGranted => 'Agreed';

  @override
  String get ffStatusDeclined => 'Declined';

  @override
  String get ffStatusRevoked => 'Cancelled';

  @override
  String get ffAskFollow => 'Ask to follow';

  @override
  String get ffAskWhat => 'What do you want to follow?';

  @override
  String get ffAskLine => 'They get a request and choose. Nothing shows before their yes.';

  @override
  String get ffAskSend => 'Send the request';

  @override
  String get ffDoseMissed => 'missed';

  @override
  String get ffDoseDue => 'due';

  @override
  String ffNoSchedule(String name) {
    return '$name: no times';
  }

  @override
  String get ffMedsToday => 'Today\'s medicines';

  @override
  String get ffNoMeds => 'No medicines recorded.';

  @override
  String get ffSpend30 => 'Spending, last 30 days';

  @override
  String get ffTasksAppts => 'Chores and appointments';

  @override
  String get ffNoChoresOpen => 'No open chores';

  @override
  String ffChoresStillOpen(int n) {
    return '$n chores still open';
  }

  @override
  String ffChoresOpen(int n) {
    return '$n open chores';
  }

  @override
  String get ffLoadingShort => 'Loading…';

  @override
  String ffLateDoses(int n) {
    return ' — $n missed';
  }

  @override
  String get ffNoDosesToday => 'No doses today';

  @override
  String ffDosesCount(int taken, int total, String late) {
    return 'Doses: $taken of $total$late';
  }

  @override
  String ffSpent30(String amount) {
    return '30-day spending: $amount';
  }

  @override
  String ffZoneInside(String place) {
    return 'Inside $place';
  }

  @override
  String ffZoneLeft(String place) {
    return 'Left $place';
  }

  @override
  String ffZoneUnknown(String place) {
    return '$place: not yet';
  }

  @override
  String get ffNothingAgreed => 'Has not agreed to any following yet';

  @override
  String ffNotShared(String list) {
    return 'Not shared: $list';
  }

  @override
  String get ffReportTitle => 'Family report';

  @override
  String get ffReportLine => 'Only what each member agreed to share — the rest shows after their yes.';

  @override
  String get ffReportNobody => 'Nobody has joined the family yet. Send the invite code from «My family».';

  @override
  String get ffFamilyMember => 'A family member';

  @override
  String get ffWd0 => 'Sun';

  @override
  String get ffWd1 => 'Mon';

  @override
  String get ffWd2 => 'Tue';

  @override
  String get ffWd3 => 'Wed';

  @override
  String get ffWd4 => 'Thu';

  @override
  String get ffWd5 => 'Fri';

  @override
  String get ffWd6 => 'Sat';

  @override
  String get ffNoEntryYet => 'No entry or exit yet';

  @override
  String ffInsideSince(String day, String time) {
    return 'Inside since $day$time';
  }

  @override
  String ffLeftAt(String day, String time) {
    return 'Left $day$time';
  }

  @override
  String ffZoneSaved(String name) {
    return '«$name» saved — they will get a notification.';
  }

  @override
  String get ffZoneSaveFailed => 'I could not save the zone. Try again.';

  @override
  String ffZoneRemoved(String name) {
    return '«$name» removed.';
  }

  @override
  String get ffZoneRemoveFailed => 'I could not remove it. Try again.';

  @override
  String get ffPlaces => 'Places';

  @override
  String get ffNoZones => 'No zones yet. While you are at the school itself, tap «Add a zone».';

  @override
  String get ffRemoveZone => 'Remove the zone';

  @override
  String get ffAddZone => 'Add a zone';

  @override
  String get ffKindSchool => 'School';

  @override
  String get ffKindClub => 'Club';

  @override
  String get ffKindOther => 'Another place';

  @override
  String get ffNoLocation => 'I could not find your location. Turn location on and try again.';

  @override
  String get ffNewZone => 'New zone';

  @override
  String get ffNewZoneLine => 'You get an alert if they leave it on these days and hours. Outside them it is logged without an alert.';

  @override
  String get ffZoneName => 'Its name';

  @override
  String get ffZoneNameHint => 'Nile School';

  @override
  String get ffUseHere => 'Use the place I am at now';

  @override
  String get ffPlaceSet => 'Place set ✓ — tap again if you moved';

  @override
  String get ffMustBeThere => 'You must be at the place itself while you set it.';

  @override
  String get ffRadius => 'How far around it';

  @override
  String ffMeters(int r) {
    return '$r m';
  }

  @override
  String get ffAlertDays => 'Alert days';

  @override
  String get ffAlertHours => 'Alert hours';

  @override
  String ffFrom(String time) {
    return 'From $time';
  }

  @override
  String ffTo(String time) {
    return 'Until $time';
  }

  @override
  String get ffHoursOrder => 'The start hour must come before the end.';

  @override
  String get ffSaveZone => 'Save the zone';

  @override
  String get ffChatDisclosure => 'Zad will read only your messages in the family chat — not anyone else\'s who has not agreed — to understand household requests like «we need bread» and to answer if someone in the family asks about what was said. The messages go to an AI model (Google Gemini) to be understood. The whole family will see that you agreed, and you can stop any time from here.';

  @override
  String get ffChatReadTitle => 'Should Zad read your messages?';

  @override
  String get ffChatOn => 'OK — Zad will read your messages.';

  @override
  String get ffChatOff => 'Stopped — Zad will not read your messages.';

  @override
  String get ffChatNobody => 'Zad is not reading the chat messages';

  @override
  String ffChatReaders(String names) {
    return 'Zad is reading messages from: $names';
  }

  @override
  String get ffChatStop => 'Stop for my messages';

  @override
  String get ffChatStart => 'Let it read my messages';

  @override
  String get ffScopeSpending => 'Spending';

  @override
  String get ffScopeTasks => 'Chores and appointments';

  @override
  String get ffScopeLocation => 'Places (school…)';

  @override
  String get ffSep => ', ';

  @override
  String get camTitle => 'Smart scanner';

  @override
  String get camScanMedicine => 'Scan a medicine box';

  @override
  String get camScanInventory => 'Scan the pantry';

  @override
  String get camScanReceipt => 'Scan a receipt';

  @override
  String get camManualAdd => 'Add items by hand';

  @override
  String get camOk => 'OK';

  @override
  String get camStatusInitial => 'Take a photo of the fridge, the grocery bags or a receipt and the AI will read it!';

  @override
  String get camAnalyzingImage => 'Analysing the photo with AI...';

  @override
  String get camPermBlocked => 'Camera permission is blocked for good — open settings and turn it on so you can take photos';

  @override
  String get camPermNeeded => 'We need camera permission to scan. You can add by hand';

  @override
  String get camOpenFailed => 'Could not open the camera. Install a camera app or enter by hand';

  @override
  String get camAnalyzeError => 'Something went wrong during analysis. Try again';

  @override
  String camRecognized(String name) {
    return 'Recognised: $name';
  }

  @override
  String get camMedUnclear => 'Could not read the box clearly, please try a clearer angle';

  @override
  String camItemsExtracted(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items',
      one: '1 item',
    );
    return 'Found $_temp0! Review and confirm';
  }

  @override
  String get camNoItems => 'The AI did not find clear items. Try a closer photo or better light, or add them by hand';

  @override
  String camReceiptExtracted(String store) {
    return 'Read the $store receipt! Review and confirm';
  }

  @override
  String get camReceiptUnreadable => 'We could not read the receipt, please try a clearer photo';

  @override
  String get camAddCancelled => 'Adding was cancelled';

  @override
  String camInjecting(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items',
      one: '1 item',
    );
    return 'Adding $_temp0 to the pantry...';
  }

  @override
  String camInjected(String summary) {
    return 'Added: $summary';
  }

  @override
  String get camReceiptErrTitle => 'Could not read the receipt';

  @override
  String get camReceiptCancelled => 'The receipt was cancelled';

  @override
  String camSavedPharmacy(String store, String total) {
    return 'Receipt $store ($total) saved in the pharmacy!';
  }

  @override
  String camSavedHousehold(String store, String total) {
    return 'Receipt $store ($total) saved and the pantry updated!';
  }

  @override
  String camReceiptSummary(String store, String summary) {
    return 'Receipt $store: $summary';
  }

  @override
  String camSavedWithTotal(String store, String total) {
    return 'Receipt $store saved for $total and its items added to the pantry!';
  }

  @override
  String camReceiptSummaryTotal(String store, String total, String summary) {
    return 'Receipt $store ($total): $summary';
  }

  @override
  String camManualAdded(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n items',
      one: '1 item',
    );
    return 'Added $_temp0 by hand!';
  }

  @override
  String get camCapturedImage => 'The captured photo';

  @override
  String get camPromptCapture => 'Take a photo of the pantry or a receipt';

  @override
  String get camPromptAi => 'The AI will pull out the items automatically';

  @override
  String get camOpenSettings => 'Open the app settings';

  @override
  String get camConfirmInventory => 'Confirm the extracted items';

  @override
  String get camExtractedList => 'These items were found. You can review them before saving:';

  @override
  String get camInject => 'Add to the pantry';

  @override
  String get camSaveToPharmacy => 'Save to the pharmacy';

  @override
  String camExpiry(String date) {
    return 'Expiry date: $date';
  }

  @override
  String get camConfirmReceipt => 'Confirm the extracted receipt';

  @override
  String get camReviewItems => 'Review the items before recording them in spending and the pantry:';

  @override
  String get camReceiptTypeHint => 'Receipt type (Zad picked it, and you can change it):';

  @override
  String get camTypeGrocery => 'Supermarket';

  @override
  String get camTypeGeneral => 'General expenses';

  @override
  String get camLess => 'Decrease quantity';

  @override
  String get camMore => 'Increase quantity';

  @override
  String get camRegisterReceipt => 'Record the receipt';

  @override
  String get camAddAnother => 'Add another item';

  @override
  String camSaveCount(int n) {
    return 'Save ($n)';
  }

  @override
  String get camUnitPiece => 'Piece';

  @override
  String get camUnitCarton => 'Carton';

  @override
  String get camUnitBottle => 'Bottle';

  @override
  String get camCatVeg => 'Vegetables';

  @override
  String get camCatFruit => 'Fruit';

  @override
  String get camCatDairy => 'Dairy';

  @override
  String get camCatMeat => 'Meat';

  @override
  String get camCatGrocery => 'Groceries';

  @override
  String get camCatDrinks => 'Drinks';

  @override
  String get camCatCleaning => 'Cleaning';

  @override
  String get camCatCanned => 'Canned goods';

  @override
  String get camCatGeneral => 'General';

  @override
  String get settingsTimeZoneTitle => 'Time zone';

  @override
  String get settingsTimeZoneDefault => 'By account country';

  @override
  String get settingsTimeZoneDefaultOption => 'By account country (default)';

  @override
  String settingsTimeZoneDeviceNow(String device) {
    return 'Your phone\'s time zone now: $device';
  }

  @override
  String get emergencyCardTitle => 'Emergency card';

  @override
  String get emergencyBiometricReason => 'Open the emergency card';

  @override
  String get emergencyBiometricTitle => 'Lock the card with fingerprint or face';

  @override
  String get emergencyBiometricNote => 'Optional, only for you on this phone. The card still opens offline.';

  @override
  String get emergencyBiometricUnlock => 'Unlock the card';

  @override
  String get emergencyCardOpen => 'Open the emergency card';

  @override
  String emergencyCardAmbulance(String number) {
    return 'Call the ambulance $number';
  }

  @override
  String get emergencyCardAmbulanceNone => 'Call the ambulance in your country';

  @override
  String get emergencyCardConditions => 'Allergies and chronic conditions';

  @override
  String get emergencyCardMedicines => 'Medicines';

  @override
  String get emergencyCardNothing => 'Nothing recorded here yet';

  @override
  String get emergencyCardMe => 'Me';

  @override
  String emergencyCardOffline(String when) {
    return 'Offline. This is the last saved copy, updated $when';
  }

  @override
  String get emergencyCardUnavailable => 'Could not load the card and there is no saved copy. Call the ambulance.';

  @override
  String get emergencyCardPhoneEmergency => 'Call the emergency number';

  @override
  String get emergencyCardPhoneDoctor => 'Call the doctor';

  @override
  String get emergencyCardCondDiabetes => 'Diabetes';

  @override
  String get emergencyCardCondHypertension => 'Blood pressure';

  @override
  String get emergencyCardCondAllergy => 'Allergy';

  @override
  String get emergencyCardCondPregnancy => 'Pregnancy';

  @override
  String familyPersonMergeTitle(String a, String b) {
    return 'Same person? “$a” and “$b”';
  }

  @override
  String get familyPersonMergeYes => 'Merge';

  @override
  String get familyPersonMergeNo => 'Not the same';

  @override
  String ffAskLocation(String name) {
    return '$name wants to know when you arrive at or leave places they set (like school)';
  }

  @override
  String ffAskScope(String name, String scope) {
    return '$name wants to follow your $scope';
  }

  @override
  String marketName(String country) {
    String _temp0 = intl.Intl.selectLogic(
      country,
      {
        'SA': 'Saudi Arabia',
        'EG': 'Egypt',
        'AE': 'UAE',
        'KW': 'Kuwait',
        'QA': 'Qatar',
        'BH': 'Bahrain',
        'OM': 'Oman',
        'JO': 'Jordan',
        'LB': 'Lebanon',
        'IQ': 'Iraq',
        'SY': 'Syria',
        'YE': 'Yemen',
        'PS': 'Palestine',
        'LY': 'Libya',
        'SD': 'Sudan',
        'MA': 'Morocco',
        'TN': 'Tunisia',
        'DZ': 'Algeria',
        'TR': 'Türkiye',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String get ftbChoresTitle => 'Family chores';

  @override
  String ftbChoresDone(int done, int total) {
    return '$done/$total done';
  }

  @override
  String get ftbFilterPending => 'Upcoming';

  @override
  String get ftbFilterDone => 'Done';

  @override
  String get ftbNoChores => 'No chores';

  @override
  String get ftbNoChoresBody => 'Add a chore so the family can pitch in';

  @override
  String get ftbMembersHint => 'Tap a member to see their achievements';

  @override
  String get ftbDeleteFamilyButton => 'Delete the family and start over';

  @override
  String get ftbLeaveFamilyButton => 'Leave the family';

  @override
  String get ftbDeleteFamilyTitle => 'Delete the family for good';

  @override
  String get ftbLeaveFamilyTitle => 'Confirm leaving';

  @override
  String get ftbDeleteFamilyBody => 'You are the last member of this family. Deleting it erases the chat, the chores and all data for good, and you cannot undo it. You can create a new family afterwards.';

  @override
  String get ftbLeaveFamilyBody => 'You will lose access to the family chat, the chores and the shared balances. Are you sure you want to leave the family?';

  @override
  String get ftbDeleteConfirm => 'Delete for good';

  @override
  String get ftbLeaveConfirm => 'Leave';

  @override
  String get termsAppBar => 'Terms and conditions';

  @override
  String get termsTitle => 'Terms of use and user agreement';

  @override
  String get termsUpdated => 'Last updated: July 2026\n\nPlease read these terms of use carefully before you use the Zad app.';

  @override
  String get termsS1Title => '1. Acceptance of the terms';

  @override
  String get termsS1Body => 'By creating an account or using the Zad app, you agree to these terms. If you do not agree, please do not use the app.';

  @override
  String get termsS2Title => '2. Nature of the service — we are a tool, not a responsible party';

  @override
  String get termsS2Body => 'Zad is an organising and personal-assistance tool only. We provide software that helps you track, organise and view your own financial and household data. We do not manage your money, we do not make decisions on your behalf, we do not hold your funds, we do not process payments, and we do not act as a financial institution, a financial adviser or a fiduciary of any kind.\n\nEvery feature in the app — including budget management, expense tracking, receipt scanning, inventory tracking, subscription tracking, transaction detection through notifications, and any \"smart\" or \"AI-powered\" insight — exists only to help you organise information you already have or produce. We do not verify the accuracy of this information, we do not guarantee it, and we do not accept responsibility for it, nor for any action you take based on it.\n\nYou, and you alone, are responsible for:\n- every financial decision you make;\n- making sure that any data shown, calculated, detected or suggested by the app is accurate;\n- the results of relying on any automated feature, including insights or forecasts generated by AI or detection through notifications;\n- all outcomes relating to your budget, your spending, your savings or the running of your home, whether or not the information in the app was accurate.\n\nWe accept no responsibility or liability of any kind for the results of your use of the app. Your use of Zad does not create any advisory relationship, fiduciary duty or guarantee of any outcome between you and us. The app is offered purely as an organising and facilitating tool — how you use the information it shows is entirely your responsibility.';

  @override
  String get termsS3Title => '3. Privacy and data';

  @override
  String get termsS3Body => 'We respect your privacy. Your data is stored securely. We do not sell your personal financial data to any third party.';

  @override
  String get termsS4Title => '4. Third-party AI features — assistance only, not authoritative';

  @override
  String get termsS4Body => 'Some features (receipt scanning, spending forecasts, subscription detection, behavioural insights, meal suggestions, voice input) use third-party AI services to process data and generate suggestions. These outputs are offered as a convenience only, and must never be treated as accurate, complete, verified or authoritative. AI-generated content may be wrong, out of date or unsuitable for your situation.\n\nWe do not own or control the AI models used. We are not responsible for anything the AI generates, suggests, predicts or fails to detect. You must check any figure, category or recommendation yourself before you act on it. Relying on any AI output as financial guidance is entirely at your own risk.';

  @override
  String get termsS5Title => '5. Family sharing';

  @override
  String get termsS5Body => 'If you invite members of your family, you are responsible for their access to your household data.';

  @override
  String get termsS6Title => '6. Prohibited conduct';

  @override
  String get termsS6Body => 'You must not reverse-engineer or hack Zad, or use it for any illegal activity.';

  @override
  String get termsS7Title => '7. We provide the tool — you are responsible for the outcome';

  @override
  String get termsS7Body => 'We do not guarantee, and accept no responsibility for, the accuracy of any balance, expense category, subscription status, stock level, shortage alert or budget forecast shown in the app. Nor do we guarantee that automatic transaction detection will catch every transaction, or that it will always be right when it does.\n\nBy using Zad, you acknowledge that:\n- we are a passive information-organising tool, not an active party in your financial decisions;\n- any financial loss, missed payment, overspending, spoiled stock, family dispute or other negative outcome resulting from your use of, or reliance on, the app is your responsibility alone;\n- we will accept no responsibility, financial or otherwise, for these outcomes, to the fullest extent permitted by law.';

  @override
  String get rscUnreadableTitle => 'I couldn\'t read the receipt';

  @override
  String get rscUnreadableBody => 'Try a clearer photo — paper flat, good light, and the final total visible in the picture.';

  @override
  String get rscOfflineTitle => 'I couldn\'t reach the server';

  @override
  String get rscOfflineBody => 'You still have the photo. Try again when the internet is back.';

  @override
  String get edgeServerUnavailable => 'The server isn\'t available right now. Try again in a bit.';

  @override
  String get rscPickTitle => 'Photograph the receipt';

  @override
  String get rscPickBody => 'I\'ll read the store, the total and the items, and show them to you to check before I record anything.';

  @override
  String get rscOpenCamera => 'Open the camera';

  @override
  String get rscPickFromGallery => 'Choose from photos';

  @override
  String get rscPickHint => 'You can also pick a screenshot of a balance or salary notice, and I will offer to make it your budget.';

  @override
  String get rscScanAgain => 'Scan again';

  @override
  String get rscConfirmTitle => 'Check the receipt';

  @override
  String get rscNotPurchaseTitle => 'This isn\'t a purchase receipt';

  @override
  String get rscConfirmBody => 'Check the total and the category before you save. Nothing has been recorded yet.';

  @override
  String get rscNotPurchaseBody => 'This looks like a balance or salary screenshot, not something spent. I can make this figure your budget instead of recording it as an expense.';

  @override
  String rscDate(String date) {
    return 'Receipt date $date — it will be recorded on its own day and month.';
  }

  @override
  String get rscTotalLabel => 'Total';

  @override
  String get rscBalanceLabel => 'Balance';

  @override
  String get rscCategory => 'Category';

  @override
  String get rscPaidHow => 'How was it paid? (the receipt doesn\'t say)';

  @override
  String get rscPaid => 'Paid by';

  @override
  String get rscDeductTitle => 'Deduct the total from my balance';

  @override
  String get rscDeductHint => 'Turn it off if you paid cash and already deducted it; the items only go into the pantry.';

  @override
  String rscAddPantry(int n) {
    return 'Add the items to the pantry ($n)';
  }

  @override
  String get rscPantryHint => 'Items already there get a higher quantity, and those on the shopping list are ticked off.';

  @override
  String rscAddPharmacy(int n) {
    return 'Add the medicines to the pharmacy ($n)';
  }

  @override
  String get rscPharmacyHint => 'What you already have goes up by the pill, not the box, and new ones are recorded. Tap the count to change it.';

  @override
  String rscItemsReadOnly(int n) {
    return 'Items I read ($n) — for review only';
  }

  @override
  String get rscSavePantryOnly => 'Add to the pantry only';

  @override
  String get rscSaveExpense => 'Save as an expense';

  @override
  String get rscSaveAndPantry => 'Save and add to the pantry';

  @override
  String get rscSaveAndPharmacy => 'Save and add to the pharmacy';

  @override
  String get rscMakeBudget => 'Make it my budget';

  @override
  String get rscSavedQueued => 'The expense is recorded, and the items will go in as soon as the internet is back.';

  @override
  String rscIntakeNew(int n) {
    return '$n new';
  }

  @override
  String rscIntakeToppedUp(int n) {
    return '$n quantity increased';
  }

  @override
  String rscIntakeTicked(int n) {
    return '$n removed from the shopping list';
  }

  @override
  String rscIntakePillsUp(int n) {
    return '$n stock increased';
  }

  @override
  String rscIntakeUncounted(int n) {
    return '$n without a count, not added to';
  }

  @override
  String rscPantryDone(String parts) {
    return 'Expense recorded — pantry: $parts.';
  }

  @override
  String rscPharmacyDone(String parts) {
    return 'Expense recorded — pharmacy: $parts.';
  }

  @override
  String get rscPharmacyFailed => 'The expense was recorded, but not every medicine made it into the pharmacy. Check it from Home.';

  @override
  String get rscListSep => ', ';

  @override
  String rscAddsTo(String name) {
    return 'Adds to: $name';
  }

  @override
  String get rscNewInPharmacy => 'New in the pharmacy';

  @override
  String rscHowMany(String unit) {
    return 'How many $unit?';
  }

  @override
  String rscCountHint(String name) {
    return '$name — number of boxes × what is in one box.';
  }

  @override
  String get rscCancel => 'Cancel';

  @override
  String get rscOk => 'OK';

  @override
  String get rscWalletCard => 'Visa / card';

  @override
  String get rscWalletCash => 'Cash';

  @override
  String intSosFrom(String alias) {
    return 'Emergency call from $alias!';
  }

  @override
  String get intNoReply => 'Zad couldn\'t reply right now — try again.';

  @override
  String get intAnalysing => 'Zad is analysing...';

  @override
  String get intExplainAi => 'Explain with AI';

  @override
  String get intReportTitle => 'Generate the full AI report';

  @override
  String get intReportSubtitle => 'An instant, detailed analysis of all your transactions and spending through AI models';

  @override
  String get intShareReport => 'Share the report as PDF';

  @override
  String get intSaveFailed => 'Could not save the changes — check your connection and try again';

  @override
  String get intRetry => 'Try again';

  @override
  String get intRefreshReport => 'Refresh the report';

  @override
  String get intUpdateBalance => 'Update the balance';

  @override
  String get intFundLabel => 'Emergency fund balance';

  @override
  String get intCancel => 'Cancel';

  @override
  String get intSave => 'Save';

  @override
  String get intLevelCritical => 'Critical';

  @override
  String get intLevelLow => 'Low';

  @override
  String get intLevelHealthy => 'Healthy';

  @override
  String get intStressTitle => 'Financial resilience test';

  @override
  String get intStressQuestion => 'How many days could you hold out if your income stopped?';

  @override
  String get intStressNotEnough => 'Not enough expenses yet to calculate: I need at least 5 over a week.';

  @override
  String intCoverageDays(int days) {
    return '$days days of cover';
  }

  @override
  String intTargetDays(int days) {
    return 'Goal: $days days';
  }

  @override
  String get intUsingAvailable => 'Your available balance (you haven\'t set an emergency fund yet)';

  @override
  String get intFundBalance => 'Emergency fund balance';

  @override
  String get intDailyAvg => 'Average daily spending';

  @override
  String intSaveMonthly(String amount) {
    return 'Save $amount a month to reach the goal';
  }

  @override
  String bhDays(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String bhHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String get bhNever => 'Never';

  @override
  String get bhNow => 'Just now';

  @override
  String get bhReasonNoProactive => 'Zad is still getting to know you, and will start sending proactive alerts after a little use';

  @override
  String bhReasonSilent(String since) {
    return 'Zad has stopped sending proactive alerts for $since';
  }

  @override
  String bhReasonTasksBackedUp(int n) {
    return 'Stuck or late tasks: $n';
  }

  @override
  String bhReasonRunsFailing(int failed, int total) {
    return 'Failed runs: $failed of $total';
  }

  @override
  String bhReasonTasksFailed(int n) {
    return 'Tasks that failed: $n';
  }

  @override
  String bhReasonNotRetried(int n) {
    return 'Requests that were not retried: $n';
  }

  @override
  String bhReasonQuota(int percent) {
    return 'Chat use is close to the daily limit ($percent%) — replies may stop until tomorrow';
  }

  @override
  String get bhCannotSee => 'I couldn\'t read the brain\'s state right now. That doesn\'t mean everything is fine — it means I can\'t see.';

  @override
  String get bhTitle => 'Zad\'s brain health';

  @override
  String get bhRefresh => 'Refresh';

  @override
  String get bhCannotSeeTitle => 'Can\'t see the brain right now';

  @override
  String get bhTryAgain => 'Try again';

  @override
  String get bhActivity => 'Activity';

  @override
  String get bhLastProactive => 'Last proactive alert';

  @override
  String get bhRuns7 => 'Runs in the last 7 days';

  @override
  String get bhRunsFailed => 'Of which failed';

  @override
  String get bhInsights7 => 'Insights in the last 7 days';

  @override
  String get bhInsightsPending => 'Insights you haven\'t seen';

  @override
  String get bhLastFailureKind => 'Last failure type';

  @override
  String get bhFailProviderBusy => 'Provider busy';

  @override
  String get bhFailConfig => 'Configuration problem';

  @override
  String get bhFailUnknown => 'Unknown';

  @override
  String get bhTasksAndQueue => 'Tasks and queue';

  @override
  String get bhTasksBackedUp => 'Stuck or late tasks';

  @override
  String get bhTasksWaiting => 'Tasks waiting their turn';

  @override
  String get bhTasksFailed7 => 'Tasks that failed in the last 7 days';

  @override
  String get bhNotRetried => 'Requests not retried';

  @override
  String get bhChatUse => 'Chat use';

  @override
  String get bhRequests => 'Requests';

  @override
  String get bhReplySize => 'Reply size';

  @override
  String bhOfLimit(int used, int limit) {
    return '$used of $limit';
  }

  @override
  String get bhQuotaNote => 'This allowance is for chat replies only and resets every day at GMT — it has nothing to do with the work Zad does in the background';

  @override
  String get bhLearning => 'Learning';

  @override
  String get bhActiveGoals => 'Goals Zad is working on';

  @override
  String get bhDrift7 => 'Unexpected actions by Zad in the last 7 days';

  @override
  String get bhStatusHealthy => 'The brain is working fine';

  @override
  String get bhStatusQuiet => 'Something is worth a look';

  @override
  String get bhStatusStalled => 'The brain has stopped and needs attention';

  @override
  String get bhNoProblem => 'No problem detected. Zad works in the background and records every step.';

  @override
  String get memWait => 'Wait';

  @override
  String get memForgetTitle => 'Forget this note?';

  @override
  String get memForgetBody => 'Zad will not remember it in any future reply.';

  @override
  String get memForgetYes => 'Forget it';

  @override
  String get memForgotten => 'Forgotten';

  @override
  String get memClearTitle => 'Delete your outings?';

  @override
  String get memClearBody => 'This deletes every recorded outing (times, spending and stores). The expenses themselves are not deleted.';

  @override
  String get memClearYes => 'Delete them';

  @override
  String get memCleared => 'Your outings were deleted';

  @override
  String get memSaved => 'Saved';

  @override
  String get memTitle => 'What Zad knows about me';

  @override
  String get memStale => 'I couldn\'t fetch the latest copy — what you see is the last thing saved here.';

  @override
  String get memRemembers => 'What Zad remembers about you';

  @override
  String get memNoneTitle => 'No memories yet';

  @override
  String get memNoneBody => 'Zad will learn about you gradually from what you say and how you use the app.';

  @override
  String get memUnknown => 'Not known yet';

  @override
  String memPeople(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String memKids(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n children',
      one: '1 child',
    );
    return '$_temp0';
  }

  @override
  String memPayDay(int day) {
    return 'Day $day';
  }

  @override
  String get memWho => 'Who you are to Zad';

  @override
  String get memWhoSub => 'Zad talks to you on this basis — edit it as you like';

  @override
  String get memEdit => 'Edit';

  @override
  String get memLineName => 'What you like to be called';

  @override
  String get memLineGender => 'Gender';

  @override
  String get memLineRole => 'Your role at home';

  @override
  String get memLineAge => 'Age';

  @override
  String get memLineJob => 'Your work';

  @override
  String get memLinePay => 'Payday';

  @override
  String get memLineHome => 'Household';

  @override
  String get memLineCity => 'City';

  @override
  String get memLineDialect => 'Dialect';

  @override
  String get memDialectDefault => 'Like your country and the way you talk';

  @override
  String get memLineVoice => 'Zad\'s voice';

  @override
  String get memHabitsTitle => 'Your habits and movements';

  @override
  String get memHabitsSub => 'From your spending and outings — with no places or coordinates';

  @override
  String get memHabitsLearning => 'Still learning your habits — log your expenses and they will show up here.';

  @override
  String get memHabitWeekly => 'Your average weekly spending';

  @override
  String get memHabitTopCats => 'What you spend most on';

  @override
  String get memHabitBusyDay => 'The day you spend most';

  @override
  String get memHabitSubs => 'Your subscriptions per month';

  @override
  String get memHabitOutings30 => 'Your outings in the last 30 days';

  @override
  String memOutingsCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n outings',
      one: '1 outing',
    );
    return '$_temp0';
  }

  @override
  String get memHabitPerOuting => 'Average spend per outing';

  @override
  String get memHabitPlaces => 'Places you go most';

  @override
  String get memClearOutings => 'Delete my outings';

  @override
  String get memListSep => ', ';

  @override
  String memUntil(String date) {
    return 'Until $date';
  }

  @override
  String memConfirmedTimes(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Confirmed $n times',
      one: 'Confirmed once',
    );
    return '$_temp0';
  }

  @override
  String memAbout(String names) {
    return 'About: $names';
  }

  @override
  String get memForgetThis => 'Forget this';

  @override
  String memSince(String date) {
    return 'Since $date';
  }

  @override
  String memChanged(String date) {
    return 'Corrected $date';
  }

  @override
  String get memCorrectThis => 'Not right, correct it';

  @override
  String get memCorrectTitle => 'Correct this';

  @override
  String get memCorrectHint => 'What is right';

  @override
  String get memFreezeThis => 'Pin it';

  @override
  String get memUnfreezeThis => 'Unpin';

  @override
  String get memFrozenTag => 'Pinned';

  @override
  String get memCorrected => 'Corrected';

  @override
  String get memFrozenDone => 'Pinned. Zad will not change it on its own';

  @override
  String get memUnfrozenDone => 'Unpinned';

  @override
  String get modesBrokeTitle => 'Broke until month end?';

  @override
  String get modesBrokeSubtitle => 'Zad splits what you have over the days left and stops any purchase suggestions.';

  @override
  String get modesBrokeAction => 'Turn on emergency mode';

  @override
  String get modesEmergencyActive => 'Emergency mode is on';

  @override
  String get modesBrokePrompt => 'Tell me how much you have until month end and I will split it across the days.';

  @override
  String modesBrokeAllowance(String money, int days) {
    return 'Today\'s spending allowance: $money — $days days left.';
  }

  @override
  String get modesBrokeBannerHint => 'Purchase suggestions are paused; only recipes from what\'s at home. We\'ll get through this together.';

  @override
  String get modesHowMuchHave => 'How much do I have?';

  @override
  String get modesGotPaidEndMode => 'Got paid — end the mode';

  @override
  String get modesEmergencyTitle => 'Emergency mode';

  @override
  String modesBrokeDialogHint(int days) {
    return '$days days left. Enter what you actually have, or leave it empty and I will work it out from your balance.';
  }

  @override
  String get modesHowMuchMonthEnd => 'How much do you have until month end?';

  @override
  String get modesChallengeTitle => '30-day saving challenge';

  @override
  String get modesChallengeSubtitle => 'A daily cap, a streak of days, and Zad celebrates with you in its voice at every milestone.';

  @override
  String get modesStartChallenge => 'Start the challenge';

  @override
  String get modesStopChallenge => 'Stop the challenge';

  @override
  String modesChallengeDays(int days) {
    return '$days-day saving challenge';
  }

  @override
  String modesChallengeDayOf(int day, int total) {
    return 'Day $day of $total';
  }

  @override
  String modesShareText(int day, int days, int streak) {
    return 'I\'m on day $day of my $days-day saving challenge with Zad, and my streak is $streak days in a row! Want to take me on?';
  }

  @override
  String get modesShareChallenge => 'Share the challenge';

  @override
  String get modesStreak => 'in a row';

  @override
  String get modesDaysWon => 'days won';

  @override
  String get modesBestStreak => 'Longest streak';

  @override
  String modesSpentToday(String spent, String cap) {
    return 'Spent today: $spent of $cap';
  }

  @override
  String get modesCapSuggestion => 'I suggested a cap a bit lower than your average spending. Adjust it as you like.';

  @override
  String get modesCapSpecify => 'Set the most you will spend in a day.';

  @override
  String get modesDailyCap => 'Daily cap';

  @override
  String modesDaysChoice(int d) {
    return '$d days';
  }

  @override
  String get modesStopConfirmTitle => 'Stop the challenge?';

  @override
  String get modesStopConfirmBody => 'Your streak will end, but the days you have won will still count. You can start again whenever you like.';

  @override
  String get docScanNotClear => 'Not clear in the photo — fix it or remove it';

  @override
  String get docScanAsNeeded => 'As needed — no set times';

  @override
  String docScanTimesPerDay(int n) {
    return '$n times a day';
  }

  @override
  String docScanDurationDays(int d) {
    return 'for $d days';
  }

  @override
  String get docScanTimesNotWritten => 'Times not written — set them at the pharmacy';

  @override
  String get famSavRamadan => 'Ramadan';

  @override
  String get famSavEidAlFitr => 'Eid al-Fitr';

  @override
  String get famSavEidAlAdha => 'Eid al-Adha';

  @override
  String get famSavBackToSchool => 'Back to school';

  @override
  String get famSavErrClosed => 'This challenge has ended.';

  @override
  String get famSavErrNoAccount => 'This member has no account to record it on.';

  @override
  String get famSavErrRecord => 'Couldn\'t record it — try again.';

  @override
  String get famSavErrChallengeRecord => 'Couldn\'t record the challenge — try again.';

  @override
  String get famSavChallengeRewardAdded => 'Challenge complete! The reward was added to your balance.';

  @override
  String get famSavErrNet => 'Couldn\'t record it — check your connection.';

  @override
  String famSavSeasonChallengeTitle(String eventName, String badge) {
    return 'Challenge $eventName $badge';
  }

  @override
  String get famSavAdminRewardOnly => 'Only the family admin sets the reward.';

  @override
  String get famSavChallengesTitle => 'Family money challenges';

  @override
  String get famSavNewChallenge => 'New challenge';

  @override
  String get famSavNoActiveChallenges => 'No active challenges right now';

  @override
  String famSavBadgeSemantics(String title, String badge) {
    return '$title, badge: $badge';
  }

  @override
  String famSavEarnedBadge(String badge) {
    return 'Earned the $badge badge';
  }

  @override
  String get famSavFundDone => 'Challenge done!';

  @override
  String get famSavCompleteChallenge => 'Complete the challenge';

  @override
  String famSavProgress(String current, String target) {
    return '$current of $target';
  }

  @override
  String famSavReward(String amount) {
    return 'Reward: $amount';
  }

  @override
  String get famSavNewFund => 'New fund';

  @override
  String get famSavNameLabel => 'Fund name';

  @override
  String get famSavTargetLabel => 'Target amount';

  @override
  String get famSavLinkSeason => 'Link to an occasion (optional)';

  @override
  String get famSavAddAmount => 'Add amount';

  @override
  String get famSavAmount => 'Amount';

  @override
  String get famSavFundsTitle => 'Savings funds';

  @override
  String get famSavJoinFamily => 'Join a family to take part in challenges';

  @override
  String famSavSeasonOffer(String name) {
    return '$name challenge: save together, and whoever finishes it earns the badge';
  }

  @override
  String get famSavStartIt => 'Start it';

  @override
  String get famSavChallengeTitleLabel => 'Challenge title';

  @override
  String get famSavRewardLabel => 'Reward amount';

  @override
  String get famSavDurationDays => 'Duration in days';

  @override
  String get homeModeBody => 'Big icons, fewer steps, voice first.';

  @override
  String get homeModeCurrent => 'Standard';

  @override
  String get homeModeSimple => 'Simple';

  @override
  String get homeModeSuggestBody => 'Would you like a simpler look? Bigger icons, fewer steps, voice first.';

  @override
  String get homeModeSuggestTry => 'Try Simple';

  @override
  String get homeModeSuggestNo => 'No, thanks';

  @override
  String get homeGlanceTitle => 'Quick look';

  @override
  String get homeGlanceMoney => 'Money';

  @override
  String get homeGlanceHealth => 'Health';

  @override
  String get homeGlanceHouse => 'Home';

  @override
  String get homeGlanceLoading => 'Still loading...';

  @override
  String get homeGlanceUnknown => 'Not available now';

  @override
  String homeGlanceMoneyNeg(String amount) {
    return 'Reserved bills are $amount over what you have';
  }

  @override
  String homeGlanceMoneyLow(String amount) {
    return 'Only $amount left after reserved bills';
  }

  @override
  String homeGlanceMoneyOk(String amount) {
    return 'You have $amount';
  }

  @override
  String homeGlanceHealthMissed(int count) {
    return 'Missed doses: $count';
  }

  @override
  String get homeGlanceHealthOk => 'All doses on track';

  @override
  String homeGlanceHouseSome(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items running out or about to expire',
      one: '1 item running out or about to expire',
    );
    return '$_temp0';
  }

  @override
  String get homeGlanceHouseOk => 'Pantry is fine';

  @override
  String get goBubblePharmacy => 'Let\'s go to the pharmacy';

  @override
  String get goBubbleBudget => 'Let\'s go to the budget';

  @override
  String get goBubbleShopping => 'Let\'s go to the shopping list';

  @override
  String get goBubbleInventory => 'Let\'s go to the pantry';

  @override
  String get goBubbleRecipes => 'Let\'s go to Zad Chef';

  @override
  String get goBubbleSubscriptions => 'Let\'s go to subscriptions';

  @override
  String get goBubbleDocuments => 'Let\'s go to my documents';

  @override
  String get goBubbleInsights => 'Let\'s go to Zad insights';

  @override
  String get goBubbleDismiss => 'Dismiss';

  @override
  String get goBubbleBank => 'The bank channel stopped. Let\'s turn it back on';

  @override
  String get goBubbleBankAction => 'Turn on';

  @override
  String get goBubbleBattery => 'Exempt Zad from battery saving';

  @override
  String get deadLetterTitle => 'Not saved — try again';

  @override
  String get deadLetterRetry => 'Try again';

  @override
  String get deadLetterDiscard => 'Discard';

  @override
  String get staffMyTripsTitle => 'My trips';

  @override
  String get staffNoTrips => 'No trips right now.';

  @override
  String get staffTripDone => 'Done';

  @override
  String get staffTripReopen => 'Reopen';

  @override
  String get staffAdminTitle => 'Staff and trips';

  @override
  String get staffAddDriver => 'Add a driver';

  @override
  String get staffDriverLabel => 'Driver';

  @override
  String get staffMaidLabel => 'Helper';

  @override
  String get staffOtherLabel => 'Staff';

  @override
  String get staffNameLabel => 'Name (optional)';

  @override
  String get staffInviteTitle => 'Invite code';

  @override
  String staffInviteBody(String code) {
    return 'Give them this code. It works once, for 7 days: $code';
  }

  @override
  String staffUnclaimed(String code) {
    return 'Code not used yet: $code';
  }

  @override
  String get staffTripAdd => 'New trip';

  @override
  String get staffTripTitleLabel => 'Trip';

  @override
  String get staffTripPlaceLabel => 'Place (optional)';

  @override
  String get staffTripCancel => 'Cancel the trip';

  @override
  String get staffRemove => 'Remove from staff';

  @override
  String get staffClaimTitle => 'Have a code from a household?';

  @override
  String get staffClaimLabel => 'Staff code';

  @override
  String get staffClaimButton => 'Use the code';

  @override
  String get staffTripStatusCancelled => 'Cancelled';

  @override
  String get staffFailed => 'That did not work. Check the code or try again.';

  @override
  String get staffSave => 'Save';

  @override
  String get staffClose => 'OK';

  @override
  String get prayerModeAskBody => 'Turn on prayer mode? (prayer times, azkar and tasbih)';

  @override
  String get prayerModeAskYes => 'Yes, turn it on';

  @override
  String get prayerModeAskNo => 'Not now';

  @override
  String get settingsPrayerModeTitle => 'Prayer mode';

  @override
  String get settingsPrayerModeBody => 'Prayer times, azkar and tasbih. Turn it off any time.';

  @override
  String get prayerSalahPreBody => 'In 10 minutes';

  @override
  String get prayerLevelFullTitle => 'Sound at prayer time';

  @override
  String get prayerLevelFullHint => 'Without it the prayer alert appears silently, unless spoken alerts are on: then Zad says it at prayer time. Turn it on for a sound at prayer time, plus a quiet notice 10 minutes before (Fajr stays quiet)';

  @override
  String get councilTitle => 'Family council';

  @override
  String get councilNote => 'Everyone says what they think and the decision comes from all of us. Nobody sees who voted what.';

  @override
  String get councilOpen => 'Open a council';

  @override
  String get councilEmpty => 'No council is open right now.';

  @override
  String get councilTopicLabel => 'Question';

  @override
  String get councilTopicHint => 'For example: where do we go on the holiday?';

  @override
  String councilOptionLabel(int n) {
    return 'Option $n';
  }

  @override
  String get councilAddOption => 'Add an option';

  @override
  String get councilDomainLabel => 'Kind';

  @override
  String get councilDomainGeneral => 'General';

  @override
  String get councilDomainMoney => 'Money';

  @override
  String get councilDomainHealth => 'Health';

  @override
  String get councilDurationLabel => 'Time to decide';

  @override
  String councilDurationHours(int hours) {
    return '$hours h';
  }

  @override
  String get councilOpenAction => 'Open';

  @override
  String councilLeftDays(int n) {
    return '$n d left';
  }

  @override
  String councilLeftHours(int n) {
    return '$n h left';
  }

  @override
  String councilLeftMinutes(int n) {
    return '$n min left';
  }

  @override
  String get councilTimeUp => 'Time is up';

  @override
  String councilVoted(int voted, int members) {
    return '$voted of $members voted';
  }

  @override
  String get councilWant => 'I want it';

  @override
  String get councilOkay => 'Fine';

  @override
  String get councilNo => 'Not for me';

  @override
  String get councilVeto => 'Completely rejected';

  @override
  String get councilVetoClear => 'Take the rejection back';

  @override
  String councilMoreFor(String option) {
    return 'More choices for $option';
  }

  @override
  String councilChoiceSemantics(String option, String choice) {
    return '$option: $choice';
  }

  @override
  String get councilResolve => 'Decide';

  @override
  String councilDecided(String option) {
    return 'Decision: $option';
  }

  @override
  String get councilNoDecision => 'Closed without a decision';

  @override
  String get councilCancelled => 'Cancelled';

  @override
  String get councilGaveWay => 'Thank you for giving way. Your view comes first next time.';

  @override
  String get councilRateAsk => 'Did this decision work?';

  @override
  String get councilRateYes => 'Yes, it worked';

  @override
  String get councilRateNo => 'No, it did not';

  @override
  String get councilRatedYes => 'Noted: it worked.';

  @override
  String get councilRatedNo => 'Noted: it did not work.';

  @override
  String councilNeedVotes(int have, int need) {
    return 'More votes are needed: $have of $need. Wait for the rest of the family to vote.';
  }

  @override
  String get councilNeedVotesPlain => 'More votes are needed. Wait for the rest of the family to vote.';

  @override
  String get councilTie => 'It\'s a tie. Talk it over, and settle again if someone changes their mind.';

  @override
  String get councilNoAgreement => 'No option works for everyone. Open a new council with different options.';

  @override
  String get councilNotAllowed => 'You cannot decide this council.';

  @override
  String get councilClosed => 'This council is closed.';

  @override
  String get councilMinorVeto => 'Only adults can rule out a money or health option. You can say it doesn\'t suit you.';

  @override
  String get councilTooMany => 'There are many open councils. Decide one first.';

  @override
  String get councilBadTopic => 'Write the question in at least two characters.';

  @override
  String get councilBadOptions => 'Write at least two different options.';

  @override
  String get councilMinorNotAllowed => 'Money and health decisions are opened by adults.';

  @override
  String get councilFailed => 'That did not go through. Try again.';

  @override
  String get twoOkTitle => 'Two approvals for big spending';

  @override
  String get twoOkOff => 'Off. Any admin can approve alone.';

  @override
  String twoOkOn(String amount, String currency) {
    return 'From $amount $currency up, two admins must agree.';
  }

  @override
  String twoOkAmount(String currency) {
    return 'From amount ($currency)';
  }

  @override
  String get twoOkHelp => 'Purchase or allowance requests from this amount up wait for a second approval. One refusal is enough.';

  @override
  String get twoOkTurnOff => 'Turn the rule off';

  @override
  String get twoOkNeedAdmins => 'This rule needs two admins in the family.';

  @override
  String get twoOkAdminOnly => 'Only an admin can change this rule.';

  @override
  String get twoOkFailed => 'Couldn\'t change the rule. Try again.';

  @override
  String get twoOkWaiting => 'Your approval is saved. One more admin has to agree.';

  @override
  String get vaultTitle => 'Family vault';

  @override
  String get vaultMenuSubtitle => 'Documents and the emergency card, encrypted so only the family\'s adults can read them';

  @override
  String get vaultFailed => 'Couldn\'t open the vault. Check your connection and try again.';

  @override
  String get vaultRetry => 'Try again';

  @override
  String get vaultSetupTitle => 'A locked box for the family\'s adults';

  @override
  String get vaultSetupBody => 'Documents and the emergency card are encrypted on this phone before they leave it. Zad\'s servers keep only scrambled data and cannot read it.';

  @override
  String get vaultLossWarning => 'If every phone and the recovery code are lost, the content cannot be recovered by anyone, including us.';

  @override
  String get vaultCreate => 'Create the vault';

  @override
  String get vaultCodeTitle => 'Your recovery code';

  @override
  String get vaultCodeBody => 'Write this code down and keep it somewhere safe. It is shown only once. Another adult in the family needs it to open the vault on their phone.';

  @override
  String get vaultCodeSaved => 'I wrote the code down and saved it';

  @override
  String get vaultContinue => 'Continue';

  @override
  String get vaultJoinTitle => 'Open the family vault on this phone';

  @override
  String get vaultJoinBody => 'Enter the recovery code. It was shown once when the vault was created.';

  @override
  String get vaultCodeLabel => 'Recovery code';

  @override
  String get vaultOpen => 'Open';

  @override
  String get vaultWrongCode => 'That is not the family\'s recovery code. Check it and try again.';

  @override
  String get vaultJoinFailed => 'Couldn\'t reach the vault. Try again.';

  @override
  String get vaultEmpty => 'Nothing here yet. Add a document or the emergency card.';

  @override
  String get vaultOfflineNote => 'Showing the copy saved on this phone.';

  @override
  String get vaultAdd => 'Add';

  @override
  String get vaultItemTitle => 'Title';

  @override
  String get vaultItemBody => 'Details';

  @override
  String get vaultItemEmergency => 'This is the emergency card';

  @override
  String get vaultAddPhoto => 'Add a photo';

  @override
  String get vaultPhotoTooBig => 'That photo is too large. Pick a smaller one.';

  @override
  String get vaultSave => 'Save';

  @override
  String get vaultDelete => 'Delete';

  @override
  String get vaultSaveFailed => 'Couldn\'t save. Saving needs a connection.';

  @override
  String get vaultNewCode => 'Make a new recovery code';

  @override
  String get vaultNewCodeNote => 'The old code stops working.';

  @override
  String get vaultSignOutUnsaved => 'You haven\'t confirmed that you saved the family vault\'s recovery code. Signing out removes the vault\'s key from this phone, and without the code or another signed-in phone you can\'t open it again.';

  @override
  String get vaultSaveCopy => 'Save a copy in the family vault';

  @override
  String get vaultSaved => 'Saved in the family vault.';

  @override
  String get vaultNeedsOpen => 'Open the family vault first from your profile.';

  @override
  String get vaultEmergencyKind => 'Emergency card';

  @override
  String get acctMyDetails => 'My details';

  @override
  String get acctMyDetailsSub => 'Name, photo, family and goals';

  @override
  String get acctSubscription => 'Subscription and attempts';

  @override
  String get acctSubscriptionSub => 'Your plan, perks and attempts';

  @override
  String get acctNotifications => 'Notifications and permissions';

  @override
  String get acctNotificationsSub => 'Alarm and its tone, the apps Zad reads, and your places';

  @override
  String get acctGroupPhone => 'Zad on your phone';

  @override
  String get acctToneSub => 'Pick Zad\'s alarm tone and try it';

  @override
  String get acctAppsSub => 'Choose the apps Zad reads: Absher, pharmacy, offers, internet';

  @override
  String get acctPlacesTitle => 'Your places and street alerts';

  @override
  String get acctPlacesSub => 'Zad reminds you what home is missing when you are near a shop';

  @override
  String get acctPrivacy => 'Privacy and security';

  @override
  String get acctPrivacySub => 'What Zad knows, your data and deleting the account';

  @override
  String get acctKnow => 'Get to know Zad';

  @override
  String get acctKnowSub => 'Explainer video and tour';

  @override
  String get acctSettingsSub => 'Language, region, home style and more';

  @override
  String get acctGroupGoals => 'Goals and achievements';

  @override
  String get acctGroupAlerts => 'Alerts';

  @override
  String get acctGroupKnows => 'What Zad knows';

  @override
  String get acctGroupData => 'Your data';

  @override
  String get acctGroupLearn => 'Watch and learn';

  @override
  String get acctGroupHelp => 'Help';

  @override
  String get acctGroupApp => 'The app';

  @override
  String get acctAllSettings => 'All settings';

  @override
  String get voiceBargeInMicOn => 'Microphone is on: speak and Zad will stop';

  @override
  String get smartHomeChip => 'Devices';

  @override
  String get smartHomeTitle => 'Home devices';

  @override
  String get smartHomeIntro => 'Connect your own Home Assistant to control your devices while you are at home. The address and key stay on this phone only and never go to Zad\'s servers.';

  @override
  String get smartHomeAddressLabel => 'Home Assistant address';

  @override
  String get smartHomeAddressHint => 'Example: http://192.168.1.10:8123';

  @override
  String get smartHomeTokenLabel => 'Long-lived access token';

  @override
  String get smartHomeConnect => 'Connect';

  @override
  String get smartHomeConnecting => 'Connecting…';

  @override
  String get smartHomeErrAddress => 'That address is not accepted. Use https, or http only for an address inside your home (192.168…, 10… or a .local name).';

  @override
  String get smartHomeErrToken => 'The key was refused. Create a new long-lived access token from your Home Assistant profile.';

  @override
  String get smartHomeErrUnreachable => 'Cannot reach it. Make sure you are on your home network and the address is right.';

  @override
  String get smartHomeRetry => 'Try again';

  @override
  String get smartHomeDisconnect => 'Disconnect';

  @override
  String get smartHomeEmptyTitle => 'No devices';

  @override
  String get smartHomeEmptyBody => 'Your Home Assistant has no lights, switches, fans, climate, covers or locks.';

  @override
  String get smartHomeKindLight => 'Lights';

  @override
  String get smartHomeKindSwitch => 'Switches';

  @override
  String get smartHomeKindFan => 'Fans';

  @override
  String get smartHomeKindClimate => 'Climate';

  @override
  String get smartHomeKindCover => 'Covers';

  @override
  String get smartHomeKindLock => 'Locks';

  @override
  String get smartHomeStateOn => 'On';

  @override
  String get smartHomeStateOff => 'Off';

  @override
  String get smartHomeStateUnavailable => 'Unavailable';

  @override
  String get smartHomeLock => 'Lock';

  @override
  String get smartHomeUnlock => 'Unlock';

  @override
  String get smartHomeOpen => 'Open';

  @override
  String get smartHomeClose => 'Close';

  @override
  String smartHomeConfirmBody(String action, String name) {
    return 'You are about to «$action» «$name». Are you sure?';
  }

  @override
  String smartHomeNotConfirmed(String name) {
    return '«$name» did not respond; its state is unchanged.';
  }

  @override
  String smartHomeTarget(String temp) {
    return 'Target $temp°';
  }

  @override
  String get smartHomeTempUp => 'Raise temperature';

  @override
  String get smartHomeTempDown => 'Lower temperature';

  @override
  String get prfGoalMetricOther => 'How do we measure it? (e.g. 500 a month)';

  @override
  String get bankMarketUnverifiedNote => 'Reading bank messages has not been tested on your country\'s banks yet, so some messages may be missed.';

  @override
  String get familySendTitle => 'Send a message';

  @override
  String get familySendTo => 'To whom?';

  @override
  String get familySendToAll => 'The whole family';

  @override
  String get familySendHint => 'Write your message';

  @override
  String get familySendNote => 'The message shows in the family chat, for everyone in it.';

  @override
  String get familySendAction => 'Send';

  @override
  String get familySendDone => 'The message reached the family chat';

  @override
  String get familySendFailed => 'The message did not go. Check your connection and try again.';

  @override
  String get familyActivityTitle => 'What\'s happening';

  @override
  String get familyActivitySeeAll => 'See all';

  @override
  String familyActivityChoreDone(String name, String title) {
    return '$name finished \"$title\"';
  }

  @override
  String familyActivityMessage(String name, String text) {
    return '$name: $text';
  }

  @override
  String get familyActivityNow => 'now';

  @override
  String get familyNeedsTitle => 'The family needs you';

  @override
  String familyNeedsVotes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open votes waiting for you',
      one: '1 open vote waiting for you',
    );
    return '$_temp0';
  }

  @override
  String get familyGroupDaily => 'Family day';

  @override
  String get familyGroupHome => 'Home';

  @override
  String get familyGroupMoney => 'Money and kids';

  @override
  String get familyGroupManage => 'Manage';

  @override
  String get familyNoneInvite => 'Start your family and invite someone';

  @override
  String get familyNoneJoin => 'I have an invite code';

  @override
  String get budgetCardToday => 'Today';

  @override
  String get budgetCardSpent => 'Spent';

  @override
  String get budgetCardReserved => 'Reserved';

  @override
  String get budgetCardDaysLeft => 'Days left';

  @override
  String get budgetCardLog => 'Log expense';

  @override
  String get budgetCardDetails => 'Details';

  @override
  String get allSectionsTitle => 'All sections';

  @override
  String get sectionGroupMoney => 'Money';

  @override
  String get sectionGroupKitchen => 'Food';

  @override
  String get sectionGroupShopping => 'Shopping';

  @override
  String get sectionGroupHealth => 'Health';

  @override
  String get sectionGroupFamily => 'Family';

  @override
  String get sectionGroupHome => 'Home';

  @override
  String get sectionGroupCalm => 'Calm';

  @override
  String get sectionGroupZad => 'Zad and my account';

  @override
  String get sectionBankLink => 'Bank link';

  @override
  String get pantryStarterShelf => 'Or photograph your shelf';

  @override
  String get errandAccept => 'I\'ll do it';

  @override
  String get errandDecline => 'Can\'t';

  @override
  String get errandBought => 'Got it';

  @override
  String get errandApprove => 'Approve';

  @override
  String get errandReject => 'No';

  @override
  String get errandStWaiting => 'Waiting for an answer';

  @override
  String get errandStAccepted => 'On it';

  @override
  String get errandStAwaitApproval => 'Waiting for house budget approval';

  @override
  String get errandStDone => 'Done ✓';

  @override
  String get errandPlanDone => 'Done';

  @override
  String get errandPlanCant => 'Couldn\'t';

  @override
  String get errandStAgreed => 'Agreed, waiting for confirmation';

  @override
  String get errandStDeclined => 'Nobody could';

  @override
  String get errandStApprovalDeclined => 'House money was refused, pay yourself';

  @override
  String errandHeadroomLeft(String after, String currency, int days) {
    return 'After this, $after $currency is left for $days days';
  }

  @override
  String errandHeadroomLeftNoDays(String after, String currency) {
    return 'After this, $after $currency is left';
  }

  @override
  String errandHeadroomOver(String over, String currency) {
    return 'This is $over $currency more than what is available';
  }

  @override
  String errandApproveAsk(String who, String amount) {
    return '$who will pay $amount from the house budget';
  }

  @override
  String get errandAmount => 'Amount';

  @override
  String get errandItem => 'Item';

  @override
  String get errandOwn => 'From my pocket';

  @override
  String get errandHouse => 'From the house budget';

  @override
  String get errandSubmit => 'Confirm';

  @override
  String get errandFailed => 'Didn\'t work, try again';

  @override
  String get errandUnavailable => 'Can\'t find it';

  @override
  String get errandAltHint => 'Alternative (optional)';

  @override
  String get errandStAltProposed => 'Waiting on the answer to the alternative';

  @override
  String get errandStAltAccepted => 'Alternative accepted, on it';

  @override
  String get errandStUnavailable => 'Not available';

  @override
  String get errandStExpired => 'No answer, the request ended';

  @override
  String errandAltAsk(String alt) {
    return 'Found instead: $alt';
  }

  @override
  String get errandAltYes => 'OK';

  @override
  String get errandAltNo => 'No';

  @override
  String get errandErrAmount => 'Enter an amount above 0 and up to 1,000,000';

  @override
  String get errandErrItem => 'Enter the item name';

  @override
  String get errandErrNoHouseMoney => 'Nobody is in charge of house money, pay from your own';

  @override
  String get errandErrNotAccepted => 'The request isn\'t at a stage that allows this';

  @override
  String get errandErrMinor => 'Not available for children';

  @override
  String get errandErrStore => 'The purchase didn\'t go through, nothing was charged, try again';

  @override
  String get errandErrInvalid => 'Something is wrong with the details, check them';

  @override
  String get errandErrNotFound => 'The request is gone';

  @override
  String get errandErrOffline => 'No connection, try again';

  @override
  String get zadLookTitle => 'Zad look';

  @override
  String get zadLookCalm => 'Calm';

  @override
  String get zadLookLuxe => 'Luxe';

  @override
  String get zadLookLiving => 'Living home';

  @override
  String get savedCardTitle => 'Zad saved you this month';

  @override
  String get savedReasonCheaperPrice => 'Cheaper price found';

  @override
  String get savedReasonAvoidedWaste => 'Waste avoided';

  @override
  String get savedReasonCancelledSub => 'Subscription cancelled';

  @override
  String get savedReasonAvoidedDuplicate => 'Duplicate avoided';

  @override
  String get calendarDiscloseTitle => 'Let Zad read your calendar events?';

  @override
  String get calendarDiscloseReads => 'Zad reads the titles, times and places of your calendar events for the next 14 days, and nothing else.';

  @override
  String get calendarDiscloseSends => 'They are sent to Zad\'s server so it can remind you and spot clashes.';

  @override
  String get calendarDiscloseNotShared => 'They are not shared with anyone.';

  @override
  String get calendarDiscloseOff => 'You can switch it off any time; turning it off deletes what Zad copied.';

  @override
  String get permCalendarTitle => 'Calendar events';

  @override
  String get permCalendarWhy => 'So Zad can remind you of your events and warn you when two overlap.';

  @override
  String houseMapOnline(int count) {
    return '$count online';
  }

  @override
  String get houseMapNoneOnline => 'No one online';

  @override
  String get houseMapOpenFamily => 'Open family';

  @override
  String get houseMapTasbih => 'Tasbih';

  @override
  String houseNeedDoses(int count) {
    return 'Doses due: $count';
  }

  @override
  String houseNeedKitchen(int count) {
    return 'Kitchen is short: $count';
  }

  @override
  String houseNeedShopping(int count) {
    return 'Things to buy: $count';
  }

  @override
  String get houseNeedBudget => 'Set the home budget';

  @override
  String get houseNeedGo => 'Take a look';

  @override
  String get houseMapNeedSomething => 'Need something?';

  @override
  String get houseMapAllGood => 'All good';

  @override
  String houseMapMissing(int count) {
    return '$count missing';
  }

  @override
  String houseMapItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String houseMapDoses(int count) {
    return '$count doses';
  }

  @override
  String get houseMapNoDoseNow => 'No dose now';

  @override
  String get houseMapSetBudget => 'Set budget';

  @override
  String get houseMapOpenGarage => 'Open garage';

  @override
  String get houseMapOffice => 'Office';

  @override
  String get houseMapLivingRoom => 'Living room';

  @override
  String get houseMapHealth => 'Health';

  @override
  String get houseMapKitchen => 'Kitchen';

  @override
  String get houseMapShopping => 'Shopping';

  @override
  String get houseMapGarage => 'Garage';

  @override
  String get houseMapGarden => 'Garden';

  @override
  String get homeSectionsTitle => 'Zad sections';

  @override
  String get homeMostUsed => 'Used most';

  @override
  String get learnedConfirm => 'Right, record it';

  @override
  String get learnedReject => 'No, wrong';

  @override
  String get learnedAnswerFailed => 'Your answer was not saved. Try again.';

  @override
  String get familyAskSomeone => 'Ask someone';

  @override
  String get familyAskStarter => 'We need milk, can someone bring it on the way home';

  @override
  String get familyRotateCode => 'Change the family code';

  @override
  String get familyRotateCodeBody => 'The old code and its link stop working. Current members are not affected.';

  @override
  String get familyRotateCodeDone => 'The code changed. Share the new one from the invite.';

  @override
  String get familyRotateCodeFailed => 'The code did not change. Try again.';

  @override
  String get trashTitle => 'Deleted items';

  @override
  String get trashNote => 'Anything deleted stays here for 30 days.';

  @override
  String get trashEmpty => 'Nothing was deleted in the last 30 days.';

  @override
  String get trashRestore => 'Restore';

  @override
  String get trashRestored => 'Restored.';

  @override
  String get trashRestoreFailed => 'It was not restored. Try again.';

  @override
  String trashKind(String table) {
    String _temp0 = intl.Intl.selectLogic(
      table,
      {
        'zad_transactions': 'Transaction',
        'zad_inventory': 'Pantry item',
        'zad_pharmacy_items': 'Medicine',
        'zad_shopping_list': 'Shopping item',
        'zad_subscriptions': 'Subscription',
        'zad_debts': 'Debt',
        'zad_obligations': 'Bill',
        'zad_maintenance_items': 'Maintenance',
        'zad_documents': 'Document',
        'zad_appointments': 'Appointment',
        'zad_category_budgets': 'Category budget',
        'other': 'Item',
      },
    );
    return '$_temp0';
  }

  @override
  String get weekCardTitle => 'My week with Zad';

  @override
  String weekLess(int pct) {
    return 'Spent $pct% less than last week';
  }

  @override
  String weekMore(int pct) {
    return 'Spent $pct% more than last week';
  }

  @override
  String get weekSame => 'Same spending as last week';

  @override
  String get weekFirst => 'First week with Zad';

  @override
  String weekTop(String category) {
    return 'Most spent on: $category';
  }

  @override
  String get weekShare => 'Share your week';

  @override
  String get houseMoneyTitle => 'Who pays from house money';

  @override
  String get houseMoneyNote => 'When someone finishes an errand, only these people can charge it to the house money.';

  @override
  String get houseMoneySaved => 'Saved.';

  @override
  String get houseMoneyFailed => 'Not saved. Try again.';

  @override
  String get itemPrefTitle => 'Your home’s brands';

  @override
  String get itemPrefEmpty => 'Nothing yet. Tell Zad, for example: “We buy Juhayna milk.”';

  @override
  String itemPrefLine(String kind, String item, String brand) {
    String _temp0 = intl.Intl.selectLogic(
      kind,
      {
        'preferred_brand': '$item: you buy $brand',
        'rejected_brand': '$item: not $brand',
        'other': '$item: a one-time buy',
      },
    );
    return '$_temp0';
  }

  @override
  String get itemPrefClear => 'Remove';

  @override
  String get itemPrefCleared => 'Removed.';

  @override
  String get itemPrefClearFailed => 'Not removed. Try again.';

  @override
  String get txCatGrocery => 'Groceries';

  @override
  String get txCatRestaurants => 'Restaurants';

  @override
  String get txCatTransport => 'Transport';

  @override
  String get txCatFuel => 'Fuel';

  @override
  String get txCatBills => 'Bills';

  @override
  String get txCatSubscriptions => 'Subscriptions';

  @override
  String get txCatHealth => 'Health';

  @override
  String get txCatEducation => 'Education';

  @override
  String get txCatFun => 'Entertainment';

  @override
  String get txCatClothes => 'Clothes';

  @override
  String get txCatInstallments => 'Instalments';

  @override
  String get txCatOther => 'Other';

  @override
  String get txCatIncome => 'Income';

  @override
  String get phUnitTablet => 'tablet';

  @override
  String get phUnitCapsule => 'capsule';

  @override
  String get phUnitMl => 'ml';

  @override
  String get phUnitSpray => 'spray';

  @override
  String get phUnitDrop => 'drop';

  @override
  String get phUnitCream => 'cream';

  @override
  String get phUnitSachet => 'sachet';

  @override
  String get phUnitAmpoule => 'ampoule';

  @override
  String get phUnitBox => 'box';

  @override
  String get petStageSeed => 'Seed';

  @override
  String get petStageSprout => 'Sprout';

  @override
  String get petStageLittle => 'Little one';

  @override
  String get petStageCompanion => 'Companion';

  @override
  String get petStageSage => 'Sage';

  @override
  String get petStageSeedLine => 'Still in its shell, with big eyes.';

  @override
  String get petStageSproutLine => 'Out of the shell, with two little hands.';

  @override
  String get petStageLittleLine => 'It has feet now and can wear everything.';

  @override
  String get petStageCompanionLine => 'A soft light around it, and it dances when you are happy.';

  @override
  String get petStageSageLine => 'A gold halo, with stars circling it.';

  @override
  String get petMoodIdle => 'calm';

  @override
  String get petMoodListening => 'listening';

  @override
  String get petMoodFocused => 'thinking';

  @override
  String get petMoodSpeaking => 'speaking';

  @override
  String get petMoodHappy => 'happy';

  @override
  String get petMoodAlert => 'alert';

  @override
  String get petMoodCelebrating => 'celebrating';

  @override
  String get petMoodSad => 'sad';

  @override
  String get petMoodHungry => 'hungry';

  @override
  String get petMoodThirsty => 'thirsty';

  @override
  String get petMoodSleepy => 'sleepy';

  @override
  String get petLoggedFull => 'Saved ✓ but I am already full';

  @override
  String get petLoggedYum => 'Saved ✓ Yum!';

  @override
  String petCareSemantics(String name, String mood) {
    return '$name — $mood. Tap to feed it and give it water';
  }

  @override
  String petCareStreak(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days of care',
      one: '1 day of care',
    );
    return '$_temp0';
  }

  @override
  String get petMeterFood => 'Food';

  @override
  String get petMeterWater => 'Water';

  @override
  String get petMeterJoy => 'Happiness';

  @override
  String petPatHint(String name) {
    return 'Tap $name to pat it';
  }

  @override
  String get petFeed => 'Feed';

  @override
  String get petWater => 'Give water';

  @override
  String get petStudio => 'Companion studio';

  @override
  String get petMissedYou => 'I missed you!';

  @override
  String petWasAsleep(String name) {
    return '$name was asleep, waiting for you…';
  }

  @override
  String petWelcomeSeeds(int n) {
    return 'I brought you $n seeds for coming back. Let’s go on together!';
  }

  @override
  String get petGoOn => 'Let’s go on together!';

  @override
  String petAwayDays(int n) {
    return 'You were away $n days, so it fell asleep under the blanket. Tap it to wake it.';
  }

  @override
  String get petTapWake => 'Tap it to wake it.';

  @override
  String get petLetsGo => 'Let’s go';

  @override
  String get petWakeUp => 'Wake it';

  @override
  String petGrew(String name, String stage) {
    return '$name grew! Now: $stage';
  }

  @override
  String petChanging(String name) {
    return '$name is changing…';
  }

  @override
  String petLevel(int n) {
    return 'Level $n!';
  }

  @override
  String get petWait => 'Wait… something is happening!';

  @override
  String petLevelBody(String name) {
    return 'Everything you logged helped $name grow.';
  }

  @override
  String get petWow => 'Wonderful!';

  @override
  String get alarmSetCta => 'Set an alarm';

  @override
  String get alarmLabelTitle => 'What is the alarm for?';

  @override
  String get alarmLabelHint => 'For example: Fajr prayer';

  @override
  String alarmSetDone(String time) {
    return 'Alarm set for $time in your clock app.';
  }

  @override
  String get alarmSetFailed => 'Could not set the alarm. Set it from your clock app.';

  @override
  String get scanOpenCamera => 'Open the camera';

  @override
  String get scanFromGallery => 'Choose from photos';

  @override
  String get scanAgain => 'Take another photo';

  @override
  String get scanOtherPhoto => 'Choose another photo';

  @override
  String get docScanRxUnreadable => 'I couldn\'t read the prescription';

  @override
  String get docScanTableUnreadable => 'I couldn\'t read the timetable';

  @override
  String get docScanUnreadableHint => 'Photograph the whole page up close, with no glare and in good light.';

  @override
  String get docScanFailed => 'I couldn\'t finish';

  @override
  String get docScanFailedHint => 'The connection or the server — try again in a little while.';

  @override
  String get docScanRxTitle => 'Photograph the prescription';

  @override
  String get docScanTableTitle => 'Photograph the timetable';

  @override
  String get docScanRxLine => 'I\'ll copy the medicines and doses exactly as written, and you check them before they go into the pharmacy with their times.';

  @override
  String get docScanTableLine => 'I\'ll read the days and lessons, and you check them before I save — then each evening I remind you about tomorrow\'s bag.';

  @override
  String get docScanReading => 'Reading the page…';

  @override
  String docScanRxFound(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Found $n medicines',
      one: 'Found 1 medicine',
    );
    return '$_temp0';
  }

  @override
  String get docScanRxNote => 'Zad only copies what the prescription says — check the doses and times with your pharmacist or doctor.';

  @override
  String get docScanRxWho => 'Who is the prescription for?';

  @override
  String docScanRxWhoPrinted(String name) {
    return 'It says: $name — empty = you';
  }

  @override
  String get docScanRxWhoEmpty => 'Empty = you';

  @override
  String docScanRxSave(int n) {
    return 'Add to the pharmacy ($n)';
  }

  @override
  String docScanTableFound(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'A $n-day timetable',
      one: 'A 1-day timetable',
    );
    return '$_temp0';
  }

  @override
  String get docScanTableWho => 'Whose timetable is this?';

  @override
  String docScanTableClass(String name) {
    return 'Class $name';
  }

  @override
  String get docScanChildName => 'The child\'s name';

  @override
  String get docScanNameFirst => 'Write the name first';

  @override
  String docScanTableSave(String name) {
    return 'Save $name\'s timetable';
  }

  @override
  String docScanRxSaved(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n medicines went into the pharmacy with their times.',
      one: '1 medicine went into the pharmacy with its times.',
    );
    return '$_temp0';
  }

  @override
  String get docScanRxNotSaved => 'Nothing was added — check the pharmacy and add it by hand.';

  @override
  String docScanTableSaved(int n) {
    return 'Timetable saved ($n lessons) — I\'ll remind you about tomorrow\'s bag in the evening.';
  }

  @override
  String get docScanTableNotSaved => 'The timetable was not saved — try again.';

  @override
  String get photoScanNoItems => 'I found no items in the photo';

  @override
  String get photoScanBoxUnreadable => 'I couldn\'t read the box';

  @override
  String get photoScanNoItemsHint => 'Get closer, with the items and their labels in view and good light.';

  @override
  String get photoScanBoxHint => 'Photograph the side with the medicine\'s name, up close and with no glare.';

  @override
  String get photoScanNoServer => 'I couldn\'t reach the server';

  @override
  String get photoScanNoServerHint => 'Try again when you\'re back online.';

  @override
  String get photoScanPantryTitle => 'Photograph the pantry';

  @override
  String get photoScanBoxTitle => 'Photograph the medicine box';

  @override
  String get photoScanPantryLine => 'The shelf, the fridge or the shopping bags — I\'ll read the items and amounts, and you choose before they go into the pantry.';

  @override
  String get photoScanBoxLine => 'I\'ll read the name, count, dose and expiry, and open the form filled in for you to check before saving.';

  @override
  String get photoScanReading => 'Reading the photo…';

  @override
  String photoScanFound(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Found $n items',
      one: 'Found 1 item',
    );
    return '$_temp0';
  }

  @override
  String get photoScanFoundLine => 'Untick anything wrong. What you already have goes up, and what\'s on the shopping list comes off it.';

  @override
  String photoScanSave(int n) {
    return 'Add to the pantry ($n)';
  }

  @override
  String get photoScanPartial => 'Not every item went into the pantry — check it and add what is missing by hand.';

  @override
  String photoScanAdded(int n) {
    return '$n new';
  }

  @override
  String photoScanTopped(int n) {
    return '$n topped up';
  }

  @override
  String photoScanTicked(int n) {
    return '$n off the shopping list';
  }

  @override
  String photoScanDone(String what) {
    return 'Pantry: $what.';
  }

  @override
  String docStatusExpired(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Expired $n days ago',
      one: 'Expired 1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get docStatusToday => 'Expires today';

  @override
  String docStatusIn(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'In $n days',
      one: 'In 1 day',
    );
    return '$_temp0';
  }

  @override
  String get docStatusValid => 'Valid';

  @override
  String get docExpiry => 'Expiry date';

  @override
  String get docAddTitle => 'Add a document';

  @override
  String get docEditTitle => 'Edit the document';

  @override
  String get docName => 'Document name';

  @override
  String get docNameHint => 'Club card';

  @override
  String get docWhose => 'Whose is it?';

  @override
  String get docWhoseHint => 'Empty if it is yours';

  @override
  String docExpiresOn(String date) {
    return 'Expires $date';
  }

  @override
  String get docMissingBoth => 'Write the document name and pick its expiry date.';

  @override
  String get docMissingDate => 'Pick the expiry date.';

  @override
  String get maintAddTitle => 'Add an appliance';

  @override
  String get maintName => 'Appliance name';

  @override
  String get maintBought => 'Bought on (YYYY-MM-DD)';

  @override
  String get maintWarrantyDate => 'Warranty ends (YYYY-MM-DD)';

  @override
  String get maintEvery => 'Service every (days)';

  @override
  String maintCost(String currency) {
    return 'Amount ($currency)';
  }

  @override
  String get maintCategory => 'Category';

  @override
  String maintCat(String cat) {
    String _temp0 = intl.Intl.selectLogic(
      cat,
      {
        'ac': 'Air conditioner',
        'heater': 'Water heater',
        'washer': 'Washing machine',
        'car': 'Car',
        'filter': 'Water filter',
        'other': 'General',
      },
    );
    return '$_temp0';
  }

  @override
  String techCallNumber(String phone) {
    return 'Call $phone';
  }

  @override
  String get techLoadFailed => 'I couldn\'t load the list';

  @override
  String get techLoadFailedHint => 'Check your connection and open it again.';

  @override
  String get techEmpty => 'No technicians yet';

  @override
  String get techEmptyHint => 'Add the plumber and electrician you trust — in an emergency they are one tap away from the chat.';

  @override
  String techCall(String name) {
    return 'Call $name';
  }

  @override
  String get techAdd => 'Add a technician';

  @override
  String get techSaveFailed => 'Not saved — this number may already be on the list. Try again.';

  @override
  String get techNew => 'New technician';

  @override
  String get techName => 'Name';

  @override
  String get techPhone => 'Phone number';

  @override
  String get techNote => 'Note (optional)';

  @override
  String get techNoteHint => 'Comes in the evening, good with water heaters…';

  @override
  String techTrade(String trade) {
    String _temp0 = intl.Intl.selectLogic(
      trade,
      {
        'plumber': 'Plumber',
        'electrician': 'Electrician',
        'gas': 'Gas technician',
        'ac': 'Air conditioning',
        'carpenter': 'Carpenter',
        'locksmith': 'Locksmith',
        'appliances': 'Appliances',
        'other': 'Other',
      },
    );
    return '$_temp0';
  }

  @override
  String get gasSafetyLine => 'Smell gas? Close the valve, open the windows and do not switch any electricity on or off — then call.';

  @override
  String docKind(String kind) {
    String _temp0 = intl.Intl.selectLogic(
      kind,
      {
        'passport': 'Passport',
        'national_id': 'National ID',
        'residence': 'Residence permit',
        'driving_license': 'Driving licence',
        'vehicle_license': 'Car licence',
        'other': 'Another document',
      },
    );
    return '$_temp0';
  }

  @override
  String get bankCardAskTitle => 'Let Zad read bank messages';

  @override
  String get bankCardAskBody => 'Once you let Zad see notifications, it logs your spending from bank messages without you typing. Zad only reads the notification — it never sends or writes messages.';

  @override
  String get bankCardOpenSettings => 'Open settings';

  @override
  String get bankCardStalledTitle => 'Zad stopped seeing bank messages';

  @override
  String get bankCardStalledBody => 'No notification has arrived for two days or more, so Android stopped the service. Switch Zad off and on again in settings, and spending will log itself again.';

  @override
  String get bankCardRecheck => 'Check again';

  @override
  String get bankKeepAlways => 'Keep Zad running';

  @override
  String get bankKeepTitle => 'Keep Zad running';

  @override
  String get bankGuideTitle => 'Turn on bank notification reading';

  @override
  String get bankGuideIntro => 'Zad reads the bank notification to log your spending by itself. Android lets no app ask for this permission, so you turn it on by hand, once.';

  @override
  String get bankGuideStep1 => 'Open notification access and tap \"Zad\"';

  @override
  String get bankGuideStep1Restricted => 'If you see \"Restricted setting\" or the switch is grey, tap \"OK\" and go on to step 2.';

  @override
  String get bankGuideStep1Plain => 'Switch on Zad in the list, then come back here.';

  @override
  String get bankGuideOpenAccess => 'Open the permission';

  @override
  String get bankGuideStep2 => 'Allow restricted settings';

  @override
  String get bankGuideStep2Body => 'In \"App info\" tap ⋮ at the top, choose \"Allow restricted settings\" and confirm with your PIN. This step is needed because Zad was installed from a file, not the store.';

  @override
  String get bankGuideOpenInfo => 'Open app info';

  @override
  String get bankGuideStep3 => 'Go back to the permission and switch it on';

  @override
  String get bankGuideStep3Body => 'The switch works now. Switch on Zad in the list, then come back here.';

  @override
  String get bankGuideOnlyReads => 'Zad only reads the notification to log the expense — it sends and writes nothing.';

  @override
  String get bankGuideSketch => 'A drawing of the app info screen with the ⋮ menu open on \"Allow restricted settings\"';

  @override
  String get bankGuideAppInfo => 'App info';

  @override
  String get bankGuideMenuUninstall => 'Uninstall for all users';

  @override
  String get bankGuideMenuAllow => 'Allow restricted settings';

  @override
  String get bankBatteryTitle => 'So reading does not stop by itself';

  @override
  String get bankBatteryBody => 'Xiaomi, Oppo, Realme and Samsung phones close apps and take the permission back to save battery. In \"App info > Battery\" choose \"Unrestricted\", and switch on \"Autostart\" if it is there.';

  @override
  String get bankGuideDone => 'Done, Zad reads bank notifications now';

  @override
  String get bankGuideDoneBody => 'Every charge or deposit is logged by itself, and Zad asks when it is not sure.';

  @override
  String get bankGuideBack => 'Back';

  @override
  String get stuckTitle => 'A notification did not reach Zad';

  @override
  String stuckWithAmount(String amount, String title) {
    return 'A notification for $amount ($title) arrived but could not be delivered. Record it?';
  }

  @override
  String stuckNoAmount(String title) {
    return 'A notification ($title) arrived with no amount we could read. Check it and add it by hand if it is a transaction.';
  }

  @override
  String get affAltTitle => 'Suggestion: an alternative from Amazon';

  @override
  String affClicks(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Zad counted $n taps on Amazon suggestions',
      one: 'Zad counted 1 tap on Amazon suggestions',
    );
    return '$_temp0';
  }

  @override
  String get affStop => 'Turn suggestions off';

  @override
  String get affConsentTitle => 'Shopping suggestions from Amazon';

  @override
  String get affConsentBody => 'Zad suggests Amazon products that fit your needs. We may earn a commission from purchases.';

  @override
  String get affStart => 'Turn suggestions on';

  @override
  String get affAmazon => 'Amazon';

  @override
  String get affBuy => 'Buy on Amazon';

  @override
  String affNone(String term) {
    return 'Still preparing suggestions for \"$term\"';
  }

  @override
  String get affNoneHint => 'Look for the product directly on Amazon';

  @override
  String get affSearch => 'Search on Amazon';

  @override
  String attCount(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n tries',
      one: '1 try',
      zero: 'no tries',
    );
    return '$_temp0';
  }

  @override
  String attBalance(String what) {
    return 'Your balance: $what';
  }

  @override
  String get attTitle => 'Zad energy';

  @override
  String attYouHave(String what) {
    return 'You have $what';
  }

  @override
  String get attCostRecord => 'Recording an expense or income';

  @override
  String get attFree => 'Free';

  @override
  String get attCostChat => 'A chat message';

  @override
  String get attCostScan => 'Scanning a receipt or photo';

  @override
  String get attCostBrain => 'A deep analysis or a plan';

  @override
  String attPlan(String plan) {
    return 'Your plan: $plan';
  }

  @override
  String attPlanRenews(String plan, String day) {
    return 'Your plan: $plan — renews on $day';
  }

  @override
  String get attFull => 'Your balance is full';

  @override
  String get attNow => 'Your balance is coming back now';

  @override
  String get attAm => 'AM';

  @override
  String get attPm => 'PM';

  @override
  String attBackToday(String many, String time) {
    return '$many back at $time';
  }

  @override
  String attBackTomorrow(String many, String time) {
    return '$many back tomorrow at $time';
  }

  @override
  String irPercent(String value) {
    return '$value%';
  }

  @override
  String get irGroupHouse => 'Household';

  @override
  String get irGroupKids => 'Children';

  @override
  String get irGroupPharmacy => 'Medicine & pharmacy';

  @override
  String get irGroupActivities => 'Family outings';

  @override
  String irTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      two: 'twice',
      one: 'once',
    );
    return '$_temp0';
  }

  @override
  String irStepDuplicate(String title, String times, String amount) {
    return '“$title” was bought $times in one week for $amount — write a list before you go and shop once a week.';
  }

  @override
  String irStepTransport(String share, int trips, String amount) {
    return 'Transport took $share of this month’s spending (trips: $trips, typical $amount) — group your errands into one day and compare fares before booking.';
  }

  @override
  String irStepSmall(int count, String threshold, String total) {
    return '$count small purchases ($threshold or less each) added up to $total — set a fixed weekly amount for small things.';
  }

  @override
  String irStepCaps(String amount) {
    return 'Keeping to the suggested limits in the table would save about $amount next month.';
  }

  @override
  String get irHealthExcellent => 'Excellent';

  @override
  String get irHealthGood => 'Good';

  @override
  String get irHealthAttention => 'Needs attention';

  @override
  String get irHealthDanger => 'At risk';

  @override
  String get irPowerUnknown => 'Not set';

  @override
  String get irPowerStrong => 'Strong';

  @override
  String get irPowerBalanced => 'Balanced';

  @override
  String get irPowerWeak => 'Weak';

  @override
  String irWeekdayFull(String day) {
    String _temp0 = intl.Intl.selectLogic(
      day,
      {
        'd1': 'Monday',
        'd2': 'Tuesday',
        'd3': 'Wednesday',
        'd4': 'Thursday',
        'd5': 'Friday',
        'd6': 'Saturday',
        'd7': 'Sunday',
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
        'd1': 'Monday',
        'd2': 'Tuesday',
        'd3': 'Wednesday',
        'd4': 'Thursday',
        'd5': 'Friday',
        'd6': 'Saturday',
        'd7': 'Sunday',
        'other': '',
      },
    );
    return '$_temp0';
  }

  @override
  String get irDayUnknown => 'Unknown';

  @override
  String irInsightTop(String category, String amount) {
    return 'Your top spending this month: $category ($amount)';
  }

  @override
  String irInsightOverBudget(String category, String amount) {
    return 'You went over the $category budget by $amount';
  }

  @override
  String irInsightSubs(String monthly, String yearly) {
    return 'Your active subscriptions cost $monthly a month ($yearly a year)';
  }

  @override
  String irInsightSubsShare(int pct, String title, String amount) {
    return 'Subscriptions are $pct% of your budget — check $title ($amount) if you don’t use it';
  }

  @override
  String irInsightStreams(int count, String amount) {
    return 'You have $count streaming services — cancelling one saves you $amount a month';
  }

  @override
  String irInsightRunsOut(String name, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$name will likely run out in $days days',
      one: '$name will likely run out in 1 day',
      zero: '$name is about to run out',
    );
    return '$_temp0';
  }

  @override
  String irInsightBalanceLasts(String amount, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'At your current pace ($amount/day), the balance lasts $_temp0';
  }

  @override
  String irInsightDailyHigh(String avg, String safe) {
    return 'Your daily spending ($avg) is above the safe amount ($safe) — ease off a little';
  }

  @override
  String irInsightSaved(int pct, String amount) {
    return 'You spent $pct% less than the same period last month — you saved $amount!';
  }

  @override
  String irInsightSpentMore(int pct) {
    return 'Your spending is up $pct% on the same period last month';
  }

  @override
  String irInsightImpulse(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count impulse purchases',
      one: '1 impulse purchase',
    );
    return '$_temp0 in the last 30 days (over twice your average)';
  }

  @override
  String irExportTitle(int month, int year) {
    return 'Zad financial report — $month/$year';
  }

  @override
  String get irExportUnknown => 'not set yet';

  @override
  String irExportHealth(int score, String label) {
    return 'Financial health: $score/100 ($label)';
  }

  @override
  String irExportPower(String status, String safe) {
    return 'Spending power: $status — safe per day: $safe';
  }

  @override
  String get irExportNumbers => 'The numbers:';

  @override
  String irExportBudget(String amount) {
    return '• Budget: $amount';
  }

  @override
  String irExportSpent(String amount) {
    return '• Spent: $amount';
  }

  @override
  String irExportIncome(String amount) {
    return '• Income: $amount';
  }

  @override
  String irExportRemaining(String amount) {
    return '• Remaining: $amount';
  }

  @override
  String irExportSubs(String amount) {
    return '• Subscriptions: $amount/month';
  }

  @override
  String get irExportCompare => 'Compared with last month (same period):';

  @override
  String irExportThisLast(String now, String last, String delta) {
    return '• This month: $now | Last: $last ($delta)';
  }

  @override
  String get irExportByCategory => 'By category:';

  @override
  String irExportOf(String amount, String pct) {
    return ' of $amount ($pct)';
  }

  @override
  String get irExportTop => 'Top payees:';

  @override
  String get irExportBehavior => 'Your money habits:';

  @override
  String irExportTopDay(String day) {
    return '• Biggest spending day: $day';
  }

  @override
  String irExportWeekend(String pct) {
    return '• Weekend spending: $pct of the total';
  }

  @override
  String irExportAvg(String amount) {
    return '• Average transaction: $amount';
  }

  @override
  String irExportImpulse(int count) {
    return '• Impulse purchases (30 days): $count';
  }

  @override
  String get irExportNotes => 'Zad’s notes:';

  @override
  String get irExportSignature => '— Report from the Zad app';

  @override
  String get irReportTitle => 'Zad monthly report';

  @override
  String get irShareSubject => 'Zad financial report';

  @override
  String get irShareReportTitle => 'Share Zad report';

  @override
  String get irShareFamily => 'Share with family';

  @override
  String get irHealthTitle => 'Financial health';

  @override
  String get irMonthlyReport => 'Monthly report';

  @override
  String get irExportMonthly => 'Export monthly report';

  @override
  String get irStrategic => 'Strategic report';

  @override
  String get irPrepareFailed => 'Couldn’t prepare the report right now';

  @override
  String get irSummaryHeading => 'Summary';

  @override
  String get irNotesHeading => 'Zad’s notes';

  @override
  String get irAdviceHeading => 'Zad’s advice';

  @override
  String get irOverviewHeading => 'The month at a glance';

  @override
  String get irFamilyHeading => 'Family and children spending';

  @override
  String get irHabitsHeading => 'Costly habits and spending alerts';

  @override
  String get irSavingsHeading => 'Zad’s savings advice';

  @override
  String get irTableHeading => 'Category comparison and suggested limits for next month';

  @override
  String get irStampCaption => 'Approved by Zad';

  @override
  String irIssuedLine(String date) {
    return 'Issued $date — Zad’s analysis of your money habits';
  }

  @override
  String irPageOf(int page, String total) {
    return 'Page $page of $total';
  }

  @override
  String get irKpiSpent => 'Total spent';

  @override
  String get irKpiIncome => 'Income';

  @override
  String irLeft(String amount) {
    return '$amount left';
  }

  @override
  String irDeficit(String amount) {
    return '$amount short';
  }

  @override
  String get irKpiUsage => 'Budget used';

  @override
  String get irNoBudget => 'No budget';

  @override
  String get irKpiCount => 'Transactions';

  @override
  String irShareOfSpend(String share, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count transactions',
      one: '1 transaction',
    );
    return '$share of spending · $_temp0';
  }

  @override
  String get irGroupEmpty => 'No expenses recorded here this month';

  @override
  String irOtherSpend(String amount, String share) {
    return 'Spending outside these groups: $amount ($share)';
  }

  @override
  String irTransportLine(String amount, int trips, String share, String median) {
    String _temp0 = intl.Intl.pluralLogic(
      trips,
      locale: localeName,
      other: '$trips trips',
      one: '1 trip',
    );
    return 'Transport: $amount over $_temp0 ($share of spending, typical trip $median)';
  }

  @override
  String irSmallLine(int count, String threshold, String total, String share) {
    return '$count transactions of $threshold or less each, $total in all ($share of spending)';
  }

  @override
  String get irAllClear => 'No repeat purchases, costly trips or piling small buys — keep it up.';

  @override
  String get irDuplicatesTitle => 'Repeat purchases in the same week';

  @override
  String irDuplicateLine(String title, String times, String amount) {
    return '“$title” — $times, $amount in all';
  }

  @override
  String get irTransportTitle => 'Costly trips';

  @override
  String irTripLine(String title, String amount) {
    return 'Pricier than usual: “$title” at $amount';
  }

  @override
  String get irSmallTitle => 'Small purchases adding up';

  @override
  String get irNoAlerts => 'No worrying habits this month';

  @override
  String irTransportOk(String amount, int trips, String share) {
    String _temp0 = intl.Intl.pluralLogic(
      trips,
      locale: localeName,
      other: '$trips trips',
      one: '1 trip',
    );
    return 'Transport is within range: $amount over $_temp0 ($share of spending).';
  }

  @override
  String get irProjected => 'Expected savings next month';

  @override
  String get irProjectedNote => 'If you keep to each limit in the table, without touching essentials (medicine, bills, rent, instalments, school).';

  @override
  String get irNoLines => 'Not enough categories to compare this month.';

  @override
  String get irColItem => 'Category';

  @override
  String get irColThis => 'This month';

  @override
  String get irColLast => 'Last month';

  @override
  String get irColChange => 'Change';

  @override
  String get irColCap => 'Suggested limit';

  @override
  String get irColSaving => 'Saving';

  @override
  String get irEssential => 'Essential';

  @override
  String get irNew => 'New';

  @override
  String get irStable => 'Same';

  @override
  String get irStepsHeading => 'Practical steps for next month';

  @override
  String irChangeNew(String name, String amount) {
    return '$name: new this month ($amount)';
  }

  @override
  String irChangeUp(String name, int pct, String before, String now) {
    return '$name: up $pct% ($before → $now)';
  }

  @override
  String irChangeDown(String name, int pct, String before, String now) {
    return '$name: down $pct% ($before → $now)';
  }

  @override
  String get irBehaviorTitle => 'Your spending habits';

  @override
  String irPeakDay(String day, String amount, String currency) {
    return 'You spend most on $day — $amount $currency on average';
  }

  @override
  String get irTopPlaces => 'Where you spend most';

  @override
  String irPlaceTotal(String total, String currency, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: '1 time',
    );
    return '$total $currency · $_temp0';
  }

  @override
  String get irWhatChanged => 'What changed since last month';

  @override
  String get irDossierTitle => 'Zad’s full strategic report';

  @override
  String irDossierIssued(String date) {
    return 'Issued: $date';
  }

  @override
  String get irDossierDailyUnknown => '• Safe daily spending: needs a budget and a balance to be worked out.';

  @override
  String irDossierDaily(String amount) {
    return '• Recommended safe daily spending: $amount/day.';
  }

  @override
  String irDossierSpent(String amount) {
    return '• Total spent in the current cycle: $amount.';
  }

  @override
  String irDossierFamily(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count members',
      one: '1 member',
    );
    return '• Shared family brain: $_temp0 connected and synced live.';
  }

  @override
  String irDossierLowStock(int count) {
    return '• Pantry items running low: $count.';
  }

  @override
  String irDossierAdherence(String percent) {
    return '• Medicine adherence this week: $percent.';
  }

  @override
  String get irDossierNoAdherence => '• Medicine adherence: not enough doses logged yet to work out a rate.';

  @override
  String get irDossierShareHead => 'Zad report:';

  @override
  String irDossierShareSpent(String amount) {
    return '• Total spent: $amount';
  }

  @override
  String irDossierShareAdherence(String percent) {
    return '• Medicine adherence: $percent';
  }

  @override
  String get irDossierSection1 => '1. Money flow and the month ahead';

  @override
  String get irDossierSection2 => '2. Home and family management';

  @override
  String get irDossierShareTitle => 'Share Zad report';

  @override
  String get irDossierShare => 'Share report';

  @override
  String get irDossierClose => 'Close report';

  @override
  String get brToolLogTransaction => 'Recorded a transaction';

  @override
  String get brToolUpdateTransaction => 'Edited a transaction';

  @override
  String get brToolDeleteTransaction => 'Deleted a transaction';

  @override
  String get brToolSetTransactionCategory => 'Categorised a transaction';

  @override
  String get brToolMergeDuplicateExpense => 'Merged a duplicate transaction';

  @override
  String get brToolReconcileCashBalance => 'Reconciled cash';

  @override
  String get brToolParseNotificationPayload => 'Read a bank message';

  @override
  String get brToolSetMonthlyLimit => 'Changed the budget limit';

  @override
  String get brToolConfirmCycleStart => 'Confirmed the pay cycle';

  @override
  String get brToolSetMarket => 'Changed country and currency';

  @override
  String get brToolAddObligation => 'Added a commitment';

  @override
  String get brToolConfirmObligation => 'Confirmed a commitment';

  @override
  String get brToolUpdateObligation => 'Edited a commitment';

  @override
  String get brToolDeleteObligation => 'Deleted a commitment';

  @override
  String get brToolAddSubscription => 'Added a subscription';

  @override
  String get brToolUpdateSubscription => 'Edited a subscription';

  @override
  String get brToolDeleteSubscription => 'Deleted a subscription';

  @override
  String get brToolAddDebt => 'Added a debt';

  @override
  String get brToolUpdateDebt => 'Edited a debt';

  @override
  String get brToolDeleteDebt => 'Deleted a debt';

  @override
  String get brToolAddInventoryItem => 'Added a pantry item';

  @override
  String get brToolUpdateInventoryQty => 'Changed a pantry quantity';

  @override
  String get brToolDeleteInventoryItem => 'Removed a pantry item';

  @override
  String get brToolAddShoppingItem => 'Added to the shopping list';

  @override
  String get brToolCompleteShoppingItem => 'Ticked off the shopping list';

  @override
  String get brToolDeleteShoppingItem => 'Removed from the shopping list';

  @override
  String get brToolAddPharmacyItem => 'Added a medicine';

  @override
  String get brToolUpdatePharmacyItem => 'Edited a medicine';

  @override
  String get brToolDeletePharmacyItem => 'Deleted a medicine';

  @override
  String get brToolLogPharmacyDose => 'Logged a medicine dose';

  @override
  String get brToolAddMaintenanceItem => 'Added an appliance for upkeep';

  @override
  String get brToolUpdateMaintenanceItem => 'Edited an appliance';

  @override
  String get brToolDeleteMaintenanceItem => 'Deleted an appliance';

  @override
  String get brToolSaveDocument => 'Saved a document';

  @override
  String get brToolDeleteDocument => 'Removed a document';

  @override
  String get brToolAddGatheringToList => 'Added gathering items to the list';

  @override
  String get brToolAddAppointment => 'Added an appointment';

  @override
  String get brToolUpdateAppointment => 'Edited an appointment';

  @override
  String get brToolAddPlaceReminder => 'Set a place reminder';

  @override
  String get brToolCancelPlaceReminder => 'Cancelled a place reminder';

  @override
  String get brToolScheduleTask => 'Scheduled a reminder';

  @override
  String get brToolRemember => 'Saved a note about you';

  @override
  String get brToolLinkMemory => 'Linked notes';

  @override
  String get brToolUpdateCustomerProfile => 'Updated your profile';

  @override
  String get brToolSetLifeGoal => 'New goal';

  @override
  String get brToolSetBrokeMode => 'Saver mode';

  @override
  String get brToolStartSavingsChallenge => 'Started a savings challenge';

  @override
  String get brToolStopSavingsChallenge => 'Stopped a savings challenge';

  @override
  String get brToolUpdateEmergencyFundBalance => 'Updated the emergency fund';

  @override
  String get brToolAllocateIncome => 'Split your income';

  @override
  String get brToolSetSleepWindow => 'Your sleep times';

  @override
  String get brToolLearnSkill => 'Learned a skill';

  @override
  String get brToolSaveTrustedTechnician => 'Saved a tradesperson';

  @override
  String get brToolOpenSupportTicket => 'Opened a support request';

  @override
  String get brToolAnswerSameProduct => 'Matched a product';

  @override
  String get brToolOther => 'A change by Zad';

  @override
  String get brSourceChat => 'App chat';

  @override
  String get brSourceTelegram => 'Telegram';

  @override
  String get brSourceVoice => 'Voice message';

  @override
  String get brSourceConfirm => 'Confirmed by you';

  @override
  String get brSourceDaily => 'Daily review';

  @override
  String get brSourceEvent => 'Automatic event';

  @override
  String get brUndoNewer => 'A newer change touched the same thing — undo that one first';

  @override
  String get brUndoAlready => 'This was already undone';

  @override
  String get brUndoNever => 'This never happened, so there is nothing to undo';

  @override
  String get brUndoNot => 'This can’t be undone';

  @override
  String get brUndoMissing => 'That item was deleted or no longer exists';

  @override
  String get brUndoNotAllowed => 'There’s a sign-in problem — sign out and back in';

  @override
  String get brUndoOffline => 'No connection — try again when you’re back online';

  @override
  String get brUndoUnknown => 'Couldn’t undo it, try again';

  @override
  String get brFieldAmount => 'Amount';

  @override
  String get brFieldQuantity => 'Quantity';

  @override
  String get brFieldRemainingQty => 'Quantity left';

  @override
  String get brFieldRemaining => 'Remaining';

  @override
  String get brFieldPrice => 'Price';

  @override
  String get brFieldUnit => 'Unit';

  @override
  String get brFieldCategory => 'Category';

  @override
  String get brFieldKind => 'Type';

  @override
  String get brFieldStatus => 'Status';

  @override
  String get brFieldWhen => 'Time';

  @override
  String get brFieldReminder => 'Reminder';

  @override
  String get brFieldRecurrence => 'Repeats';

  @override
  String get brFieldDosage => 'Dosage';

  @override
  String get brFieldDoseTimes => 'Dose times';

  @override
  String get brFieldDosesToday => 'Doses a day';

  @override
  String get brFieldExpiry => 'Expiry';

  @override
  String get brFieldRenewal => 'Renewal';

  @override
  String get brFieldDueDay => 'Due day';

  @override
  String get brFieldCycle => 'Cycle';

  @override
  String get brFieldActive => 'Active';

  @override
  String get brFieldForPerson => 'For';

  @override
  String get brFieldPlace => 'Place';

  @override
  String get brFieldNote => 'Note';

  @override
  String get brFieldNotes => 'Notes';

  @override
  String get brFieldExpectedCost => 'Expected cost';

  @override
  String get brFieldCurrency => 'Currency';

  @override
  String get brFieldCountry => 'Country';

  @override
  String get brFieldPayDay => 'Pay day';

  @override
  String get brFieldBed => 'Bedtime';

  @override
  String get brFieldWake => 'Wake-up';

  @override
  String get brFieldDailyCap => 'Daily limit';

  @override
  String get brFieldLengthDays => 'Length in days';

  @override
  String get brFieldTrade => 'Trade';

  @override
  String get brFieldMetric => 'Measure';

  @override
  String get brStatusUpcoming => 'Upcoming';

  @override
  String get brStatusDone => 'Done';

  @override
  String get brStatusCancelled => 'Cancelled';

  @override
  String get brStatusActive => 'Active';

  @override
  String get brStatusAbandoned => 'Stopped';

  @override
  String brChange(String from, String to) {
    return '$from → $to';
  }

  @override
  String get brEdited => 'Edited';

  @override
  String get brRemoved => 'Removed';

  @override
  String get brYes => 'Yes';

  @override
  String get brNo => 'No';

  @override
  String brMore(String shown, int more) {
    return '$shown • +$more more';
  }

  @override
  String brItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String get brKindPeople => 'People';

  @override
  String get brKindPerson => 'Person';

  @override
  String get brKindPlaces => 'Places';

  @override
  String get brKindPlace => 'Place';

  @override
  String get brKindItems => 'Items';

  @override
  String get brKindItem => 'Item';

  @override
  String get brKindOrgs => 'Organisations';

  @override
  String get brKindOrg => 'Organisation';

  @override
  String get brNoName => 'Unnamed';

  @override
  String brNoNotesYet(String name) {
    return 'No notes about $name yet.';
  }

  @override
  String brVaultFrom(String index) {
    return 'From [[$index]].';
  }

  @override
  String get brRelLeadsTo => 'leads to';

  @override
  String get brRelCoOccurs => 'happens with';

  @override
  String get brRelExplains => 'explains';

  @override
  String get brRelContradicts => 'contradicts';

  @override
  String get brRelOther => 'is linked to';

  @override
  String get brVaultTitle => 'What Zad knows';

  @override
  String brVaultExported(String date) {
    return 'A copy exported from Zad on $date';
  }

  @override
  String get brVaultOriginal => 'The original is in the app — edits here don’t go back to Zad.';

  @override
  String get brVaultLoose => 'Notes not tied to anyone or anything';

  @override
  String get brVaultLinks => 'Links between notes';

  @override
  String get brMapBudget => 'Budget';

  @override
  String get brMapObligations => 'Commitments';

  @override
  String get brMapSubscriptions => 'Subscriptions & instalments';

  @override
  String get brMapDebts => 'Debts';

  @override
  String get brMapPantry => 'Pantry';

  @override
  String get brMapShopping => 'Shopping';

  @override
  String get brMapPharmacy => 'Pharmacy';

  @override
  String get brMapMaintenance => 'Maintenance';

  @override
  String brPerMonth(String amount) {
    return '$amount/month';
  }

  @override
  String brAskMore(String label) {
    return 'Tell me more about $label';
  }

  @override
  String get brLegendSolid => 'A link the numbers show';

  @override
  String get brLegendDashed => 'Not calculated yet';

  @override
  String get brLegendLive => 'Zad has a live insight here';

  @override
  String get brReserved => 'Reserved';

  @override
  String get brAvailable => 'Available';

  @override
  String get brNoItemsHere => 'Nothing here yet';

  @override
  String get brOpenScreen => 'Open screen';

  @override
  String get brVaultSubject => 'Zad network — Obsidian';

  @override
  String get brVaultShare => 'Export Zad’s network';

  @override
  String get brExportObsidian => 'Export to Obsidian';

  @override
  String get brExportFailed => 'Couldn’t prepare the files. Try again.';

  @override
  String get brGraphEmptyTitle => 'No network yet';

  @override
  String get brGraphEmptyBody => 'As you tell Zad about your people, places and things, they appear here and link up.';

  @override
  String get brGraphFailed => 'Couldn’t load the network';

  @override
  String get brCheckNet => 'Check your connection and try again.';

  @override
  String brGraphSemantics(int count) {
    return 'Network of $count — the list below has the same things';
  }

  @override
  String get brProfileTitle => 'Who you are to Zad';

  @override
  String get brProfileName => 'What should I call you?';

  @override
  String get brProfileRole => 'Your role at home';

  @override
  String get brProfileAge => 'Age';

  @override
  String get brProfileJob => 'Your work';

  @override
  String get brProfilePayDay => 'Which day of the month are you paid?';

  @override
  String get brProfilePayEvery => 'How often are you paid';

  @override
  String get brProfileHousehold => 'People at home';

  @override
  String get brProfileKids => 'Number of children';

  @override
  String get brProfileCity => 'City';

  @override
  String get brProfileDialect => 'Dialect';

  @override
  String get brProfileVoice => 'Zad’s voice';

  @override
  String get brStaffPantry => 'Pantry keeper';

  @override
  String get brStaffNurse => 'Nurse';

  @override
  String get brStaffAccountant => 'Accountant';

  @override
  String get brStaffSecretary => 'Family secretary';

  @override
  String get brStaffHome => 'Home keeper';

  @override
  String get brStaffResearcher => 'Researcher';

  @override
  String get brStaffCoach => 'Setup coach';

  @override
  String get brStaffIntro => 'Every morning the team checks your home — pantry, pharmacy, money, family and settings — and tells Zad what needs attention.';

  @override
  String get brStaffEmptyTitle => 'The team found nothing worth raising';

  @override
  String get brStaffEmptyBody => 'The next round is in the morning — anything they find shows up here.';

  @override
  String get brStaffFailed => 'Couldn’t load the team’s notes';

  @override
  String get brPullRetry => 'Pull down to try again.';

  @override
  String brUndoAsk(String action) {
    return 'Undo “$action”?';
  }

  @override
  String get brUndoBody => 'Zad will put it back as it was before the change. You can’t reverse this undo later.';

  @override
  String brUndoDone(String action) {
    return 'Undid “$action”';
  }

  @override
  String get brLogFailed => 'Couldn’t load the log';

  @override
  String get brLogEmpty => 'No changes yet';

  @override
  String get brLogEmptyBody => 'Anything Zad records or edits for you shows up here.';

  @override
  String get brApplied => 'Done';

  @override
  String get brReverted => 'Undone';

  @override
  String get brRejected => 'Rejected';

  @override
  String get brWhyTitle => 'Latest changes';

  @override
  String get brWhyLine => 'Zad’s automatic edits to your data — what changed and when';

  @override
  String get brWhyEmpty => 'No automatic edits recorded yet';

  @override
  String get brAgoNow => 'Now';

  @override
  String brAgoMin(int count) {
    return '$count min ago';
  }

  @override
  String brAgoHour(int count) {
    return '$count h ago';
  }

  @override
  String brAgoDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String get brPvFemale => 'Female';

  @override
  String get brPvMale => 'Male';

  @override
  String get brPvVoiceBoy => 'Boy’s voice';

  @override
  String get brPvVoiceGirl => 'Girl’s voice';

  @override
  String get brPvFather => 'Father';

  @override
  String get brPvMother => 'Mother';

  @override
  String get brPvHusband => 'Husband';

  @override
  String get brPvWife => 'Wife';

  @override
  String get brPvSon => 'Son';

  @override
  String get brPvDaughter => 'Daughter';

  @override
  String get brPvSingle => 'I live alone';

  @override
  String get brPvStudent => 'Student';

  @override
  String get brPvGrandparent => 'Grandparent';

  @override
  String get brPvRoleOther => 'Something else';

  @override
  String get brPvAgeUnder18 => 'Under 18';

  @override
  String get brPvAge18 => '18–24';

  @override
  String get brPvAge25 => '25–34';

  @override
  String get brPvAge35 => '35–44';

  @override
  String get brPvAge45 => '45–54';

  @override
  String get brPvAge55 => '55 and over';

  @override
  String get brPvWeekly => 'Weekly';

  @override
  String get brPvBiweekly => 'Every two weeks';

  @override
  String get brPvDaily => 'Daily';

  @override
  String get brPvIrregular => 'Irregular';

  @override
  String get brPvMonthly => 'Monthly';

  @override
  String get brPvChildren => 'My children';

  @override
  String get brPvParents => 'My father or mother';

  @override
  String get brPvSpouse => 'My husband or wife';

  @override
  String get brPvSiblings => 'My brothers and sisters';

  @override
  String get brPvGrandparents => 'My grandparents';

  @override
  String get brPvDialectSA => 'Saudi';

  @override
  String get brPvDialectGulf => 'Gulf';

  @override
  String get brPvDialectLevant => 'Levantine';

  @override
  String get brPvDialectIQ => 'Iraqi';

  @override
  String get brPvDialectMA => 'Moroccan';

  @override
  String get brPvDialectTN => 'Tunisian';

  @override
  String get brPvDialectDZ => 'Algerian';

  @override
  String get brPvDialectLY => 'Libyan';

  @override
  String get brPvDialectSD => 'Sudanese';

  @override
  String get brPvDialectYE => 'Yemeni';

  @override
  String get brPvDialectEG => 'Egyptian';

  @override
  String get kidsSaveFailed => 'Couldn\'t save right now. Try again.';

  @override
  String get kidsLoadingFamily => 'Loading the family\'s data...';

  @override
  String kidsGreeting(String name) {
    return 'Hi, $name!';
  }

  @override
  String get kidsNiceDay => 'A good day and an even better budget';

  @override
  String get kidsChoresTitle => 'My chores';

  @override
  String get kidsNoChoresToday => 'No chores right now. Enjoy your day!';

  @override
  String get kidsFamilyMessagesTitle => 'Latest family messages';

  @override
  String get kidsOpenChat => 'Open chat';

  @override
  String get kidsNoMessagesYet => 'No messages yet';

  @override
  String get kidsFirstMessageHint => 'The first family chat message will appear here.';

  @override
  String get kidsAvailableAllowance => 'Your available allowance';

  @override
  String kidsSavingsGoal(String amount) {
    return 'Savings goal: $amount';
  }

  @override
  String kidsSpentOfLimit(String spent, String limit) {
    return 'Spent today: $spent of $limit';
  }

  @override
  String get kidsAskMoreAllowance => 'Need more pocket money?';

  @override
  String get kidsBadgeThreeChores => '3 chores';

  @override
  String get kidsBadgeFullWeek => 'A full week';

  @override
  String get kidsBadgeHalfGoal => 'Half the goal';

  @override
  String get kidsTasbihaGarden => 'Tasbih garden';

  @override
  String kidsTreeScore(int score) {
    return 'Your tree: $score tasbih';
  }

  @override
  String get kidsPlantTree => 'Plant your tree!';

  @override
  String get kidsEnterAmount => 'Enter the amount';

  @override
  String get kidsEnterWhatYouWant => 'Write what you want to buy';

  @override
  String get kidsRequestMoney => 'Ask for money';

  @override
  String get kidsAllowanceChoice => 'Allowance';

  @override
  String get kidsBuyThing => 'I want to buy something';

  @override
  String get kidsAllowanceHint => 'If approved, the amount is added to your balance.';

  @override
  String get kidsPurchaseHint => 'If approved, the amount is taken from your balance.';

  @override
  String get kidsWhyLabel => 'Why? (optional)';

  @override
  String get kidsWhatToBuyLabel => 'What do you want to buy?';

  @override
  String kidsAmountLabel(String currency) {
    return 'Amount ($currency)';
  }

  @override
  String get kidsWriteYourName => 'Enter your name';

  @override
  String get kidsChangePhotoAndName => 'Change your photo and name';

  @override
  String get kidsYourName => 'Your name';

  @override
  String get kidsPinMinDigits => 'Enter at least 4 digits';

  @override
  String get kidsPinWrong => 'Wrong PIN, try again';

  @override
  String get kidsPinMismatch => 'The two PINs don\'t match, start again';

  @override
  String get kidsExitNeedsParent => 'Leaving kids mode needs a PIN from a parent. Ask Dad or Mum to open it for you.';

  @override
  String get kidsPinVerifyTitle => 'Kids mode PIN';

  @override
  String get kidsPinSetupTitle => 'Set a PIN to leave kids mode';

  @override
  String get kidsPinConfirmTitle => 'Confirm the PIN';

  @override
  String get kidsPinNeededEachTime => 'You\'ll need it every time you want to leave kids mode on this device';

  @override
  String get kidsWaitAndRetry => 'Wait a second and try again';

  @override
  String get settingsLimitUnset => 'Not set yet';

  @override
  String get settingsMonthlyLimitTitle => 'Monthly limit';

  @override
  String get settingsSalaryDayTitle => 'Salary day';

  @override
  String get settingsUiSoundsTitle => 'Interface sounds';

  @override
  String get settingsUiSoundsSubtitle => 'A short tone when you log an expense, scan a receipt or reach a goal';

  @override
  String get settingsPendingOne => 'One change is saved on your phone and not sent yet. It will go on its own once you\'re online.';

  @override
  String settingsPendingMany(int count) {
    return '$count changes are saved on your phone and not sent yet. They will go on their own once you\'re online.';
  }

  @override
  String get settingsNotificationsTitle => 'Allow reading notifications';

  @override
  String get settingsCheckAgain => 'Check again';

  @override
  String get settingsBankNotGranted => 'Not allowed — Zad can\'t see bank messages';

  @override
  String get settingsBankStalled => 'Needs turning on again — no notification has arrived for two days';

  @override
  String get settingsBankFlowing => 'Working, messages are coming in';

  @override
  String get settingsBankReassure => 'Zad only reads the notification to log the expense — it doesn\'t send messages or write anything.';

  @override
  String get settingsOpenSystemSettings => 'Open system settings';

  @override
  String get settingsEnableStepByStep => 'Enable it step by step';

  @override
  String get settingsSalaryDayPrompt => 'When does your salary come in?';

  @override
  String get settingsCycleExplainer => 'Zad counts the cycle from this day until the day before it in the next month, not from the calendar month\'s first day.';

  @override
  String get settingsFromMonthStart => 'From the 1st of the month';

  @override
  String get settingsCalendarUnset => 'From the 1st of the month (not set yet)';

  @override
  String settingsDayN(int day) {
    return 'Day $day';
  }

  @override
  String settingsDayOfMonth(int day) {
    return 'Day $day of each month';
  }

  @override
  String get settingsShortMonthNote => 'Short months count from their last day';

  @override
  String get limitEditBalanceLine => 'Enter your current balance and Zad works from it: every income adds to it and every expense takes from it.';

  @override
  String get limitFinalWord => 'This number is your final word. If Zad got it wrong, fix it here and it will work from it.';

  @override
  String get limitSavedLocally => 'It\'s saved on your phone straight away and will be sent once you\'re online.';

  @override
  String get limitSavedNotSynced => 'Saved on your phone, but it hasn\'t reached the server yet. We\'ll try again.';

  @override
  String get limitStartLogging => 'Start by logging your first expense: snap a bill or ask Zad';

  @override
  String get limitEditCategory => 'Edit category';

  @override
  String limitRemainingCommitted(String balance, String currency, String committed) {
    return 'Left $balance $currency · reserved $committed $currency';
  }

  @override
  String limitAvailable(String amount, String currency) {
    return 'Available: $amount $currency';
  }

  @override
  String get balNoBudget => 'You have not set your budget yet';

  @override
  String balAvailableDays(String amount, String currency, int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$amount $currency available, $n days left',
      one: '$amount $currency available, 1 day left',
    );
    return '$_temp0';
  }

  @override
  String get balSpentPeriod => 'Spent this period';

  @override
  String get balAskBudget => 'Tell me your monthly budget and I can tell you what you have each day.';

  @override
  String get balThisMonth => 'Available this month';

  @override
  String get balThisCycle => 'Available this pay cycle';

  @override
  String balSpent(String amount, String currency) {
    return 'Spent $amount $currency';
  }

  @override
  String balReserved(String amount, String currency) {
    return 'Reserved $amount $currency';
  }

  @override
  String get balQuick => 'Quick expense';

  @override
  String get balEditBudget => 'Edit budget';

  @override
  String balOnPace(int n) {
    return 'On track with the budget, $n% of the period has passed';
  }

  @override
  String get balAhead => 'Spending is faster than the days';

  @override
  String get priceSent => 'Price recorded. Thanks for your report!';

  @override
  String get priceTitle => 'Report the price';

  @override
  String get priceIntro => 'Help keep live market prices up to date. What families report makes the estimates better.';

  @override
  String get priceItem => 'Item name';

  @override
  String get priceItemHint => 'For example: bread, milk, eggs';

  @override
  String get priceErrItem => 'Write the item name';

  @override
  String get priceErrLong => 'The name is too long';

  @override
  String get priceCategory => 'Category';

  @override
  String priceCat(String cat) {
    String _temp0 = intl.Intl.selectLogic(
      cat,
      {
        'bread': 'Bread and bakery',
        'milk': 'Milk and dairy',
        'eggs': 'Eggs',
        'oil': 'Oils',
        'vegetables': 'Vegetables',
        'fruits': 'Fruit',
        'other': 'General',
      },
    );
    return '$_temp0';
  }

  @override
  String get pricePrice => 'Price';

  @override
  String get pricePriceHint => 'For example: 15.50';

  @override
  String get priceErrNone => 'Write the price';

  @override
  String get priceErrHigh => 'That number is too high';

  @override
  String get priceArea => 'Area';

  @override
  String get priceStore => 'Store name (optional)';

  @override
  String get priceSend => 'Send the price';

  @override
  String get compNone => 'None';

  @override
  String get compAccBow => 'Bow';

  @override
  String get compAccGlasses => 'Glasses';

  @override
  String get compAccFlower => 'Flower';

  @override
  String get compItemSunglasses => 'Sunglasses';

  @override
  String get compItemWinterHat => 'Winter hat';

  @override
  String get compItemChefHat => 'Chef hat';

  @override
  String get compItemShemagh => 'Shemagh';

  @override
  String get compItemGradCap => 'Graduation cap';

  @override
  String get compItemMorning => 'Morning';

  @override
  String get compItemNight => 'Night';

  @override
  String get compItemGarden => 'Garden';

  @override
  String get compItemKitchen => 'Kitchen';

  @override
  String get compItemStars => 'Starry sky';

  @override
  String get compItemShilla => 'The gang';

  @override
  String compOpenLevel(int n) {
    return 'Opens at level $n';
  }

  @override
  String compOpenInvite(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Opens when $n friends sign up',
      one: 'Opens when a friend signs up',
    );
    return '$_temp0';
  }

  @override
  String get compOpenPlus => 'A gift with the Plus plan';

  @override
  String get compOpenRamadan => 'Only in Ramadan';

  @override
  String get compOpenEid => 'Only at Eid';

  @override
  String get compLineZado => 'Hi! I\'m Zado, with you for anything about the home.';

  @override
  String get compLineBasbous => 'Did we save today? Then we deserve a piece of basbousa.';

  @override
  String get compLineFella => 'The home smells of jasmine when everything is logged in its place.';

  @override
  String get compLineFelfool => 'Come on, champ! This week\'s challenge: save 100 and win.';

  @override
  String get compLineMishmish => 'A full fridge and a warm home? Then I am happy.';

  @override
  String get compLineToota => 'Come, let\'s draw this month\'s plan together.';

  @override
  String get compLineFanoos => 'Ramadan Kareem! I got the suhoor list ready for you.';

  @override
  String get compLineMaamoul => 'Eid Mubarak! Is the Eid money logged?';

  @override
  String compInviteText(String code) {
    return 'Try Zad — it sorts out your home\'s money, with a companion that grows with you.\n\nWhen you sign up, enter your friend\'s code: $code\nYou get 100 seeds as a gift once you log your first expense.';
  }

  @override
  String petDreamTalked(String what) {
    return 'I dreamt “$what” sat telling me about yesterday… and I understood you needed it';
  }

  @override
  String petDreamMarket(String what) {
    return 'I dreamt I was walking in a big market where every shop was called “$what”. Yesterday was its day';
  }

  @override
  String petDreamChase(String what) {
    return 'I dreamt “$what” was chasing me';
  }

  @override
  String petDreamPlay(String what) {
    return 'I dreamt I was playing with “$what”. It was the biggest thing yesterday';
  }

  @override
  String petWeekDoneGrown(int n) {
    return '$n days out of 7 this week… this home knows its way';
  }

  @override
  String petWeekDoneYoung(int n) {
    return '$n days this week! I grew from joy';
  }

  @override
  String petWeekSomeGrown(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'We logged $n days this week. Step by step we get there',
      one: 'We logged 1 day this week. Step by step we get there',
    );
    return '$_temp0';
  }

  @override
  String petWeekSomeYoung(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days logged together! Shall we go on?',
      one: '1 day logged together! Shall we go on?',
    );
    return '$_temp0';
  }

  @override
  String get petWeekNewGrown => 'A new week, a clean page. I\'m here when you like';

  @override
  String get petWeekNewYoung => 'A new week! Shall we play “log an expense”?';

  @override
  String camSumAdded(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n new items',
      one: '1 new item',
    );
    return '$_temp0';
  }

  @override
  String camSumTopped(int n) {
    return '$n topped up';
  }

  @override
  String camSumTicked(int n) {
    return '$n off the shopping list';
  }

  @override
  String get camSumNone => 'no changes';

  @override
  String get camSumOffline => 'the items go into the pantry once you are back online';

  @override
  String get camReceiptName => 'Receipt';

  @override
  String get camPharmacyName => 'Pharmacy';

  @override
  String get apptDoneOnce => 'Recorded this time; the appointment still repeats.';

  @override
  String apptForWho(String name) {
    return 'for $name';
  }

  @override
  String get apptCancelOne => 'Cancel appointment';

  @override
  String get apptNewTitle => 'New appointment';

  @override
  String get apptLoadFailedTitle => 'We could not load your appointments';

  @override
  String get apptLoadFailedBody => 'Check your connection and try again.';

  @override
  String get apptEmptyTitle => 'No upcoming appointments';

  @override
  String get apptEmptyBody => 'Add an appointment or errand, or tell Zad by voice, and it will remind you before.';

  @override
  String get apptZadReminders => 'Zad reminders';

  @override
  String get apptSayTitle => 'Tell Zad and it will record it and remind you';

  @override
  String get apptSayExample => 'Say “Remind me tomorrow at 5 to go to the bank” and Zad reminds you out loud before it\'s time.';

  @override
  String get apptMyPlaces => 'My places: reminders when you arrive, and your outings';

  @override
  String get apptMoneyDues => 'Your payments due (rent, instalments, bills)';

  @override
  String get apptDoneTooltip => 'Done';

  @override
  String apptPastCount(int count) {
    return 'Past ($count)';
  }

  @override
  String get apptTitleField => 'Appointment';

  @override
  String get apptPlaceField => 'Place (optional)';

  @override
  String get apptForField => 'For whom? (leave empty if for you)';

  @override
  String get apptForHint => 'Mum, Dad, Youssef…';

  @override
  String get apptRemindBefore => 'Remind me before';

  @override
  String get apptRemindOnTime => 'On time';

  @override
  String apptRemindMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String get apptTimePassed => 'That time has passed. Pick a later one.';

  @override
  String get apptErrorInvalid => 'A value is not accepted (the title is 2 to 160 characters). Check it and try again.';

  @override
  String get apptErrorSession => 'Your session ended. Sign out, sign in again, then add the appointment.';

  @override
  String get apptErrorGeneric => 'The appointment was not saved. Try again.';

  @override
  String get apptErrorOffline => 'No connection, so the appointment was not saved. Check it and try again.';

  @override
  String get apptGroupToday => 'Today';

  @override
  String get apptGroupTomorrow => 'Tomorrow';

  @override
  String get apptGroupWeek => 'This week';

  @override
  String get apptGroupLater => 'Later';

  @override
  String get apptGroupPast => 'Past';

  @override
  String get apptKindWork => 'Work';

  @override
  String get apptKindErrand => 'Errand';

  @override
  String get apptKindMedical => 'Doctor and health';

  @override
  String get apptKindFamily => 'Family';

  @override
  String get apptKindPersonal => 'Personal';

  @override
  String get apptKindOther => 'Other';

  @override
  String get apptRepeatHourly => 'Every hour';

  @override
  String get apptRepeatDaily => 'Every day';

  @override
  String get apptRepeatWeekly => 'Every week';

  @override
  String get apptRepeatMonthly => 'Every month';

  @override
  String get apptRepeatOnce => 'Once';

  @override
  String apptClashTwo(String first, String second) {
    return '$first and $second';
  }

  @override
  String apptClashWarning(String names) {
    return 'Around the same time you have $names. You can save anyway or change the time.';
  }

  @override
  String get remDoseTitle => 'Medicine time';

  @override
  String get remDoseSpeech => 'It\'s time for your medicine. Take care.';

  @override
  String remDoseSpeechNamed(String medicine) {
    return 'Time for $medicine';
  }

  @override
  String remDoseBody(String medicine) {
    return 'Time for your $medicine dose';
  }

  @override
  String get remDoseTaken => 'Taken';

  @override
  String get remDoseSnooze => 'Snooze';

  @override
  String get remChannelTasbih => 'Zad: tasbih reminder';

  @override
  String get remChannelPet => 'Zad\'s companion';

  @override
  String get remChannelSeason => 'Zad: upcoming occasions';

  @override
  String get remChannelDocument => 'Zad: documents before they expire';

  @override
  String remPetThirsty(String name) {
    return '$name is thirsty';
  }

  @override
  String remPetHungry(String name) {
    return '$name is hungry';
  }

  @override
  String get remPetThirstyBody => 'One glass of water and he plays again. Come give him a drink.';

  @override
  String get remPetHungryBody => 'Waiting for you to feed him. He misses you.';

  @override
  String remPetCall1(String name) {
    return '$name is still waiting';
  }

  @override
  String get remPetCall1Body => 'His tummy has rumbled since morning. Just one bite?';

  @override
  String remPetCall2(String name) {
    return '$name is asking for you';
  }

  @override
  String get remPetCall2Body => 'He is sitting by an empty bowl. Come feed him.';

  @override
  String remPetCall3(String name) {
    return '$name is sad';
  }

  @override
  String get remPetCall3Body => 'A day without food. He looks worn out and is waiting.';

  @override
  String remPetCall4(String name) {
    return '$name misses you a lot';
  }

  @override
  String get remPetCall4Body => 'He will not play without you. One minute makes him happy.';

  @override
  String remPetCall5(String name) {
    return '$name is weak with hunger';
  }

  @override
  String get remPetCall5Body => 'Two days without food or water. He is still waiting.';

  @override
  String remPetCall6(String name) {
    return '$name is all alone';
  }

  @override
  String get remPetCall6Body => 'Every day he watches the door. Come reassure him.';

  @override
  String remNap1(String name) {
    return '$name fell asleep waiting';
  }

  @override
  String get remNap1Body => 'You have been away two days. Come wake him; he has seeds waiting as a welcome.';

  @override
  String remNap2(String name) {
    return '$name is still asleep';
  }

  @override
  String get remNap2Body => 'Log one expense and he wakes up happy, and your streak starts again.';

  @override
  String get remTasbihTitle => 'Time for tasbih';

  @override
  String get remTasbihBody => 'Your tree is waiting. Say some tasbih and grow it.';

  @override
  String get remSeasonRamadan => 'Ramadan';

  @override
  String get remSeasonFitr => 'Eid al-Fitr';

  @override
  String get remSeasonAdha => 'Eid al-Adha';

  @override
  String get remSeasonSchool => 'Back to school';

  @override
  String remSeasonTitle(String name) {
    return '$name is coming';
  }

  @override
  String remSeasonBody(String name) {
    return 'Get ready for $name costs. Start saving now.';
  }

  @override
  String remDocOwned(String title, String holder) {
    return '$holder: $title';
  }

  @override
  String remDocToday(String document) {
    return '$document expires today';
  }

  @override
  String remDocInDays(String document, int days) {
    return '$document expires in $days days';
  }

  @override
  String get remDocPassportBody => 'Many countries require six months of passport validity. If you plan to travel, renew early.';

  @override
  String remDocBody(String date) {
    return 'Last day $date. Start renewing early.';
  }

  @override
  String get achFirstStepName => 'First step';

  @override
  String get achFirstStepDesc => 'Add your first price';

  @override
  String get achRisingStarName => 'Rising star';

  @override
  String get achRisingStarDesc => 'Add 10 prices';

  @override
  String get achMarketAnalystName => 'Market analyst';

  @override
  String get achMarketAnalystDesc => 'Add 50 prices';

  @override
  String get achExpertReporterName => 'Expert reporter';

  @override
  String get achExpertReporterDesc => 'Add 100 prices';

  @override
  String get achOnFireName => 'A week in a row';

  @override
  String get achOnFireDesc => 'Contribute 7 days in a row';

  @override
  String get achConsistencyName => 'Patience and persistence';

  @override
  String get achConsistencyDesc => 'Reach 500 points';

  @override
  String get achFirstTransactionName => 'First transaction';

  @override
  String get achFirstTransactionDesc => 'Record your first transaction';

  @override
  String get achFirstReceiptName => 'First receipt';

  @override
  String get achFirstReceiptDesc => 'Snap your first receipt';

  @override
  String get achStreak7Name => '7-day streak';

  @override
  String get achStreak7Desc => 'Keep your streak for 7 days';

  @override
  String get achTasbihTreeName => 'Tasbih tree';

  @override
  String get achTasbihTreeDesc => 'Complete your first 99-tap tasbih tree';

  @override
  String get achSaved1000Name => 'A thousand saved';

  @override
  String get achSaved1000Desc => 'Save 1000 towards a goal';

  @override
  String get achZadoRun300Name => 'Zado Run';

  @override
  String get achZadoRun300Desc => 'Score 300 in Zado Run';

  @override
  String achProgressContributions(Object done, Object total) {
    return 'Contributions: $done/$total';
  }

  @override
  String achProgressStreak(Object done, Object total) {
    return 'Days in a row: $done/$total';
  }

  @override
  String achProgressPoints(Object done, Object total) {
    return 'Points: $done/$total';
  }

  @override
  String get supWelcome => 'Hi! I answer questions about using the Zad app: I can help you understand a feature or fix a technical problem. If your question is about your own data (spending, balance, subscriptions), ask the \"Zad\'s brain\" chat, the only one that sees your actual account.';

  @override
  String get supFallback => 'I can\'t answer right now. Try again in a little while. If the problem continues, open the crash log on this screen and send it to us: it has what we need to fix it.';

  @override
  String get supContactTeam => 'Contact the support team';

  @override
  String get supFormIntro => 'Describe the problem or complaint. It goes straight to the support team and they reply to your email.';

  @override
  String get supSubject => 'Subject';

  @override
  String get supSubjectHint => 'Example: the pharmacy page is empty';

  @override
  String get supDetails => 'Details';

  @override
  String get supAttachLog => 'Attach the crash log (helps us fix it faster)';

  @override
  String get supTicketSent => 'Your message reached the support team. They will reply to your email soon.';

  @override
  String get supMailOpened => 'We opened your email: press send and it will reach the support team';

  @override
  String supMailUs(Object email) {
    return 'Email us at $email';
  }

  @override
  String get supCrashLog => 'Crash log';

  @override
  String get supShareLogSubject => 'Share the log';

  @override
  String get supClearLog => 'Clear';

  @override
  String get supScreenTitle => 'App help';

  @override
  String get supScreenEyebrow => 'General questions: no access to your account';

  @override
  String get supInputHint => 'Write your message here...';

  @override
  String get supPersonBarText => 'A complaint or a problem? Contact the support team';

  @override
  String get supTyping => 'Typing...';

  @override
  String get tgNoApp => 'There is no Telegram app or browser on this device';

  @override
  String get tgLinkTitle => 'Link Telegram';

  @override
  String get tgLinkSubtitle => 'See your balance and transactions from the Zad bot';

  @override
  String get tgAlreadyLinked => 'Your account is already linked to Telegram';

  @override
  String get tgUnlink => 'Unlink';

  @override
  String get tgCodeFailed => 'We couldn\'t create a code. Try again';

  @override
  String get tgNewCode => 'New code';

  @override
  String get tgCodeCopied => 'Code copied';

  @override
  String get tgOpenBot => 'Open the bot and link automatically';

  @override
  String tgManualStart(Object command) {
    return 'Button not working? Send the bot: $command';
  }

  @override
  String get tgCodeValid => 'The code is valid for 10 minutes only. Tap it to copy';

  @override
  String get tgLinked => 'Linked to Telegram';

  @override
  String get tgBenefitVoice => 'Alerts you with a voice note in Zad\'s voice for what matters: a missed dose, an appointment coming up, a budget at risk';

  @override
  String get tgBenefitBank => 'Confirms any bank movement with you before it counts against your balance';

  @override
  String get tgBenefitShortages => 'Reminds you of shortages and upcoming bills';

  @override
  String get tgBenefitSummary => 'Sends you the home summary and a spending forecast';

  @override
  String get tgBenefitOneMessage => 'Record an expense with one message';

  @override
  String get tgPromptTitle => 'Let Zad talk to you on Telegram';

  @override
  String get tgPromptBody => 'Zad has a Telegram bot that brings you alerts and follow-ups. Install Telegram if you don\'t have it and link once: Zad will reach you with what matters even when the app is closed.';

  @override
  String get tgWithoutLink => 'Without linking, reports and voice alerts won\'t reach you outside the app, so Zad is incomplete.';

  @override
  String get tgBannerTitle => 'Link the Telegram bot (needed for the full experience)';

  @override
  String get tgBannerBody => 'Zad sends alerts and follow-ups through a Telegram bot. Install Telegram and link your account to receive them.';

  @override
  String get tgStartBot => 'Start the bot now';

  @override
  String get tgCardBody => 'Record expenses, ask Zad and get alerts. Link your account';

  @override
  String get plcPharmacy => 'Pharmacy';

  @override
  String get plcSupermarket => 'Supermarket';

  @override
  String get plcMall => 'Mall';

  @override
  String get plcAnyShop => 'Any shop';

  @override
  String get plcSessionExpired => 'Your session expired. Sign out, sign in again, then save the reminder.';

  @override
  String get plcSaveOffline => 'You\'re offline, so the reminder wasn\'t saved. Check your connection and try again.';

  @override
  String get plcSaveFailed => 'The reminder wasn\'t saved. Try again.';

  @override
  String get plcStillLearning => 'Still learning. After a few outings I\'ll know your regular shops and remind you of shortages before you go.';

  @override
  String get plcAddReminder => 'Place reminder';

  @override
  String get plcLearnedTitle => 'Learned from your outings';

  @override
  String get plcLearning => 'Looking at your outings…';

  @override
  String get plcOutingsTitle => 'Your outings';

  @override
  String plcAwayHours(Object hours, Object minutes) {
    return '$hours h $minutes min';
  }

  @override
  String plcAwayMinutes(Object minutes) {
    return '$minutes min';
  }

  @override
  String plcAway(Object time) {
    return 'Out for $time';
  }

  @override
  String get plcNoSpend => 'No spending';

  @override
  String get plcNoOutings => 'No outings recorded';

  @override
  String get plcForgetOuting => 'Delete this outing';

  @override
  String get plcArriveTitle => 'When you arrive somewhere';

  @override
  String get plcArriveEmpty => 'Tell Zad \"Remind me to get Panadol when I go to the pharmacy\" and it will say it aloud when you arrive.';

  @override
  String get plcCancelReminder => 'Cancel reminder';

  @override
  String get plcWhat => 'What should I remind you of?';

  @override
  String nbyMetres(Object metres) {
    return '$metres m';
  }

  @override
  String nbyKilometres(Object km) {
    return '$km km';
  }

  @override
  String get nbyBlockedTitle => 'Location is off for Zad';

  @override
  String get nbyBlockedBody => 'Turn it on in settings to see the shops around you.';

  @override
  String get nbyServiceOffTitle => 'Location is off on your phone';

  @override
  String get nbyServiceOffBody => 'Turn it on, then tap \"Find my location\".';

  @override
  String get nbyOpenLocationSettings => 'Open location settings';

  @override
  String get nbyStartTitle => 'Shall we see what\'s around you?';

  @override
  String get nbyStartBody => 'Tap \"Find my location\". We read it once when you tap and never track you.';

  @override
  String get nbyNoFix => 'I couldn\'t get your location. Try again outside or near a window.';

  @override
  String get nbyStale => 'I couldn\'t fetch the shops. This is the last list I have.';

  @override
  String get nbySupermarkets => 'Supermarkets';

  @override
  String nbyOnList(Object items) {
    return 'On your list: $items';
  }

  @override
  String get nbyPharmacies => 'Pharmacies';

  @override
  String nbyRunningOut(Object items) {
    return 'Running out: $items';
  }

  @override
  String get nbyDisclaimer => 'Distances come from open maps. No prices or offers.';

  @override
  String get nbyLocating => 'Finding you…';

  @override
  String get nbyLocate => 'Find my location';

  @override
  String get nbyRelocate => 'Update my location';

  @override
  String nbyNoneInRange(Object distance) {
    return 'Nothing within $distance. Widen the distance.';
  }

  @override
  String get faqBank => 'So that Zad can read bank messages: on Home, tap \"Turn on bank notification reading\" and follow the steps. If the switch is greyed out or \"Restricted setting\" appears: open \"App info\" → ⋮ at the top → \"Allow restricted settings\", then turn the permission on again. On Xiaomi and Oppo set the battery to \"No restrictions\" so it does not stop.';

  @override
  String get faqAllowance => 'Under \"Family\" → \"Children\'s allowance\" you find each child and their balance. \"Send allowance\" adds to the balance right away. A child can ask for an \"allowance\" (added if you approve) or \"buy something\" (deducted if you approve and the balance covers it).';

  @override
  String get faqReceipt => 'Snap the receipt with the camera button. Zad reads the amount, the items and the receipt date, and records it on that day. Check the amount and category before saving, and you can add the items to the pantry in the same step.';

  @override
  String get faqCountry => 'Country and currency are set at sign-up. To change them: \"My account\" → \"Settings\" → market. The time zone and reminder times follow the account\'s country.';

  @override
  String get faqVoice => 'Tap the microphone in the chat and speak; Zad answers by voice. If the reply is slow or there is no sound, check your connection and try again. The written reply stays visible in the chat.';

  @override
  String get faqAppointments => 'Appointments are under \"My appointments\" → \"New appointment\", or tell Zad in the chat \"Remind me of the doctor on Thursday at 5\". Medicines are under \"Family pharmacy\", where you can choose which family member each one is for.';

  @override
  String get faqFamily => 'Under \"Family\" create a new family and send the code to your relatives, or tap \"Join\" and enter the code you received. Only the admin can change roles and rewards.';

  @override
  String get faqPassword => 'On the sign-in screen tap \"Forgot your password?\" and enter your email; you will get a link to change it.';

  @override
  String get faqDeleteAccount => 'Delete your account from \"My account\" → \"Delete account\". It and your data are removed permanently after 14 days; sign in before then to restore it.';

  @override
  String get kagBrandXiaomi => 'Xiaomi / Redmi / POCO';

  @override
  String get kagStepsXiaomi => 'Settings → Apps → Zad → turn on \"Autostart\", and set \"Battery saver\" → \"No restrictions\".';

  @override
  String get kagBrandOppo => 'Oppo / Realme / OnePlus';

  @override
  String get kagStepsOppo => 'Settings → Battery → Zad → \"Allow background activity\", and turn on \"Autostart\".';

  @override
  String get kagBrandVivo => 'Vivo';

  @override
  String get kagStepsVivo => 'Settings → Battery → \"High background power consumption\" → Zad, and turn on \"Autostart\".';

  @override
  String get kagBrandHuawei => 'Huawei / Honor';

  @override
  String get kagStepsHuawei => 'Settings → Battery → App launch → Zad → \"Manage manually\" and turn on all three options.';

  @override
  String get kagBrandSamsung => 'Samsung';

  @override
  String get kagStepsSamsung => 'Settings → Apps → Zad → Battery → \"Unrestricted\", and remove it from \"Sleeping apps\".';

  @override
  String get kagBrandOther => 'Other phones';

  @override
  String get kagStepsOther => 'App info → Battery → \"No restrictions\".';

  @override
  String get kagTitleOk => 'Battery saving won\'t close Zad';

  @override
  String get kagTitle => 'Keeping Zad awake in the background';

  @override
  String get kagBodyOk => 'If your phone is a Xiaomi, Oppo, Realme or Vivo, also check that \"Autostart\" is on.';

  @override
  String get kagBody => 'Many phones close apps to save battery, which stops street alerts, reminders and bank reading. One step in settings fixes it.';

  @override
  String get kagHideSteps => 'Hide the steps';

  @override
  String get kagShowSteps => 'Steps for my phone';

  @override
  String get kagOpenSettings => 'Open Zad\'s settings';

  @override
  String get salOnHome => 'On. Zad knows your home and will remind you at the shops.';

  @override
  String get salOnLearning => 'On. Zad learns where home is over two nights.';

  @override
  String get salNeedsAlways => 'Needs \"Allow all the time\" to work while the app is closed';

  @override
  String get salNeedsLocation => 'Location is off or denied on your phone';

  @override
  String get salNoFix => 'We couldn\'t find you right now. Try again outdoors.';

  @override
  String get salFailed => 'Android refused to register the shops. Try again.';

  @override
  String get salOff => 'Zad reminds you of what you need when you pass a market or pharmacy';

  @override
  String get salSection => 'While you are out';

  @override
  String get salSwitch => 'Alerts near shops';

  @override
  String get salWhyTitle => 'Zad with you on the street';

  @override
  String get salWhyShops => 'Passing a market or pharmacy? Zad tells you what is missing at home and which medicines are running out.';

  @override
  String get salWhyHome => 'Back home after an outing? It tells you how much you spent and where. Your home location stays on your phone; the server only knows when you left and came back.';

  @override
  String get salWhyBattery => 'Android watches for the shops, not an always-on GPS, so the battery isn\'t affected. You can turn it off here at any time.';

  @override
  String get salWhyNext => 'In the next step choose \"Allow all the time\".';

  @override
  String get salContinue => 'Continue';

  @override
  String get occNewYearTitle => 'Happy New Year!';

  @override
  String occNewYearAsk(int year) {
    return 'Want Zad to draft your $year money goals in one tap?';
  }

  @override
  String occNewYearAskGulf(int year) {
    return 'Want Zad to draft your $year money goals in one tap?';
  }

  @override
  String get occNewYearAction => 'Prepare it';

  @override
  String occNewYearPrompt(int year) {
    return 'Draft my $year money goals from my real numbers and spending, and suggest goals for me to confirm.';
  }

  @override
  String get occRamadanTitle => 'Ramadan Kareem';

  @override
  String get occRamadanAsk => 'Shall I make a Ramadan shopping list from what the house is missing?';

  @override
  String get occRamadanAskGulf => 'Shall I make a Ramadan shopping list from what the house is missing?';

  @override
  String get occRamadanAction => 'Make the list';

  @override
  String get occRamadanPrompt => 'Make a Ramadan shopping list from what the house is really missing, and add it to the shopping list within budget.';

  @override
  String get occFitrTitle => 'Happy Eid al-Fitr!';

  @override
  String get occFitrAsk => 'Shall I set an Eid budget (gifts, clothes, invitations) from what you have?';

  @override
  String get occFitrAskGulf => 'Shall I set an Eid budget (gifts, clothes, invitations) from what you have?';

  @override
  String get occEidAction => 'Do it';

  @override
  String get occFitrPrompt => 'Make me an Eid al-Fitr budget: gifts, clothes and invitations, from what I have, without going over budget.';

  @override
  String get occAdhaTitle => 'Happy Eid al-Adha!';

  @override
  String get occAdhaAsk => 'Shall I set an Eid budget from what you have?';

  @override
  String get occAdhaAskGulf => 'Shall I set an Eid budget from what you have?';

  @override
  String get occAdhaPrompt => 'Make me an Eid al-Adha budget from what I have: gifts, invitations, and the sacrifice if we offer one.';

  @override
  String get occHijriTitle => 'Happy Islamic New Year';

  @override
  String get occHijriAsk => 'Shall we review your goals and see how they are going?';

  @override
  String get occHijriAskGulf => 'Shall we review your goals and see how they are going?';

  @override
  String get occHijriAction => 'Review them';

  @override
  String get occHijriPrompt => 'Review my goals, tell me how each one is going, and suggest a small step for the ones behind.';

  @override
  String get occMotherTitle => 'Happy Mother’s Day';

  @override
  String get occMotherAsk => 'Shall I suggest a Mother’s Day gift within budget?';

  @override
  String get occMotherAskGulf => 'Shall I suggest a Mother’s Day gift within budget?';

  @override
  String get occSuggestAction => 'Suggest';

  @override
  String get occMotherPrompt => 'Suggest a Mother’s Day gift within my budget.';

  @override
  String get occOwnAnnivTitle => 'Happy anniversary';

  @override
  String get occOwnAnnivAsk => 'Shall I suggest a night out within budget?';

  @override
  String get occOwnAnnivAskGulf => 'Shall I suggest a night out within budget?';

  @override
  String get occOwnAnnivPrompt => 'Today is our wedding anniversary. Suggest a night out within my budget.';

  @override
  String get occOwnAnnivSoonTitle => 'Your anniversary is in 3 days';

  @override
  String get occOwnAnnivSoonAsk => 'Shall I suggest a gift or an outing within budget?';

  @override
  String get occOwnAnnivSoonAskGulf => 'Shall I suggest a gift or an outing within budget?';

  @override
  String occOwnAnnivSoonPrompt(String date) {
    return 'Our anniversary is on $date. Suggest a gift or an outing within my budget.';
  }

  @override
  String occBirthdayOf(String name) {
    return '$name’s birthday';
  }

  @override
  String occAnniversaryOf(String name) {
    return '$name’s wedding anniversary';
  }

  @override
  String occTodayTitle(String what) {
    return 'Today: $what';
  }

  @override
  String get occTodayAsk => 'Shall I write a greeting you can send?';

  @override
  String get occTodayAskGulf => 'Shall I write a greeting you can send?';

  @override
  String get occTodayAction => 'Write it';

  @override
  String occTodayPrompt(String what) {
    return 'Today is $what. Write me a short, warm greeting to send.';
  }

  @override
  String occSoonTitle(String what) {
    return '$what is in 3 days';
  }

  @override
  String get occSoonAsk => 'Shall I suggest a gift within budget and set the money aside?';

  @override
  String get occSoonAskGulf => 'Shall I suggest a gift within budget and set the money aside?';

  @override
  String get occSoonAction => 'Suggest a gift';

  @override
  String occSoonPrompt(String what, String date) {
    return '$what is on $date. Suggest two gift ideas within my budget, and if I agree set the money aside as a goal until then.';
  }

  @override
  String get briefToday => 'today';

  @override
  String get briefTomorrow => 'tomorrow';

  @override
  String get briefAfterTomorrow => 'the day after tomorrow';

  @override
  String briefInDays(int days) {
    return 'in $days days';
  }

  @override
  String briefDoseTitle(String name) {
    return 'Time for your $name dose';
  }

  @override
  String briefDoseDetail(String time) {
    return 'Due at $time. Tap “Taken” once you have it.';
  }

  @override
  String briefMissedTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count missed doses',
      one: 'A missed dose',
    );
    return '$_temp0';
  }

  @override
  String get briefMissedDetail => 'Open the pharmacy and record what was taken';

  @override
  String briefOverspentTitle(String amount) {
    return 'You spent $amount more than you had';
  }

  @override
  String get briefOverspentDetail => 'See My money. Zad can suggest where to cut.';

  @override
  String briefInstalment(String name, String when) {
    return '$name instalment $when';
  }

  @override
  String briefRenewal(String name, String when) {
    return '$name $when';
  }

  @override
  String get briefListComma => ', ';

  @override
  String briefMore(int count) {
    return ' and $count more';
  }

  @override
  String briefShortTitle(String names) {
    return 'You are short of $names';
  }

  @override
  String get briefShortDetail => 'Open My home and add them to the shopping list';

  @override
  String briefAbout(String when) {
    return 'about $when';
  }

  @override
  String briefRunningTitle(String names) {
    return 'Running out soon: $names';
  }

  @override
  String get briefRunningEstimate => 'An estimate from your usage so far. Add them to the shopping list?';

  @override
  String get briefRunningRate => 'From your usage rate. Add them to the shopping list?';

  @override
  String briefFamilyTitle(String names) {
    return 'From the family chat: $names';
  }

  @override
  String get briefFamilyNobody => 'Someone said these are missing. Add them to the shopping list?';

  @override
  String get briefAndJoin => ' and ';

  @override
  String briefFamilySaid(int count, String who) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$who said these are missing. Add them to the shopping list?',
      one: '$who said these are missing. Add them to the shopping list?',
    );
    return '$_temp0';
  }

  @override
  String get closeDayTitle => 'Close your day';

  @override
  String get closeDayIntro => 'Any answer closes your day, and your companion has dinner.';

  @override
  String get closeDayAllGood => 'All good';

  @override
  String get closeDayCash => 'I spent cash';

  @override
  String get closeDayMissing => 'Something is missing';

  @override
  String get closeDayLinkBank => 'Link the bank so I can see it myself';

  @override
  String get closeDayOffline => 'No connection. Close your day when it is back.';

  @override
  String get closeDayFailed => 'I could not close your day. Try again.';

  @override
  String get closeDayNothing => 'I saw no spending today. Did you spend any cash?';

  @override
  String get closeDayUnnamed => 'Expense';

  @override
  String closeDayThings(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: 'one item',
    );
    return '$_temp0';
  }

  @override
  String closeDayAndMore(int count) {
    return ' and $count more';
  }

  @override
  String closeDaySeen(String things, String listed, String more) {
    return 'Today I saw $things: $listed$more. Anything in cash?';
  }

  @override
  String get closeDayAlready => 'Your day is already closed';

  @override
  String closeDayPoints(int xp) {
    return ' +$xp points for your companion';
  }

  @override
  String get closeDayDinner => ', and it had dinner';

  @override
  String closeDayDone(String points, String dinner) {
    return 'Your day is closed$points$dinner';
  }

  @override
  String get questionYes => 'Yes';

  @override
  String get questionNo => 'No';

  @override
  String get questionBookAnyway => 'Book it anyway';

  @override
  String get questionOpenCamera => 'Open the camera';

  @override
  String get questionSend => 'Send';

  @override
  String get insightsTitle => 'Zad’s smart view';

  @override
  String get insightsRegion => 'Country and currency';

  @override
  String get insightsWarning => 'Warning';

  @override
  String get insightsInfo => 'Info';

  @override
  String get insightsNotRelevant => 'Not important';

  @override
  String get insightsWrongNumber => 'The number is wrong';

  @override
  String get insightsAlreadyKnew => 'Already knew';

  @override
  String localBudgetTitle(String category) {
    return 'The $category budget is almost used up';
  }

  @override
  String localBudgetBody(String spent, String budget, String category) {
    return 'You spent $spent of $budget on $category this month.';
  }

  @override
  String localSubIdleTitle(String name) {
    return 'Unused subscription: $name';
  }

  @override
  String localSubIdleBody(String name, String amount) {
    return 'No recent activity for $name. Cancelling could save $amount a year.';
  }

  @override
  String localSubCostlyTitle(String name) {
    return 'Expensive subscription: $name';
  }

  @override
  String localSubCostlyBody(String amount) {
    return 'This subscription costs you $amount a year. Is it worth keeping?';
  }

  @override
  String get localWelcomeTitle => 'Welcome to Zad';

  @override
  String get localWelcomeBody => 'Add transactions or pantry items so we can analyse your data and give smart suggestions.';

  @override
  String get smartBudgetHead => 'Budget alert';

  @override
  String smartBudgetTitle(int pct) {
    return 'Budget alert — $pct%';
  }

  @override
  String smartBudgetBody(String spent, String limit) {
    return 'You have spent $spent of your $limit budget. Check your spending!';
  }

  @override
  String smartRenewTitle(String name) {
    return '$name renews soon!';
  }

  @override
  String smartRenewBody(String name, String amount, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'in $days days',
      one: 'in 1 day',
      zero: 'today',
    );
    return 'Your $name subscription renews for $amount $_temp0.';
  }

  @override
  String get smartLowTitle => 'Low stock';

  @override
  String smartLowBody(String items) {
    return 'These items were added to your shopping list: $items';
  }

  @override
  String smartCheckTitle(String name) {
    return 'Out of $name?';
  }

  @override
  String smartCheckBody(String name) {
    return 'By your usual pace, $name should be running out. Open your pantry and update the quantity so I learn better.';
  }

  @override
  String get pushChannelName => 'Zad alerts';

  @override
  String get pushChannelDescription => 'Timely alerts from your Zad assistant';

  @override
  String get pushListen => 'Listen to Zad';

  @override
  String get pushYesMe => 'Yes, it was me';

  @override
  String get pushNotMe => 'Not me';

  @override
  String get sharingTitle => 'You are sharing your arrivals and departures';

  @override
  String sharingBody(String who, String places) {
    return '$who can see when you arrive at or leave: $places. Not your location all the time. You can stop it from “My family”.';
  }

  @override
  String get sharingSomeone => 'Someone in the family';

  @override
  String get sharingAnd => ' and ';

  @override
  String get sharingChannelName => 'Sharing places with family';

  @override
  String get sharingChannelDescription => 'Stays visible while arrivals and departures are shared';

  @override
  String get flqOk => 'OK';

  @override
  String get flqSoon => 'I\'ll be there soon';

  @override
  String get flqMilk => 'Add milk to the list';

  @override
  String get flqBread => 'Add bread to the list';

  @override
  String get flqAllowance => 'I need pocket money';

  @override
  String get flqOrderFood => 'Shall we order food?';

  @override
  String get flqWellDone => 'Well done, everyone!';

  @override
  String get flqThanks => 'Thank you so much';

  @override
  String get flqBless => 'Bless you all';

  @override
  String get flqTasbih => 'Keep up the tasbih!';

  @override
  String get flLoadFailed => 'I couldn\'t load the family data. Pull down to try again.';

  @override
  String get flMessageFailed => 'The message wasn\'t sent. Check your connection.';

  @override
  String get flItemUnclear => 'Please name the item clearly. Example: \'add milk\'';

  @override
  String flItemAdded(Object name) {
    return '\'$name\' was added to the shopping list';
  }

  @override
  String flItemError(Object name) {
    return 'Sorry, something went wrong adding \'$name\'';
  }

  @override
  String flTaskAdded(Object name, Object title) {
    return 'Task added for $name: \'$title\'';
  }

  @override
  String get flAiBusy => 'The AI is a bit busy right now. Try again in a moment.';

  @override
  String get flPauseAdminOnly => 'Only an admin can change the thinking pause.';

  @override
  String get flPauseFailed => 'I couldn\'t change the thinking pause. Try again.';

  @override
  String get flServerUnreachable => 'I couldn\'t reach the server. Try again.';

  @override
  String get flAllowanceAdminOnly => 'Only an admin can send an allowance.';

  @override
  String get flAllowanceAmount => 'Enter an amount greater than zero.';

  @override
  String get flAllowanceFailed => 'I couldn\'t send the allowance. Try again.';

  @override
  String flAllowanceSent(Object amount, Object name) {
    return 'I sent $name an allowance of $amount';
  }

  @override
  String get flSos => 'Attention please, emergency!';

  @override
  String get flDecideAdminOnly => 'Only an admin can decide this.';

  @override
  String get flDecideNoBalance => 'Their balance doesn\'t cover this request. Send an allowance first, then approve.';

  @override
  String get flDecideFailed => 'I couldn\'t save the decision. Try again.';

  @override
  String flApproved(Object request) {
    return 'Request approved: $request';
  }

  @override
  String flRejected(Object request) {
    return 'Request declined: $request';
  }

  @override
  String get flPollClosed => 'The poll is already closed.';

  @override
  String get flVoteFailed => 'Your vote wasn\'t saved. Try again.';

  @override
  String get flPollCloseForbidden => 'Only whoever opened the poll or an admin can close it.';

  @override
  String get flPollCloseFailed => 'I couldn\'t close the poll. Try again.';

  @override
  String get flEditNotSaved => 'The change wasn\'t saved.';

  @override
  String get flRewardAdminOnly => 'Only an admin can set a reward.';

  @override
  String get flChoreNotAdded => 'The task wasn\'t added. Try again.';

  @override
  String get flUndoAdminOnly => 'Only an admin can undo a completed task.';

  @override
  String get flChoreNotYours => 'That\'s someone else\'s task.';

  @override
  String get flChoreUpdateFailed => 'I couldn\'t update the task.';

  @override
  String flChorePaid(Object amount) {
    return 'Great job! $amount was added to the balance.';
  }

  @override
  String get flItemNotAdded => 'The item wasn\'t added. Try again.';

  @override
  String get flLimitsAdminOnly => 'Only an admin can set spending limits.';

  @override
  String get flLimitsNotSaved => 'The limits weren\'t saved. Try again.';

  @override
  String get flGoalNoSuggestion => 'Zad couldn\'t suggest a goal right now. Try again.';

  @override
  String get flGoalNotSaved => 'The goal wasn\'t saved. Try again.';

  @override
  String get proposalAlreadyPosted => 'It was already recorded, so nothing was repeated.';

  @override
  String get proposalPosted => 'Done, it\'s recorded.';

  @override
  String get proposalAlreadyRejected => 'It was already rejected.';

  @override
  String get proposalRejected => 'Done, it won\'t be counted.';

  @override
  String get proposalMerged => 'We treated them as one transaction, so it won\'t be counted twice.';

  @override
  String get proposalExpired => 'This request is more than a week old and has expired.';

  @override
  String get proposalPostpone4h => 'Postpone 4 hours';

  @override
  String get proposalPickDirection => 'Pick the direction';

  @override
  String get proposalIncomeExpected => 'Expected income';

  @override
  String get proposalTransferExpected => 'Expected transfer';

  @override
  String get proposalExpenseExpected => 'Expected expense';

  @override
  String proposalSource(String source) {
    return 'Source: $source';
  }

  @override
  String get proposalBalanceUnchanged => 'Your balance won\'t change before you decide.';

  @override
  String get proposalDecideFailed => 'The decision could not be applied. Try again.';

  @override
  String get proposalDeciding => 'Applying the decision…';

  @override
  String get proposalDuplicateQuestion => 'Another transaction with the same amount came in at about the same time. Is it the same transaction?';

  @override
  String get proposalSameTransaction => 'Same transaction';

  @override
  String get proposalSeparateTransaction => 'A different one';

  @override
  String get proposalDirectionWrong => 'Wrong direction?';

  @override
  String get proposalLoadFailed => 'Couldn\'t load the requests';

  @override
  String get proposalNothingWaiting => 'Nothing is waiting for you';

  @override
  String get proposalBankWaitingHint => 'When a bank message needs your confirmation, you\'ll find it here.';

  @override
  String get proposalKindTransfer => 'Transfer';

  @override
  String get familyRoleAdmin => 'Admin';

  @override
  String get familyRoleMember => 'Member';

  @override
  String get familyRoleChild => 'Child';

  @override
  String get familyFailInvalidCode => 'That code isn\'t right. Get a new one from the family admin.';

  @override
  String get familyFailTooMany => 'Too many codes tried. Wait an hour and try again.';

  @override
  String get familyFailAlreadyInFamily => 'You\'re already in a family. Leave it first.';

  @override
  String get familyFailLastAdmin => 'You\'re the last admin. Make someone else an admin first.';

  @override
  String get familyFailNotAllowed => 'This is for admins only.';

  @override
  String get familyFailOffline => 'This needs an internet connection.';

  @override
  String get familyFailUnknown => 'Something went wrong. Try again.';

  @override
  String famDoneTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks',
      one: '1 task',
    );
    return '$_temp0';
  }

  @override
  String famTreeScore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasbih',
      one: '1 tasbih',
    );
    return '$_temp0';
  }

  @override
  String get famSavingsGoalTitle => 'Savings goal';

  @override
  String get famNoLimit => 'No limit';

  @override
  String get famGroceriesTitle => 'Shared groceries';

  @override
  String get famGroceriesSubtitle => 'The list of things family members added or Zad suggested.';

  @override
  String get famNoGroceryRequests => 'No grocery requests right now.';

  @override
  String get famGroceryHint => 'Type \"add milk\" in the chat or tap + at the top.';

  @override
  String get famExpensesTitle => 'Children\'s spending';

  @override
  String get famChildrenOverview => 'An overview of the children\'s balances and requests';

  @override
  String get famNoChildrenYet => 'No children added yet';

  @override
  String get famSetChildHint => 'On the members page, set any member to \"child\".';

  @override
  String get famThinkPause => '24-hour pause to think';

  @override
  String get famThinkPauseHint => 'A purchase request isn\'t approved until a day after it was sent. Declining works any time, and allowance requests aren\'t affected.';

  @override
  String famChildExpenseTitle(String alias) {
    return 'Allowance for $alias';
  }

  @override
  String get famAddedToBalance => 'Added to their balance straight away';

  @override
  String get famTransferAction => 'Send';

  @override
  String famBalanceLine(String amount) {
    return 'Balance: $amount';
  }

  @override
  String famGoalLine(String amount) {
    return 'Goal: $amount';
  }

  @override
  String famChoresProgress(int done, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: 'tasks',
      one: 'task',
    );
    return '$done/$total $_temp0';
  }

  @override
  String get famSendAllowance => 'Send allowance';

  @override
  String get famMonthlySpending => 'Monthly spending';

  @override
  String famPendingRequests(int count) {
    return 'Pending requests ($count)';
  }

  @override
  String get famApprove => 'Approve';

  @override
  String get famBudgetRewards => 'Budget and rewards';

  @override
  String get famSavingsGoalFamily => 'Family savings goal';

  @override
  String get famNoGoalThisMonth => 'No savings goal for this month yet';

  @override
  String get famSuggestGoal => 'Suggest a goal with AI';

  @override
  String get famNoChildrenForStats => 'No children added to show their stats.';

  @override
  String get famChildBalanceStats => 'Children\'s balance stats';

  @override
  String get famTotalRewardsPaid => 'Total rewards paid';

  @override
  String famGoalSummary(String amount, int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'Goal: $amount over $_temp0';
  }

  @override
  String get famApproveGoal => 'Approve goal';

  @override
  String get famChatStartHint => 'Start the chat by sending the first message to your family';

  @override
  String get famChatAddChores => 'Add chores';

  @override
  String get famChatRequestGroceries => 'Request groceries';

  @override
  String get famChatAskZad => 'Ask @Zad';

  @override
  String get famUnpin => 'Unpin';

  @override
  String get famPin => 'Pin';

  @override
  String get famReact => 'React';

  @override
  String famEmergencyFrom(String alias) {
    return 'Emergency call from $alias!';
  }

  @override
  String famPurchaseFrom(String alias) {
    return 'Purchase request from $alias';
  }

  @override
  String get famApproveAndDeduct => 'Approve and deduct';

  @override
  String get famApproved => 'Approved';

  @override
  String get famRejected => 'Rejected';

  @override
  String famVoteFrom(String alias) {
    return 'Vote from $alias';
  }

  @override
  String famPollCloses(String time, String closesIn) {
    return '$time · Closes $closesIn';
  }

  @override
  String get famClosePoll => 'Close poll';

  @override
  String get famPollNoVotes => 'Closed with no votes';

  @override
  String get famPollTie => 'Closed in a tie — the decision is yours';

  @override
  String famPollAdultsAgreed(String option) {
    return 'The adults all agreed on «$option»';
  }

  @override
  String famPollMajority(String option) {
    return 'The majority chose «$option»';
  }

  @override
  String get famClosesInHour => 'in an hour';

  @override
  String famClosesInHours(int hours) {
    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hours hours',
      one: '1 hour',
    );
    return 'in $_temp0';
  }

  @override
  String get famClosesTomorrow => 'tomorrow';

  @override
  String famClosesInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days days',
      one: '1 day',
    );
    return 'in $_temp0';
  }

  @override
  String get famComposerHint => 'Write a message or @Zad...';

  @override
  String get alsOn => 'On: Zad can alert you even when the app is closed';

  @override
  String get alsOff => 'Off: Zad\'s alerts will not reach you';

  @override
  String get alsChecking => 'Checking…';

  @override
  String get alsTitle => 'Alerts';

  @override
  String get alsPhone => 'Zad\'s alerts on this phone';

  @override
  String get alsOpenSystem => 'Open system settings';

  @override
  String get alsTurnOn => 'Turn alerts on';

  @override
  String get adEarned => 'Your reward is on its way…';

  @override
  String get adDismissed => 'The ad was closed before the reward.';

  @override
  String get adNoneNow => 'No ad right now. Try again in a while.';

  @override
  String get adDoneToday => 'Today\'s ads are used up';

  @override
  String get adNextInMinute => 'Next ad in a minute';

  @override
  String adWeekSeen(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'You watched $n ads this week',
      one: 'You watched 1 ad this week',
    );
    return '$_temp0';
  }

  @override
  String adWeekBody(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'About $n minutes of your time.',
      one: 'About 1 minute of your time.',
    );
    return '$_temp0 A subscription has no ads at all, and more tries.';
  }

  @override
  String get adWeekPlans => 'See the plans';

  @override
  String get adWeekLater => 'Not now';

  @override
  String get camSheetTitle => 'Smart Zad camera';

  @override
  String get camSheetPrescription => 'Prescription';

  @override
  String get camSheetTimetable => 'Class timetable';

  @override
  String get camSheetCancel => 'Cancel';

  @override
  String get lbTitle => 'Our family\'s garden';

  @override
  String get lbSubtitle => 'Family tasbih ranking';

  @override
  String lbStreak(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n days in a row',
      one: '1 day in a row',
    );
    return '$_temp0';
  }

  @override
  String get lbWho => 'Who will beat us this week?';

  @override
  String get lbTry => 'Get Zad and try a week with your family';

  @override
  String get lbSubject => 'Share the ranking';

  @override
  String get affBuyAmazon => 'Buy on Amazon';

  @override
  String get mktSaveFailed => 'We could not save your choice. Try again.';

  @override
  String get mktTitle => 'Where is home?';

  @override
  String get mktState => 'Zad speaks your way and counts in your country\'s currency';

  @override
  String get mktContinue => 'Continue';

  @override
  String get billPending => 'Google Play is still confirming the payment. The plan starts as soon as it is done.';

  @override
  String get billCanceled => 'Payment cancelled.';

  @override
  String billRefused(String why) {
    return 'Google Play refused the payment: $why';
  }

  @override
  String get billUnknown => 'unknown error';

  @override
  String get billNotGranted => 'Google confirmed the payment but the plan did not start. Contact support.';

  @override
  String get billPetAdded => 'Added to the companion\'s wardrobe';

  @override
  String get billGranted => 'Your plan is active';

  @override
  String get billRetryLater => 'We could not start the plan right now. We will try again when you open Zad.';

  @override
  String get briefTook => 'Taken';

  @override
  String get briefAddThem => 'Add them';

  @override
  String authConfirmSent(String email) {
    return 'We sent a confirmation link to $email. Open it and come back.';
  }

  @override
  String get authResetIfKnown => 'If this email has an account, a link to change the password is on its way.';

  @override
  String get whenNow => 'Just now';

  @override
  String whenMinutes(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n minutes ago',
      one: '1 minute ago',
    );
    return '$_temp0';
  }

  @override
  String whenHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: '$n hours ago',
      one: '1 hour ago',
    );
    return '$_temp0';
  }

  @override
  String get whenYesterday => 'Yesterday';

  @override
  String get kidsHeroName => 'Champ';

  @override
  String get famLimitDaily => 'Daily';

  @override
  String get refusalNoAttempts => 'Not enough tries left';

  @override
  String get refusalWait => 'Wait a little';

  @override
  String famAskMoney(String amount) {
    return 'I need pocket money: $amount';
  }

  @override
  String famAskMoneyWhy(String amount, String why) {
    return 'I need pocket money: $amount — $why';
  }

  @override
  String famAskBuy(String amount, String what) {
    return 'I need $amount to buy $what';
  }

  @override
  String get famPauseUnknown => 'Thinking pause is on: the request is not 24 hours old yet. Or refuse it now if you are not convinced.';

  @override
  String famPauseHours(int n) {
    String _temp0 = intl.Intl.pluralLogic(
      n,
      locale: localeName,
      other: 'Thinking pause: you can approve in $n hours.',
      one: 'Thinking pause: you can approve within an hour.',
    );
    return '$_temp0 Or refuse it now if you are not convinced.';
  }

  @override
  String tsbStage(String level) {
    String _temp0 = intl.Intl.selectLogic(
      level,
      {
        'l5': 'fruiting',
        'l4': 'tree',
        'l3': 'seedling',
        'l2': 'sprouted seed',
        'other': 'seed',
      },
    );
    return '$_temp0';
  }

  @override
  String tsbSaidStage(String tree, String stage) {
    return 'Tasbih: $tree reached the $stage stage!';
  }

  @override
  String tsbSaidScore(String tree, int n) {
    return '$tree reached $n tasbih!';
  }

  @override
  String tsbSaidFruit(String tree) {
    return 'Congratulations! $tree bore fruit for the first time!';
  }

  @override
  String tsbSaidStreak(String tree, int n) {
    return '$tree has been active $n days in a row! Keep going!';
  }

  @override
  String get tsbSeedName => 'Seed';

  @override
  String memScope(String scope) {
    String _temp0 = intl.Intl.selectLogic(
      scope,
      {
        'general': 'About you',
        'spending_pattern': 'Your spending',
        'cycle_pattern': 'Pay cycle',
        'weekly_synthesis': 'Week in short',
        'data_quality': 'Data accuracy',
        'dismissal': 'An alert you dismissed',
        'proactive_dismissal': 'An alert you dismissed',
        'other': 'Note',
      },
    );
    return '$_temp0';
  }

  @override
  String get memFailOffline => 'No connection right now. Try when you are back online';

  @override
  String get memFailNotSaved => 'I could not save that, try again';

  @override
  String quietExams(String date) {
    return 'Exam time: Zad keeps alerts quiet until $date';
  }

  @override
  String quietUntil(String date) {
    return 'Zad keeps alerts quiet until $date. Doses and appointments stay as they are';
  }

  @override
  String orbState(String state) {
    String _temp0 = intl.Intl.selectLogic(
      state,
      {
        'idle': 'Zad: calm',
        'listening': 'Zad: listening',
        'focused': 'Zad: thinking',
        'speaking': 'Zad: speaking',
        'happy': 'Zad: happy',
        'alert': 'Zad: alert',
        'celebrating': 'Zad: celebrating',
        'sad': 'Zad: sad',
        'hungry': 'Zad: hungry',
        'thirsty': 'Zad: thirsty',
        'sleepy': 'Zad: sleepy',
        'other': 'Zad',
      },
    );
    return '$_temp0';
  }

  @override
  String orbAsleep(String name) {
    return '$name is asleep';
  }

  @override
  String get permExactAlarmsTitle => 'Alarms on time';

  @override
  String get permExactAlarmsWhy => 'So medicine and suhoor alarms ring at the exact minute, not late.';

  @override
  String get alarmTestCta => 'Test the alarm';

  @override
  String get alarmTestSoon => 'It rings in 5 seconds. Lock the screen and listen.';

  @override
  String get alarmTestBody => 'The alarm works. Medicine reminders ring with this same sound.';

  @override
  String get alarmTestBlocked => 'Zad\'s notifications are off, so the alarm cannot ring. Turn them on in phone settings.';

  @override
  String get phClockCta => 'Add to phone clock';

  @override
  String phClockBody(String times) {
    return 'A daily alarm goes into the Clock app: $times. It stays until you delete it there, and Zad\'s own reminder keeps working too.';
  }

  @override
  String get phClockDone => 'The times were sent to the Clock app.';

  @override
  String get pushQuietChannelName => 'Quiet night alerts';

  @override
  String get pushQuietChannelDescription => 'Zad alerts during sleep hours, without sound';

  @override
  String get pushFamilyChatChannelName => 'Family chat';

  @override
  String get pushFamilyChatChannelDescription => 'Messages from your family';

  @override
  String get pushPlaceChannelName => 'Place reminders';

  @override
  String get pushPlaceChannelDescription => 'An audible alert when you reach a place with a reminder';

  @override
  String get pushSosChannelName => 'Emergency call';

  @override
  String get pushSosChannelDescription => 'A cry for help from someone in the family';

  @override
  String get alarmChannelName => 'Zad alarms';

  @override
  String get actionPhoto => 'Photo';

  @override
  String get actionTalk => 'Talk';

  @override
  String get pantryPhoto => 'Pantry photo';

  @override
  String get homeShopTabShein => 'SHEIN';

  @override
  String get homeShopTabDeals => 'Deals near you';

  @override
  String get homeShopTabPicks => 'Trending';

  @override
  String get glPickUnitTitle => 'Which unit does your meter show?';

  @override
  String get glPickUnitBody => 'It is written on the meter screen, next to the number.';

  @override
  String glUnitDiffers(String unit) {
    return 'The meter in the photo reads $unit, and you chose the other unit. Switch and continue with this number? Any low and high limits you wrote are cleared, and you write them again in the new unit.';
  }

  @override
  String get glUnitSwitch => 'Switch and continue';

  @override
  String get glUnitKeep => 'No, I will type it';

  @override
  String get camBlockedTitle => 'Zad cannot use the camera';

  @override
  String get camBlockedBody => 'Turn on the camera permission in your phone settings, then come back and take the photo.';

  @override
  String get camLostTitle => 'Your photo is back';

  @override
  String get camLostBody => 'Your phone closed Zad while the camera was open, but the photo was not lost.';

  @override
  String get camLostRead => 'Read it';

  @override
  String get glPhotoSugar => 'Glucose meter photo';

  @override
  String get homeRefillTitle => 'Medicines to buy again';

  @override
  String get marketSearchHint => 'Search your country or currency';

  @override
  String get stmtUnreadable => 'I could not read this file. Send a CSV, a PDF or a photo of the statement.';

  @override
  String get stmtTooBig => 'This file is over 10 MB. Send the statement month by month, or photograph the pages.';

  @override
  String get stmtNothingFound => 'I found no transactions I can read in this statement. Try a clearer photo, or a PDF from your bank\'s app.';

  @override
  String get stmtOffline => 'I could not reach the server. Check your connection and try again.';

  @override
  String stmtImported(int added, int skipped) {
    return 'Added $added transactions, $skipped were already recorded';
  }

  @override
  String stmtImportCount(int count) {
    return 'Import $count transactions';
  }

  @override
  String get voiceChannelPrayer => 'Zad\'s voice: prayer';

  @override
  String get voiceChannelShortage => 'Zad\'s voice: running out';

  @override
  String get voiceChannelAppointment => 'Zad\'s voice: appointments';

  @override
  String alarmNoticeZadRings(String time) {
    return 'Zad will ring at $time. Tap to put it in the phone clock too.';
  }

  @override
  String get psSoundZad => 'Zad tone';

  @override
  String get psSoundUseZad => 'Use Zad tone';

  @override
  String get alarmTestMuted => 'Your phone\'s alarm volume is at zero, so you will hear nothing. Turn it up with the volume buttons or in settings.';

  @override
  String get homePlanTitle => 'The home\'s plan';

  @override
  String get homePlanAttention => 'Watch out';

  @override
  String get homePlanLeft => 'Still to do';

  @override
  String get homePlanSet => 'Arranged';

  @override
  String homePlanDone(int n) {
    return 'Done $n';
  }

  @override
  String homePlanMore(int n) {
    return 'And $n more';
  }

  @override
  String get homePlanAsk => 'Change it or ask Zad';

  @override
  String get homePlanAskText => 'What\'s left?';

  @override
  String get homePlanStateDone => 'Done';

  @override
  String get homePlanStateWaiting => 'Waiting for a reply';

  @override
  String get homePlanStateNotYet => 'Not yet';

  @override
  String get homePlanStatePartial => 'Partly done';

  @override
  String get homePlanStateCant => 'Couldn\'t';

  @override
  String get scanEmptyPhotosLine => 'You\'re out of free photos for now. Watch an ad for one photo.';

  @override
  String get psZadRingTitle => 'Zad rings its own alarms';

  @override
  String get psZadRingDesc => 'When you ask for an alarm or timer with the app closed, Zad rings it. Turning this off shows a tap notice only. Medicine doses, suhoor and emergency calls keep ringing.';

  @override
  String get anPeriodWeek => 'Week';

  @override
  String get anPeriodMonth => 'Month';

  @override
  String get anPeriodQuarter => '3 months';

  @override
  String anRange(String from, String to) {
    return '$from to $to';
  }

  @override
  String get anStateFallback => 'The more you record, the clearer it gets';

  @override
  String get anAreaMoney => 'Money';

  @override
  String get anAreaHouse => 'Home';

  @override
  String get anAreaHealth => 'Health';

  @override
  String get anAreaFamily => 'Family';

  @override
  String get anAreaZad => 'Zad';

  @override
  String get anCaptionWeek => 'Recorded in the last 7 days';

  @override
  String get anCaptionMonth => 'Recorded in the last 30 days';

  @override
  String get anCaptionQuarter => 'Recorded in the last 3 months';

  @override
  String anCaptionSpan(String from, String to) {
    return 'Week $from to $to';
  }

  @override
  String anCaptionDay(String weekday, String date) {
    return '$weekday $date';
  }

  @override
  String anPillUp(int pct) {
    return 'Up $pct% on the period before';
  }

  @override
  String anPillDown(int pct) {
    return 'Down $pct% on the period before';
  }

  @override
  String anPrev(String weekly) {
    String _temp0 = intl.Intl.selectLogic(
      weekly,
      {
        'yes': 'Previous week',
        'other': 'Previous day',
      },
    );
    return '$_temp0';
  }

  @override
  String anNext(String weekly) {
    String _temp0 = intl.Intl.selectLogic(
      weekly,
      {
        'yes': 'Next week',
        'other': 'Next day',
      },
    );
    return '$_temp0';
  }

  @override
  String get anHintLit => 'The lit days are the ones this finding stands on';

  @override
  String get anHintPicked => 'Tap the day again to see the whole period';

  @override
  String anHintIdle(String weekly) {
    String _temp0 = intl.Intl.selectLogic(
      weekly,
      {
        'yes': 'Tap any week to see what happened in it',
        'other': 'Tap any day to see what happened in it',
      },
    );
    return '$_temp0';
  }

  @override
  String get anPlotLabel => 'Day by day chart';

  @override
  String get anPlotAll => 'The whole period';

  @override
  String get anBeforeStart => 'Before you started';

  @override
  String anTopDay(String date, String amount) {
    return 'Biggest day $date: $amount';
  }

  @override
  String get anNoExpenseYet => 'Record your first expense';

  @override
  String anPerDay(String amount) {
    return '$amount a day';
  }

  @override
  String anWas(int value) {
    return 'was $value';
  }

  @override
  String anTrips(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trips',
      one: '1 trip',
    );
    return '$_temp0';
  }

  @override
  String anInTrips(String trips) {
    return 'In $trips';
  }

  @override
  String get anScanReceipt => 'Scan a grocery receipt';

  @override
  String anItems(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items',
      one: '1 item',
    );
    return '$_temp0';
  }

  @override
  String anDosesOfTotal(int taken, int due) {
    return '$taken of $due doses recorded';
  }

  @override
  String get anNoDosesRecorded => 'No doses recorded';

  @override
  String anVisits(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count appointments',
      one: '1 appointment',
    );
    return '$_temp0';
  }

  @override
  String get anNoVisits => 'No appointments';

  @override
  String anTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks',
      one: '1 task',
    );
    return '$_temp0';
  }

  @override
  String anZadDays(String days) {
    return 'On $days';
  }

  @override
  String anActiveDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get anZadNothingYet => 'Nothing yet';

  @override
  String anActs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things',
      one: '1 thing',
    );
    return '$_temp0';
  }

  @override
  String get anNoExpense => 'No expense recorded';

  @override
  String get anNoPurchases => 'No receipt purchases';

  @override
  String get anAllDoses => 'Every dose was recorded';

  @override
  String anDosesUnrecorded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count doses not recorded',
      one: '1 dose not recorded',
    );
    return '$_temp0';
  }

  @override
  String get anNoDoses => 'No doses';

  @override
  String anOf(int taken, int due) {
    return '$taken of $due';
  }

  @override
  String anTasksDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks done',
      one: '1 task done',
    );
    return '$_temp0';
  }

  @override
  String get anNoFamily => 'No appointments or tasks';

  @override
  String get anZadSorted => 'Recorded and sorted';

  @override
  String get anZadIdle => 'Did nothing';

  @override
  String get anListSep => ', ';

  @override
  String get anFindingsTitle => 'What Zad found';

  @override
  String get anShowDays => 'Show me those days';

  @override
  String get anResetPlot => 'Reset the chart';

  @override
  String get anAskZad => 'Ask Zad';

  @override
  String anAskFinding(String finding) {
    return '$finding. Tell me more about this.';
  }

  @override
  String anMore(int count) {
    return 'Show the rest ($count)';
  }

  @override
  String anPeakTitle(String day) {
    return '$day is your biggest spending day';
  }

  @override
  String anPeakSay(String day, num ratio) {
    String _temp0 = intl.Intl.pluralLogic(
      ratio,
      locale: localeName,
      other: '$ratio times',
      two: 'twice',
    );
    return '$day spending is $_temp0 the other days';
  }

  @override
  String get anOtherDays => 'Other days';

  @override
  String anDearTitle(String date, int pct) {
    return '$date alone took $pct% of spending';
  }

  @override
  String anDearSay(String date, int pct, String top) {
    return '$date alone took $pct% of spending, the largest part $top';
  }

  @override
  String get anThatDay => 'That day';

  @override
  String get anUsualDay => 'Daily average';

  @override
  String get anPaydayTitle => 'The week after pay day costs the most';

  @override
  String anPaydaySay(num ratio) {
    String _temp0 = intl.Intl.pluralLogic(
      ratio,
      locale: localeName,
      other: '$ratio times',
      two: 'twice',
    );
    return 'The week after pay day spends $_temp0 the rest';
  }

  @override
  String get anFirstWeek => 'First week';

  @override
  String get anLater => 'After that';

  @override
  String anCategoryNew(String category) {
    return '$category spending is new this period';
  }

  @override
  String anCategoryGone(String category) {
    return 'No $category spending this period';
  }

  @override
  String anCategoryUp(String category, int pct) {
    return '$category spending is up $pct%';
  }

  @override
  String anCategoryDown(String category, int pct) {
    return '$category spending is down $pct%';
  }

  @override
  String anOnPrevious(String sentence) {
    return '$sentence on the period before';
  }

  @override
  String get anThisPeriod => 'This period';

  @override
  String get anPreviousPeriod => 'The one before';

  @override
  String anPlaceTitle(String place) {
    return 'You go back to $place the most';
  }

  @override
  String anPlaceSay(String place, String times, String amount) {
    return '$place: $times, about $amount each time';
  }

  @override
  String anPlaceTotal(String amount) {
    return 'Total $amount';
  }

  @override
  String anTimes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      two: 'twice',
      one: 'once',
    );
    return '$_temp0';
  }

  @override
  String anPriceSay(String item, int pct) {
    return '$item is $pct% more expensive';
  }

  @override
  String anPriceSayLast(String item, int pct) {
    return '$item is $pct% more expensive than last time';
  }

  @override
  String anOnDate(String date) {
    return 'On $date';
  }

  @override
  String get anSmallTitle => 'Many trips for a few things';

  @override
  String anSmallSay(int small, String trips) {
    return '$small of $trips were for 3 items or fewer';
  }

  @override
  String anTripsOf(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trips',
      one: '1 trip',
    );
    return '$_temp0';
  }

  @override
  String get anSmallTrips => 'Small trips';

  @override
  String get anBigTrips => 'Big trips';

  @override
  String get anVisitsTitle => 'Appointment days cost more';

  @override
  String anVisitsSay(num ratio) {
    String _temp0 = intl.Intl.pluralLogic(
      ratio,
      locale: localeName,
      other: '$ratio times',
      two: 'twice',
    );
    return 'An appointment day spends $_temp0 other days';
  }

  @override
  String get anWithVisit => 'With one';

  @override
  String get anWithoutVisit => 'Without';

  @override
  String get anBusyTitle => 'Fewer doses get recorded on busy days';

  @override
  String anBusySay(int pct) {
    return 'On days out only $pct% of doses get recorded';
  }

  @override
  String get anBusyDays => 'Days out';

  @override
  String get anHomeDays => 'Days at home';

  @override
  String anThrown(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things',
      one: '1 thing',
    );
    return '$_temp0';
  }

  @override
  String anWasteTitle(String things) {
    return '$things thrown away';
  }

  @override
  String anWasteSay(String things, String names) {
    return '$things thrown away: $names';
  }

  @override
  String get anHoursTitle => 'When you spend';

  @override
  String get anMorning => 'Morning';

  @override
  String get anNoon => 'Midday';

  @override
  String get anEvening => 'Evening';

  @override
  String get anNight => 'Night';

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
    return ' over $times, mostly $top.';
  }

  @override
  String anOnce(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count times',
      one: 'one time',
    );
    return '$_temp0';
  }

  @override
  String get anCellEmpty => ': no expense recorded.';

  @override
  String get anCellNone => 'No spending';

  @override
  String get anLess => 'Less';

  @override
  String anMoreSince(String date) {
    return 'More, since $date';
  }

  @override
  String get anCategoriesTitle => 'Where the money went';

  @override
  String anPlaceIn(String place, String amount, String times) {
    return '$place $amount over $times';
  }

  @override
  String get anNeedsFirst => 'So Zad can find more';

  @override
  String get anNeedsLater => 'I still need to know';

  @override
  String anNeedExpenses(String days) {
    return 'Record spending for $days more';
  }

  @override
  String anDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get anNeedExpensesWhy => 'And I\'ll know which weekday costs the most';

  @override
  String anNeedReceipts(String receipts) {
    return 'Scan $receipts more';
  }

  @override
  String anReceipts(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count receipts',
      one: '1 receipt',
    );
    return '$_temp0';
  }

  @override
  String get anNeedReceiptsWhy => 'And I\'ll tell you what went up in price';

  @override
  String anNeedDoses(String days) {
    return 'Record medicine for $days more';
  }

  @override
  String get anNeedDosesWhy => 'And I\'ll see when doses get recorded and when not';

  @override
  String anNeedLabels(String expenses) {
    return '$expenses with no category';
  }

  @override
  String anExpenses(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count expenses',
      one: '1 expense',
    );
    return '$_temp0';
  }

  @override
  String get anNeedLabelsWhy => 'Pick a category and the analysis gets sharper';

  @override
  String get anReportsTitle => 'Reports';

  @override
  String get anReportMonthly => 'Monthly report';

  @override
  String get anReportMonthlyBody => 'A PDF to send or keep';

  @override
  String get anReportPeriod => 'Report for a period';

  @override
  String get anReportPeriodBody => 'Pick the days, the person and the topic';

  @override
  String get anReportStress => 'If the income stopped';

  @override
  String get anReportStressBody => 'How many days what you have lasts';

  @override
  String get anReportAi => 'Zad\'s view of the month';

  @override
  String get anReportAiBody => 'Zad reads the figures and writes what it thinks';

  @override
  String get anAskAll => 'Ask Zad about what you see';

  @override
  String get anOffline => 'The analysis isn\'t loading right now. These are this phone\'s figures only.';

  @override
  String get anRetry => 'Try again';

  @override
  String get brainGroupHome => 'Your home and family';

  @override
  String get brainGroupKnows => 'How well Zad knows you';

  @override
  String get brainGroupWork => 'Zad\'s work';

  @override
  String anSince(String date) {
    return 'Worked out from your spending since $date';
  }

  @override
  String anCellTimes(String times) {
    return ' over $times.';
  }

  @override
  String get psSoundPickerUnavailable => 'No ringtone picker is available on this phone. Keep Zad tone and tap “Test the alarm”.';

  @override
  String get psSoundSilentNotAllowed => 'The alarm needs a sound. Tap “Change” to pick a tone, or tap “Use Zad tone”.';

  @override
  String get psSoundRefused => 'Your phone could not use that tone, so we kept Zad tone. Tap “Change” and pick a built-in tone.';

  @override
  String get psSoundNotifsOff => 'Zad\'s notifications are off, so the alarm cannot ring. Tap “Enable” to turn them on.';

  @override
  String get psSoundUnavailable => 'Alarm settings are not ready right now. Close this page and open it again.';

  @override
  String salaryAskTitle(String amount) {
    return '$amount came in. Is it your salary?';
  }

  @override
  String salaryAskBody(String day) {
    return 'If so, your month starts on day $day.';
  }

  @override
  String get salaryAskYes => 'Yes, start the month';

  @override
  String get salaryAskNo => 'No, it is not';

  @override
  String salaryAskDone(String day) {
    return 'Done, your month started on day $day.';
  }

  @override
  String get salaryAskFailed => 'It did not go through. Try again in a bit.';

  @override
  String get dayPlanTitle => 'Today\'s plan';

  @override
  String get dayPlanLocked => 'Your package is used up: watch an ad and we\'ll finish the plan';

  @override
  String get dayPlanAgree => 'Agree';

  @override
  String get dayPlanRecommended => 'Recommended';

  @override
  String get dayPlanDone => 'Done, the plan is saved';

  @override
  String get dayPlanToday => 'Today';

  @override
  String get dayPlanTomorrow => 'Tomorrow';

  @override
  String get dayPlanTitleTomorrow => 'Tomorrow\'s plan';
}
