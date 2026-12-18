/// Value-first invite card (Section 5.5): lets an invited driver or household
/// helper inspect the household's pending trip and approve or decline it in
/// under a minute before completing full signup.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart' hide TextDirection;
import 'package:zad/core/data/edge_client.dart';
import 'package:zad/core/data/providers.dart';
import 'package:zad/core/design/components/zad_art_loading.dart';
import 'package:zad/core/design/components/zad_auth_surfaces.dart';
import 'package:zad/core/design/tokens/zad_colors.dart';
import 'package:zad/core/design/tokens/zad_spacing.dart';
import 'package:zad/core/design/tokens/zad_typography.dart';
import 'package:zad/core/env/zad_env.dart';
import 'package:zad/core/l10n/l10n.dart';
import 'package:zad/shared/worlds/art/zad_art.dart';
import 'package:zad/shared/worlds/art/zad_art_kinds.dart';
import 'package:zad/shared/worlds/world_card.dart';

/// Deep link that opens the value-first staff invite card for [code].
String staffInviteLink(String code) {
  final encoded = Uri.encodeQueryComponent(code.trim());
  return 'zad://open?to=staff_invite&code=$encoded';
}

/// Device-box key storing a saved staff invite code across onboarding.
const String kPendingStaffInviteKey = 'pending_staff_invite_code';

/// One pending trip shown on the value-first invite card.
@immutable
class InviteCardTrip {
  /// Creates a trip preview.
  const new({
    required this.id,
    required this.title,
    required this.status,
    required this.responseStatus,
    this.place,
    this.at,
  });

  /// Parses a trip object from `zad-invite-card`.
  factory fromJson(Map<String, dynamic> json) {
    final rawAt = json['at'];
    return InviteCardTrip(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      place: json['place'] as String?,
      at: rawAt is String && rawAt.isNotEmpty
          ? DateTime.tryParse(rawAt)
          : null,
      status: json['status'] as String? ?? 'pending',
      responseStatus: json['response_status'] as String? ?? 'pending',
    );
  }

  /// Trip identifier.
  final String id;

  /// Short trip title.
  final String title;

  /// Optional destination or pickup place.
  final String? place;

  /// Optional scheduled time.
  final DateTime? at;

  /// Trip status (`pending`, `done`, `cancelled`).
  final String status;

  /// Invitee response status (`pending`, `approved`, `declined`).
  final String responseStatus;

  /// Returns a copy with updated status fields.
  InviteCardTrip copyWith({String? status, String? responseStatus}) =>
      InviteCardTrip(
        id: id,
        title: title,
        place: place,
        at: at,
        status: status ?? this.status,
        responseStatus: responseStatus ?? this.responseStatus,
      );
}

/// Safe preview payload returned by `zad-invite-card`.
@immutable
class InviteCardPreview {
  /// Creates a preview.
  const new({
    required this.staffRole,
    required this.trips,
    this.inviterAlias,
    this.staffLabel,
    this.expiresAt,
  });

  /// Parses a preview JSON response.
  factory fromJson(Map<String, dynamic> json) {
    final rawTrips = json['trips'];
    final parsedTrips = <InviteCardTrip>[
      if (rawTrips is List<dynamic>)
        for (final item in rawTrips)
          if (item is Map<String, dynamic>) InviteCardTrip.fromJson(item),
    ];
    if (parsedTrips.isEmpty && json['trip'] is Map<String, dynamic>) {
      parsedTrips.add(
        InviteCardTrip.fromJson(json['trip'] as Map<String, dynamic>),
      );
    }
    final rawExpiry = json['expires_at'];
    return InviteCardPreview(
      inviterAlias: json['inviter_alias'] as String?,
      staffRole: json['staff_role'] as String? ?? 'driver',
      staffLabel: json['staff_label'] as String?,
      expiresAt: rawExpiry is String && rawExpiry.isNotEmpty
          ? DateTime.tryParse(rawExpiry)
          : null,
      trips: parsedTrips,
    );
  }

