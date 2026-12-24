/// Kotlin's `ZadVoiceBottomSheet`, in the turn-by-turn mode Kotlin falls back
/// to: hold the microphone and speak, let go and زاد answers in her voice —
/// one voice, a girl's, in the account's dialect (the owner's decision,
/// 2026-09-27; Kotlin's Sarah/Karim/pet persona picker is not carried over).
/// The dark sheet, the status pill, the orb, the 26 wave bars, the
/// hold-to-talk button and the ready questions — as Kotlin draws them.
///
/// The live call (`zad-voice-live`) is cancelled for good, so this is the
/// sheet's only mode, and Kotlin's «المكالمة المباشرة مش متاحة» note and its
/// retry button have nothing to point at. The turn goes through the chat —
/// Whisper, then the same agent turn a typed message makes, sent with
/// `viaVoice` (Kotlin's `voiceMode = true`: a short reply written to be heard)
/// — and the chat controller speaks the reply once, never followed by
/// listening on its own (Kotlin's loop fix). A failed turn says so; it never
/// re-speaks the previous answer.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_palette.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/ads/presentation/ai_wait_ad.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/chat/application/chat_controller.dart';
import 'package:zad/shared/chat/application/voice_input_controller.dart';
import 'package:zad/shared/mascot/presentation/zad_mascot.dart';
import 'package:zad/shared/orb/application/companion_mood.dart';
import 'package:zad/shared/orb/application/pet_sound.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/presentation/ad_or_premium_actions.dart';
import 'package:zad/shared/voice/application/barge_in.dart';
import 'package:zad/shared/voice/application/voice_output_controller.dart';
import 'package:zad/shared/voice/application/zad_voice.dart';

/// Opens the sheet.
Future<void> showZadVoiceSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      // The sheet draws its own handle (white, on the dark sheet).
      showDragHandle: false,
      backgroundColor: ZadPalette.voiceDarkSheetBg,
      barrierColor: Colors.black.withValues(alpha: 0.70),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (_) => const ZadVoiceSheet(),
    );

/// The sheet.
class ZadVoiceSheet extends ConsumerStatefulWidget {
  /// Creates the sheet.
  const new({super.key});

  @override
  ConsumerState<ZadVoiceSheet> createState() => _ZadVoiceSheetState();
}

class _ZadVoiceSheetState extends ConsumerState<ZadVoiceSheet> {
  static List<String> _chips(ZadL10n l) => <String>[
    l.voiceChipSpending,
    l.voiceChipMeal,
    l.voiceChipLeft,
    l.voiceChipCoffee,
  ];

  // Both captured in initState: `ref` may not be used in dispose.
  late final ZadVoice _voice;
  late final VoiceInputController _input;
  late final BargeInMonitoring _monitor;
  bool _recording = false;

  // Barge-in: the mic is open only to hear an interruption (_monitoring),
  // the customer has started talking over زاد (_barged), or the recording
  // is theirs to keep, by a tap or by speech (_keep).
  final BargeInDetector _detector = BargeInDetector();
  bool _monitoring = false;
  bool _barged = false;
  bool _keep = false;

  @override
  void initState() {
    super.initState();
    _monitor = ref.read(bargeInMonitoringProvider.notifier);
    _voice = ref.read(zadVoiceProvider);
    _input = ref.read(voiceInputControllerProvider.notifier);
    // «لحظة واحدة…» in her voice, kept for the next question — once per
    // install, a few requests, never on the way of this one.
    unawaited(ref.read(voiceOpenersProvider).warmUp());
  }

  final ValueNotifier<double> _mic = ValueNotifier<double>(0);
  String _recognized = '';
  // Zad's answer, shown the moment it arrives: the audio takes seconds more,
  // and a silent sheet in between read as «مش شغال» (owner, 2026-10-01).
  String _reply = '';

  /// Answers landed while the sheet is open. Keys the ad under the reply, so
  /// each answer brings its own (owner 11/11: one ad per AI request).
  int _answers = 0;

  /// A turn this sheet sent that has not settled yet.
  bool _awaitingTurn = false;

  /// The last turn this sheet sent failed.
  bool _turnFailed = false;

