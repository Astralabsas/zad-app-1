/// Play's prominent disclosure for notification access: what is read, that it
/// works with the app closed and who receives it, with an explicit yes or no,
/// shown before the system's notification-access page. A no opens nothing.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/l10n/l10n.dart';

/// Shows the disclosure. True only when the customer agreed; false on a no, on
/// dismissal, and when [context] is gone.
Future<bool> discloseBankReading(BuildContext context) async {
  if (!context.mounted) return false;
  final l = context.l10n;
  final agreed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.notifications_active_outlined),
      title: Text(l.bankDiscloseTitle),
      content: Text(l.bankDiscloseBody),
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
