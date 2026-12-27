namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;

/// <summary>
/// #45 AC02, AC06: Subscription.PriceUpdate.Perform. The perform tests of Microsoft's
/// "Contract Price Proposal Test" (codeunit 139690, BCApps releases/28.x a674a13) that need no posting,
/// ported onto this app's copy through the public dispatcher with the same assertions, plus the refusals,
/// the template filter, the committing path and a failed line.
/// </summary>
codeunit 95743 "Sub PU Perform Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        LibraryRandom: Codeunit "Library - Random";
        TestLib: Codeunit "Sub PU Test Lib ori";
        LicenceRequiredEnLbl: Label 'This operation requires a valid license.', Locked = true;
        LicenceRequiredIsLbl: Label 'Þessi aðgerð krefst gilds leyfis.', Locked = true;

    [Test]
    procedure Perform_DeletesTheProposalLines()
    var
        CustomerContract: Record "Customer Subscription Contract";
        ContractPriceUpdateLine: Record "Sub. Contr. Price Update Line";
        PriceUpdateTemplate: Record "Price Update Template";
        ResponseJson: JsonObject;
    begin
        // Port of TestIfContractPriceUpdateLinesAreDeletedAfterPerformPriceUpdate | #45 AC02 | Time: WorkDate-relative | Risk: None
        // [GIVEN] A Recent Item Prices proposal one month ahead.
        SeedAndPropose(CustomerContract, PriceUpdateTemplate, Enum::"Price Update Method"::"Recent Item Prices", 0, CalcDate('<1M>', WorkDate()), CalcDate('<1M>', WorkDate()));
        // [WHEN] It is performed.
        ResponseJson := TestLib.InvokePerform('', true);
        // [THEN] No proposal line is left.
        TestLib.AssertSuccess(ResponseJson, 'Perform must succeed.');
        Assert.RecordIsEmpty(ContractPriceUpdateLine);
    end;

    [Test]
    procedure Perform_FuturePerformDate_WritesPlannedSubscriptionLines()
    var
        CustomerContract: Record "Customer Subscription Contract";
        ContractPriceUpdateLine: Record "Sub. Contr. Price Update Line";
        TempContractPriceUpdateLine: Record "Sub. Contr. Price Update Line" temporary;
        PlannedSubscriptionLine: Record "Planned Subscription Line";
        PriceUpdateTemplate: Record "Price Update Template";
        ResponseJson: JsonObject;
    begin
        // Port of TestPlannedServiceCommitmentAfterPerformPriceUpdate | #45 AC02 | Time: WorkDate-relative | Risk: None
        // [GIVEN] A proposal whose Perform Update On is after the lines' Next Billing Date.
        SeedAndPropose(CustomerContract, PriceUpdateTemplate, Enum::"Price Update Method"::"Recent Item Prices", 0, CalcDate('<2M>', WorkDate()), CalcDate('<1M>', WorkDate()));
        ContractPriceUpdateLine.SetRange("Price Update Template Code", PriceUpdateTemplate.Code);
        ContractPriceUpdateLine.FindSet();
        repeat
            TempContractPriceUpdateLine := ContractPriceUpdateLine;
            TempContractPriceUpdateLine.Insert(false);
        until ContractPriceUpdateLine.Next() = 0;
        // [WHEN] It is performed.
        ResponseJson := TestLib.InvokePerform(PriceUpdateTemplate.Code, true);
        // [THEN] Every line got a Planned Subscription Line carrying the new prices, as Microsoft writes it.
        Assert.AreEqual(TempContractPriceUpdateLine.Count(), TestLib.ReadInteger(ResponseJson, 'plannedSubscriptionLinesCreated'), 'Every line must be planned.');
        Assert.AreEqual(0, TestLib.ReadInteger(ResponseJson, 'subscriptionLinesUpdated'), 'No line may change now.');
        TempContractPriceUpdateLine.FindSet();
        repeat
            PlannedSubscriptionLine.Get(TempContractPriceUpdateLine."Subscription Line Entry No.");
            PlannedSubscriptionLine.TestField(Price, TempContractPriceUpdateLine."New Price");
            PlannedSubscriptionLine.TestField("Calculation Base %", TempContractPriceUpdateLine."New Calculation Base %");
            PlannedSubscriptionLine.TestField("Calculation Base Amount", TempContractPriceUpdateLine."New Calculation Base");
            PlannedSubscriptionLine.TestField(Amount, TempContractPriceUpdateLine."New Amount");
            PlannedSubscriptionLine.TestField("Next Price Update", CalcDate(PriceUpdateTemplate."Price Binding Period", TempContractPriceUpdateLine."Perform Update On"));
            PlannedSubscriptionLine.TestField("Discount %", TempContractPriceUpdateLine."Discount %");
            PlannedSubscriptionLine.TestField("Discount Amount", TempContractPriceUpdateLine."Discount Amount");
            PlannedSubscriptionLine.TestField("Type Of Update", Enum::"Type Of Price Update"::"Price Update");
            PlannedSubscriptionLine.TestField("Perform Update On", TempContractPriceUpdateLine."Perform Update On");
        until TempContractPriceUpdateLine.Next() = 0;
    end;

    [Test]
    procedure Perform_LineBilledUpToTheUpdate_UpdatesSubscriptionLineAndArchives()
    var
        CustomerContract: Record "Customer Subscription Contract";
        ContractPriceUpdateLine: Record "Sub. Contr. Price Update Line";
        TempContractPriceUpdateLine: Record "Sub. Contr. Price Update Line" temporary;
        PriceUpdateTemplate: Record "Price Update Template";
        SubscriptionLine: Record "Subscription Line";
        TempSubscriptionLine: Record "Subscription Line" temporary;
        ResponseJson: JsonObject;
    begin
        // Port of TestServiceCommitmentAfterPerformPriceUpdate | #45 AC02 | Time: WorkDate-relative | Risk: None
        // Microsoft bills the lines up to the update first; here their Next Billing Date is set beyond the update
        // date, the state that billing leaves, so no posting is needed.
        // [GIVEN] A Calculation Base by % proposal that takes effect on or before the lines' Next Billing Date.
        SeedAndPropose(CustomerContract, PriceUpdateTemplate, Enum::"Price Update Method"::"Calculation Base by %", LibraryRandom.RandDec(100, 2), WorkDate(), CalcDate('<1M>', WorkDate()));
        ContractPriceUpdateLine.SetRange("Price Update Template Code", PriceUpdateTemplate.Code);
        ContractPriceUpdateLine.FindSet();
        repeat
            TempContractPriceUpdateLine := ContractPriceUpdateLine;
            TempContractPriceUpdateLine.Insert(false);
            SubscriptionLine.Get(ContractPriceUpdateLine."Subscription Line Entry No.");
            TempSubscriptionLine := SubscriptionLine;
            TempSubscriptionLine.Insert(false);
        until ContractPriceUpdateLine.Next() = 0;
        // [WHEN] It is performed.
        ResponseJson := TestLib.InvokePerform(PriceUpdateTemplate.Code, true);
        // [THEN] The Subscription Lines carry the new prices and one archive entry each with the old ones.
        Assert.AreEqual(TempContractPriceUpdateLine.Count(), TestLib.ReadInteger(ResponseJson, 'subscriptionLinesUpdated'), 'Every line must update now.');
        TempContractPriceUpdateLine.FindSet();
        repeat
            SubscriptionLine.Get(TempContractPriceUpdateLine."Subscription Line Entry No.");
            SubscriptionLine.TestField(Price, TempContractPriceUpdateLine."New Price");
            SubscriptionLine.TestField("Calculation Base %", TempContractPriceUpdateLine."New Calculation Base %");
            SubscriptionLine.TestField("Calculation Base Amount", TempContractPriceUpdateLine."New Calculation Base");
            SubscriptionLine.TestField(Amount, TempContractPriceUpdateLine."New Amount");
            SubscriptionLine.TestField("Next Price Update", TempContractPriceUpdateLine."Next Price Update");
            SubscriptionLine.TestField("Discount %", TempContractPriceUpdateLine."Discount %");
            SubscriptionLine.TestField("Discount Amount", TempContractPriceUpdateLine."Discount Amount");
            TempSubscriptionLine.Get(SubscriptionLine."Entry No.");
            AssertArchivedOnce(TempSubscriptionLine, CalcDate('<-1D>', TempContractPriceUpdateLine."Perform Update On"));
        until TempContractPriceUpdateLine.Next() = 0;
    end;

    [Test]
    procedure Perform_LineWithPlannedLine_IsSkippedAndDeleted()
    var
        CustomerContract: Record "Customer Subscription Contract";
        ContractPriceUpdateLine: Record "Sub. Contr. Price Update Line";
        PlannedSubscriptionLine: Record "Planned Subscription Line";
        PriceUpdateTemplate: Record "Price Update Template";
        SubscriptionLine: Record "Subscription Line";
        OldPrice: Decimal;
        ResponseJson: JsonObject;
    begin
        // #45 AC02 edge case (codeunit 8013 exits when a Planned Subscription Line exists) | Time: WorkDate-relative | Risk: None
        // [GIVEN] A proposal, after which one of its Subscription Lines got a Planned Subscription Line.
        SeedAndPropose(CustomerContract, PriceUpdateTemplate, Enum::"Price Update Method"::"Price by %", 10, WorkDate(), CalcDate('<1M>', WorkDate()));
        ContractPriceUpdateLine.SetRange("Price Update Template Code", PriceUpdateTemplate.Code);
        ContractPriceUpdateLine.FindFirst();
        SubscriptionLine.Get(ContractPriceUpdateLine."Subscription Line Entry No.");
        OldPrice := SubscriptionLine.Price;
        PlannedSubscriptionLine.TransferFields(SubscriptionLine);
        PlannedSubscriptionLine.Insert(false);
        // [WHEN] The proposal is performed.
        ResponseJson := TestLib.InvokePerform(PriceUpdateTemplate.Code, true);
        // [THEN] That line is unchanged, its price update line is gone, and the answer counts it as skipped.
        Assert.AreEqual(1, TestLib.ReadInteger(ResponseJson, 'linesSkipped'), 'The line with a Planned Subscription Line must be skipped.');
        SubscriptionLine.Get(SubscriptionLine."Entry No.");
        Assert.AreEqual(OldPrice, SubscriptionLine.Price, 'A skipped line must keep its price.');
        ContractPriceUpdateLine.Reset();
        ContractPriceUpdateLine.SetRange("Subscription Line Entry No.", SubscriptionLine."Entry No.");
        Assert.RecordIsEmpty(ContractPriceUpdateLine);
    end;

    [Test]
    procedure Perform_WithTemplate_LeavesOtherTemplatesLines()
    var
        FirstContract: Record "Customer Subscription Contract";
        SecondContract: Record "Customer Subscription Contract";
        ContractPriceUpdateLine: Record "Sub. Contr. Price Update Line";
        FirstTemplate: Record "Price Update Template";
        SecondTemplate: Record "Price Update Template";
        ResponseJson: JsonObject;
    begin
        // #45 AC02, Origo addition: the optional template filter | Time: WorkDate-relative | Risk: None
        // [GIVEN] Proposals under two templates.
        SeedAndPropose(FirstContract, FirstTemplate, Enum::"Price Update Method"::"Price by %", 10, WorkDate(), CalcDate('<1M>', WorkDate()));
        SeedContractAndProposeAgain(SecondContract, SecondTemplate);
        // [WHEN] Only the first template is performed.
        ResponseJson := TestLib.InvokePerform(FirstTemplate.Code, true);
        // [THEN] Only its lines are gone.
        Assert.AreEqual(FirstTemplate.Code, TestLib.ReadText(ResponseJson, 'priceUpdateTemplateCode'), 'The answer must name the template.');
        ContractPriceUpdateLine.SetRange("Price Update Template Code", FirstTemplate.Code);
        Assert.RecordIsEmpty(ContractPriceUpdateLine);
        ContractPriceUpdateLine.SetRange("Price Update Template Code", SecondTemplate.Code);
        Assert.RecordIsNotEmpty(ContractPriceUpdateLine);
    end;

    [Test]
    procedure Perform_CommittingRun_KeepsAFailedLineAndAnswersError()
    var
        CustomerContract: Record "Customer Subscription Contract";
        ContractPriceUpdateLine: Record "Sub. Contr. Price Update Line";
        BrokenLine: Record "Sub. Contr. Price Update Line";
        PriceUpdateTemplate: Record "Price Update Template";
        ResponseJson: JsonObject;
        ResultsToken: JsonToken;
        ResultToken: JsonToken;
        OutcomeToken: JsonToken;
        ResultsFailed: Integer;
    begin
        // #45 AC02 (PerformPriceUpdate keeps a line whose Codeunit.Run fails) | Time: WorkDate-relative | Risk: commits inside the test
        // [GIVEN] A proposal plus one line whose Subscription Line does not exist.
        SeedAndPropose(CustomerContract, PriceUpdateTemplate, Enum::"Price Update Method"::"Price by %", 10, WorkDate(), CalcDate('<1M>', WorkDate()));
        ContractPriceUpdateLine.SetRange("Price Update Template Code", PriceUpdateTemplate.Code);
        ContractPriceUpdateLine.FindFirst();
        BrokenLine := ContractPriceUpdateLine;
        BrokenLine."Entry No." := 0;
        BrokenLine."Subscription Line Entry No." := 2147483647;
        BrokenLine.Insert(false);
        Commit(); // Microsoft's tests commit before PerformPriceUpdate too.
        // [WHEN] The committing path performs the proposal.
        ResponseJson := TestLib.InvokePerform(PriceUpdateTemplate.Code, false);
        // [THEN] The good lines are performed, the broken one stays, and the answer is a structured Error.
        Assert.AreEqual('Error', TestLib.ReadText(ResponseJson, 'status'), 'A failed line must make the answer an Error.');
        Assert.AreEqual('BusinessCentralError', TestLib.ReadText(ResponseJson, 'code'), '#216 partial failures carry a code.');
        Assert.AreEqual(1, TestLib.ReadInteger(ResponseJson, 'linesFailed'), 'One line failed.');
        Assert.IsTrue(ResponseJson.Get('results', ResultsToken), 'Per-line results are preserved.');
        Assert.AreEqual(TestLib.ReadInteger(ResponseJson, 'linesProcessed'), ResultsToken.AsArray().Count(), 'Every processed line has a result.');
        Assert.AreEqual(TestLib.ReadInteger(ResponseJson, 'linesProcessed'),
            TestLib.ReadInteger(ResponseJson, 'subscriptionLinesUpdated') + TestLib.ReadInteger(ResponseJson, 'plannedSubscriptionLinesCreated') +
            TestLib.ReadInteger(ResponseJson, 'linesSkipped') + TestLib.ReadInteger(ResponseJson, 'linesFailed'), 'Preserve all outcome counts.');
        foreach ResultToken in ResultsToken.AsArray() do begin
            ResultToken.AsObject().Get('outcome', OutcomeToken);
            if OutcomeToken.AsValue().AsText() = 'Failed' then begin
                ResultsFailed += 1;
                Assert.IsTrue(ResultToken.AsObject().Contains('error'), 'Failed results retain their error.');
            end;
        end;
        Assert.AreEqual(1, ResultsFailed, 'Keep the failed result.');
        Assert.AreEqual('false', TestLib.ReadText(ResponseJson, 'rolledBack'), 'Committed lines are not rolled back.');
        Assert.AreEqual(1, ContractPriceUpdateLine.Count(), 'Only the failed line may be left.');
        ContractPriceUpdateLine.FindFirst();
        Assert.AreEqual(2147483647, ContractPriceUpdateLine."Subscription Line Entry No.", 'The failed line must be the one left.');
    end;

    [Test]
    procedure Perform_EmptyProposal_IsRefused()
    var
        ResponseJson: JsonObject;
    begin
        // #45 AC02 refusal | Time: none | Risk: None
        // [GIVEN] No proposal lines at all.
        TestLib.Initialize();
        // [WHEN] Perform is called on the committing path, where the dispatcher answers an error.
        Commit();
        ResponseJson := TestLib.InvokePerform('', false);
        // [THEN] It is refused and says what to do.
        Assert.AreEqual('Error', TestLib.ReadText(ResponseJson, 'status'), 'An empty proposal must be refused.');
        Assert.IsTrue(TestLib.ReadText(ResponseJson, 'error').Contains('Subscription.PriceUpdate.CreateProposal'), 'The error must point to CreateProposal.');
    end;

    [Test]
    procedure Perform_TemplateWithoutLines_IsRefused()
    var
        CustomerContract: Record "Customer Subscription Contract";
        PriceUpdateTemplate: Record "Price Update Template";
        EmptyTemplate: Record "Price Update Template";
        ContractPriceUpdateLine: Record "Sub. Contr. Price Update Line";
        ResponseJson: JsonObject;
    begin
        // #45 AC02 refusal | Time: WorkDate-relative | Risk: None
        // [GIVEN] Lines under one template and none under another.
        SeedAndPropose(CustomerContract, PriceUpdateTemplate, Enum::"Price Update Method"::"Price by %", 10, WorkDate(), CalcDate('<1M>', WorkDate()));
        TestLib.CreatePriceUpdateTemplate(EmptyTemplate, Enum::"Service Partner"::Customer, Enum::"Price Update Method"::"Price by %", 1, '<0D>', '<1Y>', '<12M>');
        // [WHEN] The empty template is performed.
        Commit();
        ResponseJson := TestLib.InvokePerform(EmptyTemplate.Code, false);
        // [THEN] It is refused and the other template's lines are untouched.
        Assert.AreEqual('Error', TestLib.ReadText(ResponseJson, 'status'), 'A template without lines must be refused.');
        Assert.IsTrue(TestLib.ReadText(ResponseJson, 'error').Contains(EmptyTemplate.Code), 'The error must name the template.');
        ContractPriceUpdateLine.SetRange("Price Update Template Code", PriceUpdateTemplate.Code);
        Assert.RecordIsNotEmpty(ContractPriceUpdateLine);
    end;

    [Test]
    procedure Perform_UnknownTemplate_IsRefused()
    var
        ResponseJson: JsonObject;
    begin
        // #45 AC06 refusal | Time: none | Risk: None
        TestLib.Initialize();
        Commit();
        ResponseJson := TestLib.InvokePerform('XPUNOSUCHTEMPLATE', false);
        Assert.AreEqual('Error', TestLib.ReadText(ResponseJson, 'status'), 'An unknown template must be refused.');
        Assert.IsTrue(TestLib.ReadText(ResponseJson, 'error').Contains('XPUNOSUCHTEMPLATE'), 'The error must name the template.');
    end;

    [Test]
    procedure Perform_ExpectedCount_IsIgnoredForTemplate()
    var
        CustomerContract: Record "Customer Subscription Contract";
        ContractPriceUpdateLine: Record "Sub. Contr. Price Update Line";
        PriceUpdateTemplate: Record "Price Update Template";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        // #91 AC1 | Time: WorkDate-relative | Risk: None
        // [GIVEN] A proposal of two lines under one template.
        SeedAndPropose(CustomerContract, PriceUpdateTemplate, Enum::"Price Update Method"::"Price by %", 10, WorkDate(), CalcDate('<1M>', WorkDate()));
        // [WHEN] The call is confirmed with the number of contracts (1) instead of the number of lines (2).
        RequestJson.Add('priceUpdateTemplateCode', PriceUpdateTemplate.Code);
        RequestJson.Add('expectedCount', 1);
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.PriceUpdate.Perform", '', RequestJson, true);
        // [THEN] Both proposal lines are performed despite the stale compatibility value.
        ContractPriceUpdateLine.SetRange("Price Update Template Code", PriceUpdateTemplate.Code);
        TestLib.AssertSuccess(ResponseJson, 'A non-posting price update ignores the stale expectedCount.');
        Assert.RecordIsEmpty(ContractPriceUpdateLine);
    end;

    [Test]
    procedure Perform_ExpectedCount_IsIgnoredAcrossTemplates()
    var
        FirstContract: Record "Customer Subscription Contract";
        SecondContract: Record "Customer Subscription Contract";
        ContractPriceUpdateLine: Record "Sub. Contr. Price Update Line";
        FirstTemplate: Record "Price Update Template";
        SecondTemplate: Record "Price Update Template";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        AllLines: Integer;
    begin
        // #91 AC1 edge case: no template named | Time: WorkDate-relative | Risk: None
        // [GIVEN] Proposals under two templates.
        SeedAndPropose(FirstContract, FirstTemplate, Enum::"Price Update Method"::"Price by %", 10, WorkDate(), CalcDate('<1M>', WorkDate()));
        SeedContractAndProposeAgain(SecondContract, SecondTemplate);
        AllLines := ContractPriceUpdateLine.Count();
        Assert.IsTrue(AllLines >= 4, 'The fixture must hold at least four proposal lines.');
        // [WHEN] The call names no template and is confirmed with the lines of one template.
        RequestJson.Add('expectedCount', 2);
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.PriceUpdate.Perform", '', RequestJson, true);
        // [THEN] Every line is performed.
        TestLib.AssertSuccess(ResponseJson, 'The write ignores a legacy count across templates.');
        Assert.RecordIsEmpty(ContractPriceUpdateLine);
    end;

    [Test]
    procedure Perform_ExpectedCount_UnknownTemplateIsStillRefusedByName()
    var
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        // #91 AC1 invalid input | Time: none | Risk: None
        TestLib.Initialize();
        Commit();
        // [WHEN] A confirmed call names a template that does not exist.
        RequestJson.Add('priceUpdateTemplateCode', 'XPUNOSUCHTEMPLATE');
        RequestJson.Add('expectedCount', 5);
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.PriceUpdate.Perform", '', RequestJson, false);
        // [THEN] The type's own refusal names the template; the count is not what refuses it.
        Assert.AreEqual('Error', TestLib.ReadText(ResponseJson, 'status'), 'An unknown template must be refused.');
        Assert.IsTrue(TestLib.ReadText(ResponseJson, 'error').Contains('XPUNOSUCHTEMPLATE'), 'The error must name the template.');
    end;

    [Test]
    procedure Perform_Help_DefinesWhatExpectedCountCounts()
    var
        SavedLanguage: Integer;
    begin
        // #91 AC1 and AC3 | Time: none | Risk: None
        // [THEN] The write type explains its ignored compatibility parameter in both session languages (chapters stay English).
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        AssertCountDefined();
        GlobalLanguage(1039);
        AssertCountDefined();
        GlobalLanguage(SavedLanguage);
    end;

    local procedure AssertCountDefined()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        Token: JsonToken;
        Entry: JsonToken;
        EffectObject: JsonObject;
        ChangesText: Text;
        ParameterText: Text;
    begin
        MessageType := Enum::"Message Type ori"::"Subscription.PriceUpdate.Perform";
        Assert.IsTrue(ContractMgt.GetContract(MessageType, Contract), 'The type must declare a contract.');
        Contract.Get('effect', Token);
        EffectObject := Token.AsObject();
        EffectObject.Get('effect', Token);
        Assert.AreEqual('write', Token.AsValue().AsText(), 'Price changes never post and remain editable.');
        EffectObject.Get('changes', Token);
        ChangesText := Token.AsValue().AsText();
        Assert.IsFalse(ChangesText.Contains('expectedCount counts'), 'Writes do not advertise irreversible count previews.');
        Assert.IsTrue(ChangesText.Contains('Nothing is posted'), 'Keep the factual posting note.');
        Contract.Get('parameters', Token);
        foreach Entry in Token.AsArray() do begin
            Entry.AsObject().Get('name', Token);
            if Token.AsValue().AsText() = 'expectedCount' then begin
                Entry.AsObject().Get('description', Token);
                ParameterText := Token.AsValue().AsText();
            end;
        end;
        Assert.IsTrue(ParameterText.Contains('Accepted and ignored'), 'Keep the optional compatibility parameter.');
        Assert.IsFalse(ParameterText.Contains('ConfirmationRequired'), 'No irreversible confirmation is required.');
    end;

    [Test]
    procedure Perform_UnlicensedDirectCall_IsRefused_EN()
    begin
        // #156 AC2 | Time: WorkDate-relative | Risk: None
        AssertUnlicensedDirectCallRefused(1033, LicenceRequiredEnLbl);
    end;

    [Test]
    procedure Perform_UnlicensedDirectCall_IsRefused_IS()
    begin
        // #156 AC2 | Time: WorkDate-relative | Risk: None
        AssertUnlicensedDirectCallRefused(1039, LicenceRequiredIsLbl);
    end;

    local procedure AssertUnlicensedDirectCallRefused(LanguageId: Integer; ExpectedLicenceError: Text)
    var
        CustomerContract: Record "Customer Subscription Contract";
        PriceUpdateTemplate: Record "Price Update Template";
        TempArgument: Record "Message Argument ori" temporary;
        PerformImpl: Codeunit "Sub PU Perform Impl ori";
        RequestJson: JsonObject;
        PreviousLanguage: Integer;
        LineCount: Integer;
        PriceTotal: Decimal;
    begin
        // [GIVEN] A proposal for one template and an unlicensed temporary argument that names it
        PreviousLanguage := GlobalLanguage();
        SeedAndPropose(CustomerContract, PriceUpdateTemplate, Enum::"Price Update Method"::"Calculation Base by %", 10, WorkDate(), CalcDate('<1M>', WorkDate()));
        Commit();
        LineCount := CountProposalLines(PriceUpdateTemplate.Code);
        PriceTotal := SumSubscriptionLinePrices(CustomerContract."No.");
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.PriceUpdate.Perform";
        TempArgument.Insert(true);
        RequestJson.Add('priceUpdateTemplateCode', PriceUpdateTemplate.Code);
        TempArgument.SetRequestJson(RequestJson);
        GlobalLanguage(LanguageId);

        // [WHEN] OnRun, ExecuteBifrostTask and the public PerformWrite are called directly
        // [THEN] Each raises the licence error and nothing is written
        asserterror Codeunit.Run(Codeunit::"Sub PU Perform Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingWritten(PriceUpdateTemplate.Code, CustomerContract."No.", LineCount, PriceTotal);

        asserterror PerformImpl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingWritten(PriceUpdateTemplate.Code, CustomerContract."No.", LineCount, PriceTotal);

        asserterror PerformImpl.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingWritten(PriceUpdateTemplate.Code, CustomerContract."No.", LineCount, PriceTotal);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure CountProposalLines(PriceUpdateTemplateCode: Code[20]): Integer
    var
        ContractPriceUpdateLine: Record "Sub. Contr. Price Update Line";
    begin
        ContractPriceUpdateLine.SetRange("Price Update Template Code", PriceUpdateTemplateCode);
        exit(ContractPriceUpdateLine.Count());
    end;

    local procedure SumSubscriptionLinePrices(ContractNo: Code[20]) PriceTotal: Decimal
    var
        SubscriptionLine: Record "Subscription Line";
    begin
        SubscriptionLine.SetRange("Subscription Contract No.", ContractNo);
        if SubscriptionLine.FindSet() then
            repeat
                PriceTotal += SubscriptionLine.Price;
            until SubscriptionLine.Next() = 0;
    end;

    local procedure AssertNothingWritten(PriceUpdateTemplateCode: Code[20]; ContractNo: Code[20]; ExpectedLineCount: Integer; ExpectedPriceTotal: Decimal)
    var
        PlannedSubscriptionLine: Record "Planned Subscription Line";
        SubscriptionLineArchive: Record "Subscription Line Archive";
    begin
        Assert.AreEqual(ExpectedLineCount, CountProposalLines(PriceUpdateTemplateCode), 'An unlicensed call must leave every proposal line.');
        Assert.AreEqual(ExpectedPriceTotal, SumSubscriptionLinePrices(ContractNo), 'An unlicensed call must not change a Subscription Line price.');
        PlannedSubscriptionLine.SetRange("Subscription Contract No.", ContractNo);
        Assert.RecordIsEmpty(PlannedSubscriptionLine);
        SubscriptionLineArchive.SetRange("Subscription Contract No.", ContractNo);
        Assert.RecordIsEmpty(SubscriptionLineArchive);
    end;

    local procedure SeedAndPropose(var CustomerContract: Record "Customer Subscription Contract"; var PriceUpdateTemplate: Record "Price Update Template"; PriceUpdateMethod: Enum "Price Update Method"; UpdateValuePct: Decimal; PerformUpdateOnDate: Date; NextBillingDate: Date)
    var
        ResponseJson: JsonObject;
    begin
        TestLib.Initialize();
        SeedContract(CustomerContract, NextBillingDate);
        TestLib.CreatePriceUpdateTemplate(PriceUpdateTemplate, Enum::"Service Partner"::Customer, PriceUpdateMethod, UpdateValuePct, '<12M>', '<24M>', '<12M>');
        CustomerContract.SetRange("No.", CustomerContract."No.");
        TestLib.WriteTemplateFilter(PriceUpdateTemplate, PriceUpdateTemplate.FieldNo("Subscription Contract Filter"), CustomerContract.GetView(false));
        ResponseJson := TestLib.InvokeCreateProposal(PriceUpdateTemplate.Code, CalcDate(PriceUpdateTemplate.InclContrLinesUpToDateFormula, WorkDate()), PerformUpdateOnDate);
        Assert.AreEqual(2, TestLib.ReadInteger(ResponseJson, 'linesCreated'), 'The fixture must propose both lines.');
    end;

    local procedure SeedContractAndProposeAgain(var CustomerContract: Record "Customer Subscription Contract"; var PriceUpdateTemplate: Record "Price Update Template")
    var
        ResponseJson: JsonObject;
    begin
        SeedContract(CustomerContract, CalcDate('<1M>', WorkDate()));
        TestLib.CreatePriceUpdateTemplate(PriceUpdateTemplate, Enum::"Service Partner"::Customer, Enum::"Price Update Method"::"Price by %", 3, '<0D>', '<24M>', '<12M>');
        CustomerContract.SetRange("No.", CustomerContract."No.");
        TestLib.WriteTemplateFilter(PriceUpdateTemplate, PriceUpdateTemplate.FieldNo("Subscription Contract Filter"), CustomerContract.GetView(false));
        ResponseJson := TestLib.InvokeCreateProposal(PriceUpdateTemplate.Code, 0D, WorkDate());
        Assert.AreEqual(2, TestLib.ReadInteger(ResponseJson, 'linesCreated'), 'The second fixture must propose both lines.');
    end;

    local procedure SeedContract(var CustomerContract: Record "Customer Subscription Contract"; NextBillingDate: Date)
    var
        Customer: Record Customer;
        Item: Record Item;
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
    begin
        TestLib.CreateCustomer(Customer);
        TestLib.CreateItem(Item, LibraryRandom.RandDecInRange(100, 1000, 2), LibraryRandom.RandDecInRange(10, 100, 2));
        TestLib.CreateCustomerContract(CustomerContract, Customer);
        TestLib.CreateSubscriptionHeader(SubscriptionHeader, Item, Customer."No.", LibraryRandom.RandDecInRange(1, 10, 2));
        TestLib.CreateSubscriptionLine(SubscriptionLine, SubscriptionHeader, Enum::"Service Partner"::Customer, CustomerContract."No.", LibraryRandom.RandDecInRange(100, 1000, 1), 100, LibraryRandom.RandDec(50, 1), NextBillingDate, 0D);
        TestLib.CreateSubscriptionLine(SubscriptionLine, SubscriptionHeader, Enum::"Service Partner"::Customer, CustomerContract."No.", LibraryRandom.RandDecInRange(100, 1000, 1), 100, LibraryRandom.RandDec(50, 1), NextBillingDate, 0D);
    end;

    local procedure AssertArchivedOnce(OldSubscriptionLine: Record "Subscription Line"; ExpectedPerformUpdateOn: Date)
    var
        SubscriptionLineArchive: Record "Subscription Line Archive";
    begin
        // Port of TestIfArchivedServiceCommitmentIsCreated, plus Perform Update On.
        SubscriptionLineArchive.SetRange("Original Entry No.", OldSubscriptionLine."Entry No.");
        Assert.AreEqual(1, SubscriptionLineArchive.Count(), 'Service commitment was not archived properly on after perform price update');
        SubscriptionLineArchive.FindLast();
        SubscriptionLineArchive.TestField(Price, OldSubscriptionLine.Price);
        SubscriptionLineArchive.TestField(Amount, OldSubscriptionLine.Amount);
        SubscriptionLineArchive.TestField("Calculation Base %", OldSubscriptionLine."Calculation Base %");
        SubscriptionLineArchive.TestField("Calculation Base Amount", OldSubscriptionLine."Calculation Base Amount");
        SubscriptionLineArchive.TestField("Type Of Update", Enum::"Type Of Price Update"::"Price Update");
        SubscriptionLineArchive.TestField("Perform Update On", ExpectedPerformUpdateOn);
    end;
}
