---
title: Set up Bifrost Subscription Billing
---

Open **Assisted Setup**, then **Set up Bifrost Subscription Billing**. The wizard introduces subscription contracts and lines, billing, usage, price updates, renewals, deferrals, analysis and migration. It runs within the signed-in user's permissions.

1. Choose **Show operations** to open the installed Bifrost Message Types list. **Documentation** opens the Subscription Billing documentation.
2. Review access. `BIFROST SubBil ori` permits operations within the user's existing business-data access. Assign `BIFROST SubPost ori` separately for posting: posting billing documents, creating billing documents with posting switched on and releasing deferrals. Users also need the appropriate Foundation permissions. **Open Users** and **Open Permission Sets** open the standard pages; the wizard assigns no permissions.

   `BIFROST Read ori` does not grant the message types that change data, but it does not block them either. A user who also has a set that grants execute on all codeunits (Microsoft's D365 sets such as `D365 BUS FULL ACCESS`, or `BIFROST API ori`) can run them, on data the user has rights to change in Business Central. Posting with `Subscription.Billing.PostDocuments`, `Subscription.Billing.CreateDocuments` with `postDocuments` = true and `Subscription.Deferral.Release` still needs `BIFROST SubPost ori`.

   To stop a user, an administrator adds the message types to **Disabled Message Types** on the user's Bifrost group. A user with no group follows the default group. A user's own group does not inherit the default group's disabled list, so add the message types to that group as well.
3. Review the summary and choose **Finish** to mark this assisted setup complete. Closing early preserves its prior completion state. You can run it again later. Subscription Billing makes no outbound HTTP calls, so Foundation's setup wizard shows it as **Not needed** and it needs no HTTP setting.

The operations list shows the Subscription Billing message types for this company only when **Subscription Contract Setup** has at least one number series set: **Subscription Nos.** (Subscription Header No.), **Customer Subscription Contract Nos.**, or **Vendor Subscription Contract Nos.**. A setup record created on install, with those three blank, does not show the operations. Clearing the last series hides them on the next call, without restarting Business Central. `Subscription.Billing.PostDocuments` also requires the permission set `BIFROST SubPost ori`.

The operations list shows the installed message types and their descriptions. Consult a type's help before calling it. Opening the list performs no business operation.

## Events for playbooks

When a billing run of customer contracts is done, the app reports two events to whoever listens through Bifrost Foundation, such as Bifrost Orchestrator. It does not matter how the run was started: Microsoft's pages, the automation job or a message type. Without a listener nothing changes.

| Event | When | Main record | Values |
|---|---|---|---|
| Contract Invoice Created | Once for each unposted sales invoice or credit memo the run created | Sales Header | `contractNo` (empty when the document has several contracts), `contractNos`, `documentType` |
| Contract Billing Finished | Once for each run that created at least one sales document | none | `invoices`, `creditMemos`, `documentNos` (at most 100), `documentNosTruncated`, `postDocuments` |

- Use **Contract Invoice Created** to act on one document, for example filtered on one customer with **Sell-to Customer No.** Use **Contract Billing Finished** to handle the whole run at once, so that a run with hundreds of invoices does not start hundreds of playbooks.
- A run that posts the documents gives no Contract Invoice Created. It gives Contract Billing Finished once, before the posting, with `postDocuments` = true. The event tells that documents were created, not that they were posted: when a playbook starts, a document can be unposted, in posting or posted. Look for the sales document first, then for the posted document through **Pre-Assigned No.**
- A preview, a run that creates nothing, a run that fails while it creates documents and a billing run of vendor contracts give no event. Documents that such a failed run left behind are not reported later.
- A listener that fails does not stop the run when no database transaction is open at the report, which is the case for a run without posting on Business Central 28.4 and later. In a run that posts, and on 28.2 and 28.3, the error reaches the user and the run is rolled back, so a listener must handle its own errors.
