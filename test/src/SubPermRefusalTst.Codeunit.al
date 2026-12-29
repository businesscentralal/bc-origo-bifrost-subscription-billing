namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Finance.Currency;
using Microsoft.Finance.GeneralLedger.Journal;
using Microsoft.Finance.GeneralLedger.Ledger;
using Microsoft.Inventory.Item;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Document;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using System.Reflection;
using System.Security.AccessControl;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;
using System.Threading;

/// <summary>
/// Issue #218: a caller without the Business Central rights, or without the Bifrost rights, is refused by each of the 31
/// Subscription types that had no such test, the refusal holds no record data, and nothing is written.
/// The missing Business Central right is tested with live calls: a valid request for a seeded record through the public
/// dispatcher. The control tests send the same requests with both rights, so a refusal can only come from the missing right.
/// The missing Bifrost right is tested with the same requests in codeunit 95701 "Sub Bifrost Refusal Tst ori",
/// which uses the fixtures and checks of this codeunit.
/// </summary>
codeunit 95738 "Sub Perm Refusal Tst ori"
{
    Subtype = Test;
    TestPermissions = Restrictive;

    var
        Customer: Record Customer;
        CustomerContract: Record "Customer Subscription Contract";
        Item: Record Item;
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        SubscriptionPackage: Record "Subscription Package";
        Vendor: Record Vendor;
        VendorContract: Record "Vendor Subscription Contract";
        Assert: Codeunit "Library Assert";
        LibraryERM: Codeunit "Library - ERM";
        LibrarySales: Codeunit "Library - Sales";
        LowerPermissions: Codeunit "Library - Lower Permissions";
        PermissionsMock: Codeunit "Permissions Mock";
        TestLib: Codeunit "Sub Test Lib ori";
        TestLibrary: Codeunit "Sub Test Library ori";
        Answer: JsonObject;
        Markers: List of [Text];
        SeededFrom: DateTime;
        ForeignLineTok: Label 'XPERM218', Locked = true;
        AnsweredTok: Label 'XPERM218ANSWERED', Locked = true;
        BifrostFullTok: Label 'BIFROST Full ori', Locked = true;
        PostingSetTok: Label 'BIFROST SubPost ori', Locked = true;
        BifrostReadTok: Label 'BIFROST Read ori', Locked = true;
        // Microsoft's role for the Subscription Billing tables. The D365 sets are not used here: they grant execute on every codeunit.
        SubscriptionBillingTok: Label 'Sub. Billing Admin', Locked = true;
        BusinessFullTok: Label 'D365 BUS FULL ACCESS', Locked = true;
        TestRightsTok: Label 'Sub Perm Refusal ori', Locked = true;
        // Price and cost no other record has; the answer is searched for the digits, whatever the separators are.
        SeededPriceTok: Label '739157', Locked = true;
        SeededCostTok: Label '481329', Locked = true;

    // AC1/AC2, case A: each type refuses a caller who holds the Bifrost right but not the Business Central right.

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_218AC01_Refused_Billing()
    begin
        CheckRefusals(BillingTypes());
    end;

    [Test]
    procedure Scenario_218AC01_Refused_CustomerContract()
    begin
        CheckRefusals(CustomerContractTypes());
    end;

    [Test]
    procedure Scenario_218AC01_Refused_VendorContract()
    begin
        CheckRefusals(VendorContractTypes());
    end;

    [Test]
    procedure Scenario_218AC01_Refused_Usage()
    begin
        CheckRefusals(UsageTypes());
    end;

    [Test]
    procedure Scenario_218AC01_Refused_PriceUpdateAndRenewal()
    begin
        CheckRefusals(PriceUpdateAndRenewalTypes());
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_218AC01_Refused_LineImportDeferralAnalysis()
    begin
        CheckRefusals(LineImportDeferralAnalysisTypes());
    end;

    /// <summary>
    /// Case B on the permission sets: the Bifrost read set and Microsoft's Subscription Billing role grant execute on none
    /// of the 31 handlers, and the full Bifrost set grants each of them. The value of a type is the number of its handler.
    /// </summary>
    [Test]
    procedure Scenario_218AC01_ReadSet_GrantsNoHandler()
    var
        Failures: TextBuilder;
        TypeName: Text;
    begin
        foreach TypeName in AllTypes() do begin
            if GrantsExecute(BifrostReadTok, TypeByName(TypeName).AsInteger()) then
                AddFailure(Failures, TypeName, 'is granted by', BifrostReadTok);
            if GrantsExecute(SubscriptionBillingTok, TypeByName(TypeName).AsInteger()) then
                AddFailure(Failures, TypeName, 'is granted by', SubscriptionBillingTok);
            if not GrantsExecute(BifrostFullTok, TypeByName(TypeName).AsInteger()) then
                AddFailure(Failures, TypeName, 'is not granted by', BifrostFullTok);
        end;
        Assert.AreEqual('', Failures.ToText(), 'Only the full Bifrost set may grant the handlers.');
    end;

    /// <summary>AC3: a read type refuses in Icelandic.</summary>
    [Test]
    procedure Scenario_218AC03_PreviewInvoice_Icelandic_IsRefused()
    begin
        CheckIcelandicRefusal('Subscription.Contract.PreviewInvoice');
    end;

    /// <summary>AC3: a write type refuses in Icelandic.</summary>
    [Test]
    procedure Scenario_218AC03_CreateInvoice_Icelandic_IsRefused()
    begin
        CheckIcelandicRefusal('Subscription.Contract.CreateInvoice');
    end;

    // Control: the same requests succeed for a caller with both rights, so the refusals above are about permissions.

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_218AC01_Permitted_Billing()
    begin
        CheckPermitted(BillingTypes());
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_218AC01_Permitted_CustomerContract()
    begin
        CheckPermitted(CustomerContractTypes());
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_218AC01_Permitted_VendorContract()
    begin
        CheckPermitted(VendorContractTypes());
    end;

    [Test]
    procedure Scenario_218AC01_Permitted_Usage()
    begin
        CheckPermitted(UsageTypes());
    end;

    [Test]
    procedure Scenario_218AC01_Permitted_PriceUpdateAndRenewal()
    begin
        CheckPermitted(PriceUpdateAndRenewalTypes());
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure Scenario_218AC01_Permitted_LineImportDeferralAnalysis()
    begin
        CheckPermitted(LineImportDeferralAnalysisTypes());
    end;

    /// <summary>Clarification 2: a permitted caller who is not SUPER performs a price update with the correct expectedCount.</summary>
    [Test]
    procedure Scenario_218_PriceUpdatePerform_WithExpectedCount_IsNotRefused()
    var
        ContractPriceUpdateLine: Record "Sub. Contr. Price Update Line";
        Request: JsonObject;
        ErrorText: Text;
    begin
        Initialize();
        // [GIVEN] A price update proposal and the number of its lines
        Seed(Enum::"Message Type ori"::"Subscription.PriceUpdate.Perform", Request);
        ContractPriceUpdateLine.SetRange("Price Update Template Code", CopyStr(ReadText(Request, 'priceUpdateTemplateCode'), 1, MaxStrLen(ContractPriceUpdateLine."Price Update Template Code")));
        Request.Add('expectedCount', ContractPriceUpdateLine.Count());
        // [WHEN] A business user with the full Bifrost set performs it
        ErrorText := Call(Enum::"Message Type ori"::"Subscription.PriceUpdate.Perform", Request, BusinessFullTok, BifrostFullTok, 0);
        // [THEN] It is performed
        Assert.AreEqual(AnsweredTok, ErrorText, 'The dispatcher must answer.');
        TestLib.AssertSuccess(Answer);
        Assert.RecordIsEmpty(ContractPriceUpdateLine);
    end;

    /// <summary>Accepts the message Microsoft shows after it created billing documents.</summary>
    /// <param name="Message">The message text.</param>
    [MessageHandler]
    procedure DocumentsCreatedMessageHandler(Message: Text[1024])
    begin
    end;

    local procedure CheckRefusals(TypeNames: List of [Text])
    var
        Failures: TextBuilder;
        TypeName: Text;
    begin
        Initialize();
        foreach TypeName in TypeNames do
            CheckRefusal(TypeName, 0, Failures);
        Assert.AreEqual('', Failures.ToText(), 'Every type must refuse a caller without the right, show no record data and write nothing.');
    end;

    local procedure CheckIcelandicRefusal(TypeName: Text)
    var
        Failures: TextBuilder;
    begin
        Initialize();
        // [GIVEN] A valid request for a seeded contract
        // [WHEN] A caller without the Business Central right sends it in Icelandic
        CheckRefusal(TypeName, 1039, Failures);
        // [THEN] It is refused as in English, and the message was processed in Icelandic
        Assert.AreEqual('', Failures.ToText(), 'The type must refuse in Icelandic as well.');
        AssertMessageRowsStoreLanguage(TypeByName(TypeName), 1039);
    end;

    /// <summary>Case A: a caller with only the full Bifrost set, and so no Subscription Billing table, sends a valid request for a seeded record.</summary>
    local procedure CheckRefusal(TypeName: Text; LanguageId: Integer; var Failures: TextBuilder)
    var
        Before: Dictionary of [Integer, Text];
        MessageType: Enum "Message Type ori";
        Request: JsonObject;
        ErrorText: Text;
    begin
        // [GIVEN] A valid request for a seeded record
        MessageType := TypeByName(TypeName);
        Seed(MessageType, Request);
        TakeSnapshot(Before);

        // [WHEN] The caller without the Business Central right sends it
        ErrorText := Call(MessageType, Request, BifrostFullTok, '', LanguageId);

        // [THEN] The answer is an Error that names the missing right and shows no record data, and nothing is written
        if ErrorText = AnsweredTok then
            CheckAnswer(TypeName, Request, Failures)
        else
            AddFailure(Failures, TypeName, 'raised an error instead of an answer', ErrorText);
        CheckNothingWritten(TypeName, Before, Failures);
    end;

    /// <summary>Case B for a list of types: Business Central rights without the Bifrost right.</summary>
    /// <param name="TypeNames">The types to call.</param>
    internal procedure CheckBifrostRefusals(TypeNames: List of [Text])
    var
        NoParameters: JsonObject;
        Failures: TextBuilder;
        TypeName: Text;
    begin
        Initialize();
        // The read set does not grant Foundation's own message processing either. It is used once with full rights here, so the
        // refusals below come from the handler of each type and not from Foundation.
        TestLib.AssertSuccess(TestLib.Invoke(Enum::"Message Type ori"::"Help.WhoAmI.Get", '', NoParameters, false));
        foreach TypeName in TypeNames do
            CheckBifrostRefusal(TypeName, Failures);
        Assert.AreEqual('', Failures.ToText(), 'Every type must refuse a caller without the Bifrost right, show no record data and write nothing.');
    end;

    /// <summary>Case B: a caller with the Subscription Billing tables and only the Bifrost read set sends a valid request for a seeded record.</summary>
    local procedure CheckBifrostRefusal(TypeName: Text; var Failures: TextBuilder)
    var
        Before: Dictionary of [Integer, Text];
        MessageType: Enum "Message Type ori";
        Request: JsonObject;
        ErrorText: Text;
        ShownText: Text;
    begin
        // [GIVEN] A valid request for a seeded record
        MessageType := TypeByName(TypeName);
        Seed(MessageType, Request);
        TakeSnapshot(Before);

        // [WHEN] The caller without the Bifrost right sends it
        ErrorText := Call(MessageType, Request, SubscriptionBillingTok, BifrostReadTok, 0);

        // [THEN] It is refused, as an Error answer with the keys of a refusal or as an error raised by the dispatcher
        ShownText := ErrorText;
        if ErrorText = AnsweredTok then begin
            ShownText := AsText(Answer);
            if ReadText(Answer, 'status') <> 'Error' then
                AddFailure(Failures, TypeName, 'was not refused', ShownText);
            CheckKeys(TypeName, Answer, Failures);
        end;
        // [THEN] The refusal names the handler of the type and shows no record data, and nothing is written
        if not ShownText.Contains(HandlerName(MessageType)) then
            AddFailure(Failures, TypeName, 'does not name its handler', ShownText);
        CheckNoRecordData(TypeName, Request, ShownText, Failures);
        CheckNothingWritten(TypeName, Before, Failures);
    end;

    /// <summary>The value of a type is the number of its handler.</summary>
    local procedure HandlerName(MessageType: Enum "Message Type ori"): Text
    var
        AllObjWithCaption: Record AllObjWithCaption;
    begin
        AllObjWithCaption.Get(AllObjWithCaption."Object Type"::Codeunit, MessageType.AsInteger());
        exit(AllObjWithCaption."Object Name");
    end;

    local procedure CheckPermitted(TypeNames: List of [Text])
    var
        MessageType: Enum "Message Type ori";
        Request: JsonObject;
        Failures: TextBuilder;
        ErrorText: Text;
        TypeName: Text;
        PostingSet: Code[20];
    begin
        Initialize();
        foreach TypeName in TypeNames do begin
            // [GIVEN] The same valid request as in the refusal tests
            MessageType := TypeByName(TypeName);
            Seed(MessageType, Request);
            // [WHEN] A business user with the full Bifrost set sends it
            // Deferral.Release posts, so it also needs the posting set (#235).
            if MessageType = MessageType::"Subscription.Deferral.Release" then
                PostingSet := PostingSetTok
            else
                PostingSet := '';
            ErrorText := Call(MessageType, Request, BusinessFullTok, BifrostFullTok, PostingSet, 0);
            // [THEN] It is not refused for permissions, and it succeeds. Usage.ImportData gets its documented refusal: the
            // supplier has no Data Exchange Definition, and file parsing belongs to the Usage.ImportData tests.
            if ErrorText <> AnsweredTok then
                AddFailure(Failures, TypeName, 'raised an error', ErrorText)
            else
                if (ReadText(Answer, 'status') <> 'Success') and not IsMissingDefinitionRefusal(MessageType, Request) then
                    AddFailure(Failures, TypeName, 'did not succeed', AsText(Answer));
        end;
        Assert.AreEqual('', Failures.ToText(), 'A caller with both rights must not be refused.');
    end;

    /// <summary>Reads the expanded set, extensions and included sets as well. Object 0 is a grant on every codeunit.</summary>
    local procedure GrantsExecute(RoleId: Code[20]; CodeunitId: Integer): Boolean
    var
        ExpandedPermission: Record "Expanded Permission";
    begin
        ExpandedPermission.SetRange("Role ID", RoleId);
        ExpandedPermission.SetRange("Object Type", ExpandedPermission."Object Type"::Codeunit);
        Assert.RecordIsNotEmpty(ExpandedPermission);
        ExpandedPermission.SetFilter("Object ID", '%1|%2', 0, CodeunitId);
        ExpandedPermission.SetRange("Execute Permission", ExpandedPermission."Execute Permission"::Yes);
        exit(not ExpandedPermission.IsEmpty());
    end;

    /// <summary>The refusal names the seeded supplier, whose import settings lack the definition.</summary>
    local procedure IsMissingDefinitionRefusal(MessageType: Enum "Message Type ori"; Request: JsonObject): Boolean
    begin
        if MessageType <> MessageType::"Subscription.Usage.ImportData" then
            exit(false);
        exit((ReadText(Answer, 'parameter') = 'usageDataImportEntryNo') and ReadText(Answer, 'error').Contains(ReadText(Request, 'supplierNo')) and
            not NamesMissingRight(ReadText(Answer, 'error')));
    end;

    local procedure CheckNothingWritten(CaseName: Text; Before: Dictionary of [Integer, Text]; var Failures: TextBuilder)
    var
        After: Dictionary of [Integer, Text];
        TableNo: Integer;
    begin
        TakeSnapshot(After);
        foreach TableNo in Before.Keys() do
            if Before.Get(TableNo) <> After.Get(TableNo) then
                AddFailure(Failures, CaseName, 'changed table', Format(TableNo, 0, 9));
    end;

    local procedure AddFailure(var Failures: TextBuilder; CaseName: Text; Problem: Text; Shown: Text)
    begin
        Failures.AppendLine(CaseName + ' ' + Problem + ': ' + CopyStr(Shown, 1, 250));
    end;

    local procedure CheckAnswer(TypeName: Text; Request: JsonObject; var Failures: TextBuilder)
    var
        AnswerText: Text;
    begin
        AnswerText := AsText(Answer);
        if ReadText(Answer, 'status') <> 'Error' then
            AddFailure(Failures, TypeName, 'was not refused', AnswerText);
        if ReadText(Answer, 'code') <> 'BusinessCentralError' then
            AddFailure(Failures, TypeName, 'has another error code', AnswerText);
        if not NamesMissingRight(ReadText(Answer, 'error')) then
            AddFailure(Failures, TypeName, 'does not name the missing right', AnswerText);
        CheckKeys(TypeName, Answer, Failures);
        CheckNoRecordData(TypeName, Request, AnswerText, Failures);
    end;

    /// <summary>
    /// Only the keys of a refusal are allowed, at every level. Foundation adds hint to every error answer; it is allowed only
    /// as the pointer to the help of the type, which holds nothing but the type name the caller sent.
    /// </summary>
    local procedure CheckKeys(TypeName: Text; Json: JsonObject; var Failures: TextBuilder)
    var
        ErrorToken: JsonToken;
        Token: JsonToken;
        KeyName: Text;
    begin
        foreach KeyName in Json.Keys() do
            case KeyName of
                'status', 'code', 'error', 'parameter', 'received', 'expected', 'nextStep':
                    ;
                'hint':
                    if not IsHelpPointer(TypeName, ReadText(Json, KeyName)) then
                        AddFailure(Failures, TypeName, 'has another hint than the pointer to its help', ReadText(Json, KeyName));
                'errors':
                    begin
                        Json.Get(KeyName, Token);
                        foreach ErrorToken in Token.AsArray() do
                            CheckKeys(TypeName, ErrorToken.AsObject(), Failures);
                    end;
                else
                    AddFailure(Failures, TypeName, 'answers with key', KeyName);
            end;
    end;

    /// <summary>Names the help type and the called type, and holds no digit, so no number, date or amount.</summary>
    local procedure IsHelpPointer(TypeName: Text; HintText: Text): Boolean
    begin
        exit(HintText.Contains('"Help.Implementation.Get"') and HintText.Contains('"' + TypeName + '"') and (DelChr(HintText, '=', '0123456789') = HintText));
    end;

    /// <summary>No seeded value may be in the text unless the caller sent it.</summary>
    local procedure CheckNoRecordData(TypeName: Text; Request: JsonObject; ShownText: Text; var Failures: TextBuilder)
    var
        Marker: Text;
        RequestText: Text;
        ShownDigits: Text;
    begin
        RequestText := AsText(Request);
        foreach Marker in Markers do
            if (Marker <> '') and ShownText.Contains(Marker) and not RequestText.Contains(Marker) then
                AddFailure(Failures, TypeName, 'shows ' + Marker, ShownText);
        ShownDigits := DelChr(ShownText, '=', '., ');
        if ShownDigits.Contains(SeededPriceTok) or ShownDigits.Contains(SeededCostTok) then
            AddFailure(Failures, TypeName, 'shows a seeded amount', ShownText);
    end;

    /// <summary>The platform names the table without translating the type word.</summary>
    local procedure NamesMissingRight(ErrorText: Text): Boolean
    begin
        exit(ErrorText.Contains('TableData '));
    end;

    /// <summary>Sends the request with exactly the given sets. Returns AnsweredTok when the dispatcher answered, else the raised error.</summary>
    local procedure Call(MessageType: Enum "Message Type ori"; Request: JsonObject; FirstSet: Code[20]; SecondSet: Code[20]; LanguageId: Integer): Text
    begin
        exit(Call(MessageType, Request, FirstSet, SecondSet, '', LanguageId));
    end;

    local procedure Call(MessageType: Enum "Message Type ori"; Request: JsonObject; FirstSet: Code[20]; SecondSet: Code[20]; ThirdSet: Code[20]; LanguageId: Integer) ErrorText: Text
    begin
        Assert.IsTrue(PermissionsMock.IsStarted(), 'Permission mocking must be enabled.');
        Clear(Answer);
        Commit();
        LowerPermissions.SetExactPermissionSet(FirstSet);
        if SecondSet <> '' then
            LowerPermissions.AddPermissionSet(SecondSet);
        if ThirdSet <> '' then
            LowerPermissions.AddPermissionSet(ThirdSet);
        LowerPermissions.AddPermissionSet(TestRightsTok);
        asserterror InvokeAndStop(MessageType, Request, LanguageId);
        ErrorText := GetLastErrorText();
        LowerPermissions.SetOutsideO365Scope();
    end;

    local procedure InvokeAndStop(MessageType: Enum "Message Type ori"; Request: JsonObject; LanguageId: Integer)
    begin
        Answer := TestLib.Invoke(MessageType, '', Request, false, LanguageId);
        // A write the type left open must be seen by the comparison, not undone by the error below.
        Commit();
        Error(AnsweredTok);
    end;

    /// <summary>Row count of each table the types write, and every field and SystemModifiedAt of the rows seeded or touched since the seeding began.</summary>
    local procedure TakeSnapshot(var Snapshot: Dictionary of [Integer, Text])
    var
        RecordRef: RecordRef;
        Rows: TextBuilder;
        FieldIndex: Integer;
        TableNo: Integer;
    begin
        foreach TableNo in WrittenTables() do begin
            Clear(Rows);
            RecordRef.Open(TableNo);
            Rows.Append(Format(RecordRef.Count(), 0, 9));
            RecordRef.Field(RecordRef.SystemModifiedAtNo()).SetFilter('>=%1', SeededFrom);
            if RecordRef.FindSet() then
                repeat
                    for FieldIndex := 1 to RecordRef.FieldCount() do
                        if (RecordRef.FieldIndex(FieldIndex).Class() = FieldClass::Normal) and (RecordRef.FieldIndex(FieldIndex).Type() <> FieldType::Blob) then
                            Rows.Append('|' + Format(RecordRef.FieldIndex(FieldIndex).Value(), 0, 9));
                    Rows.Append('|' + Format(RecordRef.Field(RecordRef.SystemModifiedAtNo()).Value(), 0, 9));
                until RecordRef.Next() = 0;
            RecordRef.Close();
            Snapshot.Set(TableNo, Rows.ToText());
        end;
    end;

    local procedure WrittenTables() Tables: List of [Integer]
    begin
        Tables.Add(Database::"Subscription Header");
        Tables.Add(Database::"Subscription Line");
        Tables.Add(Database::"Subscription Line Archive");
        Tables.Add(Database::"Planned Subscription Line");
        Tables.Add(Database::"Item Subscription Package");
        Tables.Add(Database::"Customer Subscription Contract");
        Tables.Add(Database::"Cust. Sub. Contract Line");
        Tables.Add(Database::"Cust. Sub. Contract Deferral");
        Tables.Add(Database::"Vendor Subscription Contract");
        Tables.Add(Database::"Vend. Sub. Contract Line");
        Tables.Add(Database::"Vend. Sub. Contract Deferral");
        Tables.Add(Database::"Sub. Contract Renewal Line");
        Tables.Add(Database::"Sub. Contr. Analysis Entry");
        Tables.Add(Database::"Sub. Contr. Price Update Line");
        Tables.Add(Database::"Price Update Template");
        Tables.Add(Database::"Billing Template");
        Tables.Add(Database::"Billing Line");
        Tables.Add(Database::"Billing Line Archive");
        Tables.Add(Database::"Imported Subscription Header");
        Tables.Add(Database::"Imported Subscription Line");
        Tables.Add(Database::"Imported Cust. Sub. Contract");
        Tables.Add(Database::"Usage Data Import");
        Tables.Add(Database::"Usage Data Blob");
        Tables.Add(Database::"Usage Data Generic Import");
        Tables.Add(Database::"Usage Data Billing");
        Tables.Add(Database::"Usage Data Supp. Subscription");
        Tables.Add(Database::"Usage Data Supplier Reference");
        Tables.Add(Database::"Sales Header");
        Tables.Add(Database::"Sales Line");
        Tables.Add(Database::"Purchase Header");
        Tables.Add(Database::"Purchase Line");
        Tables.Add(Database::"Gen. Journal Line");
        Tables.Add(Database::"G/L Entry");
        Tables.Add(Database::"Job Queue Entry");
    end;

    local procedure Seed(MessageType: Enum "Message Type ori"; var Request: JsonObject)
    begin
        Clear(Request);
        Clear(Markers);
        // Init keeps the primary key, so a record of the type before would be used again.
        Clear(Customer);
        Clear(CustomerContract);
        Clear(Item);
        Clear(SubscriptionPackage);
        Clear(Vendor);
        Clear(VendorContract);
        SeededFrom := CurrentDateTime() - 1000;
        case MessageType of
            MessageType::"Subscription.VendorContract.AddLinesToInvoice",
            MessageType::"Subscription.VendorContract.CreateInvoice",
            MessageType::"Subscription.VendorContract.GetLines",
            MessageType::"Subscription.VendorContract.PreviewInvoice":
                SeedVendorType(MessageType, Request);
            MessageType::"Subscription.Usage.ConnectSubscriptions",
            MessageType::"Subscription.Usage.DeleteData",
            MessageType::"Subscription.Usage.DisconnectSubscription",
            MessageType::"Subscription.Usage.ImportData",
            MessageType::"Subscription.Usage.Process":
                SeedUsageType(MessageType, Request);
            MessageType::"Subscription.PriceUpdate.CreateProposal",
            MessageType::"Subscription.PriceUpdate.Perform",
            MessageType::"Subscription.PriceUpdate.SetTemplateFilter":
                SeedPriceUpdateType(MessageType, Request);
            MessageType::"Subscription.Billing.ClearProposal",
            MessageType::"Subscription.Billing.CreateDocuments",
            MessageType::"Subscription.Billing.CreateProposal",
            MessageType::"Subscription.Billing.DeleteDocuments",
            MessageType::"Subscription.Billing.PreviewDocuments",
            MessageType::"Subscription.Billing.SetTemplateFilter":
                SeedBillingType(MessageType, Request);
            else
                SeedCustomerType(MessageType, Request);
        end;
        Commit();
    end;

    /// <summary>
    /// Own number series, and the billing lines without a template that earlier suites left on the company are marked with a
    /// template code: the invoice types refuse while any contract has such lines. Test isolation restores both.
    /// </summary>
    local procedure Initialize()
    var
        BillingLine: Record "Billing Line";
    begin
        TestLibrary.UseOwnDocumentNos();
        BillingLine.SetRange("Billing Template Code", '');
        BillingLine.ModifyAll("Billing Template Code", ForeignLineTok, false);
        Commit();
    end;

    local procedure SeedCustomerType(MessageType: Enum "Message Type ori"; var Request: JsonObject)
    var
        CustSubContractLine: Record "Cust. Sub. Contract Line";
        Line: JsonObject;
        Lines: JsonArray;
        Stages: JsonArray;
        EndDate: Date;
    begin
        if MessageType = MessageType::"Subscription.Renewal.CreateQuote" then
            EndDate := CalcDate('<CM+11M>', WorkDate());
        CreateCustomerSubscription(not (MessageType in [MessageType::"Subscription.Line.Create", MessageType::"Subscription.Import.CreateContracts"]), EndDate);
        if not (MessageType in [MessageType::"Subscription.Contract.GetLines", MessageType::"Subscription.Line.Create", MessageType::"Subscription.Import.CreateContracts"]) then
            AttachToCustomerContract();
        CustSubContractLine.SetRange("Subscription Contract No.", CustomerContract."No.");
        case MessageType of
            MessageType::"Subscription.Line.Create":
                begin
                    Request.Add('subscriptionHeaderNo', SubscriptionHeader."No.");
                    Request.Add('subscriptionPackageCode', SubscriptionPackage.Code);
                    Request.Add('subscriptionLineStartDate', Format(WorkDate(), 0, 9));
                end;
            MessageType::"Subscription.Package.RemoveItemAssignment":
                begin
                    Request.Add('itemNo', Item."No.");
                    Request.Add('subscriptionPackageCode', SubscriptionPackage.Code);
                end;
            MessageType::"Subscription.Import.CreateContracts":
                begin
                    StageImportedLine();
                    Stages.Add('SubscriptionLines');
                    Request.Add('stages', Stages);
                end;
            MessageType::"Subscription.Deferral.Release":
                begin
                    PostInvoiceWithDeferrals();
                    Request.Add('postingDate', Format(WorkDate(), 0, 9));
                end;
            MessageType::"Subscription.Renewal.Extend":
                begin
                    Request.Add('subscriptionHeaderNo', SubscriptionHeader."No.");
                    Request.Add('customerContractNo', CustomerContract."No.");
                end;
            MessageType::"Subscription.Contract.GetLines":
                begin
                    Request.Add('contractNo', CustomerContract."No.");
                    Request.Add('subscriptionHeaderNo', SubscriptionHeader."No.");
                end;
            MessageType::"Subscription.Contract.MergeLines":
                begin
                    AddSecondCustomerLine();
                    CustSubContractLine.FindSet();
                    repeat
                        Clear(Line);
                        Line.Add('lineNo', CustSubContractLine."Line No.");
                        Lines.Add(Line);
                    until CustSubContractLine.Next() = 0;
                    Request.Add('contractNo', CustomerContract."No.");
                    Request.Add('lines', Lines);
                    Request.Add('referenceLineNo', CustSubContractLine."Line No.");
                end;
            MessageType::"Subscription.Contract.RemoveLine":
                begin
                    CustSubContractLine.FindFirst();
                    Request.Add('contractNo', CustomerContract."No.");
                    Request.Add('lineNo', CustSubContractLine."Line No.");
                end;
            MessageType::"Subscription.Contract.UpdateExchangeRates":
                begin
                    SetForeignCurrency();
                    Request.Add('contractNo', CustomerContract."No.");
                    Request.Add('currencyFactorDate', Format(WorkDate(), 0, 9));
                end;
            else
                Request.Add('contractNo', CustomerContract."No.");
        end;
    end;

    local procedure SeedVendorType(MessageType: Enum "Message Type ori"; var Request: JsonObject)
    var
        PurchaseHeader: Record "Purchase Header";
        VendSubContractLine: Record "Vend. Sub. Contract Line";
        EntryNos: JsonArray;
    begin
        CreateVendorSubscription();
        if MessageType <> MessageType::"Subscription.VendorContract.GetLines" then
            VendorContract.CreateVendorContractLineFromServiceCommitment(SubscriptionLine, VendorContract."No.", VendSubContractLine);
        if MessageType <> MessageType::"Subscription.VendorContract.AddLinesToInvoice" then begin
            Request.Add('contractNo', VendorContract."No.");
            if MessageType = MessageType::"Subscription.VendorContract.GetLines" then
                Request.Add('subscriptionHeaderNo', SubscriptionHeader."No.");
            exit;
        end;
        PurchaseHeader.Init();
        PurchaseHeader."Document Type" := PurchaseHeader."Document Type"::Invoice;
        PurchaseHeader.Insert(true);
        PurchaseHeader.Validate("Buy-from Vendor No.", Vendor."No.");
        PurchaseHeader.Modify(true);
        EntryNos.Add(SubscriptionLine."Entry No.");
        Request.Add('purchaseInvoiceNo', PurchaseHeader."No.");
        Request.Add('subscriptionLineEntryNos', EntryNos);
    end;

    local procedure SeedBillingType(MessageType: Enum "Message Type ori"; var Request: JsonObject)
    var
        BillingTemplate: Record "Billing Template";
        BillingProposal: Codeunit "Billing Proposal";
    begin
        CreateCustomerSubscription(true, 0D);
        AttachToCustomerContract();
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Customer, CustomerContract."No.");
        Request.Add('billingTemplateCode', BillingTemplate.Code);
        case MessageType of
            MessageType::"Subscription.Billing.SetTemplateFilter":
                Request.Add('filter', 'WHERE("No."=FILTER(XPERM218))');
            MessageType::"Subscription.Billing.CreateProposal":
                Request.Add('billingDate', Format(WorkDate(), 0, 9));
            else begin
                BillingProposal.CreateBillingProposal(BillingTemplate.Code, WorkDate(), 0D, true);
                if MessageType = MessageType::"Subscription.Billing.DeleteDocuments" then
                    CreateDocuments(BillingTemplate.Code);
            end;
        end;
    end;

    local procedure SeedPriceUpdateType(MessageType: Enum "Message Type ori"; var Request: JsonObject)
    var
        PriceUpdateTemplate: Record "Price Update Template";
        PriceUpdateTestLib: Codeunit "Sub PU Test Lib ori";
    begin
        CreateCustomerSubscription(true, 0D);
        AttachToCustomerContract();
        SubscriptionLine.Get(SubscriptionLine."Entry No.");
        SubscriptionLine."Next Price Update" := WorkDate();
        SubscriptionLine.Modify(false);
        PriceUpdateTestLib.CreatePriceUpdateTemplate(PriceUpdateTemplate, Enum::"Service Partner"::Customer, Enum::"Price Update Method"::"Calculation Base by %", 10, '<0D>', '<1Y>', '<1Y>');
        PriceUpdateTestLib.RestrictTemplateToContract(PriceUpdateTemplate, CustomerContract."No.");
        Request.Add('priceUpdateTemplateCode', PriceUpdateTemplate.Code);
        case MessageType of
            MessageType::"Subscription.PriceUpdate.SetTemplateFilter":
                begin
                    Request.Add('target', 'contract');
                    Request.Add('filter', 'WHERE("No."=FILTER(XPERM218))');
                end;
            MessageType::"Subscription.PriceUpdate.CreateProposal":
                begin
                    Request.Add('includeLinesUpToDate', Format(CalcDate('<1Y>', WorkDate()), 0, 9));
                    Request.Add('performUpdateOnDate', Format(WorkDate(), 0, 9));
                end;
            MessageType::"Subscription.PriceUpdate.Perform":
                PriceUpdateTestLib.RunMicrosoftCreateProposal(PriceUpdateTemplate.Code, CalcDate('<1Y>', WorkDate()), WorkDate());
        end;
    end;

    local procedure SeedUsageType(MessageType: Enum "Message Type ori"; var Request: JsonObject)
    var
        GenericImportSettings: Record "Generic Import Settings";
        UsageDataSubscription: Record "Usage Data Supp. Subscription";
        UsageDataSupplier: Record "Usage Data Supplier";
        UsageDataSupplierReference: Record "Usage Data Supplier Reference";
        EntryNos: JsonArray;
    begin
        CreateCustomerSubscription(true, 0D);
        AttachToCustomerContract();
        SubscriptionLine.Get(SubscriptionLine."Entry No.");
        SubscriptionLine."Usage Based Billing" := true;
        SubscriptionLine."Usage Based Pricing" := Enum::"Usage Based Pricing"::"Usage Quantity";
        SubscriptionLine.Modify(false);

        UsageDataSupplier.Init();
        UsageDataSupplier."No." := UniqueCode();
        UsageDataSupplier.Description := UniqueCode();
        UsageDataSupplier.Type := UsageDataSupplier.Type::Generic;
        UsageDataSupplier."Unit Price from Import" := true;
        UsageDataSupplier.Insert(false);
        Markers.Add(UsageDataSupplier."No.");
        Markers.Add(UsageDataSupplier.Description);
        GenericImportSettings.Init();
        GenericImportSettings."Usage Data Supplier No." := UsageDataSupplier."No.";
        GenericImportSettings.Insert(false);

        UsageDataSupplierReference.Init();
        UsageDataSupplierReference."Supplier No." := UsageDataSupplier."No.";
        UsageDataSupplierReference.Type := UsageDataSupplierReference.Type::Subscription;
        UsageDataSupplierReference.Validate("Supplier Reference", UniqueCode());
        UsageDataSupplierReference.Insert(false);
        Markers.Add(UsageDataSupplierReference."Supplier Reference");

        UsageDataSubscription.Init();
        UsageDataSubscription."Supplier No." := UsageDataSupplier."No.";
        UsageDataSubscription.Validate("Supplier Reference", UsageDataSupplierReference."Supplier Reference");
        UsageDataSubscription."Supplier Reference Entry No." := UsageDataSupplierReference."Entry No.";
        if MessageType = MessageType::"Subscription.Usage.ConnectSubscriptions" then begin
            UsageDataSubscription."Connect to Sub. Header No." := SubscriptionHeader."No.";
            UsageDataSubscription."Connect to Sub. Header Method" := Enum::"Connect To SO Method"::"Existing Service Commitments";
        end else begin
            UsageDataSubscription."Subscription Header No." := SubscriptionHeader."No.";
            UsageDataSubscription."Subscription Line Entry No." := SubscriptionLine."Entry No.";
            SubscriptionLine."Supplier Reference Entry No." := UsageDataSupplierReference."Entry No.";
            SubscriptionLine.Modify(false);
        end;
        UsageDataSubscription.Insert(false);

        case MessageType of
            MessageType::"Subscription.Usage.ConnectSubscriptions":
                begin
                    EntryNos.Add(UsageDataSubscription."Entry No.");
                    Request.Add('supplierNo', UsageDataSupplier."No.");
                    Request.Add('entryNos', EntryNos);
                end;
            MessageType::"Subscription.Usage.DisconnectSubscription":
                Request.Add('subscriptionLineEntryNo', SubscriptionLine."Entry No.");
            MessageType::"Subscription.Usage.ImportData":
                begin
                    Request.Add('supplierNo', UsageDataSupplier."No.");
                    Request.Add('fileName', 'xperm218.csv');
                    Request.Add('content', 'Quantity;Price');
                end;
            else
                Request.Add('usageDataImportEntryNo', CreateImportedUsage(UsageDataSupplier."No.", UsageDataSupplierReference."Supplier Reference"));
        end;
    end;

    local procedure CreateImportedUsage(SupplierNo: Code[20]; SupplierReference: Text): Integer
    var
        UsageDataGenericImport: Record "Usage Data Generic Import";
        UsageDataImport: Record "Usage Data Import";
    begin
        UsageDataImport.Init();
        UsageDataImport."Supplier No." := SupplierNo;
        UsageDataImport.Insert(false);
        UsageDataGenericImport.Init();
        UsageDataGenericImport."Usage Data Import Entry No." := UsageDataImport."Entry No.";
        UsageDataGenericImport.Validate("Supp. Subscription ID", CopyStr(SupplierReference, 1, MaxStrLen(UsageDataGenericImport."Supp. Subscription ID")));
        UsageDataGenericImport."Supp. Subscription Start Date" := WorkDate();
        UsageDataGenericImport."Billing Period Start Date" := WorkDate();
        UsageDataGenericImport."Billing Period End Date" := CalcDate('<CM>', WorkDate());
        UsageDataGenericImport.Quantity := 1;
        UsageDataGenericImport.Price := 7391.57;
        UsageDataGenericImport.Insert(false);
        exit(UsageDataImport."Entry No.");
    end;

    /// <summary>A customer, an item with its package, a Subscription and, when asked, its customer line and an empty customer contract.</summary>
    local procedure CreateCustomerSubscription(WithLineAndContract: Boolean; EndDate: Date)
    begin
        TestLibrary.CreateCustomer(Customer);
        Customer.Name := UniqueCode();
        Customer.Modify(false);
        Markers.Add(Customer."No.");
        Markers.Add(Customer.Name);
        CreateItemWithPackage(true);
        TestLibrary.SetContractAccounts(Customer."Gen. Bus. Posting Group", Item."Gen. Prod. Posting Group");
        CreateSubscriptionOfItem(Customer."No.");
        if not WithLineAndContract then
            exit;
        AddSubscriptionLine(EndDate);
        TestLibrary.CreateCustomerContract(CustomerContract, Customer."No.");
        Markers.Add(CustomerContract."No.");
    end;

    local procedure CreateVendorSubscription()
    begin
        TestLibrary.CreateVendor(Vendor);
        Vendor.Name := UniqueCode();
        Vendor.Modify(false);
        Markers.Add(Vendor."No.");
        Markers.Add(Vendor.Name);
        CreateItemWithPackage(false);
        TestLibrary.SetContractAccounts(Vendor."Gen. Bus. Posting Group", Item."Gen. Prod. Posting Group");
        CreateSubscriptionOfItem('');
        AddSubscriptionLine(0D);
        TestLibrary.CreateVendorContract(VendorContract, Vendor."No.");
        Markers.Add(VendorContract."No.");
    end;

    local procedure CreateItemWithPackage(ForCustomer: Boolean)
    begin
        TestLibrary.CreateSubscriptionItem(Item);
        Item.Validate("Unit Price", 7391.57);
        Item.Validate("Unit Cost", 4813.29);
        Item.Modify(true);
        TestLibrary.CreatePackage(SubscriptionPackage, ForCustomer, not ForCustomer, true);
        TestLibrary.AssignPackageToItem(Item."No.", SubscriptionPackage.Code, true);
        Markers.Add(Item."No.");
    end;

    local procedure CreateSubscriptionOfItem(CustomerNo: Code[20])
    begin
        Clear(SubscriptionHeader);
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", CustomerNo);
        SubscriptionHeader.Description := UniqueCode();
        SubscriptionHeader.Modify(false);
        Markers.Add(SubscriptionHeader."No.");
        Markers.Add(SubscriptionHeader.Description);
    end;

    /// <summary>Adds the package's line with Microsoft's own procedure, the one Subscription.Line.Create calls.</summary>
    local procedure AddSubscriptionLine(EndDate: Date)
    var
        SelectedPackage: Record "Subscription Package";
    begin
        SelectedPackage.SetRange(Code, SubscriptionPackage.Code);
        SubscriptionHeader.InsertServiceCommitmentsFromServCommPackage(WorkDate(), EndDate, SelectedPackage, false);
        SubscriptionLine.Reset();
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        SubscriptionLine.FindFirst();
    end;

    local procedure AttachToCustomerContract()
    var
        CustSubContractLine: Record "Cust. Sub. Contract Line";
    begin
        CustomerContract.CreateCustomerContractLineFromServiceCommitment(SubscriptionLine, CustomerContract."No.", CustSubContractLine);
    end;

    local procedure AddSecondCustomerLine()
    begin
        CreateSubscriptionOfItem(Customer."No.");
        AddSubscriptionLine(0D);
        AttachToCustomerContract();
    end;

    local procedure SetForeignCurrency()
    var
        Currency: Record Currency;
    begin
        Currency.Get(LibraryERM.CreateCurrencyWithExchangeRate(CalcDate('<-1Y>', WorkDate()), 2, 2));
        CustomerContract.Get(CustomerContract."No.");
        CustomerContract."Currency Code" := Currency.Code;
        CustomerContract.Modify(false);
        SubscriptionLine.Get(SubscriptionLine."Entry No.");
        SubscriptionLine."Currency Code" := Currency.Code;
        SubscriptionLine."Currency Factor" := 1;
        SubscriptionLine."Currency Factor Date" := CalcDate('<-1M>', WorkDate());
        SubscriptionLine.Modify(false);
    end;

    local procedure StageImportedLine()
    var
        ImportedSubscriptionLine: Record "Imported Subscription Line";
    begin
        ImportedSubscriptionLine.Init();
        ImportedSubscriptionLine."Subscription Header No." := SubscriptionHeader."No.";
        ImportedSubscriptionLine.Partner := Enum::"Service Partner"::Customer;
        ImportedSubscriptionLine."Sub. Contract Line Type" := Enum::"Contract Line Type"::Item;
        ImportedSubscriptionLine."Invoicing via" := Enum::"Invoicing Via"::Contract;
        ImportedSubscriptionLine.Description := UniqueCode();
        ImportedSubscriptionLine."Subscription Line Start Date" := WorkDate();
        ImportedSubscriptionLine."Calculation Base Amount" := 7391.57;
        ImportedSubscriptionLine."Calculation Base %" := 100;
        Evaluate(ImportedSubscriptionLine."Billing Base Period", '<1M>');
        Evaluate(ImportedSubscriptionLine."Billing Rhythm", '<1M>');
        ImportedSubscriptionLine.Insert(true);
        Markers.Add(ImportedSubscriptionLine.Description);
    end;

    /// <summary>Creates the documents of a proposal with Microsoft's own codeunit and notes their numbers.</summary>
    local procedure CreateDocuments(BillingTemplateCode: Code[20]) DocumentNo: Code[20]
    var
        BillingLine: Record "Billing Line";
        CreateBillingDocuments: Codeunit "Create Billing Documents";
    begin
        CreateBillingDocuments.SetBillingGroupingPerContract(Enum::"Service Partner"::Customer);
        CreateBillingDocuments.SetDocumentDataFromRequestPage(WorkDate(), WorkDate(), false, false);
        CreateBillingDocuments.SetSkipRequestPageSelection(true);
        BillingLine.SetRange("Billing Template Code", BillingTemplateCode);
        Commit();
        CreateBillingDocuments.Run(BillingLine);
        BillingLine.FindFirst();
        DocumentNo := BillingLine."Document No.";
        Markers.Add(DocumentNo);
    end;

    /// <summary>Posts a contract invoice, so a deferral of its own is due; other due deferrals are set aside.</summary>
    local procedure PostInvoiceWithDeferrals()
    var
        BillingTemplate: Record "Billing Template";
        CustSubContractDeferral: Record "Cust. Sub. Contract Deferral";
        SalesHeader: Record "Sales Header";
        VendSubContractDeferral: Record "Vend. Sub. Contract Deferral";
        BillingProposal: Codeunit "Billing Proposal";
    begin
        CustSubContractDeferral.SetRange(Released, false);
        CustSubContractDeferral.ModifyAll(Released, true, false);
        VendSubContractDeferral.SetRange(Released, false);
        VendSubContractDeferral.ModifyAll(Released, true, false);
        TestLibrary.AllowPostingOnWorkDate();
        TestLibrary.CreateBillingTemplate(BillingTemplate, Enum::"Service Partner"::Customer, CustomerContract."No.");
        BillingProposal.CreateBillingProposal(BillingTemplate.Code, WorkDate(), 0D, true);
        SalesHeader.Get(SalesHeader."Document Type"::Invoice, CreateDocuments(BillingTemplate.Code));
        Markers.Add(LibrarySales.PostSalesDocument(SalesHeader, true, true));
    end;

    /// <summary>The message table is internal to Foundation, so its rows are read by number.</summary>
    local procedure AssertMessageRowsStoreLanguage(MessageType: Enum "Message Type ori"; LanguageId: Integer)
    var
        RecordRef: RecordRef;
        StoredLanguageId: Integer;
    begin
        RecordRef.Open(10077897);
        RecordRef.Field(3).SetRange(MessageType);
        RecordRef.Field(RecordRef.SystemCreatedAtNo()).SetFilter('>=%1', SeededFrom);
        Assert.IsTrue(RecordRef.FindSet(), 'The refused call must have left a message row.');
        repeat
            StoredLanguageId := RecordRef.Field(12).Value();
            Assert.AreEqual(LanguageId, StoredLanguageId, 'The message row must store the language of the call.');
        until RecordRef.Next() = 0;
    end;

    /// <summary>A text no other record has, so a search of the answer is reliable.</summary>
    local procedure UniqueCode(): Code[20]
    begin
        exit(CopyStr('X' + DelChr(Format(CreateGuid()), '=', '{}-'), 1, 20));
    end;

    local procedure ReadText(Json: JsonObject; PropertyName: Text): Text
    var
        Token: JsonToken;
    begin
        if Json.Get(PropertyName, Token) then
            exit(Token.AsValue().AsText());
    end;

    local procedure AsText(Json: JsonObject) Result: Text
    begin
        Json.WriteTo(Result);
    end;

    local procedure TypeByName(TypeName: Text): Enum "Message Type ori"
    var
        MessageType: Enum "Message Type ori";
    begin
        exit(Enum::"Message Type ori".FromInteger(MessageType.Ordinals().Get(MessageType.Names().IndexOf(TypeName))));
    end;

    local procedure AllTypes() Types: List of [Text]
    begin
        Types.AddRange(BillingTypes());
        Types.AddRange(CustomerContractTypes());
        Types.AddRange(VendorContractTypes());
        Types.AddRange(UsageTypes());
        Types.AddRange(PriceUpdateAndRenewalTypes());
        Types.AddRange(LineImportDeferralAnalysisTypes());
        Assert.AreEqual(31, Types.Count(), 'Issue #218 names 31 types.');
    end;

    /// <summary>The types of the group Billing.</summary>
    /// <returns>The type names.</returns>
    internal procedure BillingTypes() Types: List of [Text]
    begin
        Types.Add('Subscription.Billing.ClearProposal');
        Types.Add('Subscription.Billing.CreateDocuments');
        Types.Add('Subscription.Billing.CreateProposal');
        Types.Add('Subscription.Billing.DeleteDocuments');
        Types.Add('Subscription.Billing.PreviewDocuments');
        Types.Add('Subscription.Billing.SetTemplateFilter');
    end;

    /// <summary>The types of the group CustomerContract.</summary>
    /// <returns>The type names.</returns>
    internal procedure CustomerContractTypes() Types: List of [Text]
    begin
        Types.Add('Subscription.Contract.CreateInvoice');
        Types.Add('Subscription.Contract.GetLines');
        Types.Add('Subscription.Contract.MergeLines');
        Types.Add('Subscription.Contract.PreviewInvoice');
        Types.Add('Subscription.Contract.RemoveLine');
        Types.Add('Subscription.Contract.UpdateExchangeRates');
    end;

    /// <summary>The types of the group VendorContract.</summary>
    /// <returns>The type names.</returns>
    internal procedure VendorContractTypes() Types: List of [Text]
    begin
        Types.Add('Subscription.VendorContract.AddLinesToInvoice');
        Types.Add('Subscription.VendorContract.CreateInvoice');
        Types.Add('Subscription.VendorContract.GetLines');
        Types.Add('Subscription.VendorContract.PreviewInvoice');
    end;

    /// <summary>The types of the group Usage.</summary>
    /// <returns>The type names.</returns>
    internal procedure UsageTypes() Types: List of [Text]
    begin
        Types.Add('Subscription.Usage.ConnectSubscriptions');
        Types.Add('Subscription.Usage.DeleteData');
        Types.Add('Subscription.Usage.DisconnectSubscription');
        Types.Add('Subscription.Usage.ImportData');
        Types.Add('Subscription.Usage.Process');
    end;

    /// <summary>The types of the group PriceUpdateAndRenewal.</summary>
    /// <returns>The type names.</returns>
    internal procedure PriceUpdateAndRenewalTypes() Types: List of [Text]
    begin
        Types.Add('Subscription.PriceUpdate.CreateProposal');
        Types.Add('Subscription.PriceUpdate.Perform');
        Types.Add('Subscription.PriceUpdate.SetTemplateFilter');
        Types.Add('Subscription.Renewal.CreateQuote');
        Types.Add('Subscription.Renewal.Extend');
    end;

    /// <summary>The types of the group LineImportDeferralAnalysis.</summary>
    /// <returns>The type names.</returns>
    internal procedure LineImportDeferralAnalysisTypes() Types: List of [Text]
    begin
        Types.Add('Subscription.Analysis.Recalculate');
        Types.Add('Subscription.Deferral.Release');
        Types.Add('Subscription.Import.CreateContracts');
        Types.Add('Subscription.Line.Create');
        Types.Add('Subscription.Package.RemoveItemAssignment');
    end;
}
