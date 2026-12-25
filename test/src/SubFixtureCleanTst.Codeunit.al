namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Purchases.Document;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Microsoft.Inventory.Item;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using System.Apps;
using System.Environment.Configuration;
using System.TestLibraries.Utilities;

/// <summary>#208: the fixtures leave a used company as they found it, and tests pass on a used company.</summary>
codeunit 95735 "Sub Fixture Clean Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        FixtureRun: Codeunit "Sub Fixture Run ori";
        OrphanTok: Label 'X93AABBCCDDEEFFAABBC', Locked = true;
        OwnedTok: Label 'X93CCBBAADDEEFFCCBBA', Locked = true;
        LookalikeTok: Label 'X93LOOKALIKE', Locked = true;
        ForeignTok: Label 'XSBA208F', Locked = true;

    [Test]
    procedure Scenario_AC01_ClearClean()
    begin
        FixtureRun.Execute(Codeunit::"Sub Effect Count Tst ori", 'Scenario_AC03_ClearProposal_ContractOnlyCountsLines', false);
        AssertNoCountRows();
    end;

    [Test]
    procedure Scenario_AC02_DeleteClean()
    begin
        FixtureRun.Execute(Codeunit::"Sub Effect Count Tst ori", 'Scenario_AC03_DeleteDocuments_DeduplicatesDocumentKeys', false);
        AssertNoCountRows();
    end;

    [Test]
    procedure Scenario_AC03_CountError()
    begin
        AssertCountFault('FaultError');
    end;

    [Test]
    procedure Scenario_AC04_CountAssert()
    begin
        AssertCountFault('FaultAssert');
    end;

    [Test]
    procedure Scenario_AC04_FalseCount()
    begin
        AssertCountFault('FaultFalseCount');
    end;

    [Test]
    procedure Scenario_AC01_Legacy()
    var
        CustomerContract: Record "Customer Subscription Contract";
        BillingLine: Record "Billing Line";
    begin
        // [GIVEN] An orphan of an earlier run, and two lookalikes: an existing contract and another shape.
        SeedLine(OrphanTok);
        if not CustomerContract.Get(OwnedTok) then begin
            CustomerContract.Init();
            CustomerContract."No." := OwnedTok;
            CustomerContract.Insert(false);
        end;
        SeedLine(OwnedTok);
        SeedLine(LookalikeTok);
        Commit();
        FixtureRun.RemoveCountFixtureLines();
        BillingLine.SetRange("Subscription Contract No.", OrphanTok);
        Assert.RecordIsEmpty(BillingLine);
        BillingLine.SetFilter("Subscription Contract No.", '%1|%2', OwnedTok, LookalikeTok);
        Assert.AreEqual(2, BillingLine.Count(), 'Lookalike rows must survive.');
        BillingLine.DeleteAll(false);
        CustomerContract.Delete(false);
        Commit();
    end;

    [Test]
    procedure Scenario_AC05_Setup()
    begin
        AssertSetupRestored('Scenario_AC02_NoStaleState', true, false);
    end;

    [Test]
    procedure Scenario_AC06_Absent()
    begin
        AssertSetupRestored('Scenario_AC02_NoStaleState', false, false);
    end;

    [Test]
    procedure Scenario_AC07_Dispatch()
    begin
        AssertSetupRestored('FaultDispatch', true, true);
        AssertSetupRestored('FaultDispatch', false, true);
    end;

    [Test]
    procedure Scenario_AC08_Assert()
    begin
        AssertSetupRestored('FaultAssert', true, true);
        AssertSetupRestored('FaultAssert', false, true);
    end;

    [Test]
    procedure Scenario_AC05_LegacySeries()
    var
        Setup: Record "Subscription Contract Setup";
        Saved: Record "Subscription Contract Setup";
        HadSetup: Boolean;
    begin
        HadSetup := Saved.Get();
        if Setup.Get() then
            Setup.Delete(false);
        Setup.Init();
        Setup."Subscription Header No." := 'BIFT-S115';
        Setup."Cust. Sub. Contract Nos." := 'BIFT-S115';
        Setup."Vend. Sub. Contract Nos." := 'XSB208-KEEP';
        Setup.Insert(false);
        FixtureRun.RepairLegacySeries();
        Setup.Get();
        Assert.AreEqual('', Setup."Subscription Header No.", 'The legacy series is blanked.');
        Assert.AreEqual('', Setup."Cust. Sub. Contract Nos.", 'The legacy series is blanked.');
        Assert.AreEqual('XSB208-KEEP', Setup."Vend. Sub. Contract Nos.", 'Any other series is kept.');
        PutBack(Saved, HadSetup);
    end;

    [Test]
    procedure Scenario_AC09_Http()
    var
        Saved: Record "NAV App Setting";
        HadSetting: Boolean;
        State: Integer;
        Scenario: Text;
    begin
        HadSetting := Saved.Get(FoundationId());
        // 0 = absent, 1 = blocked, 2 = allowed; across success, dispatch error and assertion failure.
        for State := 0 to 2 do
            foreach Scenario in ScenarioList() do begin
                SetHttp(State);
                Commit();
                if Scenario.StartsWith('Fault') then begin
                    asserterror FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", Scenario, false);
                    Assert.ExpectedError('Injected status fixture failure.');
                end else
                    FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", Scenario, false);
                Assert.AreEqual(State, HttpState(), Scenario + ' must restore the HTTP setting.');
            end;
        if HadSetting then
            if Saved."Allow HttpClient Requests" then
                SetHttp(2)
            else
                SetHttp(1)
        else
            SetHttp(0);
        Commit();
    end;

    [Test]
    procedure Scenario_AC10_DueLine()
    var
        ShouldHave: Codeunit "Sub Should Have Tst ori";
        TestLibrary: Codeunit "Sub Test Library ori";
        Before: Text;
    begin
        TestLibrary.UseOwnDocumentNos();
        Before := SeedForeignLine();
        ShouldHave.AddLinesToInvoice_DueVendorLine_PersistsBilling();
        AssertForeignLineAndRemove(Before);
    end;

    [Test]
    procedure Scenario_AC11_NoDue()
    var
        ShouldHave: Codeunit "Sub Should Have Tst ori";
        Before: Text;
    begin
        Before := SeedForeignLine();
        ShouldHave.AddLinesToInvoice_NoDueLines_SucceedsWithZero();
        AssertForeignLineAndRemove(Before);
    end;

    [Test]
    procedure Scenario_AC10_Restore()
    var
        Before: Text;
    begin
        Before := SeedForeignLine();
        asserterror FixtureRun.Execute(Codeunit::"Sub Should Have Tst ori", 'FaultForeign', true);
        Assert.ExpectedError('Injected invoice fixture failure.');
        AssertForeignLineAndRemove(Before);
    end;

    [Test]
    procedure Scenario_AC12_Refusal()
    var
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        PurchaseHeader: Record "Purchase Header";
        TestLibrary: Codeunit "Sub Test Library ori";
        TestLib: Codeunit "Sub Test Lib ori";
        Response: JsonObject;
        Request: JsonObject;
        Before: Text;
    begin
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.CreateBillableVendorContract(VendorContract, SubscriptionHeader);
        PurchaseHeader.Init();
        PurchaseHeader."Document Type" := PurchaseHeader."Document Type"::Invoice;
        PurchaseHeader.Insert(true);
        PurchaseHeader.Validate("Buy-from Vendor No.", VendorContract."Buy-from Vendor No.");
        PurchaseHeader.Modify(true);
        Before := SeedForeignLine();
        Response := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.VendorContract.AddLinesToInvoice", PurchaseHeader."No.", Request, false);
        TestLib.AssertRefused(Response, 'pending billing proposal line');
        Assert.AreEqual('PreconditionFailed', TestLib.GetText(Response, 'code'), 'The refusal code is unchanged.');
        AssertForeignLineAndRemove(Before);
    end;

    [Test]
    procedure Scenario_AC13_Customer()
    var
        Oracle: Codeunit "Sub PU Oracle Tst ori";
    begin
        SeedOrphanSubscriptionLine(Enum::"Service Partner"::Customer);
        Oracle.Oracle_CreateProposal_RecentItemPrices_MatchesMicrosoft();
        RemoveOrphanSubscriptionLine();
    end;

    [Test]
    procedure Scenario_AC14_Vendor()
    var
        Oracle: Codeunit "Sub PU Oracle Tst ori";
    begin
        SeedOrphanSubscriptionLine(Enum::"Service Partner"::Customer);
        Oracle.Oracle_CreateProposal_VendorRecentItemPrices_MatchesMicrosoft();
        RemoveOrphanSubscriptionLine();
    end;

    [Test]
    procedure Scenario_AC19_UnfilteredTemplate_SkipsExcludedAndOtherPartner()
    var
        Customer: Record Customer;
        Vendor: Record Vendor;
        Item: Record Item;
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        Included: Record "Subscription Line";
        Excluded: Record "Subscription Line";
        VendorLine: Record "Subscription Line";
        PriceTemplate: Record "Price Update Template";
        Proposal: Record "Sub. Contr. Price Update Line";
        PULib: Codeunit "Sub PU Test Lib ori";
    begin
        // [GIVEN] One line to update, one excluded line and one vendor line.
        PULib.Initialize();
        PULib.CreateCustomer(Customer);
        PULib.CreateVendor(Vendor);
        PULib.CreateItem(Item, 157.35, 61.2);
        PULib.CreateCustomerContract(CustomerContract, Customer);
        PULib.CreateVendorContract(VendorContract, Vendor);
        PULib.CreateSubscriptionHeader(SubscriptionHeader, Item, Customer."No.", 1);
        PULib.CreateSubscriptionLine(Included, SubscriptionHeader, Enum::"Service Partner"::Customer, CustomerContract."No.", 100, 100, 0, CalcDate('<30D>', WorkDate()), 0D);
        PULib.CreateSubscriptionLine(Excluded, SubscriptionHeader, Enum::"Service Partner"::Customer, CustomerContract."No.", 100, 100, 0, CalcDate('<30D>', WorkDate()), 0D);
        Excluded."Exclude from Price Update" := true;
        Excluded.Modify(false);
        PULib.CreateSubscriptionLine(VendorLine, SubscriptionHeader, Enum::"Service Partner"::Vendor, VendorContract."No.", 100, 100, 0, CalcDate('<30D>', WorkDate()), 0D);
        PULib.CreatePriceUpdateTemplate(PriceTemplate, Enum::"Service Partner"::Customer, Enum::"Price Update Method"::"Price by %", 5, '<0D>', '<1Y>', '<12M>');
        // [WHEN] The copy creates a proposal from a template without filters.
        PULib.InvokeCreateProposal(PriceTemplate.Code, CalcDate('<1Y>', WorkDate()), WorkDate());
        // [THEN] Only the line the default filters select is proposed.
        Proposal.SetRange("Price Update Template Code", PriceTemplate.Code);
        Assert.AreEqual(1, Proposal.Count(), 'Only one line may be proposed.');
        Proposal.FindFirst();
        Assert.AreEqual(Included."Entry No.", Proposal."Subscription Line Entry No.", 'Excluded and vendor lines stay out.');
    end;

    [Test]
    procedure Scenario_AC15_OmittedLocale()
    var
        Import: Codeunit "Sub Imp CrContr Tst ori";
        Previous: Integer;
    begin
        Previous := GlobalLanguage();
        GlobalLanguage(1039);
        Import.Scenario_AC12_OmittedType();
        GlobalLanguage(Previous);
    end;

    [Test]
    procedure Scenario_AC16_CommentLocale()
    var
        Import: Codeunit "Sub Imp CrContr Tst ori";
        Previous: Integer;
    begin
        Previous := GlobalLanguage();
        GlobalLanguage(1039);
        Import.Scenario_AC13_CommentOptIn();
        GlobalLanguage(Previous);
    end;

    [Test]
    procedure Scenario_AC17_SkipLocale()
    var
        Preview: Codeunit "Sub Bil PrvDocs SkipTst ori";
        Previous: Integer;
    begin
        Previous := GlobalLanguage();
        GlobalLanguage(1039);
        Preview.Scenario_AC09_NegativeSkip();
        GlobalLanguage(Previous);
    end;

    [Test]
    procedure Scenario_AC18_TakeLocale()
    var
        Preview: Codeunit "Sub Bil PrvDocs SkipTst ori";
        Previous: Integer;
    begin
        Previous := GlobalLanguage();
        GlobalLanguage(1039);
        Preview.Scenario_AC10_NegativeTake();
        GlobalLanguage(Previous);
    end;

    local procedure AssertCountFault(Scenario: Text)
    begin
        asserterror FixtureRun.Execute(Codeunit::"Sub Effect Count Tst ori", Scenario, false);
        Assert.ExpectedError('Injected count fixture failure.');
        AssertNoCountRows();
    end;

    local procedure AssertNoCountRows()
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetFilter("Subscription Contract No.", 'X93*');
        BillingLine.SetRange("Billing Template Code", '');
        BillingLine.SetRange("Subscription Line Entry No.", 0);
        Assert.RecordIsEmpty(BillingLine);
    end;

    local procedure AssertSetupRestored(Scenario: Text; Present: Boolean; Fails: Boolean)
    var
        Setup: Record "Subscription Contract Setup";
        Saved: Record "Subscription Contract Setup";
        HadSetup: Boolean;
        Before: Text;
    begin
        HadSetup := Saved.Get();
        if Setup.Get() then
            Setup.Delete(false);
        if Present then begin
            Setup.Init();
            Setup."Subscription Header No." := 'XSB208-SUB';
            Setup."Cust. Sub. Contract Nos." := 'XSB208-CUST';
            Setup."Vend. Sub. Contract Nos." := 'XSB208-VEND';
            Setup.Insert(false);
        end;
        Commit();
        Before := SetupState();
        if Fails then begin
            asserterror FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", Scenario, false);
            Assert.ExpectedError('Injected status fixture failure.');
        end else
            FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", Scenario, false);
        Assert.AreEqual(Before, SetupState(), Scenario + ' must restore Subscription Contract Setup.');
        PutBack(Saved, HadSetup);
    end;

    local procedure SetupState() State: Text
    var
        Setup: Record "Subscription Contract Setup";
        SetupRef: RecordRef;
        SetupField: FieldRef;
        Index: Integer;
    begin
        if not Setup.Get() then
            exit('absent');
        SetupRef.GetTable(Setup);
        for Index := 1 to SetupRef.FieldCount() do begin
            SetupField := SetupRef.FieldIndex(Index);
            if (SetupField.Number() < 2000000000) and (SetupField.Class() = FieldClass::Normal) then
                State += Format(SetupField.Value(), 0, 9) + '|';
        end;
    end;

    local procedure PutBack(var Saved: Record "Subscription Contract Setup"; HadSetup: Boolean)
    var
        Setup: Record "Subscription Contract Setup";
    begin
        if Setup.Get() then
            Setup.Delete(false);
        if HadSetup then begin
            Setup := Saved;
            Setup.Insert(false, true);
        end;
        Commit();
    end;

    local procedure ScenarioList() Scenarios: List of [Text]
    begin
        Scenarios.Add('Scenario_AC06_Ready_EN');
        Scenarios.Add('FaultDispatch');
        Scenarios.Add('FaultAssert');
    end;

    local procedure FoundationId() AppId: Guid
    var
        TestInfo: ModuleInfo;
        Dependency: ModuleDependencyInfo;
    begin
        NavApp.GetCurrentModuleInfo(TestInfo);
        foreach Dependency in TestInfo.Dependencies() do
            if Dependency.Name() = 'Bifrost Foundation' then
                AppId := Dependency.Id();
    end;

    local procedure SetHttp(State: Integer)
    var
        AppSetting: Record "NAV App Setting";
    begin
        if AppSetting.Get(FoundationId()) then
            AppSetting.Delete();
        if State = 0 then
            exit;
        AppSetting.Init();
        AppSetting."App ID" := FoundationId();
        AppSetting."Allow HttpClient Requests" := State = 2;
        AppSetting.Insert();
    end;

    local procedure HttpState(): Integer
    var
        AppSetting: Record "NAV App Setting";
    begin
        if not AppSetting.Get(FoundationId()) then
            exit(0);
        if AppSetting."Allow HttpClient Requests" then
            exit(2);
        exit(1);
    end;

    local procedure SeedLine(ContractNo: Code[20])
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.Init();
        BillingLine."Entry No." := 0;
        BillingLine."Subscription Contract No." := ContractNo;
        BillingLine."Document Type" := BillingLine."Document Type"::Invoice;
        BillingLine.Insert(false);
    end;

    local procedure SeedForeignLine(): Text
    begin
        SeedLine(ForeignTok);
        Commit();
        exit(ForeignState());
    end;

    local procedure ForeignState(): Text
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetRange("Subscription Contract No.", ForeignTok);
        Assert.AreEqual(1, BillingLine.Count(), 'The foreign line must be there.');
        BillingLine.FindFirst();
        exit(Format(BillingLine."Entry No.") + '|' + Format(BillingLine.SystemId) + '|' + Format(BillingLine."Document Type"));
    end;

    local procedure AssertForeignLineAndRemove(Before: Text)
    var
        BillingLine: Record "Billing Line";
    begin
        Assert.AreEqual(Before, ForeignState(), 'The foreign line must be unchanged.');
        BillingLine.SetRange("Subscription Contract No.", ForeignTok);
        BillingLine.DeleteAll(false);
        Commit();
    end;

    // The diagnosed used state (#208 AC3): a leftover line, excluded from price update, whose subscription has no item.
    local procedure SeedOrphanSubscriptionLine(Partner: Enum "Service Partner")
    var
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
    begin
        RemoveOrphanSubscriptionLine();
        SubscriptionHeader.Init();
        SubscriptionHeader."No." := 'XSB208ORPHAN';
        SubscriptionHeader.Type := SubscriptionHeader.Type::Item;
        SubscriptionHeader.Insert(false);
        SubscriptionLine.Init();
        SubscriptionLine."Entry No." := 0;
        SubscriptionLine."Subscription Header No." := SubscriptionHeader."No.";
        SubscriptionLine.Partner := Partner;
        SubscriptionLine."Invoicing via" := Enum::"Invoicing Via"::Contract;
        SubscriptionLine."Exclude from Price Update" := true;
        SubscriptionLine.Insert(false);
    end;

    local procedure RemoveOrphanSubscriptionLine()
    var
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
    begin
        SubscriptionLine.SetRange("Subscription Header No.", 'XSB208ORPHAN');
        SubscriptionLine.DeleteAll(false);
        if SubscriptionHeader.Get('XSB208ORPHAN') then
            SubscriptionHeader.Delete(false);
    end;
}
