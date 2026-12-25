# Bifrost Subscription Billing: big picture for story writers

> Draft 05.12.2026. Read with the portfolio page kept in the private support repository. Lines marked
> `UNVERIFIED (from architect memory, <date>)` were not found in this repo's `.claude/CLAUDE.md`, `AGENTS.md` or
> `README.md` on 05.12.2026.

## Purpose
Makes Microsoft's Subscription Billing app callable from outside Business Central: one Bifröst message type per
operation that otherwise sits behind a page action (contracts, billing runs, usage data, deferrals) (README).

## In scope
- Message types over Microsoft Subscription Billing objects and the app's registration with Foundation.
- No setup page of its own: `Sub Registration ori` registers with setup page id `0` and HTTP not required (test
  `Sub Registration Tst ori`). The assisted-setup wizard `SubBil Setup Wizard ori` is opened only by one
  Related action on Foundation's Bifrost page (pageextension `Bifrost SubBil Setup ori`, #112).

## Out of scope
- Changing Microsoft Subscription Billing behaviour or data model; generic record reads/writes (Foundation
  `Data.Records.*`).

## Neighbours and ownership
- Depends on Foundation 28.0.26 and Microsoft Subscription Billing 28.2 (app.json).
- Setup follows Foundation's platform rules: setup notifications live only on Foundation's `Setup ori` page and
  this app raises none (this repo's CLAUDE.md "Setup Notifications").
- No setup table, no Secret Store entry, no external service, API key or outbound HTTP: every type calls
  Microsoft's Subscription Billing in-process (README "Setup"; CHANGELOG first release).

## Standing design rules
| Rule | Date | Source |
|---|---|---|
| `application` floor 28.2.0.0, including the Microsoft dependency (exception to 28.0.0.0) | 26.11.2026 | `app/app.json`, `test/app.json`; CHANGELOG 2026-11-26 (#110) |
| Three-part message type names `Subscription.<Domain>.<Verb>`; published keys are never renamed or removed | 16.10.2026 | `.claude/CLAUDE.md` "Message Type Conventions" |
| New message types need Gunnar's decision before a story is ready | 06.11.2026 | UNVERIFIED (memory) |
| No **new** message type that deletes data. The shipped delete/remove types stay published contracts: `Subscription.Billing.ClearProposal`, `Subscription.Billing.DeleteDocuments`, `Subscription.Usage.DeleteData`, `Subscription.Contract.RemoveLine`, `Subscription.Package.RemoveItemAssignment` | 05.11.2026 | Bifröst worker rules (Safety); shipped types: `app/src/SubMsgType.EnumExt.al` |
| Effect of the shipped types is a published contract: `irreversible` for exactly `Subscription.Billing.CreateDocuments`, `Subscription.Billing.PostDocuments` and `Subscription.Deferral.Release`; `read` for `Subscription.Billing.PreviewDocuments`; every other type `write` | at this head | `Sub Contract Parts ori.GetEffect` |
| A **new** type is `irreversible` only if it posts. Not enforced by the story checker until Gunnar confirms | 21.11.2026 | UNVERIFIED (memory) |
| Own posting gate and permission sets if the app owns posting types; gates never cross apps | 29.09.2026 | This app: codeunit `Sub Posting Gate ori` and permission set `BIFROST SubPost ori` (#52, `.claude/CLAUDE.md`); "never cross apps" UNVERIFIED (memory) |

## Current direction and sequencing
- Released on AppSource (public docs data). Changes to published type keys are contract changes.

## A story here must always state
1. The Microsoft Subscription Billing object/action wrapped and the affected message types with effect.
2. Whether any message type is new (Gunnar decision link).
3. Permission sets touched and the Microsoft app permissions needed.
4. Floor impact: does the change need a later BC or Microsoft app version than 28.2?
5. Upgrade impact on published type contracts.
