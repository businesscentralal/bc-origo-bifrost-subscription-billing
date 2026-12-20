namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;

/// <summary>
/// Implements the <c>Subscription.Billing.PreviewDocuments</c> Bifrost message type.
/// Shows what <c>Subscription.Billing.CreateDocuments</c> would produce for a Billing Template's
/// unbilled proposal lines by reading the existing Billing Line rows and reporting how they
/// would be grouped into documents. Unlike the invoice previews, this message type never writes
/// anything at all - it only reads the proposal lines the caller already created with
/// <c>Subscription.Billing.CreateProposal</c>, so there is nothing to build and nothing to
/// clean up afterwards.
/// </summary>
codeunit 10035047 "Sub Bil PrvDocs Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    TableNo = "Message Argument ori";

    var
        ContractParts: Codeunit "Sub Contract Parts ori";
        Helper: Codeunit "Sub Helper ori";
        TemplateNotFoundErr: Label 'The Billing Template ''%1'' does not exist.', Comment = '%1 = billing template code||is-IS=Reikningssniðmátið ''%1'' er ekki til.';
        InvalidGroupByErr: Label 'The parameter ''groupBy'' must be either ''Contract'' or ''Customer''.', Comment = 'is-IS=Færibreytan ''groupBy'' verður að vera annaðhvort ''Contract'' eða ''Customer''.';
        GroupByCustomerOnlyErr: Label '''groupBy'' = ''Customer'' only applies when the pending proposal lines belong to customer contracts.', Comment = 'is-IS=''groupBy'' = ''Customer'' á aðeins við þegar óafgreiddar tillögulínur tilheyra áskriftarsamningum viðskiptamanna.';
        NothingPendingMsg: Label 'There are no unbilled proposal lines for Billing Template ''%1''. Run Subscription.Billing.CreateProposal first.', Comment = '%1 = billing template code||is-IS=Það eru engar óreikningsfærðar tillögulínur fyrir reikningssniðmátið ''%1''. Keyrðu Subscription.Billing.CreateProposal fyrst.';
        MixedPartnerMsg: Label 'Billing Template ''%1'' currently has both customer and vendor proposal lines pending. A real run refuses to create documents for a mix of partner types until this is resolved.', Comment = '%1 = billing template code||is-IS=Reikningssniðmátið ''%1'' er nú með bæði tillögulínur viðskiptamanna og lánardrottna í bið. Raunveruleg keyrsla neitar að búa til skjöl fyrir blöndu af tegundum viðskiptaaðila þar til úr því hefur verið leyst.';
        UpdateRequiredMsg: Label '%1 of the pending proposal line(s) are flagged ''Update Required'' and would need to be refreshed before a real run could process them.', Comment = '%1 = row count||is-IS=%1 af óafgreiddum tillögulínum eru merktar ''Uppfærslu krafist'' og þarf að endurnýja þær áður en raunveruleg keyrsla getur unnið úr þeim.';
        DescriptionLbl: Label 'Previews the documents that Subscription.Billing.CreateDocuments would create for a Billing Template, by reading the existing proposal lines. Reads only; writes nothing.', MaxLength = 250, Comment = 'is-IS=Forskoðar þau skjöl sem Subscription.Billing.CreateDocuments myndi búa til fyrir reikningssniðmát, með því að lesa fyrirliggjandi tillögulínur. Les eingöngu; skrifar ekkert.';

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
        KeywordsLbl: Label 'preview billing documents, what would the billing run create, preview invoices before billing, dry run billing, check billing run, review proposal documents, preview bulk billing, billing warnings', Comment = 'is-IS=forskoða reikningsskjöl, hvað myndi reikningskeyrslan búa til, forskoða reikninga áður en reikningsfært er, þurrkeyrsla reikningagerðar, athuga reikningskeyrslu, yfirfara skjöl tillögunnar, forskoða magnreikningagerð, viðvaranir reikningagerðar';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Preview billing documents: lists the documents Subscription.Billing.CreateDocuments would create from a Billing Template''s proposal lines, with paging and warnings. Read-only. Create the proposal first with Subscription.Billing.CreateProposal; for one contract without a template use Subscription.Contract.PreviewInvoice.', Comment = 'is-IS=Forskoða reikningsskjöl: sýnir þau skjöl sem Subscription.Billing.CreateDocuments myndi búa til úr tillögulínum reikningssniðmáts, með síðuskiptingu og viðvörunum. Lesaðgerð. Fyrst þarf að gera tillögu með Subscription.Billing.CreateProposal; fyrir einn samning án sniðmáts skal nota Subscription.Contract.PreviewInvoice.';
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
        Parameters := ContractParts.BillingPreviewParameters();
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
        Examples.Add(ContractMgt.Example('Preview the first page',
            '{"type":"Subscription.Billing.PreviewDocuments","subject":"MONTHLY","data":{"take":50}}',
            '{"status":"Success","billingTemplateCode":"MONTHLY","skip":0,"take":50,"billingLineCount":12,"documentCount":5,"documents":[{"contractNo":"CC000010","partnerNo":"10000","lineCount":3,"totalAmount":"297"}],"hasMore":false,"warnings":[],"preview":true,"rollback":true}'));
        exit(true);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Shows what Subscription.Billing.CreateDocuments would create for a Billing Template, by reading its unbilled proposal lines and grouping them as a ' +
            'real run would: one entry per document, per contract by default. Nothing is written.';
        exit(true);
    end;

    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := 'Unlike the invoice previews, this type builds no proposal lines and needs no cleanup; preview and rollback are true because nothing was written. A ' +
            'mix of customer and vendor proposal lines is not an error here: it is reported as a MixedPartners warning, because ' +
            'Subscription.Billing.CreateDocuments would refuse to run. Lines flagged Update Required are reported as an UpdateRequired warning. Paging: skip ' +
            'defaults to 0, take defaults to 100 (also when 0) and is clamped to the hard maximum of 1000; negative values are refused.';
        exit(true);
    end;

    local procedure ContractType(): Text
    begin
        exit('Subscription.Billing.PreviewDocuments');
    end;

    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    trigger OnRun()
    begin
        Rec.AssertIsLicensed();
        PerformPreview(Rec);
    end;

    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    begin
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        if not Helper.ValidateRequest(Argument) then
            exit;

        if Argument."Omit Commit" then begin
            PerformPreview(Argument);
            exit;
        end;

        if not Codeunit.Run(Codeunit::"Sub Bil PrvDocs Impl ori", Argument) then
            Argument.RespondWithLastError();
    end;

    /// <summary>Reads the pending proposal lines and reports how they would be grouped into documents. Never writes.
    /// Refuses a caller that did not come through Message Task ori (licence guard, #153).</summary>
    [Obsolete('Use ExecuteBifrostTask through the licensed dispatcher.', '28.0')]
    procedure PerformWrite(var Argument: Record "Message Argument ori")
    begin
        Argument.AssertIsLicensed();
        PerformPreview(Argument);
    end;

    local procedure PerformPreview(var Argument: Record "Message Argument ori")
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        BillingTemplateCode: Code[20];
        GroupBy: Text;
        Skip: Integer;
        Take: Integer;
    begin
        RequestJson := Argument.GetRequestJson();
        BillingTemplateCode := Helper.GetSubjectOr(RequestJson, 'billingTemplateCode', Argument, true);
        GroupBy := Helper.GetText(RequestJson, 'groupBy', false);
        Argument.EvaluateSkipTake(RequestJson, Skip, Take);

        PreviewDocuments(BillingTemplateCode, GroupBy, Skip, Take, ResponseJson);

        ResponseJson.Add('preview', true);
        ResponseJson.Add('rollback', true);
        Helper.RespondWithSuccess(Argument, ResponseJson);
    end;

    /// <summary>Reads the Billing Template's unbilled proposal lines and fills ResponseJson with the grouping and warnings a real run would produce.</summary>
    local procedure PreviewDocuments(BillingTemplateCode: Code[20]; GroupBy: Text; Skip: Integer; Take: Integer; var ResponseJson: JsonObject)
    var
        BillingTemplate: Record "Billing Template";
        BillingLine: Record "Billing Line";
        DocumentsArray: JsonArray;
        WarningsArray: JsonArray;
        BillingLineCount: Integer;
        CustomerLineCount: Integer;
        VendorLineCount: Integer;
        UpdateRequiredCount: Integer;
        GroupByCustomer: Boolean;
        DocumentCount: Integer;
        HasMore: Boolean;
    begin
        if not BillingTemplate.Get(BillingTemplateCode) then
            Helper.RaiseRefusal("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(TemplateNotFoundErr, BillingTemplateCode), 'billingTemplateCode', Format(BillingTemplateCode, 0, 9));

        BillingLine.SetRange("Billing Template Code", BillingTemplateCode);
        BillingLine.SetRange("Document Type", Enum::"Rec. Billing Document Type"::None);
        BillingLineCount := BillingLine.Count();

        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('billingTemplateCode', BillingTemplateCode);
        ResponseJson.Add('skip', Skip);
        ResponseJson.Add('take', Take);

        if BillingLineCount = 0 then begin
            ResponseJson.Add('message', StrSubstNo(NothingPendingMsg, BillingTemplateCode));
            ResponseJson.Add('billingLineCount', 0);
            ResponseJson.Add('documentCount', 0);
            ResponseJson.Add('documents', DocumentsArray);
            ResponseJson.Add('hasMore', false);
            ResponseJson.Add('warnings', WarningsArray);
            exit;
        end;

        BillingLine.SetRange(Partner, Enum::"Service Partner"::Customer);
        CustomerLineCount := BillingLine.Count();
        BillingLine.SetRange(Partner, Enum::"Service Partner"::Vendor);
        VendorLineCount := BillingLine.Count();
        BillingLine.SetRange(Partner);

        BillingLine.SetRange("Update Required", true);
        UpdateRequiredCount := BillingLine.Count();
        BillingLine.SetRange("Update Required");

        case UpperCase(GroupBy) of
            '', 'CONTRACT':
                GroupByCustomer := false;
            'CUSTOMER':
                begin
                    if VendorLineCount > 0 then
                        Helper.RaiseRefusal("Bifrost Error Code ori"::PreconditionFailed, GroupByCustomerOnlyErr, 'groupBy', GroupBy);
                    GroupByCustomer := true;
                end;
            else
                Helper.RaiseRefusal("Bifrost Error Code ori"::InvalidParameter, InvalidGroupByErr, 'groupBy', GroupBy);
        end;

        BuildDocumentsPreview(BillingLine, GroupByCustomer, Skip, Take, DocumentsArray, DocumentCount, HasMore);
        BuildWarnings(BillingTemplateCode, CustomerLineCount, VendorLineCount, UpdateRequiredCount, WarningsArray);

        ResponseJson.Add('billingLineCount', BillingLineCount);
        ResponseJson.Add('documentCount', DocumentCount);
        ResponseJson.Add('documents', DocumentsArray);
        ResponseJson.Add('hasMore', HasMore);
        ResponseJson.Add('warnings', WarningsArray);
    end;

    /// <summary>
    /// Groups the filtered Billing Line rows the way a real run would - per Subscription Contract
    /// No. by default, or per Partner No. when GroupByCustomer is set - and emits one document
    /// entry per group. contractNo is left blank on a per-customer entry because that grouping can
    /// span several contracts under the same Partner No.
    /// </summary>
    local procedure BuildDocumentsPreview(var BillingLine: Record "Billing Line"; GroupByCustomer: Boolean; Skip: Integer; Take: Integer; var DocumentsArray: JsonArray; var DocumentCount: Integer; var HasMore: Boolean)
    var
        DocumentJson: JsonObject;
        // The keys are kept in their own list as well, because the preview reports the groups in the
        // order the rows first named them and a dictionary makes no promise about the order it
        // hands its keys back in.
        GroupKeys: List of [Code[20]];
        GroupLineCounts: Dictionary of [Code[20], Integer];
        GroupTotals: Dictionary of [Code[20], Decimal];
        GroupPartnerNos: Dictionary of [Code[20], Code[20]];
        GroupKey: Code[20];
        ContractNo: Code[20];
        GroupIndex: Integer;
    begin
        // One pass over the rows, accumulating per group as they arrive. Reading the table once per
        // group instead - a Count and a FindSet each - re-reads the same proposal N+1 times over.
        BillingLine.SetLoadFields("Partner No.", "Subscription Contract No.", Amount);
        if BillingLine.FindSet() then
            repeat
                if GroupByCustomer then
                    GroupKey := BillingLine."Partner No."
                else
                    GroupKey := BillingLine."Subscription Contract No.";

                if not GroupLineCounts.ContainsKey(GroupKey) then begin
                    GroupKeys.Add(GroupKey);
                    GroupLineCounts.Add(GroupKey, 0);
                    GroupTotals.Add(GroupKey, 0);
                    GroupPartnerNos.Add(GroupKey, '');
                end;

                GroupLineCounts.Set(GroupKey, GroupLineCounts.Get(GroupKey) + 1);
                GroupTotals.Set(GroupKey, GroupTotals.Get(GroupKey) + BillingLine.Amount);
                if GroupPartnerNos.Get(GroupKey) = '' then
                    GroupPartnerNos.Set(GroupKey, BillingLine."Partner No.");
            until BillingLine.Next() = 0;

        DocumentCount := GroupKeys.Count();
        HasMore := (Skip + Take) < DocumentCount;

        GroupIndex := 0;
        foreach GroupKey in GroupKeys do begin
            if (GroupIndex >= Skip) and (DocumentsArray.Count() < Take) then begin
                if GroupByCustomer then
                    ContractNo := ''
                else
                    ContractNo := GroupKey;

                Clear(DocumentJson);
                DocumentJson.Add('contractNo', ContractNo);
                DocumentJson.Add('partnerNo', GroupPartnerNos.Get(GroupKey));
                DocumentJson.Add('lineCount', GroupLineCounts.Get(GroupKey));
                DocumentJson.Add('totalAmount', Helper.FormatDecimal(GroupTotals.Get(GroupKey)));
                DocumentsArray.Add(DocumentJson);
            end;
            GroupIndex += 1;
        end;
    end;

    /// <summary>Reports the conditions that would block or complicate a real Subscription.Billing.CreateDocuments run.</summary>
    local procedure BuildWarnings(BillingTemplateCode: Code[20]; CustomerLineCount: Integer; VendorLineCount: Integer; UpdateRequiredCount: Integer; var WarningsArray: JsonArray)
    var
        WarningJson: JsonObject;
    begin
        if (CustomerLineCount > 0) and (VendorLineCount > 0) then begin
            Clear(WarningJson);
            WarningJson.Add('code', 'MixedPartners');
            WarningJson.Add('message', StrSubstNo(MixedPartnerMsg, BillingTemplateCode));
            WarningJson.Add('customerLineCount', CustomerLineCount);
            WarningJson.Add('vendorLineCount', VendorLineCount);
            WarningsArray.Add(WarningJson);
        end;

        if UpdateRequiredCount > 0 then begin
            Clear(WarningJson);
            WarningJson.Add('code', 'UpdateRequired');
            WarningJson.Add('message', StrSubstNo(UpdateRequiredMsg, UpdateRequiredCount));
            WarningJson.Add('lineCount', UpdateRequiredCount);
            WarningsArray.Add(WarningJson);
        end;
    end;
}
