namespace Origo.Bifrost.SubscriptionBilling.Test;

using System.TestLibraries.Utilities;

/// <summary>
/// Execute rights on the test codeunits of issue #218, so the reduced session is stopped by the product and not by the
/// test app. It grants no table and no codeunit of Bifrost Subscription Billing, and is never installed as a product role.
/// </summary>
permissionset 95739 "Sub Perm Refusal ori"
{
    Access = Internal;
    Assignable = false;
    Caption = 'Subscription refusal tests', Locked = true;

    Permissions =
        codeunit "Library Assert" = X,
        codeunit "Sub Bifrost Refusal Tst ori" = X,
        codeunit "Sub Perm Refusal Tst ori" = X,
        codeunit "Sub Test Lib ori" = X;
}
