namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.Sales.Document;
using Origo.Bifrost;

/// <summary>
/// The event Contract Billing Finished: one billing run that created at least one sales document. No main record.
/// Values: invoices, creditMemos, documentNos (at most 100), documentNosTruncated and postDocuments.
/// </summary>
codeunit 10035083 "Sub Bill Finished Event ori" implements "Bifrost Event ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    var
        InvoicesTok: Label 'invoices', Locked = true;
        CreditMemosTok: Label 'creditMemos', Locked = true;
        DocumentNosTok: Label 'documentNos', Locked = true;
        TruncatedTok: Label 'documentNosTruncated', Locked = true;
        PostDocumentsTok: Label 'postDocuments', Locked = true;

    procedure GetMainTableId(SetupCode: Code[20]): Integer
    begin
        exit(0);
    end;

    // Reported inside an open transaction in a run that posts, and in every run on Business Central 28.2 and 28.3.
    procedure IsSyncAllowed(SetupCode: Code[20]): Boolean
    begin
        exit(false);
    end;

    procedure GetValueDefinitions(SetupCode: Code[20]; var Definitions: JsonArray)
    var
        InvoicesLbl: Label 'Number of sales invoices the run created.', Comment = 'is-IS=Fjöldi sölureikninga sem keyrslan stofnaði.';
        CreditMemosLbl: Label 'Number of sales credit memos the run created.', Comment = 'is-IS=Fjöldi kreditreikninga sem keyrslan stofnaði.';
        DocumentNosLbl: Label 'Numbers of the unposted documents in the order they were created, at most 100.', Comment = 'is-IS=Númer óbókuðu skjalanna í þeirri röð sem þau voru stofnuð, mest 100.';
        TruncatedLbl: Label 'True when the run created more documents than documentNos holds.', Comment = 'is-IS=Satt þegar keyrslan stofnaði fleiri skjöl en documentNos geymir.';
        PostDocumentsLbl: Label 'True when the run also posts the documents. It does not say that the posting succeeded.', Comment = 'is-IS=Satt þegar keyrslan bókar líka skjölin. Það segir ekki að bókunin hafi tekist.';
    begin
        AddDefinition(Definitions, InvoicesTok, 'integer', InvoicesLbl);
        AddDefinition(Definitions, CreditMemosTok, 'integer', CreditMemosLbl);
        AddDefinition(Definitions, DocumentNosTok, 'array', DocumentNosLbl);
        AddDefinition(Definitions, TruncatedTok, 'boolean', TruncatedLbl);
        AddDefinition(Definitions, PostDocumentsTok, 'boolean', PostDocumentsLbl);
    end;

    procedure BuildRequest(SetupCode: Code[20]; MainRecord: RecordRef; Values: JsonObject; var Data: JsonObject)
    begin
        CopyValue(Values, Data, InvoicesTok);
        CopyValue(Values, Data, CreditMemosTok);
        CopyValue(Values, Data, DocumentNosTok);
        CopyValue(Values, Data, TruncatedTok);
        CopyValue(Values, Data, PostDocumentsTok);
    end;

    /// <summary>Business Central keeps no record of a run: the values of a run with only the newest unposted contract document.</summary>
    procedure GetSample(SetupCode: Code[20]; var MainRecord: RecordRef; var Values: JsonObject): Boolean
    var
        SalesHeader: Record "Sales Header";
        InvoiceCreated: Codeunit "Sub Inv Created Event ori";
        DocumentTypes: List of [Integer];
        DocumentNos: List of [Code[20]];
    begin
        if not InvoiceCreated.FindSample(SalesHeader) then
            exit(false);
        DocumentTypes.Add(SalesHeader."Document Type".AsInteger());
        DocumentNos.Add(SalesHeader."No.");
        Values := GetValues(DocumentTypes, DocumentNos, false);
        exit(true);
    end;

    internal procedure GetValues(DocumentTypes: List of [Integer]; DocumentNos: List of [Code[20]]; Posts: Boolean) Values: JsonObject
    var
        Numbers: JsonArray;
        DocumentType: Integer;
        Index: Integer;
        Invoices: Integer;
        CreditMemos: Integer;
    begin
        foreach DocumentType in DocumentTypes do
            if DocumentType = "Sales Document Type"::"Credit Memo".AsInteger() then
                CreditMemos += 1
            else
                Invoices += 1;
        for Index := 1 to DocumentNos.Count() do
            if Index <= MaxDocumentNos() then
                Numbers.Add(DocumentNos.Get(Index));
        Values.Add(InvoicesTok, Invoices);
        Values.Add(CreditMemosTok, CreditMemos);
        Values.Add(DocumentNosTok, Numbers);
        Values.Add(TruncatedTok, DocumentNos.Count() > MaxDocumentNos());
        Values.Add(PostDocumentsTok, Posts);
    end;

    local procedure MaxDocumentNos(): Integer
    begin
        exit(100);
    end;

    local procedure AddDefinition(var Definitions: JsonArray; Name: Text; Type: Text; Description: Text)
    var
        Definition: JsonObject;
    begin
        Definition.Add('name', Name);
        Definition.Add('type', Type);
        Definition.Add('description', Description);
        Definitions.Add(Definition);
    end;

    local procedure CopyValue(Values: JsonObject; var Data: JsonObject; Name: Text)
    var
        Value: JsonToken;
    begin
        if Values.Get(Name, Value) then
            Data.Add(Name, Value);
    end;
}
