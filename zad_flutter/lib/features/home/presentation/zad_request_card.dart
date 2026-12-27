/// Family request card widget for Zad home screen.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/zad_look.dart';

/// A card widget displaying a family request and action buttons.
class ZadRequestCard extends StatelessWidget {
  /// Creates a [ZadRequestCard].
  const new({
    required this.tokens,
    required this.from,
    required this.message,
    required this.status,
    this.acceptLabel,
    this.onAccept,
    this.declineLabel,
    this.onDecline,
    this.acceptKey = const ValueKey('request-accept'),
    this.declineKey = const ValueKey('request-decline'),
    super.key,
  });

  /// Design tokens for styling the card.
  final ZadLookTokens tokens;

  /// The sender of the request.
  final String from;

  /// The message content of the request.
  final String message;

  /// Localised status description.
  final String status;

  /// Optional label for the accept button.
  final String? acceptLabel;

  /// Callback when the accept button is pressed.
  final VoidCallback? onAccept;

  /// Optional label for the decline button.
  final String? declineLabel;

  /// Callback when the decline button is pressed.
  final VoidCallback? onDecline;

  /// Keys of the two buttons (tests and journeys find them by key).
  final Key acceptKey;

  /// See [acceptKey].
  final Key declineKey;

  @override
  Widget build(BuildContext context) {
    final firstChar = from.isEmpty ? '' : from.characters.first;

    return Container(
      key: const ValueKey('request-card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: tokens.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tokens.soft,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Text(
                  firstChar,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: tokens.ink,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      from,
                      style: TextStyle(fontSize: 13, color: tokens.dim),
                    ),
                    Text(
                      message,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: tokens.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(status, style: TextStyle(fontSize: 12, color: tokens.dim)),
          if (onAccept != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: FilledButton(
                      key: acceptKey,
                      onPressed: onAccept,
                      style: FilledButton.styleFrom(
                        backgroundColor: tokens.accent,
                        foregroundColor: tokens.onAccent,
                        minimumSize: const Size.fromHeight(44),
                      ),
                      child: Text(acceptLabel ?? ''),
                    ),
                  ),
                ),
                if (onDecline != null) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        key: declineKey,
                        onPressed: onDecline,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: tokens.ink,
                          side: BorderSide(color: tokens.line),
                          minimumSize: const Size.fromHeight(44),
                        ),
                        child: Text(declineLabel ?? ''),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}
