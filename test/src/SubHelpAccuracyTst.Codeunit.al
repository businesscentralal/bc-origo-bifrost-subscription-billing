namespace Origo.Bifrost.SubscriptionBilling.Test;

using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>
/// Checks the help accuracy of #44 on the types this app runs today: every type that reads
/// Subscription Billing records it does not create states the write guard precondition, and no
/// contract claims end-to-end operation, indexation or a Business Central version. The four
/// blocked types and the PriceUpdate types are covered by the issues that rewrite them.
/// </summary>
codeunit 95772 "Sub Help Accuracy Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        WriteGuardTxt: Label 'write guard set to Open, or Change Log coverage', Locked = true;

    [Test]
    procedure Scenario_AC02_TypesReadingSetupRecords_StateWriteGuardPrecondition()
    var
        TypeName: Text;
    begin
        // Issue #44, AC02 | Time: none | Risk: Branch A/B add types; their own tests cover them
        // [WHEN] The effect chapter of every type that reads records prepared by generic writes is built
        // [THEN] Its preconditions name the write guard and Change Log coverage
        foreach TypeName in GuardedTypes() do
            Assert.IsTrue(PreconditionsText(TypeName).Contains(WriteGuardTxt), TypeName + ' must state the write guard precondition.');
    end;

    [Test]
    procedure Scenario_AC02_TypesWithoutSetupRecords_OmitWriteGuardPrecondition()
    begin
        // Issue #44, AC02 edge case | Time: none | Risk: None
        // [THEN] Types that need no prepared record do not claim the precondition
        Assert.IsFalse(PreconditionsText('Subscription.Usage.Process').Contains(WriteGuardTxt), 'Usage.Process reads only the import it is given.');
        Assert.IsFalse(PreconditionsText('Subscription.Deferral.Release').Contains(WriteGuardTxt), 'Deferral.Release needs no prepared record.');
        Assert.IsFalse(PreconditionsText('Subscription.Analysis.Recalculate').Contains(WriteGuardTxt), 'Analysis.Recalculate needs no prepared record.');
    end;

    [Test]
    procedure Scenario_AC02_SetupPrecondition_AgreesInNumber()
    var
        CustomerText: Text;
        SeveralText: Text;
    begin
        // Issue #44 story note 15.10 | Time: none | Risk: None
        // [THEN] One record is "it"; several records are "them"; each sentence has a subject
        CustomerText := PreconditionsText('Subscription.Contract.GetLines');
        Assert.IsTrue(CustomerText.Contains('The Customer Subscription Contract must already exist; this call does not create it.'), 'A customer contract precondition needs a singular subject.');
        Assert.IsFalse(CustomerText.Contains('does not create them.'), 'A single customer contract is not "them".');
        Assert.IsTrue(PreconditionsText('Subscription.VendorContract.GetLines').Contains('The Vendor Subscription Contract must already exist; this call does not create it.'), 'A vendor contract precondition needs a singular subject.');
        Assert.IsTrue(PreconditionsText('Subscription.Billing.CreateProposal').Contains('The Billing Template must already exist; this call does not create it.'), 'A billing template precondition needs a singular subject.');
        SeveralText := PreconditionsText('Subscription.Line.Create');
        Assert.IsTrue(SeveralText.Contains('The Subscription Header and the Subscription Package must already exist; this call does not create them.'), 'Line.Create prepares two records.');
        Assert.IsTrue(PreconditionsText('Subscription.Import.CreateContracts').Contains('must already exist; this call does not create them.'), 'Import staging rows are plural.');
    end;

    [Test]
    procedure Scenario_AC06_ImportProcessedCount_LeavesSkippedRowsOut()
    var
        ContractText: Text;
    begin
        // Issue #44 story note 15.10 | Time: none | Risk: None
        // The note names Usage.Process. That type has no processed field. The field, and the
        // example that already separates skipped, belong to Subscription.Import.CreateContracts.
        // [THEN] processed says skipped rows are left out of the count
        ContractText := GetContractText('Subscription.Import.CreateContracts');
        Assert.IsTrue(ContractText.Contains('Skipped rows are left out of this count.'), 'processed must say skipped rows are left out.');
        Assert.IsFalse(ContractText.Contains('Unprocessed staging rows the stage found.'), 'The old processed description must be gone.');
    end;

    [Test]
    procedure Scenario_AC01_Contracts_MakeNoEndToEndOrVersionClaims()
    var
        ContractText: Text;
        TypeName: Text;
    begin
        // Issue #44, AC01 and AC03 | Time: none | Risk: None
        // [WHEN] The full contract of every running type is serialised
        foreach TypeName in RunningTypes() do begin
            ContractText := GetContractText(TypeName).ToLower();
            // [THEN] It claims no end-to-end operation, no indexation and names no Business Central version
            Assert.IsFalse(ContractText.Contains('end to end'), TypeName + ' must not claim end-to-end operation.');
            Assert.IsFalse(ContractText.Contains('end-to-end'), TypeName + ' must not claim end-to-end operation.');
            Assert.IsFalse(ContractText.Contains('indexation'), TypeName + ' must not claim indexation.');
            Assert.IsFalse(ContractText.Contains('business central 28.'), TypeName + ' must not name a Business Central version.');
        end;
    end;

    local procedure GuardedTypes() Types: List of [Text]
    begin
        Types.Add('Subscription.Line.Create');
        Types.Add('Subscription.Contract.GetLines');
        Types.Add('Subscription.Contract.MergeLines');
        Types.Add('Subscription.Contract.CreateInvoice');
        Types.Add('Subscription.Contract.PreviewInvoice');
        Types.Add('Subscription.VendorContract.GetLines');
        Types.Add('Subscription.VendorContract.CreateInvoice');
        Types.Add('Subscription.VendorContract.PreviewInvoice');
        Types.Add('Subscription.Billing.CreateProposal');
        Types.Add('Subscription.Billing.CreateDocuments');
        Types.Add('Subscription.Billing.PreviewDocuments');
        Types.Add('Subscription.Renewal.Extend');
        Types.Add('Subscription.Renewal.CreateQuote');
        Types.Add('Subscription.Usage.ImportData');
        Types.Add('Subscription.Import.CreateContracts');
    end;

    local procedure RunningTypes() Types: List of [Text]
    begin
        Types := GuardedTypes();
        Types.Add('Subscription.Usage.Process');
        Types.Add('Subscription.Deferral.Release');
        Types.Add('Subscription.Analysis.Recalculate');
        Types.Add('Subscription.Billing.PostDocuments');
    end;

    local procedure PreconditionsText(TypeName: Text) Result: Text
    var
        Contract: JsonObject;
        Token: JsonToken;
        Precondition: JsonToken;
    begin
        Contract := GetContract(TypeName);
        Contract.Get('effect', Token);
        Token.AsObject().Get('preconditions', Token);
        foreach Precondition in Token.AsArray() do
            Result += Precondition.AsValue().AsText() + ' ';
    end;

    local procedure GetContractText(TypeName: Text) Result: Text
    begin
        GetContract(TypeName).WriteTo(Result);
    end;

    local procedure GetContract(TypeName: Text) Contract: JsonObject
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Names: List of [Text];
        Ordinals: List of [Integer];
    begin
        Names := MessageType.Names();
        Ordinals := MessageType.Ordinals();
        MessageType := Enum::"Message Type ori".FromInteger(Ordinals.Get(Names.IndexOf(TypeName)));
        Assert.IsTrue(ContractMgt.GetContract(MessageType, Contract), TypeName + ' must declare a contract.');
    end;

    /// <summary>#216 AC1/2/4/5: every published type has accurate English-only chapters in English sessions.</summary>
    [Test]
    procedure Scenario_216_AllContracts_EN()
    begin
        Assert216Contracts(1033);
    end;

    /// <summary>#216 AC1/2/4/5: the same chapters remain English in Icelandic sessions.</summary>
    [Test]
    procedure Scenario_216_AllContracts_IS()
    begin
        Assert216Contracts(1039);
    end;

    local procedure Assert216Contracts(LanguageId: Integer)
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        MessageType: Enum "Message Type ori";
        Contract: JsonObject;
        ErrorToken: JsonToken;
        ErrorsToken: JsonToken;
        CodeToken: JsonToken;
        ResponseToken: JsonToken;
        FieldToken: JsonToken;
        NameToken: JsonToken;
        DescriptionToken: JsonToken;
        UnknownText: Text;
        WarningsText: Text;
        ContractText: Text;
        Name: Text;
        Names: List of [Text];
        Ordinals: List of [Integer];
        Index: Integer;
        Found: Integer;
        PreviousLanguage: Integer;
    begin
        // [GIVEN] Both session languages and all registered Subscription.* types, including the sole read type.
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Names := MessageType.Names();
        Ordinals := MessageType.Ordinals();
        for Index := 1 to Names.Count() do begin
            Name := Names.Get(Index);
            if Name.StartsWith('Subscription.') then begin
                Found += 1;
                MessageType := Enum::"Message Type ori".FromInteger(Ordinals.Get(Index));
                Clear(Contract);
                Assert.IsTrue(ContractMgt.GetContract(MessageType, Contract), Name);
                Contract.Get('errors', ErrorsToken);
                Clear(UnknownText);
                foreach ErrorToken in ErrorsToken.AsArray() do begin
                    Assert.IsTrue(ErrorToken.AsObject().Get('code', CodeToken), Name + ': every error needs a code.');
                    Assert.AreNotEqual('', CodeToken.AsValue().AsText(), Name + ': no empty error codes.');
                    if CodeToken.AsValue().AsText() = 'UnknownParameter' then
                        ErrorToken.WriteTo(UnknownText);
                end;
                Assert.AreNotEqual('', UnknownText, Name + ': unknown-key behavior is documented.');
                if MessageType = MessageType::"Subscription.Billing.PreviewDocuments" then
                    Assert.IsTrue(UnknownText.Contains('warned about, or refused'), Name + ': read exception.')
                else begin
                    Assert.IsTrue(UnknownText.Contains('with or without strict'), Name + ': writes always refuse.');
                    Assert.IsTrue(UnknownText.Contains('Nothing was executed'), Name);
                    Assert.IsFalse(UnknownText.Contains('warned about, or refused'), Name);
                end;
                Contract.Get('response', ResponseToken);
                ResponseToken.AsObject().Get('fields', ResponseToken);
                Clear(WarningsText);
                foreach FieldToken in ResponseToken.AsArray() do begin
                    FieldToken.AsObject().Get('name', NameToken);
                    if NameToken.AsValue().AsText() = 'warnings' then begin
                        FieldToken.AsObject().Get('description', DescriptionToken);
                        WarningsText := DescriptionToken.AsValue().AsText();
                    end;
                end;
                if MessageType = MessageType::"Subscription.Billing.PreviewDocuments" then
                    Assert.IsTrue(WarningsText.Contains('Conditions that would stop or complicate'), Name + ': preserve preview conditions.')
                else begin
                    Assert.IsTrue(WarningsText.Contains('unused subject'), Name);
                    Assert.IsTrue(WarningsText.Contains('unknown data key is refused'), Name);
                    Assert.IsTrue(WarningsText.Contains('with or without strict'), Name);
                end;
                ErrorsToken.WriteTo(ContractText);
                if Name in ['Subscription.Billing.CreateDocuments', 'Subscription.Billing.PostDocuments', 'Subscription.Deferral.Release'] then begin
                    Assert.IsTrue(ContractText.Contains('ConfirmationRequired'), Name);
                    Assert.IsTrue(ContractText.Contains('ConfirmationMismatch'), Name);
                end;
                if Name = 'Subscription.Renewal.Extend' then
                    foreach ErrorToken in ErrorsToken.AsArray() do begin
                        ErrorToken.WriteTo(ContractText);
                        if ContractText.Contains('Neither contract number was given.') then begin
                            ErrorToken.AsObject().Get('code', CodeToken);
                            Assert.AreEqual('MissingParameter', CodeToken.AsValue().AsText(), Name);
                        end;
                    end;
            end;
        end;
        GlobalLanguage(PreviousLanguage);
        Assert.AreEqual(33, Found, 'Audit every published Subscription type.');
    end;

    /// <summary>#216 AC1/5: every non-read type refuses the same extra key regardless of root strict.</summary>
    [Test]
    procedure Scenario_216_AllWriteTypes_UnknownKey_BothStrictModes()
    var
        MessageType: Enum "Message Type ori";
        Names: List of [Text];
        Ordinals: List of [Integer];
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
        Index: Integer;
        Found: Integer;
    begin
        // [WHEN] The public dispatcher validates each write contract before its business operation.
        Names := MessageType.Names();
        Ordinals := MessageType.Ordinals();
        Request.Add('x216Unknown', true);
        for Index := 1 to Names.Count() do
            if Names.Get(Index).StartsWith('Subscription.') and (Names.Get(Index) <> 'Subscription.Billing.PreviewDocuments') then begin
                MessageType := Enum::"Message Type ori".FromInteger(Ordinals.Get(Index));
                Response := Dispatch216(MessageType, Request, false);
                Response.Get('code', Token);
                Assert.AreEqual('UnknownParameter', Token.AsValue().AsText(), Names.Get(Index) + ': strict omitted.');
                Response := Dispatch216(MessageType, Request, true);
                Response.Get('code', Token);
                Assert.AreEqual('UnknownParameter', Token.AsValue().AsText(), Names.Get(Index) + ': strict true.');
                Found += 1;
            end;
        Assert.AreEqual(32, Found, 'All non-read types must refuse.');
    end;

    /// <summary>#216 AC1: PreviewDocuments warns without strict and refuses with strict.</summary>
    [Test]
    procedure Scenario_216_Preview_UnknownKey_BothStrictModes()
    var
        BillingTemplate: Record Microsoft.SubscriptionBilling."Billing Template";
        TestLibrary: Codeunit "Sub Test Library ori";
        Request: JsonObject;
        Response: JsonObject;
        Token: JsonToken;
    begin
        // [GIVEN] An empty owned template; no business data can be created by preview.
        TestLibrary.InitSubscriptionBilling();
        BillingTemplate.Init();
        BillingTemplate.Code := 'X216PREVIEW';
        BillingTemplate.Insert(false);
        Request.Add('billingTemplateCode', BillingTemplate.Code);
        Request.Add('x216Unknown', true);
        Response := Dispatch216(Enum::"Message Type ori"::"Subscription.Billing.PreviewDocuments", Request, false);
        Response.Get('status', Token);
        Assert.AreEqual('Success', Token.AsValue().AsText(), 'The read type accepts an extra key without strict.');
        Assert.IsTrue(Response.Get('warnings', Token), 'The unknown key must produce a warning.');
        Assert.IsTrue(Token.AsArray().Count() > 0, 'The warning list must not be empty.');
        Response := Dispatch216(Enum::"Message Type ori"::"Subscription.Billing.PreviewDocuments", Request, true);
        Response.Get('code', Token);
        Assert.AreEqual('UnknownParameter', Token.AsValue().AsText(), 'Strict read refuses the same extra key.');
        BillingTemplate.Delete(false);
    end;

    local procedure Dispatch216(MessageType: Enum "Message Type ori"; Request: JsonObject; Strict: Boolean) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        RequestText: Text;
        ResponseText: Text;
        ContentType: Text[100];
    begin
        Request.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        if Strict then
            Dispatcher.ExecuteStrict(MessageType, Enum::"Message Version ori"::"1.0", '', 'X216', 'application/json', RequestContent, ResponseContent, ContentType, true)
        else
            Dispatcher.Execute(MessageType, Enum::"Message Version ori"::"1.0", '', 'X216', 'application/json', RequestContent, ResponseContent, ContentType, true);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), ResponseText);
    end;

    /// <summary>#216 AC4: archive wording has one article and catalogue Icelandic names the import explicitly.</summary>
    [Test]
    procedure Scenario_216_ArchiveAndIcelandicImportWording()
    var
        CreateDocuments: Codeunit Origo.Bifrost.SubscriptionBilling."Sub Bil CrDocs Impl ori";
        DeleteData: Codeunit Origo.Bifrost.SubscriptionBilling."Sub Usg DelData Impl ori";
        Notes: Text;
        PreviousLanguage: Integer;
    begin
        CreateDocuments.GetNotes(Notes);
        Assert.IsFalse(Notes.Contains('the the'), Notes);
        Assert.IsTrue(Notes.Contains('the billing archive'), Notes);
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1039);
        Assert.IsTrue(DeleteData.GetDescription().Contains('vinna innflutninginn aftur'), DeleteData.GetDescription());
        Assert.IsTrue(DeleteData.GetSelectionDescription().Contains('vinna innflutninginn aftur'), DeleteData.GetSelectionDescription());
        GlobalLanguage(PreviousLanguage);
    end;
}
