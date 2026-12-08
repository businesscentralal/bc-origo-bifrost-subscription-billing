namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using System.TestLibraries.Utilities;
using System.Threading;

/// <summary>
/// #118 (core#1764): Bifröst may describe Force Field Access, but never suggests force or obtaining it.
/// The refusal of Subscription.Contract.UpdateLineDates points to an administrator action in Business Central,
/// keeps its behaviour, and no message type of this app carries force advice in its contract.
/// </summary>
codeunit 95734 "Sub Never Force Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TestLib: Codeunit "Sub Test Lib ori";
        ForceFieldAccessTok: Label 'Force Field Access', Locked = true;
        IcelandicForceTok: Label 'Þvinga reitaaðgang', Locked = true;
        AdminNextStepTok: Label 'Ask a Business Central administrator to run or schedule the Subscription Line term-date update from the Job Queue Entries page in Business Central.', Locked = true;
        AdminNextStepIsTok: Label 'Biddu kerfisstjóra Business Central að keyra eða tímasetja uppfærslu tímadagsetninga áskriftarlína á síðunni Verkraðarfærslur í Business Central.', Locked = true;

    /// <summary>AC01: the 1033 refusal names an administrator action and not the permission set.</summary>
    [Test]
    procedure Scenario_AC01_UpdateLineDates_NoForce_NextStepAdmin1033()
    var
        NextStep: Text;
    begin
        // [GIVEN] A caller without Force Field Access, language 1033
        // [WHEN] Subscription.Contract.UpdateLineDates is called
        NextStep := RefusedNextStep(1033);

        // [THEN] The nextStep is the administrator action and does not name Force Field Access
        Assert.AreEqual(AdminNextStepTok, NextStep, 'The 1033 nextStep must point to the administrator action.');
        Assert.IsFalse(NextStep.Contains(ForceFieldAccessTok), 'The nextStep must not name Force Field Access: ' + NextStep);
    end;

    /// <summary>AC02: the 1039 refusal returns the is-IS nextStep without the Icelandic permission set name.</summary>
    [Test]
    procedure Scenario_AC02_UpdateLineDates_NoForce_NextStepAdmin1039()
    var
        NextStep: Text;
    begin
        // [GIVEN] A caller without Force Field Access, language 1039
        // [WHEN] Subscription.Contract.UpdateLineDates is called
        NextStep := RefusedNextStep(1039);

        // [THEN] The nextStep is the Icelandic administrator action and does not name the permission set
        Assert.AreEqual(AdminNextStepIsTok, NextStep, 'The 1039 nextStep must be the is-IS administrator action.');
        Assert.IsFalse(NextStep.Contains(IcelandicForceTok), 'The is-IS nextStep must not name the permission set: ' + NextStep);
    end;

    /// <summary>AC03: the refused call creates no Job Queue Entry for codeunit 8058.</summary>
    [Test]
    procedure Scenario_AC03_UpdateLineDates_NoForce_CreatesNothing()
    var
        JobQueueEntry: Record "Job Queue Entry";
        EntriesBefore: Integer;
    begin
        // [GIVEN] No pending entry and a caller without Force Field Access
        ClearEntries();
        JobQueueEntry.SetRange("Object ID to Run", 8058);
        EntriesBefore := JobQueueEntry.Count();

        // [WHEN] The type is called
        RefusedNextStep(1033);

        // [THEN] Nothing was queued
        Assert.AreEqual(EntriesBefore, JobQueueEntry.Count(), 'A refused call must not create a Job Queue Entry.');
    end;

    /// <summary>AC04: the contract errors entry has no force advice, assign or call again wording.</summary>
    [Test]
    procedure Scenario_AC04_ContractErrors_UpdateLineDates_NoForceAdvice()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        Token: JsonToken;
        EntryToken: JsonToken;
        Entry: JsonObject;
        FixToken: JsonToken;
        Fix: Text;
        Found: Boolean;
    begin
        // [GIVEN] The contract of Subscription.Contract.UpdateLineDates
        Assert.IsTrue(ContractMgt.GetContract(Enum::"Message Type ori"::"Subscription.Contract.UpdateLineDates", Contract), 'The type must declare a contract.');
        Contract.Get('errors', Token);

        // [WHEN] The PermissionDenied entry is read
        foreach EntryToken in Token.AsArray() do begin
            Entry := EntryToken.AsObject();
            if Entry.Get('code', FixToken) then
                if FixToken.AsValue().AsText() = 'PermissionDenied' then begin
                    Found := true;
                    Entry.Get('fix', FixToken);
                    Fix := FixToken.AsValue().AsText();
                end;
        end;

        // [THEN] Its next step is the administrator action
        Assert.IsTrue(Found, 'The contract must list the PermissionDenied refusal.');
        Assert.AreEqual(AdminNextStepTok, Fix, 'The contract next step must be the administrator action.');
        Assert.IsFalse(Fix.Contains(ForceFieldAccessTok), 'No Force Field Access in the next step.');
        Assert.IsFalse(Fix.ToLower().Contains('assign'), 'No assign wording in the next step.');
        Assert.IsFalse(Fix.ToLower().Contains('call again'), 'No call again wording in the next step.');
    end;

    /// <summary>AC05: no contract text, in 1033 or 1039, suggests force or obtaining Force Field Access.</summary>
    [Test]
    procedure Scenario_AC05_AllTypes_NeverSuggestForce()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        Problems: TextBuilder;
        ContractText: Text;
        Ordinal: Integer;
        Index: Integer;
        LanguageId: Integer;
        PreviousLanguage: Integer;
    begin
        // [GIVEN] Every message type of this app, read in both languages
        PreviousLanguage := GlobalLanguage();
        foreach LanguageId in LanguageIds() do begin
            GlobalLanguage(LanguageId);
            for Index := 1 to Enum::"Message Type ori".Ordinals().Count() do begin
                Ordinal := Enum::"Message Type ori".Ordinals().Get(Index);
                if (Ordinal > 10035036) and (Ordinal <= 10035090) then begin
                    MessageType := Enum::"Message Type ori".FromInteger(Ordinal);
                    Clear(Contract);
                    // [WHEN] The whole contract (errors, warnings, examples, workflow, notes) is read
                    if ContractMgt.GetContract(MessageType, Contract) then begin
                        Contract.WriteTo(ContractText);
                        // [THEN] It contains no force suggestion
                        AppendAdvice(Problems, Enum::"Message Type ori".Names().Get(Index) + ' (' + Format(LanguageId) + ')', ContractText);
                    end;
                end;
            end;
        end;
        GlobalLanguage(PreviousLanguage);
        Assert.AreEqual('', Problems.ToText(), Problems.ToText());
    end;

    /// <summary>AC06: the precondition still states the Force Field Access requirement as a fact.</summary>
    [Test]
    procedure Scenario_AC06_UpdateLineDates_PreconditionKeepsFact()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        Effect: JsonObject;
        Token: JsonToken;
        Precondition: JsonToken;
        Found: Boolean;
    begin
        // [GIVEN] The contract
        Assert.IsTrue(ContractMgt.GetContract(Enum::"Message Type ori"::"Subscription.Contract.UpdateLineDates", Contract), 'The type must declare a contract.');
        Contract.Get('effect', Token);
        Effect := Token.AsObject();
        Effect.Get('preconditions', Token);

        // [THEN] A precondition still names the requirement
        foreach Precondition in Token.AsArray() do
            if Precondition.AsValue().AsText().Contains(ForceFieldAccessTok) then
                Found := true;
        Assert.IsTrue(Found, 'A precondition must still state the Force Field Access requirement as a fact.');
    end;

    local procedure RefusedNextStep(LanguageId: Integer) NextStep: Text
    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        ResponseContentType: Text[100];
        MessageId: Guid;
        EmptyTaskId: Guid;
        ResponseTime: Duration;
        ResponseJson: JsonObject;
        ResponseText: Text;
    begin
        ClearEntries();
        RequestContent.AddText('{}');
        LowerPermissions.StartLoggingNAVPermissions();
        LowerPermissions.SetO365Basic();
        LowerPermissions.AddPermissionSet('BIFROST Full ori');
        Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Subscription.Contract.UpdateLineDates", Enum::"Message Version ori"::"1.0", '', 'XSBA', 'application/json',
            RequestContent, EmptyTaskId, LanguageId, MessageId, ResponseContent, ResponseContentType, ResponseTime);
        LowerPermissions.StopLoggingNAVPermissions();
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(ResponseJson.ReadFrom(ResponseText), 'The dispatcher must return structured JSON: ' + ResponseText);
        Assert.AreEqual('PermissionDenied', TestLib.GetText(ResponseJson, 'code'), 'The refusal must carry the PermissionDenied code: ' + ResponseText);
        NextStep := TestLib.GetText(ResponseJson, 'nextStep');
    end;

    local procedure ClearEntries()
    var
        JobQueueEntry: Record "Job Queue Entry";
    begin
        JobQueueEntry.SetRange("Object Type to Run", JobQueueEntry."Object Type to Run"::Codeunit);
        JobQueueEntry.SetRange("Object ID to Run", 8058);
        JobQueueEntry.DeleteAll(false);
        Commit();
    end;

    local procedure LanguageIds() Ids: List of [Integer]
    begin
        Ids.Add(1033);
        Ids.Add(1039);
    end;

    /// <summary>Reports force parameter suggestions and advice to obtain Force Field Access, ignoring plain facts.</summary>
    local procedure AppendAdvice(var Problems: TextBuilder; Context: Text; ContractText: Text)
    var
        Flat: Text;
        Pattern: Text;
        Window: Text;
        Advice: Text;
        Position: Integer;
        Offset: Integer;
    begin
        Flat := ContractText.Replace('\', '').Replace(' ', '').ToLower();
        foreach Pattern in 'forcetrue,force:true,"force":true,force=true,resendwithforce,sendforce,withforce=true,usingforce'.Split(',') do
            if Flat.Contains(Pattern) then
                Problems.AppendLine(Context + ': contains ''' + Pattern + '''.');

        Offset := 0;
        Position := Flat.IndexOf('forcefieldaccess');
        while Position > 0 do begin
            Window := CopyStr(Flat, MaxValue(1, Offset + Position - 60), 120);
            foreach Advice in 'assign,obtain,grant,callagain,resend,getforce,haveforce,askforforce,addforce'.Split(',') do
                if Window.Contains(Advice) then
                    Problems.AppendLine(Context + ': advice ''' + Advice + ''' near Force Field Access.');
            Offset += Position + 15;
            Position := CopyStr(Flat, Offset + 1).IndexOf('forcefieldaccess');
        end;
    end;

    local procedure MaxValue(A: Integer; B: Integer): Integer
    begin
        if A > B then
            exit(A);
        exit(B);
    end;
}
