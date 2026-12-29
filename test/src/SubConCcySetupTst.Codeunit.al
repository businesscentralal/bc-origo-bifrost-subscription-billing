namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Finance.Dimension;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// #233: Currency Code on subscription contracts opens to Data.Records.Set while setup mode is active for the approved
/// source, stays closed in every other state, and is refused in setup mode where it would damage the lines of a contract.
/// </summary>
codeunit 95749 "Sub Con Ccy Setup Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        LibraryDimension: Codeunit "Library - Dimension";
        LibraryERM: Codeunit "Library - ERM";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PermissionsMock: Codeunit "Permissions Mock";
        SetupModeLib: Codeunit "Sub Setup Mode Lib ori";
        TestLib: Codeunit "Sub Test Lib ori";
        TestLibrary: Codeunit "Sub Test Library ori";
        CurrencyFieldTok: Label 'CurrencyCode', Locked = true;
        HintTok: Label 'Subscription.Contract.UpdateExchangeRates', Locked = true;
        TestRightsTok: Label 'Sub Ccy Setup ori', Locked = true;
        SubscriptionBillingTok: Label 'Sub. Billing Admin', Locked = true;

    [Test]
    procedure Scenario_233AC1_CustomerContractWithoutLines_IsWritten()
    var
        CustomerContract: Record "Customer Subscription Contract";
        CurrencyCode: Code[10];
        Response: JsonObject;
    begin
        // [GIVEN] A customer contract without lines
        CreateEmptyCustomerContract(CustomerContract);
        CurrencyCode := LibraryERM.CreateCurrencyWithRandomExchRates();

        // [WHEN] Currency Code is written in setup mode
        Response := SetCustomerCurrency("Sub Setup Mode State ori"::Active, CustomerContract."No.", CurrencyCode, 1033);

        // [THEN] It is stored, and the answer does not send the caller to another message type
        AssertWrittenWithoutHint(Response);
        CustomerContract.Get(CustomerContract."No.");
        Assert.AreEqual(CurrencyCode, CustomerContract."Currency Code", 'The currency must be stored.');
    end;

    [Test]
    procedure Scenario_233AC1_VendorContractWithoutLines_IsWritten()
    var
        VendorContract: Record "Vendor Subscription Contract";
        CurrencyCode: Code[10];
        Response: JsonObject;
    begin
        // [GIVEN] A vendor contract without lines
        CreateEmptyVendorContract(VendorContract);
        CurrencyCode := LibraryERM.CreateCurrencyWithRandomExchRates();

        // [WHEN] Currency Code is written in setup mode
        Response := SetVendorCurrency("Sub Setup Mode State ori"::Active, VendorContract."No.", CurrencyCode, 1033);

        // [THEN] It is stored, and the answer does not send the caller to another message type
        AssertWrittenWithoutHint(Response);
        VendorContract.Get(VendorContract."No.");
        Assert.AreEqual(CurrencyCode, VendorContract."Currency Code", 'The currency must be stored.');
    end;

    [Test]
    procedure Scenario_233AC1_BlankOnCustomerContractWithLines_ResetsLinesToLocal()
    var
        CustomerContract: Record "Customer Subscription Contract";
        Response: JsonObject;
    begin
        // [GIVEN] A customer contract with lines in a foreign currency
        CreateForeignCustomerContract(CustomerContract);

        // [WHEN] Currency Code is blanked in setup mode
        Response := SetCustomerCurrency("Sub Setup Mode State ori"::Active, CustomerContract."No.", '', 1033);

        // [THEN] The contract and its lines are in local currency
        AssertWrittenWithoutHint(Response);
        CustomerContract.Get(CustomerContract."No.");
        Assert.AreEqual('', CustomerContract."Currency Code", 'The currency must be blank.');
        AssertLinesInLocalCurrency(Enum::"Service Partner"::Customer, CustomerContract."No.");
    end;

    [Test]
    procedure Scenario_233AC1_BlankOnVendorContractWithLines_ResetsLinesToLocal()
    var
        VendorContract: Record "Vendor Subscription Contract";
        Response: JsonObject;
    begin
        // [GIVEN] A vendor contract with lines in a foreign currency
        CreateForeignVendorContract(VendorContract);

        // [WHEN] Currency Code is blanked in setup mode
        Response := SetVendorCurrency("Sub Setup Mode State ori"::Active, VendorContract."No.", '', 1033);

        // [THEN] The contract and its lines are in local currency
        AssertWrittenWithoutHint(Response);
        VendorContract.Get(VendorContract."No.");
        Assert.AreEqual('', VendorContract."Currency Code", 'The currency must be blank.');
        AssertLinesInLocalCurrency(Enum::"Service Partner"::Vendor, VendorContract."No.");
    end;

    [Test]
    procedure Scenario_233AC2_NoWindow_IsRefused()
    begin
        CheckClosedOnBothTables("Sub Setup Mode State ori"::Off);
    end;

    [Test]
    procedure Scenario_233AC2_ExpiredWindow_IsRefused()
    begin
        CheckClosedOnBothTables("Sub Setup Mode State ori"::Expired);
    end;

    [Test]
    procedure Scenario_233AC2_SourceApprovedBeforeWindow_IsRefused()
    begin
        CheckClosedOnBothTables("Sub Setup Mode State ori"::ApprovedBefore);
    end;

    [Test]
    procedure Scenario_233_FieldAccessWrite_StaysClosedInSetupMode()
    begin
        CheckFieldAccessCloses(2); // Restriction Type Write
    end;

    [Test]
    procedure Scenario_233_FieldAccessBoth_StaysClosedInSetupMode()
    begin
        CheckFieldAccessCloses(0); // Restriction Type Both
    end;

    [Test]
    procedure Scenario_233AC3_CustomerContractWithLines_IsRefused_English()
    begin
        CheckCustomerContractWithLinesRefused(1033, 'already has lines');
    end;

    [Test]
    procedure Scenario_233AC3_CustomerContractWithLines_IsRefused_Icelandic()
    begin
        CheckCustomerContractWithLinesRefused(1039, 'sem er þegar með línur');
    end;

    [Test]
    procedure Scenario_233AC3_VendorContractWithLines_IsRefused_English()
    begin
        CheckVendorContractWithLinesRefused(1033, 'already has lines', false);
    end;

    [Test]
    procedure Scenario_233AC3_VendorContractWithLines_IsRefused_Icelandic()
    begin
        CheckVendorContractWithLinesRefused(1039, 'sem er þegar með línur', false);
    end;

    [Test]
    procedure Scenario_233AC3_SameCodeOnVendorContractWithLines_IsRefused()
    begin
        CheckVendorContractWithLinesRefused(1033, 'already has lines', true);
    end;

    [Test]
    procedure Scenario_233AC3_SameCodeOnCustomerContractWithLines_ChangesNothing()
    var
        CustomerContract: Record "Customer Subscription Contract";
        CurrencyCode: Code[10];
        LinesBefore: Text;
        Response: JsonObject;
    begin
        // [GIVEN] A customer contract with lines in a foreign currency
        CreateForeignCustomerContract(CustomerContract);
        CurrencyCode := CustomerContract."Currency Code";
        LinesBefore := LinesText(Enum::"Service Partner"::Customer, CustomerContract."No.");

        // [WHEN] The same code is sent again in setup mode
        Response := SetCustomerCurrency("Sub Setup Mode State ori"::Active, CustomerContract."No.", CurrencyCode, 1033);

        // [THEN] The write is allowed and the lines are unchanged
        AssertWrittenWithoutHint(Response);
        CustomerContract.Get(CustomerContract."No.");
        Assert.AreEqual(CurrencyCode, CustomerContract."Currency Code", 'The currency must be unchanged.');
        Assert.AreEqual(LinesBefore, LinesText(Enum::"Service Partner"::Customer, CustomerContract."No."), 'The lines must be unchanged.');
    end;

    [Test]
    [HandlerFunctions('ConfirmPayToVendorChange')]
    procedure Scenario_233AC3_PayToVendorWithOtherCurrency_IsRefused()
    var
        Vendor: Record Vendor;
        VendorContract: Record "Vendor Subscription Contract";
        VendorContractBefore: Record "Vendor Subscription Contract";
        LinesBefore: Text;
        Response: JsonObject;
    begin
        // [GIVEN] A vendor contract with lines, and another vendor with a currency of its own
        CreateForeignVendorContract(VendorContract);
        VendorContractBefore := VendorContract;
        LinesBefore := LinesText(Enum::"Service Partner"::Vendor, VendorContract."No.");
        TestLibrary.CreateVendor(Vendor);
        Vendor."Currency Code" := LibraryERM.CreateCurrencyWithRandomExchRates();
        Vendor.Modify(false);

        // [WHEN] Pay-to Vendor No. is written in setup mode, which makes Microsoft validate the currency of that vendor.
        // Microsoft first asks about the change, but only in a session with a client, such as this test session
        Response := SetupModeLib.SetField("Sub Setup Mode State ori"::Active, Database::"Vendor Subscription Contract", VendorContract."No.", 'PaytoVendorNo_', Vendor."No.", 1033);

        // [THEN] The write is refused with the same text, and the contract and its lines are unchanged
        AssertLinesRefusal(Response, VendorContract."No.", Vendor."Currency Code", 'already has lines');
        VendorContract.Get(VendorContract."No.");
        Assert.AreEqual(VendorContractBefore."Pay-to Vendor No.", VendorContract."Pay-to Vendor No.", 'The pay-to vendor must be unchanged.');
        Assert.AreEqual(VendorContractBefore."Pay-to Name", VendorContract."Pay-to Name", 'The pay-to name must be unchanged.');
        Assert.AreEqual(VendorContractBefore."Currency Code", VendorContract."Currency Code", 'The currency must be unchanged.');
        Assert.AreEqual(LinesBefore, LinesText(Enum::"Service Partner"::Vendor, VendorContract."No."), 'The lines must be unchanged.');
    end;

    [Test]
    procedure Scenario_233AC3_BillToCustomerWithOtherCurrencyAndDimension_IsRefused()
    var
        Customer: Record Customer;
        CustomerContract: Record "Customer Subscription Contract";
        CustomerContractBefore: Record "Customer Subscription Contract";
        DefaultDimension: Record "Default Dimension";
        DimensionValue: Record "Dimension Value";
        LinesBefore: Text;
        Response: JsonObject;
    begin
        // [GIVEN] A customer contract with lines, and another customer with a currency and a default dimension of its own.
        // The dimension makes Microsoft save the contract with the new currency before it validates Currency Code
        CreateForeignCustomerContract(CustomerContract);
        CustomerContractBefore := CustomerContract;
        LinesBefore := LinesText(Enum::"Service Partner"::Customer, CustomerContract."No.");
        TestLibrary.CreateCustomer(Customer);
        Customer."Currency Code" := LibraryERM.CreateCurrencyWithRandomExchRates();
        Customer.Modify(false);
        LibraryDimension.CreateDimWithDimValue(DimensionValue);
        LibraryDimension.CreateDefaultDimensionCustomer(DefaultDimension, Customer."No.", DimensionValue."Dimension Code", DimensionValue.Code);

        // [WHEN] Bill-to Customer No. is written in setup mode
        Response := SetupModeLib.SetField("Sub Setup Mode State ori"::Active, Database::"Customer Subscription Contract", CustomerContract."No.", 'BilltoCustomerNo_', Customer."No.", 1033);

        // [THEN] The write is refused, and the contract and its lines are unchanged
        AssertLinesRefusal(Response, CustomerContract."No.", Customer."Currency Code", 'already has lines');
        CustomerContract.Get(CustomerContract."No.");
        Assert.AreEqual(CustomerContractBefore."Bill-to Customer No.", CustomerContract."Bill-to Customer No.", 'The bill-to customer must be unchanged.');
        Assert.AreEqual(CustomerContractBefore."Currency Code", CustomerContract."Currency Code", 'The currency must be unchanged.');
        Assert.AreEqual(CustomerContractBefore."Dimension Set ID", CustomerContract."Dimension Set ID", 'The dimensions must be unchanged.');
        Assert.AreEqual(LinesBefore, LinesText(Enum::"Service Partner"::Customer, CustomerContract."No."), 'The lines must be unchanged.');
    end;

    [Test]
    procedure Scenario_233AC3_ValidateOutsideMessage_IsNotRefusedInOpenWindow()
    var
        VendorContract: Record "Vendor Subscription Contract";
    begin
        // [GIVEN] A vendor contract with lines, and an open setup mode window
        CreateForeignVendorContract(VendorContract);

        // [WHEN] Currency Code is validated outside any message, as the contract card does
        SetupModeLib.ValidateVendorCurrencyOutsideMessage(VendorContract."No.", VendorContract."Currency Code");

        // [THEN] Microsoft's own logic runs: it resets the lines when the code is unchanged. No error was raised
        AssertLinesInLocalCurrency(Enum::"Service Partner"::Vendor, VendorContract."No.");
    end;

    [Test]
    procedure Scenario_233AC4_ScopeText_IsTranslated()
    var
        EnglishText: Text;
        IcelandicText: Text;
    begin
        // [WHEN] Foundation collects the setup mode scope in each language
        EnglishText := CollectScope(1033);
        IcelandicText := CollectScope(1039);

        // [THEN] The app names what opens and the limit that remains, after the text that was already there
        Assert.IsTrue(EnglishText.StartsWith('X233'), 'Earlier lines must be kept.');
        Assert.IsTrue(EnglishText.Contains('opens for contracts without lines'), 'The English text must say what opens: ' + EnglishText);
        Assert.IsTrue(EnglishText.Contains('except that it can be blanked'), 'The English text must name the limit: ' + EnglishText);
        Assert.IsTrue(IcelandicText.Contains('opnast fyrir samninga án lína'), 'The Icelandic text must say what opens: ' + IcelandicText);
        Assert.IsTrue(IcelandicText.Contains('nema að hægt er að tæma reitinn'), 'The Icelandic text must name the limit: ' + IcelandicText);
    end;

    [Test]
    [TestPermissions(TestPermissions::Restrictive)]
    procedure Scenario_233_CallerWithoutAppRole_IsServedInSetupMode()
    var
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        CurrencyCode: Code[10];
    begin
        // [GIVEN] A customer contract without lines, a vendor contract with lines, and a caller without any role of this app
        Assert.IsTrue(PermissionsMock.IsStarted(), 'Permission mocking must be enabled.');
        LowerPermissions.SetOutsideO365Scope();
        CreateEmptyCustomerContract(CustomerContract);
        CreateForeignVendorContract(VendorContract);
        CurrencyCode := LibraryERM.CreateCurrencyWithRandomExchRates();
        SetupModeLib.UseRoles(TestRightsTok, SubscriptionBillingTok);

        // [WHEN] / [THEN] The write without lines is stored, and the one with lines gets this app's refusal
        AssertWrittenWithoutHint(SetCustomerCurrency("Sub Setup Mode State ori"::Active, CustomerContract."No.", CurrencyCode, 1033));
        AssertLinesRefusal(SetVendorCurrency("Sub Setup Mode State ori"::Active, VendorContract."No.", CurrencyCode, 1033), VendorContract."No.", CurrencyCode, 'already has lines');
        CustomerContract.Get(CustomerContract."No.");
        Assert.AreEqual(CurrencyCode, CustomerContract."Currency Code", 'The currency must be stored.');

        // [THEN] The same user can still validate the field outside any message
        SetupModeLib.ValidateVendorCurrencyOutsideMessage(VendorContract."No.", VendorContract."Currency Code");
        AssertLinesInLocalCurrency(Enum::"Service Partner"::Vendor, VendorContract."No.");
    end;

    local procedure CheckClosedOnBothTables(State: Enum "Sub Setup Mode State ori")
    var
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        CurrencyCode: Code[10];
    begin
        // [GIVEN] Contracts without lines, which setup mode would open
        CreateEmptyCustomerContract(CustomerContract);
        CreateEmptyVendorContract(VendorContract);
        CurrencyCode := LibraryERM.CreateCurrencyWithRandomExchRates();

        // [WHEN] / [THEN] The write is refused with today's code and hint, and nothing is stored
        AssertGuardRefusal(SetCustomerCurrency(State, CustomerContract."No.", CurrencyCode, 1033));
        AssertGuardRefusal(SetVendorCurrency(State, VendorContract."No.", CurrencyCode, 1033));
        CustomerContract.Get(CustomerContract."No.");
        VendorContract.Get(VendorContract."No.");
        Assert.AreEqual('', CustomerContract."Currency Code", 'The customer contract must be unchanged.');
        Assert.AreEqual('', VendorContract."Currency Code", 'The vendor contract must be unchanged.');
    end;

    local procedure CheckFieldAccessCloses(RestrictionType: Integer)
    var
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        CustomerResponse: JsonObject;
        VendorResponse: JsonObject;
        CurrencyCode: Code[10];
    begin
        // [GIVEN] Contracts without lines, and Field Access rows that close Currency Code for the user
        CreateEmptyCustomerContract(CustomerContract);
        CreateEmptyVendorContract(VendorContract);
        CurrencyCode := LibraryERM.CreateCurrencyWithRandomExchRates();
        InsertFieldAccess(Database::"Customer Subscription Contract", CustomerContract.FieldNo("Currency Code"), RestrictionType);
        InsertFieldAccess(Database::"Vendor Subscription Contract", VendorContract.FieldNo("Currency Code"), RestrictionType);

        // [WHEN] Currency Code is written in setup mode
        CustomerResponse := SetCustomerCurrency("Sub Setup Mode State ori"::Active, CustomerContract."No.", CurrencyCode, 1033);
        VendorResponse := SetVendorCurrency("Sub Setup Mode State ori"::Active, VendorContract."No.", CurrencyCode, 1033);
        DeleteFieldAccess(Database::"Customer Subscription Contract", CustomerContract.FieldNo("Currency Code"));
        DeleteFieldAccess(Database::"Vendor Subscription Contract", VendorContract.FieldNo("Currency Code"));
        Commit();

        // [THEN] Both are refused with the hint, and nothing is stored
        AssertGuardRefusal(CustomerResponse);
        AssertGuardRefusal(VendorResponse);
        CustomerContract.Get(CustomerContract."No.");
        VendorContract.Get(VendorContract."No.");
        Assert.AreEqual('', CustomerContract."Currency Code", 'The customer contract must be unchanged.');
        Assert.AreEqual('', VendorContract."Currency Code", 'The vendor contract must be unchanged.');
    end;

    local procedure CheckCustomerContractWithLinesRefused(LanguageId: Integer; ExpectedText: Text)
    var
        CustomerContract: Record "Customer Subscription Contract";
        PreviousCurrency: Code[10];
        NewCurrency: Code[10];
        LinesBefore: Text;
        Response: JsonObject;
    begin
        // [GIVEN] A customer contract with lines in a foreign currency
        CreateForeignCustomerContract(CustomerContract);
        PreviousCurrency := CustomerContract."Currency Code";
        LinesBefore := LinesText(Enum::"Service Partner"::Customer, CustomerContract."No.");
        NewCurrency := LibraryERM.CreateCurrencyWithRandomExchRates();

        // [WHEN] Another code is written in setup mode
        Response := SetCustomerCurrency("Sub Setup Mode State ori"::Active, CustomerContract."No.", NewCurrency, LanguageId);

        // [THEN] It is refused, and the contract and its lines are unchanged
        AssertLinesRefusal(Response, CustomerContract."No.", NewCurrency, ExpectedText);
        CustomerContract.Get(CustomerContract."No.");
        Assert.AreEqual(PreviousCurrency, CustomerContract."Currency Code", 'The currency must be unchanged.');
        Assert.AreEqual(LinesBefore, LinesText(Enum::"Service Partner"::Customer, CustomerContract."No."), 'The lines must be unchanged.');
    end;

    local procedure CheckVendorContractWithLinesRefused(LanguageId: Integer; ExpectedText: Text; SendSameCode: Boolean)
    var
        VendorContract: Record "Vendor Subscription Contract";
        PreviousCurrency: Code[10];
        NewCurrency: Code[10];
        LinesBefore: Text;
        Response: JsonObject;
    begin
        // [GIVEN] A vendor contract with lines in a foreign currency
        CreateForeignVendorContract(VendorContract);
        PreviousCurrency := VendorContract."Currency Code";
        LinesBefore := LinesText(Enum::"Service Partner"::Vendor, VendorContract."No.");
        if SendSameCode then
            NewCurrency := PreviousCurrency
        else
            NewCurrency := LibraryERM.CreateCurrencyWithRandomExchRates();

        // [WHEN] The code is written in setup mode
        Response := SetVendorCurrency("Sub Setup Mode State ori"::Active, VendorContract."No.", NewCurrency, LanguageId);

        // [THEN] It is refused, and the contract and its lines are unchanged
        AssertLinesRefusal(Response, VendorContract."No.", NewCurrency, ExpectedText);
        VendorContract.Get(VendorContract."No.");
        Assert.AreEqual(PreviousCurrency, VendorContract."Currency Code", 'The currency must be unchanged.');
        Assert.AreEqual(LinesBefore, LinesText(Enum::"Service Partner"::Vendor, VendorContract."No."), 'The lines must be unchanged.');
    end;

    local procedure AssertWrittenWithoutHint(Response: JsonObject)
    var
        ResponseText: Text;
    begin
        TestLib.AssertSuccess(Response);
        Response.WriteTo(ResponseText);
        Assert.IsFalse(ResponseText.Contains(HintTok), 'A write that succeeds must not name another message type: ' + ResponseText);
    end;

    local procedure AssertGuardRefusal(Response: JsonObject)
    begin
        TestLib.AssertRefused(Response, 'Currency Code');
        Assert.AreEqual('PermissionDenied', TestLib.GetText(Response, 'code'), 'The refusal must keep its code.');
        Assert.IsTrue(TestLib.GetText(Response, 'nextStep').Contains(HintTok), 'The refusal must keep its hint.');
    end;

    local procedure AssertLinesRefusal(Response: JsonObject; ContractNo: Code[20]; CurrencyCode: Code[10]; ExpectedText: Text)
    begin
        TestLib.AssertRefused(Response, ExpectedText);
        TestLib.AssertRefused(Response, ContractNo);
        TestLib.AssertRefused(Response, CurrencyCode);
        Assert.AreEqual('BusinessCentralError', TestLib.GetText(Response, 'code'), 'The refusal is raised in validation.');
    end;

    local procedure AssertLinesInLocalCurrency(Partner: Enum "Service Partner"; ContractNo: Code[20])
    var
        SubscriptionLine: Record "Subscription Line";
    begin
        FilterLines(SubscriptionLine, Partner, ContractNo);
        Assert.IsTrue(SubscriptionLine.FindSet(), 'The contract must have lines.');
        repeat
            Assert.AreEqual('', SubscriptionLine."Currency Code", 'The line must be in local currency.');
            Assert.AreEqual(0, SubscriptionLine."Currency Factor", 'The line must have no currency factor.');
            Assert.AreNotEqual(0, SubscriptionLine."Amount (LCY)", 'The fixture must have an amount.');
            Assert.AreEqual(SubscriptionLine."Price (LCY)", SubscriptionLine.Price, 'The price must be the local one.');
            Assert.AreEqual(SubscriptionLine."Amount (LCY)", SubscriptionLine.Amount, 'The amount must be the local one.');
            Assert.AreEqual(SubscriptionLine."Calculation Base Amount (LCY)", SubscriptionLine."Calculation Base Amount", 'The calculation base must be the local one.');
        until SubscriptionLine.Next() = 0;
    end;

    local procedure LinesText(Partner: Enum "Service Partner"; ContractNo: Code[20]) Result: Text
    var
        SubscriptionLine: Record "Subscription Line";
    begin
        FilterLines(SubscriptionLine, Partner, ContractNo);
        if SubscriptionLine.FindSet() then
            repeat
                Result += StrSubstNo('%1|%2|%3|%4|%5|%6|%7;', SubscriptionLine."Entry No.", SubscriptionLine."Currency Code", SubscriptionLine."Currency Factor",
                    SubscriptionLine."Currency Factor Date", SubscriptionLine.Price, SubscriptionLine.Amount, SubscriptionLine."Calculation Base Amount");
            until SubscriptionLine.Next() = 0;
        Assert.AreNotEqual('', Result, 'The contract must have lines.');
    end;

    local procedure FilterLines(var SubscriptionLine: Record "Subscription Line"; Partner: Enum "Service Partner"; ContractNo: Code[20])
    begin
        SubscriptionLine.SetRange(Partner, Partner);
        SubscriptionLine.SetRange("Subscription Contract No.", ContractNo);
    end;

    local procedure CreateEmptyCustomerContract(var CustomerContract: Record "Customer Subscription Contract")
    var
        Customer: Record Customer;
    begin
        GlobalLanguage(1033);
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateCustomerContract(CustomerContract, Customer."No.");
        CustomerContract.TestField("Currency Code", '');
    end;

    local procedure CreateEmptyVendorContract(var VendorContract: Record "Vendor Subscription Contract")
    var
        Vendor: Record Vendor;
    begin
        GlobalLanguage(1033);
        TestLibrary.CreateVendor(Vendor);
        TestLibrary.CreateVendorContract(VendorContract, Vendor."No.");
        VendorContract.TestField("Currency Code", '');
    end;

    local procedure CreateForeignCustomerContract(var CustomerContract: Record "Customer Subscription Contract")
    var
        SubscriptionHeader: Record "Subscription Header";
    begin
        GlobalLanguage(1033);
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        CustomerContract."Currency Code" := LibraryERM.CreateCurrencyWithRandomExchRates();
        CustomerContract.Modify(false);
        ConvertLines(CustomerContract."No.", 'customer');
        CustomerContract.Get(CustomerContract."No.");
    end;

    local procedure CreateForeignVendorContract(var VendorContract: Record "Vendor Subscription Contract")
    var
        SubscriptionHeader: Record "Subscription Header";
    begin
        GlobalLanguage(1033);
        TestLibrary.CreateBillableVendorContract(VendorContract, SubscriptionHeader);
        VendorContract."Currency Code" := LibraryERM.CreateCurrencyWithRandomExchRates();
        VendorContract.Modify(false);
        ConvertLines(VendorContract."No.", 'vendor');
        VendorContract.Get(VendorContract."No.");
    end;

    local procedure ConvertLines(ContractNo: Code[20]; Partner: Text)
    var
        Request: JsonObject;
    begin
        Request.Add('partner', Partner);
        Request.Add('currencyFactor', 0.5);
        TestLib.AssertSuccess(TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Contract.UpdateExchangeRates", ContractNo, Request, false));
    end;

    local procedure SetCustomerCurrency(State: Enum "Sub Setup Mode State ori"; ContractNo: Code[20]; CurrencyCode: Code[10]; LanguageId: Integer): JsonObject
    begin
        exit(SetupModeLib.SetField(State, Database::"Customer Subscription Contract", ContractNo, CurrencyFieldTok, CurrencyCode, LanguageId));
    end;

    local procedure SetVendorCurrency(State: Enum "Sub Setup Mode State ori"; ContractNo: Code[20]; CurrencyCode: Code[10]; LanguageId: Integer): JsonObject
    begin
        exit(SetupModeLib.SetField(State, Database::"Vendor Subscription Contract", ContractNo, CurrencyFieldTok, CurrencyCode, LanguageId));
    end;

    local procedure CollectScope(LanguageId: Integer) Result: Text
    var
        BifrostSetupMode: Codeunit "Bifrost Setup Mode ori";
        ScopeText: TextBuilder;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        ScopeText.AppendLine('X233');
        BifrostSetupMode.OnCollectSetupModeScope(ScopeText);
        Result := ScopeText.ToText();
        GlobalLanguage(PreviousLanguage);
    end;

    // Foundation's table Bifrost Field Access (10077889) is internal: 1 user, 2 table, 3 field, 10 restriction type.
    local procedure InsertFieldAccess(TableNo: Integer; FieldNo: Integer; RestrictionType: Integer)
    var
        FieldAccess: RecordRef;
    begin
        DeleteFieldAccess(TableNo, FieldNo);
        FieldAccess.Open(10077889);
        FieldAccess.Init();
        FieldAccess.Field(1).Value := UserSecurityId();
        FieldAccess.Field(2).Value := TableNo;
        FieldAccess.Field(3).Value := FieldNo;
        FieldAccess.Field(10).Value := RestrictionType;
        FieldAccess.Insert(false);
    end;

    local procedure DeleteFieldAccess(TableNo: Integer; FieldNo: Integer)
    var
        FieldAccess: RecordRef;
    begin
        FieldAccess.Open(10077889);
        FieldAccess.Field(1).SetRange(UserSecurityId());
        FieldAccess.Field(2).SetRange(TableNo);
        FieldAccess.Field(3).SetRange(FieldNo);
        FieldAccess.DeleteAll(false);
    end;

    [ConfirmHandler]
    procedure ConfirmPayToVendorChange(Question: Text[1024]; var Reply: Boolean)
    begin
        Assert.IsTrue(Question.Contains('Pay-to Vendor'), 'Only the change of the pay-to vendor may be asked about: ' + Question);
        Reply := true;
    end;
}
