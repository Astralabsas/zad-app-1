/// The phone's side of alerts: FCM for what zad-brain pushes, local
/// notifications for what FCM will not show by itself.
///
/// Behind an interface because Firebase is a platform plugin that no unit or
/// widget test has. `bootstrap()` installs [FirebasePushPlatform]; everything
/// else — every test, and a build without Firebase config — gets
/// [SilentPushPlatform], which does nothing and says so.
library;

import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/l10n/device_strings.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/affiliate/data/affiliate_repository.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';
import 'package:zad/shared/alerts/data/alert_prefs.dart';
import 'package:zad/shared/alerts/data/native_alarm.dart';
import 'package:zad/shared/alerts/domain/push_alert.dart';

/// The channel alerts arrive on. Kotlin's id, so an alert is the same channel
/// — and the same sound and importance setting — whichever client is
/// installed.
const String kAlertChannelId = 'zad_agent_channel';

/// Quiet hours: the server routes a non-urgent push here (no sound), plan 4.9.
/// The id is quietPush.ts's QUIET_CHANNEL_ID.
const String kQuietChannelId = 'zad_quiet_channel';

/// The emergency call's own channel: the alarm tone at the alarm volume. A
/// channel's sound cannot change once created, so it has a new id; the server
/// still names it [kSosChannelId].
const String kSosAlarmChannelId = 'zad_sos_alarm';

/// Android's Notification.FLAG_INSISTENT: the sound repeats until answered.
const int _insistent = 4;

/// What the app needs from the platform.
abstract interface class PushPlatform {
  /// Starts listening. [onAlert] gets every message that arrives while the
  /// app is open; [onOpened] gets where a tapped alert should land;
  /// [onAnswer] gets a bank confirmation settled from a notification button;
  /// [onDose] a dose reminder's «أخدتها» (taken) or «أجّل» (not taken);
  /// [onSpeak] a voice moment's «اسمع زاد»; [onHabit] a two-week trial's
  /// yes or no; [onLearning] a weekly learning's «صح» or «مش صح»; [onWent]
  /// «أيوه رحت» under an appointment check.
  Future<void> start({
    required void Function(PushAlert alert) onAlert,
    required void Function(AlertDestination? destination) onOpened,
    void Function(String proposalId, {required bool confirmed})? onAnswer,
    void Function(String medicineId, String time, {required bool taken})?
    onDose,
    void Function(String speech)? onSpeak,
    void Function(HabitTrialRef trial, {required bool yes})? onHabit,
    void Function(String learningId, {required bool yes})? onLearning,
    void Function(String appointmentId)? onWent,
  });

  /// This device's push token, or null when there is none to have.
  Future<String?> token();

  /// New tokens, when FCM rotates one.
  Stream<String> get tokenRefreshes;

  /// Puts [alert] on screen as a notification.
  Future<void> show(PushAlert alert);

  /// Invalidates this device's token at FCM, so nothing pushed to it arrives.
  Future<void> deleteToken();
}

/// No push at all: tests, and a build that could not start Firebase.
class SilentPushPlatform implements PushPlatform {
  /// Creates the platform.
  const new();

  @override
  Future<void> start({
    required void Function(PushAlert alert) onAlert,
    required void Function(AlertDestination? destination) onOpened,
    void Function(String proposalId, {required bool confirmed})? onAnswer,
    void Function(String medicineId, String time, {required bool taken})?
    onDose,
    void Function(String speech)? onSpeak,
    void Function(HabitTrialRef trial, {required bool yes})? onHabit,
    void Function(String learningId, {required bool yes})? onLearning,
    void Function(String appointmentId)? onWent,
  }) async {}

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get tokenRefreshes => const Stream<String>.empty();

  @override
  Future<void> show(PushAlert alert) async {}

  @override
  Future<void> deleteToken() async {}
}

final FlutterLocalNotificationsPlugin _local =
    FlutterLocalNotificationsPlugin();

/// The one plugin instance — the local reminders schedule on it too, so a
/// tap on one of them is routed by the same callback as a tap on a push.
FlutterLocalNotificationsPlugin get zadLocalNotifications => _local;

