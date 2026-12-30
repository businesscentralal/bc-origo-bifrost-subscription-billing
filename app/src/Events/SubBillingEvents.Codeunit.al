namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.Sales.Document;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;

/// <summary>
/// Collects the sales documents of a billing run of Microsoft's "Create Billing Documents" and reports them when the
/// run is done (issue #210). The header events of that codeunit are raised before the lines exist, so nothing is
/// reported from them. A run that stops with an error never reaches the report, and the next run starts empty.
/// </summary>
/// <remarks>No licence or caller guard: the subscribers run inside every billing run, also for users without Bifrost.
/// They write nothing and must never stop the run.</remarks>
codeunit 10035059 "Sub Billing Events ori"
{
    Access = Internal;
    SingleInstance = true;
    InherentPermissions = X;
    InherentEntitlements = X;

    var
        DocumentNos: List of [Code[20]];
        DocumentTypes: List of [Integer];
        PostingRun: Boolean;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Create Billing Documents", OnBeforeProcessBillingLines, '', false, false)]
    local procedure StartRun(var PostDocuments: Boolean)
    begin
        ClearRun();
        PostingRun := PostDocuments;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Create Billing Documents", OnAfterCreateSalesHeaderFromContract, '', false, false)]
    local procedure CollectContractDocument(var SalesHeader: Record "Sales Header")
    begin
        Collect(SalesHeader);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Create Billing Documents", OnAfterCreateSalesHeaderForCustomerNo, '', false, false)]
    local procedure CollectCustomerDocument(var SalesHeader: Record "Sales Header")
    begin
        Collect(SalesHeader);
    end;

    // Raised when the documents and their lines are written, and before automatic posting.
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Create Billing Documents", OnAfterProcessBillingLines, '', false, false)]
    local procedure ReportRun()
    var
        RunDocumentNos: List of [Code[20]];
        RunDocumentTypes: List of [Integer];
        RunPosts: Boolean;
        Index: Integer;
    begin
        if DocumentNos.Count() = 0 then begin
            ClearRun();
            exit;
        end;
        RunDocumentNos := DocumentNos.GetRange(1, DocumentNos.Count());
        RunDocumentTypes := DocumentTypes.GetRange(1, DocumentTypes.Count());
        RunPosts := PostingRun;
        // Emptied before the first report: a failing listener, or one that starts a new run, finds nothing old.
        ClearRun();

        // A run that posts removes the documents, so only the whole run is reported.
        if not RunPosts then
            for Index := 1 to RunDocumentNos.Count() do
                ReportInvoice(RunDocumentTypes.Get(Index), RunDocumentNos.Get(Index));
        ReportFinished(RunDocumentTypes, RunDocumentNos, RunPosts);
    end;

    local procedure Collect(SalesHeader: Record "Sales Header")
    begin
        DocumentNos.Add(SalesHeader."No.");
        DocumentTypes.Add(SalesHeader."Document Type".AsInteger());
    end;

    local procedure ClearRun()
    begin
        Clear(DocumentNos);
        Clear(DocumentTypes);
        Clear(PostingRun);
    end;

    local procedure ReportInvoice(DocumentType: Integer; DocumentNo: Code[20])
    var
        Reporter: Codeunit "Sub Event Reporter ori";
    begin
        Reporter.SetDocument("Sales Document Type".FromInteger(DocumentType), DocumentNo);
        Report(Reporter);
    end;

    local procedure ReportFinished(RunDocumentTypes: List of [Integer]; RunDocumentNos: List of [Code[20]]; RunPosts: Boolean)
    var
        Reporter: Codeunit "Sub Event Reporter ori";
    begin
        Reporter.SetFinished(RunDocumentTypes, RunDocumentNos, RunPosts);
        Report(Reporter);
    end;

    // Foundation's Raise passes a listener's error on. It can only be contained when no write transaction is open:
    // Codeunit.Run with a return value is not allowed inside one, and this app never commits the caller's work.
    local procedure Report(var Reporter: Codeunit "Sub Event Reporter ori")
    var
        FailedTxt: Label 'A listener to a Subscription Billing event failed.', Locked = true;
    begin
        if Database.IsInWriteTransaction() then
            Reporter.Run()
        else
            if not Reporter.Run() then
                Session.LogMessage('BFSUB-0210', FailedTxt, Verbosity::Warning, DataClassification::SystemMetadata, TelemetryScope::ExtensionPublisher, 'Category', 'Bifrost Events');
    end;
}
