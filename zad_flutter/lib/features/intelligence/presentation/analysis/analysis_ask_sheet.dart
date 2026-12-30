/// «اسأل زاد»: the same conversation as the chat tab, over the page.
library;

import 'package:flutter/material.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/shared/navigation/zad_slots.dart';

/// Opens the chat card in a sheet; its fold button closes it.
Future<void> showAnalysisAskSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheet) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          ZadSpacing.md,
          ZadSpacing.md,
          ZadSpacing.md,
          ZadSpacing.md + MediaQuery.viewInsetsOf(sheet).bottom,
        ),
        child: ZadSlots.chatSectionCard(
          expanded: true,
          onToggle: () => Navigator.of(sheet).pop(),
        ),
      ),
    );
