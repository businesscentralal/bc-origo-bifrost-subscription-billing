namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.Sales.Customer;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;

/// <summary>
/// Closes Currency Code on customer and vendor subscription contracts to Foundation's generic
/// Data.Records writes (#51), except while Foundation's setup mode is active for the calling, approved
/// session source (#233). Microsoft's OnValidate asks for the exchange rate on a page, which a session
/// without a client cannot open. In setup mode the field therefore opens for contracts without lines, and
/// for blanking; a code that would leave the lines of a contract with wrong amounts is refused.
/// Only messages are affected: the contract card, and Microsoft's own contract creation outside setup
/// mode, still validate Currency Code as before.
/// The subscribers run with the rights of whoever calls Foundation, also for tables of other apps, so the
/// codeunit carries inherent execute rights (#228). They grant no access to any data.
/// </summary>
codeunit 10035082 "Sub Con Ccy Restrict ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    var
        CurrencyCodeHintTxt: Label 'Change Currency Code on the subscription contract card, which asks for the exchange rate. Subscription.Contract.UpdateExchangeRates recalculates the lines of a contract in the currency it already has.', Comment = 'is-IS=Breyttu gjaldmiðilskóðanum á spjaldi áskriftarsamningsins, sem biður um gengið. Subscription.Contract.UpdateExchangeRates endurreiknar línur samnings í þeim gjaldmiðli sem hann hefur þegar.';
        ContractHasLinesErr: Label 'This write would set Currency Code %1 on Subscription Contract %2, which already has lines, and the amounts of the lines would be wrong. Set the currency before the lines are added, or change it on the contract card.', Comment = '%1 = currency code, %2 = contract number||is-IS=Þessi skráning myndi setja gjaldmiðilskóðann %1 á áskriftarsamning %2, sem er þegar með línur, og upphæðir línanna yrðu rangar. Settu gjaldmiðilinn áður en línunum er bætt við eða breyttu honum á samningsspjaldinu.';
        SetupModeScopeTxt: Label 'Subscription Billing: Currency Code on Customer Subscription Contract and Vendor Subscription Contract opens for contracts without lines. A contract that has lines keeps its currency, except that it can be blanked.', Comment = 'is-IS=Áskriftareikningagerð: Gjaldmiðilskóði á áskriftarsamningum viðskiptavina og lánardrottna opnast fyrir samninga án lína. Samningur sem er með línur heldur gjaldmiðli sínum, nema að hægt er að tæma reitinn.';

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnAfterIsFieldWriteRestrictedForDataRecords, '', false, false)]
    local procedure RestrictContractCurrencyCode(TableNo: Integer; FieldNo: Integer; Force: Boolean; var IsRestricted: Boolean)
    var
        BifrostSetupMode: Codeunit "Bifrost Setup Mode ori";
    begin
        if not IsContractCurrencyCode(TableNo, FieldNo) then
            exit;
        // Outside setup mode the field is closed, and Force does not reopen it.
        if not BifrostSetupMode.IsActive() then
            IsRestricted := true;
    end;

    [EventSubscriber(ObjectType::Table, Database::"Message Argument ori", OnGetDedicatedMessageTypeHintForField, '', false, false)]
    local procedure HintContractCurrencyCode(TableNo: Integer; FieldNo: Integer; var Hint: Text)
    begin
        if IsContractCurrencyCode(TableNo, FieldNo) then
            Hint := CurrencyCodeHintTxt;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Bifrost Setup Mode ori", OnCollectSetupModeScope, '', false, false)]
    local procedure AppendSetupModeScope(var ScopeText: TextBuilder)
    begin
        ScopeText.AppendLine(SetupModeScopeTxt);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Customer Subscription Contract", OnBeforeValidateEvent, "Currency Code", false, false)]
    local procedure RefuseCurrencyOnCustomerContractWithLines(var Rec: Record "Customer Subscription Contract")
    begin
        if IsCurrencySetInSetupMode(Rec.IsTemporary(), Rec."Currency Code") then
            CheckCustomerContractCurrency(Rec."No.", Rec."Currency Code");
    end;

    // Bill-to Customer No. brings the currency of that customer. When the default dimensions differ too, Microsoft saves
    // the contract before it validates Currency Code, so the stored code must be compared before that validation starts.
    [EventSubscriber(ObjectType::Table, Database::"Customer Subscription Contract", OnBeforeValidateEvent, "Bill-to Customer No.", false, false)]
    local procedure RefuseBillToCurrencyOnCustomerContractWithLines(var Rec: Record "Customer Subscription Contract")
    var
        Customer: Record Customer;
        BifrostSetupMode: Codeunit "Bifrost Setup Mode ori";
    begin
        if Rec.IsTemporary() or (Rec."Bill-to Customer No." = '') then
            exit;
        if not BifrostSetupMode.IsActive() then
            exit;
        Customer.SetLoadFields("Currency Code");
        if not Customer.Get(Rec."Bill-to Customer No.") then
            exit;
        if Customer."Currency Code" <> '' then
            CheckCustomerContractCurrency(Rec."No.", Customer."Currency Code");
    end;

    local procedure CheckCustomerContractCurrency(ContractNo: Code[20]; NewCurrencyCode: Code[10])
    var
        StoredContract: Record "Customer Subscription Contract";
        ContractLine: Record "Cust. Sub. Contract Line";
    begin
        ContractLine.SetRange("Subscription Contract No.", ContractNo);
        if ContractLine.IsEmpty() then
            exit;
        // xRec cannot be used: Data.Records.Set assigns the value before it validates, so xRec already has the new code.
        // Microsoft leaves the lines alone when the code is unchanged.
        StoredContract.SetLoadFields("Currency Code");
        if StoredContract.Get(ContractNo) then
            if StoredContract."Currency Code" = NewCurrencyCode then
                exit;
        Error(ContractHasLinesErr, NewCurrencyCode, ContractNo);
    end;

    [EventSubscriber(ObjectType::Table, Database::"Vendor Subscription Contract", OnBeforeValidateEvent, "Currency Code", false, false)]
    local procedure RefuseCurrencyOnVendorContractWithLines(var Rec: Record "Vendor Subscription Contract")
    var
        ContractLine: Record "Vend. Sub. Contract Line";
    begin
        if not IsCurrencySetInSetupMode(Rec.IsTemporary(), Rec."Currency Code") then
            exit;
        ContractLine.SetRange("Subscription Contract No.", Rec."No.");
        // The same code is refused too: Microsoft then resets the lines to local currency.
        if not ContractLine.IsEmpty() then
            Error(ContractHasLinesErr, Rec."Currency Code", Rec."No.");
    end;

    local procedure IsCurrencySetInSetupMode(IsTemporaryRecord: Boolean; CurrencyCode: Code[10]): Boolean
    var
        BifrostSetupMode: Codeunit "Bifrost Setup Mode ori";
    begin
        if IsTemporaryRecord or (CurrencyCode = '') then
            exit(false);
        exit(BifrostSetupMode.IsActive());
    end;

    local procedure IsContractCurrencyCode(TableNo: Integer; FieldNo: Integer): Boolean
    var
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
    begin
        case TableNo of
            Database::"Customer Subscription Contract":
                exit(FieldNo = CustomerContract.FieldNo("Currency Code"));
            Database::"Vendor Subscription Contract":
                exit(FieldNo = VendorContract.FieldNo("Currency Code"));
        end;
        exit(false);
    end;
}
