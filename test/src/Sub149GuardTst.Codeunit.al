namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Purchases.Document;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>Issue 149: every Subscription.VendorContract.CreateInvoice entry point refuses unlicensed callers before reading or writing.</summary>
codeunit 95790 "Sub 149 Guard Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PermissionsMock: Codeunit "Permissions Mock";
        NotLicensedEnTok: Label 'This operation requires a valid license.', Locked = true;
        NotLicensedIsTok: Label 'Þessi aðgerð krefst gilds leyfis.', Locked = true;

    /// <summary>AC1/AC2: valid input cannot bypass any guard in English.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    procedure Scenario_AC02_ValidInput_NoWrites_EN()
    begin
        AssertDirectCallsRefused(1033, false, false);
    end;

    /// <summary>AC1/AC2: valid input cannot bypass any guard in Icelandic.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    procedure Scenario_AC02_ValidInput_NoWrites_IS()
    begin
        AssertDirectCallsRefused(1039, false, false);
    end;

    /// <summary>AC1: the licence refusal precedes missing-parameter validation in English.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    procedure Scenario_AC01_EmptyInput_LicenseFirst_EN()
    begin
        AssertDirectCallsRefused(1033, true, false);
    end;

    /// <summary>AC1: the licence refusal precedes missing-parameter validation in Icelandic.</summary>
    [Test]
    [TestPermissions(TestPermissions::Disabled)]
    procedure Scenario_AC01_EmptyInput_LicenseFirst_IS()
    begin
        AssertDirectCallsRefused(1039, true, false);
    end;

    /// <summary>AC2: the real Bifrost role receives the licence refusal in English.</summary>
    [Test]
    procedure Scenario_AC02_RestrictedRole_NoWrites_EN()
    begin
        AssertDirectCallsRefused(1033, false, true);
    end;

    /// <summary>AC2: the real Bifrost role receives the licence refusal in Icelandic.</summary>
    [Test]
    procedure Scenario_AC02_RestrictedRole_NoWrites_IS()
    begin
        AssertDirectCallsRefused(1039, false, true);
    end;

    local procedure AssertDirectCallsRefused(LanguageId: Integer; EmptyInput: Boolean; RestrictedRole: Boolean)
    var
        TempArgument: Record "Message Argument ori" temporary;
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        TestLibrary: Codeunit "Sub Test Library ori";
        Request: JsonObject;
        BeforeState: Text;
        ExpectedError: Text;
        ActualError: Text;
        PreviousLanguage: Integer;
        EntryPoint: Integer;
    begin
        // [GIVEN] A real due vendor line that a licensed caller could bill.
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.CreateBillableVendorContract(VendorContract, SubscriptionHeader);
        if not EmptyInput then
            Request.Add('contractNo', VendorContract."No.");
        Commit();
        BeforeState := ReadState();
        if LanguageId = 1039 then
            ExpectedError := NotLicensedIsTok
        else
            ExpectedError := NotLicensedEnTok;

        for EntryPoint := 1 to 4 do begin
            Clear(TempArgument);
            TempArgument.Init();
            TempArgument.Type := Enum::"Message Type ori"::"Subscription.VendorContract.CreateInvoice";
            TempArgument.Version := Enum::"Message Version ori"::"1.0";
            TempArgument."Omit Commit" := true;
            TempArgument.SetRequestJson(Request);
            if RestrictedRole then begin
                Assert.IsTrue(PermissionsMock.IsStarted(), 'The runner must enable permission mocking.');
                LowerPermissions.SetExactPermissionSet('BIFROST Full ori');
            end;

            // [WHEN] An unlicensed caller reaches each public path.
            ActualError := RejectDirectCall(EntryPoint, TempArgument, VendorContract."No.");
            if RestrictedRole then
                LowerPermissions.SetOutsideO365Scope();

            // [THEN] The localized Foundation error occurs before any business read or write.
            Assert.AreEqual(ExpectedError, ActualError, 'Every entry point must refuse an unlicensed caller first.');
            Assert.AreEqual(BeforeState, ReadState(), 'Invoices, billing lines and subscription lines must stay unchanged.');
            Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'A refused call must not produce a business response.');
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure RejectDirectCall(EntryPoint: Integer; var TempArgument: Record "Message Argument ori" temporary; ContractNo: Code[20]): Text
    var
        CreateInvoice: Codeunit "Sub Vend CrInvoice Impl ori";
        DocumentsArray: JsonArray;
        BillingLineCount: Integer;
        Message: Text;
    begin
        case EntryPoint of
            1:
                asserterror CreateInvoice.ExecuteBifrostTask(TempArgument);
            2:
                asserterror CreateInvoice.PerformWrite(TempArgument);
            3:
                asserterror Codeunit.Run(Codeunit::"Sub Vend CrInvoice Impl ori", TempArgument);
            4:
                asserterror CreateInvoice.CreateVendorInvoice(ContractNo, WorkDate(), 0D, WorkDate(), WorkDate(), '', BillingLineCount, DocumentsArray, Message);
        end;
        exit(GetLastErrorText());
    end;

    local procedure ReadState() State: Text
    var
        PurchaseHeader: Record "Purchase Header";
        PurchaseLine: Record "Purchase Line";
        BillingLine: Record "Billing Line";
        SubscriptionLine: Record "Subscription Line";
    begin
        State := Format(PurchaseHeader.Count(), 0, 9) + '|' + Format(PurchaseLine.Count(), 0, 9) + '|' + Format(BillingLine.Count(), 0, 9);
        SubscriptionLine.SetRange(Partner, Enum::"Service Partner"::Vendor);
        if SubscriptionLine.FindSet() then
            repeat
                State += '|' + Format(SubscriptionLine."Next Billing Date", 0, 9) + ':' + Format(SubscriptionLine.SystemModifiedAt, 0, 9);
            until SubscriptionLine.Next() = 0;
    end;
}
