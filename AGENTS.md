# Zad App Developer Guidelines

> **Read [`CLAUDE.md`](./CLAUDE.md) and [`AGENTS_CONTEXT.md`](./AGENTS_CONTEXT.md) first.** The app is Flutter (`zad_flutter/`).
> The Android and Kotlin parts below, including rule 6, describe the old app and are kept for history.

Zad (زاد) is an intelligent family pantry, pharmacy, budget, and task management system composed of an Android Jetpack Compose client, Supabase Deno Edge Functions, and a Telegram Bot interface.

---

## 🏗️ Architecture Overview

1. **Android Client (`app/src/main/java/com/example/`)**:
   - **Framework**: Jetpack Compose, Material 3, Kotlin Coroutines, StateFlow, Navigation Compose.
   - **Design System (`ui/components/`)**:
     - `ZadShell.kt`: `ZadTopHeader`, `ZadBottomBar`, `ZadSegmentedTabs`, `ZadListCard`.
     - `ZadSprings.kt`: Unified spring physics animations and `pressableScale()`.
     - `QrCodeUtils.kt`: QR code generation & bitmap decoding (`ZXing`).
     - **UI/UX Guidelines**: Apply [.agents/skills/ui-ux-pro-max](file:///workspaces/zad-app/.agents/skills/ui-ux-pro-max/SKILL.md) design intelligence for colors, spacing, typography, spring motion, and accessibility.
   - **Localization**: All UI text must use `stringResource(R.string.*)` across all 5 supported locales in `res/values*/strings.xml`. Avoid hardcoded Arabic or English text.

2. **Backend & AI Brain (`supabase/functions/`)**:
   - **Runtime**: Deno 2.x (TypeScript).
   - **`zad-brain/`**: Core multi-turn agent with model failover (Gemini primary pool + Groq fallback), fast-path deterministic layer, tool validators, and memory note extraction.
   - **`zad-core-intelligence/`**: Dish query parser, Pexels food image search, and log redaction.
   - **`zad-telegram-bot/`**: Telegram bot webhooks, inline keyboard actions, entitlement checks, and conversational agent interface.

3. **Database & Migrations (`supabase/migrations/`)**:
   - PostgreSQL with strict Row Level Security (RLS) and stored procedures (RPCs).

---

## 🚫 Zero Local Builds (owner rule, 2026-11-29)

- **Never** run `flutter build` (apk / appbundle / any target) or install the Android SDK, emulator or NDK, or run heavy Docker images inside the codespace: the 32 GB disk fills up.
- Allowed locally: `flutter analyze` and `flutter test <file>` (plus `deno` for the server) **only**.
- Any APK build, emulator run or screenshot happens in the cloud: `.github/workflows/emulator-visual-check.yml` (manual `workflow_dispatch`) uploads the screenshots and the APK as an Artifact. Download it from the Actions tab.

## 🧪 Verification & Testing Commands

### Edge Functions (Deno)
Run locally in the dev container:
```bash
# Test zad-brain (160+ unit tests)
cd supabase/functions/zad-brain && deno check index.ts callModel.ts validators.ts shared.ts audit.ts && deno test --allow-all

# Test zad-core-intelligence
cd supabase/functions/zad-core-intelligence && deno check index.ts redact.ts && deno test --allow-all

# Test zad-telegram-bot
cd supabase/functions/zad-telegram-bot && deno test --allow-all
```

### Android Client (Kotlin)
- Full builds (`testDebugUnitTest`, `lintDebug`, `assembleDebug`) run automatically via GitHub Actions CI workflow [`.github/workflows/build-debug-apk.yml`](.github/workflows/build-debug-apk.yml).

---

## 🛡️ Coding & Safety Invariants

1. **Privacy & Redaction**: Never log unredacted base64 image strings, raw tokens, or sensitive health data. Always use `redactForLog()` from `redact.ts`.
2. **Deterministic Fallbacks**: Tool mutations must strictly validate inputs (bounds, non-negative balances, valid 24h dose times).
3. **Deep Links & Ingestion**: Normalize invite codes via `extractInviteCode()` to handle both `zad://` scheme, `https://zad.app/invite?code=...`, and raw text.
4. **Monetization & AdMob Invariants**:
   - Routine Spend Logging: 100% free and unmetered across App & Telegram bot.
   - 5-Hour Dynamic Recharge: Free users refill 5 AI chat messages every 5 hours (`cycle_reset_at = now() + interval '5 hours'`).
   - Rewarded Ad Battery (3 Ads): 3 rewarded video ads grant +5 instant AI messages and a 12-hour Zad Brain session.
   - AdMob IDs: App ID `ca-app-pub-4433736715872551~7866252380` | Rewarded Unit `ca-app-pub-4433736715872551/5974535887`.
5. **Never push to `main`**: a merge to `main` deploys to production. Work on a branch and open a pull request. The owner decides when it is merged.
6. **Native Compose Architecture & Entry Point Lock**: The application is 100% Native Android Jetpack Compose (NO WebViews, NO isolated HTML files). The single definitive entry point for all UI and screen navigation is `com.example.MainScreen` (drawn by `ZadShell`) hosted in `MainActivity.kt`. All 17 feature screens are registered through `ZadRoutes` inside `MainScreen.kt`. Never create temporary HTML prototype directories or point `MainActivity.kt` to deprecated legacy screens.

