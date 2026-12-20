namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.Purchases.Document;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;

/// <summary>
/// Implements the <c>Subscription.VendorContract.CreateInvoice</c> Bifrost message type.
/// Creates the vendor billing document (an unposted purchase invoice or credit memo) for the
/// due Subscription Lines of one vendor subscription contract.
/// A plain Data.Records.Set cannot do this because turning due lines into a purchase document
/// is a multi-step process owned by Microsoft's billing codeunits: an ad-hoc billing proposal
/// has to be built from the exact set of due lines, and only then can the document be created
/// from it - there is no single field to set that produces a purchase invoice.
/// </summary>
codeunit 10035043 "Sub Vend CrInvoice Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    TableNo = "Message Argument ori";

    var
        ContractParts: Codeunit "Sub Contract Parts ori";
        Helper: Codeunit "Sub Helper ori";
        ContractNotFoundErr: Label 'The Vendor Subscription Contract ''%1'' does not exist.', Comment = '%1 = contract number||is-IS=Áskriftarsamningur lánardrottins ''%1'' er ekki til.';
        ForeignPendingProposalErr: Label 'There are %1 pending billing proposal line(s) left over for a different subscription contract (''%2''). Clear or process that proposal before creating an invoice for ''%3''.', Comment = '%1 = row count, %2 = the other contract number, %3 = this contract number||is-IS=Það eru %1 óafgreiddar tillögulínur í reikningstillögu fyrir annan áskriftarsamning (''%2''). Hreinsaðu eða vinndu úr þeirri tillögu áður en reikningur er búinn til fyrir ''%3''.';
        NothingDueMsg: Label 'No Subscription Lines were due for billing on or before %1 for contract %2.', Comment = '%1 = billing date, %2 = contract no.||is-IS=Engar áskriftarlínur voru komnar á gjalddaga til reikningsfærslu á eða fyrir %1 fyrir samning %2.';
        NothingNewMsg: Label 'Nothing new could be billed for contract %1. Its due Subscription Lines already sit on a billing proposal or on an unposted document - post or clear those first.', Comment = '%1 = contract number||is-IS=Ekkert nýtt var hægt að reikningsfæra fyrir samning %1. Gjaldfallnar áskriftarlínur hans eru þegar á reikningstillögu eða óbókuðu skjali - bókaðu þær eða hreinsaðu þær fyrst.';
        DescriptionLbl: Label 'Creates an unposted purchase invoice or credit memo for the due Subscription Lines of a vendor subscription contract. Never posts the document.', MaxLength = 250, Comment = 'is-IS=Býr til óbókaðan innkaupareikning eða kreditreikning fyrir gjaldfallnar áskriftarlínur áskriftarsamnings lánardrottins. Skjalið er aldrei bókað.';

    procedure IsEnabled(): Boolean
    var
        Configured: Codeunit "Sub Configured ori";
    begin
        exit(Configured.IsConfigured());
    end;

    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Vendor Subscription Contract");
    end;

    procedure GetDescription() Description: Text[250]
    begin
        exit(DescriptionLbl);
    end;

    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'invoice a vendor contract, bill vendor contract, create purchase invoice from contract, vendor subscription invoice, create purchase credit memo from contract, purchase invoice for subscription, bill vendor subscription, create vendor contract invoice', Comment = 'is-IS=reikningsfæra samning lánardrottins, reikningsfæra áskriftarsamning lánardrottins, stofna innkaupareikning út frá samningi, áskriftarreikningur lánardrottins, stofna innkaupakreditreikning út frá samningi, innkaupareikningur vegna áskriftar, reikningsfæra áskrift lánardrottins, stofna samningsreikning lánardrottins';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Create a vendor contract purchase invoice: bills the due Subscription Lines of one Vendor Subscription Contract into an unposted purchase invoice or credit memo and never posts it. Writes. Microsoft commits each document. Check first with Subscription.VendorContract.PreviewInvoice; to add lines to an existing invoice use Subscription.VendorContract.AddLinesToInvoice.', Comment = 'is-IS=Stofna innkaupareikning fyrir samning lánardrottins: reikningsfærir gjaldfallnar áskriftarlínur eins áskriftarsamnings lánardrottins á óbókaðan innkaupareikning eða kreditreikning og bókar hann aldrei. Skrifar. Microsoft vistar hvert skjal. Fyrst er athugað með Subscription.VendorContract.PreviewInvoice; til að bæta línum við fyrirliggjandi reikning skal nota Subscription.VendorContract.AddLinesToInvoice.';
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
        Parameters := ContractParts.InvoiceParameters('Vendor Subscription Contract', true, true);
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
        Examples.Add(ContractMgt.Example('Bill a vendor contract with the vendor''s invoice number',
            '{"type":"Subscription.VendorContract.CreateInvoice","subject":"VC000010","data":{"billingDate":"2026-08-31","vendorInvoiceNo":"INV-2026-0912"}}',
            '{"status":"Success","contractNo":"VC000010","billingDate":"2026-08-31","billingLineCount":3,"documents":[{"documentType":"Invoice","documentNo":"PINV-000123"}]}'));
        exit(true);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Bills the due Subscription Lines of one Vendor Subscription Contract to an unposted purchase invoice or credit memo, through an ad-hoc billing ' +
            'proposal with a blank Billing Template Code. Post the document separately after review.';
        exit(true);
    end;

    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := 'The blank-template proposal is shared by the whole company, so the call refuses to run while another contract has such lines pending. Only vendor ' +
            'lines are billed, and Microsoft''s purchase document creation never posts. vendorInvoiceNo is validated, not written directly, so the vendor''s ' +
            'duplicate invoice number check applies to every created document. When nothing is due, or nothing new could be billed, the call succeeds with an ' +
            'empty documents list and a message. Microsoft commits each document it creates, so a failure after that point does not roll the document back. ' +
            'Subscription.Billing.DeleteDocuments without billingTemplateCode, with this contractNo, deletes the unposted document again, and Subscription.Billing.PostDocuments posts it. A posted purchase ' +
            'invoice or credit memo cannot be undone by these types: cancel or correct it instead with the Cancel or Correct action on the posted purchase ' +
            'invoice in Business Central, because Bifrost has no message type for that.';
        exit(true);
    end;

    local procedure ContractType(): Text
    begin
        exit('Subscription.VendorContract.CreateInvoice');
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

        if not Codeunit.Run(Codeunit::"Sub Vend CrInvoice Impl ori", Argument) then
            Argument.RespondWithLastError();
    end;

    /// <summary>Builds the ad-hoc proposal and creates the purchase document. Called directly, or by OnRun when ExecuteBifrostTask runs this codeunit in its own transaction.</summary>
    procedure PerformWrite(var Argument: Record "Message Argument ori")
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        DocumentsArray: JsonArray;
        BillingLineCount: Integer;
        ContractNo: Code[20];
        BillingDate: Date;
        BillingToDate: Date;
        DocumentDate: Date;
        PostingDate: Date;
        VendorInvoiceNo: Text[35];
        Message: Text;
    begin
        Argument.AssertIsLicensed();
        RequestJson := Argument.GetRequestJson();
        ContractNo := Helper.GetSubjectOr(RequestJson, 'contractNo', Argument, true);
        BillingDate := Helper.GetDateOrDefault(RequestJson, 'billingDate', WorkDate());
        BillingToDate := Helper.GetDate(RequestJson, 'billingToDate', false);
        DocumentDate := Helper.GetDateOrDefault(RequestJson, 'documentDate', WorkDate());
        PostingDate := Helper.GetDateOrDefault(RequestJson, 'postingDate', WorkDate());
        VendorInvoiceNo := CopyStr(Helper.GetText(RequestJson, 'vendorInvoiceNo', false), 1, MaxStrLen(VendorInvoiceNo));

        CreateInvoiceForArgument(Argument, ContractNo, BillingDate, BillingToDate, DocumentDate, PostingDate, VendorInvoiceNo, BillingLineCount, DocumentsArray, Message);

        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('contractNo', ContractNo);
        ResponseJson.Add('billingDate', Helper.FormatDate(BillingDate));
        ResponseJson.Add('billingLineCount', BillingLineCount);
        ResponseJson.Add('documents', DocumentsArray);
        if Message <> '' then
            ResponseJson.Add('message', Message);
        Helper.RespondWithSuccess(Argument, ResponseJson);
    end;

    /// <summary>
    /// Legacy public entry. It carries no licensed message argument, so it now always refuses with the licence
    /// error before any read or write. Use Subscription.VendorContract.CreateInvoice through the Bifröst dispatcher.
    /// </summary>
    procedure CreateVendorInvoice(ContractNo: Code[20]; BillingDate: Date; BillingToDate: Date; DocumentDate: Date; PostingDate: Date; VendorInvoiceNo: Text[35]; var BillingLineCount: Integer; var DocumentsArray: JsonArray; var Message: Text)
    var
        TempUnlicensedArgument: Record "Message Argument ori" temporary;
    begin
        // Nothing is counted or returned: the out parameters are reset before the refusal.
        BillingLineCount := 0;
        Message := '';
        // A fresh argument never carries the licensed flag, so this raises the same licence error as the guard.
        TempUnlicensedArgument.AssertIsLicensed();
    end;

    /// <summary>
    /// Shared implementation for the write path: checks the licensed caller first, builds an ad-hoc billing proposal for the
    /// contract's due vendor Subscription Lines, turns it into an unposted purchase document, and optionally
    /// stamps the caller's Vendor Invoice No. onto every document it created.
    /// </summary>
    internal procedure CreateInvoiceForArgument(var Argument: Record "Message Argument ori"; ContractNo: Code[20]; BillingDate: Date; BillingToDate: Date; DocumentDate: Date; PostingDate: Date; VendorInvoiceNo: Text[35]; var BillingLineCount: Integer; var DocumentsArray: JsonArray; var Message: Text)
    var
        VendorSubscriptionContract: Record "Vendor Subscription Contract";
        SubscriptionLine: Record "Subscription Line";
        TempSubscriptionLine: Record "Subscription Line" temporary;
        BillingLine: Record "Billing Line";
        PurchaseHeader: Record "Purchase Header";
        BillingProposal: Codeunit "Billing Proposal";
        DocumentJson: JsonObject;
        DocumentNos: List of [Code[20]];
        DocumentTypes: List of [Text];
        DocumentNo: Code[20];
        Index: Integer;
        ForeignContractNo: Code[20];
        ForeignLineCount: Integer;
        DueLineCount: Integer;
        WatermarkEntryNo: Integer;
    begin
        Argument.AssertIsLicensed();
        if not VendorSubscriptionContract.Get(ContractNo) then
            Helper.RaiseRefusal("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(ContractNotFoundErr, ContractNo), 'contractNo', Format(ContractNo, 0, 9));

        BillingLine.SetRange("Billing Template Code", '');
        BillingLine.SetFilter("Subscription Contract No.", '<>%1', ContractNo);
        // Lines already turned into a document are no longer pending and do not block this run.
        BillingLine.SetRange("Document Type", Enum::"Rec. Billing Document Type"::None);
        if not BillingLine.IsEmpty() then begin
            ForeignLineCount := BillingLine.Count();
            BillingLine.FindFirst();
            ForeignContractNo := BillingLine."Subscription Contract No.";
            Helper.RaiseRefusal("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(ForeignPendingProposalErr, ForeignLineCount, ForeignContractNo, ContractNo), 'contractNo', ContractNo);
        end;

        SubscriptionLine.SetRange(Partner, Enum::"Service Partner"::Vendor);
        SubscriptionLine.SetRange("Subscription Contract No.", ContractNo);
        SubscriptionLine.SetFilter("Next Billing Date", '<=%1&<>%2', BillingDate, 0D);
        if SubscriptionLine.FindSet() then
            repeat
                TempSubscriptionLine := SubscriptionLine;
                TempSubscriptionLine.Insert();
                DueLineCount += 1;
            until SubscriptionLine.Next() = 0;

        // Assigning a record copies its filters too, so the temporary set would otherwise
        // still be filtered by the source record's view. Clear it before passing it on.
        TempSubscriptionLine.Reset();

        if DueLineCount = 0 then begin
            Message := StrSubstNo(NothingDueMsg, Helper.FormatDate(BillingDate), ContractNo);
            exit;
        end;

        // Note where the Billing Line table ends before the proposal runs, so the response reports
        // exactly the rows this call produced. Reading every billed row for the contract instead
        // would re-report an earlier run's document - and re-stamp the caller's Vendor Invoice No.
        // onto it - which is what happens when the contract's due lines are still sitting on an
        // unposted document, because Business Central then bills nothing new.
        BillingLine.Reset();
        BillingLine.SetLoadFields("Entry No.");
        if BillingLine.FindLast() then
            WatermarkEntryNo := BillingLine."Entry No."
        else
            WatermarkEntryNo := 0;

        BillingProposal.CreateBillingProposalForPurchaseHeader(Enum::"Service Partner"::Vendor, TempSubscriptionLine, BillingDate, BillingToDate);
        BillingProposal.CreateBillingDocument(Enum::"Service Partner"::Vendor, ContractNo, DocumentDate, PostingDate, false, false);

        BillingLine.Reset();
        BillingLine.SetFilter("Entry No.", '>%1', WatermarkEntryNo);
        BillingLine.SetRange("Subscription Contract No.", ContractNo);
        BillingLine.SetRange(Partner, Enum::"Service Partner"::Vendor);
        BillingLine.SetFilter("Document Type", '<>%1', Enum::"Rec. Billing Document Type"::None);
        BillingLine.SetLoadFields("Document Type", "Document No.");
        if BillingLine.FindSet() then
            repeat
                BillingLineCount += 1;
                if not DocumentNos.Contains(BillingLine."Document No.") then begin
                    DocumentNos.Add(BillingLine."Document No.");
                    DocumentTypes.Add(Helper.FormatDocumentType(BillingLine."Document Type"));
                end;
            until BillingLine.Next() = 0;

        if BillingLineCount = 0 then
            Message := StrSubstNo(NothingNewMsg, ContractNo);

        for Index := 1 to DocumentNos.Count() do begin
            DocumentNo := DocumentNos.Get(Index);

            Clear(DocumentJson);
            DocumentJson.Add('documentType', DocumentTypes.Get(Index));
            DocumentJson.Add('documentNo', DocumentNo);
            DocumentsArray.Add(DocumentJson);

            // Validate, not a direct assignment: the field's OnValidate is what enforces the vendor's
            // duplicate-invoice-number control. Writing the field straight would let the same vendor
            // invoice number be booked twice under two different documents.
            if VendorInvoiceNo <> '' then
                if PurchaseHeader.Get(Enum::"Purchase Document Type"::Invoice, DocumentNo) then begin
                    PurchaseHeader.Validate("Vendor Invoice No.", VendorInvoiceNo);
                    PurchaseHeader.Modify(true);
                end else
                    if PurchaseHeader.Get(Enum::"Purchase Document Type"::"Credit Memo", DocumentNo) then begin
                        PurchaseHeader.Validate("Vendor Invoice No.", VendorInvoiceNo);
                        PurchaseHeader.Modify(true);
                    end;
        end;
    end;
}
