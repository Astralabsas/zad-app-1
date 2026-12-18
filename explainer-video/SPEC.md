# Zado Arabic Cartoon Explainer Video — Director's Spec (Section 5.7)

```text
GOAL:    Viewer recognizes Zado as the warm, everyday Arabic family companion that unifies home pantry/pharmacy, budget/commitments, family tasks, and voice logging inside Zad — feeling calm relief rather than spreadsheet fatigue.
OUTPUT:  HyperFrames, 1920 x 1080, 30 fps (16:9 landscape, Arabic RTL)
TIME:    72 s x 30 fps = 2,160 frames (<= 75 s target, < 90 s hard limit)
LOOK:    Ground: Zad warm stone-paper gradient (#F7F6F2 -> #EDEFE9) for rooms 1–4, deep Forest Emerald sanctuary (#1B4332 -> #0A382C) for Scene 5 CTA.
         Ink: #09090B / #1F1F14 primary ink, #374151 secondary slate, #5F6258 muted labels.
         Accents (ZadColors): Forest Emerald (#1B4332), Deep Emerald (#0A382C), Green 600 (#0F9B76), Mint Glow (#6EE7B7), Mustard Ochre (#C68216), Terracotta Rust (#D95726).
         Display face: Cairo ExtraBold/Black (800–900), 64 px – 84 px, line-height 1.25.
         Body / UI face: Cairo Bold/SemiBold (600–700), 30 px – 40 px, line-height 1.35.
         Captions face: Cairo ExtraBold (800), 46 px inside dark emerald translucent pill (#0A382C @ 90%), bottom-centered inside 80% title-safe box (x: 192..1728, y: 108..972).
         Medium: Crisp 2D vector cartoon illustration + elevated Zad UI cards (1 px #E0E3DA hairlines, 32 px card radius, soft contact shadows 0 18px 44px rgba(15,23,42,0.08)).
OBJECTS: Zado Mascot: Canonical Zad emerald orb-creature (#8BF0C4 -> #37C98E -> #1C9A6E -> #0B6B4E) with twin-leaf top sprout (#45BF68 / #2E8B4A), rounded arms, grounded feet, rosy cheeks (#FF9DB2), and expressive multi-state eyes/mouths (happy, curious, alert, speaking).
         Room 1 (النهارده): Floating chaotic paper bills/cartons morphing into Zad's emerald Today Briefing card + 4-room compass.
         Room 2 (البيت): Illustrated wooden/mint pantry shelf (milk carton, olive oil, rice jar, honey jar) + family pharmacy medicine bottle & 08:00 PM dose clock.
         Room 3 (الفلوس): Paper supermarket receipt sliding under an emerald scan beam (#6EE7B7) into Zad's Wallet Hero Card (#0A382C -> #064E3B -> #0B6B4E) with Safe-to-Spend meter (#6EE7B7 / #F59E0B / #FF8066).
         Room 4 (العيلة): Cozy family sync board with 3 distinct avatar badges (الأم، الأب، الأولاد), task cards, and kids' Tasbiha/habit star streak (+5 نجوم).
         Room 5 (زاد الصوت): Concentric voice waveform bars + Arabic voice bubble + official Zad emblem (assets/logo.svg) crest.
MOTION:  Enter: power3.out / back.out(1.4), 12–18 frames (0.40s–0.60s).
         Squash & Stretch (Zado): damping 0.50 spring feel via back.out(1.7) on scaleX/scaleY/y (inverse volume conservation: 0.92x / 1.08y on jump, 1.10x / 0.90y on land).
         Exit: power2.in, 8–12 frames (0.27s–0.40s).
         Finite loops only: deterministic timed cycles (blink every 3.5s, breath cycle 2.4s, zero repeat: -1).
         Safe Areas: All visual heroes inside 90% action-safe box (x: 96..1824, y: 54..1026). All captions & key headlines inside 80% title-safe box (x: 192..1728, y: 108..972).
BANNED:  Black/dark void with floating neon particles; purple/blue mesh gradients; unseeded Math.random(); Date.now(); repeat: -1; network fetches during render; tweening display/visibility/autoAlpha on .clip elements; CSS transforms on GSAP-animated elements; corner-docked logos; generic three-cards-in-a-row bullet slides.
QA:      Frames 45 (1.5s chaos), 180 (6.0s Today Briefing), 450 (15.0s Pantry alert), 675 (22.5s Pharmacy dose), 960 (32.0s Receipt scan), 1140 (38.0s Wallet Safe-to-Spend), 1440 (48.0s Family tasks), 1620 (54.0s Kids stars), 1830 (61.0s Voice waveform), 2040 (68.0s Final CTA crest).
```

