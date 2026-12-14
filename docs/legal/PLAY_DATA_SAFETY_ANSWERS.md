# Play Console > Data safety: copy-paste answer sheet

Prepared 2026-12-06 from the code on `main`, updated 2026-12-14 (privacy policy 4.1) (manifest, `pubspec.yaml`, edge functions). It is the short form of
[`PLAY_DATA_SAFETY.md`](./PLAY_DATA_SAFETY.md), which holds the proof per row and the owner's decisions. If the two
ever differ, that file wins; fix this one. Paths are relative to the repo. **CHECK** = not proven by code, the owner
must confirm before submitting.

## 1. What the build contains (from code)

| Area | Found | File |
|---|---|---|
| Permissions | INTERNET, CAMERA, ACCESS_COARSE_LOCATION, ACCESS_FINE_LOCATION, POST_NOTIFICATIONS, SCHEDULE_EXACT_ALARM, RECEIVE_BOOT_COMPLETED, SET_ALARM (opens the clock app's own alarm, normal permission), USE_BIOMETRIC (optional emergency-card lock; checked by Android on the phone, nothing sent). Neither is a Data safety data type. Background location is added by the geofence plugin's own manifest. Notification access (`BIND_NOTIFICATION_LISTENER_SERVICE`) is a user-granted special access, not a manifest permission line. | `zad_flutter/android/app/src/main/AndroidManifest.xml`, `zad_flutter/packages/zad_geofence/`, `zad_flutter/packages/zad_bank_listener/android/src/main/AndroidManifest.xml` |
| Not requested | READ_SMS, RECEIVE_SMS, contacts, calendar, RECORD_AUDIO is not on this manifest list: CHECK that the `record` plugin's merged manifest adds it (see section 4) | manifest, `pubspec.yaml` (`record`) |
| SDKs | `sentry_flutter` (crashes), `firebase_core` + `firebase_messaging` (push token), `google_mobile_ads` (AdMob), `in_app_purchase` (Play Billing), `mobile_scanner` (ML Kit barcode), `geolocator`, `image_picker`, `record`, `permission_handler`, `local_auth` (on-device fingerprint or face check, no data collected) | `zad_flutter/pubspec.yaml` |
| Account | Email and password only | `zad_flutter/lib/shared/auth/data/auth_gateway.dart` |

## 2. Form-level answers

| Question | Answer |
|---|---|
| Does the app collect or share required user data types? | Yes |
| Is all user data encrypted in transit? | Yes (owner, 2026-12-04). Our endpoints are HTTPS; third-party SDK traffic was not inspected. |
| Do you provide a way for users to request data deletion? | Yes. In the app (account deletion, 14-day grace, then purge) and `https://astralabshq.vercel.app/delete-account.html`. Code: `supabase/functions/delete-account/index.ts`. |
| Data deletion URL | `https://astralabshq.vercel.app/delete-account.html` |
| Committed to Play Families policy | No: target audience 18+ (owner, 2026-12-04) |
| Independent security review | No |

"Shared" rule (from the long file): processors working for us (Supabase, Gemini, Groq, Azure, Google Places, Sentry,
FCM, Resend, web search services, Pexels, Apify) are not "shared". AdMob is declared shared.

## 3. Per data type

Legend: Collected / Shared / Required or Optional / Purposes / Deletable. All rows: encrypted in transit, deletable
with the account.

| Play category / type | Coll. | Shared | Req/Opt | Purpose | Where it goes |
|---|---|---|---|---|---|
| Personal info: Name | Yes | No | Optional | App functionality, Account mgmt | Supabase |
| Personal info: Email address | Yes | No | Required | Account mgmt | Supabase auth |
| Personal info: User IDs | Yes | No | Required | App functionality, Account mgmt | Supabase |
| Personal info: Other (birth year of members, country, dialect) | Yes | No | Required (country) | App functionality, Personalization | Supabase |
| Personal info: Religious beliefs (fasting hours when fasting mode is on) | Yes | No | Optional | App functionality | Supabase (`supabase/migrations/20261222000000_alert_hold.sql`) |
| Financial info: Purchase history | Yes | No | Optional | App functionality, Account mgmt | Supabase, Play Billing (`supabase/functions/verify-purchase/index.ts`) |
| Financial info: Other (income, debts, bills, balances, bank names, card last 4) | Yes | No | Optional | App functionality, Personalization | Supabase; text of bank notices goes to Gemini or Groq to extract fields (`supabase/functions/zad-brain/notificationIngest.ts`) |
| Health and fitness: Health info (medicines, doses, prescriptions, medical appointments, glucose, allergies told to the assistant, cycle log, care check-up dates for declared conditions, a phone-cached emergency card of conditions, medicines and doctor phones) | Yes | No | Optional | App functionality | Supabase; medicine/prescription/meter photos go to Gemini vision (paid keys), glucose chat to paid keys only (`supabase/functions/_shared/keyPool.ts`). Cycle log is ciphertext on the server. |
| Health and fitness: Fitness info (sleep window) | Yes | No | Optional, off by default | App functionality | Supabase |
| Location: Approximate | Yes | No | Optional | App functionality, Personalization | Coarse point (about 100 m) to Google Places, LocationIQ, Open-Meteo, OpenStreetMap (`supabase/functions/zad-core-intelligence/googlePlaces.ts`, `pharmacyRadar.ts`) |
| Location: Precise (child place saved at the exact fix; background geofences) | Yes | No | Optional | App functionality | Supabase; geofences are watched by Android |
| Messages: SMS or MMS and Other in-app messages | Yes (declare both; no SMS permission) | No | Optional | App functionality | Notification text, masked copy kept (`supabase/functions/zad-brain/redact.ts`); chat in `chat_messages` |
| Photos and videos: Photos | Yes (receipts, pantry, medicine boxes, prescriptions, documents, avatar, chat) | No | Optional | App functionality | Gemini vision (vision never goes to Groq), Supabase storage |
| Audio: Voice or sound recordings | Yes (push-to-talk, Telegram voice notes) | No | Optional | App functionality | Groq Whisper for transcription; Groq Orpheus also receives reply text (not audio, not user id) to speak it (`supabase/functions/_shared/groqVoice.ts`); audio is not stored by Zad; log strips it (`supabase/functions/zad-core-intelligence/redact.ts`). Do not mark "processed ephemerally" (owner). |
| Files and docs | Yes (statements, chat files) | No | Optional | App functionality | Gemini |
| App activity: App interactions | Yes | Yes (AdMob) | Required | Analytics, Advertising | `zad_flutter/lib/shared/session/product_events.dart`, AdMob |
| App activity: In-app search history | Yes (price lookups, unmatched shopping items) | No | Optional | App functionality | Search services (Tavily, Bing, Google CSE, Brave) get product text and country only, never user id |
| App activity: Other user-generated content (pantry, lists, tasks, maintenance, memory, support) | Yes | No | Optional | App functionality, Personalization | Supabase |
| App activity: Installed apps (package name of the app that posted a read notification) | Yes | No | Optional | App functionality | Supabase |
| App info and performance: Crash logs, Diagnostics | Yes | No | Required | Analytics | Sentry, only if a DSN is built in; no PII, no screenshots (`zad_flutter/lib/app/bootstrap.dart`: `sendDefaultPii=false`, `attachScreenshot=false`); ML Kit barcode diagnostics to Google |
| Device or other IDs: FCM token, advertising ID | Yes | Yes (advertising ID to AdMob) | Required | App functionality, Advertising, Fraud prevention | Firebase, AdMob |
| Contacts, Calendar, Web browsing history | No | | | | no permission / not collected |

Other data going to processors, so you can answer provider questions: Pexels gets a food search term only
(`supabase/functions/zad-core-intelligence/foodImageQuery.ts`, `dishImage.ts`); Apify and the flyer, Instagram and
YouTube readers handle public content only, no user data; Tavily gets the query text only
(`supabase/functions/zad-core-intelligence/tavily.ts`).

## 4. CHECK items for the owner

1. **RECORD_AUDIO**: it is not in the app manifest, but the `record` plugin (`zad_flutter/pubspec.yaml`) normally adds it. Open the release AAB's merged manifest (or `aapt dump permissions`) and confirm it, and the mic permission text in the Play form. The audio row above assumes the mic is used.
2. **Free Gemini keys**: `geminiKeys()` returns the free pool when no `ZAD_PAID_KEY_*` exists (`supabase/functions/_shared/keyPool.ts`). The long file's "paid keys only" answer is true only while those secrets are set. The free pool is also used on purpose for public content (flyers, posts, videos) via `publicContentKeys`, and for the internal test account. I found no per-health-kind rule in code or in `AGENTS_CONTEXT.md` about a free fallback for "non-health image kinds"; it is not stated here. Training status of Gemini and Groq is the owner's statement of 2026-12-04, not proven by code.
3. **Encryption in transit** for Sentry, AdMob, Firebase and ML Kit traffic: owner's answer, not inspected.
4. **Pharmacy radar shared signals and neighbours' prices**: declared as optional health and purchase data, not "shared". Not reviewed by the owner or a lawyer (`PLAY_DATA_SAFETY.md`).
5. **Health apps declaration categories** for glucose and the private space (cycle): exact Play names not verified.
6. **Private space cycle data**: declared as collected although it is encrypted on the phone; Google's end-to-end-encryption exemption was not re-read.
7. **AdMob approximate location from IP** and "required on free plan": SDK behaviour, owner's answer.
8. **Account deletion**: storage files were not inspected in the 2026-12-04 production check.
9. **OpenRouter/other providers**: `ZAD_PROVIDER` can point the brain elsewhere (`supabase/functions/zad-brain/callModel.ts`); the secrets were not read here.
