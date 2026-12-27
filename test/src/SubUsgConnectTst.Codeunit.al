namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Inventory.Item;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;

/// <summary>
/// #38: Subscription.Usage.ConnectSubscriptions connects supplier subscriptions through Microsoft's
/// public procedure, and Subscription.Usage.DisconnectSubscription removes the link again.
/// </summary>
codeunit 95713 "Sub Usg Connect Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TestLib: Codeunit "Sub Test Lib ori";
        PrefixTok: Label 'XSBA38', Locked = true;
        SupplierNoTok: Label 'XSBA38SUP', Locked = true;
        HeaderNoTok: Label 'XSBA38SUB', Locked = true;
        ItemNoTok: Label 'XSBA38ITEM', Locked = true;
        ContractNoTok: Label 'XSBA38CC', Locked = true;
        LicenceRequiredEnLbl: Label 'This operation requires a valid license.', Locked = true;

    /// <summary>AC01, AC04: an entry set to Existing Subscription Lines is connected to the usage based line.</summary>
    [Test]
    procedure Connect_ExistingLines_ConnectsEntry()
    var
        SubscriptionLine: Record "Subscription Line";
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        ResponseJson: JsonObject;
        RequestJson: JsonObject;
        EntryNos: JsonArray;
        LineEntryNo: Integer;
        EntryNo: Integer;
        ReferenceEntryNo: Integer;
    begin
        // [GIVEN] A Subscription with a usage based line and a supplier subscription pointed at it
        Initialize();
        LineEntryNo := CreateUsageSubscription(true);
        EntryNo := CreateSupplierSubscription(Enum::"Connect To SO Method"::"Existing Service Commitments", ReferenceEntryNo);

        // [WHEN] The entry is connected
        EntryNos.Add(EntryNo);
        RequestJson.Add('entryNos', EntryNos);
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.ConnectSubscriptions", SupplierNoTok, RequestJson, false);

        // [THEN] One entry is connected and both sides carry the link
        TestLib.AssertSuccess(ResponseJson);
        Assert.AreEqual(1, TestLib.GetInteger(ResponseJson, 'connected'), 'The entry must be connected.');
        Assert.AreEqual(0, TestLib.GetInteger(ResponseJson, 'skipped'), 'Nothing may be skipped.');
        UsageDataSubscription.Get(EntryNo);
        Assert.AreEqual(LineEntryNo, UsageDataSubscription."Subscription Line Entry No.", 'The supplier subscription must point at the usage based line.');
        Assert.AreEqual(HeaderNoTok, UsageDataSubscription."Subscription Header No.", 'The supplier subscription must name the Subscription.');
        SubscriptionLine.Get(LineEntryNo);
        Assert.AreEqual(ReferenceEntryNo, SubscriptionLine."Supplier Reference Entry No.", 'The line must carry the supplier reference.');
    end;

    /// <summary>AC04: connecting a supplier subscription lets its imported usage reach customer usage billing.</summary>
    [Test]
    procedure Connect_ThenProcess_CreatesUsageBilling()
    var
        UsageDataImport: Record "Usage Data Import";
        UnrelatedImport: Record "Usage Data Import";
        UsageDataGenericImport: Record "Usage Data Generic Import";
        UsageDataBilling: Record "Usage Data Billing";
        ResponseJson: JsonObject;
        RequestJson: JsonObject;
        EntryNos: JsonArray;
        StepToken: JsonToken;
        StepsToken: JsonToken;
        StepText: Text;
        LineEntryNo: Integer;
        EntryNo: Integer;
        ReferenceEntryNo: Integer;
        ImportEntryNo: Integer;
    begin
        // [GIVEN] A supplier subscription and a self-created imported usage row, not connected yet
        Initialize();
        LineEntryNo := CreateUsageSubscription(true);
        EntryNo := CreateSupplierSubscription(Enum::"Connect To SO Method"::"Existing Service Commitments", ReferenceEntryNo);
        ImportEntryNo := CreateImportedUsage();
        // A later import must stay untouched, even though Microsoft's billing codeunit can iterate imports.
        UnrelatedImport.Init();
        UnrelatedImport."Supplier No." := SupplierNoTok;
        UnrelatedImport.Insert(false);
        Commit();

        // [WHEN] The imported row is processed before the supplier subscription is connected
        RequestJson.Add('usageDataImportEntryNo', ImportEntryNo);
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.Process", '', RequestJson, false);

        // [THEN] No usage billing can be created, and the imported row records the missing connection
        TestLib.AssertSuccess(ResponseJson);
        UsageDataGenericImport.SetRange("Usage Data Import Entry No.", ImportEntryNo);
        Assert.IsTrue(UsageDataGenericImport.FindFirst(), 'The owned imported row must remain.');
        Assert.AreEqual(Enum::"Processing Status"::Error, UsageDataGenericImport."Processing Status", 'Processing an unconnected subscription must fail.');
        UsageDataBilling.SetRange("Usage Data Import Entry No.", ImportEntryNo);
        Assert.RecordIsEmpty(UsageDataBilling);

        // [WHEN] The message type connects the subscription, then Usage.Process retries all default stages
        Clear(RequestJson);
        EntryNos.Add(EntryNo);
        RequestJson.Add('entryNos', EntryNos);
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.ConnectSubscriptions", SupplierNoTok, RequestJson, false);
        TestLib.AssertSuccess(ResponseJson);
        Assert.AreEqual(1, TestLib.GetInteger(ResponseJson, 'connected'), 'The supplier subscription must be connected.');
        Clear(RequestJson);
        RequestJson.Add('usageDataImportEntryNo', ImportEntryNo);
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.Process", '', RequestJson, false);

        // [THEN] Every stage succeeds and only the connected customer's subscription receives the usage
        TestLib.AssertSuccess(ResponseJson);
        ResponseJson.WriteTo(StepText);
        UsageDataGenericImport.FindFirst();
        Assert.AreEqual(Enum::"Processing Status"::Ok, UsageDataGenericImport."Processing Status",
            'The imported row must be processed: ' + UsageDataGenericImport."Reason Preview" + '. Response: ' + StepText);
        Assert.AreEqual(HeaderNoTok, UsageDataGenericImport."Subscription Header No.", 'The imported row must resolve the connected subscription.');
        Assert.AreEqual(1, TestLib.GetInteger(ResponseJson, 'usageDataBillingCount'), 'Exactly the self-created usage row must be billed: ' + StepText);
        Assert.IsTrue(ResponseJson.Get('steps', StepsToken), 'Every executed stage must be reported.');
        Assert.AreEqual(3, StepsToken.AsArray().Count(), 'All three default processing stages must run.');
        foreach StepToken in StepsToken.AsArray() do begin
            StepToken.WriteTo(StepText);
            Assert.AreNotEqual('Error', TestLib.GetText(StepToken.AsObject(), 'status'), 'No processing stage may fail: ' + StepText);
        end;
        Assert.AreEqual(0, TestLib.GetInteger(ResponseJson, 'usageDataBillingErrorCount'), 'No usage billing may be in error.');
        UsageDataImport.Get(ImportEntryNo);
        Assert.AreNotEqual(Enum::"Processing Status"::Error, UsageDataImport."Processing Status", 'The import must no longer carry the pre-connection error.');
        Assert.AreEqual(1, UsageDataBilling.Count(), 'No other subscription may receive this usage.');
        UsageDataBilling.FindFirst();
        Assert.AreEqual(Enum::"Service Partner"::Customer, UsageDataBilling.Partner, 'The usage must be assigned to the customer.');
        Assert.AreEqual(ContractNoTok, UsageDataBilling."Subscription Contract No.", 'The usage must be assigned to the owned contract.');
        Assert.AreEqual(LineEntryNo, UsageDataBilling."Subscription Line Entry No.", 'The usage must name the connected line.');
        Assert.AreEqual(1, UsageDataBilling.Quantity, 'The imported quantity must reach usage billing.');
        UnrelatedImport.Get(UnrelatedImport."Entry No.");
        Assert.AreEqual(Enum::"Processing Status"::None, UnrelatedImport."Processing Status", 'Another import must not be processed or receive an error.');
    end;

    /// <summary>AC01, edge: a Subscription without usage based lines is skipped with Microsoft's reason, not refused.</summary>
    [Test]
    procedure Connect_NoUsageBasedLine_IsSkippedWithReason()
    var
        ResponseJson: JsonObject;
        RequestJson: JsonObject;
        ReferenceEntryNo: Integer;
        ResponseText: Text;
    begin
        // [GIVEN] A supplier subscription pointed at a Subscription whose line is not usage based
        Initialize();
        CreateUsageSubscription(false);
        CreateSupplierSubscription(Enum::"Connect To SO Method"::"Existing Service Commitments", ReferenceEntryNo);

        // [WHEN] Every eligible entry of the supplier is connected
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.ConnectSubscriptions", SupplierNoTok, RequestJson, false);

        // [THEN] The call succeeds, the entry is skipped, and a reason is given
        TestLib.AssertSuccess(ResponseJson);
        Assert.AreEqual(0, TestLib.GetInteger(ResponseJson, 'connected'), 'Nothing can be connected.');
        Assert.AreEqual(1, TestLib.GetInteger(ResponseJson, 'skipped'), 'The entry must be skipped.');
        ResponseJson.WriteTo(ResponseText);
        Assert.IsFalse(ResponseText.Contains('"reason":""'), 'A skipped entry must carry a reason: ' + ResponseText);
    end;

    /// <summary>#215 AC3: Microsoft skips silently when the item has no Subscription Package; the answer still says what to do, and the entry is not changed.</summary>
    [Test]
    procedure Scenario_215AC03_SilentSkip_GivesLocalizedReason()
    var
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        ReasonStream: OutStream;
        EarlierReasonTok: Label 'Earlier attempt: the date must contain a value.', Locked = true;
        LanguageId: Integer;
        ReferenceEntryNo: Integer;
        EntryNo: Integer;
        ReasonText: Text;
    begin
        foreach LanguageId in TestLanguages() do begin
            // [GIVEN] A Subscription without a usage based line, whose item has no package, and an entry set to New Subscription Lines
            Initialize();
            CreateUsageSubscription(false);
            CreateFixtureItem();
            EntryNo := CreateSupplierSubscription(Enum::"Connect To SO Method"::"New Service Commitments", ReferenceEntryNo);
            UsageDataSubscription.Get(EntryNo);
            UsageDataSubscription."Connect to Sub. Header at Date" := WorkDate();
            UsageDataSubscription.Modify(false);

            // [WHEN] The entries are connected in the language
            ReasonText := ConnectAndGetSkipReason(EntryNo, LanguageId);

            // [THEN] The reason is in that language, names the Subscription and quotes nothing
            Assert.IsTrue(ReasonText.Contains(StrSubstNo(NoLineText(LanguageId), EntryNo, HeaderNoTok)), ReasonText);
            Assert.IsTrue(ReasonText.Contains('Subscription.Usage.ConnectSubscriptions'), ReasonText);
            Assert.IsFalse(ReasonText.Contains(MarkerText(LanguageId)), 'Nothing is stored, so nothing may be quoted: ' + ReasonText);

            // [THEN] The entry keeps the blank status and reasons Microsoft left
            AssertStored(EntryNo, Enum::"Processing Status"::None, '');

            // [WHEN] A reason of an earlier attempt still stands on the entry after its status was cleared, and the entry is skipped again
            UsageDataSubscription.Get(EntryNo);
            UsageDataSubscription."Reason (Preview)" := CopyStr(EarlierReasonTok, 1, MaxStrLen(UsageDataSubscription."Reason (Preview)"));
            Clear(UsageDataSubscription.Reason);
            UsageDataSubscription.Reason.CreateOutStream(ReasonStream, TextEncoding::UTF8);
            ReasonStream.WriteText(EarlierReasonTok);
            UsageDataSubscription.Modify(false);
            Commit();
            ReasonText := ConnectAndGetSkipReason(EntryNo, LanguageId);

            // [THEN] The earlier text is not given as the reason of this skip, and it stays on the entry
            Assert.IsTrue(ReasonText.StartsWith(StrSubstNo(NoLineText(LanguageId), EntryNo, HeaderNoTok)), ReasonText);
            Assert.IsFalse(ReasonText.Contains(EarlierReasonTok), 'An outdated text must not be quoted: ' + ReasonText);
            AssertStored(EntryNo, Enum::"Processing Status"::None, EarlierReasonTok);
        end;
        Initialize();
    end;

    /// <summary>#215 AC3: a reason Microsoft stored is quoted whole after the localized guidance, and stays on the entry.</summary>
    [Test]
    procedure Scenario_215AC03_RecordedError_IsQuotedAfterLocalizedReason()
    var
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        LanguageId: Integer;
        ReferenceEntryNo: Integer;
        EntryNo: Integer;
        ReasonText: Text;
        StoredText: Text;
    begin
        foreach LanguageId in TestLanguages() do begin
            // [GIVEN] An entry set to Existing Subscription Lines for a Subscription without a usage based line
            Initialize();
            CreateUsageSubscription(false);
            EntryNo := CreateSupplierSubscription(Enum::"Connect To SO Method"::"Existing Service Commitments", ReferenceEntryNo);

            // [WHEN] The entries are connected in the language
            ReasonText := ConnectAndGetSkipReason(EntryNo, LanguageId);

            // [THEN] The guidance comes first, then Microsoft's whole text as a quotation
            StoredText := StoredReason(EntryNo);
            Assert.AreNotEqual('', StoredText, 'Microsoft must record a reason for this skip.');
            Assert.IsTrue(ReasonText.StartsWith(StrSubstNo(NoLineText(LanguageId), EntryNo, HeaderNoTok)), ReasonText);
            Assert.IsTrue(ReasonText.EndsWith(StrSubstNo('%1 ''%2''', MarkerText(LanguageId), StoredText)), ReasonText);
            UsageDataSubscription.Get(EntryNo);
            Assert.AreEqual(Enum::"Processing Status"::Error, UsageDataSubscription."Processing Status", 'Microsoft records Error for this skip.');
            Assert.AreEqual(CopyStr(StoredText, 1, MaxStrLen(UsageDataSubscription."Reason (Preview)")), UsageDataSubscription."Reason (Preview)", 'The preview must be Microsoft''s.');
        end;
        Initialize();
    end;

    /// <summary>#215 AC3: a text stored earlier in the other language is quoted unchanged; the guidance follows the caller, and the stored values stay.</summary>
    [Test]
    procedure Scenario_215AC03_StoredOtherLanguage_IsQuotedUnchanged()
    var
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        ReasonStream: OutStream;
        LanguageId: Integer;
        ReferenceEntryNo: Integer;
        EntryNo: Integer;
        ReasonText: Text;
        StoredText: Text;
    begin
        foreach LanguageId in TestLanguages() do begin
            // [GIVEN] An entry already in Error with a long text in the other language, for a Subscription that has a free usage based line
            Initialize();
            CreateUsageSubscription(true);
            EntryNo := CreateSupplierSubscription(Enum::"Connect To SO Method"::"Existing Service Commitments", ReferenceEntryNo);
            if LanguageId = 1033 then
                StoredText := PadStr('Engin áskriftarlína fannst fyrir þessa færslu.', 150, '.')
            else
                StoredText := PadStr('No Subscription Line was found for this entry.', 150, '.');
            UsageDataSubscription.Get(EntryNo);
            UsageDataSubscription."Processing Status" := Enum::"Processing Status"::Error;
            UsageDataSubscription."Reason (Preview)" := CopyStr(StoredText, 1, MaxStrLen(UsageDataSubscription."Reason (Preview)"));
            UsageDataSubscription.Reason.CreateOutStream(ReasonStream, TextEncoding::UTF8);
            ReasonStream.WriteText(StoredText);
            UsageDataSubscription.Modify(false);
            Commit();

            // [WHEN] The entries are connected in the language
            ReasonText := ConnectAndGetSkipReason(EntryNo, LanguageId);

            // [THEN] No missing line is claimed, the way to retry is given, and the text is quoted as stored
            Assert.IsTrue(ReasonText.StartsWith(StrSubstNo(CheckText(LanguageId), EntryNo)), ReasonText);
            Assert.IsTrue(ReasonText.Contains(ClearStatusText(LanguageId)), 'An entry in error is not retried until its status is cleared: ' + ReasonText);
            Assert.IsTrue(ReasonText.EndsWith(StrSubstNo('%1 ''%2''', MarkerText(LanguageId), StoredText)), ReasonText);
            AssertStored(EntryNo, Enum::"Processing Status"::Error, StoredText);

            // [THEN] Following the advice connects the entry, and a connected entry has no reason
            UsageDataSubscription.Get(EntryNo);
            UsageDataSubscription."Processing Status" := Enum::"Processing Status"::None;
            UsageDataSubscription.Modify(false);
            Commit();
            Assert.AreEqual('', ConnectAndGetReason(EntryNo, LanguageId, true), 'A connected entry has no reason.');
        end;
        Initialize();
    end;

    /// <summary>#215 AC3: in one call every skipped entry has its own reason and the connected one has none.</summary>
    [Test]
    procedure Scenario_215AC03_MixedEntries_EachHasItsOwnReason()
    var
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        ResponseJson: JsonObject;
        RequestJson: JsonObject;
        EntriesToken: JsonToken;
        EntryToken: JsonToken;
        ReferenceEntryNo: Integer;
        ConnectedEntryNo: Integer;
        SkippedEntryNo: Integer;
        LanguageId: Integer;
        ResponseText: Text;
        ReasonText: Text;
    begin
        foreach LanguageId in TestLanguages() do begin
            // [GIVEN] One entry that can be connected and one that names no Subscription
            Initialize();
            CreateUsageSubscription(true);
            ConnectedEntryNo := CreateSupplierSubscription(Enum::"Connect To SO Method"::"Existing Service Commitments", ReferenceEntryNo);
            UsageDataSubscription.Init();
            UsageDataSubscription."Entry No." := 0;
            UsageDataSubscription."Supplier No." := SupplierNoTok;
            UsageDataSubscription."Connect to Sub. Header Method" := Enum::"Connect To SO Method"::"Existing Service Commitments";
            UsageDataSubscription.Insert(false);
            SkippedEntryNo := UsageDataSubscription."Entry No.";
            Commit();

            // [WHEN] Every entry of the supplier is connected in one call
            ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.ConnectSubscriptions", SupplierNoTok, RequestJson, false, LanguageId);

            // [THEN] Only the skipped entry has a reason, and it names that entry
            TestLib.AssertSuccess(ResponseJson);
            ResponseJson.WriteTo(ResponseText);
            Assert.AreEqual(1, TestLib.GetInteger(ResponseJson, 'connected'), ResponseText);
            Assert.AreEqual(1, TestLib.GetInteger(ResponseJson, 'skipped'), ResponseText);
            ResponseJson.Get('entries', EntriesToken);
            foreach EntryToken in EntriesToken.AsArray() do begin
                ReasonText := TestLib.GetText(EntryToken.AsObject(), 'reason');
                if TestLib.GetInteger(EntryToken.AsObject(), 'entryNo') = ConnectedEntryNo then
                    Assert.AreEqual('', ReasonText, ResponseText)
                else
                    Assert.IsTrue(ReasonText.StartsWith(StrSubstNo(CheckText(LanguageId), SkippedEntryNo)), ResponseText);
            end;
        end;
        Initialize();
    end;

    local procedure ConnectAndGetSkipReason(EntryNo: Integer; LanguageId: Integer) ReasonText: Text
    begin
        ReasonText := ConnectAndGetReason(EntryNo, LanguageId, false);
        Assert.AreNotEqual('', ReasonText, 'A skipped entry must have a reason.');
    end;

    local procedure ConnectAndGetReason(EntryNo: Integer; LanguageId: Integer; ExpectConnected: Boolean): Text
    var
        ResponseJson: JsonObject;
        RequestJson: JsonObject;
        EntryNos: JsonArray;
        EntriesToken: JsonToken;
        EntryToken: JsonToken;
        ResponseText: Text;
    begin
        EntryNos.Add(EntryNo);
        RequestJson.Add('entryNos', EntryNos);
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.ConnectSubscriptions", SupplierNoTok, RequestJson, false, LanguageId);
        TestLib.AssertSuccess(ResponseJson);
        ResponseJson.WriteTo(ResponseText);
        ResponseJson.Get('entries', EntriesToken);
        Assert.AreEqual(1, EntriesToken.AsArray().Count(), ResponseText);
        EntriesToken.AsArray().Get(0, EntryToken);
        Assert.AreEqual(ExpectConnected, TestLib.GetBoolean(EntryToken.AsObject(), 'connected'), ResponseText);
        exit(TestLib.GetText(EntryToken.AsObject(), 'reason'));
    end;

    local procedure AssertStored(EntryNo: Integer; ExpectedStatus: Enum "Processing Status"; ExpectedReason: Text)
    var
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
    begin
        UsageDataSubscription.Get(EntryNo);
        Assert.AreEqual(ExpectedStatus, UsageDataSubscription."Processing Status", 'The stored status must not be changed.');
        Assert.AreEqual(CopyStr(ExpectedReason, 1, MaxStrLen(UsageDataSubscription."Reason (Preview)")), UsageDataSubscription."Reason (Preview)", 'The stored preview must not be changed.');
        Assert.AreEqual(ExpectedReason, StoredReason(EntryNo), 'The stored reason must not be changed.');
    end;

    local procedure StoredReason(EntryNo: Integer) ReasonText: Text
    var
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        ReasonStream: InStream;
    begin
        UsageDataSubscription.Get(EntryNo);
        UsageDataSubscription.CalcFields(Reason);
        if not UsageDataSubscription.Reason.HasValue() then
            exit('');
        UsageDataSubscription.Reason.CreateInStream(ReasonStream, TextEncoding::UTF8);
        ReasonStream.ReadText(ReasonText);
    end;

    /// <summary>The item of the fixture Subscription, without any Subscription Package.</summary>
    local procedure CreateFixtureItem()
    var
        Item: Record Item;
    begin
        Item.Init();
        Item."No." := ItemNoTok;
        Item.Insert(false);
        Commit();
    end;

    local procedure NoLineText(LanguageId: Integer): Text
    begin
        if LanguageId = 1033 then
            exit('Entry %1 was not connected: Subscription ''%2'' has no usage based Subscription Line that is free to connect.');
        exit('Færsla %1 var ekki tengd: Áskriftin ''%2'' hefur enga notkunartengda áskriftarlínu sem er laus til tengingar.');
    end;

    local procedure CheckText(LanguageId: Integer): Text
    begin
        if LanguageId = 1033 then
            exit('Entry %1 was not connected. Check that it names the right Subscription');
        exit('Færsla %1 var ekki tengd. Athugaðu að hún vísi á rétta áskrift');
    end;

    local procedure ClearStatusText(LanguageId: Integer): Text
    begin
        if LanguageId = 1033 then
            exit('clear Processing Status on the entry');
        exit('Hreinsaðu síðan vinnslustöðu færslunnar');
    end;

    local procedure MarkerText(LanguageId: Integer): Text
    begin
        if LanguageId = 1033 then
            exit('Message from Microsoft:');
        exit('Skilaboð frá Microsoft:');
    end;

    /// <summary>AC03, AC06: a listed entry without a connect method is refused by name.</summary>
    [Test]
    procedure Connect_EntryWithoutMethod_IsRefused()
    var
        ResponseJson: JsonObject;
        RequestJson: JsonObject;
        EntryNos: JsonArray;
        ReferenceEntryNo: Integer;
    begin
        // [GIVEN] A supplier subscription without Connect to Sub. Header No.
        Initialize();
        CreateUsageSubscription(true);
        EntryNos.Add(CreateSupplierSubscription(Enum::"Connect To SO Method"::None, ReferenceEntryNo));

        // [WHEN] It is listed for connecting
        RequestJson.Add('entryNos', EntryNos);
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.ConnectSubscriptions", SupplierNoTok, RequestJson, false);

        // [THEN] The call is refused and says what to set first
        TestLib.AssertRefused(ResponseJson, 'Connect to Sub. Header No.');
    end;

    /// <summary>AC03, AC06: an entry that is already connected, and an unknown supplier, are refused.</summary>
    [Test]
    procedure Connect_AlreadyConnectedOrUnknownSupplier_IsRefused()
    var
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        ResponseJson: JsonObject;
        RequestJson: JsonObject;
        EntryNos: JsonArray;
        EntryNo: Integer;
        ReferenceEntryNo: Integer;
    begin
        // [GIVEN] A supplier subscription that is connected already
        Initialize();
        EntryNo := CreateSupplierSubscription(Enum::"Connect To SO Method"::"Existing Service Commitments", ReferenceEntryNo);
        UsageDataSubscription.Get(EntryNo);
        UsageDataSubscription."Subscription Line Entry No." := CreateUsageSubscription(true);
        UsageDataSubscription.Modify(false);
        Commit();

        // [WHEN] It is listed for connecting
        EntryNos.Add(EntryNo);
        RequestJson.Add('entryNos', EntryNos);
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.ConnectSubscriptions", SupplierNoTok, RequestJson, false);

        // [THEN] The call is refused and points to the disconnect type
        TestLib.AssertRefused(ResponseJson, 'Subscription.Usage.DisconnectSubscription');

        // [WHEN] An unknown supplier is named
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.ConnectSubscriptions", 'XSBA38NONE', RequestJson, false);

        // [THEN] The supplier is named in the refusal
        TestLib.AssertRefused(ResponseJson, 'XSBA38NONE');
    end;

    /// <summary>AC02, AC04: disconnecting removes the link on the line and on the supplier subscription.</summary>
    [Test]
    procedure Disconnect_ConnectedLine_RemovesLink()
    var
        SubscriptionLine: Record "Subscription Line";
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        ResponseJson: JsonObject;
        RequestJson: JsonObject;
        LineEntryNo: Integer;
        EntryNo: Integer;
        ReferenceEntryNo: Integer;
    begin
        // [GIVEN] A connected usage based line
        Initialize();
        LineEntryNo := CreateUsageSubscription(true);
        EntryNo := CreateSupplierSubscription(Enum::"Connect To SO Method"::"Existing Service Commitments", ReferenceEntryNo);
        ConnectRaw(EntryNo, LineEntryNo, ReferenceEntryNo);

        // [WHEN] The line is disconnected
        RequestJson.Add('subscriptionLineEntryNo', LineEntryNo);
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.DisconnectSubscription", '', RequestJson, false);

        // [THEN] Both sides lost the link
        TestLib.AssertSuccess(ResponseJson);
        Assert.AreEqual(EntryNo, TestLib.GetInteger(ResponseJson, 'usageDataSubscriptionEntryNo'), 'The supplier subscription must be reported.');
        Assert.AreEqual(1, TestLib.GetInteger(ResponseJson, 'linesDisconnected'), 'One line must be disconnected.');
        SubscriptionLine.Get(LineEntryNo);
        Assert.AreEqual(0, SubscriptionLine."Supplier Reference Entry No.", 'The line must no longer carry the supplier reference.');
        UsageDataSubscription.Get(EntryNo);
        Assert.AreEqual(0, UsageDataSubscription."Subscription Line Entry No.", 'The supplier subscription must no longer point at the line.');
        Assert.AreEqual('', UsageDataSubscription."Subscription Header No.", 'The supplier subscription must no longer name the Subscription.');
    end;

    /// <summary>#165 AC3: the dispatcher path with OmitCommit true reaches PerformWrite directly with a licensed argument.</summary>
    [Test]
    procedure Disconnect_OmitCommit_RemovesLink()
    var
        SubscriptionLine: Record "Subscription Line";
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        ResponseJson: JsonObject;
        RequestJson: JsonObject;
        LineEntryNo: Integer;
        EntryNo: Integer;
        ReferenceEntryNo: Integer;
    begin
        // [GIVEN] A connected usage based line
        Initialize();
        LineEntryNo := CreateUsageSubscription(true);
        EntryNo := CreateSupplierSubscription(Enum::"Connect To SO Method"::"Existing Service Commitments", ReferenceEntryNo);
        ConnectRaw(EntryNo, LineEntryNo, ReferenceEntryNo);

        // [WHEN] The line is disconnected through the dispatcher without a commit
        RequestJson.Add('subscriptionLineEntryNo', LineEntryNo);
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.DisconnectSubscription", '', RequestJson, true);

        // [THEN] Both sides lost the link
        TestLib.AssertSuccess(ResponseJson);
        SubscriptionLine.Get(LineEntryNo);
        Assert.AreEqual(0, SubscriptionLine."Supplier Reference Entry No.", 'The line must no longer carry the supplier reference.');
        UsageDataSubscription.Get(EntryNo);
        Assert.AreEqual(0, UsageDataSubscription."Subscription Line Entry No.", 'The supplier subscription must no longer point at the line.');
        Assert.AreEqual('', UsageDataSubscription."Subscription Header No.", 'The supplier subscription must no longer name the Subscription.');
    end;

    /// <summary>#165 AC2: an unlicensed direct call to the Impl is refused on every public path and changes nothing (the type makes no outbound call).</summary>
    [Test]
    procedure Scenario_165AC02_UnlicensedDirectCall_IsRefused_EN()
    begin
        AssertUnlicensedDirectCallRefused(1033);
    end;

    [Test]
    procedure Scenario_165AC02_UnlicensedDirectCall_IsRefused_IS()
    begin
        AssertUnlicensedDirectCallRefused(1039);
    end;

    local procedure AssertUnlicensedDirectCallRefused(LanguageId: Integer)
    var
        SubscriptionLine: Record "Subscription Line";
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        TempArgument: Record "Message Argument ori" temporary;
        TempProbeArgument: Record "Message Argument ori" temporary;
        DisconnectImpl: Codeunit "Sub Usg Disconnect Impl ori";
        RequestJson: JsonObject;
        ExpectedLicenceError: Text;
        PreviousLanguage: Integer;
        LineEntryNo: Integer;
        EntryNo: Integer;
        ReferenceEntryNo: Integer;
        SupplierReferenceBefore: Integer;
    begin
        // [GIVEN] A connected line, and an unlicensed temporary argument that names it
        Initialize();
        LineEntryNo := CreateUsageSubscription(true);
        EntryNo := CreateSupplierSubscription(Enum::"Connect To SO Method"::"Existing Service Commitments", ReferenceEntryNo);
        ConnectRaw(EntryNo, LineEntryNo, ReferenceEntryNo);
        SubscriptionLine.Get(LineEntryNo);
        SupplierReferenceBefore := SubscriptionLine."Supplier Reference Entry No.";
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        RequestJson.Add('subscriptionLineEntryNo', LineEntryNo);
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Usage.DisconnectSubscription";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(RequestJson);

        // [GIVEN] The licence error text, as Foundation owns it in this language
        TempProbeArgument.Init();
        TempProbeArgument."Type" := Enum::"Message Type ori"::"Subscription.Usage.DisconnectSubscription";
        TempProbeArgument.Insert(true);
        asserterror TempProbeArgument.AssertIsLicensed();
        ExpectedLicenceError := GetLastErrorText();
        if LanguageId = 1033 then
            Assert.AreEqual(LicenceRequiredEnLbl, ExpectedLicenceError, 'Foundation must raise the English licence error.');

        // [WHEN] OnRun, ExecuteBifrostTask and PerformWrite are each called directly [THEN] each raises the licence error
        asserterror Codeunit.Run(Codeunit::"Sub Usg Disconnect Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        asserterror DisconnectImpl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        asserterror DisconnectImpl.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);

        // [THEN] The link is unchanged on both sides
        SubscriptionLine.Get(LineEntryNo);
        Assert.AreEqual(SupplierReferenceBefore, SubscriptionLine."Supplier Reference Entry No.", 'An unlicensed call must leave the supplier reference on the line.');
        UsageDataSubscription.Get(EntryNo);
        Assert.AreEqual(LineEntryNo, UsageDataSubscription."Subscription Line Entry No.", 'An unlicensed call must leave the supplier subscription linked.');
        Assert.AreEqual(HeaderNoTok, UsageDataSubscription."Subscription Header No.", 'An unlicensed call must leave the Subscription on the supplier subscription.');
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>AC03, AC06, edge: a line that is not connected, and a call without either entry number, are refused.</summary>
    [Test]
    procedure Disconnect_NotConnectedOrNoParameter_IsRefused()
    var
        ResponseJson: JsonObject;
        RequestJson: JsonObject;
        EmptyJson: JsonObject;
        LineEntryNo: Integer;
    begin
        // [GIVEN] A usage based line that is not connected
        Initialize();
        LineEntryNo := CreateUsageSubscription(true);

        // [WHEN] It is disconnected
        RequestJson.Add('subscriptionLineEntryNo', LineEntryNo);
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.DisconnectSubscription", '', RequestJson, false);

        // [THEN] The call is refused because nothing is connected
        TestLib.AssertRefused(ResponseJson, 'is not connected');

        // [WHEN] Neither entry number is sent
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.DisconnectSubscription", '', EmptyJson, false);

        // [THEN] The call names both parameters
        TestLib.AssertRefused(ResponseJson, 'usageDataSubscriptionEntryNo');
    end;

    /// <summary>#164 AC1, AC2: called directly on an argument that did not come through Message Task, all three entry points (ExecuteBifrostTask, OnRun, PerformWrite) refuse with the licence error and connect nothing.</summary>
    [Test]
    procedure Connect_DirectImplWithoutLicensedCaller_IsRefusedAndConnectsNothing()
    var
        TempArgument: Record "Message Argument ori" temporary;
        TempProbe: Record "Message Argument ori" temporary;
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        Impl: Codeunit "Sub Usg Connect Impl ori";
        RequestJson: JsonObject;
        EntryNos: JsonArray;
        ExpectedLicenseError: Text;
        PreviousLanguage: Integer;
        EntryNo: Integer;
        ReferenceEntryNo: Integer;
        LanguageId: Integer;
    begin
        // [GIVEN] A supplier subscription that would connect, and an argument that is not licensed
        Initialize();
        CreateUsageSubscription(true);
        EntryNo := CreateSupplierSubscription(Enum::"Connect To SO Method"::"Existing Service Commitments", ReferenceEntryNo);
        EntryNos.Add(EntryNo);
        RequestJson.Add('entryNos', EntryNos);
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Usage.ConnectSubscriptions";
        TempArgument.Insert(false);
        TempArgument.SetRequestJson(RequestJson);
        PreviousLanguage := GlobalLanguage();

        foreach LanguageId in TestLanguages() do begin
            GlobalLanguage(LanguageId);
            // Deliberate runtime capture: an unlicensed probe yields Foundation's licence error text in this language.
            TempProbe.Init();
            asserterror TempProbe.AssertIsLicensed();
            ExpectedLicenseError := GetLastErrorText();
            Assert.AreNotEqual('', ExpectedLicenseError, 'Foundation must raise the licence error.');
            if LanguageId = 1033 then
                Assert.ExpectedError('This operation requires a valid license.');

            // [WHEN] The interface entry point is called directly
            asserterror Impl.ExecuteBifrostTask(TempArgument);

            // [THEN] The licence error is raised and nothing is connected
            Assert.AreEqual(ExpectedLicenseError, GetLastErrorText(), 'ExecuteBifrostTask must refuse an unlicensed caller.');
            UsageDataSubscription.Get(EntryNo);
            Assert.AreEqual(0, UsageDataSubscription."Subscription Line Entry No.", 'Nothing may be connected.');

            // [WHEN] The isolated write path is run directly
            Assert.IsFalse(Codeunit.Run(Codeunit::"Sub Usg Connect Impl ori", TempArgument), 'OnRun must refuse an unlicensed caller.');

            // [THEN] The same licence error is raised and nothing is connected
            Assert.AreEqual(ExpectedLicenseError, GetLastErrorText(), 'OnRun must refuse an unlicensed caller.');
            UsageDataSubscription.Get(EntryNo);
            Assert.AreEqual(0, UsageDataSubscription."Subscription Line Entry No.", 'Nothing may be connected.');

            // [WHEN] The public write procedure is called directly
            asserterror Impl.PerformWrite(TempArgument);

            // [THEN] The same licence error is raised and nothing is connected
            Assert.AreEqual(ExpectedLicenseError, GetLastErrorText(), 'PerformWrite must refuse an unlicensed caller.');
            UsageDataSubscription.Get(EntryNo);
            Assert.AreEqual(0, UsageDataSubscription."Subscription Line Entry No.", 'Nothing may be connected.');
        end;
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure TestLanguages() Languages: List of [Integer]
    begin
        Languages.Add(1033);
        Languages.Add(1039);
    end;

    local procedure Initialize()
    var
        UsageDataSupplier: Record "Usage Data Supplier";
        UsageDataSupplierReference: Record "Usage Data Supplier Reference";
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        UsageDataImport: Record "Usage Data Import";
        UsageDataGenericImport: Record "Usage Data Generic Import";
        UsageDataBilling: Record "Usage Data Billing";
        GenericImportSettings: Record "Generic Import Settings";
        Item: Record Item;
    begin
        Item.SetRange("No.", ItemNoTok);
        Item.DeleteAll(false);
        UsageDataImport.SetRange("Supplier No.", SupplierNoTok);
        if UsageDataImport.FindSet() then
            repeat
                UsageDataBilling.SetRange("Usage Data Import Entry No.", UsageDataImport."Entry No.");
                UsageDataBilling.DeleteAll(true);
                UsageDataGenericImport.SetRange("Usage Data Import Entry No.", UsageDataImport."Entry No.");
                UsageDataGenericImport.DeleteAll(false);
            until UsageDataImport.Next() = 0;
        UsageDataImport.DeleteAll(false);
        GenericImportSettings.SetRange("Usage Data Supplier No.", SupplierNoTok);
        GenericImportSettings.DeleteAll(false);
        UsageDataSubscription.SetRange("Supplier No.", SupplierNoTok);
        UsageDataSubscription.DeleteAll(false);
        UsageDataSupplierReference.SetRange("Supplier No.", SupplierNoTok);
        UsageDataSupplierReference.DeleteAll(false);
        UsageDataSupplier.SetRange("No.", SupplierNoTok);
        UsageDataSupplier.DeleteAll(false);
        TestLib.DeleteFixture(PrefixTok);
        UsageDataSupplier.Init();
        UsageDataSupplier."No." := SupplierNoTok;
        UsageDataSupplier.Description := 'X Branch A usage supplier';
        UsageDataSupplier.Type := UsageDataSupplier.Type::Generic;
        UsageDataSupplier.Insert(false);
        Commit();
    end;

    /// <summary>Seeds an already imported generic usage row; file parsing belongs to Usage.ImportData tests.</summary>
    local procedure CreateImportedUsage(): Integer
    var
        UsageDataSupplier: Record "Usage Data Supplier";
        GenericImportSettings: Record "Generic Import Settings";
        UsageDataImport: Record "Usage Data Import";
        UsageDataGenericImport: Record "Usage Data Generic Import";
    begin
        UsageDataSupplier.Get(SupplierNoTok);
        UsageDataSupplier."Unit Price from Import" := true;
        UsageDataSupplier.Modify(false);
        GenericImportSettings.Init();
        GenericImportSettings."Usage Data Supplier No." := SupplierNoTok;
        // The supplier subscription is already seeded; do not ask the generic connector to create customers or subscriptions.
        GenericImportSettings."Create Customers" := false;
        GenericImportSettings."Create Supplier Subscriptions" := false;
        GenericImportSettings.Insert(false);
        UsageDataImport.Init();
        UsageDataImport."Supplier No." := SupplierNoTok;
        UsageDataImport.Insert(false);
        UsageDataGenericImport.Init();
        UsageDataGenericImport."Usage Data Import Entry No." := UsageDataImport."Entry No.";
        UsageDataGenericImport.Validate("Supp. Subscription ID", LowerCase('XSBA38REF'));
        UsageDataGenericImport."Supp. Subscription Start Date" := WorkDate();
        UsageDataGenericImport."Billing Period Start Date" := WorkDate();
        UsageDataGenericImport."Billing Period End Date" := CalcDate('<CM>', WorkDate());
        UsageDataGenericImport.Quantity := 1;
        UsageDataGenericImport.Insert(false);
        Commit();
        exit(UsageDataImport."Entry No.");
    end;

    /// <summary>Seeds a Subscription of type Item under a customer contract with one line, usage based or not.</summary>
    local procedure CreateUsageSubscription(UsageBased: Boolean) LineEntryNo: Integer
    var
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
    begin
        if not SubscriptionHeader.Get(HeaderNoTok) then begin
            TestLib.CreateSubscriptionHeader(HeaderNoTok);
            SubscriptionHeader.Get(HeaderNoTok);
            SubscriptionHeader.Type := SubscriptionHeader.Type::Item;
            SubscriptionHeader."Source No." := ItemNoTok;
            SubscriptionHeader.Modify(false);
            TestLib.CreateCustomerContract(ContractNoTok, '');
        end;
        LineEntryNo := TestLib.CreateSubscriptionLine(HeaderNoTok, Enum::"Service Partner"::Customer, ContractNoTok, WorkDate(), 0D, WorkDate());
        SubscriptionLine.Get(LineEntryNo);
        SubscriptionLine."Usage Based Billing" := UsageBased;
        if UsageBased then
            SubscriptionLine."Usage Based Pricing" := Enum::"Usage Based Pricing"::"Usage Quantity";
        SubscriptionLine.Modify(false);
        TestLib.CreateCustomerContractLine(ContractNoTok, HeaderNoTok, LineEntryNo);
        Commit();
    end;

    /// <summary>Seeds a supplier reference and a supplier subscription pointed at the fixture Subscription.</summary>
    local procedure CreateSupplierSubscription(Method: Enum "Connect To SO Method"; var ReferenceEntryNo: Integer) EntryNo: Integer
    var
        UsageDataSupplierReference: Record "Usage Data Supplier Reference";
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
    begin
        UsageDataSupplierReference.Init();
        UsageDataSupplierReference."Supplier No." := SupplierNoTok;
        UsageDataSupplierReference.Type := UsageDataSupplierReference.Type::Subscription;
        UsageDataSupplierReference.Validate("Supplier Reference", 'XSBA38REF');
        UsageDataSupplierReference.Insert(false);
        ReferenceEntryNo := UsageDataSupplierReference."Entry No.";

        UsageDataSubscription.Init();
        UsageDataSubscription."Supplier No." := SupplierNoTok;
        UsageDataSubscription.Validate("Supplier Reference", UsageDataSupplierReference."Supplier Reference");
        UsageDataSubscription."Supplier Reference Entry No." := ReferenceEntryNo;
        if Method <> Method::None then
            UsageDataSubscription."Connect to Sub. Header No." := HeaderNoTok;
        UsageDataSubscription."Connect to Sub. Header Method" := Method;
        UsageDataSubscription.Insert(false);
        EntryNo := UsageDataSubscription."Entry No.";
        Commit();
    end;

    local procedure ConnectRaw(EntryNo: Integer; LineEntryNo: Integer; ReferenceEntryNo: Integer)
    var
        SubscriptionLine: Record "Subscription Line";
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
    begin
        SubscriptionLine.Get(LineEntryNo);
        SubscriptionLine."Supplier Reference Entry No." := ReferenceEntryNo;
        SubscriptionLine.Modify(false);
        UsageDataSubscription.Get(EntryNo);
        UsageDataSubscription."Subscription Header No." := HeaderNoTok;
        UsageDataSubscription."Subscription Line Entry No." := LineEntryNo;
        UsageDataSubscription."Connect to Sub. Header No." := '';
        UsageDataSubscription."Connect to Sub. Header Method" := UsageDataSubscription."Connect to Sub. Header Method"::None;
        UsageDataSubscription.Modify(false);
        Commit();
    end;
}
