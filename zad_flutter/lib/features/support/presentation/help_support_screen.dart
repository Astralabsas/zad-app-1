/// Kotlin's `HelpSupportScreen`: a usage-help chat (general questions only —
/// it says plainly that it cannot see the account), the crash-log button in
/// the top bar that shows, shares or clears the on-phone log — and, above the
/// chat, «كلّم فريق الدعم»: a complaint for a person, emailed to the support
/// inbox with the chat and (if the customer agrees) the crash log. And «كلّم
/// موظف دعم دلوقتي»: a live conversation in this same chat, during which the
/// assistant is silent.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_field_dialog.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_icons.dart';
import 'package:zad/core/design/tokens/zad_motion.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/support/data/support_assistant.dart';
import 'package:zad/features/support/data/support_live.dart';
import 'package:zad/features/support/data/support_tickets.dart';
import 'package:zad/features/support/presentation/support_scene.dart';
import 'package:zad/shared/ads/presentation/inline_ad.dart';
import 'package:zad/shared/quota/application/retry_after_ad.dart';
import 'package:zad/shared/quota/domain/ad_kind.dart';
import 'package:zad/shared/quota/presentation/ad_or_premium_actions.dart';
import 'package:zad/shared/quota/presentation/out_of_attempts_sheet.dart';
import 'package:zad/shared/worlds/world_scaffold.dart';
import 'package:zad/shared/worlds/zad_world.dart';

/// Opens the support screen.
Future<void> showHelpSupportScreen(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const HelpSupportScreen()),
    );

typedef _Message = ({String text, bool isUser});

// Holds the welcome's place; its words are drawn in the screen's language.
const _Message _welcome = (text: '', isUser: false);

/// The support chat.
class HelpSupportScreen extends ConsumerStatefulWidget {
  /// Creates the screen.
  const new({super.key});

