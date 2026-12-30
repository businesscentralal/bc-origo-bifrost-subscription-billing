namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Foundation.PaymentTerms;
using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Document;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;
using System.Threading;

/// <summary>Issue #210: the events Contract Invoice Created and Contract Billing Finished.</summary>
codeunit 95756 "Sub Billing Events Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PermissionsMock: Codeunit "Permissions Mock";
        Listener: Codeunit "Sub Event Listener ori";
        TestLib: Codeunit "Sub Test Lib ori";
        TestLibrary: Codeunit "Sub Test Library ori";
        InvoiceTok: Label 'Contract Invoice Created', Locked = true;
        FinishedTok: Label 'Contract Billing Finished', Locked = true;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_210AC2_OneInvoicePerContract_MessageType()
    var
        BillingTemplate: Record "Billing Template";
        FirstContract: Record "Customer Subscription Contract";
        SecondContract: Record "Customer Subscription Contract";
        Values: JsonObject;
        Index: Integer;
    begin
        // [GIVEN] Two contracts with a proposal, and a listener
        CreateProposalForTwo(BillingTemplate, FirstContract, SecondContract, false);
        Listen();

        // [WHEN] The documents are created by the message type
        AssertStatus(CreateDocuments(BillingTemplate.Code, 'Contract', false), 'Success');

        // [THEN] One event per invoice, with lines and total (AC3), and one for the run
        Assert.AreEqual(2, Listener.Count(InvoiceTok), 'One event per document.');
        Assert.AreEqual(1, Listener.Count(FinishedTok), 'One event for the run.');
        for Index := 1 to 2 do
            AssertInvoiceEvent(Index);
        Assert.AreNotEqual(Listener.DocumentNoOf(InvoiceTok, 1), Listener.DocumentNoOf(InvoiceTok, 2), 'Each document once.');
        Values := Listener.ValuesOf(InvoiceTok, 1);
        Assert.AreEqual('Invoice', Text_(Values, 'documentType'), 'documentType');
        Assert.AreEqual(FirstContract."No.", Text_(Values, 'contractNo'), 'contractNo');
        Assert.AreEqual(1, Array_(Values, 'contractNos').Count(), 'contractNos holds the single contract.');
        AssertFinished(2, 0, false);
        AssertDocumentNo(1, Listener.DocumentNoOf(InvoiceTok, 1));
        AssertDocumentNo(2, Listener.DocumentNoOf(InvoiceTok, 2));
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_210AC2_CollectiveInvoice_ListsEveryContract()
    var
        BillingTemplate: Record "Billing Template";
        FirstContract: Record "Customer Subscription Contract";
        SecondContract: Record "Customer Subscription Contract";
        Values: JsonObject;
        ContractNo: JsonToken;
    begin
        // [GIVEN] Two contracts of one customer
        CreateProposalForTwo(BillingTemplate, FirstContract, SecondContract, true);
        Listen();

        // [WHEN] One collective invoice is created
        AssertStatus(CreateDocuments(BillingTemplate.Code, 'Customer', false), 'Success');

        // [THEN] One invoice event without contractNo and with both contracts
        Assert.AreEqual(1, Listener.Count(InvoiceTok), 'One collective invoice.');
        AssertInvoiceEvent(1);
        Values := Listener.ValuesOf(InvoiceTok, 1);
        Assert.AreEqual('', Text_(Values, 'contractNo'), 'A collective invoice has no single contract.');
        Assert.AreEqual(2, Array_(Values, 'contractNos').Count(), 'Both contracts.');
        Array_(Values, 'contractNos').Get(0, ContractNo);
        Assert.AreEqual(FirstContract."No.", ContractNo.AsValue().AsText(), 'Sorted by number.');
        Array_(Values, 'contractNos').Get(1, ContractNo);
        Assert.AreEqual(SecondContract."No.", ContractNo.AsValue().AsText(), 'Sorted by number.');
        AssertFinished(1, 0, false);
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_210AC2_CreditMemo()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        BillingLine: Record "Billing Line";
    begin
        // [GIVEN] A proposal with a negative amount
        CreateProposalForOne(BillingTemplate, CustomerContract);
        BillingLine.SetRange("Billing Template Code", BillingTemplate.Code);
        BillingLine.FindFirst();
        BillingLine."Unit Price" := -BillingLine."Unit Price";
        BillingLine.Amount := -BillingLine.Amount;
        BillingLine.Modify(false);
        Listen();

        // [WHEN] The documents are created
        AssertStatus(CreateDocuments(BillingTemplate.Code, 'Contract', false), 'Success');

        // [THEN] The event names a credit memo and the run counts it
        Assert.AreEqual(1, Listener.Count(InvoiceTok), 'One event.');
        Assert.AreEqual('Credit Memo', Text_(Listener.ValuesOf(InvoiceTok, 1), 'documentType'), 'documentType');
        AssertInvoiceEvent(1);
        AssertFinished(0, 1, false);
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_210AC4_ContractCreateInvoice()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        Request: JsonObject;
    begin
        // [GIVEN] A billable contract
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        Listen();

        // [WHEN] Subscription.Contract.CreateInvoice bills it
        Request.Add('contractNo', CustomerContract."No.");
        AssertStatus(TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.CreateInvoice", Request), 'Success');

        // [THEN] Both events arrive
        Assert.AreEqual(1, Listener.Count(InvoiceTok), 'One event per document.');
        Assert.AreEqual(1, Listener.Count(FinishedTok), 'One event for the run.');
        Assert.AreEqual(CustomerContract."No.", Text_(Listener.ValuesOf(InvoiceTok, 1), 'contractNo'), 'contractNo');
        AssertInvoiceEvent(1);
    end;

    [Test]
    [HandlerFunctions('BillingDocsPageHandler,MessageHandler')]
    procedure Scenario_210AC4_RecurringBillingPage()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
    begin
        // [GIVEN] A proposal and a listener
        RemoveUnbilledLines();
        CreateProposalForOne(BillingTemplate, CustomerContract);
        Listen();

        // [WHEN] Create Documents is used on Microsoft's Recurring Billing page
        CreateFromPage(BillingTemplate.Code);

        // [THEN] Both events arrive
        Assert.AreEqual(1, Listener.Count(InvoiceTok), 'One event per document.');
        Assert.AreEqual(1, Listener.Count(FinishedTok), 'One event for the run.');
        AssertInvoiceEvent(1);
    end;

    [Test]
    procedure Scenario_210AC4_AutomatedBillingJobQueue()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        JobQueueEntry: Record "Job Queue Entry";
    begin
        // [GIVEN] A billable contract under a template
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Customer, CustomerContract."No.");
        ReachWorkDate(BillingTemplate);
        JobQueueEntry."Record ID to Process" := BillingTemplate.RecordId();
        Listen();
        Commit();

        // [WHEN] Microsoft's automation job runs
        Codeunit.Run(Codeunit::"Auto Contract Billing", JobQueueEntry);

        // [THEN] Both events arrive
        Assert.AreEqual(1, Listener.Count(InvoiceTok), 'One event per document.');
        Assert.AreEqual(1, Listener.Count(FinishedTok), 'One event for the run.');
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_210AC2_PostingRun_OneDocument()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
    begin
        TestLibrary.AllowPostingOnWorkDate();
        CreateProposalForOne(BillingTemplate, CustomerContract);
        Listen();

        AssertStatus(CreateDocuments(BillingTemplate.Code, 'Contract', true), 'Success');

        Assert.AreEqual(0, Listener.Count(InvoiceTok), 'A posting run reports no single document.');
        AssertFinished(1, 0, true);
    end;

    [Test]
    procedure Scenario_210AC2_PostingRun_SeveralDocuments()
    var
        BillingTemplate: Record "Billing Template";
        FirstContract: Record "Customer Subscription Contract";
        SecondContract: Record "Customer Subscription Contract";
    begin
        TestLibrary.AllowPostingOnWorkDate();
        CreateProposalForTwo(BillingTemplate, FirstContract, SecondContract, false);
        Listen();

        AssertStatus(CreateDocuments(BillingTemplate.Code, 'Contract', true), 'Success');

        Assert.AreEqual(0, Listener.Count(InvoiceTok), 'A posting run reports no single document.');
        AssertFinished(2, 0, true);
    end;

    [Test]
    procedure Scenario_210AC2_PostingFails_DocumentStays_RunReportedOnce()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        SalesHeader: Record "Sales Header";
    begin
        // [GIVEN] Creation works and Business Central's posting fails
        TestLibrary.AllowPostingOnWorkDate();
        CreateProposalForOne(BillingTemplate, CustomerContract);
        Listen();
        Listener.FailPosting();

        AssertStatus(CreateDocuments(BillingTemplate.Code, 'Contract', true), 'Error');

        SalesHeader.SetRange("Sell-to Customer No.", CustomerContract."Sell-to Customer No.");
        Assert.RecordCount(SalesHeader, 1);
        Assert.AreEqual(0, Listener.Count(InvoiceTok), 'No invoice event in a posting run.');
        Assert.AreEqual(1, Listener.Count(FinishedTok), 'The run is reported once.');
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_210AC5_FailedRun_NoEvent_NextRunReportsOnlyItsOwn()
    var
        BillingTemplate: Record "Billing Template";
        OtherTemplate: Record "Billing Template";
        FirstContract: Record "Customer Subscription Contract";
        SecondContract: Record "Customer Subscription Contract";
        OtherContract: Record "Customer Subscription Contract";
        Customer: Record Customer;
    begin
        // [GIVEN] The second of two contracts fails after the first document was created
        CreateProposalForTwo(BillingTemplate, FirstContract, SecondContract, false);
        Customer.Get(SecondContract."Sell-to Customer No.");
        Customer.Blocked := Customer.Blocked::All;
        Customer.Modify(false);
        Listen();

        // [WHEN] The run fails [THEN] No event
        AssertStatus(CreateDocuments(BillingTemplate.Code, 'Contract', false), 'Error');
        Assert.AreEqual(0, Listener.Total(), 'A failed run reports nothing.');

        // [WHEN] Another run succeeds [THEN] Only its own document is reported
        CreateProposalForOne(OtherTemplate, OtherContract);
        AssertStatus(CreateDocuments(OtherTemplate.Code, 'Contract', false), 'Success');
        Assert.AreEqual(1, Listener.Count(InvoiceTok), 'Only the second run.');
        Assert.AreEqual(OtherContract."No.", Text_(Listener.ValuesOf(InvoiceTok, 1), 'contractNo'), 'contractNo');
        AssertFinished(1, 0, false);
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_210AC5_PreviewsNothingCreatedAndVendorRun_NoEvent()
    var
        BillingTemplate: Record "Billing Template";
        EmptyTemplate: Record "Billing Template";
        VendorTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        Request: JsonObject;
    begin
        CreateProposalForOne(BillingTemplate, CustomerContract);
        TestLibrary.CreateBillingTemplate(EmptyTemplate, Enum::"Service Partner"::Customer, 'XNOCONTRACT');
        TestLibrary.CreateBillableVendorContract(VendorContract, SubscriptionHeader);
        TestLibrary.CreateBillingTemplate(VendorTemplate, Enum::"Service Partner"::Vendor, VendorContract."No.");
        CreateProposal(VendorTemplate.Code);
        Listen();

        Request.Add('billingTemplateCode', BillingTemplate.Code);
        AssertStatus(TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Billing.PreviewDocuments", '', Request, false, 1033), 'Success');
        Clear(Request);
        Request.Add('contractNo', CustomerContract."No.");
        TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Contract.PreviewInvoice", '', Request, false, 1033);
        AssertStatus(CreateDocuments(EmptyTemplate.Code, 'Contract', false), 'Success');
        AssertStatus(CreateDocuments(VendorTemplate.Code, 'Contract', false), 'Success');

        Assert.AreEqual(0, Listener.Total(), 'No event for a preview, an empty run or a vendor run.');
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_210AC6_FailingListener_MessageType_RunCompletes()
    var
        BillingTemplate: Record "Billing Template";
        FirstContract: Record "Customer Subscription Contract";
        SecondContract: Record "Customer Subscription Contract";
        Response: JsonObject;
    begin
        CreateProposalForTwo(BillingTemplate, FirstContract, SecondContract, false);
        Listen();
        Listener.FailOnEveryEvent('');

        Response := CreateDocuments(BillingTemplate.Code, 'Contract', false);

        AssertStatus(Response, 'Success');
        Assert.AreEqual(2, TestLibrary.ReadInteger(Response, 'documentCount'), TestLibrary.AsText(Response));
        Assert.AreEqual(3, Listener.Total(), 'One failure does not stop the next report.');
    end;

    [Test]
    [HandlerFunctions('BillingDocsPageHandler,MessageHandler')]
    procedure Scenario_210AC6_FailingListener_Page_RunCompletes()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        SalesHeader: Record "Sales Header";
    begin
        RemoveUnbilledLines();
        CreateProposalForOne(BillingTemplate, CustomerContract);
        Listen();
        Listener.FailOnEveryEvent('');

        CreateFromPage(BillingTemplate.Code);

        Assert.AreEqual(2, Listener.Total(), 'Both events were reported.');
        SalesHeader.SetRange("Sell-to Customer No.", CustomerContract."Sell-to Customer No.");
        Assert.RecordCount(SalesHeader, 1);
    end;

    [Test]
    procedure Scenario_210AC6_OpenTransaction_ErrorReachesTheCallerAndRollsBack()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        BillingLine: Record "Billing Line";
        SalesHeader: Record "Sales Header";
        PaymentTerms: Record "Payment Terms";
        CreateBillingDocuments: Codeunit "Create Billing Documents";
        MarkerCode: Code[10];
    begin
        // [GIVEN] A posting run, whose report is inside a write transaction, and a listener that writes and fails
        MarkerCode := 'X210MARK';
        TestLibrary.AllowPostingOnWorkDate();
        CreateProposalForOne(BillingTemplate, CustomerContract);
        Listen();
        Listener.FailOnEveryEvent(MarkerCode);
        BillingLine.SetRange("Billing Template Code", BillingTemplate.Code);
        CreateBillingDocuments.SetBillingGroupingPerContract(Enum::"Service Partner"::Customer);
        CreateBillingDocuments.SetDocumentDataFromRequestPage(WorkDate(), WorkDate(), true, false);
        CreateBillingDocuments.SetSkipRequestPageSelection(true);
        Commit();

        // [WHEN] The documents are created [THEN] The error reaches the caller and nothing remains
        asserterror CreateBillingDocuments.Run(BillingLine);
        Assert.ExpectedError('The listener failed.');
        SalesHeader.SetRange("Sell-to Customer No.", CustomerContract."Sell-to Customer No.");
        Assert.RecordIsEmpty(SalesHeader);
        Assert.IsFalse(PaymentTerms.Get(MarkerCode), 'The row of the listener must be rolled back.');
    end;

    [Test]
    procedure Scenario_210AC1_Contract_EN()
    begin
        AssertContract(1033, 'Number of sales invoices the run created.');
    end;

    [Test]
    procedure Scenario_210AC1_Contract_IS()
    begin
        AssertContract(1039, 'Fjöldi sölureikninga sem keyrslan stofnaði.');
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_210AC7_GetSample_RealDocument_WritesNothing()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        SalesHeader: Record "Sales Header";
        MainRecord: RecordRef;
        BifrostEvent: Interface "Bifrost Event ori";
        Values: JsonObject;
        SampleNo: Code[20];
        HeaderCount: Integer;
    begin
        // [GIVEN] A contract invoice created now
        CreateProposalForOne(BillingTemplate, CustomerContract);
        AssertStatus(CreateDocuments(BillingTemplate.Code, 'Contract', false), 'Success');
        SalesHeader.SetRange("Sell-to Customer No.", CustomerContract."Sell-to Customer No.");
        SalesHeader.FindFirst();
        SampleNo := SalesHeader."No.";
        SalesHeader.Reset();
        HeaderCount := SalesHeader.Count();
        Commit();

        // [WHEN] The samples are read [THEN] They name that invoice and write nothing
        BifrostEvent := "Bifrost Event Type ori"::"Contract Invoice Created";
        Assert.IsTrue(BifrostEvent.GetSample('', MainRecord, Values), 'A real sample.');
        MainRecord.SetTable(SalesHeader);
        Assert.AreEqual(SampleNo, SalesHeader."No.", 'The newest contract invoice.');
        Assert.AreEqual(CustomerContract."No.", Text_(Values, 'contractNo'), 'contractNo');
        Clear(Values);
        BifrostEvent := "Bifrost Event Type ori"::"Contract Billing Finished";
        Assert.IsTrue(BifrostEvent.GetSample('', MainRecord, Values), 'A real sample.');
        Assert.AreEqual(1, TestLibrary.ReadInteger(Values, 'invoices'), 'invoices');
        Assert.IsFalse(TestLib.GetBoolean(Values, 'postDocuments'), 'postDocuments');
        Assert.IsFalse(TestLib.GetBoolean(Values, 'documentNosTruncated'), 'documentNosTruncated');
        Assert.IsFalse(Database.IsInWriteTransaction(), 'GetSample writes nothing.');
        SalesHeader.Reset();
        Assert.AreEqual(HeaderCount, SalesHeader.Count(), 'No document is added or removed.');

        // [WHEN] No contract document exists [THEN] There is no sample
        SalesHeader.SetRange("Recurring Billing", true);
        SalesHeader.ModifyAll("Recurring Billing", false, false);
        Assert.IsFalse(BifrostEvent.GetSample('', MainRecord, Values), 'No sample for the run.');
        BifrostEvent := "Bifrost Event Type ori"::"Contract Invoice Created";
        Assert.IsFalse(BifrostEvent.GetSample('', MainRecord, Values), 'No sample for a document.');
    end;

    [Test]
    procedure Scenario_210AC1_DocumentNos_CutAt100()
    var
        FinishedEvent: Codeunit "Sub Bill Finished Event ori";
        DocumentTypes: List of [Integer];
        DocumentNos: List of [Code[20]];
        Values: JsonObject;
        Index: Integer;
    begin
        for Index := 1 to 100 do begin
            DocumentTypes.Add("Sales Document Type"::Invoice.AsInteger());
            DocumentNos.Add(Format(Index));
        end;
        Values := FinishedEvent.GetValues(DocumentTypes, DocumentNos, false);
        Assert.AreEqual(100, Array_(Values, 'documentNos').Count(), 'All 100.');
        Assert.IsFalse(TestLib.GetBoolean(Values, 'documentNosTruncated'), 'Not cut at 100.');

        DocumentTypes.Add("Sales Document Type"::"Credit Memo".AsInteger());
        DocumentNos.Add('101');
        Values := FinishedEvent.GetValues(DocumentTypes, DocumentNos, false);
        Assert.AreEqual(100, Array_(Values, 'documentNos').Count(), 'Cut at 100.');
        Assert.IsTrue(TestLib.GetBoolean(Values, 'documentNosTruncated'), 'Cut.');
        Assert.AreEqual(100, TestLibrary.ReadInteger(Values, 'invoices'), 'Counts are never cut.');
        Assert.AreEqual(1, TestLibrary.ReadInteger(Values, 'creditMemos'), 'Counts are never cut.');
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure Scenario_210AC8_UserWithoutBifrostSet_RunAndEventsWork()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        BillingLine: Record "Billing Line";
        SalesHeader: Record "Sales Header";
        CreateBillingDocuments: Codeunit "Create Billing Documents";
    begin
        // [GIVEN] A proposal, and a user with Business Central's sets only
        CreateProposalForOne(BillingTemplate, CustomerContract);
        BillingLine.SetRange("Billing Template Code", BillingTemplate.Code);
        CreateBillingDocuments.SetBillingGroupingPerContract(Enum::"Service Partner"::Customer);
        CreateBillingDocuments.SetDocumentDataFromRequestPage(WorkDate(), WorkDate(), false, false);
        CreateBillingDocuments.SetSkipRequestPageSelection(true);
        Listen();
        Assert.IsTrue(PermissionsMock.IsStarted(), 'Permission mocking must be enabled.');
        Commit();

        // [WHEN] The documents are created
        LowerPermissions.SetExactPermissionSet('D365 BUS FULL ACCESS');
        LowerPermissions.AddPermissionSet('Sub. Billing Admin');
        CreateBillingDocuments.Run(BillingLine);
        LowerPermissions.SetOutsideO365Scope();

        // [THEN] The run and the events work
        SalesHeader.SetRange("Sell-to Customer No.", CustomerContract."Sell-to Customer No.");
        Assert.RecordCount(SalesHeader, 1);
        Assert.AreEqual(2, Listener.Total(), 'Both events.');
    end;

    [ModalPageHandler]
    procedure BillingDocsPageHandler(var BillingDocs: TestPage "Create Customer Billing Docs")
    begin
        BillingDocs.OK().Invoke();
    end;

    [MessageHandler]
    procedure MessageHandler(Message: Text[1024])
    begin
    end;

    local procedure Listen()
    begin
        // A new instance for each test: the runner keeps the globals of the test codeunit.
        Clear(Listener);
        BindSubscription(Listener);
        // The posting runs need every permission set; the test without a Bifrost set lowers it afterwards.
        LowerPermissions.SetOutsideO365Scope();
    end;

    // Microsoft's page bills every unbilled line of the partner type, also lines that other tests left behind.
    local procedure RemoveUnbilledLines()
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetRange("Document Type", Enum::"Rec. Billing Document Type"::None);
        BillingLine.DeleteAll(false);
    end;

    // The automation job dates from Today(), the fixtures from WorkDate().
    local procedure ReachWorkDate(var BillingTemplate: Record "Billing Template")
    var
        Days: Integer;
        FormulaText: Text;
    begin
        Days := WorkDate() - Today();
        if Days >= 0 then
            FormulaText := '<+' + Format(Days, 0, 9) + 'D>'
        else
            FormulaText := '<' + Format(Days, 0, 9) + 'D>';
        Evaluate(BillingTemplate."Billing Date Formula", FormulaText);
        BillingTemplate."Posting Date Formula" := BillingTemplate."Billing Date Formula";
        BillingTemplate."Document Date Formula" := BillingTemplate."Billing Date Formula";
        BillingTemplate.Modify(false);
    end;

    local procedure CreateFromPage(TemplateCode: Code[20])
    var
        RecurringBilling: TestPage "Recurring Billing";
    begin
        RecurringBilling.OpenEdit();
        RecurringBilling.BillingTemplateField.SetValue(TemplateCode);
        RecurringBilling.CreateDocuments.Invoke();
        RecurringBilling.Close();
    end;

    local procedure CreateProposal(TemplateCode: Code[20])
    var
        Request: JsonObject;
    begin
        Request.Add('billingTemplateCode', TemplateCode);
        TestLib.AssertSuccess(TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.CreateProposal", Request));
    end;

    local procedure CreateProposalForOne(var BillingTemplate: Record "Billing Template"; var CustomerContract: Record "Customer Subscription Contract")
    var
        SubscriptionHeader: Record "Subscription Header";
    begin
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Customer, CustomerContract."No.");
        CreateProposal(BillingTemplate.Code);
    end;

    local procedure CreateProposalForTwo(var BillingTemplate: Record "Billing Template"; var FirstContract: Record "Customer Subscription Contract"; var SecondContract: Record "Customer Subscription Contract"; SameCustomer: Boolean)
    var
        FilterContract: Record "Customer Subscription Contract";
        FirstSubscription: Record "Subscription Header";
        SecondSubscription: Record "Subscription Header";
        FilterStream: OutStream;
    begin
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.CreateBillableCustomerContract(FirstContract, FirstSubscription, 0D);
        if SameCustomer then
            CreateContractForCustomer(SecondContract, FirstContract."Sell-to Customer No.")
        else
            TestLibrary.CreateBillableCustomerContract(SecondContract, SecondSubscription, 0D);
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Customer, FirstContract."No.");
        FilterContract.SetFilter("No.", '%1|%2', FirstContract."No.", SecondContract."No.");
        Clear(BillingTemplate.Filter);
        BillingTemplate.Filter.CreateOutStream(FilterStream, TextEncoding::UTF8);
        FilterStream.WriteText(FilterContract.GetView(false));
        BillingTemplate.Modify(false);
        CreateProposal(BillingTemplate.Code);
    end;

    local procedure CreateContractForCustomer(var CustomerContract: Record "Customer Subscription Contract"; CustomerNo: Code[20])
    var
        Customer: Record Customer;
        Item: Record Item;
        SubscriptionPackage: Record "Subscription Package";
        SubscriptionHeader: Record "Subscription Header";
    begin
        Customer.Get(CustomerNo);
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreatePackage(SubscriptionPackage, true, false, true);
        TestLibrary.AssignPackageToItem(Item."No.", SubscriptionPackage.Code, true);
        TestLibrary.SetContractAccounts(Customer."Gen. Bus. Posting Group", Item."Gen. Prod. Posting Group");
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", CustomerNo);
        TestLibrary.RunLineCreate(SubscriptionHeader."No.", SubscriptionPackage.Code, WorkDate(), 0D);
        TestLibrary.CreateCustomerContract(CustomerContract, CustomerNo);
        TestLibrary.RunGetLines(Enum::"Message Type ori"::"Subscription.Contract.GetLines", CustomerContract."No.");
        CustomerContract.Get(CustomerContract."No.");
    end;

    local procedure CreateDocuments(TemplateCode: Code[20]; GroupBy: Text; PostDocuments: Boolean): JsonObject
    var
        Request: JsonObject;
    begin
        Request.Add('billingTemplateCode', TemplateCode);
        Request.Add('groupBy', GroupBy);
        Request.Add('postDocuments', PostDocuments);
        exit(TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", '', Request, false, 1033));
    end;

    local procedure AssertStatus(Response: JsonObject; Expected: Text)
    begin
        Assert.AreEqual(Expected, TestLibrary.ReadText(Response, 'status'), TestLibrary.AsText(Response));
    end;

    local procedure AssertInvoiceEvent(Occurrence: Integer)
    begin
        Assert.IsTrue(Listener.LineCountOf(InvoiceTok, Occurrence) > 0, 'The lines are written when the event arrives.');
        Assert.IsTrue(Listener.AmountOf(InvoiceTok, Occurrence) <> 0, 'The total is there when the event arrives.');
    end;

    local procedure AssertFinished(Invoices: Integer; CreditMemos: Integer; Posts: Boolean)
    var
        Values: JsonObject;
    begin
        Assert.AreEqual(1, Listener.Count(FinishedTok), 'One event for the run.');
        Values := Listener.ValuesOf(FinishedTok, 1);
        Assert.AreEqual(Invoices, TestLibrary.ReadInteger(Values, 'invoices'), 'invoices');
        Assert.AreEqual(CreditMemos, TestLibrary.ReadInteger(Values, 'creditMemos'), 'creditMemos');
        Assert.AreEqual(Invoices + CreditMemos, Array_(Values, 'documentNos').Count(), 'documentNos');
        Assert.AreEqual(Posts, TestLib.GetBoolean(Values, 'postDocuments'), 'postDocuments');
        Assert.IsFalse(TestLib.GetBoolean(Values, 'documentNosTruncated'), 'documentNosTruncated');
    end;

    local procedure AssertDocumentNo(Position: Integer; Expected: Code[20])
    var
        DocumentNo: JsonToken;
    begin
        Array_(Listener.ValuesOf(FinishedTok, 1), 'documentNos').Get(Position - 1, DocumentNo);
        Assert.AreEqual(Expected, DocumentNo.AsValue().AsText(), 'In the order of creation.');
    end;

    local procedure AssertContract(LanguageId: Integer; InvoicesDescription: Text)
    var
        MainRecord: RecordRef;
        BifrostEvent: Interface "Bifrost Event ori";
        Definitions: JsonArray;
        Definition: JsonToken;
        Values: JsonObject;
        Data: JsonObject;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);

        BifrostEvent := "Bifrost Event Type ori"::"Contract Invoice Created";
        Assert.AreEqual(Database::"Sales Header", BifrostEvent.GetMainTableId(''), 'Main record.');
        Assert.IsFalse(BifrostEvent.IsSyncAllowed(''), 'Never sync.');
        BifrostEvent.GetValueDefinitions('', Definitions);
        Assert.AreEqual(3, Definitions.Count(), 'contractNo, contractNos, documentType');
        BifrostEvent.BuildRequest('', MainRecord, Values, Data);
        Assert.AreEqual(0, Data.Keys().Count(), 'Empty values add nothing.');
        Values.Add('contractNo', 'C1');
        Values.Add('other', 'x');
        BifrostEvent.BuildRequest('', MainRecord, Values, Data);
        Assert.AreEqual(1, Data.Keys().Count(), 'Only the event''s own fields.');

        Clear(Definitions);
        BifrostEvent := "Bifrost Event Type ori"::"Contract Billing Finished";
        Assert.AreEqual(0, BifrostEvent.GetMainTableId(''), 'No main record.');
        Assert.IsFalse(BifrostEvent.IsSyncAllowed(''), 'Never sync.');
        BifrostEvent.GetValueDefinitions('', Definitions);
        Assert.AreEqual(5, Definitions.Count(), 'Five values.');
        Definitions.Get(0, Definition);
        Assert.AreEqual(InvoicesDescription, Text_(Definition.AsObject(), 'description'), 'Translated description.');
        Clear(Data);
        BifrostEvent.BuildRequest('', MainRecord, Values, Data);
        Assert.AreEqual(0, Data.Keys().Count(), 'Values of the other event are not copied.');

        GlobalLanguage(PreviousLanguage);
    end;

    local procedure Text_(Json: JsonObject; Name: Text): Text
    begin
        exit(TestLibrary.ReadText(Json, Name));
    end;

    local procedure Array_(Json: JsonObject; Name: Text): JsonArray
    begin
        exit(TestLibrary.ReadArray(Json, Name));
    end;
}
