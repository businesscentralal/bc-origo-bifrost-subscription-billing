namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Inventory.Item;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Document;
using Microsoft.Sales.Pricing;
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
        SupplierReferenceNotFoundEnLbl: Label 'The Usage Data Supplier Reference ''%1'' does not exist.', Locked = true;
        SupplierReferenceNotFoundIsLbl: Label 'Tilvísun birgis notkunargagna ''%1'' er ekki til.', Locked = true;
        StandardPackageEnLbl: Label 'The Subscription Package ''%1'' is a standard package of item ''%2'' and is applied automatically.', Locked = true;
        StandardPackageIsLbl: Label 'Áskriftarpakkinn ''%1'' er staðlaður pakki vörunnar ''%2'' og honum er beitt sjálfkrafa.', Locked = true;
        StandardPackageNextStepEnLbl: Label 'Leave ''%1'' out of subscriptionPackageCodes and resend the request.', Locked = true;
        StandardPackageNextStepIsLbl: Label 'Slepptu ''%1'' úr subscriptionPackageCodes og sendu beiðnina aftur.', Locked = true;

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
    procedure Scenario_244AC02_Extend_StandardPackageNamed_IsRefused_EN()
    begin
        AssertStandardPackageRefused(1033, false, StandardPackageEnLbl, StandardPackageNextStepEnLbl);
    end;

    [Test]
    procedure Scenario_244AC02_Extend_StandardPackageNamed_IsRefused_IS()
    begin
        AssertStandardPackageRefused(1039, false, StandardPackageIsLbl, StandardPackageNextStepIsLbl);
    end;

    [Test]
    procedure Scenario_244AC02_Extend_StandardAndOtherPackage_NothingIsApplied()
    begin
        AssertStandardPackageRefused(1033, true, StandardPackageEnLbl, StandardPackageNextStepEnLbl);
    end;

    [Test]
    procedure Scenario_244AC01_Extend_WithoutCodes_AppliesStandardPackageOnce()
    var
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        StandardPackage: Record "Subscription Package";
        ResponseJson: JsonObject;
    begin
        // Issue #244, AC1 | Time: none | Risk: None
        // [GIVEN] A new Subscription whose item has one standard package with a customer and a vendor line
        CreateExtendFixture(SubscriptionHeader, CustomerContract, VendorContract, StandardPackage);

        // [WHEN] Renewal.Extend extends it onto both contracts without package codes
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.Extend", BothContractsRequest(SubscriptionHeader."No.", CustomerContract."No.", VendorContract."No."));

        // [THEN] Each line of the package is created once and attached to its contract
        Assert.AreEqual(2, TestLibrary.ReadInteger(ResponseJson, 'newSubscriptionLineCount'), TestLibrary.AsText(ResponseJson));
        Assert.AreEqual(1, TestLibrary.ReadInteger(ResponseJson, 'custContractLinesCreated'), 'One customer contract line must be created.');
        Assert.AreEqual(1, TestLibrary.ReadInteger(ResponseJson, 'vendContractLinesCreated'), 'One vendor contract line must be created.');
        AssertPackageLineCount(SubscriptionHeader."No.", StandardPackage.Code, 2);
    end;

    [Test]
    procedure Scenario_244AC01_Extend_StandardPackageOfOtherPriceGroup_IsAppliedOnce()
    var
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        StandardPackage: Record "Subscription Package";
        OtherPackage: Record "Subscription Package";
    begin
        // Issue #244, AC1 | Time: none | Risk: None
        // [GIVEN] A blank-price-group Subscription and a second standard package of another price group
        CreateExtendFixture(SubscriptionHeader, CustomerContract, VendorContract, StandardPackage);
        TestLibrary.CreatePackage(OtherPackage, true, true, false);
        TestLibrary.AssignStandardPackageToItemForPriceGroup(SubscriptionHeader."Source No.", OtherPackage.Code, CreatePriceGroup());

        // [WHEN] [THEN] Naming that package applies it once beside the automatic one
        AssertNamedPackageApplied(SubscriptionHeader, CustomerContract, VendorContract, StandardPackage.Code, OtherPackage.Code);
    end;

    [Test]
    procedure Scenario_244AC01_Extend_OwnPriceGroup_DecidesWhatIsAutomatic()
    var
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        BlankPackage: Record "Subscription Package";
        GroupPackage: Record "Subscription Package";
        PriceGroup: Code[10];
        ResponseJson: JsonObject;
        RequestJson: JsonObject;
    begin
        // Issue #244, AC1 | Time: none | Risk: None
        // [GIVEN] A Subscription with a price group that has its own standard package beside a blank-group one
        CreateExtendFixture(SubscriptionHeader, CustomerContract, VendorContract, BlankPackage);
        PriceGroup := CreatePriceGroup();
        TestLibrary.CreatePackage(GroupPackage, true, true, false);
        TestLibrary.AssignStandardPackageToItemForPriceGroup(SubscriptionHeader."Source No.", GroupPackage.Code, PriceGroup);
        SubscriptionHeader."Customer Price Group" := PriceGroup;
        SubscriptionHeader.Modify(false);

        // [WHEN] [THEN] The group's own package is refused
        RequestJson := BothContractsRequest(SubscriptionHeader."No.", CustomerContract."No.", VendorContract."No.");
        RequestJson.Add('subscriptionPackageCodes', PackageCodeArray(GroupPackage.Code, ''));
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.Extend", RequestJson);
        TestLibrary.AssertRefusal(ResponseJson, 'InvalidParameter', GroupPackage.Code);
        AssertNothingWritten(SubscriptionHeader."No.", CustomerContract."No.", VendorContract."No.");

        // [THEN] The blank-group package is not automatic here, so naming it applies it once
        AssertNamedPackageApplied(SubscriptionHeader, CustomerContract, VendorContract, GroupPackage.Code, BlankPackage.Code);
    end;

    [Test]
    procedure Scenario_244AC01_Extend_NoMatchingPriceGroup_AllStandardPackagesAreAutomatic()
    var
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionPackage: Record "Subscription Package";
        Item: Record Item;
        Customer: Record Customer;
        Vendor: Record Vendor;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        // Issue #244, AC1 | Time: none | Risk: None
        // [GIVEN] A blank-price-group Subscription whose only standard package belongs to another group
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateVendor(Vendor);
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreatePackage(SubscriptionPackage, true, true, false);
        TestLibrary.AssignStandardPackageToItemForPriceGroup(Item."No.", SubscriptionPackage.Code, CreatePriceGroup());
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", Customer."No.");
        TestLibrary.CreateCustomerContract(CustomerContract, Customer."No.");
        TestLibrary.CreateVendorContract(VendorContract, Vendor."No.");

        // [WHEN] Renewal.Extend names it
        RequestJson := BothContractsRequest(SubscriptionHeader."No.", CustomerContract."No.", VendorContract."No.");
        RequestJson.Add('subscriptionPackageCodes', PackageCodeArray(SubscriptionPackage.Code, ''));
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.Extend", RequestJson);

        // [THEN] Microsoft would apply it by itself, so it is refused and nothing is written
        TestLibrary.AssertRefusal(ResponseJson, 'InvalidParameter', SubscriptionPackage.Code);
        AssertNothingWritten(SubscriptionHeader."No.", CustomerContract."No.", VendorContract."No.");
    end;

    [Test]
    procedure Scenario_244AC02_ExtendHelp_ListsStandardPackageRefusal()
    var
        ExtendImpl: Codeunit "Sub Ren Extend Impl ori";
        Errors: JsonArray;
        Entry: JsonToken;
        EntryText: Text;
        ErrorCount: Integer;
    begin
        // Issue #244, AC2 | Time: none | Risk: None
        ExtendImpl.GetErrors(Errors);
        foreach Entry in Errors do begin
            Entry.WriteTo(EntryText);
            if EntryText.Contains('is a standard package of item') then begin
                ErrorCount += 1;
                Assert.IsTrue(EntryText.Contains('InvalidParameter'), 'The error entry must carry InvalidParameter: ' + EntryText);
                Assert.IsTrue(EntryText.Contains('Leave that code out'), 'The error entry must give the next step: ' + EntryText);
            end;
        end;
        Assert.AreEqual(1, ErrorCount, 'The help must list the standard package refusal once.');
    end;

    local procedure AssertStandardPackageRefused(LanguageId: Integer; Mixed: Boolean; ExpectedMessage: Text; ExpectedNextStep: Text)
    var
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        StandardPackage: Record "Subscription Package";
        ExtraPackage: Record "Subscription Package";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        PreviousLanguage: Integer;
    begin
        // Issue #244, AC1 and AC2 | Time: none | Risk: None
        // [GIVEN] A new Subscription whose item has a standard package, and for a mixed list an extra one
        CreateExtendFixture(SubscriptionHeader, CustomerContract, VendorContract, StandardPackage);
        RequestJson := BothContractsRequest(SubscriptionHeader."No.", CustomerContract."No.", VendorContract."No.");
        if Mixed then begin
            TestLibrary.CreatePackage(ExtraPackage, true, true, false);
            TestLibrary.AssignPackageToItem(SubscriptionHeader."Source No.", ExtraPackage.Code, false);
        end;
        RequestJson.Add('subscriptionPackageCodes', PackageCodeArray(ExtraPackage.Code, StandardPackage.Code));

        // [WHEN] Renewal.Extend names the standard package in the given language
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.Extend", RequestJson);
        GlobalLanguage(PreviousLanguage);

        // [THEN] The call is refused with a next step and nothing is written
        TestLibrary.AssertRefusal(ResponseJson, 'InvalidParameter', StrSubstNo(ExpectedMessage, StandardPackage.Code, SubscriptionHeader."Source No."));
        Assert.AreEqual('subscriptionPackageCodes', TestLibrary.ReadText(ResponseJson, 'parameter'), 'The refusal must name the parameter.');
        Assert.AreEqual(Format(StandardPackage.Code), TestLibrary.ReadText(ResponseJson, 'received'), 'The refusal must repeat the package code.');
        Assert.AreEqual(StrSubstNo(ExpectedNextStep, StandardPackage.Code), TestLibrary.ReadText(ResponseJson, 'nextStep'), 'The refusal must give the next step.');
        AssertNothingWritten(SubscriptionHeader."No.", CustomerContract."No.", VendorContract."No.");
    end;

    local procedure AssertNamedPackageApplied(SubscriptionHeader: Record "Subscription Header"; CustomerContract: Record "Customer Subscription Contract"; VendorContract: Record "Vendor Subscription Contract"; AutomaticPackageCode: Code[20]; NamedPackageCode: Code[20])
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        RequestJson := BothContractsRequest(SubscriptionHeader."No.", CustomerContract."No.", VendorContract."No.");
        RequestJson.Add('subscriptionPackageCodes', PackageCodeArray(NamedPackageCode, ''));
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.Extend", RequestJson);

        Assert.AreEqual(4, TestLibrary.ReadInteger(ResponseJson, 'newSubscriptionLineCount'), TestLibrary.AsText(ResponseJson));
        AssertPackageLineCount(SubscriptionHeader."No.", AutomaticPackageCode, 2);
        AssertPackageLineCount(SubscriptionHeader."No.", NamedPackageCode, 2);
    end;

    local procedure CreateExtendFixture(var SubscriptionHeader: Record "Subscription Header"; var CustomerContract: Record "Customer Subscription Contract"; var VendorContract: Record "Vendor Subscription Contract"; var StandardPackage: Record "Subscription Package")
    var
        Customer: Record Customer;
        Vendor: Record Vendor;
        Item: Record Item;
    begin
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateVendor(Vendor);
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreatePackage(StandardPackage, true, true, false);
        TestLibrary.AssignPackageToItem(Item."No.", StandardPackage.Code, true);
        TestLibrary.SetContractAccounts(Customer."Gen. Bus. Posting Group", Item."Gen. Prod. Posting Group");
        TestLibrary.SetContractAccounts(Vendor."Gen. Bus. Posting Group", Item."Gen. Prod. Posting Group");
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", Customer."No.");
        TestLibrary.CreateCustomerContract(CustomerContract, Customer."No.");
        TestLibrary.CreateVendorContract(VendorContract, Vendor."No.");
    end;

    local procedure CreatePriceGroup(): Code[10]
    var
        CustomerPriceGroup: Record "Customer Price Group";
    begin
        CustomerPriceGroup.Init();
        CustomerPriceGroup.Code := CopyStr(DelChr(Format(CreateGuid()), '=', '{}-'), 1, MaxStrLen(CustomerPriceGroup.Code));
        CustomerPriceGroup.Insert(false);
        exit(CustomerPriceGroup.Code);
    end;

    local procedure BothContractsRequest(SubscriptionHeaderNo: Code[20]; CustomerContractNo: Code[20]; VendorContractNo: Code[20]) RequestJson: JsonObject
    begin
        RequestJson := ExtendRequest(SubscriptionHeaderNo, CustomerContractNo);
        RequestJson.Add('vendorContractNo', VendorContractNo);
    end;

    local procedure PackageCodeArray(FirstCode: Code[20]; SecondCode: Code[20]) PackageCodes: JsonArray
    begin
        if FirstCode <> '' then
            PackageCodes.Add(FirstCode);
        if SecondCode <> '' then
            PackageCodes.Add(SecondCode);
    end;

    local procedure AssertPackageLineCount(SubscriptionHeaderNo: Code[20]; PackageCode: Code[20]; ExpectedCount: Integer)
    var
        SubscriptionLine: Record "Subscription Line";
    begin
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeaderNo);
        SubscriptionLine.SetRange("Subscription Package Code", PackageCode);
        Assert.RecordCount(SubscriptionLine, ExpectedCount);
    end;

    local procedure AssertNothingWritten(SubscriptionHeaderNo: Code[20]; CustomerContractNo: Code[20]; VendorContractNo: Code[20])
    var
        VendSubContractLine: Record "Vend. Sub. Contract Line";
    begin
        AssertNothingExtended(SubscriptionHeaderNo, CustomerContractNo, 0, 0);
        VendSubContractLine.SetRange("Subscription Contract No.", VendorContractNo);
        Assert.RecordIsEmpty(VendSubContractLine);
    end;

    [Test]
    procedure Scenario_214AC01_Extend_UnknownSupplierReference_IsRefused_EN()
    begin
        AssertUnknownSupplierReferenceRefused(1033, 2147483000, SupplierReferenceNotFoundEnLbl);
    end;

    [Test]
    procedure Scenario_214AC01_Extend_UnknownSupplierReference_IsRefused_IS()
    begin
        AssertUnknownSupplierReferenceRefused(1039, 2147483000, SupplierReferenceNotFoundIsLbl);
    end;

    [Test]
    procedure Scenario_214AC01_Extend_NegativeSupplierReference_IsRefused()
    begin
        AssertUnknownSupplierReferenceRefused(1033, -1, SupplierReferenceNotFoundEnLbl);
    end;

    [Test]
    procedure Scenario_214AC01_Extend_UnknownSupplierReference_BothContracts_IsRefused()
    var
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        VendorSubscriptionHeader: Record "Subscription Header";
        VendSubContractLine: Record "Vend. Sub. Contract Line";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        LineCountBefore: Integer;
        ContractLineCountBefore: Integer;
        VendorLineCountBefore: Integer;
    begin
        // Issue #214, AC1 combined input | Time: none | Risk: None
        // [GIVEN] A Subscription, a customer contract, a vendor contract and a number with no supplier reference
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        TestLibrary.CreateBillableVendorContract(VendorContract, VendorSubscriptionHeader);
        CountLines(SubscriptionHeader."No.", CustomerContract."No.", LineCountBefore, ContractLineCountBefore);
        VendSubContractLine.SetRange("Subscription Contract No.", VendorContract."No.");
        VendorLineCountBefore := VendSubContractLine.Count();
        AssertSupplierReferenceAbsent(2147483000);

        // [WHEN] Renewal.Extend names both contracts and the unknown reference
        RequestJson := ExtendRequest(SubscriptionHeader."No.", CustomerContract."No.");
        RequestJson.Add('vendorContractNo', VendorContract."No.");
        RequestJson.Add('supplierReferenceEntryNo', 2147483000);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.Extend", RequestJson);

        // [THEN] The call is refused and neither contract gets a line
        TestLibrary.AssertRefusal(ResponseJson, 'RecordNotFound', 'supplierReferenceEntryNo');
        AssertNothingExtended(SubscriptionHeader."No.", CustomerContract."No.", LineCountBefore, ContractLineCountBefore);
        Assert.AreEqual(VendorLineCountBefore, VendSubContractLine.Count(), 'A refused call must add no vendor contract line.');
    end;

    [Test]
    procedure Scenario_214AC02_Extend_ZeroSupplierReference_MeansNoLink()
    var
        RequestJson: JsonObject;
    begin
        // Issue #214, AC2 | Time: none | Risk: None
        RequestJson.Add('supplierReferenceEntryNo', 0);
        AssertExtendedWithSupplierReference(RequestJson, 0);
    end;

    [Test]
    procedure Scenario_214AC02_Extend_WithoutSupplierReference_MeansNoLink()
    var
        RequestJson: JsonObject;
    begin
        // Issue #214, AC2 | Time: none | Risk: None
        AssertExtendedWithSupplierReference(RequestJson, 0);
    end;

    [Test]
    procedure Scenario_214AC02_Extend_ExistingSupplierReference_IsAssigned()
    begin
        AssertExistingSupplierReferenceAssigned(Enum::"Usage Data Reference Type"::Subscription);
    end;

    [Test]
    procedure Scenario_214AC02_Extend_ExistingProductReference_IsAssigned()
    begin
        // Clarification 1: the type of the reference is not checked.
        AssertExistingSupplierReferenceAssigned(Enum::"Usage Data Reference Type"::Product);
    end;

    [Test]
    procedure Scenario_214AC02_Extend_ExistingCustomerReference_IsAssigned()
    begin
        // Clarification 1: the type of the reference is not checked.
        AssertExistingSupplierReferenceAssigned(Enum::"Usage Data Reference Type"::Customer);
    end;

    [Test]
    procedure Scenario_214AC03_ExtendHelp_ListsUnknownSupplierReference()
    var
        ExtendImpl: Codeunit "Sub Ren Extend Impl ori";
        Errors: JsonArray;
        Parameters: JsonArray;
        Entry: JsonToken;
        EntryText: Text;
        ErrorCount: Integer;
        ParameterCount: Integer;
    begin
        // Issue #214, AC3 | Time: none | Risk: None
        // [WHEN] The help contract of Renewal.Extend is read
        ExtendImpl.GetErrors(Errors);
        ExtendImpl.GetParameters(Parameters);

        // [THEN] One RecordNotFound entry names the parameter, and the parameter help states what 0 means
        foreach Entry in Errors do begin
            Entry.WriteTo(EntryText);
            if EntryText.Contains('supplierReferenceEntryNo') then begin
                ErrorCount += 1;
                Assert.IsTrue(EntryText.Contains('RecordNotFound'), 'The error entry must carry RecordNotFound: ' + EntryText);
                Assert.IsTrue(EntryText.Contains(SupplierReferenceNotFoundEnLbl), 'The error entry must quote the refusal: ' + EntryText);
            end;
        end;
        Assert.AreEqual(1, ErrorCount, 'The help must list the unknown supplier reference once.');
        foreach Entry in Parameters do
            if TestLibrary.ReadText(Entry.AsObject(), 'name') = 'supplierReferenceEntryNo' then begin
                ParameterCount += 1;
                Entry.WriteTo(EntryText);
                Assert.IsTrue(EntryText.Contains('0 or left out means no link'), 'The parameter help must state what 0 means: ' + EntryText);
            end;
        Assert.AreEqual(1, ParameterCount, 'The help must describe supplierReferenceEntryNo once.');
    end;

    local procedure AssertUnknownSupplierReferenceRefused(LanguageId: Integer; UnknownEntryNo: Integer; ExpectedMessage: Text)
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        PreviousLanguage: Integer;
        LineCountBefore: Integer;
        ContractLineCountBefore: Integer;
    begin
        // Issue #214, AC1 | Time: none | Risk: None
        // [GIVEN] A Subscription on a customer contract and a number with no Usage Data Supplier Reference
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        CountLines(SubscriptionHeader."No.", CustomerContract."No.", LineCountBefore, ContractLineCountBefore);
        AssertSupplierReferenceAbsent(UnknownEntryNo);

        // [WHEN] Renewal.Extend sends that number in the given language
        RequestJson := ExtendRequest(SubscriptionHeader."No.", CustomerContract."No.");
        RequestJson.Add('supplierReferenceEntryNo', UnknownEntryNo);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.Extend", RequestJson);
        GlobalLanguage(PreviousLanguage);

        // [THEN] The call is refused with RecordNotFound for the parameter and nothing is written
        TestLibrary.AssertRefusal(ResponseJson, 'RecordNotFound', StrSubstNo(ExpectedMessage, Format(UnknownEntryNo, 0, 9)));
        Assert.AreEqual('supplierReferenceEntryNo', TestLibrary.ReadText(ResponseJson, 'parameter'), 'The refusal must name the parameter.');
        Assert.AreEqual(Format(UnknownEntryNo, 0, 9), TestLibrary.ReadText(ResponseJson, 'received'), 'The refusal must repeat the received value.');
        AssertNothingExtended(SubscriptionHeader."No.", CustomerContract."No.", LineCountBefore, ContractLineCountBefore);
    end;

    local procedure AssertExistingSupplierReferenceAssigned(ReferenceType: Enum "Usage Data Reference Type")
    var
        UsageDataSupplierReference: Record "Usage Data Supplier Reference";
        RequestJson: JsonObject;
    begin
        // Issue #214, AC2 | Time: none | Risk: None
        // [GIVEN] A Usage Data Supplier Reference of the given type
        UsageDataSupplierReference.Init();
        UsageDataSupplierReference."Supplier No." := 'XSB214';
        UsageDataSupplierReference.Type := ReferenceType;
        UsageDataSupplierReference.Validate("Supplier Reference", 'XSB214REF');
        UsageDataSupplierReference.Insert(false);

        RequestJson.Add('supplierReferenceEntryNo', UsageDataSupplierReference."Entry No.");
        AssertExtendedWithSupplierReference(RequestJson, UsageDataSupplierReference."Entry No.");
    end;

    local procedure AssertExtendedWithSupplierReference(RequestJson: JsonObject; ExpectedEntryNo: Integer)
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        ResponseJson: JsonObject;
        NewEntryNoToken: JsonToken;
    begin
        // [GIVEN] A Subscription on a customer contract
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);

        // [WHEN] Renewal.Extend runs with the given supplier reference input
        RequestJson.Add('subscriptionHeaderNo', SubscriptionHeader."No.");
        RequestJson.Add('customerContractNo', CustomerContract."No.");
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.Extend", RequestJson);

        // [THEN] The new line is created and carries the expected reference
        Assert.AreEqual('Success', TestLibrary.ReadText(ResponseJson, 'status'), TestLibrary.AsText(ResponseJson));
        Assert.AreEqual(1, TestLibrary.ReadInteger(ResponseJson, 'newSubscriptionLineCount'), 'The standard package must add one line.');
        foreach NewEntryNoToken in TestLibrary.ReadArray(ResponseJson, 'newSubscriptionLineEntryNos') do begin
            SubscriptionLine.Get(NewEntryNoToken.AsValue().AsInteger());
            Assert.AreEqual(ExpectedEntryNo, SubscriptionLine."Supplier Reference Entry No.", 'The new line must carry the requested supplier reference.');
        end;
    end;

    local procedure ExtendRequest(SubscriptionHeaderNo: Code[20]; CustomerContractNo: Code[20]) RequestJson: JsonObject
    begin
        RequestJson.Add('subscriptionHeaderNo', SubscriptionHeaderNo);
        RequestJson.Add('customerContractNo', CustomerContractNo);
    end;

    local procedure CountLines(SubscriptionHeaderNo: Code[20]; CustomerContractNo: Code[20]; var LineCount: Integer; var ContractLineCount: Integer)
    var
        SubscriptionLine: Record "Subscription Line";
        CustSubContractLine: Record "Cust. Sub. Contract Line";
    begin
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeaderNo);
        LineCount := SubscriptionLine.Count();
        CustSubContractLine.SetRange("Subscription Contract No.", CustomerContractNo);
        ContractLineCount := CustSubContractLine.Count();
    end;

    local procedure AssertSupplierReferenceAbsent(EntryNo: Integer)
    var
        UsageDataSupplierReference: Record "Usage Data Supplier Reference";
    begin
        UsageDataSupplierReference.SetRange("Entry No.", EntryNo);
        Assert.RecordIsEmpty(UsageDataSupplierReference);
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
        Assert.AreEqual(ExpectedLineCount, SubscriptionLine.Count(), 'A refused call must add no Subscription Line.');
        CustSubContractLine.SetRange("Subscription Contract No.", CustomerContractNo);
        Assert.AreEqual(ExpectedContractLineCount, CustSubContractLine.Count(), 'A refused call must add no contract line.');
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
