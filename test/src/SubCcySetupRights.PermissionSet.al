namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.CRM.Contact;
using Microsoft.Finance.Currency;
using Microsoft.Finance.Dimension;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.Diagnostics;

/// <summary>
/// The caller of the restricted tests of issue #233: Foundation's full role without the set this app adds to it, indirect
/// read of the Change Log setup, read of the finance tables a currency is validated with, and execute on codeunits.
/// The tests add Microsoft's Subscription Billing role to this one. This set grants nothing of Bifrost Subscription
/// Billing and is never a product role.
/// </summary>
permissionset 95752 "Sub Ccy Setup ori"
{
    Access = Internal;
    Assignable = false;
    Caption = 'Subscription currency setup tests', Locked = true;

    IncludedPermissionSets = "BIFROST Full ori";
    ExcludedPermissionSets = "BIFROST SubBil ori";
    Permissions =
        tabledata Contact = R,
        tabledata Currency = R,
        tabledata "Currency Exchange Rate" = R,
        tabledata Customer = R,
        tabledata "Default Dimension" = R,
        tabledata "Dimension Set Entry" = R,
        tabledata "Dimension Value" = R,
        tabledata "General Ledger Setup" = R,
        tabledata Vendor = R,
        tabledata "Change Log Setup" = r,
        tabledata "Change Log Setup (Table)" = r,
        tabledata "Change Log Setup (Field)" = r,
        codeunit * = X;
}
