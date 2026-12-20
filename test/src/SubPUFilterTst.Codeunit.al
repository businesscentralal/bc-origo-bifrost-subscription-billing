namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.TestLibraries.Utilities;

/// <summary>PR #25 B2: exercises the public dispatcher and persisted price update template filters.</summary>
codeunit 95708 "Sub PU Filter Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TemplateCodeTok: Label 'XPR25FILTER', Locked = true;
        LicenceRequiredEnLbl: Label 'This operation requires a valid license.', Locked = true;
        LicenceRequiredIsLbl: Label 'Þessi aðgerð krefst gilds leyfis.', Locked = true;

    /// <summary>A valid customer contract filter persists and selects only the intended fixture.</summary>
    [Test]
    procedure Scenario_AC16_ContractFilter()
    var
        CustomerContract: Record "Customer Subscription Contract";
        ResponseJson: JsonObject;
        StoredView: Text;
    begin
        // PR #25 B2 | Time: no date dependence | Risk: None
        // [GIVEN] Two contracts and a customer price update template.
        Initialize(false);
        CreateCustomerContract('XPR25MATCH');
        CreateCustomerContract('XPR25OTHER');
        // [WHEN] The public message entry point receives a valid view.
        ResponseJson := InvokeFilter('contract', 'WHERE("No."=FILTER(XPR25MATCH))', true);
        // [THEN] The persisted view matches only the intended row and other Blobs survive.
        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), 'Expected a successful filter write. ' + ResponseAsText(ResponseJson));
        StoredView := ReadStoredFilter('contract');
        CustomerContract.SetView(StoredView);
        AssertFilterResponse(ResponseJson, 'contract', 'SORTING(No.) WHERE(No.=FILTER(XPR25MATCH))');
        Assert.AreEqual('XPR25MATCH', CustomerContract.GetFilter("No."), 'The numeric stored view must retain the intended filter.');
        Assert.IsFalse(ReadText(ResponseJson, 'filter').Contains('Field3'), 'Internal field identifiers must not be echoed.');
        Assert.AreEqual(1, CustomerContract.Count(), 'Stored filter must not broaden the intended rows.');
        CustomerContract.ReadIsolation := IsolationLevel::ReadCommitted;
        CustomerContract.FindFirst();
        Assert.AreEqual('XPR25MATCH', CustomerContract."No.", 'Wrong contract selected.');
        AssertOtherFiltersUnchanged('contract');
        CleanupFixture();
    end;

    /// <summary>Vendor templates validate against the vendor contract table.</summary>
    [Test]
    procedure Filter_ValidVendorContract_PersistsVendorView()
    var
        VendorContract: Record "Vendor Subscription Contract";
        ResponseJson: JsonObject;
    begin
        // PR #25 B2 | Time: no date dependence | Risk: None
        // [GIVEN] A vendor template and two vendor contracts.
        Initialize(true);
        if VendorContract.Get('XPR25VENDOR') then
            VendorContract.Delete(false);
        if VendorContract.Get('XPR25VOTHER') then
            VendorContract.Delete(false);
        VendorContract.Init();
        VendorContract."No." := 'XPR25VENDOR';
        VendorContract.Insert(false);
        VendorContract.Init();
        VendorContract."No." := 'XPR25VOTHER';
        VendorContract.Insert(false);
        // [WHEN] A valid vendor contract filter is dispatched.
        ResponseJson := InvokeFilter('contract', 'WHERE("No."=FILTER(XPR25VENDOR))', true);
        // [THEN] The vendor view selects only the intended vendor contract.
        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), 'Vendor filter must succeed.');
        VendorContract.Reset();
        VendorContract.SetView(ReadStoredFilter('contract'));
        Assert.AreEqual(1, VendorContract.Count(), 'Vendor view must select one contract.');
        VendorContract.ReadIsolation := IsolationLevel::ReadCommitted;
        VendorContract.FindFirst();
        Assert.AreEqual('XPR25VENDOR', VendorContract."No.", 'Wrong vendor contract selected.');
        AssertOtherFiltersUnchanged('contract');
        CleanupFixture();
    end;

    /// <summary>#138 AC17, PR #25 B2: subscription filtering changes only its Blob.</summary>
    [Test]
    procedure Scenario_AC17_SubscriptionFilter()
    var
        SubscriptionHeader: Record "Subscription Header";
        ResponseJson: JsonObject;
    begin
        // [GIVEN] A template with independent Blob values.
        Initialize(false);
        SubscriptionHeader.SetRange("No.", 'XPR25SUB');
        // [WHEN] A view using field names is dispatched in the run language.
        ResponseJson := InvokeFilter('subscription', 'WHERE("No."=FILTER(XPR25SUB))', true);
        // [THEN] The complete response and numeric stored view keep the subscription filter.
        AssertFilterResponse(ResponseJson, 'subscription', 'SORTING(No.) WHERE(No.=FILTER(XPR25SUB))');
        Assert.AreEqual(SubscriptionHeader.GetView(false), ReadStoredFilter('subscription'), 'Wrong subscription view.');
        AssertOtherFiltersUnchanged('subscription');
        CleanupFixture();
    end;

    /// <summary>#138 AC18, PR #25 B2: line filtering changes only its Blob.</summary>
    [Test]
    procedure Scenario_AC18_LineFilter()
    var
        SubscriptionLine: Record "Subscription Line";
        ResponseJson: JsonObject;
    begin
        // [GIVEN] A separate template fixture with independent Blob values.
        Initialize(false);
        SubscriptionLine.SetRange("Entry No.", 987654321);
        // [WHEN] A field-name view selects a subscription line.
        ResponseJson := InvokeFilter('line', 'WHERE("Entry No."=FILTER(987654321))', true);
        // [THEN] The complete response and numeric stored view keep the line filter.
        AssertFilterResponse(ResponseJson, 'line', 'SORTING(Entry No.) WHERE(Entry No.=FILTER(987654321))');
        Assert.AreEqual(SubscriptionLine.GetView(false), ReadStoredFilter('line'), 'Wrong line view.');
        AssertOtherFiltersUnchanged('line');
        CleanupFixture();
    end;

    /// <summary>Unknown WHERE fields fail closed, including when a valid filter precedes them.</summary>
    [Test]
    procedure Filter_UnknownWhereField_ReturnsErrorAndPreservesState()
    begin
        // PR #25 B2 | Time: no date dependence | Risk: None
        AssertRejectedFilter('WHERE("No."=FILTER(XPR25MATCH),MistypedField=FILTER(1))');
        CleanupFixture();
    end;

    /// <summary>Unknown SORTING fields cannot broaden the stored view.</summary>
    [Test]
    procedure Filter_UnknownSortingField_ReturnsErrorAndPreservesState()
    begin
        // PR #25 B2 | Time: no date dependence | Risk: None
        AssertRejectedFilter('SORTING(MistypedField) WHERE("No."=FILTER(XPR25MATCH))');
        CleanupFixture();
    end;

    /// <summary>Malformed parentheses produce a structured failure without a write.</summary>
    [Test]
    procedure Filter_UnbalancedView_ReturnsErrorAndPreservesState()
    begin
        // PR #25 B2 | Time: no date dependence | Risk: None
        AssertRejectedFilter('WHERE("No."=FILTER(XPR25MATCH)');
        CleanupFixture();
    end;

    /// <summary>A non-view string cannot replace an existing filter.</summary>
    [Test]
    procedure Filter_NotAView_ReturnsErrorAndPreservesState()
    begin
        // PR #25 B2 | Time: no date dependence | Risk: None
        AssertRejectedFilter('123');
        CleanupFixture();
    end;

    /// <summary>An empty filter clears only the selected Blob; an absent required property fails without writing.</summary>
    [Test]
    procedure Filter_EmptyClearsAndMissingRequiredValue_DoesNotWrite()
    var
        ResponseJson: JsonObject;
    begin
        // PR #25 B2 | Time: no date dependence | Risk: None
        // [GIVEN] Existing template filters.
        Initialize(false);
        // [WHEN] The required filter property contains an empty string.
        ResponseJson := InvokeFilter('contract', '', true);
        // [THEN] The selected Blob is cleared; the other filters are preserved.
        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), 'An empty string is a valid clear operation.');
        Assert.AreEqual('', ReadStoredFilter('contract'), 'Empty input must clear only the selected Blob.');
        AssertOtherFiltersUnchanged('contract');
        Initialize(false);
        // [WHEN] The required property is absent, the request fails before any write.
        ResponseJson := InvokeFilter('contract', '', false);
        Assert.AreEqual('Error', ReadText(ResponseJson, 'status'), 'Missing required filter must be refused.');
        Assert.AreEqual('MissingParameter', ReadText(ResponseJson, 'code'), 'The refusal must use the shared code.');
        Assert.AreEqual('filter', ReadText(ResponseJson, 'parameter'), 'The refusal must identify the missing filter.');
        Assert.AreNotEqual('', ReadText(ResponseJson, 'nextStep'), 'The refusal must explain recovery.');
        AssertAllFiltersUnchanged();
        CleanupFixture();
    end;

    /// <summary>A valid view without filters explicitly clears only the selected Blob.</summary>
    [Test]
    procedure Scenario_AC19_ClearFilter()
    var
        ResponseJson: JsonObject;
    begin
        // PR #25 B2 | Time: no date dependence | Risk: None
        // [GIVEN] A stored contract filter.
        Initialize(false);
        // [WHEN] The default, unfiltered view is supplied (the documented clear operation).
        ResponseJson := InvokeFilter('CONTRACT', 'SORTING("No.")', true);
        // [THEN] Only the contract Blob is cleared and the normalized target is returned.
        AssertFilterResponse(ResponseJson, 'contract', '');
        Assert.AreEqual('contract', ReadText(ResponseJson, 'target'), 'Target casing must be normalized.');
        Assert.AreEqual('', ReadStoredFilter('contract'), 'Default view must clear the Blob.');
        AssertOtherFiltersUnchanged('contract');
        CleanupFixture();
    end;

    [Test]
    procedure Scenario_AC20_FieldTokenValue()
    var
        CustomerContract: Record "Customer Subscription Contract";
        ResponseJson: JsonObject;
        FiltersToken: JsonToken;
        Filters: JsonObject;
    begin
        // [GIVEN] A filter value that happens to look like an internal field token.
        Initialize(false);
        CreateCustomerContract('Field3');
        CustomerContract.SetRange("No.", 'Field3');
        // [WHEN] The validated filter is stored and displayed from its numeric representation.
        ResponseJson := InvokeFilter('contract', 'WHERE("No."=FILTER(Field3))', true);
        // [THEN] Field names are readable while the literal value is unchanged.
        AssertFilterResponse(ResponseJson, 'contract', 'SORTING(No.) WHERE(No.=FILTER(FIELD3))');
        Assert.AreEqual(CustomerContract.GetView(false), ReadStoredFilter('contract'), 'Numeric stored view must preserve the Field3 literal.');
        ResponseJson.Get('filters', FiltersToken);
        Filters := FiltersToken.AsObject();
        AssertReadableView('SORTING(No.) WHERE(No.=FILTER(FIELD3))', ReadText(Filters, 'contract'));
        AssertOtherFiltersUnchanged('contract');
        CleanupFixture();
    end;

    // Independent #138 response oracle: empty is a present string for AC19; filtered
    // cases specify full SORTING/WHERE clauses. Equality excludes tokens in field positions
    // without rejecting a legitimate Field3 value.
    local procedure AssertFilterResponse(ResponseJson: JsonObject; TargetName: Text; ExpectedView: Text)
    var
        FiltersToken: JsonToken;
        Filters: JsonObject;
    begin
        Assert.AreEqual('Success', ReadText(ResponseJson, 'status'), ResponseAsText(ResponseJson));
        Assert.AreEqual(TemplateCodeTok, ReadText(ResponseJson, 'priceUpdateTemplateCode'), 'Wrong template.');
        Assert.AreEqual(TargetName, ReadText(ResponseJson, 'target'), 'Target must be normalized.');
        AssertReadableView(ExpectedView, ReadText(ResponseJson, 'filter'));
        Assert.IsTrue(ResponseJson.Get('filters', FiltersToken), 'Missing filters object.');
        Filters := FiltersToken.AsObject();
        if TargetName = 'contract' then
            AssertReadableView(ExpectedView, ReadText(Filters, 'contract'))
        else
            Assert.AreEqual('X existing contract filter', ReadText(Filters, 'contract'), 'Response changed the contract filter.');
        if TargetName = 'subscription' then
            AssertReadableView(ExpectedView, ReadText(Filters, 'subscription'))
        else
            Assert.AreEqual('X existing subscription filter', ReadText(Filters, 'subscription'), 'Response changed the subscription filter.');
        if TargetName = 'line' then
            AssertReadableView(ExpectedView, ReadText(Filters, 'line'))
        else
            Assert.AreEqual('X existing line filter', ReadText(Filters, 'line'), 'Response changed the line filter.');
    end;

    // BC 29 prefixes serialized views with VERSION(1); earlier supported platforms
    // omit it. Both independently specified alternatives retain the entire view.
    local procedure AssertReadableView(ExpectedView: Text; ActualView: Text)
    begin
        if (ExpectedView <> '') and (ActualView = 'VERSION(1) ' + ExpectedView) then
            exit;
        Assert.AreEqual(ExpectedView, ActualView, 'Wrong complete readable filter.');
    end;

    /// <summary>Issue #154 AC2: an unlicensed direct call is refused on every entry path and writes nothing (1033).</summary>
    [Test]
    procedure Scenario_154AC02_UnlicensedDirectCall_IsRefused_EN()
    begin
        AssertUnlicensedDirectCallRefused(1033, LicenceRequiredEnLbl);
    end;

    /// <summary>Issue #154 AC2: an unlicensed direct call is refused on every entry path and writes nothing (1039).</summary>
    [Test]
    procedure Scenario_154AC02_UnlicensedDirectCall_IsRefused_IS()
    begin
        AssertUnlicensedDirectCallRefused(1039, LicenceRequiredIsLbl);
    end;

    local procedure AssertUnlicensedDirectCallRefused(LanguageId: Integer; ExpectedLicenceError: Text)
    var
        TempArgument: Record "Message Argument ori" temporary;
        SetFilterImpl: Codeunit "Sub PU SetFilter Impl ori";
        RequestJson: JsonObject;
        PreviousLanguage: Integer;
    begin
        // [GIVEN] A template with three stored filters and an unlicensed temporary argument with a valid request
        Initialize(false);
        Commit(); // asserterror rolls back to the last commit; keep the fixture
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        RequestJson.Add('priceUpdateTemplateCode', TemplateCodeTok);
        RequestJson.Add('target', 'contract');
        RequestJson.Add('filter', 'WHERE("No."=FILTER(XPR25MATCH))');
        TempArgument.Init();
        TempArgument."Type" := Enum::"Message Type ori"::"Subscription.PriceUpdate.SetTemplateFilter";
        TempArgument.Insert(true);
        TempArgument.SetRequestJson(RequestJson);

        // [WHEN] OnRun is called directly [THEN] the licence error is raised and nothing is written
        asserterror Codeunit.Run(Codeunit::"Sub PU SetFilter Impl ori", TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertAllFiltersUnchanged();

        // [WHEN] ExecuteBifrostTask is called directly [THEN] the licence error is raised and nothing is written
        asserterror SetFilterImpl.ExecuteBifrostTask(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertAllFiltersUnchanged();

        // [WHEN] The public PerformWrite is called directly [THEN] the licence error is raised and nothing is written
        asserterror SetFilterImpl.PerformWrite(TempArgument);
        Assert.ExpectedError(ExpectedLicenceError);
        AssertAllFiltersUnchanged();
        GlobalLanguage(PreviousLanguage);
        CleanupFixture();
    end;

    local procedure CleanupFixture()
    var
        CustomerContract: Record "Customer Subscription Contract";
        VendorContract: Record "Vendor Subscription Contract";
        PriceUpdateTemplate: Record "Price Update Template";
    begin
        CustomerContract.SetFilter("No.", 'XPR25MATCH|XPR25OTHER|Field3');
        CustomerContract.DeleteAll(false);
        VendorContract.SetFilter("No.", 'XPR25VENDOR|XPR25VOTHER');
        VendorContract.DeleteAll(false);
        if PriceUpdateTemplate.Get(TemplateCodeTok) then
            PriceUpdateTemplate.Delete(false);
    end;

    local procedure Initialize(VendorPartner: Boolean)
    var
        PriceUpdateTemplate: Record "Price Update Template";
        FilterStream: OutStream;
    begin
        if PriceUpdateTemplate.Get(TemplateCodeTok) then
            PriceUpdateTemplate.Delete(false);
        PriceUpdateTemplate.Init();
        PriceUpdateTemplate.Code := TemplateCodeTok;
        PriceUpdateTemplate.Description := 'X PR25 filter fixture';
        if VendorPartner then
            PriceUpdateTemplate.Partner := PriceUpdateTemplate.Partner::Vendor
        else
            PriceUpdateTemplate.Partner := PriceUpdateTemplate.Partner::Customer;
        PriceUpdateTemplate."Subscription Contract Filter".CreateOutStream(FilterStream, TextEncoding::UTF8);
        FilterStream.WriteText('X existing contract filter');
        PriceUpdateTemplate."Subscription Filter".CreateOutStream(FilterStream, TextEncoding::UTF8);
        FilterStream.WriteText('X existing subscription filter');
        PriceUpdateTemplate."Subscription Line Filter".CreateOutStream(FilterStream, TextEncoding::UTF8);
        FilterStream.WriteText('X existing line filter');
        PriceUpdateTemplate.Insert(false);
    end;

    local procedure CreateCustomerContract(ContractNo: Code[20])
    var
        CustomerContract: Record "Customer Subscription Contract";
    begin
        if CustomerContract.Get(ContractNo) then
            CustomerContract.Delete(false);
        CustomerContract.Init();
        CustomerContract."No." := ContractNo;
        CustomerContract.Insert(false);
    end;

    local procedure ResponseAsText(ResponseJson: JsonObject) Result: Text

    begin

        ResponseJson.WriteTo(Result);

    end;



    local procedure InvokeFilter(TargetName: Text; FilterText: Text; IncludeFilter: Boolean) ResponseJson: JsonObject
    var
        Dispatcher: Codeunit "Dispatcher ori";
        RequestContent: BigText;
        ResponseContent: BigText;
        RequestJson: JsonObject;
        RequestText: Text;
        ResponseText: Text;
        ResponseContentType: Text[100];
    begin
        RequestJson.Add('priceUpdateTemplateCode', TemplateCodeTok);
        RequestJson.Add('target', TargetName);
        if IncludeFilter then
            RequestJson.Add('filter', FilterText);
        RequestJson.WriteTo(RequestText);
        RequestContent.AddText(RequestText);
        Dispatcher.Execute(Enum::"Message Type ori"::"Subscription.PriceUpdate.SetTemplateFilter",
            Enum::"Message Version ori"::"1.0", '', 'XPR25', 'application/json',
            RequestContent, ResponseContent, ResponseContentType);
        ResponseContent.GetSubText(ResponseText, 1);
        Assert.IsTrue(ResponseJson.ReadFrom(ResponseText), 'Dispatcher must return structured JSON.');
    end;

    local procedure AssertRejectedFilter(FilterText: Text)
    var
        ResponseJson: JsonObject;
    begin
        // [GIVEN] Three stored filters and a caller-supplied invalid view.
        Initialize(false);
        // [WHEN] The public dispatcher processes it.
        ResponseJson := InvokeFilter('contract', FilterText, true);
        // [THEN] Failure is structured and all template state survives.
        Assert.AreEqual('Error', ReadText(ResponseJson, 'status'), 'Invalid filter must fail closed.');
        Assert.AreNotEqual('', ReadText(ResponseJson, 'error'), 'Failure must explain the invalid filter.');
        Assert.AreNotEqual('', ReadText(ResponseJson, 'code'), 'Invalid views must have a structured error code.');
        Assert.AreNotEqual('', ReadText(ResponseJson, 'nextStep'), 'Invalid views must provide a corrective next step.');
        Assert.IsFalse(ResponseJson.Contains('callstack'), 'Errors must not expose a callstack.');
        Assert.AreEqual('filter', ReadText(ResponseJson, 'parameter'), 'The published filter parameter must be named instead of the internal tableView adapter.');
        AssertAllFiltersUnchanged();
    end;

    local procedure AssertAllFiltersUnchanged()
    begin
        Assert.AreEqual('X existing contract filter', ReadStoredFilter('contract'), 'Contract Blob was altered.');
        Assert.AreEqual('X existing subscription filter', ReadStoredFilter('subscription'), 'Subscription Blob was altered.');
        Assert.AreEqual('X existing line filter', ReadStoredFilter('line'), 'Line Blob was altered.');
    end;

    local procedure AssertOtherFiltersUnchanged(ChangedTarget: Text)
    begin
        if ChangedTarget <> 'contract' then
            Assert.AreEqual('X existing contract filter', ReadStoredFilter('contract'), 'Contract Blob was altered.');
        if ChangedTarget <> 'subscription' then
            Assert.AreEqual('X existing subscription filter', ReadStoredFilter('subscription'), 'Subscription Blob was altered.');
        if ChangedTarget <> 'line' then
            Assert.AreEqual('X existing line filter', ReadStoredFilter('line'), 'Line Blob was altered.');
    end;

    local procedure ReadStoredFilter(TargetName: Text) FilterText: Text
    var
        PriceUpdateTemplate: Record "Price Update Template";
        FilterStream: InStream;
    begin
        PriceUpdateTemplate.Get(TemplateCodeTok);
        PriceUpdateTemplate.CalcFields("Subscription Contract Filter", "Subscription Filter", "Subscription Line Filter");
        case TargetName of
            'contract':
                PriceUpdateTemplate."Subscription Contract Filter".CreateInStream(FilterStream, TextEncoding::UTF8);
            'subscription':
                PriceUpdateTemplate."Subscription Filter".CreateInStream(FilterStream, TextEncoding::UTF8);
            'line':
                PriceUpdateTemplate."Subscription Line Filter".CreateInStream(FilterStream, TextEncoding::UTF8);
        end;
        FilterStream.ReadText(FilterText);
    end;

    local procedure ReadText(ResponseJson: JsonObject; PropertyName: Text): Text
    var
        PropertyToken: JsonToken;
    begin
        Assert.IsTrue(ResponseJson.Get(PropertyName, PropertyToken), 'Missing response property: ' + PropertyName);
        Assert.IsTrue(PropertyToken.IsValue(), 'Expected string value: ' + PropertyName);
        Assert.IsFalse(PropertyToken.AsValue().IsNull(), 'Null is not a string: ' + PropertyName);
        Assert.IsFalse(PropertyToken.AsValue().IsUndefined(), 'Undefined is not a string: ' + PropertyName);
        exit(PropertyToken.AsValue().AsText());
    end;
}
