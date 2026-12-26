namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;

/// <summary>
/// Implements the <c>Subscription.VendorContract.PreviewInvoice</c> Bifrost message type.
/// Shows what <c>Subscription.VendorContract.CreateInvoice</c> would bill for a vendor
/// subscription contract without ever creating a document. The contract's due Subscription
/// Lines are handed to Microsoft's ad-hoc billing proposal entry point - the same entry point
/// the write implementation uses - the resulting Billing Line proposal rows are read back and
/// reported, and then deleted again so the company is left exactly as it was found. A plain
/// Data.Records.Get cannot show this outcome because the proposal lines are produced by a
/// codeunit, not by a value the caller could compute itself.
/// </summary>
codeunit 10035044 "Sub Vend PrvInv Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    TableNo = "Message Argument ori";

    var
        ContractParts: Codeunit "Sub Contract Parts ori";
        Helper: Codeunit "Sub Helper ori";
        ContractNotFoundErr: Label 'The Vendor Subscription Contract ''%1'' does not exist.', Comment = '%1 = contract number||is-IS=Áskriftarsamningur lánardrottins ''%1'' er ekki til.';
        ForeignPendingProposalErr: Label 'There are %1 pending billing proposal line(s) left over for a different subscription contract (''%2''). Clear or process that proposal before previewing ''%3''.', Comment = '%1 = row count, %2 = the other contract number, %3 = this contract number||is-IS=Það eru %1 óafgreiddar tillögulínur í reikningstillögu fyrir annan áskriftarsamning (''%2''). Hreinsaðu eða vinndu úr þeirri tillögu áður en samningur ''%3'' er forskoðaður.';
        NothingDueMsg: Label 'No Subscription Lines were due for billing on or before %1 for contract %2.', Comment = '%1 = billing date, %2 = contract no.||is-IS=Engar áskriftarlínur voru komnar á gjalddaga til reikningsfærslu á eða fyrir %1 fyrir samning %2.';
        NothingNewMsg: Label 'Nothing new could be proposed for contract %1. Its due Subscription Lines are already covered by pending billing proposal lines - bill or clear those first.', Comment = '%1 = contract number||is-IS=Ekkert nýtt var hægt að leggja til fyrir samning %1. Áskriftarlínur hans eru þegar með reikningstillögulínur - ljúktu við þær eða hreinsaðu þær fyrst.';
        DescriptionLbl: Label 'Previews invoice lines for a vendor subscription contract. Temporary proposal writes are removed; no changes remain and no document is created.', MaxLength = 250, Comment = 'is-IS=Forskoðar reikningslínur fyrir áskriftarsamning lánardrottins. Tímabundnar tillögulínur eru fjarlægðar; engar breytingar haldast og ekkert skjal er stofnað.';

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
        KeywordsLbl: Label 'preview vendor invoice, what would the vendor contract bill, preview purchase invoice from contract, dry run vendor invoice, check vendor billing, preview vendor contract billing, how much would the vendor invoice, preview purchase document', Comment = 'is-IS=forskoða reikning lánardrottins, hvað myndi samningur lánardrottins reikningsfæra, forskoða innkaupareikning út frá samningi, þurrkeyrsla reiknings lánardrottins, athuga reikningagerð lánardrottins, forskoða reikningsfærslu samnings lánardrottins, hve mikið myndi lánardrottinn reikningsfæra, forskoða innkaupaskjal';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Preview a vendor contract invoice: builds the billing proposal lines Subscription.VendorContract.CreateInvoice would use, reads them back and removes them again. Temporary proposal writes are removed: nothing remains and no document is created. For a customer contract use Subscription.Contract.PreviewInvoice.', Comment = 'is-IS=Forskoða reikning samnings lánardrottins: býr til þær reikningstillögulínur sem Subscription.VendorContract.CreateInvoice myndi nota, les þær til baka og fjarlægir þær aftur. Tímabundnar tillögulínur eru fjarlægðar: ekkert verður eftir og ekkert skjal er stofnað. Fyrir samning viðskiptamanns skal nota Subscription.Contract.PreviewInvoice.';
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
        Parameters := ContractParts.InvoiceParameters('Vendor Subscription Contract', false, false);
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
        Examples.Add(ContractMgt.Example('Preview a vendor contract''s August billing',
            '{"type":"Subscription.VendorContract.PreviewInvoice","subject":"VC000010","data":{"billingDate":"2026-08-31"}}',
            '{"status":"Success","contractNo":"VC000010","billingDate":"2026-08-31","lines":[{"subscriptionLineEntryNo":2001,"billingFrom":"2026-08-01","billingTo":"2026-08-31","unitPrice":"49","amount":"49"}],"wouldBillLineCount":1,"totalAmount":"49","preview":true,"rollback":true}'));
        exit(true);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Shows what Subscription.VendorContract.CreateInvoice would bill for one Vendor Subscription Contract, without creating a document. It builds the real ' +
            'proposal lines through the same entry point, so lines, periods and amounts match a real run, and then deletes them.';
        exit(true);
    end;

    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := 'The call notes the last Billing Line entry number first, builds the proposal lines, reads back exactly the lines above that mark for the contract, ' +
            'and deletes them again, newest first, because Business Central only lets the last billing line of a Subscription Line be removed. When the proposal ' +
            'fails, the lines above the mark are deleted too, except under Omit Commit. No document is created, even for a moment. Another contract''s pending ' +
            'template-less proposal lines block the preview. There are no documentDate, postingDate or vendorInvoiceNo parameters, because no document is created.';
        exit(true);
    end;

    local procedure ContractType(): Text
    begin
        exit('Subscription.VendorContract.PreviewInvoice');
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
    var
        BillingLine: Record "Billing Line";
        ContractNo: Code[20];
        WatermarkEntryNo: Integer;
    begin
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        if not Helper.ValidateRequest(Argument) then
            exit;

        if Argument."Omit Commit" then begin
            PerformWrite(Argument);
            exit;
        end;

        ContractNo := Helper.GetSubjectOr(Argument.GetRequestJson(), 'contractNo', Argument, false);
        BillingLine.SetLoadFields("Entry No.");
        if not BillingLine.ReadPermission() then
            // The isolated run below answers with the missing permission, and there is nothing to clean up.
            ContractNo := ''
        else
            if BillingLine.FindLast() then
                WatermarkEntryNo := BillingLine."Entry No.";

        if not Codeunit.Run(Codeunit::"Sub Vend PrvInv Impl ori", Argument) then begin
            // The proposal commits internally, so a rolled-back failure can still leave rows
            // behind. Remove them here, outside the isolation, where the delete itself sticks.
            if ContractNo <> '' then
                DeleteProposalLinesAbove(WatermarkEntryNo, ContractNo);
            Argument.RespondWithLastError();
        end;
    end;

    /// <summary>Builds and reports the preview, then cleans up after itself. Called directly, or by OnRun when ExecuteBifrostTask runs this codeunit in its own transaction.</summary>
    procedure PerformWrite(var Argument: Record "Message Argument ori")
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        ContractNo: Code[20];
        BillingDate: Date;
        BillingToDate: Date;
    begin
        Argument.AssertIsLicensed();
        RequestJson := Argument.GetRequestJson();
        ContractNo := Helper.GetSubjectOr(RequestJson, 'contractNo', Argument, true);
        BillingDate := Helper.GetDateOrDefault(RequestJson, 'billingDate', WorkDate());
        BillingToDate := Helper.GetDate(RequestJson, 'billingToDate', false);

        PreviewContract(ContractNo, BillingDate, BillingToDate, ResponseJson);

        ResponseJson.Add('preview', true);
        ResponseJson.Add('rollback', true);
        Helper.RespondWithSuccess(Argument, ResponseJson);
    end;

    /// <summary>
    /// Builds the ad-hoc billing proposal for the contract's due vendor Subscription Lines, reads
    /// back exactly the rows it produced, deletes them again, and fills ResponseJson with the
    /// outcome. The delete happens on every path once the proposal has been built, including when
    /// the proposal call itself fails partway through, because Microsoft's billing proposal
    /// codeunit commits internally and a transaction rollback alone would not remove what it
    /// already wrote.
    /// </summary>
    local procedure PreviewContract(ContractNo: Code[20]; BillingDate: Date; BillingToDate: Date; var ResponseJson: JsonObject)
    var
        VendorSubscriptionContract: Record "Vendor Subscription Contract";
        SubscriptionLine: Record "Subscription Line";
        TempSubscriptionLine: Record "Subscription Line" temporary;
        BillingLine: Record "Billing Line";
        BillingProposal: Codeunit "Billing Proposal";
        LinesArray: JsonArray;
        WatermarkEntryNo: Integer;
        WouldBillLineCount: Integer;
        TotalAmount: Decimal;
        ForeignLineCount: Integer;
        ForeignContractNo: Code[20];
    begin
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
            until SubscriptionLine.Next() = 0;

        // Assigning a record copies its filters too, so the temporary set would otherwise
        // still be filtered by the source record's view. Clear it before reading back.
        TempSubscriptionLine.Reset();

        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('contractNo', ContractNo);
        ResponseJson.Add('billingDate', Helper.FormatDate(BillingDate));

        if TempSubscriptionLine.IsEmpty() then begin
            ResponseJson.Add('lines', LinesArray);
            ResponseJson.Add('wouldBillLineCount', 0);
            ResponseJson.Add('totalAmount', Helper.FormatDecimal(0));
            ResponseJson.Add('message', StrSubstNo(NothingDueMsg, Helper.FormatDate(BillingDate), ContractNo));
            exit;
        end;

        BillingLine.Reset();
        if BillingLine.FindLast() then
            WatermarkEntryNo := BillingLine."Entry No."
        else
            WatermarkEntryNo := 0;

        BillingProposal.CreateBillingProposalForPurchaseHeader(
            Enum::"Service Partner"::Vendor, TempSubscriptionLine, BillingDate, BillingToDate);

        CollectAndDeleteProposalLines(WatermarkEntryNo, ContractNo, LinesArray, WouldBillLineCount, TotalAmount);

        if WouldBillLineCount = 0 then
            ResponseJson.Add('message', StrSubstNo(NothingNewMsg, ContractNo));

        ResponseJson.Add('lines', LinesArray);
        ResponseJson.Add('wouldBillLineCount', WouldBillLineCount);
        ResponseJson.Add('totalAmount', Helper.FormatDecimal(TotalAmount));
    end;

    /// <summary>Deletes any proposal lines the failed attempt above left behind, identified by the watermark taken before it ran.</summary>
    local procedure DeleteProposalLinesAbove(WatermarkEntryNo: Integer; ContractNo: Code[20])
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetFilter("Entry No.", '>%1', WatermarkEntryNo);
        BillingLine.SetRange("Billing Template Code", '');
        BillingLine.SetRange("Subscription Contract No.", ContractNo);
        if not BillingLine.IsEmpty() then
            while BillingLine.FindLast() do
                BillingLine.Delete(true);
    end;

    /// <summary>Reads back the proposal lines created above the watermark, reports them, and deletes them again.</summary>
    local procedure CollectAndDeleteProposalLines(WatermarkEntryNo: Integer; ContractNo: Code[20]; var LinesArray: JsonArray; var WouldBillLineCount: Integer; var TotalAmount: Decimal)
    var
        BillingLine: Record "Billing Line";
        LineJson: JsonObject;
    begin
        BillingLine.SetFilter("Entry No.", '>%1', WatermarkEntryNo);
        BillingLine.SetRange("Billing Template Code", '');
        BillingLine.SetRange("Subscription Contract No.", ContractNo);
        if BillingLine.FindSet() then
            repeat
                WouldBillLineCount += 1;
                TotalAmount += BillingLine.Amount;

                Clear(LineJson);
                LineJson.Add('subscriptionLineEntryNo', BillingLine."Subscription Line Entry No.");
                LineJson.Add('billingFrom', Helper.FormatDate(BillingLine."Billing from"));
                LineJson.Add('billingTo', Helper.FormatDate(BillingLine."Billing to"));
                LineJson.Add('unitPrice', Helper.FormatDecimal(BillingLine."Unit Price"));
                LineJson.Add('amount', Helper.FormatDecimal(BillingLine.Amount));
                LinesArray.Add(LineJson);
            until BillingLine.Next() = 0;

        // Business Central only allows a Subscription Line's LAST billing line to be removed,
        // so delete newest first rather than in one filtered sweep.
        while BillingLine.FindLast() do
            BillingLine.Delete(true);
    end;
}
