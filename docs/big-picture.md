# Bifrost Subscription Billing: big picture for story writers

> Draft 05.12.2026. Read with the portfolio page kept in the private support repository. Lines marked
> `UNVERIFIED (from architect memory, <date>)` were not found in this repo's `.claude/CLAUDE.md`, `AGENTS.md` or
> `README.md` on 05.12.2026.

## Purpose
Makes Microsoft's Subscription Billing app callable from outside Business Central: one Bifröst message type per
operation that otherwise sits behind a page action (contracts, billing runs, usage data, deferrals) (README).

## In scope
- Message types over Microsoft Subscription Billing objects; the app's own setup page and registration.

## Out of scope
- Changing Microsoft Subscription Billing behaviour or data model; generic record reads/writes (Foundation
  `Data.Records.*`).

## Neighbours and ownership
- Depends on Foundation 28.0.20 and Microsoft Subscription Billing 28.2 (app.json).
- Setup follows Foundation's platform rules: one setup action, no own setup notification, Foundation secret store
  (core CLAUDE.md; this repo's CLAUDE.md "Setup Notifications").

## Standing design rules
| Rule | Date | Source |
|---|---|---|
| `application` floor 28.2.0.0, including the Microsoft dependency (exception to 28.0.0.0) | 26.11.2026 | app.json (verified); decision UNVERIFIED (memory application-requirement-28000, sb#110) |
| Three-part message type names | 16.10.2026 | UNVERIFIED in this repo (core CLAUDE.md) |
| New message types need Gunnar's decision before a story is ready | 06.11.2026 | UNVERIFIED (memory) |
| `irreversible` only for posting; no delete types | 21.11 / 05.11.2026 | UNVERIFIED (memory) |
| Own posting gate and permission sets if the app owns posting types; gates never cross apps | 29.09.2026 | UNVERIFIED (memory) |

## Current direction and sequencing
- Released on AppSource (public docs data). Changes to published type keys are contract changes.

## A story here must always state
1. The Microsoft Subscription Billing object/action wrapped and the affected message types with effect.
2. Whether any message type is new (Gunnar decision link).
3. Permission sets touched and the Microsoft app permissions needed.
4. Floor impact: does the change need a later BC or Microsoft app version than 28.2?
5. Upgrade impact on published type contracts.
