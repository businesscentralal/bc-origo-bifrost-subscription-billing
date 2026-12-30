namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.Sales.Document;
using Origo.Bifrost;

/// <summary>
/// Reports one event of issue #210. It is a codeunit of its own so that "Sub Billing Events ori" can run it with
/// Codeunit.Run, which contains an error from a listener or from reading the document.
/// </summary>
codeunit 10035086 "Sub Event Reporter ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    var
        DocumentNos: List of [Code[20]];
        DocumentTypes: List of [Integer];
        DocumentType: Enum "Sales Document Type";
        DocumentNo: Code[20];
        Posts: Boolean;
        Finished: Boolean;

    trigger OnRun()
    begin
        if Finished then
            RaiseFinished()
        else
            RaiseInvoiceCreated();
    end;

    procedure SetDocument(NewDocumentType: Enum "Sales Document Type"; NewDocumentNo: Code[20])
    begin
        DocumentType := NewDocumentType;
        DocumentNo := NewDocumentNo;
        Finished := false;
    end;

    procedure SetFinished(NewDocumentTypes: List of [Integer]; NewDocumentNos: List of [Code[20]]; NewPosts: Boolean)
    begin
        DocumentTypes := NewDocumentTypes;
        DocumentNos := NewDocumentNos;
        Posts := NewPosts;
        Finished := true;
    end;

    local procedure RaiseInvoiceCreated()
    var
        SalesHeader: Record "Sales Header";
        Events: Codeunit "Bifrost Events ori";
        InvoiceCreated: Codeunit "Sub Inv Created Event ori";
        MainRecord: RecordRef;
    begin
        if not InvoiceCreated.CanRead() then
            exit;
        if not SalesHeader.Get(DocumentType, DocumentNo) then
            exit;
        MainRecord.GetTable(SalesHeader);
        Events.Raise("Bifrost Event Type ori"::"Contract Invoice Created", MainRecord, InvoiceCreated.GetValues(SalesHeader));
    end;

    local procedure RaiseFinished()
    var
        Events: Codeunit "Bifrost Events ori";
        BillingFinished: Codeunit "Sub Bill Finished Event ori";
    begin
        Events.Raise("Bifrost Event Type ori"::"Contract Billing Finished", BillingFinished.GetValues(DocumentTypes, DocumentNos, Posts));
    end;
}
