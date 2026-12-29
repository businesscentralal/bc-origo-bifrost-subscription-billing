namespace Origo.Bifrost.SubscriptionBilling;

using Origo.Bifrost;

/// <summary>
/// Extends the Bifrost read-only permission set with the shared Subscription Billing helper.
/// Every Subscription Billing message type either writes or runs a preview inside a transaction,
/// so none of them are granted here on purpose.
/// This set does not grant the message types that change data, but it does not block them either.
/// A user who also has a set that grants execute on all codeunits (Microsoft's D365 sets such as
/// D365 BUS FULL ACCESS, or "BIFROST API ori") can run them, on data the user has rights to change
/// in Business Central. Posting (Subscription.Billing.PostDocuments, Subscription.Billing.CreateDocuments with
/// postDocuments = true and Subscription.Deferral.Release) still needs "BIFROST SubPost ori". To stop a user, add the message types to Disabled Message Types on the
/// user's Bifrost group.
/// </summary>
permissionsetextension 10035064 "BIFROST SubBRead ori" extends "BIFROST Read ori"
{
    Permissions =
        page "SubBil Setup Wizard ori" = X,
        page "SubBil Operations ori" = X,
        codeunit "Sub App Status ori" = X,
        codeunit "SubBil Wizard Mgt ori" = X,
        codeunit "SubBil Wizard Reg. ori" = X,
        codeunit "Sub Helper ori" = X,
        codeunit "Sub Posting Context ori" = X;
}
