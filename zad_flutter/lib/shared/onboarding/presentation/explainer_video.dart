/// The one-minute explainer (plan 5.7), bundled so it plays offline. Opens only
/// when asked.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:zad/core/l10n/l10n.dart';

/// The bundled file: an Egyptian father's voice, for Egypt and the rest.
const kExplainerAsset = 'assets/video/zado_explainer_ar.mp4';

/// The Saudi (Jeddah) voice, for the Gulf (the screens' Saudi Arabic).
const kExplainerAssetSa = 'assets/video/zado_explainer_ar_sa.mp4';

/// The file for [locale].
String explainerAssetFor(Locale locale) =>
    locale.countryCode == 'SA' ? kExplainerAssetSa : kExplainerAsset;

/// The video only speaks Arabic; other languages get the app tour instead.
bool explainerSpeaks(Locale locale) => locale.languageCode == 'ar';

/// Plays it full screen.
Future<void> showExplainerVideo(BuildContext context) {
  final asset = explainerAssetFor(Localizations.localeOf(context));
  return Navigator.of(context, rootNavigator: true).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => ExplainerVideoScreen(asset: asset),
    ),
  );
}

/// The player: tap to pause, drag the bar to seek.
class ExplainerVideoScreen extends StatefulWidget {
  /// Creates it.
  const new({this.asset = kExplainerAsset, super.key});

  /// The file to play.
  final String asset;

  @override
  State<ExplainerVideoScreen> createState() => _ExplainerVideoScreenState();
}

class _ExplainerVideoScreenState extends State<ExplainerVideoScreen> {
  late final _video = VideoPlayerController.asset(widget.asset);
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      await _video.initialize();
      if (mounted) await _video.play();
    } on Object catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    unawaited(_video.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(l.tourVideo),
      ),
      body: Center(
        child: _failed
            ? Text(
                l.tourVideoFailed,
                style: const TextStyle(color: Colors.white),
              )
            : ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: _video,
                builder: (context, v, _) => !v.isInitialized
                    ? const CircularProgressIndicator()
                    : AspectRatio(
                        aspectRatio: v.aspectRatio,
                        child: Stack(
                          alignment: Alignment.center,
                          children: <Widget>[
                            VideoPlayer(_video),
                            Positioned.fill(
                              child: IconButton(
                                tooltip: l.tourVideo,
                                onPressed: () => unawaited(
                                  v.isPlaying ? _video.pause() : _video.play(),
                                ),
                                iconSize: 64,
                                color: Colors.white,
                                icon: v.isPlaying
                                    ? const SizedBox.shrink()
                                    : const Icon(Icons.play_circle_fill),
                              ),
                            ),
                            Align(
                              alignment: Alignment.bottomCenter,
                              child: VideoProgressIndicator(
                                _video,
                                allowScrubbing: true,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
      ),
    );
  }
}