/// The strings the notifications here are written in.
typedef PushStrings = ZadL10n Function();

/// The app's engine binds its own language (`app/bootstrap.dart`); a
/// background isolate has no `ref` and reads the one the app saved.
ZadL10n _arabic() => zadL10nArabic;
PushStrings _strings = _arabic;
bool _boundByApp = false;

/// Whether this engine initialized the plugin. The app's engine does it in
/// [FirebasePushPlatform.start] with the tap router; a later initialize
/// without it would drop the router, so the sharing notice only initializes
/// an engine that has not been.
bool _localReady = false;

Future<void> _initLocal({DidReceiveNotificationResponseCallback? onTap}) async {
  _localReady = true;
  if (!_boundByApp) {
    final saved = await loadDeviceStrings();
    _strings = () => saved;
  }
  await _local.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_stat_zad'),
    ),
    onDidReceiveNotificationResponse: onTap,
  );
  final android = _local
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();
  // Made at start, so a push that arrives with the app closed finds its
  // channel and rings.
  final l = _strings();
  for (final channel in <AndroidNotificationChannel>[
    AndroidNotificationChannel(
      kAlertChannelId,
      l.pushChannelName,
      description: l.pushChannelDescription,
      importance: Importance.high,
    ),
    AndroidNotificationChannel(
      kQuietChannelId,
      l.pushQuietChannelName,
      description: l.pushQuietChannelDescription,
      importance: Importance.low,
    ),
    _familyChatChannel(l),
    _sosChannel(l),
    // The one the server names: Android itself shows an emergency call on it
    // while the app is closed, so it must stay.
    AndroidNotificationChannel(
      kSosChannelId,
      l.pushSosChannelName,
      description: l.pushSosChannelDescription,
      importance: Importance.max,
    ),
    _placeChannel(l),
  ]) {
    await android?.createNotificationChannel(channel);
  }
}

// Sound and vibration are the plugin's defaults (both on).
AndroidNotificationChannel _familyChatChannel(ZadL10n l) =>
    AndroidNotificationChannel(
      kFamilyChatChannelId,
      l.pushFamilyChatChannelName,
      description: l.pushFamilyChatChannelDescription,
      importance: Importance.max,
    );

AndroidNotificationChannel _sosChannel(ZadL10n l) => AndroidNotificationChannel(
  kSosAlarmChannelId,
  l.pushSosChannelName,
  description: l.pushSosChannelDescription,
  importance: Importance.max,
  sound: const UriAndroidNotificationSound(
    'content://settings/system/alarm_alert',
  ),
  audioAttributesUsage: AudioAttributesUsage.alarm,
);

// The short notification tone, once, on the alarm stream.
AndroidNotificationChannel _placeChannel(ZadL10n l) =>
    AndroidNotificationChannel(
      kPlaceChannelId,
      l.pushPlaceChannelName,
      description: l.pushPlaceChannelDescription,
      importance: Importance.high,
      sound: const UriAndroidNotificationSound(
        'content://settings/system/notification_sound',
      ),
      audioAttributesUsage: AudioAttributesUsage.alarm,
    );

/// A trial's two buttons for its stage.
List<AndroidNotificationAction> _habitActions(HabitTrialStage stage) {
  final l10n = _strings();
  final (yes, no) = switch (stage) {
    HabitTrialStage.proposed => (l10n.habitTrialTry, l10n.habitTrialNo),
    HabitTrialStage.measured => (l10n.habitTrialKeep, l10n.habitTrialDrop),
  };
  // showsUserInterface: the answer needs the signed-in session, which lives
  // in the app (AlertsController).
  return <AndroidNotificationAction>[
    AndroidNotificationAction(kHabitYesActionId, yes, showsUserInterface: true),
    AndroidNotificationAction(kHabitNoActionId, no, showsUserInterface: true),
  ];
}

