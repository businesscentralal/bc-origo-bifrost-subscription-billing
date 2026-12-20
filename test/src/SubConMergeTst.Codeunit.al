namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Finance.Dimension;
using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;

/// <summary>
/// Merges customer contract lines with Microsoft's eligibility rules and refuses a single line,
/// a comment line, lines from two contracts, and the cases Microsoft's merge refuses: a different
/// Next Billing Date, different dimensions, existing billing lines, a serial number and a different
/// Customer Reference (#50). The oracle is table 8062 MergeContractLines and codeunit 8059 on
/// microsoft/BCApps releases/28.x commit a674a13, without its selection page.
/// </summary>
codeunit 95720 "Sub Con Merge Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TestLibrary: Codeunit "Sub Test Library ori";
        LibraryDimension: Codeunit "Library - Dimension";
        DateMismatchEnLbl: Label 'There is a different Next Billing Date for the Contract Lines. The Contract Lines must be billed so that the Next Billing Date is the same before they can be combined.', Locked = true;
        DateMismatchIsLbl: Label 'Samningslínurnar hafa ólíkan næsta reikningsdag. Reikningsfæra þarf línurnar þannig að næsti reikningsdagur sé sá sami áður en hægt er að sameina þær.', Locked = true;
        DimensionMismatchEnLbl: Label 'There are different dimension values for the Contract Lines. Complete the dimensions before merging the Contract Lines.', Locked = true;
        DimensionMismatchIsLbl: Label 'Samningslínurnar hafa ólík víddargildi. Ljúktu við víddirnar áður en samningslínurnar eru sameinaðar.', Locked = true;
        ExistingBillingLineEnLbl: Label 'Billing Lines for exists for at least one of the selected contract lines. Delete the Billing Lines before merging the Contract Lines.', Locked = true;
        ExistingBillingLineIsLbl: Label 'Reikningslínur eru til fyrir a.m.k. eina af völdu samningslínunum. Eyddu reikningslínunum áður en samningslínurnar eru sameinaðar.', Locked = true;
        SerialNumberEnLbl: Label 'Contract lines cannot be merged if Serial No. is entered into Subscription.', Locked = true;
        SerialNumberIsLbl: Label 'Ekki er hægt að sameina samningslínur ef raðnúmer er skráð á áskriftina.', Locked = true;
        CustomerReferenceEnLbl: Label 'Subscription Lines from Subscriptions with different Customer References cannot be merged.', Locked = true;
        CustomerReferenceIsLbl: Label 'Ekki er hægt að sameina áskriftarlínur af áskriftum með ólíkar tilvísanir viðskiptamanns.', Locked = true;
        SingleLineEnLbl: Label 'Please select the lines you want to combine.', Locked = true;
        SingleLineIsLbl: Label 'Veldu línurnar sem á að sameina.', Locked = true;
        CommentLineEnLbl: Label 'Merging with text lines is not allowed.', Locked = true;
        CommentLineIsLbl: Label 'Ekki er leyfilegt að sameina við textalínur.', Locked = true;
        LicenceRequiredEnLbl: Label 'This operation requires a valid license.', Locked = true;
        LicenceRequiredIsLbl: Label 'Þessi aðgerð krefst gilds leyfis.', Locked = true;
        DifferentContractsEnLbl: Label 'The lines belong to more than one Customer Subscription Contract. Merge lines of one contract at a time.', Locked = true;
        DifferentContractsIsLbl: Label 'Línurnar tilheyra fleiri en einum áskriftarsamningi viðskiptamanns. Sameinaðu línur eins samnings í einu.', Locked = true;

    [Test]
    procedure Scenario_AC01_MergeLines_ClosesTheSelectedLines_AndOpensOneMergedLine()
    var
        CustomerContract: Record "Customer Subscription Contract";
        FirstLine: Record "Cust. Sub. Contract Line";
        SecondLine: Record "Cust. Sub. Contract Line";
        NewHeader: Record "Subscription Header";
        ResponseJson: JsonObject;
        NewHeaderNo: Code[20];
    begin
        // Issue #50, AC01 | Time: lines start on WorkDate() | Risk: None
        // [GIVEN] Two equal customer contract lines on one contract
        CreateTwoLineContract(CustomerContract, FirstLine, SecondLine);

        // [WHEN] Subscription.Contract.MergeLines merges them, copying the first line
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.MergeLines", MergeRequest(CustomerContract."No.", FirstLine."Line No.", SecondLine."Line No.", FirstLine."Line No."));

        // [THEN] Both selected lines are closed and one open line points at a Subscription whose quantity is the sum
        Assert.AreEqual('Success', TestLibrary.ReadText(ResponseJson, 'status'), TestLibrary.AsText(ResponseJson));
        Assert.AreEqual(2, TestLibrary.ReadInteger(ResponseJson, 'closedLineCount'), TestLibrary.AsText(ResponseJson));
        NewHeaderNo := CopyStr(TestLibrary.ReadText(ResponseJson, 'newSubscriptionHeaderNo'), 1, MaxStrLen(NewHeaderNo));
        NewHeader.Get(NewHeaderNo);
        NewHeader.TestField(Quantity, 2);
        AssertClosedCount(CustomerContract."No.", 2);
        AssertOpenCount(CustomerContract."No.", 1);
    end;

    [Test]
    procedure Scenario_AC01_MergeLines_ResultMatchesMicrosoftMerge()
    var
        CustomerContract: Record "Customer Subscription Contract";
        FirstLine: Record "Cust. Sub. Contract Line";
        SecondLine: Record "Cust. Sub. Contract Line";
        NewContractLine: Record "Cust. Sub. Contract Line";
        ReferenceSubscriptionLine: Record "Subscription Line";
        OldSubscriptionLine: Record "Subscription Line";
        NewSubscriptionLine: Record "Subscription Line";
        ResponseJson: JsonObject;
        ReferenceNextBillingDate: Date;
    begin
        // Issue #50, AC01/AC03 oracle: Microsoft's merge copies the reference Subscription Line onto a new
        // Subscription with the summed quantity, starting on the reference Next Billing Date, and closes the
        // old Subscription Lines at their Next Billing Date | Time: lines start on WorkDate() | Risk: None
        // [GIVEN] Two equal customer contract lines on one contract
        CreateTwoLineContract(CustomerContract, FirstLine, SecondLine);
        SecondLine.GetServiceCommitment(ReferenceSubscriptionLine);
        ReferenceNextBillingDate := ReferenceSubscriptionLine."Next Billing Date";

        // [WHEN] Subscription.Contract.MergeLines merges them, copying the second line
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.MergeLines", MergeRequest(CustomerContract."No.", FirstLine."Line No.", SecondLine."Line No.", SecondLine."Line No."));
        Assert.AreEqual('Success', TestLibrary.ReadText(ResponseJson, 'status'), TestLibrary.AsText(ResponseJson));
        Assert.AreEqual(SecondLine."Line No.", TestLibrary.ReadInteger(ResponseJson, 'referenceLineNo'), 'The answer must name the reference line.');

        // [THEN] The new open contract line points at the new Subscription and Subscription Line
        NewContractLine.Get(CustomerContract."No.", TestLibrary.ReadInteger(ResponseJson, 'newLineNo'));
        NewContractLine.TestField(Closed, false);
        NewContractLine.TestField("Subscription Header No.", CopyStr(TestLibrary.ReadText(ResponseJson, 'newSubscriptionHeaderNo'), 1, 20));
        NewSubscriptionLine.Get(TestLibrary.ReadInteger(ResponseJson, 'newSubscriptionLineEntryNo'));
        NewContractLine.TestField("Subscription Line Entry No.", NewSubscriptionLine."Entry No.");
        // [THEN] The new Subscription Line copies the reference price and starts on its Next Billing Date
        NewSubscriptionLine.TestField(Price, ReferenceSubscriptionLine.Price);
        NewSubscriptionLine.TestField("Calculation Base Amount", ReferenceSubscriptionLine."Calculation Base Amount");
        NewSubscriptionLine.TestField("Subscription Line Start Date", ReferenceNextBillingDate);
        NewSubscriptionLine.TestField("Subscription Contract No.", CustomerContract."No.");
        Assert.AreEqual(ReferenceSubscriptionLine.Price * 2, NewSubscriptionLine.Amount, 'Amount must be the price times the summed quantity.');
        // [THEN] The old Subscription Lines end on their former Next Billing Date and are closed
        FirstLine.Find();
        FirstLine.TestField(Closed, true);
        FirstLine.GetServiceCommitment(OldSubscriptionLine);
        OldSubscriptionLine.TestField(Closed, true);
        OldSubscriptionLine.TestField("Next Billing Date", 0D);
        OldSubscriptionLine.TestField("Subscription Line End Date", ReferenceNextBillingDate);
    end;

    [Test]
    procedure Scenario_171AC02_UnlicensedDirectCall_IsRefused_EN()
    begin
        AssertUnlicensedDirectCallRefused(1033, LicenceRequiredEnLbl);
    end;

    [Test]
    procedure Scenario_171AC02_UnlicensedDirectCall_IsRefused_IS()
    begin
        AssertUnlicensedDirectCallRefused(1039, LicenceRequiredIsLbl);
    end;

    [Test]
    procedure Scenario_AC01_DateMismatch()
    var
        CustomerContract: Record "Customer Subscription Contract";
        FirstLine: Record "Cust. Sub. Contract Line";
        SecondLine: Record "Cust. Sub. Contract Line";
        SubscriptionLine: Record "Subscription Line";
        Response: JsonObject;
    begin
        // Issue #50, AC02 oracle: Microsoft's ContractLinesWithDifferentNextBillingDateSelectedErr | Time: WorkDate() | Risk: None
        // [GIVEN] Two contract lines whose Subscription Lines bill on different dates
        CreateTwoLineContract(CustomerContract, FirstLine, SecondLine);
        SecondLine.GetServiceCommitment(SubscriptionLine);
        SubscriptionLine."Next Billing Date" := CalcDate('<+1D>', SubscriptionLine."Next Billing Date");
        SubscriptionLine.Modify(false);

        // [WHEN] The lines are merged
        // [THEN] Microsoft's refusal is raised and nothing is closed
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.MergeLines", MergeRequest(CustomerContract."No.", FirstLine."Line No.", SecondLine."Line No.", FirstLine."Line No."));
        TestLibrary.AssertRefusal(Response, 'BusinessCentralError', ExpectedText(DateMismatchEnLbl, DateMismatchIsLbl));
        AssertClosedCount(CustomerContract."No.", 0);
    end;

    [Test]
    procedure Scenario_AC02_DimensionMismatch()
    var
        CustomerContract: Record "Customer Subscription Contract";
        FirstLine: Record "Cust. Sub. Contract Line";
        SecondLine: Record "Cust. Sub. Contract Line";
        SubscriptionLine: Record "Subscription Line";
        DimensionValue: Record "Dimension Value";
        Response: JsonObject;
    begin
        // Issue #50, AC02 oracle: Microsoft's ContractLinesWithDifferentDimensionSelectedErr | Time: WorkDate() | Risk: None
        // [GIVEN] Two contract lines whose Subscription Lines carry different dimension sets
        CreateTwoLineContract(CustomerContract, FirstLine, SecondLine);
        LibraryDimension.CreateDimWithDimValue(DimensionValue);
        SecondLine.GetServiceCommitment(SubscriptionLine);
        SubscriptionLine."Dimension Set ID" := LibraryDimension.CreateDimSet(SubscriptionLine."Dimension Set ID", DimensionValue."Dimension Code", DimensionValue.Code);
        SubscriptionLine.Modify(false);

        // [WHEN] The lines are merged
        // [THEN] Microsoft's refusal is raised and nothing is closed
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.MergeLines", MergeRequest(CustomerContract."No.", FirstLine."Line No.", SecondLine."Line No.", FirstLine."Line No."));
        TestLibrary.AssertRefusal(Response, 'BusinessCentralError', ExpectedText(DimensionMismatchEnLbl, DimensionMismatchIsLbl));
        AssertClosedCount(CustomerContract."No.", 0);
    end;

    [Test]
    procedure Scenario_AC03_ExistingBillingLine()
    var
        CustomerContract: Record "Customer Subscription Contract";
        FirstLine: Record "Cust. Sub. Contract Line";
        SecondLine: Record "Cust. Sub. Contract Line";
        BillingLine: Record "Billing Line";
        Response: JsonObject;
    begin
        // Issue #50, AC02 oracle: Microsoft's BillingLinesForSelectedContractLinesExistsErr | Time: WorkDate() | Risk: None
        // [GIVEN] Two contract lines, and a billing line on the second
        CreateTwoLineContract(CustomerContract, FirstLine, SecondLine);
        BillingLine.Init();
        BillingLine.Partner := BillingLine.Partner::Customer;
        BillingLine."Subscription Contract No." := CustomerContract."No.";
        BillingLine."Subscription Contract Line No." := SecondLine."Line No.";
        BillingLine.Insert(false);

        // [WHEN] The lines are merged
        // [THEN] Microsoft's refusal is raised and nothing is closed
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.MergeLines", MergeRequest(CustomerContract."No.", FirstLine."Line No.", SecondLine."Line No.", FirstLine."Line No."));
        TestLibrary.AssertRefusal(Response, 'BusinessCentralError', ExpectedText(ExistingBillingLineEnLbl, ExistingBillingLineIsLbl));
        AssertClosedCount(CustomerContract."No.", 0);
    end;

    [Test]
    procedure Scenario_AC04_SerialNumber()
    var
        CustomerContract: Record "Customer Subscription Contract";
        FirstLine: Record "Cust. Sub. Contract Line";
        SecondLine: Record "Cust. Sub. Contract Line";
        SubscriptionHeader: Record "Subscription Header";
        Response: JsonObject;
    begin
        // Issue #50, AC02 oracle: Microsoft's LinesWithSerialNoCannotBeMergedErr | Time: WorkDate() | Risk: None
        // [GIVEN] Two contract lines, the second Subscription with a serial number
        CreateTwoLineContract(CustomerContract, FirstLine, SecondLine);
        SubscriptionHeader.Get(SecondLine."Subscription Header No.");
        SubscriptionHeader."Serial No." := 'XSERIAL-1';
        SubscriptionHeader.Modify(false);

        // [WHEN] The lines are merged
        // [THEN] Microsoft's refusal is raised and nothing is closed
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.MergeLines", MergeRequest(CustomerContract."No.", FirstLine."Line No.", SecondLine."Line No.", FirstLine."Line No."));
        TestLibrary.AssertRefusal(Response, 'BusinessCentralError', ExpectedText(SerialNumberEnLbl, SerialNumberIsLbl));
        AssertClosedCount(CustomerContract."No.", 0);
    end;

    [Test]
    procedure Scenario_AC05_CustomerReference()
    var
        CustomerContract: Record "Customer Subscription Contract";
        FirstLine: Record "Cust. Sub. Contract Line";
        SecondLine: Record "Cust. Sub. Contract Line";
        SubscriptionHeader: Record "Subscription Header";
        Response: JsonObject;
    begin
        // Issue #50, AC02 oracle: Microsoft's ContractLineWithDifferentCustRefCannotBeMergedErr | Time: WorkDate() | Risk: None
        // [GIVEN] Two contract lines whose Subscriptions have different Customer References
        CreateTwoLineContract(CustomerContract, FirstLine, SecondLine);
        SubscriptionHeader.Get(SecondLine."Subscription Header No.");
        SubscriptionHeader."Customer Reference" := 'XREF-OTHER';
        SubscriptionHeader.Modify(false);

        // [WHEN] The lines are merged
        // [THEN] Microsoft's refusal is raised and nothing is closed
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.MergeLines", MergeRequest(CustomerContract."No.", FirstLine."Line No.", SecondLine."Line No.", FirstLine."Line No."));
        TestLibrary.AssertRefusal(Response, 'BusinessCentralError', ExpectedText(CustomerReferenceEnLbl, CustomerReferenceIsLbl));
        AssertClosedCount(CustomerContract."No.", 0);
    end;

    [Test]
    procedure Scenario_AC06_SingleLine()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        ContractLine: Record "Cust. Sub. Contract Line";
        Response: JsonObject;
    begin
        // Issue #50, AC02 | Time: none | Risk: None
        // [GIVEN] A contract with one line
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        ContractLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        ContractLine.FindFirst();

        // [WHEN] The call names only that line
        // [THEN] Microsoft's single-line refusal is raised and the line stays open
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.MergeLines", MergeRequest(CustomerContract."No.", ContractLine."Line No.", ContractLine."Line No.", ContractLine."Line No."));
        TestLibrary.AssertRefusal(Response, 'BusinessCentralError', ExpectedText(SingleLineEnLbl, SingleLineIsLbl));
        ContractLine.Find();
        ContractLine.TestField(Closed, false);
    end;

    [Test]
    procedure Scenario_AC07_CommentLine()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        ContractLine: Record "Cust. Sub. Contract Line";
        CommentLine: Record "Cust. Sub. Contract Line";
        Response: JsonObject;
    begin
        // Issue #50, AC02 | Time: none | Risk: None
        // [GIVEN] A contract line and a comment line
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        ContractLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        ContractLine.FindFirst();
        CommentLine.Init();
        CommentLine."Subscription Contract No." := CustomerContract."No.";
        CommentLine."Line No." := CommentLine.GetNextLineNo(CustomerContract."No.");
        CommentLine.Validate("Contract Line Type", Enum::"Contract Line Type"::Comment);
        CommentLine.Insert(true);

        // [WHEN] The call includes the comment
        // [THEN] Microsoft refuses text lines and the contract line stays open
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.MergeLines", MergeRequest(CustomerContract."No.", ContractLine."Line No.", CommentLine."Line No.", ContractLine."Line No."));
        TestLibrary.AssertRefusal(Response, 'BusinessCentralError', ExpectedText(CommentLineEnLbl, CommentLineIsLbl));
        ContractLine.Find();
        ContractLine.TestField(Closed, false);
    end;

    [Test]
    procedure Scenario_AC08_DifferentContracts()
    var
        CustomerContract: Record "Customer Subscription Contract";
        OtherContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        OtherHeader: Record "Subscription Header";
        ContractLine: Record "Cust. Sub. Contract Line";
        OtherLine: Record "Cust. Sub. Contract Line";
        Response: JsonObject;
        RequestJson: JsonObject;
        Lines: JsonArray;
    begin
        // Issue #50, AC02 | Time: none | Risk: None
        // [GIVEN] One line on each of two contracts
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        TestLibrary.CreateBillableCustomerContract(OtherContract, OtherHeader, 0D);
        ContractLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        ContractLine.FindFirst();
        OtherLine.SetRange("Subscription Contract No.", OtherContract."No.");
        OtherLine.FindFirst();
        RequestJson.Add('contractNo', CustomerContract."No.");
        Lines.Add(LineJson(CustomerContract."No.", ContractLine."Line No."));
        Lines.Add(LineJson(OtherContract."No.", OtherLine."Line No."));
        RequestJson.Add('lines', Lines);
        RequestJson.Add('referenceLineNo', ContractLine."Line No.");

        // [WHEN] The call names both contracts
        // [THEN] The lines are refused and both stay open
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.MergeLines", RequestJson);
        TestLibrary.AssertRefusal(Response, 'ConflictingIdentifiers', ExpectedText(DifferentContractsEnLbl, DifferentContractsIsLbl));
        ContractLine.Find();
        ContractLine.TestField(Closed, false);
        OtherLine.Find();
        OtherLine.TestField(Closed, false);
    end;

    local procedure AssertUnlicensedDirectCallRefused(LanguageId: Integer; ExpectedLicenceError: Text)
    var
        CustomerContract: Record "Customer Subscription Contract";
        FirstLine: Record "Cust. Sub. Contract Line";
        SecondLine: Record "Cust. Sub. Contract Line";
        SubscriptionHeader: Record "Subscription Header";
        TempArgument: Record "Message Argument ori" temporary;
        ConMergeImpl: Codeunit "Sub Con Merge Impl ori";
        HeaderCount: Integer;
        PreviousLanguage: Integer;
    begin
        // Issue #171, AC2 | Time: WorkDate() | Risk: None
        // [GIVEN] A two-line contract and an unlicensed temporary argument asking to merge both lines
        PreviousLanguage := GlobalLanguage();
        CreateTwoLineContract(CustomerContract, FirstLine, SecondLine);
        HeaderCount := SubscriptionHeader.Count();
        GlobalLanguage(LanguageId);
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Contract.MergeLines";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(MergeRequest(CustomerContract."No.", FirstLine."Line No.", SecondLine."Line No.", FirstLine."Line No."));

        // A failing Codeunit.Run rolls back the open transaction, so the fixture is committed first, like the dispatcher tests do.
        Commit();
        AssertOpenCount(CustomerContract."No.", 2);

        // [WHEN] OnRun is called directly [THEN] the licence error is raised and nothing is written
        asserterror Codeunit.Run(Codeunit::"Sub Con Merge Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingMerged(CustomerContract."No.", HeaderCount, TempArgument);

        // [WHEN] ExecuteBifrostTask is called directly [THEN] the licence error is raised and nothing is written
        asserterror ConMergeImpl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingMerged(CustomerContract."No.", HeaderCount, TempArgument);

        // [WHEN] PerformWrite is called directly [THEN] the licence error is raised and nothing is written
        asserterror ConMergeImpl.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingMerged(CustomerContract."No.", HeaderCount, TempArgument);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertNothingMerged(ContractNo: Code[20]; ExpectedHeaderCount: Integer; var TempArgument: Record "Message Argument ori" temporary)
    var
        SubscriptionHeader: Record "Subscription Header";
    begin
        AssertOpenCount(ContractNo, 2);
        AssertClosedCount(ContractNo, 0);
        Assert.AreEqual(ExpectedHeaderCount, SubscriptionHeader.Count(), 'An unlicensed call must create no Subscription.');
        Assert.AreEqual(0, TempArgument.GetResponseJson().Keys().Count(), 'An unlicensed call must set no response.');
    end;

    local procedure CreateTwoLineContract(var CustomerContract: Record "Customer Subscription Contract"; var FirstLine: Record "Cust. Sub. Contract Line"; var SecondLine: Record "Cust. Sub. Contract Line")
    var
        Customer: Record Customer;
        Item: Record Item;
        SubscriptionPackage: Record "Subscription Package";
        FirstHeader: Record "Subscription Header";
        SecondHeader: Record "Subscription Header";
    begin
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreatePackage(SubscriptionPackage, true, false, true);
        TestLibrary.AssignPackageToItem(Item."No.", SubscriptionPackage.Code, true);
        TestLibrary.SetContractAccounts(Customer."Gen. Bus. Posting Group", Item."Gen. Prod. Posting Group");
        TestLibrary.CreateSubscription(FirstHeader, Item."No.", Customer."No.");
        TestLibrary.CreateSubscription(SecondHeader, Item."No.", Customer."No.");
        TestLibrary.RunLineCreate(FirstHeader."No.", SubscriptionPackage.Code, WorkDate(), 0D);
        TestLibrary.RunLineCreate(SecondHeader."No.", SubscriptionPackage.Code, WorkDate(), 0D);
        TestLibrary.CreateCustomerContract(CustomerContract, Customer."No.");
        TestLibrary.RunGetLines(Enum::"Message Type ori"::"Subscription.Contract.GetLines", CustomerContract."No.");
        FirstLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        FirstLine.FindFirst();
        SecondLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        SecondLine.SetFilter("Line No.", '<>%1', FirstLine."Line No.");
        SecondLine.FindFirst();
    end;

    local procedure MergeRequest(ContractNo: Code[20]; FirstLineNo: Integer; SecondLineNo: Integer; ReferenceLineNo: Integer) RequestJson: JsonObject
    var
        Lines: JsonArray;
    begin
        RequestJson.Add('contractNo', ContractNo);
        Lines.Add(LineJson(ContractNo, FirstLineNo));
        if SecondLineNo <> FirstLineNo then
            Lines.Add(LineJson(ContractNo, SecondLineNo));
        RequestJson.Add('lines', Lines);
        RequestJson.Add('referenceLineNo', ReferenceLineNo);
    end;

    local procedure LineJson(ContractNo: Code[20]; LineNo: Integer) LineObject: JsonObject
    begin
        LineObject.Add('contractNo', ContractNo);
        LineObject.Add('lineNo', LineNo);
    end;

    local procedure AssertClosedCount(ContractNo: Code[20]; Expected: Integer)
    var
        ContractLine: Record "Cust. Sub. Contract Line";
    begin
        ContractLine.SetRange("Subscription Contract No.", ContractNo);
        ContractLine.SetRange(Closed, true);
        Assert.AreEqual(Expected, ContractLine.Count(), 'Closed contract lines.');
    end;

    local procedure AssertOpenCount(ContractNo: Code[20]; Expected: Integer)
    var
        ContractLine: Record "Cust. Sub. Contract Line";
    begin
        ContractLine.SetRange("Subscription Contract No.", ContractNo);
        ContractLine.SetRange(Closed, false);
        Assert.AreEqual(Expected, ContractLine.Count(), 'Open contract lines.');
    end;

    // #138: select an independent, locked oracle without changing the business-call language.
    local procedure ExpectedText(English: Text; Icelandic: Text): Text
    var
        UnsupportedLanguageErr: Label 'Unsupported test language %1.', Locked = true;
    begin
        case GlobalLanguage() of
            1033:
                exit(English);
            1039:
                exit(Icelandic);
            else
                Error(UnsupportedLanguageErr, GlobalLanguage());
        end;
    end;
}