  /// The reply that was refused for want of attempts, while it is on screen.
  String? _lockedReplyId;

  @override
  void dispose() {
    _mic.dispose();
    _voice.stop();
    // Not inside dispose: a provider may not change while the tree unmounts.
    unawaited(Future<void>.microtask(_monitor.clear));
    if (_recording) unawaited(_input.cancel());
    super.dispose();
  }

  void _submit(String text) {
    if (text.trim().isEmpty) return;
    if (ref.read(chatControllerProvider.notifier).openScreenLocally(text)) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _recognized = text;
      _reply = '';
      _awaitingTurn = true;
      _turnFailed = false;
    });
    unawaited(
      ref.read(chatControllerProvider.notifier).send(text, viaVoice: true),
    );
  }

  /// زاد started speaking: opens the mic to hear the customer talk over it.
  void _startMonitoring() {
    if (_monitoring || _recording || !ref.read(bargeInEnabledProvider)) return;
    _monitoring = true;
    _barged = false;
    _keep = false;
    _detector.reset();
    _monitor.on = true;
    unawaited(
      _input.start().then((_) {
        // The speech ended, or the sheet closed, while the mic was opening.
        if (!_monitoring && !_keep && _recording) unawaited(_input.cancel());
      }),
    );
  }

  /// زاد stopped by itself without being interrupted: closes the listening mic.
  void _stopMonitoring() {
    if (!_monitoring || _barged) return;
    _monitoring = false;
    _monitor.on = false;
    unawaited(_input.cancel());
  }

  void _feedBargeIn(double level) {
    switch (_detector.feed(mic: level, own: _voice.level.value)) {
      case BargeInStep.interrupted:
        _barged = true;
        _keep = true;
        _tapMode = false;
        _monitor.on = false;
        _voice.stop();
      case BargeInStep.finished:
        _monitoring = false;
        _barged = false;
        unawaited(_input.stopAndTranscribe());
      case BargeInStep.none:
        break;
    }
  }

  /// When the finger went down, and whether the last press was only a tap.
  DateTime? _downAt;
  bool _tapMode = false;

  /// A press shorter than this is a tap, not «دوس مع الاستمرار». The old
  /// behaviour recorded a fraction of a second and answered with «لم أسمع»,
  /// so a tap never reached the server. Now it starts the recording and the
  /// next tap ends it.
  static const Duration _tapLimit = Duration(milliseconds: 450);

  Future<void> _pressDown() async {
    _downAt = ref.read(nowProvider)();
    // A tap on the mic during speech is an interruption too: the recording
    // that may already be open for barge-in becomes this press's.
    _monitoring = false;
    _barged = false;
    _keep = true;
    _monitor.on = false;
    final input = ref.read(voiceInputControllerProvider.notifier);
    if (_tapMode && ref.read(voiceInputControllerProvider).isRecording) {
      // The second tap of a tap-to-talk: this one ends it.
      _tapMode = false;
      _downAt = null;
      await input.stopAndTranscribe();
      return;
    }
    _tapMode = false;
    _voice.stop();
    if (_turnFailed) setState(() => _turnFailed = false);
    await input.start();
  }

  Future<void> _release() async {
    final down = _downAt;
    _downAt = null;
    if (down == null) return;
    if (ref.read(nowProvider)().difference(down) < _tapLimit) {
      // A tap: keep recording until the next tap.
      _tapMode = true;
      return;
    }
    await ref.read(voiceInputControllerProvider.notifier).stopAndTranscribe();
  }

  @override
  Widget build(BuildContext context) {
    final input = ref.watch(voiceInputControllerProvider);
    final chat = ref.watch(chatControllerProvider);

    // Whisper's words become the turn — Kotlin's fallback submits what the
    // recogniser heard.
    ref
      ..listen(voiceInputControllerProvider, (_, next) {
        _recording = next.isRecording;
        _mic.value = next.isRecording ? next.amplitude : 0;
        if (_monitoring && next.isRecording) _feedBargeIn(next.amplitude);
        final heard = next.transcript;
        if (heard != null) {
          ref.read(voiceInputControllerProvider.notifier).transcriptTaken();
          _submit(heard);
        }
      })
      ..listen(voiceOutputControllerProvider.select((v) => v.stage), (_, s) {
        if (s == VoiceOutputStage.speaking) {
          _startMonitoring();
        } else {
          _stopMonitoring();
        }
      })
      ..listen(chatControllerProvider.select((v) => v.isAwaitingReply), (
        was,
        now,
      ) {
        if (was != true || now || !_awaitingTurn) return;
        // The chat controller speaks a good reply itself (viaVoice). A failed
        // turn has nothing to say — and must not fall back on the last one.
        final after = ref.read(chatControllerProvider);
        final last = after.messages.lastOrNull;
        final locked =
            last != null && !last.isUser && (last.lock?.adCanHelp ?? false);
        setState(() {
          // A refused turn is sent again after the ad: its answer is still
          // this sheet's to show.
          _awaitingTurn = locked;
          _lockedReplyId = locked ? last.id : null;
          _turnFailed = after.error != null;
          if (!_turnFailed) _answers++;
          _reply = _turnFailed
              ? ''
              : after.messages
                    .lastWhere(
                      (m) => !m.isUser,
                      orElse: () => after.messages.last,
                    )
                    .text;
        });
      });

    // What the voice is doing, not whether it is busy: the reply's speech is
    // set up the moment a turn is sent, and «زاد بيتكلم…» over ten seconds of
    // silence read as «مش شغال» (owner, 2026-10-01).
    final voiceStage = ref.watch(
      voiceOutputControllerProvider.select((v) => v.stage),
    );
    // The chat's snackbar sits behind this sheet, or nowhere at all.
    final voiceFailed = ref.watch(
      voiceOutputControllerProvider.select((v) => v.failed),
    );
    return Builder(
      builder: (context) {
        final isSpeaking = voiceStage == VoiceOutputStage.speaking;
        // The mic held open only to hear an interruption is not «listening».
        final isActive = input.isRecording && (!_monitoring || _barged);
        final transcribing = input.stage == VoiceStage.transcribing;
        final thinking =
            transcribing || (_awaitingTurn && chat.isAwaitingReply);
        final preparingVoice = voiceStage == VoiceOutputStage.preparing;
        final error = switch (input.stage) {
          VoiceStage.denied => context.l10n.voiceSheetDenied,
          VoiceStage.failed => context.l10n.voiceSheetFailed,
          VoiceStage.outOfVoiceToday => context.l10n.voiceSheetOutToday,
          VoiceStage.outOfAttempts => context.l10n.voiceSheetOutOfAttempts,
          VoiceStage.tooShort => context.l10n.voiceSheetTooShort,
          _ when _turnFailed => context.l10n.voiceSheetBrainDown,
          _ => null,
        };
        final indicator = error != null || isSpeaking
            ? ZadPalette.voiceAlertAmber
            : isActive
            ? ZadPalette.voiceWaveMint
            : ZadPalette.voiceTextSoft;
        final levels = isSpeaking ? _voice.level : _mic;

        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.24),
                      borderRadius: BorderRadius.circular(9999),
                    ),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(9999),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            _Pulse(
                              on: isActive,
                              min: 0.85,
                              max: 1.35,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: indicator,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              isSpeaking
                                  ? context.l10n.voiceSpeaking
                                  : transcribing
                                  ? context.l10n.voiceWriting
                                  : thinking
                                  ? context.l10n.voiceThinking
                                  : preparingVoice
                                  ? context.l10n.voicePreparing
                                  : context.l10n.voiceTitle,
                              style: ZadType.labelLarge.copyWith(
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: <Widget>[
                          _SheetIconButton(
                            icon: Icons.close,
                            label: context.l10n.commonClose,
                            onTap: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ZadMascot(
                    state: ref.watch(companionMoodProvider),
                    size: 172,
                    audioLevel: levels,
                    onTap: () => playPetSound(PetSound.happyChirp, volume: 0.5),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 48,
                    width: double.infinity,
                    child: ValueListenableBuilder<double>(
                      valueListenable: levels,
                      builder: (_, level, _) => ZadAudioWavebars(
                        isListening: isActive,
                        soundLevel: level,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      input.stage == VoiceStage.outOfAttempts
                          ? error!
                          : error != null
                          ? context.l10n.voiceErrorRetry(error)
                          : _recognized.isNotEmpty && !isActive
                          ? _recognized
                          : isSpeaking
                          ? (_monitoring
                                ? context.l10n.voiceBargeInMicOn
                                : context.l10n.voicePressToInterrupt)
                          : thinking
                          ? context.l10n.voiceWorking
                          : isActive
                          ? context.l10n.voiceListening
                          : context.l10n.voiceTapMic,
                      textAlign: TextAlign.center,
                      style: ZadType.bodyLarge.copyWith(
                        fontWeight: FontWeight.w600,
                        color: error != null
                            ? ZadPalette.voiceAlertAmber
                            : Colors.white,
                      ),
                    ),
                  ),
                  // The balance is empty: an ad pays for this very clip, which
                  // is transcribed again without the customer speaking twice.
                  if (input.stage == VoiceStage.outOfAttempts) ...<Widget>[
                    const SizedBox(height: 12),
                    AdOrPremiumActions(
                      kind: AdKind.voice,
                      onEarned: () => unawaited(
                        ref
                            .read(voiceInputControllerProvider.notifier)
                            .transcribeAgain(),
                      ),
                    ),
                  ],
                  // One ad while the AI works (owner 15/11); the answer's own
                  // ad takes over below when it lands.
                  if (thinking && error == null) ...<Widget>[
                    const SizedBox(height: 12),
                    const ZadAiWaitAd(),
                  ],
                  if (_reply.isNotEmpty &&
                      error == null &&
                      !thinking &&
                      !isActive) ...<Widget>[
                    if (voiceFailed) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        context.l10n.chatVoiceUnavailable,
                        textAlign: TextAlign.center,
                        style: ZadType.bodyMedium.copyWith(
                          color: ZadPalette.voiceAlertAmber,
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxHeight: 160),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: SingleChildScrollView(
                        child: Text(
                          _reply,
                          textAlign: TextAlign.start,
                          style: ZadType.bodyMedium.copyWith(
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                      ),
                    ),
                    // The mic is the app's main way to ask Zad, and until
                    // 2026-11-14 its answers carried no ad (owner: «أي طلب
                    // ذكاء فيه إعلان»). Takes no room until an ad loads.
                    ZadInlineAd(key: ValueKey<int>(_answers)),
                    // The way back to the ad once its sheet was closed.
                    if (_lockedReplyId case final id?) ...<Widget>[
                      const SizedBox(height: 12),
                      AdOrPremiumActions(
                        kind: AdKind.chat,
                        onEarned: () => unawaited(
                          ref
                              .read(chatControllerProvider.notifier)
                              .resendAfterAd(id, viaVoice: true),
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 16),
                  Semantics(
                    button: true,
                    label: context.l10n.voiceHoldToTalk,
                    child: Listener(
                      onPointerDown: (_) => unawaited(_pressDown()),
                      onPointerUp: (_) => unawaited(_release()),
                      onPointerCancel: (_) => unawaited(_release()),
                      child: _Pulse(
                        on: isActive,
                        min: 1,
                        max: 1.07,
                        child: Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: isSpeaking
                                  ? const <Color>[
                                      ZadPalette.voiceAlertAmber,
                                      ZadPalette.voiceAlertBrown,
                                    ]
                                  : isActive
                                  ? const <Color>[
                                      ZadPalette.voiceDangerStart,
                                      ZadPalette.voiceDangerEnd,
                                    ]
                                  : const <Color>[
                                      ZadPalette.voiceWaveEmerald,
                                      ZadPalette.voiceWaveTealDark,
                                    ],
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.35),
                              width: 2,
                            ),
                          ),
                          child: const Icon(
                            Icons.mic,
                            color: Colors.white,
                            size: 32,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isActive
                        ? context.l10n.voiceReleaseToReply
                        : isSpeaking
                        ? context.l10n.voicePressToInterrupt
                        : context.l10n.voiceHoldToTalk,
                    style: ZadType.labelMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isActive
                          ? ZadPalette.voiceTextMint
                          : ZadPalette.voiceAlertAmber,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    context.l10n.voiceOrPick,
                    style: ZadType.labelMedium.copyWith(
                      color: ZadPalette.voiceTextSoft,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final chip in _chips(context.l10n))
                        Material(
                          color: Colors.white.withValues(alpha: 0.10),
                          shape: StadiumBorder(
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.18),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () => _submit(chip),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 44),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                child: Center(
                                  widthFactor: 1,
                                  child: Text(
                                    chip,
                                    style: ZadType.labelLarge.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: ZadPalette.voiceTextMint,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SheetIconButton extends StatelessWidget {
  const new({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white.withValues(alpha: 0.08),
    shape: const CircleBorder(),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: SizedBox.square(
        dimension: 44,
        child: Icon(
          icon,
          size: 20,
          color: Colors.white.withValues(alpha: 0.9),
          semanticLabel: label,
        ),
      ),
    ),
  );
}

/// Kotlin's `pulseGlow`: a 900ms scale between [min] and [max], reversing.
class _Pulse extends StatefulWidget {
  const new({
    required this.on,
    required this.min,
    required this.max,
    required this.child,
  });

  final bool on;
  final double min;
  final double max;
  final Widget child;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Pulse old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on) _sync();
  }

  void _sync() {
    if (widget.on) {
      _t.repeat(reverse: true);
    } else {
      _t
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.on) return widget.child;
    return AnimatedBuilder(
      animation: _t,
      builder: (_, child) => Transform.scale(
        scale:
            widget.min +
            (widget.max - widget.min) *
                Curves.fastOutSlowIn.transform(_t.value),
        child: child,
      ),
      child: widget.child,
    );
  }
}

/// Kotlin's `ZadAudioWavebars`: 26 thin bars on a parabolic envelope, a
/// 1400ms travelling wave, lifted by the sound level while listening.
class ZadAudioWavebars extends StatefulWidget {
  /// Creates the bars.
  const new({required this.isListening, this.soundLevel = 0, super.key});

  /// Whether the microphone is live.
  final bool isListening;

  /// Loudness, 0..1.
  final double soundLevel;

  @override
  State<ZadAudioWavebars> createState() => _WavebarsState();
}

class _WavebarsState extends State<ZadAudioWavebars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _phase = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _phase,
    builder: (_, _) => CustomPaint(
      painter: _WavebarsPainter(
        phase: _phase.value * 2 * math.pi,
        listening: widget.isListening,
        level: widget.soundLevel,
      ),
    ),
  );
}

class _WavebarsPainter extends CustomPainter {
  new({required this.phase, required this.listening, required this.level});

  final double phase;
  final bool listening;
  final double level;

  @override
  void paint(Canvas canvas, Size size) {
    const count = 26;
    const barWidth = 3.2;
    const spacing = 3.6;
    const total = count * barWidth + (count - 1) * spacing;
    final startX = (size.width - total) / 2;
    final centerY = size.height / 2;
    for (var i = 0; i < count; i++) {
      final norm = (i - (count - 1) / 2) / ((count - 1) / 2);
      final envelope = (1 - norm * norm * 0.72).clamp(0.25, 1.0);
      final wave = math.sin(phase + i * 0.42);
      final boost = (level * 1.8).clamp(0.0, 1.0);
      final dynamicScale = (0.28 + 0.35 * wave + 0.95 * boost).clamp(0.12, 1.0);
      final multiplier = listening
          ? (envelope * dynamicScale).clamp(0.18, 1.0)
          : (0.12 + 0.06 * wave).clamp(0.08, 0.20);
      final h = math.max<double>(size.height * 0.88 * multiplier, 4);
      final rect = Rect.fromLTWH(
        startX + i * (barWidth + spacing),
        centerY - h / 2,
        barWidth,
        h,
      );
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: listening
              ? const <Color>[
                  ZadPalette.voiceWaveMint,
                  ZadPalette.voiceWaveEmerald,
                  ZadPalette.voiceWaveTealDark,
                ]
              : <Color>[
                  ZadPalette.voiceWaveInactiveTop.withValues(alpha: 0.5),
                  ZadPalette.voiceWaveInactiveBottom.withValues(alpha: 0.3),
                ],
        ).createShader(rect);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(barWidth / 2)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_WavebarsPainter old) =>
      old.phase != phase || old.listening != listening || old.level != level;
}
