/// One alert zad-brain pushed, as the phone reads it.
///
/// `push.ts` sends `{notification: {title, body}, data: {title, body, ...}}`,
/// or — for voice moments — the `data` part alone. `data.route` says which
/// screen a tap should open (`transaction_proposals` today).
library;

import 'package:flutter/foundation.dart';
import 'package:zad/shared/affiliate/domain/affiliate.dart';

/// Where a tap on an alert should land.
enum AlertDestination {
  /// The bank transactions waiting for a yes.
  proposals,

  /// The family pharmacy — a dose reminder.
  pharmacy,

  /// The home — the tasbiha and seasonal reminders.
  home,

  /// The family chat — a message or an SOS from someone in the family.
  family,

  /// The home, where the rescue card is (the server's «bank reading
  /// stopped» push, P1.8).
  rescue,

  /// «السكر والأنسولين» — the patient's alert, or the caregiver's.
  glucose,
}

/// The family chat's channel — the server names it in the push.
const String kFamilyChatChannelId = 'zad_family_chat';

/// «نداء الطوارئ» — its own channel, so muting the chat does not mute it.
const String kSosChannelId = 'zad_sos';

/// «فكّرني لما أوصل»: heard once, also on a silent phone.
const String kPlaceChannelId = 'zad_place_reminders';

/// An alert.
@immutable
class PushAlert {
  /// Creates an alert.
  const new({
    required this.title,
    required this.body,
    this.destination,
    this.proposalId,
    this.speech,
    this.habitTrial,
    this.houseLearningId,
    this.sourceUrl,
    this.appointmentId,
    this.channelId,
    this.moment,
  });

  /// Reads a message: the notification block when there is one, the data
  /// otherwise — the same fallback Kotlin's service makes.
  factory fromMessage({
    required Map<String, dynamic> data,
    String? notificationTitle,
    String? notificationBody,
  }) {
    final proposal = (data['proposal_id'] as String? ?? '').trim();
    final trial = (data['trial_id'] as String? ?? '').trim();
    final stage = habitTrialStageFor(data['stage'] as String?);
    final learning = (data['learning_id'] as String? ?? '').trim();
    final appointment = (data['appointment_id'] as String? ?? '').trim();
    return PushAlert(
      title: (notificationTitle ?? data['title'] as String? ?? '').trim(),
      body: (notificationBody ?? data['body'] as String? ?? '').trim(),
      destination: destinationForData(data),
      proposalId: data['kind'] == kConfirmTransactionKind && proposal.isNotEmpty
          ? proposal
          : null,
      speech: data['voice'] == '1'
          ? ((data['speech'] as String?)?.trim() ?? '').isNotEmpty
                ? (data['speech'] as String).trim()
                : null
          : null,
      habitTrial:
          data['kind'] == kHabitTrialKind && trial.isNotEmpty && stage != null
          ? (id: trial, stage: stage)
          : null,
      houseLearningId: data['kind'] == kHouseLearningKind && learning.isNotEmpty
          ? learning
          : null,
      sourceUrl: sourceUrlFromData(data),
      channelId:
          _nonEmpty(data['channel'] as String?) ??
          (data['moment'] == 'place_reminder' ? kPlaceChannelId : null),
      moment: _nonEmpty(data['moment'] as String?),
      appointmentId:
          data['kind'] == kAppointmentCheckKind && appointment.isNotEmpty
          ? appointment
          : data['kind'] == kAppointmentOccurrenceKind && appointment.isNotEmpty
          // A recurring one carries which time was asked about.
          ? '$appointment@${(data['appointment_at'] as String? ?? '').trim()}'
          : data['kind'] == kAppointmentChildKind && appointment.isNotEmpty
          ? '$appointment@${(data['appointment_at'] as String? ?? '').trim()}'
                '$kChildReferenceSuffix'
          : null,
    );
  }

  /// The headline.
  final String title;

  /// The text.
  final String body;

  /// Where a tap goes; null opens the app where it was.
  final AlertDestination? destination;

  /// A bank transaction waiting for «إنت؟» — the notification then carries
  /// the two answers as buttons, so it can be settled from the shade.
  final String? proposalId;

  /// What Zad says out loud — a voice moment's `speech` (the morning
  /// greeting, a dose, «رجعت!»). Null for a plain alert.
  final String? speech;

  /// A two-week trial waiting for an answer (ZAD_PLAN 5.4) — the notification
  /// then carries the stage's two buttons.
  final HabitTrialRef? habitTrial;

