namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;

/// <summary>
/// Implements the <c>Subscription.PriceUpdate.SetTemplateFilter</c> Bifrost message type.
/// Writes one of the three view filters (contract, subscription, line) stored as Blobs on a
/// Price Update Template. Microsoft's own <c>WriteFilter</c>/<c>ReadFilter</c>/<c>EditFilter</c>
/// table methods on "Price Update Template" are internal, so a plain Data.Records.Set cannot
/// reach them - the Blob fields themselves are public, so this codeunit replicates exactly
/// what WriteFilter does: validate and normalise the supplied view through Foundation on the matching
/// table, then write the normalised text (or nothing, when it equals the table's blank view)
/// into the field's Blob stream.
/// </summary>
codeunit 10035048 "Sub PU SetFilter Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    TableNo = "Message Argument ori";

    var
        ContractParts: Codeunit "Sub Contract Parts ori";
        Helper: Codeunit "Sub Helper ori";
        TemplateNotFoundErr: Label 'The Price Update Template ''%1'' does not exist.', Comment = '%1 = price update template code||is-IS=Verðuppfærslusniðmátið ''%1'' er ekki til.';
        InvalidTargetErr: Label 'The parameter ''target'' must be one of ''contract'', ''subscription'' or ''line'', not ''%1''.', Comment = '%1 = the supplied target value||is-IS=Færibreytan ''target'' verður að vera ein af ''contract'', ''subscription'' eða ''line'', ekki ''%1''.';
        InvalidFilterErr: Label 'The parameter ''filter'' is not a valid Business Central view for target ''%1''. Supply a view in the form ''SORTING(Field) WHERE(Field=FILTER(Value))''.', Comment = '%1 = the supplied target value||is-IS=Færibreytan ''filter'' er ekki gild Business Central sýn fyrir ''%1''. Sendu sýn á forminu ''SORTING(Reitur) WHERE(Reitur=FILTER(Gildi))''.';
        ContractTok: Label 'contract', Locked = true;
        SubscriptionTok: Label 'subscription', Locked = true;
        LineTok: Label 'line', Locked = true;
        DescriptionLbl: Label 'Writes the contract, subscription or line view filter on a Price Update Template and returns the current value of all three filters.', MaxLength = 250, Comment = 'is-IS=Skrifar síu fyrir samnings-, áskriftar- eða línusýn á verðuppfærslusniðmát og skilar núgildandi gildi allra þriggja sía.';

    procedure IsEnabled(): Boolean
    var
        Configured: Codeunit "Sub Configured ori";
    begin
        exit(Configured.IsConfigured());
    end;

    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Price Update Template");
    end;

    procedure GetDescription() Description: Text[250]
    begin
        exit(DescriptionLbl);
    end;

    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'set price update template filter, filter price update, restrict price update to contracts, price update filter for subscription lines, limit price update, edit price update template, contract filter for price update, narrow price update', Comment = 'is-IS=setja síu á verðuppfærslusniðmát, sía verðuppfærslu, takmarka verðuppfærslu við samninga, verðuppfærslusía fyrir áskriftarlínur, afmarka verðuppfærslu, breyta verðuppfærslusniðmáti, samningssía fyrir verðuppfærslu, þrengja verðuppfærslu';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Set a Price Update Template filter: stores the contract, subscription or subscription line filter that decides what Subscription.PriceUpdate.CreateProposal covers. Writes only the template. For Billing Templates use Subscription.Billing.SetTemplateFilter.', Comment = 'is-IS=Setja síu á verðuppfærslusniðmát: vistar samnings-, áskriftar- eða áskriftarlínusíuna sem ákveður hvað Subscription.PriceUpdate.CreateProposal nær yfir. Skrifar eingöngu sniðmátið. Fyrir reikningssniðmát skal nota Subscription.Billing.SetTemplateFilter.';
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
        Parameters := ContractParts.SetTemplateFilterParameters();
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
        Examples.Add(ContractMgt.Example('Limit a template to one contract',
            '{"type":"Subscription.PriceUpdate.SetTemplateFilter","subject":"ANNUAL","data":{"target":"contract","filter":"WHERE(No.=FILTER(CC000010))"}}',
            '{"status":"Success","priceUpdateTemplateCode":"ANNUAL","target":"contract","filter":"<normalised view>","filters":{"contract":"<normalised view>","subscription":"","line":""}}'));
        exit(true);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Writes one of the three view filters of a Price Update Template: the contract, subscription or line filter. The view is normalised as a view of ' +
            'the target table before it is stored, in the syntax the Contract Price Update page stores.';
        exit(true);
    end;

    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := ('The contract filter applies to Customer Subscription Contract when the template''s Partner is Customer, otherwise to Vendor Subscription Contract. A ' +
            'view without filters clears the stored filter. filters reports all three stored filters after the write, so a caller can confirm the other two were ' +
            'left alone; an empty string means no filter. ' +
            ContractParts.IsolationNote()).TrimEnd();
        exit(true);
    end;

    local procedure ContractType(): Text
    begin
        exit('Subscription.PriceUpdate.SetTemplateFilter');
    end;

    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    trigger OnRun()
    begin
        Rec.AssertIsLicensed();
        WriteFilter(Rec);
    end;

    procedure ExecuteBifrostTask(var Argument: Record "Message Argument ori")
    begin
        Argument.AssertIsLicensed();
        Argument.AssertVersion1();
        if not Helper.ValidateRequest(Argument) then
            exit;

        if Argument."Omit Commit" then begin
            WriteFilter(Argument);
            exit;
        end;

        if not Codeunit.Run(Codeunit::"Sub PU SetFilter Impl ori", Argument) then
            Argument.RespondWithLastError();
    end;

    /// <summary>Compatibility entry point. Use ExecuteBifrostTask through the licensed dispatcher.</summary>
    [Obsolete('Use ExecuteBifrostTask through the licensed dispatcher.', '28.0')]
    procedure PerformWrite(var Argument: Record "Message Argument ori")
    begin
        Argument.AssertIsLicensed();
        WriteFilter(Argument);
    end;

    local procedure WriteFilter(var Argument: Record "Message Argument ori")
    var
        PriceUpdateTemplate: Record "Price Update Template";
        RRef: RecordRef;
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        FiltersJson: JsonObject;
        OutStr: OutStream;
        InStr: InStream;
        PriceUpdateTemplateCode: Code[20];
        SuppliedFilter: Text;
        TargetName: Text;
        FilterText: Text;
        BlankView: Text;
        TargetTableNo: Integer;
        ViewApplied: Boolean;
    begin
        Argument.AssertIsLicensed();
        RequestJson := Argument.GetRequestJson();
        PriceUpdateTemplateCode := Helper.GetSubjectOr(RequestJson, 'priceUpdateTemplateCode', Argument, true);
        SuppliedFilter := Helper.GetText(RequestJson, 'filter', true);
        TargetName := LowerCase(Helper.GetText(RequestJson, 'target', true));

        if not PriceUpdateTemplate.Get(PriceUpdateTemplateCode) then
            Helper.RaiseRefusal("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(TemplateNotFoundErr, PriceUpdateTemplateCode), 'priceUpdateTemplateCode', Format(PriceUpdateTemplateCode, 0, 9));

        case TargetName of
            ContractTok:
                if PriceUpdateTemplate.Partner = PriceUpdateTemplate.Partner::Customer then
                    TargetTableNo := Database::"Customer Subscription Contract"
                else
                    TargetTableNo := Database::"Vendor Subscription Contract";
            SubscriptionTok:
                TargetTableNo := Database::"Subscription Header";
            LineTok:
                TargetTableNo := Database::"Subscription Line";
            else
                Helper.RaiseRefusal("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(InvalidTargetErr, TargetName), 'target', Format(TargetName, 0, 9));
        end;

        RRef.Open(TargetTableNo);
        BlankView := RRef.GetView(false);
        // Preserve the published filter parameter while using Foundation's fail-closed validation.
        if not TryApplyTableView(Argument, RRef, SuppliedFilter, ViewApplied) then
            Helper.RaiseRefusal("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidFilterErr, TargetName), 'filter', Format(TargetName, 0, 9));
        if not ViewApplied then begin
            Clear(RRef);
            NormalizeFilterError(Argument);
            exit;
        end;
        FilterText := RRef.GetView(false);
        Clear(RRef);

        case TargetName of
            ContractTok:
                begin
                    Clear(PriceUpdateTemplate."Subscription Contract Filter");
                    PriceUpdateTemplate."Subscription Contract Filter".CreateOutStream(OutStr, TextEncoding::UTF8);
                    if FilterText <> BlankView then
                        OutStr.WriteText(FilterText);
                end;
            SubscriptionTok:
                begin
                    Clear(PriceUpdateTemplate."Subscription Filter");
                    PriceUpdateTemplate."Subscription Filter".CreateOutStream(OutStr, TextEncoding::UTF8);
                    if FilterText <> BlankView then
                        OutStr.WriteText(FilterText);
                end;
            LineTok:
                begin
                    Clear(PriceUpdateTemplate."Subscription Line Filter");
                    PriceUpdateTemplate."Subscription Line Filter".CreateOutStream(OutStr, TextEncoding::UTF8);
                    if FilterText <> BlankView then
                        OutStr.WriteText(FilterText);
                end;
        end;
        PriceUpdateTemplate.Modify(true);

        PriceUpdateTemplate.CalcFields("Subscription Contract Filter", "Subscription Filter", "Subscription Line Filter");
        PriceUpdateTemplate."Subscription Contract Filter".CreateInStream(InStr, TextEncoding::UTF8);
        if PriceUpdateTemplate.Partner = PriceUpdateTemplate.Partner::Vendor then
            FiltersJson.Add('contract', DisplayFilter(Database::"Vendor Subscription Contract", ReadStreamAsText(InStr)))
        else
            FiltersJson.Add('contract', DisplayFilter(Database::"Customer Subscription Contract", ReadStreamAsText(InStr)));
        PriceUpdateTemplate."Subscription Filter".CreateInStream(InStr, TextEncoding::UTF8);
        FiltersJson.Add('subscription', DisplayFilter(Database::"Subscription Header", ReadStreamAsText(InStr)));
        PriceUpdateTemplate."Subscription Line Filter".CreateInStream(InStr, TextEncoding::UTF8);
        FiltersJson.Add('line', DisplayFilter(Database::"Subscription Line", ReadStreamAsText(InStr)));

        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('priceUpdateTemplateCode', PriceUpdateTemplateCode);
        ResponseJson.Add('target', TargetName);
        if FilterText = BlankView then
            ResponseJson.Add('filter', '')
        else
            ResponseJson.Add('filter', DisplayFilter(TargetTableNo, FilterText));
        ResponseJson.Add('filters', FiltersJson);
        Helper.RespondWithSuccess(Argument, ResponseJson);
    end;

    local procedure DisplayFilter(TableId: Integer; StoredView: Text): Text
    var
        PublicView: Text;
    begin
        if StoredView = '' then
            exit('');
        if TryDisplayFilter(TableId, StoredView, PublicView) then
            exit(PublicView);
        ClearLastError();
        exit(StoredView);
    end;

    [TryFunction]
    local procedure TryDisplayFilter(TableId: Integer; StoredView: Text; var PublicView: Text)
    var
        TempDisplayArgument: Record "Message Argument ori" temporary;
        RRef: RecordRef;
        ViewRequest: JsonObject;
    begin
        RRef.Open(TableId);
        ViewRequest.Add('tableView', NamedStoredView(RRef, StoredView));
        if TempDisplayArgument.ApplyTableView(ViewRequest, RRef) then
            PublicView := RRef.GetView(true)
        else
            PublicView := StoredView;
        RRef.Close();
    end;

    /// <summary>Names field-number tokens in a persisted BC view before Foundation validates it.
    /// Only tokens at the view clause level are changed; filter values are preserved verbatim.</summary>
    local procedure NamedStoredView(var RRef: RecordRef; StoredView: Text) NamedView: Text
    var
        ViewField: FieldRef;
        Position: Integer;
        TokenEnd: Integer;
        Depth: Integer;
        FieldNumber: Integer;
        Character: Text[1];
        AtFieldStart: Boolean;
    begin
        Position := 1;
        Depth := 0;
        while Position <= StrLen(StoredView) do begin
            Character := CopyStr(StoredView, Position, 1);
            if AtFieldStart and (Depth = 1) and (CopyStr(StoredView, Position, 5) = 'Field') then begin
                TokenEnd := Position + 5;
                while (TokenEnd <= StrLen(StoredView)) and (StrPos('0123456789', CopyStr(StoredView, TokenEnd, 1)) > 0) do
                    TokenEnd += 1;
                if (TokenEnd > Position + 5) and (StrPos('=,)', CopyStr(StoredView, TokenEnd, 1)) > 0) then
                    if Evaluate(FieldNumber, CopyStr(StoredView, Position + 5, TokenEnd - Position - 5)) then
                        if RRef.FieldExist(FieldNumber) then begin
                            ViewField := RRef.Field(FieldNumber);
                            NamedView += '"' + ViewField.Name().Replace('"', '""') + '"';
                            Position := TokenEnd;
                            Character := CopyStr(StoredView, Position, 1);
                        end;
            end;
            NamedView += Character;
            case Character of
                '(':
                    Depth += 1;
                ')':
                    Depth -= 1;
            end;
            AtFieldStart := (Depth = 1) and ((Character = '(') or (Character = ','));
            Position += 1;
        end;
    end;

    local procedure NormalizeFilterError(var Argument: Record "Message Argument ori")
    var
        Response: JsonObject;
        Token: JsonToken;
    begin
        Response := Argument.GetResponseJson();
        if Response.Contains('parameter') then
            Response.Replace('parameter', 'filter');
        if Response.Get('error', Token) then
            Response.Replace('error', Token.AsValue().AsText().Replace('tableView', 'filter'));
        if Response.Get('expected', Token) then
            Response.Replace('expected', Token.AsValue().AsText().Replace('tableView', 'filter'));
        if Response.Get('nextStep', Token) then
            Response.Replace('nextStep', Token.AsValue().AsText().Replace('tableView', 'filter'));
        Argument.SetResponseJson(Response);
    end;

    /// <summary>Adapts filter to Foundation's tableView contract and validates before applying it.</summary>
    [TryFunction]
    local procedure TryApplyTableView(var Argument: Record "Message Argument ori"; var RRef: RecordRef; View: Text; var ViewApplied: Boolean)
    var
        ViewRequest: JsonObject;
    begin
        ViewRequest.Add('tableView', View);
        ViewApplied := Argument.ApplyTableView(ViewRequest, RRef);
    end;

    /// <summary>Reads the remaining text of an InStream, or an empty string when it holds nothing.</summary>
    local procedure ReadStreamAsText(var InStr: InStream) Value: Text
    begin
        InStr.ReadText(Value);
    end;
}
