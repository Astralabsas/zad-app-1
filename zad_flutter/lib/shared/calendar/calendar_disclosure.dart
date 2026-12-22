/// Prominent disclosure before the calendar permission, with an explicit yes
/// or no. A no asks nothing.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';

/// True only when the customer agreed.
Future<bool> discloseCalendar(BuildContext context) async {
  if (!context.mounted) return false;
  final l = context.l10n;
  Widget line(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: ZadSpacing.sm),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(icon, size: 18, color: ZadColors.green700),
        const SizedBox(width: ZadSpacing.sm),
        Expanded(child: Text(text, style: ZadType.bodySmall)),
      ],
    ),
  );
  final agreed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.event_outlined, size: 40),
      title: Text(l.calendarDiscloseTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          line(Icons.visibility_outlined, l.calendarDiscloseReads),
          line(Icons.cloud_upload_outlined, l.calendarDiscloseSends),
          line(Icons.lock_outline, l.calendarDiscloseNotShared),
          line(Icons.toggle_off_outlined, l.calendarDiscloseOff),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(false),
          child: Text(l.locationDiscloseDecline),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialog).pop(true),
          child: Text(l.locationDiscloseAccept),
        ),
      ],
    ),
  );
  return agreed ?? false;
}
