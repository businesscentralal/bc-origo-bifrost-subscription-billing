namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Inventory.Item;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// #170 (audit bifrost-support#86): Subscription.Package.RemoveItemAssignment refuses a caller that did not come
/// through Message Task ori. Codeunit.Run on the Impl, ExecuteBifrostTask and the internal PerformWrite each raise
/// Foundation's licence error on an unlicensed temporary Message Argument ori, and the assignment row stays.
/// The licensed path through Dispatcher ori is covered by "Sub Should Have Tst ori".RemoveItemAssignment_RemovesAndRefusesUnknown.
/// </summary>
codeunit 95769 "Sub RemoveItem Guard Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        NotLicensedEnTok: Label 'This operation requires a valid license.', Locked = true;
        NotLicensedIsTok: Label 'Þessi aðgerð krefst gilds leyfis.', Locked = true;

    /// <summary>AC1, AC2: in 1033 all three direct paths raise the English licence error and delete nothing.</summary>
    [Test]
    procedure UnlicensedDirectCalls_English_RefusedAndRowKept()
    begin
        AssertDirectCallsRefused(1033, NotLicensedEnTok);
    end;

    /// <summary>AC1, AC2: in 1039 all three direct paths raise Foundation's is-IS licence error and delete nothing.</summary>
    [Test]
    procedure UnlicensedDirectCalls_Icelandic_RefusedAndRowKept()
    begin
        AssertDirectCallsRefused(1039, NotLicensedIsTok);
    end;

    /// <summary>AC1, AC2: a user with only O365 Basic and BIFROST Full ori is refused the same way through Codeunit.Run.</summary>
    [Test]
    procedure UnlicensedCodeunitRun_RestrictedUser_RefusedAndRowKept()
    var
        Assignment: Record "Item Subscription Package";
        TempArgument: Record "Message Argument ori" temporary;
        LowerPermissions: Codeunit "Library - Lower Permissions";
    begin
        // [GIVEN] An own item with an own package assignment and an unlicensed argument naming it
        SeedAssignment(Assignment);
        NewUnlicensedArgument(TempArgument, Assignment);

        // [WHEN] A restricted user runs the Impl directly
        LowerPermissions.SetO365Basic();
        LowerPermissions.AddPermissionSet('BIFROST Full ori');
        asserterror Codeunit.Run(Codeunit::"Sub Pkg RemoveItem Impl ori", TempArgument);
        LowerPermissions.SetOutsideO365Scope();

        // [THEN] The licence error is raised and the assignment still exists
        Assert.ExpectedError(ExpectedText());
        AssertRowKept(Assignment, 'Codeunit.Run as restricted user');
        Cleanup(Assignment);
    end;

    local procedure AssertDirectCallsRefused(LanguageId: Integer; Expected: Text)
    var
        Assignment: Record "Item Subscription Package";
        TempArgument: Record "Message Argument ori" temporary;
        RemoveItemImpl: Codeunit "Sub Pkg RemoveItem Impl ori";
        SavedLanguage: Integer;
    begin
        // [GIVEN] An own item with an own package assignment and an unlicensed argument naming it
        SeedAssignment(Assignment);
        NewUnlicensedArgument(TempArgument, Assignment);
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);

        // [WHEN] The Impl is run directly / [THEN] licence error, row kept
        asserterror Codeunit.Run(Codeunit::"Sub Pkg RemoveItem Impl ori", TempArgument);
        Assert.ExpectedError(Expected);
        AssertRowKept(Assignment, 'Codeunit.Run');

        // [WHEN] ExecuteBifrostTask is called directly / [THEN] licence error, row kept
        asserterror RemoveItemImpl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(Expected);
        AssertRowKept(Assignment, 'ExecuteBifrostTask');

        // [WHEN] The internal PerformWrite is called directly / [THEN] licence error, row kept
        asserterror RemoveItemImpl.PerformWrite(TempArgument);
        Assert.ExpectedError(Expected);
        AssertRowKept(Assignment, 'PerformWrite');

        GlobalLanguage(SavedLanguage);
        Cleanup(Assignment);
    end;

    local procedure SeedAssignment(var Assignment: Record "Item Subscription Package")
    var
        Item: Record Item;
    begin
        Item.Init();
        Item."No." := NewCode();
        Item.Insert(false);
        Assignment.Init();
        Assignment."Item No." := Item."No.";
        Assignment.Code := NewCode();
        Assignment.Insert(false);
        Commit();
    end;

    local procedure NewUnlicensedArgument(var TempArgument: Record "Message Argument ori" temporary; Assignment: Record "Item Subscription Package")
    var
        RequestJson: JsonObject;
    begin
        TempArgument.Init();
        TempArgument.Type := Enum::"Message Type ori"::"Subscription.Package.RemoveItemAssignment";
        TempArgument.Subject := Assignment."Item No.";
        TempArgument.Insert(true);
        RequestJson.Add('itemNo', Assignment."Item No.");
        RequestJson.Add('subscriptionPackageCode', Assignment.Code);
        TempArgument.SetRequestJson(RequestJson);
    end;

    local procedure AssertRowKept(Assignment: Record "Item Subscription Package"; PathName: Text)
    var
        Check: Record "Item Subscription Package";
    begin
        Assert.IsTrue(Check.Get(Assignment."Item No.", Assignment.Code), 'The assignment must still exist after the unlicensed call: ' + PathName);
    end;

    local procedure Cleanup(Assignment: Record "Item Subscription Package")
    var
        Item: Record Item;
    begin
        if Assignment.Get(Assignment."Item No.", Assignment.Code) then
            Assignment.Delete(false);
        if Item.Get(Assignment."Item No.") then
            Item.Delete(false);
        Commit();
    end;

    local procedure ExpectedText(): Text
    begin
        if GlobalLanguage() = 1039 then
            exit(NotLicensedIsTok);
        exit(NotLicensedEnTok);
    end;

    local procedure NewCode(): Code[20]
    begin
        exit(CopyStr('X170' + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 20));
    end;
}
