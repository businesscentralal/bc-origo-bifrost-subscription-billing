namespace Origo.Bifrost.SubscriptionBilling;

using Origo.Bifrost;

/// <summary>
/// The events this app reports to whoever listens to Bifrost Foundation's event contract (issue #210).
/// Both are reported only after a billing run of customer contracts, see "Sub Billing Events ori".
/// </summary>
enumextension 10035059 "Sub Event Type ori" extends "Bifrost Event Type ori"
{
    value(10035035; "Contract Invoice Created")
    {
        Caption = 'Contract Invoice Created', Comment = 'is-IS=Samningsreikningur stofnaður';
        Implementation = "Bifrost Event ori" = "Sub Inv Created Event ori";
    }
    value(10035036; "Contract Billing Finished")
    {
        Caption = 'Contract Billing Finished', Comment = 'is-IS=Reikningagerð samninga lokið';
        Implementation = "Bifrost Event ori" = "Sub Bill Finished Event ori";
    }
}
