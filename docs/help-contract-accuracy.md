# Subscription Billing request help

```json
{"type":"Subscription.Deferral.Release","data":{}}
```

Both release dates default to the session work date. The operation covers every eligible
customer and vendor contract deferral; it is not scoped to one contract. When irreversible
confirmation is required, this request returns `ConfirmationRequired` without releasing
anything. Review the returned `expected` count and resend the same request with that count
in `data.expectedCount`. A stale count returns `ConfirmationMismatch`. With confirmation
disabled, the first request can execute. Dates and counts in example responses are illustrative.

All 32 non-read `Subscription.*` types refuse unknown data keys with `UnknownParameter`
before execution, whether root `strict` is omitted, false or true. An unused subject can
still produce a warning without changing status. `Subscription.Billing.PreviewDocuments`
is the read exception: unknown keys produce warnings unless root `strict` is true. Its
`warnings` chapter also describes conditions that would prevent or complicate document creation.

## Usage file example

```text
SubscriptionHeaderNo;CustomerId;CustomerName;SubscriptionId;SubscriptionName;SubscriptionStart;SubscriptionEnd;PeriodStart;PeriodEnd;ProductId;ProductName;Cost;Price;Quantity;CostAmount;Amount
SUB00010;CUST0010;XUSAGE CUSTOMER;XSUB0010;XUSAGE SUBSCRIPTION;2026-08-01;2026-08-31;2026-08-01;2026-08-31;XPRODUCT;XUSAGE PRODUCT;6;10;10;60;100
```

The published `Subscription.Usage.ImportData` example encodes these two lines with CRLF
(`\r\n`), including the final line ending, and keeps `runProcessing: true`. Its supplier
must have a matching UTF-8, semicolon-separated Data Exchange Definition with one header
row and the 16 columns mapped to Usage Data Generic Import fields in this order. Other
suppliers follow their own definition's column order and separator.

Replace the supplier, Subscription Header, customer and supplier-subscription identifiers
with matching records. The customer identity must be present and the supplier subscription
must be connected to the Subscription Line and contract before processing. The fixture and
work date must cover the published August 2026 period. Microsoft marks each successfully
processed generic row Ok; the import header can remain None. File content and dates are not
rewritten during verification. `Subscription.Usage.DeleteData` with `mode: "deleteImport"`
removes the verification import and its derived rows.

## Error codes and compatibility

`Billing.CreateDocuments`, `Billing.PostDocuments` and `Deferral.Release` list
`ConfirmationRequired` and `ConfirmationMismatch`. `Renewal.Extend` identifies an omitted
customer and vendor contract as `MissingParameter`. Both partial-failure help entries retain
their message, explanation and recovery advice under `BusinessCentralError`.
`Billing.CreateDocuments` has a second `BusinessCentralError` entry for a run that fails without creating a
document (#221): `documents` is then empty and `rolledBack` is `true`.

`PriceUpdate.Perform` explicitly includes `code: "BusinessCentralError"` on partial failure.
Existing status, counts, per-line results and `rolledBack: false` remain unchanged. It does
not become confirmation-gated. Foundation already normalizes a missing Error response code;
this app now declares the code itself.

Help chapters remain English in both session languages. Catalogue, refusal and recovery
text remains localized. No new message types, parameters, object IDs or UI elements are added.
