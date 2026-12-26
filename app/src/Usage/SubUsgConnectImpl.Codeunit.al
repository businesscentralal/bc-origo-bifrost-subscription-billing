namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;

/// <summary>
/// Implements the <c>Subscription.Usage.ConnectSubscriptions</c> Bifrost message type (#38).
/// Connects a usage data supplier's subscriptions (Usage Data Supp. Subscription) to Subscriptions
/// through Microsoft's public "Usage Based Billing Mgmt.".ConnectSubscriptionsToServiceObjects, the
/// action behind Connect to Subscription on the Usage Data Supp. Subscriptions page. The caller first
/// sets Connect to Sub. Header No. (and, for new Subscription Lines, the date) on each entry, for
/// example with Data.Records.Set. Each entry is connected in its own call, so Microsoft's question
/// about several entries for one Subscription, which cannot be answered unattended, never comes up:
/// two selected entries for one Subscription are refused before anything runs instead.
/// </summary>
codeunit 10035066 "Sub Usg Connect Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    TableNo = "Message Argument ori";

    var
        ContractParts: Codeunit "Sub Contract Parts ori";
        Helper: Codeunit "Sub Helper ori";
        SupplierNotFoundErr: Label 'The Usage Data Supplier ''%1'' does not exist.', Comment = '%1 = supplier number||is-IS=Birgir notkunargagna ''%1'' er ekki til.';
        EntryNotFoundErr: Label 'Usage Data Supp. Subscription entry %1 does not exist for supplier ''%2''.', Comment = '%1 = entry number, %2 = supplier number||is-IS=Færsla %1 í áskriftum birgis notkunargagna er ekki til fyrir birgi ''%2''.';
        NoConnectMethodErr: Label 'Usage Data Supp. Subscription entry %1 has no Connect to Subscription Method. Set Connect to Sub. Header No. on the entry first, for example with Data.Records.Set.', Comment = '%1 = entry number||is-IS=Færsla %1 í áskriftum birgis notkunargagna hefur engan tengimáta við áskrift. Settu fyrst Tengjast áskriftarnr. á færsluna, til dæmis með Data.Records.Set.';
        AlreadyConnectedErr: Label 'Usage Data Supp. Subscription entry %1 is already connected to Subscription Line %2. Disconnect it first with Subscription.Usage.DisconnectSubscription.', Comment = '%1 = entry number, %2 = subscription line entry number||is-IS=Færsla %1 í áskriftum birgis notkunargagna er þegar tengd áskriftarlínu %2. Aftengdu hana fyrst með Subscription.Usage.DisconnectSubscription.';
        SameSubscriptionErr: Label 'Usage Data Supp. Subscription entries %1 and %2 both connect to Subscription ''%3''. Connect them in separate calls after checking that this is intended.', Comment = '%1 = first entry number, %2 = second entry number, %3 = subscription number||is-IS=Færslur %1 og %2 í áskriftum birgis notkunargagna tengjast báðar áskriftinni ''%3''. Tengdu þær í aðskildum köllum eftir að hafa gengið úr skugga um að það sé ætlunin.';
        DescriptionLbl: Label 'Connects a usage data supplier''s subscriptions to Subscriptions through Microsoft''s Connect to Subscription, and returns which entries were connected and which were skipped, with the reason.', MaxLength = 250, Comment = 'is-IS=Tengir áskriftir birgis notkunargagna við áskriftir með aðgerð Microsoft, Tengjast áskrift, og skilar hvaða færslur tengdust og hverjum var sleppt, ásamt ástæðu.';

    procedure IsEnabled(): Boolean
    var
        Configured: Codeunit "Sub Configured ori";
    begin
        exit(Configured.IsConfigured());
    end;

    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Usage Data Supp. Subscription");
    end;

    procedure GetDescription() Description: Text[250]
    begin
        exit(DescriptionLbl);
    end;

    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'connect usage subscriptions, connect supplier subscription to subscription, link supplier subscriptions, connect usage data supplier subscription, connect to subscription, link supplier subscription to subscription line, connect new supplier subscriptions, match supplier subscriptions', Comment = 'is-IS=tengja notkunaráskriftir, tengja áskrift birgis við áskrift, tengja áskriftir birgis, tengja áskrift birgis notkunargagna, tengjast áskrift, tengja áskrift birgis við áskriftarlínu, tengja nýjar áskriftir birgis, para saman áskriftir birgis';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Connect supplier subscriptions: links a usage data supplier''s subscriptions to Subscriptions, and with New Subscription Lines it also ends the old lines. Writes. Subscription.Usage.DisconnectSubscription removes the link but not the new lines. Run it before Subscription.Usage.Process for new supplier subscriptions.', Comment = 'is-IS=Tengja áskriftir birgis: tengir áskriftir birgis notkunargagna við áskriftir og með nýjum áskriftarlínum lýkur það einnig gömlu línunum. Skrifar, því Subscription.Usage.DisconnectSubscription fjarlægir tenginguna en ekki nýju línurnar. Keyrðu hana á undan Subscription.Usage.Process fyrir nýjar áskriftir birgis.';
    begin
        exit(SelectionLbl);
    end;

    procedure GetEnvelope(var Envelope: JsonObject): Boolean
    begin
        Envelope := ContractParts.GetEnvelope(ContractType());
        exit(true);
    end;

    procedure GetTarget(var Target: JsonArray): Boolean
    begin
        Target := ContractParts.GetTarget(ContractType());
        exit(Target.Count() > 0);
    end;

    procedure GetParameters(var Parameters: JsonArray): Boolean
    begin
        Parameters := ContractParts.ConnectSubscriptionsParameters();
        exit(true);
    end;

    procedure GetResponse(var Response: JsonObject): Boolean
    begin
        Response := ContractParts.GetResponse(ContractType());
        exit(true);
    end;

    procedure GetErrors(var Errors: JsonArray): Boolean
    begin
        Errors := ContractParts.GetErrors(ContractType());
        exit(true);
    end;

    procedure GetEffect(var Effect: JsonObject): Boolean
    begin
        Effect := ContractParts.GetEffect(ContractType());
        exit(true);
    end;

    procedure GetMetering(var Metering: JsonObject): Boolean
    begin
        exit(false);
    end;

    procedure GetRelated(var Related: JsonArray): Boolean
    begin
        Related := ContractParts.GetRelated(ContractType());
        exit(Related.Count() > 0);
    end;

    procedure GetWorkflow(var Workflow: JsonObject): Boolean
    begin
        Workflow := ContractParts.GetWorkflow(ContractType());
        exit(Workflow.Keys().Count() > 0);
    end;

    procedure GetExamples(var Examples: JsonArray): Boolean
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
    begin
        Examples.Add(ContractMgt.Example('Connect one supplier subscription',
            '{"type":"Subscription.Usage.ConnectSubscriptions","subject":"GENERIC","data":{"entryNos":[17]}}',
            '{"status":"Success","supplierNo":"GENERIC","connected":1,"skipped":0,"entries":[{"entryNo":17,"connected":true,"subscriptionHeaderNo":"SUB000042","subscriptionLineEntryNo":311,"reason":""}]}'));
        exit(true);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Connects the supplier subscriptions of a Usage Data Supplier to Subscriptions, the step Subscription.Usage.Process needs before it can bill a new ' +
            'usage subscription. Every entry of the supplier that has a Connect to Subscription Method and is not connected yet is connected, or only the entries ' +
            'listed in entryNos. With the method Existing Subscription Lines the usage based lines of the Subscription are linked; with New Subscription Lines the ' +
            'current lines end the day before the connect date and new usage based lines are added to the contracts.';
        exit(true);
    end;

    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := ('Set Connect to Sub. Header No. on each entry first, for example with Data.Records.Set; that sets the method and, for new lines, the date. An entry ' +
            'Microsoft cannot connect, for example because the Subscription has no usage based line or its item is blocked, is not an error: it is counted under ' +
            'skipped, which means that the connection did not succeed. Its reason in the answer says what to check, in the language of the call, and quotes the text Microsoft stored with an Error, if any, after ' +
            'Message from Microsoft. Processing Status and Reason on the entry are what Microsoft recorded, and both can stay blank after a skip; a Reason without Error is from an earlier attempt and is not quoted. Microsoft does not retry an entry whose Processing Status is Error: ' +
            'clear the status before the next call. A listed entry that does not exist, has no method or is already connected is ' +
            'refused, and so are two selected entries for the same Subscription. ' +
            ContractParts.IsolationNote()).TrimEnd();
        exit(true);
    end;

    local procedure ContractType(): Text
    begin
        exit('Subscription.Usage.ConnectSubscriptions');
    end;

    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    trigger OnRun()
    begin
        Rec.AssertIsLicensed();
        PerformWrite(Rec);
    end;

    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    begin
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        if not Helper.ValidateRequest(Argument) then
            exit;

        if Argument."Omit Commit" then begin
            PerformWrite(Argument);
            exit;
        end;

        if not Codeunit.Run(Codeunit::"Sub Usg Connect Impl ori", Argument) then
            Argument.RespondWithLastError();
    end;

    /// <summary>Connects the selected supplier subscriptions. Called by ExecuteBifrostTask, or by OnRun in its own transaction. Public for AppSource compatibility (AS0022); refuses an unlicensed argument first (audit #86).</summary>
    /// <param name="Argument">The message argument; it must have come through Message Task (licensed).</param>
    procedure PerformWrite(var Argument: Record "Message Argument ori")
    var
        UsageDataSupplier: Record "Usage Data Supplier";
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        UsageBasedBillingMgmt: Codeunit "Usage Based Billing Mgmt.";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        EntriesArray: JsonArray;
        SelectedEntryNos: Dictionary of [Integer, Boolean];
        CandidateEntryNos: List of [Integer];
        SupplierNo: Code[20];
        EntryNo: Integer;
        ConnectedCount: Integer;
        SkippedCount: Integer;
    begin
        Argument.AssertIsLicensed();
        RequestJson := Argument.GetRequestJson();
        SupplierNo := Helper.GetSubjectOr(RequestJson, 'supplierNo', Argument, true);
        Helper.GetEntryNoSelection(RequestJson, 'entryNos', SelectedEntryNos);

        if not UsageDataSupplier.Get(SupplierNo) then
            Helper.RaiseRefusal("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(SupplierNotFoundErr, SupplierNo), 'supplierNo', Format(SupplierNo, 0, 9));

        if SelectedEntryNos.Count() > 0 then
            foreach EntryNo in SelectedEntryNos.Keys() do begin
                CheckSelectedEntry(SupplierNo, EntryNo);
                CandidateEntryNos.Add(EntryNo);
            end
        else begin
            UsageDataSubscription.SetRange("Supplier No.", SupplierNo);
            UsageDataSubscription.SetRange("Subscription Line Entry No.", 0);
            UsageDataSubscription.SetFilter("Connect to Sub. Header Method", '<>%1', Enum::"Connect To SO Method"::None);
            UsageDataSubscription.SetLoadFields("Entry No.");
            if UsageDataSubscription.FindSet() then
                repeat
                    CandidateEntryNos.Add(UsageDataSubscription."Entry No.");
                until UsageDataSubscription.Next() = 0;
        end;
        CheckOneEntryPerSubscription(CandidateEntryNos);

        foreach EntryNo in CandidateEntryNos do begin
            Clear(UsageDataSubscription);
            UsageDataSubscription.SetRange("Entry No.", EntryNo);
            UsageBasedBillingMgmt.ConnectSubscriptionsToServiceObjects(UsageDataSubscription);
            if AddEntryResult(EntryNo, EntriesArray) then
                ConnectedCount += 1
            else
                SkippedCount += 1;
        end;

        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('supplierNo', SupplierNo);
        ResponseJson.Add('connected', ConnectedCount);
        ResponseJson.Add('skipped', SkippedCount);
        ResponseJson.Add('entries', EntriesArray);
        Helper.RespondWithSuccess(Argument, ResponseJson);
    end;

    local procedure CheckSelectedEntry(SupplierNo: Code[20]; EntryNo: Integer)
    var
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
    begin
        if not UsageDataSubscription.Get(EntryNo) then
            Helper.RaiseRefusal("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(EntryNotFoundErr, EntryNo, SupplierNo), 'entryNos', Format(EntryNo, 0, 9));
        if UsageDataSubscription."Supplier No." <> SupplierNo then
            Helper.RaiseRefusal("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(EntryNotFoundErr, EntryNo, SupplierNo), 'entryNos', Format(EntryNo, 0, 9));
        if UsageDataSubscription."Subscription Line Entry No." <> 0 then
            Helper.RaiseRefusal("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(AlreadyConnectedErr, EntryNo, UsageDataSubscription."Subscription Line Entry No."), 'entryNos', Format(EntryNo, 0, 9));
        if UsageDataSubscription."Connect to Sub. Header Method" = Enum::"Connect To SO Method"::None then
            Helper.RaiseRefusal("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NoConnectMethodErr, EntryNo), 'entryNos', Format(EntryNo, 0, 9));
    end;

    /// <summary>
    /// Microsoft asks before connecting several entries to one Subscription and stops when nobody can answer;
    /// refusing such a selection up front names the entries instead.
    /// </summary>
    local procedure CheckOneEntryPerSubscription(CandidateEntryNos: List of [Integer])
    var
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        FirstEntryBySubscription: Dictionary of [Code[20], Integer];
        EntryNo: Integer;
    begin
        foreach EntryNo in CandidateEntryNos do begin
            UsageDataSubscription.Get(EntryNo);
            if UsageDataSubscription."Connect to Sub. Header No." <> '' then begin
                if FirstEntryBySubscription.ContainsKey(UsageDataSubscription."Connect to Sub. Header No.") then
                    Helper.RaiseRefusal("Bifrost Error Code ori"::ConflictingIdentifiers, StrSubstNo(SameSubscriptionErr, FirstEntryBySubscription.Get(UsageDataSubscription."Connect to Sub. Header No."), EntryNo, UsageDataSubscription."Connect to Sub. Header No."), 'entryNos', Format(FirstEntryBySubscription.Get(UsageDataSubscription."Connect to Sub. Header No."), 0, 9));
                FirstEntryBySubscription.Add(UsageDataSubscription."Connect to Sub. Header No.", EntryNo);
            end;
        end;
    end;

    /// <summary>Reports one entry after the connect run; true when it is now connected.</summary>
    local procedure AddEntryResult(EntryNo: Integer; var EntriesArray: JsonArray) IsConnected: Boolean
    var
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        EntryJson: JsonObject;
        ReasonText: Text;
    begin
        UsageDataSubscription.Get(EntryNo);
        IsConnected := UsageDataSubscription."Subscription Line Entry No." <> 0;
        if not IsConnected then
            ReasonText := GetSkipReason(UsageDataSubscription);
        EntryJson.Add('entryNo', EntryNo);
        EntryJson.Add('connected', IsConnected);
        EntryJson.Add('subscriptionHeaderNo', UsageDataSubscription."Subscription Header No.");
        EntryJson.Add('subscriptionLineEntryNo', UsageDataSubscription."Subscription Line Entry No.");
        EntryJson.Add('reason', ReasonText);
        EntriesArray.Add(EntryJson);
    end;

    /// <summary>
    /// Says in the caller's language what to correct on a skipped entry, followed by the text Microsoft stored, marked as a
    /// quotation. Microsoft stores nothing for some skips, for example with New Subscription Lines when the item has no
    /// standard Subscription Package. The entry itself is not changed (#215).
    /// </summary>
    local procedure GetSkipReason(var UsageDataSubscription: Record "Usage Data Supp. Subscription") ReasonText: Text
    var
        MicrosoftText: Text;
        NoUsageLineTxt: Label 'Entry %1 was not connected: Subscription ''%2'' has no usage based Subscription Line that is free to connect. Add a usage based line to it and connect with Existing Subscription Lines, or, to connect with New Subscription Lines, give its item a standard Subscription Package with a usage based line.', Comment = '%1 = entry number, %2 = subscription number||is-IS=Færsla %1 var ekki tengd: Áskriftin ''%2'' hefur enga notkunartengda áskriftarlínu sem er laus til tengingar. Bættu notkunartengdri línu við hana og tengdu við fyrirliggjandi áskriftarlínur eða, til að tengja við nýjar áskriftarlínur, settu staðlaðan áskriftarpakka með notkunartengdri línu á vöru hennar.';
        CheckEntryTxt: Label 'Entry %1 was not connected. Check that it names the right Subscription and connect method, that the Subscription has a free usage based line or its item has a standard Subscription Package with one, and that the item is not blocked.', Comment = '%1 = entry number||is-IS=Færsla %1 var ekki tengd. Athugaðu að hún vísi á rétta áskrift og réttan tengimáta, að áskriftin hafi lausa notkunartengda línu eða að vara hennar hafi staðlaðan áskriftarpakka með slíkri línu og að varan sé ekki lokuð.';
        RetryTxt: Label 'Then retry Subscription.Usage.ConnectSubscriptions.', Comment = 'is-IS=Reyndu síðan Subscription.Usage.ConnectSubscriptions aftur.';
        ResetRetryTxt: Label 'Then clear Processing Status on the entry, because Business Central does not retry an entry in error, and retry Subscription.Usage.ConnectSubscriptions.', Comment = 'is-IS=Hreinsaðu síðan vinnslustöðu færslunnar, því Business Central reynir ekki aftur við færslu í villu, og reyndu Subscription.Usage.ConnectSubscriptions aftur.';
        MicrosoftTextTxt: Label 'Message from Microsoft: ''%1''', Comment = '%1 = the text Microsoft stored on the entry||is-IS=Skilaboð frá Microsoft: ''%1''';
    begin
        // Microsoft stores a reason together with Error and leaves the text standing when the status is cleared, so without Error it
        // belongs to an earlier attempt.
        if UsageDataSubscription."Processing Status" = UsageDataSubscription."Processing Status"::Error then begin
            UsageDataSubscription.CalcFields(Reason);
            MicrosoftText := Helper.ReadStoredReason(UsageDataSubscription, UsageDataSubscription.FieldNo(Reason), UsageDataSubscription."Reason (Preview)");
        end;

        // With New Subscription Lines a missing usage based line is normal, so it explains the skip only when Microsoft gave no other reason.
        if ((MicrosoftText = '') or (UsageDataSubscription."Connect to Sub. Header Method" = Enum::"Connect To SO Method"::"Existing Service Commitments")) and
            HasNoFreeUsageLine(UsageDataSubscription."Connect to Sub. Header No.")
        then
            ReasonText := StrSubstNo(NoUsageLineTxt, UsageDataSubscription."Entry No.", UsageDataSubscription."Connect to Sub. Header No.")
        else
            ReasonText := StrSubstNo(CheckEntryTxt, UsageDataSubscription."Entry No.");

        if UsageDataSubscription."Processing Status" = UsageDataSubscription."Processing Status"::Error then
            ReasonText += ' ' + ResetRetryTxt
        else
            ReasonText += ' ' + RetryTxt;
        if MicrosoftText <> '' then
            ReasonText += ' ' + StrSubstNo(MicrosoftTextTxt, MicrosoftText);
    end;

    local procedure HasNoFreeUsageLine(SubscriptionHeaderNo: Code[20]): Boolean
    var
        SubscriptionLine: Record "Subscription Line";
    begin
        if SubscriptionHeaderNo = '' then
            exit(false);
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeaderNo);
        SubscriptionLine.SetRange("Usage Based Billing", true);
        SubscriptionLine.SetRange("Supplier Reference Entry No.", 0);
        exit(SubscriptionLine.IsEmpty());
    end;
}
