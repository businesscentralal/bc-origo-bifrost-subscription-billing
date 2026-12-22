namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.Apps;
using System.Environment.Configuration;
using System.TestLibraries.Utilities;

/// <summary>Issue 115 readiness through Help.Apps.Get: real company setup, both languages and app isolation.</summary>
codeunit 95733 "Sub 115 Status Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";

    /// <summary>#208: runs one scenario body inside the fixture boundary of codeunit "Sub Fixture Run ori".</summary>
    procedure RunScenario(Scenario: Text)
    begin
        case Scenario of
            'FaultDispatch':
                FailAfterDispatch(false);
            'FaultAssert':
                FailAfterDispatch(true);
            'Scenario_AC06_Missing_EN':
                RunScenario_AC06_Missing_EN();
            'Scenario_AC06_Missing_IS':
                RunScenario_AC06_Missing_IS();
            'Scenario_AC06_Blank_EN':
                RunScenario_AC06_Blank_EN();
            'Scenario_AC06_Blank_IS':
                RunScenario_AC06_Blank_IS();
            'Scenario_AC06_OneSeries_EN':
                RunScenario_AC06_OneSeries_EN();
            'Scenario_AC06_OneSeries_IS':
                RunScenario_AC06_OneSeries_IS();
            'Scenario_AC02_CustomerSeries':
                RunScenario_AC02_CustomerSeries();
            'Scenario_AC02_VendorSeries':
                RunScenario_AC02_VendorSeries();
            'Scenario_AC06_Ready_EN':
                RunScenario_AC06_Ready_EN();
            'Scenario_AC06_Ready_IS':
                RunScenario_AC06_Ready_IS();
            'Scenario_AC02_NoStaleState':
                RunScenario_AC02_NoStaleState();
            'Scenario_AC01_OtherAppIgnored':
                RunScenario_AC01_OtherAppIgnored();
        end;
    end;

    /// <summary>Missing setup is not ready in English.</summary>
    [Test]
    procedure Scenario_AC06_Missing_EN()
    var
        FixtureRun: Codeunit "Sub Fixture Run ori";
    begin
        FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", 'Scenario_AC06_Missing_EN', false);
    end;

    local procedure RunScenario_AC06_Missing_EN()
    begin
        Verify(1033, 0, false);
    end;

    /// <summary>Missing setup is not ready in Icelandic.</summary>
    [Test]
    procedure Scenario_AC06_Missing_IS()
    var
        FixtureRun: Codeunit "Sub Fixture Run ori";
    begin
        FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", 'Scenario_AC06_Missing_IS', false);
    end;

    local procedure RunScenario_AC06_Missing_IS()
    begin
        Verify(1039, 0, false);
    end;

    /// <summary>An install-created blank row is not ready in English.</summary>
    [Test]
    procedure Scenario_AC06_Blank_EN()
    var
        FixtureRun: Codeunit "Sub Fixture Run ori";
    begin
        FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", 'Scenario_AC06_Blank_EN', false);
    end;

    local procedure RunScenario_AC06_Blank_EN()
    begin
        Verify(1033, 1, false);
    end;

    /// <summary>An install-created blank row is not ready in Icelandic.</summary>
    [Test]
    procedure Scenario_AC06_Blank_IS()
    var
        FixtureRun: Codeunit "Sub Fixture Run ori";
    begin
        FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", 'Scenario_AC06_Blank_IS', false);
    end;

    local procedure RunScenario_AC06_Blank_IS()
    begin
        Verify(1039, 1, false);
    end;

    /// <summary>The minimum of one subscription series is sufficient in English.</summary>
    [Test]
    procedure Scenario_AC06_OneSeries_EN()
    var
        FixtureRun: Codeunit "Sub Fixture Run ori";
    begin
        FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", 'Scenario_AC06_OneSeries_EN', false);
    end;

    local procedure RunScenario_AC06_OneSeries_EN()
    begin
        Verify(1033, 2, true);
    end;

    /// <summary>The minimum of one subscription series is sufficient in Icelandic.</summary>
    [Test]
    procedure Scenario_AC06_OneSeries_IS()
    var
        FixtureRun: Codeunit "Sub Fixture Run ori";
    begin
        FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", 'Scenario_AC06_OneSeries_IS', false);
    end;

    local procedure RunScenario_AC06_OneSeries_IS()
    begin
        Verify(1039, 2, true);
    end;

    /// <summary>A customer series alone enables the app in both languages.</summary>
    [Test]
    procedure Scenario_AC02_CustomerSeries()
    var
        FixtureRun: Codeunit "Sub Fixture Run ori";
    begin
        FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", 'Scenario_AC02_CustomerSeries', false);
    end;

    local procedure RunScenario_AC02_CustomerSeries()
    begin
        Verify(1033, 3, true);
        Verify(1039, 3, true);
    end;

    /// <summary>A vendor series alone enables the app in both languages.</summary>
    [Test]
    procedure Scenario_AC02_VendorSeries()
    var
        FixtureRun: Codeunit "Sub Fixture Run ori";
    begin
        FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", 'Scenario_AC02_VendorSeries', false);
    end;

    local procedure RunScenario_AC02_VendorSeries()
    begin
        Verify(1033, 4, true);
        Verify(1039, 4, true);
    end;

    /// <summary>Fully configured setup is ready in English.</summary>
    [Test]
    procedure Scenario_AC06_Ready_EN()
    var
        FixtureRun: Codeunit "Sub Fixture Run ori";
    begin
        FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", 'Scenario_AC06_Ready_EN', false);
    end;

    local procedure RunScenario_AC06_Ready_EN()
    begin
        Verify(1033, 5, true);
    end;

    /// <summary>Fully configured setup is ready in Icelandic.</summary>
    [Test]
    procedure Scenario_AC06_Ready_IS()
    var
        FixtureRun: Codeunit "Sub Fixture Run ori";
    begin
        FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", 'Scenario_AC06_Ready_IS', false);
    end;

    local procedure RunScenario_AC06_Ready_IS()
    begin
        Verify(1039, 5, true);
    end;

    /// <summary>Clearing the last series changes the answer in the same session.</summary>
    [Test]
    procedure Scenario_AC02_NoStaleState()
    var
        FixtureRun: Codeunit "Sub Fixture Run ori";
    begin
        FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", 'Scenario_AC02_NoStaleState', false);
    end;

    local procedure RunScenario_AC02_NoStaleState()
    begin
        Verify(1033, 2, true);
        Verify(1033, 1, false);
        Verify(1039, 2, true);
        Verify(1039, 1, false);
    end;

    /// <summary>Another app never receives the Subscription Billing step or next action.</summary>
    [Test]
    procedure Scenario_AC01_OtherAppIgnored()
    var
        FixtureRun: Codeunit "Sub Fixture Run ori";
    begin
        FixtureRun.Execute(Codeunit::"Sub 115 Status Tst ori", 'Scenario_AC01_OtherAppIgnored', false);
    end;

    local procedure RunScenario_AC01_OtherAppIgnored()
    var
        Response: JsonObject;
        ResponseText: Text;
    begin
        SetSetup(5);
        Response := Dispatch(1033, 'Bifrost Foundation');
        Response.WriteTo(ResponseText);
        Assert.AreEqual(0, StrPos(ResponseText, 'NUMBER-SERIES'), 'Another app must not get the setup step.');
        Assert.AreEqual(0, StrPos(ResponseText, 'Subscription.Contract.GetLines'), 'Foundation must not get this app next action.');
        Response := Dispatch(1039, 'Bifrost Foundation');
        Response.WriteTo(ResponseText);
        Assert.AreEqual(0, StrPos(ResponseText, 'NUMBER-SERIES'), 'Other app ID must be ignored in both languages.');
    end;

    local procedure Verify(LanguageId: Integer; Mode: Integer; ExpectedReady: Boolean)
    var
        Setup: Record "Subscription Contract Setup";
        Response: JsonObject;
        Result: JsonObject;
        Token: JsonToken;
        ResponseText: Text;
        ExpectedNext: Text;
        BeforeCount: Integer;
    begin
        // [GIVEN] Self-seeded CRONUS company setup; test isolation rolls back all fixture changes.
        SetSetup(Mode);
        BeforeCount := Setup.Count();
        // [WHEN] The public Dispatcher executes the detail request with the caller's language.
        Response := Dispatch(LanguageId, 'Bifrost Subscription Billing');
        Response.WriteTo(ResponseText);
        Assert.IsTrue(Response.Get('result', Token), ResponseText);
        Result := Token.AsObject();
        // [THEN] The app answers, matches its availability gate and gives one actionable setup step.
        Assert.AreEqual('app', TextOf(Result, 'statusSource'), ResponseText);
        Result.Get('ready', Token);
        Assert.AreEqual(ExpectedReady, Token.AsValue().AsBoolean(), ResponseText);
        Assert.AreEqual(BeforeCount, Setup.Count(), 'Status must never insert or delete setup.');
        Assert.IsTrue(Result.SelectToken('$.setupSteps[0].completed', Token), ResponseText);
        Assert.AreEqual(ExpectedReady, Token.AsValue().AsBoolean(), ResponseText);
        Result.Get('setupSteps', Token);
        Assert.AreEqual(1, Token.AsArray().Count(), 'Number-series alternatives form one minimum setup step.');
        Assert.IsTrue(Result.SelectToken('$.setupSteps[0].pageUrl', Token), ResponseText);
        Assert.IsTrue(StrPos(Token.AsValue().AsText(), 'page=' + Format(Page::"Service Contract Setup", 0, 9)) > 0, ResponseText);
        Result.Get('notes', Token);
        Assert.AreEqual(1, Token.AsArray().Count(), ResponseText);
        if ExpectedReady then begin
            ExpectedNext := 'Read the lines';
            if LanguageId = 1039 then
                ExpectedNext := 'Lestu línur';
            Assert.AreEqual('Subscription.Contract.GetLines', TextOf(Result, 'nextMessageType'), ResponseText);
        end else begin
            ExpectedNext := 'Open Subscription Contract Setup';
            if LanguageId = 1039 then
                ExpectedNext := 'Opnaðu uppsetningu áskriftarsamninga';
            Assert.IsFalse(Result.Contains('nextMessageType'), 'Never suggest a disabled operation.');
        end;
        Assert.IsTrue(TextOf(Result, 'nextStep').StartsWith(ExpectedNext), ResponseText);
        Assert.AreEqual(0, StrPos(ResponseText, 'Force'), 'Setup guidance never suggests Force.');
    end;

    local procedure SetSetup(Mode: Integer)
    var
        Setup: Record "Subscription Contract Setup";
    begin
        if Setup.Get() then
            Setup.Delete(false);
        if Mode = 0 then
            exit;
        Setup.Init();
        if Mode in [2, 5] then
            Setup."Subscription Header No." := 'BIFT-S115';
        if Mode in [3, 5] then
            Setup."Cust. Sub. Contract Nos." := 'BIFT-S115';
        if Mode in [4, 5] then
            Setup."Vend. Sub. Contract Nos." := 'BIFT-S115';
        Setup.Insert(false);
    end;

    local procedure Dispatch(LanguageId: Integer; AppName: Text[250]) Response: JsonObject
    var
        AppSetting: Record "NAV App Setting";
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        TestInfo: ModuleInfo;
        Dependency: ModuleDependencyInfo;
        HadSetting: Boolean;
        HttpWasAllowed: Boolean;
        ResponseContentType: Text[100];
        ResponseText: Text;
        TaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
    begin
        // Prevent anonymous catalogue/version HTTP during deterministic setup tests.
        NavApp.GetCurrentModuleInfo(TestInfo);
        foreach Dependency in TestInfo.Dependencies() do
            if Dependency.Name() = 'Bifrost Foundation' then begin
                HadSetting := AppSetting.Get(Dependency.Id());
                if HadSetting then begin
                    HttpWasAllowed := AppSetting."Allow HttpClient Requests";
                    AppSetting."Allow HttpClient Requests" := false;
                    AppSetting.Modify();
                end;
            end;
        RequestContent.AddText('{}');
        Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Help.Apps.Get", Enum::"Message Version ori"::"1.0", AppName,
            'BIFT-S115', 'application/json', RequestContent, TaskId, LanguageId, MessageId, ResponseContent, ResponseContentType, ResponseTime);
        if HadSetting then begin
            AppSetting."Allow HttpClient Requests" := HttpWasAllowed;
            AppSetting.Modify();
        end;
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), 'Dispatcher must return JSON.');
        Assert.AreEqual('Success', TextOf(Response, 'status'), ResponseText);
    end;

    local procedure TextOf(Value: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        Value.Get(Name, Token);
        exit(Token.AsValue().AsText());
    end;
    // #208: fault injection for codeunit "Sub Fixture Clean Tst ori". The setup is committed before the failure.
    local procedure FailAfterDispatch(FailAssertion: Boolean)
    var
        InjectedErr: Label 'Injected status fixture failure.', Locked = true;
    begin
        Verify(1033, 5, true);
        Commit();
        if FailAssertion then
            Assert.Fail(InjectedErr);
        Error(InjectedErr);
    end;

}