/// «صح / مش صح» under a weekly learning (ZAD_PLAN 5.2) — the bot's words.
List<AndroidNotificationAction> _learningActions() {
  final l10n = _strings();
  return <AndroidNotificationAction>[
    AndroidNotificationAction(
      kLearningYesActionId,
      l10n.learningRight,
      showsUserInterface: true,
    ),
    AndroidNotificationAction(
      kLearningNoActionId,
      l10n.learningWrong,
      showsUserInterface: true,
    ),
  ];
}

/// Zad's own ring for an alarm or timer asked for with the app closed: the
/// phone's clock needs a tap, this does not. Reads the saved tone snapshot so
/// the ring matches the customer's choice even before the app opens again.
Future<bool> _scheduleRings(
  List<AlarmRing> rings, {
  required String title,
  required String payload,
}) async {
  try {
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (!(await android?.areNotificationsEnabled() ?? false)) return false;
    final uri = await _savedAlarmSoundUri();
    final version =
        int.tryParse(
          await readDeviceBoxSnapshot(
                AlertPrefs.boxKey(AlertPrefs.soundVersionKey),
              ) ??
              '',
        ) ??
        0;
    final exact = await android?.canScheduleExactNotifications() ?? false;
    final l = _strings();
    var channel = alarmChannelFor(
      uri: uri,
      version: version,
      l10n: zadL10nArabic,
    );
    try {
      await android?.createNotificationChannel(channel);
    } on Object {
      channel = alarmChannelFor(
        uri: null,
        version: version,
        l10n: zadL10nArabic,
      );
      await android?.createNotificationChannel(channel);
    }
    for (final ring in rings) {
      await _local.zonedSchedule(
        id: ring.id,
        title: title.isEmpty ? l.alarmNoticeTitle : title,
        body: l.alarmChannelName,
        scheduledDate: ring.at,
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            channel.id,
            l.alarmChannelName,
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.alarm,
            sound: channel.sound,
            audioAttributesUsage: AudioAttributesUsage.alarm,
            icon: 'ic_stat_zad',
            additionalFlags: Int32List.fromList(<int>[_insistent]),
            timeoutAfter: const Duration(minutes: 5).inMilliseconds,
            actions: <AndroidNotificationAction>[
              AndroidNotificationAction(
                kAlarmCancelActionId,
                l.commonCancel,
                showsUserInterface: true,
              ),
            ],
          ),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: ring.weekly
            ? DateTimeComponents.dayOfWeekAndTime
            : null,
        payload: payload,
      );
    }
    return true;
  } on Object catch (e) {
    debugPrint('alarm ring failed: ${e.runtimeType}');
    return false;
  }
}

Future<String?> _savedAlarmSoundUri() =>
    readDeviceBoxSnapshot(AlertPrefs.boxKey(AlertPrefs.soundUriKey));

Future<void> _cancelRings(List<int> ids) async {
  for (final id in ids) {
    await _local.cancel(id: id);
  }
}

Future<bool> _zadRingEnabled() async =>
    await readDeviceBoxSnapshot(AlertPrefs.boxKey(AlertPrefs.zadRing)) !=
    'false';

/// «اضغط عشان أظبط المنبه»: a tap on it sets the alarm (the app is then in
/// front, which Android requires to start the clock).
@visibleForTesting
Future<void> showAlarmNotice(AlarmRequest request, {bool ring = false}) async {
  var rings = false;
  if (ring && await _zadRingEnabled()) {
    tz_data.initializeTimeZones();
    rings = await _scheduleRings(
      alarmRings(request, now: DateTime.now()),
      title: request.label,
      payload: request.toPayload(),
    );
  }
  await _local.show(
    id: DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
    title: request.label.isEmpty ? _strings().alarmNoticeTitle : request.label,
    body: rings ? request.ringText(_strings()) : request.noticeText(_strings()),
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        kAlertChannelId,
        _strings().pushChannelName,
        channelDescription: _strings().pushChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_stat_zad',
      ),
    ),
    payload: request.toPayload(),
  );
}

