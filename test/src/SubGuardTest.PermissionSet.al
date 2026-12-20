namespace Origo.Bifrost.SubscriptionBilling.Test;

/// <summary>Grants execution of the #169 regression codeunit when running the test app.</summary>
permissionset 95767 "Sub Guard Test ori"
{
    Assignable = true;
    Caption = 'Subscription guard tests', Locked = true;

    Permissions = codeunit "Sub RemoveLine Guard Tst ori" = X;
}
