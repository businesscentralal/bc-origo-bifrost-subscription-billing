namespace Origo.Bifrost.SubscriptionBilling.Test;

/// <summary>Grants execution of the #147 regression codeunit when running the test app.</summary>
permissionset 95796 "Sub FCY Guard ori"
{
    Assignable = true;
    Caption = 'Subscription UpdateExchangeRates guard tests', Locked = true;

    Permissions = codeunit "Sub UpdFCY Guard Tst ori" = X;
}
