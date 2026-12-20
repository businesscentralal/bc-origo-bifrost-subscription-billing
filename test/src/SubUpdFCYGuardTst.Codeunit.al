namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Finance.Currency;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>Issue #147: every public UpdateExchangeRates execution path requires a licensed caller.</summary>
codeunit 95795 "Sub UpdFCY Guard Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        TestLib: Codeunit "Sub Test Lib ori";
        Impl: Codeunit "Sub Con UpdFCY Impl ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PermissionsMock: Codeunit "Permissions Mock";
        PrefixTok: Label 'XS147', Locked = true;
        HeaderNoTok: Label 'XS147SUB', Locked = true;
        ContractNoTok: Label 'XS147CC', Locked = true;
        CurrencyTok: Label 'XS147', Locked = true;

    /// <summary>AC1/AC2: direct interface execution refuses before recalculating or responding.</summary>
    [Test]
    procedure UnlicensedExecute_RefusedAndLinesKept_EN()
    begin
        Run(1033, 0);
    end;

    /// <summary>Repeats the caller-guard scenario in Icelandic (1039).</summary>
    [Test]
    procedure UnlicensedExecute_RefusedAndLinesKept_IS()
    begin
        Run(1039, 0);
    end;

    /// <summary>AC1/AC2: the released public write API refuses an unlicensed argument.</summary>
    [Test]
    procedure UnlicensedPerformWrite_RefusedAndLinesKept_EN()
    begin
        Run(1033, 1);
    end;

    /// <summary>Repeats the caller-guard scenario in Icelandic (1039).</summary>
    [Test]
    procedure UnlicensedPerformWrite_RefusedAndLinesKept_IS()
    begin
        Run(1039, 1);
    end;

    /// <summary>AC1/AC2: OnRun (Codeunit.Run) refuses too.</summary>
    [Test]
    procedure UnlicensedOnRun_RefusedAndLinesKept_EN()
    begin
        Run(1033, 2);
    end;

    /// <summary>Repeats the caller-guard scenario in Icelandic (1039).</summary>
    [Test]
    procedure UnlicensedOnRun_RefusedAndLinesKept_IS()
    begin
        Run(1039, 2);
    end;

    /// <summary>AC2: a caller with only the Bifrost full role receives the licence refusal.</summary>
    [Test]
    procedure UnlicensedRestrictedCaller_RefusedAndLinesKept_EN()
    begin
        Run(1033, 3);
    end;

    /// <summary>Repeats the caller-guard scenario in Icelandic (1039).</summary>
    [Test]
    procedure UnlicensedRestrictedCaller_RefusedAndLinesKept_IS()
    begin
        Run(1039, 3);
    end;

    /// <summary>AC3: licensed dispatcher execution still recalculates (also covered by Sub Con UpdFCY Tst ori).</summary>
    [Test]
    procedure LicensedDispatcher_RecalculatesLines_EN()
    begin
        Run(1033, 4);
    end;

    /// <summary>Repeats the licensed dispatcher scenario in Icelandic (1039).</summary>
    [Test]
    procedure LicensedDispatcher_RecalculatesLines_IS()
    begin
        Run(1039, 4);
    end;

    /// <summary>Path 0 = ExecuteBifrostTask, 1 = PerformWrite, 2 = OnRun, 3 = restricted caller via PerformWrite, 4 = licensed dispatcher.</summary>
    local procedure Run(LanguageId: Integer; Path: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Request: JsonObject;
        Response: JsonObject;
        EntryNo: Integer;
        ErrorText: Text;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        // [GIVEN] A foreign-currency contract line of 100 at factor 1 and an unflagged request for factor 0.5.
        EntryNo := Prepare(TempArgument);
        case Path of
            0:
                asserterror Impl.ExecuteBifrostTask(TempArgument);
            1:
                asserterror Impl.PerformWrite(TempArgument);
            2:
                asserterror Codeunit.Run(Codeunit::"Sub Con UpdFCY Impl ori", TempArgument);
            3:
                begin
                    Assert.IsTrue(PermissionsMock.IsStarted(), 'Permission mocking must be enabled.');
                    LowerPermissions.SetExactPermissionSet('BIFROST Full ori');
                    asserterror Impl.PerformWrite(TempArgument);
                end;
            4:
                begin
                    Request := TempArgument.GetRequestJson();
                    Response := TestLib.Invoke("Message Type ori"::"Subscription.Contract.UpdateExchangeRates", ContractNoTok, Request, true);
                    TestLib.AssertSuccess(Response);
                    Assert.AreEqual(1, TestLib.GetInteger(Response, 'linesRecalculated'), 'The licensed dispatcher must recalculate the line.');
                    AssertLine(EntryNo, 0.5);
                end;
        end;
        if Path < 4 then begin
            ErrorText := GetLastErrorText();
            LowerPermissions.SetOutsideO365Scope();
            AssertLicenseError(ErrorText, LanguageId);
            AssertLine(EntryNo, 1);
            Assert.IsFalse(TempArgument."Response Content".HasValue(), 'An unlicensed call must produce no response content.');
        end;
        Cleanup();
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure Prepare(var TempArgument: Record "Message Argument ori" temporary) EntryNo: Integer
    var
        Currency: Record Currency;
        CurrencyExchangeRate: Record "Currency Exchange Rate";
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionLine: Record "Subscription Line";
        Request: JsonObject;
    begin
        LowerPermissions.SetOutsideO365Scope();
        Cleanup();
        Currency.Init();
        Currency.Code := CurrencyTok;
        Currency."Unit-Amount Rounding Precision" := 0.00001;
        Currency."Amount Rounding Precision" := 0.01;
        Currency.Insert(false);
        CurrencyExchangeRate.Init();
        CurrencyExchangeRate."Currency Code" := CurrencyTok;
        CurrencyExchangeRate."Starting Date" := CalcDate('<-1Y>', WorkDate());
        CurrencyExchangeRate."Exchange Rate Amount" := 1;
        CurrencyExchangeRate."Adjustment Exch. Rate Amount" := 1;
        CurrencyExchangeRate."Relational Exch. Rate Amount" := 2;
        CurrencyExchangeRate."Relational Adjmt Exch Rate Amt" := 2;
        CurrencyExchangeRate.Insert(false);
        TestLib.CreateSubscriptionHeader(HeaderNoTok);
        EntryNo := TestLib.CreateSubscriptionLine(HeaderNoTok, "Service Partner"::Customer, ContractNoTok, CalcDate('<-1M>', WorkDate()), 0D, WorkDate());
        TestLib.CreateCustomerContract(ContractNoTok, '');
        CustomerContract.Get(ContractNoTok);
        CustomerContract."Currency Code" := CurrencyTok;
        CustomerContract.Modify(false);
        TestLib.CreateCustomerContractLine(ContractNoTok, HeaderNoTok, EntryNo);
        SubscriptionLine.Get(EntryNo);
        SubscriptionLine."Currency Code" := CurrencyTok;
        SubscriptionLine."Currency Factor" := 1;
        SubscriptionLine."Currency Factor Date" := CalcDate('<-1M>', WorkDate());
        SubscriptionLine."Calculation Base %" := 100;
        SubscriptionLine."Calculation Base Amount (LCY)" := 100;
        SubscriptionLine."Calculation Base Amount" := 100;
        SubscriptionLine.Modify(false);
        TempArgument.Init();
        TempArgument.Type := "Message Type ori"::"Subscription.Contract.UpdateExchangeRates";
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Subject := ContractNoTok;
        TempArgument.Insert(false);
        Request.Add('currencyFactor', 0.5);
        TempArgument.SetRequestJson(Request);
        Commit();
    end;

    local procedure AssertLine(EntryNo: Integer; ExpectedFactor: Decimal)
    var
        SubscriptionLine: Record "Subscription Line";
    begin
        SubscriptionLine.Get(EntryNo);
        Assert.AreEqual(ExpectedFactor, SubscriptionLine."Currency Factor", 'The line currency factor is unexpected.');
        Assert.AreEqual(100 * ExpectedFactor, SubscriptionLine."Calculation Base Amount", 'The line amount is unexpected.');
    end;

    local procedure AssertLicenseError(ErrorText: Text; LanguageId: Integer)
    begin
        Assert.AreNotEqual('', ErrorText, 'The direct caller must receive an error.');
        if LanguageId = 1033 then
            Assert.IsTrue(ErrorText.Contains('This operation requires a valid license.'), 'The direct caller must receive the Foundation licence error: ' + ErrorText);
    end;

    local procedure Cleanup()
    var
        Currency: Record Currency;
        CurrencyExchangeRate: Record "Currency Exchange Rate";
    begin
        TestLib.DeleteFixture(PrefixTok);
        CurrencyExchangeRate.SetRange("Currency Code", CurrencyTok);
        CurrencyExchangeRate.DeleteAll(false);
        if Currency.Get(CurrencyTok) then
            Currency.Delete(false);
        Commit();
    end;
}
