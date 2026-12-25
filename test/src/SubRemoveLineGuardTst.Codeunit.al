namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>Issue #169: every public RemoveLine execution path requires a licensed caller.</summary>
codeunit 95768 "Sub RemoveLine Guard Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        TestLib: Codeunit "Sub Test Lib ori";
        Impl: Codeunit "Sub Con RemoveLine Impl ori";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PermissionsMock: Codeunit "Permissions Mock";
        PrefixTok: Label 'XS169', Locked = true;
        HeaderNoTok: Label 'XS169SUB', Locked = true;
        ContractNoTok: Label 'XS169CC', Locked = true;

    /// <summary>AC1/AC2: direct interface execution refuses before deleting or responding.</summary>
    [Test]
    procedure UnlicensedExecute_RefusedAndLineKept_EN()
    begin
        UnlicensedExecute_RefusedAndLineKept(1033);
    end;

    /// <summary>Repeats the caller-guard scenario in Icelandic (1039).</summary>
    [Test]
    procedure UnlicensedExecute_RefusedAndLineKept_IS()
    begin
        UnlicensedExecute_RefusedAndLineKept(1039);
    end;

    local procedure UnlicensedExecute_RefusedAndLineKept(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        LineNo: Integer;
        EntryNo: Integer;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        // [GIVEN] A real unbilled line and an unflagged request.
        Prepare(TempArgument, LineNo, EntryNo);
        // [WHEN] The public interface is called directly.
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        // [THEN] The licence error precedes any work.
        AssertRefusedAndUnchanged(TempArgument, LineNo, EntryNo);
        Cleanup();
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>AC1/AC2: the released public write API refuses an unlicensed argument.</summary>
    [Test]
    procedure UnlicensedPerformWrite_RefusedAndLineKept_EN()
    begin
        UnlicensedPerformWrite_RefusedAndLineKept(1033);
    end;

    /// <summary>Repeats the caller-guard scenario in Icelandic (1039).</summary>
    [Test]
    procedure UnlicensedPerformWrite_RefusedAndLineKept_IS()
    begin
        UnlicensedPerformWrite_RefusedAndLineKept(1039);
    end;

    local procedure UnlicensedPerformWrite_RefusedAndLineKept(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        LineNo: Integer;
        EntryNo: Integer;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Prepare(TempArgument, LineNo, EntryNo);
        asserterror Impl.PerformWrite(TempArgument);
        AssertRefusedAndUnchanged(TempArgument, LineNo, EntryNo);
        Cleanup();
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>AC1/AC2: OnRun also refuses, preserving the line and its subscription link.</summary>
    [Test]
    procedure UnlicensedOnRun_RefusedAndLineKept_EN()
    begin
        UnlicensedOnRun_RefusedAndLineKept(1033);
    end;

    /// <summary>Repeats the caller-guard scenario in Icelandic (1039).</summary>
    [Test]
    procedure UnlicensedOnRun_RefusedAndLineKept_IS()
    begin
        UnlicensedOnRun_RefusedAndLineKept(1039);
    end;

    local procedure UnlicensedOnRun_RefusedAndLineKept(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        LineNo: Integer;
        EntryNo: Integer;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Prepare(TempArgument, LineNo, EntryNo);
        asserterror Codeunit.Run(Codeunit::"Sub Con RemoveLine Impl ori", TempArgument);
        AssertRefusedAndUnchanged(TempArgument, LineNo, EntryNo);
        Cleanup();
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>AC2: a caller with only the Bifrost full role receives the licence refusal.</summary>
    [Test]
    procedure UnlicensedRestrictedCaller_RefusedAndLineKept_EN()
    begin
        UnlicensedRestrictedCaller_RefusedAndLineKept(1033);
    end;

    /// <summary>Repeats the caller-guard scenario in Icelandic (1039).</summary>
    [Test]
    procedure UnlicensedRestrictedCaller_RefusedAndLineKept_IS()
    begin
        UnlicensedRestrictedCaller_RefusedAndLineKept(1039);
    end;

    local procedure UnlicensedRestrictedCaller_RefusedAndLineKept(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        LineNo: Integer;
        EntryNo: Integer;
        ErrorText: Text;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Prepare(TempArgument, LineNo, EntryNo);
        Assert.IsTrue(PermissionsMock.IsStarted(), 'Permission mocking must be enabled.');
        LowerPermissions.SetExactPermissionSet('BIFROST Full ori');
        asserterror Impl.PerformWrite(TempArgument);
        ErrorText := GetLastErrorText();
        LowerPermissions.SetOutsideO365Scope();
        AssertLicenseError(ErrorText);
        AssertUnchanged(TempArgument, LineNo, EntryNo);
        Cleanup();
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>AC3: licensed in-transaction dispatch removes and detaches the requested line.</summary>
    [Test]
    procedure LicensedDispatcher_OmitCommit_RemovesLine_EN()
    begin
        LicensedDispatcher_OmitCommit_RemovesLine(1033);
    end;

    /// <summary>Repeats the caller-guard scenario in Icelandic (1039).</summary>
    [Test]
    procedure LicensedDispatcher_OmitCommit_RemovesLine_IS()
    begin
        LicensedDispatcher_OmitCommit_RemovesLine(1039);
    end;

    local procedure LicensedDispatcher_OmitCommit_RemovesLine(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        ContractLine: Record "Cust. Sub. Contract Line";
        SubscriptionLine: Record "Subscription Line";
        Request: JsonObject;
        Response: JsonObject;
        LineNo: Integer;
        EntryNo: Integer;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Prepare(TempArgument, LineNo, EntryNo);
        Request := TempArgument.GetRequestJson();
        Response := TestLib.Invoke("Message Type ori"::"Subscription.Contract.RemoveLine", ContractNoTok, Request, true);
        TestLib.AssertSuccess(Response);
        Assert.AreEqual(EntryNo, TestLib.GetInteger(Response, 'subscriptionLineEntryNo'), 'The detached line must be reported.');
        Assert.IsFalse(ContractLine.Get(ContractNoTok, LineNo), 'The contract line must be deleted.');
        SubscriptionLine.Get(EntryNo);
        Assert.AreEqual('', SubscriptionLine."Subscription Contract No.", 'The subscription must be detached.');
        Cleanup();
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure Prepare(var TempArgument: Record "Message Argument ori" temporary; var LineNo: Integer; var EntryNo: Integer)
    var
        Request: JsonObject;
    begin
        LowerPermissions.SetOutsideO365Scope();
        TestLib.DeleteFixture(PrefixTok);
        TestLib.CreateSubscriptionHeader(HeaderNoTok);
        TestLib.CreateCustomerContract(ContractNoTok, '');
        EntryNo := TestLib.CreateSubscriptionLine(HeaderNoTok, "Service Partner"::Customer, ContractNoTok, WorkDate(), 0D, WorkDate());
        LineNo := TestLib.CreateCustomerContractLine(ContractNoTok, HeaderNoTok, EntryNo);
        TempArgument.Init();
        TempArgument.Type := "Message Type ori"::"Subscription.Contract.RemoveLine";
        TempArgument.Version := "Message Version ori"::"1.0";
        TempArgument.Subject := ContractNoTok;
        TempArgument.Insert(false);
        Request.Add('lineNo', LineNo);
        TempArgument.SetRequestJson(Request);
        Commit();
    end;

    local procedure AssertRefusedAndUnchanged(var TempArgument: Record "Message Argument ori" temporary; LineNo: Integer; EntryNo: Integer)
    begin
        AssertLicenseError(GetLastErrorText());
        AssertUnchanged(TempArgument, LineNo, EntryNo);
    end;

    local procedure AssertLicenseError(ErrorText: Text)
    begin
        Assert.IsTrue(
            ErrorText.Contains('This operation requires a valid license.') or
            ErrorText.Contains('Þessi aðgerð krefst gilds leyfis.'),
            'The direct caller must receive the Foundation licence error: ' + ErrorText);
    end;

    local procedure AssertUnchanged(var TempArgument: Record "Message Argument ori" temporary; LineNo: Integer; EntryNo: Integer)
    var
        ContractLine: Record "Cust. Sub. Contract Line";
        SubscriptionLine: Record "Subscription Line";
    begin
        Assert.IsTrue(ContractLine.Get(ContractNoTok, LineNo), 'A refused call must keep the contract line.');
        SubscriptionLine.Get(EntryNo);
        Assert.AreEqual(ContractNoTok, SubscriptionLine."Subscription Contract No.", 'The subscription must stay attached.');
        Assert.IsFalse(TempArgument."Response Content".HasValue(), 'An unlicensed call must produce no response content.');
    end;

    local procedure Cleanup()
    begin
        TestLib.DeleteFixture(PrefixTok);
        Commit();
    end;
}
