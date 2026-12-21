namespace Origo.Bifrost.SubscriptionBilling.Test;

/// <summary>Execute grant for the issue 166 test codeunit; never installed as a product role.</summary>
permissionset 95765 "Sub 166 Test ori"
{
    Assignable = false;
    Permissions = codeunit "Sub 166 Guard Tst ori" = X;
}