  /// A weekly «اتعلمت إن» waiting for «صح / مش صح» (ZAD_PLAN 5.2) — the
  /// notification then carries the two buttons.
  final String? houseLearningId;

  /// The offer's own post or video (`data.source_url`, https only): a tap on
  /// the notification opens it (ZAD_PLAN ٤.٢٢).
  final String? sourceUrl;

  /// A medical appointment Zad asks «رحت الموعد؟» about — the notification
  /// then carries one confirm button.
  final String? appointmentId;

  /// The Android channel the server named (`data.channel`), or null.
  final String? channelId;

  /// The server's name for why it speaks (`data.moment`), or null.
  final String? moment;

  /// Which of Zad's recorded channels may say it with the app closed.
  String? get voiceMoment => switch (moment) {
    'appointment_soon' => 'appointment',
    'shortage' => 'shortage',
    _ => null,
  };

  /// Worth showing at all.
  bool get isShowable => title.isNotEmpty || body.isNotEmpty;
}

String? _nonEmpty(String? s) {
  final t = s?.trim() ?? '';
  return t.isEmpty ? null : t;
}

/// [url] when it is a link the phone may open: https, no spaces, not absurdly
/// long. The server checks the same; this keeps an older server's or a
/// tampered value from reaching the browser.
String? safeSourceUrl(String? url) {
  final u = url?.trim() ?? '';
  if (!RegExp(r'^https://\S{4,500}$').hasMatch(u)) return null;
  // Amazon earns or becomes a tagged search; an unpaid SHEIN link is no link.
  return commissionUrl(u, null);
}

/// The offer link a push's `data` carries, or null.
String? sourceUrlFromData(Map<String, dynamic> data) =>
    safeSourceUrl(data['source_url'] as String?);

/// The notification's «🔗 افتح العرض» button.
const String kOpenSourceActionId = 'zad_open_source';

const String _linkPayloadPrefix = 'link:';

/// [inner] with the offer's link in front of it, so a tap can open the link
/// and a button can still answer what [inner] asks. A link holds no
/// whitespace, so a newline ends it.
String? withSourceLink(String? inner, String? url) {
  final link = safeSourceUrl(url);
  return link == null ? inner : '$_linkPayloadPrefix$link\n${inner ?? ''}';
}

/// The link a payload carries in front, or null.
String? sourceUrlFromPayload(String? payload) {
  if (payload == null || !payload.startsWith(_linkPayloadPrefix)) return null;
  final end = payload.indexOf('\n');
  return safeSourceUrl(
    payload.substring(_linkPayloadPrefix.length, end < 0 ? null : end),
  );
}

/// The payload without its link in front.
String? withoutSourceLink(String? payload) {
  if (payload == null || !payload.startsWith(_linkPayloadPrefix)) {
    return payload;
  }
  final end = payload.indexOf('\n');
  final rest = end < 0 ? '' : payload.substring(end + 1);
  return rest.isEmpty ? null : rest;
}

/// `data.kind` of zad-brain's «رحت الموعد؟» push.
const String kAppointmentCheckKind = 'appointment_went_check';

/// The same question about one time of a recurring appointment. A kind of its
/// own, so an app that would write `done` over the series shows no button.
const String kAppointmentOccurrenceKind = 'appointment_went_occurrence';

/// The question to the adult responsible for a minor: «`<name>` راح الموعد؟».
const String kAppointmentChildKind = 'appointment_went_child';

/// Ends the reference of a minor's appointment; the adult cannot read its row.
const String kChildReferenceSuffix = '@child';

/// Its one button, «أيوه رحت».
const String kAppointmentWentActionId = 'zad_appointment_went';

const String _appointmentPayloadPrefix = 'appt_went:';

/// The payload of a «رحت الموعد؟» notification.
String appointmentCheckPayload(String appointmentId) =>
    '$_appointmentPayloadPrefix$appointmentId';

/// The appointment a payload asks about, or null.
String? appointmentFromCheckPayload(String? payload) =>
    payload == null || !payload.startsWith(_appointmentPayloadPrefix)
    ? null
    : _nonEmpty(payload.substring(_appointmentPayloadPrefix.length));

/// The voice moment notification's «اسمع زاد» button.
const String kListenActionId = 'zad_listen';

const String _speakPayloadPrefix = 'speak:';

/// The payload of a voice moment's notification: what to say when «اسمع زاد»
/// is pressed.
String speakPayload(String speech) => '$_speakPayloadPrefix$speech';

