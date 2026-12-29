namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Purchases.Document;
using Microsoft.Sales.Document;
using Microsoft.Sales.History;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>
/// Issue #235: Subscription.Billing.CreateDocuments with postDocuments = true and Subscription.Deferral.Release need
/// BIFROST SubPost ori. The caller without it holds D365 BUS FULL ACCESS and BIFROST Full ori, so only the posting set
/// is missing. Every request goes through the public dispatcher.
/// </summary>
codeunit 95754 "Sub Post Right Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Assert: Codeunit "Library Assert";
        LibrarySales: Codeunit "Library - Sales";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PermissionsMock: Codeunit "Permissions Mock";
        TestLib: Codeunit "Sub Test Lib ori";
        TestLibrary: Codeunit "Sub Test Library ori";
        Answer: JsonObject;
        HadPostingPermission: Boolean;
        AnsweredTok: Label 'XPOSTRIGHTANSWERED', Locked = true;
        BusinessFullTok: Label 'D365 BUS FULL ACCESS', Locked = true;
        BifrostFullTok: Label 'BIFROST Full ori', Locked = true;
        PostingSetTok: Label 'BIFROST SubPost ori', Locked = true;

    [Test]
    procedure Scenario_235AC01_CreateAndPost_Customer_IsRefused()
    var
        BillingTemplate: Record "Billing Template";
    begin
        // [GIVEN] A customer billing proposal
        Initialize();
        CreateProposal(BillingTemplate, Enum::"Service Partner"::Customer);
        // [WHEN] [THEN] A caller without the posting set asks to create and post, in both languages
        CheckCreateRefused(BillingTemplate.Code, 1033);
        CheckCreateRefused(BillingTemplate.Code, 1039);
    end;

    [Test]
    procedure Scenario_235AC01_CreateAndPost_Vendor_IsRefused()
    var
        BillingTemplate: Record "Billing Template";
    begin
        // [GIVEN] A vendor billing proposal, whose documents are never posted
        Initialize();
        CreateProposal(BillingTemplate, Enum::"Service Partner"::Vendor);
        // [WHEN] [THEN] postDocuments = true still needs the set
        CheckCreateRefused(BillingTemplate.Code, 1033);
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_235AC02_CreateWithoutPosting_WorksWithoutTheSet()
    var
        CustomerTemplate: Record "Billing Template";
        OmittedTemplate: Record "Billing Template";
        VendorTemplate: Record "Billing Template";
        Request: JsonObject;
    begin
        // [GIVEN] Customer and vendor proposals
        Initialize();
        CreateProposal(CustomerTemplate, Enum::"Service Partner"::Customer);
        CreateProposal(OmittedTemplate, Enum::"Service Partner"::Customer);
        CreateProposal(VendorTemplate, Enum::"Service Partner"::Vendor);

        // [WHEN] postDocuments is false
        Request := DocumentsRequest(CustomerTemplate.Code, false);
        Call(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", Request, false, 1033);
        // [THEN] The document is created
        AssertCreated(1);

        // [WHEN] postDocuments is left out
        Clear(Request);
        Request.Add('billingTemplateCode', OmittedTemplate.Code);
        Call(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", Request, false, 1039);
        AssertCreated(1);

        // [WHEN] A vendor user follows the next step
        Request := DocumentsRequest(VendorTemplate.Code, false);
        Call(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", Request, false, 1033);
        AssertCreated(1);
    end;

    [Test]
    procedure Scenario_235AC02_NothingPending_AnswersSuccessWithoutTheSet()
    var
        BillingTemplate: Record "Billing Template";
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
    begin
        // [GIVEN] A template with no pending lines
        Initialize();
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Customer, CustomerContract."No.");
        // [WHEN] postDocuments = true
        Call(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", DocumentsRequest(BillingTemplate.Code, true), false, 1033);
        // [THEN] Nothing would be posted, so the answer is Success as before
        AssertCreated(0);
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_235AC04_CreateAndPost_WithTheSet()
    var
        BillingTemplate: Record "Billing Template";
    begin
        // [GIVEN] A customer billing proposal
        Initialize();
        CreateProposal(BillingTemplate, Enum::"Service Partner"::Customer);
        // [WHEN] A caller with the posting set creates and posts
        Call(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", DocumentsRequest(BillingTemplate.Code, true), true, 1033);
        // [THEN] The document is posted
        AssertCreated(1);
        Assert.IsTrue(TestLib.GetBoolean(Answer, 'posted'), AsText(Answer));
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_235AC03_DeferralRelease_IsRefused_ThenReleasedWithTheSet()
    var
        Request: JsonObject;
        Before: Text;
        UnreleasedBefore: Integer;
    begin
        // [GIVEN] A posted contract invoice with a deferral due on the work date
        Initialize();
        PostContractInvoiceWithDeferrals();
        UnreleasedBefore := UnreleasedDeferrals();
        Before := Snapshot('');
        Request.Add('postingDate', Format(WorkDate(), 0, 9));

        // [WHEN] A caller without the posting set releases, in both languages
        Call(Enum::"Message Type ori"::"Subscription.Deferral.Release", Request, false, 1033);
        // [THEN] PermissionDenied names the set, and nothing is released or posted
        AssertDenied();
        Assert.AreEqual(Before, Snapshot(''), 'A refused release must not release or post (1033).');
        Call(Enum::"Message Type ori"::"Subscription.Deferral.Release", Request, false, 1039);
        AssertDenied();
        Assert.AreEqual(Before, Snapshot(''), 'A refused release must not release or post (1039).');

        // [WHEN] A caller with the set releases
        Clear(Request);
        Request.Add('postingDate', Format(WorkDate(), 0, 9));
        Call(Enum::"Message Type ori"::"Subscription.Deferral.Release", Request, true, 1033);
        // [THEN] The deferral is released
        Assert.AreEqual('Success', TestLib.GetText(Answer, 'status'), AsText(Answer));
        Assert.IsTrue(UnreleasedDeferrals() < UnreleasedBefore, 'The release must release deferrals.');

        // [WHEN] Nothing is left to release, a caller without the set is still refused
        Clear(Request);
        Request.Add('postingDate', Format(WorkDate(), 0, 9));
        Call(Enum::"Message Type ori"::"Subscription.Deferral.Release", Request, false, 1033);
        AssertDenied();
    end;

    [Test]
    procedure Scenario_235AC05_CreateDocuments_InvalidRequests_AnswerAsBefore()
    var
        CustomerTemplate: Record "Billing Template";
        VendorTemplate: Record "Billing Template";
        MixedTemplate: Record "Billing Template";
        SecondTemplate: Record "Billing Template";
        BillingLine: Record "Billing Line";
        Request: JsonObject;
    begin
        // [GIVEN] Customer, vendor and mixed proposals
        Initialize();
        CreateProposal(CustomerTemplate, Enum::"Service Partner"::Customer);
        CreateProposal(VendorTemplate, Enum::"Service Partner"::Vendor);
        CreateProposal(MixedTemplate, Enum::"Service Partner"::Customer);
        CreateProposal(SecondTemplate, Enum::"Service Partner"::Vendor);
        BillingLine.SetRange("Billing Template Code", SecondTemplate.Code);
        BillingLine.ModifyAll("Billing Template Code", MixedTemplate.Code, false);

        // [WHEN] [THEN] Each invalid request is answered the same with and without the set
        // A value of the wrong shape
        Request := DocumentsRequest(CustomerTemplate.Code, true);
        Request.Add('documentDate', 'not a date');
        CheckSameRefusal(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", Request);
        // An unknown template
        CheckSameRefusal(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", DocumentsRequest('XNOTEMPLATE235', true));
        // An invalid groupBy
        Request := DocumentsRequest(CustomerTemplate.Code, true);
        Request.Add('groupBy', 'Project');
        CheckSameRefusal(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", Request);
        // groupBy Customer on vendor lines
        Request := DocumentsRequest(VendorTemplate.Code, true);
        Request.Add('groupBy', 'Customer');
        CheckSameRefusal(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", Request);
        // Mixed partners
        CheckSameRefusal(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", DocumentsRequest(MixedTemplate.Code, true));
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_235AC05_DeferralRelease_InvalidRequests_AnswerAsBefore()
    var
        Request: JsonObject;
    begin
        // [GIVEN] A deferral due on the work date
        Initialize();
        PostContractInvoiceWithDeferrals();

        // [WHEN] [THEN] Each invalid request is answered the same with and without the set
        // postingDate is not the work date
        Request.Add('postingDate', Format(CalcDate('<+1D>', WorkDate()), 0, 9));
        CheckSameRefusal(Enum::"Message Type ori"::"Subscription.Deferral.Release", Request);
        // postUntilDate after postingDate
        Clear(Request);
        Request.Add('postingDate', Format(WorkDate(), 0, 9));
        Request.Add('postUntilDate', Format(CalcDate('<+1D>', WorkDate()), 0, 9));
        CheckSameRefusal(Enum::"Message Type ori"::"Subscription.Deferral.Release", Request);
        // The release would reach past postUntilDate
        Clear(Request);
        Request.Add('postingDate', Format(WorkDate(), 0, 9));
        Request.Add('postUntilDate', Format(CalcDate('<-1D>', WorkDate()), 0, 9));
        CheckSameRefusal(Enum::"Message Type ori"::"Subscription.Deferral.Release", Request);
    end;

    [MessageHandler]
    procedure DocumentsCreatedMessageHandler(Message: Text[1024])
    begin
        // Microsoft reports what it created; an API session shows no message.
    end;

    local procedure Initialize()
    begin
        TestLibrary.InitSubscriptionBilling();
        TestLibrary.UseOwnDocumentNos();
        TestLibrary.AllowPostingOnWorkDate();
    end;

    local procedure CreateProposal(var BillingTemplate: Record "Billing Template"; Partner: Enum "Service Partner")
    var
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        BillingProposal: Codeunit "Billing Proposal";
    begin
        if Partner = Partner::Customer then begin
            TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
            TestLibrary.CreateBillingTemplate(BillingTemplate, Partner, CustomerContract."No.");
        end else begin
            TestLibrary.CreateBillableVendorContract(VendorContract, SubscriptionHeader);
            TestLibrary.CreateBillingTemplate(BillingTemplate, Partner, VendorContract."No.");
        end;
        BillingProposal.CreateBillingProposal(BillingTemplate.Code, WorkDate(), 0D, true);
    end;

    local procedure PostContractInvoiceWithDeferrals()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SalesHeader: Record "Sales Header";
        BillingLine: Record "Billing Line";
        CustSubContractDeferral: Record "Cust. Sub. Contract Deferral";
        VendSubContractDeferral: Record "Vend. Sub. Contract Deferral";
        Request: JsonObject;
        Response: JsonObject;
        DocumentToken: JsonToken;
    begin
        // Other unreleased deferrals are set aside, so the release touches this test's invoice only.
        CustSubContractDeferral.SetRange(Released, false);
        CustSubContractDeferral.ModifyAll(Released, true, false);
        VendSubContractDeferral.SetRange(Released, false);
        VendSubContractDeferral.ModifyAll(Released, true, false);
        BillingLine.SetRange("Billing Template Code", '');
        BillingLine.SetRange("Document Type", Enum::"Rec. Billing Document Type"::None);
        BillingLine.DeleteAll(false);
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        Request.Add('contractNo', CustomerContract."No.");
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Contract.CreateInvoice", Request);
        TestLibrary.ReadArray(Response, 'documents').Get(0, DocumentToken);
        SalesHeader.Get(SalesHeader."Document Type"::Invoice, CopyStr(TestLibrary.ReadText(DocumentToken.AsObject(), 'documentNo'), 1, MaxStrLen(SalesHeader."No.")));
        LibrarySales.PostSalesDocument(SalesHeader, false, true);
    end;

    local procedure DocumentsRequest(TemplateCode: Text; PostDocuments: Boolean) Request: JsonObject
    begin
        Request.Add('billingTemplateCode', TemplateCode);
        Request.Add('postDocuments', PostDocuments);
    end;

    local procedure CheckCreateRefused(TemplateCode: Code[20]; LanguageId: Integer)
    var
        Before: Text;
    begin
        Before := Snapshot(TemplateCode);
        Call(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", DocumentsRequest(TemplateCode, true), false, LanguageId);
        AssertDenied();
        Assert.IsTrue(TestLib.GetText(Answer, 'nextStep').Contains('postDocuments'), AsText(Answer));
        Assert.AreEqual(Before, Snapshot(TemplateCode), 'A refused call must create and post nothing.');
    end;

    local procedure CheckSameRefusal(MessageType: Enum "Message Type ori"; Request: JsonObject)
    var
        WithoutSet: Text;
        RequestText: Text;
        Copy: JsonObject;
    begin
        Request.WriteTo(RequestText);
        Copy.ReadFrom(RequestText);
        Call(MessageType, Request, false, 1033);
        Assert.AreEqual('Error', TestLib.GetText(Answer, 'status'), AsText(Answer));
        Assert.AreNotEqual('PermissionDenied', TestLib.GetText(Answer, 'code'), AsText(Answer));
        WithoutSet := AsText(Answer);
        Call(MessageType, Copy, true, 1033);
        Assert.AreEqual(WithoutSet, AsText(Answer), 'An invalid request must be answered the same with and without the set.');
    end;

    local procedure Call(MessageType: Enum "Message Type ori"; Request: JsonObject; WithPostingSet: Boolean; LanguageId: Integer)
    begin
        Assert.IsTrue(PermissionsMock.IsStarted(), 'Permission mocking must be enabled.');
        Clear(Answer);
        Commit();
        LowerPermissions.SetExactPermissionSet(BusinessFullTok);
        LowerPermissions.AddPermissionSet(BifrostFullTok);
        if WithPostingSet then
            LowerPermissions.AddPermissionSet(PostingSetTok);
        asserterror InvokeAndStop(MessageType, Request, LanguageId);
        LowerPermissions.SetOutsideO365Scope();
        Assert.ExpectedError(AnsweredTok);
        Assert.AreEqual(WithPostingSet, HadPostingPermission, 'Only BIFROST SubPost ori may give the posting permission.');
    end;

    local procedure InvokeAndStop(MessageType: Enum "Message Type ori"; Request: JsonObject; LanguageId: Integer)
    var
        PostingGate: Codeunit "Sub Posting Gate ori";
    begin
        HadPostingPermission := PostingGate.HasPostingPermission();
        Answer := TestLib.Invoke(MessageType, '', Request, false, LanguageId);
        // A write the type left open must be seen by the comparison, not undone by the error below.
        Commit();
        Error(AnsweredTok);
    end;

    local procedure AssertDenied()
    begin
        Assert.AreEqual('Error', TestLib.GetText(Answer, 'status'), AsText(Answer));
        Assert.AreEqual('PermissionDenied', TestLib.GetText(Answer, 'code'), AsText(Answer));
        Assert.IsTrue(TestLib.GetText(Answer, 'error').Contains(PostingSetTok), AsText(Answer));
    end;

    local procedure AssertCreated(DocumentCount: Integer)
    begin
        Assert.AreEqual('Success', TestLib.GetText(Answer, 'status'), AsText(Answer));
        Assert.AreEqual(DocumentCount, TestLib.GetInteger(Answer, 'documentCount'), AsText(Answer));
    end;

    local procedure UnreleasedDeferrals(): Integer
    var
        CustSubContractDeferral: Record "Cust. Sub. Contract Deferral";
    begin
        CustSubContractDeferral.SetRange(Released, false);
        exit(CustSubContractDeferral.Count());
    end;

    local procedure Snapshot(TemplateCode: Code[20]): Text
    var
        SalesHeader: Record "Sales Header";
        PurchaseHeader: Record "Purchase Header";
        SalesInvoiceHeader: Record "Sales Invoice Header";
        GLEntry: Record "G/L Entry";
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetRange("Billing Template Code", TemplateCode);
        BillingLine.SetRange("Document Type", Enum::"Rec. Billing Document Type"::None);
        exit(StrSubstNo('%1|%2|%3|%4|%5|%6', SalesHeader.Count(), PurchaseHeader.Count(), SalesInvoiceHeader.Count(), GLEntry.Count(), BillingLine.Count(), UnreleasedDeferrals()));
    end;

    local procedure AsText(Json: JsonObject) Result: Text
    begin
        Json.WriteTo(Result);
    end;
}
