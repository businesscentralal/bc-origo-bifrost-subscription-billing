namespace Origo.Bifrost.SubscriptionBilling.Test;

using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.Reflection;
using System.TestLibraries.Utilities;

/// <summary>The Subscription Billing setup action in the Bifröst page Setup menu: its name in both languages and the guide it opens (#112, #238).</summary>
codeunit 95779 "Sub Bifrost Related Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        WizardOpened: Boolean;
        WizardCaption: Text;

    [Test]
    [HandlerFunctions('WizardHandler')]
    procedure EnglishActionOpensWizard()
    begin
        VerifyAction(1033, 'Set up Bifrost Subscription Billing');
    end;

    [Test]
    [HandlerFunctions('WizardHandler')]
    procedure IcelandicActionOpensWizard()
    begin
        VerifyAction(1039, 'Setja upp Bifröst áskriftareikningagerð');
    end;

    /// <summary>#238 AC1: the menu item is named Subscription Billing Setup in English.</summary>
    [Test]
    procedure ActionNameIsEnglish()
    begin
        VerifyActionName(1033, 'Subscription Billing Setup');
    end;

    /// <summary>#238 AC1: the menu item is named Uppsetning áskriftareikningagerðar in Icelandic.</summary>
    [Test]
    procedure ActionNameIsIcelandic()
    begin
        VerifyActionName(1039, 'Uppsetning áskriftareikningagerðar');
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

    local procedure VerifyAction(LanguageId: Integer; ExpectedWizardCaption: Text)
    var
        BifrostPage: TestPage "Bifrost ori";
        SavedLanguage: Integer;
    begin
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        WizardOpened := false;
        WizardCaption := '';
        BifrostPage.OpenView();
        BifrostPage.SubBilSetup.Invoke();
        BifrostPage.Close();
        GlobalLanguage(SavedLanguage);
        Assert.IsTrue(WizardOpened, 'The action must open the Subscription Billing setup wizard.');
        Assert.IsTrue(WizardCaption.Contains(ExpectedWizardCaption), 'The guide must keep its own caption: ' + WizardCaption);
    end;

    local procedure VerifyActionName(LanguageId: Integer; ExpectedCaption: Text)
    var
        PageAction: Record "Page Action";
        SavedLanguage: Integer;
        Found: Boolean;
    begin
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        PageAction.SetRange("Page ID", Page::"Bifrost ori");
        PageAction.SetRange(Name, 'SubBilSetup');
        Found := PageAction.FindFirst();
        GlobalLanguage(SavedLanguage);
        Assert.IsTrue(Found, 'The SubBilSetup action must be on the Bifröst page.');
        Assert.AreEqual(ExpectedCaption, PageAction.Caption, 'The name of the menu item.');
        Assert.AreEqual(Page::"SubBil Setup Wizard ori", PageAction.RunObjectID, 'The menu item must run the setup guide.');
    end;

    [ModalPageHandler]
    procedure WizardHandler(var Wizard: TestPage "SubBil Setup Wizard ori")
    begin
        WizardOpened := true;
        WizardCaption := Wizard.Caption();
    end;
}
