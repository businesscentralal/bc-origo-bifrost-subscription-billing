namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;

/// <summary>
/// #162 (audit bifrost-support#86): Subscription.Billing.ClearProposal refuses a caller that did not come through
/// Message Task ori. Codeunit.Run on the Impl, ExecuteBifrostTask and the public PerformWrite each raise Foundation's
/// licence error on an unlicensed temporary Message Argument ori, and the proposal lines stay.
/// The licensed path runs through Dispatcher ori.
/// </summary>
codeunit 95786 "Sub ClrProposal Guard Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TestLibrary: Codeunit "Sub Test Library ori";
        NotLicensedEnTok: Label 'This operation requires a valid license.', Locked = true;
        NotLicensedIsTok: Label 'Þessi aðgerð krefst gilds leyfis.', Locked = true;

    /// <summary>AC1, AC2: in 1033 all three direct paths raise the English licence error and delete nothing.</summary>
    [Test]
    procedure UnlicensedDirectCalls_English_RefusedAndLinesKept()
    begin
        AssertDirectCallsRefused(1033, NotLicensedEnTok);
    end;

    /// <summary>AC1, AC2: in 1039 all three direct paths raise the Foundation-localized licence error and delete nothing.</summary>
    [Test]
    procedure UnlicensedDirectCalls_Icelandic_RefusedAndLinesKept()
    begin
        AssertDirectCallsRefused(1039, NotLicensedIsTok);
    end;

    /// <summary>AC3: the licensed dispatcher path clears the proposal lines of the template.</summary>
    [Test]
    procedure Dispatcher_ClearsProposalLines()
    var
        BillingTemplate: Record "Billing Template";
        BillingLine: Record "Billing Line";
        TestLib: Codeunit "Sub Test Lib ori";
        ContractNo: Code[20];
        Request: JsonObject;
        Response: JsonObject;
    begin
        // [GIVEN] A billing template with one proposal line
        CreateProposal(BillingTemplate, ContractNo);
        BillingLine.SetRange("Billing Template Code", BillingTemplate.Code);
        BillingLine.FindFirst();
        ContractNo := BillingLine."Subscription Contract No.";
        Request.Add('billingTemplateCode', BillingTemplate.Code);

        // [WHEN] Subscription.Billing.ClearProposal is sent through Dispatcher ori
        Response := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Billing.ClearProposal", '', Request, true);

        // [THEN] The call succeeds and the line is gone
        Assert.AreEqual('Success', TestLibrary.ReadText(Response, 'status'), TestLibrary.AsText(Response));
        Assert.AreEqual(1, TestLibrary.ReadInteger(Response, 'billingLinesDeleted'), TestLibrary.AsText(Response));
        Assert.AreEqual(1, TestLibrary.ReadInteger(Response, 'subscriptionLinesReset'), TestLibrary.AsText(Response));
        BillingLine.SetRange("Billing Template Code", BillingTemplate.Code);
        Assert.RecordIsEmpty(BillingLine);
        CleanProposal(BillingTemplate.Code, ContractNo);
    end;

    local procedure AssertDirectCallsRefused(LanguageId: Integer; ExpectedLicenceError: Text)
    var
        BillingTemplate: Record "Billing Template";
        TempArgument: Record "Message Argument ori" temporary;
        ClearProposal: Codeunit "Sub Bil ClrProposal Impl ori";
        ContractNo: Code[20];
        PreviousLanguage: Integer;
        Request: JsonObject;
    begin
        // [GIVEN] A proposal line, committed so the refusal's rollback cannot hide a write, and an unlicensed temporary argument
        PreviousLanguage := GlobalLanguage();
        CreateProposal(BillingTemplate, ContractNo);
        Commit();
        GlobalLanguage(LanguageId);
        Request.Add('billingTemplateCode', BillingTemplate.Code);
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Billing.ClearProposal";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);

        // [WHEN] OnRun is called directly [THEN] the licence error is raised and nothing is deleted
        asserterror Codeunit.Run(Codeunit::"Sub Bil ClrProposal Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertLineKept(BillingTemplate.Code);

        // [WHEN] ExecuteBifrostTask is called directly [THEN] the licence error is raised and nothing is deleted
        asserterror ClearProposal.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertLineKept(BillingTemplate.Code);

        // [WHEN] The public PerformWrite is called directly [THEN] the licence error is raised and nothing is deleted
        asserterror ClearProposal.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertLineKept(BillingTemplate.Code);

        GlobalLanguage(PreviousLanguage);
        CleanProposal(BillingTemplate.Code, ContractNo);
    end;

    local procedure CreateProposal(var BillingTemplate: Record "Billing Template"; var ContractNo: Code[20])
    var
        BillingLine: Record "Billing Line";
        CustomerContract: Record "Customer Subscription Contract";
        TestLib: Codeunit "Sub Test Lib ori";
        SubscriptionLineEntryNo: Integer;
    begin
        CustomerContract.Init();
        CustomerContract."No." := CopyStr('X' + Format(CreateGuid(), 0, 4), 1, MaxStrLen(CustomerContract."No."));
        CustomerContract.Insert(false);
        ContractNo := CustomerContract."No.";
        TestLib.CreateSubscriptionHeader(ContractNo);
        SubscriptionLineEntryNo := TestLib.CreateSubscriptionLine(ContractNo, Enum::"Service Partner"::Customer,
            ContractNo, WorkDate(), 0D, CalcDate('<1M>', WorkDate()));
        BillingTemplate.Init();
        BillingTemplate.Code := CopyStr('X' + Format(CreateGuid(), 0, 4), 1, MaxStrLen(BillingTemplate.Code));
        BillingTemplate.Insert(false);
        BillingLine.Init();
        BillingLine."Billing Template Code" := BillingTemplate.Code;
        BillingLine.Partner := BillingLine.Partner::Customer;
        BillingLine."Subscription Contract No." := CustomerContract."No.";
        BillingLine."Subscription Header No." := CustomerContract."No.";
        BillingLine."Subscription Line Entry No." := SubscriptionLineEntryNo;
        BillingLine."Billing from" := WorkDate();
        BillingLine."Billing to" := CalcDate('<1M-1D>', WorkDate());
        BillingLine.Insert(false);
    end;

    local procedure AssertLineKept(BillingTemplateCode: Code[20])
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetRange("Billing Template Code", BillingTemplateCode);
        Assert.AreEqual(1, BillingLine.Count(), 'An unlicensed call must leave the proposal line in place.');
    end;

    local procedure CleanProposal(BillingTemplateCode: Code[20]; ContractNo: Code[20])
    var
        BillingTemplate: Record "Billing Template";
        BillingLine: Record "Billing Line";
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
    begin
        BillingLine.SetRange("Billing Template Code", BillingTemplateCode);
        BillingLine.DeleteAll(false);
        SubscriptionLine.SetRange("Subscription Header No.", ContractNo);
        SubscriptionLine.DeleteAll(false);
        if SubscriptionHeader.Get(ContractNo) then
            SubscriptionHeader.Delete(false);
        if CustomerContract.Get(ContractNo) then
            CustomerContract.Delete(false);
        if BillingTemplate.Get(BillingTemplateCode) then
            BillingTemplate.Delete(false);
        Commit();
    end;
}
