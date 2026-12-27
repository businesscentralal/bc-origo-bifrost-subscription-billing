namespace Origo.Bifrost.SubscriptionBilling.Test;

using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Runs the contract paths of the four message types that call <c>Sub Contract Parts ori</c> under
/// the Bifrost full access set alone (#42), so a user who holds only "BIFROST Full ori" (extended by
/// "BIFROST SubBFull ori") can read their help without a permission error.
/// </summary>
codeunit 95771 "Sub Perm Full Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PermissionsMock: Codeunit "Permissions Mock";

    [Test]
    procedure Scenario_213AC03_FullSetOnly_ReadsDateRefusal()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        ErrorsToken: JsonToken;
        ErrorsText: Text;
        HasContract: Boolean;
    begin
        // [GIVEN] The restricted Bifrost role, including this app's permission extension.
        LowerPermissions.SetExactPermissionSet('BIFROST Full ori');
        // [WHEN] The caller reads the public message contract.
        HasContract := ContractMgt.GetContract(Enum::"Message Type ori"::"Subscription.Line.Create", Contract);
        LowerPermissions.SetOutsideO365Scope();
        Assert.IsTrue(HasContract, 'The contract must exist.');
        // [THEN] English-only help documents the date refusal and its recovery.
        Assert.IsTrue(Contract.Get('errors', ErrorsToken), 'Help must list errors.');
        ErrorsToken.WriteTo(ErrorsText);
        Assert.IsTrue(ErrorsText.Contains('PreconditionFailed'), ErrorsText);
        Assert.IsTrue(ErrorsText.Contains('subscriptionLineEndDate'), ErrorsText);
        Assert.IsTrue(ErrorsText.Contains('resolved subscription line start date'), ErrorsText);
        Assert.IsTrue(ErrorsText.Contains('No lines are created.'), ErrorsText);
    end;

    [Test]
    procedure Scenario_AC03_FullSetOnly_ReadsContractOfContractPartsTypes()
    begin
        // Issue #42, AC03 | Time: none | Risk: None
        // [GIVEN] The session holds only BIFROST Full ori
        Assert.IsTrue(PermissionsMock.IsStarted(), 'The test runner must enable permission mocking.');

        // [WHEN] The contracts of the four types that call Sub Contract Parts ori are built
        // [THEN] Each contract is built without a permission error
        AssertContract(Enum::"Message Type ori"::"Subscription.Analysis.Recalculate");
        AssertContract(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments");
        AssertContract(Enum::"Message Type ori"::"Subscription.Billing.CreateProposal");
        AssertContract(Enum::"Message Type ori"::"Subscription.Billing.PreviewDocuments");
    end;

    [Test]
    procedure Scenario_AC03_FullSetOnly_RunsImplementationChapters()
    var
        Impl: Codeunit "Sub Bil CrProposal Impl ori";
        Effect: JsonObject;
        Parameters: JsonArray;
        HasEffect: Boolean;
        HasParameters: Boolean;
    begin
        // Issue #42, AC03 edge case | Time: none | Risk: None
        // [GIVEN] The session holds only BIFROST Full ori
        Assert.IsTrue(PermissionsMock.IsStarted(), 'The test runner must enable permission mocking.');
        LowerPermissions.SetExactPermissionSet('BIFROST Full ori');

        // [WHEN] The implementation codeunit builds its chapters through Sub Contract Parts ori
        HasEffect := Impl.GetEffect(Effect);
        HasParameters := Impl.GetParameters(Parameters);
        LowerPermissions.SetOutsideO365Scope();

        // Assertion-library Execute permission is test infrastructure, not a product grant.
        Assert.IsTrue(HasEffect, 'GetEffect must answer.');
        Assert.IsTrue(HasParameters, 'GetParameters must answer.');

        // [THEN] The chapters carry content
        Assert.IsTrue(Effect.Contains('effect'), 'The effect chapter must be built.');
        Assert.IsTrue(Parameters.Count() > 0, 'The parameters chapter must be built.');
    end;

    /// <summary>#215 AC3: with the Bifrost role alone, the help of the three usage types tells what an error status and a skipped entry mean.</summary>
    [Test]
    procedure Scenario_215AC03_FullSetOnly_ReadsUsageErrorHelp()
    begin
        // [GIVEN] The session holds only BIFROST Full ori
        Assert.IsTrue(PermissionsMock.IsStarted(), 'The test runner must enable permission mocking.');

        // [THEN] The help says where the status and the reason come from, and no longer promises that Error is stored on a skip
        AssertContractSays(Enum::"Message Type ori"::"Subscription.Usage.ImportData", 'response', 'else of the first failed billing line');
        AssertContractSays(Enum::"Message Type ori"::"Subscription.Usage.Process", 'response', 'else of the first failed billing line');
        AssertContractSays(Enum::"Message Type ori"::"Subscription.Usage.ConnectSubscriptions", 'response', 'are what Microsoft recorded and can be blank');
        AssertContractSays(Enum::"Message Type ori"::"Subscription.Usage.ConnectSubscriptions", 'notes', 'both can stay blank after a skip');
    end;

    local procedure AssertContractSays(MessageType: Enum "Message Type ori"; Chapter: Text; ExpectedText: Text)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        ChapterToken: JsonToken;
        ChapterText: Text;
        HasContract: Boolean;
    begin
        LowerPermissions.SetExactPermissionSet('BIFROST Full ori');
        HasContract := ContractMgt.GetContract(MessageType, Contract);
        LowerPermissions.SetOutsideO365Scope();
        Assert.IsTrue(HasContract, 'The contract must be built.');
        Assert.IsTrue(Contract.Get(Chapter, ChapterToken), 'The chapter must exist: ' + Chapter);
        ChapterToken.WriteTo(ChapterText);
        Assert.IsTrue(ChapterText.Contains(ExpectedText), ChapterText);
    end;

    local procedure AssertContract(MessageType: Enum "Message Type ori")
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        HasContract: Boolean;
    begin
        // Reapply the exact role for every call, including after the preceding assertions.
        LowerPermissions.SetExactPermissionSet('BIFROST Full ori');
        HasContract := ContractMgt.GetContract(MessageType, Contract);
        LowerPermissions.SetOutsideO365Scope();
        Assert.IsTrue(HasContract, 'The contract must be built.');
        Assert.IsTrue(Contract.Contains('effect'), 'The contract must carry the effect chapter.');
    end;

    /// <summary>#216 AC5: a restricted full-role caller can read every audited help contract in both languages.</summary>
    [Test]
    procedure Scenario_216_FullSetOnly_AllContracts_BothLanguages()
    var
        MessageType: Enum "Message Type ori";
        Names: List of [Text];
        Ordinals: List of [Integer];
        Index: Integer;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        Names := MessageType.Names();
        Ordinals := MessageType.Ordinals();
        for Index := 1 to Names.Count() do
            if Names.Get(Index).StartsWith('Subscription.') then begin
                GlobalLanguage(1033);
                AssertContract(Enum::"Message Type ori".FromInteger(Ordinals.Get(Index)));
                GlobalLanguage(1039);
                AssertContract(Enum::"Message Type ori".FromInteger(Ordinals.Get(Index)));
            end;
        GlobalLanguage(PreviousLanguage);
    end;
}
