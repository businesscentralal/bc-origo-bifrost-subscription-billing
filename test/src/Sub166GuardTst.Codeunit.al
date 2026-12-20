namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Purchases.Document;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>Issue 166: all vendor-invoice entry points reject unlicensed callers before validation or writes.</summary>
codeunit 95766 "Sub 166 Guard Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PermissionsMock: Codeunit "Permissions Mock";
        NotLicensedEnTok: Label 'This operation requires a valid license.', Locked = true;
        NotLicensedIsTok: Label 'Þessi aðgerð krefst gilds leyfis.', Locked = true;

    /// <summary>AC1/AC2: valid invoice input cannot bypass any guard in English.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    procedure Scenario_AC02_ValidInput_NoWrites_EN()
    begin
        AssertDirectCallsRefused(1033, false, false, false);
    end;

    /// <summary>AC1/AC2: valid invoice input cannot bypass any guard in Icelandic.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    procedure Scenario_AC02_ValidInput_NoWrites_IS()
    begin
        AssertDirectCallsRefused(1039, false, false, false);
    end;

    /// <summary>AC1/AC2: the licence refusal precedes missing-parameter validation in English.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    procedure Scenario_AC01_EmptyInput_LicenseFirst_EN()
    begin
        AssertDirectCallsRefused(1033, true, false, false);
    end;

    /// <summary>AC1/AC2: the licence refusal precedes missing-parameter validation in Icelandic.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    procedure Scenario_AC01_EmptyInput_LicenseFirst_IS()
    begin
        AssertDirectCallsRefused(1039, true, false, false);
    end;

    /// <summary>AC1: unsupported versions still encounter the licence guard first in English.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    procedure Scenario_AC01_InvalidVersion_LicenseFirst_EN()
    begin
        AssertDirectCallsRefused(1033, false, true, false);
    end;

    /// <summary>AC1: unsupported versions still encounter the licence guard first in Icelandic.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    procedure Scenario_AC01_InvalidVersion_LicenseFirst_IS()
    begin
        AssertDirectCallsRefused(1039, false, true, false);
    end;

    /// <summary>AC2: the real Bifrost role receives the licence refusal, with unchanged data, in English.</summary>
    [Test]
    procedure Scenario_AC02_RestrictedRole_NoWrites_EN()
    begin
        AssertDirectCallsRefused(1033, false, false, true);
    end;

    /// <summary>AC2: the real Bifrost role receives the licence refusal, with unchanged data, in Icelandic.</summary>
    [Test]
    procedure Scenario_AC02_RestrictedRole_NoWrites_IS()
    begin
        AssertDirectCallsRefused(1039, false, false, true);
    end;

    /// <summary>AC3: the existing real-billing dispatcher regression succeeds in English.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    procedure Scenario_AC03_Dispatcher_BillsInvoice_EN()
    begin
        AssertLicensedBilling(1033);
    end;

    /// <summary>AC3: the existing real-billing dispatcher regression succeeds in Icelandic.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    procedure Scenario_AC03_Dispatcher_BillsInvoice_IS()
    begin
        AssertLicensedBilling(1039);
    end;

    local procedure AssertLicensedBilling(LanguageId: Integer)
    var
        ExistingTests: Codeunit "Sub Should Have Tst ori";
        TestLibrary: Codeunit "Sub Test Library ori";
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        TestLibrary.UseOwnDocumentNos();
        ExistingTests.AddLinesToInvoice_DueVendorLine_PersistsBilling();
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertDirectCallsRefused(LanguageId: Integer; EmptyInput: Boolean; InvalidVersion: Boolean; RestrictedRole: Boolean)
    var
        TempArgument: Record "Message Argument ori" temporary;
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        PurchaseHeader: Record "Purchase Header";
        TestLibrary: Codeunit "Sub Test Library ori";
        Request: JsonObject;
        EntryNos: JsonArray;
        BeforeState: Text;
        ExpectedError: Text;
        ActualError: Text;
        PreviousLanguage: Integer;
        EntryPoint: Integer;
    begin
        // [GIVEN] A real due vendor line and an invoice that a licensed caller can bill.
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.CreateBillableVendorContract(VendorContract, SubscriptionHeader);
        PurchaseHeader.Init();
        PurchaseHeader."Document Type" := PurchaseHeader."Document Type"::Invoice;
        PurchaseHeader.Insert(true);
        PurchaseHeader.Validate("Buy-from Vendor No.", VendorContract."Buy-from Vendor No.");
        PurchaseHeader.Modify(true);
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        SubscriptionLine.SetRange(Partner, Enum::"Service Partner"::Vendor);
        SubscriptionLine.FindFirst();
        if not EmptyInput then begin
            Request.Add('purchaseInvoiceNo', PurchaseHeader."No.");
            Request.Add('contractNo', VendorContract."No.");
            EntryNos.Add(SubscriptionLine."Entry No.");
            Request.Add('subscriptionLineEntryNos', EntryNos);
        end;
        // Keep the fixture across expected-error rollback; the test runner rolls the entire test back.
        Commit();
        BeforeState := ReadState(PurchaseHeader, SubscriptionLine);
        if LanguageId = 1039 then
            ExpectedError := NotLicensedIsTok
        else
            ExpectedError := NotLicensedEnTok;

        for EntryPoint := 1 to 3 do begin
            Clear(TempArgument);
            TempArgument.Init();
            TempArgument.Type := Enum::"Message Type ori"::"Subscription.VendorContract.AddLinesToInvoice";
            TempArgument.Version := Enum::"Message Version ori"::"1.0";
            TempArgument."Omit Commit" := true;
            if InvalidVersion then
                TempArgument.Version := Enum::"Message Version ori".FromInteger(2147483000);
            TempArgument.SetRequestJson(Request);
            if RestrictedRole then begin
                Assert.IsTrue(PermissionsMock.IsStarted(), 'The runner must enable permission mocking.');
                LowerPermissions.SetExactPermissionSet('BIFROST Full ori');
            end;

            // [WHEN] A temporary argument without the dispatcher licence flag reaches each public path.
            ActualError := RejectDirectCall(EntryPoint, TempArgument);
            if RestrictedRole then
                LowerPermissions.SetOutsideO365Scope();

            // [THEN] The localized Foundation error occurs before any business write.
            Assert.AreEqual(ExpectedError, ActualError, 'Every entry point must refuse an unlicensed caller first.');
            Assert.AreEqual(BeforeState, ReadState(PurchaseHeader, SubscriptionLine), 'Invoice, billing and subscription state must stay unchanged.');
            Assert.IsTrue(TempArgument.GetResponseJson().Keys().Count() = 0, 'A refused call must not produce a business response.');
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure RejectDirectCall(EntryPoint: Integer; var TempArgument: Record "Message Argument ori" temporary): Text
    var
        AddLines: Codeunit "Sub Vend AddToInv Impl ori";
    begin
        case EntryPoint of
            1:
                asserterror AddLines.ExecuteBifrostTask(TempArgument);
            2:
                asserterror AddLines.PerformWrite(TempArgument);
            3:
                asserterror Codeunit.Run(Codeunit::"Sub Vend AddToInv Impl ori", TempArgument);
        end;
        exit(GetLastErrorText());
    end;

    local procedure ReadState(var PurchaseHeader: Record "Purchase Header"; var SubscriptionLine: Record "Subscription Line") State: Text
    var
        AllPurchaseHeaders: Record "Purchase Header";
        PurchaseLine: Record "Purchase Line";
        BillingLine: Record "Billing Line";
    begin
        PurchaseHeader.Get(PurchaseHeader."Document Type", PurchaseHeader."No.");
        SubscriptionLine.Get(SubscriptionLine."Entry No.");
        State := Format(AllPurchaseHeaders.Count(), 0, 9) + '|' + Format(PurchaseLine.Count(), 0, 9) + '|' +
            Format(BillingLine.Count(), 0, 9) + '|' +
            Format(PurchaseHeader.SystemModifiedAt, 0, 9) + '|' + Format(SubscriptionLine.SystemModifiedAt, 0, 9) + '|' +
            Format(SubscriptionLine."Next Billing Date", 0, 9) + '|' + Format(SubscriptionLine.Amount, 0, 9);
    end;
}
