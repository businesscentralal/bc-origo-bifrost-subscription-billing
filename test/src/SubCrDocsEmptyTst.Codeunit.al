namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Purchases.Document;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Document;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Issue #221: Subscription.Billing.CreateDocuments says that nothing was created when a run fails without a document,
/// and names the blocked customer or vendor in the next step. With documents left, the earlier answer stays.
/// </summary>
codeunit 95747 "Sub CrDocs Empty Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PermissionsMock: Codeunit "Permissions Mock";
        TestLib: Codeunit "Sub Test Lib ori";
        TestLibrary: Codeunit "Sub Test Library ori";
        NothingCreatedEnTok: Label 'No document was created and the proposal is unchanged. Message from Microsoft: ''', Locked = true;
        NothingCreatedIsTok: Label 'Ekkert skjal var búið til og tillagan er óbreytt. Skilaboð frá Microsoft: ''', Locked = true;
        SomeCreatedEnTok: Label 'The billing run failed after Business Central had already created the documents listed in ''documents''.', Locked = true;
        SomeCreatedIsTok: Label 'Reikningskeyrslan mistókst eftir að Business Central hafði þegar búið til skjölin sem talin eru upp í ''documents''.', Locked = true;
        CustomerStepEnTok: Label 'Customer %1 is blocked. Remove the block, then send the same request again.', Locked = true;
        CustomerStepIsTok: Label 'Viðskiptamaður %1 er lokaður. Fjarlægðu lokunina og sendu svo sömu beiðni aftur.', Locked = true;
        VendorStepEnTok: Label 'Vendor %1 is blocked. Remove the block, then send the same request again.', Locked = true;
        VendorStepIsTok: Label 'Lánardrottinn %1 er lokaður. Fjarlægðu lokunina og sendu svo sömu beiðni aftur.', Locked = true;
        GeneralStepEnTok: Label 'Correct what the message from Microsoft names, then send the same request again.', Locked = true;
        GeneralStepIsTok: Label 'Leiðréttu það sem skilaboðin frá Microsoft nefna og sendu svo sömu beiðni aftur.', Locked = true;
        ReviewStepEnTok: Label 'Review the named document and the underlying Business Central error before retrying. Documents listed in the response still exist.', Locked = true;
        ReviewStepIsTok: Label 'Yfirfarðu tilgreint skjal og undirliggjandi villu Business Central áður en þú reynir aftur. Skjöl sem talin eru upp í svarinu eru enn til.', Locked = true;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_221AC1_BlockedCustomer_NothingCreated_ThenResent_EN()
    begin
        AssertBlockedCustomer(1033, NothingCreatedEnTok, CustomerStepEnTok);
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_221AC1_BlockedCustomer_NothingCreated_ThenResent_IS()
    begin
        AssertBlockedCustomer(1039, NothingCreatedIsTok, CustomerStepIsTok);
    end;

    [Test]
    procedure Scenario_221AC2_SecondDocumentFails_KeepsTextAndList_EN()
    begin
        AssertSecondDocumentFails(1033, SomeCreatedEnTok, ReviewStepEnTok);
    end;

    [Test]
    procedure Scenario_221AC2_SecondDocumentFails_KeepsTextAndList_IS()
    begin
        AssertSecondDocumentFails(1039, SomeCreatedIsTok, ReviewStepIsTok);
    end;

    [Test]
    procedure Scenario_221AC1_InvoiceBlock_IsNamedOnAnInvoice()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        Response: JsonObject;
    begin
        // [GIVEN] A pending invoice for a customer blocked with Invoice
        CreateCustomerProposal(BillingTemplate, CustomerContract);
        BlockCustomer(CustomerContract."Sell-to Customer No.", Enum::"Customer Blocked"::Invoice);

        // [WHEN] The documents are created [THEN] The customer is named
        Response := CreateDocuments(BillingTemplate.Code, 1033);
        AssertNothingCreated(Response, BillingTemplate.Code, 1, NothingCreatedEnTok, StrSubstNo(CustomerStepEnTok, CustomerContract."Sell-to Customer No."));
    end;

    [Test]
    procedure Scenario_221AC1_InvoiceBlock_IsNotNamedOnACreditMemo()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        BillingLine: Record "Billing Line";
        Response: JsonObject;
    begin
        // [GIVEN] A customer blocked with Invoice, a negative pending total, and another cause that stops the run
        CreateCustomerProposal(BillingTemplate, CustomerContract);
        BlockCustomer(CustomerContract."Sell-to Customer No.", Enum::"Customer Blocked"::Invoice);
        FindPendingLine(BillingLine, BillingTemplate.Code);
        BillingLine.Amount := -Abs(BillingLine.Amount) - 1;
        BillingLine.Modify(false);
        RequireUpdate(BillingTemplate.Code);

        // [WHEN] The documents are created [THEN] The block does not stop a credit memo, so the general step is given
        Response := CreateDocuments(BillingTemplate.Code, 1033);
        AssertNothingCreated(Response, BillingTemplate.Code, 1, NothingCreatedEnTok, GeneralStepEnTok);
    end;

    [Test]
    procedure Scenario_221AC1_VendorBlockedAll_IsNamed()
    var
        BillingTemplate: Record "Billing Template";
        VendorContract: Record "Vendor Subscription Contract";
        PurchaseHeader: Record "Purchase Header";
        Response: JsonObject;
    begin
        // [GIVEN] A pending purchase invoice for a vendor blocked with All
        CreateVendorProposal(BillingTemplate, VendorContract);
        BlockVendor(VendorContract."Buy-from Vendor No.", Enum::"Vendor Blocked"::All);

        // [WHEN] The documents are created in Icelandic [THEN] The vendor is named and no purchase document exists
        Response := CreateDocuments(BillingTemplate.Code, 1039);
        AssertNothingCreated(Response, BillingTemplate.Code, 1, NothingCreatedIsTok, StrSubstNo(VendorStepIsTok, VendorContract."Buy-from Vendor No."));
        PurchaseHeader.SetRange("Buy-from Vendor No.", VendorContract."Buy-from Vendor No.");
        Assert.RecordIsEmpty(PurchaseHeader);
    end;

    [Test]
    procedure Scenario_221AC1_VendorBlockedPayment_IsNotNamed()
    var
        BillingTemplate: Record "Billing Template";
        VendorContract: Record "Vendor Subscription Contract";
        Response: JsonObject;
    begin
        // [GIVEN] A vendor blocked with Payment, and another cause that stops the run
        CreateVendorProposal(BillingTemplate, VendorContract);
        BlockVendor(VendorContract."Buy-from Vendor No.", Enum::"Vendor Blocked"::Payment);
        RequireUpdate(BillingTemplate.Code);

        // [WHEN] The documents are created [THEN] The general step is given
        Response := CreateDocuments(BillingTemplate.Code, 1033);
        AssertNothingCreated(Response, BillingTemplate.Code, 1, NothingCreatedEnTok, GeneralStepEnTok);
    end;

    [Test]
    procedure Scenario_221AC1_PrivacyBlocked_GetsTheGeneralStep()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        Customer: Record Customer;
        Response: JsonObject;
    begin
        // [GIVEN] A customer that is privacy blocked and also blocked with All
        CreateCustomerProposal(BillingTemplate, CustomerContract);
        Customer.Get(CustomerContract."Sell-to Customer No.");
        Customer."Privacy Blocked" := true;
        Customer.Blocked := Customer.Blocked::All;
        Customer.Modify(false);

        // [WHEN] The documents are created [THEN] No text advises removing the block
        Response := CreateDocuments(BillingTemplate.Code, 1033);
        AssertNothingCreated(Response, BillingTemplate.Code, 1, NothingCreatedEnTok, GeneralStepEnTok);
    end;

    [Test]
    procedure Scenario_221AC1_OtherCause_GetsTheGeneralStep()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        Response: JsonObject;
    begin
        // [GIVEN] No block, and a proposal line that must be updated first
        CreateCustomerProposal(BillingTemplate, CustomerContract);
        RequireUpdate(BillingTemplate.Code);

        // [WHEN] The documents are created in Icelandic [THEN] The general step is given
        Response := CreateDocuments(BillingTemplate.Code, 1039);
        AssertNothingCreated(Response, BillingTemplate.Code, 1, NothingCreatedIsTok, GeneralStepIsTok);
    end;

    [Test]
    procedure Scenario_221AC1_CallerWithoutCustomerRead_GetsTheGeneralStep()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        Customer: Record Customer;
        Request: JsonObject;
        Response: JsonObject;
        CanReadCustomer: Boolean;
    begin
        // [GIVEN] A blocked customer, and a caller with Microsoft's billing role, which has no right to Customer
        CreateCustomerProposal(BillingTemplate, CustomerContract);
        BlockCustomer(CustomerContract."Sell-to Customer No.", Enum::"Customer Blocked"::All);
        Request.Add('billingTemplateCode', BillingTemplate.Code);
        Assert.IsTrue(PermissionsMock.IsStarted(), 'Permission mocking must be enabled.');
        Commit();

        // [WHEN] The caller creates the documents
        LowerPermissions.SetExactPermissionSet('BIFROST Full ori');
        LowerPermissions.AddPermissionSet('Sub. Billing Admin');
        LowerPermissions.AddPermissionSet('Sub CrDocs Empty ori');
        CanReadCustomer := Customer.ReadPermission();
        Response := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", '', Request, false, 1033);
        LowerPermissions.SetOutsideO365Scope();

        // [THEN] The answer carries Microsoft's text on the missing right and does not name the block
        Assert.IsFalse(CanReadCustomer, 'The caller must not be able to read Customer.');
        AssertNothingCreated(Response, BillingTemplate.Code, 1, NothingCreatedEnTok, GeneralStepEnTok);
        Assert.IsTrue(TestLibrary.ReadText(Response, 'error').Contains('TableData '), TestLibrary.AsText(Response));
    end;

    [Test]
    procedure Scenario_221AC1_CustomerOrder_FollowsTheGrouping()
    var
        BillingTemplate: Record "Billing Template";
        FirstContract: Record "Customer Subscription Contract";
        SecondContract: Record "Customer Subscription Contract";
        LowCustomerNo: Code[20];
        HighCustomerNo: Code[20];
    begin
        // [GIVEN] Two contracts, both partners blocked; the first contract bills the customer with the higher number
        CreateTwoContractProposal(BillingTemplate, FirstContract, SecondContract);
        LowCustomerNo := FirstContract."Sell-to Customer No.";
        HighCustomerNo := SecondContract."Sell-to Customer No.";
        Assert.IsTrue(LowCustomerNo < HighCustomerNo, 'The fixture needs ascending customer numbers.');
        Assert.IsTrue(FirstContract."No." < SecondContract."No.", 'The fixture needs ascending contract numbers.');
        SetPartners(FirstContract, HighCustomerNo, HighCustomerNo);
        SetPartners(SecondContract, LowCustomerNo, LowCustomerNo);
        BlockCustomer(LowCustomerNo, Enum::"Customer Blocked"::All);
        BlockCustomer(HighCustomerNo, Enum::"Customer Blocked"::All);

        // [THEN] Per contract the first contract decides, per customer the lowest bill-to number
        AssertNextStep(BillingTemplate.Code, '', StrSubstNo(CustomerStepEnTok, HighCustomerNo));
        AssertNextStep(BillingTemplate.Code, 'customer', StrSubstNo(CustomerStepEnTok, LowCustomerNo));

        // [THEN] The sell-to customer of the contract is checked per contract only
        BlockCustomer(LowCustomerNo, Enum::"Customer Blocked"::" ");
        SetPartners(FirstContract, HighCustomerNo, LowCustomerNo);
        AssertNextStep(BillingTemplate.Code, 'Contract', StrSubstNo(CustomerStepEnTok, HighCustomerNo));
        AssertNextStep(BillingTemplate.Code, 'Customer', GeneralStepEnTok);

        // [THEN] A customer that does not exist decides for the general step, also before a blocked one
        SetPartners(FirstContract, 'X221-NONE', HighCustomerNo);
        AssertNextStep(BillingTemplate.Code, '', GeneralStepEnTok);
    end;

    [Test]
    procedure Scenario_221AC1_CustomerGrouping_UsesTheTotalOfTheDocument()
    var
        BillingTemplate: Record "Billing Template";
        FirstContract: Record "Customer Subscription Contract";
        SecondContract: Record "Customer Subscription Contract";
        CustomerNo: Code[20];
    begin
        // [GIVEN] One bill-to customer blocked with Invoice, a small invoice contract and a larger negative contract
        CreateTwoContractProposal(BillingTemplate, FirstContract, SecondContract);
        CustomerNo := FirstContract."Bill-to Customer No.";
        SetPartners(SecondContract, SecondContract."Sell-to Customer No.", CustomerNo);
        BlockCustomer(CustomerNo, Enum::"Customer Blocked"::Invoice);
        SetPendingAmount(BillingTemplate.Code, FirstContract."No.", 10);
        SetPendingAmount(BillingTemplate.Code, SecondContract."No.", -30);

        // [THEN] Per contract the first is an invoice; per customer the total is a credit memo, which Invoice does not stop
        AssertNextStep(BillingTemplate.Code, 'Contract', StrSubstNo(CustomerStepEnTok, CustomerNo));
        AssertNextStep(BillingTemplate.Code, 'Customer', GeneralStepEnTok);

        // [THEN] A total of zero is an invoice, as Microsoft decides it
        SetPendingAmount(BillingTemplate.Code, SecondContract."No.", -10);
        AssertNextStep(BillingTemplate.Code, 'Customer', StrSubstNo(CustomerStepEnTok, CustomerNo));
    end;

    [Test]
    procedure Scenario_221AC1_VendorOrder_PayToBeforeBuyFrom()
    var
        BillingTemplate: Record "Billing Template";
        VendorContract: Record "Vendor Subscription Contract";
        PayToVendor: Record Vendor;
    begin
        // [GIVEN] A contract with a blocked buy-from vendor and another blocked pay-to vendor
        CreateVendorProposal(BillingTemplate, VendorContract);
        TestLibrary.CreateVendor(PayToVendor);
        VendorContract."Pay-to Vendor No." := PayToVendor."No.";
        VendorContract.Modify(false);
        BlockVendor(VendorContract."Buy-from Vendor No.", Enum::"Vendor Blocked"::All);
        BlockVendor(PayToVendor."No.", Enum::"Vendor Blocked"::All);

        // [THEN] The pay-to vendor decides; without its block the buy-from vendor does
        AssertNextStep(BillingTemplate.Code, '', StrSubstNo(VendorStepEnTok, PayToVendor."No."));
        BlockVendor(PayToVendor."No.", Enum::"Vendor Blocked"::" ");
        AssertNextStep(BillingTemplate.Code, '', StrSubstNo(VendorStepEnTok, VendorContract."Buy-from Vendor No."));

        // [THEN] A privacy blocked pay-to vendor gets the general step
        PayToVendor.Get(PayToVendor."No.");
        PayToVendor."Privacy Blocked" := true;
        PayToVendor.Modify(false);
        AssertNextStep(BillingTemplate.Code, '', GeneralStepEnTok);
    end;

    [Test]
    procedure Scenario_221AC1_HelpDescribesBothCases()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        ContractText: Text;
    begin
        // [WHEN] The contract of the type is read [THEN] It lists both failures and describes rolledBack
        ContractMgt.GetContract(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", Contract);
        ContractText := TestLibrary.AsText(Contract);
        Assert.IsTrue(ContractText.Contains('No document was created and the proposal is unchanged.'), ContractText);
        Assert.IsTrue(ContractText.Contains('The billing run failed after Business Central had already created the documents'), ContractText);
        Assert.IsTrue(ContractText.Contains('True when no document was created'), ContractText);
        Assert.IsTrue(ContractText.Contains('Business Central may already have saved some documents; the documents list and rolledBack say what remains.'), ContractText);
        Assert.IsFalse(ContractText.Contains('commits each document'), ContractText);
    end;

    local procedure AssertBlockedCustomer(LanguageId: Integer; ExpectedPrefix: Text; ExpectedStep: Text)
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        SalesHeader: Record "Sales Header";
        TempBefore: Record "Billing Line" temporary;
        Response: JsonObject;
    begin
        // Issue #221, AC1 and AC3 | Time: WorkDate() | Risk: None
        // [GIVEN] A pending proposal for a customer blocked with All
        CreateCustomerProposal(BillingTemplate, CustomerContract);
        BlockCustomer(CustomerContract."Sell-to Customer No.", Enum::"Customer Blocked"::All);
        Snapshot(BillingTemplate.Code, TempBefore);

        // [WHEN] The documents are created, without postDocuments
        Response := CreateDocuments(BillingTemplate.Code, LanguageId);

        // [THEN] The answer says that nothing was created and names the customer, which is true
        AssertNothingCreated(Response, BillingTemplate.Code, TempBefore.Count(), ExpectedPrefix, StrSubstNo(ExpectedStep, CustomerContract."Sell-to Customer No."));
        SalesHeader.SetRange("Sell-to Customer No.", CustomerContract."Sell-to Customer No.");
        Assert.RecordIsEmpty(SalesHeader);
        AssertProposalUnchanged(BillingTemplate.Code, TempBefore);

        // [WHEN] The block is removed and the same request is sent again [THEN] One invoice is created
        BlockCustomer(CustomerContract."Sell-to Customer No.", Enum::"Customer Blocked"::" ");
        Response := CreateDocuments(BillingTemplate.Code, LanguageId);
        TestLib.AssertSuccess(Response);
        Assert.AreEqual(1, TestLibrary.ReadInteger(Response, 'documentCount'), TestLibrary.AsText(Response));
        Assert.IsFalse(Response.Contains('rolledBack'), TestLibrary.AsText(Response));
        Assert.RecordCount(SalesHeader, 1);
    end;

    local procedure AssertSecondDocumentFails(LanguageId: Integer; ExpectedText: Text; ExpectedStep: Text)
    var
        BillingTemplate: Record "Billing Template";
        FirstContract: Record "Customer Subscription Contract";
        SecondContract: Record "Customer Subscription Contract";
        SalesHeader: Record "Sales Header";
        BillingLine: Record "Billing Line";
        Request: JsonObject;
        Response: JsonObject;
        Document: JsonToken;
    begin
        // Issue #221, AC2 and AC3 | Time: WorkDate() | Risk: None
        // [GIVEN] Two contracts under one template, the customer of the second one blocked
        CreateTwoContractProposal(BillingTemplate, FirstContract, SecondContract);
        BlockCustomer(SecondContract."Sell-to Customer No.", Enum::"Customer Blocked"::All);

        // [WHEN] The documents are created with postDocuments false
        Request.Add('billingTemplateCode', BillingTemplate.Code);
        Request.Add('postDocuments', false);
        Response := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", '', Request, false, LanguageId);

        // [THEN] The earlier text, next step and list stay, and the listed document exists
        Assert.AreEqual('Error', TestLibrary.ReadText(Response, 'status'), TestLibrary.AsText(Response));
        Assert.AreEqual('BusinessCentralError', TestLibrary.ReadText(Response, 'code'), TestLibrary.AsText(Response));
        Assert.IsTrue(TestLibrary.ReadText(Response, 'error').StartsWith(ExpectedText), TestLibrary.AsText(Response));
        Assert.AreEqual(ExpectedStep, TestLibrary.ReadText(Response, 'nextStep'), TestLibrary.AsText(Response));
        Assert.IsFalse(TestLib.GetBoolean(Response, 'rolledBack'), TestLibrary.AsText(Response));
        Assert.AreEqual(1, TestLibrary.ReadInteger(Response, 'documentCount'), TestLibrary.AsText(Response));
        Assert.AreEqual(1, TestLibrary.ReadArray(Response, 'documents').Count(), TestLibrary.AsText(Response));
        TestLibrary.ReadArray(Response, 'documents').Get(0, Document);
        Assert.AreEqual(FirstContract."No.", TestLibrary.ReadText(Document.AsObject(), 'contractNo'), TestLibrary.AsText(Response));
        SalesHeader.Get(SalesHeader."Document Type"::Invoice, CopyStr(TestLibrary.ReadText(Document.AsObject(), 'documentNo'), 1, 20));
        Assert.AreEqual(FirstContract."Sell-to Customer No.", SalesHeader."Sell-to Customer No.", 'The listed invoice must be that of the first contract.');

        // [THEN] The second contract has no document and is still pending
        SalesHeader.Reset();
        SalesHeader.SetRange("Sell-to Customer No.", SecondContract."Sell-to Customer No.");
        Assert.RecordIsEmpty(SalesHeader);
        FindPendingLine(BillingLine, BillingTemplate.Code);
        Assert.RecordCount(BillingLine, 1);
        Assert.AreEqual(SecondContract."No.", BillingLine."Subscription Contract No.", 'Only the second contract may be pending.');
    end;

    local procedure AssertNothingCreated(Response: JsonObject; TemplateCode: Code[20]; LineCount: Integer; ExpectedPrefix: Text; ExpectedStep: Text)
    var
        ErrorText: Text;
    begin
        ErrorText := TestLibrary.ReadText(Response, 'error');
        Assert.AreEqual('Error', TestLibrary.ReadText(Response, 'status'), TestLibrary.AsText(Response));
        Assert.AreEqual('BusinessCentralError', TestLibrary.ReadText(Response, 'code'), TestLibrary.AsText(Response));
        Assert.IsTrue(ErrorText.StartsWith(ExpectedPrefix), TestLibrary.AsText(Response));
        Assert.IsTrue(StrLen(ErrorText) > StrLen(ExpectedPrefix) + 1, 'The text of Microsoft must be quoted. ' + TestLibrary.AsText(Response));
        Assert.AreEqual(ExpectedStep, TestLibrary.ReadText(Response, 'nextStep'), TestLibrary.AsText(Response));
        Assert.AreEqual('billingTemplateCode', TestLibrary.ReadText(Response, 'parameter'), TestLibrary.AsText(Response));
        Assert.AreEqual(TemplateCode, TestLibrary.ReadText(Response, 'received'), TestLibrary.AsText(Response));
        Assert.AreEqual(LineCount, TestLibrary.ReadInteger(Response, 'billingLinesProcessed'), TestLibrary.AsText(Response));
        Assert.AreEqual(0, TestLibrary.ReadInteger(Response, 'documentCount'), TestLibrary.AsText(Response));
        Assert.AreEqual(0, TestLibrary.ReadArray(Response, 'documents').Count(), TestLibrary.AsText(Response));
        Assert.IsTrue(TestLib.GetBoolean(Response, 'rolledBack'), TestLibrary.AsText(Response));
    end;

    local procedure AssertNextStep(TemplateCode: Code[20]; GroupBy: Text; ExpectedStep: Text)
    var
        BilCrDocsImpl: Codeunit "Sub Bil CrDocs Impl ori";
        NextStep: Text;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        NextStep := BilCrDocsImpl.GetNothingCreatedNextStep(TemplateCode, GroupBy);
        GlobalLanguage(PreviousLanguage);
        Assert.AreEqual(ExpectedStep, NextStep, 'groupBy: ' + GroupBy);
    end;

    local procedure CreateDocuments(TemplateCode: Code[20]; LanguageId: Integer): JsonObject
    var
        Request: JsonObject;
    begin
        Request.Add('billingTemplateCode', TemplateCode);
        exit(TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", '', Request, false, LanguageId));
    end;

    local procedure CreateProposal(TemplateCode: Code[20])
    var
        Request: JsonObject;
    begin
        Request.Add('billingTemplateCode', TemplateCode);
        TestLib.AssertSuccess(TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.CreateProposal", Request));
    end;

    local procedure CreateCustomerProposal(var BillingTemplate: Record "Billing Template"; var CustomerContract: Record "Customer Subscription Contract")
    var
        SubscriptionHeader: Record "Subscription Header";
    begin
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Customer, CustomerContract."No.");
        CreateProposal(BillingTemplate.Code);
    end;

    local procedure CreateTwoContractProposal(var BillingTemplate: Record "Billing Template"; var FirstContract: Record "Customer Subscription Contract"; var SecondContract: Record "Customer Subscription Contract")
    var
        FilterContract: Record "Customer Subscription Contract";
        FirstSubscription: Record "Subscription Header";
        SecondSubscription: Record "Subscription Header";
        FilterStream: OutStream;
    begin
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.CreateBillableCustomerContract(FirstContract, FirstSubscription, 0D);
        TestLibrary.CreateBillableCustomerContract(SecondContract, SecondSubscription, 0D);
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Customer, FirstContract."No.");
        FilterContract.SetFilter("No.", '%1|%2', FirstContract."No.", SecondContract."No.");
        Clear(BillingTemplate.Filter);
        BillingTemplate.Filter.CreateOutStream(FilterStream, TextEncoding::UTF8);
        FilterStream.WriteText(FilterContract.GetView(false));
        BillingTemplate.Modify(false);
        CreateProposal(BillingTemplate.Code);
    end;

    local procedure CreateVendorProposal(var BillingTemplate: Record "Billing Template"; var VendorContract: Record "Vendor Subscription Contract")
    var
        SubscriptionHeader: Record "Subscription Header";
    begin
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.CreateBillableVendorContract(VendorContract, SubscriptionHeader);
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Vendor, VendorContract."No.");
        CreateProposal(BillingTemplate.Code);
    end;

    local procedure BlockCustomer(CustomerNo: Code[20]; CustomerBlocked: Enum "Customer Blocked")
    var
        Customer: Record Customer;
    begin
        Customer.Get(CustomerNo);
        Customer.Blocked := CustomerBlocked;
        Customer.Modify(false);
    end;

    local procedure BlockVendor(VendorNo: Code[20]; VendorBlocked: Enum "Vendor Blocked")
    var
        Vendor: Record Vendor;
    begin
        Vendor.Get(VendorNo);
        Vendor.Blocked := VendorBlocked;
        Vendor.Modify(false);
    end;

    local procedure SetPartners(var CustomerContract: Record "Customer Subscription Contract"; SellToCustomerNo: Code[20]; BillToCustomerNo: Code[20])
    begin
        CustomerContract."Sell-to Customer No." := SellToCustomerNo;
        CustomerContract."Bill-to Customer No." := BillToCustomerNo;
        CustomerContract.Modify(false);
    end;

    local procedure SetPendingAmount(TemplateCode: Code[20]; ContractNo: Code[20]; NewAmount: Decimal)
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetRange("Subscription Contract No.", ContractNo);
        FindPendingLine(BillingLine, TemplateCode);
        BillingLine.Amount := NewAmount;
        BillingLine.Modify(false);
    end;

    local procedure RequireUpdate(TemplateCode: Code[20])
    var
        BillingLine: Record "Billing Line";
    begin
        FindPendingLine(BillingLine, TemplateCode);
        BillingLine."Update Required" := true;
        BillingLine.Modify(false);
    end;

    local procedure FindPendingLine(var BillingLine: Record "Billing Line"; TemplateCode: Code[20])
    begin
        BillingLine.SetRange("Billing Template Code", TemplateCode);
        BillingLine.SetRange("Document Type", Enum::"Rec. Billing Document Type"::None);
        BillingLine.FindFirst();
    end;

    local procedure Snapshot(TemplateCode: Code[20]; var TempBefore: Record "Billing Line" temporary)
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetRange("Billing Template Code", TemplateCode);
        BillingLine.FindSet();
        repeat
            TempBefore := BillingLine;
            TempBefore.Insert(false);
        until BillingLine.Next() = 0;
    end;

    /// <summary>Compares every pending row; Billing Error Log Entry No. is left out, because Microsoft clears it at the start of a run.</summary>
    local procedure AssertProposalUnchanged(TemplateCode: Code[20]; var TempBefore: Record "Billing Line" temporary)
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetRange("Billing Template Code", TemplateCode);
        Assert.RecordCount(BillingLine, TempBefore.Count());
        TempBefore.FindSet();
        repeat
            BillingLine.Get(TempBefore."Entry No.");
            Assert.AreEqual(Enum::"Rec. Billing Document Type"::None, BillingLine."Document Type", 'The line must be on no document.');
            Assert.AreEqual('', BillingLine."Document No.", 'The line must name no document.');
            Assert.AreEqual(TempBefore."Billing from", BillingLine."Billing from", 'The period start must be unchanged.');
            Assert.AreEqual(TempBefore."Billing to", BillingLine."Billing to", 'The period end must be unchanged.');
            Assert.AreEqual(TempBefore.Amount, BillingLine.Amount, 'The amount must be unchanged.');
            Assert.AreEqual(TempBefore."Unit Price", BillingLine."Unit Price", 'The unit price must be unchanged.');
        until TempBefore.Next() = 0;
    end;

    /// <summary>Microsoft reports the finished run in a session with a user interface; only the successful resend reaches it.</summary>
    [MessageHandler]
    procedure DocumentsCreatedMessageHandler(Message: Text[1024])
    begin
        Assert.AreNotEqual('', Message, 'Microsoft must report the finished run.');
    end;
}