/// Shows a tap-to-start notice for a countdown timer when the app is closed.
@visibleForTesting
Future<void> showTimerNotice(
  NativeTimerRequest request, {
  bool ring = false,
}) async {
  var rings = false;
  if (ring && await _zadRingEnabled()) {
    final due = timerRing(request, now: DateTime.now());
    rings = await _scheduleRings(
      <AlarmRing>[due],
      title: request.label,
      payload: request.toPayload(ringsAt: due.at),
    );
  }
  await _local.show(
    id: DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
    title: request.label.isEmpty ? _strings().alarmNoticeTitle : request.label,
    body: rings ? request.ringText(_strings()) : request.noticeText(_strings()),
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        kAlertChannelId,
        _strings().pushChannelName,
        channelDescription: _strings().pushChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        icon: 'ic_stat_zad',
      ),
    ),
    payload: request.toPayload(),
  );
}

/// The recorded channel that says [alert] by itself, when the app made one
/// (the spoken switch is on). Only for the app closed: open, Zad says the real
/// words.
String? voiceChannelFor(PushAlert alert, Iterable<String> channelIds) {
  final moment = alert.voiceMoment;
  if (moment == null) return null;
  final prefix = voiceChannelId(moment, '');
  return channelIds.where((id) => id.startsWith(prefix)).firstOrNull;
}

Future<List<String>> _channelIds() async {
  try {
    final channels = await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.getNotificationChannels();
    return <String>[
      for (final c in channels ?? const <AndroidNotificationChannel>[]) c.id,
    ];
  } on Object {
    return const <String>[];
  }
}

Future<void> _showLocal(PushAlert alert, {String? voiceChannelName}) async {
  if (!alert.isShowable) return;
  final spoken = voiceChannelName == null
      ? null
      : voiceChannel(
          alert.voiceMoment!,
          voiceChannelName.split('_').last,
          _strings(),
        );
  final channel = switch (alert.channelId) {
    kFamilyChatChannelId => _familyChatChannel(_strings()),
    kSosChannelId => _sosChannel(_strings()),
    kPlaceChannelId => _placeChannel(_strings()),
    _ => spoken,
  };
  final sos = alert.channelId == kSosChannelId;
  await _local.show(
    // Unique per alert, so a second one does not replace the first.
    id: DateTime.now().millisecondsSinceEpoch.remainder(1 << 31),
    title: alert.title,
    body: alert.body,
    notificationDetails: NotificationDetails(
      android: AndroidNotificationDetails(
        channel?.id ?? kAlertChannelId,
        channel?.name ?? _strings().pushChannelName,
        channelDescription:
            channel?.description ?? _strings().pushChannelDescription,
        importance: channel?.importance ?? Importance.high,
        priority: sos ? Priority.max : Priority.high,
        icon: 'ic_stat_zad',
        sound: channel?.sound,
        audioAttributesUsage:
            channel?.audioAttributesUsage ?? AudioAttributesUsage.notification,
        // The emergency call rings on until it is answered, not all day.
        category: sos ? AndroidNotificationCategory.alarm : null,
        additionalFlags: sos ? Int32List.fromList(<int>[_insistent]) : null,
        timeoutAfter: sos ? const Duration(minutes: 2).inMilliseconds : null,
        // The whole text, not one truncated line: an alert is usually a
        // sentence or two about money.
        styleInformation: BigTextStyleInformation(alert.body),
        // A bank question carries its two answers. showsUserInterface: the
        // decision needs the signed-in session, which lives in the app, so a
        // press brings the app up and settles it there (AlertsController).
        actions: alert.habitTrial != null
            ? _habitActions(alert.habitTrial!.stage)
            : alert.houseLearningId != null
            ? _learningActions()
            : alert.appointmentId != null
            ? <AndroidNotificationAction>[
                AndroidNotificationAction(
                  kAppointmentWentActionId,
                  alert.appointmentId!.endsWith(kChildReferenceSuffix)
                      ? _strings().apptWentChildYes
                      : _strings().apptWentYes,
                  showsUserInterface: true,
                ),
              ]
            : alert.speech != null
            ? <AndroidNotificationAction>[
                // Speaking needs the app's player, so the press brings the
                // app up and زاد says it there (AlertsController).
                AndroidNotificationAction(
                  kListenActionId,
                  _strings().pushListen,
                  showsUserInterface: true,
                ),
                if (alert.sourceUrl != null)
                  AndroidNotificationAction(
                    kOpenSourceActionId,
                    _strings().openOfferSource,
                    showsUserInterface: true,
                  ),
              ]
            : alert.proposalId == null
            ? null
            : <AndroidNotificationAction>[
                AndroidNotificationAction(
                  kConfirmActionId,
                  _strings().pushYesMe,
                  showsUserInterface: true,
                ),
                AndroidNotificationAction(
                  kRejectActionId,
                  _strings().pushNotMe,
                  showsUserInterface: true,
                ),
              ],
      ),
    ),
    payload: withSourceLink(_innerPayload(alert), alert.sourceUrl),
  );
}

