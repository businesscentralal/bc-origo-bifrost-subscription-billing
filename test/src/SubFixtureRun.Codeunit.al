namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Foundation.NoSeries;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using System.Apps;
using System.Environment.Configuration;

/// <summary>
/// #208: runs a test scenario behind a Codeunit.Run boundary and puts back the company state the scenario changes,
/// on success and on failure: Subscription Contract Setup, the Foundation HTTP setting, the irreversible-confirmation
/// setting, the session language, the count fixtures' billing lines and, on request, foreign pending billing lines.
/// </summary>
codeunit 95736 "Sub Fixture Run ori"
{
    var
        TargetCodeunit: Integer;
        TargetScenario: Text;

    trigger OnRun()
    var
        EffectCount: Codeunit "Sub Effect Count Tst ori";
        Status: Codeunit "Sub 115 Status Tst ori";
        ShouldHave: Codeunit "Sub Should Have Tst ori";
    begin
        case TargetCodeunit of
            Codeunit::"Sub Effect Count Tst ori":
                EffectCount.RunScenario(TargetScenario);
            Codeunit::"Sub 115 Status Tst ori":
                Status.RunScenario(TargetScenario);
            Codeunit::"Sub Should Have Tst ori":
                ShouldHave.RunScenario(TargetScenario);
        end;
    end;

    /// <summary>Sets the scenario the next Run executes.</summary>
    procedure SetTarget(OwnerCodeunit: Integer; Scenario: Text)
    begin
        TargetCodeunit := OwnerCodeunit;
        TargetScenario := Scenario;
    end;

    /// <summary>Runs the scenario, restores the company state and then raises the scenario's error, if any.</summary>
    procedure Execute(OwnerCodeunit: Integer; Scenario: Text; IsolateForeignLines: Boolean)
    var
        ContractSetup: Record "Subscription Contract Setup";
        BifrostSetup: Record "Setup ori";
        AppSetting: Record "NAV App Setting";
        TempForeignLine: Record "Billing Line" temporary;
        Worker: Codeunit "Sub Fixture Run ori";
        FoundationAppId: Guid;
        HadContractSetup: Boolean;
        HadAppSetting: Boolean;
        ConfirmRequired: Boolean;
        Succeeded: Boolean;
        PreviousLanguage: Integer;
        ErrorText: Text;
    begin
        RemoveCountFixtureLines();
        RepairLegacySeries();
        PreviousLanguage := GlobalLanguage();
        HadContractSetup := ContractSetup.Get();
        FoundationAppId := FoundationId();
        HadAppSetting := AppSetting.Get(FoundationAppId);
        BifrostSetup.InsertIfNotExists();
        ConfirmRequired := ReadConfirmRequired();
        if IsolateForeignLines then
            TakeForeignLines(TempForeignLine);
        Commit();

        Worker.SetTarget(OwnerCodeunit, Scenario);
        Succeeded := Worker.Run();
        if not Succeeded then
            ErrorText := GetLastErrorText();

        GlobalLanguage(PreviousLanguage);
        RestoreContractSetup(ContractSetup, HadContractSetup);
        RestoreAppSetting(AppSetting, HadAppSetting, FoundationAppId);
        if ReadConfirmRequired() <> ConfirmRequired then
            WriteConfirmRequired(ConfirmRequired);
        RemoveCountFixtureLines();
        RestoreForeignLines(TempForeignLine);
        Commit();
        if not Succeeded then
            Error(ErrorText);
    end;

    // The setting is only reachable through Foundation's setup page.
    local procedure ReadConfirmRequired() Required: Boolean
    var
        SetupPage: TestPage "Setup ori";
    begin
        SetupPage.OpenView();
        Required := SetupPage."Require Irreversible Confirm".AsBoolean();
        SetupPage.Close();
    end;

    local procedure WriteConfirmRequired(Required: Boolean)
    var
        SetupPage: TestPage "Setup ori";
    begin
        SetupPage.OpenEdit();
        SetupPage."Require Irreversible Confirm".SetValue(Required);
        SetupPage.Close();
    end;

    /// <summary>
    /// Deletes billing lines that only the count fixtures of codeunit 95731 can have written: a generated X93
    /// contract number without a contract, no template, no Subscription Line link and no real document number.
    /// </summary>
    procedure RemoveCountFixtureLines()
    var
        BillingLine: Record "Billing Line";
        LineToDelete: Record "Billing Line";
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
    begin
        BillingLine.SetFilter("Subscription Contract No.", 'X93*');
        BillingLine.SetRange("Billing Template Code", '');
        BillingLine.SetRange("Document Type", BillingLine."Document Type"::Invoice);
        BillingLine.SetRange("Subscription Line Entry No.", 0);
        BillingLine.SetRange("Subscription Header No.", '');
        if BillingLine.FindSet() then
            repeat
                if IsFixtureCode(BillingLine."Subscription Contract No.") and
                   ((BillingLine."Document No." = '') or IsFixtureCode(BillingLine."Document No.")) and
                   (not CustomerContract.Get(BillingLine."Subscription Contract No.")) and
                   (not VendorContract.Get(BillingLine."Subscription Contract No."))
                then begin
                    LineToDelete.Get(BillingLine."Entry No.");
                    LineToDelete.Delete(false);
                end;
            until BillingLine.Next() = 0;
    end;

    local procedure IsFixtureCode(Value: Code[20]): Boolean
    begin
        if (StrLen(Value) <> 20) or (CopyStr(Value, 1, 3) <> 'X93') then
            exit(false);
        exit(DelChr(CopyStr(Value, 4), '=', '0123456789ABCDEF') = '');
    end;

    /// <summary>Blanks the number series an earlier version of codeunit 95733 left in the company.</summary>
    procedure RepairLegacySeries()
    var
        ContractSetup: Record "Subscription Contract Setup";
        NoSeries: Record "No. Series";
        LegacySeriesTok: Label 'BIFT-S115', Locked = true;
        Changed: Boolean;
    begin
        if not ContractSetup.Get() then
            exit;
        if NoSeries.Get(LegacySeriesTok) then
            exit;
        if ContractSetup."Subscription Header No." = LegacySeriesTok then begin
            ContractSetup."Subscription Header No." := '';
            Changed := true;
        end;
        if ContractSetup."Cust. Sub. Contract Nos." = LegacySeriesTok then begin
            ContractSetup."Cust. Sub. Contract Nos." := '';
            Changed := true;
        end;
        if ContractSetup."Vend. Sub. Contract Nos." = LegacySeriesTok then begin
            ContractSetup."Vend. Sub. Contract Nos." := '';
            Changed := true;
        end;
        if Changed then
            ContractSetup.Modify(false);
    end;

    local procedure RestoreContractSetup(var Snapshot: Record "Subscription Contract Setup"; Existed: Boolean)
    var
        Current: Record "Subscription Contract Setup";
        Restored: Record "Subscription Contract Setup";
    begin
        if Current.Get() then
            Current.Delete(false);
        if not Existed then
            exit;
        Restored := Snapshot;
        Restored.Insert(false, true);
    end;

    local procedure RestoreAppSetting(Snapshot: Record "NAV App Setting"; Existed: Boolean; AppId: Guid)
    var
        Current: Record "NAV App Setting";
    begin
        if not Current.Get(AppId) then
            exit;
        if not Existed then
            Current.Delete()
        else
            if Current."Allow HttpClient Requests" <> Snapshot."Allow HttpClient Requests" then begin
                Current."Allow HttpClient Requests" := Snapshot."Allow HttpClient Requests";
                Current.Modify();
            end;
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

    local procedure TakeForeignLines(var TempForeignLine: Record "Billing Line" temporary)
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetRange("Billing Template Code", '');
        BillingLine.SetRange("Document No.", '');
        if BillingLine.FindSet() then
            repeat
                TempForeignLine := BillingLine;
                TempForeignLine.Insert(false, true);
            until BillingLine.Next() = 0;
        BillingLine.DeleteAll(false);
    end;

    local procedure RestoreForeignLines(var TempForeignLine: Record "Billing Line" temporary)
    var
        BillingLine: Record "Billing Line";
    begin
        if TempForeignLine.FindSet() then
            repeat
                BillingLine := TempForeignLine;
                BillingLine.Insert(false, true);
            until TempForeignLine.Next() = 0;
    end;
}
