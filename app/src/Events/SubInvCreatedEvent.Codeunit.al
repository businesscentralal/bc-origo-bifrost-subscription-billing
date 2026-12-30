namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.Sales.Document;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;

/// <summary>
/// The event Contract Invoice Created: one unposted sales invoice or credit memo that a billing run created.
/// Main record: Sales Header. Values: contractNo, contractNos and documentType; numbers only, no names or amounts.
/// </summary>
codeunit 10035064 "Sub Inv Created Event ori" implements "Bifrost Event ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    var
        ContractNoTok: Label 'contractNo', Locked = true;
        ContractNosTok: Label 'contractNos', Locked = true;
        DocumentTypeTok: Label 'documentType', Locked = true;

    procedure GetMainTableId(SetupCode: Code[20]): Integer
    begin
        exit(Database::"Sales Header");
    end;

    // Reported inside an open transaction on Business Central 28.2 and 28.3.
    procedure IsSyncAllowed(SetupCode: Code[20]): Boolean
    begin
        exit(false);
    end;

    procedure GetValueDefinitions(SetupCode: Code[20]; var Definitions: JsonArray)
    var
        ContractNoLbl: Label 'Subscription contract number. Empty when the document has more than one contract.', Comment = 'is-IS=Númer áskriftarsamnings. Autt þegar fleiri en einn samningur er á skjalinu.';
        ContractNosLbl: Label 'All subscription contract numbers of the document.', Comment = 'is-IS=Öll númer áskriftarsamninga á skjalinu.';
        DocumentTypeLbl: Label 'Invoice or Credit Memo.', Comment = 'is-IS=Invoice (reikningur) eða Credit Memo (kreditreikningur).';
    begin
        AddDefinition(Definitions, ContractNoTok, 'text', ContractNoLbl);
        AddDefinition(Definitions, ContractNosTok, 'array', ContractNosLbl);
        AddDefinition(Definitions, DocumentTypeTok, 'text', DocumentTypeLbl);
    end;

    procedure BuildRequest(SetupCode: Code[20]; MainRecord: RecordRef; Values: JsonObject; var Data: JsonObject)
    begin
        CopyValue(Values, Data, ContractNoTok);
        CopyValue(Values, Data, ContractNosTok);
        CopyValue(Values, Data, DocumentTypeTok);
    end;

    /// <summary>The newest unposted contract invoice or credit memo that still has its billing lines.</summary>
    procedure GetSample(SetupCode: Code[20]; var MainRecord: RecordRef; var Values: JsonObject): Boolean
    var
        SalesHeader: Record "Sales Header";
    begin
        if not FindSample(SalesHeader) then
            exit(false);
        MainRecord.GetTable(SalesHeader);
        Values := GetValues(SalesHeader);
        exit(true);
    end;

    internal procedure CanRead(): Boolean
    var
        SalesHeader: Record "Sales Header";
        BillingLine: Record "Billing Line";
    begin
        exit(SalesHeader.ReadPermission() and BillingLine.ReadPermission());
    end;

    internal procedure FindSample(var SalesHeader: Record "Sales Header"): Boolean
    var
        BillingLine: Record "Billing Line";
    begin
        if not CanRead() then
            exit(false);
        SalesHeader.SetCurrentKey(SystemCreatedAt);
        SalesHeader.SetFilter("Document Type", '%1|%2', SalesHeader."Document Type"::Invoice, SalesHeader."Document Type"::"Credit Memo");
        SalesHeader.SetRange("Recurring Billing", true);
        SalesHeader.Ascending(false);
        if SalesHeader.FindSet() then
            repeat
                SetBillingLineFilter(BillingLine, SalesHeader);
                if not BillingLine.IsEmpty() then
                    exit(true);
            until SalesHeader.Next() = 0;
        exit(false);
    end;

    internal procedure GetValues(SalesHeader: Record "Sales Header") Values: JsonObject
    var
        BillingLine: Record "Billing Line";
        Helper: Codeunit "Sub Helper ori";
        ContractNos: JsonArray;
        PreviousContractNo: Code[20];
    begin
        PreviousContractNo := '';
        SetBillingLineFilter(BillingLine, SalesHeader);
        BillingLine.SetCurrentKey("Subscription Contract No.");
        BillingLine.SetLoadFields("Subscription Contract No.");
        if BillingLine.FindSet() then
            repeat
                if BillingLine."Subscription Contract No." <> PreviousContractNo then begin
                    PreviousContractNo := BillingLine."Subscription Contract No.";
                    ContractNos.Add(PreviousContractNo);
                end;
            until BillingLine.Next() = 0;
        if ContractNos.Count() = 1 then
            Values.Add(ContractNoTok, PreviousContractNo)
        else
            Values.Add(ContractNoTok, '');
        Values.Add(ContractNosTok, ContractNos);
        Values.Add(DocumentTypeTok, Helper.FormatDocumentType(BillingLine.GetBillingDocumentTypeFromSalesDocumentType(SalesHeader."Document Type")));
    end;

    // A purchase document can have the same type and number, so the partner is filtered too.
    local procedure SetBillingLineFilter(var BillingLine: Record "Billing Line"; SalesHeader: Record "Sales Header")
    begin
        BillingLine.Reset();
        BillingLine.SetRange(Partner, Enum::"Service Partner"::Customer);
        BillingLine.SetRange("Document Type", BillingLine.GetBillingDocumentTypeFromSalesDocumentType(SalesHeader."Document Type"));
        BillingLine.SetRange("Document No.", SalesHeader."No.");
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
