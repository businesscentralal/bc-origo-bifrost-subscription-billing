namespace Origo.Bifrost.SubscriptionBilling.Test;

using Origo.Bifrost.SubscriptionBilling;
using System.Environment.Configuration;
using System.TestLibraries.Utilities;

/// <summary>Wizard registration, navigation and explicit completion without consent or security writes.</summary>
codeunit 95721 "SubBil Setup Wizard Tests"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        WizardMgt: Codeunit "SubBil Wizard Mgt ori";
        InvalidStepEnLbl: Label 'The setup step is invalid. Close the wizard and open it again from Assisted Setup.', Locked = true;
        InvalidStepIsLbl: Label 'Uppsetningarskrefið er ógilt. Lokaðu leiðsögninni og opnaðu hana aftur úr Leiðsögn um uppsetningu.', Locked = true;
        SetupTitleEnLbl: Label 'Set up Bifrost Subscription Billing', Locked = true;
        SetupTitleIsLbl: Label 'Setja upp Bifröst áskriftareikningagerð', Locked = true;
        SetupDescriptionEnLbl: Label 'Learn about subscription operations and review the access users need.', Locked = true;
        SetupDescriptionIsLbl: Label 'Kynntu þér áskriftaraðgerðir og farðu yfir aðgang sem notendur þurfa.', Locked = true;
        OperationsOpened: Boolean;

    [Test]
    procedure Scenario_AC01_AssistedSetup_RegistersWizard()
    var
        GuidedExperience: Codeunit "Guided Experience";
        AssistedSetup: TestPage "Assisted Setup";
    begin
        GuidedExperience.Remove(Enum::"Guided Experience Type"::"Assisted Setup", ObjectType::Page, Page::"SubBil Setup Wizard ori");
        AssistedSetup.OpenView();
        AssistedSetup.Close();
        Assert.IsTrue(GuidedExperience.Exists(Enum::"Guided Experience Type"::"Assisted Setup", ObjectType::Page, Page::"SubBil Setup Wizard ori"), 'Assisted Setup must register the wizard.');
        Assert.IsTrue(GuidedExperience.AssistedSetupExistsAndIsNotComplete(ObjectType::Page, Page::"SubBil Setup Wizard ori"), 'A freshly registered wizard must not be completed.');
    end;

    [Test]
    procedure Scenario_AC04_AssistedSetup_DescriptionHasNoHttpStep()
    var
        GuidedExperience: Codeunit "Guided Experience";
        AssistedSetup: TestPage "Assisted Setup";
    begin
        // [SCENARIO] The Assisted Setup list describes the wizard without the removed HTTP step.
        GuidedExperience.Remove(Enum::"Guided Experience Type"::"Assisted Setup", ObjectType::Page, Page::"SubBil Setup Wizard ori");

        AssistedSetup.OpenView();

        Assert.IsTrue(FindSetup(AssistedSetup, ExpectedText(SetupTitleEnLbl, SetupTitleIsLbl)), 'Assisted Setup must list the wizard.');
        AssistedSetup.Description.AssertEquals(ExpectedText(SetupDescriptionEnLbl, SetupDescriptionIsLbl));
        AssistedSetup.Close();
    end;

    [Test]
    procedure Scenario_AC04_Access_ListsOnlyAssignableSets()
    var
        Names: List of [Text];
    begin
        Names := WizardMgt.PermissionSets();
        Assert.AreEqual(2, Names.Count(), 'The app has exactly two assignable sets.');
        Assert.IsTrue(Names.Contains('BIFROST SubBil ori'), 'Operations set must be named exactly.');
        Assert.IsTrue(Names.Contains('BIFROST SubPost ori'), 'Posting set must be named exactly.');
    end;

    [Test]
    procedure Scenario_AC05_CloseEarly_DoesNotCompleteSetup()
    var
        GuidedExperience: Codeunit "Guided Experience";
        AssistedSetup: TestPage "Assisted Setup";
        Wizard: TestPage "SubBil Setup Wizard ori";
        WasComplete: Boolean;
    begin
        AssistedSetup.OpenView();
        AssistedSetup.Close();
        WasComplete := GuidedExperience.IsAssistedSetupComplete(ObjectType::Page, Page::"SubBil Setup Wizard ori");
        Wizard.OpenView();
        Wizard.Next.Invoke();
        Wizard.Close();
        Assert.AreEqual(WasComplete, GuidedExperience.IsAssistedSetupComplete(ObjectType::Page, Page::"SubBil Setup Wizard ori"), 'Closing early must preserve completion state.');
    end;

    [Test]
    procedure Scenario_AC05_Finish_CompletesSetup()
    var
        GuidedExperience: Codeunit "Guided Experience";
        AssistedSetup: TestPage "Assisted Setup";
        Wizard: TestPage "SubBil Setup Wizard ori";
    begin
        AssistedSetup.OpenView();
        AssistedSetup.Close();
        Wizard.OpenView();
        Assert.IsFalse(Wizard.FinishSetup.Visible(), 'Finish must not be offered on the first step.');
        Wizard.Next.Invoke();
        Assert.IsTrue(Wizard.OpenUsers.Visible(), 'The access step must follow the welcome step directly.');
        Wizard.Next.Invoke();
        Assert.IsFalse(Wizard.Next.Visible(), 'The third step is the last one.');
        Wizard.FinishSetup.Invoke();
        Assert.IsTrue(GuidedExperience.IsAssistedSetupComplete(ObjectType::Page, Page::"SubBil Setup Wizard ori"), 'Only explicit Finish completes the wizard.');
    end;

    [Test]
    procedure Scenario_AC15_InvalidStep()
    begin
        asserterror WizardMgt.NextStep(0, true);
        Assert.ExpectedError(ExpectedText(InvalidStepEnLbl, InvalidStepIsLbl));
        asserterror WizardMgt.NextStep(4, true);
        Assert.ExpectedError(ExpectedText(InvalidStepEnLbl, InvalidStepIsLbl));
    end;

    [Test]
    procedure Scenario_AC05_StepBoundaries_StayInRange()
    begin
        Assert.AreEqual(1, WizardMgt.NextStep(1, false), 'Back at the first step must not underflow.');
        Assert.AreEqual(3, WizardMgt.NextStep(3, true), 'Next at the last step must not overflow.');
    end;
    [Test]
    [HandlerFunctions('OperationsHandler')]
    procedure Scenario_AC02_ShowOperations_OpensUsableHostPage()
    var
        Wizard: TestPage "SubBil Setup Wizard ori";
    begin
        OperationsOpened := false;
        Wizard.OpenView();
        Wizard.ShowOperations.Invoke();
        Assert.IsTrue(OperationsOpened, 'Show operations must open a supported page hosting the installed Foundation list.');
        Wizard.Close();
    end;

    [ModalPageHandler]
    procedure OperationsHandler(var Operations: TestPage "SubBil Operations ori")
    begin
        OperationsOpened := true;
        Assert.IsTrue(Operations.MessageTypes.First(), 'The operations host must display installed Bifrost message types.');
        // The modal-page handler returns control to RunModal, which closes the page.
    end;


    // #138: select an independent, locked oracle without changing the business-call language.
    local procedure ExpectedText(English: Text; Icelandic: Text): Text
    var
        UnsupportedLanguageErr: Label 'Unsupported test language %1.', Locked = true;
    begin
        case GlobalLanguage() of
            1033:
                exit(English);
            1039:
                exit(Icelandic);
            else
                Error(UnsupportedLanguageErr, GlobalLanguage());
        end;
    end;

    local procedure FindSetup(var AssistedSetup: TestPage "Assisted Setup"; ExpectedTitle: Text): Boolean
    begin
        if not AssistedSetup.First() then
            exit(false);
        repeat
            if AssistedSetup.Name.Value() = ExpectedTitle then
                exit(true);
            AssistedSetup.Expand(true);
        until not AssistedSetup.Next();
        exit(false);
    end;
}
