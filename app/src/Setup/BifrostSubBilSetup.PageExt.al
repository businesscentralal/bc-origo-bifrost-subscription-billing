namespace Origo.Bifrost.SubscriptionBilling;

using Origo.Bifrost;

/// <summary>Opens the Subscription Billing setup wizard from the Bifröst Related menu and the Setup group of the menu bar.</summary>
pageextension 10035089 "Bifrost SubBil Setup ori" extends "Bifrost ori"
{
    actions
    {
        addafter(BifrostSetup)
        {
            action(SubBilSetup)
            {
                ApplicationArea = All;
                Caption = 'Subscription Billing Setup', Comment = 'is-IS=Uppsetning áskriftareikningagerðar';
                ToolTip = 'Open the setup guide for Bifrost Subscription Billing.', Comment = 'is-IS=Opna uppsetningarleiðbeiningar fyrir Bifröst áskriftareikningagerð.';
                Image = Setup;
                RunObject = page "SubBil Setup Wizard ori";
            }
        }
        addlast(Category_Setup)
        {
            actionref(SubBilSetup_Promoted; SubBilSetup)
            {
            }
        }
    }
}