## Frame-Accurate Scene & Beat Breakdown (30 fps)

| Scene ID | Room / Beat | Time Range | Frame Range | Duration | Hero Action & Zado Acting |
| --- | --- | --- | --- | --- | --- |
| `intro-home` | النهارده (Intro / Home Today) | `0.0s – 12.0s` | `0 – 359` | `12s` | Chaotic flying bills/milk/notes (0–3.6s) while Zado looks `alert`; Zado leaps with squash & stretch (3.8–4.6s) and transforms clutter into the emerald Today Briefing card + 4-room compass (`البيت` · `الفلوس` · `العيلة` · `زاد`). |
| `room-pantry` | البيت (Pantry & Pharmacy) | `12.0s – 27.0s` | `360 – 809` | `15s` | Local `0–6.5s`: Zado inspects pantry shelf; milk carton flashes Terracotta Rust (`#D95726`) "فاضل يومين" -> tapped into Shopping List (`✓ ألبان`). Local `6.8–14.8s`: Shelf slides to Family Pharmacy (`صيدلية البيت`); dose clock ticks to `08:00 م`, mustard reminder flips to emerald `اتاخدت ✓`, Zado winks happily. |
| `room-budget` | الفلوس (Budget & Commitments) | `27.0s – 42.0s` | `810 – 1259` | `15s` | Local `0–6.5s`: Paper grocery receipt slides into scan frame; Mint Glow (`#6EE7B7`) scan beam extracts items (`خضار • ألبان • منظفات`). Local `6.8–14.8s`: Zad Wallet Hero Card (`#0A382C -> #0B6B4E`) animates Safe-to-Spend bar (`#6EE7B7` vs `#F59E0B` spent vs `#FF8066` committed) and settles electricity commitment pill (`#C68216`). |
| `room-family` | العيلة (Family & Tasks) | `42.0s – 57.0s` | `1260 – 1709` | `15s` | Local `0–7.0s`: Cozy family board populates 3 lanes (`الأم` · `الأب` · `الأولاد`) with curved emerald sync lines. Local `7.4–14.8s`: Kids habit & Tasbiha streak (`+5 نجوم`) bursts with deterministic gold stars as Zado jumps and waves both arms. |
| `room-voice-cta` | زاد (Voice & Companion CTA) | `57.0s – 72.0s` | `1710 – 2159` | `15s` | Local `0–7.0s`: Emerald sanctuary (`#1B4332 -> #0A382C`); Zado listens & speaks with deterministic 11-bar waveform + Arabic speech bubble -> spawns two instant action chips (`✓ اتسجل مصروف ٦٥ ج.م` & `✓ اتضاف زيت للقائمة`). Local `7.2–14.8s`: Official Zad logo crest (`assets/logo.svg`) + final headline `زاد — تدبير ذكي لبيت هادي`. |
| `captions` | Arabic Captions Track | `0.0s – 72.0s` | `0 – 2159` | `72s` | 15 single-line / two-line Arabic RTL caption groups synced cleanly to every beat inside the 80% title-safe bottom band (`y: 850..962`). |
