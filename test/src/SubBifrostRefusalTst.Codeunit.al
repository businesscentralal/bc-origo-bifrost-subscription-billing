namespace Origo.Bifrost.SubscriptionBilling.Test;

/// <summary>
/// Issue #218, case B: each of the 31 types refuses a caller who has Microsoft's Subscription Billing role but only the
/// Bifrost read set. The calls go through the public dispatcher, with the fixtures and checks of codeunit 95738.
/// Business Central checks execute on a codeunit only at its first use in a session. This codeunit therefore has the lowest
/// number of all test codeunits, so it runs first; run it alone or first. After a test that used the handlers it would fail,
/// never pass by mistake.
/// </summary>
codeunit 95701 "Sub Bifrost Refusal Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        RefusalTst: Codeunit "Sub Perm Refusal Tst ori";

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_218AC01_WithoutBifrost_Billing()
    begin
        RefusalTst.CheckBifrostRefusals(RefusalTst.BillingTypes());
    end;

    [Test]
    procedure Scenario_218AC01_WithoutBifrost_CustomerContract()
    begin
        RefusalTst.CheckBifrostRefusals(RefusalTst.CustomerContractTypes());
    end;

    [Test]
    procedure Scenario_218AC01_WithoutBifrost_VendorContract()
    begin
        RefusalTst.CheckBifrostRefusals(RefusalTst.VendorContractTypes());
    end;

    [Test]
    procedure Scenario_218AC01_WithoutBifrost_Usage()
    begin
        RefusalTst.CheckBifrostRefusals(RefusalTst.UsageTypes());
    end;

    [Test]
    procedure Scenario_218AC01_WithoutBifrost_PriceUpdateAndRenewal()
    begin
        RefusalTst.CheckBifrostRefusals(RefusalTst.PriceUpdateAndRenewalTypes());
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_218AC01_WithoutBifrost_LineImportDeferralAnalysis()
    begin
        RefusalTst.CheckBifrostRefusals(RefusalTst.LineImportDeferralAnalysisTypes());
    end;

    /// <summary>Accepts the message Microsoft shows after the fixture created billing documents.</summary>
    /// <param name="Message">The message text.</param>
    [MessageHandler]
    procedure DocumentsCreatedMessageHandler(Message: Text[1024])
    begin
    end;
}
