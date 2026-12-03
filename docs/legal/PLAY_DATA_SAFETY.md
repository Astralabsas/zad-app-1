# Google Play: Data safety form answers

Package `com.aistudio.zad.wrtqvx`. Prepared 2026-12-03 from the code. Paths are relative to the repo.
**[U]** marks an answer that is not verified in code, or is the owner's call.

## Form-level answers

| Question | Answer | Proof |
|---|---|---|
| Collects or shares user data? | Yes | below |
| All collected data encrypted in transit? | Yes **[U]**: our endpoints are HTTPS and the manifest enables no cleartext; third-party SDK traffic not inspected | `zad_flutter/android/app/src/main/AndroidManifest.xml`, `zad_flutter/lib/shared/nearby/data/nearby_remote.dart` |
| Account creation | Email and password; **[U]** confirm which other sign-in methods are enabled | `zad_flutter/lib/shared/auth/data/auth_gateway.dart` |
| Can users request deletion? | Yes: in app, or by email. URL `https://astralabshq.vercel.app/delete-account.html` (live only after the site deploys) | `supabase/functions/delete-account/index.ts`, `supabase/migrations/20261108140000_account_deletion_grace_and_audit.sql`, `website/public/delete-account.html` |
| Independent security review | No **[U]** | |

**"Shared" rule used here.** Google does not count transfers to service providers that process data for
us, or transfers the user starts or clearly agrees to, as "shared". Supabase, Gemini, Groq, Azure,
Google Places, LocationIQ, Open-Meteo, OpenStreetMap, Sentry, FCM and Telegram are treated as that.
AdMob is declared as shared. Gemini is called with paid keys only (`ZAD_PAID_KEY_*`, confirmed set in
production by the owner, 2026-12-03), and there is no free-key fallback for customer data
(`supabase/functions/_shared/keyPool.ts`, `freeAfterPaidKeys`). If the paid keys are ever removed, the
free ones take over and this answer becomes wrong. Overpass (OpenStreetMap) is a public service with no contract **[U]**.

Deletion for every row: removed with the account after 14 days, except what is listed at the end.

## Data types

Purposes: AF app functionality, PE personalisation, AD advertising, AN analytics, FR fraud/security,
AM account management.

