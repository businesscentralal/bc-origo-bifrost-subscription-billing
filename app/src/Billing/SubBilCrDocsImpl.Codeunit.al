namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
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
        CreateUnpostedTxt: Label 'To create the documents without posting them, send the same request with postDocuments = false.', Comment = 'is-IS=Sendu sömu beiðni með postDocuments = false til að stofna skjölin án þess að bóka þau.';
        ExistingTemplateTxt: Label 'An existing billing template code.', Comment = 'is-IS=Kóði fyrirliggjandi reikningssniðmáts.';
        CorrectTemplateTxt: Label 'Correct billingTemplateCode and resend the request.', Comment = 'is-IS=Leiðréttu billingTemplateCode og sendu beiðnina aftur.';
        TemplateNotFoundErr: Label 'The Billing Template ''%1'' does not exist.', Comment = '%1 = billing template code||is-IS=Reikningssniðmátið ''%1'' er ekki til.';
        MixedPartnerErr: Label 'You can create documents only for one type of partner at a time. Billing Template ''%1'' currently has both customer and vendor proposal lines pending.', Comment = '%1 = billing template code||is-IS=Aðeins er hægt að búa til skjöl fyrir eina tegund viðskiptaaðila í einu. Reikningssniðmátið ''%1'' er nú með bæði tillögulínur viðskiptamanna og lánardrottna í bið.';
        InvalidGroupByErr: Label 'The parameter ''groupBy'' must be either ''Contract'' or ''Customer''.', Comment = 'is-IS=Færibreytan ''groupBy'' verður að vera annaðhvort ''Contract'' eða ''Customer''.';
        GroupByCustomerOnlyErr: Label '''groupBy'' = ''Customer'' only applies when the pending proposal lines belong to customer contracts.', Comment = 'is-IS=''groupBy'' = ''Customer'' á aðeins við þegar óafgreiddar tillögulínur tilheyra áskriftarsamningum viðskiptamanna.';
        NothingPendingMsg: Label 'There are no unbilled proposal lines for Billing Template ''%1''. Run Subscription.Billing.CreateProposal first.', Comment = '%1 = billing template code||is-IS=Það eru engar óreikningsfærðar tillögulínur fyrir reikningssniðmátið ''%1''. Keyrðu Subscription.Billing.CreateProposal fyrst.';
        NotRolledBackErr: Label 'The billing run failed after Business Central had already created the documents listed in ''documents''. Business Central commits each document as it is created, so those documents still exist and were not rolled back. Review them before running this template again. Underlying error: %1', Comment = '%1 = the underlying Business Central error||is-IS=Reikningskeyrslan mistókst eftir að Business Central hafði þegar búið til skjölin sem talin eru upp í ''documents''. Business Central staðfestir hvert skjal um leið og það verður til, svo þau skjöl eru enn til og hafa ekki verið afturkölluð. Yfirfarðu þau áður en þetta sniðmát er keyrt aftur. Undirliggjandi villa: %1';
        NothingCreatedErr: Label 'No document was created and the proposal is unchanged. Message from Microsoft: ''%1''', Comment = '%1 = the underlying Business Central error||is-IS=Ekkert skjal var búið til og tillagan er óbreytt. Skilaboð frá Microsoft: ''%1''';
        CorrectCauseTxt: Label 'Correct what the message from Microsoft names, then send the same request again.', Comment = 'is-IS=Leiðréttu það sem skilaboðin frá Microsoft nefna og sendu svo sömu beiðni aftur.';
        CustomerBlockedTxt: Label 'Customer %1 is blocked. Remove the block, then send the same request again.', Comment = '%1 = customer number||is-IS=Viðskiptamaður %1 er lokaður. Fjarlægðu lokunina og sendu svo sömu beiðni aftur.';
        VendorBlockedTxt: Label 'Vendor %1 is blocked. Remove the block, then send the same request again.', Comment = '%1 = vendor number||is-IS=Lánardrottinn %1 er lokaður. Fjarlægðu lokunina og sendu svo sömu beiðni aftur.';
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
        Notes := ('The run is not atomic. When it fails, for example on a posting error on one document, Business Central may already have saved some documents; the documents list and rolledBack say what remains. ' +
            'With documents in the list, the answer has status Error and rolledBack false, and those documents still exist. With an empty list, rolledBack is true: no document was created, the proposal is unchanged, ' +
            'and nextStep names the customer or vendor whose block stops the document, if there is one. Errors raised ' +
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
        PostingGate: Codeunit "Sub Posting Gate ori";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        DocumentsArray: JsonArray;
        BillingLinesProcessed: Integer;
        DocumentCount: Integer;
        BillingTemplateCode: Code[20];
        DocumentDate: Date;
        PostingDate: Date;
        PostDocuments: Boolean;
        NothingCreated: Boolean;
        PostingDenied: Boolean;
        NothingPending: Boolean;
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
        NothingPending := DoCreateDocumentsFromProposal(BillingTemplateCode, DocumentDate, PostingDate, PostDocuments, GroupBy, BillingLinesProcessed, DocumentCount, DocumentsArray, FailureReason, PostingDenied);
        if PostingDenied then begin
            UnbindSubscription(PostingContext);
            Argument.ClearErrorContext();
            PostingGate.AssertCanPost(Argument, CreateUnpostedTxt);
            exit;
        end;
        if NothingPending then begin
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
            NothingCreated := DocumentsArray.Count() = 0;
            if NothingCreated then
                ResponseJson.Add('error', StrSubstNo(NothingCreatedErr, FailureReason))
            else
                ResponseJson.Add('error', StrSubstNo(NotRolledBackErr, FailureReason));
            ResponseJson.Add('code', 'BusinessCentralError');
            // Without documents a number captured before the failure was rolled back, so it names nothing.
            if (FailedDocumentNo <> '') and not NothingCreated then begin
                ResponseJson.Add('parameter', 'documentNo');
                ResponseJson.Add('received', FailedDocumentNo);
                ResponseJson.Add('documentNo', FailedDocumentNo);
            end else begin
                ResponseJson.Add('parameter', 'billingTemplateCode');
                ResponseJson.Add('received', BillingTemplateCode);
            end;
            ResponseJson.Add('expected', ExpectedPostTxt);
            if NothingCreated then
                ResponseJson.Add('nextStep', GetNothingCreatedNextStep(BillingTemplateCode, GroupBy))
            else
                ResponseJson.Add('nextStep', ReviewDocumentTxt);
            ResponseJson.Add('billingTemplateCode', BillingTemplateCode);
            ResponseJson.Add('billingLinesProcessed', BillingLinesProcessed);
            ResponseJson.Add('documentCount', DocumentCount);
            ResponseJson.Add('documents', DocumentsArray);
            ResponseJson.Add('rolledBack', NothingCreated);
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
    /// Returns the next step for a run that failed without creating a document. The customers and vendors of the
    /// pending lines are read in the order in which Microsoft creates the documents, and the first one that stops a
    /// document decides: its block is named, unless it is a privacy block, which no text may advise removing.
    /// </summary>
    /// <param name="BillingTemplateCode">The Billing Template whose pending lines were run.</param>
    /// <param name="GroupBy">The groupBy value of the request.</param>
    /// <returns>The localized next step.</returns>
    internal procedure GetNothingCreatedNextStep(BillingTemplateCode: Code[20]; GroupBy: Text) NextStep: Text
    var
        TempPendingDocument: Record "Billing Line" temporary;
        PerCustomer: Boolean;
    begin
        PerCustomer := UpperCase(GroupBy) = 'CUSTOMER';
        if not CollectPendingDocuments(BillingTemplateCode, PerCustomer, TempPendingDocument) then
            exit(CorrectCauseTxt);

        TempPendingDocument.Reset();
        if PerCustomer then
            TempPendingDocument.SetCurrentKey("Partner No.", "Currency Code", "Detail Overview")
        else
            TempPendingDocument.SetCurrentKey("Subscription Contract No.");
        if TempPendingDocument.FindSet() then
            repeat
                if PartnerStopsDocument(TempPendingDocument, PerCustomer, NextStep) then
                    exit(NextStep);
            until TempPendingDocument.Next() = 0;
        exit(CorrectCauseTxt);
    end;

    /// <summary>Collects one row per document Microsoft would create, with the total that decides between invoice and credit memo. Returns false when a contract cannot be read.</summary>
    local procedure CollectPendingDocuments(BillingTemplateCode: Code[20]; PerCustomer: Boolean; var TempPendingDocument: Record "Billing Line" temporary): Boolean
    var
        BillingLine: Record "Billing Line";
        CustomerContract: Record "Customer Subscription Contract";
    begin
        if PerCustomer and not CustomerContract.ReadPermission() then
            exit(false);
        CustomerContract.SetLoadFields("Bill-to Customer No.", "Currency Code", "Detail Overview");
        BillingLine.SetCurrentKey("Billing Template Code", "Subscription Contract No.");
        BillingLine.SetRange("Billing Template Code", BillingTemplateCode);
        BillingLine.SetRange("Document Type", Enum::"Rec. Billing Document Type"::None);
        BillingLine.SetLoadFields(Partner, "Subscription Contract No.", Amount);
        if BillingLine.FindSet() then
            repeat
                if PerCustomer then begin
                    if CustomerContract."No." <> BillingLine."Subscription Contract No." then
                        if not CustomerContract.Get(BillingLine."Subscription Contract No.") then
                            exit(false);
                    TempPendingDocument.SetRange("Partner No.", CustomerContract."Bill-to Customer No.");
                    TempPendingDocument.SetRange("Currency Code", CustomerContract."Currency Code");
                    TempPendingDocument.SetRange("Detail Overview", CustomerContract."Detail Overview");
                end else
                    TempPendingDocument.SetRange("Subscription Contract No.", BillingLine."Subscription Contract No.");
                if TempPendingDocument.FindFirst() then begin
                    TempPendingDocument.Amount += BillingLine.Amount;
                    TempPendingDocument.Modify(false);
                end else begin
                    TempPendingDocument.Init();
                    TempPendingDocument."Entry No." := BillingLine."Entry No.";
                    TempPendingDocument.Partner := BillingLine.Partner;
                    TempPendingDocument."Subscription Contract No." := BillingLine."Subscription Contract No.";
                    if PerCustomer then begin
                        TempPendingDocument."Partner No." := CustomerContract."Bill-to Customer No.";
                        TempPendingDocument."Currency Code" := CustomerContract."Currency Code";
                        TempPendingDocument."Detail Overview" := CustomerContract."Detail Overview";
                    end;
                    TempPendingDocument.Amount := BillingLine.Amount;
                    TempPendingDocument.Insert(false);
                end;
            until BillingLine.Next() = 0;
        exit(true);
    end;

    /// <summary>Returns true when a partner of the document decides the next step, checked in the order in which Microsoft validates them on the document.</summary>
    local procedure PartnerStopsDocument(PendingDocument: Record "Billing Line"; PerCustomer: Boolean; var NextStep: Text): Boolean
    var
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        IsInvoice: Boolean;
    begin
        IsInvoice := PendingDocument.Amount >= 0;
        if PerCustomer then
            exit(CustomerStopsDocument(PendingDocument."Partner No.", IsInvoice, NextStep));

        NextStep := CorrectCauseTxt;
        if PendingDocument.Partner = Enum::"Service Partner"::Vendor then begin
            if not VendorContract.ReadPermission() then
                exit(true);
            VendorContract.SetLoadFields("Pay-to Vendor No.", "Buy-from Vendor No.");
            if not VendorContract.Get(PendingDocument."Subscription Contract No.") then
                exit(true);
            if VendorStopsDocument(VendorContract."Pay-to Vendor No.", NextStep) then
                exit(true);
            exit(VendorStopsDocument(VendorContract."Buy-from Vendor No.", NextStep));
        end;

        if not CustomerContract.ReadPermission() then
            exit(true);
        CustomerContract.SetLoadFields("Sell-to Customer No.", "Bill-to Customer No.");
        if not CustomerContract.Get(PendingDocument."Subscription Contract No.") then
            exit(true);
        if CustomerStopsDocument(CustomerContract."Sell-to Customer No.", IsInvoice, NextStep) then
            exit(true);
        exit(CustomerStopsDocument(CustomerContract."Bill-to Customer No.", IsInvoice, NextStep));
    end;

    /// <summary>Applies the rule of Microsoft's Customer.CheckBlockedCustOnDocs for an unposted invoice or credit memo. A customer that cannot be read decides for the general next step.</summary>
    local procedure CustomerStopsDocument(CustomerNo: Code[20]; IsInvoice: Boolean; var NextStep: Text): Boolean
    var
        Customer: Record Customer;
    begin
        NextStep := CorrectCauseTxt;
        if not Customer.ReadPermission() then
            exit(true);
        Customer.SetLoadFields(Blocked, "Privacy Blocked");
        if not Customer.Get(CustomerNo) then
            exit(true);
        if Customer."Privacy Blocked" then
            exit(true);
        if (Customer.Blocked = Customer.Blocked::All) or ((Customer.Blocked = Customer.Blocked::Invoice) and IsInvoice) then begin
            NextStep := StrSubstNo(CustomerBlockedTxt, CustomerNo);
            exit(true);
        end;
        exit(false);
    end;

    /// <summary>Applies the rule of Microsoft's Vendor.CheckBlockedVendOnDocs for an unposted document. A vendor that cannot be read decides for the general next step.</summary>
    local procedure VendorStopsDocument(VendorNo: Code[20]; var NextStep: Text): Boolean
    var
        Vendor: Record Vendor;
    begin
        NextStep := CorrectCauseTxt;
        if not Vendor.ReadPermission() then
            exit(true);
        Vendor.SetLoadFields(Blocked, "Privacy Blocked");
        if not Vendor.Get(VendorNo) then
            exit(true);
        if Vendor."Privacy Blocked" then
            exit(true);
        if Vendor.Blocked = Vendor.Blocked::All then begin
            NextStep := StrSubstNo(VendorBlockedTxt, VendorNo);
            exit(true);
        end;
        exit(false);
    end;

    /// <summary>
    /// Shared implementation for the write and preview paths. Returns true when there was nothing
    /// pending to process (BillingLinesProcessed and DocumentCount are then left at 0).
    /// </summary>
    procedure CreateDocumentsFromProposal(BillingTemplateCode: Code[20]; DocumentDate: Date; PostingDate: Date; PostDocuments: Boolean; GroupBy: Text; var BillingLinesProcessed: Integer; var DocumentCount: Integer; var DocumentsArray: JsonArray; var FailureReason: Text) NothingPending: Boolean
    var
        TempUnlicensedArgument: Record "Message Argument ori" temporary;
        PostingDenied: Boolean;
    begin
        // Released public signature, kept for compatibility. It has no licensed caller, so it refuses:
        // the supported execution path is the licensed message Subscription.Billing.CreateDocuments.
        TempUnlicensedArgument.AssertIsLicensed();
        exit(DoCreateDocumentsFromProposal(BillingTemplateCode, DocumentDate, PostingDate, PostDocuments, GroupBy, BillingLinesProcessed, DocumentCount, DocumentsArray, FailureReason, PostingDenied));
    end;

    local procedure DoCreateDocumentsFromProposal(BillingTemplateCode: Code[20]; DocumentDate: Date; PostingDate: Date; PostDocuments: Boolean; GroupBy: Text; var BillingLinesProcessed: Integer; var DocumentCount: Integer; var DocumentsArray: JsonArray; var FailureReason: Text; var PostingDenied: Boolean): Boolean
    var
        BillingTemplate: Record "Billing Template";
        BillingLine: Record "Billing Line";
        BillingLineArchive: Record "Billing Line Archive";
        CreateBillingDocuments: Codeunit "Create Billing Documents";
        PostingGate: Codeunit "Sub Posting Gate ori";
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

        // Posting needs the posting set. Checked after every refusal of this app and before anything is configured or written.
        if PostDocuments and not PostingGate.HasPostingPermission() then begin
            PostingDenied := true;
            exit(false);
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
        // Microsoft's document creation can commit documents before the run is over, so a failure part
        // way through - a posting error on the third of five documents, say - can leave earlier ones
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
