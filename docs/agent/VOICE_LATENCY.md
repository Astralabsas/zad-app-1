# Voice latency: how to read the timings (item 27)

The cause of the slow voice assistant was not found in code, so the voice path now measures itself. Nothing
changed in behaviour. A voice turn is three server calls, in this order:

1. `voice_agent` (zad-core-intelligence): audio to text (Groq Whisper).
2. `agent_turn` (zad-brain): the assistant's reply.
3. `voice_synthesize` (zad-core-intelligence): reply to speech (Gemini TTS, Azure as fallback), once per sentence chunk.

## Where the numbers are

Search the function logs (Supabase dashboard > Edge Functions > zad-core-intelligence > Logs) for `[VoiceTiming]`.
Each line is one JSON object: numbers and short tags only (helper `supabase/functions/_shared/stageTiming.ts`; free text,
transcripts and ids are dropped by it, and it has tests).

| `action` / `phase` | Fields (ms) | Meaning |
|---|---|---|
| `voice_agent` / `inner` | `account_ms`, `transcribe_ms`, `total_ms`, `ok`, `stt_status`, `audio_kb` | country lookup, then Whisper. `stt_status` 0 = no key or the 25 s abort fired. |
| `voice_synthesize` / `inner` | `auth_ms`, `account_ms`, `tts_first_byte_ms`, `total_ms`, `ok`, `provider` | `tts_first_byte_ms` is the time until the provider answered with headers; the audio body streams after it, so the client sees more. `provider` is gemini or azure. |
| `voice_agent` or `voice_synthesize` / `outer` | `gate_ms`, `handle_ms`, `total_ms`, `status` | `gate_ms` is the quota gate (RPC before the work); `handle_ms` is the whole handler. |

The assistant's own turn is already timed: `zad_brain_runs.prompt_sizes.timings` (`snapshot_ms`, `run_started_ms`,
`model_<n>_ms`, `tools_<n>_ms`, `total_ms`; helper `zad-brain/turnTimer.ts`). Read it with a SELECT only.
`agent_logs` also keeps `duration_ms` for the `transcribeAudio` call.

## Reading them

- Big `transcribe_ms` (above about 2000): Whisper or the audio size (`audio_kb`). A value near 25000 with `stt_status` 0 means a hung key.
- Big `gate_ms` (above about 300): the quota RPC, not the voice providers.
- Big `account_ms`: the Postgres lookups before the provider call.
- Big `tts_first_byte_ms` (above about 2500): Gemini TTS is slow or its keys are rate-limited and the pool is rotating (`provider` = azure means the Gemini pool was exhausted).
- Sum the three calls for one turn: transcribe, then brain `total_ms`, then first TTS chunk. The largest piece is where to look. The phone adds recording, upload and playback time, which these logs do not see.

The thresholds are first guesses, not measurements. Collect a day of lines before setting any.
