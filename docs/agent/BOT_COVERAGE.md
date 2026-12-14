# BOT_COVERAGE — what the bot can do vs what the app has (5.9 + 5.12, 14/12/2026)

`Tool` = a write/read tool in `zad-brain` (chatTools.ts / exec*.ts). `Open` = `app_command` screen (validators.ts `APP_COMMAND_SCREENS`, mirrored by `AgentScreen`). `Local` = opens without a brain round trip (`screen_matcher.dart`, in `ChatController.send` and the voice sheet).

| Feature | Tool | Open | Local |
|---|---|---|---|
| Pantry / shopping / pharmacy | yes (add/update/consume/delete, doses) | yes | yes |
| Money: transactions, limits, budgets, cash | yes | yes (budget) | yes |
| Subscriptions, debts, obligations | yes | yes | yes |
| Maintenance, documents, appointments | yes | yes | yes |
| Goals, life circumstances, memory, profile | yes | yes (goals, zad_memory, profile) | yes |
| Recipes, prices, nearby, deals | yes (suggest_recipes, report_price, find_nearby_stores, find_deals) | yes (recipes, prices, nearby, offers) | yes |
| Family: tasks, relay, polls, chat | partial (schedule_task, relay_to_partner, start_family_poll) | yes (tasks, family, family_chat) | yes |
| Receipt / pantry camera, statement import | no (needs the camera) | yes | yes |
| Savings challenge | yes (start/stop) | yes (savings) | yes |
| Glucose, prayer, emergency card | emergency_card only | yes | yes |
| Places / place reminders | yes | yes | yes |
| Games, companion studio, achievements | no | yes | yes |
| Settings | 2 keys only (`set_app_setting`: pet_calls, food_pattern) | yes (settings) | yes |
| Help & support | open_support_ticket | yes | yes |
| Pharmacy radar | no | yes | yes |
| Notifications, tasbiha, home | no | yes | yes |
| Premium / paywall | no (on purpose) | no (on purpose) | no |
| Kids, private space, telegram link, bank access guide, intelligence hub, brain health | no | no | no |

## Refusal paths in the brain

- `executeTool` fallback (index.ts) `أداة غير معروفة: <name>`: the model named a tool that is not in its list. Now tells it to use `app_command`.
- `validateAppCommand`: refuses a `screen` outside the allow-list, a 4th command in a turn, a name over 80 chars.
- `مقدرتش أقرا/أسجل ...` in exec*.ts: DB errors only (reads and writes that failed), not capability gaps.
- `رفض الباب` (`refusalText(reason)`): guard reasons from `zad_commit_intent`, by design.
- `WIDEN_NOTE`: "if the request is really unsupported, say so" is the only place the model is told it may decline.

## Follow-ups (not done here)

1. Glucose reading log as a tool (door `health.*` exists for settings only; readings are not behind it).
2. ~~`set_app_setting` beyond 2 keys~~ done: now 5 keys (`pet_calls`, `food_pattern` via `settings.app_flag_set`; `notif_appointment`, `notif_trip`, `notif_document_due` via `settings.notification_switch_set`). Those are every key the door accepts.
3. Tasbiha / games / achievements actions (no server side at all).
4. Kids mode, private space, telegram link and bank access guide have no `AgentScreen` (each needs a guard decision).
5. `highlight` action still opens only the screen (no per-row highlight in the app).
6. ~~Add-form for savings/places/appointments through `add_item`~~ done: `pendingAddFormProvider` is set by `openAgentScreen`, and each screen opens its own form in `initState`.
