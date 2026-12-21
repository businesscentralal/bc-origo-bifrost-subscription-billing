# Vendor invoice caller guard (#166)

`Subscription.VendorContract.AddLinesToInvoice` requires Foundation's licensed-caller flag before doing any work. The public API remains available. `ExecuteBifrostTask`, `PerformWrite` and `OnRun` all check `AssertIsLicensed` first, including before version checks and request parsing.

| Acceptance criterion | Implementation and regression coverage |
| --- | --- |
| AC1: every work entry point is guarded | `Sub Vend AddToInv Impl ori` checks the argument first at all three entry points. `Sub 166 Guard Tst ori` calls each path with empty input and unsupported versions in 1033/1039, expecting the licence error before any validation error. |
| AC2: direct unlicensed calls fail without writes or sends | The same test codeunit supplies an unlicensed temporary argument against a real due vendor line and unposted purchase invoice. It checks the localized Foundation error, unchanged purchase-header, purchase-line and billing-line counts, unchanged invoice/subscription timestamps, next billing date and amount, and an empty business response. Both languages also run with exactly `BIFROST Full ori`. There is no provider/send operation in this implementation; the guard runs before every business operation. |
| AC3: licensed dispatcher calls still succeed | `Scenario_AC03_Dispatcher_BillsInvoice_EN/IS` reuse `Sub Should Have Tst ori.AddLinesToInvoice_DueVendorLine_PersistsBilling` in 1033/1039. That regression invokes the public dispatcher and verifies added purchase lines, nonzero billed amount and linked billing lines. |
| AC4: existing tests use the dispatcher | `Sub Refusal Tst ori.AssertDomainSelections` invokes `Sub Test Lib ori.Invoke` for this type. Both language variants retain the structured precondition-refusal assertions. |

New test objects: codeunit 95766 `Sub 166 Guard Tst ori`; nonassignable permission set 95765 `Sub 166 Test ori`. Neither extends a product role. The restricted-call tests use the existing product role. The test runner's codeunit isolation rolls back fixtures, including the commits that retain fixtures across expected-error rollback.

The owned test tenant is w129-10 on BC290. Following [Gunnar's bootstrap ruling](https://github.com/businesscentralal/bc-origo-bifrost-subscription-billing/issues/166#issuecomment-7884096543), Foundation and Foundation Tests are compiled locally from core main `ab1013b730310998b28878ee070c39d4f47d226e` as `28.0.26.1010` and published at tenant scope. Microsoft symbols come from `bc_dev_get_symbols`. No live provider is called. External licence-path checks are NOT_RUN under the standing rule.

No page, action, message contract or product text changes. Screenshots: n/a (no changed page or action). No documentation-site impact. Exact-head compile, AL and MCP results and cleanup are recorded in the PR's Current state comment.
