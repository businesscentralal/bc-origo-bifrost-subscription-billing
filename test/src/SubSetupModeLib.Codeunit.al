namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using System.Diagnostics;
using System.TestLibraries.Utilities;

/// <summary>
/// #233: runs one action while Foundation's setup mode is in a prepared state for the test user and the source XSBA, and
/// puts the earlier state back before it returns or raises, also when the action fails. The action outside any message
/// runs with another approved source, see ValidateVendorCurrencyOutsideMessage.
/// Foundation's facade is read-only and its internals are visible only to its own test app, so the helper writes what
/// Foundation's IsActiveForSource reads: the window on Bifrost Setup and the approval row, the latter through RecordRef
/// because that table is internal.
/// </summary>
codeunit 95748 "Sub Setup Mode Lib ori"
{
    trigger OnRun()
    var
        VendorContract: Record "Vendor Subscription Contract";
        TestLib: Codeunit "Sub Test Lib ori";
    begin
        if ValidateContractNo <> '' then begin
            VendorContract.Get(ValidateContractNo);
            VendorContract.Validate("Currency Code", ValidateCurrencyCode);
            VendorContract.Modify(true);
            exit;
        end;
        // Omit Commit is off, as in a normal call, so a refusal must roll its own work back.
        Response := TestLib.Invoke(Enum::"Message Type ori"::"Data.Records.Set", '', Request, false, RequestLanguage);
    end;

    var
        LowerPermissions: Codeunit "Library - Lower Permissions";
        Request: JsonObject;
        Response: JsonObject;
        RequestLanguage: Integer;
        ValidateContractNo: Code[20];
        ValidateCurrencyCode: Code[10];
        RestrictedRole: Code[20];
        MicrosoftRole: Code[20];
        SavedActive: Boolean;
        SavedStartedAt: DateTime;
        SavedUntil: DateTime;
        SavedApprovalExists: Boolean;
        SavedApprovalFlag: Boolean;
        SavedApprovalUntil: DateTime;
        SavedApprovedAt: DateTime;
        ApprovalSource: Text[250];
        SourceTok: Label 'XSBA', Locked = true;
        OtherSourceTok: Label 'XSBA-OTHER', Locked = true;

    /// <summary>Runs the dispatched messages with these two roles only. The test function must have restrictive permissions.</summary>
    /// <param name="TestRole">The role with Foundation's rights.</param>
    /// <param name="TableRole">The role with the rights to the business tables.</param>
    procedure UseRoles(TestRole: Code[20]; TableRole: Code[20])
    begin
        RestrictedRole := TestRole;
        MicrosoftRole := TableRole;
    end;

    /// <summary>Writes one field of a contract with Data.Records.Set in the given setup mode state.</summary>
    /// <param name="State">The state of setup mode for the source.</param>
    /// <param name="TableNo">The contract table.</param>
    /// <param name="ContractNo">The contract.</param>
    /// <param name="FieldName">The field as the message names it.</param>
    /// <param name="FieldValue">The value to write.</param>
    /// <param name="LanguageId">The language of the message.</param>
    /// <returns>The answer.</returns>
    procedure SetField(State: Enum "Sub Setup Mode State ori"; TableNo: Integer; ContractNo: Code[20]; FieldName: Text; FieldValue: Text; LanguageId: Integer): JsonObject
    var
        Entry: JsonObject;
        PrimaryKey: JsonObject;
        Fields: JsonObject;
        Data: JsonArray;
    begin
        PrimaryKey.Add('No_', ContractNo);
        Fields.Add(FieldName, FieldValue);
        Entry.Add('primaryKey', PrimaryKey);
        Entry.Add('fields', Fields);
        Data.Add(Entry);
        Clear(Request);
        Request.Add('tableName', Format(TableNo, 0, 9));
        Request.Add('data', Data);
        RequestLanguage := LanguageId;
        ValidateContractNo := '';
        ApprovalSource := SourceTok;
        CoverByChangeLog(TableNo);
        RunInState(State);
        exit(Response);
    end;

    /// <summary>Validates Currency Code on a vendor contract as the contract card does, outside any message, in an open window.</summary>
    /// <remarks>
    /// The approval is for a source that sends nothing. An earlier test codeunit of the same session can leave a message of
    /// XSBA registered as running in Foundation, when its error passes through the dispatcher (OmitCommit), as in
    /// codeunit 95723. With an approval for XSBA this action would then count as part of that message.
    /// </remarks>
    /// <param name="ContractNo">The contract.</param>
    /// <param name="CurrencyCode">The code to validate.</param>
    procedure ValidateVendorCurrencyOutsideMessage(ContractNo: Code[20]; CurrencyCode: Code[10])
    begin
        ValidateContractNo := ContractNo;
        ValidateCurrencyCode := CurrencyCode;
        ApprovalSource := OtherSourceTok;
        RunInState(Enum::"Sub Setup Mode State ori"::Active);
    end;

    local procedure RunInState(State: Enum "Sub Setup Mode State ori")
    var
        Succeeded: Boolean;
        ErrorText: Text;
    begin
        SaveState();
        PrepareState(State);
        Commit();
        if RestrictedRole <> '' then begin
            LowerPermissions.SetExactPermissionSet(RestrictedRole);
            LowerPermissions.AddPermissionSet(MicrosoftRole);
        end;
        Succeeded := RunWorker();
        if not Succeeded then
            ErrorText := GetLastErrorText();
        if RestrictedRole <> '' then
            LowerPermissions.SetOutsideO365Scope();
        RestoreState();
        Commit();
        if not Succeeded then
            Error(ErrorText);
    end;

    local procedure RunWorker() Succeeded: Boolean
    var
        Worker: Codeunit "Sub Setup Mode Lib ori";
    begin
        Worker.SetAction(Request, RequestLanguage, ValidateContractNo, ValidateCurrencyCode);
        Succeeded := Worker.Run();
        Response := Worker.GetResponse();
    end;

    /// <summary>Hands the action to the instance that runs it.</summary>
    internal procedure SetAction(NewRequest: JsonObject; NewLanguage: Integer; NewContractNo: Code[20]; NewCurrencyCode: Code[10])
    begin
        Request := NewRequest;
        RequestLanguage := NewLanguage;
        ValidateContractNo := NewContractNo;
        ValidateCurrencyCode := NewCurrencyCode;
    end;

    /// <summary>Returns the answer of the instance that ran the action.</summary>
    internal procedure GetResponse(): JsonObject
    begin
        exit(Response);
    end;

    local procedure PrepareState(State: Enum "Sub Setup Mode State ori")
    var
        Now: DateTime;
        Minute: Duration;
    begin
        Now := CurrentDateTime();
        Minute := 60000;
        case State of
            State::Off:
                begin
                    WriteWindow(false, 0DT, 0DT);
                    WriteApproval(false, 0DT, Now - 30 * Minute);
                end;
            State::Active:
                begin
                    WriteWindow(true, Now - 10 * Minute, Now + 10 * Minute);
                    WriteApproval(true, Now + 10 * Minute, Now - 5 * Minute);
                end;
            State::Expired:
                begin
                    WriteWindow(true, Now - 30 * Minute, Now - Minute);
                    WriteApproval(true, Now - Minute, Now - 20 * Minute);
                end;
            State::ApprovedBefore:
                begin
                    WriteWindow(true, Now - 10 * Minute, Now + 10 * Minute);
                    WriteApproval(false, 0DT, Now - 30 * Minute);
                end;
        end;
    end;

    local procedure WriteWindow(IsActive: Boolean; StartedAt: DateTime; UntilTime: DateTime)
    var
        BifrostSetup: Record "Setup ori";
    begin
        BifrostSetup.Get();
        BifrostSetup."Setup Mode" := IsActive;
        BifrostSetup."Setup Mode Started At" := StartedAt;
        BifrostSetup."Setup Mode Until" := UntilTime;
        BifrostSetup.Modify(false);
    end;

    local procedure WriteApproval(SetupFlag: Boolean; UntilTime: DateTime; ApprovedAt: DateTime)
    var
        Approval: RecordRef;
        Exists: Boolean;
    begin
        Exists := FindApproval(Approval);
        if not Exists then begin
            Approval.Init();
            Approval.Field(UserFieldNo()).Value := UserSecurityId();
            Approval.Field(SourceFieldNo()).Value := ApprovalSource;
        end;
        Approval.Field(ApprovedAtFieldNo()).Value := ApprovedAt;
        Approval.Field(SetupModeFieldNo()).Value := SetupFlag;
        Approval.Field(SetupUntilFieldNo()).Value := UntilTime;
        if Exists then
            Approval.Modify(false)
        else
            Approval.Insert(false);
    end;

    local procedure SaveState()
    var
        BifrostSetup: Record "Setup ori";
        Approval: RecordRef;
    begin
        BifrostSetup.Get();
        SavedActive := BifrostSetup."Setup Mode";
        SavedStartedAt := BifrostSetup."Setup Mode Started At";
        SavedUntil := BifrostSetup."Setup Mode Until";
        SavedApprovalExists := FindApproval(Approval);
        if not SavedApprovalExists then
            exit;
        SavedApprovedAt := Approval.Field(ApprovedAtFieldNo()).Value();
        SavedApprovalFlag := Approval.Field(SetupModeFieldNo()).Value();
        SavedApprovalUntil := Approval.Field(SetupUntilFieldNo()).Value();
    end;

    local procedure RestoreState()
    var
        Approval: RecordRef;
    begin
        WriteWindow(SavedActive, SavedStartedAt, SavedUntil);
        if SavedApprovalExists then
            WriteApproval(SavedApprovalFlag, SavedApprovalUntil, SavedApprovedAt)
        else
            if FindApproval(Approval) then
                Approval.Delete(false);
    end;

    local procedure FindApproval(var Approval: RecordRef): Boolean
    begin
        Clear(Approval);
        Approval.Open(ApprovedSourceTableNo());
        Approval.Field(UserFieldNo()).SetRange(UserSecurityId());
        Approval.Field(SourceFieldNo()).SetRange(ApprovalSource);
        exit(Approval.FindFirst());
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

    // Foundation's table Approved Session Source ori (10078327) and its fields.
    local procedure ApprovedSourceTableNo(): Integer
    begin
        exit(10078327);
    end;

    local procedure UserFieldNo(): Integer
    begin
        exit(1);
    end;

    local procedure SourceFieldNo(): Integer
    begin
        exit(2);
    end;

    local procedure ApprovedAtFieldNo(): Integer
    begin
        exit(3);
    end;

    local procedure SetupModeFieldNo(): Integer
    begin
        exit(8);
    end;

    local procedure SetupUntilFieldNo(): Integer
    begin
        exit(9);
    end;
}