/// What a tap on [alert]'s notification answers, before any offer link.
String? _innerPayload(PushAlert alert) => alert.habitTrial != null
    ? habitTrialPayload(alert.habitTrial!)
    : alert.houseLearningId != null
    ? houseLearningPayload(alert.houseLearningId!)
    : alert.appointmentId != null
    ? appointmentCheckPayload(alert.appointmentId!)
    : alert.speech != null
    ? speakPayload(alert.speech!)
    : alert.proposalId == null
    ? payloadFor(alert.destination)
    : proposalPayload(alert.proposalId!);

/// Opens an offer's own post or video in its app (TikTok, Instagram,
/// YouTube) or the browser. A link that will not open is let go: the
/// notification has done its part.
///
/// The link passes [commissionUrl] again (a payload kept from an older build):
/// an Amazon one opens in its app and its click is recorded.
Future<void> openSourceLink(
  String url, {
  AmazonOpener? amazon,
  AmazonClickLogger? log,
}) async {
  final safe = safeSourceUrl(url);
  final uri = safe == null ? null : Uri.tryParse(safe);
  if (uri == null) return;
  if (isAmazonUrl('$uri')) {
    unawaited(
      (log ?? recordShopClick)('push').catchError((Object e) {
        debugPrint('shop click not recorded: $e');
      }),
    );
    await (amazon ?? openAmazonUri)(uri);
    return;
  }
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Object {
    // Nothing on the phone opens it.
  }
}

/// Where a tapped push goes: the offer's link when it carries one, else the
/// screen its data names.
void _openPush(
  Map<String, dynamic> data,
  void Function(AlertDestination? destination) onOpened,
) {
  final link = sourceUrlFromData(data);
  if (link != null) {
    unawaited(openSourceLink(link));
    return;
  }
  onOpened(destinationForData(data));
}

/// The notice that stays up on a child's phone for as long as their coming
/// and going is shared (docs/agent/ZAD_LIVING_BRAIN.md slice 2). Google Play's
/// stalkerware policy asks a monitoring app for a persistent notification at
/// all times; it also keeps the child from forgetting that it is on.
abstract interface class SharingNotice {
  /// Puts it up, or updates it: who follows, and which places.
  Future<void> show({
    required List<String> watchers,
    required List<String> places,
  });

  /// Takes it down — sharing stopped, or no zone is left.
  Future<void> clear();
}

/// Tests, and anything before `bootstrap()`.
class SilentSharingNotice implements SharingNotice {
  /// Creates it.
  const new();

  @override
  Future<void> show({
    required List<String> watchers,
    required List<String> places,
  }) async {}

  @override
  Future<void> clear() async {}
}

/// The notice's fixed id: one notice, updated in place.
const int kSharingNoticeId = 7301;

/// Its own quiet channel, so the alerts channel keeps its sound.
const String kSharingChannelId = 'zad_family_sharing';

/// «بابا بيعرف لما تدخل أو تخرج من: المدرسة». Pure, for tests.
({String title, String body}) sharingNoticeText({
  required List<String> watchers,
  required List<String> places,
  ZadL10n? l10n,
}) {
  final l = l10n ?? zadL10nArabic;
  return (
    title: l.sharingTitle,
    body: l.sharingBody(
      watchers.isEmpty ? l.sharingSomeone : watchers.join(l.sharingAnd),
      places.join(l.listSeparator),
    ),
  );
}

