namespace Origo.Bifrost.SubscriptionBilling.Test;

/// <summary>Grants execution of the #158 restricted-caller regression codeunit when running the test app.</summary>
permissionset 95759 "Sub CrQuoteGd ori"
{
    Assignable = true;
    Caption = 'Subscription CreateQuote guard tests', Locked = true;

    Permissions = codeunit "Sub CrQuote Guard Tst ori" = X;
}
