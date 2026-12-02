namespace Origo.Bifrost.SubscriptionBilling.Test;

using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;

/// <summary>The Subscription Billing setup action in the Bifröst page Related menu (#112).</summary>
codeunit 95779 "Sub Bifrost Related Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        WizardOpened: Boolean;

    [Test]
    [HandlerFunctions('WizardHandler')]
    procedure EnglishActionOpensWizard()
    begin
        VerifyAction(1033);
    end;

    [Test]
    [HandlerFunctions('WizardHandler')]
    procedure IcelandicActionOpensWizard()
    begin
        VerifyAction(1039);
    end;

    [Test]
    procedure ActionIsVisibleOnBifrostPage()
    var
        BifrostPage: TestPage "Bifrost ori";
    begin
        BifrostPage.OpenView();
        Assert.IsTrue(BifrostPage.SubBilSetup.Visible(), 'The Subscription Billing setup entry must be visible.');
        Assert.IsTrue(BifrostPage.SubBilSetup.Enabled(), 'The Subscription Billing setup entry must be enabled.');
        BifrostPage.Close();
    end;

    local procedure VerifyAction(LanguageId: Integer)
    var
        BifrostPage: TestPage "Bifrost ori";
        SavedLanguage: Integer;
    begin
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        WizardOpened := false;
        BifrostPage.OpenView();
        BifrostPage.SubBilSetup.Invoke();
        BifrostPage.Close();
        GlobalLanguage(SavedLanguage);
        Assert.IsTrue(WizardOpened, 'The action must open the Subscription Billing setup wizard.');
    end;

    [ModalPageHandler]
    procedure WizardHandler(var Wizard: TestPage "SubBil Setup Wizard ori")
    begin
        WizardOpened := true;
    end;
}