  @override
  ConsumerState<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends ConsumerState<HelpSupportScreen> {
  final List<_Message> _messages = <_Message>[_welcome];
  final TextEditingController _input = TextEditingController();
  // The scaffold owns the scroll; its position is picked up from the metrics
  // notification so a new message can be scrolled to.
  ScrollPosition? _position;
  bool _typing = false;
  // Index of the message the model answered last; the ad sits under it
  // (owner, 11/11: one ad per AI request). -1 = none, so none on failure.
  int _adAt = -1;
  int _answers = 0;
  // A ticket reached the team; cleared when the customer writes again.
  bool _ticketSent = false;

  /// The open live handoff's ticket; null while the assistant answers.
  String? _liveTicket;
  StreamSubscription<List<SupportLine>>? _lines;
  final Set<int> _seen = <int>{};
  bool _historyLoaded = false;

  @override
  void initState() {
    super.initState();
    unawaited(_watchSupport());
  }

  /// The agent's lines arrive while the page is open.
  Future<void> _watchSupport() async {
    await _refreshLive();
    if (!mounted) return;
    try {
      _lines = ref
          .read(supportLiveProvider)
          .lines()
          .listen(
            _onLines,
            onError: (Object e) => debugPrint('support lines: $e'),
          );
    } on Object catch (e) {
      debugPrint('support lines: $e');
    }
  }

  Future<void> _refreshLive() async {
    try {
      final ticket = await ref.read(supportLiveProvider).openTicket();
      if (mounted && ticket != _liveTicket) {
        setState(() => _liveTicket = ticket);
      }
    } on Object catch (e) {
      debugPrint('support state: $e');
    }
  }

  void _onLines(List<SupportLine> lines) {
    if (!mounted) return;
    final fresh = <_Message>[];
    var closed = false;
    final since = DateTime.now().subtract(const Duration(days: 3));
    for (final line in lines) {
      if (!_seen.add(line.id)) continue;
      if (line.sender == 'system') closed = true;
      // On opening: the open conversation, and recent agent answers. After
      // that the customer's own lines are already on the screen.
      final show = _historyLoaded
          ? line.sender != 'customer'
          : line.ticketId == _liveTicket ||
                (line.sender == 'agent' && line.createdAt.isAfter(since));
      if (!show) continue;
      fresh.add((
        text: line.sender == 'agent'
            ? context.l10n.supportAgentLine(line.body)
            : line.body,
        isUser: line.sender == 'customer',
      ));
    }
    _historyLoaded = true;
    if (fresh.isNotEmpty) {
      setState(() => _messages.addAll(fresh));
      _toBottom();
    }
    if (closed) unawaited(_refreshLive());
  }

  void _say(String text, {required bool isUser}) {
    if (!mounted) return;
    setState(() => _messages.add((text: text, isUser: isUser)));
    _toBottom();
  }

  Future<void> _startLive() async {
    try {
      await ref
          .read(supportLiveProvider)
          .start(
            _messages
                .skip(1)
                .map((m) => (text: m.text, isUser: m.isUser))
                .toList(),
          );
      await _refreshLive();
      if (mounted) _say(context.l10n.supportLiveStarted, isUser: false);
    } on Object catch (e) {
      debugPrint('support handoff: $e');
      if (mounted) _say(context.l10n.supportLiveFailed, isUser: false);
    }
  }

  Future<void> _endLive() async {
    try {
      await ref.read(supportLiveProvider).end();
    } on Object catch (e) {
      debugPrint('support handoff end: $e');
    }
    await _refreshLive();
  }

  /// The line to the agent; false when the handoff turned out to be closed.
  Future<bool> _sendLive(String text) async {
    try {
      if (await ref.read(supportLiveProvider).say(text)) return true;
      await _refreshLive();
      return _liveTicket != null;
    } on Object catch (e) {
      debugPrint('support line: $e');
      if (mounted) _say(context.l10n.supportLiveSendFailed, isUser: false);
      return true;
    }
  }

  @override
  void dispose() {
    unawaited(_lines?.cancel());
    _input.dispose();
    super.dispose();
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) unawaited(_scrollToEnd());
  });

  Future<void> _scrollToEnd() async {
    final position = _position;
    if (position == null || !position.hasContentDimensions) return;
    await position.animateTo(
      position.maxScrollExtent,
      duration: ZadDuration.quick,
      curve: ZadCurves.standard,
    );
    // The list builds lazily, so its end moves while it scrolls (and its
    // estimate can overshoot): land exactly on the end, so the newest message
    // is fully in view.
    for (var i = 0; i < 4; i++) {
      if (!mounted || !position.hasContentDimensions) return;
      if (position.pixels == position.maxScrollExtent) return;
      position.jumpTo(position.maxScrollExtent);
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _typing) return;
    _input.clear();
    setState(() {
      _messages.add((text: text, isUser: true));
      _ticketSent = false;
    });
    if (_liveTicket != null) {
      _toBottom();
      if (await _sendLive(text) || !mounted) return;
    }
    await _ask(text);
  }

  /// The question refused for want of attempts, until it is answered.
  String? _refused;

  /// The refused question again, after the ad: the new answer takes the
  /// refusal's place.
  Future<void> _askAgain() async {
    final question = _refused;
    if (question == null || _typing || !mounted) return;
    if (_messages.lastOrNull?.isUser == false) _messages.removeLast();
    await _ask(question, afterAd: true);
  }

  Future<void> _ask(String text, {bool afterAd = false}) async {
    setState(() {
      _typing = true;
      _refused = null;
    });
    _toBottom();
    var out = false;
    final answer = await ref
        .read(supportAssistantProvider)
        .ask(text, onOutOfAttempts: () => out = true);
    if (!mounted) return;
    setState(() {
      _messages.add((text: answer, isUser: false));
      _typing = false;
      if (out) _refused = text;
      // The fallback is the failure text, not an answer: no ad on it. Nor
      // beside the buttons of a refusal.
      if (!out && answer != context.l10n.supFallback) {
        _adAt = _messages.length - 1;
        _answers++;
      }
    });
    _toBottom();
    // The assistant may have opened the handoff itself.
    unawaited(_refreshLive());
    if (out && !afterAd) {
      await offerAdThenRetry(context, AdKind.chat, _askAgain);
    }
  }

  bool get _showAd => !_typing && _adAt == _messages.length - 1;

  /// «كلّم فريق الدعم»: what happened, sent to a person.
  Future<void> _contactSupport() async {
    var attachLog = true;
    final request = await showFieldDialog<({String subject, String message})>(
      context: context,
      initial: const <String>['', ''],
      builder: (dialogContext, fields) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: Text(dialogContext.l10n.supContactTeam),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  dialogContext.l10n.supFormIntro,
                  style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
                ),
                const SizedBox(height: ZadSpacing.md),
                TextField(
                  controller: fields[0],
                  maxLength: 120,
                  decoration: InputDecoration(
                    labelText: dialogContext.l10n.supSubject,
                    hintText: dialogContext.l10n.supSubjectHint,
                  ),
                ),
                const SizedBox(height: ZadSpacing.sm),
                TextField(
                  controller: fields[1],
                  minLines: 4,
                  maxLines: 8,
                  decoration: InputDecoration(
                    labelText: dialogContext.l10n.supDetails,
                    alignLabelWithHint: true,
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: attachLog,
                  onChanged: (v) => setDialog(() => attachLog = v ?? false),
                  title: Text(dialogContext.l10n.supAttachLog),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(dialogContext.l10n.commonCancel),
            ),
            FilledButton(
              onPressed: () {
                final subject = fields[0].text.trim();
                final message = fields[1].text.trim();
                if (message.isEmpty) return;
                Navigator.of(dialogContext).pop((
                  subject: subject.isEmpty
                      ? 'طلب دعم' // l10n: data (mailed to the support team)
                      : subject,
                  message: message,
                ));
              },
              child: Text(dialogContext.l10n.commonSend),
            ),
          ],
        ),
      ),
    );
    if (request == null || !mounted) return;

    final log = attachLog ? ref.read(crashLogProvider).exportAll() : null;
    final messenger = ScaffoldMessenger.of(context);
    SupportDelivery? delivery;
    try {
      delivery = await ref
          .read(supportTicketsProvider)
          .submit(
            subject: request.subject,
            message: request.message,
            conversation: _messages
                .skip(1)
                .map((m) => (text: m.text, isUser: m.isUser))
                .toList(),
            crashLog: log,
          );
    } on Object catch (e) {
      debugPrint('support request not saved: $e');
    }
    if (!mounted) return;
    if (delivery == SupportDelivery.emailed) {
      setState(() {
        _ticketSent = true;
        _messages.add((
          text: context.l10n.supTicketSent,
          isUser: false,
        ));
      });
      _toBottom();
      return;
    }
    // Not emailed (no mail key on the server yet, or no network): the
    // customer's own mail app, on the same inbox, so it still arrives.
    final opened = await launchUrl(
      SupportTickets.mailto(
        subject: request.subject,
        message: request.message,
        crashLog: log,
      ),
    ).catchError((Object _) => false);
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          opened
              ? context.l10n.supMailOpened
              : context.l10n.supMailUs(SupportTickets.inbox),
        ),
      ),
    );
  }

  Future<void> _crashLog() async {
    final log = ref.read(crashLogProvider);
    var text = log.exportAll();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialog) => AlertDialog(
          title: Text(dialogContext.l10n.supCrashLog),
          content: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Text(
              text.length > 1200 ? text.substring(0, 1200) : text,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => unawaited(
                SharePlus.instance.share(
                  ShareParams(
                    text: text,
                    subject: dialogContext.l10n.supShareLogSubject,
                  ),
                ),
              ),
              child: Text(dialogContext.l10n.familyActionShare),
            ),
            TextButton(
              onPressed: () async {
                await log.clear();
                setDialog(() => text = '');
              },
              child: Text(dialogContext.l10n.supClearLog),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(dialogContext.l10n.commonClose),
            ),
          ],
        ),
      ),
    );
  }

  SupportPhase get _phase => _ticketSent
      ? SupportPhase.ticketSent
      : _messages.length > 1
      ? SupportPhase.chatting
      : SupportPhase.waiting;

  bool _onMetrics(ScrollMetricsNotification n) {
    if (n.metrics.axis == Axis.vertical && n.depth == 0) {
      _position = Scrollable.maybeOf(n.context)?.position;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final phase = _phase;
    final extra = _typing || _showAd || _refused != null ? 1 : 0;
    return Scaffold(
      backgroundColor: ZadColors.canvasMid,
      body: NotificationListener<ScrollMetricsNotification>(
        onNotification: _onMetrics,
        child: ZadWorldScaffold(
          world: ZadWorld.chat,
          title: l.supScreenTitle,
          eyebrow: l.supScreenEyebrow,
          stateLine: phase.line(l),
          scene: (loop) => SupportWorldScene(loop, phase: phase),
          zado: ZadWorldZado(state: phase.pose),
          showLinks: false,
          headerAction: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              IconButton(
                tooltip: l.supContactTeam,
                icon: Icon(Icons.mail_outline, color: ZadColors.inkMuted),
                onPressed: () => unawaited(_contactSupport()),
              ),
              IconButton(
                tooltip: l.supCrashLog,
                icon: Icon(Icons.bug_report, color: ZadColors.inkMuted),
                onPressed: () => unawaited(_crashLog()),
              ),
            ],
          ),
          slivers: <Widget>[
            // A person, not only the helper: in plain sight, not behind a
            // menu.
            SliverToBoxAdapter(
              child: _PersonBar(
                live: _liveTicket != null,
                onForm: () => unawaited(_contactSupport()),
                onStart: () => unawaited(_startLive()),
                onEnd: () => unawaited(_endLive()),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.all(ZadSpacing.lg),
              sliver: SliverList.separated(
                itemCount: _messages.length + extra,
                separatorBuilder: (_, _) =>
                    const SizedBox(height: ZadSpacing.md),
                itemBuilder: (context, i) => i == _messages.length
                    ? (_typing
                          ? const _Typing()
                          : _refused != null
                          ? AdOrPremiumActions(
                              kind: AdKind.chat,
                              onEarned: () => unawaited(
                                Future<void>.delayed(
                                  adRetryDelays.first,
                                  _askAgain,
                                ),
                              ),
                            )
                          : ZadInlineAd(key: ValueKey<int>(_answers)))
                    : _Bubble(
                            i == 0
                                ? (text: l.supWelcome, isUser: false)
                                : _messages[i],
                          )
                          .animate()
                          .fadeIn(duration: ZadDuration.quick)
                          .moveY(begin: 8, curve: ZadCurves.standard),
              ),
            ),
          ],
          bottomBar: ColoredBox(
            color: ZadColors.surface,
            child: Padding(
              padding: const EdgeInsets.all(ZadSpacing.lg),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => unawaited(_send()),
                      decoration: InputDecoration(
                        hintText: l.supInputHint,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: ZadSpacing.lg,
                          vertical: ZadSpacing.md,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(
                            color: ZadColors.outlineVariant,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: const BorderSide(
                            color: ZadColors.green700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: ZadSpacing.md),
                  SizedBox.square(
                    dimension: 48,
                    child: IconButton.filled(
                      tooltip: l.commonSend,
                      style: IconButton.styleFrom(
                        backgroundColor: ZadColors.green700,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: _typing ? null : () => unawaited(_send()),
                      icon: const Icon(ZadIcons.send),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The way to a person: a written request, a live conversation, or — while
/// one is open — how to end it.
class _PersonBar extends StatelessWidget {
  const new({
    required this.live,
    required this.onForm,
    required this.onStart,
    required this.onEnd,
  });

  final bool live;
  final VoidCallback onForm;
  final VoidCallback onStart;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    final style = ZadType.bodyMedium.copyWith(
      fontWeight: FontWeight.w700,
      color: ZadColors.green700,
    );
    return Material(
      color: ZadColors.mint100,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: ZadSpacing.lg),
        child: Row(
          children: <Widget>[
            const Icon(Icons.support_agent, color: ZadColors.green700),
            const SizedBox(width: ZadSpacing.md),
            Expanded(
              child: InkWell(
                onTap: live ? null : onForm,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: ZadSpacing.md),
                  child: Text(
                    live
                        ? context.l10n.supportLiveNow
                        : context.l10n.supPersonBarText,
                    style: style,
                  ),
                ),
              ),
            ),
            TextButton(
              onPressed: live ? onEnd : onStart,
              child: Text(
                live
                    ? context.l10n.supportLiveEnd
                    : context.l10n.supportLiveAsk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AgentBadge extends StatelessWidget {
  const new({required this.size, required this.filled});

  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: filled
          ? ZadColors.green700
          : ZadColors.green700.withValues(alpha: 0.1),
    ),
    child: Icon(
      Icons.support_agent,
      size: size * 0.55,
      color: filled ? Colors.white : ZadColors.green700,
    ),
  );
}

class _Bubble extends StatelessWidget {
  const new(this.message);

  final _Message message;

  @override
  Widget build(BuildContext context) {
    final user = message.isUser;
    const r = Radius.circular(16);
    const tail = Radius.circular(4);
    final bubble = ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.75,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: user ? ZadColors.green700 : ZadColors.surface,
          borderRadius: BorderRadiusDirectional.only(
            topStart: r,
            topEnd: r,
            bottomStart: user ? r : tail,
            bottomEnd: user ? tail : r,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(ZadSpacing.md),
          child: Text(
            message.text,
            style: ZadType.bodyMedium.copyWith(
              height: 1.6,
              color: user ? Colors.white : ZadColors.ink,
            ),
          ),
        ),
      ),
    );
    return Row(
      mainAxisAlignment: user ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        if (!user) ...<Widget>[
          const _AgentBadge(size: 32, filled: true),
          const SizedBox(width: ZadSpacing.sm),
        ],
        Flexible(child: bubble),
      ],
    );
  }
}

class _Typing extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) => Row(
    children: <Widget>[
      const SizedBox(width: 40),
      DecoratedBox(
        decoration: BoxDecoration(
          color: ZadColors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.all(ZadSpacing.md),
          child: Text(
            context.l10n.supTyping,
            style: ZadType.labelMedium.copyWith(color: ZadColors.inkMuted),
          ),
        ),
      ),
    ],
  );
}
