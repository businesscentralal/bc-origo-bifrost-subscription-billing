namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;

/// <summary>
/// Implements the <c>Subscription.Contract.CreateInvoice</c> Bifrost message type.
/// Bills one customer Subscription Contract to an unposted sales invoice by handing the
/// contract's due Subscription Lines to Microsoft's ad-hoc billing proposal entry point and
/// then creating the document from the resulting proposal lines. A plain Data.Records.Set
/// cannot do this because both the proposal lines and the invoice are produced by codeunits
/// that derive periods, prices and grouping from each Subscription Line.
/// </summary>
codeunit 10035038 "Sub Con CrInvoice Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    TableNo = "Message Argument ori";

    var
        ContractParts: Codeunit "Sub Contract Parts ori";
        Helper: Codeunit "Sub Helper ori";
        ContractNotFoundErr: Label 'The Customer Subscription Contract ''%1'' does not exist.', Comment = '%1 = contract no.||is-IS=Áskriftarsamningur viðskiptamanns ''%1'' er ekki til.';
        ForeignPendingErr: Label 'Contract ''%1'' has %2 pending billing line(s) with no billing template assigned. Clear or complete that proposal before billing this contract, because creating this invoice would also convert those lines.', Comment = '%1 = foreign contract no., %2 = row count||is-IS=Samningur ''%1'' er með %2 óafgreiddar reikningslínur án úthlutaðs reikningssniðmáts. Ljúktu við eða hreinsaðu þá tillögu áður en þessi samningur er reikningsfærður, því annars myndi þessi aðgerð einnig umbreyta þessum línum.';
        NothingDueMsg: Label 'No Subscription Lines were due for billing on or before %1 for contract %2.', Comment = '%1 = billing date, %2 = contract no.||is-IS=Engar áskriftarlínur voru komnar á gjalddaga til reikningsfærslu á eða fyrir %1 fyrir samning %2.';
        NothingNewMsg: Label 'Nothing new could be billed for contract %1. Its due Subscription Lines already sit on a billing proposal or on an unposted document - post or clear those first.', Comment = '%1 = contract number||is-IS=Ekkert nýtt var hægt að reikningsfæra fyrir samning %1. Gjaldfallnar áskriftarlínur hans eru þegar á reikningstillögu eða óbókuðu skjali - bókaðu þær eða hreinsaðu þær fyrst.';
        DescriptionLbl: Label 'Bills one customer Subscription Contract to an unposted sales invoice, or a credit memo when a line calls for one. Returns the documents created.', MaxLength = 250, Comment = 'is-IS=Reikningsfærir einn áskriftarsamning viðskiptamanns á óbókaðan sölureikning, eða kreditreikning þegar lína krefst þess. Skilar þeim skjölum sem urðu til.';

    procedure IsEnabled(): Boolean
    var
        Configured: Codeunit "Sub Configured ori";
    begin
        exit(Configured.IsConfigured());
    end;

    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Customer Subscription Contract");
    end;

    procedure GetDescription() Description: Text[250]
    begin
        exit(DescriptionLbl);
    end;

    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'invoice a customer contract, bill one contract, create sales invoice from contract, bill subscription contract, create contract invoice, invoice due contract lines, credit memo from contract, bill customer subscription', Comment = 'is-IS=reikningsfæra samning viðskiptamanns, reikningsfæra einn samning, stofna sölureikning út frá samningi, reikningsfæra áskriftarsamning, stofna samningsreikning, reikningsfæra gjaldfallnar samningslínur, kreditreikningur út frá samningi, reikningsfæra áskrift viðskiptamanns';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Invoice one customer contract: bills the due Subscription Lines of one Customer Subscription Contract into an unposted sales invoice or credit memo, without a Billing Template. Writes. Microsoft commits each document. Check first with Subscription.Contract.PreviewInvoice; for many contracts use Subscription.Billing.CreateProposal; to undo use Subscription.Billing.DeleteDocuments.', Comment = 'is-IS=Reikningsfæra samning viðskiptamanns: reikningsfærir gjaldfallnar áskriftarlínur eins áskriftarsamnings viðskiptamanns á óbókaðan sölureikning eða kreditreikning, án reikningssniðmáts. Skrifar. Microsoft vistar hvert skjal. Fyrst er athugað með Subscription.Contract.PreviewInvoice; fyrir marga samninga skal nota Subscription.Billing.CreateProposal; til að afturkalla skal nota Subscription.Billing.DeleteDocuments.';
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
        Parameters := ContractParts.InvoiceParameters('Customer Subscription Contract', true, false);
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
        Examples.Add(ContractMgt.Example('Bill a contract up to the end of August',
            '{"type":"Subscription.Contract.CreateInvoice","subject":"CC000010","data":{"billingDate":"2026-08-31"}}',
            '{"status":"Success","contractNo":"CC000010","billingDate":"2026-08-31","documents":[{"documentType":"Invoice","documentNo":"SINV-000123"}],"billingLineCount":3}'));
        exit(true);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Bills one customer Subscription Contract to an unposted sales invoice, or a credit memo when a line calls for one. The due Subscription Lines go to ' +
            'Microsoft''s ad-hoc billing proposal, the entry point of the per-contract billing dialog, and the document is created from those proposal lines.';
        exit(true);
    end;

    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := 'The proposal lines carry a blank Billing Template Code. Microsoft''s document creation converts every blank-template proposal line in the company, so ' +
            'the call refuses to run while another contract has such lines pending, and names that contract. Nothing is posted and the document is never opened. ' +
            'When nothing is due, or the due lines already sit on a proposal or an unposted document, the call succeeds with an empty documents list and a ' +
            'message. Microsoft commits each document it creates, so a failure after that point does not roll the document back. ' +
            'Subscription.Billing.DeleteDocuments without billingTemplateCode, with this contractNo, deletes the unposted document again. ' +
            'A posted document cannot be undone by these types: cancel or correct the posted invoice or credit memo instead, for example with Sales.SalesInvoice.Cancel or Sales.SalesInvoice.Correct.';
        exit(true);
    end;

    local procedure ContractType(): Text
    begin
        exit('Subscription.Contract.CreateInvoice');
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

        if not Codeunit.Run(Codeunit::"Sub Con CrInvoice Impl ori", Argument) then
            Argument.RespondWithLastError();
    end;

    /// <summary>Bills the contract and reports the documents created. Called directly, or by OnRun when ExecuteBifrostTask runs this codeunit in its own transaction.</summary>
    procedure PerformWrite(var Argument: Record "Message Argument ori")
    var
        ResponseJson: JsonObject;
        ContractNo: Code[20];
        BillingDate: Date;
        BillingToDate: Date;
        DocumentDate: Date;
        PostingDate: Date;
    begin
        Argument.AssertIsLicensed();
        ContractNo := Helper.GetSubjectOr(Argument.GetRequestJson(), 'contractNo', Argument, true);
        BillingDate := Helper.GetDateOrDefault(Argument.GetRequestJson(), 'billingDate', WorkDate());
        BillingToDate := Helper.GetDate(Argument.GetRequestJson(), 'billingToDate', false);
        DocumentDate := Helper.GetDateOrDefault(Argument.GetRequestJson(), 'documentDate', WorkDate());
        PostingDate := Helper.GetDateOrDefault(Argument.GetRequestJson(), 'postingDate', WorkDate());

        BillContract(ContractNo, BillingDate, BillingToDate, DocumentDate, PostingDate, ResponseJson);
        Helper.RespondWithSuccess(Argument, ResponseJson);
    end;

    /// <summary>
    /// Shared billing logic used by both the write and the preview implementation. Builds the
    /// ad-hoc billing proposal for the contract's due Subscription Lines, creates the unposted
    /// document, and fills ResponseJson with the outcome. Does not respond on Argument itself,
    /// so the caller controls whether this is a real write or a rolled-back preview.
    /// </summary>
    local procedure BillContract(ContractNo: Code[20]; BillingDate: Date; BillingToDate: Date; DocumentDate: Date; PostingDate: Date; var ResponseJson: JsonObject)
    var
        CustomerSubscriptionContract: Record "Customer Subscription Contract";
        SubscriptionLine: Record "Subscription Line";
        TempSubscriptionLine: Record "Subscription Line" temporary;
        BillingLine: Record "Billing Line";
        BillingProposal: Codeunit "Billing Proposal";
        DocumentsArray: JsonArray;
        DocumentJson: JsonObject;
        SeenDocuments: List of [Text];
        DocumentKey: Text;
        ForeignCount: Integer;
        BillingLineCount: Integer;
        WatermarkEntryNo: Integer;
    begin
        if not CustomerSubscriptionContract.Get(ContractNo) then
            Helper.RaiseRefusal("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(ContractNotFoundErr, ContractNo), 'contractNo', Format(ContractNo, 0, 9));

        BillingLine.SetRange("Billing Template Code", '');
        BillingLine.SetFilter("Subscription Contract No.", '<>%1', ContractNo);
        // Lines already turned into a document are no longer pending and do not block this run.
        BillingLine.SetRange("Document Type", Enum::"Rec. Billing Document Type"::None);
        ForeignCount := BillingLine.Count();
        if ForeignCount > 0 then begin
            BillingLine.FindFirst();
            Helper.RaiseRefusal("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(ForeignPendingErr, BillingLine."Subscription Contract No.", ForeignCount), 'contractNo', Format(BillingLine."Subscription Contract No.", 0, 9));
        end;

        SubscriptionLine.SetRange(Partner, Enum::"Service Partner"::Customer);
        SubscriptionLine.SetRange("Subscription Contract No.", ContractNo);
        SubscriptionLine.SetFilter("Next Billing Date", '<=%1&<>%2', BillingDate, 0D);
        if SubscriptionLine.FindSet() then
            repeat
                TempSubscriptionLine := SubscriptionLine;
                TempSubscriptionLine.Insert();
            until SubscriptionLine.Next() = 0;

        // Assigning a record copies its filters too, so the temporary set would otherwise
        // still be filtered by the source record's view. Clear it before reading back.
        TempSubscriptionLine.Reset();

        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('contractNo', ContractNo);
        ResponseJson.Add('billingDate', Helper.FormatDate(BillingDate));

        if TempSubscriptionLine.IsEmpty() then begin
            ResponseJson.Add('documents', DocumentsArray);
            ResponseJson.Add('billingLineCount', 0);
            ResponseJson.Add('message', StrSubstNo(NothingDueMsg, Helper.FormatDate(BillingDate), ContractNo));
            exit;
        end;

        // Note where the Billing Line table ends before the proposal runs, so the response reports
        // exactly the rows this call produced. Counting every blank-template row for the contract
        // instead would re-report rows from an earlier run and name a document that already
        // existed - which is what happens when the contract's due lines are still sitting on an
        // unposted document, because Business Central then bills nothing new.
        BillingLine.Reset();
        BillingLine.SetLoadFields("Entry No.");
        if BillingLine.FindLast() then
            WatermarkEntryNo := BillingLine."Entry No."
        else
            WatermarkEntryNo := 0;

        BillingProposal.CreateBillingProposalForPurchaseHeader(Enum::"Service Partner"::Customer, TempSubscriptionLine, BillingDate, BillingToDate);
        BillingProposal.CreateBillingDocument(Enum::"Service Partner"::Customer, ContractNo, DocumentDate, PostingDate, false, false);

        BillingLine.Reset();
        BillingLine.SetFilter("Entry No.", '>%1', WatermarkEntryNo);
        BillingLine.SetRange("Billing Template Code", '');
        BillingLine.SetRange("Subscription Contract No.", ContractNo);
        BillingLineCount := BillingLine.Count();

        BillingLine.SetLoadFields("Document Type", "Document No.");
        if BillingLine.FindSet() then
            repeat
                if BillingLine."Document No." <> '' then begin
                    DocumentKey := Helper.FormatDocumentType(BillingLine."Document Type") + '|' + BillingLine."Document No.";
                    if not SeenDocuments.Contains(DocumentKey) then begin
                        SeenDocuments.Add(DocumentKey);
                        Clear(DocumentJson);
                        DocumentJson.Add('documentType', Helper.FormatDocumentType(BillingLine."Document Type"));
                        DocumentJson.Add('documentNo', BillingLine."Document No.");
                        DocumentsArray.Add(DocumentJson);
                    end;
                end;
            until BillingLine.Next() = 0;

        if BillingLineCount = 0 then
            ResponseJson.Add('message', StrSubstNo(NothingNewMsg, ContractNo));

        ResponseJson.Add('documents', DocumentsArray);
        ResponseJson.Add('billingLineCount', BillingLineCount);
    end;
}
