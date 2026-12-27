namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.IO;
using System.Text;
using System.TestLibraries.Utilities;

/// <summary>
/// Behaviour tests of #43 AC08: a small generic usage file runs through Usage.ImportData and
/// Usage.Process to Usage Data Billing rows for a usage-based Subscription Line on a customer
/// contract. The supplier, its generic import settings and the data exchange definition are seeded
/// by the test.
/// </summary>
codeunit 95777 "Sub Usage Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TestLibrary: Codeunit "Sub Test Library ori";
        TestLib: Codeunit "Sub Test Lib ori";
        LibraryUtility: Codeunit "Library - Utility";
        SupplierEnLbl: Label 'The Usage Data Supplier ''%1'' does not exist.', Locked = true;
        LicenceRequiredEnLbl: Label 'This operation requires a valid license.', Locked = true;
        LicenceRequiredIsLbl: Label 'Þessi aðgerð krefst gilds leyfis.', Locked = true;
        SupplierIsLbl: Label 'Birgir notkunargagna ''%1'' er ekki til.', Locked = true;

    /// <summary>PR49 F1: both payload encodings persist a readable, Ok, hashed blob and real parsed rows without preseeded imports.</summary>
    [Test]
    procedure ImportData_TextAndBase64_PersistParsedRows()
    begin
        AssertParsedImport(false);
        AssertParsedImport(true);
    end;

    /// <summary>PR49 O2: an unknown supplier has an explicit localized error and creates no import.</summary>
    [Test]
    procedure Scenario_AC11_UnknownSupplier()
    var
        UsageDataImport: Record "Usage Data Import";
        UsageDataSupplier: Record "Usage Data Supplier";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        Assert.IsFalse(UsageDataSupplier.Get('XSB49NOSUPPLIER'), 'The unknown supplier fixture must be absent.');
        RequestJson.Add('supplierNo', 'XSB49NOSUPPLIER');
        RequestJson.Add('content', 'Quantity;Price');
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.ImportData", RequestJson);
        TestLibrary.AssertRefusal(ResponseJson, 'RecordNotFound', StrSubstNo(ExpectedText(SupplierEnLbl, SupplierIsLbl), 'XSB49NOSUPPLIER'));
        UsageDataImport.SetRange("Supplier No.", 'XSB49NOSUPPLIER');
        Assert.RecordIsEmpty(UsageDataImport);
    end;

    /// <summary>Issue #159 AC2: a valid import called directly on an unlicensed argument is refused in English and writes nothing.</summary>
    [Test]
    procedure Scenario_159AC02_UnlicensedDirectCall_IsRefused_EN()
    begin
        AssertImportDataUnlicensedRefused(1033, LicenceRequiredEnLbl);
    end;

    /// <summary>Issue #159 AC2: the same refusal with the Icelandic session language.</summary>
    [Test]
    procedure Scenario_159AC02_UnlicensedDirectCall_IsRefused_IS()
    begin
        AssertImportDataUnlicensedRefused(1039, LicenceRequiredIsLbl);
    end;

    local procedure AssertImportDataUnlicensedRefused(LanguageId: Integer; ExpectedLicenceError: Text)
    var
        UsageDataSupplier: Record "Usage Data Supplier";
        UsageDataBlob: Record "Usage Data Blob";
        TempArgument: Record "Message Argument ori" temporary;
        ImportImpl: Codeunit "Sub Usg Import Impl ori";
        RequestJson: JsonObject;
        PreviousLanguage: Integer;
        BlobCount: Integer;
    begin
        // Issue #159, AC2 | Time: none | Risk: None
        // [GIVEN] A valid generic supplier and valid content, so the call would write without the guard
        PreviousLanguage := GlobalLanguage();
        CreateGenericSupplier(UsageDataSupplier);
        RequestJson.Add('supplierNo', UsageDataSupplier."No.");
        RequestJson.Add('fileName', 'xsb159.csv');
        RequestJson.Add('content', 'Quantity;Price');
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Usage.ImportData";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(RequestJson);
        BlobCount := UsageDataBlob.Count();
        GlobalLanguage(LanguageId);

        // [WHEN] The public PerformWrite is called directly [THEN] the licence error is raised
        asserterror ImportImpl.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingImported(UsageDataSupplier."No.", BlobCount);

        // [WHEN] OnRun is called directly [THEN] the licence error is raised
        asserterror Codeunit.Run(Codeunit::"Sub Usg Import Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertNothingImported(UsageDataSupplier."No.", BlobCount);
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertNothingImported(SupplierNo: Code[20]; ExpectedBlobCount: Integer)
    var
        UsageDataImport: Record "Usage Data Import";
        UsageDataBlob: Record "Usage Data Blob";
    begin
        UsageDataImport.SetRange("Supplier No.", SupplierNo);
        Assert.RecordIsEmpty(UsageDataImport);
        Assert.AreEqual(ExpectedBlobCount, UsageDataBlob.Count(), 'No Usage Data Blob may be written.');
    end;

    local procedure AssertParsedImport(UseBase64: Boolean)
    var
        UsageDataSupplier: Record "Usage Data Supplier";
        UsageDataImport: Record "Usage Data Import";
        UsageDataBlob: Record "Usage Data Blob";
        UsageDataGenericImport: Record "Usage Data Generic Import";
        SubscriptionHeader: Record "Subscription Header";
        Item: Record Microsoft.Inventory.Item.Item;
        Base64Convert: Codeunit "Base64 Convert";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Content: Text;
        StoredContent: Text;
        InStr: InStream;
        ImportEntryNo: Integer;
    begin
        // [GIVEN] Only supplier/settings/CSV mapping exist, no imported rows or blobs. The row names a
        // Subscription that exists: Microsoft's data exchange mapping validates Subscription Header No.
        // against table Subscription Header while it parses the file.
        CreateGenericSupplier(UsageDataSupplier);
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", '');
        Content := UsageFile(SubscriptionHeader."No.", 'XSB49CUSTOMER', 'xsb49subscription', 7);
        RequestJson.Add('supplierNo', UsageDataSupplier."No.");
        RequestJson.Add('fileName', 'xsb49-parser.csv');
        if UseBase64 then
            RequestJson.Add('contentBase64', Base64Convert.ToBase64(Content))
        else
            RequestJson.Add('content', Content);
        // [WHEN] ImportData parses the actual file, with runProcessing left false.
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.ImportData", RequestJson);
        // [THEN] Persisted blob state, hash and parsed quantities match the file.
        Assert.AreEqual(1, TestLibrary.ReadInteger(ResponseJson, 'importedLineCount'), TestLibrary.AsText(ResponseJson));
        ImportEntryNo := TestLibrary.ReadInteger(ResponseJson, 'usageDataImportEntryNo');
        UsageDataImport.Get(ImportEntryNo);
        // On BC 28.3 Microsoft's Create Imported Lines step leaves Processing Status at None when it
        // parses the file (observed in CI); only Error marks a failed parse. runProcessing is false here.
        Assert.AreNotEqual(Enum::"Processing Status"::Error, UsageDataImport."Processing Status", 'Create Imported Lines must succeed: ' + UsageDataImport."Reason (Preview)");
        UsageDataBlob.SetRange("Usage Data Import Entry No.", ImportEntryNo);
        Assert.RecordCount(UsageDataBlob, 1);
        UsageDataBlob.FindFirst();
        Assert.AreEqual(Enum::"Processing Status"::Ok, UsageDataBlob."Import Status", 'The parser must receive an Ok blob.');
        Assert.AreNotEqual('', UsageDataBlob."Data Hash Value", 'The blob must retain its data hash.');
        UsageDataBlob.CalcFields(Data);
        UsageDataBlob.Data.CreateInStream(InStr);
        InStr.ReadText(StoredContent);
        Assert.IsTrue(StrPos(StoredContent, 'SubscriptionHeaderNo;CustomerId') = 1, 'The original file header must be persisted.');
        UsageDataGenericImport.SetRange("Usage Data Import Entry No.", ImportEntryNo);
        Assert.RecordCount(UsageDataGenericImport, 1);
        UsageDataGenericImport.FindFirst();
        Assert.AreEqual(7, UsageDataGenericImport.Quantity, 'Quantity must be parsed from CSV.');
        Assert.AreEqual(70, UsageDataGenericImport.Amount, 'Amount must be parsed from CSV.');
        Assert.AreEqual('xsb49subscription', UsageDataGenericImport."Supp. Subscription ID", 'The source subscription ID must survive parsing.');
        Assert.AreEqual(SubscriptionHeader."No.", UsageDataGenericImport."Subscription Header No.", 'The Subscription column must be parsed.');
    end;

    [Test]
    procedure Scenario_AC08_ImportAndProcess_CreatesUsageDataBilling()
    var
        UsageDataSupplier: Record "Usage Data Supplier";
        UsageDataGenericImport: Record "Usage Data Generic Import";
        UsageDataBilling: Record "Usage Data Billing";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        CustomerContract: Record "Customer Subscription Contract";
        RequestJson: JsonObject;
        ImportResponse: JsonObject;
        ProcessResponse: JsonObject;
        SupplierSubscriptionId: Text[80];
        ImportEntryNo: Integer;
    begin
        // Issue #43, AC08 | Time: usage period is the work date month | Risk: None
        // [GIVEN] A usage-based customer line on a contract and a generic usage data supplier
        CreateUsageBasedContract(CustomerContract, SubscriptionHeader, SubscriptionLine);
        CreateGenericSupplier(UsageDataSupplier);
        SupplierSubscriptionId := CopyStr('XSUBID-' + SubscriptionHeader."No.", 1, MaxStrLen(SupplierSubscriptionId));

        // [WHEN] Subscription.Usage.ImportData imports a one-row file and processes the imported lines
        RequestJson.Add('supplierNo', UsageDataSupplier."No.");
        RequestJson.Add('fileName', 'xusage.csv');
        RequestJson.Add('content', UsageFile(SubscriptionHeader."No.", CustomerContract."Sell-to Customer No.", SupplierSubscriptionId, 5));
        RequestJson.Add('runProcessing', true);
        ImportResponse := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.ImportData", RequestJson);

        // [THEN] One imported line exists with the file's values
        ImportEntryNo := TestLibrary.ReadInteger(ImportResponse, 'usageDataImportEntryNo');
        Assert.AreEqual(1, TestLibrary.ReadInteger(ImportResponse, 'importedLineCount'), 'The file row must become one imported line. ' + TestLibrary.AsText(ImportResponse));
        UsageDataGenericImport.SetRange("Usage Data Import Entry No.", ImportEntryNo);
        UsageDataGenericImport.FindFirst();
        Assert.AreEqual(5, UsageDataGenericImport.Quantity, 'The quantity must be read from the file.');
        Assert.AreEqual(SupplierSubscriptionId, UsageDataGenericImport."Supp. Subscription ID", 'The supplier subscription must be read from the file.');

        // [WHEN] The supplier subscription is linked to the Subscription Line, as a user does on the
        // Usage Data Subscriptions page, and Subscription.Usage.Process runs its default steps
        LinkSupplierSubscription(UsageDataSupplier."No.", SupplierSubscriptionId, SubscriptionLine);
        Clear(RequestJson);
        RequestJson.Add('usageDataImportEntryNo', ImportEntryNo);
        ProcessResponse := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.Process", RequestJson);

        // [THEN] Usage Data Billing rows exist for the customer line and none is in error
        Assert.AreNotEqual(0, TestLibrary.ReadInteger(ProcessResponse, 'usageDataBillingCount'), 'Usage Data Billing rows must be created. ' + TestLibrary.AsText(ProcessResponse));
        Assert.AreEqual(0, TestLibrary.ReadInteger(ProcessResponse, 'usageDataBillingErrorCount'), 'No Usage Data Billing row may be in error.');
        UsageDataBilling.SetRange("Usage Data Import Entry No.", ImportEntryNo);
        UsageDataBilling.SetRange(Partner, Enum::"Service Partner"::Customer);
        UsageDataBilling.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        Assert.RecordIsNotEmpty(UsageDataBilling);
        UsageDataBilling.FindFirst();
        Assert.AreEqual(5, UsageDataBilling.Quantity, 'The billed quantity must be the imported one.');
        Assert.AreEqual(CustomerContract."No.", UsageDataBilling."Subscription Contract No.", 'The usage must be billed to the contract.');
    end;

    [Test]
    procedure Scenario_AC08_ImportData_WithoutContent_IsRefused()
    var
        UsageDataSupplier: Record "Usage Data Supplier";
        UsageDataImport: Record "Usage Data Import";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
    begin
        // Issue #43, AC08 refusal | Time: none | Risk: None
        // [GIVEN] A generic supplier
        CreateGenericSupplier(UsageDataSupplier);

        // [WHEN] ImportData sends neither content nor contentBase64
        RequestJson.Add('supplierNo', UsageDataSupplier."No.");
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.ImportData", RequestJson);

        // [THEN] The call is refused and no import is created
        TestLibrary.AssertRefusal(ResponseJson, 'MissingParameter', '"parameter":"content"');
        UsageDataImport.SetRange("Supplier No.", UsageDataSupplier."No.");
        Assert.RecordIsEmpty(UsageDataImport);
    end;

    [Test]
    procedure Scenario_AC08_Process_UnknownStep_IsRefused()
    var
        UsageDataSupplier: Record "Usage Data Supplier";
        RequestJson: JsonObject;
        Steps: JsonArray;
        ImportResponse: JsonObject;
        ProcessResponse: JsonObject;
    begin
        // Issue #43, AC08 edge case | Time: none | Risk: None
        // [GIVEN] An imported usage file
        CreateGenericSupplier(UsageDataSupplier);
        RequestJson.Add('supplierNo', UsageDataSupplier."No.");
        RequestJson.Add('content', UsageFile('', 'XNOCUST', 'XNOSUBID', 1));
        ImportResponse := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.ImportData", RequestJson);

        // [WHEN] Usage.Process names a step that does not exist
        Clear(RequestJson);
        RequestJson.Add('usageDataImportEntryNo', TestLibrary.ReadInteger(ImportResponse, 'usageDataImportEntryNo'));
        Steps.Add('XNotAStep');
        RequestJson.Add('steps', Steps);
        ProcessResponse := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.Process", RequestJson);

        // [THEN] The call is refused naming the step
        TestLibrary.AssertRefusal(ProcessResponse, 'InvalidParameter', 'XNotAStep');
    end;

    [Test]
    procedure Scenario_160AC02_UnlicensedDirectCall_IsRefused_EN()
    begin
        AssertProcessUnlicensedRefused(1033, LicenceRequiredEnLbl);
    end;

    [Test]
    procedure Scenario_160AC02_UnlicensedDirectCall_IsRefused_IS()
    begin
        AssertProcessUnlicensedRefused(1039, LicenceRequiredIsLbl);
    end;

    local procedure AssertProcessUnlicensedRefused(LanguageId: Integer; ExpectedLicenceError: Text)
    var
        UsageDataImport: Record "Usage Data Import";
        UsageDataBilling: Record "Usage Data Billing";
        TempArgument: Record "Message Argument ori" temporary;
        ProcessImpl: Codeunit "Sub Usg Process Impl ori";
        RequestJson: JsonObject;
        EntryNo: Integer;
        PreviousLanguage: Integer;
    begin
        // Issue #160, AC2 | Time: none | Risk: None
        // [GIVEN] An open usage import and an unlicensed temporary argument naming it
        PreviousLanguage := GlobalLanguage();
        UsageDataImport.Init();
        UsageDataImport."Supplier No." := 'XSBA160';
        UsageDataImport.Insert(true);
        EntryNo := UsageDataImport."Entry No.";
        Commit();
        GlobalLanguage(LanguageId);
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Usage.Process";
        TempArgument.Insert(true);
        RequestJson.Add('usageDataImportEntryNo', EntryNo);
        TempArgument.SetRequestJson(RequestJson);

        // [WHEN] OnRun is called directly [THEN] the licence error is raised and nothing is processed
        asserterror Codeunit.Run(Codeunit::"Sub Usg Process Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertImportUntouched(EntryNo);

        // [WHEN] ExecuteBifrostTask is called directly [THEN] the licence error is raised and nothing is processed
        asserterror ProcessImpl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertImportUntouched(EntryNo);

        // [WHEN] The public PerformWrite is called directly [THEN] the licence error is raised and nothing is processed
        asserterror ProcessImpl.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertImportUntouched(EntryNo);
        UsageDataBilling.SetRange("Usage Data Import Entry No.", EntryNo);
        Assert.RecordIsEmpty(UsageDataBilling);

        // Cleanup: the import was committed so the refusals could not roll it back
        UsageDataImport.Get(EntryNo);
        UsageDataImport.Delete(false);
        Commit();
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertImportUntouched(EntryNo: Integer)
    var
        UsageDataImport: Record "Usage Data Import";
    begin
        Assert.IsTrue(UsageDataImport.Get(EntryNo), 'The usage import must remain.');
        Assert.AreEqual(UsageDataImport."Processing Status"::None, UsageDataImport."Processing Status", 'An unlicensed call must not process the import.');
    end;

    /// <summary>
    /// #38 AC04: a supplier subscription connected through Subscription.Usage.ConnectSubscriptions lets
    /// Subscription.Usage.Process and Subscription.Billing.CreateProposal carry the usage through to a
    /// Billing Line. Microsoft stores the Billing Line on the Usage Data Billing row when the document is
    /// created, so the test also runs Subscription.Billing.CreateDocuments (unposted).
    /// </summary>
    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_38AC04_ConnectProcessPropose_LinksUsageToBillingLine()
    var
        UsageDataSupplier: Record "Usage Data Supplier";
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        UsageDataBilling: Record "Usage Data Billing";
        BillingLine: Record "Billing Line";
        BillingTemplate: Record "Billing Template";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        CustomerContract: Record "Customer Subscription Contract";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        EntryNos: JsonArray;
        SupplierSubscriptionId: Text[80];
        ImportEntryNo: Integer;
    begin
        // Issue #38, AC04 | Time: usage period and billing date are the work date month | Risk: None
        // [GIVEN] A usage-based customer line on a contract, and a one-row usage file imported for it
        CreateUsageBasedContract(CustomerContract, SubscriptionHeader, SubscriptionLine);
        CreateGenericSupplier(UsageDataSupplier);
        SupplierSubscriptionId := CopyStr('XSUB38-' + SubscriptionHeader."No.", 1, MaxStrLen(SupplierSubscriptionId));
        RequestJson.Add('supplierNo', UsageDataSupplier."No.");
        RequestJson.Add('fileName', 'xusage38.csv');
        RequestJson.Add('content', UsageFile(SubscriptionHeader."No.", CustomerContract."Sell-to Customer No.", SupplierSubscriptionId, 3));
        RequestJson.Add('runProcessing', true);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.ImportData", RequestJson);
        ImportEntryNo := TestLibrary.ReadInteger(ResponseJson, 'usageDataImportEntryNo');

        // [WHEN] The supplier subscription names the Subscription to connect, and ConnectSubscriptions connects it
        PrepareSupplierSubscriptionToConnect(UsageDataSupplier."No.", SupplierSubscriptionId, SubscriptionHeader."No.", UsageDataSubscription);
        Clear(RequestJson);
        EntryNos.Add(UsageDataSubscription."Entry No.");
        RequestJson.Add('entryNos', EntryNos);
        ResponseJson := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.ConnectSubscriptions", UsageDataSupplier."No.", RequestJson, false);
        TestLib.AssertSuccess(ResponseJson);
        Assert.AreEqual(1, TestLib.GetInteger(ResponseJson, 'connected'), 'The supplier subscription must be connected: ' + TestLibrary.AsText(ResponseJson));

        // [WHEN] Usage.Process runs its default stages
        Clear(RequestJson);
        RequestJson.Add('usageDataImportEntryNo', ImportEntryNo);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.Process", RequestJson);
        Assert.AreNotEqual(0, TestLibrary.ReadInteger(ResponseJson, 'usageDataBillingCount'), 'Usage Data Billing rows must be created. ' + TestLibrary.AsText(ResponseJson));
        Assert.AreEqual(0, TestLibrary.ReadInteger(ResponseJson, 'usageDataBillingErrorCount'), 'No Usage Data Billing row may be in error.');

        // [WHEN] Billing.CreateProposal runs a template covering the contract for the usage month
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Customer, CustomerContract."No.");
        Clear(RequestJson);
        RequestJson.Add('billingTemplateCode', BillingTemplate.Code);
        RequestJson.Add('billingDate', Format(CalcDate('<CM>', WorkDate()), 0, 9));
        RequestJson.Add('billingToDate', Format(CalcDate('<CM>', WorkDate()), 0, 9));
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.CreateProposal", RequestJson);

        // [THEN] A Billing Line exists for the usage-based line
        BillingLine.SetRange(Partner, Enum::"Service Partner"::Customer);
        BillingLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        BillingLine.SetRange("Subscription Line Entry No.", SubscriptionLine."Entry No.");
        Assert.IsFalse(BillingLine.IsEmpty(), 'The proposal must create a Billing Line for the usage-based line: ' + TestLibrary.AsText(ResponseJson));

        // [WHEN] Billing.CreateDocuments turns the proposal into an unposted invoice
        Clear(RequestJson);
        RequestJson.Add('billingTemplateCode', BillingTemplate.Code);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.CreateDocuments", RequestJson);
        Assert.AreEqual('Success', TestLibrary.ReadText(ResponseJson, 'status'), TestLibrary.AsText(ResponseJson));

        // [THEN] The Usage Data Billing row points at the Billing Line of the contract
        UsageDataBilling.SetRange("Usage Data Import Entry No.", ImportEntryNo);
        UsageDataBilling.SetRange(Partner, Enum::"Service Partner"::Customer);
        UsageDataBilling.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        UsageDataBilling.FindFirst();
        Assert.AreNotEqual(0, UsageDataBilling."Billing Line Entry No.", 'Usage Data Billing must point at the Billing Line.');
        BillingLine.Get(UsageDataBilling."Billing Line Entry No.");
        Assert.AreEqual(CustomerContract."No.", BillingLine."Subscription Contract No.", 'The Billing Line must belong to the contract.');
    end;

    /// <summary>#215 AC1, AC2: an import whose supplier subscriptions are not linked is an Error with the first failed line's reason, from both types.</summary>
    [Test]
    procedure Scenario_215AC01AC02_UnlinkedImport_ReportsFirstLineReason_EN()
    begin
        AssertUnlinkedImportReported(1033);
    end;

    [Test]
    procedure Scenario_215AC01AC02_UnlinkedImport_ReportsFirstLineReason_IS()
    begin
        AssertUnlinkedImportReported(1039);
    end;

    local procedure AssertUnlinkedImportReported(LanguageId: Integer)
    var
        UsageDataSupplier: Record "Usage Data Supplier";
        UsageDataImport: Record "Usage Data Import";
        UsageDataGenericImport: Record "Usage Data Generic Import";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        CustomerContract: Record "Customer Subscription Contract";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Steps: JsonArray;
        FirstId: Text[80];
        SecondId: Text[80];
        LineReason: Text;
        SecondRow: Text;
        ImportEntryNo: Integer;
        PreviousLanguage: Integer;
    begin
        // [GIVEN] A file with two rows whose supplier subscriptions are not linked to a Subscription Line
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        CreateUsageBasedContract(CustomerContract, SubscriptionHeader, SubscriptionLine);
        CreateGenericSupplier(UsageDataSupplier);
        FirstId := CopyStr('XSUB215A-' + SubscriptionHeader."No.", 1, MaxStrLen(FirstId));
        SecondId := CopyStr('XSUB215B-' + SubscriptionHeader."No.", 1, MaxStrLen(SecondId));
        SecondRow := UsageFile(SubscriptionHeader."No.", CustomerContract."Sell-to Customer No.", SecondId, 4);
        SecondRow := SecondRow.Substring(SecondRow.IndexOf('Amount' + LineEnd()) + 8);
        RequestJson.Add('supplierNo', UsageDataSupplier."No.");
        RequestJson.Add('content', UsageFile(SubscriptionHeader."No.", CustomerContract."Sell-to Customer No.", FirstId, 5) + SecondRow);
        RequestJson.Add('runProcessing', true);

        // [WHEN] ImportData imports and processes it
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.ImportData", RequestJson);

        // [THEN] The call succeeds, and reports the error with the whole reason of the first failed line
        TestLib.AssertSuccess(ResponseJson);
        Assert.AreEqual(2, TestLibrary.ReadInteger(ResponseJson, 'importedLineCount'), TestLibrary.AsText(ResponseJson));
        ImportEntryNo := TestLibrary.ReadInteger(ResponseJson, 'usageDataImportEntryNo');
        LineReason := FirstLineReason(ImportEntryNo);
        Assert.IsTrue(LineReason.ToLower().Contains(FirstId.ToLower()), 'The line reason must name the unlinked supplier subscription: ' + LineReason);
        Assert.AreEqual('Error', TestLibrary.ReadText(ResponseJson, 'processingStatus'), TestLibrary.AsText(ResponseJson));
        Assert.AreEqual(LineReason, TestLibrary.ReadText(ResponseJson, 'reason'), 'ImportData must return the first failed line''s reason.');
        UsageDataImport.Get(ImportEntryNo);
        Assert.AreNotEqual(Enum::"Processing Status"::Error, UsageDataImport."Processing Status", 'The reported error must come from the line; the stored import is not changed.');

        // [WHEN] Process runs Process Imported Lines on the same import
        Clear(RequestJson);
        Steps.Add('ProcessImportedLines');
        RequestJson.Add('usageDataImportEntryNo', ImportEntryNo);
        RequestJson.Add('steps', Steps);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.Process", RequestJson);

        // [THEN] The step is an Error with the same kind of reason
        TestLib.AssertSuccess(ResponseJson);
        AssertStep(ResponseJson, 0, 'Error', FirstLineReason(ImportEntryNo));
        Assert.AreEqual('Error', TestLibrary.ReadText(ResponseJson, 'processingStatus'), TestLibrary.AsText(ResponseJson));

        // [WHEN] Only the first supplier subscription is linked
        LinkSupplierSubscription(UsageDataSupplier."No.", FirstId, SubscriptionLine);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.Process", RequestJson);

        // [THEN] The reason is now that of the second line, the only failed one
        LineReason := FirstLineReason(ImportEntryNo);
        Assert.IsTrue(LineReason.ToLower().Contains(SecondId.ToLower()), 'The second line must be the failed one: ' + LineReason);
        AssertStep(ResponseJson, 0, 'Error', LineReason);

        // [WHEN] The failed row is removed and the default steps run
        UsageDataGenericImport.SetRange("Usage Data Import Entry No.", ImportEntryNo);
        UsageDataGenericImport.SetRange("Processing Status", Enum::"Processing Status"::Error);
        UsageDataGenericImport.DeleteAll(false);
        Clear(RequestJson);
        RequestJson.Add('usageDataImportEntryNo', ImportEntryNo);
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.Process", RequestJson);

        // [THEN] No step is in Error and every reason is empty
        AssertStep(ResponseJson, 0, '', '');
        AssertStep(ResponseJson, 1, '', '');
        AssertStep(ResponseJson, 2, '', '');
        Assert.AreNotEqual('Error', TestLibrary.ReadText(ResponseJson, 'processingStatus'), TestLibrary.AsText(ResponseJson));
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>#215 AC2: when Microsoft's codeunit itself fails and nothing is stored, the step is an Error with the caught error text.</summary>
    [Test]
    procedure Scenario_215AC02_NativeFailure_IsErrorWithCaughtText()
    var
        UsageDataImport: Record "Usage Data Import";
        RequestJson: JsonObject;
        ResponseJson: JsonObject;
        Steps: JsonArray;
        StepsToken: JsonToken;
        StepToken: JsonToken;
    begin
        // [GIVEN] An import whose supplier does not exist, so Microsoft's dispatcher raises an error
        UsageDataImport.Init();
        UsageDataImport."Supplier No." := 'XS215NOSUPPLIER';
        UsageDataImport.Insert(false);
        Steps.Add('ProcessImportedLines');
        RequestJson.Add('usageDataImportEntryNo', UsageDataImport."Entry No.");
        RequestJson.Add('steps', Steps);

        // [WHEN] The step runs
        ResponseJson := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Usage.Process", RequestJson);

        // [THEN] The failed run is not hidden behind the blank stored status
        TestLib.AssertSuccess(ResponseJson);
        ResponseJson.Get('steps', StepsToken);
        StepsToken.AsArray().Get(0, StepToken);
        Assert.AreEqual('Error', TestLibrary.ReadText(StepToken.AsObject(), 'status'), TestLibrary.AsText(ResponseJson));
        Assert.IsTrue(TestLibrary.ReadText(StepToken.AsObject(), 'reason').Contains('XS215NOSUPPLIER'), TestLibrary.AsText(ResponseJson));
        Assert.AreEqual('Error', TestLibrary.ReadText(ResponseJson, 'processingStatus'), TestLibrary.AsText(ResponseJson));
        UsageDataImport.Get(UsageDataImport."Entry No.");
        Assert.AreEqual(Enum::"Processing Status"::None, UsageDataImport."Processing Status", 'The stored status must stay as Microsoft left it.');
        UsageDataImport.Delete(false);
    end;

    /// <summary>Checks one reported step; an empty status means any status but Error.</summary>
    local procedure AssertStep(ResponseJson: JsonObject; Index: Integer; ExpectedStatus: Text; ExpectedReason: Text)
    var
        StepsToken: JsonToken;
        StepToken: JsonToken;
    begin
        Assert.IsTrue(ResponseJson.Get('steps', StepsToken), 'Steps must be reported: ' + TestLibrary.AsText(ResponseJson));
        StepsToken.AsArray().Get(Index, StepToken);
        if ExpectedStatus = '' then
            Assert.AreNotEqual('Error', TestLibrary.ReadText(StepToken.AsObject(), 'status'), TestLibrary.AsText(ResponseJson))
        else
            Assert.AreEqual(ExpectedStatus, TestLibrary.ReadText(StepToken.AsObject(), 'status'), TestLibrary.AsText(ResponseJson));
        Assert.AreEqual(ExpectedReason, TestLibrary.ReadText(StepToken.AsObject(), 'reason'), TestLibrary.AsText(ResponseJson));
    end;

    local procedure FirstLineReason(ImportEntryNo: Integer) ReasonText: Text
    var
        UsageDataGenericImport: Record "Usage Data Generic Import";
        ReasonStream: InStream;
    begin
        UsageDataGenericImport.SetRange("Usage Data Import Entry No.", ImportEntryNo);
        UsageDataGenericImport.SetRange("Processing Status", Enum::"Processing Status"::Error);
        Assert.IsTrue(UsageDataGenericImport.FindFirst(), 'An imported line must be in Error.');
        UsageDataGenericImport.CalcFields(Reason);
        UsageDataGenericImport.Reason.CreateInStream(ReasonStream, TextEncoding::UTF8);
        ReasonStream.ReadText(ReasonText);
        Assert.AreNotEqual('', ReasonText, 'Microsoft must store a reason on the failed line.');
    end;

    local procedure LineEnd() Result: Text[2]
    begin
        Result[1] := 13;
        Result[2] := 10;
    end;

    local procedure PrepareSupplierSubscriptionToConnect(SupplierNo: Code[20]; SupplierSubscriptionId: Text[80]; SubscriptionHeaderNo: Code[20]; var UsageDataSubscription: Record "Usage Data Supp. Subscription")
    var
        UsageDataSupplierReference: Record "Usage Data Supplier Reference";
    begin
        // The generic import creates the supplier subscription; seed it only when this Business Central does not.
        UsageDataSubscription.SetRange("Supplier No.", SupplierNo);
        UsageDataSubscription.SetRange("Supplier Reference", LowerCase(SupplierSubscriptionId));
        if not UsageDataSubscription.FindFirst() then begin
            UsageDataSupplierReference.SetRange("Supplier No.", SupplierNo);
            UsageDataSupplierReference.SetRange(Type, Enum::"Usage Data Reference Type"::Subscription);
            UsageDataSupplierReference.SetRange("Supplier Reference", LowerCase(SupplierSubscriptionId));
            if not UsageDataSupplierReference.FindFirst() then begin
                UsageDataSupplierReference.Init();
                UsageDataSupplierReference."Entry No." := 0;
                UsageDataSupplierReference."Supplier No." := SupplierNo;
                UsageDataSupplierReference.Type := Enum::"Usage Data Reference Type"::Subscription;
                UsageDataSupplierReference.Validate("Supplier Reference", SupplierSubscriptionId);
                UsageDataSupplierReference.Insert(false);
            end;
            UsageDataSubscription.Init();
            UsageDataSubscription."Entry No." := 0;
            UsageDataSubscription."Supplier No." := SupplierNo;
            UsageDataSubscription.Validate("Supplier Reference", UsageDataSupplierReference."Supplier Reference");
            UsageDataSubscription."Supplier Reference Entry No." := UsageDataSupplierReference."Entry No.";
            UsageDataSubscription.Insert(false);
        end;
        // As a user does on the Usage Data Subscriptions page, or a caller with Data.Records.Set.
        UsageDataSubscription."Connect to Sub. Header No." := SubscriptionHeaderNo;
        UsageDataSubscription."Connect to Sub. Header Method" := Enum::"Connect To SO Method"::"Existing Service Commitments";
        UsageDataSubscription.Modify(false);
        Commit();
    end;

    local procedure CreateUsageBasedContract(var CustomerContract: Record "Customer Subscription Contract"; var SubscriptionHeader: Record "Subscription Header"; var SubscriptionLine: Record "Subscription Line")
    var
        Customer: Record Microsoft.Sales.Customer.Customer;
        Item: Record Microsoft.Inventory.Item.Item;
        SubscriptionPackage: Record "Subscription Package";
    begin
        TestLibrary.CreateCustomer(Customer);
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreatePackage(SubscriptionPackage, false, false, false);
        TestLibrary.AddUsageBasedCustomerLine(SubscriptionPackage.Code);
        TestLibrary.SetContractAccounts(Customer."Gen. Bus. Posting Group", Item."Gen. Prod. Posting Group");
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", Customer."No.");
        TestLibrary.RunLineCreate(SubscriptionHeader."No.", SubscriptionPackage.Code, CalcDate('<-CM>', WorkDate()), 0D);
        TestLibrary.CreateCustomerContract(CustomerContract, Customer."No.");
        TestLibrary.RunGetLines(Enum::"Message Type ori"::"Subscription.Contract.GetLines", CustomerContract."No.");
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        SubscriptionLine.FindFirst();
    end;

    local procedure CreateGenericSupplier(var UsageDataSupplier: Record "Usage Data Supplier")
    var
        GenericImportSettings: Record "Generic Import Settings";
    begin
        TestLibrary.InitSubscriptionBilling();
        UsageDataSupplier.Init();
        UsageDataSupplier."No." := CopyStr(LibraryUtility.GenerateRandomCode20(UsageDataSupplier.FieldNo("No."), Database::"Usage Data Supplier"), 1, MaxStrLen(UsageDataSupplier."No."));
        UsageDataSupplier.Description := UsageDataSupplier."No.";
        UsageDataSupplier.Type := Enum::"Usage Data Supplier Type"::Generic;
        UsageDataSupplier."Unit Price from Import" := true;
        UsageDataSupplier."Vendor Invoice per" := Enum::"Vendor Invoice Per"::Import;
        UsageDataSupplier.Insert(false);

        GenericImportSettings.Init();
        GenericImportSettings."Usage Data Supplier No." := UsageDataSupplier."No.";
        GenericImportSettings."Create Customers" := true;
        GenericImportSettings."Create Supplier Subscriptions" := true;
        GenericImportSettings."Data Exchange Definition" := CreateDataExchangeDefinition();
        GenericImportSettings.Insert(false);
    end;

    /// <summary>A semicolon separated file with one header line and columns mapped one to one on Usage Data Generic Import.</summary>
    local procedure CreateDataExchangeDefinition(): Code[20]
    var
        DataExchDef: Record "Data Exch. Def";
        DataExchLineDef: Record "Data Exch. Line Def";
        DataExchMapping: Record "Data Exch. Mapping";
        UsageDataGenericImport: Record "Usage Data Generic Import";
        LineDefCode: Code[20];
        ColumnFields: List of [Integer];
        GenericImportMappingsCodeunitId: Integer;
        FieldNo: Integer;
        ColumnNo: Integer;
    begin
        DataExchDef.Init();
        DataExchDef.Code := CopyStr(LibraryUtility.GenerateRandomCode20(DataExchDef.FieldNo(Code), Database::"Data Exch. Def"), 1, MaxStrLen(DataExchDef.Code));
        DataExchDef.Name := DataExchDef.Code;
        DataExchDef."File Type" := DataExchDef."File Type"::"Variable Text";
        DataExchDef.Type := Enum::"Data Exchange Definition Type"::"Generic Import";
        DataExchDef."Reading/Writing XMLport" := Xmlport::"Data Exch. Import - CSV";
        DataExchDef."File Encoding" := DataExchDef."File Encoding"::"UTF-8";
        DataExchDef."Column Separator" := DataExchDef."Column Separator"::Semicolon;
        DataExchDef."Header Lines" := 1;
        DataExchDef.Insert(false);

        LineDefCode := 'XUSAGE';
        DataExchLineDef.InsertRec(DataExchDef.Code, LineDefCode, LineDefCode, 0);

        ColumnFields := FileColumns();
        GenericImportMappingsCodeunitId := 8030;
        DataExchMapping.InsertRec(DataExchDef.Code, LineDefCode, Database::"Usage Data Generic Import", LineDefCode, GenericImportMappingsCodeunitId, 0, 0);
        foreach FieldNo in ColumnFields do begin
            ColumnNo += 1;
            InsertColumn(DataExchDef.Code, LineDefCode, ColumnNo, FieldNo, UsageDataGenericImport);
        end;
        exit(DataExchDef.Code);
    end;

    local procedure InsertColumn(DataExchDefCode: Code[20]; LineDefCode: Code[20]; ColumnNo: Integer; FieldNo: Integer; UsageDataGenericImport: Record "Usage Data Generic Import")
    var
        DataExchColumnDef: Record "Data Exch. Column Def";
        DataExchFieldMapping: Record "Data Exch. Field Mapping";
        RecordRef: RecordRef;
        FieldRef: FieldRef;
        DataType: Option Text,Date,Decimal,DateTime;
        DataFormat: Text[100];
    begin
        RecordRef.GetTable(UsageDataGenericImport);
        FieldRef := RecordRef.Field(FieldNo);
        DataType := DataType::Text;
        DataFormat := '';
        if FieldRef.Type = FieldType::Date then begin
            DataType := DataType::Date;
            DataFormat := 'yyyy-MM-dd';
        end;
        if FieldRef.Type = FieldType::Decimal then
            DataType := DataType::Decimal;
        DataExchColumnDef.InsertRecordForImport(DataExchDefCode, LineDefCode, ColumnNo, CopyStr(FieldRef.Name, 1, MaxStrLen(DataExchColumnDef.Name)), '', true, DataType, DataFormat, 'en-US');
        DataExchFieldMapping.InsertRec(DataExchDefCode, LineDefCode, Database::"Usage Data Generic Import", ColumnNo, FieldNo, true, 1);
    end;

    local procedure FileColumns() Columns: List of [Integer]
    var
        UsageDataGenericImport: Record "Usage Data Generic Import";
    begin
        Columns.Add(UsageDataGenericImport.FieldNo("Subscription Header No."));
        Columns.Add(UsageDataGenericImport.FieldNo("Customer ID"));
        Columns.Add(UsageDataGenericImport.FieldNo("Customer Name"));
        Columns.Add(UsageDataGenericImport.FieldNo("Supp. Subscription ID"));
        Columns.Add(UsageDataGenericImport.FieldNo("Supp. Subscription Name"));
        Columns.Add(UsageDataGenericImport.FieldNo("Supp. Subscription Start Date"));
        Columns.Add(UsageDataGenericImport.FieldNo("Supp. Subscription End Date"));
        Columns.Add(UsageDataGenericImport.FieldNo("Billing Period Start Date"));
        Columns.Add(UsageDataGenericImport.FieldNo("Billing Period End Date"));
        Columns.Add(UsageDataGenericImport.FieldNo("Product ID"));
        Columns.Add(UsageDataGenericImport.FieldNo("Product Name"));
        Columns.Add(UsageDataGenericImport.FieldNo(Cost));
        Columns.Add(UsageDataGenericImport.FieldNo(Price));
        Columns.Add(UsageDataGenericImport.FieldNo(Quantity));
        Columns.Add(UsageDataGenericImport.FieldNo("Cost Amount"));
        Columns.Add(UsageDataGenericImport.FieldNo(Amount));
    end;

    local procedure UsageFile(SubscriptionHeaderNo: Text; CustomerId: Text; SupplierSubscriptionId: Text; Quantity: Integer) Content: Text
    var
        StartDate: Text;
        EndDate: Text;
        CrLf: Text[2];
    begin
        CrLf[1] := 13;
        CrLf[2] := 10;
        StartDate := Format(CalcDate('<-CM>', WorkDate()), 0, 9);
        EndDate := Format(CalcDate('<CM>', WorkDate()), 0, 9);
        Content := 'SubscriptionHeaderNo;CustomerId;CustomerName;SubscriptionId;SubscriptionName;SubscriptionStart;SubscriptionEnd;PeriodStart;PeriodEnd;ProductId;ProductName;Cost;Price;Quantity;CostAmount;Amount' + CrLf;
        Content += SubscriptionHeaderNo + ';' + CustomerId + ';XUSAGE CUSTOMER;' + SupplierSubscriptionId + ';XUSAGE SUBSCRIPTION;' + StartDate + ';' + EndDate + ';' + StartDate + ';' + EndDate +
            ';XPRODUCT;XUSAGE PRODUCT;6;10;' + Format(Quantity, 0, 9) + ';' + Format(6 * Quantity, 0, 9) + ';' + Format(10 * Quantity, 0, 9) + CrLf;
    end;

    local procedure LinkSupplierSubscription(SupplierNo: Code[20]; SupplierSubscriptionId: Text[80]; var SubscriptionLine: Record "Subscription Line")
    var
        UsageDataSupplierReference: Record "Usage Data Supplier Reference";
    begin
        UsageDataSupplierReference.SetRange("Supplier No.", SupplierNo);
        UsageDataSupplierReference.SetRange(Type, Enum::"Usage Data Reference Type"::Subscription);
        // Microsoft stores supplier references in lower case.
        UsageDataSupplierReference.SetRange("Supplier Reference", LowerCase(SupplierSubscriptionId));
        if not UsageDataSupplierReference.FindFirst() then begin
            UsageDataSupplierReference.Init();
            UsageDataSupplierReference."Entry No." := 0;
            UsageDataSupplierReference."Supplier No." := SupplierNo;
            UsageDataSupplierReference.Type := Enum::"Usage Data Reference Type"::Subscription;
            UsageDataSupplierReference.Validate("Supplier Reference", SupplierSubscriptionId);
            UsageDataSupplierReference.Insert(false);
        end;
        SubscriptionLine.Get(SubscriptionLine."Entry No.");
        SubscriptionLine."Supplier Reference Entry No." := UsageDataSupplierReference."Entry No.";
        SubscriptionLine.Modify(false);
    end;

    [MessageHandler]
    procedure DocumentsCreatedMessageHandler(Message: Text[1024])
    begin
        // Microsoft's Create Billing Documents reports what it created; an API session shows no message.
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

    /// <summary>#216 AC3: execute the actual decoded published example, replacing identifiers only.</summary>
    [Test]
    procedure Scenario_216_PublishedUsageExample()
    var
        UsageDataSupplier: Record "Usage Data Supplier";
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        GenericImport: Record "Usage Data Generic Import";
        ImportImpl: Codeunit "Sub Usg Import Impl ori";
        Examples: JsonArray;
        ExampleToken: JsonToken;
        RequestToken: JsonToken;
        DataToken: JsonToken;
        ContentToken: JsonToken;
        Request: JsonObject;
        Response: JsonObject;
        DeleteRequest: JsonObject;
        Content: Text;
        SupplierSubscriptionId: Text[80];
        PreviousWorkDate: Date;
        ImportEntryNo: Integer;
    begin
        // [GIVEN] The fixture and work date match the published August 2026 period.
        PreviousWorkDate := WorkDate();
        WorkDate(20260801D);
        CreateUsageBasedContract(CustomerContract, SubscriptionHeader, SubscriptionLine);
        CreateGenericSupplier(UsageDataSupplier);
        SupplierSubscriptionId := CopyStr(LowerCase('X216-' + SubscriptionHeader."No."), 1, MaxStrLen(SupplierSubscriptionId));
        LinkSupplierSubscription(UsageDataSupplier."No.", SupplierSubscriptionId, SubscriptionLine);
        ImportImpl.GetExamples(Examples);
        Examples.Get(0, ExampleToken);
        ExampleToken.AsObject().Get('request', RequestToken);
        RequestToken.AsObject().Get('data', DataToken);
        Request := DataToken.AsObject();
        Request.Get('content', ContentToken);
        Content := ContentToken.AsValue().AsText();
        // Only record identifiers change; dates, line endings and numeric values are the published ones.
        Content := Content.Replace('SUB00010', SubscriptionHeader."No.");
        Content := Content.Replace('CUST0010', CustomerContract."Sell-to Customer No.");
        Content := Content.Replace('XSUB0010', SupplierSubscriptionId);
        Request.Replace('content', Content);
        // [WHEN] The public dispatcher imports and processes the decoded example.
        Response := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.ImportData", UsageDataSupplier."No.", Request, false, GlobalLanguage());
        // [THEN] The actual parsed row is processed and connected, without a row-level error.
        Assert.AreEqual('Success', TestLibrary.ReadText(Response, 'status'), TestLibrary.AsText(Response));
        Assert.AreEqual('None', TestLibrary.ReadText(Response, 'processingStatus'), 'The generic processor sets line status, not the import header status.');
        Assert.AreEqual(1, TestLibrary.ReadInteger(Response, 'importedLineCount'), 'The published example contains one data row.');
        ImportEntryNo := TestLibrary.ReadInteger(Response, 'usageDataImportEntryNo');
        GenericImport.SetRange("Usage Data Import Entry No.", ImportEntryNo);
        Assert.RecordCount(GenericImport, 1);
        GenericImport.FindFirst();
        Assert.AreEqual(Enum::"Processing Status"::Ok, GenericImport."Processing Status", 'The actual imported row must be processed without errors.');
        Assert.AreEqual(10, GenericImport.Quantity, 'Keep the published quantity.');
        Assert.AreEqual(100, GenericImport.Amount, 'Keep the published amount.');
        Assert.AreEqual(SubscriptionHeader."No.", GenericImport."Subscription Header No.", 'Resolve the connected subscription.');
        // [THEN] The documented delete operation removes the import and its derived rows.
        DeleteRequest.Add('usageDataImportEntryNo', ImportEntryNo);
        DeleteRequest.Add('mode', 'deleteImport');
        Response := TestLib.Invoke(Enum::"Message Type ori"::"Subscription.Usage.DeleteData", '', DeleteRequest, false, GlobalLanguage());
        Assert.AreEqual('Success', TestLibrary.ReadText(Response, 'status'), TestLibrary.AsText(Response));
        Assert.RecordIsEmpty(GenericImport);
        WorkDate(PreviousWorkDate);
    end;
}
