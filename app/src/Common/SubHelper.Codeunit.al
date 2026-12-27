namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.Inventory.Item;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using System.Reflection;
using System.Security.User;
using System.Text;
using System.Utilities;

/// <summary>
/// Shared request parsing and response building for the Subscription Billing message types.
/// Values are read from the request JSON with culture invariant formatting (format 9) so a
/// caller in any locale supplies the same ISO shapes for dates and decimals.
/// </summary>
codeunit 10035058 "Sub Helper ori"
{
    Access = Internal;

    var
        CorrectParameterTxt: Label 'Correct %1 and resend the request.', Comment = '%1 = parameter||is-IS=Leiðréttu %1 og sendu beiðnina aftur.';
        MaximumLengthTxt: Label '%1 characters at most.', Comment = '%1 = maximum length||is-IS=Að hámarki %1 stafir.';
        ExpectedValueTxt: Label 'A valid value for %1.', Comment = '%1 = parameter||is-IS=Gilt gildi fyrir %1.';
        InvalidValueErr: Label 'The parameter %1 has an invalid value. Expected %2.', Comment = '%1 = parameter, %2 = expected format||is-IS=Færibreytan %1 hefur ógilt gildi. Væntanlegt gildi: %2.';
        TextValueTxt: Label 'A text value for %1.', Comment = '%1 = parameter||is-IS=Textagildi fyrir %1.';
        JsonObjectTxt: Label 'A JSON object.', Comment = 'is-IS=JSON-hlutur.';
        JsonArrayTxt: Label 'A JSON array.', Comment = 'is-IS=JSON-fylki.';
        IntegerArrayTxt: Label 'An array of whole numbers.', Comment = 'is-IS=Fylki af heilum tölum.';
        PartnerValuesTxt: Label 'Customer or Vendor.', Comment = 'Customer and Vendor are request values||is-IS=Viðskiptamaður eða Lánardrottinn.';
        ProblemsErr: Label '%1 problems in the request. Nothing was written.', Comment = '%1 = problem count||is-IS=%1 vandamál í beiðninni. Ekkert var skrifað.';
        Base64ExpectedTxt: Label 'A valid base64-encoded file.', Comment = 'is-IS=Gild base64-kóðuð skrá.';
        TemplateNotFoundErr: Label 'The Billing Template %1 does not exist.', Comment = '%1 = template code||is-IS=Reikningssniðmátið %1 er ekki til.';
        ExistingTemplateTxt: Label 'An existing billing template code.', Comment = 'is-IS=Kóði fyrirliggjandi reikningssniðmáts.';
        Base64Err: Label 'The parameter contentBase64 is not valid base64.', Comment = 'is-IS=Færibreytan contentBase64 er ekki gilt base64.';
        MissingParameterErr: Label 'The request is missing the required parameter ''%1''.', Comment = '%1 = parameter name||is-IS=Beiðnina vantar nauðsynlega færibreytu ''%1''.';
        InvalidDateErr: Label 'The parameter ''%1'' is not a valid date. Use the ISO format YYYY-MM-DD.', Comment = '%1 = parameter name||is-IS=Færibreytan ''%1'' er ekki gild dagsetning. Notaðu ISO sniðið YYYY-MM-DD.';
        InvalidDecimalErr: Label 'The parameter ''%1'' is not a valid number. Use a decimal point, for example 1234.56.', Comment = '%1 = parameter name||is-IS=Færibreytan ''%1'' er ekki gild tala. Notaðu tugapunkt, til dæmis 1234.56.';
        InvalidIntegerErr: Label 'The parameter ''%1'' is not a valid whole number. Use digits only, for example 1234.', Comment = '%1 = parameter name||is-IS=Færibreytan ''%1'' er ekki gild heil tala. Notaðu eingöngu tölustafi, til dæmis 1234.';
        InvalidPartnerErr: Label 'The parameter ''%1'' must be either ''Customer'' or ''Vendor''.', Comment = '%1 = parameter name||is-IS=Færibreytan ''%1'' verður að vera annaðhvort ''Customer'' eða ''Vendor''.';
        ValueTooLongErr: Label 'The parameter ''%1'' is longer than the %2 characters allowed.', Comment = '%1 = parameter name, %2 = maximum length||is-IS=Færibreytan ''%1'' er lengri en leyfilegur hámarksfjöldi stafa, %2.';
        NotAnArrayErr: Label 'The parameter ''%1'' must be a JSON array.', Comment = '%1 = parameter name||is-IS=Færibreytan ''%1'' verður að vera JSON-fylki.';
        InvalidEntryNoArrayErr: Label 'The parameter ''%1'' must be a JSON array of entry numbers, written as whole numbers.', Comment = '%1 = parameter name||is-IS=Færibreytan ''%1'' verður að vera JSON fylki af færslunúmerum, rituðum sem heilar tölur.';

    /// <summary>Raises a shared structured error while preserving the normal transaction rollback path.</summary>
    procedure RaiseError(ErrorCode: Enum "Bifrost Error Code ori"; MessageText: Text; ParameterName: Text; Received: Text; Expected: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        if Received = '' then
            Received := '<missing>';
        TempArgument.AddError(ErrorCode, MessageText, ParameterName, Received, Expected, StrSubstNo(CorrectParameterTxt, ParameterName));
        TempArgument.RaiseCollectedErrors("Bifrost Error Code ori"::MultipleErrors, MessageText);
    end;

    /// <summary>Raises a missing-parameter refusal for a request that must supply at least one of several parameters. The recovery step names every accepted parameter.</summary>
    procedure RaiseMissingOneOf(MessageText: Text; ParameterName: Text; Alternatives: Text; Expected: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        TempArgument.AddError("Bifrost Error Code ori"::MissingParameter, MessageText, ParameterName, '<missing>', Expected, StrSubstNo(CorrectParameterTxt, Alternatives));
        TempArgument.RaiseCollectedErrors("Bifrost Error Code ori"::MultipleErrors, MessageText);
    end;

    local procedure InvalidValueText(ParameterName: Text; Expected: Text): Text
    begin
        // The template ends in a full stop, so drop the one an expected text may already carry.
        exit(StrSubstNo(InvalidValueErr, ParameterName, Expected.TrimEnd('.')));
    end;

    /// <summary>Raises an app-owned refusal with the stable shared code and translated recovery fields.</summary>
    procedure RaiseRefusal(ErrorCode: Enum "Bifrost Error Code ori"; MessageText: Text; ParameterName: Text; Received: Text)
    begin
        RaiseError(ErrorCode, MessageText, ParameterName, Received, GetExpectedText(ErrorCode, ParameterName));
    end;

    /// <summary>Raises a refusal whose recovery step is more than correcting the named parameter.</summary>
    procedure RaiseRefusalWithNextStep(ErrorCode: Enum "Bifrost Error Code ori"; MessageText: Text; ParameterName: Text; Received: Text; NextStep: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
    begin
        if Received = '' then
            Received := '<missing>';
        TempArgument.AddError(ErrorCode, MessageText, ParameterName, Received, GetExpectedText(ErrorCode, ParameterName), NextStep);
        TempArgument.RaiseCollectedErrors("Bifrost Error Code ori"::MultipleErrors, MessageText);
    end;

    local procedure GetExpectedText(ErrorCode: Enum "Bifrost Error Code ori"; ParameterName: Text) Expected: Text
    var
        ExistingRecordTxt: Label 'An existing record identified by %1.', Comment = '%1 = parameter||is-IS=Fyrirliggjandi færsla sem %1 auðkennir.';
        PreconditionsTxt: Label 'The conditions described in the error must hold for %1.', Comment = '%1 = parameter||is-IS=Skilyrðin sem lýst er í villunni verða að vera uppfyllt fyrir %1.';
        ConsistentIdentifiersTxt: Label 'Consistent identifiers for %1.', Comment = '%1 = parameter||is-IS=Samræmd auðkenni fyrir %1.';
        BusinessOperationTxt: Label 'Business Central must be able to complete the operation for %1.', Comment = '%1 = parameter||is-IS=Business Central verður að geta lokið aðgerðinni fyrir %1.';
    begin
        case ErrorCode of
            "Bifrost Error Code ori"::RecordNotFound:
                Expected := StrSubstNo(ExistingRecordTxt, ParameterName);
            "Bifrost Error Code ori"::PreconditionFailed:
                Expected := StrSubstNo(PreconditionsTxt, ParameterName);
            "Bifrost Error Code ori"::ConflictingIdentifiers:
                Expected := StrSubstNo(ConsistentIdentifiersTxt, ParameterName);
            "Bifrost Error Code ori"::BusinessCentralError:
                Expected := StrSubstNo(BusinessOperationTxt, ParameterName);
            else
                Expected := StrSubstNo(ExpectedValueTxt, ParameterName);
        end;
    end;

    /// <summary>The recovery step for a refused date: the ISO value to resend when the refused text is a dd.MM.yyyy date, else the format with an example.</summary>
    local procedure DateNextStep(ParameterName: Text; Received: Text): Text
    var
        DateValue: Date;
        ResendTxt: Label 'Send %1 as "%2" and resend.', Comment = '%1 = parameter name, %2 = ISO date||is-IS=Sendu %1 sem "%2" og sendu beiðnina aftur.';
        FormatTxt: Label 'Send %1 as YYYY-MM-DD, for example 2026-12-31.', Comment = '%1 = parameter name||is-IS=Sendu %1 á sniðinu YYYY-MM-DD, til dæmis 2026-12-31.';
    begin
        if TryParseDottedDate(Received, DateValue) then
            exit(StrSubstNo(ResendTxt, ParameterName, Format(DateValue, 0, 9)));
        exit(StrSubstNo(FormatTxt, ParameterName));
    end;

    [TryFunction]
    local procedure TryParseDottedDate(Value: Text; var DateValue: Date)
    var
        Parts: List of [Text];
        Day: Integer;
        Month: Integer;
        Year: Integer;
        NotADateTxt: Label 'Not a date.', Locked = true;
    begin
        Parts := Value.Split('.');
        if (StrLen(Value) <> 10) or (Parts.Count() <> 3) then
            Error(NotADateTxt);
        if (StrLen(Parts.Get(1)) <> 2) or (StrLen(Parts.Get(2)) <> 2) then
            Error(NotADateTxt);
        Evaluate(Day, Parts.Get(1), 9);
        Evaluate(Month, Parts.Get(2), 9);
        Evaluate(Year, Parts.Get(3), 9);
        DateValue := DMY2Date(Day, Month, Year);
    end;

    /// <summary>Refuses an unknown contract number: no customer or vendor contract and no billing line carries it.</summary>
    procedure AssertContractKnown(ContractNo: Code[20])
    var
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        BillingLine: Record "Billing Line";
        UnknownContractErr: Label 'Subscription contract ''%1'' does not exist.', Comment = '%1 = contract number||is-IS=Áskriftarsamningurinn ''%1'' er ekki til.';
    begin
        CustomerContract.SetRange("No.", ContractNo);
        if not CustomerContract.IsEmpty() then
            exit;
        VendorContract.SetRange("No.", ContractNo);
        if not VendorContract.IsEmpty() then
            exit;
        BillingLine.SetRange("Subscription Contract No.", ContractNo);
        if not BillingLine.IsEmpty() then
            exit;
        RaiseRefusal("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(UnknownContractErr, ContractNo), 'contractNo', ContractNo);
    end;

    /// <summary>
    /// Refuses a run that pending billing proposal lines without a Billing Template block. It names the first blocking contract with
    /// that contract's own line count, says how many more contracts are blocked, and gives the step that clears the proposal.
    /// </summary>
    /// <param name="BillingLine">The blocking lines, filtered by the caller. Must not be empty.</param>
    /// <param name="ParameterName">The request parameter the refusal names.</param>
    /// <param name="Received">The value of that parameter in the request.</param>
    procedure RaisePendingProposal(var BillingLine: Record "Billing Line"; ParameterName: Text; Received: Text)
    var
        ContractNos: List of [Code[20]];
        ContractNo: Code[20];
        LineCount: Integer;
        MessageText: Text;
        PendingErr: Label 'Contract ''%1'' has %2 pending billing line(s) with no billing template assigned. This request would also include those lines.', Comment = '%1 = contract number, %2 = line count||is-IS=Samningurinn ''%1'' á óafgreiddar reikningslínur án reikningssniðmáts. Fjöldi lína: %2. Þessi beiðni myndi líka taka þær línur með.';
        OtherContractsTxt: Label '%1 more contract(s) also have pending lines.', Comment = '%1 = number of other contracts||is-IS=Aðrir samningar með óafgreiddar línur: %1.';
        NextStepTxt: Label 'Clear the proposal of contract ''%1'' with Subscription.Billing.ClearProposal and contractNo ''%1'' (or create its documents), then resend the same request.', Comment = '%1 = contract number||is-IS=Hreinsaðu tillögu samningsins ''%1'' með Subscription.Billing.ClearProposal og contractNo ''%1'' (eða stofnaðu skjöl hennar) og sendu síðan sömu beiðni aftur.';
    begin
        BillingLine.SetLoadFields("Subscription Contract No.");
        if not BillingLine.FindSet() then
            exit;
        repeat
            if not ContractNos.Contains(BillingLine."Subscription Contract No.") then
                ContractNos.Add(BillingLine."Subscription Contract No.");
            if BillingLine."Subscription Contract No." = ContractNos.Get(1) then
                LineCount += 1;
        until BillingLine.Next() = 0;

        ContractNo := ContractNos.Get(1);
        MessageText := StrSubstNo(PendingErr, ContractNo, LineCount);
        if ContractNos.Count() > 1 then
            MessageText += ' ' + StrSubstNo(OtherContractsTxt, ContractNos.Count() - 1);
        RaiseRefusalWithNextStep("Bifrost Error Code ori"::PreconditionFailed, MessageText, ParameterName, Received, StrSubstNo(NextStepTxt, ContractNo));
    end;

    /// <summary>
    /// Refuses an invoice, or its preview, when a line that would really go on the document belongs to an item Subscription whose
    /// Unit of Measure the invoicing item does not have. Business Central makes the same check, but only after the billing proposal
    /// is written (codeunit 8060 "Create Billing Documents".CheckBillingLineData). Call it before the proposal, so nothing is written.
    /// </summary>
    /// <param name="TempDueLine">The Subscription Lines the caller passes on to the billing proposal.</param>
    /// <param name="Partner">The partner of the lines.</param>
    /// <param name="ContractNo">The contract whose own pending lines are billed as well; empty when the caller refuses pending lines.</param>
    /// <param name="BillingToDate">The billing-to date of the request; 0D when none is given.</param>
    /// <param name="ParameterName">The request parameter the refusal names.</param>
    /// <param name="Received">The value of that parameter in the request.</param>
    procedure AssertInvoicingUnits(var TempDueLine: Record "Subscription Line" temporary; Partner: Enum "Service Partner"; ContractNo: Code[20]; BillingToDate: Date; ParameterName: Text; Received: Text)
    var
        TempCheckedLine: Record "Subscription Line" temporary;
        SubscriptionHeader: Record "Subscription Header";
        FirstHeader: Record "Subscription Header";
        FaultySubscriptionNos: List of [Code[20]];
        InvoicingItemNo: Code[20];
        FirstItemNo: Code[20];
        MessageText: Text;
        NoUnitErr: Label 'Subscription %1 has no Unit of Measure, so item %2 cannot be invoiced.', Comment = '%1 = Subscription number, %2 = item number||is-IS=Áskriftin %1 er ekki með mælieiningu, svo ekki er hægt að reikningsfæra vöruna %2.';
        UnitNotOnItemErr: Label 'Subscription %1 has Unit of Measure %2, which item %3 does not have, so the item cannot be invoiced.', Comment = '%1 = Subscription number, %2 = unit of measure code, %3 = item number||is-IS=Áskriftin %1 er með mælieininguna %2, sem varan %3 hefur ekki, svo ekki er hægt að reikningsfæra vöruna.';
        OtherSubscriptionsTxt: Label 'Number of other Subscriptions with the same fault: %1.', Comment = '%1 = number of other Subscriptions||is-IS=Fjöldi annarra áskrifta með sömu villu: %1.';
    begin
        CollectLinesToInvoice(TempDueLine, Partner, ContractNo, BillingToDate, TempCheckedLine);

        // The order of Microsoft's own check, so the same Subscription is named first.
        TempCheckedLine.SetCurrentKey("Subscription Header No.", "Entry No.");
        if TempCheckedLine.FindSet() then
            repeat
                if not FaultySubscriptionNos.Contains(TempCheckedLine."Subscription Header No.") then
                    if IsInvoicingUnitMissing(TempCheckedLine, SubscriptionHeader, InvoicingItemNo) then begin
                        FaultySubscriptionNos.Add(SubscriptionHeader."No.");
                        if FaultySubscriptionNos.Count() = 1 then begin
                            FirstHeader := SubscriptionHeader;
                            FirstItemNo := InvoicingItemNo;
                        end;
                    end;
            until TempCheckedLine.Next() = 0;
        if FaultySubscriptionNos.Count() = 0 then
            exit;

        if FirstHeader."Unit of Measure" = '' then
            MessageText := StrSubstNo(NoUnitErr, FirstHeader."No.", FirstItemNo)
        else
            MessageText := StrSubstNo(UnitNotOnItemErr, FirstHeader."No.", FirstHeader."Unit of Measure", FirstItemNo);
        if FaultySubscriptionNos.Count() > 1 then
            MessageText += ' ' + StrSubstNo(OtherSubscriptionsTxt, FaultySubscriptionNos.Count() - 1);
        RaiseRefusalWithNextStep("Bifrost Error Code ori"::PreconditionFailed, MessageText, ParameterName, Received, InvoicingUnitNextStep(FirstHeader, FirstItemNo));
    end;

    /// <summary>The lines the document would get: the due lines Business Central bills now, and the contract's own pending lines without a Billing Template.</summary>
    local procedure CollectLinesToInvoice(var TempDueLine: Record "Subscription Line" temporary; Partner: Enum "Service Partner"; ContractNo: Code[20]; BillingToDate: Date; var TempCheckedLine: Record "Subscription Line" temporary)
    var
        BillingLine: Record "Billing Line";
        SubscriptionLine: Record "Subscription Line";
    begin
        if TempDueLine.FindSet() then
            repeat
                if IsBilledNow(TempDueLine, BillingToDate) then begin
                    TempCheckedLine := TempDueLine;
                    TempCheckedLine.Insert(false);
                end;
            until TempDueLine.Next() = 0;

        if ContractNo = '' then
            exit;
        BillingLine.SetRange("Billing Template Code", '');
        BillingLine.SetRange("Subscription Contract No.", ContractNo);
        BillingLine.SetRange(Partner, Partner);
        BillingLine.SetRange("Document Type", Enum::"Rec. Billing Document Type"::None);
        BillingLine.SetLoadFields("Subscription Line Entry No.");
        if BillingLine.FindSet() then
            repeat
                if not TempCheckedLine.Get(BillingLine."Subscription Line Entry No.") then
                    if SubscriptionLine.Get(BillingLine."Subscription Line Entry No.") then begin
                        TempCheckedLine := SubscriptionLine;
                        TempCheckedLine.Insert(false);
                    end;
            until BillingLine.Next() = 0;
    end;

    /// <summary>
    /// Whether Business Central's billing proposal creates a billing line for this Subscription Line. The same skips as codeunit 8062
    /// "Billing Proposal" (ProcessServiceCommitment and UpdateBillingLine) for a proposal without a Billing Template: an ended line, a
    /// line that already has a billing line, a usage-based line without unbilled usage, and a billing period that ends before it starts.
    /// </summary>
    local procedure IsBilledNow(SubscriptionLine: Record "Subscription Line"; BillingToDate: Date): Boolean
    var
        BillingLine: Record "Billing Line";
        UsageDataBilling: Record "Usage Data Billing";
        BillingProposal: Codeunit "Billing Proposal";
    begin
        if (SubscriptionLine."Subscription Line End Date" <> 0D) and (SubscriptionLine."Next Billing Date" > SubscriptionLine."Subscription Line End Date") then
            exit(false);

        BillingLine.SetRange("Subscription Line Entry No.", SubscriptionLine."Entry No.");
        if not BillingLine.IsEmpty() then
            exit(false);

        if SubscriptionLine."Usage Based Billing" then begin
            UsageDataBilling.SetRange("Subscription Line Entry No.", SubscriptionLine."Entry No.");
            UsageDataBilling.SetRange("Document Type", Enum::"Usage Based Billing Doc. Type"::None);
            if UsageDataBilling.IsEmpty() then
                exit(false);
            // Without a billing-to date the period comes from the usage itself.
            if BillingToDate = 0D then
                exit(true);
        end;

        // A customer contract with harmonized billing can end the period before the line's Next Billing Date.
        if BillingToDate = 0D then
            BillingToDate := BillingProposal.CalculateNextBillingToDateForServiceCommitment(SubscriptionLine, SubscriptionLine."Next Billing Date");
        exit(SubscriptionLine."Next Billing Date" <= BillingToDate);
    end;

    /// <summary>Whether the line belongs to an item Subscription whose Unit of Measure is empty or missing on the invoicing item.</summary>
    local procedure IsInvoicingUnitMissing(SubscriptionLine: Record "Subscription Line"; var SubscriptionHeader: Record "Subscription Header"; var InvoicingItemNo: Code[20]): Boolean
    var
        ItemUnitOfMeasure: Record "Item Unit of Measure";
    begin
        SubscriptionHeader.SetLoadFields(Type, "Source No.", "Unit of Measure");
        if not SubscriptionHeader.Get(SubscriptionLine."Subscription Header No.") then
            exit(false);
        if SubscriptionHeader.Type <> SubscriptionHeader.Type::Item then
            exit(false);

        InvoicingItemNo := SubscriptionLine."Invoicing Item No.";
        if InvoicingItemNo = '' then
            InvoicingItemNo := SubscriptionHeader."Source No.";
        ItemUnitOfMeasure.SetRange("Item No.", InvoicingItemNo);
        ItemUnitOfMeasure.SetRange(Code, SubscriptionHeader."Unit of Measure");
        exit(ItemUnitOfMeasure.IsEmpty());
    end;

    /// <summary>
    /// The step that can be followed. Unit of Measure on a Subscription only takes units of its source item, so another invoicing item
    /// that lacks the unit, or shares none with the source item, needs a unit added first.
    /// </summary>
    local procedure InvoicingUnitNextStep(SubscriptionHeader: Record "Subscription Header"; InvoicingItemNo: Code[20]): Text
    var
        FillInUnitTxt: Label 'Fill in Unit of Measure on Subscription %1 with a unit that item %2 has, then send the same request again.', Comment = '%1 = Subscription number, %2 = item number||is-IS=Fylltu út mælieiningu á áskriftinni %1 með einingu sem varan %2 hefur og sendu síðan sömu beiðni aftur.';
        AddUnitTxt: Label 'Add unit %1 to item %2, or choose a unit on Subscription %3 that both items have, then send the same request again.', Comment = '%1 = unit of measure code, %2 = invoicing item number, %3 = Subscription number||is-IS=Bættu einingunni %1 við vöruna %2, eða veldu einingu á áskriftinni %3 sem báðar vörurnar hafa, og sendu síðan sömu beiðni aftur.';
        AddSharedUnitTxt: Label 'Add a unit of item %1 to item %2, fill it in on Subscription %3, then send the same request again.', Comment = '%1 = source item number, %2 = invoicing item number, %3 = Subscription number||is-IS=Bættu einingu vörunnar %1 við vöruna %2, fylltu hana út á áskriftinni %3 og sendu síðan sömu beiðni aftur.';
    begin
        if InvoicingItemNo <> SubscriptionHeader."Source No." then begin
            if SubscriptionHeader."Unit of Measure" <> '' then
                exit(StrSubstNo(AddUnitTxt, SubscriptionHeader."Unit of Measure", InvoicingItemNo, SubscriptionHeader."No."));
            if not HaveSharedUnit(SubscriptionHeader."Source No.", InvoicingItemNo) then
                exit(StrSubstNo(AddSharedUnitTxt, SubscriptionHeader."Source No.", InvoicingItemNo, SubscriptionHeader."No."));
        end;
        exit(StrSubstNo(FillInUnitTxt, SubscriptionHeader."No.", InvoicingItemNo));
    end;

    local procedure HaveSharedUnit(SourceItemNo: Code[20]; InvoicingItemNo: Code[20]): Boolean
    var
        SourceItemUnit: Record "Item Unit of Measure";
        InvoicingItemUnit: Record "Item Unit of Measure";
    begin
        InvoicingItemUnit.SetRange("Item No.", InvoicingItemNo);
        SourceItemUnit.SetRange("Item No.", SourceItemNo);
        SourceItemUnit.SetLoadFields(Code);
        if SourceItemUnit.FindSet() then
            repeat
                InvoicingItemUnit.SetRange(Code, SourceItemUnit.Code);
                if not InvoicingItemUnit.IsEmpty() then
                    exit(true);
            until SourceItemUnit.Next() = 0;
        exit(false);
    end;

    /// <summary>Decodes only into an in-memory blob. Decode exceptions never expose platform/.NET text.</summary>
    [TryFunction]
    procedure TryDecodeBase64(ContentBase64: Text; var TempBlob: Codeunit "Temp Blob")
    var
        Base64Convert: Codeunit "Base64 Convert";
        DataOut: OutStream;
    begin
        TempBlob.CreateOutStream(DataOut);
        Base64Convert.FromBase64(ContentBase64, DataOut);
    end;

    /// <summary>Collects request-value problems before the implementation performs business lookups or writes.</summary>
    /// <remarks>
    /// A message type with request rules of its own (a choice between alternative keys, a nested array, an encoded file)
    /// runs the same phases from its own ValidateRequest and adds those rules in between, in this order:
    /// CollectParameterProblems, its alternative choice and encoding checks, CollectSubjectProblems, its nested checks,
    /// CollectSelectionProblems, its remaining checks, then FinishValidation. The shared phases only read the keys the
    /// contract of the calling type declares, so no type reads a key that only another type's contract declares (#75).
    /// </remarks>
    procedure ValidateRequest(var Argument: Record "Message Argument ori"): Boolean
    var
        ProblemCount: Integer;
    begin
        if not CollectParameterProblems(Argument, ProblemCount) then
            exit(false);
        CollectSubjectProblems(Argument, ProblemCount);
        CollectSelectionProblems(Argument, ProblemCount);
        exit(FinishValidation(Argument, ProblemCount));
    end;

    /// <summary>Checks presence, format, length and allowed values of every parameter the contract declares. Returns false, with the response already written, when the message type itself is not known.</summary>
    procedure CollectParameterProblems(var Argument: Record "Message Argument ori"; var ProblemCount: Integer): Boolean
    var
        Parts: Codeunit "Sub Contract Parts ori";
        Contract: Interface "Msg Contract ori";
        Request: JsonObject;
        Definition: JsonObject;
        Parameters: JsonArray;
        DefinitionToken: JsonToken;
        ValueToken: JsonToken;
        SubjectValue: JsonValue;
        TypeName: Text;
        SubjectKey: Text;
        SubjectForm: Text;
        ParameterName: Text;
        ParameterType: Text;
        Received: Text;
        Expected: Text;
        Identifier: Code[20];
        Required: Boolean;
        Missing: Boolean;
    begin
        Request := Argument.GetRequestJson();
        TypeName := GetTypeName(Argument);
        if TypeName = '' then begin
            Argument.RespondWithError("Bifrost Error Code ori"::InvalidParameter, InvalidValueText('type', StrSubstNo(ExpectedValueTxt, 'type')),
                'type', Format(Argument."Type".AsInteger(), 0, 9), StrSubstNo(ExpectedValueTxt, 'type'), StrSubstNo(CorrectParameterTxt, 'type'));
            exit(false);
        end;
        Parts.GetSubjectKey(TypeName, SubjectKey, SubjectForm);
        Contract := Argument."Type";
        Contract.GetParameters(Parameters);
        foreach DefinitionToken in Parameters do begin
            Definition := DefinitionToken.AsObject();
            ParameterName := GetText(Definition, 'name', false);
            ParameterType := GetText(Definition, 'type', false);
            Required := GetBoolean(Definition, 'required', false);
            Clear(ValueToken);
            Clear(Received);
            if (ParameterName = SubjectKey) and (Argument.Subject <> '') then begin
                SubjectValue.SetValue(Argument.Subject);
                ValueToken := SubjectValue.AsToken();
            end else
                if not Request.Get(ParameterName, ValueToken) then
                    Clear(ValueToken);
            if ValueToken.IsValue() then
                if not ValueToken.AsValue().IsNull() then
                    Received := ValueToken.AsValue().AsText();
            Missing := (not Request.Contains(ParameterName)) and not ((ParameterName = SubjectKey) and (Argument.Subject <> ''));
            if ValueToken.IsValue() then
                if ValueToken.AsValue().IsNull() then
                    Missing := true
                else
                    if (Received = '') and (ParameterType = 'string') and (ParameterName <> 'filter') then
                        Missing := true;
            if Missing then begin
                if Required then begin
                    Argument.AddError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingParameterErr, ParameterName), ParameterName, '<missing>', StrSubstNo(ExpectedValueTxt, ParameterName), StrSubstNo(CorrectParameterTxt, ParameterName));
                    ProblemCount += 1;
                end;
            end else begin
                if not ValueToken.IsValue() then
                    ValueToken.WriteTo(Received);
                Expected := ParameterType;
                if GetText(Definition, 'format', false) = 'date' then
                    Expected := 'YYYY-MM-DD';
                if not ValidParameterValue(ValueToken, ParameterType, Expected) then begin
                    if Expected = 'YYYY-MM-DD' then
                        Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, InvalidValueText(ParameterName, Expected), ParameterName, Received, Expected, DateNextStep(ParameterName, Received))
                    else
                        Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, InvalidValueText(ParameterName, Expected), ParameterName, Received, Expected, StrSubstNo(CorrectParameterTxt, ParameterName));
                    ProblemCount += 1;
                end else
                    if IsCodeParameter(ParameterName) and (StrLen(Received) > MaxStrLen(Identifier)) then begin
                        Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(ValueTooLongErr, ParameterName, MaxStrLen(Identifier)), ParameterName, Received, StrSubstNo(MaximumLengthTxt, MaxStrLen(Identifier)), StrSubstNo(CorrectParameterTxt, ParameterName));
                        ProblemCount += 1;
                    end else
                        if not AllowedParameterValue(Definition, ValueToken) then begin
                            Argument.AddError("Bifrost Error Code ori"::InvalidParameter, InvalidValueText(ParameterName, GetAllowedText(Definition)), ParameterName, Received, GetAllowedText(Definition), StrSubstNo(CorrectParameterTxt, ParameterName));
                            ProblemCount += 1;
                        end;
            end;
        end;
        exit(true);
    end;

    /// <summary>Checks that a well-formed billing template subject exists, even when another value (such as a date) is bad. All request values have been collected before this first business lookup.</summary>
    procedure CollectSubjectProblems(var Argument: Record "Message Argument ori"; var ProblemCount: Integer)
    var
        BillingTemplate: Record "Billing Template";
        Parts: Codeunit "Sub Contract Parts ori";
        Request: JsonObject;
        SubjectKey: Text;
        SubjectForm: Text;
        Received: Text;
    begin
        Parts.GetSubjectKey(GetTypeName(Argument), SubjectKey, SubjectForm);
        if SubjectKey <> 'billingTemplateCode' then
            exit;
        // This runs outside the isolated write. Without read permission the write itself answers with the missing permission.
        if not BillingTemplate.ReadPermission() then
            exit;
        Request := Argument.GetRequestJson();
        Received := GetText(Request, SubjectKey, false);
        if Argument.Subject <> '' then
            Received := Argument.Subject;
        if (Received <> '') and (StrLen(Received) <= MaxStrLen(BillingTemplate.Code)) then
            if not BillingTemplate.Get(CopyStr(Received, 1, MaxStrLen(BillingTemplate.Code))) then begin
                Argument.AddError("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(TemplateNotFoundErr, Received), SubjectKey, Received, ExistingTemplateTxt, StrSubstNo(CorrectParameterTxt, SubjectKey));
                ProblemCount += 1;
            end;
    end;

    /// <summary>Answers with every collected problem. Returns true when there was none.</summary>
    procedure FinishValidation(var Argument: Record "Message Argument ori"; ProblemCount: Integer): Boolean
    begin
        if ProblemCount = 0 then
            exit(true);
        Argument.RespondWithCollectedErrors("Bifrost Error Code ori"::MultipleErrors, StrSubstNo(ProblemsErr, ProblemCount));
        exit(false);
    end;

    /// <summary>Records that none of the alternative keys was supplied. The calling type reads its own alternatives with HasSelectionInput.</summary>
    procedure CollectAlternativeSelections(var Argument: Record "Message Argument ori"; ParameterName: Text; Alternatives: Text; var ProblemCount: Integer)
    var
        OneOfExpectedTxt: Label 'Supply at least one of: %1.', Comment = '%1 = accepted parameter names||is-IS=Sendu a.m.k. eina af: %1.';
    begin
        Argument.AddError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(OneOfExpectedTxt, Alternatives), ParameterName, '<missing>', StrSubstNo(OneOfExpectedTxt, Alternatives), StrSubstNo(CorrectParameterTxt, Alternatives));
        ProblemCount += 1;
    end;

    /// <summary>Records a base64 value that does not decode. Only an in-memory blob is used; platform decode text never escapes.</summary>
    procedure CollectBase64Problem(var Argument: Record "Message Argument ori"; ContentBase64: Text; var ProblemCount: Integer)
    var
        TempBlob: Codeunit "Temp Blob";
    begin
        if TryDecodeBase64(ContentBase64, TempBlob) then
            exit;
        ClearLastError();
        Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, Base64Err, 'contentBase64', '[omitted]', Base64ExpectedTxt, StrSubstNo(CorrectParameterTxt, 'contentBase64'));
        ProblemCount += 1;
    end;

    /// <summary>Records that neither content nor contentBase64 was supplied for a file.</summary>
    procedure CollectMissingContentProblem(var Argument: Record "Message Argument ori"; var ProblemCount: Integer)
    begin
        Argument.AddError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingParameterErr, 'content'), 'content', '<missing>', Base64ExpectedTxt, StrSubstNo(CorrectParameterTxt, 'content'));
        ProblemCount += 1;
    end;

    /// <summary>Returns true when the request supplies a usable value for one alternative key. A malformed supplied value already has its own format error, so it counts as supplied.</summary>
    procedure HasSelectionInput(Request: JsonObject; ParameterName: Text): Boolean
    var
        Token: JsonToken;
        EntryNo: Integer;
    begin
        if not Request.Get(ParameterName, Token) then
            exit(false);
        if not Token.IsValue() then
            exit(true);
        if Token.AsValue().IsNull() then
            exit(false);
        if ParameterName in ['subscriptionLineEntryNo', 'usageDataSubscriptionEntryNo'] then
            if Evaluate(EntryNo, Token.AsValue().AsText(), 9) then
                exit(EntryNo <> 0);
        exit(Token.AsValue().AsText() <> '');
    end;

    /// <summary>Checks every entry of a documents array (partner, documentType, documentNo, vendorInvoiceNo) before the first document is touched.</summary>
    procedure CollectNestedProblems(var Argument: Record "Message Argument ori"; DocumentsToken: JsonToken; var ProblemCount: Integer)
    var
        Entry: JsonToken;
        Values: JsonArray;
        Item: JsonObject;
        Index: Integer;
        Path: Text;
        Received: Text;
        DocumentPathTxt: Label 'documents[%1]', Locked = true;
    begin
        if not DocumentsToken.IsArray() then
            exit;
        Values := DocumentsToken.AsArray();
        if Values.Count() = 0 then begin
            Argument.AddError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingParameterErr, 'documents'), 'documents', '[]', JsonArrayTxt, StrSubstNo(CorrectParameterTxt, 'documents'));
            ProblemCount += 1;
        end;
        Index := 0;
        foreach Entry in Values do begin
            Path := StrSubstNo(DocumentPathTxt, Index);
            if not Entry.IsObject() then begin
                Entry.WriteTo(Received);
                Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, InvalidValueText(Path, JsonObjectTxt), Path, Received, JsonObjectTxt, StrSubstNo(CorrectParameterTxt, Path));
                ProblemCount += 1;
            end else begin
                Item := Entry.AsObject();
                CheckNestedProperty(Argument, Item, 'partner', Path + '.partner', true, 'Customer|Vendor', 0, ProblemCount);
                CheckNestedProperty(Argument, Item, 'documentType', Path + '.documentType', true, 'Invoice|Credit Memo', 0, ProblemCount);
                CheckNestedProperty(Argument, Item, 'documentNo', Path + '.documentNo', true, '', 20, ProblemCount);
                CheckNestedProperty(Argument, Item, 'vendorInvoiceNo', Path + '.vendorInvoiceNo', false, '', 35, ProblemCount);
            end;
            Index += 1;
        end;
    end;

    local procedure GetTypeName(var Argument: Record "Message Argument ori"): Text
    var
        TypeIndex: Integer;
    begin
        TypeIndex := Argument."Type".Ordinals().IndexOf(Argument."Type".AsInteger());
        if TypeIndex < 1 then
            exit('');
        exit(Argument."Type".Names().Get(TypeIndex));
    end;

    local procedure CheckNestedProperty(var Argument: Record "Message Argument ori"; Item: JsonObject; PropertyName: Text; Path: Text; Required: Boolean; Allowed: Text; MaximumLength: Integer; var ProblemCount: Integer)
    var
        Token: JsonToken;
        Received: Text;
        Candidate: Text;
        Found: Boolean;
        AllowedValues: List of [Text];
        Expected: Text;
        ErrorCode: Enum "Bifrost Error Code ori";
    begin
        if not Item.Get(PropertyName, Token) then begin
            if Required then begin
                Argument.AddError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingParameterErr, Path), Path, '<missing>', StrSubstNo(ExpectedValueTxt, Path), StrSubstNo(CorrectParameterTxt, Path));
                ProblemCount += 1;
            end;
            exit;
        end;
        Token.WriteTo(Received);
        Expected := StrSubstNo(TextValueTxt, Path);
        ErrorCode := "Bifrost Error Code ori"::InvalidParameterFormat;
        if Token.IsValue() then
            if Token.AsValue().IsNull() then begin
                if Required then begin
                    ErrorCode := "Bifrost Error Code ori"::MissingParameter;
                    Received := '<missing>';
                end;
            end else begin
                Received := Token.AsValue().AsText();
                if Required and (Received = '') then begin
                    ErrorCode := "Bifrost Error Code ori"::MissingParameter;
                    Received := '<missing>';
                end else
                    if (MaximumLength > 0) and (StrLen(Received) > MaximumLength) then
                        Expected := StrSubstNo(MaximumLengthTxt, MaximumLength)
                    else begin
                        Found := true;
                        if Allowed <> '' then begin
                            Found := false;
                            AllowedValues := Allowed.Split('|');
                            foreach Candidate in AllowedValues do
                                if LowerCase(Candidate) = LowerCase(Received) then
                                    Found := true;
                            ErrorCode := "Bifrost Error Code ori"::InvalidParameter;
                            Expected := Allowed;
                        end;
                    end;
            end;
        if Found then
            exit;
        if ErrorCode = "Bifrost Error Code ori"::MissingParameter then
            Argument.AddError(ErrorCode, StrSubstNo(MissingParameterErr, Path), Path, Received, Expected, StrSubstNo(CorrectParameterTxt, Path))
        else
            Argument.AddError(ErrorCode, InvalidValueText(Path, Expected), Path, Received, Expected, StrSubstNo(CorrectParameterTxt, Path));
        ProblemCount += 1;
    end;

    /// <summary>Checks every value of the selection arrays the contract declares (entry numbers, line numbers, package codes, merge lines).</summary>
    procedure CollectSelectionProblems(var Argument: Record "Message Argument ori"; var ProblemCount: Integer)
    var
        Token: JsonToken;
        Entry: JsonToken;
        NumberToken: JsonToken;
        Values: JsonArray;
        Item: JsonObject;
        Definition: JsonObject;
        Definitions: JsonArray;
        Contract: Interface "Msg Contract ori";
        Request: JsonObject;
        TypeName: Text;
        ParameterName: Text;
        Path: Text;
        Received: Text;
        Index: Integer;
        EntryNo: Integer;
        Valid: Boolean;
        PathTxt: Label '%1[%2]', Locked = true;
    begin
        Request := Argument.GetRequestJson();
        TypeName := GetTypeName(Argument);
        Contract := Argument."Type";
        Contract.GetParameters(Definitions);
        foreach Token in Definitions do begin
            Definition := Token.AsObject();
            ParameterName := GetText(Definition, 'name', false);
            if ParameterName in ['entryNos', 'subscriptionLineEntryNos', 'contractLineNos', 'subscriptionPackageCodes', 'lines'] then
                if Request.Get(ParameterName, Token) then
                    if Token.IsArray() then begin
                        Values := Token.AsArray();
                        Index := 0;
                        foreach Entry in Values do begin
                            Path := StrSubstNo(PathTxt, ParameterName, Index);
                            Entry.WriteTo(Received);
                            Valid := false;
                            if (ParameterName = 'lines') and (TypeName = 'Subscription.Contract.MergeLines') then begin
                                if Entry.IsObject() then begin
                                    Item := Entry.AsObject();
                                    if Item.Get('lineNo', NumberToken) then
                                        if NumberToken.IsValue() then
                                            if not NumberToken.AsValue().IsNull() then
                                                Valid := Evaluate(EntryNo, NumberToken.AsValue().AsText(), 9);
                                    CheckNestedProperty(Argument, Item, 'contractNo', Path + '.contractNo', false, '', 20, ProblemCount);
                                end;
                            end else
                                if Entry.IsValue() then
                                    if not Entry.AsValue().IsNull() then begin
                                        Received := Entry.AsValue().AsText();
                                        if ParameterName = 'subscriptionPackageCodes' then
                                            Valid := (Received <> '') and (StrLen(Received) <= 20)
                                        else
                                            Valid := Evaluate(EntryNo, Received, 9);
                                    end;
                            if Valid and (ParameterName <> 'subscriptionPackageCodes') then
                                Received := Format(EntryNo, 0, 9);
                            if not Valid then begin
                                Argument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, InvalidValueText(Path, ElementText(ParameterName)), Path, Received, ElementText(ParameterName), StrSubstNo(CorrectParameterTxt, Path));
                                ProblemCount += 1;
                            end;
                            Index += 1;
                        end;
                    end;
        end;
    end;

    local procedure ElementText(ParameterName: Text): Text
    var
        WholeNumberTxt: Label 'a whole number', Comment = 'is-IS=heil tala';
        PackageCodeTxt: Label 'a Subscription Package code of at most 20 characters', Comment = 'is-IS=kóði áskriftarpakka, 20 stafir að hámarki';
        MergeLineTxt: Label 'an object with a whole number in lineNo', Comment = 'is-IS=hlutur með heila tölu í lineNo';
    begin
        case ParameterName of
            'subscriptionPackageCodes':
                exit(PackageCodeTxt);
            'lines':
                exit(MergeLineTxt);
        end;
        exit(WholeNumberTxt);
    end;

    local procedure ValidParameterValue(ValueToken: JsonToken; ParameterType: Text; Expected: Text): Boolean
    var
        DateValue: Date;
        DecimalValue: Decimal;
        IntegerValue: Integer;
        TextValue: Text;
    begin
        if ParameterType = 'array' then
            exit(ValueToken.IsArray());
        if ParameterType = 'object' then
            exit(ValueToken.IsObject());
        if not ValueToken.IsValue() then
            exit(false);
        if ValueToken.AsValue().IsNull() then
            exit(false);
        TextValue := ValueToken.AsValue().AsText();
        if Expected = 'YYYY-MM-DD' then
            exit((StrLen(TextValue) = 10) and Evaluate(DateValue, TextValue, 9));
        case ParameterType of
            'integer':
                exit(Evaluate(IntegerValue, TextValue, 9));
            'number':
                exit(Evaluate(DecimalValue, TextValue, 9));
            'boolean':
                exit(LowerCase(TextValue) in ['true', 'false', '1', '0']);
            'string':
                exit(true);
        end;
        exit(true);
    end;

    local procedure AllowedParameterValue(Definition: JsonObject; ValueToken: JsonToken): Boolean
    var
        AllowedToken: JsonToken;
        Candidate: JsonToken;
        Entry: JsonToken;
        Matches: Boolean;
    begin
        if not Definition.Get('allowed', AllowedToken) then
            exit(true);
        if not AllowedToken.IsArray() then
            exit(true);
        if ValueToken.IsArray() then begin
            foreach Entry in ValueToken.AsArray() do begin
                Matches := false;
                if Entry.IsValue() then
                    if not Entry.AsValue().IsNull() then
                        foreach Candidate in AllowedToken.AsArray() do
                            if LowerCase(Candidate.AsValue().AsText()) = LowerCase(Entry.AsValue().AsText()) then
                                Matches := true;
                if not Matches then
                    exit(false);
            end;
            exit(true);
        end;
        if not ValueToken.IsValue() then
            exit(true);
        foreach Candidate in AllowedToken.AsArray() do
            if LowerCase(Candidate.AsValue().AsText()) = LowerCase(ValueToken.AsValue().AsText()) then
                exit(true);
        exit(false);
    end;

    local procedure GetAllowedText(Definition: JsonObject): Text
    var
        AllowedToken: JsonToken;
        Result: Text;
    begin
        if Definition.Get('allowed', AllowedToken) then
            AllowedToken.WriteTo(Result);
        exit(Result);
    end;

    local procedure IsCodeParameter(ParameterName: Text): Boolean
    begin
        exit(ParameterName in ['billingTemplateCode', 'contractNo', 'customerContractNo', 'documentNo', 'itemNo', 'priceUpdateTemplateCode', 'purchaseInvoiceNo', 'subscriptionHeaderNo', 'subscriptionPackageCode', 'supplierNo', 'vendorContractNo']);
    end;

    /// <summary>Returns true when the request carries a non-null value for the property.</summary>
    procedure HasValue(RequestJson: JsonObject; PropertyName: Text): Boolean
    var
        JToken: JsonToken;
    begin
        if not RequestJson.Get(PropertyName, JToken) then
            exit(false);
        if not JToken.IsValue() then
            exit(false);
        exit(not JToken.AsValue().IsNull());
    end;

    /// <summary>
    /// Reads a JSON array from the request. Returns false when the property is absent or null,
    /// which lets the caller fall back to its own default. Errors when the property is present
    /// with a value that is not an array, so a malformed request is reported rather than
    /// silently treated as "not supplied".
    /// </summary>
    procedure TryGetArray(RequestJson: JsonObject; PropertyName: Text; var Value: JsonArray): Boolean
    var
        JToken: JsonToken;
    begin
        Clear(Value);
        if not RequestJson.Get(PropertyName, JToken) then
            exit(false);
        if JToken.IsValue() then
            if JToken.AsValue().IsNull() then
                exit(false);
        if not JToken.IsArray() then
            RaiseError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(NotAnArrayErr, PropertyName), PropertyName, '', 'array');
        Value := JToken.AsArray();
        exit(true);
    end;

    /// <summary>
    /// Reads an optional JSON array of record entry numbers and turns it into a filter the database
    /// can apply. Every element has to be a value that reads as a whole number - anything else is
    /// rejected rather than quietly skipped, so a caller who sends the wrong shape is told so.
    /// Fills SelectedEntryNos with the distinct numbers, and returns the ''Entry No.'' filter to
    /// apply before reading: the numbers themselves while the list is short enough for one filter
    /// expression, and an empty text once it is not - past that point the caller keeps every
    /// candidate row and tests it against SelectedEntryNos, which costs one dictionary lookup a row
    /// and cannot run into the length a filter expression is allowed to have. An empty text is also
    /// what an absent property returns, and then SelectedEntryNos is empty too, which means
    /// "no selection - take everything".
    /// </summary>
    procedure GetEntryNoSelection(RequestJson: JsonObject; PropertyName: Text; var SelectedEntryNos: Dictionary of [Integer, Boolean]) EntryNoFilter: Text
    var
        EntryNoJsonArray: JsonArray;
        EntryNoJToken: JsonToken;
        EntryNo: Integer;
        MaxInlineEntryNos: Integer;
    begin
        Clear(SelectedEntryNos);
        if not TryGetArray(RequestJson, PropertyName, EntryNoJsonArray) then
            exit('');

        foreach EntryNoJToken in EntryNoJsonArray do begin
            if not EntryNoJToken.IsValue() then
                RaiseError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidEntryNoArrayErr, PropertyName), PropertyName, '', IntegerArrayTxt);
            if not Evaluate(EntryNo, EntryNoJToken.AsValue().AsText(), 9) then
                RaiseError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidEntryNoArrayErr, PropertyName), PropertyName, '', IntegerArrayTxt);
            if not SelectedEntryNos.ContainsKey(EntryNo) then
                SelectedEntryNos.Add(EntryNo, true);
        end;

        // Ten digits and a separator per entry number keeps a full list of this many comfortably
        // inside what Business Central accepts as a single filter expression.
        MaxInlineEntryNos := 50;
        if (SelectedEntryNos.Count() = 0) or (SelectedEntryNos.Count() > MaxInlineEntryNos) then
            exit('');

        foreach EntryNo in SelectedEntryNos.Keys() do begin
            if EntryNoFilter <> '' then
                EntryNoFilter += '|';
            EntryNoFilter += Format(EntryNo, 0, 9);
        end;
        exit(EntryNoFilter);
    end;

    /// <summary>Reads a text value. Errors when Required and the value is absent.</summary>
    procedure GetText(RequestJson: JsonObject; PropertyName: Text; Required: Boolean) Value: Text
    var
        JToken: JsonToken;
    begin
        if not HasValue(RequestJson, PropertyName) then begin
            if Required then
                RaiseError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingParameterErr, PropertyName), PropertyName, '', StrSubstNo(ExpectedValueTxt, PropertyName));
            exit('');
        end;
        RequestJson.Get(PropertyName, JToken);
        Value := JToken.AsValue().AsText();
    end;

    /// <summary>Reads a Code[20] value and verifies it fits the field length.</summary>
    procedure GetCode20(RequestJson: JsonObject; PropertyName: Text; Required: Boolean) Value: Code[20]
    var
        TextValue: Text;
    begin
        TextValue := GetText(RequestJson, PropertyName, Required);
        if StrLen(TextValue) > MaxStrLen(Value) then
            RaiseError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(ValueTooLongErr, PropertyName, MaxStrLen(Value)), PropertyName, TextValue, StrSubstNo(MaximumLengthTxt, MaxStrLen(Value)));
        Value := CopyStr(TextValue, 1, MaxStrLen(Value));
    end;

    /// <summary>Reads a date value written in the ISO format YYYY-MM-DD.</summary>
    procedure GetDate(RequestJson: JsonObject; PropertyName: Text; Required: Boolean) Value: Date
    var
        TextValue: Text;
    begin
        TextValue := GetText(RequestJson, PropertyName, Required);
        if TextValue = '' then
            exit(0D);
        if not Evaluate(Value, TextValue, 9) then
            RaiseDateRefusal(PropertyName, TextValue);
    end;

    local procedure RaiseDateRefusal(ParameterName: Text; Received: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
        MessageText: Text;
    begin
        MessageText := StrSubstNo(InvalidDateErr, ParameterName);
        TempArgument.AddError("Bifrost Error Code ori"::InvalidParameterFormat, MessageText, ParameterName, Received, 'YYYY-MM-DD', DateNextStep(ParameterName, Received));
        TempArgument.RaiseCollectedErrors("Bifrost Error Code ori"::MultipleErrors, MessageText);
    end;

    /// <summary>Reads a date value, falling back to the given default when absent.</summary>
    procedure GetDateOrDefault(RequestJson: JsonObject; PropertyName: Text; DefaultValue: Date) Value: Date
    begin
        Value := GetDate(RequestJson, PropertyName, false);
        if Value = 0D then
            Value := DefaultValue;
    end;

    /// <summary>Reads a decimal value written with a decimal point.</summary>
    procedure GetDecimal(RequestJson: JsonObject; PropertyName: Text; Required: Boolean) Value: Decimal
    var
        JToken: JsonToken;
        TextValue: Text;
    begin
        if not HasValue(RequestJson, PropertyName) then begin
            if Required then
                RaiseError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingParameterErr, PropertyName), PropertyName, '', StrSubstNo(ExpectedValueTxt, PropertyName));
            exit(0);
        end;
        RequestJson.Get(PropertyName, JToken);
        TextValue := JToken.AsValue().AsText();
        if not Evaluate(Value, TextValue, 9) then
            RaiseError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidDecimalErr, PropertyName), PropertyName, TextValue, 'number');
    end;

    /// <summary>Reads an integer value.</summary>
    procedure GetInteger(RequestJson: JsonObject; PropertyName: Text; Required: Boolean) Value: Integer
    var
        JToken: JsonToken;
        TextValue: Text;
    begin
        if not HasValue(RequestJson, PropertyName) then begin
            if Required then
                RaiseError("Bifrost Error Code ori"::MissingParameter, StrSubstNo(MissingParameterErr, PropertyName), PropertyName, '', StrSubstNo(ExpectedValueTxt, PropertyName));
            exit(0);
        end;
        RequestJson.Get(PropertyName, JToken);
        TextValue := JToken.AsValue().AsText();
        if not Evaluate(Value, TextValue, 9) then
            RaiseError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(InvalidIntegerErr, PropertyName), PropertyName, TextValue, 'integer');
    end;

    /// <summary>Reads a boolean value, falling back to the given default when absent.</summary>
    procedure GetBoolean(RequestJson: JsonObject; PropertyName: Text; DefaultValue: Boolean) Value: Boolean
    var
        JToken: JsonToken;
        TextValue: Text;
        TrueTok: Label 'TRUE', Locked = true;
        OneTok: Label '1', Locked = true;
        FalseTok: Label 'FALSE', Locked = true;
        ZeroTok: Label '0', Locked = true;
    begin
        if not HasValue(RequestJson, PropertyName) then
            exit(DefaultValue);
        RequestJson.Get(PropertyName, JToken);
        TextValue := UpperCase(JToken.AsValue().AsText());
        case TextValue of
            TrueTok, OneTok:
                exit(true);
            FalseTok, ZeroTok:
                exit(false);
            else
                exit(DefaultValue);
        end;
    end;

    /// <summary>
    /// Reads the service partner. Accepts 'Customer' or 'Vendor' in any casing and
    /// falls back to the given default when the property is absent.
    /// </summary>
    procedure GetServicePartner(RequestJson: JsonObject; PropertyName: Text; DefaultPartner: Enum "Service Partner") Partner: Enum "Service Partner"
    var
        TextValue: Text;
        CustomerTok: Label 'CUSTOMER', Locked = true;
        VendorTok: Label 'VENDOR', Locked = true;
    begin
        TextValue := GetText(RequestJson, PropertyName, false);
        if TextValue = '' then
            exit(DefaultPartner);
        case UpperCase(TextValue) of
            CustomerTok:
                exit(Enum::"Service Partner"::Customer);
            VendorTok:
                exit(Enum::"Service Partner"::Vendor);
            else
                RaiseError("Bifrost Error Code ori"::InvalidParameter, StrSubstNo(InvalidPartnerErr, PropertyName), PropertyName, TextValue, PartnerValuesTxt);
        end;
    end;

    /// <summary>Returns the subject when set, otherwise the named request property. The request and the key come first, as in every other reader, so the key reads as a request key.</summary>
    procedure GetSubjectOr(RequestJson: JsonObject; PropertyName: Text; var Argument: Record "Message Argument ori"; Required: Boolean) Value: Code[20]
    begin
        if Argument.Subject <> '' then begin
            if StrLen(Argument.Subject) > MaxStrLen(Value) then
                RaiseError("Bifrost Error Code ori"::InvalidParameterFormat, StrSubstNo(ValueTooLongErr, PropertyName, MaxStrLen(Value)), PropertyName, Argument.Subject, StrSubstNo(MaximumLengthTxt, MaxStrLen(Value)));
            exit(CopyStr(Argument.Subject, 1, MaxStrLen(Value)));
        end;
        exit(GetCode20(RequestJson, PropertyName, Required));
    end;

    /// <summary>Writes a success response and stamps the JSON content type.</summary>
    procedure RespondWithSuccess(var Argument: Record "Message Argument ori"; var ResponseJson: JsonObject)
    var
        SuccessTok: Label 'Success', Locked = true;
    begin
        if not ResponseJson.Contains('status') then
            ResponseJson.Add('status', SuccessTok);
        Argument.SetResponseJson(ResponseJson);
        Argument."Content Type" := Argument.GetContentTypeJson();
    end;

    /// <summary>
    /// Names a recurring billing document type for a JSON response. Format() on the enum would
    /// return the caption in the caller's language, and Format(..., 0, 9) returns the bare
    /// ordinal, so neither gives a stable token an integration can switch on. These are the
    /// Microsoft enum value names, written out as locked labels.
    /// </summary>
    procedure FormatDocumentType(Value: Enum "Rec. Billing Document Type"): Text
    var
        NoneTok: Label 'None', Locked = true;
        InvoiceTok: Label 'Invoice', Locked = true;
        CreditMemoTok: Label 'Credit Memo', Locked = true;
    begin
        case Value of
            Value::None:
                exit(NoneTok);
            Value::Invoice:
                exit(InvoiceTok);
            Value::"Credit Memo":
                exit(CreditMemoTok);
        end;
        exit(Format(Value, 0, 9));
    end;

    /// <summary>
    /// Names a usage data processing status for a JSON response, for the same reason
    /// FormatDocumentType exists: neither Format() nor Format(..., 0, 9) yields a stable token.
    /// </summary>
    procedure FormatProcessingStatus(Value: Enum "Processing Status"): Text
    var
        NoneTok: Label 'None', Locked = true;
        OkTok: Label 'Ok', Locked = true;
        ErrorTok: Label 'Error', Locked = true;
        ClosedTok: Label 'Closed', Locked = true;
    begin
        case Value of
            Value::None:
                exit(NoneTok);
            Value::Ok:
                exit(OkTok);
            Value::Error:
                exit(ErrorTok);
            Value::Closed:
                exit(ClosedTok);
        end;
        exit(Format(Value, 0, 9));
    end;

    /// <summary>
    /// The outcome of one Usage Data Import, shared by Subscription.Usage.ImportData and every step of
    /// Subscription.Usage.Process (#215). Microsoft often leaves the import itself at None when a line fails, so the
    /// import counts as Error when it, one of its imported lines or one of its billing lines is in Error.
    /// </summary>
    /// <param name="UsageDataImport">The import, read after the step.</param>
    /// <param name="StepFailed">True when the step's Codeunit.Run failed; that is an Error even when nothing was stored.</param>
    /// <param name="FailureText">The error text caught from that failed run, or empty.</param>
    /// <param name="Reason">Returns why the import is in Error: the import's own reason, else that of the first failed imported line, else of the first failed billing line, else the caught error text, else a translated instruction. Empty when the import is not in Error.</param>
    /// <returns>The status to report.</returns>
    procedure GetUsageImportOutcome(UsageDataImport: Record "Usage Data Import"; StepFailed: Boolean; FailureText: Text; var Reason: Text): Enum "Processing Status"
    var
        LineReason: Text;
        LineInError: Boolean;
        NoReasonTxt: Label 'Usage Data Import %1 is in error and no reason is stored. Look at its imported lines and billing lines with Processing Status Error, correct the usage data or the setup, and run Subscription.Usage.Process again.', Comment = '%1 = entry number||is-IS=Innflutningsfærsla %1 fyrir notkunargögn er í villu og engin ástæða er vistuð. Skoðaðu innfluttar línur og reikningslínur hennar þar sem vinnslustaðan er Villa, leiðréttu notkunargögnin eða uppsetninguna og keyrðu Subscription.Usage.Process aftur.';
    begin
        Reason := '';
        LineInError := FindUsageLineError(UsageDataImport."Entry No.", LineReason);
        if not (StepFailed or LineInError or (UsageDataImport."Processing Status" = UsageDataImport."Processing Status"::Error)) then
            exit(UsageDataImport."Processing Status");

        if UsageDataImport."Processing Status" = UsageDataImport."Processing Status"::Error then begin
            UsageDataImport.CalcFields(Reason);
            Reason := ReadStoredReason(UsageDataImport, UsageDataImport.FieldNo(Reason), UsageDataImport."Reason (Preview)");
        end;
        if Reason = '' then
            Reason := LineReason;
        if Reason = '' then
            Reason := FailureText;
        if Reason = '' then
            Reason := StrSubstNo(NoReasonTxt, UsageDataImport."Entry No.");
        exit(Enum::"Processing Status"::Error);
    end;

    /// <summary>True when an imported or billing line of the import is in Error; returns the first stored reason, imported lines first, each by Entry No.</summary>
    local procedure FindUsageLineError(ImportEntryNo: Integer; var Reason: Text) InError: Boolean
    var
        ImportedLine: Record "Usage Data Generic Import";
        BillingLine: Record "Usage Data Billing";
    begin
        Reason := '';
        ImportedLine.SetCurrentKey("Entry No.");
        ImportedLine.SetRange("Usage Data Import Entry No.", ImportEntryNo);
        ImportedLine.SetRange("Processing Status", ImportedLine."Processing Status"::Error);
        ImportedLine.SetLoadFields("Reason Preview");
        if ImportedLine.FindSet() then begin
            InError := true;
            repeat
                ImportedLine.CalcFields(Reason);
                Reason := ReadStoredReason(ImportedLine, ImportedLine.FieldNo(Reason), ImportedLine."Reason Preview");
            until (Reason <> '') or (ImportedLine.Next() = 0);
        end;
        if Reason <> '' then
            exit;

        BillingLine.SetCurrentKey("Entry No.");
        BillingLine.SetRange("Usage Data Import Entry No.", ImportEntryNo);
        BillingLine.SetRange("Processing Status", BillingLine."Processing Status"::Error);
        BillingLine.SetLoadFields("Reason (Preview)");
        if BillingLine.FindSet() then begin
            InError := true;
            repeat
                BillingLine.CalcFields(Reason);
                Reason := ReadStoredReason(BillingLine, BillingLine.FieldNo(Reason), BillingLine."Reason (Preview)");
            until (Reason <> '') or (BillingLine.Next() = 0);
        end;
    end;

    /// <summary>Reads the whole reason Microsoft stored on a usage data record, every line of it; the 80 character preview is used only when the Reason BLOB is empty.</summary>
    /// <param name="RecordVariant">The record, with its Reason BLOB calculated.</param>
    /// <param name="ReasonFieldNo">The field number of the Reason BLOB.</param>
    /// <param name="Preview">The value of Reason (Preview).</param>
    /// <returns>The stored reason, or empty.</returns>
    procedure ReadStoredReason(RecordVariant: Variant; ReasonFieldNo: Integer; Preview: Text): Text
    var
        TempBlob: Codeunit "Temp Blob";
        TypeHelper: Codeunit "Type Helper";
        ReasonStream: InStream;
        ReasonText: Text;
    begin
        TempBlob.FromRecord(RecordVariant, ReasonFieldNo);
        if TempBlob.HasValue() then begin
            TempBlob.CreateInStream(ReasonStream, TextEncoding::UTF8);
            ReasonText := TypeHelper.ReadAsTextWithSeparator(ReasonStream, TypeHelper.LFSeparator());
        end;
        if ReasonText.Trim() = '' then
            exit(Preview);
        exit(ReasonText);
    end;

    /// <summary>
    /// Refuses to clear a billing proposal or delete billing documents when a Billing Template bills
    /// automatically and the user is not set up for automated contract billing. This is the rule of
    /// Microsoft's internal "Billing Proposal".DisplayErrorIfNotAuthorizedToClearProposalOrDeleteDocuments
    /// (BCApps src/Apps/W1/Subscription Billing/App/Billing/Codeunits/BillingProposal.Codeunit.al, releases/28.x
    /// a674a13), rewritten here because the procedure is internal; see docs/microsoft-dependencies.md.
    /// </summary>
    procedure AssertMayClearBillingProposal()
    var
        BillingTemplate: Record "Billing Template";
        UserSetup: Record "User Setup";
        NotAuthorizedErr: Label 'You are not authorized to clear billing proposals or delete billing documents while a Billing Template bills automatically. Set Auto Contract Billing on your user in User Setup.', Comment = 'is-IS=Þú hefur ekki heimild til að hreinsa reikningstillögur eða eyða reikningsskjölum á meðan reikningssniðmát gerir reikninga sjálfvirkt. Merktu við Reikningsregla samnings á notandanum þínum í Uppsetningu notanda.';
    begin
        BillingTemplate.ReadIsolation := IsolationLevel::ReadCommitted;
        BillingTemplate.SetFilter(Automation, '<>%1', BillingTemplate.Automation::None);
        if BillingTemplate.IsEmpty() then
            exit;
        UserSetup.ReadIsolation := IsolationLevel::ReadCommitted;
        if UserSetup.Get(UserId()) then
            if UserSetup."Auto Contract Billing" then
                exit;
        RaiseRefusal("Bifrost Error Code ori"::PreconditionFailed, NotAuthorizedErr, 'permission', 'Auto Contract Billing');
    end;

    /// <summary>Formats a date for a JSON response using the ISO format.</summary>
    procedure FormatDate(Value: Date): Text
    begin
        if Value = 0D then
            exit('');
        exit(Format(Value, 0, 9));
    end;

    /// <summary>Formats a decimal for a JSON response using culture invariant formatting.</summary>
    procedure FormatDecimal(Value: Decimal): Text
    begin
        exit(Format(Value, 0, 9));
    end;
}
