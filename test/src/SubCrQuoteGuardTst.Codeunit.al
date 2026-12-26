namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Sales.Document;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>Issue #158: an unlicensed caller with only the Bifrost Full permission set cannot create a renewal quote. Issue #214: the restricted caller of Renewal.Extend.</summary>
codeunit 95758 "Sub CrQuote Guard Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        TestLibrary: Codeunit "Sub Test Library ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PermissionsMock: Codeunit "Permissions Mock";
        LicenceRequiredEnLbl: Label 'This operation requires a valid license.', Locked = true;
        LicenceRequiredIsLbl: Label 'Þessi aðgerð krefst gilds leyfis.', Locked = true;

    /// <summary>AC1/AC2 under the restricted permission set, in English.</summary>
    [Test]
    procedure UnlicensedRestrictedCaller_RefusedAndNothingQuoted_EN()
    begin
        UnlicensedRestrictedCaller_RefusedAndNothingQuoted(1033, LicenceRequiredEnLbl);
    end;

    /// <summary>AC1/AC2 under the restricted permission set, in Icelandic.</summary>
    [Test]
    procedure UnlicensedRestrictedCaller_RefusedAndNothingQuoted_IS()
    begin
        UnlicensedRestrictedCaller_RefusedAndNothingQuoted(1039, LicenceRequiredIsLbl);
    end;

    local procedure UnlicensedRestrictedCaller_RefusedAndNothingQuoted(LanguageId: Integer; ExpectedLicenceError: Text)
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        TempArgument: Record "Message Argument ori" temporary;
        CreateQuoteImpl: Codeunit "Sub Ren CrQuote Impl ori";
        RequestJson: JsonObject;
        ErrorText: Text;
        PreviousLanguage: Integer;
        RenewalLineCountBefore: Integer;
        QuoteCountBefore: Integer;
    begin
        // Issue #158, AC2 restricted caller | Time: lines end 12 months after the work date month | Risk: None
        // [GIVEN] A customer contract with a renewable line, and an unlicensed temporary argument that would quote it
        PreviousLanguage := GlobalLanguage();
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, CalcDate('<CM+11M>', WorkDate()));
        RenewalLineCountBefore := CountRenewalLines(CustomerContract."No.");
        QuoteCountBefore := CountSalesQuotes();
        Commit();
        GlobalLanguage(LanguageId);
        RequestJson.Add('contractNo', CustomerContract."No.");
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Renewal.CreateQuote";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(RequestJson);

        // [WHEN] A caller holding only BIFROST Full ori calls the public PerformWrite directly
        Assert.IsTrue(PermissionsMock.IsStarted(), 'Permission mocking must be enabled.');
        LowerPermissions.SetExactPermissionSet('BIFROST Full ori');
        asserterror CreateQuoteImpl.PerformWrite(TempArgument);
        ErrorText := GetLastErrorText();
        LowerPermissions.SetOutsideO365Scope();

        // [THEN] The licence error is raised and no renewal line or quote is written
        Assert.IsTrue(ErrorText.Contains(ExpectedLicenceError), 'Expected the licence error, got: ' + ErrorText);
        Assert.AreEqual(RenewalLineCountBefore, CountRenewalLines(CustomerContract."No."), 'An unlicensed call must add no Sub. Contract Renewal Line.');
        Assert.AreEqual(QuoteCountBefore, CountSalesQuotes(), 'An unlicensed call must create no sales quote.');
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>Issue #214 AC1: a caller with restricted permissions gets the refusal of an unknown supplier reference, not a permission error.</summary>
    [Test]
    procedure Scenario_214AC01_RestrictedCaller_UnknownSupplierReference_IsRefused()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        LineCountBefore: Integer;
    begin
        // [GIVEN] A Subscription on a customer contract
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        LineCountBefore := SubscriptionLine.Count();
        RequestJson.Add('subscriptionHeaderNo', SubscriptionHeader."No.");
        RequestJson.Add('customerContractNo', CustomerContract."No.");
        RequestJson.Add('supplierReferenceEntryNo', 2147483000);

        // [WHEN] A business user with the Bifrost role extends it with an unknown supplier reference
        Assert.IsTrue(PermissionsMock.IsStarted(), 'Permission mocking must be enabled.');
        LowerPermissions.SetExactPermissionSet('D365 BUS FULL ACCESS');
        LowerPermissions.AddPermissionSet('BIFROST Full ori');
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.Extend", RequestJson);
        LowerPermissions.SetOutsideO365Scope();

        // [THEN] The refusal names the parameter and nothing is written
        TestLibrary.AssertRefusal(ResponseJson, 'RecordNotFound', 'supplierReferenceEntryNo');
        Assert.AreEqual(LineCountBefore, SubscriptionLine.Count(), 'A refused call must add no Subscription Line.');
    end;

    local procedure CountRenewalLines(ContractNo: Code[20]): Integer
    var
        SubContractRenewalLine: Record "Sub. Contract Renewal Line";
    begin
        SubContractRenewalLine.SetRange("Linked to Sub. Contract No.", ContractNo);
        exit(SubContractRenewalLine.Count());
    end;

    local procedure CountSalesQuotes(): Integer
    var
        SalesHeader: Record "Sales Header";
    begin
        SalesHeader.SetRange("Document Type", SalesHeader."Document Type"::Quote);
        exit(SalesHeader.Count());
    end;
}
