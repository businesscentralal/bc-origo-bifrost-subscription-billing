namespace Origo.Bifrost.SubscriptionBilling.Test;

/// <summary>Execute grant for the issue 149 test codeunit; never installed as a product role.</summary>
permissionset 95791 "Sub 149 Test ori"
{
    Assignable = false;
    Permissions = codeunit "Sub 149 Guard Tst ori" = X;
}
