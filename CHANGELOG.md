# Changelog

## [Unreleased]

### Fixed (2027-01-02) - two gaps in the help of message types (#246, #247)

- Help for `Subscription.Billing.CreateDocuments` now declares the root `documentNo` field that names the failing document after a partial run.
- Help for `Subscription.Usage.ImportData` now lists `RecordNotFound` for an unknown Usage Data Supplier.
- No change in behaviour and no new object IDs.

### Fixed (2027-01-02) - Subscription.Renewal.Extend no longer bills a standard package twice (#244)

- Naming in `subscriptionPackageCodes` a standard package that Extend applies by itself now answers `InvalidParameter` with a next step and writes nothing, also when the list holds other codes. Before, every line of the package was created twice and attached to both contracts. No new object IDs.

### Maintenance (2026-12-31) - CodeCop and UICop run in the build (#242)

- The build runs CodeCop and UICop for the app and the test app; the hidden test app warnings are fixed (test texts moved to locked labels, six test files renamed to match their objects). No change in behaviour and no new object IDs.

### Fixed (2026-12-31) - consistent Icelandic wording for playbooks (#240)

- The Icelandic setup help now calls playbooks **keðjur**, matching Orchestrator, so readers see the same term in the help and the app. No new object IDs.

### Changed (2026-12-31) - Bifröst page: the setup is named Subscription Billing Setup (#238)

- The menu item **Set up Subscription Billing** under **Setup** on the Bifröst page is now **Subscription Billing Setup** (is-IS: Uppsetning áskriftareikningagerðar), like the setup of the other apps. It opens the same setup guide. The caption of the guide and the tooltip are unchanged.
- Page extension 10035089 `Bifrost SubBil Setup ori`: only the caption of `SubBilSetup` changes. No new object IDs.
- Tests: codeunit 95779 checks the name in both languages, the page the item runs and the caption of the guide.

### Added (2026-12-30) - events for playbooks: Contract Invoice Created and Contract Billing Finished (#210)

- The app reports two events through Foundation's event contract after a billing run of customer contracts, however the run was started. A run that posts gives only Contract Billing Finished, with `postDocuments` = true. Previews, failed runs, empty runs and vendor runs give none.
- No message type changes. Without a listener the documents and answers are as before.
- New objects: enum extension 10035059 `Sub Event Type ori` (values 10035035 and 10035036); codeunits 10035059 `Sub Billing Events ori`, 10035064 `Sub Inv Created Event ori`, 10035083 `Sub Bill Finished Event ori` and 10035086 `Sub Event Reporter ori`, all in `BIFROST SubBil ori`.
- Tests: codeunits 95755 `Sub Event Listener ori` and 95756 `Sub Billing Events Tst ori`.

### Changed (2026-12-29) - administrators: two more operations need `BIFROST SubPost ori` (#235)

- **After the update**, users who post through `Subscription.Billing.CreateDocuments` with `postDocuments` = true or through `Subscription.Deferral.Release` need the permission set `BIFROST SubPost ori`. Without it the call is refused with `PermissionDenied` and nothing is created, released or posted.
- `CreateDocuments` with `postDocuments` = false or left out works as before. The refusal says so in `nextStep`.
- `BIFROST Full ori` and the other sets are unchanged. No other operation in the app posts without the set.
- Help, contract errors, the setup wizard and the README name all three operations. The contract help names the set by its caption, `Sub. Billing Posting`, and the `PermissionDenied` entries of all three quote the refusal as the caller receives it, with `BIFROST SubPost ori`.
- Tests: codeunit 95754 `Sub Post Right Tst ori`; 95780 checks that the three contract errors quote the refusal; the permitted `Subscription.Deferral.Release` case of 95738 now also holds `BIFROST SubPost ori`. The pay-to vendor case of 95749 answers Business Central's question about the change, which Foundation 28.0.26 now brings up in a test session because `Data.Records.Set` validates against the stored value.

### Changed (2026-12-28) - setup mode opens Currency Code on subscription contracts (#233)

- While Foundation's setup mode is active and the calling session source was approved in that window, `Data.Records.Set` writes Currency Code on Customer Subscription Contract and Vendor Subscription Contract. Set the currency first, then add the lines. Outside setup mode, with an expired window or with a source approved only before the window, the field is refused as before, with `PermissionDenied` and the same hint. A Field Access row that closes the field still closes it.
- On a contract that has lines, setup mode allows a blank code, and the lines go back to their local currency amounts. Another code is refused with `BusinessCentralError` and a translated text, because Business Central asks for the exchange rate on a page and the lines would otherwise get wrong amounts with an answer of Success. On a vendor contract the code it already has is refused too, because Microsoft's validation then resets the lines to local currency; on a customer contract the same code changes nothing and is allowed.
- Business Central also validates Currency Code when Bill-to Customer No. or Pay-to Vendor No. is written. In setup mode such a write is therefore refused, under the same conditions, on a contract that has lines. The customer contract is checked when Bill-to Customer No. is validated, because Microsoft saves the contract before it validates the currency when the default dimensions of the new customer differ. The contract card and everything outside setup mode are not affected.
- Codeunit 10035082 `Sub Con Ccy Restrict ori`: checks `Bifrost Setup Mode ori`.`IsActive()`, subscribes to the validation of Currency Code on both contract tables and of Bill-to Customer No. on the customer contract, and adds the app's lines to the setup mode scope text (en-US and is-IS). It has inherent execute rights, because the validation also runs for users without a Bifröst permission set.
- The notes of `Subscription.Contract.UpdateExchangeRates`, the README and `docs/microsoft-dependencies.md` state the new rule.
- Tests: codeunits 95749 `Sub Con Ccy Setup Tst ori` and 95748 `Sub Setup Mode Lib ori`, permission set 95752 `Sub Ccy Setup ori` and enum 95753 `Sub Setup Mode State ori`. No new app object IDs. The two tests that validate the currency outside any message approve another source than `XSBA`, because an earlier test codeunit of the same session can leave an `XSBA` message registered as running.

### Fixed (2026-12-27) - the currency guard runs for a user without the app's permission sets (#228)

- Codeunit 10035082 `Sub Con Ccy Restrict ori`: `InherentPermissions = X` and `InherentEntitlements = X`. Its subscribers on Foundation's `Message Argument ori` run with the caller's rights, so a user without this app's permission sets could get "the current permissions prevented the action" on writes and field-help calls for unrelated tables. The guard refuses the same fields as before; no permission set changes and no data access is widened.
- Tests: codeunit 95798 `Sub Guard Rights Tst ori` and test-only permission set 95799 `Sub Guard Rights ori`.
### Fixed (2026-12-27) - CreateDocuments says when no document was created (#221)

- Codeunit 10035046 `Sub Bil CrDocs Impl ori`: when a run of `Subscription.Billing.CreateDocuments` fails and `documents` is empty, `error` says that no document was created and that the proposal is unchanged, and quotes the underlying error after `Message from Microsoft` / `Skilaboð frá Microsoft`. `rolledBack` is then `true`; before, it was always `false`, and the text said that documents still existed. `code` stays `BusinessCentralError` and `parameter` is `billingTemplateCode`.
- `nextStep` names the customer or vendor whose block stops the document and says that the same request can be sent again. The partners are read from their records in the order in which Microsoft creates the documents, for both values of `groupBy`. A privacy block, another cause, or a caller who cannot read the customer or vendor gives a general next step.
- With one or more documents created, the text, next step, list and `rolledBack` `false` are as before.
- Help: one error entry for each case, `rolledBack` is described, and the notes and effect no longer say that every document is always committed as it is created.
- Tests: new codeunit 95747 `Sub CrDocs Empty Tst ori` and test-only permission set 95746 `Sub CrDocs Empty ori`.

### Fixed (2026-12-27) - what the read-only Bifröst set does not stop (#226)

