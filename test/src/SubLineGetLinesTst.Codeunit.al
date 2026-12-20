namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Inventory.Item;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;

/// <summary>
/// Behaviour tests of #43 AC01 and AC02: Subscription.Line.Create applies a package through
/// Microsoft's package application, and Contract.GetLines and VendorContract.GetLines attach the
/// lines to a contract, all of them or a selection. Every test seeds its own data.
/// </summary>
codeunit 95773 "Sub Line GetLines Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TestLibrary: Codeunit "Sub Test Library ori";
        LicenceRequiredEnLbl: Label 'This operation requires a valid license.', Locked = true;
        LicenceRequiredIsLbl: Label 'Þessi aðgerð krefst gilds leyfis.', Locked = true;

    [Test]
    procedure Scenario_142AC02_UnlicensedDirectCall_IsRefused_EN()
    begin
        AssertLineCreateUnlicensedRefused(1033, LicenceRequiredEnLbl);
    end;

    [Test]
    procedure Scenario_142AC02_UnlicensedDirectCall_IsRefused_IS()
    begin
        AssertLineCreateUnlicensedRefused(1039, LicenceRequiredIsLbl);
    end;

    local procedure AssertLineCreateUnlicensedRefused(LanguageId: Integer; ExpectedLicenceError: Text)
    var
        Customer: Record Customer;
        Item: Record Item;
        SubscriptionPackage: Record "Subscription Package";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        TempArgument: Record "Message Argument ori" temporary;
        LineCreateImpl: Codeunit "Sub Line Create Impl ori";
        RequestJson: JsonObject;
        PreviousLanguage: Integer;
    begin
        // Issue #142, AC2 | Time: WorkDate() | Risk: None
        // [GIVEN] A Subscription with a package, and an unlicensed temporary argument naming both
        PreviousLanguage := GlobalLanguage();
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreatePackage(SubscriptionPackage, true, true, false);
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", Customer."No.");
        RequestJson.Add('subscriptionHeaderNo', SubscriptionHeader."No.");
        RequestJson.Add('subscriptionPackageCode', SubscriptionPackage.Code);
        RequestJson.Add('subscriptionLineStartDate', Format(WorkDate(), 0, 9));
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Line.Create";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(RequestJson);
        GlobalLanguage(LanguageId);

        // [WHEN] OnRun is called directly [THEN] the licence error is raised and no line is created
        asserterror Codeunit.Run(Codeunit::"Sub Line Create Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        Assert.RecordIsEmpty(SubscriptionLine);

        // [WHEN] ExecuteBifrostTask is called directly [THEN] the licence error is raised and no line is created
        asserterror LineCreateImpl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        Assert.RecordIsEmpty(SubscriptionLine);

        // [WHEN] The public PerformWrite is called directly [THEN] the licence error is raised and no line is created
        asserterror LineCreateImpl.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        Assert.RecordIsEmpty(SubscriptionLine);
        GlobalLanguage(PreviousLanguage);
    end;

    [Test]
    procedure Scenario_AC01_PackageApplied_CreatesLinesWithRequestedDates()
    var
        Customer: Record Customer;
        Item: Record Item;
        SubscriptionPackage: Record "Subscription Package";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        ResponseJson: JsonObject;
        StartDate: Date;
        EndDate: Date;
    begin
        // Issue #43, AC01 | Time: WorkDate() based start and end dates | Risk: None
        // [GIVEN] A Subscription for a subscription item and a package with a customer and a vendor line
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreatePackage(SubscriptionPackage, true, true, false);
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", Customer."No.");
        StartDate := CalcDate('<-CM>', WorkDate());
        EndDate := CalcDate('<CM+11M>', WorkDate());

        // [WHEN] Subscription.Line.Create applies the package with a start and an end date
        ResponseJson := TestLibrary.RunLineCreate(SubscriptionHeader."No.", SubscriptionPackage.Code, StartDate, EndDate);

        // [THEN] Two lines exist with the requested dates, the next billing date on the start date and the response lists them
        Assert.AreEqual(2, TestLibrary.ReadInteger(ResponseJson, 'linesCreated'), 'Both package lines must become Subscription Lines.');
        Assert.AreEqual(2, TestLibrary.ReadArray(ResponseJson, 'createdLines').Count(), 'createdLines must list both lines.');
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        Assert.RecordCount(SubscriptionLine, 2);
        SubscriptionLine.FindSet();
        repeat
            Assert.AreEqual(StartDate, SubscriptionLine."Subscription Line Start Date", 'The start date must be the requested one.');
            Assert.AreEqual(EndDate, SubscriptionLine."Subscription Line End Date", 'The end date must be the requested one.');
            Assert.AreEqual(StartDate, SubscriptionLine."Next Billing Date", 'The first billing date must be the start date.');
            Assert.AreEqual(SubscriptionPackage.Code, SubscriptionLine."Subscription Package Code", 'The line must name its package.');
            Assert.AreEqual('', SubscriptionLine."Subscription Contract No.", 'A new line is on no contract yet.');
        until SubscriptionLine.Next() = 0;
        SubscriptionLine.SetRange(Partner, Enum::"Service Partner"::Customer);
        Assert.RecordCount(SubscriptionLine, 1);
    end;

    [Test]
    procedure Scenario_AC01_UnknownPackage_IsRefused()
    var
        Customer: Record Customer;
        Item: Record Item;
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
    begin
        // Issue #43, AC01 refusal | Time: WorkDate() | Risk: None
        // [GIVEN] A Subscription
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", Customer."No.");

        // [WHEN] Subscription.Line.Create names a package that does not exist
        asserterror TestLibrary.RunLineCreate(SubscriptionHeader."No.", 'XNOPACKAGE', WorkDate(), 0D);

        // [THEN] The call is refused and no line is created
        Assert.ExpectedError('XNOPACKAGE');
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        Assert.RecordIsEmpty(SubscriptionLine);
    end;

    [Test]
    procedure Scenario_AC01_UsageBasedOnly_SkipsOtherPackageLines()
    var
        Customer: Record Customer;
        Item: Record Item;
        SubscriptionPackage: Record "Subscription Package";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        // Issue #43, AC01 edge case | Time: WorkDate() | Risk: None
        // [GIVEN] A package with one ordinary and one usage-based customer line
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreatePackage(SubscriptionPackage, true, false, false);
        TestLibrary.AddUsageBasedCustomerLine(SubscriptionPackage.Code);
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", Customer."No.");

        // [WHEN] Subscription.Line.Create runs with usageBasedBillingPackageLinesOnly = true
        RequestJson.Add('subscriptionHeaderNo', SubscriptionHeader."No.");
        RequestJson.Add('subscriptionPackageCode', SubscriptionPackage.Code);
        RequestJson.Add('usageBasedBillingPackageLinesOnly', true);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Line.Create", RequestJson);

        // [THEN] Only the usage-based line is created
        Assert.AreEqual(1, TestLibrary.ReadInteger(ResponseJson, 'linesCreated'), 'Only the usage-based line must be created.');
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        SubscriptionLine.FindFirst();
        Assert.IsTrue(SubscriptionLine."Usage Based Billing", 'The created line must be the usage-based one.');
    end;

    [Test]
    procedure Scenario_AC02_ContractGetLines_AttachesAllCandidates()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        CustSubContractLine: Record "Cust. Sub. Contract Line";
    begin
        // Issue #43, AC02 | Time: WorkDate() | Risk: None
        // [GIVEN] [WHEN] A customer contract whose Subscription's lines were attached with Subscription.Contract.GetLines
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);

        // [THEN] The line is on the contract and the contract has a line for it
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        SubscriptionLine.FindFirst();
        Assert.AreEqual(CustomerContract."No.", SubscriptionLine."Subscription Contract No.", 'The Subscription Line must be stamped with the contract.');
        CustSubContractLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        CustSubContractLine.SetRange("Subscription Line Entry No.", SubscriptionLine."Entry No.");
        Assert.RecordCount(CustSubContractLine, 1);
    end;

    [Test]
    procedure Scenario_AC02_ContractGetLines_AttachesOnlySelectedLines()
    var
        Customer: Record Customer;
        Item: Record Item;
        SubscriptionPackage: Record "Subscription Package";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        CustomerContract: Record "Customer Subscription Contract";
        CustSubContractLine: Record "Cust. Sub. Contract Line";
        RequestJson: JsonObject;
        EntryNos: JsonArray;
        ResponseJson: JsonObject;
        SelectedEntryNo: Integer;
    begin
        // Issue #43, AC02 selected | Time: WorkDate() | Risk: None
        // [GIVEN] A Subscription with two customer lines and a contract for its customer
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreatePackage(SubscriptionPackage, true, false, false);
        TestLibrary.AddUsageBasedCustomerLine(SubscriptionPackage.Code);
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", Customer."No.");
        TestLibrary.RunLineCreate(SubscriptionHeader."No.", SubscriptionPackage.Code, WorkDate(), 0D);
        TestLibrary.CreateCustomerContract(CustomerContract, Customer."No.");
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        SubscriptionLine.FindFirst();
        SelectedEntryNo := SubscriptionLine."Entry No.";

        // [WHEN] Subscription.Contract.GetLines selects one of the two lines
        EntryNos.Add(SelectedEntryNo);
        RequestJson.Add('contractNo', CustomerContract."No.");
        RequestJson.Add('subscriptionLineEntryNos', EntryNos);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.GetLines", RequestJson);

        // [THEN] Only the selected line is attached
        Assert.AreEqual(1, TestLibrary.ReadInteger(ResponseJson, 'linesAttached'), 'Only the selected line must be attached.');
        CustSubContractLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        Assert.RecordCount(CustSubContractLine, 1);
        CustSubContractLine.FindFirst();
        Assert.AreEqual(SelectedEntryNo, CustSubContractLine."Subscription Line Entry No.", 'The contract line must be for the selected line.');
        SubscriptionLine.SetFilter("Entry No.", '<>%1', SelectedEntryNo);
        SubscriptionLine.FindFirst();
        Assert.AreEqual('', SubscriptionLine."Subscription Contract No.", 'The other line must stay unassigned.');
    end;

    [Test]
    procedure Scenario_AC02_ContractGetLines_SkipsOtherCustomersLines()
    var
        Customer: Record Customer;
        OtherCustomer: Record Customer;
        Item: Record Item;
        SubscriptionPackage: Record "Subscription Package";
        SubscriptionHeader: Record "Subscription Header";
        CustomerContract: Record "Customer Subscription Contract";
        CustSubContractLine: Record "Cust. Sub. Contract Line";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        // Issue #43, AC02 edge case | Time: WorkDate() | Risk: None
        // [GIVEN] A Subscription of one customer and a contract of another
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateCustomer(OtherCustomer);
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreatePackage(SubscriptionPackage, true, false, false);
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", Customer."No.");
        TestLibrary.RunLineCreate(SubscriptionHeader."No.", SubscriptionPackage.Code, WorkDate(), 0D);
        TestLibrary.CreateCustomerContract(CustomerContract, OtherCustomer."No.");

        // [WHEN] Subscription.Contract.GetLines is restricted to that Subscription
        RequestJson.Add('contractNo', CustomerContract."No.");
        RequestJson.Add('subscriptionHeaderNo', SubscriptionHeader."No.");
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.GetLines", RequestJson);

        // [THEN] The line is skipped and the contract stays empty
        Assert.AreEqual(0, TestLibrary.ReadInteger(ResponseJson, 'linesAttached'), 'A line of another customer must not be attached.');
        Assert.AreEqual(1, TestLibrary.ReadInteger(ResponseJson, 'linesSkipped'), 'The line must be counted as skipped.');
        CustSubContractLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        Assert.RecordIsEmpty(CustSubContractLine);
    end;

    [Test]
    procedure Scenario_AC02_VendorContractGetLines_AttachesAllCandidates()
    var
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        VendSubContractLine: Record "Vend. Sub. Contract Line";
    begin
        // Issue #43, AC02 vendor | Time: WorkDate() | Risk: None
        // [GIVEN] [WHEN] A vendor contract whose Subscription's vendor line was attached with Subscription.VendorContract.GetLines
        TestLibrary.CreateBillableVendorContract(VendorContract, SubscriptionHeader);

        // [THEN] The vendor line is on the contract
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        SubscriptionLine.SetRange(Partner, Enum::"Service Partner"::Vendor);
        SubscriptionLine.FindFirst();
        Assert.AreEqual(VendorContract."No.", SubscriptionLine."Subscription Contract No.", 'The vendor line must be stamped with the contract.');
        VendSubContractLine.SetRange("Subscription Contract No.", VendorContract."No.");
        VendSubContractLine.SetRange("Subscription Line Entry No.", SubscriptionLine."Entry No.");
        Assert.RecordCount(VendSubContractLine, 1);
    end;

    [Test]
    procedure Scenario_AC02_VendorContractGetLines_AttachesOnlySelectedLines()
    var
        Vendor: Record Vendor;
        Item: Record Item;
        SubscriptionPackage: Record "Subscription Package";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        VendorContract: Record "Vendor Subscription Contract";
        VendSubContractLine: Record "Vend. Sub. Contract Line";
        RequestJson: JsonObject;
        EntryNos: JsonArray;
        ResponseJson: JsonObject;
    begin
        // Issue #43, AC02 vendor selected | Time: WorkDate() | Risk: None
        // [GIVEN] A Subscription with two vendor lines and a vendor contract
        TestLibrary.CreateVendor(Vendor);
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreatePackage(SubscriptionPackage, false, true, false);
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", '');
        TestLibrary.RunLineCreate(SubscriptionHeader."No.", SubscriptionPackage.Code, WorkDate(), 0D);
        TestLibrary.RunLineCreate(SubscriptionHeader."No.", SubscriptionPackage.Code, WorkDate(), 0D);
        TestLibrary.CreateVendorContract(VendorContract, Vendor."No.");
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        SubscriptionLine.FindLast();

        // [WHEN] Subscription.VendorContract.GetLines selects the second line
        EntryNos.Add(SubscriptionLine."Entry No.");
        RequestJson.Add('contractNo', VendorContract."No.");
        RequestJson.Add('subscriptionLineEntryNos', EntryNos);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.VendorContract.GetLines", RequestJson);

        // [THEN] Only that line is attached
        Assert.AreEqual(1, TestLibrary.ReadInteger(ResponseJson, 'linesAttached'), 'Only the selected vendor line must be attached.');
        VendSubContractLine.SetRange("Subscription Contract No.", VendorContract."No.");
        Assert.RecordCount(VendSubContractLine, 1);
        VendSubContractLine.FindFirst();
        Assert.AreEqual(SubscriptionLine."Entry No.", VendSubContractLine."Subscription Line Entry No.", 'The contract line must be for the selected line.');
    end;

    [Test]
    procedure Scenario_148AC02_UnlicensedDirectCall_IsRefused_EN()
    begin
        AssertVendGetLinesUnlicensedRefused(1033, LicenceRequiredEnLbl);
    end;

    [Test]
    procedure Scenario_148AC02_UnlicensedDirectCall_IsRefused_IS()
    begin
        AssertVendGetLinesUnlicensedRefused(1039, LicenceRequiredIsLbl);
    end;

    local procedure AssertVendGetLinesUnlicensedRefused(LanguageId: Integer; ExpectedLicenceError: Text)
    var
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        TempArgument: Record "Message Argument ori" temporary;
        VendGetLinesImpl: Codeunit "Sub Vend GetLines Impl ori";
        RequestJson: JsonObject;
        PreviousLanguage: Integer;
        LinesBefore: Integer;
        AttachedBefore: Integer;
    begin
        // Issue #148, AC2 | Time: WorkDate() | Risk: None
        // [GIVEN] A vendor contract with an unassigned candidate line and an unlicensed temporary argument asking to attach it
        PreviousLanguage := GlobalLanguage();
        TestLibrary.CreateBillableVendorContract(VendorContract, SubscriptionHeader);
        LinesBefore := CountContractLines(VendorContract."No.");
        AttachedBefore := CountAttachedSubscriptionLines(VendorContract."No.");
        GlobalLanguage(LanguageId);
        RequestJson.Add('contractNo', VendorContract."No.");
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.VendorContract.GetLines";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(RequestJson);

        // A failing Codeunit.Run rolls back the open transaction, so the fixture is committed first.
        Commit();

        // [WHEN] OnRun is called directly [THEN] the licence error is raised and nothing is written
        asserterror Codeunit.Run(Codeunit::"Sub Vend GetLines Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingAttached(VendorContract."No.", LinesBefore, AttachedBefore, TempArgument);

        // [WHEN] ExecuteBifrostTask is called directly [THEN] the licence error is raised and nothing is written
        asserterror VendGetLinesImpl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingAttached(VendorContract."No.", LinesBefore, AttachedBefore, TempArgument);

        // [WHEN] PerformWrite is called directly [THEN] the licence error is raised and nothing is written
        asserterror VendGetLinesImpl.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingAttached(VendorContract."No.", LinesBefore, AttachedBefore, TempArgument);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertNothingAttached(ContractNo: Code[20]; ExpectedContractLines: Integer; ExpectedAttached: Integer; var TempArgument: Record "Message Argument ori" temporary)
    begin
        Assert.AreEqual(ExpectedContractLines, CountContractLines(ContractNo), 'An unlicensed call must attach no contract line.');
        Assert.AreEqual(ExpectedAttached, CountAttachedSubscriptionLines(ContractNo), 'An unlicensed call must stamp no Subscription Line.');
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'An unlicensed call must set no response.');
    end;

    local procedure CountContractLines(ContractNo: Code[20]): Integer
    var
        VendSubContractLine: Record "Vend. Sub. Contract Line";
    begin
        VendSubContractLine.SetRange("Subscription Contract No.", ContractNo);
        exit(VendSubContractLine.Count());
    end;

    local procedure CountAttachedSubscriptionLines(ContractNo: Code[20]): Integer
    var
        SubscriptionLine: Record "Subscription Line";
    begin
        SubscriptionLine.SetRange("Subscription Contract No.", ContractNo);
        exit(SubscriptionLine.Count());
    end;

    [Test]
    procedure Scenario_143AC02_UnlicensedDirectCall_IsRefused_EN()
    begin
        AssertConGetLinesUnlicensedRefused(1033, LicenceRequiredEnLbl);
    end;

    [Test]
    procedure Scenario_143AC02_UnlicensedDirectCall_IsRefused_IS()
    begin
        AssertConGetLinesUnlicensedRefused(1039, LicenceRequiredIsLbl);
    end;

    [Test]
    procedure Scenario_143AC03_DispatcherGetLines_AttachesLine()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        CustSubContractLine: Record "Cust. Sub. Contract Line";
        TestLib: Codeunit "Sub Test Lib ori";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        // Issue #143, AC3 | Time: WorkDate() | Risk: None
        // [GIVEN] A customer contract and a Subscription with one unattached customer line
        CreateUnattachedCustomerLine(CustomerContract, SubscriptionHeader);
        RequestJson.Add('contractNo', CustomerContract."No.");

        // [WHEN] Subscription.Contract.GetLines runs through the dispatcher
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Contract.GetLines", '', RequestJson, false);

        // [THEN] It succeeds, attaches the one line and the contract has a line for it
        Assert.AreEqual('Success', TestLibrary.ReadText(ResponseJson, 'status'), TestLibrary.AsText(ResponseJson));
        Assert.AreEqual(1, TestLibrary.ReadInteger(ResponseJson, 'linesAttached'), TestLibrary.AsText(ResponseJson));
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        SubscriptionLine.FindFirst();
        Assert.AreEqual(CustomerContract."No.", SubscriptionLine."Subscription Contract No.", 'The Subscription Line must be stamped with the contract.');
        CustSubContractLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        Assert.RecordCount(CustSubContractLine, 1);
    end;

    local procedure CreateUnattachedCustomerLine(var CustomerContract: Record "Customer Subscription Contract"; var SubscriptionHeader: Record "Subscription Header")
    var
        Customer: Record Customer;
        Item: Record Item;
        SubscriptionPackage: Record "Subscription Package";
    begin
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreatePackage(SubscriptionPackage, true, false, true);
        TestLibrary.AssignPackageToItem(Item."No.", SubscriptionPackage.Code, true);
        TestLibrary.SetContractAccounts(Customer."Gen. Bus. Posting Group", Item."Gen. Prod. Posting Group");
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", Customer."No.");
        TestLibrary.RunLineCreate(SubscriptionHeader."No.", SubscriptionPackage.Code, WorkDate(), 0D);
        TestLibrary.CreateCustomerContract(CustomerContract, Customer."No.");
    end;

    local procedure AssertConGetLinesUnlicensedRefused(LanguageId: Integer; ExpectedLicenceError: Text)
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        TempArgument: Record "Message Argument ori" temporary;
        ConGetLinesImpl: Codeunit "Sub Con GetLines Impl ori";
        RequestJson: JsonObject;
        PreviousLanguage: Integer;
    begin
        // Issue #143, AC2 | Time: WorkDate() | Risk: None
        // [GIVEN] A customer contract, an unattached customer line and an unlicensed temporary argument asking to attach it
        PreviousLanguage := GlobalLanguage();
        CreateUnattachedCustomerLine(CustomerContract, SubscriptionHeader);
        GlobalLanguage(LanguageId);
        RequestJson.Add('contractNo', CustomerContract."No.");
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Contract.GetLines";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(RequestJson);

        // A failing Codeunit.Run rolls back the open transaction, so the fixture is committed first.
        Commit();

        // [WHEN] OnRun is called directly [THEN] the licence error is raised and nothing is attached
        asserterror Codeunit.Run(Codeunit::"Sub Con GetLines Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingAttachedToCustContract(CustomerContract."No.", SubscriptionHeader."No.", TempArgument);

        // [WHEN] ExecuteBifrostTask is called directly [THEN] the licence error is raised and nothing is attached
        asserterror ConGetLinesImpl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingAttachedToCustContract(CustomerContract."No.", SubscriptionHeader."No.", TempArgument);

        // [WHEN] PerformWrite is called directly [THEN] the licence error is raised and nothing is attached
        asserterror ConGetLinesImpl.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingAttachedToCustContract(CustomerContract."No.", SubscriptionHeader."No.", TempArgument);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertNothingAttachedToCustContract(ContractNo: Code[20]; SubscriptionHeaderNo: Code[20]; var TempArgument: Record "Message Argument ori" temporary)
    var
        SubscriptionLine: Record "Subscription Line";
        CustSubContractLine: Record "Cust. Sub. Contract Line";
    begin
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeaderNo);
        SubscriptionLine.FindFirst();
        Assert.AreEqual('', SubscriptionLine."Subscription Contract No.", 'An unlicensed call must stamp no Subscription Line.');
        CustSubContractLine.SetRange("Subscription Contract No.", ContractNo);
        Assert.RecordIsEmpty(CustSubContractLine);
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'An unlicensed call must set no response.');
    end;
}
