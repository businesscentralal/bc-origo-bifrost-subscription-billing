namespace Origo.Bifrost.SubscriptionBilling.Test;

/// <summary>Execute grant for the issue 150 test codeunit; never installed as a product role.</summary>
permissionset 95751 "Sub 150 Test ori"
{
    Assignable = false;
    Permissions = codeunit "Sub 150 Guard Tst ori" = X;
}
