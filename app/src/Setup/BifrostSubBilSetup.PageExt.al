namespace Origo.Bifrost.SubscriptionBilling;

using Origo.Bifrost;

/// <summary>Opens the Subscription Billing setup wizard from the Bifröst Related menu.</summary>
pageextension 10035089 "Bifrost SubBil Setup ori" extends "Bifrost ori"
{
    actions
    {
        addafter(BifrostSetup)
        {
            action(SubBilSetup)
            {
                ApplicationArea = All;
                Caption = 'Set up Subscription Billing', Comment = 'is-IS=Setja upp áskriftareikningagerð';
                ToolTip = 'Open the setup guide for Bifrost Subscription Billing.', Comment = 'is-IS=Opna uppsetningarleiðbeiningar fyrir Bifröst áskriftareikningagerð.';
                Image = Setup;
                RunObject = page "SubBil Setup Wizard ori";
            }
        }
    }
}
