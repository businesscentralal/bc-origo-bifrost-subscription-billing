namespace Origo.Bifrost.SubscriptionBilling;

using Origo.Bifrost;
using System.Security.AccessControl;
using System.Security.User;

/// <summary>Guides administrators through Subscription Billing operations and access.</summary>
page 10035035 "SubBil Setup Wizard ori"
{
    PageType = NavigatePage;
    Extensible = false;
    ApplicationArea = All;
    InsertAllowed = false;
    DeleteAllowed = false;
    ContextSensitiveHelpPage = 'subscription-billing-setup';
    Caption = 'Set up Bifrost Subscription Billing', Comment = 'is-IS=Setja upp Bifröst áskriftareikningagerð';

    layout
    {
        area(Content)
        {
            group(Welcome)
            {
                Visible = CurrentStep = 1;
                Caption = 'Welcome', Comment = 'is-IS=Velkomin';
                InstructionalText = 'Bifrost Subscription Billing adds contracts and their lines, billing from proposal to posting, usage billing, price updates, renewals, deferrals, contract analysis and subscription migration to the Subscription domain in Bifrost.', Comment = 'is-IS=Bifröst áskriftareikningagerð bætir samningum og línum þeirra, reikningagerð frá tillögu til bókunar, notkunarreikningagerð, verðuppfærslum, endurnýjunum, frestunum, samningagreiningu og flutningi áskrifta við Subscription-sviðið í Bifröst.';
                group(AccessContext)
                {
                    ShowCaption = false;
                    InstructionalText = 'AI assistants and other systems use these operations through Bifrost as the signed-in user and within that user''s permissions. See the installed operations on the Bifrost Message Types page or open the app documentation.', Comment = 'is-IS=Gervigreindaraðstoð og önnur kerfi nota þessar aðgerðir í gegnum Bifröst sem innskráður notandi og innan heimilda hans. Skoðaðu uppsettar aðgerðir á síðunni Skilaboðategundir Bifröst eða opnaðu skjölun forritsins.';
                }
                group(CompanyAvailability)
                {
                    ShowCaption = false;
                    InstructionalText = 'Subscription Billing operations appear in this company only when Subscription Contract Setup has at least one of Subscription Nos. (Subscription Header No.), Customer Subscription Contract Nos. or Vendor Subscription Contract Nos. set. Clearing all three hides them on the next call, with no restart. Posting still needs BIFROST SubPost ori.', Comment = 'is-IS=Aðgerðir áskriftareikningagerðar birtast í þessu fyrirtæki aðeins þegar uppsetning áskriftarsamninga hefur að minnsta kosti eitt af Subscription Nos. (Subscription Header No.), Customer Subscription Contract Nos. eða Vendor Subscription Contract Nos. skráð. Ef öll þrjú eru auð hverfa þær við næsta kall, án endurræsingar. Bókun þarf áfram BIFROST SubPost ori.';
                }
            }
            group(Access)
            {
                Visible = CurrentStep = 2;
                Caption = 'Access', Comment = 'is-IS=Aðgangur';
                InstructionalText = 'Users also need Foundation''s Bifrost permission sets. Assign permission sets to users or through an Entra security group. This wizard does not assign permissions.', Comment = 'is-IS=Notendur þurfa einnig Bifröst heimildasamstæður Foundation. Úthlutaðu heimildasamstæðum til notenda eða með Entra-öryggishópi. Þessi leiðsögn úthlutar ekki heimildum.';
                group(OperationsAccess)
                {
                    Caption = 'BIFROST SubBil ori', Comment = 'is-IS=BIFROST SubBil ori';
                    InstructionalText = 'Allows Subscription Billing operations within the user''s existing access to subscription and contract data.', Comment = 'is-IS=Leyfir áskriftarreikningaaðgerðir innan núverandi aðgangs notandans að áskriftar- og samningsgögnum.';
                }
                group(PostingAccess)
                {
                    Caption = 'BIFROST SubPost ori', Comment = 'is-IS=BIFROST SubPost ori';
                    InstructionalText = 'Allows posting subscription billing documents, also while creating them, and releasing deferrals. Assign it separately to users who should post.', Comment = 'is-IS=Leyfir bókun áskriftarreikningsskjala, líka um leið og þau eru stofnuð, og losun frestana. Úthlutaðu henni sérstaklega til notenda sem eiga að bóka.';
                }
            }
            group(FinishSummary)
            {
                Visible = CurrentStep = 3;
                Caption = 'Finish setup', Comment = 'is-IS=Ljúka uppsetningu';
                InstructionalText = 'Review the summary. Finish marks this assisted setup complete. You can repeat the wizard later.', Comment = 'is-IS=Farðu yfir samantektina. Ljúka merkir þessari leiðsögn um uppsetningu lokið. Þú getur endurtekið leiðsögnina síðar.';
                field(OperationsSummary; DoneTxt)
                {
                    Caption = 'Operations reviewed', Comment = 'is-IS=Aðgerðir skoðaðar';
                    ToolTip = 'Shows that the introduction to subscription operations has been reviewed.', Comment = 'is-IS=Sýnir að kynning á áskriftaraðgerðum hafi verið skoðuð.';
                    Editable = false;
                }
                field(AccessSummary; DoneTxt)
                {
                    Caption = 'Access guidance reviewed', Comment = 'is-IS=Aðgangsleiðbeiningar skoðaðar';
                    ToolTip = 'Shows that the permission-set guidance has been reviewed; no permissions were assigned.', Comment = 'is-IS=Sýnir að leiðbeiningar um heimildasamstæður hafi verið skoðaðar; engum heimildum var úthlutað.';
                    Editable = false;
                }
            }
        }
    }
    actions
    {
        area(Processing)
        {
            action(Back)
            {
                InFooterBar = true;
                Enabled = CurrentStep > 1;
                Caption = 'Back', Comment = 'is-IS=Til baka';
                ToolTip = 'Return to the previous step.', Comment = 'is-IS=Farðu aftur í fyrra skref.';
                Image = PreviousRecord;
                trigger OnAction()
                begin
                    CurrentStep := WizardMgt.NextStep(CurrentStep, false);
                end;
            }
            action(Next)
            {
                InFooterBar = true;
                Visible = CurrentStep < 3;
                Caption = 'Next', Comment = 'is-IS=Áfram';
                ToolTip = 'Continue to the next step.', Comment = 'is-IS=Haltu áfram í næsta skref.';
                Image = NextRecord;
                trigger OnAction()
                begin
                    CurrentStep := WizardMgt.NextStep(CurrentStep, true);
                end;
            }
            action(FinishSetup)
            {
                InFooterBar = true;
                Visible = CurrentStep = 3;
                Caption = 'Finish', Comment = 'is-IS=Ljúka';
                ToolTip = 'Mark this assisted setup complete and close the wizard.', Comment = 'is-IS=Merktu þessari leiðsögn um uppsetningu lokið og lokaðu henni.';
                Image = Approve;
                trigger OnAction()
                begin
                    WizardMgt.Finish();
                    CurrPage.Close();
                end;
            }
            action(ShowOperations)
            {
                InFooterBar = true;
                Visible = CurrentStep = 1;
                Caption = 'Show operations', Comment = 'is-IS=Sýna aðgerðir';
                ToolTip = 'Open Bifrost Message Types to see installed operations.', Comment = 'is-IS=Opnaðu Skilaboðategundir Bifröst til að sjá uppsettar aðgerðir.';
                Image = List;
                trigger OnAction()
                begin
                    Page.RunModal(Page::"SubBil Operations ori");
                end;
            }
            action(Documentation)
            {
                InFooterBar = true;
                Visible = CurrentStep = 1;
                Caption = 'Documentation', Comment = 'is-IS=Skjölun';
                ToolTip = 'Open the Subscription Billing documentation.', Comment = 'is-IS=Opnaðu skjölun áskriftareikningagerðar.';
                Image = Help;
                trigger OnAction()
                begin
                    Hyperlink('https://docs.bifrost.origo.is/en-us/subscription-billing/');
                end;
            }
            action(OpenUsers)
            {
                InFooterBar = true;
                Visible = CurrentStep = 2;
                Caption = 'Open Users', Comment = 'is-IS=Opna notendur';
                ToolTip = 'Open Users to review and assign access.', Comment = 'is-IS=Opnaðu Notendur til að skoða og úthluta aðgangi.';
                Image = Users;
                RunObject = page Users;
            }
            action(OpenPermissionSets)
            {
                InFooterBar = true;
                Visible = CurrentStep = 2;
                Caption = 'Open Permission Sets', Comment = 'is-IS=Opna heimildasamstæður';
                ToolTip = 'Open the standard Permission Sets page.', Comment = 'is-IS=Opnaðu stöðluðu síðuna Heimildasamstæður.';
                Image = Permission;
                RunObject = page "Permission Sets";
            }
        }
    }
    trigger OnOpenPage()
    begin
        CurrentStep := 1;
    end;

    var
        WizardMgt: Codeunit "SubBil Wizard Mgt ori";
        CurrentStep: Integer;
        DoneTxt: Label 'Done', Comment = 'is-IS=Lokið';
}
