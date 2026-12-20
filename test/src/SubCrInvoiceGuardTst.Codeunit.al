namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Sales.Document;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;

/// <summary>
/// #144 (audit bifrost-support#86): Subscription.Contract.CreateInvoice refuses a caller that did not come through
/// Message Task ori. Codeunit.Run on the Impl, ExecuteBifrostTask and the public PerformWrite each raise Foundation's
/// licence error on an unlicensed temporary Message Argument ori, and no sales invoice or billing line is written.
/// The licensed path is Scenario_AC03_ContractCreateInvoice_CreatesLinkedSalesInvoice in Sub Invoice Tst ori.
/// </summary>
codeunit 95797 "Sub CrInvoice Guard Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TestLibrary: Codeunit "Sub Test Library ori";
        NotLicensedEnTok: Label 'This operation requires a valid license.', Locked = true;
        NotLicensedIsTok: Label 'Þessi aðgerð krefst gilds leyfis.', Locked = true;

    /// <summary>AC1, AC2: in 1033 all three direct paths raise the English licence error and write nothing.</summary>
    [Test]
    procedure UnlicensedDirectCalls_English_RefusedAndNothingWritten()
    begin
        AssertDirectCallsRefused(1033, NotLicensedEnTok);
    end;

    /// <summary>AC1, AC2: in 1039 all three direct paths raise the Foundation-localized licence error and write nothing.</summary>
    [Test]
    procedure UnlicensedDirectCalls_Icelandic_RefusedAndNothingWritten()
    begin
        AssertDirectCallsRefused(1039, NotLicensedIsTok);
    end;

    local procedure AssertDirectCallsRefused(LanguageId: Integer; ExpectedLicenceError: Text)
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        TempArgument: Record "Message Argument ori" temporary;
        CrInvoice: Codeunit "Sub Con CrInvoice Impl ori";
        PreviousLanguage: Integer;
        Request: JsonObject;
        SalesCount: Integer;
        BillingCount: Integer;
    begin
        // [GIVEN] A contract with a due line, committed so a refusal's rollback cannot hide a write, and an unlicensed temporary argument
        PreviousLanguage := GlobalLanguage();
        ClearPendingProposals();
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        Commit();
        SalesCount := CountSalesHeaders();
        BillingCount := CountBillingLines();
        GlobalLanguage(LanguageId);
        Request.Add('contractNo', CustomerContract."No.");
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Contract.CreateInvoice";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(Request);

        // [WHEN] OnRun is called directly [THEN] the licence error is raised and nothing is written
        asserterror Codeunit.Run(Codeunit::"Sub Con CrInvoice Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingWritten(SalesCount, BillingCount);

        // [WHEN] ExecuteBifrostTask is called directly [THEN] the licence error is raised and nothing is written
        asserterror CrInvoice.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingWritten(SalesCount, BillingCount);

        // [WHEN] The public PerformWrite is called directly [THEN] the licence error is raised and nothing is written
        asserterror CrInvoice.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingWritten(SalesCount, BillingCount);

        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertNothingWritten(SalesCount: Integer; BillingCount: Integer)
    begin
        Assert.AreEqual(SalesCount, CountSalesHeaders(), 'An unlicensed call must not create a sales document.');
        Assert.AreEqual(BillingCount, CountBillingLines(), 'An unlicensed call must not change the billing lines.');
    end;

    local procedure CountSalesHeaders(): Integer
    var
        SalesHeader: Record "Sales Header";
    begin
        exit(SalesHeader.Count());
    end;

    local procedure CountBillingLines(): Integer
    var
        BillingLine: Record "Billing Line";
    begin
        exit(BillingLine.Count());
    end;

    local procedure ClearPendingProposals()
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetRange("Billing Template Code", '');
        BillingLine.SetRange("Document Type", Enum::"Rec. Billing Document Type"::None);
        if not BillingLine.IsEmpty() then
            BillingLine.DeleteAll(false);
    end;
}
