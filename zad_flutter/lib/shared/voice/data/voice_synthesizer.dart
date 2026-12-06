/// `zad-core-intelligence`'s `voice_synthesize`: text in, speech out.
///
/// The server walks the Gemini TTS key pool in زاد's voice (Aoede, a girl's
/// voice, told the account country's dialect) and, only if every key fails,
/// Azure Speech with that country's female voice — Salma
/// (`ar-EG-SalmaNeural`) for Egypt.
/// Either way the body is the same raw PCM, and `X-Zad-Voice-Provider` says
/// which one spoke.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:zad/core/env/zad_env.dart';

/// One synthesized chunk.
typedef SpokenAudio = ({Uint8List pcm, String provider});

/// The voice that spoke the first chunk of a reply: the same provider and
/// model must speak every other chunk of it (the server refuses to switch
/// mid-reply when it is sent back as `voice_lock`).
typedef VoiceLock = ({String provider, String? model});

/// A chunk with the voice that spoke it and its sample rate.
typedef LockedAudio = ({SpokenAudio audio, VoiceLock lock, int rate});

/// A synthesizer that can keep one reply in one voice.
abstract interface class LockingVoiceSynthesizer implements VoiceSynthesizer {
  /// Like [synthesize], asking for [lock]'s voice when it is given, and
  /// reporting the voice and the PCM sample rate the answer came in.
  Future<LockedAudio> synthesizeLocked(
    String text, {
    String? feelingFrom,
    VoiceLock? lock,
  });
}

/// Text to speech.
abstract interface class VoiceSynthesizer {
  /// The speech for [text] in زاد's voice, or throws.
  ///
  /// [feelingFrom] is the first chunk of the reply [text] belongs to: the
  /// server reads one feeling from it for every chunk, so a reply has
  /// feeling and still one voice.
  Future<SpokenAudio> synthesize(String text, {String? feelingFrom});
}

/// زاد, in the account's dialect. The server picks the voice the customer
/// chose in «ملفي» (`zad_voice`: a girl's by default, or a boy's) whatever
/// persona name is sent; this one names زاد.
const String zadVoicePersona = 'zad';

/// The sample rate the server reports, 24 kHz when it says nothing usable.
int pcmRateFromHeader(String? header) {
  final rate = int.tryParse(header ?? '');
  return rate != null && rate >= 8000 && rate <= 48000 ? rate : 24000;
}

/// Over plain http: `functions.invoke` decodes the body as text for a
/// content type it does not know, and `audio/pcm` is one.
class SupabaseVoiceSynthesizer implements LockingVoiceSynthesizer {
  /// Creates a synthesizer over a Supabase client.
  new(this._client, {http.Client Function()? clientFactory})
    : _clientFactory = clientFactory;

  final SupabaseClient _client;
  final http.Client Function()? _clientFactory;

  // One client for every chunk. A client per request meant a new TCP and TLS
  // handshake before each sentence, the first one included.
  http.Client? _http;

  /// Closes the shared connection. The next request opens a new one.
  void close() {
    _http?.close();
    _http = null;
  }

  /// A Gemini TTS call plus, at worst, the Azure fallback.
  static const Duration timeout = Duration(seconds: 30);

  @override
  Future<SpokenAudio> synthesize(String text, {String? feelingFrom}) async =>
      (await synthesizeLocked(text, feelingFrom: feelingFrom)).audio;

  @override
  Future<LockedAudio> synthesizeLocked(
    String text, {
    String? feelingFrom,
    VoiceLock? lock,
  }) async {
    final client = _http ??= _clientFactory?.call() ?? http.Client();
    final response = await client
        .post(
          Uri.parse(
            '${ZadEnv.supabaseUrl}/functions/v1/zad-core-intelligence',
          ),
          headers: <String, String>{
            // voice_synthesize checks the caller's own token; the anon key
            // is refused with 401.
            'Authorization':
                'Bearer ${_client.auth.currentSession?.accessToken ?? ''}',
            'Content-Type': 'application/json',
            'apikey': ZadEnv.supabaseAnonKey,
          },
          body: jsonEncode(<String, dynamic>{
            'action': 'voice_synthesize',
            'user_id': _client.auth.currentUser?.id,
            'payload': <String, dynamic>{
              'text': text,
              'persona': zadVoicePersona,
              'feeling_from': ?feelingFrom,
              if (lock != null)
                'voice_lock': <String, dynamic>{
                  'provider': lock.provider,
                  'model': ?lock.model,
                },
            },
          }),
        )
        .timeout(timeout);
    if (response.statusCode != 200) {
      throw http.ClientException(
        'voice_synthesize answered ${response.statusCode}: '
        '${utf8.decode(response.bodyBytes, allowMalformed: true)}',
      );
    }
    if (response.bodyBytes.isEmpty) {
      throw StateError('voice_synthesize returned no audio');
    }
    final provider = response.headers['x-zad-voice-provider'] ?? 'gemini';
    return (
      audio: (pcm: response.bodyBytes, provider: provider),
      lock: (
        provider: provider,
        model: provider == 'azure'
            ? null
            : response.headers['x-zad-voice-model'],
      ),
      rate: pcmRateFromHeader(response.headers['x-zad-voice-rate']),
    );
  }
}
