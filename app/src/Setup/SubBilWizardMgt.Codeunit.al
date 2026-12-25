namespace Origo.Bifrost.SubscriptionBilling;

using System.Environment.Configuration;

/// <summary>Wizard navigation and explicit assisted-setup completion; never changes access.</summary>
codeunit 10035062 "SubBil Wizard Mgt ori"
{
    Access = Internal;

    /// <summary>Returns exactly the assignable permission sets this app supplies.</summary>
    internal procedure PermissionSets() Names: List of [Text]
    begin
        Names.Add('BIFROST SubBil ori');
        Names.Add('BIFROST SubPost ori');
    end;

    /// <summary>Moves between the three wizard steps and refuses an invalid current step.</summary>
    internal procedure NextStep(CurrentStep: Integer; Forward: Boolean): Integer
    var
        InvalidStepErr: Label 'The setup step is invalid. Close the wizard and open it again from Assisted Setup.', Comment = 'is-IS=Uppsetningarskrefið er ógilt. Lokaðu leiðsögninni og opnaðu hana aftur úr Leiðsögn um uppsetningu.';
    begin
        if not (CurrentStep in [1 .. 3]) then
            Error(InvalidStepErr);
        if Forward then begin
            if CurrentStep < 3 then
                exit(CurrentStep + 1);
        end else
            if CurrentStep > 1 then
                exit(CurrentStep - 1);
        exit(CurrentStep);
    end;

    /// <summary>Marks setup complete only after the caller explicitly chooses Finish.</summary>
    internal procedure Finish()
    var
        GuidedExperience: Codeunit "Guided Experience";
    begin
        GuidedExperience.CompleteAssistedSetup(ObjectType::Page, Page::"SubBil Setup Wizard ori");
    end;
}
