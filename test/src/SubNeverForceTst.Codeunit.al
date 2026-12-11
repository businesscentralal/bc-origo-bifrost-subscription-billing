namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;
using System.Threading;

/// <summary>
/// #118 and #124: the refusal of Subscription.Contract.UpdateLineDates points to an administrator
/// action on the Job Queue Entries page. Help for that operation names the same human route and
/// does not name the permission set, in 1033 and 1039.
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
        // [GIVEN] The current entries for codeunit 8058 (left untouched) and a caller without Force Field Access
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
                if (Ordinal >= 10035035) and (Ordinal <= 10035090) then begin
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

    /// <summary>#124: help for UpdateLineDates names the administrator route and does not name the permission set, in 1033 and 1039.</summary>
    [Test]
    procedure Scenario_124_UpdateLineDates_HelpOmitsForce()
    var
        EnglishHelp: Text;
        IcelandicHelp: Text;
    begin
        // [GIVEN] The help of Subscription.Contract.UpdateLineDates in each language
        EnglishHelp := UpdateLineDatesHelp(1033);
        IcelandicHelp := UpdateLineDatesHelp(1039);

        // [THEN] Neither language names the permission set or uses force as an instruction, and both name the human route
        AssertNoForceInstruction(EnglishHelp, '1033 help');
        Assert.IsTrue(EnglishHelp.Contains('An administrator grants the needed field access'), '1033 help names the administrator route.');
        Assert.IsTrue(EnglishHelp.Contains('Setup Mode'), '1033 help names Setup Mode.');
        Assert.IsTrue(EnglishHelp.Contains('Job Queue Entries'), '1033 help keeps the Job Queue Entries route.');
        AssertNoForceInstruction(IcelandicHelp, '1039 help');
        Assert.IsTrue(IcelandicHelp.Contains('Kerfisstjóri veitir nauðsynlegan reitaaðgang'), '1039 help names the administrator route.');
        Assert.IsTrue(IcelandicHelp.Contains('Setup Mode'), '1039 help names Setup Mode.');
    end;

    /// <summary>#124 AC01/AC03: public help translates the catalogue and keeps developer chapters English at both LCIDs.</summary>
    [Test]
    procedure Scenario_124_AC01_AC03_PublicHelpLanguagePolicy()
    var
        HelpRow: JsonObject;
        Token: JsonToken;
        LanguageId: Integer;
        DescriptionStart: Text;
        SelectionStart: Text;
        KeywordsText: Text;
        ChapterText: Text;
    begin
        // [GIVEN] Public help for the operation, requested in each supported language
        foreach LanguageId in LanguageIds() do begin
            HelpRow := PublicUpdateLineDatesHelp(LanguageId);
            if LanguageId = 1039 then begin
                DescriptionStart := 'Lokar áskriftarlínum';
                SelectionStart := 'Uppfæra tímadagsetningar áskriftarlína';
            end else begin
                DescriptionStart := 'Closes ended subscription lines';
                SelectionStart := 'Update Subscription Line term dates';
            end;

            // [THEN] The public catalogue follows lcid; developer chapters stay English by Gunnar's language ruling
            Assert.IsTrue(TestLib.GetText(HelpRow, 'description').StartsWith(DescriptionStart), 'Public catalogue description follows lcid.');
            Assert.IsTrue(TestLib.GetText(HelpRow, 'selectionDescription').StartsWith(SelectionStart), 'Public selection text follows lcid.');
            HelpRow.Get('keywords', Token);
            Token.WriteTo(KeywordsText);
            if LanguageId = 1039 then
                Assert.IsTrue(KeywordsText.Contains('uppfæra dagsetningar áskriftarlína'), 'Public keywords follow 1039.')
            else
                Assert.IsTrue(KeywordsText.Contains('update subscription line dates'), 'Public keywords follow 1033.');
            HelpRow.Get('errors', Token);
            Token.WriteTo(ChapterText);
            Assert.IsTrue(ChapterText.Contains('The caller cannot schedule this job queue work'), 'Public errors stay English.');
            HelpRow.Get('effect', Token);
            Token.WriteTo(ChapterText);
            Assert.IsTrue(ChapterText.Contains('An administrator has granted the needed field access'), 'Public preconditions stay English.');
            HelpRow.Get('workflow', Token);
            Token.WriteTo(ChapterText);
            Assert.IsTrue(ChapterText.Contains('An administrator grants the needed field access'), 'Public workflow stays English.');
        end;
    end;

    /// <summary>#124 AC03: shared Foundation conventions may prohibit force without failing the operation help check.</summary>
    [Test]
    procedure Scenario_124_AC03_SharedConventionsExcluded()
    var
        HelpRow: JsonObject;
        LanguageId: Integer;
    begin
        // Story #124, AC03 | Time: none | Risk: Foundation conventions change independently.
        foreach LanguageId in LanguageIds() do begin
            // [GIVEN] Public operation help in either language
            HelpRow := PublicUpdateLineDatesHelp(LanguageId);

            // [WHEN] Foundation includes its shared no-force prohibition
            HelpRow.Remove('conventions');
            HelpRow.Add('conventions', 'Do not send the field again and do not use force.');

            // [THEN] The operation help still passes the no-force-advice check
            AssertNoForceInstruction(OperationHelpText(HelpRow), 'Operation help with shared conventions');
        end;
    end;

    /// <summary>#124 AC03: excluding shared conventions must still reject force advice in every operation section.</summary>
    [Test]
    procedure Scenario_124_AC03_OperationForceAdviceRejected()
    var
        HelpRow: JsonObject;
        Section: Text;
    begin
        // Story #124, AC03 | Time: none | Risk: none; deterministic JSON fixtures.
        foreach Section in 'description,selectionDescription,keywords,parameters,errors,effect,workflow,notes,examples'.Split(',') do begin
            // [GIVEN] Shared conventions prohibit force, while an operation section recommends it
            Clear(HelpRow);
            HelpRow.Add('conventions', 'Do not send the field again and do not use force.');
            HelpRow.Add(Section, 'Send force to run this operation.');

            // [WHEN] The same operation help check reads that section
            asserterror AssertNoForceInstruction(OperationHelpText(HelpRow), Section);

            // [THEN] The positive instruction is rejected rather than hidden with conventions
            Assert.ExpectedError(Section + ' uses force as an instruction.');
        end;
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
        AssertRefusalOmitsForceName(ResponseJson, LanguageId);
        NextStep := TestLib.GetText(ResponseJson, 'nextStep');
    end;

    local procedure UpdateLineDatesHelp(LanguageId: Integer) HelpText: Text
    var
        HelpRow: JsonObject;
    begin
        HelpRow := PublicUpdateLineDatesHelp(LanguageId);
        HelpText := OperationHelpText(HelpRow);
    end;

    local procedure PublicUpdateLineDatesHelp(LanguageId: Integer) HelpRow: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Token: JsonToken;
        RequestText: Text;
        ResponseText: Text;
        ResponseContentType: Text[100];
        MessageId: Guid;
        EmptyTaskId: Guid;
        ResponseTime: Duration;
    begin
        // Assumption: Help.Implementation.Get is read-only and returns one catalogue row with the requested full chapters.
        RequestJson.Add('detail', 'full');
        RequestJson.Add('lcid', LanguageId);
        RequestJson.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Help.Implementation.Get", Enum::"Message Version ori"::"1.0", 'Subscription.Contract.UpdateLineDates', 'XSBA', 'application/json',
            RequestContent, EmptyTaskId, LanguageId, MessageId, ResponseContent, ResponseContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(ResponseJson.ReadFrom(ResponseText), 'Public help returns structured JSON.');
        Assert.AreEqual('Success', TestLib.GetText(ResponseJson, 'status'), 'Public help succeeds: ' + ResponseText);
        Assert.IsTrue(ResponseJson.SelectToken('$.result[0]', Token), 'Public help returns the requested row: ' + ResponseText);
        HelpRow := Token.AsObject();
        Assert.AreEqual('Success', TestLib.GetText(HelpRow, 'status'), 'The requested help row succeeds.');
        Assert.AreEqual('Subscription.Contract.UpdateLineDates', TestLib.GetText(HelpRow, 'name'), 'The requested help row matches.');
        AssertNoForceInstruction(OperationHelpText(HelpRow), 'Public help ' + Format(LanguageId));
    end;

    local procedure OperationHelpText(HelpRow: JsonObject) HelpText: Text
    var
        OperationHelp: JsonObject;
        Token: JsonToken;
        Section: Text;
    begin
        // Foundation owns conventions; scan every other section of this operation's public help.
        foreach Section in HelpRow.Keys() do
            if Section <> 'conventions' then begin
                HelpRow.Get(Section, Token);
                OperationHelp.Add(Section, Token);
            end;
        OperationHelp.WriteTo(HelpText);
    end;

    local procedure AssertRefusalOmitsForceName(ResponseJson: JsonObject; LanguageId: Integer)
    var
        ErrorText: Text;
        ExpectedText: Text;
    begin
        ErrorText := TestLib.GetText(ResponseJson, 'error');
        ExpectedText := TestLib.GetText(ResponseJson, 'expected');
        Assert.IsFalse(ErrorText.Contains(ForceFieldAccessTok), 'The error must not name Force Field Access: ' + ErrorText);
        Assert.IsFalse(ExpectedText.Contains(ForceFieldAccessTok), 'The expected text must not name Force Field Access: ' + ExpectedText);
        Assert.IsFalse(ErrorText.Contains(IcelandicForceTok), 'The error must not name the Icelandic permission set: ' + ErrorText);
        Assert.IsFalse(ExpectedText.Contains(IcelandicForceTok), 'The expected text must not name the Icelandic permission set: ' + ExpectedText);
        if LanguageId = 1039 then
            Assert.IsTrue(ErrorText.Contains('getur ekki tímasett'), 'The is-IS error keeps the refusal meaning: ' + ErrorText)
        else
            Assert.IsTrue(ErrorText.Contains('cannot schedule that work'), 'The error keeps the refusal meaning: ' + ErrorText);
    end;

    local procedure AssertNoForceInstruction(HelpText: Text; Context: Text)
    var
        Flat: Text;
        Position: Integer;
        Offset: Integer;
        Absolute: Integer;
        Before: Text[1];
        After: Text[1];
    begin
        Flat := LowerCase(HelpText);
        Assert.IsFalse(Flat.Contains('force field access'), Context + ' names Force Field Access.');
        Assert.IsFalse(Flat.Contains('bifrost force'), Context + ' names BIFROST Force.');
        Assert.IsFalse(Flat.Contains('þvinga reitaaðgang'), Context + ' names the Icelandic permission set.');
        Offset := 0;
        Position := Flat.IndexOf('force');
        while Position > 0 do begin
            Absolute := Offset + Position;
            Clear(Before);
            Clear(After);
            if Absolute > 1 then
                Before := CopyStr(Flat, Absolute - 1, 1);
            if Absolute + 5 <= StrLen(Flat) then
                After := CopyStr(Flat, Absolute + 5, 1);
            Assert.IsFalse((not IsForceWordChar(Before)) and (not IsForceWordChar(After)), Context + ' uses force as an instruction.');
            Offset := Absolute + 4;
            Position := CopyStr(Flat, Offset + 1).IndexOf('force');
        end;
    end;

    local procedure IsForceWordChar(Value: Text): Boolean
    begin
        if StrLen(Value) <> 1 then
            exit(false);
        exit(((Value >= 'a') and (Value <= 'z')) or ((Value >= '0') and (Value <= '9')));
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
