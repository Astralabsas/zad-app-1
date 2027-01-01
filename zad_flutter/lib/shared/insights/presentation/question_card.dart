/// Kotlin's ZadQuestionCard: an insight asked as a question with its answers.
/// Shown by Home, the notification center and the stuck bank notifications.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/insights/application/insights_controller.dart';
import 'package:zad/shared/insights/domain/insight.dart';

/// Kotlin's `ZadQuestionCard` (`ui/widgets/ZadQuestionCard.kt`): a brain
/// question with the answer its `answer_type` asks for.
class ZadQuestionCard extends StatefulWidget {
  /// Creates the card.
  const new({
    required this.insight,
    required this.onAnswer,
    required this.onDismiss,
    this.onOpenCamera,
    this.yesLabel,
    super.key,
  });

  /// The label of the confirming button of a yes/no question.
  final String? yesLabel;

  /// The question.
  final ZadInsight insight;

  /// Sends an answer.
  final ValueChanged<String> onAnswer;

  /// Puts it off.
  final VoidCallback onDismiss;

  /// A camera question.
  final VoidCallback? onOpenCamera;

  @override
  State<ZadQuestionCard> createState() => _ZadQuestionCardState();
}

class _ZadQuestionCardState extends State<ZadQuestionCard> {
  final TextEditingController _value = TextEditingController();

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final insight = widget.insight;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.secondary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.help_outline, size: 18, color: scheme.secondary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      insight.title,
                      style: ZadType.labelLarge.copyWith(
                        fontWeight: FontWeight.bold,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      insight.body,
                      style: ZadType.bodySmall.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox.square(
                dimension: 28,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  tooltip: context.l10n.commonDismiss,
                  onPressed: widget.onDismiss,
                  icon: Icon(
                    Icons.close,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ..._answer(scheme, insight),
        ],
      ),
    );
  }

  List<Widget> _answer(ColorScheme scheme, ZadInsight insight) {
    switch (insight.actionType) {
      case 'yes_no':
        return <Widget>[
          Row(
            children: <Widget>[
              SizedBox(
                height: 44,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(64, 44),
                  ),
                  onPressed: () => widget.onAnswer(kYesAnswer),
                  child: Text(
                    widget.yesLabel ?? context.l10n.questionYes,
                    style: ZadType.labelSmall,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 44,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(64, 44),
                  ),
                  onPressed: () => widget.onAnswer('لأ'), // l10n: data
                  child: Text(
                    context.l10n.questionNo,
                    style: ZadType.labelSmall,
                  ),
                ),
              ),
            ],
          ),
        ];
      case 'camera':
        return <Widget>[
          SizedBox(
            height: 32,
            child: FilledButton.icon(
              onPressed: widget.onOpenCamera,
              icon: const Icon(Icons.camera_alt, size: 16),
              label: Text(
                context.l10n.questionOpenCamera,
                style: ZadType.labelSmall,
              ),
            ),
          ),
        ];
      case 'number':
        return <Widget>[_field(numeric: true)];
      default:
        // An unknown type is still answered, as free text — never a question
        // with no way to respond.
        return <Widget>[_field(numeric: false)];
    }
  }

  Widget _field({required bool numeric}) {
    final valid = numeric
        ? int.tryParse(_value.text) != null
        : _value.text.trim().isNotEmpty;
    return Row(
      children: <Widget>[
        Expanded(
          child: SizedBox(
            height: 56,
            child: TextField(
              controller: _value,
              keyboardType: numeric ? TextInputType.number : null,
              inputFormatters: numeric
                  ? <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly]
                  : null,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 40,
          child: FilledButton(
            // The theme's minimum is full width, which a Row cannot give.
            style: FilledButton.styleFrom(minimumSize: const Size(64, 40)),
            onPressed: numeric && !valid
                ? null
                : () {
                    if (!valid) return;
                    final text = numeric
                        ? int.parse(_value.text).toString()
                        : _value.text;
                    widget.onAnswer(text);
                  },
            child: Text(context.l10n.questionSend, style: ZadType.labelSmall),
          ),
        ),
      ],
    );
  }
}

/// Sends the customer's [text] for [question]. A decision the server did not
/// take is said, and its card stays to be answered again.
Future<void> answerInsight(
  BuildContext context,
  InsightsController insights,
  ZadInsight question,
  String text,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final failed = context.l10n.learningFailed;
  try {
    final clash = await insights.answer(question, text);
    if (clash.isEmpty || !context.mounted) return;
    final l10n = context.l10n;
    final bookAnyway = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(clash.join('\n')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.questionNo),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.questionBookAnyway),
          ),
        ],
      ),
    );
    if (bookAnyway == null) return; // dismissed outside: the card stays
    await insights.answer(
      question,
      bookAnyway ? text : 'لأ', // l10n: data
      confirmConflict: bookAnyway,
    );
  } on Object {
    messenger.showSnackBar(SnackBar(content: Text(failed)));
  }
}
