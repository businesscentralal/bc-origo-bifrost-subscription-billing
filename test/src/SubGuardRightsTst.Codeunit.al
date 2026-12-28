namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using System.Diagnostics;
using System.Environment;
using System.Reflection;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Issue #228: Business Central runs an automatic subscriber with the rights of the caller, so a subscriber on
/// Foundation's Message Argument must be executable by a user who has no permission set of this app.
/// The test role grants execute on every codeunit except those of the excluded set of this app, so without the
/// inherent properties Scenario_228AC01 and AC02 fail on the subscriber, and Scenario_228AC03 on its metadata.
/// </summary>
codeunit 95798 "Sub Guard Rights Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LibraryERM: Codeunit "Library - ERM";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PermissionsMock: Codeunit "Permissions Mock";
        TestLib: Codeunit "Sub Test Lib ori";
        TestLibrary: Codeunit "Sub Test Library ori";
        // Microsoft's role for the Subscription Billing tables. The D365 sets are not used here: they grant execute on every codeunit.
        SubscriptionBillingTok: Label 'Sub. Billing Admin', Locked = true;
        TestRightsTok: Label 'Sub Guard Rights ori', Locked = true;
        FixtureKeyTok: Label 'XRIGHTS228', Locked = true;
        AppIdTok: Label '{dd7b8bd8-f93e-4ac4-a251-1a132a14ef3d}', Locked = true;

    [Test]
    procedure Scenario_228AC01_UnrelatedTable_IsWritten_English()
    begin
        WriteUnrelatedTable(1033);
    end;

    [Test]
    procedure Scenario_228AC01_UnrelatedTable_IsWritten_Icelandic()
    begin
        WriteUnrelatedTable(1039);
    end;

    [Test]
    procedure Scenario_228AC02_ContractCurrency_IsRefused_English()
    begin
        CheckContractCurrencyRefused(1033);
    end;

    [Test]
    procedure Scenario_228AC02_ContractCurrency_IsRefused_Icelandic()
    begin
        CheckContractCurrencyRefused(1039);
    end;

    [Test]
    procedure Scenario_228AC03_ArgumentSubscribers_HaveInherentExecute()
    var
        EventSubscription: Record "Event Subscription";
        CodeunitMetadata: Record "CodeUnit Metadata";
        AppId: Guid;
        Checked: Integer;
    begin
        Evaluate(AppId, AppIdTok);

        // [WHEN] Every subscriber of this app on Foundation's Message Argument is read
        EventSubscription.SetRange("Publisher Object Type", EventSubscription."Publisher Object Type"::Table);
        EventSubscription.SetRange("Publisher Object ID", Database::"Message Argument ori");
        if EventSubscription.FindSet() then
            repeat
                if CodeunitMetadata.Get(EventSubscription."Subscriber Codeunit ID") then
                    if CodeunitMetadata."App ID" = AppId then begin
                        // [THEN] Its codeunit carries both properties
                        Assert.IsTrue(CodeunitMetadata.InherentPermissions.Contains('X'), CodeunitMetadata.Name + ' needs InherentPermissions = X.');
                        Assert.IsTrue(CodeunitMetadata.InherentEntitlements.Contains('X'), CodeunitMetadata.Name + ' needs InherentEntitlements = X.');
                        Checked += 1;
                    end;
            until EventSubscription.Next() = 0;
        Assert.AreNotEqual(0, Checked, 'No subscriber on Message Argument was found.');
    end;

    local procedure WriteUnrelatedTable(LanguageId: Integer)
    var
        Fixture: Record "Sub MCP Fixture ori";
        PrimaryKey: JsonObject;
        Fields: JsonObject;
        Response: JsonObject;
    begin
        // [GIVEN] A caller with Foundation's rights and the right to one unrelated table, without any role of this app
        Assert.IsTrue(PermissionsMock.IsStarted(), 'Permission mocking must be enabled.');
        PrimaryKey.Add('FixtureKey', FixtureKeyTok);
        PrimaryKey.Add('Name', Format(LanguageId, 0, 9));
        Fields.Add('Value', FixtureKeyTok);
        CoverByChangeLog(Database::"Sub MCP Fixture ori");
        Commit();
        LowerPermissions.SetExactPermissionSet(TestRightsTok);

        // [WHEN] Data.Records.Set writes the unrelated table
        Response := SetRecord(Database::"Sub MCP Fixture ori", PrimaryKey, Fields, LanguageId);
        LowerPermissions.SetOutsideO365Scope();

        // [THEN] The row is written
        TestLib.AssertSuccess(Response);
        Assert.IsTrue(Fixture.Get(FixtureKeyTok, Format(LanguageId, 0, 9)), 'The row must be written.');
        Assert.AreEqual(FixtureKeyTok, Fixture.Value, 'The value must be written.');
    end;

    // Foundation writes a table through Data.Records only when the Change Log covers it, or the write guard is open.
    local procedure CoverByChangeLog(TableNo: Integer)
    var
        ChangeLogSetup: Record "Change Log Setup";
        ChangeLogSetupTable: Record "Change Log Setup (Table)";
    begin
        if not ChangeLogSetup.Get() then
            ChangeLogSetup.Insert();
        ChangeLogSetup."Change Log Activated" := true;
        ChangeLogSetup.Modify();
        if not ChangeLogSetupTable.Get(TableNo) then begin
            ChangeLogSetupTable."Table No." := TableNo;
            ChangeLogSetupTable.Insert();
        end;
        ChangeLogSetupTable."Log Insertion" := ChangeLogSetupTable."Log Insertion"::"All Fields";
        ChangeLogSetupTable."Log Modification" := ChangeLogSetupTable."Log Modification"::"All Fields";
        ChangeLogSetupTable.Modify();
    end;

    local procedure CheckContractCurrencyRefused(LanguageId: Integer)
    var
        Customer: Record Customer;
        CustomerContract: Record "Customer Subscription Contract";
        Vendor: Record Vendor;
        VendorContract: Record "Vendor Subscription Contract";
        CurrencyCode: Code[10];
    begin
        // [GIVEN] A customer and a vendor contract and a foreign currency, seeded with full rights
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateCustomerContract(CustomerContract, Customer."No.");
        TestLibrary.CreateVendor(Vendor);
        TestLibrary.CreateVendorContract(VendorContract, Vendor."No.");
        CurrencyCode := LibraryERM.CreateCurrencyWithRandomExchRates();

        // [WHEN] / [THEN] A caller without any role of this app is still refused on both guarded fields
        AssertCurrencyRefused(Database::"Customer Subscription Contract", CustomerContract."No.", CurrencyCode, LanguageId);
        AssertCurrencyRefused(Database::"Vendor Subscription Contract", VendorContract."No.", CurrencyCode, LanguageId);
        CustomerContract.Get(CustomerContract."No.");
        VendorContract.Get(VendorContract."No.");
        Assert.AreNotEqual(CurrencyCode, CustomerContract."Currency Code", 'The customer contract must stay unchanged.');
        Assert.AreNotEqual(CurrencyCode, VendorContract."Currency Code", 'The vendor contract must stay unchanged.');
    end;

    local procedure AssertCurrencyRefused(TableNo: Integer; ContractNo: Code[20]; CurrencyCode: Code[10]; LanguageId: Integer)
    var
        PrimaryKey: JsonObject;
        Fields: JsonObject;
        Response: JsonObject;
    begin
        PrimaryKey.Add('No_', ContractNo);
        Fields.Add('CurrencyCode', CurrencyCode);
        LowerPermissions.SetExactPermissionSet(TestRightsTok);
        LowerPermissions.AddPermissionSet(SubscriptionBillingTok);
        Response := SetRecord(TableNo, PrimaryKey, Fields, LanguageId);
        LowerPermissions.SetOutsideO365Scope();

        Assert.AreEqual('Error', TestLib.GetText(Response, 'status'), 'The write must be refused.');
        Assert.IsTrue(TestLib.GetText(Response, 'nextStep').Contains('Subscription.Contract.UpdateExchangeRates'), 'The refusal must be the currency guard: ');
    end;

    local procedure SetRecord(TableNo: Integer; PrimaryKey: JsonObject; Fields: JsonObject; LanguageId: Integer): JsonObject
    var
        Entry: JsonObject;
        Data: JsonArray;
        Request: JsonObject;
    begin
        Entry.Add('primaryKey', PrimaryKey);
        Entry.Add('fields', Fields);
        Data.Add(Entry);
        Request.Add('tableName', Format(TableNo, 0, 9));
        Request.Add('data', Data);
        exit(TestLib.Invoke(Enum::"Message Type ori"::"Data.Records.Set", '', Request, true, LanguageId));
    end;
}
