namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;

/// <summary>
/// Contract tests over every Subscription Billing message type. They assert the registration
/// itself: that each type resolves to an implementation, describes itself, and answers
/// Help.Implementation.Get with contract chapters. These are the guarantees the Bifrost
/// discovery surface depends on, and they hold without subscription contracts in the company.
/// The enabled check seeds one number series, because an unconfigured company hides the types (#98).
/// </summary>
codeunit 95745 "Sub Msg Type Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        FirstTypeOrdinal: Integer;
        LastTypeOrdinal: Integer;
        ShouldBeEnabledTxt: Label '%1 should be enabled.', Locked = true;
        MustDescribeItselfTxt: Label '%1 must describe itself.', Locked = true;
        NeedsUsableDescriptionTxt: Label '%1 needs a description a caller can act on.', Locked = true;
        ShouldBeInboundTxt: Label '%1 should be an inbound message type.', Locked = true;
        NeedsDedicatedKeywordsTxt: Label '%1 must have dedicated keywords.', Locked = true;
        NeedsSelectionDescriptionTxt: Label '%1 must have a dedicated selection description.', Locked = true;
        NeedsOverviewChapterTxt: Label '%1 must have an overview chapter.', Locked = true;
        NeedsNotesChapterTxt: Label '%1 must have a notes chapter.', Locked = true;
        NeedsEnvelopeChapterTxt: Label '%1 needs an envelope chapter.', Locked = true;
        NeedsParametersChapterTxt: Label '%1 needs a parameters chapter.', Locked = true;
        NeedsResponseChapterTxt: Label '%1 needs a response chapter.', Locked = true;
        NeedsErrorsChapterTxt: Label '%1 needs an errors chapter.', Locked = true;
        NeedsEffectChapterTxt: Label '%1 needs an effect chapter.', Locked = true;

    trigger OnRun()
    begin
        FirstTypeOrdinal := 10035036;
        LastTypeOrdinal := 10035090;
    end;

    [Test]
    procedure AllTypes_AreRegistered_WithAnImplementation()
    var
        MessageType: Enum "Message Type ori";
        Ordinal: Integer;
        FoundCount: Integer;
    begin
        // [GIVEN] The Subscription Billing object range
        Initialize();

        // [WHEN] Every ordinal in the range is resolved to an enum value
        foreach Ordinal in Enum::"Message Type ori".Ordinals() do
            if IsSubscriptionBillingType(Ordinal) then begin
                MessageType := Enum::"Message Type ori".FromInteger(Ordinal);
                Assert.AreNotEqual('', Format(MessageType), 'Every registered type must have a name.');
                FoundCount += 1;
            end;

        // [THEN] All 33 message types are registered
        Assert.AreEqual(33, FoundCount, 'All Subscription Billing message types should be registered on the Bifrost enum.');
    end;

    [Test]
    procedure AllTypes_AreEnabled()
    var
        MessageTypeInterface: Interface "Msg Interface ori";
        MessageType: Enum "Message Type ori";
        Ordinal: Integer;
    begin
        // [GIVEN] The registered types in a company with at least one Subscription Billing number series
        Initialize();
        EnsureConfiguredForDiscovery();

        foreach Ordinal in Enum::"Message Type ori".Ordinals() do
            if IsSubscriptionBillingType(Ordinal) then begin
                MessageType := Enum::"Message Type ori".FromInteger(Ordinal);

                // [WHEN] The implementation is asked whether it is enabled
                MessageTypeInterface := MessageType;

                // [THEN] It is enabled. An unconfigured company is covered by Sub Configured Tst ori.
                Assert.IsTrue(MessageTypeInterface.IsEnabled(), StrSubstNo(ShouldBeEnabledTxt, Format(MessageType)));
            end;
    end;

    [Test]
    procedure AllTypes_HaveADescription()
    var
        MessageTypeInterface: Interface "Msg Interface ori";
        MessageType: Enum "Message Type ori";
        Ordinal: Integer;
        DescriptionText: Text;
    begin
        // [GIVEN] The registered Subscription Billing message types
        Initialize();

        foreach Ordinal in Enum::"Message Type ori".Ordinals() do
            if IsSubscriptionBillingType(Ordinal) then begin
                MessageType := Enum::"Message Type ori".FromInteger(Ordinal);
                MessageTypeInterface := MessageType;

                // [WHEN] The description is read
                DescriptionText := MessageTypeInterface.GetDescription();

                // [THEN] It is a real sentence, which is what discovery ranks on
                Assert.AreNotEqual('', DescriptionText, StrSubstNo(MustDescribeItselfTxt, Format(MessageType)));
                Assert.IsTrue(StrLen(DescriptionText) > 20, StrSubstNo(NeedsUsableDescriptionTxt, Format(MessageType)));
            end;
    end;

    [Test]
    procedure AllTypes_AreInbound()
    var
        MessageTypeInterface: Interface "Msg Interface ori";
        MessageType: Enum "Message Type ori";
        Ordinal: Integer;
    begin
        // [GIVEN] The registered Subscription Billing message types
        Initialize();

        foreach Ordinal in Enum::"Message Type ori".Ordinals() do
            if IsSubscriptionBillingType(Ordinal) then begin
                MessageType := Enum::"Message Type ori".FromInteger(Ordinal);
                MessageTypeInterface := MessageType;

                // [WHEN] The direction is read
                // [THEN] Every Subscription Billing type is driven from outside Business Central
                Assert.AreEqual(
                    MessageTypeInterface.GetMessageDirection(),
                    Enum::"Msg Direction ori"::Inbound,
                    StrSubstNo(ShouldBeInboundTxt, Format(MessageType)));
            end;
    end;

    [Test]
    procedure AllTypes_HaveDistinctDiscoveryText()
    var
        MessageTypeInterface: Interface "Msg Interface ori";
        DiscoveryInterface: Interface "Msg Discovery ori";
        MessageType: Enum "Message Type ori";
        Ordinal: Integer;
        DescriptionText: Text;
        KeywordsText: Text;
        SelectionText: Text;
    begin
        // [GIVEN] The registered Subscription Billing message types
        Initialize();

        foreach Ordinal in Enum::"Message Type ori".Ordinals() do
            if IsSubscriptionBillingType(Ordinal) then begin
                MessageType := Enum::"Message Type ori".FromInteger(Ordinal);
                MessageTypeInterface := MessageType;
                DiscoveryInterface := MessageType;
                DescriptionText := MessageTypeInterface.GetDescription();
                KeywordsText := DiscoveryInterface.GetKeywords();
                SelectionText := DiscoveryInterface.GetSelectionDescription();

                // [THEN] Discovery provides dedicated text rather than reusing the description
                Assert.AreNotEqual(DescriptionText, KeywordsText, StrSubstNo(NeedsDedicatedKeywordsTxt, Format(MessageType)));
                Assert.AreNotEqual(DescriptionText, SelectionText, StrSubstNo(NeedsSelectionDescriptionTxt, Format(MessageType)));
            end;
    end;

    [Test]
    procedure AllTypes_HaveAnOverviewAndNotes()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        Ordinal: Integer;
    begin
        // [GIVEN] The registered Subscription Billing message types
        Initialize();

        foreach Ordinal in Enum::"Message Type ori".Ordinals() do
            if IsSubscriptionBillingType(Ordinal) then begin
                MessageType := Enum::"Message Type ori".FromInteger(Ordinal);

                // [WHEN] The contract is read, which is what Help.Implementation.Get returns
                ContractMgt.GetContract(MessageType, Contract);

                // [THEN] It explains the type in text, which is where the old help's prose now lives
                Assert.AreNotEqual('', ReadChapterText(Contract, 'overview'), StrSubstNo(NeedsOverviewChapterTxt, Format(MessageType)));
                Assert.AreNotEqual('', ReadChapterText(Contract, 'notes'), StrSubstNo(NeedsNotesChapterTxt, Format(MessageType)));
            end;
    end;

    [Test]
    procedure AllTypes_ContractDocumentsTheRequestAndResponse()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        Ordinal: Integer;
    begin
        // [GIVEN] The registered Subscription Billing message types
        Initialize();

        foreach Ordinal in Enum::"Message Type ori".Ordinals() do
            if IsSubscriptionBillingType(Ordinal) then begin
                MessageType := Enum::"Message Type ori".FromInteger(Ordinal);

                // [WHEN] The contract is read
                ContractMgt.GetContract(MessageType, Contract);

                // [THEN] It carries the chapters a caller needs to build a request and read the answer
                Assert.IsTrue(Contract.Contains('envelope'), StrSubstNo(NeedsEnvelopeChapterTxt, Format(MessageType)));
                Assert.IsTrue(Contract.Contains('parameters'), StrSubstNo(NeedsParametersChapterTxt, Format(MessageType)));
                Assert.IsTrue(Contract.Contains('response'), StrSubstNo(NeedsResponseChapterTxt, Format(MessageType)));
                Assert.IsTrue(Contract.Contains('errors'), StrSubstNo(NeedsErrorsChapterTxt, Format(MessageType)));
                Assert.IsTrue(Contract.Contains('effect'), StrSubstNo(NeedsEffectChapterTxt, Format(MessageType)));
            end;
    end;

    local procedure Initialize()
    begin
        FirstTypeOrdinal := 10035036;
        LastTypeOrdinal := 10035090;
    end;

    local procedure EnsureConfiguredForDiscovery()
    var
        Setup: Record "Subscription Contract Setup";
    begin
        if not Setup.Get() then begin
            Setup.Init();
            Setup.Insert(false);
        end;
        if (Setup."Subscription Header No." = '') and (Setup."Cust. Sub. Contract Nos." = '') and (Setup."Vend. Sub. Contract Nos." = '') then begin
            Setup."Cust. Sub. Contract Nos." := 'SB98';
            Setup.Modify(false);
        end;
    end;

    local procedure IsSubscriptionBillingType(Ordinal: Integer): Boolean
    begin
        // The app id range 10035035-10035090; the enum extension itself is 10035035.
        exit((Ordinal >= FirstTypeOrdinal) and (Ordinal <= LastTypeOrdinal));
    end;

    local procedure ReadChapterText(Contract: JsonObject; ChapterKey: Text): Text
    var
        Token: JsonToken;
    begin
        if not Contract.Get(ChapterKey, Token) then
            exit('');
        exit(Token.AsValue().AsText());
    end;
}
