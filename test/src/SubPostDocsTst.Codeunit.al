namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Foundation.NoSeries;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.Payables;
using Microsoft.Purchases.History;
using Microsoft.Purchases.Setup;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Document;
using Microsoft.Sales.History;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;

/// <summary>
/// Posts documents a billing run left unposted, and refuses a foreign or already posted document and a
/// purchase document without the vendor's own document number (#52).
/// </summary>
codeunit 95718 "Sub PostDocs Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TestLibrary: Codeunit "Sub Test Library ori";
        LibrarySales: Codeunit "Library - Sales";
        AlreadyPostedEnLbl: Label 'Document %1 %2 is already posted.', Locked = true;
        AlreadyPostedIsLbl: Label 'Skjal %1 %2 er þegar bókað.', Locked = true;
        VendorInvoiceOnCustomerEnLbl: Label 'vendorInvoiceNo is read for purchase documents only, and document %1 is a sales document.', Locked = true;
        VendorInvoiceOnCustomerIsLbl: Label 'vendorInvoiceNo er aðeins lesið fyrir innkaupaskjöl og skjal %1 er söluskjal.', Locked = true;
        InvoiceEnLbl: Label 'Invoice', Locked = true;
        InvoiceIsLbl: Label 'Reikningur', Locked = true;
        IcelandicVendorNoTok: Label 'skjalanúmer lánardrottins', Locked = true;
        LicenceRequiredEnLbl: Label 'This operation requires a valid license.', Locked = true;
        LicenceRequiredIsLbl: Label 'Þessi aðgerð krefst gilds leyfis.', Locked = true;

    [Test]
    procedure Scenario_65AC02_ForeignVendor_UsesRegisteredType_EN()
    begin
        AssertForeignVendorPostingHint(1033);
    end;

    [Test]
    procedure Scenario_65AC02_ForeignVendor_UsesRegisteredType_IS()
    begin
        AssertForeignVendorPostingHint(1039);
    end;

    local procedure AssertForeignVendorPostingHint(LanguageId: Integer)
    var
        PurchaseHeader: Record "Purchase Header";
        LibraryUtility: Codeunit "Library - Utility";
        MessageType: Enum "Message Type ori";
        Response: JsonObject;
        PreviousLanguage: Integer;
    begin
        // [GIVEN] An owned empty purchase invoice not created by a subscription billing run.
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        TestLibrary.InitSubscriptionBilling();
        PurchaseHeader.Init();
        PurchaseHeader."Document Type" := PurchaseHeader."Document Type"::Invoice;
        PurchaseHeader."No." := CopyStr(LibraryUtility.GenerateRandomCode20(PurchaseHeader.FieldNo("No."), Database::"Purchase Header"), 1, MaxStrLen(PurchaseHeader."No."));
        PurchaseHeader.Insert(false);
        Assert.IsTrue(MessageType.Names().Contains('Purchase.Document.Post'), 'The suggested posting type must be registered.');

        // [WHEN] A vendor document is refused by Subscription Billing.
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", DocumentsRequest('Vendor', 'Invoice', PurchaseHeader."No."));

        // [THEN] The localized refusal names the real posting type and leaves the invoice open.
        TestLibrary.AssertRefusal(Response, 'PreconditionFailed', 'Purchase.Document.Post');
        Assert.IsTrue(PurchaseHeader.Get(PurchaseHeader."Document Type"::Invoice, PurchaseHeader."No."), 'A foreign invoice must remain unposted.');
        GlobalLanguage(PreviousLanguage);
    end;

    [Test]
    [HandlerFunctions('BillingMessageHandler')]
    procedure Scenario_63AC05_PartialPosting_ListsPostedAndFailed_EN()
    begin
        AssertPartialPosting(1033);
    end;

    [Test]
    [HandlerFunctions('BillingMessageHandler')]
    procedure Scenario_63AC05_PartialPosting_ListsPostedAndFailed_IS()
    begin
        AssertPartialPosting(1039);
    end;

    local procedure AssertPartialPosting(LanguageId: Integer)
    var
        SalesHeader: Record "Sales Header";
        SalesInvoice: Record "Sales Invoice Header";
        Request: JsonObject;
        Response: JsonObject;
        Documents: JsonArray;
        Document: JsonObject;
        Token: JsonToken;
        FirstNo: Code[20];
        SecondNo: Code[20];
        PostedNo: Code[20];
        PreviousLanguage: Integer;
    begin
        // [GIVEN] Two own billing invoices; the second is deliberately missing its posting date.
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        FirstNo := CreateCustomerBillingInvoice();
        SecondNo := CreateCustomerBillingInvoice();
        SalesHeader.Get(SalesHeader."Document Type"::Invoice, SecondNo);
        SalesHeader."Posting Date" := 0D;
        SalesHeader.Modify(false);
        Document.Add('partner', 'Customer');
        Document.Add('documentType', 'Invoice');
        Document.Add('documentNo', FirstNo);
        Documents.Add(Document.Clone());
        Document.Replace('documentNo', SecondNo);
        Documents.Add(Document.Clone());
        Request.Add('documents', Documents);

        // [WHEN] The first posts and the second fails in Business Central posting.
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", Request);

        // [THEN] The error tells the caller exactly which invoice posted and which remains open.
        Assert.AreEqual('Error', TestLibrary.ReadText(Response, 'status'), TestLibrary.AsText(Response));
        Assert.AreEqual('BusinessCentralError', TestLibrary.ReadText(Response, 'code'), TestLibrary.AsText(Response));
        Assert.AreEqual(1, TestLibrary.ReadInteger(Response, 'postedCount'), TestLibrary.AsText(Response));
        TestLibrary.ReadArray(Response, 'documents').Get(0, Token);
        Assert.AreEqual(FirstNo, TestLibrary.ReadText(Token.AsObject(), 'documentNo'), 'The first invoice must be listed as posted.');
        PostedNo := CopyStr(TestLibrary.ReadText(Token.AsObject(), 'postedDocumentNo'), 1, MaxStrLen(PostedNo));
        Assert.IsTrue(SalesInvoice.Get(PostedNo), 'The reported posted invoice must exist.');
        TestLibrary.ReadArray(Response, 'failedDocuments').Get(0, Token);
        Assert.AreEqual(SecondNo, TestLibrary.ReadText(Token.AsObject(), 'documentNo'), 'The failed invoice must be named.');
        Assert.IsTrue(SalesHeader.Get(SalesHeader."Document Type"::Invoice, SecondNo), 'The failed invoice must remain open.');
        // #217: the Microsoft text is marked as such, after an app sentence in the caller's language.
        if LanguageId = 1039 then
            Assert.IsTrue(TestLibrary.AsText(Response).Contains('Skilaboð frá Microsoft: '''), TestLibrary.AsText(Response))
        else
            Assert.IsTrue(TestLibrary.AsText(Response).Contains('Message from Microsoft: '''), TestLibrary.AsText(Response));
        GlobalLanguage(PreviousLanguage);
    end;

    [Test]
    [HandlerFunctions('BillingMessageHandler')]
    procedure Scenario_172AC02_UnlicensedDirectCall_IsRefused_EN()
    begin
        AssertUnlicensedDirectCallRefused(1033, LicenceRequiredEnLbl);
    end;

    [Test]
    [HandlerFunctions('BillingMessageHandler')]
    procedure Scenario_172AC02_UnlicensedDirectCall_IsRefused_IS()
    begin
        AssertUnlicensedDirectCallRefused(1039, LicenceRequiredIsLbl);
    end;

    local procedure AssertUnlicensedDirectCallRefused(LanguageId: Integer; ExpectedLicenceError: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
        PostDocsImpl: Codeunit "Sub Bil PostDocs Impl ori";
        DocumentNo: Code[20];
        PreviousLanguage: Integer;
    begin
        // Issue #172, AC2 | Time: WorkDate() | Risk: None
        // [GIVEN] An open sales invoice a billing run created, and an unlicensed temporary argument naming it
        PreviousLanguage := GlobalLanguage();
        DocumentNo := CreateCustomerBillingInvoice();
        GlobalLanguage(LanguageId);
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Billing.PostDocuments";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(DocumentsRequest('Customer', 'Invoice', DocumentNo));

        // [WHEN] OnRun is called directly [THEN] the licence error is raised and nothing is posted
        asserterror Codeunit.Run(Codeunit::"Sub Bil PostDocs Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertInvoiceStillOpen(DocumentNo);

        // [WHEN] ExecuteBifrostTask is called directly [THEN] the licence error is raised and nothing is posted
        asserterror PostDocsImpl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertInvoiceStillOpen(DocumentNo);

        // [WHEN] The public PerformWrite is called directly [THEN] the licence error is raised and nothing is posted
        asserterror PostDocsImpl.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertInvoiceStillOpen(DocumentNo);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertInvoiceStillOpen(DocumentNo: Code[20])
    var
        SalesHeader: Record "Sales Header";
        SalesInvoiceHeader: Record "Sales Invoice Header";
    begin
        Assert.IsTrue(SalesHeader.Get(SalesHeader."Document Type"::Invoice, DocumentNo), 'An unlicensed call must leave the sales invoice open.');
        SalesInvoiceHeader.SetRange("Pre-Assigned No.", DocumentNo);
        Assert.RecordIsEmpty(SalesInvoiceHeader);
    end;

    [Test]
    [HandlerFunctions('BillingMessageHandler')]
    procedure Scenario_172AC03_Dispatcher_PostsBillingInvoice()
    var
        SalesHeader: Record "Sales Header";
        SalesInvoiceHeader: Record "Sales Invoice Header";
        TestLib: Codeunit "Sub Test Lib ori";
        Response: JsonObject;
        Token: JsonToken;
        DocumentNo: Code[20];
    begin
        // Issue #172, AC3 | Time: WorkDate() | Risk: None
        // [GIVEN] An open sales invoice a billing run created
        DocumentNo := CreateCustomerBillingInvoice();

        // [WHEN] Subscription.Billing.PostDocuments is sent through Dispatcher ori (preview, then confirmed expectedCount)
        Response := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", '', DocumentsRequest('Customer', 'Invoice', DocumentNo), false);

        // [THEN] The licensed call posts the invoice and lists it under the posted documents
        Assert.AreEqual('Success', TestLibrary.ReadText(Response, 'status'), TestLibrary.AsText(Response));
        Assert.AreEqual(1, TestLibrary.ReadInteger(Response, 'postedCount'), TestLibrary.AsText(Response));
        TestLibrary.ReadArray(Response, 'documents').Get(0, Token);
        Assert.AreEqual(DocumentNo, TestLibrary.ReadText(Token.AsObject(), 'documentNo'), 'The posted list must name the invoice.');
        SalesInvoiceHeader.SetRange("Pre-Assigned No.", DocumentNo);
        Assert.RecordIsNotEmpty(SalesInvoiceHeader);
        Assert.IsFalse(SalesHeader.Get(SalesHeader."Document Type"::Invoice, DocumentNo), 'The open sales invoice must be gone.');
    end;

    local procedure CreateCustomerBillingInvoice(): Code[20]
    var
        Contract: Record "Customer Subscription Contract";
        Subscription: Record "Subscription Header";
        BillingSetup: Record "Billing Template";
        Response: JsonObject;
        Token: JsonToken;
    begin
        TestLibrary.AllowPostingOnWorkDate();
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.CreateBillableCustomerContract(Contract, Subscription, 0D);
        TestLibrary.CreateBillingTemplate(BillingSetup, Enum::"Service Partner"::Customer, Contract."No.");
        TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.CreateProposal", TemplateRequest(BillingSetup.Code));
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", TemplateRequest(BillingSetup.Code));
        TestLibrary.ReadArray(Response, 'documents').Get(0, Token);
        exit(CopyStr(TestLibrary.ReadText(Token.AsObject(), 'documentNo'), 1, 20));
    end;

    [Test]
    [HandlerFunctions('BillingMessageHandler')]
    procedure Scenario_AC14_AlreadyPosted()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        BillingTemplate: Record "Billing Template";
        SalesHeader: Record "Sales Header";
        SalesInvoiceHeader: Record "Sales Invoice Header";
        ResponseJson: JsonObject;
        DocumentToken: JsonToken;
        DocumentNo: Code[20];
        PostedNo: Code[20];
    begin
        // Issue #52, AC03 | Time: WorkDate() is the document and posting date | Risk: None
        // [GIVEN] An unposted sales invoice created by a billing run
        TestLibrary.AllowPostingOnWorkDate();
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Customer, CustomerContract."No.");
        TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.CreateProposal", TemplateRequest(BillingTemplate.Code));
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", TemplateRequest(BillingTemplate.Code));
        TestLibrary.ReadArray(ResponseJson, 'documents').Get(0, DocumentToken);
        DocumentNo := CopyStr(TestLibrary.ReadText(DocumentToken.AsObject(), 'documentNo'), 1, MaxStrLen(DocumentNo));
        Assert.IsTrue(SalesHeader.Get(SalesHeader."Document Type"::Invoice, DocumentNo), 'The billing run must leave the sales invoice unposted.');

        // [WHEN] Subscription.Billing.PostDocuments posts that invoice
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", DocumentsRequest('Customer', 'Invoice', DocumentNo));

        // [THEN] The invoice is posted
        Assert.AreEqual('Success', TestLibrary.ReadText(ResponseJson, 'status'), TestLibrary.AsText(ResponseJson));
        Assert.AreEqual(1, TestLibrary.ReadInteger(ResponseJson, 'postedCount'), 'One document must be posted.');
        TestLibrary.ReadArray(ResponseJson, 'documents').Get(0, DocumentToken);
        PostedNo := CopyStr(TestLibrary.ReadText(DocumentToken.AsObject(), 'postedDocumentNo'), 1, MaxStrLen(PostedNo));
        Assert.IsTrue(SalesInvoiceHeader.Get(PostedNo), 'The posted sales invoice must exist.');
        Assert.IsFalse(SalesHeader.Get(SalesHeader."Document Type"::Invoice, DocumentNo), 'The unposted sales invoice must be gone.');

        // [WHEN] The same invoice is posted again
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", DocumentsRequest('Customer', 'Invoice', DocumentNo));

        // [THEN] The second call is refused because the document is already posted
        TestLibrary.AssertRefusal(ResponseJson, 'PreconditionFailed', StrSubstNo(ExpectedText(AlreadyPostedEnLbl, AlreadyPostedIsLbl), ExpectedText(InvoiceEnLbl, InvoiceIsLbl), DocumentNo));
    end;

    [Test]
    procedure Scenario_AC03_PostDocuments_RefusesForeignSalesInvoice()
    var
        Customer: Record Customer;
        SalesHeader: Record "Sales Header";
        Response: JsonObject;
    begin
        // Issue #52, AC03 foreign | Time: none | Risk: None
        // [GIVEN] A sales invoice that Subscription Billing did not create
        TestLibrary.CreateCustomer(Customer);
        LibrarySales.CreateSalesHeader(SalesHeader, SalesHeader."Document Type"::Invoice, Customer."No.");

        // [WHEN] Subscription.Billing.PostDocuments is asked to post it
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", DocumentsRequest('Customer', 'Invoice', SalesHeader."No."));

        // [THEN] The call is refused and names Sales.Document.Post, and the invoice stays unposted
        TestLibrary.AssertRefusal(Response, 'PreconditionFailed', 'Sales.Document.Post');
        Assert.IsTrue(SalesHeader.Get(SalesHeader."Document Type"::Invoice, SalesHeader."No."), 'The foreign invoice must stay unposted.');
    end;

    [Test]
    [HandlerFunctions('BillingMessageHandler')]
    procedure Scenario_AC01_PostDocuments_PostsVendorInvoiceWithVendorInvoiceNo()
    var
        PurchaseHeader: Record "Purchase Header";
        PurchInvHeader: Record "Purch. Inv. Header";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        DocumentToken: JsonToken;
        DocumentNo: Code[20];
        PostedNo: Code[20];
        VendorInvoiceNo: Text;
    begin
        // Issue #52, AC01 vendor | Time: WorkDate() | Risk: None
        // [GIVEN] An unposted purchase invoice from a billing run (CreateDocuments never posts purchase documents)
        DocumentNo := CreateUnpostedVendorBillingInvoice();
        VendorInvoiceNo := 'XVPOST-' + DocumentNo;

        // [WHEN] Subscription.Billing.PostDocuments posts it with the vendor's invoice number on the entry
        RequestJson := DocumentsRequest('Vendor', 'Invoice', DocumentNo);
        SetEntryVendorInvoiceNo(RequestJson, VendorInvoiceNo);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", RequestJson);

        // [THEN] The purchase invoice is posted with exactly that vendor invoice number
        Assert.AreEqual(1, TestLibrary.ReadInteger(ResponseJson, 'postedCount'), TestLibrary.AsText(ResponseJson));
        TestLibrary.ReadArray(ResponseJson, 'documents').Get(0, DocumentToken);
        PostedNo := CopyStr(TestLibrary.ReadText(DocumentToken.AsObject(), 'postedDocumentNo'), 1, MaxStrLen(PostedNo));
        Assert.AreEqual(VendorInvoiceNo, TestLibrary.ReadText(DocumentToken.AsObject(), 'vendorInvoiceNo'), 'The answer must name the vendor invoice number sent.');
        Assert.IsTrue(PurchInvHeader.Get(PostedNo), 'The posted purchase invoice must exist.');
        Assert.AreEqual(VendorInvoiceNo, PurchInvHeader."Vendor Invoice No.", 'The posted invoice must carry the vendor invoice number sent.');
        Assert.IsFalse(PurchaseHeader.Get(PurchaseHeader."Document Type"::Invoice, DocumentNo), 'The unposted purchase invoice must be gone.');
    end;

    [Test]
    [HandlerFunctions('BillingMessageHandler')]
    procedure Scenario_132_OrphanBillingLineOnTenantNumber_DoesNotBreakVendorPosting()
    var
        PurchasesPayablesSetup: Record "Purchases & Payables Setup";
        OrphanBillingLine: Record "Billing Line";
        PurchInvHeader: Record "Purch. Inv. Header";
        NoSeries: Codeunit "No. Series";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        DocumentToken: JsonToken;
        TenantNextNo: Code[20];
        DocumentNo: Code[20];
        PostedNo: Code[20];
    begin
        // Issue #132 | Time: WorkDate() | Risk: None
        // [GIVEN] A Billing Line left by an earlier suite on the next purchase invoice number of the company's own
        // series, pointing at a vendor contract that no longer exists (gate 5: "Vendor Subscription Contract GU00000003 does not exist")
        TestLibrary.InitSubscriptionBilling();
        PurchasesPayablesSetup.Get();
        if PurchasesPayablesSetup."Invoice Nos." <> '' then
            TenantNextNo := NoSeries.PeekNextNo(PurchasesPayablesSetup."Invoice Nos.", WorkDate());
        if TenantNextNo = '' then
            TenantNextNo := 'XSB132ORPHAN';
        OrphanBillingLine.Init();
        OrphanBillingLine.Partner := OrphanBillingLine.Partner::Vendor;
        OrphanBillingLine."Subscription Contract No." := 'XSB132MISSING';
        OrphanBillingLine."Subscription Contract Line No." := 10000;
        OrphanBillingLine."Document Type" := OrphanBillingLine."Document Type"::Invoice;
        OrphanBillingLine."Document No." := TenantNextNo;
        OrphanBillingLine."Document Line No." := 10000;
        OrphanBillingLine.Insert(false);

        // [WHEN] The test bills its own vendor contract and posts the purchase invoice
        DocumentNo := CreateUnpostedVendorBillingInvoice();
        RequestJson := DocumentsRequest('Vendor', 'Invoice', DocumentNo);
        SetEntryVendorInvoiceNo(RequestJson, 'XV132-' + DocumentNo);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", RequestJson);

        // [THEN] The test's invoice has its own number, posts, and the leftover row is untouched
        Assert.AreNotEqual(TenantNextNo, DocumentNo, 'The billing invoice must not reuse a number a leftover row can carry.');
        Assert.AreEqual(1, TestLibrary.ReadInteger(ResponseJson, 'postedCount'), TestLibrary.AsText(ResponseJson));
        TestLibrary.ReadArray(ResponseJson, 'documents').Get(0, DocumentToken);
        PostedNo := CopyStr(TestLibrary.ReadText(DocumentToken.AsObject(), 'postedDocumentNo'), 1, MaxStrLen(PostedNo));
        Assert.IsTrue(PurchInvHeader.Get(PostedNo), 'The posted purchase invoice must exist.');
        Assert.IsTrue(OrphanBillingLine.Get(OrphanBillingLine."Entry No."), 'The leftover Billing Line must not be archived with the test invoice.');
        Assert.AreEqual(TenantNextNo, OrphanBillingLine."Document No.", 'The leftover Billing Line must stay unchanged.');
    end;

    [Test]
    [HandlerFunctions('BillingMessageHandler')]
    procedure Scenario_AC01_PostDocuments_TopLevelVendorInvoiceNo_PostsSingleVendorInvoice()
    var
        PurchInvHeader: Record "Purch. Inv. Header";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        DocumentToken: JsonToken;
        DocumentNo: Code[20];
        VendorInvoiceNo: Text;
    begin
        // Issue #52, AC01 edge case: one purchase document and a single top-level vendorInvoiceNo | Time: WorkDate() | Risk: None
        // [GIVEN] An unposted purchase invoice from a billing run
        DocumentNo := CreateUnpostedVendorBillingInvoice();
        VendorInvoiceNo := 'XVTOP-' + DocumentNo;

        // [WHEN] The request sends vendorInvoiceNo once, at the top level
        RequestJson := DocumentsRequest('Vendor', 'Invoice', DocumentNo);
        RequestJson.Add('vendorInvoiceNo', VendorInvoiceNo);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", RequestJson);

        // [THEN] The invoice is posted with that number
        TestLibrary.ReadArray(ResponseJson, 'documents').Get(0, DocumentToken);
        Assert.IsTrue(PurchInvHeader.Get(CopyStr(TestLibrary.ReadText(DocumentToken.AsObject(), 'postedDocumentNo'), 1, 20)), TestLibrary.AsText(ResponseJson));
        Assert.AreEqual(VendorInvoiceNo, PurchInvHeader."Vendor Invoice No.", 'The top-level vendorInvoiceNo must be used.');
    end;

    [Test]
    [HandlerFunctions('BillingMessageHandler')]
    procedure Scenario_AC02_PostDocuments_VendorWithoutVendorInvoiceNo_IsRefused()
    var
        PurchaseHeader: Record "Purchase Header";
        ResponseJson: JsonObject;
        DocumentNo: Code[20];
    begin
        // Issue #52, AC02 refusal | Time: WorkDate() | Risk: None
        // [GIVEN] An unposted purchase invoice from a billing run, with a blank Vendor Invoice No.
        DocumentNo := CreateUnpostedVendorBillingInvoice();
        PurchaseHeader.Get(PurchaseHeader."Document Type"::Invoice, DocumentNo);
        Assert.AreEqual('', PurchaseHeader."Vendor Invoice No.", 'The fixture must start without a vendor invoice number.');

        // [WHEN] Subscription.Billing.PostDocuments is called without vendorInvoiceNo
        GlobalLanguage(1033);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", DocumentsRequest('Vendor', 'Invoice', DocumentNo));

        // [THEN] It is refused with a named error and nextStep, the document number is not used as the vendor's number, and nothing is posted
        Assert.AreEqual('Error', TestLibrary.ReadText(ResponseJson, 'status'), TestLibrary.AsText(ResponseJson));
        Assert.AreEqual('vendorInvoiceNo', TestLibrary.ReadText(ResponseJson, 'parameter'), 'The refusal must name vendorInvoiceNo.');
        Assert.IsTrue(TestLibrary.ReadText(ResponseJson, 'error').Contains('no vendor document number'), TestLibrary.AsText(ResponseJson));
        Assert.IsTrue(TestLibrary.ReadText(ResponseJson, 'nextStep').Contains('vendorInvoiceNo'), 'nextStep must say what to send.');
        PurchaseHeader.Get(PurchaseHeader."Document Type"::Invoice, DocumentNo);
        Assert.AreEqual('', PurchaseHeader."Vendor Invoice No.", 'Vendor Invoice No. must not be invented from the document number.');
    end;

    [Test]
    [HandlerFunctions('BillingMessageHandler')]
    procedure Scenario_AC02_PostDocuments_VendorWithoutVendorInvoiceNo_IsRefusedInIcelandic()
    var
        PurchaseHeader: Record "Purchase Header";
        ResponseJson: JsonObject;
        DocumentNo: Code[20];
        ErrorText: Text;
    begin
        // Issue #52, AC02 lcid 1039 | Time: WorkDate() | Risk: None
        // [GIVEN] An unposted purchase invoice from a billing run, with a blank Vendor Invoice No.
        DocumentNo := CreateUnpostedVendorBillingInvoice();

        // [WHEN] Subscription.Billing.PostDocuments is called without vendorInvoiceNo in Icelandic
        GlobalLanguage(1039);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", DocumentsRequest('Vendor', 'Invoice', DocumentNo));
        ErrorText := TestLibrary.ReadText(ResponseJson, 'error');
        GlobalLanguage(1033);

        // [THEN] The refusal is Icelandic and the document stays open
        Assert.IsTrue(ErrorText.Contains(IcelandicVendorNoTok), 'The refusal must be Icelandic in lcid 1039: ' + ErrorText);
        Assert.IsTrue(PurchaseHeader.Get(PurchaseHeader."Document Type"::Invoice, DocumentNo), 'The purchase invoice must stay unposted.');
    end;

    [Test]
    [HandlerFunctions('BillingMessageHandler')]
    procedure Scenario_AC02_PostDocuments_VendorInvoiceNoOnCustomerEntry_IsRefused()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        BillingTemplate: Record "Billing Template";
        SalesHeader: Record "Sales Header";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        DocumentToken: JsonToken;
        DocumentNo: Code[20];
    begin
        // Issue #52, AC02 edge case | Time: WorkDate() | Risk: None
        // [GIVEN] An unposted sales invoice created by a billing run
        TestLibrary.AllowPostingOnWorkDate();
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Customer, CustomerContract."No.");
        TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.CreateProposal", TemplateRequest(BillingTemplate.Code));
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", TemplateRequest(BillingTemplate.Code));
        TestLibrary.ReadArray(ResponseJson, 'documents').Get(0, DocumentToken);
        DocumentNo := CopyStr(TestLibrary.ReadText(DocumentToken.AsObject(), 'documentNo'), 1, MaxStrLen(DocumentNo));

        // [WHEN] The customer entry carries vendorInvoiceNo
        RequestJson := DocumentsRequest('Customer', 'Invoice', DocumentNo);
        SetEntryVendorInvoiceNo(RequestJson, 'XV-NOT-FOR-SALES');
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", RequestJson);

        // [THEN] The call is refused and the sales invoice stays unposted
        TestLibrary.AssertRefusal(ResponseJson, 'ConflictingIdentifiers', StrSubstNo(ExpectedText(VendorInvoiceOnCustomerEnLbl, VendorInvoiceOnCustomerIsLbl), DocumentNo));
        Assert.IsTrue(SalesHeader.Get(SalesHeader."Document Type"::Invoice, DocumentNo), 'The sales invoice must stay unposted.');
    end;

    [Test]
    [HandlerFunctions('BillingMessageHandler')]
    procedure UsedVendorInvoiceNo_MarksMicrosoftText_EN()
    begin
        AssertUsedVendorInvoiceNo(1033, 'Message from Microsoft: ''');
    end;

    [Test]
    [HandlerFunctions('BillingMessageHandler')]
    procedure UsedVendorInvoiceNo_MarksMicrosoftText_IS()
    begin
        AssertUsedVendorInvoiceNo(1039, 'Skilaboð frá Microsoft: ''');
    end;

    local procedure AssertUsedVendorInvoiceNo(LanguageId: Integer; Marker: Text)
    var
        PurchaseHeader: Record "Purchase Header";
        VendorLedgerEntry: Record "Vendor Ledger Entry";
        Document: JsonObject;
        Documents: JsonArray;
        Request: JsonObject;
        Response: JsonObject;
        DocumentNo: Code[20];
        EntryNo: Integer;
        PreviousLanguage: Integer;
    begin
        // Story #217, AC2 | Time: WorkDate from the billing fixture | Risk: Microsoft duplicate-number posting check.
        // [GIVEN] A billing purchase invoice and a posted vendor entry that already carries the number (#217).
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        DocumentNo := CreateUnpostedVendorBillingInvoice();
        GlobalLanguage(LanguageId);
        PurchaseHeader.Get(PurchaseHeader."Document Type"::Invoice, DocumentNo);
        if VendorLedgerEntry.FindLast() then
            EntryNo := VendorLedgerEntry."Entry No.";
        VendorLedgerEntry.Init();
        VendorLedgerEntry."Entry No." := EntryNo + 1;
        VendorLedgerEntry."Vendor No." := PurchaseHeader."Pay-to Vendor No.";
        VendorLedgerEntry."Document Type" := VendorLedgerEntry."Document Type"::Invoice;
        VendorLedgerEntry."Document Date" := PurchaseHeader."Document Date";
        VendorLedgerEntry."External Document No." := 'X217USED';
        VendorLedgerEntry.Insert(false);
        Document.Add('partner', 'Vendor');
        Document.Add('documentType', 'Invoice');
        Document.Add('documentNo', DocumentNo);
        Document.Add('vendorInvoiceNo', 'X217USED');
        Documents.Add(Document);
        Request.Add('documents', Documents);

        // [WHEN] The invoice is posted with the used number.
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", Request);

        // [THEN] The refusal is an app sentence followed by the marked Microsoft text.
        Assert.AreEqual('Error', TestLibrary.ReadText(Response, 'status'), TestLibrary.AsText(Response));
        Assert.AreEqual('BusinessCentralError', TestLibrary.ReadText(Response, 'code'), TestLibrary.AsText(Response));
        Assert.IsTrue(TestLibrary.AsText(Response).Contains(Marker), TestLibrary.AsText(Response));
        Assert.IsTrue(TestLibrary.ReadText(Response, 'error').Contains('X217USED'), TestLibrary.AsText(Response));
        Assert.AreEqual(0, TestLibrary.ReadInteger(Response, 'postedCount'), TestLibrary.AsText(Response));
        Assert.AreEqual(1, TestLibrary.ReadArray(Response, 'failedDocuments').Count(), TestLibrary.AsText(Response));
        Assert.IsTrue(PurchaseHeader.Get(PurchaseHeader."Document Type"::Invoice, DocumentNo), 'The duplicate vendor invoice must remain open.');
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure CreateUnpostedVendorBillingInvoice() DocumentNo: Code[20]
    var
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        BillingTemplate: Record "Billing Template";
        PurchaseHeader: Record "Purchase Header";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        DocumentToken: JsonToken;
    begin
        TestLibrary.AllowPostingOnWorkDate();
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.CreateBillableVendorContract(VendorContract, SubscriptionHeader);
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Vendor, VendorContract."No.");
        TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.CreateProposal", TemplateRequest(BillingTemplate.Code));
        RequestJson := TemplateRequest(BillingTemplate.Code);
        RequestJson.Add('postDocuments', true);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", RequestJson);
        Assert.AreNotEqual(0, TestLibrary.ReadArray(ResponseJson, 'documents').Count(), TestLibrary.AsText(ResponseJson));
        TestLibrary.ReadArray(ResponseJson, 'documents').Get(0, DocumentToken);
        DocumentNo := CopyStr(TestLibrary.ReadText(DocumentToken.AsObject(), 'documentNo'), 1, MaxStrLen(DocumentNo));
        Assert.IsTrue(PurchaseHeader.Get(PurchaseHeader."Document Type"::Invoice, DocumentNo), 'The purchase invoice must still be open.');
    end;

    local procedure SetEntryVendorInvoiceNo(var RequestJson: JsonObject; VendorInvoiceNo: Text)
    var
        Token: JsonToken;
        EntryToken: JsonToken;
    begin
        RequestJson.Get('documents', Token);
        Token.AsArray().Get(0, EntryToken);
        EntryToken.AsObject().Add('vendorInvoiceNo', VendorInvoiceNo);
    end;

    local procedure TemplateRequest(TemplateCode: Text) RequestJson: JsonObject
    begin
        RequestJson.Add('billingTemplateCode', TemplateCode);
    end;

    local procedure DocumentsRequest(Partner: Text; DocumentType: Text; DocumentNo: Code[20]) RequestJson: JsonObject
    var
        Documents: JsonArray;
        DocumentJson: JsonObject;
    begin
        DocumentJson.Add('partner', Partner);
        DocumentJson.Add('documentType', DocumentType);
        DocumentJson.Add('documentNo', DocumentNo);
        Documents.Add(DocumentJson);
        RequestJson.Add('documents', Documents);
    end;

    [MessageHandler]
    procedure BillingMessageHandler(Message: Text[1024])
    begin
        // Microsoft reports the documents it created, and posting may report the posted number.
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