  /// Display alias of the household admin who sent the invite.
  final String? inviterAlias;

  /// Staff role (`driver`, `maid`, `other`).
  final String staffRole;

  /// Optional nickname given to the staff member.
  final String? staffLabel;

  /// Optional code expiry timestamp.
  final DateTime? expiresAt;

  /// Pending trips included in the preview.
  final List<InviteCardTrip> trips;
}

/// Result of approving or declining a trip from the invite card.
@immutable
class InviteCardTripResponse {
  /// Creates a response.
  const new({
    required this.tripId,
    required this.action,
    required this.status,
    required this.responseStatus,
  });

  /// Parses the JSON body from `zad-invite-card`.
  factory fromJson(Map<String, dynamic> json) =>
      InviteCardTripResponse(
        tripId: json['trip_id'] as String? ?? '',
        action: json['action'] as String? ?? '',
        status: json['status'] as String? ?? 'pending',
        responseStatus: json['response_status'] as String? ?? 'pending',
      );

  /// Updated trip id.
  final String tripId;

  /// Action (`approve` or `decline`).
  final String action;

  /// Updated trip status.
  final String status;

  /// Updated response status (`approved` or `declined`).
  final String responseStatus;
}

/// Failure returned by [InviteCardRemote].
class InviteCardException implements Exception {
  /// Creates an exception with a server/network reason code.
  const new(this.reason);

  /// Reason code (e.g. `bad_code`, `rate_limited`, `feature_disabled`,
  /// `offline`).
  final String reason;

  @override
  String toString() => 'InviteCardException($reason)';
}

/// Remote API for `zad-invite-card`.
abstract interface class InviteCardRemote {
  /// Loads the safe invite card preview for [code].
  Future<InviteCardPreview> preview(String code);

  /// Approves or declines [tripId] using [code].
  Future<InviteCardTripResponse> respond({
    required String code,
    required String tripId,
    required String action,
  });
}

/// HTTP client calling `zad-invite-card` before user authentication.
class HttpInviteCardRemote implements InviteCardRemote {
  /// Creates the remote client.
  new({http.Client? client, String? supabaseUrl, String? anonKey})
    : _client = client ?? http.Client(),
      _supabaseUrl = (supabaseUrl ?? ZadEnv.supabaseUrl).trim(),
      _anonKey = (anonKey ?? ZadEnv.supabaseAnonKey).trim();

  final http.Client _client;
  final String _supabaseUrl;
  final String _anonKey;

  Uri get _endpoint {
    final base = _supabaseUrl.replaceAll(RegExp(r'/+$'), '');
    return Uri.parse('$base/functions/v1/zad-invite-card');
  }

  Map<String, String> get _headers => <String, String>{
    'Content-Type': 'application/json',
    traceHeader: newTraceId(),
    if (_anonKey.isNotEmpty) 'apikey': _anonKey,
    if (_anonKey.isNotEmpty) 'Authorization': 'Bearer $_anonKey',
  };

