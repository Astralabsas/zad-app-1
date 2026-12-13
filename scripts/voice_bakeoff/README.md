# Voice bake-off (plan 1.17, slice A)

Renders the same 6 sentences (`sentences.json`: 3 Egyptian, 3 Saudi) with each candidate free Arabic TTS on GitHub Actions
CPU runners. Nothing is downloaded locally.

Run: `gh workflow run voice-bakeoff.yml --ref <branch>` then open the run, download the `voice-bakeoff-*` artifacts
(one per model, merged into `voice-bakeoff-summary` with `summary.md`).

Each model folder has `<sentence id>.wav` (16-bit mono PCM) and `timing.json` (seconds, audio seconds, RTF per sentence,
load time, or the error). A model that fails records its error and does not fail the others.

Listen: unzip, open the wavs side by side per sentence id. `edge-baseline` (Microsoft neural, free) is a reference point;
`gemini-current` is today's production voice and only runs if the `ZAD_PROMO_GEMINI_KEY` secret exists.
XTTS models need a reference speaker; the runner clones a short edge-tts clip (so XTTS timbre follows that clip).
Model wrappers are best-effort (written without local testing): first-run failures show up in `timing.json` and are fixed by editing `run_model.py`.
