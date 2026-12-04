/// A phone call from «السكر والأنسولين»: the doctor, emergency, or the
/// person the caregiver is checking on.
library;

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// A call button; nothing when there is no number.
class CallButton extends StatelessWidget {
  /// Creates it.
  const new({required this.label, required this.phone, super.key});

  /// Its words.
  final String label;

  /// The number the patient entered.
  final String? phone;

  Future<void> _call(String number) async {
    try {
      await launchUrl(Uri(scheme: 'tel', path: number));
    } on Object catch (e) {
      debugPrint('call failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final number = phone?.trim() ?? '';
    if (number.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
        onPressed: () => _call(number),
        icon: const Icon(Icons.call),
        label: Text(label),
      ),
    );
  }
}
