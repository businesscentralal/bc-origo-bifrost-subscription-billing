namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;

/// <summary>Reports this company's Subscription Billing readiness to Help.Apps.Get without changing setup.</summary>
codeunit 10035090 "Sub App Status ori"
{
    Access = Internal;
    InherentPermissions = X;
    InherentEntitlements = X;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Help Apps Events ori", OnGetAppStatus, '', false, false)]
    local procedure GetAppStatus(AppId: Guid; Detail: Boolean; var AppStatus: Codeunit "Help App Status ori")
    var
        Configured: Codeunit "Sub Configured ori";
        AppInfo: ModuleInfo;
        Ready: Boolean;
        SeriesStepTxt: Label 'Set up Subscription Billing number series', Comment = 'is-IS=Settu upp númeraraðir áskriftareikningagerðar';
        SetupNextTxt: Label 'Open Subscription Contract Setup and set at least one subscription, customer contract or vendor contract number series.', Comment = 'is-IS=Opnaðu uppsetningu áskriftarsamninga og skráðu að minnsta kosti eina númeraröð fyrir áskriftir, viðskiptamannasamninga eða lánardrottnasamninga.';
        ReadNextTxt: Label 'Read the lines of a customer subscription contract with Subscription.Contract.GetLines.', Comment = 'is-IS=Lestu línur áskriftarsamnings viðskiptamanns með Subscription.Contract.GetLines.';
        ScopeNoteTxt: Label 'Readiness follows the number-series setup in this company. Each operation still checks its own input and permissions; posting also needs BIFROST SubPost ori.', Comment = 'is-IS=Tilbúin staða miðast við uppsetningu númeraraða í þessu fyrirtæki. Hver aðgerð athugar áfram eigin inntaksgögn og heimildir; bókun þarf einnig BIFROST SubPost ori.';
    begin
        NavApp.GetCurrentModuleInfo(AppInfo);
        if AppId <> AppInfo.Id() then
            exit;

        Ready := Configured.IsConfigured();
        AppStatus.SetReady(Ready);
        if Detail then begin
            AppStatus.AddStep('NUMBER-SERIES', SeriesStepTxt, Ready);
            AppStatus.SetStepAction('NUMBER-SERIES', '', Page::"Service Contract Setup", SetupNextTxt);
            AppStatus.AddNote(ScopeNoteTxt);
        end;
        if Ready then
            AppStatus.SetNextStep(ReadNextTxt, 'Subscription.Contract.GetLines', 0)
        else
            AppStatus.SetNextStep(SetupNextTxt, '', Page::"Service Contract Setup");
    end;
}
