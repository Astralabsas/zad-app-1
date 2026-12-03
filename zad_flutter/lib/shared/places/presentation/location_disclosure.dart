/// Play's prominent disclosure: what is read, why, whether it works with the
/// app closed and who receives it, with an explicit yes or no, shown before
/// the system's location prompt. A no means no prompt.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/nearby/data/location_source.dart';

/// Shows the disclosure for [use]. True only when the customer agreed; false
/// on a no, on dismissal, and when [context] is gone.
Future<bool> discloseLocation(BuildContext context, LocationUse use) async {
  if (!context.mounted) return false;
  final l = context.l10n;
  final (title, body) = switch (use) {
    LocationUse.foreground => (l.locationDiscloseTitle, l.locationDiscloseBody),
    LocationUse.background => (
      l.locationDiscloseBackgroundTitle,
      l.locationDiscloseBackgroundBody,
    ),
  };
  final agreed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.location_on_outlined),
      title: Text(title),
      content: Text(body),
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