/// The words a voice moment's payload carries, or null.
String? speechFromPayload(String? payload) =>
    payload == null || !payload.startsWith(_speakPayloadPrefix)
    ? null
    : _nonEmpty(payload.substring(_speakPayloadPrefix.length));

/// The screen a `route` names, or null for one this app does not know — a
/// newer server's route must not crash an older phone.
AlertDestination? destinationFor(String? route) => switch (route) {
  'transaction_proposals' => AlertDestination.proposals,
  'pharmacy' => AlertDestination.pharmacy,
  'home' => AlertDestination.home,
  'family' => AlertDestination.family,
  'bank_fix' => AlertDestination.rescue,
  'glucose' => AlertDestination.glucose,
  _ => null,
};

/// Where a push's `data` sends a tap: its `route`, else the voice moment it
/// is. «اقفل يومك» (`moment: close_day`) carries no route — its card is on the
/// home in the evening (ZAD_PLAN ٣.٢).
AlertDestination? destinationForData(Map<String, dynamic> data) =>
    destinationFor(data['route'] as String?) ??
    (data['moment'] == kCloseDayMoment ? AlertDestination.home : null);

/// `data.moment` of the 9:30pm «اقفل يومك» push.
const String kCloseDayMoment = 'close_day';

/// `data.kind` of the push zad-brain sends with a bank confirmation question.
const String kConfirmTransactionKind = 'confirm_transaction';

/// The notification's «أيوه، أنا» button.
const String kConfirmActionId = 'zad_confirm_transaction';

/// The notification's «مش أنا» button.
const String kRejectActionId = 'zad_reject_transaction';

const String _proposalPayloadPrefix = 'transaction_proposal:';

/// The payload of a notification that asks about one proposal. Starts with a
/// prefix [destinationForPayload] routes to the proposals tab, so a plain tap
/// (no button) still lands where the question is.
String proposalPayload(String proposalId) =>
    '$_proposalPayloadPrefix$proposalId';

/// The proposal a notification payload asks about, or null.
String? proposalIdFromPayload(String? payload) {
  if (payload == null || !payload.startsWith(_proposalPayloadPrefix)) {
    return null;
  }
  final id = payload.substring(_proposalPayloadPrefix.length).trim();
  return id.isEmpty ? null : id;
}

/// The dose notification's «أخدتها» button.
const String kDoseTakenActionId = 'zad_dose_taken';

/// The dose notification's «أجّل» button.
const String kDoseSnoozeActionId = 'zad_dose_snooze';

const String _dosePayloadPrefix = 'dose:';

/// The payload of a dose reminder: which medicine and which daily time
/// (`HH:mm`), so its buttons can answer that exact slot.
String dosePayload(String medicineId, String time) =>
    '$_dosePayloadPrefix$medicineId|$time';

/// The medicine and time a dose payload names, or null.
({String medicineId, String time})? doseFromPayload(String? payload) {
  if (payload == null || !payload.startsWith(_dosePayloadPrefix)) return null;
  final parts = payload.substring(_dosePayloadPrefix.length).split('|');
  if (parts.length != 2 || parts[0].isEmpty) return null;
  if (!RegExp(r'^\d{2}:\d{2}$').hasMatch(parts[1])) return null;
  return (medicineId: parts[0], time: parts[1]);
}

/// A dose button's answer: true for «أخدتها», false for «أجّل», null for a
/// tap on the notification itself.
bool? doseAnswerFromAction(String? actionId) => switch (actionId) {
  kDoseTakenActionId => true,
  kDoseSnoozeActionId => false,
  _ => null,
};

/// Where a stage of a two-week trial stands: asked to start, or measured and
/// asked to keep (ZAD_PLAN 5.4).
enum HabitTrialStage {
  /// «نجرب أسبوعين؟»
  proposed,

  /// «نثبّتها ولا نبطّلها؟»
  measured,
}

/// A trial a notification asks about.
typedef HabitTrialRef = ({String id, HabitTrialStage stage});

/// The stage a push's `data.stage` names, or null for one this app does not
/// know.
HabitTrialStage? habitTrialStageFor(String? wire) => switch (wire) {
  'proposed' => HabitTrialStage.proposed,
  'measured' => HabitTrialStage.measured,
  _ => null,
};

/// `data.kind` of zad-brain's habit trial push.
const String kHabitTrialKind = 'habit_trial';

/// The trial notification's yes button: «نجرب» or «ثبّتها».
const String kHabitYesActionId = 'zad_habit_yes';

