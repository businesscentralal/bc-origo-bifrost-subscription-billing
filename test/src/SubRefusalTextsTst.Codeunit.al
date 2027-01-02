namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Finance.Currency;
using Microsoft.Inventory.Item;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;

/// <summary>
/// Refusals that name the parameter, speak the caller's language and give a next step that works (#217), in 1033 and 1039.
/// </summary>
codeunit 95737 "Sub Refusal Texts Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TestLibrary: Codeunit "Sub Test Library ori";
        TestSubLib: Codeunit "Sub Test Lib ori";
        PULib: Codeunit "Sub PU Test Lib ori";
        Language: Integer;
        PreviousLanguage: Integer;
        FinishSalesDocEnuTxt: Label 'Finish or delete sales document ''%1'', then resend the request.', Locked = true;
        FinishSalesDocIslTxt: Label 'Ljúktu við söluskjalið ''%1'' eða eyddu því og sendu síðan beiðnina aftur.', Locked = true;
        OnePendingEnuTxt: Label 'Contract ''%1'' has 1 pending', Locked = true;
        OnePendingIslTxt: Label 'Samningurinn ''%1'' á óafgreiddar reikningslínur án reikningssniðmáts. Fjöldi lína: 1.', Locked = true;

    [Test]
    procedure LineCreateNoSource_EN()
    begin
        LineCreateNoSourceCheck(1033);
    end;

    [Test]
    procedure LineCreateNoSource_IS()
    begin
        LineCreateNoSourceCheck(1039);
    end;

    local procedure LineCreateNoSourceCheck(LanguageId: Integer)
    var
        Package: Record "Subscription Package";
        Request: JsonObject;
        Response: JsonObject;
        HeaderNo: Code[20];
    begin
        Start(LanguageId);
        HeaderNo := NewCode();
        TestSubLib.CreateSubscriptionHeader(HeaderNo);
        TestLibrary.CreatePackage(Package, true, false, false);
        Request.Add('subscriptionHeaderNo', HeaderNo);
        Request.Add('subscriptionPackageCode', Package.Code);
        Response := Call(Enum::"Message Type ori"::"Subscription.Line.Create", Request);
        AssertRefusal(Response, 'PreconditionFailed', 'subscriptionHeaderNo', Pick('has no customer in Source No.', 'engan viðskiptamann í Upprunanúmeri'), HeaderNo);
        Stop();
    end;

    [Test]
    procedure ExchangeRates_EN()
    begin
        ExchangeRatesCheck(1033);
    end;

    [Test]
    procedure ExchangeRates_IS()
    begin
        ExchangeRatesCheck(1039);
    end;

    local procedure ExchangeRatesCheck(LanguageId: Integer)
    var
        Currency: Record Currency;
        CustomerContract: Record "Customer Subscription Contract";
        Request: JsonObject;
        Response: JsonObject;
    begin
        Start(LanguageId);
        Currency.Init();
        Currency.Code := CopyStr(NewCode(), 1, MaxStrLen(Currency.Code));
        Currency.Insert(false);
        CustomerContract.Init();
        CustomerContract."No." := NewCode();
        CustomerContract."Currency Code" := Currency.Code;
        CustomerContract.Insert(false);

        Request.Add('contractNo', CustomerContract."No.");
        Response := Call(Enum::"Message Type ori"::"Subscription.Contract.UpdateExchangeRates", Request);
        AssertRefusal(Response, 'PreconditionFailed', 'currencyFactorDate', Pick('There is no exchange rate', 'Ekkert gengi er til'), 'currencyFactor');

        Request.Add('currencyFactor', 0);
        Response := Call(Enum::"Message Type ori"::"Subscription.Contract.UpdateExchangeRates", Request);
        AssertRefusal(Response, 'PreconditionFailed', 'currencyFactor', Pick('must be greater than zero', 'stærri en núll'), 'currencyFactorDate');
        Stop();
    end;

    [Test]
    procedure ExtendOtherCustomer_EN()
    begin
        ExtendOtherCustomerCheck(1033);
    end;

    [Test]
    procedure ExtendOtherCustomer_IS()
    begin
        ExtendOtherCustomerCheck(1039);
    end;

    local procedure ExtendOtherCustomerCheck(LanguageId: Integer)
    var
        Contract: Record "Customer Subscription Contract";
        OtherContract: Record "Customer Subscription Contract";
        Subscription: Record "Subscription Header";
        Customer: Record Customer;
        Request: JsonObject;
        Response: JsonObject;
    begin
        Start(LanguageId);
        TestLibrary.CreateBillableCustomerContract(Contract, Subscription, 0D);
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateCustomerContract(OtherContract, Customer."No.");
        Request.Add('subscriptionHeaderNo', Subscription."No.");
        Request.Add('customerContractNo', OtherContract."No.");
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.Extend", Request);
        AssertRefusal(Response, 'ConflictingIdentifiers', 'customerContractNo', Pick('belongs to sell-to customer', 'tilheyrir selt-til viðskiptamanninum'), Subscription."End-User Customer No.");
        Stop();
    end;

    [Test]
    procedure QuoteExists_EN()
    begin
        QuoteExistsCheck(1033);
    end;

    [Test]
    procedure QuoteExists_IS()
    begin
        QuoteExistsCheck(1039);
    end;

    local procedure QuoteExistsCheck(LanguageId: Integer)
    var
        Contract: Record "Customer Subscription Contract";
        Subscription: Record "Subscription Header";
        Request: JsonObject;
        Response: JsonObject;
        QuoteNo: Text;
    begin
        Start(LanguageId);
        TestLibrary.CreateBillableCustomerContract(Contract, Subscription, CalcDate('<CM+11M>', WorkDate()));
        Request.Add('contractNo', Contract."No.");
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.CreateQuote", Request);
        TestSubLib.AssertSuccess(Response);
        QuoteNo := TestSubLib.GetText(Response, 'salesQuoteNo');
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.CreateQuote", Request);
        AssertRefusal(Response, 'PreconditionFailed', 'contractNo', Pick('already renews contract', 'endurnýjar nú þegar'),
            Pick(StrSubstNo(FinishSalesDocEnuTxt, QuoteNo), StrSubstNo(FinishSalesDocIslTxt, QuoteNo)));
        Stop();
    end;

    [Test]
    procedure ProposalWithoutDate_EN()
    begin
        ProposalWithoutDateCheck(1033);
    end;

    [Test]
    procedure ProposalWithoutDate_IS()
    begin
        ProposalWithoutDateCheck(1039);
    end;

    local procedure ProposalWithoutDateCheck(LanguageId: Integer)
    var
        PUTemplate: Record "Price Update Template";
        Request: JsonObject;
        Response: JsonObject;
    begin
        Start(LanguageId);
        PULib.CreatePriceUpdateTemplate(PUTemplate, Enum::"Service Partner"::Customer, Enum::"Price Update Method"::"Price by %", 5, '<0D>', '', '<12M>');
        Request.Add('priceUpdateTemplateCode', PUTemplate.Code);
        Response := Call(Enum::"Message Type ori"::"Subscription.PriceUpdate.CreateProposal", Request);
        AssertRefusal(Response, 'MissingParameter', 'includeLinesUpToDate', Pick('has no Include Contract Lines up to Date Formula', 'hefur enga formúlu'), 'includeLinesUpToDate');
        Stop();
    end;

    [Test]
    procedure ProposalLineSkipped_EN()
    begin
        ProposalLineSkippedCheck(1033);
    end;

    [Test]
    procedure ProposalLineSkipped_IS()
    begin
        ProposalLineSkippedCheck(1039);
    end;

    local procedure ProposalLineSkippedCheck(LanguageId: Integer)
    var
        Customer: Record Customer;
        CustomerContract: Record "Customer Subscription Contract";
        Item: Record Item;
        PUTemplate: Record "Price Update Template";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        Request: JsonObject;
        Response: JsonObject;
    begin
        Start(LanguageId);
        PULib.Initialize();
        PULib.CreateCustomer(Customer);
        PULib.CreateItem(Item, 0, 0);
        PULib.CreateCustomerContract(CustomerContract, Customer);
        PULib.CreateSubscriptionHeader(SubscriptionHeader, Item, Customer."No.", 1);
        PULib.CreateSubscriptionLine(SubscriptionLine, SubscriptionHeader, Enum::"Service Partner"::Customer, CustomerContract."No.", 10, 100, 0, CalcDate('<1M>', WorkDate()), 0D);
        PULib.CreatePriceUpdateTemplate(PUTemplate, Enum::"Service Partner"::Customer, Enum::"Price Update Method"::"Recent Item Prices", 0, '<0D>', '<1Y>', '<12M>');
        PULib.RestrictTemplateToContract(PUTemplate, CustomerContract."No.");
        Request.Add('priceUpdateTemplateCode', PUTemplate.Code);
        Response := Call(Enum::"Message Type ori"::"Subscription.PriceUpdate.CreateProposal", Request);
        PULib.AssertSuccess(Response, 'The proposal answers Success.');
        Assert.IsTrue(PULib.ReadText(Response, 'message').Contains(Pick('1 matching Subscription Line(s) could not be added', 'Stofnaðar verðuppfærslulínur: 0.')), PULib.ReadText(Response, 'message'));
        Assert.IsTrue(PULib.ReadText(Response, 'message').Contains(Pick('1 matching Subscription Line(s) could not be added', 'því nýi reiknigrunnurinn yrði ekki hærri en núll: 1.')), PULib.ReadText(Response, 'message'));
        Stop();
    end;

    [Test]
    procedure MergeRefusals_EN()
    begin
        MergeRefusalsCheck(1033);
    end;

    [Test]
    procedure MergeRefusals_IS()
    begin
        MergeRefusalsCheck(1039);
    end;

    local procedure MergeRefusalsCheck(LanguageId: Integer)
    var
        Contract: Record "Customer Subscription Contract";
        Subscription: Record "Subscription Header";
        Package: Record "Subscription Package";
        ContractLine: Record "Cust. Sub. Contract Line";
        Request: JsonObject;
        Line: JsonObject;
        Lines: JsonArray;
        Response: JsonObject;
        FirstLineNo: Integer;
    begin
        Start(LanguageId);
        TestLibrary.CreateBillableCustomerContract(Contract, Subscription, CalcDate('<CM+11M>', WorkDate()));
        TestLibrary.CreatePackage(Package, true, false, false);
        TestLibrary.RunLineCreate(Subscription."No.", Package.Code, WorkDate(), CalcDate('<CM+11M>', WorkDate()));
        TestLibrary.RunGetLines(Enum::"Message Type ori"::"Subscription.Contract.GetLines", Contract."No.");
        ContractLine.SetRange("Subscription Contract No.", Contract."No.");
        FirstLineNo := 0;
        ContractLine.FindSet();
        repeat
            Clear(Line);
            Line.Add('lineNo', ContractLine."Line No.");
            Lines.Add(Line);
            if FirstLineNo = 0 then
                FirstLineNo := ContractLine."Line No.";
        until ContractLine.Next() = 0;
        Request.Add('contractNo', Contract."No.");
        Request.Add('lines', Lines);

        Request.Add('referenceLineNo', 2147483000);
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.MergeLines", Request);
        AssertRefusal(Response, 'ConflictingIdentifiers', 'referenceLineNo', Pick('is not one of the lines', 'er ekki meðal línanna'), 'referenceLineNo');

        ContractLine.Get(Contract."No.", FirstLineNo);
        ContractLine.Closed := true;
        ContractLine.Modify(false);
        Request.Replace('referenceLineNo', FirstLineNo);
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.MergeLines", Request);
        AssertRefusal(Response, 'PreconditionFailed', 'lines', Pick('is closed, so it cannot be merged', 'er lokuð'), Pick('only open contract lines', 'aðeins opnar samningslínur'));
        Stop();
    end;

    [Test]
    procedure UnreadableUsageFile_EN()
    begin
        UnreadableUsageFileCheck(1033);
    end;

    [Test]
    procedure UnreadableUsageFile_IS()
    begin
        UnreadableUsageFileCheck(1039);
    end;

    [Test]
    procedure UnknownUsageSupplierIsDeclared_EN()
    begin
        UnknownUsageSupplierCheck(1033);
    end;

    [Test]
    procedure UnknownUsageSupplierIsDeclared_IS()
    begin
        UnknownUsageSupplierCheck(1039);
    end;

    /// <summary>#247: the refusal the dispatcher answers for an unknown supplier is in the declared error list.</summary>
    local procedure UnknownUsageSupplierCheck(LanguageId: Integer)
    var
        Supplier: Record "Usage Data Supplier";
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Request: JsonObject;
        Response: JsonObject;
        Contract: JsonObject;
        Errors: JsonToken;
        ErrorsText: Text;
    begin
        Start(LanguageId);
        if Supplier.Get('XNOSUPPLIER') then
            Supplier.Delete(false);
        Request.Add('supplierNo', 'XNOSUPPLIER');
        Request.Add('content', 'synthetic');
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.ImportData", Request);
        AssertRefusal(Response, 'RecordNotFound', 'supplierNo', Pick('does not exist', 'er ekki til'), '');
        Assert.IsTrue(ContractMgt.GetContract(Enum::"Message Type ori"::"Subscription.Usage.ImportData", Contract), 'The contract must be built.');
        Assert.IsTrue(Contract.Get('errors', Errors), TestLibrary.AsText(Contract));
        Errors.WriteTo(ErrorsText);
        Assert.IsTrue(ErrorsText.Contains(TestLibrary.ReadText(Response, 'code')), ErrorsText);
        Assert.IsTrue(ErrorsText.Contains('The Usage Data Supplier ''%1'' does not exist.'), ErrorsText);
        Stop();
    end;

    local procedure UnreadableUsageFileCheck(LanguageId: Integer)
    var
        Supplier: Record "Usage Data Supplier";
        Request: JsonObject;
        Response: JsonObject;
    begin
        Start(LanguageId);
        Supplier.Init();
        Supplier."No." := NewCode();
        Supplier.Insert(false);
        Request.Add('supplierNo', Supplier."No.");
        Request.Add('content', 'not a usage file');
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.ImportData", Request);
        AssertRefusal(Response, 'BusinessCentralError', 'usageDataImportEntryNo', Pick('could not be imported. Message from Microsoft: ''', 'Ekki tókst að flytja inn notkunargagnaskrána. Skilaboð frá Microsoft: '''), 'Subscription.Usage.DeleteData');
        Stop();
    end;

    [Test]
    procedure PendingLinesOfOtherContracts_EN()
    begin
        PendingLinesOfOtherContractsCheck(1033);
    end;

    [Test]
    procedure PendingLinesOfOtherContracts_IS()
    begin
        PendingLinesOfOtherContractsCheck(1039);
    end;

    local procedure PendingLinesOfOtherContractsCheck(LanguageId: Integer)
    var
        Customer: Record Customer;
        Vendor: Record Vendor;
        Contract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        PurchaseHeader: Record "Purchase Header";
        BillingLine: Record "Billing Line";
        Request: JsonObject;
        Response: JsonObject;
        FirstNo: Code[20];
        SecondNo: Code[20];
        TypeNames: List of [Enum "Message Type ori"];
        MessageType: Enum "Message Type ori";
    begin
        Start(LanguageId);
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateCustomerContract(Contract, Customer."No.");
        TestLibrary.CreateVendor(Vendor);
        TestLibrary.CreateVendorContract(VendorContract, Vendor."No.");
        // Test isolation puts back whatever pending lines the company already had.
        BillingLine.SetRange("Billing Template Code", '');
        BillingLine.DeleteAll(false);
        FirstNo := 'A217PEND';
        SecondNo := 'B217PEND';
        InsertPendingLine(FirstNo);
        InsertPendingLine(SecondNo);
        InsertPendingLine(SecondNo);

        TypeNames.Add(Enum::"Message Type ori"::"Subscription.Contract.CreateInvoice");
        TypeNames.Add(Enum::"Message Type ori"::"Subscription.Contract.PreviewInvoice");
        TypeNames.Add(Enum::"Message Type ori"::"Subscription.VendorContract.CreateInvoice");
        TypeNames.Add(Enum::"Message Type ori"::"Subscription.VendorContract.PreviewInvoice");
        foreach MessageType in TypeNames do begin
            Clear(Request);
            if MessageType in [Enum::"Message Type ori"::"Subscription.Contract.CreateInvoice", Enum::"Message Type ori"::"Subscription.Contract.PreviewInvoice"] then
                Request.Add('contractNo', Contract."No.")
            else begin
                Request.Add('contractNo', VendorContract."No.");
                Request.Add('vendorInvoiceNo', 'V217');
            end;
            if MessageType = Enum::"Message Type ori"::"Subscription.VendorContract.PreviewInvoice" then
                Request.Remove('vendorInvoiceNo');
            Response := Call(MessageType, Request);
            AssertPending(Response, 'contractNo', FirstNo);
        end;

        PurchaseHeader.Init();
        PurchaseHeader."Document Type" := PurchaseHeader."Document Type"::Invoice;
        PurchaseHeader."No." := NewCode();
        PurchaseHeader."Buy-from Vendor No." := Vendor."No.";
        PurchaseHeader.Insert(false);
        Clear(Request);
        Request.Add('purchaseInvoiceNo', PurchaseHeader."No.");
        Response := Call(Enum::"Message Type ori"::"Subscription.VendorContract.AddLinesToInvoice", Request);
        AssertPending(Response, 'purchaseInvoiceNo', FirstNo);
        Stop();
    end;

    [Test]
    procedure PostedAndUnknownDocument_EN()
    begin
        PostedAndUnknownDocumentCheck(1033);
    end;

    [Test]
    procedure PostedAndUnknownDocument_IS()
    begin
        PostedAndUnknownDocumentCheck(1039);
    end;

    local procedure PostedAndUnknownDocumentCheck(LanguageId: Integer)
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        Response: JsonObject;
        PostedNo: Code[20];
    begin
        Start(LanguageId);
        PostedNo := NewCode();
        SalesInvoiceHeader.Init();
        SalesInvoiceHeader."No." := PostedNo;
        SalesInvoiceHeader.Insert(false);
        Response := PostOneDocument(PostedNo);
        AssertRefusal(Response, 'PreconditionFailed', 'documentNo', Pick('is already posted', 'er þegar bókað'), Pick('Remove it from documents', 'Fjarlægðu það úr documents'));

        Response := PostOneDocument(NewCode());
        AssertRefusal(Response, 'RecordNotFound', 'documentNo', Pick('does not exist', 'er ekki til'), 'Subscription.Billing.PreviewDocuments');
        Assert.IsFalse(TestLibrary.AsText(Response).Contains('Sales.Document.Post'), TestLibrary.AsText(Response));
        Stop();
    end;

    [Test]
    procedure TypeAndDateTexts_EN()
    begin
        TypeAndDateTextsCheck(1033);
    end;

    [Test]
    procedure TypeAndDateTexts_IS()
    begin
        TypeAndDateTextsCheck(1039);
    end;

    local procedure TypeAndDateTextsCheck(LanguageId: Integer)
    var
        Request: JsonObject;
        Response: JsonObject;
        EntryNos: JsonArray;
    begin
        Start(LanguageId);
        Request.Add('contractNo', 'X217');
        EntryNos.Add('abc');
        Request.Add('subscriptionLineEntryNos', EntryNos);
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.GetLines", Request);
        Assert.IsTrue(TestLibrary.AsText(Response).Contains(Pick('Expected a whole number.', 'Væntanlegt gildi: heil tala.')), TestLibrary.AsText(Response));

        Clear(Request);
        Clear(EntryNos);
        EntryNos.Add('');
        Request.Add('subscriptionHeaderNo', 'X217');
        Request.Add('subscriptionPackageCodes', EntryNos);
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Renewal.Extend", Request);
        Assert.IsTrue(TestLibrary.AsText(Response).Contains(Pick('Expected a Subscription Package code of at most 20 characters.', 'Væntanlegt gildi: kóði áskriftarpakka, 20 stafir að hámarki.')), TestLibrary.AsText(Response));

        Clear(Request);
        Request.Add('lines', EntryNos);
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.MergeLines", Request);
        Assert.IsTrue(TestLibrary.AsText(Response).Contains(Pick('Expected an object with a whole number in lineNo.', 'Væntanlegt gildi: hlutur með heila tölu í lineNo.')), TestLibrary.AsText(Response));

        Clear(Request);
        Request.Add('contractNo', 'X217');
        Request.Add('billingDate', '31.12.2026');
        Response := Call(Enum::"Message Type ori"::"Subscription.Contract.CreateInvoice", Request);
        AssertRefusal(Response, 'InvalidParameterFormat', 'billingDate', 'YYYY-MM-DD', '2026-12-31');

        Request.Replace('billingDate', '31.02.2026');
        Response := Call(Enum::"Message Type ori"::"Subscription.Contract.CreateInvoice", Request);
        AssertRefusal(Response, 'InvalidParameterFormat', 'billingDate', 'YYYY-MM-DD', Pick('for example 2026-12-31', 'til dæmis 2026-12-31'));
        Stop();
    end;

    [Test]
    procedure Confirmations_EN()
    begin
        ConfirmationsCheck(1033);
    end;

    [Test]
    procedure Confirmations_IS()
    begin
        ConfirmationsCheck(1039);
    end;

    local procedure ConfirmationsCheck(LanguageId: Integer)
    var
        TempArgument: Record "Message Argument ori" temporary;
        CrDocs: Codeunit "Sub Bil CrDocs Impl ori";
        PostDocs: Codeunit "Sub Bil PostDocs Impl ori";
        Request: JsonObject;
        Documents: JsonArray;
        Document: JsonObject;
        Count: Integer;
        Summary: Text;
    begin
        Start(LanguageId);
        Request.Add('billingTemplateCode', 'X217NONE');
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments";
        TempArgument.Insert(false);
        TempArgument.SetRequestJson(Request);
        Assert.IsFalse(CrDocs.GetConfirmCount(TempArgument, Count, Summary), 'An unknown template must be refused before a confirmation.');
        Assert.AreEqual('RecordNotFound', TestSubLib.GetText(TempArgument.GetResponseJson(), 'code'), 'Code');

        Clear(Request);
        Document.Add('documentNo', 'X217');
        Documents.Add(Document);
        Request.Add('documents', Documents);
        TempArgument.DeleteAll(false);
        Clear(TempArgument);
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Billing.PostDocuments";
        TempArgument.Insert(false);
        TempArgument.SetRequestJson(Request);
        Assert.IsTrue(PostDocs.GetConfirmCount(TempArgument, Count, Summary), 'Counting');
        Assert.AreEqual(Pick('billing documents to post', 'reikningsskjöl til bókunar'), Summary, 'The summary is a short count unit.');
        Stop();
    end;

    [Test]
    procedure UnknownContract_EN()
    begin
        UnknownContractCheck(1033);
    end;

    [Test]
    procedure UnknownContract_IS()
    begin
        UnknownContractCheck(1039);
    end;

    local procedure UnknownContractCheck(LanguageId: Integer)
    var
        BillingTemplate: Record "Billing Template";
        Customer: Record Customer;
        Contract: Record "Customer Subscription Contract";
        Request: JsonObject;
        Response: JsonObject;
        TypeNames: List of [Enum "Message Type ori"];
        MessageType: Enum "Message Type ori";
    begin
        Start(LanguageId);
        TypeNames.Add(Enum::"Message Type ori"::"Subscription.Billing.ClearProposal");
        TypeNames.Add(Enum::"Message Type ori"::"Subscription.Billing.DeleteDocuments");
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateCustomerContract(Contract, Customer."No.");
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Customer, Contract."No.");
        foreach MessageType in TypeNames do begin
            Clear(Request);
            Request.Add('contractNo', 'X217NOCONTRACT');
            Response := Call(MessageType, Request);
            AssertRefusal(Response, 'RecordNotFound', 'contractNo', Pick('does not exist', 'er ekki til'), 'contractNo');
            Request.Add('billingTemplateCode', BillingTemplate.Code);
            Response := Call(MessageType, Request);
            AssertRefusal(Response, 'RecordNotFound', 'contractNo', Pick('does not exist', 'er ekki til'), 'contractNo');
            Request.Replace('contractNo', Contract."No.");
            Response := Call(MessageType, Request);
            TestSubLib.AssertSuccess(Response);
        end;
        Stop();
    end;

    local procedure Start(LanguageId: Integer)
    begin
        PreviousLanguage := GlobalLanguage();
        Language := LanguageId;
        GlobalLanguage(LanguageId);
    end;

    /// <summary>Dispatches in the test's language with a commit, so a refusal comes back as an answer. Test isolation removes the data.</summary>
    local procedure Call(MessageType: Enum "Message Type ori"; Request: JsonObject): JsonObject
    begin
        Commit();
        exit(TestSubLib.Invoke(MessageType, '', Request.Clone().AsObject(), false, Language));
    end;

    local procedure Stop()
    begin
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure Pick(English: Text; Icelandic: Text): Text
    begin
        if Language = 1039 then
            exit(Icelandic);
        exit(English);
    end;

    local procedure NewCode(): Code[20]
    begin
        exit(CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '-'), 1, 10));
    end;

    local procedure AssertRefusal(Response: JsonObject; ExpectedCode: Text; Parameter: Text; TextFragment: Text; NextStepFragment: Text)
    begin
        Assert.AreEqual('Error', TestLibrary.ReadText(Response, 'status'), TestLibrary.AsText(Response));
        Assert.AreEqual(ExpectedCode, TestLibrary.ReadText(Response, 'code'), TestLibrary.AsText(Response));
        Assert.AreEqual(Parameter, TestLibrary.ReadText(Response, 'parameter'), TestLibrary.AsText(Response));
        Assert.IsTrue(TestLibrary.AsText(Response).Contains(TextFragment), TestLibrary.AsText(Response));
        Assert.IsTrue(TestLibrary.ReadText(Response, 'nextStep').Contains(NextStepFragment), TestLibrary.AsText(Response));
    end;

    local procedure AssertPending(Response: JsonObject; Parameter: Text; BlockingContractNo: Code[20])
    begin
        AssertRefusal(Response, 'PreconditionFailed', Parameter,
            Pick(StrSubstNo(OnePendingEnuTxt, BlockingContractNo), StrSubstNo(OnePendingIslTxt, BlockingContractNo)),
            'Subscription.Billing.ClearProposal');
        Assert.IsTrue(TestLibrary.AsText(Response).Contains(Pick('This request would also include those lines.', 'Þessi beiðni myndi líka taka þær línur með.')), TestLibrary.AsText(Response));
        Assert.IsTrue(TestLibrary.AsText(Response).Contains(Pick('1 more contract(s)', 'Aðrir samningar með óafgreiddar línur: 1.')), TestLibrary.AsText(Response));
    end;

    local procedure InsertPendingLine(ContractNo: Code[20])
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.Init();
        BillingLine."Entry No." := 0;
        BillingLine."Subscription Contract No." := ContractNo;
        BillingLine.Insert(false);
    end;

    local procedure PostOneDocument(DocumentNo: Code[20]): JsonObject
    var
        Request: JsonObject;
        Document: JsonObject;
        Documents: JsonArray;
    begin
        Document.Add('partner', 'Customer');
        Document.Add('documentType', 'Invoice');
        Document.Add('documentNo', DocumentNo);
        Documents.Add(Document);
        Request.Add('documents', Documents);
        exit(TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", Request));
    end;
}