/// The real one, on the local notifications plugin; works in the app's
/// engine and in the headless one.
class LocalSharingNotice implements SharingNotice {
  /// Creates it, writing in [strings] (the saved language without).
  const new({this.strings});

  /// The language of the notice.
  final PushStrings? strings;

  @override
  Future<void> show({
    required List<String> watchers,
    required List<String> places,
  }) async {
    if (!_localReady) await _initLocal();
    final l = strings?.call() ?? _strings();
    final android = _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      AndroidNotificationChannel(
        kSharingChannelId,
        l.sharingChannelName,
        description: l.sharingChannelDescription,
        importance: Importance.low,
      ),
    );
    final text = sharingNoticeText(watchers: watchers, places: places, l10n: l);
    await _local.show(
      id: kSharingNoticeId,
      title: text.title,
      body: text.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          kSharingChannelId,
          l.sharingChannelName,
          channelDescription: l.sharingChannelDescription,
          importance: Importance.low,
          priority: Priority.low,
          icon: 'ic_stat_zad',
          ongoing: true,
          autoCancel: false,
          onlyAlertOnce: true,
          showWhen: false,
          styleInformation: BigTextStyleInformation(text.body),
        ),
      ),
      payload: payloadFor(AlertDestination.family),
    );
  }

  @override
  Future<void> clear() async {
    if (!_localReady) await _initLocal();
    await _local.cancel(id: kSharingNoticeId);
  }
}

/// The sharing notice; silent unless `bootstrap()` installed the real one.
final sharingNoticeProvider = Provider<SharingNotice>(
  (ref) => const SilentSharingNotice(),
);

/// Shows [alert] from an engine with no [PushPlatform] started: a push or a
/// street alert with the app closed. A voice moment is on its spoken channel.
Future<void> showAlertInBackground(PushAlert alert) async {
  await _initLocal();
  await _showLocal(
    alert,
    voiceChannelName: voiceChannelFor(alert, await _channelIds()),
  );
}

/// Routes a tapped notification: a button on a bank question, a dose reminder
/// or a voice moment answers it, any other tap opens where the notification
/// points.
void routeNotificationResponse({
  required String? actionId,
  required String? payload,
  required void Function(AlertDestination? destination) onOpened,
  void Function(String proposalId, {required bool confirmed})? onAnswer,
  void Function(String medicineId, String time, {required bool taken})? onDose,
  void Function(String speech)? onSpeak,
  void Function(HabitTrialRef trial, {required bool yes})? onHabit,
  void Function(String learningId, {required bool yes})? onLearning,
  void Function(String appointmentId)? onWent,
  void Function(String url)? onLink,
  void Function(AlarmRequest request)? onAlarm,
  void Function(NativeTimerRequest request)? onTimer,
  void Function(List<int> ids)? onCancelRing,
}) {
  final alarm = alarmFromPayload(payload);
  if (alarm != null) {
    if (actionId == kAlarmCancelActionId) {
      onCancelRing?.call(ringIdsOf(alarm));
      return;
    }
    onAlarm?.call(alarm);
    return;
  }
  final timer = timerFromPayload(payload);
  if (timer != null) {
    if (actionId == kAlarmCancelActionId) {
      onCancelRing?.call(<int>[timerRingId(timer)]);
      return;
    }
    onTimer?.call(timer);
    return;
  }
  // The offer's own post or video rides in front (ZAD_PLAN ٤.٢٢): a tap on the
  // notification, or its «افتح العرض» button, opens it; any other button
  // answers what the rest of the payload asks.
  final link = sourceUrlFromPayload(payload);
  if (link != null &&
      onLink != null &&
      (actionId == null ||
          actionId.isEmpty ||
          actionId == kOpenSourceActionId)) {
    onLink(link);
    return;
  }
  if (link != null) {
    routeNotificationResponse(
      actionId: actionId,
      payload: withoutSourceLink(payload),
      onOpened: onOpened,
      onAnswer: onAnswer,
      onDose: onDose,
      onSpeak: onSpeak,
      onHabit: onHabit,
      onLearning: onLearning,
      onWent: onWent,
    );
    return;
  }
  final trial = habitTrialFromPayload(payload);
  final yes = habitAnswerFromAction(actionId);
  if (trial != null && yes != null && onHabit != null) {
    onHabit(trial, yes: yes);
    return;
  }
  final learning = houseLearningFromPayload(payload);
  final right = learningAnswerFromAction(actionId);
  if (learning != null && right != null && onLearning != null) {
    onLearning(learning, yes: right);
    return;
  }
  final appointment = appointmentFromCheckPayload(payload);
  if (appointment != null &&
      actionId == kAppointmentWentActionId &&
      onWent != null) {
    onWent(appointment);
    return;
  }
  if (appointment != null) {
    onOpened(AlertDestination.home);
    return;
  }
  final proposal = proposalIdFromPayload(payload);
  final confirmed = confirmationFromAction(actionId);
  if (proposal != null && confirmed != null && onAnswer != null) {
    onAnswer(proposal, confirmed: confirmed);
    return;
  }
  final dose = doseFromPayload(payload);
  final taken = doseAnswerFromAction(actionId);
  if (dose != null && taken != null && onDose != null) {
    onDose(dose.medicineId, dose.time, taken: taken);
    return;
  }
  final speech = speechFromPayload(payload);
  if (speech != null) {
    if (actionId == kListenActionId && onSpeak != null) onSpeak(speech);
    onOpened(AlertDestination.home);
    return;
  }
  onOpened(destinationForPayload(payload));
}