/// Its no button: «لأ» or «بطّلها».
const String kHabitNoActionId = 'zad_habit_no';

const String _habitPayloadPrefix = 'habit_trial:';

/// The payload of a trial notification. The stage rides along so the button
/// labels and the reply match what was asked.
String habitTrialPayload(HabitTrialRef trial) =>
    '$_habitPayloadPrefix${trial.id}|${trial.stage.name}';

/// The trial a payload asks about, or null.
HabitTrialRef? habitTrialFromPayload(String? payload) {
  if (payload == null || !payload.startsWith(_habitPayloadPrefix)) return null;
  final parts = payload.substring(_habitPayloadPrefix.length).split('|');
  if (parts.length != 2 || parts[0].isEmpty) return null;
  final stage = habitTrialStageFor(parts[1]);
  return stage == null ? null : (id: parts[0], stage: stage);
}

/// A trial button's answer: true for yes, false for no, null for a tap on
/// the notification itself.
bool? habitAnswerFromAction(String? actionId) => switch (actionId) {
  kHabitYesActionId => true,
  kHabitNoActionId => false,
  _ => null,
};

/// `data.kind` of zad-brain's weekly digest push that said a learning.
const String kHouseLearningKind = 'house_learning';

/// The learning notification's «صح» button.
const String kLearningYesActionId = 'zad_learning_yes';

/// Its «مش صح» button.
const String kLearningNoActionId = 'zad_learning_no';

const String _learningPayloadPrefix = 'house_learning:';

/// The payload of a learning notification.
String houseLearningPayload(String learningId) =>
    '$_learningPayloadPrefix$learningId';

/// The learning a payload asks about, or null.
String? houseLearningFromPayload(String? payload) {
  if (payload == null || !payload.startsWith(_learningPayloadPrefix)) {
    return null;
  }
  return _nonEmpty(payload.substring(_learningPayloadPrefix.length));
}

/// A learning button's answer: true for «صح», false for «مش صح», null for a
/// tap on the notification itself.
bool? learningAnswerFromAction(String? actionId) => switch (actionId) {
  kLearningYesActionId => true,
  kLearningNoActionId => false,
  _ => null,
};

/// Where a tapped local notification goes, for every payload shape.
AlertDestination? destinationForPayload(String? payload) =>
    proposalIdFromPayload(payload) != null
    ? AlertDestination.proposals
    : doseFromPayload(payload) != null
    ? AlertDestination.pharmacy
    : habitTrialFromPayload(payload) != null ||
          houseLearningFromPayload(payload) != null
    ? AlertDestination.home
    : destinationFor(payload);

/// A notification button's answer: true for «أيوه، أنا», false for «مش أنا»,
/// null for a tap on the notification itself or any other button.
bool? confirmationFromAction(String? actionId) => switch (actionId) {
  kConfirmActionId => true,
  kRejectActionId => false,
  _ => null,
};

/// The payload a local notification carries, so a tap on it can be routed the
/// same way as a tap on a push.
String? payloadFor(AlertDestination? d) => switch (d) {
  AlertDestination.proposals => 'transaction_proposals',
  AlertDestination.pharmacy => 'pharmacy',
  AlertDestination.home => 'home',
  AlertDestination.family => 'family',
  AlertDestination.rescue => 'bank_fix',
  AlertDestination.glucose => 'glucose',
  null => null,
};

/// Whether the app has to put this on screen itself.
///
/// FCM shows a message that has a notification block on its own — but only
/// while the app is in the background. In the foreground it hands it to the
/// app and shows nothing, and a data-only message it never shows at all. So:
/// in the foreground, always; in the background, only data-only.
bool shouldShowLocally({
  required bool hasNotificationBlock,
  required bool inForeground,
}) => inForeground || !hasNotificationBlock;

/// Whether to ask zad-brain for the morning greeting now: 04:00–11:59 in the
/// account's zone ([local]), and not yet asked on that date. The server
/// dedupes per day too; this keeps an app opened ten times a morning from
/// calling ten times.
bool shouldAskMorningGreeting({
  required DateTime local,
  required String? lastAskedDate,
}) {
  if (local.hour < 4 || local.hour >= 12) return false;
  return lastAskedDate != morningDateKey(local);
}

/// The date [shouldAskMorningGreeting] remembers.
String morningDateKey(DateTime local) =>
    '${local.year.toString().padLeft(4, '0')}-'
    '${local.month.toString().padLeft(2, '0')}-'
    '${local.day.toString().padLeft(2, '0')}';
