namespace Origo.Bifrost.SubscriptionBilling.Test;

/// <summary>The states of Foundation's setup mode for the test source (#233).</summary>
enum 95753 "Sub Setup Mode State ori"
{
    Extensible = false;

    /// <summary>No window; the source has an ordinary approval.</summary>
    value(0; Off)
    {
        Caption = 'Off', Locked = true;
    }
    /// <summary>An open window and a source approved in it.</summary>
    value(1; Active)
    {
        Caption = 'Active', Locked = true;
    }
    /// <summary>A window that has ended and a source approved in it.</summary>
    value(2; Expired)
    {
        Caption = 'Expired', Locked = true;
    }
    /// <summary>An open window and a source approved only before it.</summary>
    value(3; ApprovedBefore)
    {
        Caption = 'Approved before', Locked = true;
    }
}