/// Runs in a background isolate for messages that arrive while the app is not
/// in front. Registered in `bootstrap()`; must be top level.
///
/// A message with a notification block has already been shown by FCM; only a
/// data-only one (a voice moment) needs putting on screen here. It carries
/// «🔊 اسمع زاد»; a press brings the app up and زاد says it.
@pragma('vm:entry-point')
Future<void> zadBackgroundMessage(RemoteMessage message) async {
  if (kNativeAlarmEnabled && message.data['action'] == kSetNativeAlarmAction) {
    await Firebase.initializeApp();
    await _initLocal();
    await handleNativeAlarmPush(
      message.data,
      inForeground: false,
      showNotice: (request) =>
          showAlarmNotice(request, ring: message.data['suggest'] != '1'),
    );
    return;
  }
  if (kNativeAlarmEnabled && message.data['action'] == kSetNativeTimerAction) {
    await Firebase.initializeApp();
    await _initLocal();
    await handleNativeTimerPush(
      message.data,
      inForeground: false,
      showNotice: (request) =>
          showTimerNotice(request, ring: message.data['suggest'] != '1'),
    );
    return;
  }
  if (!shouldShowLocally(
    hasNotificationBlock: message.notification != null,
    inForeground: false,
  )) {
    return;
  }
  await Firebase.initializeApp();
  await showAlertInBackground(PushAlert.fromMessage(data: message.data));
}

/// The real thing.
///
/// Firebase is started on the first call rather than in `bootstrap()`: it is
/// not needed to draw the first frame, and everything here waits for it.
class FirebasePushPlatform implements PushPlatform {
  /// Creates the platform, writing its notifications in [strings] (the saved
  /// language without). Touches nothing until used.
  new({PushStrings? strings}) {
    if (strings != null) {
      _strings = strings;
      _boundByApp = true;
    }
  }

  final List<StreamSubscription<Object?>> _subscriptions =
      <StreamSubscription<Object?>>[];
  bool _started = false;
  Future<FirebaseMessaging>? _ready;

  Future<FirebaseMessaging> _messaging() => _ready ??= () async {
    await Firebase.initializeApp();
    // Registered once Firebase is up; Android keeps the handle, so it also
    // runs for pushes that arrive while the app is not running.
    FirebaseMessaging.onBackgroundMessage(zadBackgroundMessage);
    return FirebaseMessaging.instance;
  }();

