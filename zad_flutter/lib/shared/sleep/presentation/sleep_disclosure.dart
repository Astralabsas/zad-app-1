/// What is read from the screen, what leaves the phone, and a yes or no,
/// before sleep learning is turned on. Shared by the settings switch and
/// home's activation card.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/l10n/l10n.dart';

/// Shows the disclosure. True only when the customer agreed; false on a no, on
/// dismissal, and when [context] is gone.
Future<bool> discloseSleepLearning(BuildContext context) async {
  if (!context.mounted) return false;
  final agreed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.bedtime_outlined),
      title: Text(dialog.l10n.sleepDiscloseTitle),
      content: Text(dialog.l10n.sleepDiscloseBody),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(false),
          child: Text(dialog.l10n.locationDiscloseDecline),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialog).pop(true),
          child: Text(dialog.l10n.locationDiscloseAccept),
        ),
      ],
    ),
  );
  return agreed ?? false;
}