  Future<Map<String, dynamic>> _post(Map<String, dynamic> payload) async {
    if (_supabaseUrl.isEmpty) {
      throw const InviteCardException('offline');
    }
    final http.Response response;
    try {
      response = await _client.post(
        _endpoint,
        headers: _headers,
        body: jsonEncode(payload),
      );
    } on Object {
      throw const InviteCardException('offline');
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on Object {
      throw const InviteCardException('server');
    }
    final map = decoded is Map<String, dynamic>
        ? decoded
        : const <String, dynamic>{};

    if (response.statusCode == 429) {
      throw const InviteCardException('rate_limited');
    }
    if (response.statusCode >= 400 || map['ok'] != true) {
      throw InviteCardException((map['error'] as String?) ?? 'server');
    }
    return map;
  }

  @override
  Future<InviteCardPreview> preview(String code) async {
    final map = await _post(<String, dynamic>{
      'action': 'preview',
      'code': code.trim().toUpperCase(),
    });
    return InviteCardPreview.fromJson(map);
  }

  @override
  Future<InviteCardTripResponse> respond({
    required String code,
    required String tripId,
    required String action,
  }) async {
    final map = await _post(<String, dynamic>{
      'action': action,
      'code': code.trim().toUpperCase(),
      'trip_id': tripId,
    });
    return InviteCardTripResponse.fromJson(map);
  }
}

/// Provider for [InviteCardRemote].
final inviteCardRemoteProvider = Provider<InviteCardRemote>(
  (ref) => HttpInviteCardRemote(),
);

/// Saves [code] to the device store when available so onboarding can keep it.
Future<void> savePendingStaffInviteCode(WidgetRef ref, String code) async {
  final normalized = code.trim().toUpperCase();
  if (normalized.isEmpty) return;
  try {
    await ref
        .read(localStoreProvider)
        .device
        .put(kPendingStaffInviteKey, normalized);
  } on Object {
    // No Hive store (e.g. isolated widget tests): ignore safely.
  }
}

/// Value-first invite screen shown before signup when a `staff_invite` deep
/// link arrives.
class InviteValueCardScreen extends ConsumerStatefulWidget {
  /// Creates the screen for [code].
  const new({
    required this.code,
    this.onContinueToSignup,
    this.onDismiss,
    this.onSaveCode,
    super.key,
  });

  /// Staff invite code from the deep link.
  final String code;

  /// Called when the invitee chooses to continue into account signup.
  final VoidCallback? onContinueToSignup;

  /// Called when the invitee dismisses the card for later.
  final VoidCallback? onDismiss;

  /// Optional override for saving the invite code (defaults to device box +
  /// clipboard).
  final Future<void> Function(String code)? onSaveCode;

  @override
  ConsumerState<InviteValueCardScreen> createState() =>
      _InviteValueCardScreenState();
}

class _InviteValueCardScreenState extends ConsumerState<InviteValueCardScreen> {
  InviteCardPreview? _preview;
  bool _loading = true;
  String? _errorReason;
  String? _busyTripId;
  bool _codeSaved = false;

  String get _normalizedCode => widget.code.trim().toUpperCase();

  @override
  void initState() {
    super.initState();
    unawaited(_loadPreview());
  }

  @override
  void didUpdateWidget(covariant InviteValueCardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.code != widget.code) {
      unawaited(_loadPreview());
    }
  }

