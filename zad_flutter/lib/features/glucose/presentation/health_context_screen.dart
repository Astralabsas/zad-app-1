/// «حالتي الصحية» (E33 7.4): only what the member says about themself. It
/// reorders food ideas and never blocks one. Nothing is inferred.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/features/glucose/presentation/health_art.dart';
import 'package:zad/shared/glucose/data/health_context_repository.dart';
import 'package:zad/shared/glucose/domain/care_catalog.dart';

/// Opens the screen.
Future<void> showHealthContextScreen(BuildContext context) =>
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const HealthContextScreen()),
    );

/// The screen.
class HealthContextScreen extends ConsumerStatefulWidget {
  /// Creates it.
  const new({super.key});

  @override
  ConsumerState<HealthContextScreen> createState() => _HealthState();
}

class _HealthState extends ConsumerState<HealthContextScreen> {
  /// Condition to note; null until read.
  Map<String, String>? _mine;
  bool _failed = false;
  bool _busy = false;
  Map<String, DateTime?> _care = <String, DateTime?>{};

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final remote = ref.read(healthContextRemoteProvider);
      final mine = await remote.mine();
      // The list is a bonus: a failed read leaves it empty, never the screen.
      final care = await remote.careChecks().catchError(
        (Object _) => <String, DateTime?>{},
      );
      if (!mounted) return;
      setState(() {
        _mine = mine;
        _care = care;
        _failed = false;
      });
    } on Object catch (e) {
      debugPrint('health context load failed: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _set(String condition, {required bool on, String? note}) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.hcSaveFailed;
    setState(() => _busy = true);
    try {
      await ref
          .read(healthContextRemoteProvider)
          .set(condition, on: on, note: note);
    } on Object catch (e) {
      debugPrint('health context write failed: $e');
      messenger.showSnackBar(SnackBar(content: Text(failed)));
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _markDone(CareCheck c) async {
    final messenger = ScaffoldMessenger.of(context);
    final l = context.l10n;
    final now = ref.read(nowProvider)();
    setState(() => _busy = true);
    try {
      await ref
          .read(healthContextRemoteProvider)
          .markCareDone(c.condition, c.key, c.everyDays, now);
      messenger.showSnackBar(SnackBar(content: Text(l.careSaved)));
    } on Object catch (e) {
      debugPrint('care check write failed: $e');
      messenger.showSnackBar(SnackBar(content: Text(l.hcSaveFailed)));
    }
    await _load();
    if (mounted) setState(() => _busy = false);
  }

  String _careLabel(String key) {
    final l = context.l10n;
    return switch (key) {
      'hba1c' => l.careCheckHba1c,
      'eye' => l.careCheckEye,
      'kidney_urine' => l.careCheckKidneyUrine,
      'foot' => l.careCheckFoot,
      'lipids' => l.careCheckLipids,
      'home_bp' => l.careCheckHomeBp,
      'kidney' => l.careCheckKidney,
      'tsh' => l.careCheckTsh,
      _ => l.careCheckKidneyFunction,
    };
  }

  String _day(DateTime d) => d.toIso8601String().substring(0, 10);

  Widget _careList(BuildContext context, Set<String> declared) {
    final l = context.l10n;
    final now = ref.read(nowProvider)();
    final items = careFor(declared);
    if (items.isEmpty) return const SizedBox.shrink();
    final muted = ZadType.labelSmall.copyWith(color: ZadColors.inkMuted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: ZadSpacing.md),
        Text(l.careTitle, style: ZadType.titleMedium),
        Text(l.careAskDoctor, style: muted),
        for (final c in items)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_careLabel(c.key)),
            subtitle: Text(
              <String>[
                if (_care[c.key] == null)
                  l.careNever
                else
                  l.careLastDone(_day(_care[c.key]!)),
                if (c.nextDue(_care[c.key]) case final next?)
                  if (c.isDue(_care[c.key], now))
                    l.careOverdue
                  else
                    l.careNextDue(_day(next)),
              ].join(' · '),
            ),
            trailing: TextButton(
              onPressed: _busy ? null : () => _markDone(c),
              child: Text(l.careMarkDone),
            ),
          ),
        const SizedBox(height: ZadSpacing.md),
      ],
    );
  }

  final PageController _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _go(int page) {
    // No pages yet while the read is running or after it failed.
    if (!_pages.hasClients) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(
        page,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final mine = _mine;
    final muted = ZadType.labelSmall.copyWith(color: ZadColors.inkMuted);
    final conditions = <(String, String, String)>[
      ('diabetes', l.hcDiabetes, l.hcBadgeDiabetes),
      ('hypertension', l.hcHypertension, l.hcBadgeHypertension),
      ('allergy', l.hcAllergy, l.hcBadgeAllergy),
      ('pregnancy', l.hcPregnancy, l.hcBadgePregnancy),
      ('thyroid', l.hcThyroid, l.hcBadgeThyroid),
      ('cholesterol', l.hcCholesterol, l.hcBadgeCholesterol),
      ('asthma', l.hcAsthma, l.hcBadgeAsthma),
      ('heart', l.hcHeart, l.hcBadgeHeart),
      ('kidney', l.hcKidney, l.hcBadgeKidney),
    ];
    final allergens = <(String, String)>[
      ('milk', l.hcAllergenMilk),
      ('eggs', l.hcAllergenEggs),
      ('peanuts', l.hcAllergenPeanuts),
      ('nuts', l.hcAllergenNuts),
      ('wheat', l.hcAllergenWheat),
      ('fish', l.hcAllergenFish),
      ('shellfish', l.hcAllergenShellfish),
      ('sesame', l.hcAllergenSesame),
      ('soy', l.hcAllergenSoy),
    ];
    final picked = <String>{
      for (final a in (mine?['allergy'] ?? '').split(','))
        if (a.isNotEmpty) a,
    };
    return Scaffold(
      appBar: AppBar(title: Text(l.hcTitle)),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(ZadSpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(l.hcIntro),
                const SizedBox(height: ZadSpacing.xs),
                Text(l.glNotMedical, style: muted),
                if (_failed) Text(l.glLoadFailed),
                const SizedBox(height: ZadSpacing.sm),
                Wrap(
                  spacing: ZadSpacing.sm,
                  children: <Widget>[
                    for (final (i, (key, _, short)) in conditions.indexed)
                      ChoiceChip(
                        avatar: mine?.containsKey(key) ?? false
                            ? const Icon(Icons.check_circle, size: 18)
                            : null,
                        showCheckmark: false,
                        label: Text(short),
                        selected: _page == i,
                        onSelected: (_) => _go(i),
                      ),
                  ],
                ),
              ],
            ),
          ),
          if (mine == null && !_failed)
            const Center(child: CircularProgressIndicator()),
          if (mine != null)
            Expanded(
              child: PageView(
                controller: _pages,
                onPageChanged: (i) => setState(() => _page = i),
                children: <Widget>[
                  for (final (key, label, _) in conditions)
                    ListView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: ZadSpacing.gutter,
                      ),
                      children: <Widget>[
                        HealthArt(condition: key),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(label),
                          value: mine.containsKey(key),
                          onChanged: _busy ? null : (v) => _set(key, on: v),
                        ),
                        if (key == 'allergy' &&
                            mine.containsKey(key)) ...<Widget>[
                          Text(l.hcAllergens),
                          Wrap(
                            spacing: ZadSpacing.sm,
                            children: <Widget>[
                              for (final (code, name) in allergens)
                                FilterChip(
                                  label: Text(name),
                                  selected: picked.contains(code),
                                  onSelected: _busy
                                      ? null
                                      : (v) => _set(
                                          key,
                                          on: true,
                                          note: <String>{
                                            ...picked.where((a) => a != code),
                                            if (v) code,
                                          }.join(','),
                                        ),
                                ),
                            ],
                          ),
                          Text(l.hcAllergyWarning, style: muted),
                        ],
                        if (mine.containsKey(key))
                          _careList(context, <String>{key}),
                      ],
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