- The comments of `BIFROST SubBRead ori` (10035064) and `BIFROST SubBil ori` (10035062), the README and the setup help page (en-US and is-IS) now say that a user who also has a set granting execute on all codeunits (Microsoft's D365 sets such as `D365 BUS FULL ACCESS`, or `BIFROST API ori`) can run the message types that change data, on data the user has rights to change in Business Central. The comment in `BIFROST SubBRead ori` said that such a user could not. Posting still needs `BIFROST SubPost ori`.
- The README and the setup help page say how an administrator stops a user: **Disabled Message Types** on the user's Bifröst group.
- No permission, message type or object ID changes.

### Fixed (2026-12-27) - an invoice preview refuses a Subscription whose unit cannot be invoiced (#222)

- `Contract.PreviewInvoice`, `Contract.CreateInvoice`, `VendorContract.PreviewInvoice`, `VendorContract.CreateInvoice` (`parameter` `contractNo`) and `VendorContract.AddLinesToInvoice` (`parameter` `purchaseInvoiceNo`) answer `PreconditionFailed` when a line to be billed belongs to an item Subscription whose Unit of Measure is empty or missing on the invoicing item. Before, the previews answered Success with an amount, and the others gave Business Central's raw `BusinessCentralError`. Nothing is written.
- The text names the first Subscription and item in Microsoft's order and counts the other Subscriptions with the fault. `nextStep` depends on whether the invoicing item is the source item and whether the two share a unit.
- Only lines that Business Central would really bill are checked: not an ended line, a line with a billing line, a usage-based line without unbilled usage, or a line whose billing period ends before its Next Billing Date. The contract's own pending lines without a Billing Template are checked too when a line is due.
- The two previews now also read Item Unit of Measure, so a caller needs read permission on it.
- Codeunit `Sub Helper ori` (internal): new `AssertInvoicingUnits`. The help of the five types lists the two errors.
- Tests: new codeunit 95744 `Sub Invoicing Unit Tst ori` (1033 and 1039).

### Fixed (2026-12-26) - a missing table permission is answered, not raised (#218)

- Codeunit 10035058 `Sub Helper ori`: the check that a billing template exists runs before the isolated write. A caller without read permission on Billing Template got a raised platform error there; the check is now skipped for that caller and the write answers `BusinessCentralError` with the missing permission. Applies to the six types that take `billingTemplateCode` as subject.
- Codeunits `Sub Con PrvInvoice Impl ori` and `Sub Vend PrvInv Impl ori`: the same for a caller of the two invoice previews without read permission on Billing Line.
- Codeunit 10035046 `Sub Bil CrDocs Impl ori`: the same in the confirmation count of `Billing.CreateDocuments`, which #217 made read Billing Template.
- No permission is widened and no message contract changes.
- Tests: codeunit 95738 `Sub Perm Refusal Tst ori` and test-only permission set 95739 `Sub Perm Refusal ori`. For 31 types a caller without the Business Central right is refused, the answer holds no record data and nothing is written; two types also in Icelandic. The same requests are sent with both rights as control. Test codeunit 95701 `Sub Bifrost Refusal Tst ori` calls the same 31 types with Microsoft's role `Sub. Billing Admin` and `BIFROST Read ori`: each call is refused at the handler of the type. It must run first in the session, so it takes the lowest number and `Sub Msg Type Tst ori` moves from 95701 to 95745.

### Fixed (2026-12-26) - usage types report that a line failed, and why (#215)

- `Subscription.Usage.ImportData` returns `processingStatus` `Error` when the import, an imported line or a billing line of it is in Error. Before, only the import itself counted, and Microsoft leaves that at None when a line fails.
- `ImportData` and every step of `Subscription.Usage.Process` pick `reason` by the same rule: the import's own reason, else that of the first failed imported line, else of the first failed billing line (each by Entry No., lines without a reason passed over), else the error text caught from the step, else a translated instruction. The whole stored reason is returned, not the 80 character preview. A step whose Microsoft codeunit failed is `Error` also when nothing was stored.
- `Subscription.Usage.ConnectSubscriptions` gives every skipped entry a reason in the language of the call, also when Microsoft stored none, and quotes the text stored with an Error after `Message from Microsoft` / `Skilaboð frá Microsoft`; a text left from an earlier attempt, after the status was cleared, is not quoted. It says that an entry whose Processing Status is Error must have that status cleared before a retry. The entry itself keeps what Microsoft recorded; the help said that it was always Error, which is corrected.
- Codeunit `Sub Helper ori` (internal): new `GetUsageImportOutcome` and `ReadStoredReason`. No new object IDs.
- Tests: `Scenario_215*` in codeunits 95702 `Sub Helper Tst ori`, 95713 `Sub Usg Connect Tst ori`, 95771 `Sub Perm Full Tst ori` and 95777 `Sub Usage Tst ori`.

### Fixed (2026-12-26) - refusals name the parameter, speak the caller's language and give a next step that works (#217)

- Refused by the app before Microsoft's logic, with `parameter` and `nextStep`: `Line.Create` on a Subscription without Source No.; `Contract.UpdateExchangeRates` without a rate for the date (`currencyFactorDate`) or with a `currencyFactor` of 0 or less (`currencyFactor`); `Renewal.Extend` onto another customer's contract (`ConflictingIdentifiers`); `Renewal.CreateQuote` when a renewal quote or order exists; `PriceUpdate.CreateProposal` without any include-up-to date (`MissingParameter`); `Contract.MergeLines` on a closed line. A wrong `referenceLineNo` names `referenceLineNo`.
- Pending proposal refusals (customer and vendor `CreateInvoice`, `PreviewInvoice`, `AddLinesToInvoice`) name the first blocking contract with its own count, say how many more are blocked, and give the clearing step.
- `Billing.PostDocuments`: a posted document says so; a number that does not exist is `RecordNotFound`. Microsoft's posting and usage-import texts are marked `Message from Microsoft:`.
- `Billing.ClearProposal` and `Billing.DeleteDocuments` refuse an unknown `contractNo` with `RecordNotFound`.
- Date errors give the ISO value for a `dd.MM.yyyy` input; wrong array entries say what is expected; confirmations name a short unit; `Billing.CreateDocuments` refuses an unknown template before asking for confirmation (`Sub Bil CrDocs Impl ori` now implements `Msg Confirm ori`).
- `PriceUpdate.CreateProposal` says how many matching lines could not be added.
- Wording amendment: pending refusals describe the request across invoice creation, preview and add-lines; Icelandic line/contract counts use count-neutral sentences, expected values avoid gender agreement, and the renewal-quote next step uses the correct cases.
- Tests: new codeunit 95737 `Sub Refusal Texts Tst ori` (1033 and 1039), additions in 95723 and the PostDocuments tests.

### Fixed (2026-12-26) - Subscription Billing help matches request behavior (#216)

- Shared contract help distinguishes the 32 non-read types that always refuse unknown data keys from the read-only PreviewDocuments exception, while preserving preview warnings. Every error entry has a code; the three irreversible types document both confirmation refusals and Renewal.Extend documents missing contracts as MissingParameter.
- Deferral.Release has a date-free example and explains confirmation. Usage.ImportData has a 16-column, CRLF-terminated, semicolon example with customer/subscription identifiers, matching import-definition prerequisites and processing enabled. Corrected the repeated article in billing archive notes and the Icelandic DeleteData description/selection text; regenerated its XLF entries.
- PriceUpdate.Perform explicitly supplies BusinessCentralError on partial failure, preserving all counts, per-line results and rolledBack false. Bilingual regressions cover all 33 help contracts, both strict modes, restricted-role access, the published examples and partial-failure fields. No new object IDs.

### Fixed (2026-12-26) - Renewal.Extend refuses a supplier reference that does not exist (#214)

- Codeunit 10035051 `Sub Ren Extend Impl ori`: `Subscription.Renewal.Extend` answers `RecordNotFound` for `supplierReferenceEntryNo` when no Usage Data Supplier Reference has that Entry No., negative numbers included, and writes nothing. Before, the number was written to the new Subscription Lines. `0` and a left-out value still mean no link; an existing reference of any type is assigned as before. A caller that sends a number now also needs read permission on Usage Data Supplier Reference. Lines already stored with an unknown number are not changed.
- Codeunit `Sub Contract Parts ori`: the help of the type lists the error and says what `supplierReferenceEntryNo` takes.
- Tests: `Scenario_214*` in codeunits 95776 `Sub Renewal Tst ori` and 95758 `Sub CrQuote Guard Tst ori`. No new object IDs.

### Fixed (2026-12-26) - refuse subscription line end dates before the start (#213)

- `Subscription.Line.Create` validates all included package lines before inserting any line. An end date before the supplied start, or before any default start resolved from the package line formula and work date, returns `PreconditionFailed` for `subscriptionLineEndDate` with translated recovery text. Usage-only filtering is respected; equal dates and omitted end dates remain valid.
- The error is documented in the message contract. Dispatcher regressions cover explicit and default dates, mixed formulas, boundaries and usage-only packages in English and Icelandic. No new object IDs.

### Fixed (2026-12-25) - malformed release input stops Create release (#211)

- `tools/Resolve-BifrostReleaseTestApps.ps1`: the release artifact list is refused with the existing "Release artifacts JSON is malformed" text when `include` is not an array, or when an entry is not an object or has no non-blank text `atype`. Before, such input was ignored and a release could be made without its test app. The whole list is checked before any GitHub lookup. Valid lists and an empty array give the same result as before.
- Test only: `tools/Test-BifrostPipeline.ps1` has 21 refusal scenarios and 6 exact-output scenarios (`Scenario_211*`). No new objects.

### Fixed (2026-12-22) - price update proposal from a template without filters; test fixtures on a used company (#208)

- Codeunit `Sub PU Price Update Mgt ori`: a Price Update Template with no filters proposed every open Subscription Line, including lines excluded from price update, the other partner's lines and lines whose Next Price Update is later than the include date. `InitTempServiceCommitmentTable` took the filtered record by value and the filters were lost; it now takes it by var. This deviates on purpose from Microsoft's `Price Update Management`, which still has the fault. Templates with filters were not affected.
- Test only: new codeunits 95735 `Sub Fixture Clean Tst ori` and 95736 `Sub Fixture Run ori`. 95731 removes its billing lines and restores the confirmation setting and language; 95733 restores Subscription Contract Setup and the Foundation HTTP setting; 95715 sets foreign pending billing lines aside; 95741 restricts its two Recent Item Prices templates to the seeded contract; 95705 and 95709 dispatch in the session language.

### Changed (2026-12-22) - HTTP registered as not required (#206)

- Codeunit 10035060 `Sub Registration ori` calls the five-parameter `App Registry ori.AddApp` with `HttpRequired` = false: `app/src` has no `HttpClient`, every type calls Microsoft's Subscription Billing app in-process. Foundation's setup wizard shows the app as "Not needed" ("Ekki þörf") and does not block Next.
- Page 10035035 `SubBil Setup Wizard ori`: the HTTP step and its summary line are removed; the wizard now has three steps (welcome, access, finish). The internal procedures `IsHttpEnabled`, `CanEnableHttp` and `OpenHttpSetup` in codeunit 10035062 `SubBil Wizard Mgt ori` are deleted with their labels. The Assisted Setup description no longer mentions HTTP.
- Bifrost Foundation dependency raised from 28.0.22.0 to 28.0.26.0 (OrigoSoftwareSolutions/bc-origo-bifrost-core#1986).
- Build: `.AL-Go/settings.json` takes Bifrost Foundation from the latest build of core `main`. Before this app is released it goes back to the published Foundation 28.0.26 (OrigoSoftwareSolutions/bc-origo-bifrost-core#1880).
- Tests: 95704 `Sub Registration Tst ori` checks `Http Required` = false; 95721 `SubBil Setup Wizard Tests` covers the three-step navigation and the Assisted Setup description. No new object IDs.

### Security (2026-12-20) - licensed-caller guards, series bifrost-support#86 (16 PRs folded, #204)

- One PR lands the 16 caller-guard PRs #176 #178 #183 #185 #186 #188 #190 #193 #195 #196 #197 #198 #200 #201 #202 #203. Their entries follow.
- No Obsolete in this series (ruling bifrost-support#86 7891453579): the `[Obsolete]` attribute is removed from `PerformWrite` in `Sub PU SetFilter Impl ori` (10035048, merged by #191), `Sub Bil PrvDocs Impl ori` (10035047) and from `CreateVendorInvoice` in `Sub Vend CrInvoice Impl ori` (10035043). Signatures are unchanged. `tools/Test-NoObsolete.ps1` is restored to its content before #191 (no allow-list), so it fails on any Obsolete again.
- Test only: codeunit 95770 `Sub Test Library ori` runs all 14 guarded types it serves through `Dispatcher ori` (`RunsThroughDispatcher`); only Deferral.Release and Analysis.Recalculate stay in the direct case. `SubLineGetLinesTst` keeps the #142, #148 and #143 refusal tests with per-type helper names.

### Security (2026-12-20) - MergeLines needs a licensed caller (#171)

- Codeunit 10035073 `Sub Con Merge Impl ori`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()`, before `AssertVersion1`. `OnRun` and the public `PerformWrite` also start with `AssertIsLicensed()`. A direct call that did not come through `Message Task ori` is refused with "This operation requires a valid license." Licensed callers see no change. `PerformWrite` stays public (backward compatible). No new object IDs.
- Test only: `Subscription.Contract.MergeLines` is added to `RunsThroughDispatcher` in codeunit 95770 `Sub Test Library ori`; codeunit 95710 `Sub Test Lib ori` gets an `Invoke` overload with a processing language (same as #172). The 8 refusal tests in 95720 assert the same text on the dispatcher response (code `BusinessCentralError`, `ConflictingIdentifiers` for different contracts). New: `Scenario_171AC02_UnlicensedDirectCall_IsRefused_EN/_IS` (OnRun, ExecuteBifrostTask, PerformWrite; lines stay open, no new Subscription, no response). The two MergeLines happy-path tests now run through `Dispatcher ori` (AC3).

### Security (2026-12-20) - DeleteDocuments needs a licensed caller (#163)

- Codeunit 10035065 `Sub Bil DelDocs Impl ori`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()`, before `AssertVersion1`, and the public `PerformWrite` (also reached from `OnRun`) starts with it too. `PerformWrite` stays public (AppSource compatibility, AS0022). No new objects.
- Tests: `Sub Bil Undo Tst ori` calls OnRun, `ExecuteBifrostTask` and `PerformWrite` on an unlicensed temporary argument (EN and IS) and checks nothing is deleted; `DeleteDocuments_ReturnsBillingLineToProposal` is the existing positive dispatcher test. The two direct `PerformWrite` calls in `Sub Refusal Tst ori` now go through `Dispatcher ori`.

### Security (2026-12-20) - Usage.Process needs a licensed caller (#160)

- Codeunit 10035054 `Sub Usg Process Impl ori`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()`, before `AssertVersion1`. `PerformWrite` stays public (AppSource compatibility, AS0022) and now also starts with `AssertIsLicensed()`, which covers `OnRun`. A direct call that did not come through `Message Task ori` is refused with "This operation requires a valid license." Licensed callers see no change. No new object IDs.
- Test only: `Run` in codeunit 95770 `Sub Test Library ori` sends `Subscription.Usage.Process` through `Dispatcher ori` (local `RunsThroughDispatcher` list); codeunit 95710 `Sub Test Lib ori` gets an `Invoke` overload with a processing language. The former `asserterror` unknown-step test in 95777 asserts the dispatcher refusal. New tests in 95777: `Scenario_160AC02_UnlicensedDirectCall_IsRefused_EN/_IS`. AC3 is covered by the existing `Connect_ThenProcess_CreatesUsageBilling` in 95713, which sends `Subscription.Usage.Process` through the dispatcher.

### Fixed (2026-12-20) - Subscription.Usage.ImportData requires a licensed caller (#159)

- `Sub Usg Import Impl ori.PerformWrite` (and so OnRun) starts with `Argument.AssertIsLicensed()`; a direct call from another app is refused with the licence error and writes nothing. No new objects.
- Tests: `Scenario_159AC02_UnlicensedDirectCall_IsRefused_EN/_IS`; ImportData tests now run through `Dispatcher ori` (`RunsThroughDispatcher` helper and `Sub Test Lib ori.Invoke` language overload, same shape as PR #174).

### Security (2026-12-20) - Subscription.Renewal.Extend needs a licensed caller (#157)

- Codeunit 10035051 `Sub Ren Extend Impl ori`: `OnRun`, `ExecuteBifrostTask` and the public `PerformWrite` now start with `Argument.AssertIsLicensed()`, so another app can no longer extend a Subscription through them without `Message Task ori`. `PerformWrite` stays public (AppSource compatibility). No new object IDs.
- Tests only: `Run` in codeunit 95770 `Sub Test Library ori` sends `Subscription.Renewal.Extend` through `Dispatcher ori` (new local `RunsThroughDispatcher` list and `AssertRefusal`); `Sub Renewal Tst ori` gains the unlicensed direct-call test in 1033 and 1039.

### Fixed (2026-12-20) - PreviewDocuments refuses unlicensed direct callers (#153, audit bifrost-support#86)

- Codeunit 10035047 `Sub Bil PrvDocs Impl ori` (`Subscription.Billing.PreviewDocuments`): `Argument.AssertIsLicensed()` is now the first statement of `ExecuteBifrostTask` (ahead of `AssertVersion1`), of `OnRun` and of the public `PerformWrite`. `PerformWrite` stays public, not Obsolete (#204) (making it `internal` breaks the AppSource baseline, AppSourceCop AS0022). Another app can no longer read the billing proposal preview without going through `Message Task ori`. Behaviour for licensed callers (Dispatcher, MCP) is unchanged. No docs impact.
- Test codeunit 95709 `Sub Bil PrvDocs SkipTst ori`: the five tests that called `PerformWrite` directly now go through `Dispatcher ori` (Execute, OmitCommit); new tests check that Codeunit.Run, `ExecuteBifrostTask` and `PerformWrite` on an unlicensed temporary argument raise the licence error in 1033 and 1039 (and under O365 Basic + `BIFROST Full ori`) with no answer and an unchanged Billing Line count, and that the type succeeds through the dispatcher. No new object IDs.

### Security (2026-12-20) - CreateProposal needs a licensed caller (#151)

- Codeunit 10035045 `Sub Bil CrProposal Impl ori`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()`, before `AssertVersion1`. `PerformWrite` stays public (AppSource compatibility, AS0022) and now also starts with `AssertIsLicensed()`, which covers `OnRun`. A direct call that did not come through `Message Task ori` is refused with "This operation requires a valid license." Licensed callers see no change. No new object IDs.
- Test only: `Run` in codeunit 95770 `Sub Test Library ori` sends `Subscription.Billing.CreateProposal` through `Dispatcher ori` (local `RunsThroughDispatcher` list; sibling caller-guard PRs add their own lines). Codeunit 95710 gets an `Invoke` overload with a processing language. `Scenario_AC05_CreateProposal_UnknownTemplate_IsRefused` asserts the error code and template on the dispatcher response. New tests in 95775: `Scenario_151AC02_UnlicensedDirectCall_IsRefused_EN/_IS`.

### Security (2026-12-20) - VendorContract.GetLines needs a licensed caller (#148)

- Codeunit 10035042 `Sub Vend GetLines Impl ori`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()`, before `AssertVersion1`. `OnRun` and the public `PerformWrite` also start with `AssertIsLicensed()`. A direct call that did not come through `Message Task ori` is refused with "This operation requires a valid license." Licensed callers see no change. `PerformWrite` stays public (backward compatible). No new object IDs.
- Test only: `Subscription.VendorContract.GetLines` is added to `RunsThroughDispatcher` in codeunit 95770 `Sub Test Library ori`; the dispatcher plumbing (`Invoke` overload with a processing language, `AssertRefusal`) is the same as #171. New: `Scenario_148AC02_UnlicensedDirectCall_IsRefused_EN/_IS` in `SubLineGetLinesTst` (OnRun, ExecuteBifrostTask, PerformWrite; no line attached, no response). The existing `Scenario_AC02_VendorContractGetLines_AttachesOnlySelectedLines` and `..._AttachesAllCandidates` now run through `Dispatcher ori` (AC3, asserts linesAttached).

### Fixed (2026-12-20) - Subscription.Billing.CreateDocuments requires a licensed caller (#152)

- `Sub Bil CrDocs Impl ori` (10035046): `OnRun`, `ExecuteBifrostTask` and `PerformWrite` start with `AssertIsLicensed()` (the guard now runs before `AssertVersion1()`). The released public `CreateDocumentsFromProposal` keeps its signature but refuses with Foundation's licence error (no licensed caller); the work moved to a local procedure that only the guarded `PerformWrite` calls.
- Tests: new codeunit 95781 `Sub CrDocs Guard Tst ori` (all four direct entries, 1033 and 1039, proposal rows, headers, posted invoices and archive unchanged). `Subscription.Billing.CreateDocuments` tests now run through `Dispatcher ori` (`RunsThroughDispatcher`, language-aware `Sub Test Lib ori.Invoke`).
- No new object IDs in the app; test codeunit 95781 is new.

### Security (2026-12-20) - Subscription.Renewal.CreateQuote needs a licensed caller (#158)

- Codeunit 10035052 `Sub Ren CrQuote Impl ori`: `OnRun`, `ExecuteBifrostTask` and the public `PerformWrite` now start with `Argument.AssertIsLicensed()`, so another app can no longer build renewal lines or a renewal sales quote through them without `Message Task ori`. `PerformWrite` stays public (AppSource compatibility). No new app object IDs.
- Tests only: `Run` in codeunit 95770 `Sub Test Library ori` sends `Subscription.Renewal.CreateQuote` through `Dispatcher ori` (new local `RunsThroughDispatcher` list and `AssertRefusal`, same shape as #157); `Sub Test Lib ori.Invoke` gains a language overload so the 1039 renewal oracles still run in Icelandic; `Sub Renewal Tst ori` gains the unlicensed direct-call test in 1033 and 1039, and the `Sub Refusal Tst ori` CreateQuote refusal runs through the dispatcher.
- New test objects: codeunit 95758 `Sub CrQuote Guard Tst ori` (Restrictive; a caller with only `BIFROST Full ori` is refused with the licence error in 1033 and 1039) and permission set 95759 `Sub CrQuoteGd ori`.

### Security (2026-12-20) - Contract.PreviewInvoice needs a licensed caller (#145)

- Codeunit 10035039 `Sub Con PrvInvoice Impl ori`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()`, before `AssertVersion1`. `PerformWrite` stays public (AppSource compatibility, AS0022) and now also starts with `AssertIsLicensed()`, which covers `OnRun`. A direct call that did not come through `Message Task ori` is refused with "This operation requires a valid license." Licensed callers see no change. No new object IDs.
- Test only: `Run` in codeunit 95770 `Sub Test Library ori` sends `Subscription.Contract.PreviewInvoice` through `Dispatcher ori` (local `RunsThroughDispatcher` list, one type per line, shared with the sibling caller-guard issues #142-#172). Codeunit 95710 `Sub Test Lib ori` gets the `Invoke` overload with a processing language (same as #172). The PreviewInvoice refusal block in 95723 `Sub Refusal Tst ori` now goes through the dispatcher with the same code, parameter and value assertions. New tests in 95774 `Sub Invoice Tst ori`: `Scenario_145AC02_UnlicensedDirectCall_IsRefused_EN/_IS`; `Scenario_AC04_ContractPreviewInvoice_LeavesNothingBehind` also asserts status Success (AC3).

### Fixed (2026-12-20) - Contract.CreateInvoice refuses an unlicensed direct caller (#144, bifrost-support#86)

- `Sub Con CrInvoice Impl ori` (10035038): `Argument.AssertIsLicensed()` is now the first statement of `ExecuteBifrostTask` (before `AssertVersion1`), the public `PerformWrite` and `OnRun`, so another app cannot bill a contract without a licensed caller.
- Tests: new codeunit 95797 `Sub CrInvoice Guard Tst ori` (unlicensed OnRun, ExecuteBifrostTask and PerformWrite in 1033 and 1039; no sales document or billing line written). `Sub Test Library ori`.Run now sends CreateInvoice through `Dispatcher ori`, so the existing CreateInvoice tests are the licensed path.

### Security (2026-12-20) - vendor CreateInvoice caller guard (#149)

- `Sub Vend CrInvoice Impl ori`: `ExecuteBifrostTask`, `PerformWrite` and `OnRun` now call `AssertIsLicensed` first. The work moved to the internal `CreateInvoiceForArgument`, which is guarded too.
- Public `CreateVendorInvoice(...)` keeps its signature and is not Obsolete (#204); direct calls are now refused with the licence error before any read or write. Use `Subscription.VendorContract.CreateInvoice` through the Bifröst dispatcher. Licensed dispatcher callers behave as before.
- Test codeunit 95790 `Sub 149 Guard Tst ori` and test-only permission set 95791 `Sub 149 Test ori` (1033/1039, empty input, restricted role; state unchanged). `Sub Test Library ori.Run` routes this type through the dispatcher. No new user-facing text; no docs impact.

### Security (2026-12-20) - Line.Create needs a licensed caller (#142)

- Codeunit 10035036 `Sub Line Create Impl ori`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()`, before `AssertVersion1`. `PerformWrite` stays public (AppSource compatibility, AS0022) and now also starts with `AssertIsLicensed()`, which covers `OnRun`.
- Test only: `Run` in codeunit 95770 `Sub Test Library ori` sends `Subscription.Line.Create` through `Dispatcher ori` (local `RunsThroughDispatcher` list). New tests `Scenario_142AC02_UnlicensedDirectCall_IsRefused_EN/_IS` in codeunit 95773. No new objects.

### Security (2026-12-20) - vendor PreviewInvoice caller guard (#150)

- `Sub Vend PrvInv Impl ori`: `ExecuteBifrostTask` (licence check now before the version check), the public `PerformWrite` and `OnRun` call `AssertIsLicensed` first. Public API unchanged; licensed dispatcher callers behave as before.
- Test codeunit 95750 `Sub 150 Guard Tst ori` and test-only permission set 95751 `Sub 150 Test ori` (1033/1039, empty input, restricted role; state unchanged). `Sub Test Library ori.Run` routes this type through the dispatcher, so the existing `Scenario_AC04_VendorContractPreviewInvoice_LeavesNothingBehind` is the positive dispatcher test. No new user-facing text; no docs impact.

### Security (2026-12-20) - Contract.GetLines needs a licensed caller (#143)

- Codeunit 10035037 `Sub Con GetLines Impl ori`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()`, before `AssertVersion1`. `OnRun` and the public `PerformWrite` also start with `AssertIsLicensed()`. A direct call that did not come through `Message Task ori` is refused with "This operation requires a valid license." Licensed callers see no change. `PerformWrite` stays public (backward compatible). No new object IDs.
- Test only: `Subscription.Contract.GetLines` is added to `RunsThroughDispatcher` in codeunit 95770 `Sub Test Library ori` (all fixtures and `SubRefusalTst` now reach it through `Dispatcher ori`). New in `SubLineGetLinesTst`: `Scenario_143AC02_UnlicensedDirectCall_IsRefused_EN/_IS` (OnRun, ExecuteBifrostTask, PerformWrite; nothing attached, no response) and `Scenario_143AC03_DispatcherGetLines_AttachesLine`. No new user-facing text or docs impact.

### Fixed (2026-12-20) - require a licensed caller for Subscription.PriceUpdate.CreateProposal (#155)

- `Sub PU CrProposal Impl ori` (10035049) now checks the licensed caller first in OnRun, ExecuteBifrostTask (before the version check) and the released public PerformWrite procedure. PerformWrite stays public (AppSource compatibility, AS0022).
- Test only: codeunit 95742 `Sub PU Proposal Tst ori` gains `CreateProposal_UnlicensedDirectCall_IsRefused_EN`/`_IS`. Each calls OnRun, ExecuteBifrostTask and PerformWrite directly on an unlicensed temporary argument and checks the licence error (1033/1039), no new Contract Price Update Line and no response content. Licensed dispatcher coverage stays in `CreateProposal_Response_ReportsCreatedLinesAndDates`. No new object IDs, no new user-facing text, no docs impact.
### Fixed (2026-12-20) - Subscription.Contract.UpdateLineDates refuses unlicensed direct callers (#146)

- `OnRun` and the public `PerformWrite` of codeunit 10035040 "Sub Con UpdDates Impl ori" now start with `AssertIsLicensed`, and `ExecuteBifrostTask` checks the licence before the version. Existing tests already go through the dispatcher (AC3/AC4). Tests: `Scenario_146AC02_UnlicensedDirectCall_IsRefused_EN/_IS` (1033 and 1039). No new objects.
### Security (2026-12-20) - PriceUpdate.Perform needs a licensed caller (#156)

- Codeunit 10035050 `Sub PU Perform Impl ori`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()`, before `AssertVersion1`. `PerformWrite` stays public (AppSource compatibility, AS0022) and now also starts with the guard, as does `OnRun`.
- Test only: codeunit 95743 `Sub PU Perform Tst ori` calls OnRun, `ExecuteBifrostTask` and `PerformWrite` on an unlicensed temporary argument in 1033 and 1039 and checks nothing is written. The positive dispatcher tests (`Perform_LineBilledUpToTheUpdate_UpdatesSubscriptionLineAndArchives`, `Perform_CommittingRun_KeepsAFailedLineAndAnswersError`) already cover the licensed path. No new object IDs.
### Fixed (2026-12-20) - Subscription.Usage.DisconnectSubscription requires a licensed caller (#165)

- `Argument.AssertIsLicensed()` is now the first statement of `ExecuteBifrostTask`, `OnRun` and the public `PerformWrite` of codeunit 10035067 "Sub Usg Disconnect Impl ori". No new objects. Tests: unlicensed direct-call refusal (EN/IS), OmitCommit positive run; refusal tests use the dispatcher.
### Security (2026-12-20) - vendor invoice caller guard (#166)

- `Subscription.VendorContract.AddLinesToInvoice` requires a licensed dispatcher caller before version checks, request parsing or writes through `ExecuteBifrostTask`, `PerformWrite` and `OnRun`. Licensed callers retain the same public API and behaviour. The existing structured-refusal regression now invokes the public dispatcher.
- Test codeunit 95766 `Sub 166 Guard Tst ori` checks all three direct paths in 1033/1039 with valid, empty and unsupported-version input, including the restricted Bifrost role, and verifies unchanged invoice, subscription and billing state. Test-only permission set 95765 `Sub 166 Test ori` grants execution. Existing `AddLinesToInvoice_DueVendorLine_PersistsBilling` retains dispatcher success coverage. No new product object IDs or user-facing text; no docs impact.
### Fixed (2026-12-20) - Subscription.Usage.ConnectSubscriptions refuses callers that bypass the dispatcher (#164, bifrost-support#86)

`Argument.AssertIsLicensed()` is now the first statement of `ExecuteBifrostTask`, `OnRun` and `PerformWrite` in codeunit 10035066 "Sub Usg Connect Impl ori"; `PerformWrite` stays public for AppSource compatibility (AppSourceCop AS0022) and refuses an unlicensed argument itself. New test `Connect_DirectImplWithoutLicensedCaller_IsRefusedAndConnectsNothing`. No new objects.

### Fixed (2026-12-20) - require a licensed caller for contract line removal (#169)

- `Sub Con RemoveLine Impl ori` now checks the licensed caller first in OnRun, ExecuteBifrostTask and the released public PerformWrite procedure. The public API stays compatible.
- New test objects: codeunit 95768 `Sub RemoveLine Guard Tst ori` and permission set 95767 `Sub Guard Test ori`. Tests cover all three unlicensed entry points without deleting, detaching or responding, a restricted caller, and licensed dispatcher removal with OmitCommit=true. Existing dispatcher coverage retains OmitCommit=false. No new user-facing text or docs impact.

### Fixed (2026-12-20) - Subscription.PriceUpdate.SetTemplateFilter refuses unlicensed direct callers (#154)

- `OnRun` and the public `PerformWrite` of codeunit 10035048 "Sub PU SetFilter Impl ori" now start with `AssertIsLicensed`, and `ExecuteBifrostTask` checks the licence before the version. The released public `PerformWrite` signature is Obsolete Pending; current entry points use a private write method, and the compatibility wrapper retains the licensed-caller refusal. Tests: `Scenario_154AC02_UnlicensedDirectCall_IsRefused_EN/_IS` (1033 and 1039). No new objects.
### Fixed (2026-12-20) - RemoveItemAssignment refuses unlicensed direct callers (#170, audit bifrost-support#86)

- Codeunit 10035072 `Sub Pkg RemoveItem Impl ori` (`Subscription.Package.RemoveItemAssignment`): `Argument.AssertIsLicensed()` is now the first statement of `ExecuteBifrostTask` (ahead of `AssertVersion1`), and `OnRun` and the public `PerformWrite` start with `Argument.AssertIsLicensed()`. `PerformWrite` stays public: making it `internal` breaks the AppSource baseline (AppSourceCop AS0022). Another app can no longer delete an item's package assignment without going through `Message Task ori`. Behaviour for licensed callers (Dispatcher, MCP) is unchanged. No docs impact.
- New test codeunit 95769 `Sub RemoveItem Guard Tst ori`: Codeunit.Run, `ExecuteBifrostTask` and `PerformWrite` on an unlicensed temporary `Message Argument ori` raise the licence error in 1033 and 1039 (and under O365 Basic + `BIFROST Full ori`) and leave the seeded assignment in place. The licensed dispatcher path stays covered by `RemoveItemAssignment_RemovesAndRefusesUnknown` in 95715.

### Fixed (2026-12-20) - ClearProposal refuses an unlicensed direct caller (#162, bifrost-support#86)

- `Sub Bil ClrProposal Impl ori` (10035061): `Argument.AssertIsLicensed()` is now the first statement of `ExecuteBifrostTask`, the public `PerformWrite` and `OnRun`, so another app cannot clear billing proposal lines without a licensed caller.
- Tests: new codeunit 95786 `Sub ClrProposal Guard Tst ori` (unlicensed OnRun, ExecuteBifrostTask and PerformWrite in 1033 and 1039; licensed dispatcher path). The two direct `PerformWrite` refusals in `Sub Refusal Tst ori` now run through `Dispatcher ori`.
### Fixed (2026-12-20) - require a licensed caller for Subscription.Contract.UpdateExchangeRates (#147)

- `Sub Con UpdFCY Impl ori` now checks the licensed caller first in OnRun, ExecuteBifrostTask (before the version check) and the released public PerformWrite procedure. PerformWrite stays public so the released API is unchanged (AppSource compatibility); direct callers now receive the licence error before anything is read or written.
- New test objects: codeunit 95795 `Sub UpdFCY Guard Tst ori` and permission set 95796 `Sub FCY Guard ori`, covering the three unlicensed entry points, a restricted caller and licensed dispatcher recalculation in 1033 and 1039. `Sub Refusal Tst ori` now reaches the zero-factor refusal through the dispatcher instead of calling PerformWrite directly.
### Fixed (2026-12-20) - Subscription.Import.CreateContracts refuses callers that bypass the dispatcher (#161, bifrost-support#86)

`Argument.AssertIsLicensed()` is now the first statement of `ExecuteBifrostTask`, `OnRun` and `PerformWrite` in codeunit 10035057 "Sub Imp CrContr Impl ori"; `PerformWrite` stays public as in release 28.0.4 (AppSourceCop AS0022; ruling 20.12.2026 replaces clarification answer 2). New tests `Import_DirectImplWithoutLicensedCaller_IsRefusedAndChangesNothing` (now also a direct `PerformWrite` call, 1033 and 1039) and `Import_ThroughDispatcher_Succeeds`; existing scenarios now run through the dispatcher. No new objects.
### Fixed (2026-12-20) - Subscription.Usage.DeleteData needs a licensed caller (#167)

- Codeunit 10035069 `Sub Usg DelData Impl ori`: `Argument.AssertIsLicensed()` is now the first statement of `ExecuteBifrostTask` (ahead of `AssertVersion1`), of `OnRun` and of the public `PerformWrite`, so another app can no longer delete usage import data by calling `PerformWrite` or `Codeunit.Run` directly. `PerformWrite` stays public (AppSource backward compatibility); calls through `Dispatcher ori` are unchanged (bifrost-support#86).
- Tests: codeunit 95716 `Sub Usg DelData Tst ori` gets `DeleteData_UnlicensedPerformWrite_IsRefusedAndDeletesNothing` and `DeleteData_UnlicensedCodeunitRun_IsRefusedAndDeletesNothing`. The licensed dispatcher path stays covered by `DeleteData_ResetLines_DeletesProcessedDataAndKeepsImport` and `DeleteData_DeleteImport_DeletesImport`. No new object IDs.
### Security (2026-12-20) - PostDocuments needs a licensed caller (#172)

- Codeunit 10035085 `Sub Bil PostDocs Impl ori`: `ExecuteBifrostTask` now starts with `Argument.AssertIsLicensed()`, before `AssertVersion1`. `PerformWrite` stays public (AppSource compatibility, AS0022) and now also starts with `AssertIsLicensed()`, which covers `OnRun`. A direct call that did not come through `Message Task ori` is refused with "This operation requires a valid license." Licensed callers see no change. No new object IDs.
- Test only: `Run` in codeunit 95770 `Sub Test Library ori` sends `Subscription.Billing.PostDocuments` through `Dispatcher ori`, using the new local `RunsThroughDispatcher` list (one type per line; the sibling caller-guard issues #142-#171 add their own lines). Codeunit 95710 `Sub Test Lib ori` gets an `Invoke` overload with a processing language, so 1039 tests get Icelandic answers. Former `asserterror` PostDocuments tests in 95718 and 95727 now assert the same error code and text on the dispatcher response. New tests in 95718: `Scenario_172AC02_UnlicensedDirectCall_IsRefused_EN/_IS` (OnRun, ExecuteBifrostTask and PerformWrite on an unlicensed argument, nothing posted) and `Scenario_172AC03_Dispatcher_PostsBillingInvoice`.
### Fixed (2026-12-20) - Subscription.Billing.SetTemplateFilter refuses unlicensed direct callers (#168)

- `OnRun` and the public `PerformWrite` of codeunit 10035070 "Sub Bil SetFilter Impl ori" now start with `AssertIsLicensed`, and `ExecuteBifrostTask` checks the licence before the version. Tests: `Scenario_168AC02_UnlicensedDirectCall_IsRefused_EN/_IS` (1033 and 1039). No new objects.

### Changed (2026-12-16) - release TestApps asset is the Tests app (#139)

- CI only: Create release points the TestApps asset at the same-run `TestTestApps` artifact, which is the Tests app, instead of the Test-mode product app. The run stops before Create release when that artifact is missing, expired, or the lookup fails. Asset names stay `…-TestApps-<repoVersion build>`. No AL object, message type, page or documentation change. No new object IDs. `repoVersion` stays 1.0.5.

### Changed (2026-12-15) - Setup action in the Bifröst menu bar (#135, core#1878)

- Page extension 10035089 `Bifrost SubBil Setup ori` adds the promoted `actionref` `SubBilSetup_Promoted` for `SubBilSetup` to the `Category_Setup` group of the Bifröst page, so "Set up Subscription Billing" shows under **Setup** in the menu bar (is-IS: Uppsetning) as well as in the overflow menu. The action keeps its name, caption, tooltip and target page; no `Visible` or permission condition is added or removed.
- The `Bifrost Foundation` dependency in `app/app.json` and `test/app.json` is raised from 28.0.22.0 to 28.0.26.0 (the version that groups the Bifröst page actions, core#1878). The BC, platform and runtime floors are unchanged. `.AL-Go/settings.json` takes Foundation from the latest build of core `main` (Architect CI confirmation of 25.12.2026). No new object IDs.

## [28.0.4.81] - 2026-12-14 (AppSource submission 28.0.4.81, GitHub release 28.0.4 from main 63c56849)

### Fixed (2026-12-16) - bilingual test assertions (#138)

- Test only: eight existing codeunits now check refusal-specific locked English/Icelandic expectations in the active language. Filter fixtures use field names and independently specified complete readable responses, preserving numeric stored views, literal Field3 values, and untouched Blobs. Subscription and line filters run in separate fixtures (325 tests total). No product behaviour or documentation impact; no new object IDs.

### Fixed (2026-12-13) - posting tests no longer share document numbers with tenant leftovers (#132)

- Test only: the billing-document fixtures of codeunit 95718 `Sub PostDocs Tst ori` call the new `UseOwnDocumentNos` in codeunit 95770 `Sub Test Library ori`. It gives the test its own number series, each with a GUID-derived prefix, for sales and purchase invoices and credit memos, their posted numbers and customer and vendor contract numbers. The test's invoices can then no longer reuse a number that a Billing Line, Purchase Line or contract reference left by earlier suites still carries. Before this, Foundation 28.0.24 release gate 5 on a shared tenant failed with "The Vendor Subscription Contract does not exist ... GU00000003" (core#1840). The changes roll back with the test.
- New regression test `Scenario_132_OrphanBillingLineOnTenantNumber_DoesNotBreakVendorPosting` in 95718. It plants an orphan vendor Billing Line on the company's next purchase invoice number, pointing at a missing contract, and then bills and posts its own invoice. No app change, no new object IDs.

### Changed (2026-12-12) - Runtime Package skips unsupported BC majors (#130, core#1832)

- CI only: `.github/workflows/RuntimePackage.yaml` is synced from core `main` at 19d3bfc1c7e25133bdf12ae57bc8cb47ff76cf4b (blob 085327b7f69f, implemented in core by #1833), so a matrix BC major below `app.json` `application` is skipped with a step-summary line instead of failing the job. The workflow file is pushed by the gated host push under the Architect CI confirmation of 12.12.2026; `tools/New-BifrostRuntimePackage.ps1` already matches core and is unchanged.

### Fixed (2026-12-11) - undo test no longer depends on tenant customer data (#128)

- Test only: `DeleteDocuments_ReturnsBillingLineToProposal` in codeunit 95712 `Sub Bil Undo Tst ori` creates its own customer through `Library - Sales` with a blank Location Code instead of taking the first unblocked customer, so it passes on tenants whose customers carry a default Location Code missing from Location. Assertions unchanged. No app change, no new object IDs.

### Fixed (2026-12-10) - bounded Alpaca readiness wait (#126, iceland#393)

- CI only: the Alpaca v2.11 container wait no longer hangs when the Test job reconnects to the container Default already started. A live app-info answer skips the replayed log, which never contains `Ready for connections!`. Otherwise Test fails after 10 minutes (5 with no new log line) and Default after 20 minutes (10 with no new log line), with a clear message. Port of iceland#394 (`tools/SharedAlpacaContainer.ps1`, fixture `tools/fixtures/alpaca-v2.11/Wait-AlpacaContainerReady.psm1`, pipeline tests). No AL, message type, page or docs change. No new object IDs.
### Fixed (2026-12-10) - UpdateLineDates help names the human route (#124)

- The help of `Subscription.Contract.UpdateLineDates` no longer names Force Field Access. The description, selection text, contract error, workflow and precondition name the human route: an administrator grants the needed field access or a guard exception, or makes the change in Business Central. Setup Mode may be used. en-US and is-IS (XLF) updated together. The PermissionDenied next step is unchanged and still names a Business Central administrator and the Job Queue Entries page. The error and expected text no longer name the permission set. The permission check and behaviour are unchanged. No new object IDs.
- Language policy clarified by Gunnar's 2026-12-11 ruling: catalogue descriptions, selection text, keywords and runtime refusals/nextStep are translated; developer help chapters remain English at every LCID. The three help-only Labels are Locked. Tests now call public `Help.Implementation.Get` in 1033 and 1039 to check catalogue language, English chapters and the absence of force advice.
- Public help tests check every operation section while excluding Foundation’s shared `conventions` chapter. Its “do not use force” prohibition no longer causes a false failure; regressions retain rejection of force advice in the operation’s own help.
- Test codeunit 95734 `Sub Never Force Tst ori` asserts that this operation's help, in 1033 and 1039, contains neither Force Field Access nor force as an instruction. Other help, nextStep and error texts in the app: none named it.

### Changed (2026-12-08) - never suggest Force (#118, core#1764)

- The `PermissionDenied` refusal of `Subscription.Contract.UpdateLineDates` and its contract errors entry now send the caller to a Business Central administrator who runs or schedules the update from the Job Queue Entries page, instead of asking for the Force Field Access permission set. The requirement stays stated as a fact; behaviour and permissions are unchanged. is-IS Label Comment and XLF updated together.
- New test codeunit 95734 `Sub Never Force Tst ori`: refusal in 1033 and 1039, nothing queued, and a guard that no contract text of any type suggests force or obtaining Force Field Access.

### Added (2026-12-07) - app setup status (#115)

- `Help.Apps.Get` reports company-local Subscription Billing number-series readiness, the setup page and the next read operation in English and Icelandic. New codeunit 10035090 `Sub App Status ori`; new test codeunit 95733 `Sub 115 Status Tst ori`.
- Foundation dependency floor raised to 28.0.22.0 in the app and test app; Business Central application, platform and runtime floors are unchanged.

### Added (2026-12-01) - Bifröst page Related link (#112)

- Page extension 10035089 `Bifrost SubBil Setup ori` adds **Set up Subscription Billing** (is-IS: Setja upp áskriftareikningagerð) to the Related menu of Foundation's Bifröst page, right after **Bifrost Setup**; it opens the `SubBil Setup Wizard ori` page. English and Icelandic caption, ToolTip and XLF. Bifrost Foundation dependency floor raised to 28.0.20.0 in app and test app. New tests: codeunit 95779 `Sub Bifrost Related Tst ori`.

- Released 28.0.3.71 to AppSource on 2026-11-22 (submission 1152921505800031351, go-live): the effect-fix release (#107, only posting is irreversible). Entries below this line that predate it are included in that release unless a later version heading says otherwise.

### Changed (2026-11-26) - application minimum (#110)

- Requires Business Central 28.2 or later (was 28.3): `application` and the Microsoft Subscription Billing dependency are 28.2.0.0 in the app and the test app (Gunnar's exception to the 28.0 rule). The floor is set by 28.2 APIs: `"Billing Proposal".CreateBillingProposalForPurchaseHeader` and `CreatePurchaseLines` (internal before 28.2), `"Extend Sub. Contract Mgt.".ExtendContract`/`SetHideDialog`, `"Sub. Contracts Item Management".CalculateDirectUnitCost`, the `"Subscription Line Archive"` fields `Usage Based Billing`, `Usage Based Pricing` and `Pricing Unit Cost Surcharge %`, and the `"Usage Data Processing"` interface. No feature dropped and nothing copied.
- The Business Central floor in `.claude/CLAUDE.md`, the README dependency table and the Partner Center listing text (`app/docs/appsource/listing/README.md`, `description.md`, `description.html`) now says 28.2 instead of 28.3 (review note on PR #111).

## Earlier changes (28.0.1 to 28.0.3, released 25.10, 20.11 and 22.11.2026; not folded at the time)

### Fixed (2026-11-21) - confirmation setup help (#107, PR #108 amend)

- Restores the existing "Require Confirmation for Irreversible Messages" setting name in English expectedCount help and its XLF source. The posting-type help test now pins the setting caption. Write counters remain available for compatibility and explain why Foundation does not gate write effects through them.

### Fixed (2026-11-21) - only posting is irreversible (#107)

- Only posting-capable Subscription Billing types are irreversible (#107): sixteen non-posting operations now declare write, accept and ignore legacy expectedCount, and execute without irreversible confirmation. PostDocuments, Deferral.Release and CreateDocuments retain confirmation. Updated English/Icelandic help and regression tests. Existing objects only; no object IDs added.

### Fixed (2026-11-20) - help names the real parameters, integer hint, description language (#102)

- The errors chapter of `Subscription.Renewal.CreateQuote` now names `contractLineNos`, and that of `Subscription.Usage.ConnectSubscriptions` names `entryNos`, instead of `subscriptionLineEntryNos`. The types that read `subscriptionLineEntryNos` keep that name.
- An integer parameter that is not a whole number is refused with "The parameter '%1' is not a valid whole number. Use digits only, for example 1234." (new label `InvalidIntegerErr` in 10035058 `Sub Helper ori`, is-IS translated). Decimal parameters keep the decimal-point hint. The integer error in the contract says the same.
- New test codeunit 95732 `Sub Help Names Tst ori`: parameter names in both errors chapters (plus GetLines as the edge case), the integer refusal in 1033 and 1039, the decimal hint unchanged, and the catalogue description of both types following lcid 1033 from an Icelandic session and lcid 1039 from an English one. No product object ID added.

### Added (2026-11-20) - Subscription Billing operations follow the company number series (#98)

- The 33 `Subscription.*` message types are enabled in a company only when Subscription Contract Setup has at least one of `Subscription Header No.`, `Cust. Sub. Contract Nos.` or `Vend. Sub. Contract Nos.` set. The setup record Microsoft creates on install does not enable them while those three are blank. Each call reads the setup again, so a change shows up without a restart. The read does not create or change setup.
- `Subscription.Billing.PostDocuments` (10035085) keeps its posting permission check as well.
- New codeunit 10035088 `Sub Configured ori`. Tests 95725 cover a blank setup, a missing setup record, each series on its own, clearing the last series in the same session, an empty company name, and two companies. The setup article and the assisted setup wizard say when the operations appear, in English and Icelandic.
- A caller who cannot read Subscription Contract Setup is treated as not configured, so discovery does not throw and the Bifrost permission sets do not gain that Microsoft table.

### Fixed (2026-11-17) - Subscription.PriceUpdate.Perform carries the expectedCount marker (#95, core #1378)

- `effect.changes` and the `expectedCount` parameter of `Subscription.PriceUpdate.Perform` now contain `expectedCount counts Contract Price Update Lines`, the marker the core#1378 allow-list checks. The type stays `irreversible`. Contract chapters stay English in 1033 and 1039, so the English marker applies to both.
- Test `Perform_Help_DefinesWhatExpectedCountCounts` (95743) now fails when either place omits the marker, in 1033 and 1039. No object ID added.

### Fixed (2026-11-16) - effects and confirmation counts (#93)

- `Subscription.Contract.RemoveLine` and `Subscription.Package.RemoveItemAssignment` are irreversible deletions and now require confirmation when the company setting is enabled. Explicit counts remain checked when the setting is off.
- Eighteen audited types define their count unit, the non-writing confirmation preview and the Orchestrator `@preview` Max Count requirement in `effect.changes` and `expectedCount`. The labels include is-IS translations. Foundation continues to render contract chapters in English in either session language; localized confirmation summaries use the caller's language.
- Six existing implementation codeunits now supply read-only counters: 10035040 (Subscription Headers scanned by term-date processing; zero for an already pending job), 10035055 (due unreleased deferrals), 10035057 (distinct staging rows selected by the requested import stages), 10035061 (selected billing proposal lines), 10035065 (distinct documents referenced by selected billing lines), and 10035085 (requested posting entries). Valid subject-less requests and contract/document alternatives no longer bypass confirmation.
- Adds test codeunit 95731 `Sub Effect Count Tst ori` for bilingual help, deletion preview/confirmation, explicit mismatches and invalid counts, selection boundaries, distinct document/staging counts and no-write previews. Existing business-effect tests retain their assertions and obtain changed counts through the preview protocol. No product object ID was added.
- Import confirmation help describes a staged subscription line without exposing the internal table name; the count unit is unchanged.

### Fixed (2026-11-15) - Subscription.PriceUpdate.Perform says what expectedCount counts (#91, core #1365)

- `Subscription.PriceUpdate.Perform` stays `irreversible`, and now states its count: the Contract Price Update Lines the call would perform (within the template or subject when one is given, otherwise every template's lines). `effect.changes` and a declared `expectedCount` parameter say so, and that the same request sent without `expectedCount` returns the number as `expected` without a side effect (chapters stay English).
- New codeunit 10035087 `Sub PU Perform Confirm ori` implements Foundation's `Msg Confirm ori` for the type. Foundation's default counter counted one named template, and a call that named none performed every line with no confirmation. No update lock is taken, because a lock opens a write transaction that the committing path (`Codeunit.Run` per line) refuses.
- Foundation dependency raised to 28.0.11.0 (app and tests), the version that carries the confirmation gate this relies on.
- Tests (95743): the count is the number of lines (mismatch refuses, nothing performed), no template counts every template's lines, an unknown template is still refused by name, and the help defines the count in 1033 and 1039. is-IS translations in sync.
- Other irreversible Subscription Billing types still use Foundation's single-subject count; they are outside #91.

### Fixed (2026-11-04) - refusal text slips (#78)

- Refusal messages: final full stops on date-format refusals, English-only 'Customer or Vendor', and both accepted parameters named (#78).
- 95723 exercises the direct partner reader and ClearProposal/DeleteDocuments/DisconnectSubscription recovery text, plus their preflight alternatives, in English and Icelandic (#78, PR86 review).
- Retain #75's type-specific validation phases and all alternative keys while routing value refusals through the single-stop formatter (10035058; PR86 amendment).
### Fixed (2026-11-02) - irreversible confirmation on the CI Foundation (#63)

- Test dispatchers `Sub Test Lib ori` (95710) and `Sub PU Test Lib ori` (95740) repeat one call when Foundation answers `ConfirmationRequired`. The repeat sends the preview `expected` value as `expectedCount` and leaves a caller-supplied count unchanged. Business success and refusal assertions stay the same. Foundation 28.0.11 enables this gate by default; 28.0.10 did not ask.

### Fixed (2026-10-27) - analysis partner ambiguity (#63)

- `Sub Ana Recalc Impl ori` (10035056) refuses a number shared by customer and vendor contracts with `AmbiguousRecord` before writes. A unique number filters the report and both counts by partner as well as contract number. `Sub Data Safety Tst ori` (95722) covers both languages using independent inserted headers (Microsoft forbids renaming vendor contracts). Fresh C fixture families isolate the final-candidate live checks. Live MCP exposed this collision; the original failed evidence remains retained. No new request parameter is added.

### Added (2026-10-26) - explicit live MCP fixture seed (#63)

- Test-only table/page `Sub MCP Fixture ori` (95728) and codeunit `Sub MCP Seed ori` (95730) create independent owned fixture families for both languages through the existing test library. Main keeps codeunit `Sub LicAdm Setup Tst ori` at 95728; the seed codeunit moved so the two codeunits no longer share one ID. The explicit Web Client seed action resets record variables between independent subscriptions and refuses replay and runs only in CRONUS; it is never an installer, message type, consent, licence or write-guard override. Actual acceptance calls still run over the shipping MCP path. Final owned-container deletion removes all seeded business and fixture state.

### Fixed (2026-10-23) - scoped operations and recoverable failures (#63)

- `Sub Ana Recalc Impl ori` (10035056) limits both analysis writes and response counts to `contractNo`, and refuses unknown contracts before any write. The standard report runs with the contract in a separate filter group so its own nonblank filter cannot replace it.
- `Sub Vend AddToInv Impl ori` (10035068) refuses a contract for another invoice vendor with `ConflictingIdentifiers`, checks unknown contracts, and excludes text lines from `linesAdded`.
- `Sub Ren CrQuote Impl ori` (10035052) matches Microsoft's contract renewal selection: open item/account lines, no planned subscription line, and an end date. Closed lines from a prior merge are excluded.
- `Sub Usg Import Impl ori` (10035053) retains the committed import and file on processing failure and returns `usageDataImportEntryNo`, `importRetained` and deletion/retry guidance. `Sub Usg Process Impl ori` (10035054) reports Error when its own imported or billing lines are in Error, even if the header says None.
- `Sub Bil PostDocs Impl ori` (10035085) returns posted, failed and not-attempted documents after a posting failure. Earlier posted documents remain posted.
- Native regressions in `Sub Data Safety Tst ori` (95722), `Sub Renewal Tst ori` (95776), `Sub PostDocs Tst ori` (95718) and the vendor invoice test cover these boundaries in 1033 and 1039.

- Shared response/help contract `Sub Contract Parts ori` (10035075) and existing should-have regressions `Sub ShouldHave Tst ori` (95715) are updated with the data-safety changes.

### Changed (2026-11-06) - renewal quote help (#64)

- `Sub Contract Parts ori`: the workflow text of Subscription.Renewal.CreateQuote now says that dates inside the quote text follow the Business Central session's regional settings (Microsoft builds the text; accepted as a Microsoft-side limitation by Claude Code, #64 item 7).

### Fixed

- #88: make the refusal empty-filter fixture unique and explicitly cleaned up (95723), and make fixed price-update filter fixtures repeatable with owned cleanup (95708). Audit other test fixtures for repeated-run collisions.

### Fixed (2026-11-04) - contract parameter keys per message type (#75)

- `Sub Helper ori` (10035058) splits the shared request preflight into ordered phases (`CollectParameterProblems`, `CollectSubjectProblems`, `CollectSelectionProblems`, `FinishValidation`). The shared phases read only the keys the calling type's contract declares. Type-specific rules no longer run from a `TypeName` switch inside the shared code, so a type no longer reads keys (`contentBase64`, `content`, `documents`, `customerContractNo`, `vendorContractNo`, `billingTemplateCode`, `contractNo`, `documentNo`, `subscriptionLineEntryNo`, `usageDataSubscriptionEntryNo`) that only another type declares. The shared preflight therefore no longer decodes `contentBase64` for a type that does not declare it. Callers through the Foundation envelope see no change: Foundation already refuses an undeclared key with `UnknownParameter` before the app runs (checked live over MCP in 1033/1039).
- The six types with rules of their own run them from their own `ValidateRequest`, in the same order as before: `Sub Ren Extend Impl ori` (10035051), `Sub Bil ClrProposal Impl ori` (10035061), `Sub Bil DelDocs Impl ori` (10035065) and `Sub Usg Disconnect Impl ori` (10035067) for the alternative-key choice, `Sub Bil PostDocs Impl ori` (10035085) for the nested documents, and `Sub Usg Import Impl ori` (10035053) for content/contentBase64.
- The unmodified `tools/Test-ContractParameterKeys.ps1` goes from 302 read-not-declared findings on main 5946dc3 to 0, with an empty allow-list. The guard was not changed.
- `Sub Refusal Tst ori` (95723) runs each type's own preflight. New regressions cover an undeclared `contentBase64` on `Subscription.Contract.GetLines` and the missing ImportData content in 1033/1039.

### Fixed (2026-11-02) - current Foundation test confirmations (#69 CI)

- Shared test helpers `Sub Test Lib ori` (95710) and `Sub PU Test Lib ori` (95740) supply Foundation 28.0.11's explicit single-subject `expectedCount` for the eight irreversible fixture operations. Existing caller confirmations and all business-effect/refusal assertions are preserved; older Foundation versions receive the unchanged request.

### Fixed (2026-11-02) - setup wizard delegation (#69)

- `SubBil Setup Wizard ori` (10035035) delegates the HTTP setup permission check and Foundation navigation to `SubBil Wizard Mgt ori` (10035062), retaining the administrator guidance and read-only HTTP status refresh.

### Fixed (2026-10-26) - wizard context help (#69)

- `app/app.json` uses the page-help URL for setup wizard 10035035 and operations host 10035036. English and Icelandic `subscription-billing-setup.md` handoff content is included under `app/docs/help/`; publication in the documentation repository remains a separate dependency.

### Fixed (2026-10-26) - setup wizard test page lifecycle (#69)

- `SubBil Setup Wizard Tests` (95721) leaves modal-page closure to the test framework and asserts that the operations host displays installed message types. The full-suite regression no longer closes the same modal page twice.

### Added (2026-10-23) - Subscription Billing assisted setup (#69)

- Pages `SubBil Setup Wizard ori` (10035035) and `SubBil Operations ori` (10035036), registration codeunit `SubBil Wizard Reg. ori` (10035035) and management codeunit `SubBil Wizard Mgt ori` (10035062): four steps introduce subscription operations, read this app's HTTP status, open Foundation for HTTP enablement, and explain the two assignable permission sets. The wizard never writes HTTP settings or assigns access; only explicit Finish completes Assisted Setup.
- Full/read permission coverage, English and Icelandic wizard text, README setup guidance and codeunit `SubBil Setup Wizard Tests` (95721) cover registration, status, navigation, cancellation and completion.

- Permission-set objects updated for both pages and management codeunits: `BIFROST SubBil ori` (10035062) and `BIFROST SubBRead ori` (10035064).

### Fixed (2026-10-27) - refusal review follow-ups (#62)

- 10035058 distinguishes nested missing values, wrong shapes and overlong scalars, avoids doubled expected-text punctuation, collects zero-valued missing selections with other request problems, derives template bounds from the field and translates nested JSON/partner/entry-array expectations.
- 95723 asserts exact expected values and missing/shape/length codes in both languages, including zero-selection aggregation. PR70 retains its runtime posting-name integration dependency.

### Fixed (2026-10-26) - refusal context review amendments (#62)

- 10035058 guards an unknown enum ordinal before list access, uses consistent InvalidParameterFormat for overlong identifiers with identifier-derived bounds, and gives nested shape/length errors a nonempty expected value.
- Refusal context in 10035065, 10035055, 10035041, 10035067, 10035052, 10035051, 10035039, 10035061 and 10035068 names the actual request selection and received input; one-of requirements name their accepted alternatives. 10035075 includes PR70's Purchase.Document.Post help correction; PR70 still owns the 10035085 runtime/XLF correction, which must be preserved during ordered integration.
- 95723 pairs mixed aggregate scenarios in 1033/1039 and asserts each problem's structured fields; targeted guards cover the corrected contexts. Vendor CreateDocuments posting failures use billingTemplateCode when no sales posting event supplies a document number; the native event capture is sales-only, matching the existing sales-only posting path.

### Fixed (2026-10-23) - structured refusals and request validation (#62)

- Foundation minimum dependency is 28.0.8.617 in product and test apps, providing the public rollback-safe error context API used by this change.
- `Sub Helper ori` (10035058) collects missing, malformed, bounded and allowed-value request problems before business lookups/writes; billing template existence joins other collected problems. Shared readers raise Foundation's structured errors. `Sub Contract Parts ori` (10035075) exposes the existing subject-key contract internally so each subject keeps its actual parameter name.
- All Subscription Billing message entrypoints invoke the shared preflight (codeunits 10035036, 10035037, 10035038, 10035039, 10035040, 10035041, 10035042, 10035043, 10035044, 10035045, 10035046, 10035047, 10035048, 10035049, 10035050, 10035051, 10035052, 10035053, 10035054, 10035055, 10035056, 10035057, 10035061, 10035065, 10035066, 10035067, 10035068, 10035069, 10035070, 10035071, 10035072, 10035073, 10035085). `Sub Usg Import Impl ori` (10035053) decodes base64 into memory before any persisted import write and returns InvalidParameterFormat instead of raw decoder details.
- `Sub Refusal Tst ori` (95723) covers single/aggregate errors, localized base64 refusal, subject fallback, empty filter compatibility and the unknown-template/bad-date combination. Domain refusals now use stable shared codes and translated recovery fields; error chapters identify those actual codes. `Sub Posting Context ori` (10035063) scopes a read-only posting subscriber to capture the actual sales document when CreateDocuments posting fails. Positive live MCP, full native/UI and independent verification remain required.

- Permission coverage: `BIFROST SubBil ori` (10035062) and `BIFROST SubBRead ori` (10035064). Additional regressions: `Sub PU Filter Tst ori` (95708) and scoped posting fault helper `Sub Posting Failure Test ori` (95724).

### Fixed (2026-10-29) - licence-administrator setup access (#80)

- `Sub Registration ori` (10035060) has inherent execute permission and entitlement so Foundation can collect installed apps when a restricted licence administrator opens Bifrost Setup.
- `Sub LicAdm Setup Tst ori` (95728) opens the real setup page under the licence-administrator role in English and Icelandic, verifies the app is registered and the page remains read-only. The test-only platform baseline (95729) grants no Subscription Billing or Bifrost administrator permissions. Assertions run after restoring test permissions. `test/app.json` requires Foundation 28.0.10 or later for this regression.

### Changed (2026-10-29) - Microsoft source link

- README.md and AGENTS.md link the source of the Microsoft Subscription Billing app (docs only, no AL).


### Fixed (2026-10-23) - permission test isolation (#73)

- Tests `Sub Post Gate Tst ori` (95719) and `Sub Perm Full Tst ori` (95771) execute the product calls under exactly `BIFROST Full ori`, then restore test permissions before invoking Library Assert. Each contract read reapplies the restricted role. The tests require permission mocking to be active, so a runner cannot silently execute these scenarios with its ambient permissions.

### Fixed (2026-10-27) - consistent Icelandic billing wording (#76)

- 10035047, 10035054, 10035069, 10035070 and 10035085 use `reikningskeyrsla` consistently for billing runs and clearer wording for billing usage data. Canonical Icelandic label comments and the is-IS XLF stay synchronized.

### Fixed (2026-10-27) - posting hint matches registered type (#64)

- 10035085 names `Purchase.Document.Post` consistently in vendor refusals, selection text and notes, matching 10035075 help and Foundation registration. XLF is synchronized; 95718 exercises the real foreign-invoice refusal in English and Icelandic. The same retained-owner correction is already present in PR70; no preview effect decision is inferred.

### Fixed (2026-10-26) - independent verification wording follow-up (#64)

- 10035040 and 10035075 use Foundation's actual Force Field Access caption (Þvinga reitaaðgang); 95727 compares it with installed permission metadata and 95780 rejects the guessed old name. 95711 retains the real permission boundary.
- 10035039, 10035044 and 10035054 improve Icelandic wording; 10035075 separates quote creation from direct renewal. 10035073 uses business wording in merge notes; 10035042 and 10035057 remove the remaining abbreviated contract-line table names from public descriptions; actual machine field names in runtime refusals remain documented truthfully.

### Changed (2026-10-26) - accurate preview and permission contracts (#64)

- The customer and vendor PreviewInvoice effects report temporary writes with no lasting changes; descriptions in 10035039 and 10035044 stay within 20–200 characters in both languages. Permission-set contract values use captions users can find.

### Fixed (2026-10-26) - review amendments (#64)

- 10035048 validates stored views through Foundation before display; numeric field tokens are named without changing filter values. Unknown fields are never silently applied. 10035075 removes internal staging, renewal and archive table names and retains PR70's `Purchase.Document.Post` correction.
- 10035046 and 10035057 remove archive and staging table names from their help. 10035040 and 10035086 correct permission names and Icelandic spelling; 95708, 95727 and 95780 cover readable filters, discovery limits and public wording. XLF stays synchronized.

### Fixed (2026-10-23) - operation help and workflow wording (#64)

- `Sub Contract Parts ori` (10035075) describes temporary invoice previews as writes that leave no persistent changes, replaces posting/proposal implementation names and permission-set object names with business wording, and supplies workflows for every operation, including company-wide job-queue term updates and committed deferral posting.
- Discovery labels remove Blob and update Icelandic terminology. Existing PR #68 wording/filter fixes are retained.
- `Sub Contract Complete Tst ori` (95780) rejects the reported internal object/procedure names and permission-set suffix pattern in help, requires a workflow for all operations and checks the two temporary preview effects explicitly.
- Additional touched objects: `Sub Bil CrProposal Impl ori` (10035045), `Sub Con RemoveLine Impl ori` (10035071), `Sub Con UpdDates Impl ori` (10035040), `Sub PU SetFilter Impl ori` (10035048), `Sub Usg Process Impl ori` (10035054), and `Sub Contract Batch1 Tst ori` (95706).
- Refusal wording `Sub Bil PostDocs Impl ori` (10035085) uses translated document captions and corrected Icelandic spelling. Billing and price-update filter responses show field names; their refusals name `filter`, and PriceUpdate help lists InvalidFilterField.
- Readable-filter and localized-refusal regressions: `Sub Bil SetFilter Impl ori` (10035070), `Sub PU Filter Tst ori` (95708), `Sub ShouldHave Tst ori` (95715), and `Sub Help Wording Tst ori` (95727).
- Other touched acceptance objects: `Sub Con PrvInvoice Impl ori` (10035039), `Sub Vend PrvInv Impl ori` (10035044).

### Fixed (2026-10-23) - purchase posting guidance (#65)

- `Sub Bil PostDocs Impl ori` (10035085) now directs foreign vendor documents to the registered `Purchase.Document.Post` message type in English and Icelandic. The selection text, help notes, shared errors and posting permission comment use the same name.
- `Sub Contract Parts ori` (10035075) updates the help errors chapter, and `BIFROST SubPost ori` (10035086) updates the permission set documentation comment to name the same purchase posting type.
- `Sub PostDocs Tst ori` (95718) checks the actual refusal and the suggested type's registration in both languages, and verifies the foreign invoice stays open.

### Changed (2026-10-21) - AppSource delivery

- `.AL-Go/settings.json`: `deliverToAppSource` names the Partner Center offer for Bifrost Subscription Billing (productId 38e354a0-cb89-4b45-81de-b3b69369627f, main app folder `app`, branch main, no continuous delivery), so the Publish To AppSource workflow can deliver new versions to the offer.

### Changed (2026-10-21) - message type contract and discovery brought to Foundation parity

The contract chapters of all 33 message types were already complete; the audit against Bifrost Foundation found the gaps below and closes them. No public object, procedure, enum value or id changes, and no behaviour of a message type changes.

- Discovery: the keywords of every type (`GetKeywords`) were the type name split into its parts plus two or three words. Each type now has 8 distinct phrases people say, in English and in Icelandic, none derived from the type name. The Icelandic keyword list of `Sub Con Merge Impl ori` was one entry short and failed `tools/Test-IcelandicKeywordCounts.ps1`; it is complete now.
- Discovery: the selection description (`GetSelectionDescription`) of every type now states the effect and names the sibling type to use instead, in English and Icelandic. Three texts lost an apostrophe (`UpdateExchangeRates`, `DeleteData`, `DisconnectSubscription`); two Icelandic texts had a typo (`PostDocuments`, `MergeLines`).
- Descriptions: `Subscription.Contract.UpdateLineDates` no longer names a codeunit number and is within 200 characters; `Subscription.Renewal.Extend` says it extends an existing Subscription (it never created a contract); `Subscription.Contract.CreateInvoice` names the credit memo it can create.
- Help text: overview, notes, effect and response texts no longer name AL procedures, codeunits, `Delete(true)`, `RecordRef` or a repository document (`Subscription.Contract.UpdateLineDates`, `Subscription.Contract.UpdateExchangeRates`, `Subscription.Billing.DeleteDocuments`, `Subscription.Usage.DeleteData`, `Subscription.Usage.DisconnectSubscription`, `Subscription.Usage.ImportData`, `Subscription.Usage.Process`, `Subscription.Renewal.Extend`, `Subscription.Renewal.CreateQuote`, `Subscription.PriceUpdate.Perform`, `Subscription.PriceUpdate.CreateProposal`, `Subscription.PriceUpdate.SetTemplateFilter`, `Subscription.VendorContract.GetLines`, `Subscription.Deferral.Release`). The overviews of `Subscription.Import.CreateContracts`, `Subscription.Analysis.Recalculate`, `Subscription.Deferral.Release` and `Subscription.Usage.Process` now also say when to use the type.
- Workflow: `Subscription.Billing.SetTemplateFilter` is the optional first step of the billing run workflow; `Subscription.VendorContract.AddLinesToInvoice` and `Subscription.Usage.DeleteData` declare their workflow (the invoice alternative and the reset before processing again).
- `Sub Contract Parts ori` (10035075): the eleven types that built their parameters through the shared `GetParameters(MessageType)` switch now have a parameter procedure of their own (`ClearProposalParameters`, `DeleteDocumentsParameters`, `BillingTemplateFilterParameters`, `RemoveItemAssignmentParameters`, `RemoveLineParameters`, `UpdateLineDatesParameters`, `UpdateExchangeRatesParameters`, `ConnectSubscriptionsParameters`, `DeleteUsageDataParameters`, `DisconnectSubscriptionParameters`, `AddLinesToInvoiceParameters`), like the other 22 types, so `tools/Test-ContractParameterKeys.ps1` can compare them with the keys the code reads (it now reports 0 problems; with the shared switch it reported 245). The shared `GetParameters` switch, which no type calls any more, and the helpers only it used are removed (the codeunit is `Access = Internal`).
- The eleven implementation codeunits call their own parameter procedure: `Sub Bil ClrProposal Impl ori` (10035061), `Sub Bil DelDocs Impl ori` (10035065), `Sub Bil SetFilter Impl ori` (10035070), `Sub Pkg RemoveItem Impl ori` (10035072), `Sub Con RemoveLine Impl ori` (10035071), `Sub Con UpdDates Impl ori` (10035040), `Sub Con UpdFCY Impl ori` (10035041), `Sub Usg Connect Impl ori` (10035066), `Sub Usg DelData Impl ori` (10035069), `Sub Usg Disconnect Impl ori` (10035067) and `Sub Vend AddToInv Impl ori` (10035068).
- Texts changed on the remaining implementation codeunits (labels and chapter text only): `Sub Line Create Impl ori` (10035036), `Sub Con GetLines Impl ori` (10035037), `Sub Con CrInvoice Impl ori` (10035038), `Sub Con PrvInvoice Impl ori` (10035039), `Sub Con Merge Impl ori` (10035073), `Sub Vend GetLines Impl ori` (10035042), `Sub Vend CrInvoice Impl ori` (10035043), `Sub Vend PrvInv Impl ori` (10035044), `Sub Bil CrProposal Impl ori` (10035045), `Sub Bil CrDocs Impl ori` (10035046), `Sub Bil PrvDocs Impl ori` (10035047), `Sub Bil PostDocs Impl ori` (10035085), `Sub PU SetFilter Impl ori` (10035048), `Sub PU CrProposal Impl ori` (10035049), `Sub PU Perform Impl ori` (10035050), `Sub Ren Extend Impl ori` (10035051), `Sub Ren CrQuote Impl ori` (10035052), `Sub Usg Import Impl ori` (10035053), `Sub Usg Process Impl ori` (10035054), `Sub Def Release Impl ori` (10035055), `Sub Ana Recalc Impl ori` (10035056) and `Sub Imp CrContr Impl ori` (10035057).
- Icelandic: `Bifrost Subscription Billing.is-IS.xlf` carries the new and changed keywords, selection descriptions and descriptions (71 units, by trans-unit id, same format).
- Tests: new `Sub Contract Complete Tst ori` (95780). It fails when a type lacks a contract chapter, has an errors entry without a code or text, a condition or a next step, an effect that disagrees with its direction, an example that is not a real request and response pair, a description outside the rules, keywords derived from the type name, a selection description that names no sibling, an untranslated discovery text or help text that names an AL object. No existing test is changed.

## [28.0.0.0] - 2026-10-20 (first AppSource version; developed as 29.0.0.0 until 2026-10-14)

### Changed (2026-10-20) - AppSource release preparation

- `test/app.json`: the Bifrost Foundation dependency minimum is 28.0.5.590, the same as `app/app.json` (Gunnar raised the app's floor on 20.10.2026).
- `contextSensitiveHelpUrl` stays at https://docs.bifrost.origo.is/{0}/subscription-billing/. AppSourceCop (AS0051) requires it even though the app has no pages, and `tools/Test-HelpLinks.ps1` checks that it names the app's own page. That page is now published (bifrost#104) in en-us and is-is, so the link resolves.

### Changed (2026-10-19) - Foundation minimum 28.0.3.530

- The Bifrost Foundation dependency minimum is 28.0.3.530 (the 28.0.3 release, as for Bifrost Attachments) instead of 28.0.5.590. The app compiles with AppSourceCop against that package, and the UAT tenant (Deploy to Bifrost) runs no newer Foundation, so main's deployment failed with AL1024 at 28.0.5.590.
- `Sub Con Ccy Tst ori` (95717) dispatches the Icelandic currency refusal through the 12-argument `EnqueueAndProcess`, which 28.0.3.530 provides; the refusal writes nothing, so its commit is harmless.

### Changed (2026-10-19) - AppSource version floors

- Bifrost Foundation floor **28.0.5.590** (the 28.0.5 release, which removed the per-app HTTP gate this app relies on; the app compiles against that package with AppSourceCop, 0 errors). Microsoft Subscription Billing and application floors **28.3.0.0**, the lowest Business Central the app is compiled and live-tested against (bc28-w1). Same values in `app/app.json` and `test/app.json`.
- The Partner Center listing (description, 216 px logo, product sheet) is under `app/docs/appsource/listing/`, corrected to today's app: it runs Microsoft's logic and carries Microsoft's code where a step is only behind a page, it posts and undoes billing runs, merges lines, updates exchange rates and closes ended lines, and requires BC 28.3. Screenshots are still to be recorded.

### Fixed (2026-10-19) - two red native tests on main CI (e1687e7)

- `Sub Renewal Tst ori` (95776) `CreateQuote_SelectedLines_ExcludesOtherRenewableLines`: the test counted Sub. Contract Renewal Line rows after the quote was built, but Microsoft's Create Sub. Contract Renewal moves every renewal line onto the quote as a Sales Subscription Line (Process Contract Renewal) and deletes it. The test now asserts exactly one renewal Sales Subscription Line on the quote, for the selected Subscription Line and linked to the contract, and that no renewal line is left. The product is unchanged.
- `Sub Usage Tst ori` (95777) `ImportData_TextAndBase64_PersistParsedRows`: the CSV row named Subscription `XSB49SUB`, which does not exist; Microsoft's data exchange mapping validates Subscription Header No. against Subscription Header while parsing. The fixture now creates the Subscription the row names, and the test also asserts that column is parsed. The product, which hands the file to Microsoft's Create Imported Lines step, is unchanged.

### Changed (2026-10-19) - README, registry and dead help code (#44)

- `Sub Contract Parts ori` (10035075): the unused `BlockedNote()` is removed; no type is blocked any more.
- README: the message types are listed from the enum extension (no hand-typed count); the intro no longer claims there are no delete-style types and names Currency Code being closed to `Data.Records.Set`; Known issues no longer describe blocked types or name a Business Central version, and name the copied Microsoft code (price update, contract line merge); documentation links point at <https://docs.bifrost.origo.is/en-us/subscription-billing/>; the EULA text matches the `app.json` link; the repository layout drops the removed `app/src/Help/` folder and adds `app/src/Posting/`; Setup names `BIFROST SubPost ori` for posting.
- `.claude/CLAUDE.md`: the enum value count and the "original 22" wording are replaced by "one per type", `BIFROST SubPost ori` is named with the other permission sets, and the 10035085-10035090 range extension records the collision check (no other app.json under E:\Git uses it).

### Changed (2026-10-19) - vendor CreateInvoice undo note (#37 AC04)

- `Subscription.VendorContract.CreateInvoice` notes now match the customer type: the unposted purchase document can be deleted with `Subscription.Billing.DeleteDocuments` or posted with `Subscription.Billing.PostDocuments`, and a posted purchase invoice or credit memo is cancelled or corrected with the Cancel or Correct action on the posted invoice in Business Central (Bifrost has no message type for that).

### Added (2026-10-19) - usage connected through to the billing line (#38 AC04)

- `Sub Usage Tst ori` (95777) `Scenario_38AC04_ConnectProcessPropose_LinksUsageToBillingLine`: a usage file is imported for a real usage-based contract line, the supplier subscription is connected with `Subscription.Usage.ConnectSubscriptions`, `Subscription.Usage.Process` creates Usage Data Billing, `Subscription.Billing.CreateProposal` for a template covering the contract creates the Billing Line, and after `Subscription.Billing.CreateDocuments` the Usage Data Billing row's Billing Line Entry No. names that line (Microsoft stores it when the document is created, not at proposal time).

### Added (2026-10-19) - Microsoft merge tests as the MergeLines oracle (#50)

- `Sub Con Merge Tst ori` (95720) ports the scenarios of Microsoft's merge checks (table 8062 MergeContractLines and codeunit 8059, BCApps releases/28.x a674a13): refusals for a different Next Billing Date, different dimensions, an existing billing line, a serial number and a different Customer Reference, each leaving every line open; and a result check that the new Subscription Line copies the reference price and Calculation Base Amount, starts on the reference Next Billing Date, carries price times the summed quantity, and that the old lines and Subscription Lines are closed at their former Next Billing Date.

### Changed (2026-10-19) - PostDocuments takes the vendor's document number (#52)

- `Subscription.Billing.PostDocuments` (`Sub Bil PostDocs Impl ori`, 10035085) no longer copies the document number into a blank Vendor Invoice No. It reads `vendorInvoiceNo` on each Vendor entry of `documents`, or once at the top level when only one purchase document needs it, and validates it into Vendor Invoice No. (Vendor Cr. Memo No. on a credit memo), so the vendor's duplicate-number check runs. A purchase document that has no vendor document number and gets none is refused before anything is posted, with code MissingParameter, parameter `vendorInvoiceNo` and a nextStep, in lcid 1033 and 1039. A top-level value that would apply to more than one purchase document, and `vendorInvoiceNo` on a Customer entry, are refused as well.
- The open-header and posted-header lookups read only the fields they need (`SetLoadFields`).
- Help: parameters, errors, effect text, notes and a vendor example describe `vendorInvoiceNo`.
- Tests in `Sub PostDocs Tst ori` (95718): vendor invoice posted with the entry value and with the top-level value, refusal without a value (no number invented, document stays open) in English and Icelandic, and refusal of `vendorInvoiceNo` on a sales entry.

### Changed (2026-10-19) - contract currency is a Foundation field restriction, not a validation guard (#51)

- The `Sub Con Ccy Guard ori` subscriber on OnBeforeValidate of Currency Code is gone. It refused every Currency Code change, so the contract card, `Subscription.Import.CreateContracts` (Microsoft's contract creation validates Currency Code) and contracts for foreign-currency bill-to customers failed.
- Codeunit `Sub Con Ccy Restrict ori` (10035082) subscribes to Foundation's public `Message Argument ori` events instead: `OnAfterIsFieldWriteRestrictedForDataRecords` closes field 32 Currency Code of Customer Subscription Contract and Vendor Subscription Contract to `Data.Records.Set` (also with force), and `OnGetDedicatedMessageTypeHintForField` returns the nextStep: change the currency on the contract card, and use `Subscription.Contract.UpdateExchangeRates` to recalculate the lines. Every other path still validates Currency Code as before.
- The `Subscription.Contract.UpdateExchangeRates` notes say Data.Records.Set refuses Currency Code.
- Tests: `Sub Con Ccy Tst ori` (95717) now dispatches `Data.Records.Set` through the public `Dispatcher ori` for both contract tables (refused, nextStep names the type, value unchanged), checks the Icelandic hint in lcid 1039, checks through `Help.Fields.Get` that only Currency Code is restricted, and shows that a direct Validate on a contract without lines still sets the currency.

### Added (2026-10-16) - Post billing documents, guard contract currency, merge contract lines (#52, #51, #50)

- `Subscription.Billing.PostDocuments` (codeunit `Sub Bil PostDocs Impl ori`, 10035085) posts unposted sales and purchase documents that a Subscription Billing run created, through Sales-Post and Purch.-Post. It refuses a document the billing run did not create and names Sales.Document.Post or Purch.Document.Post, and it refuses a document that is already posted. The call always commits, including when Omit Commit is set. A purchase document needs the vendor's document number (see the 2026-10-19 entry above). The posting gate is table `Sub Posting ori` (10035083) and codeunit `Sub Posting Gate ori` (10035084). Permission set `BIFROST SubPost ori` (10035086) is assigned on its own and is not included in `BIFROST SubBil ori`, `BIFROST SubBFull ori` or `BIFROST SubBRead ori`.
- Currency Code on Customer Subscription Contract and Vendor Subscription Contract is closed to Foundation's generic `Data.Records.Set` (#51); see the 2026-10-19 entry above.
- `Subscription.Contract.MergeLines` (codeunit `Sub Con Merge Impl ori`, 10035073) merges customer contract lines with Microsoft's eligibility rules and resulting line. The reference line replaces page 8091. Codeunit `Sub Con Merge Mgt ori` (10035074) holds the copied local and internal procedures. Vendor contract merge is out of scope. The call does not commit.
- The app id range now runs through 10035090.
- Tests: `Sub Con Ccy Tst ori` (95717), `Sub PostDocs Tst ori` (95718), `Sub Post Gate Tst ori` (95719), `Sub Con Merge Tst ori` (95720).

### Fixed (2026-10-16) - merge test assertions (#50)

- `Sub Con Merge Tst ori` (95720) no longer registers a message handler. Merge raises `Error`, and the unused handler failed the test after the assertions had passed.

### Fixed (2026-10-19) - operations amendment integration (#36, #38, #41, #44)

- Merge the accepted #47/#48/#55 fixes into operations, retaining real CSV blob hashing/status, typed help parameter chapters, public test fixtures and localized contract terminology. New operations use their own isolated OnRun transaction, matching main's retirement of `Sub Write Process ori` (10035059).
- Correct possessive apostrophes in nine public help implementations; replace the misleading missing-Currency-Code refusal with a local-currency explanation in `Sub Con UpdFCY Impl ori` (10035041), and use an explicit bilingual missing-supplier refusal in `Sub Usg Import Impl ori` (10035053).
- Native regressions in `Sub Usage Tst ori` (95777) parse both text and base64 CSV files and assert persisted blob status/hash and imported values. `Sub Should Have Tst ori` (95715) exercises actual vendor invoice billing, and `Sub Renewal Tst ori` (95776) verifies only selected contract lines renew. Existing #36 expired customer/vendor lines and Force refusal and #38 connect-through-billing assertions are retained.

### Fixed (2026-10-16) - usage processing scope

- `Sub Usg Process Impl ori` (codeunit 10035054): scope every processing stage to the requested Usage Data Import. Microsoft's billing codeunit iterates the incoming view, so an unfiltered record could process other imports and pass the wrong import to the next stage. The #38 AC04 native test also verifies that a later, unrelated import stays untouched.

### Added (2026-10-16) - usage connection processing coverage

- `Sub Usg Connect Tst ori` (codeunit 95713, #38 AC04): seed an imported usage row, verify it cannot be processed before connecting, then connect through the message type and retry all three usage-processing stages through customer usage billing. The fixture removes only its own supplier imports and billing rows before each test.

### Fixed (2026-10-15) - operations branch integration and test compilation

- Merge current main into the operations branch, retaining the 28.0.0.0 version reset and both changelog histories under one Unreleased heading.
- `Sub Imp CrContr Tst ori` (codeunit 95705): rename the temporary `Message Argument ori` variable to `TempArgument` to satisfy AA0073. Test behavior and assertions are unchanged.

### Fixed (2026-10-16) - help subject and import processed count (#44)

- `Sub Contract Parts ori` (10035075) states each setup precondition with a subject that agrees in number: one record "must already exist; this call does not create it", and several records use "them". The write-guard sentence is unchanged.
- `Subscription.Import.CreateContracts` describes `processed` as the rows the stage acted on, and says skipped rows are left out of that count. The 15.10 story note named `Usage.Process`; that type has no `processed` field. The field and the example that already separates `skipped` are on Import.CreateContracts.
- Left to their open owners: the blocked-type errors, effects and `viðskiptavinur` keywords of `Contract.UpdateLineDates` and `Contract.UpdateExchangeRates` (PR #49) and of the PriceUpdate types (PR #48). The `app.json` description stays release-manager scope.
- Test: `Sub Help Accuracy Tst ori` (95772) asserts the singular and plural subjects and the processed wording. No label changed, so the is-IS xlf is unchanged.

### Changed (2026-10-14) - Version reset to 28.0.0.0

- Owner decision (Gunnar, 2026-10-14): `app/app.json` and `test/app.json` go from 29.0.0.0 to 28.0.0.0, so the first AppSource version aligns with the other Bifröst apps on Business Central 28. The test app's dependency on Bifrost Subscription Billing moves to 28.0.0.0 as well.
- The v29 builds were never published outside test environments. Gunnar removed both v29 apps from the UAT environment and cleaned their data.
- Upgrade caveat: a tenant that still has the legacy *Origo Cloud Events Subscription Billing* 28.x (same app id) installed must uninstall it before installing this version, because Business Central cannot downgrade an installed app.
- The earlier "version 29" rationale further down this file (the first-release section, formerly headed 29.0.0.0) is kept as history and is superseded by this entry.

### Changed (2026-10-11) - CI compiles on Business Central 28.5

- `.AL-Go/settings.json` sets `artifact` to `/sandbox/28.5.54151.55751/w1/latest`. AL-Go reads that as the default storage account, type sandbox, version 28.5.54151.55751, country w1, and select latest, so pull request builds and CI/CD compile on that Business Central 28.5 sandbox artifact.
- The same file is listed in `fullBuildPatterns`. An incremental pull request build otherwise leaves `.AL-Go/settings.json` out of the project folders it compares, skips compilation, and reports success against the previous BC 29 artifacts.
- `app/app.json` and `test/app.json` already set `runtime` to `17.0` and `application` and `platform` to `28.0.0.0`. The app version stayed 29.0.0.0 at the time (reset to 28.0.0.0 on 2026-10-14).
- `.github/Test Current.settings.json` sets the same artifact, `/sandbox/28.5.54151.55751/w1/latest`. That workflow file overrides the project setting, and it previously selected `////latest`.
- Test Next Minor and Test Next Major keep `////nextminor` and `////nextmajor`. `.github/AL-Go-Settings.json` does not set `artifact`.

### Fixed (2026-10-10) - UAT dependency installation

- UAT feature-app deployment uses the Foundation app already deployed by its own pipeline in Dev scope, avoiding an unauthorized AppSource Foundation installation. `.github/AL-Go-Settings.json`: `DeployToBifrost.DependencyInstallMode = "ignore"`. AppSource delivery is unchanged; no AL objects or IDs change.

### Fixed (2026-10-09) - test app object ID collision (PR #32, follow-up to #30)

- `Sub Bil PrvDocs SkipTst ori` is renumbered from 95705 to 95709 in the test app.
  It collided with `Sub Imp CrContr Tst ori` (95705, #30), so the test app failed to
  compile with AL0264 "already declared" on main and on PR #32. Both suites, names,
  assertions and behavior are unchanged; the 95709 allocation is verified free against
  the full main tree 4ba0248 and the `.claude/CLAUDE.md` free-ID ledger, which is updated.
- `tools/Test-ObjectIdsUnique.ps1` is the Source Guards `ObjectIdsUnique` job.
  It scans `app/src` and `test/src` and fails when the same object type and ID
  are declared twice in one app. A table and a page may share a number. App and
  test are separate apps. The Python harness is not part of the repo.
- `CommentLineTypeFailsSubscriptionLinesStage` stores its request on an inserted temporary
  `Message Argument ori` before `PerformWrite`. `GetRequestJson` otherwise reads an empty
  blob and fails with "The data does not represent a valid JSON token." The assertion is unchanged.

### Changed (2026-10-04) - CI/CD builds only main; every pull request gets a Pull Request Build

- Build policy only, no app change. `CI/CD` runs on pushes to `main` only, and `Pull Request Build` runs for pull requests into any branch. `.github/AL-Go-Settings.json` sets `CICDPushBranches` to `main` and `CICDPullRequestBranches` to `**`, so Update AL-Go System Files keeps the triggers.

### Added (2026-10-15) - should-have flows: vendor invoice lines, usage reset, billing filter, removal, partial renewal (#41)

- AC01, new type `Subscription.VendorContract.AddLinesToInvoice`: `Sub Vend AddToInv Impl ori` (codeunit 10035068, enum value 10035068). Adds the due vendor contract lines of the invoice's vendor (or the listed `subscriptionLineEntryNos`, or one `contractNo`) to an existing unposted purchase invoice through Microsoft's public `CreateBillingProposalForPurchaseHeader` and `CreatePurchaseLines`, as Get Vendor Contract Lines does. Refuses a posted invoice, a line of another vendor, a line that is not billable, and pending template-less proposal lines that Microsoft would add as well.
- AC03, new type `Subscription.Usage.DeleteData`: `Sub Usg DelData Impl ori` (codeunit 10035069, enum value 10035069). `mode` resetLines deletes the imported lines and Usage Data Billing of an import and resets its status, keeping the file so `Usage.Process` can run it again (Microsoft's Delete Usage Data Lines & Billing, rebuilt because it is internal); deleteImport deletes the import. Refuses usage billing on a document or a billing line. `effect` irreversible.
- AC04, new type `Subscription.Billing.SetTemplateFilter`: `Sub Bil SetFilter Impl ori` (codeunit 10035070, enum value 10035070). Writes the Billing Template's contract filter after Foundation's fail-closed view validation, mirroring `Subscription.PriceUpdate.SetTemplateFilter`; a bad view is refused with a structured code and nothing is written.
- AC05, new types `Subscription.Contract.RemoveLine` (`Sub Con RemoveLine Impl ori`, codeunit and enum value 10035071) and `Subscription.Package.RemoveItemAssignment` (`Sub Pkg RemoveItem Impl ori`, codeunit and enum value 10035072). RemoveLine deletes a customer or vendor contract line with `Delete(true)`, detaching its Subscription Line, and refuses closed, billed, in-billing and deferred lines. RemoveItemAssignment deletes an Item Subscription Package row.
- AC06: `Subscription.Renewal.CreateQuote` accepts `contractLineNos`; without it the behaviour is unchanged. A number that is not a line of the contract is refused.
- AC02 (merge customer contract lines) is not delivered: Microsoft's public `MergeContractLines` opens the Select Cust. Contract Lines page to pick the reference line, and the merge itself relies on internal procedures (`Subscription Header.UpdateServicesDates`, `TestMergingServiceObjects`, `TestMergingServiceCommitments`). It is left for a follow-up.
- The copies of Microsoft logic are listed in `docs/microsoft-dependencies.md`.
- Tests: `Sub Should Have Tst ori` (95715) and `Sub Usg DelData Tst ori` (95716).

### Added (2026-10-15) - Subscription.Contract.UpdateExchangeRates recalculates currency data (#40)

- `Sub Con UpdFCY Impl ori` (codeunit 10035041, enum value 10035041) is no longer blocked. It recalculates every Subscription Line of a customer or vendor (`partner`) Subscription Contract in a foreign currency: Currency Code, Currency Factor and Currency Factor Date are written and the Calculation Base Amount is converted again from its local currency amount, as the Update Exchange Rates action does. The factor defaults to the exchange rate of `currencyFactorDate` (default the work date), the value the Exchange Rate Selection page proposes; `currencyFactor` overrides it. Returns `linesRecalculated` and `linesSkipped` (lines whose contract line is closed). `effect` is now write. The blocked error, which named Business Central 28.4, is gone.
- Investigation (AC01): setting Currency Code on the contract through Data.Records.Set does not reach the same result. Microsoft recalculates only when the code changes, and then with a currency factor of zero because the Exchange Rate Selection page cannot open without a user interface. Microsoft's internal `UpdateAndRecalculateServiceCommitmentCurrencyData` is therefore rebuilt from its source, with references, the change we want from Microsoft and the MIT notice, listed in `docs/microsoft-dependencies.md`.
- Refusals in en-US and is-IS: unknown contract (per partner), a contract in local currency, and a zero or negative factor or no exchange rate on the key date.
- Tests: `Sub Con UpdFCY Tst ori` (95714): the key date's rate turns 100 in local currency into 50, a vendor contract with a given factor, a zero factor and a local currency contract are refused, and a line with a closed contract line is skipped. `Sub Contract Batch1 Tst ori` expects effect write.

### Added (2026-10-15) - usage billing: connect and disconnect supplier subscriptions (#38)

- New type `Subscription.Usage.ConnectSubscriptions`: `Sub Usg Connect Impl ori` (codeunit 10035066, enum value 10035066). Calls Microsoft's public `Usage Based Billing Mgmt.ConnectSubscriptionsToServiceObjects` for every eligible supplier subscription of a Usage Data Supplier, or the listed `entryNos`, one entry per call so Microsoft's confirmation for several entries on one Subscription never comes up (such a selection is refused by name instead). Returns `connected`, `skipped` and per entry the Subscription, Subscription Line and Microsoft's reason. Refuses an unknown supplier, and a listed entry that does not exist, has no Connect to Subscription Method or is connected already. `effect` irreversible: with New Subscription Lines Microsoft ends the current lines and extends the contracts, which a disconnect does not undo.
- New type `Subscription.Usage.DisconnectSubscription`: `Sub Usg Disconnect Impl ori` (codeunit 10035067, enum value 10035067), by `subscriptionLineEntryNo` or `usageDataSubscriptionEntryNo`. Microsoft's public `DisconnectServiceCommitmentFromSubscription` asks through `Confirm Management.GetResponse`, which answers No without a user interface, so its two steps are rebuilt from Microsoft's source (listed in `docs/microsoft-dependencies.md`). Refuses a missing selection, unknown entries and a line that is not connected. `effect` write.
- `Subscription.Usage.Process` and `Subscription.Usage.ImportData` name ConnectSubscriptions as the step before processing new supplier subscriptions (notes, precondition, related and workflow).
- Tests: `Sub Usg Connect Tst ori` (95713): connect through Existing Subscription Lines, a Subscription without a usage based line is skipped with a reason, an entry without a method, an entry already connected and an unknown supplier are refused, disconnect removes both sides of the link, and a line that is not connected or a call without an entry number is refused. Running `Usage.Process` through to billing lines after the connect is not covered natively (needs a Data Exchange Definition and an imported file); it is left to the live check on bc28-w1.

### Added (2026-10-15) - undo a billing run: Billing.ClearProposal and Billing.DeleteDocuments (#37)

- New type `Subscription.Billing.ClearProposal`: `Sub Bil ClrProposal Impl ori` (codeunit 10035061, enum value 10035061). Deletes the billing proposal lines of a Billing Template, optionally only those of one contract, newest period first with `Delete(true)`, so the Billing Line delete trigger resets each Subscription Line's Next Billing Date. Without `billingTemplateCode` it clears the template-less lines of `contractNo` (what `Contract.CreateInvoice` and `VendorContract.CreateInvoice` leave). Lines already on a document are refused and point to DeleteDocuments. Returns `billingLinesDeleted`, `subscriptionLinesReset` and `contracts`.
- New type `Subscription.Billing.DeleteDocuments`: `Sub Bil DelDocs Impl ori` (codeunit 10035065, enum value 10035065). Deletes the unposted sales and purchase invoices and credit memos made from a template's billing lines (optionally one contract or one `documentNo`) with `Delete(true)`; Microsoft's header delete subscribers return the billing lines to the proposal. A posted document number is refused by name and points to Cancel or Correct. Returns `documentsDeleted`, `documents`, `billingLinesReturnedToProposal` and `billingLinesRemoved`.
- Both have `effect` irreversible and apply Microsoft's rule that only a user with Auto Contract Billing in User Setup may clear proposals or delete billing documents while a Billing Template bills automatically (`Sub Helper ori.AssertMayClearBillingProposal`, rewritten from Microsoft's internal `DisplayErrorIfNotAuthorizedToClearProposalOrDeleteDocuments`; listed in `docs/microsoft-dependencies.md`).
- The notes and related types of `Billing.CreateProposal`, `Billing.CreateDocuments`, `Contract.CreateInvoice` and `VendorContract.CreateInvoice` now name the undo types and say that a posted document is undone with Cancel or Correct.
- Tests: `Sub Bil Undo Tst ori` (95712): clearing restores the Next Billing Date, a line on a document is refused, a missing selection and an unknown template are refused, deleting an invoice returns its billing line to the proposal, a posted number is refused, and a template without documents succeeds with zero. `Sub Msg Type Tst ori` counts the Branch A types too.

### Added (2026-10-15) - Subscription.Contract.UpdateLineDates runs through the job queue (#36)

- `Sub Con UpdDates Impl ori` (codeunit 10035040, enum value 10035040) is no longer blocked. It creates a Job Queue Entry for Microsoft's codeunit 8058 "Update Sub. Lines Term. Dates" and runs it at once through the Job Queue Dispatcher (`runMode` foreground, the default, as the Run once (foreground) action does) or hands it to the job queue (`runMode` background). Codeunit 8058 closes every ended, fully invoiced Subscription Line with its customer or vendor contract line and rolls the term dates of the other lines forward, for every Subscription in the company.
- The caller needs the BIFROST Force ori permission set (write permission on Foundation's Force Access gate table, the check Foundation applies to a forced Job Queue Entry write). Without it the call is refused with `PermissionDenied`, in en-US and is-IS, before anything is read.
- When an entry for codeunit 8058 is already Ready, Waiting or In Process, nothing is created: the answer has `alreadyQueued` true and names that entry. A foreground answer reports the run result and the Subscription Lines and customer and vendor contract lines it closed. `effect` stays irreversible.
- Tests: `Sub Test Lib ori` (95710, shared fixtures and dispatch for the Branch A tests) and `Sub Con UpdDates Tst ori` (95711): ended customer and vendor lines and their contract lines close, a running line stays open, a caller without Force is refused, a pending entry is returned instead of a second one, and an unknown `runMode` is refused.

### Added (2026-10-15) - price update and indexation run without the client (#45)

- `Subscription.PriceUpdate.CreateProposal` (`Sub PU CrProposal Impl ori`, 10035049) and `Subscription.PriceUpdate.Perform` (`Sub PU Perform Impl ori`, 10035050) are no longer blocked. CreateProposal creates the Contract Price Update Lines of a Price Update Template as the Contract Price Update page does (same default dates, filters, three price update methods, rounding and Next Price Update), and answers with the lines it created. Perform applies them: it updates the Subscription Lines and archives the old prices, or writes Planned Subscription Lines, deletes each performed line, commits per line and posts nothing. It can be limited to one template, refuses an empty proposal, and answers status Error with per-line results when a line fails.
- Microsoft's logic is internal in Business Central 28, so it is copied from microsoft/BCApps releases/28.x commit a674a13 (MIT) into `app/src/Price Update/Microsoft Copy/`: `Sub PU Price Update Mgt ori` (10035076), `Sub PU Calc Base By Perc ori` (10035077), `Sub PU Price By Percent ori` (10035078), `Sub PU Recent Item Price ori` (10035079), `Sub PU Process Price Upd ori` (10035080), `Sub PU Line Mgt ori` (10035081) and the interface `Sub PU Contract Price Upd ori`. Each copied procedure names its Microsoft source and the change that would let us delete it; `docs/microsoft-dependencies.md` lists them all with the known differences. The six codeunits are granted by `BIFROST SubBil ori` (10035062) and `BIFROST SubBFull ori` (10035063).
- The contract chapters (parameters, response, errors, effect, preconditions, workflow) of both types are written out in `Sub Contract Parts ori` (10035075); each Impl runs its write in isolation through its own `OnRun` (the #26 pattern). New labels carry is-IS translations.
- Tests: `Sub PU Test Lib ori` (95740), `Sub PU Oracle Tst ori` (95741, runs Microsoft's own Contract Price Update page next to the copy on the same data and compares every field), `Sub PU Proposal Tst ori` (95742) and `Sub PU Perform Tst ori` (95743), ported from Microsoft's Contract Price Proposal Test (139690) plus refusals and edge cases.

### Added (2026-10-15) - behaviour tests that drive Microsoft Subscription Billing (#43)

- Six test codeunits seed their own customers, vendors, items, packages, Subscriptions, contracts and templates through `Sub Test Library ori` (95770) and run the types' writes, asserting on the records Microsoft's logic writes, not only on the response:
  - `Sub Line GetLines Tst ori` (95773): Line.Create applies a package with the requested start, end and next billing dates; an unknown package is refused; usageBasedBillingPackageLinesOnly skips the other lines. Contract.GetLines and VendorContract.GetLines attach all candidate lines or only the selected entry numbers, and a line of another customer is skipped.
  - `Sub Invoice Tst ori` (95774): Contract.CreateInvoice and VendorContract.CreateInvoice create an unposted sales and purchase invoice with the billed amount, linked from the billing lines (vendorInvoiceNo lands on the purchase invoice); nothing due bills nothing; an unknown contract is refused. Both PreviewInvoice types leave the counts of billing lines and sales or purchase headers unchanged.
  - `Sub Billing Run Tst ori` (95775): Billing.CreateProposal adds a proposal line for the template's contract; Billing.CreateDocuments with postDocuments = true posts the sales invoice and leaves the purchase invoice unposted; a template without proposal lines answers nothing pending; an unknown template is refused.
  - `Sub Renewal Tst ori` (95776): Renewal.Extend adds the standard and the extra package's lines, starting on the Provision Start Date, onto the contract; without a contract it is refused. Renewal.CreateQuote builds a renewal sales quote with lines for a contract whose line has an end date, and refuses open-ended lines.
  - `Sub Usage Tst ori` (95777): a one-row generic CSV runs through Usage.ImportData (runProcessing) and Usage.Process to Usage Data Billing rows for the usage-based contract line, with the imported quantity; missing content and an unknown step are refused.
  - `Sub Deferral Analysis Tst ori` (95778): Deferral.Release releases the deferral of a posted contract invoice on the work date and posts a G/L entry with the release source code; another posting date or a postUntilDate after it is refused. Analysis.Recalculate adds one entry for the contract and nothing the second time in the same month.
- Fixed, found by the usage test: `Subscription.Usage.ImportData` (`Sub Usg Import Impl ori`, 10035053) left the Usage Data Blob's Import Status at None, but Microsoft's generic connector parses only blobs whose Import Status is Ok. So no file was ever turned into imported lines, and the import ended with "No data found for processing step". The blob is now stamped Ok with the MD5 hash of its data, as Microsoft's own (internal) `ImportFromFile` does, and the type's notes say so.
- Microsoft's Create Billing Documents shows a "Creation of documents completed" message when the session allows UI (`GuiAllowed`). An API call never shows it, and the setter that hides it is internal. The tests handle it with a message handler.
- `Sub PU Filter Tst ori` (95708) keeps its normal dispatcher assertions without enabling HTTP for installed apps. The temporary `Sub Test Library ori.EnableHttpForBifrostApps` workaround was removed per Architect 1792069256.899869; Foundation core#1008 provides the shared dispatcher fix. Green runtime verification depends on that corrected Foundation build.
- `Renewal.Extend` does not move contract terms or Subscription Line end dates: Microsoft's Extend Sub. Contract Mgt. adds new Subscription Lines from the item's packages and attaches them to the contracts. The test asserts that behaviour, which is what the type's help already says.

### Fixed (2026-10-15) - help links follow the documentation rules (#27)

- `app/app.json` links move to the public site, as DOCUMENTATION-RULES (bifrost-support, Addresses) requires: `help` is `https://docs.bifrost.origo.is/en-us/subscription-billing/` (the app page that bifrost#104 publishes), and `privacyStatement` and `EULA` are `https://docs.bifrost.origo.is/en-us/licensing/privacy/` and `.../licensing/eula/`, as for Foundation and Attachments. The version is unchanged.
- The app has no Business Central pages, so the site has no help instance for it. `contextSensitiveHelpUrl` cannot be removed, because AppSourceCop requires it (AS0051 is an error), so it now points at the app's own page, `https://docs.bifrost.origo.is/{0}/subscription-billing/`, instead of the help instance `.../{0}/help/subscription-billing/` that does not exist and never will.
- `tools/Test-HelpLinks.ps1` checks the app.json links too: `help`, `privacyStatement` and `EULA` must be on `https://docs.bifrost.origo.is/`, and `contextSensitiveHelpUrl` must be the help instance when the app has pages and the app page when it has none. For an app without pages it no longer needs `-DocsPath`, because there is no help page to look up; with pages it checks every slug in both locales as before. It passes for the repo.

### Fixed (2026-10-15) - ContractParameterKeys guard passes for the repo (#26)

- `tools/Test-ContractParameterKeys.ps1` reported 388 problems on main. Two code structures hid each type's own keys from it; the contracts and the code otherwise agreed. The guard itself is unchanged and now passes with no allow-list (`Every contract parameter is a key the code reads, and every key the code reads is declared (0 allow-listed).`); its self-tests pass.
- Reads: every Impl ran its write through `Sub Write Process ori` (10035059), whose dispatcher called the `PerformWrite` of all 18 types, so each type appeared to read every other type's keys. Each Impl now has `TableNo = "Message Argument ori"` and an `OnRun` that calls its own `PerformWrite`, and `ExecuteBifrostTask` runs `Codeunit.Run(Codeunit::"<the Impl>", Argument)`. The isolation is the same (a failed write rolls back on its own and is answered with `RespondWithLastError`; `Omit Commit` still runs inline). `Sub Write Process ori` is deleted and its id 10035059 is free.
- Declarations: `Sub Contract Parts ori` (10035075) built every type's parameters in one `GetParameters` case over type names, through helpers that took the key as a variable. Each domain now has its own procedure (`LineCreateParameters`, `GetLinesParameters`, `InvoiceParameters`, `BillingProposalParameters`, `BillingDocumentsParameters`, `BillingPreviewParameters`, `SetTemplateFilterParameters`, `RenewalExtendParameters`, `RenewalQuoteParameters`, `UsageImportParameters`, `UsageProcessParameters`, `DeferralReleaseParameters`, `AnalysisParameters`, `ImportParameters`) that names its keys literally in `ContractMgt.Parameter`, and each Impl's `GetParameters` calls its own. The parameter texts, types, defaults and allowed values are unchanged. `GetParameters(MessageType)` stays for the four blocked types and returns no parameters.
- `Sub Helper ori` (10035058) `GetSubjectOr` takes the request and the key first (`GetSubjectOr(RequestJson, 'contractNo', Argument, true)`), like every other reader, so a key read from the subject or the request counts as a read (Renewal.CreateQuote reads nothing else).
- `BIFROST SubBil ori` no longer lists the deleted codeunit.
- The codeunits that now run themselves are `Sub Line Create Impl ori` (10035036), `Sub Con GetLines Impl ori` (10035037), `Sub Con CrInvoice Impl ori` (10035038), `Sub Con PrvInvoice Impl ori` (10035039), `Sub Vend GetLines Impl ori` (10035042), `Sub Vend CrInvoice Impl ori` (10035043), `Sub Vend PrvInv Impl ori` (10035044), `Sub Bil CrProposal Impl ori` (10035045), `Sub Bil CrDocs Impl ori` (10035046), `Sub Bil PrvDocs Impl ori` (10035047), `Sub Ren Extend Impl ori` (10035051), `Sub Ren CrQuote Impl ori` (10035052), `Sub Usg Process Impl ori` (10035054), `Sub Def Release Impl ori` (10035055), `Sub Ana Recalc Impl ori` (10035056) and `Sub Helper ori` (10035058).

### Changed (2026-10-15) - help states the setup preconditions per type (#44, part)

- `Sub Contract Parts ori` (10035075) adds a precondition to the effect chapter of the 14 types that read Subscription Billing records they do not create (Line.Create, the six customer and vendor contract types, the three Billing types, Renewal.Extend and Renewal.CreateQuote, Usage.ImportData and Import.CreateContracts): the record must exist, and writing it with `Data.Records.Set` needs the Bifrost Setup write guard Open or Change Log coverage, because the guard is Blocked by default. Usage.Process, Deferral.Release and Analysis.Recalculate need no prepared record and say nothing more.
- Checked: no running type's contract claims end-to-end operation, indexation or a Business Central version. None of these types suggests the job queue route, so none needs BIFROST Force ori.
- Left to the branches that rewrite them: the help, errors and effect of `Contract.UpdateLineDates`, `Contract.UpdateExchangeRates` and the three PriceUpdate types (the "Business Central 28.4" wording and the irreversible effect of the blocked types), and the README's Known issues section. The `app.json` description is release-manager territory.
- Tests: `Sub Help Accuracy Tst ori` (95772) asserts the precondition on the 14 types, its absence on the three others, and the absence of end-to-end, indexation and version claims.

### Changed (2026-10-15) - Icelandic glossary for customers, vendors, contracts and posting (Gunnar 14.10, core#702)

- 37 `is-IS=` comments in 12 implementation codeunits follow the Bifröst glossary: the BC Customer is `viðskiptamaður` (was `viðskiptavinur`), the BC Vendor is `lánardrottinn` (was `birgir`), and posting is `bóka` throughout (`bókar`, `óbókaður`, `bókað`; was `bókfæra`).
- The contract records have one name each: `áskriftarsamningur viðskiptamanns` (Customer Subscription Contract; was also `viðskiptavinasamningur`, `viðskiptasamningur` and `áskriftarsamningur viðskiptavinar`) and `áskriftarsamningur lánardrottins` (Vendor Subscription Contract, as in Microsoft's caption; was `birgjasamningur` and `birgjaáskriftarsamningur`). Microsoft's own Subscription Billing caption for the customer contract says `viðskiptavinar`; the Bifröst glossary's BC Customer word wins here so one word names the customer everywhere.
- The labels of `Contract.UpdateLineDates`, `Contract.UpdateExchangeRates` and the three PriceUpdate types are left to the branches that rewrite those types.
- The is-IS xlf is regenerated.

### Fixed (2026-10-15) - BIFROST SubBFull ori grants what the message types call (#42)

- `BIFROST SubBFull ori` (permissionsetextension 10035063 on `BIFROST Full ori`) listed 23 codeunits and missed `Sub Contract Parts ori` (10035075), which `Sub Ana Recalc Impl ori` (10035056), `Sub Bil CrDocs Impl ori` (10035046), `Sub Bil CrProposal Impl ori` (10035045) and `Sub Bil PrvDocs Impl ori` (10035047) call. It now has `IncludedPermissionSets = "BIFROST SubBil ori"` instead of its own list, so the full set grants exactly what `BIFROST SubBil ori` grants and the two cannot drift again. New objects go into `BIFROST SubBil ori` only.
- `BIFROST SubBil ori` (10035062) also grants `Sub Registration ori` (10035060), the subscriber that registers the app with Foundation's App Registry.
- Tests: `Sub Perm Full Tst ori` (95771, TestPermissions Restrictive) builds the contracts of the four types and the chapters of `Sub Bil CrProposal Impl ori` (10035045) with only `BIFROST Full ori` in the session. The test app depends on Microsoft's Permissions Mock for `Library - Lower Permissions`.

### Fixed (2026-10-15) - Import.CreateContracts imports explicit comment lines again (#39, closes #6)

- `Subscription.Import.CreateContracts` (`Sub Imp CrContr Impl ori`, 10035057) reads a new optional request flag `allowCommentLines` (boolean, default false). With it, staged `Imported Subscription Line` rows whose `Sub_ContractLineType` is Comment are skipped by the SubscriptionLines stage and turned into contract comment lines by the ContractLines stage, through Microsoft's `Create Sub. Contract Line`. Comment is also the value of a row whose line type was never set, so the opt-in is how the caller says the Comment rows are meant.
- Without the flag the #6 guard is unchanged: a Comment row fails the SubscriptionLines stage with `LineTypeRequiredErr`, whose text now names the real line types (Item, G/L Account, or Comment with `allowCommentLines`). A call that runs ContractLines without SubscriptionLines refuses such a row in ContractLines too, so an omitted line type never becomes a comment line.
- When the call also runs SubscriptionLines, the ContractLines stage skips the rows that stage failed (a Comment row without the opt-in, or a row whose Subscription Line was not created). The default four-stage call therefore no longer leaves a comment contract line behind for a failed row (#6 decision d, AC-8).
- Every stage entry in the response carries a new `skipped` count. The contract chapters (parameters, response, effect, notes and a comment-line example) document the flag and the line type rules.
- `RunSubscriptionLines` no longer calls `SetLoadFields` twice on a record it then modifies and passes to Microsoft's codeunit.
- Tests: `Sub Imp CrContr Tst ori` (95705) covers an omitted type refused, the default call creating no contract line, ContractLines alone refusing a Comment row, an opted-in Comment row creating the comment line, an explicit Item row creating its Subscription Line, and the documented parameter. New shared seeding codeunit `Sub Test Library ori` (95770).
- The is-IS xlf is regenerated, which also adds the two units main was missing.

### Fixed (2026-10-06) - price update filter validation and Icelandic keywords (PR #25)

- `Sub PU SetFilter Impl ori` (10035048) validates the caller's `filter` with
  Foundation's `Message Argument ori.ApplyTableView` before applying or storing it.
  Invalid views return a structured error and preserve all template filters.
  `Sub PU Filter Tst ori` (95708) covers valid customer/vendor/subscription/line views,
  malformed and unknown fields, required values and explicit clearing.
- `Sub PU CrProposal Impl ori` (10035049) uses distinct Icelandic search terms;
  the regenerated translation matches the AL source and Developer note.

### Changed (2026-10-05) - align with Bifrost Foundation 28.0.1

- The Foundation dependency floor is **28.0.1.0** in `app/app.json` and `test/app.json`, the same floor as Bifrost Language Models and Bifrost Attachments.
- `tools/` carries Foundation's source guards. The Source Guards workflow runs the checks that already pass on Attachments: no call stack in answers, validated table views, no obsolete, permission coverage, and Icelandic keyword counts. Contract-parameter and mixed-language guards are copied but not wired in.
- Help Links is not wired in until `businesscentralal/bifrost` main has `help/subscription-billing/`.

### Fixed (2026-10-01) - Billing.CreateProposal is irreversible (issue #22)

- `Subscription.Billing.CreateProposal` now declares effect `irreversible`. Microsoft Subscription
  Billing's `CreateBillingProposal` commits the proposal lines every `CommitBatchSize` (50) contracts,
  so the run cannot roll back with the caller's transaction. The `changes` text and the notes say so.
- The contract test asserts the new effect and that the six types that only write inside the caller's
  transaction (Line.Create, Contract.GetLines, VendorContract.GetLines, PriceUpdate.SetTemplateFilter,
  PriceUpdate.CreateProposal, Analysis.Recalculate) stay `write`, and the three previews stay `read`.

### Removed (2026-10-01) - markdown help (issue #19)

- `GetMessageHelpAsMarkdownDocument` is gone from all 22 message type codeunits, following its
  removal from Foundation's `Msg Interface ori` (core#198). Every type describes itself only through
  its contract chapters, which `Help.Implementation.Get` returns.
- Deleted the ten markdown help codeunits `Sub <Domain> Help ori` (ids 10035065-10035074, now free)
  and their permission lines.
- Tests read the contract chapters through `Msg Contract Mgt ori.GetContract` instead of the markdown.
- Pinned Bifrost Foundation 28.0.0.186, the first build without the procedure, in the app and the test app.
- The contract and interface procedures of the message type codeunits are written one statement per
  line, which clears the CodeCop AA0018 warnings.

### Changed (2026-10-01) - help facts moved into the contract chapters (issue #18)

- Every fact the markdown help still carried, checked against the code, is now in a contract chapter:
  per-type subject use and target, parameters with defaults, date format and allowed values, the full
  response fields, the error texts the code answers with, per-type `changes` and `preconditions`,
  related types and domain workflows, and an overview, notes and examples for every type.
- Where the old help or the earlier contract disagreed with the code, the chapters now follow the code;
  for example the PreviewInvoice response fields, the CreateQuote `salesQuoteNo` field, the Usage.Process
  step order, and Analysis.Recalculate's `contractNo`, which narrows only the counts.

### Fixed (2026-09-30) - Foundation floor, is-IS xlf, Recalculate effect (post-#20) (#21)

- Pinned Bifrost Foundation to 28.0.0.166 in the app and the test app. 28.0.1.0 is not a
  published Foundation build, and 28.0.0.166 is the first build that contains the contract builders.
- Added is-IS translations for the 44 new keyword and selection labels across the 22 message
  implementations.
- Declared `Subscription.Analysis.Recalculate` as a write. Its effect, idempotency and description
  follow Create Contract Analysis: the report adds analysis entries and skips a line that already
  has an entry for the current month, so the operation stays idempotent. The selection text no
  longer says read-only, and the batch effect test expects `write`.
- The discovery test reads keywords and selection text through `Msg Discovery ori`. Foundation
  28.0.0.166 does not declare those procedures on `Msg Interface ori`.
- `Sub Contract Batch2 Tst ori` resolves message types with `Enum::"Message Type ori".FromInteger`,
  the same method call as the first batch.
- Related chapters now include the links the help already names for the blocked contract operations,
  price-update perform, renewal quote, deferral release, analysis recalculate and import.

### Added (2026-09-29) - message type contracts (issue #18)

- All 22 Subscription Billing message types now expose Foundation contract chapters for their
  envelope, target, parameters, response, errors, effect, metering and related message types.
- Discovery metadata is available for every type, including bilingual selection text and keywords.
- Added batch conformance tests for contract presence and operation effects, and raised the
  Bifrost Foundation dependency to 28.0.0.166, which contains the contract builders.
- Corrected contract parameters and response fields to match the customer invoice, usage and
  analysis implementations, and added regression coverage for dedicated discovery text.

### Security

- Default (release) builds no longer ship the test app's internalsVisibleTo grant; the strip moved to PipelineInitialize.ps1 because Alpaca never ran PreCompileApp.ps1 (core#129).
### Changed (2026-09-25) - latest Foundation CI build

- The app builds against the latest Foundation CI build, with a Foundation floor of 28.0.0.0.
- AL-Go core probe for `bc-origo-bifrost-core`: `1.0.0.110` → `latest` (`release_status` remains `latestBuild`).

### Added (2026-09-18) - PreviewDocuments Foundation skip/take (issue #8)

- `Subscription.Billing.PreviewDocuments` now calls Foundation `EvaluateSkipTake` (omit→0/100, negatives Error, take clamped to 1000).
- Response adds `skip`, `take`, `hasMore`; `documentCount` is the unpaginated group total while `documents` is the page.
- Help documents `## Pagination Limits` (max 1000). No product clamp below Foundation's 1000.
- Bifrost Foundation Exact pin `28.0.0.100` → `28.0.0.110`; AL-Go core probe `1.0.0.100` → `1.0.0.110` (latestBuild + Exact).
- New test codeunit 95705 `Sub Bil PrvDocs SkipTst ori`.

### Changed

- App logo: new Bifröst wordmark with "Powered by origo." tagline; app name renders in the blank space above the wordmark, tagline position unchanged.
- `privacyStatement` and `EULA` in `app.json` now point at the Bifrost Foundation privacy and EULA pages (<https://businesscentralal.github.io/bifrost/en-us/foundation/privacy/> and <https://businesscentralal.github.io/bifrost/en-us/foundation/eula/>), and the Application Insights connection string now uses the shared Bifrost telemetry resource.

### Fixed (2026-09-17) - Icelandic translations and AL Comment authority (PR #7)

- Icelandic translations in Subscription Billing were reviewed and corrected (terminology,
  grammar, plurals, spelling, and consistency). The AL `Comment = 'is-IS=…'` authority on
  Label declarations was brought into line with the generated `.xlf` targets so a future
  xlf regeneration cannot silently revert the corrections.

### Reviewed (2026-09-07) - Setup Wizard action rollout

- Checked against the wave-wide Setup Wizard action rollout: this app has no setup page of its own
  (`Sub Registration ori` registers with `Setup Page Id = 0` by design, asserted by `Sub Registration
  Tst ori`), so there is no page to add the action to. No functional change.

### Changed (2026-09-07) - tests run on Foundation's public API

- The test app no longer depends on Bifröst Foundation's internals: Bifrost Subscription Billing - Tests has been removed
  from Foundation's `internalsVisibleTo`, and the test suite compiles and runs against a Foundation
  package that does not grant it. No test code had to change - the suite never touched a Foundation
  internal.

### Setup notifications and wizard (2026-09-07)

- Across the Bifröst family, setup notifications now live only on Bifröst Foundation's **Bifrost
  Setup** page, and their only action is "Start setup wizard". A dependent app never raises a
  notification of its own; it makes itself known to Foundation instead.
- New codeunit 10035060 `Sub Registration ori` (internal) subscribes once to
  `App Registry ori.OnRegisterApps` and calls `AddApp` with this app's own module id, its display
  name and setup page id `0` - this app has no setup page. Foundation's registry then reports its
  HTTP status and credential counts alongside every other Bifröst app.
- Nothing was removed: this app never raised a setup notification and has no notification-action
  codeunit.
- New test codeunit 95704 `Sub Registration Tst ori` asserts that Bifrost Subscription Billing
  appears in `App Registry ori.GetApps` under the module id resolved from the test app's own
  dependency list, so the registration cannot be dropped unnoticed.

### Release notes

- **Version 29.0.0.0, not 28.x.** (Superseded 2026-10-14: Gunnar reset the version to 28.0.0.0 before the first AppSource publish; see the Unreleased entry. Original rationale kept below.) The predecessor *Origo Cloud Events Subscription Billing* had
  already reached 28.x, and this is an in-place successor with the same app id, so the version had
  to move forward. The sibling Bifröst apps sit at 28.x because they are new app identities. The
  app still targets `application`/`platform` 28.0.0.0 and runtime 17.0 - the major number is a
  release counter here, not a Business Central version.
- **This app adds no setup surface of its own, on purpose.** It has no setup table, no setup page,
  no secrets and no outbound HTTP: every message type calls Microsoft's Subscription Billing app
  in-process, and everything it needs is configured in Microsoft's own Subscription Billing setup.
  There is therefore no `Apps` group action and no Secret Store registration, unlike the sibling
  connectors that talk to an external service. It does register itself with Foundation's
  `App Registry ori` (setup page id `0`) so the Bifröst Setup page can list it.
- **`EULA` in `app.json` still points at the Cloud Events terms of use**
  (`..._Origo_BC_Cloud_Events_Terms_of_Use_-1-.pdf`). That is a real external legal document; it is
  left untouched until legal/marketing publish a Bifröst version.

### Known issues

- Four message types are registered and discoverable but always return a structured error instead
  of performing the operation, because Microsoft exposes no public API for them in Business Central
  28.4: `Subscription.Contract.UpdateLineDates`, `Subscription.Contract.UpdateExchangeRates`,
  `Subscription.PriceUpdate.CreateProposal` and `Subscription.PriceUpdate.Perform`. The procedures
  that would have to become public (`Customer Subscription Contract.UpdateServicesDates()`,
  `Subscription Header.UpdateServicesDates()`, codeunit 8058 `Update Sub. Lines Term. Dates`, and
  the price-update equivalents) are `internal` in Microsoft's app. Each error names them and points
  at the client action that does the job today. They stay registered so the contract is discoverable
  and so they start working the moment Microsoft opens the API; re-verified in the 2026-09-06
  end-to-end run (rows 8, 9, 19, 20 of the test report).

### Security (2026-09-07)

- `Subscription.VendorContract.CreateInvoice` stamped the caller's `vendorInvoiceNo` onto the
  purchase document by assigning the field directly. That skipped the field's own validation, which
  is where Business Central enforces the vendor's duplicate-invoice-number control - the same
  vendor invoice number could be booked twice under two different documents. The value now goes
  through `Validate`, so a duplicate is refused the way it is refused in the user interface.
- `Subscription.PriceUpdate.SetTemplateFilter` passed the caller's `filter` straight into
  `RecordRef.SetView`. A malformed view raised Business Central's own parser error, which names
  neither the parameter that was wrong nor the shape it should have had, and can quote internals of
  the table being opened. The call is now guarded and answers with the documented contract instead.
- `Subscription.Usage.Process` read the entry number out of the message subject with an unguarded
  `Evaluate`. A subject that is not a number now produces a message that names the subject and the
  two ways to supply the entry number, instead of a raw conversion error.
- `Subscription.Contract.GetLines` read `subscriptionLineEntryNos` without checking that each
  element was a value, and built an unbounded filter expression from it. Both `GetLines` types now
  share one helper that rejects anything that does not read as a whole number and keeps the filter
  inside the length Business Central allows - covered by five new unit tests.

### Performance (2026-09-07)

- `Subscription.Billing.CreateDocuments` compared every Billing Line it read back against a list of
  the entry numbers it had consumed, once per row against everything already accumulated. The three
  running sets are dictionaries now, so each test is a single lookup rather than a walk. Its two
  partner probes ask `IsEmpty` instead of `Count`, since only the answer "any at all" was used.
- `Subscription.Billing.PreviewDocuments` grouped the proposal by reading the table once to collect
  the group keys and then twice more per group - a `Count` and a `FindSet` each. It is one pass now,
  accumulating per group as the rows arrive, with the reporting order unchanged.
- `Subscription.Deferral.Release` counted unreleased deferrals up to twelve times per call on two
  columns that carry no index. The four pre-run counts are taken once and the over-release
  precondition reuses two of them.
- `Subscription.Contract.GetLines` read the Subscription Header once per candidate line to compare a
  single field. The answer is now read once per header and remembered, with `SetLoadFields` on it.
- `Subscription.VendorContract.GetLines` read every unassigned Subscription Line and sorted out the
  caller's selection in memory. The selection is pushed into the database filter instead.
- `SetLoadFields` added to nine watermark and scan reads that use one or two fields
  (`Sub Ana Recalc` (10035056), `Sub Line Create`, `Sub Con CrInvoice`, `Sub Con PrvInvoice`,
  `Sub Vend CrInvoice`, `Sub Vend PrvInv`, `Sub Ren CrQuote`, `Sub Bil PrvDocs` (10035047)).

### Fixed (2026-09-07)

- Icelandic translations for the `Subscription.Contract.UpdateLineDates` and
  `Subscription.Contract.UpdateExchangeRates` known-issue errors quoted the Business Central client
  action names in plain English quotes. They now use Icelandic quotation marks with the English
  name kept in parentheses for clarity: `„Uppfæra dagsetningar áskriftarlína“ ("Update Subscription
  Line Dates")` and `„Uppfæra gengi“ ("Update Exchange Rates")`.
- The same two Icelandic strings read "Subscription Billing appi Microsoft" - "appi" used as a
  stray separate word instead of the correct Icelandic dative compound. Fixed to "Subscription
  Billing-forriti Microsoft".

### Fixed (2026-09-06)

- `AllTypes_ReturnAHelpDocument` and `AllTypes_HelpDocumentsTheRequestAndResponse` never actually
  exercised the help documents: they built a temporary `Message Argument ori` without inserting it,
  and `GetResponseText` calls `CalcFields` on the `Response Content` BLOB, which reads back empty
  for a record that is not in the (temporary) table. Both tests now `Insert()` the record, matching
  the sibling apps. This was observation 1 in the 2026-09-06 test report - a test defect, not an app
  defect; the shipped help documents were always correct, which is why the live API returned them.
- The test app no longer builds its lines into the shared `DEFAULT` AL Test Suite. `Sub Test
  Install ori` now owns the `SUBSCRIPTI` suite - the name `tools/Run-BifrostTests.ps1` derives from
  the test app name - and a new `Sub Test Upgrade ori` (95703) refreshes it on republish. Without
  the upgrade codeunit an in-place version upgrade never re-ran `OnInstallAppPerCompany`, so on
  bc28-is the suite kept other apps' test codeunits and this app's tests were never discovered
  (observation 2 in the 2026-09-06 test report).

### Changed (2026-09-06)

Documentation consolidated onto the Bifröst documentation site.

- All public documentation moved to <https://businesscentralal.github.io/bifrost>. Product documentation is at
  `/en-us/subscription-billing/` and in-product help at `/en-us/help/subscription-billing/`, both
  available in English and Icelandic. The `app/docs/` folder is gone; this repository now keeps only
  `README.md`, `CHANGELOG.md` and code.
- `help` and `contextSensitiveHelpUrl` in `app/app.json` repointed from the retiring
  `origopublic.blob.core.windows.net` storage account to
  <https://businesscentralal.github.io/bifrost>, where the site is actually published. They move to
  `bifrost.origo.is` once that DNS record exists. `supportedLocales` is unchanged
  (`en-US`, `is-IS`).
- The end-to-end message-type test report moved from `app/docs/` to `test/reports/`. It is internal
  and is not published to the documentation site.
- The one-off developer scripts (`scripts/build.sh`, `deploy.sh`, `getsymbols.sh`, `mcp.sh`) removed.
  Build locally with `alc.exe` and publish with the Bifröst tooling described in the README.

### Changed

Migrated from *Origo Cloud Events Subscription Billing* to **Bifrost Subscription Billing**,
following the same procedure used for the other Cloud Events -> Bifrost apps
(`bc-origo-bifrost-core/tools/migration/MIGRATION_GUIDE.md`). The app was never published, so
the app id and every object id keep their identity (offset 0) - this is an in-place rename, not
a side-by-side install.

- Namespace `Origo.APP.CloudEvents.SubscriptionBilling` -> `Origo.Bifrost.SubscriptionBilling`
  (tests: `Origo.Bifrost.SubscriptionBilling.Test`).
- Dependency on *Origo Cloud Events Core* replaced by **Bifrost Foundation** 28.0.0.0.
- Every object loses its `CE ` prefix; the `Sub`/`Bil`/`Con`/`Vend`/`PU`/`Ren`/`Usg`/`Def`/`Ana`/
  `Imp` abbreviations are unchanged. Renames (old -> new):

  | Old | New |
  | --- | --- |
  | `CE Sub Line Create Impl ori` | `Sub Line Create Impl ori` |
  | `CE Sub Con GetLines Impl ori` | `Sub Con GetLines Impl ori` |
  | `CE Sub Con CrInvoice Impl ori` | `Sub Con CrInvoice Impl ori` |
  | `CE Sub Con PrvInvoice Impl ori` | `Sub Con PrvInvoice Impl ori` |
  | `CE Sub Con UpdDates Impl ori` | `Sub Con UpdDates Impl ori` |
  | `CE Sub Con UpdFCY Impl ori` | `Sub Con UpdFCY Impl ori` |
  | `CE Sub Vend GetLines Impl ori` | `Sub Vend GetLines Impl ori` |
  | `CE Sub Vend CrInvoice Impl ori` | `Sub Vend CrInvoice Impl ori` |
  | `CE Sub Vend PrvInv Impl ori` | `Sub Vend PrvInv Impl ori` |
  | `CE Sub Bil CrProposal Impl ori` | `Sub Bil CrProposal Impl ori` (10035045) |
  | `CE Sub Bil CrDocs Impl ori` | `Sub Bil CrDocs Impl ori` (10035046) |
  | `CE Sub Bil PrvDocs Impl ori` | `Sub Bil PrvDocs Impl ori` (10035047) |
  | `CE Sub PU SetFilter Impl ori` | `Sub PU SetFilter Impl ori` |
  | `CE Sub PU CrProposal Impl ori` | `Sub PU CrProposal Impl ori` |
  | `CE Sub PU Perform Impl ori` | `Sub PU Perform Impl ori` |
  | `CE Sub Ren Extend Impl ori` | `Sub Ren Extend Impl ori` |
  | `CE Sub Ren CrQuote Impl ori` | `Sub Ren CrQuote Impl ori` |
  | `CE Sub Usg Import Impl ori` | `Sub Usg Import Impl ori` |
  | `CE Sub Usg Process Impl ori` | `Sub Usg Process Impl ori` |
  | `CE Sub Def Release Impl ori` | `Sub Def Release Impl ori` |
  | `CE Sub Ana Recalc Impl ori` | `Sub Ana Recalc Impl ori` (10035056) |
  | `CE Sub Imp CrContr Impl ori` | `Sub Imp CrContr Impl ori` |
  | `CE Sub Helper ori` | `Sub Helper ori` (10035058) |
  | `CE Sub Write Process ori` | `Sub Write Process ori` |
  | `CE Sub Msg Type ori` (enum extension) | `Sub Msg Type ori` |
  | `CE Sub Bil Obj ori` (permission set) | `BIFROST SubBil ori` |
  | `CE Sub Bil Full ori` (permission set ext.) | `BIFROST SubBFull ori` |
  | `CE Sub Bil Read ori` (permission set ext.) | `BIFROST SubBRead ori` |

  Message type keys (`Subscription.<Domain>.<Action>`) are unchanged - they are the external API
  contract.

- Help text for all 22 message types moved out of their Impl codeunits into 10 new per-domain
  Help codeunits (`Sub <Domain> Help ori`, ids 10035065-10035074: Line, Con, Vend, Bil, PU, Ren,
  Usg, Def, Ana, Imp), matching the domain-help pattern used by Bifrost Foundation and Bifrost
  Nornir. Each Impl codeunit's `GetMessageHelpAsMarkdownDocument` now delegates to its domain's
  Help codeunit; the Markdown text itself is unchanged.
- No setup table or setup page extension existed in the Cloud Events version of this app, so
  there was nothing to move out of Foundation's `Setup ori` page for this migration.
- App renamed to **Bifrost Subscription Billing**, custom logo, help/contextSensitiveHelpUrl
  updated to the `BifrostSubscriptionBilling` blob path. One Icelandic caption paraphrase
  ("Atburðir í skýinu - áskriftir") was found and replaced with "Bifröst - áskriftir"
  (`BIFROST SubBil ori`); no other Icelandic paraphrases of the old brand were found.
- Repository renamed from `origo-bc-cloudevents-subscriptionbilling` to
  `bc-origo-bifrost-subscription-billing`.

### Notes

- The `EULA` URL still points at a document named `..._Cloud_Events_Terms_of_Use...` on the
  Origo CDN - left as-is because it is a real external legal document, not a code artifact;
  flag for legal/marketing to reissue under the Bifrost name on their own schedule.
- A Foundation-wide "Apps" action group (for setup pages like this one to hang an action off of)
  and a Foundation-wide secret store are both being built in parallel; this app has no setup page
  today, so neither applies yet.

## [Legacy 28.0.0.0] - 2026-09-01 (predecessor *Origo Cloud Events Subscription Billing*, pre-rename)

### Added

Initial release. Adds Bifrost message types for the Microsoft Dynamics 365 Business Central
Subscription Billing app, so an agent can drive Subscription Billing without manual UI steps.

Message types, all named `Subscription.<Domain>.<Action>`:

- **Commitments** - `Subscription.Line.Create`
- **Customer contracts** - `Subscription.Contract.GetLines`, `Subscription.Contract.CreateInvoice`,
  `Subscription.Contract.PreviewInvoice`, `Subscription.Contract.UpdateLineDates`,
  `Subscription.Contract.UpdateExchangeRates`
- **Vendor contracts** - `Subscription.VendorContract.GetLines`,
  `Subscription.VendorContract.CreateInvoice`, `Subscription.VendorContract.PreviewInvoice`
- **Billing pipeline** - `Subscription.Billing.CreateProposal`,
  `Subscription.Billing.CreateDocuments`, `Subscription.Billing.PreviewDocuments`
- **Price updates and indexation** - `Subscription.PriceUpdate.SetTemplateFilter`,
  `Subscription.PriceUpdate.CreateProposal`, `Subscription.PriceUpdate.Perform`
- **Renewal and lifecycle** - `Subscription.Renewal.Extend`, `Subscription.Renewal.CreateQuote`
- **Usage-based billing** - `Subscription.Usage.ImportData`, `Subscription.Usage.Process`
- **Deferrals, analysis and migration** - `Subscription.Deferral.Release`,
  `Subscription.Analysis.Recalculate`, `Subscription.Import.CreateContracts`

### Fixed before first release

Found by running every message type against a Business Central 28.4 container and corrected
before submission:

- `Subscription.VendorContract.GetLines` ignored `subscriptionLineEntryNos` and attached every
  eligible Subscription Line instead of the ones named. Array parameters are now read through
  one shared helper that also rejects a value that is present but is not an array, rather than
  silently falling back to the default - the same helper now backs `subscriptionPackageCodes`,
  `steps` and `stages`.
- `Subscription.Billing.CreateDocuments` started a fresh copy of Microsoft's document-creation
  codeunit instead of the configured one, so the interactive "Create Customer Billing Docs"
  request page opened and the call failed outright in an unattended session.
- `Subscription.Contract.CreateInvoice` and `Subscription.VendorContract.CreateInvoice`
  reported the documents and line counts of *earlier* runs when Business Central billed
  nothing new. They now report only what the call produced and say so when nothing was billed;
  the vendor type additionally no longer re-stamps `vendorInvoiceNo` onto an earlier document.
- `Subscription.Billing.CreateDocuments` reported no documents at all when `postDocuments` was
  true, because posting archives the proposal rows it read them back from. It now reads the
  posted documents from the Billing Line Archive and marks each with `"posted": true`. When the
  run fails part way through it now names the documents Business Central had already committed
  and returns `"rolledBack": false`, instead of failing without saying what survived.
- `Subscription.Renewal.CreateQuote` aborted with Business Central's generic *"An error
  occurred and the transaction is stopped"* whenever Microsoft's renewal codeunit failed,
  because it caught that codeunit's error after having already written the renewal lines.
- `Subscription.Usage.ImportData` stamped the Usage Data Blob as already imported, so Microsoft's
  connector skipped it and asked the client to upload a file - a callback that cannot be
  answered in an unattended session.
- `Subscription.Usage.Process` reported each stage using the status Business Central had left
  standing from the previous stage, so a stage that succeeded after an earlier failure was
  reported as an error carrying the earlier stage's message. It also gained a
  `CreateImportedLines` step, so a file whose first parse failed on a setup problem can be
  re-parsed without re-sending it.
- `documentType` and `processingStatus` came back as the caller's language caption, or as a
  bare enum ordinal. Both are now stable English tokens an integration can switch on.
- The `BIFROST SubBFull ori` permission set extension granted execute rights on only two
  codeunits, so a user with full Bifrost access could not actually invoke any Subscription
  Billing message type.
- `Subscription.Deferral.Release` accepted `postingDate` and `postUntilDate` and silently ignored
  both. Microsoft's report takes them from its request page, which an external app cannot set, so
  the report released everything eligible up to the work date and posted it under the work date -
  while the response reported only the count inside the window the caller asked for. Asking to
  release up to 2026-03-31 released 29 customer deferrals up to 2026-09-01 and reported 9. The
  two dates are now enforced as a precondition: the call is refused when the report would post
  under a different date or reach past `postUntilDate`, the counts cover every deferral actually
  released, and a run that overshoots anyway is flagged in the response.

### Known limitations

Four message types are registered and discoverable but return a structured error explaining that
Microsoft has not exposed a public API for the operation in Business Central 28.4. They are
`Subscription.Contract.UpdateLineDates`, `Subscription.Contract.UpdateExchangeRates`,
`Subscription.PriceUpdate.CreateProposal` and `Subscription.PriceUpdate.Perform`. Each error names
the exact Microsoft procedure that would need to become public and points to the client action that
performs the operation today. See
<https://businesscentralal.github.io/bifrost/en-us/subscription-billing/message-types> for the detail.

### Notes

- No message type deletes data. Ending a subscription is modelled as an end date or a closed flag
  through the Core `Data.Records.Set` message type, not as a hard delete.
- Reads and simple header or line writes are intentionally absent; the Core `Data.Records.Get` and
  `Data.Records.Set` message types already cover them.
