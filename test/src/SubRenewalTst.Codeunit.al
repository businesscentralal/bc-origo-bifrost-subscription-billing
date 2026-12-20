namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Sales.Document;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;

/// <summary>
/// Behaviour tests of #43 AC06 and AC07: Renewal.Extend extends a Subscription onto a contract
/// through Microsoft's Extend Sub. Contract Mgt., and Renewal.CreateQuote builds a renewal sales
/// quote for a contract whose lines have an end date. Every test seeds its own contract.
/// </summary>
codeunit 95776 "Sub Renewal Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TestLibrary: Codeunit "Sub Test Library ori";
        LicenceRequiredEnLbl: Label 'This operation requires a valid license.', Locked = true;
        LicenceRequiredIsLbl: Label 'Þessi aðgerð krefst gilds leyfis.', Locked = true;

    [Test]
    procedure Scenario_63AC04_ClosedLines_ExcludedFromQuote_EN()
    begin
        AssertClosedRenewalLines(1033);
    end;

    [Test]
    procedure Scenario_63AC04_ClosedLines_ExcludedFromQuote_IS()
    begin
        AssertClosedRenewalLines(1039);
    end;

    local procedure AssertClosedRenewalLines(LanguageId: Integer)
    var
        Contract: Record "Customer Subscription Contract";
        Subscription: Record "Subscription Header";
        Package: Record "Subscription Package";
        ContractLine: Record "Cust. Sub. Contract Line";
        QuotedLine: Record "Sales Subscription Line";
        Request: JsonObject;
        Response: JsonObject;
        PreviousLanguage: Integer;
        ClosedEntryNo: Integer;
        QuoteNo: Code[20];
    begin
        // [GIVEN] Two renewable contract lines, one closed as after a merge.
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        TestLibrary.CreateBillableCustomerContract(Contract, Subscription, CalcDate('<CM+11M>', WorkDate()));
        TestLibrary.CreatePackage(Package, true, false, false);
        TestLibrary.RunLineCreate(Subscription."No.", Package.Code, WorkDate(), CalcDate('<CM+11M>', WorkDate()));
        TestLibrary.RunGetLines(Enum::"Message Type ori"::"Subscription.Contract.GetLines", Contract."No.");
        ContractLine.SetRange("Subscription Contract No.", Contract."No.");
        Assert.RecordCount(ContractLine, 2);
        ContractLine.FindFirst();
        ClosedEntryNo := ContractLine."Subscription Line Entry No.";
        ContractLine.Closed := true;
        ContractLine.Modify(false);
        Request.Add('contractNo', Contract."No.");

        // [WHEN] Default renewal selection is used, matching Microsoft's open-line filter.
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.CreateQuote", Request);

        // [THEN] Exactly the open line appears on the quote.
        Assert.AreEqual(1, TestLibrary.ReadInteger(Response, 'renewalLinesCreated'), TestLibrary.AsText(Response));
        QuoteNo := CopyStr(TestLibrary.ReadText(Response, 'salesQuoteNo'), 1, MaxStrLen(QuoteNo));
        QuotedLine.SetRange("Document Type", QuotedLine."Document Type"::Quote);
        QuotedLine.SetRange("Document No.", QuoteNo);
        QuotedLine.SetRange(Process, Enum::Process::"Contract Renewal");
        Assert.RecordCount(QuotedLine, 1);
        QuotedLine.FindFirst();
        Assert.AreNotEqual(ClosedEntryNo, QuotedLine."Subscription Line Entry No.", 'A closed line must not be quoted.');
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>#41 AC06: selected contract line numbers create only their renewal lines and quote.</summary>
    [Test]
    procedure CreateQuote_SelectedLines_ExcludesOtherRenewableLines()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        ExtraPackage: Record "Subscription Package";
        ContractLine: Record "Cust. Sub. Contract Line";
        RenewalLine: Record "Sub. Contract Renewal Line";
        SalesHeader: Record "Sales Header";
        SalesSubscriptionLine: Record "Sales Subscription Line";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Selected: JsonArray;
        SelectedEntryNo: Integer;
        QuoteNo: Code[20];
    begin
        // [GIVEN] Two independently renewable subscription lines on one customer contract.
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, CalcDate('<CM+11M>', WorkDate()));
        TestLibrary.CreatePackage(ExtraPackage, true, false, false);
        TestLibrary.RunLineCreate(SubscriptionHeader."No.", ExtraPackage.Code, WorkDate(), CalcDate('<CM+11M>', WorkDate()));
        TestLibrary.RunGetLines(Enum::"Message Type ori"::"Subscription.Contract.GetLines", CustomerContract."No.");
        ContractLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        Assert.RecordCount(ContractLine, 2);
        ContractLine.FindFirst();
        Selected.Add(ContractLine."Line No.");
        SelectedEntryNo := ContractLine."Subscription Line Entry No.";
        RequestJson.Add('contractNo', CustomerContract."No.");
        RequestJson.Add('contractLineNos', Selected);
        // [WHEN] A renewal quote is requested for only the first line.
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.CreateQuote", RequestJson);
        // [THEN] Exactly the selected line is renewed on the quote.
        Assert.AreEqual(1, TestLibrary.ReadInteger(ResponseJson, 'renewalLinesCreated'), 'Only one selected line may renew.');
        QuoteNo := CopyStr(TestLibrary.ReadText(ResponseJson, 'salesQuoteNo'), 1, MaxStrLen(QuoteNo));
        Assert.IsTrue(SalesHeader.Get(SalesHeader."Document Type"::Quote, QuoteNo), 'The renewal quote must exist.');
        // Microsoft's Create Sub. Contract Renewal moves each renewal line onto the quote as a Sales
        // Subscription Line and deletes the renewal line, so the quote is where the selection shows.
        SalesSubscriptionLine.SetRange("Document Type", SalesSubscriptionLine."Document Type"::Quote);
        SalesSubscriptionLine.SetRange("Document No.", QuoteNo);
        SalesSubscriptionLine.SetRange(Process, Enum::Process::"Contract Renewal");
        Assert.RecordCount(SalesSubscriptionLine, 1);
        SalesSubscriptionLine.FindFirst();
        Assert.AreEqual(SelectedEntryNo, SalesSubscriptionLine."Subscription Line Entry No.", 'The quote must renew the selected original line.');
        Assert.AreEqual(CustomerContract."No.", SalesSubscriptionLine."Linked to No.", 'The renewal must stay linked to the contract.');
        RenewalLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        Assert.RecordIsEmpty(RenewalLine);
    end;

    [Test]
    procedure Scenario_AC06_Extend_AddsPackageLinesOntoContract()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        CustSubContractLine: Record "Cust. Sub. Contract Line";
        ExtraPackage: Record "Subscription Package";
        RequestJson: JsonObject;
        PackageCodes: JsonArray;
        ResponseJson: JsonObject;
        NewEntryNoToken: JsonToken;
    begin
        // Issue #43, AC06 | Time: the Subscription's Provision Start Date (work date) starts the new lines | Risk: None
        // [GIVEN] A customer contract with one line, and an extra package for the same item
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        TestLibrary.CreatePackage(ExtraPackage, true, false, false);
        TestLibrary.AssignPackageToItem(SubscriptionHeader."Source No.", ExtraPackage.Code, false);

        // [WHEN] Subscription.Renewal.Extend extends the Subscription onto the contract with the extra package
        PackageCodes.Add(ExtraPackage.Code);
        RequestJson.Add('subscriptionHeaderNo', SubscriptionHeader."No.");
        RequestJson.Add('customerContractNo', CustomerContract."No.");
        RequestJson.Add('subscriptionPackageCodes', PackageCodes);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.Extend", RequestJson);

        // [THEN] The standard package and the extra package add one line each, both start on the
        // Provision Start Date and both are attached to the contract
        Assert.AreEqual(2, TestLibrary.ReadInteger(ResponseJson, 'newSubscriptionLineCount'), 'The standard and the extra package must each add a line.');
        Assert.AreEqual(2, TestLibrary.ReadInteger(ResponseJson, 'custContractLinesCreated'), 'Both new lines must be attached to the contract.');
        foreach NewEntryNoToken in TestLibrary.ReadArray(ResponseJson, 'newSubscriptionLineEntryNos') do begin
            SubscriptionLine.Get(NewEntryNoToken.AsValue().AsInteger());
            Assert.AreEqual(SubscriptionHeader."No.", SubscriptionLine."Subscription Header No.", 'The new line must belong to the Subscription.');
            Assert.AreEqual(SubscriptionHeader."Provision Start Date", SubscriptionLine."Subscription Line Start Date", 'The new line must start on the Provision Start Date.');
            Assert.AreEqual(CustomerContract."No.", SubscriptionLine."Subscription Contract No.", 'The new line must be on the contract.');
        end;
        CustSubContractLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        Assert.RecordCount(CustSubContractLine, 3);
    end;

    [Test]
    procedure Scenario_AC06_Extend_WithoutContract_IsRefused()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        LineCountBefore: Integer;
    begin
        // Issue #43, AC06 refusal | Time: none | Risk: None
        // [GIVEN] A Subscription with lines
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        LineCountBefore := SubscriptionLine.Count();

        // [WHEN] Renewal.Extend names neither a customer nor a vendor contract
        RequestJson.Add('subscriptionHeaderNo', SubscriptionHeader."No.");
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.Extend", RequestJson);

        // [THEN] The call is refused and no line is added
        TestLibrary.AssertRefusal(ResponseJson, 'MissingParameter', 'customerContractNo');
        Assert.AreEqual(LineCountBefore, SubscriptionLine.Count(), 'A refused call must add no line.');
    end;

    [Test]
    procedure Scenario_157AC02_UnlicensedDirectCall_IsRefused_EN()
    begin
        AssertUnlicensedDirectCallRefused(1033, LicenceRequiredEnLbl);
    end;

    [Test]
    procedure Scenario_157AC02_UnlicensedDirectCall_IsRefused_IS()
    begin
        AssertUnlicensedDirectCallRefused(1039, LicenceRequiredIsLbl);
    end;

    local procedure AssertUnlicensedDirectCallRefused(LanguageId: Integer; ExpectedLicenceError: Text)
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        CustSubContractLine: Record "Cust. Sub. Contract Line";
        TempArgument: Record "Message Argument ori" temporary;
        ExtendImpl: Codeunit "Sub Ren Extend Impl ori";
        RequestJson: JsonObject;
        PreviousLanguage: Integer;
        LineCountBefore: Integer;
        ContractLineCountBefore: Integer;
    begin
        // Issue #157, AC2 | Time: none | Risk: None
        // [GIVEN] A customer contract, a Subscription, and an unlicensed temporary argument that would extend it
        PreviousLanguage := GlobalLanguage();
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        LineCountBefore := SubscriptionLine.Count();
        CustSubContractLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        ContractLineCountBefore := CustSubContractLine.Count();
        // An expected error rolls back uncommitted fixtures, so commit them first (the test library's Run does the same).
        Commit();
        GlobalLanguage(LanguageId);
        RequestJson.Add('subscriptionHeaderNo', SubscriptionHeader."No.");
        RequestJson.Add('customerContractNo', CustomerContract."No.");
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Renewal.Extend";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(RequestJson);

        // [WHEN] OnRun is called directly [THEN] the licence error is raised and nothing is written
        asserterror Codeunit.Run(Codeunit::"Sub Ren Extend Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingExtended(SubscriptionHeader."No.", CustomerContract."No.", LineCountBefore, ContractLineCountBefore);

        // [WHEN] ExecuteBifrostTask is called directly [THEN] the licence error is raised and nothing is written
        asserterror ExtendImpl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingExtended(SubscriptionHeader."No.", CustomerContract."No.", LineCountBefore, ContractLineCountBefore);

        // [WHEN] The public PerformWrite is called directly [THEN] the licence error is raised and nothing is written
        asserterror ExtendImpl.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingExtended(SubscriptionHeader."No.", CustomerContract."No.", LineCountBefore, ContractLineCountBefore);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertNothingExtended(SubscriptionHeaderNo: Code[20]; CustomerContractNo: Code[20]; ExpectedLineCount: Integer; ExpectedContractLineCount: Integer)
    var
        SubscriptionLine: Record "Subscription Line";
        CustSubContractLine: Record "Cust. Sub. Contract Line";
    begin
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeaderNo);
        Assert.AreEqual(ExpectedLineCount, SubscriptionLine.Count(), 'An unlicensed call must add no Subscription Line.');
        CustSubContractLine.SetRange("Subscription Contract No.", CustomerContractNo);
        Assert.AreEqual(ExpectedContractLineCount, CustSubContractLine.Count(), 'An unlicensed call must add no contract line.');
    end;

    [Test]
    procedure Scenario_AC07_CreateQuote_CreatesRenewalSalesQuote()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        ResponseJson: JsonObject;
        RequestJson: JsonObject;
        SalesQuoteNo: Code[20];
    begin
        // Issue #43, AC07 | Time: lines end 12 months after the work date month | Risk: None
        // [GIVEN] A customer contract whose line has an end date
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, CalcDate('<CM+11M>', WorkDate()));

        // [WHEN] Subscription.Renewal.CreateQuote runs for the contract
        RequestJson.Add('contractNo', CustomerContract."No.");
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.CreateQuote", RequestJson);

        // [THEN] A renewal sales quote for the contract customer exists with a line, built from one renewal line
        Assert.AreEqual(1, TestLibrary.ReadInteger(ResponseJson, 'renewalLinesCreated'), 'One renewal line must be built.');
        SalesQuoteNo := CopyStr(TestLibrary.ReadText(ResponseJson, 'salesQuoteNo'), 1, MaxStrLen(SalesQuoteNo));
        Assert.IsTrue(SalesHeader.Get(SalesHeader."Document Type"::Quote, SalesQuoteNo), 'The renewal sales quote must exist.');
        Assert.AreEqual(CustomerContract."Sell-to Customer No.", SalesHeader."Sell-to Customer No.", 'The quote must be for the contract customer.');
        SalesLine.SetRange("Document Type", SalesHeader."Document Type");
        SalesLine.SetRange("Document No.", SalesHeader."No.");
        SalesLine.SetFilter("No.", '<>%1', '');
        Assert.RecordIsNotEmpty(SalesLine);
    end;

    [Test]
    procedure Scenario_AC07_CreateQuote_OpenEndedLines_IsRefused()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        // Issue #43, AC07 refusal | Time: none | Risk: None
        // [GIVEN] A customer contract whose line has no end date
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);

        // [WHEN] Renewal.CreateQuote runs for it (through Dispatcher ori, #158)
        RequestJson.Add('contractNo', CustomerContract."No.");
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.CreateQuote", RequestJson);

        // [THEN] The call is refused: nothing can be renewed
        TestLibrary.AssertRefusal(ResponseJson, 'PreconditionFailed', CustomerContract."No.");
    end;

    [Test]
    procedure Scenario_158AC02_UnlicensedDirectCall_IsRefused_EN()
    begin
        AssertUnlicensedCreateQuoteRefused(1033, LicenceRequiredEnLbl);
    end;

    [Test]
    procedure Scenario_158AC02_UnlicensedDirectCall_IsRefused_IS()
    begin
        AssertUnlicensedCreateQuoteRefused(1039, LicenceRequiredIsLbl);
    end;

    local procedure AssertUnlicensedCreateQuoteRefused(LanguageId: Integer; ExpectedLicenceError: Text)
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        TempArgument: Record "Message Argument ori" temporary;
        CreateQuoteImpl: Codeunit "Sub Ren CrQuote Impl ori";
        RequestJson: JsonObject;
        PreviousLanguage: Integer;
        RenewalLineCountBefore: Integer;
        QuoteCountBefore: Integer;
    begin
        // Issue #158, AC2 | Time: lines end 12 months after the work date month | Risk: None
        // [GIVEN] A customer contract with a renewable line, and an unlicensed temporary argument that would quote it
        PreviousLanguage := GlobalLanguage();
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, CalcDate('<CM+11M>', WorkDate()));
        RenewalLineCountBefore := CountRenewalLines(CustomerContract."No.");
        QuoteCountBefore := CountSalesQuotes();
        // An expected error rolls back uncommitted fixtures, so commit them first (the test library's Run does the same).
        Commit();
        GlobalLanguage(LanguageId);
        RequestJson.Add('contractNo', CustomerContract."No.");
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Renewal.CreateQuote";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(RequestJson);

        // [WHEN] The public PerformWrite is called directly [THEN] the licence error is raised and nothing is written
        asserterror CreateQuoteImpl.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingQuoted(CustomerContract."No.", RenewalLineCountBefore, QuoteCountBefore);

        // [WHEN] OnRun is called directly [THEN] the licence error is raised and nothing is written
        asserterror Codeunit.Run(Codeunit::"Sub Ren CrQuote Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingQuoted(CustomerContract."No.", RenewalLineCountBefore, QuoteCountBefore);

        // [WHEN] ExecuteBifrostTask is called directly [THEN] the licence error is raised and nothing is written
        asserterror CreateQuoteImpl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingQuoted(CustomerContract."No.", RenewalLineCountBefore, QuoteCountBefore);
        Assert.IsFalse(TestLibrary.AsText(TempArgument.GetResponseJson()).Contains('"Success"'), 'An unlicensed call must not answer Success.');
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertNothingQuoted(ContractNo: Code[20]; ExpectedRenewalLineCount: Integer; ExpectedQuoteCount: Integer)
    begin
        Assert.AreEqual(ExpectedRenewalLineCount, CountRenewalLines(ContractNo), 'An unlicensed call must add no Sub. Contract Renewal Line.');
        Assert.AreEqual(ExpectedQuoteCount, CountSalesQuotes(), 'An unlicensed call must create no sales quote.');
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
