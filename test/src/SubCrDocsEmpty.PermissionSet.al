namespace Origo.Bifrost.SubscriptionBilling.Test;

using System.TestLibraries.Utilities;

/// <summary>
/// Execute rights on the test codeunits of issue #221, so the reduced session is stopped by the product and not by the
/// test app. It grants no table and is never installed as a product role.
/// </summary>
permissionset 95746 "Sub CrDocs Empty ori"
{
    Access = Internal;
    Assignable = false;
    Caption = 'Subscription empty run tests', Locked = true;

    Permissions =
        codeunit "Library Assert" = X,
        codeunit "Sub CrDocs Empty Tst ori" = X,
        codeunit "Sub Test Lib ori" = X;
}