  Future<void> _loadPreview() async {
    setState(() {
      _loading = true;
      _errorReason = null;
    });
    try {
      final preview = await ref
          .read(inviteCardRemoteProvider)
          .preview(_normalizedCode);
      if (!mounted) return;
      setState(() {
        _preview = preview;
        _loading = false;
      });
    } on InviteCardException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorReason = e.reason;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _errorReason = 'server';
        _loading = false;
      });
    }
  }

  Future<void> _respond(InviteCardTrip trip, String action) async {
    if (_busyTripId != null) return;
    setState(() => _busyTripId = trip.id);
    try {
      final res = await ref
          .read(inviteCardRemoteProvider)
          .respond(code: _normalizedCode, tripId: trip.id, action: action);
      if (!mounted) return;
      setState(() {
        _busyTripId = null;
        final current = _preview;
        if (current != null) {
          _preview = InviteCardPreview(
            inviterAlias: current.inviterAlias,
            staffRole: current.staffRole,
            staffLabel: current.staffLabel,
            expiresAt: current.expiresAt,
            trips: <InviteCardTrip>[
              for (final t in current.trips)
                if (t.id == trip.id)
                  t.copyWith(
                    status: res.status,
                    responseStatus: res.responseStatus,
                  )
                else
                  t,
            ],
          );
        }
      });
    } on InviteCardException catch (e) {
      if (!mounted) return;
      setState(() => _busyTripId = null);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(_errorMessage(context, e.reason))));
    } on Object {
      if (!mounted) return;
      setState(() => _busyTripId = null);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.staffFailed)));
    }
  }

  Future<void> _saveCode() async {
    final override = widget.onSaveCode;
    if (override != null) {
      await override(_normalizedCode);
    } else {
      await savePendingStaffInviteCode(ref, _normalizedCode);
      try {
        await Clipboard.setData(ClipboardData(text: _normalizedCode));
      } on Object {
        // Ignore clipboard errors in headless environments.
      }
    }
    if (!mounted) return;
    setState(() => _codeSaved = true);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.l10n.commonDone)));
  }

  String _roleLabel(ZadL10n l, String role) => switch (role) {
    'driver' => l.staffDriverLabel,
    'maid' => l.staffMaidLabel,
    _ => l.staffOtherLabel,
  };

  String _errorMessage(BuildContext context, String reason) {
    final l = context.l10n;
    return switch (reason) {
      'rate_limited' => l.authErrorRateLimited,
      'offline' => l.authErrorOffline,
      'server' => l.authErrorServer,
      _ => l.staffFailed,
    };
  }

  String _formatTripTime(BuildContext context, DateTime at) {
    final local = at.toLocal();
    try {
      return DateFormat.MMMd(context.dateLocale).add_Hm().format(local);
    } on Object {
      final hh = local.hour.toString().padLeft(2, '0');
      final mm = local.minute.toString().padLeft(2, '0');
      return '${local.month}/${local.day} $hh:$mm';
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      body: ZadAuthBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(ZadSpacing.gutter),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 460),
                child: ZadWorldCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          ZadArt.icon(ZadIconArt.car, size: 48),
                          const SizedBox(width: ZadSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  l.staffInviteTitle,
                                  style: ZadType.titleLarge,
                                ),
                                if (_preview?.inviterAlias != null &&
                                    _preview!.inviterAlias!.trim().isNotEmpty)
                                  Text(
                                    _preview!.inviterAlias!,
                                    style: ZadType.bodyMedium.copyWith(
                                      color: ZadColors.inkMuted,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          if (_preview != null)
                            Chip(
                              label: Text(_roleLabel(l, _preview!.staffRole)),
                              backgroundColor: ZadColors.mint50,
                              side: BorderSide.none,
                            ),
                        ],
                      ),
                      const SizedBox(height: ZadSpacing.md),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: ZadSpacing.md,
                          vertical: ZadSpacing.sm,
                        ),
                        decoration: BoxDecoration(
                          color: ZadColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(ZadRadii.chip),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: SelectableText(
                                _normalizedCode,
                                textDirection: TextDirection.ltr,
                                style: ZadType.titleMedium.copyWith(
                                  color: ZadColors.green800,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => unawaited(_saveCode()),
                              icon: Icon(
                                _codeSaved
                                    ? Icons.check_rounded
                                    : Icons.bookmark_add_outlined,
                                size: 18,
                              ),
                              label: Text(
                                _codeSaved ? l.commonDone : l.staffSave,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: ZadSpacing.lg),
                      if (_loading)
                        Center(
                          child: ZadArtLoading(
                            art: ZadArt.icon(ZadIconArt.car, size: 56),
                          ),
                        )
                      else if (_errorReason != null)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              _errorMessage(context, _errorReason!),
                              style: ZadType.bodyMedium.copyWith(
                                color: ZadColors.terracottaRust,
                              ),
                            ),
                            const SizedBox(height: ZadSpacing.sm),
                            Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: TextButton(
                                onPressed: () => unawaited(_loadPreview()),
                                child: Text(l.familyRetry),
                              ),
                            ),
                          ],
                        )
                      else if (_preview!.trips.isEmpty)
                        Text(
                          l.staffNoTrips,
                          style: ZadType.bodyMedium.copyWith(
                            color: ZadColors.inkMuted,
                          ),
                        )
                      else
                        for (final trip in _preview!.trips) ...<Widget>[
                          _TripPreviewTile(
                            trip: trip,
                            timeLabel: trip.at == null
                                ? null
                                : _formatTripTime(context, trip.at!),
                            busy: _busyTripId == trip.id,
                            onApprove: () =>
                                unawaited(_respond(trip, 'approve')),
                            onDecline: () =>
                                unawaited(_respond(trip, 'decline')),
                          ),
                          const SizedBox(height: ZadSpacing.md),
                        ],
                      const SizedBox(height: ZadSpacing.sm),
                      if (widget.onContinueToSignup != null)
                        ZadPrimaryButton(
                          text: l.authSignUpNow,
                          onPressed: widget.onContinueToSignup!,
                        ),
                      if (widget.onDismiss != null) ...<Widget>[
                        const SizedBox(height: ZadSpacing.xs),
                        TextButton(
                          onPressed: widget.onDismiss,
                          child: Text(l.commonLater),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TripPreviewTile extends StatelessWidget {
  const new({
    required this.trip,
    required this.timeLabel,
    required this.busy,
    required this.onApprove,
    required this.onDecline,
  });

  final InviteCardTrip trip;
  final String? timeLabel;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final approved = trip.responseStatus == 'approved';
    final declined =
        trip.responseStatus == 'declined' || trip.status == 'cancelled';
    final pending = !approved && !declined && trip.status == 'pending';

    return Container(
      padding: const EdgeInsets.all(ZadSpacing.md),
      decoration: BoxDecoration(
        color: ZadColors.surfaceLow,
        borderRadius: BorderRadius.circular(ZadRadii.card),
        border: Border.all(color: ZadColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(trip.title, style: ZadType.titleMedium),
          if (trip.place != null && trip.place!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: ZadSpacing.xs),
            Row(
              children: <Widget>[
                Icon(
                  Icons.place_outlined,
                  size: 16,
                  color: ZadColors.inkMuted,
                ),
                const SizedBox(width: ZadSpacing.xs),
                Expanded(
                  child: Text(
                    trip.place!,
                    style: ZadType.bodyMedium.copyWith(
                      color: ZadColors.inkMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (timeLabel != null) ...<Widget>[
            const SizedBox(height: ZadSpacing.xs),
            Row(
              children: <Widget>[
                Icon(
                  Icons.schedule_outlined,
                  size: 16,
                  color: ZadColors.inkMuted,
                ),
                const SizedBox(width: ZadSpacing.xs),
                Text(
                  timeLabel!,
                  style: ZadType.bodySmall.copyWith(color: ZadColors.inkMuted),
                ),
              ],
            ),
          ],
          const SizedBox(height: ZadSpacing.md),
          if (approved)
            Chip(
              avatar: const Icon(
                Icons.check_circle_outline,
                size: 18,
                color: ZadColors.green800,
              ),
              label: Text(l.commonDone),
              backgroundColor: ZadColors.mint50,
              side: BorderSide.none,
            )
          else if (declined)
            Chip(
              avatar: Icon(
                Icons.cancel_outlined,
                size: 18,
                color: ZadColors.terracottaRust,
              ),
              label: Text(l.staffTripStatusCancelled),
              backgroundColor: ZadColors.surfaceVariant,
              side: BorderSide.none,
            )
          else if (pending)
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.icon(
                    key: ValueKey<String>('invite-trip-approve-${trip.id}'),
                    onPressed: busy ? null : onApprove,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: Text(l.commonOk),
                  ),
                ),
                const SizedBox(width: ZadSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    key: ValueKey<String>('invite-trip-decline-${trip.id}'),
                    onPressed: busy ? null : onDecline,
                    icon: const Icon(Icons.close_rounded, size: 18),
                    label: Text(l.familyJoinReqReject),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
