namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;

/// <summary>
/// AC01–AC05 for issue #8: PreviewDocuments skip/take aligned with Foundation (omit→0/100,
/// negatives Error, take clamped to 1000, documentCount unpaginated, documents paged).
/// Licensed calls run through the public Dispatcher ori (Execute, OmitCommit); #153 added the
/// licence guard, so a direct call on an unlicensed temporary argument is refused (AC2 tests below).
/// </summary>
codeunit 95709 "Sub Bil PrvDocs SkipTst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        SkipEnLbl: Label 'skip must be zero or greater.', Locked = true;
        SkipIsLbl: Label 'skip verður að vera núll eða stærra.', Locked = true;
        TakeEnLbl: Label 'take must be zero or greater.', Locked = true;
        TakeIsLbl: Label 'take verður að vera núll eða stærra.', Locked = true;
        TemplateCodeTok: Label 'BF8PAGE', Locked = true;
        NotLicensedEnTok: Label 'This operation requires a valid license.', Locked = true;
        NotLicensedIsTok: Label 'Þessi aðgerð krefst gilds leyfis.', Locked = true;
        ContractNoTxt: Label 'C%1', Locked = true;
        MissingPropertyTxt: Label 'Missing property %1', Locked = true;

    [Test]
    procedure AC01_OmittedSkipTake_DefaultsTo0And100_AndPagesGroups()
    var
        ResponseJson: JsonObject;
        Documents: JsonArray;
    begin
        // [SCENARIO] Omit skip/take with more than 100 groups → defaults 0/100, page size 100, documentCount is full total.
        Initialize();
        EnsureTemplate();
        EnsureDocumentGroups(105);

        ResponseJson := InvokePreview('');

        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), 'PreviewDocuments should succeed.');
        Assert.AreEqual(0, ReadInteger(ResponseJson, 'skip'), 'Omitted skip must default to 0.');
        Assert.AreEqual(100, ReadInteger(ResponseJson, 'take'), 'Omitted take must default to 100.');
        Assert.AreEqual(105, ReadInteger(ResponseJson, 'documentCount'), 'documentCount must be the unpaginated total.');
        Documents := ReadArray(ResponseJson, 'documents');
        Assert.AreEqual(100, Documents.Count(), 'documents must be the first page of 100 groups.');
        Assert.IsTrue(ReadBoolean(ResponseJson, 'hasMore'), 'hasMore must be true when groups remain.');
    end;

    [Test]
    procedure Scenario_AC09_NegativeSkip()
    var
        ResponseJson: JsonObject;
    begin
        // [SCENARIO] skip: -1 through the dispatcher (committing run, so the refusal is answered) → Foundation error.
        Initialize();
        EnsureTemplate();

        ResponseJson := InvokePreviewWith('{"skip":-1}', false);

        Assert.AreEqual('Error', ReadText(ResponseJson, 'status'), 'A negative skip must be answered with status Error.');
        Assert.IsTrue(StrPos(ReadText(ResponseJson, 'error'), ExpectedText(SkipEnLbl, SkipIsLbl)) > 0, 'The Error response must carry the localized Foundation message.');
    end;

    [Test]
    procedure Scenario_AC10_NegativeTake()
    var
        ResponseJson: JsonObject;
    begin
        // [SCENARIO] take: -1 through the dispatcher (committing run, so the refusal is answered) → Foundation error.
        Initialize();
        EnsureTemplate();

        ResponseJson := InvokePreviewWith('{"take":-1}', false);

        Assert.AreEqual('Error', ReadText(ResponseJson, 'status'), 'A negative take must be answered with status Error.');
        Assert.IsTrue(StrPos(ReadText(ResponseJson, 'error'), ExpectedText(TakeEnLbl, TakeIsLbl)) > 0, 'The Error response must carry the localized Foundation message.');
    end;

    [Test]
    procedure AC04_TakeAbove1000_IsClampedTo1000()
    var
        ResponseJson: JsonObject;
    begin
        // [SCENARIO] take above Foundation max → clamped to 1000 (not rejected). No product clamp below 1000.
        Initialize();
        EnsureTemplate();
        EnsureDocumentGroups(3);

        ResponseJson := InvokePreview('{"take":1001}');

        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), 'PreviewDocuments should succeed.');
        Assert.AreEqual(1000, ReadInteger(ResponseJson, 'take'), 'take above 1000 must clamp to 1000.');
        Assert.AreEqual(3, ReadInteger(ResponseJson, 'documentCount'), 'documentCount stays the true total.');
        Assert.AreEqual(3, ReadArray(ResponseJson, 'documents').Count(), 'All three groups fit in the clamped page.');
        Assert.IsFalse(ReadBoolean(ResponseJson, 'hasMore'), 'hasMore must be false when the page covers the total.');
    end;

    [Test]
    procedure AC05_ContractDocumentsPaginationLimits1000()
    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        Contract: JsonObject;
        SkipParameter: JsonObject;
        TakeParameter: JsonObject;
    begin
        // [SCENARIO] The PreviewDocuments contract documents skip and take with their defaults and the Foundation ceiling 1000.
        Initialize();

        // [WHEN] The contract chapters are read, as Help.Implementation.Get reads them
        ContractMgt.GetContract(Enum::"Message Type ori"::"Subscription.Billing.PreviewDocuments", Contract);

        // [THEN] skip and take are parameters with their defaults, and the ceiling is stated
        Assert.IsTrue(FindParameter(Contract, 'skip', SkipParameter), 'The parameters chapter must document skip.');
        Assert.IsTrue(FindParameter(Contract, 'take', TakeParameter), 'The parameters chapter must document take.');
        Assert.AreEqual(0, ReadInteger(SkipParameter, 'default'), 'skip must default to 0.');
        Assert.AreEqual(100, ReadInteger(TakeParameter, 'default'), 'take must default to 100.');
        Assert.IsTrue(ReadText(TakeParameter, 'description').Contains('1000'), 'The take parameter must state the ceiling 1000.');
        Assert.IsTrue(ReadText(Contract, 'notes').Contains('hard maximum of 1000'), 'The notes must document the Foundation ceiling 1000.');
    end;

    [Test]
    procedure DocumentCountDivergesFromPage_WhenTakeIsSmaller()
    var
        ResponseJson: JsonObject;
    begin
        // [SCENARIO] take=2 with 5 groups → documentCount=5, documents.Count=2, hasMore=true.
        Initialize();
        EnsureTemplate();
        EnsureDocumentGroups(5);

        ResponseJson := InvokePreview('{"take":2}');

        Assert.AreEqual(5, ReadInteger(ResponseJson, 'documentCount'), 'documentCount is unpaginated.');
        Assert.AreEqual(2, ReadArray(ResponseJson, 'documents').Count(), 'documents is the page.');
        Assert.AreEqual(2, ReadInteger(ResponseJson, 'take'), 'take echoes the request.');
        Assert.IsTrue(ReadBoolean(ResponseJson, 'hasMore'), 'hasMore when more groups remain.');
    end;

    /// <summary>#153 AC3: Subscription.Billing.PreviewDocuments through the public Dispatcher ori succeeds on a seeded template.</summary>
    [Test]
    procedure AC153_03_Dispatcher_PreviewDocuments_Succeeds()
    var
        ResponseJson: JsonObject;
    begin
        // [GIVEN] A template with two unbilled proposal groups
        Initialize();
        EnsureTemplate();
        EnsureDocumentGroups(2);

        // [WHEN] The type is sent through the dispatcher
        ResponseJson := InvokePreview('');

        // [THEN] It succeeds and reports the two documents
        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), 'PreviewDocuments through the dispatcher must succeed.');
        Assert.AreEqual(2, ReadInteger(ResponseJson, 'documentCount'), 'The seeded fixture must produce two documents.');
        Assert.AreEqual(2, ReadArray(ResponseJson, 'documents').Count(), 'Both documents fit in the default page.');
        ClearTemplateLines();
    end;

    /// <summary>#153 AC1, AC2: unlicensed direct calls (Codeunit.Run, ExecuteBifrostTask, PerformWrite) are refused in English.</summary>
    [Test]
    procedure AC153_02_UnlicensedDirectCalls_English_Refused()
    begin
        AssertDirectCallsRefused(1033, NotLicensedEnTok);
    end;

    /// <summary>#153 AC1, AC2: unlicensed direct calls are refused in Icelandic.</summary>
    [Test]
    procedure AC153_02_UnlicensedDirectCalls_Icelandic_Refused()
    begin
        AssertDirectCallsRefused(1039, NotLicensedIsTok);
    end;

    /// <summary>#153 AC1, AC2: a user with only O365 Basic and BIFROST Full ori is refused the same way through Codeunit.Run.</summary>
    [Test]
    procedure AC153_02_UnlicensedCodeunitRun_RestrictedUser_Refused()
    var
        TempArgument: Record "Message Argument ori" temporary;
        LowerPermissions: Codeunit "Library - Lower Permissions";
        LineCount: Integer;
    begin
        // [GIVEN] A template with proposal lines and an otherwise valid unlicensed argument
        Initialize();
        EnsureTemplate();
        EnsureDocumentGroups(2);
        LineCount := TemplateLineCount();
        Commit();
        NewUnlicensedArgument(TempArgument);

        // [WHEN] A restricted user runs the Impl directly
        LowerPermissions.SetO365Basic();
        LowerPermissions.AddPermissionSet('BIFROST Full ori');
        asserterror Codeunit.Run(Codeunit::"Sub Bil PrvDocs Impl ori", TempArgument);
        LowerPermissions.SetOutsideO365Scope();

        // [THEN] The licence error is raised, no answer is written and the lines are unchanged
        Assert.ExpectedError(ExpectedText(NotLicensedEnTok, NotLicensedIsTok));
        AssertNothingAnswered(TempArgument, LineCount, 'Codeunit.Run as restricted user');
        ClearTemplateLines();
        Commit();
    end;

    local procedure AssertDirectCallsRefused(LanguageId: Integer; Expected: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
        Impl: Codeunit "Sub Bil PrvDocs Impl ori";
        SavedLanguage: Integer;
        LineCount: Integer;
    begin
        // [GIVEN] A template with proposal lines (the AC3 fixture) and an otherwise valid unlicensed argument
        Initialize();
        EnsureTemplate();
        EnsureDocumentGroups(2);
        LineCount := TemplateLineCount();
        Commit();
        NewUnlicensedArgument(TempArgument);
        SavedLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);

        // [WHEN] The Impl is run directly / [THEN] licence error, no answer, lines unchanged
        asserterror Codeunit.Run(Codeunit::"Sub Bil PrvDocs Impl ori", TempArgument);
        Assert.ExpectedError(Expected);
        AssertNothingAnswered(TempArgument, LineCount, 'Codeunit.Run');

        // [WHEN] ExecuteBifrostTask is called directly / [THEN] licence error, no answer, lines unchanged
        asserterror Impl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(Expected);
        AssertNothingAnswered(TempArgument, LineCount, 'ExecuteBifrostTask');

        // [WHEN] The public PerformWrite is called directly / [THEN] licence error, no answer, lines unchanged
        asserterror Impl.PerformWrite(TempArgument);
        Assert.ExpectedError(Expected);
        AssertNothingAnswered(TempArgument, LineCount, 'PerformWrite');

        GlobalLanguage(SavedLanguage);
        ClearTemplateLines();
        Commit();
    end;

    local procedure NewUnlicensedArgument(var TempArgument: Record "Message Argument ori" temporary)
    var
        RequestJson: JsonObject;
    begin
        TempArgument.Reset();
        TempArgument.DeleteAll();
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.Billing.PreviewDocuments";
        TempArgument.Insert(true);
        RequestJson.Add('billingTemplateCode', TemplateCodeTok);
        TempArgument.SetRequestJson(RequestJson);
    end;

    local procedure AssertNothingAnswered(var TempArgument: Record "Message Argument ori" temporary; LineCount: Integer; PathName: Text)
    var
        ResponseJson: JsonObject;
        Token: JsonToken;
    begin
        ResponseJson := TempArgument.GetResponseJson();
        if ResponseJson.Get('status', Token) then
            Assert.AreNotEqual('Success', Token.AsValue().AsText(), 'An unlicensed call must not answer Success: ' + PathName);
        Assert.IsFalse(ResponseJson.Contains('documents'), 'An unlicensed call must not return a preview: ' + PathName);
        Assert.AreEqual(LineCount, TemplateLineCount(), 'The Billing Line count must be unchanged: ' + PathName);
    end;

    local procedure TemplateLineCount(): Integer
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetRange("Billing Template Code", TemplateCodeTok);
        exit(BillingLine.Count());
    end;

    local procedure Initialize()
    begin
        ClearTemplateLines();
    end;

    local procedure EnsureTemplate()
    var
        BillingTemplate: Record "Billing Template";
    begin
        if BillingTemplate.Get(TemplateCodeTok) then
            exit;
        BillingTemplate.Init();
        BillingTemplate.Code := TemplateCodeTok;
        BillingTemplate.Description := 'Bifrost #8 paging fixture';
        BillingTemplate.Partner := BillingTemplate.Partner::Customer;
        BillingTemplate.Insert(false);
    end;

    local procedure ClearTemplateLines()
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetRange("Billing Template Code", TemplateCodeTok);
        BillingLine.DeleteAll(false);
    end;

    local procedure EnsureDocumentGroups(GroupCount: Integer)
    var
        BillingLine: Record "Billing Line";
        Index: Integer;
        ContractNo: Code[20];
        NextEntryNo: Integer;
    begin
        // Isolate fixture rows, then allocate Entry Nos past any existing AutoIncrement/demo rows.
        // Insert(false) does not reliably advance SQL identity when demo data already occupies 1..n.
        ClearTemplateLines();
        NextEntryNo := NextBillingLineEntryNo();
        for Index := 1 to GroupCount do begin
            ContractNo := CopyStr(StrSubstNo(ContractNoTxt, Format(100000 + Index)), 1, 20);

            BillingLine.Init();
            BillingLine."Entry No." := NextEntryNo;
            NextEntryNo += 1;
            BillingLine."Billing Template Code" := TemplateCodeTok;
            BillingLine."Document Type" := BillingLine."Document Type"::None;
            BillingLine.Partner := BillingLine.Partner::Customer;
            BillingLine."Partner No." := 'P00001';
            BillingLine."Subscription Contract No." := ContractNo;
            BillingLine.Amount := Index;
            BillingLine.Insert(false);
        end;
    end;

    local procedure NextBillingLineEntryNo(): Integer
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.Reset();
        if BillingLine.FindLast() then
            exit(BillingLine."Entry No." + 1);
        exit(1);
    end;

    local procedure InvokePreview(RequestJsonText: Text) Response: JsonObject
    begin
        Response := InvokePreviewWith(RequestJsonText, true);
    end;

    local procedure InvokePreviewWith(RequestJsonText: Text; OmitCommit: Boolean) Response: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        RequestJson: JsonObject;
        RequestText: Text;
        ResponseText: Text;
        ContentType: Text[100];
        EmptyTaskId: Guid;
        MessageId: Guid;
        ResponseTime: Duration;
    begin
        if RequestJsonText <> '' then
            RequestJson.ReadFrom(RequestJsonText);
        if not RequestJson.Contains('billingTemplateCode') then
            RequestJson.Add('billingTemplateCode', TemplateCodeTok);
        RequestJson.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        // The committing path answers in the caller's session language, so the localized assertions read their own language (#208).
        if OmitCommit then
            Dispatcher.Execute(Enum::"Message Type ori"::"Subscription.Billing.PreviewDocuments", "Message Version ori"::"1.0", '', 'XSB153', 'application/json', RequestContent, ResponseContent, ContentType, OmitCommit)
        else
            Dispatcher.EnqueueAndProcess(Enum::"Message Type ori"::"Subscription.Billing.PreviewDocuments", "Message Version ori"::"1.0", '', 'XSB153', 'application/json',
                RequestContent, EmptyTaskId, GlobalLanguage(), MessageId, ResponseContent, ContentType, ResponseTime);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(Response.ReadFrom(ResponseText), 'The dispatcher must return JSON.');
    end;

    local procedure ReadText(Json: JsonObject; Name: Text): Text
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Json.Get(Name, Token), StrSubstNo(MissingPropertyTxt, Name));
        exit(Token.AsValue().AsText());
    end;

    local procedure ReadInteger(Json: JsonObject; Name: Text): Integer
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Json.Get(Name, Token), StrSubstNo(MissingPropertyTxt, Name));
        exit(Token.AsValue().AsInteger());
    end;

    local procedure ReadBoolean(Json: JsonObject; Name: Text): Boolean
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Json.Get(Name, Token), StrSubstNo(MissingPropertyTxt, Name));
        exit(Token.AsValue().AsBoolean());
    end;

    local procedure ReadArray(Json: JsonObject; Name: Text): JsonArray
    var
        Token: JsonToken;
    begin
        Assert.IsTrue(Json.Get(Name, Token), StrSubstNo(MissingPropertyTxt, Name));
        exit(Token.AsArray());
    end;

    local procedure FindParameter(Contract: JsonObject; Name: Text; var Parameter: JsonObject): Boolean
    var
        Token: JsonToken;
    begin
        foreach Token in ReadArray(Contract, 'parameters') do
            if ReadText(Token.AsObject(), 'name') = Name then begin
                Parameter := Token.AsObject();
                exit(true);
            end;
        exit(false);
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
