namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Purchases.Document;
using Microsoft.Sales.Document;
using Microsoft.Sales.History;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;

/// <summary>
/// Subscription.Billing.CreateDocuments refuses every entry that has no licensed caller (#152): OnRun,
/// ExecuteBifrostTask, PerformWrite and the released public CreateDocumentsFromProposal.
/// </summary>
codeunit 95781 "Sub CrDocs Guard Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TestLibrary: Codeunit "Sub Test Library ori";
        LicenceRequiredEnLbl: Label 'This operation requires a valid license.', Locked = true;

    [Test]
    procedure Scenario_152AC02_UnlicensedDirectCall_IsRefused_EN()
    begin
        AssertUnlicensedDirectCallsRefused(1033);
    end;

    [Test]
    procedure Scenario_152AC02_UnlicensedDirectCall_IsRefused_IS()
    begin
        AssertUnlicensedDirectCallsRefused(1039);
    end;

    local procedure AssertUnlicensedDirectCallsRefused(LanguageId: Integer)
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        BillingTemplate: Record "Billing Template";
        TempArgument: Record "Message Argument ori" temporary;
        TempProbe: Record "Message Argument ori" temporary;
        TempBefore: Record "Billing Line" temporary;
        SalesHeader: Record "Sales Header";
        PurchaseHeader: Record "Purchase Header";
        BillingLineArchive: Record "Billing Line Archive";
        SalesHeaderCount: Integer;
        PurchaseHeaderCount: Integer;
        ArchiveCount: Integer;
        BilCrDocsImpl: Codeunit "Sub Bil CrDocs Impl ori";
        RequestJson: JsonObject;
        DocumentsArray: JsonArray;
        BillingLinesProcessed: Integer;
        DocumentCount: Integer;
        FailureReason: Text;
        ExpectedError: Text;
        PreviousLanguage: Integer;
    begin
        // Issue #152, AC2 | Time: WorkDate() | Risk: None
        // [GIVEN] A pending proposal that would create (and post) a document, and an unlicensed temporary argument
        PreviousLanguage := GlobalLanguage();
        TestLibrary.AllowPostingOnWorkDate();
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Customer, CustomerContract."No.");
        RequestJson.Add('billingTemplateCode', BillingTemplate.Code);
        TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.CreateProposal", RequestJson);
        RequestJson.Add('postDocuments', true);
        Snapshot(BillingTemplate.Code, TempBefore);
        Assert.IsTrue(TempBefore.Count() > 0, 'The fixture must have pending proposal lines.');
        SalesHeaderCount := SalesHeader.Count();
        PurchaseHeaderCount := PurchaseHeader.Count();
        ArchiveCount := BillingLineArchive.Count();

        // Every asserterror rolls back the open transaction, so the fixture is committed first.
        Commit();

        // Foundation's own refusal text in the language under test
        GlobalLanguage(LanguageId);
        TempProbe.Init();
        asserterror TempProbe.AssertIsLicensed();
        ExpectedError := GetLastErrorText();
        Assert.AreNotEqual('', ExpectedError, 'Foundation must refuse an unlicensed argument.');
        if LanguageId = 1033 then
            Assert.AreEqual(LicenceRequiredEnLbl, ExpectedError, 'The English refusal text.');
        ClearLastError();

        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(RequestJson);

        AssertNothingWritten(BillingTemplate.Code, CustomerContract."Sell-to Customer No.", TempBefore, SalesHeaderCount, PurchaseHeaderCount, ArchiveCount);

        // [WHEN] OnRun is called directly [THEN] the licence error is raised and nothing is written
        asserterror Codeunit.Run(Codeunit::"Sub Bil CrDocs Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedError);
        AssertNothingWritten(BillingTemplate.Code, CustomerContract."Sell-to Customer No.", TempBefore, SalesHeaderCount, PurchaseHeaderCount, ArchiveCount);

        // [WHEN] ExecuteBifrostTask is called directly [THEN] the licence error is raised and nothing is written
        asserterror BilCrDocsImpl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedError);
        AssertNothingWritten(BillingTemplate.Code, CustomerContract."Sell-to Customer No.", TempBefore, SalesHeaderCount, PurchaseHeaderCount, ArchiveCount);

        // [WHEN] PerformWrite is called directly [THEN] the licence error is raised and nothing is written
        asserterror BilCrDocsImpl.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedError);
        AssertNothingWritten(BillingTemplate.Code, CustomerContract."Sell-to Customer No.", TempBefore, SalesHeaderCount, PurchaseHeaderCount, ArchiveCount);

        // [WHEN] The released public CreateDocumentsFromProposal is called [THEN] it refuses and leaves its outputs untouched
        asserterror BilCrDocsImpl.CreateDocumentsFromProposal(BillingTemplate.Code, WorkDate(), WorkDate(), true, '', BillingLinesProcessed, DocumentCount, DocumentsArray, FailureReason);
        Assert.ExpectedError(ExpectedError);
        Assert.AreEqual(0, BillingLinesProcessed, 'No Billing Line may be counted.');
        Assert.AreEqual(0, DocumentCount, 'No document may be counted.');
        Assert.AreEqual(0, DocumentsArray.Count(), 'No document may be listed.');
        Assert.AreEqual('', FailureReason, 'No failure reason may be set.');
        AssertNothingWritten(BillingTemplate.Code, CustomerContract."Sell-to Customer No.", TempBefore, SalesHeaderCount, PurchaseHeaderCount, ArchiveCount);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure Snapshot(TemplateCode: Code[20]; var TempBillingLine: Record "Billing Line" temporary)
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetRange("Billing Template Code", TemplateCode);
        if BillingLine.FindSet() then
            repeat
                TempBillingLine := BillingLine;
                TempBillingLine.Insert();
            until BillingLine.Next() = 0;
    end;

    local procedure AssertNothingWritten(TemplateCode: Code[20]; CustomerNo: Code[20]; var TempBefore: Record "Billing Line" temporary; SalesHeaderCount: Integer; PurchaseHeaderCount: Integer; ArchiveCount: Integer)
    var
        BillingLine: Record "Billing Line";
        BillingLineArchive: Record "Billing Line Archive";
        SalesHeader: Record "Sales Header";
        SalesInvoiceHeader: Record "Sales Invoice Header";
        PurchaseHeader: Record "Purchase Header";
        RowCount: Integer;
    begin
        BillingLine.SetRange("Billing Template Code", TemplateCode);
        Assert.AreEqual(TempBefore.Count(), BillingLine.Count(), 'The proposal must keep every Billing Line.');
        if TempBefore.FindSet() then
            repeat
                BillingLine.Get(TempBefore."Entry No.");
                Assert.AreEqual(TempBefore."Document Type", BillingLine."Document Type", 'The Billing Line document type must be unchanged.');
                Assert.AreEqual(TempBefore."Document No.", BillingLine."Document No.", 'The Billing Line document number must be unchanged.');
                Assert.AreEqual(TempBefore.Amount, BillingLine.Amount, 'The Billing Line amount must be unchanged.');
                Assert.AreEqual(TempBefore."Billing from", BillingLine."Billing from", 'The Billing Line start must be unchanged.');
                Assert.AreEqual(TempBefore."Billing to", BillingLine."Billing to", 'The Billing Line end must be unchanged.');
                RowCount += 1;
            until TempBefore.Next() = 0;
        Assert.AreEqual(TempBefore.Count(), RowCount, 'Every original proposal row must still exist.');

        SalesHeader.SetRange("Sell-to Customer No.", CustomerNo);
        Assert.RecordIsEmpty(SalesHeader);
        SalesHeader.SetRange("Sell-to Customer No.");
        SalesInvoiceHeader.SetRange("Sell-to Customer No.", CustomerNo);
        Assert.RecordIsEmpty(SalesInvoiceHeader);
        Assert.AreEqual(PurchaseHeaderCount, PurchaseHeader.Count(), 'No purchase document may be created.');
        Assert.AreEqual(SalesHeaderCount, SalesHeader.Count(), 'No sales document may be created.');
        Assert.AreEqual(ArchiveCount, BillingLineArchive.Count(), 'No Billing Line Archive row may be added.');
    end;
}