  @override
  Future<void> start({
    required void Function(PushAlert alert) onAlert,
    required void Function(AlertDestination? destination) onOpened,
    void Function(String proposalId, {required bool confirmed})? onAnswer,
    void Function(String medicineId, String time, {required bool taken})?
    onDose,
    void Function(String speech)? onSpeak,
    void Function(HabitTrialRef trial, {required bool yes})? onHabit,
    void Function(String learningId, {required bool yes})? onLearning,
    void Function(String appointmentId)? onWent,
  }) async {
    if (_started) return;
    _started = true;
    final messaging = await _messaging();

    await _initLocal(
      onTap: (response) => routeNotificationResponse(
        actionId: response.actionId,
        payload: response.payload,
        onOpened: onOpened,
        onAnswer: onAnswer,
        onDose: onDose,
        onSpeak: onSpeak,
        onHabit: onHabit,
        onLearning: onLearning,
        onWent: onWent,
        onLink: (url) => unawaited(openSourceLink(url)),
        // The clock took it: Zad's own ring would be a second one.
        onAlarm: (request) => unawaited(
          _savedAlarmSoundUri()
              .then((uri) => setNativeAlarm(request, ringtoneUri: uri))
              .then((set) async {
                if (set) await _cancelRings(ringIdsOf(request));
              }),
        ),
        onTimer: (request) => unawaited(
          setNativeTimer(request).then((set) async {
            if (set) await _cancelRings(<int>[timerRingId(request)]);
          }),
        ),
        onCancelRing: (ids) => unawaited(_cancelRings(ids)),
      ),
    );

    _subscriptions
      ..add(
        FirebaseMessaging.onMessage.listen((m) async {
          // Alarm or timer ask (flag ZAD_NATIVE_ALARM); anything else below.
          if (await handleNativeAlarmPush(
            m.data,
            inForeground: true,
            showNotice: showAlarmNotice,
            setter: (request) async => await setNativeAlarm(
              request,
              ringtoneUri: await _savedAlarmSoundUri(),
            ),
          )) {
            return;
          }
          if (await handleNativeTimerPush(
            m.data,
            inForeground: true,
            showNotice: showTimerNotice,
          )) {
            return;
          }
          final alert = PushAlert.fromMessage(
            data: m.data,
            notificationTitle: m.notification?.title,
            notificationBody: m.notification?.body,
          );
          onAlert(alert);
          // FCM shows nothing while the app is open.
          unawaited(_showLocal(alert));
        }),
      )
      ..add(
        FirebaseMessaging.onMessageOpenedApp.listen(
          (m) => _openPush(m.data, onOpened),
        ),
      );

    // Opened from a push, or from one of our own notifications, while the app
    // was not running at all.
    final initial = await messaging.getInitialMessage();
    if (initial != null) {
      _openPush(initial.data, onOpened);
    } else {
      final launch = await _local.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        routeNotificationResponse(
          actionId: launch?.notificationResponse?.actionId,
          payload: launch?.notificationResponse?.payload,
          onOpened: onOpened,
          onAnswer: onAnswer,
          onDose: onDose,
          onSpeak: onSpeak,
          onHabit: onHabit,
          onLearning: onLearning,
          onWent: onWent,
          onLink: (url) => unawaited(openSourceLink(url)),
          onAlarm: (request) => unawaited(
            _savedAlarmSoundUri().then(
              (uri) => setNativeAlarm(request, ringtoneUri: uri),
            ),
          ),
          onTimer: (request) => unawaited(setNativeTimer(request)),
        );
      }
    }
  }

  @override
  Future<String?> token() async => await (await _messaging()).getToken();

  @override
  Stream<String> get tokenRefreshes =>
      Stream<FirebaseMessaging>.fromFuture(_messaging())
          .asyncExpand((m) => m.onTokenRefresh);

  @override
  Future<void> show(PushAlert alert) => _showLocal(alert);

  @override
  Future<void> deleteToken() async => await (await _messaging()).deleteToken();
}

/// FCM and local notifications. Silent unless `bootstrap()` started Firebase
/// and installed the real platform — so no test ever reaches a plugin.
final pushPlatformProvider = Provider<PushPlatform>(
  (ref) => const SilentPushPlatform(),
);
