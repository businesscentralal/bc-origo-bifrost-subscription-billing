namespace Origo.Bifrost.SubscriptionBilling.Test;

using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.Diagnostics;
using System.TestLibraries.Utilities;

/// <summary>
/// The caller of the tests of issue #228: Foundation's full role without the set this app adds to it, one unrelated
/// table, indirect read of the Change Log setup and execute on codeunits. It grants nothing of Bifrost Subscription Billing and is never a product role.
/// </summary>
permissionset 95799 "Sub Guard Rights ori"
{
    Access = Internal;
    Assignable = false;
    Caption = 'Subscription guard rights tests', Locked = true;

    IncludedPermissionSets = "BIFROST Full ori";
    ExcludedPermissionSets = "BIFROST SubBil ori";
    Permissions =
        tabledata "Sub MCP Fixture ori" = RIMD,
        table "Sub MCP Fixture ori" = X,
        tabledata "Change Log Setup" = r,
        tabledata "Change Log Setup (Table)" = r,
        tabledata "Change Log Setup (Field)" = r,
        codeunit * = X;
}
