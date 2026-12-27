namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;

/// <summary>
/// Implements the <c>Subscription.Billing.CreateDocuments</c> Bifrost message type.
/// Turns the unbilled proposal lines standing under a Billing Template into documents in one
/// bulk run. A plain Data.Records.Set cannot do this because creating documents from proposal
/// lines involves grouping lines onto the right header, copying amounts and dimensions, and
/// stamping each Billing Line with the document it produced - all of which is owned by
/// Microsoft's "Create Billing Documents" codeunit.
/// </summary>
codeunit 10035046 "Sub Bil CrDocs Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori", "Msg Confirm ori"
{
    TableNo = "Message Argument ori";

    var
        ContractParts: Codeunit "Sub Contract Parts ori";
        Helper: Codeunit "Sub Helper ori";
        ExistingTemplateTxt: Label 'An existing billing template code.', Comment = 'is-IS=Kóði fyrirliggjandi reikningssniðmáts.';
        CorrectTemplateTxt: Label 'Correct billingTemplateCode and resend the request.', Comment = 'is-IS=Leiðréttu billingTemplateCode og sendu beiðnina aftur.';
        TemplateNotFoundErr: Label 'The Billing Template ''%1'' does not exist.', Comment = '%1 = billing template code||is-IS=Reikningssniðmátið ''%1'' er ekki til.';
        MixedPartnerErr: Label 'You can create documents only for one type of partner at a time. Billing Template ''%1'' currently has both customer and vendor proposal lines pending.', Comment = '%1 = billing template code||is-IS=Aðeins er hægt að búa til skjöl fyrir eina tegund viðskiptaaðila í einu. Reikningssniðmátið ''%1'' er nú með bæði tillögulínur viðskiptamanna og lánardrottna í bið.';
        InvalidGroupByErr: Label 'The parameter ''groupBy'' must be either ''Contract'' or ''Customer''.', Comment = 'is-IS=Færibreytan ''groupBy'' verður að vera annaðhvort ''Contract'' eða ''Customer''.';
        GroupByCustomerOnlyErr: Label '''groupBy'' = ''Customer'' only applies when the pending proposal lines belong to customer contracts.', Comment = 'is-IS=''groupBy'' = ''Customer'' á aðeins við þegar óafgreiddar tillögulínur tilheyra áskriftarsamningum viðskiptamanna.';
        NothingPendingMsg: Label 'There are no unbilled proposal lines for Billing Template ''%1''. Run Subscription.Billing.CreateProposal first.', Comment = '%1 = billing template code||is-IS=Það eru engar óreikningsfærðar tillögulínur fyrir reikningssniðmátið ''%1''. Keyrðu Subscription.Billing.CreateProposal fyrst.';
        NotRolledBackErr: Label 'The billing run failed after Business Central had already created the documents listed in ''documents''. Business Central commits each document as it is created, so those documents still exist and were not rolled back. Review them before running this template again. Underlying error: %1', Comment = '%1 = the underlying Business Central error||is-IS=Reikningskeyrslan mistókst eftir að Business Central hafði þegar búið til skjölin sem talin eru upp í ''documents''. Business Central staðfestir hvert skjal um leið og það verður til, svo þau skjöl eru enn til og hafa ekki verið afturkölluð. Yfirfarðu þau áður en þetta sniðmát er keyrt aftur. Undirliggjandi villa: %1';
        DescriptionLbl: Label 'Turns the unbilled Billing Line rows under a Billing Template into sales or purchase documents. Reports the documents created and how many proposal lines were processed.', MaxLength = 250, Comment = 'is-IS=Umbreytir óreikningsfærðum reikningslínum undir reikningssniðmáti í sölu- eða innkaupaskjöl. Skilar þeim skjölum sem urðu til og fjölda tillögulína sem unnið var úr.';

    procedure IsEnabled(): Boolean
    var
        Configured: Codeunit "Sub Configured ori";
    begin
        exit(Configured.IsConfigured());
    end;

    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Billing Template");
    end;

    procedure GetDescription() Description: Text[250]
    begin
        exit(DescriptionLbl);
    end;

    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'create billing documents, bill all contracts, run the billing, turn proposal into invoices, create sales invoices from proposal, create purchase invoices from proposal, post billing documents, recurring billing run', Comment = 'is-IS=stofna reikningsskjöl, reikningsfæra alla samninga, keyra reikningagerð, breyta tillögu í reikninga, stofna sölureikninga út frá tillögu, stofna innkaupareikninga út frá tillögu, bóka reikningsskjöl, endurtekin reikningagerð';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Create billing documents: turns the unbilled proposal lines of a Billing Template into sales or purchase documents, one per contract or one per customer, and can post the sales documents. Irreversible. Create the proposal first with Subscription.Billing.CreateProposal; look before you run with Subscription.Billing.PreviewDocuments; post purchase documents with Subscription.Billing.PostDocuments.', Comment = 'is-IS=Stofna reikningsskjöl: breytir óreikningsfærðum tillögulínum reikningssniðmáts í sölu- eða innkaupaskjöl, eitt fyrir hvern samning eða eitt fyrir hvern viðskiptamann, og getur bókað söluskjölin. Óafturkræf aðgerð. Fyrst þarf að gera tillögu með Subscription.Billing.CreateProposal; til að skoða áður en keyrt er skal nota Subscription.Billing.PreviewDocuments; innkaupaskjöl eru bókuð með Subscription.Billing.PostDocuments.';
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
        Parameters := ContractParts.BillingDocumentsParameters();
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

    /// <summary>Refuses a Billing Template that does not exist before a confirmation is asked for; otherwise counts as Foundation does.</summary>
    /// <param name="Argument">The request to preview.</param>
    /// <param name="Count">Receives the number of records in scope.</param>
    /// <param name="Summary">Receives the localized definition of the count.</param>
    /// <returns>False when the named Billing Template does not exist.</returns>
    procedure GetConfirmCount(var Argument: Record "Message Argument ori"; var Count: Integer; var Summary: Text): Boolean
    var
        BillingTemplate: Record "Billing Template";
        DefaultConfirm: Codeunit "Default Confirm ori";
        TemplateCode: Text;
    begin
        TemplateCode := Argument.Subject;
        if TemplateCode = '' then
            TemplateCode := Helper.GetText(Argument.GetRequestJson(), 'billingTemplateCode', false);
        // This runs outside the isolated write. Without read permission the write itself answers with the missing permission.
        if (TemplateCode <> '') and (StrLen(TemplateCode) <= MaxStrLen(BillingTemplate.Code)) and BillingTemplate.ReadPermission() then
            if not BillingTemplate.Get(CopyStr(TemplateCode, 1, MaxStrLen(BillingTemplate.Code))) then begin
                Argument.RespondWithError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(TemplateNotFoundErr, TemplateCode), 'billingTemplateCode', TemplateCode,
                    ExistingTemplateTxt, CorrectTemplateTxt);
                exit(false);
            end;
        exit(DefaultConfirm.GetConfirmCount(Argument, Count, Summary));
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
        Examples.Add(ContractMgt.Example('Create documents without posting',
            '{"type":"Subscription.Billing.CreateDocuments","subject":"MONTHLY","data":{"postDocuments":false}}',
            '{"status":"Success","billingTemplateCode":"MONTHLY","billingLinesProcessed":12,"documentCount":5,"documents":[{"documentType":"Invoice","documentNo":"INV-000123","contractNo":"CC000010"}]}'));
        exit(true);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Turns every unbilled Billing Line (Document Type None) under a Billing Template into sales or purchase documents, one per contract by default. Run ' +
            'Subscription.Billing.CreateProposal first.';
        exit(true);
    end;

    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := ('The run is not atomic. Business Central commits each document as it creates it, so a failure part way, such as a posting error on one document, ' +
            'leaves the earlier documents standing. The call then answers status Error together with the surviving documents and rolledBack false. Errors raised ' +
            'before Business Central is called (an unknown template, mixed partners, an invalid groupBy) write nothing. A posted document is read back from ' +
            'the billing archive and carries posted true. A mix of customer and vendor proposal lines is always refused. ' +
            'Subscription.Billing.DeleteDocuments deletes the unposted documents and returns their lines to the proposal. ' +
            'A posted document cannot be undone by these types: cancel or correct the posted invoice or credit memo instead, for example with Sales.SalesInvoice.Cancel or Sales.SalesInvoice.Correct. ' +
            ContractParts.BooleanNote()).TrimEnd();
        exit(true);
    end;

    local procedure ContractType(): Text
    begin
        exit('Subscription.Billing.CreateDocuments');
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

        if not Codeunit.Run(Codeunit::"Sub Bil CrDocs Impl ori", Argument) then
            Argument.RespondWithLastError();
    end;

    /// <summary>Processes the pending proposal lines into documents. Called directly, or by OnRun when ExecuteBifrostTask runs this codeunit in its own transaction.</summary>
    procedure PerformWrite(var Argument: Record "Message Argument ori")
    var
        PostingContext: Codeunit "Sub Posting Context ori";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        DocumentsArray: JsonArray;
        BillingLinesProcessed: Integer;
        DocumentCount: Integer;
        BillingTemplateCode: Code[20];
        DocumentDate: Date;
        PostingDate: Date;
        PostDocuments: Boolean;
        GroupBy: Text;
        FailureReason: Text;
        FailedDocumentNo: Text;
        ExpectedPostTxt: Label 'A document Business Central can create and post.', Comment = 'is-IS=Skjal sem Business Central getur stofnað og bókað.';
        ReviewDocumentTxt: Label 'Review the named document and the underlying Business Central error before retrying. Documents listed in the response still exist.', Comment = 'is-IS=Yfirfarðu tilgreint skjal og undirliggjandi villu Business Central áður en þú reynir aftur. Skjöl sem talin eru upp í svarinu eru enn til.';
    begin
        Argument.AssertIsLicensed();
        RequestJson := Argument.GetRequestJson();
        BillingTemplateCode := Helper.GetSubjectOr(RequestJson, 'billingTemplateCode', Argument, true);
        DocumentDate := Helper.GetDateOrDefault(RequestJson, 'documentDate', WorkDate());
        PostingDate := Helper.GetDateOrDefault(RequestJson, 'postingDate', WorkDate());
        PostDocuments := Helper.GetBoolean(RequestJson, 'postDocuments', false);
        GroupBy := Helper.GetText(RequestJson, 'groupBy', false);

        Argument.SetErrorContext('billingTemplateCode', ExpectedPostTxt, ReviewDocumentTxt);
        BindSubscription(PostingContext);
        if DoCreateDocumentsFromProposal(BillingTemplateCode, DocumentDate, PostingDate, PostDocuments, GroupBy, BillingLinesProcessed, DocumentCount, DocumentsArray, FailureReason) then begin
            UnbindSubscription(PostingContext);
            Argument.ClearErrorContext();
            ResponseJson.Add('status', 'Success');
            ResponseJson.Add('billingTemplateCode', BillingTemplateCode);
            ResponseJson.Add('message', StrSubstNo(NothingPendingMsg, BillingTemplateCode));
            ResponseJson.Add('billingLinesProcessed', 0);
            ResponseJson.Add('documentCount', 0);
            ResponseJson.Add('documents', DocumentsArray);
            Helper.RespondWithSuccess(Argument, ResponseJson);
            exit;
        end;

        Argument.ClearErrorContext();
        FailedDocumentNo := PostingContext.GetDocumentNo();
        UnbindSubscription(PostingContext);
        if FailureReason <> '' then begin
            ResponseJson.Add('status', 'Error');
            ResponseJson.Add('error', StrSubstNo(NotRolledBackErr, FailureReason));
            ResponseJson.Add('code', 'BusinessCentralError');
            if FailedDocumentNo <> '' then begin
                ResponseJson.Add('parameter', 'documentNo');
                ResponseJson.Add('received', FailedDocumentNo);
                ResponseJson.Add('documentNo', FailedDocumentNo);
            end else begin
                ResponseJson.Add('parameter', 'billingTemplateCode');
                ResponseJson.Add('received', BillingTemplateCode);
            end;
            ResponseJson.Add('expected', ExpectedPostTxt);
            ResponseJson.Add('nextStep', ReviewDocumentTxt);
            ResponseJson.Add('billingTemplateCode', BillingTemplateCode);
            ResponseJson.Add('billingLinesProcessed', BillingLinesProcessed);
            ResponseJson.Add('documentCount', DocumentCount);
            ResponseJson.Add('documents', DocumentsArray);
            ResponseJson.Add('rolledBack', false);
            Argument.SetResponseJson(ResponseJson);
            Argument."Content Type" := Argument.GetContentTypeJson();
            exit;
        end;

        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('billingTemplateCode', BillingTemplateCode);
        ResponseJson.Add('billingLinesProcessed', BillingLinesProcessed);
        ResponseJson.Add('documentCount', DocumentCount);
        ResponseJson.Add('documents', DocumentsArray);
        if PostDocuments then
            ResponseJson.Add('posted', true);
        Helper.RespondWithSuccess(Argument, ResponseJson);
    end;

    /// <summary>
    /// Shared implementation for the write and preview paths. Returns true when there was nothing
    /// pending to process (BillingLinesProcessed and DocumentCount are then left at 0).
    /// </summary>
    procedure CreateDocumentsFromProposal(BillingTemplateCode: Code[20]; DocumentDate: Date; PostingDate: Date; PostDocuments: Boolean; GroupBy: Text; var BillingLinesProcessed: Integer; var DocumentCount: Integer; var DocumentsArray: JsonArray; var FailureReason: Text) NothingPending: Boolean
    var
        TempUnlicensedArgument: Record "Message Argument ori" temporary;
    begin
        // Released public signature, kept for compatibility. It has no licensed caller, so it refuses:
        // the supported execution path is the licensed message Subscription.Billing.CreateDocuments.
        TempUnlicensedArgument.AssertIsLicensed();
        exit(DoCreateDocumentsFromProposal(BillingTemplateCode, DocumentDate, PostingDate, PostDocuments, GroupBy, BillingLinesProcessed, DocumentCount, DocumentsArray, FailureReason));
    end;

    local procedure DoCreateDocumentsFromProposal(BillingTemplateCode: Code[20]; DocumentDate: Date; PostingDate: Date; PostDocuments: Boolean; GroupBy: Text; var BillingLinesProcessed: Integer; var DocumentCount: Integer; var DocumentsArray: JsonArray; var FailureReason: Text): Boolean
    var
        BillingTemplate: Record "Billing Template";
        BillingLine: Record "Billing Line";
        BillingLineArchive: Record "Billing Line Archive";
        CreateBillingDocuments: Codeunit "Create Billing Documents";
        DocumentJson: JsonObject;
        // Dictionaries, not lists: every one of these is asked "have I seen this already?" once per
        // Billing Line row, and a list answers that by walking everything it already holds.
        DistinctDocumentNos: Dictionary of [Code[20], Boolean];
        DistinctComboKeys: Dictionary of [Text, Boolean];
        ProcessedEntryNos: Dictionary of [Integer, Boolean];
        ArchiveWatermarkEntryNo: Integer;
        ActualPartner: Enum "Service Partner";
        HasCustomerLines: Boolean;
        HasVendorLines: Boolean;
        ComboKey: Text;
    begin
        if not BillingTemplate.Get(BillingTemplateCode) then
            Helper.RaiseRefusal("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(TemplateNotFoundErr, BillingTemplateCode), 'billingTemplateCode', Format(BillingTemplateCode, 0, 9));

        BillingLine.SetRange("Billing Template Code", BillingTemplateCode);
        BillingLine.SetRange("Document Type", Enum::"Rec. Billing Document Type"::None);
        BillingLinesProcessed := BillingLine.Count();
        if BillingLinesProcessed = 0 then
            exit(true);

        // Only whether there are any, never how many - so ask the question that stops at the first row.
        BillingLine.SetRange(Partner, Enum::"Service Partner"::Customer);
        HasCustomerLines := not BillingLine.IsEmpty();
        BillingLine.SetRange(Partner, Enum::"Service Partner"::Vendor);
        HasVendorLines := not BillingLine.IsEmpty();
        if HasCustomerLines and HasVendorLines then
            Helper.RaiseRefusal("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(MixedPartnerErr, BillingTemplateCode), 'billingTemplateCode', Format(BillingTemplateCode, 0, 9));
        if HasVendorLines then
            ActualPartner := Enum::"Service Partner"::Vendor
        else
            ActualPartner := Enum::"Service Partner"::Customer;

        case UpperCase(GroupBy) of
            '', 'CONTRACT':
                CreateBillingDocuments.SetBillingGroupingPerContract(ActualPartner);
            'CUSTOMER':
                begin
                    if ActualPartner <> Enum::"Service Partner"::Customer then
                        Helper.RaiseRefusal("Bifrost Error Code ori"::PreconditionFailed, GroupByCustomerOnlyErr, 'groupBy', GroupBy);
                    CreateBillingDocuments.SetCustomerRecurringBillingGrouping(Enum::"Customer Rec. Billing Grouping"::"Bill-to Customer No.");
                end;
            else
                Helper.RaiseRefusal("Bifrost Error Code ori"::InvalidParameter, InvalidGroupByErr, 'groupBy', GroupBy);
        end;

        CreateBillingDocuments.SetDocumentDataFromRequestPage(DocumentDate, PostingDate, PostDocuments, false);
        CreateBillingDocuments.SetSkipRequestPageSelection(true);

        BillingLine.Reset();
        BillingLine.SetRange("Billing Template Code", BillingTemplateCode);
        BillingLine.SetRange("Document Type", Enum::"Rec. Billing Document Type"::None);
        // Remember which proposal rows this run is about to consume, so the response reports only
        // the documents they became. Reading every billed row under the template afterwards would
        // also name documents an earlier run produced.
        BillingLine.SetLoadFields("Entry No.");
        if BillingLine.FindSet() then
            repeat
                ProcessedEntryNos.Set(BillingLine."Entry No.", true);
            until BillingLine.Next() = 0;

        // Posting a document archives its Billing Line rows, so the rows this run consumed would
        // simply vanish from Billing Line and the response would name no documents at all. Note
        // where the archive ends too, and read the posted documents back from the rows added to it.
        BillingLineArchive.Reset();
        if BillingLineArchive.FindLast() then
            ArchiveWatermarkEntryNo := BillingLineArchive."Entry No."
        else
            ArchiveWatermarkEntryNo := 0;

        BillingLine.Reset();
        BillingLine.SetRange("Billing Template Code", BillingTemplateCode);
        BillingLine.SetRange("Document Type", Enum::"Rec. Billing Document Type"::None);
        // Run the instance configured above. Codeunit.Run(Codeunit::"Create Billing Documents", ...)
        // would start a fresh instance instead, losing SetSkipRequestPageSelection and opening the
        // interactive "Create Customer Billing Docs" request page - which fails outright in an
        // unattended session, where no client is there to answer it.
        // Microsoft's document creation commits each document as it goes, so a failure part way
        // through - a posting error on the third of five documents, say - leaves the earlier ones
        // standing. An ordinary Error() here would roll back nothing but this codeunit's own work
        // and tell the caller nothing about what survived. Catch it instead, read back what was
        // created, and report both together.
        if not CreateBillingDocuments.Run(BillingLine) then
            FailureReason := GetLastErrorText();

        BillingLine.Reset();
        BillingLine.SetRange("Billing Template Code", BillingTemplateCode);
        BillingLine.SetFilter("Document Type", '<>%1', Enum::"Rec. Billing Document Type"::None);
        BillingLine.SetLoadFields("Document Type", "Document No.", "Subscription Contract No.");
        if BillingLine.FindSet() then
            repeat
                if ProcessedEntryNos.ContainsKey(BillingLine."Entry No.") then begin
                    ComboKey := Helper.FormatDocumentType(BillingLine."Document Type") + '|' + BillingLine."Document No." + '|' + BillingLine."Subscription Contract No.";
                    if not DistinctComboKeys.ContainsKey(ComboKey) then begin
                        DistinctComboKeys.Add(ComboKey, true);

                        Clear(DocumentJson);
                        DocumentJson.Add('documentType', Helper.FormatDocumentType(BillingLine."Document Type"));
                        DocumentJson.Add('documentNo', BillingLine."Document No.");
                        DocumentJson.Add('contractNo', BillingLine."Subscription Contract No.");
                        DocumentsArray.Add(DocumentJson);
                    end;
                    if not DistinctDocumentNos.ContainsKey(BillingLine."Document No.") then
                        DistinctDocumentNos.Add(BillingLine."Document No.", true);
                end;
            until BillingLine.Next() = 0;

        BillingLineArchive.Reset();
        BillingLineArchive.SetFilter("Entry No.", '>%1', ArchiveWatermarkEntryNo);
        BillingLineArchive.SetRange("Billing Template Code", BillingTemplateCode);
        BillingLineArchive.SetLoadFields("Document Type", "Document No.", "Subscription Contract No.");
        if BillingLineArchive.FindSet() then
            repeat
                ComboKey := Helper.FormatDocumentType(BillingLineArchive."Document Type") + '|' + BillingLineArchive."Document No." + '|' + BillingLineArchive."Subscription Contract No.";
                if not DistinctComboKeys.ContainsKey(ComboKey) then begin
                    DistinctComboKeys.Add(ComboKey, true);

                    Clear(DocumentJson);
                    DocumentJson.Add('documentType', Helper.FormatDocumentType(BillingLineArchive."Document Type"));
                    DocumentJson.Add('documentNo', BillingLineArchive."Document No.");
                    DocumentJson.Add('contractNo', BillingLineArchive."Subscription Contract No.");
                    DocumentJson.Add('posted', true);
                    DocumentsArray.Add(DocumentJson);
                end;
                if not DistinctDocumentNos.ContainsKey(BillingLineArchive."Document No.") then
                    DistinctDocumentNos.Add(BillingLineArchive."Document No.", true);
            until BillingLineArchive.Next() = 0;

        DocumentCount := DistinctDocumentNos.Count();
        exit(false);
    end;
}
