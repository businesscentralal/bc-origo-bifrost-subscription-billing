namespace Origo.Bifrost.SubscriptionBilling;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;

/// <summary>
/// Implements the <c>Subscription.Line.Create</c> Bifrost message type.
/// Applies a Subscription Package to an existing Subscription Header, letting Microsoft's own
/// package application logic derive prices, billing rhythms and dates for each new Subscription
/// Line. A plain Data.Records.Set cannot do this because the lines to insert, and the values on
/// them, are computed by the package application codeunit rather than supplied by the caller.
/// </summary>
codeunit 10035036 "Sub Line Create Impl ori" implements "Msg Interface ori", "Msg Discovery ori", "Msg Contract ori"
{
    TableNo = "Message Argument ori";

    var
        Helper: Codeunit "Sub Helper ori";
        ContractParts: Codeunit "Sub Contract Parts ori";
        NoSourceErr: Label 'Subscription ''%1'' has no customer in Source No., so no Subscription Line can be created on it.', Comment = '%1 = Subscription number||is-IS=Áskriftin ''%1'' hefur engan viðskiptamann í Upprunanúmeri og því er ekki hægt að stofna áskriftarlínu á henni.';
        NoSourceNextStepTxt: Label 'Fill in the source (Source No.) on Subscription ''%1'' and resend the request.', Comment = '%1 = Subscription number||is-IS=Fylltu út upprunann (Upprunanúmer) á áskriftinni ''%1'' og sendu beiðnina aftur.';
        HeaderNotFoundErr: Label 'The Subscription Header ''%1'' does not exist.', Comment = '%1 = subscription header no.||is-IS=Áskriftarhausinn ''%1'' er ekki til.';
        PackageNotFoundErr: Label 'The Subscription Package ''%1'' does not exist.', Comment = '%1 = subscription package code||is-IS=Áskriftarpakkinn ''%1'' er ekki til.';
        EndBeforeStartErr: Label 'The parameter ''subscriptionLineEndDate'' (%1) must not be before the resolved subscription line start date (%2).', Comment = '%1 = supplied end date, %2 = resolved start date||is-IS=Færibreytan ''subscriptionLineEndDate'' (%1) má ekki vera á undan reiknaðri upphafsdagsetningu áskriftarlínu (%2).';
        DescriptionLbl: Label 'Applies a Subscription Package to a Subscription Header, creating Subscription Lines from the package. Returns the number and entry numbers of the lines created.', MaxLength = 250, Comment = 'is-IS=Beitir áskriftarpakka á áskriftarhaus og býr til áskriftarlínur út frá pakkanum. Skilar fjölda og færslunúmerum þeirra lína sem urðu til.';

    procedure IsEnabled(): Boolean
    var
        Configured: Codeunit "Sub Configured ori";
    begin
        exit(Configured.IsConfigured());
    end;

    procedure GetFilterTableNo() FilterTableId: Integer
    begin
        exit(Database::"Subscription Header");
    end;

    procedure GetDescription() Description: Text[250]
    begin
        exit(DescriptionLbl);
    end;

    procedure GetKeywords(): Text
    var
        KeywordsLbl: Label 'add subscription lines, apply subscription package, create subscription lines from package, add package to subscription, new subscription lines, add usage based lines, attach package to subscription header, assign package lines', Comment = 'is-IS=bæta við áskriftarlínum, beita áskriftarpakka, stofna áskriftarlínur út frá pakka, bæta pakka við áskrift, nýjar áskriftarlínur, bæta við notkunartengdum línum, tengja pakka við áskriftarhaus, úthluta pakkalínum';
    begin
        exit(KeywordsLbl);
    end;

    procedure GetSelectionDescription(): Text
    var
        SelectionLbl: Label 'Create Subscription Lines: applies a Subscription Package to a Subscription Header and creates the package''s lines. Writes data; no contract is touched and nothing is billed. Attach the lines to a contract afterwards with Subscription.Contract.GetLines or Subscription.VendorContract.GetLines.', Comment = 'is-IS=Stofna áskriftarlínur: beitir áskriftarpakka á áskriftarhaus og býr til línur pakkans. Skrifar gögn; enginn samningur er snertur og ekkert er reikningsfært. Línurnar eru tengdar við samning á eftir með Subscription.Contract.GetLines eða Subscription.VendorContract.GetLines.';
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
        Parameters := ContractParts.LineCreateParameters();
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
        Examples.Add(ContractMgt.Example('Apply a package to a Subscription',
            '{"type":"Subscription.Line.Create","subject":"SUB000010","data":{"subscriptionPackageCode":"STANDARD","subscriptionLineStartDate":"2026-09-01"}}',
            '{"status":"Success","subscriptionHeaderNo":"SUB000010","subscriptionPackageCode":"STANDARD","linesCreated":3,"createdLines":[1001,1002,1003]}'));
        exit(true);
    end;

    procedure GetOverview(var Overview: Text): Boolean
    begin
        Overview := 'Creates Subscription Lines on an existing Subscription Header by applying a Subscription Package, through Microsoft''s own package application, the ' +
            'logic the Subscription page uses. Prices, billing rhythm and dates come from the package.';
        exit(true);
    end;

    procedure GetNotes(var Notes: Text): Boolean
    begin
        Notes := ('Every package line becomes a Subscription Line, unless usageBasedBillingPackageLinesOnly leaves it out. ' +
            ContractParts.BooleanNote() +
            ContractParts.IsolationNote()).TrimEnd();
        exit(true);
    end;

    local procedure ContractType(): Text
    begin
        exit('Subscription.Line.Create');
    end;

    procedure GetMessageDirection() MessageDirection: Enum "Msg Direction ori"
    begin
        exit(Enum::"Msg Direction ori"::Inbound);
    end;

    trigger OnRun()
    begin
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

        if not Codeunit.Run(Codeunit::"Sub Line Create Impl ori", Argument) then
            Argument.RespondWithLastError();
    end;

    /// <summary>Applies the package and reports the Subscription Lines created. Called directly, or by OnRun when ExecuteBifrostTask runs this codeunit in its own transaction.</summary>
    procedure PerformWrite(var Argument: Record "Message Argument ori")
    // PerformWrite stays public: it was public in the released 28.0.4, and making it internal would raise AS0022.
    // The guard below is therefore its first statement, which also covers OnRun (it only calls PerformWrite).
    var
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionPackage: Record "Subscription Package";
        SubscriptionLine: Record "Subscription Line";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        CreatedLinesArray: JsonArray;
        SubscriptionHeaderNo: Code[20];
        SubscriptionPackageCode: Code[20];
        StartDate: Date;
        EndDate: Date;
        UsageBasedOnly: Boolean;
        MaxEntryNoBefore: Integer;
        LinesBefore: Integer;
        LinesAfter: Integer;
    begin
        Argument.AssertIsLicensed();
        RequestJson := Argument.GetRequestJson();
        SubscriptionHeaderNo := Helper.GetSubjectOr(RequestJson, 'subscriptionHeaderNo', Argument, true);
        SubscriptionPackageCode := Helper.GetCode20(RequestJson, 'subscriptionPackageCode', true);
        StartDate := Helper.GetDate(RequestJson, 'subscriptionLineStartDate', false);
        EndDate := Helper.GetDate(RequestJson, 'subscriptionLineEndDate', false);
        UsageBasedOnly := Helper.GetBoolean(RequestJson, 'usageBasedBillingPackageLinesOnly', false);

        if not SubscriptionHeader.Get(SubscriptionHeaderNo) then
            Helper.RaiseRefusal("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(HeaderNotFoundErr, SubscriptionHeaderNo), 'subscriptionHeaderNo', Format(SubscriptionHeaderNo, 0, 9));
        if SubscriptionHeader."Source No." = '' then
            Helper.RaiseRefusalWithNextStep("Bifrost Error Code ori"::PreconditionFailed, StrSubstNo(NoSourceErr, SubscriptionHeaderNo), 'subscriptionHeaderNo', SubscriptionHeaderNo, StrSubstNo(NoSourceNextStepTxt, SubscriptionHeaderNo));

        if not SubscriptionPackage.Get(SubscriptionPackageCode) then
            Helper.RaiseRefusal("Bifrost Error Code ori"::RecordNotFound, StrSubstNo(PackageNotFoundErr, SubscriptionPackageCode), 'subscriptionPackageCode', Format(SubscriptionPackageCode, 0, 9));
        SubscriptionPackage.SetRange(Code, SubscriptionPackageCode);
        CheckPackageLineDates(SubscriptionPackageCode, StartDate, EndDate, UsageBasedOnly);

        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeaderNo);
        LinesBefore := SubscriptionLine.Count();
        MaxEntryNoBefore := 0;
        SubscriptionLine.SetLoadFields("Entry No.");
        if SubscriptionLine.FindLast() then
            MaxEntryNoBefore := SubscriptionLine."Entry No.";

        SubscriptionHeader.InsertServiceCommitmentsFromServCommPackage(StartDate, EndDate, SubscriptionPackage, UsageBasedOnly);

        SubscriptionLine.Reset();
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeaderNo);
        LinesAfter := SubscriptionLine.Count();

        SubscriptionLine.SetFilter("Entry No.", '>%1', MaxEntryNoBefore);
        SubscriptionLine.SetLoadFields("Entry No.");
        if SubscriptionLine.FindSet() then
            repeat
                CreatedLinesArray.Add(SubscriptionLine."Entry No.");
            until SubscriptionLine.Next() = 0;

        ResponseJson.Add('status', 'Success');
        ResponseJson.Add('subscriptionHeaderNo', SubscriptionHeaderNo);
        ResponseJson.Add('subscriptionPackageCode', SubscriptionPackageCode);
        ResponseJson.Add('linesCreated', LinesAfter - LinesBefore);
        ResponseJson.Add('createdLines', CreatedLinesArray);
        Helper.RespondWithSuccess(Argument, ResponseJson);
    end;

    local procedure CheckPackageLineDates(PackageCode: Code[20]; StartDate: Date; EndDate: Date; UsageBasedOnly: Boolean)
    var
        PackageLine: Record "Subscription Package Line";
        ResolvedStartDate: Date;
    begin
        if EndDate = 0D then
            exit;

        PackageLine.SetRange("Subscription Package Code", PackageCode);
        if UsageBasedOnly then
            PackageLine.SetRange("Usage Based Billing", true);
        PackageLine.SetLoadFields("Subscription Package Code", "Usage Based Billing", "Sub. Line Start Formula");
        if PackageLine.FindSet() then
            repeat
                // Match Subscription Header.InsertServiceCommitmentsFromServCommPackage for each included line.
                ResolvedStartDate := StartDate;
                if ResolvedStartDate = 0D then
                    if Format(PackageLine."Sub. Line Start Formula") <> '' then
                        ResolvedStartDate := CalcDate(PackageLine."Sub. Line Start Formula", WorkDate())
                    else
                        ResolvedStartDate := WorkDate();
                if EndDate < ResolvedStartDate then
                    Helper.RaiseRefusal("Bifrost Error Code ori"::PreconditionFailed,
                        StrSubstNo(EndBeforeStartErr, Format(EndDate, 0, 9), Format(ResolvedStartDate, 0, 9)),
                        'subscriptionLineEndDate', Format(EndDate, 0, 9));
            until PackageLine.Next() = 0;
    end;
}