| Data type | Collected | Shared | Optional | Purpose | Proof |
|---|---|---|---|---|---|
| Approximate location | Yes (about 100 m point, kept as last location) | No (see rule) | Optional | AF, PE | `zad_flutter/lib/features/nearby/application/nearby_controller.dart`, `zad_flutter/lib/shared/places/data/place_server.dart`, `supabase/functions/zad-core-intelligence/index.ts` (`nearby_pois`), `supabase/functions/zad-brain/weather.ts` |
| Approximate location from IP (AdMob) | Yes **[U]** (SDK behaviour) | Yes | Required on free plan | AD, AN, FR | `zad_flutter/lib/shared/ads/` |
| Precise location | Yes: a place saved for a child is stored at the exact fix; background geofences use fine location | No | Optional | AF | `zad_flutter/lib/features/family/presentation/family_follow.dart`, `zad_flutter/packages/zad_geofence/` |
| Name | Yes (display and member names) | No | **[U]** | AF, AM | `zad_flutter/lib/shared/auth/data/auth_gateway.dart` |
| Email address | Yes | No | Required | AM | same |
| User IDs | Yes | No | Required | AF, AM | same |
| Other personal info (birth year of household members, country, dialect) | Yes | No | Optional **[U]** | AF, PE | table `zad_household_members`, `zad_users` |
| Purchase history | Yes (Play purchases and the user's spending records) | No | Optional | AF, AM | `supabase/functions/verify-purchase/index.ts`, `zad_flutter/lib/core/data/commit_my_intent.dart` |
| Other financial info (income, debts, bills, balances, bank names, card last 4) | Yes | No (see rule) | Optional | AF, PE | tables `zad_transactions`, `zad_debts`, `zad_obligations`, `zad_transaction_proposals`; `supabase/functions/zad-brain/notificationIngest.ts` |
| Health info (medicines, doses, medical appointments) | Yes | No (see rule); visible to family adults unless private | Optional | AF | tables `zad_pharmacy_items`, `zad_pharmacy_doses`, `zad_dose_log`; `supabase/migrations/20261128190000_visibility_matrix.sql` |
| Health/fitness: sleep window | Yes (bed and wake time) | No | Optional, off by default | AF | `zad_flutter/lib/shared/sleep/application/sleep_sync.dart` |
| SMS or MMS / Other messages (bank notification title and text, read through notification access) | Yes **[U]**: choose the category; no SMS permission is used | No (see rule) | Optional | AF | `zad_flutter/packages/zad_bank_listener/`, `supabase/functions/zad-brain/notificationIngest.ts`, `supabase/functions/zad-brain/redact.ts` |
| Other in-app messages (family chat, assistant chat) | Yes | No | Optional | AF, PE | table `chat_messages`, `supabase/functions/zad-brain/index.ts` |
| Photos | Yes (receipts, pantry, medicine boxes, documents, avatar, chat images) | No (see rule) | Optional | AF | `supabase/functions/zad-core-intelligence/index.ts` (`analyze_*`), `zad_flutter/lib/shared/profile/application/profile_controller.dart` |
| Voice or sound recordings | Yes (push-to-talk) **[U]**: whether audio is kept anywhere | No | Optional | AF | `zad_flutter/pubspec.yaml` (`record`), `supabase/functions/zad-core-intelligence/index.ts` |
| Files and docs (statements, chat files) | Yes | No | Optional | AF | `analyze_statement` in `zad-core-intelligence/index.ts`, `zad_flutter/lib/shared/family/data/family_life_remote.dart` |
| Calendar events | No (in-app appointments only; no calendar permission) | | | | manifest |
| Contacts | No (no permission) | | | | manifest |
| Web browsing history | No **[U]** | | | | |
| App interactions | Yes | Yes (AdMob) | Required | AN, AD | `zad_flutter/lib/shared/session/product_events.dart` |
| In-app search history | **[U]** | | | | not checked |
| Other user content (pantry, shopping list, tasks, memory) | Yes | No | Optional | AF, PE | `zad_flutter/lib/core/data/commit_my_intent.dart` |
| Installed apps | **[U]**: notification access exposes the posting app's package name, sent with bank notices | No | Optional | AF | `supabase/functions/zad-brain/notificationIngest.ts` (`package_name`) |
| Crash logs, diagnostics | Yes (Sentry, only if a DSN is built in; no PII, no screenshots) | No | Required | AN | `zad_flutter/lib/app/bootstrap.dart` |
| Device or other IDs (FCM token, advertising ID) | Yes | Yes (advertising ID, AdMob) | Required (no ads on paid and child accounts) | AF, AD, FR | `zad_flutter/pubspec.yaml` (`firebase_messaging`, `google_mobile_ads`), `zad_flutter/lib/shared/ads/` |

## Not removed automatically by account deletion

Found by comparing `zad_purge_due_accounts` with the live foreign keys (SELECT only, 2026-12-03):
`zad_user_budget`, `zad_energy_ledger`, `zad_bandit_state`, `zad_bandit_shown`, `zad_goal_offers`,
`zad_support_access_log`, `family_groups.created_by`; `price_index`, `sinking_funds`, `seasonal_events`
keep rows with the user set to null; files in the `avatars` and `family-chat` storage buckets;
`zad_deletion_audit` and `zad_account_deletions` by design. No account had been purged yet on that date,
so the purge has not been observed end to end **[U]**.

## Other Play declarations

- Background location needs its own Play Console declaration and a video showing the in-app disclosure
  (`zad_flutter/lib/shared/places/presentation/location_disclosure.dart`).
- Health apps declaration: medicines and dose reminders **[U]** (owner to file).
- Financial features declaration **[U]** (owner to file).
