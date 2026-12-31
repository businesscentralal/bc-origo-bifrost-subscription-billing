namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Foundation.UOM;
using Microsoft.Inventory.Item;
using Microsoft.Purchases.Document;
using Microsoft.Purchases.Vendor;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Document;
using Microsoft.SubscriptionBilling;
using Origo.Bifrost;
using System.TestLibraries.Utilities;

/// <summary>
/// An invoice or its preview is refused before anything is written when a line to be billed belongs to an item Subscription whose
/// Unit of Measure the invoicing item does not have (#222). All five types go through the dispatcher, in 1033 and 1039.
/// </summary>
codeunit 95744 "Sub Invoicing Unit Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TestLibrary: Codeunit "Sub Test Library ori";
        TestSubLib: Codeunit "Sub Test Lib ori";
        Language: Integer;
        PreviousLanguage: Integer;
        AddUnitToItemEnuTxt: Label 'Add unit %1 to item %2, or choose a unit on Subscription %3 that both items have, then send the same request again.', Locked = true;
        AddUnitToItemIslTxt: Label 'Bættu einingunni %1 við vöruna %2, eða veldu einingu á áskriftinni %3 sem báðar vörurnar hafa, og sendu síðan sömu beiðni aftur.', Locked = true;
        AddSourceUnitEnuTxt: Label 'Add a unit of item %1 to item %2, fill it in on Subscription %3, then send the same request again.', Locked = true;
        AddSourceUnitIslTxt: Label 'Bættu einingu vörunnar %1 við vöruna %2, fylltu hana út á áskriftinni %3 og sendu síðan sömu beiðni aftur.', Locked = true;
        NoUnitEnuTxt: Label 'Subscription %1 has no Unit of Measure, so item %2 cannot be invoiced.', Locked = true;
        NoUnitIslTxt: Label 'Áskriftin %1 er ekki með mælieiningu, svo ekki er hægt að reikningsfæra vöruna %2.', Locked = true;
        ItemLacksUnitEnuTxt: Label 'Subscription %1 has Unit of Measure %2, which item %3 does not have, so the item cannot be invoiced.', Locked = true;
        ItemLacksUnitIslTxt: Label 'Áskriftin %1 er með mælieininguna %2, sem varan %3 hefur ekki, svo ekki er hægt að reikningsfæra vöruna.', Locked = true;
        FillUnitEnuTxt: Label 'Fill in Unit of Measure on Subscription %1 with a unit that item %2 has, then send the same request again.', Locked = true;
        FillUnitIslTxt: Label 'Fylltu út mælieiningu á áskriftinni %1 með einingu sem varan %2 hefur og sendu síðan sömu beiðni aftur.', Locked = true;
        BillingLinesOfLineTxt: Label 'Billing lines of Subscription Line %1', Locked = true;

    [Test]
    procedure CustomerPreviewEmptyUnit_EN()
    begin
        Start(1033);
        CustomerCheck(Enum::"Message Type ori"::"Subscription.Contract.PreviewInvoice");
        Stop();
    end;

    [Test]
    procedure CustomerPreviewEmptyUnit_IS()
    begin
        Start(1039);
        CustomerCheck(Enum::"Message Type ori"::"Subscription.Contract.PreviewInvoice");
        Stop();
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure CustomerCreateEmptyUnit_EN()
    begin
        Start(1033);
        CustomerCheck(Enum::"Message Type ori"::"Subscription.Contract.CreateInvoice");
        Stop();
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure CustomerCreateEmptyUnit_IS()
    begin
        Start(1039);
        CustomerCheck(Enum::"Message Type ori"::"Subscription.Contract.CreateInvoice");
        Stop();
    end;

    [Test]
    procedure VendorPreviewEmptyUnit_EN()
    begin
        Start(1033);
        VendorCheck(Enum::"Message Type ori"::"Subscription.VendorContract.PreviewInvoice");
        Stop();
    end;

    [Test]
    procedure VendorPreviewEmptyUnit_IS()
    begin
        Start(1039);
        VendorCheck(Enum::"Message Type ori"::"Subscription.VendorContract.PreviewInvoice");
        Stop();
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure VendorCreateEmptyUnit_EN()
    begin
        Start(1033);
        VendorCheck(Enum::"Message Type ori"::"Subscription.VendorContract.CreateInvoice");
        Stop();
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure VendorCreateEmptyUnit_IS()
    begin
        Start(1039);
        VendorCheck(Enum::"Message Type ori"::"Subscription.VendorContract.CreateInvoice");
        Stop();
    end;

    [Test]
    procedure AddLinesEmptyUnit_EN()
    begin
        Start(1033);
        AddLinesCheck();
        Stop();
    end;

    [Test]
    procedure AddLinesEmptyUnit_IS()
    begin
        Start(1039);
        AddLinesCheck();
        Stop();
    end;

    [Test]
    procedure UnitNotOnSourceItem_EN()
    begin
        Start(1033);
        UnitNotOnSourceItemCheck();
        Stop();
    end;

    [Test]
    procedure UnitNotOnSourceItem_IS()
    begin
        Start(1039);
        UnitNotOnSourceItemCheck();
        Stop();
    end;

    [Test]
    procedure UnitNotOnInvoicingItem_EN()
    begin
        Start(1033);
        UnitNotOnInvoicingItemCheck(false);
        Stop();
    end;

    [Test]
    procedure UnitNotOnInvoicingItem_IS()
    begin
        Start(1039);
        UnitNotOnInvoicingItemCheck(false);
        Stop();
    end;

    [Test]
    procedure UnitNotOnInvoicingItemShared_EN()
    begin
        Start(1033);
        UnitNotOnInvoicingItemCheck(true);
        Stop();
    end;

    [Test]
    procedure UnitNotOnInvoicingItemShared_IS()
    begin
        Start(1039);
        UnitNotOnInvoicingItemCheck(true);
        Stop();
    end;

    [Test]
    procedure EmptyUnitSharedUnit_EN()
    begin
        Start(1033);
        EmptyUnitOtherItemCheck(true);
        Stop();
    end;

    [Test]
    procedure EmptyUnitSharedUnit_IS()
    begin
        Start(1039);
        EmptyUnitOtherItemCheck(true);
        Stop();
    end;

    [Test]
    procedure EmptyUnitNoSharedUnit_EN()
    begin
        Start(1033);
        EmptyUnitOtherItemCheck(false);
        Stop();
    end;

    [Test]
    procedure EmptyUnitNoSharedUnit_IS()
    begin
        Start(1039);
        EmptyUnitOtherItemCheck(false);
        Stop();
    end;

    [Test]
    procedure TwoFaultySubscriptions_EN()
    begin
        Start(1033);
        TwoFaultySubscriptionsCheck();
        Stop();
    end;

    [Test]
    procedure TwoFaultySubscriptions_IS()
    begin
        Start(1039);
        TwoFaultySubscriptionsCheck();
        Stop();
    end;

    [Test]
    procedure OneSubscriptionTwoLines_EN()
    begin
        Start(1033);
        OneSubscriptionTwoLinesCheck();
        Stop();
    end;

    [Test]
    procedure OneSubscriptionTwoLines_IS()
    begin
        Start(1039);
        OneSubscriptionTwoLinesCheck();
        Stop();
    end;

    [Test]
    procedure OwnPendingLine_EN()
    begin
        Start(1033);
        OwnPendingLineCheck();
        Stop();
    end;

    [Test]
    procedure OwnPendingLine_IS()
    begin
        Start(1039);
        OwnPendingLineCheck();
        Stop();
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure UsageLineWithoutUsageIsNotChecked()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        UsageHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        UsageDataBilling: Record "Usage Data Billing";
        Response: JsonObject;
    begin
        // [SCENARIO 222] A usage-based line without unbilled usage is not billed, so its unit does not stop the invoice.
        Start(1033);
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        AddCustomerSubscription(UsageHeader, CustomerContract, true);
        SetUnit(UsageHeader."No.", '');
        FindLine(SubscriptionLine, UsageHeader."No.");
        Assert.IsTrue(SubscriptionLine."Usage Based Billing", 'The fixture line must be usage based.');

        // [WHEN] The line has unbilled usage, it is checked.
        UsageDataBilling.Init();
        UsageDataBilling."Entry No." := 0;
        UsageDataBilling.Partner := UsageDataBilling.Partner::Customer;
        UsageDataBilling."Subscription Header No." := UsageHeader."No.";
        UsageDataBilling."Subscription Line Entry No." := SubscriptionLine."Entry No.";
        UsageDataBilling."Charge Start Date" := WorkDate();
        UsageDataBilling."Charge End Date" := WorkDate() + 1;
        UsageDataBilling.Insert(false);
        Response := Call(Enum::"Message Type ori"::"Subscription.Contract.PreviewInvoice", ContractRequest(CustomerContract."No."));
        AssertNoUnit(Response, 'contractNo', UsageHeader."No.", UsageHeader."Source No.");
        UsageDataBilling.Delete(false);

        // [THEN] Without usage the other line is invoiced.
        Response := Call(Enum::"Message Type ori"::"Subscription.Contract.CreateInvoice", ContractRequest(CustomerContract."No."));
        AssertSuccess(Response);
        Assert.AreEqual(1, TestLibrary.ReadInteger(Response, 'billingLineCount'), TestLibrary.AsText(Response));
        Stop();
    end;

    [Test]
    procedure EndedLineIsNotChecked()
    var
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        EndedHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        Response: JsonObject;
    begin
        // [SCENARIO 222] AddLinesToInvoice uses the same skip rule for its candidates: an ended line is not billed.
        Start(1033);
        TestLibrary.CreateBillableVendorContract(VendorContract, SubscriptionHeader);
        AddVendorSubscription(EndedHeader, VendorContract);
        SetUnit(EndedHeader."No.", '');
        FindLine(SubscriptionLine, EndedHeader."No.");
        SubscriptionLine."Subscription Line End Date" := SubscriptionLine."Next Billing Date" - 1;
        SubscriptionLine.Modify(false);

        Response := Call(Enum::"Message Type ori"::"Subscription.VendorContract.AddLinesToInvoice", InvoiceRequest(CreatePurchaseInvoice(VendorContract."Buy-from Vendor No.")));
        AssertSuccess(Response);
        SubscriptionLine.Get(SubscriptionLine."Entry No.");
        AssertBillingLines(SubscriptionLine."Entry No.", 0);
        FindLine(SubscriptionLine, SubscriptionHeader."No.");
        AssertBillingLines(SubscriptionLine."Entry No.", 1);
        Stop();
    end;

    [Test]
    procedure BillingToDateBeforeNextBillingDateIsNotChecked()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        Request: JsonObject;
        Response: JsonObject;
    begin
        // [SCENARIO 222] A billing-to date before the Next Billing Date creates no billing line, so nothing is refused.
        Start(1033);
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        SetUnit(SubscriptionHeader."No.", '');
        Request := ContractRequest(CustomerContract."No.");
        Request.Add('billingToDate', Format(WorkDate() - 1, 0, 9));
        Response := Call(Enum::"Message Type ori"::"Subscription.Contract.PreviewInvoice", Request);
        AssertSuccess(Response);
        Assert.AreEqual(0, TestLibrary.ReadInteger(Response, 'wouldBillLineCount'), TestLibrary.AsText(Response));

        // The first day of the period is billed, so the line is checked.
        Request.Replace('billingToDate', Format(WorkDate(), 0, 9));
        Response := Call(Enum::"Message Type ori"::"Subscription.Contract.PreviewInvoice", Request);
        AssertNoUnit(Response, 'contractNo', SubscriptionHeader."No.", SubscriptionHeader."Source No.");
        Stop();
    end;

    [Test]
    procedure HarmonizedPeriodBeforeNextBillingDateIsNotChecked()
    var
        CustomerContract: Record "Customer Subscription Contract";
        ContractType: Record "Subscription Contract Type";
        SubscriptionHeader: Record "Subscription Header";
        Response: JsonObject;
    begin
        // [SCENARIO 222] Harmonized billing can end the period before the Next Billing Date; no billing line is created then.
        Start(1033);
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        SetUnit(SubscriptionHeader."No.", '');
        ContractType.Init();
        ContractType.Code := CopyStr(NewCode(), 1, MaxStrLen(ContractType.Code));
        ContractType.HarmonizedBillingCustContracts := true;
        ContractType.Insert(false);
        CustomerContract."Contract Type" := ContractType.Code;
        CustomerContract."Next Billing To" := WorkDate() - 1;
        CustomerContract.Modify(false);

        Response := Call(Enum::"Message Type ori"::"Subscription.Contract.PreviewInvoice", ContractRequest(CustomerContract."No."));
        AssertSuccess(Response);
        Assert.AreEqual(0, TestLibrary.ReadInteger(Response, 'wouldBillLineCount'), TestLibrary.AsText(Response));
        Stop();
    end;

    [Test]
    [HandlerFunctions('DocumentsCreatedMessageHandler')]
    procedure LineOnDocumentIsNotChecked()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        Response: JsonObject;
    begin
        // [SCENARIO 222] A line that already sits on an unposted invoice is not billed again, so a changed unit does not matter.
        Start(1033);
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        AssertSuccess(Call(Enum::"Message Type ori"::"Subscription.Contract.CreateInvoice", ContractRequest(CustomerContract."No.")));
        SetUnit(SubscriptionHeader."No.", '');
        FindLine(SubscriptionLine, SubscriptionHeader."No.");
        SubscriptionLine."Next Billing Date" := WorkDate();
        SubscriptionLine.Modify(false);

        Response := Call(Enum::"Message Type ori"::"Subscription.Contract.CreateInvoice", ContractRequest(CustomerContract."No."));
        AssertSuccess(Response);
        Assert.AreEqual(0, TestLibrary.ReadInteger(Response, 'billingLineCount'), TestLibrary.AsText(Response));
        Stop();
    end;

    [Test]
    procedure NothingDueKeepsSuccess()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        Request: JsonObject;
    begin
        // [SCENARIO 222] No due line: the answer stays Success, also with an own pending line whose unit is empty.
        Start(1033);
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        ProposePendingLine(SubscriptionHeader."No.");
        SetUnit(SubscriptionHeader."No.", '');
        Request.Add('contractNo', CustomerContract."No.");
        Request.Add('billingDate', Format(WorkDate(), 0, 9));
        AssertSuccess(Call(Enum::"Message Type ori"::"Subscription.Contract.PreviewInvoice", Request));
        AssertSuccess(Call(Enum::"Message Type ori"::"Subscription.Contract.CreateInvoice", Request));
        Stop();
    end;

    [Test]
    procedure GLAccountSubscriptionIsNotChecked()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        Response: JsonObject;
    begin
        // [SCENARIO 222] Only a Subscription of type Item has an invoicing item.
        Start(1033);
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        SubscriptionHeader.Get(SubscriptionHeader."No.");
        SubscriptionHeader.Type := SubscriptionHeader.Type::"G/L Account";
        SubscriptionHeader."Unit of Measure" := '';
        SubscriptionHeader.Modify(false);
        Response := Call(Enum::"Message Type ori"::"Subscription.Contract.PreviewInvoice", ContractRequest(CustomerContract."No."));
        AssertSuccess(Response);
        Assert.AreEqual(1, TestLibrary.ReadInteger(Response, 'wouldBillLineCount'), TestLibrary.AsText(Response));
        Stop();
    end;

    [MessageHandler]
    procedure DocumentsCreatedMessageHandler(MessageText: Text[1024])
    begin
        Assert.AreNotEqual('', MessageText, 'Business Central confirms the created documents.');
    end;

    local procedure CustomerCheck(MessageType: Enum "Message Type ori")
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
    begin
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        RefuseThenSucceed(MessageType, SubscriptionHeader."No.", 'contractNo', ContractRequest(CustomerContract."No."));
    end;

    local procedure VendorCheck(MessageType: Enum "Message Type ori")
    var
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
    begin
        TestLibrary.CreateBillableVendorContract(VendorContract, SubscriptionHeader);
        RefuseThenSucceed(MessageType, SubscriptionHeader."No.", 'contractNo', ContractRequest(VendorContract."No."));
    end;

    local procedure AddLinesCheck()
    var
        VendorContract: Record "Vendor Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
    begin
        TestLibrary.CreateBillableVendorContract(VendorContract, SubscriptionHeader);
        RefuseThenSucceed(Enum::"Message Type ori"::"Subscription.VendorContract.AddLinesToInvoice", SubscriptionHeader."No.", 'purchaseInvoiceNo',
            InvoiceRequest(CreatePurchaseInvoice(VendorContract."Buy-from Vendor No.")));
    end;

    /// <summary>The empty unit is refused and nothing changes; the same request succeeds after the unit is filled in.</summary>
    local procedure RefuseThenSucceed(MessageType: Enum "Message Type ori"; SubscriptionNo: Code[20]; Parameter: Text; Request: JsonObject)
    var
        SubscriptionHeader: Record "Subscription Header";
        Response: JsonObject;
        UnitCode: Code[10];
        Before: Text;
    begin
        SubscriptionHeader.Get(SubscriptionNo);
        UnitCode := SubscriptionHeader."Unit of Measure";
        Assert.AreNotEqual('', UnitCode, 'The fixture Subscription must start with a unit.');
        SetUnit(SubscriptionNo, '');
        Before := State(SubscriptionNo);

        Response := Call(MessageType, Request);
        AssertNoUnit(Response, Parameter, SubscriptionNo, SubscriptionHeader."Source No.");
        Assert.AreEqual(Before, State(SubscriptionNo), 'A refused call must not add or change a billing line or document.');

        SetUnit(SubscriptionNo, UnitCode);
        Response := Call(MessageType, Request);
        AssertSuccess(Response);
        case MessageType of
            MessageType::"Subscription.VendorContract.AddLinesToInvoice":
                Assert.AreNotEqual(0, TestLibrary.ReadInteger(Response, 'linesAdded'), TestLibrary.AsText(Response));
            MessageType::"Subscription.Contract.PreviewInvoice",
            MessageType::"Subscription.VendorContract.PreviewInvoice":
                Assert.AreEqual(1, TestLibrary.ReadInteger(Response, 'wouldBillLineCount'), TestLibrary.AsText(Response));
            else
                Assert.AreEqual(1, TestLibrary.ReadArray(Response, 'documents').Count(), TestLibrary.AsText(Response));
        end;
    end;

    local procedure UnitNotOnSourceItemCheck()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        UnitCode: Code[10];
    begin
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        UnitCode := CopyStr(NewCode(), 1, MaxStrLen(UnitCode));
        SetUnit(SubscriptionHeader."No.", UnitCode);
        AssertUnitRefusal(Preview(CustomerContract."No."), 'contractNo',
            UnitNotOnItemText(SubscriptionHeader."No.", UnitCode, SubscriptionHeader."Source No."),
            FillInText(SubscriptionHeader."No.", SubscriptionHeader."Source No."));
    end;

    local procedure UnitNotOnInvoicingItemCheck(SharedUnit: Boolean)
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        UnitCode: Code[10];
        InvoicingItemNo: Code[20];
    begin
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        InvoicingItemNo := UseOtherInvoicingItem(SubscriptionHeader."No.", SharedUnit);
        UnitCode := AddItemUnit(SubscriptionHeader."Source No.", '');
        SetUnit(SubscriptionHeader."No.", UnitCode);
        AssertUnitRefusal(Preview(CustomerContract."No."), 'contractNo',
            UnitNotOnItemText(SubscriptionHeader."No.", UnitCode, InvoicingItemNo),
            Pick(
                StrSubstNo(AddUnitToItemEnuTxt, UnitCode, InvoicingItemNo, SubscriptionHeader."No."),
                StrSubstNo(AddUnitToItemIslTxt, UnitCode, InvoicingItemNo, SubscriptionHeader."No.")));

        AddItemUnit(InvoicingItemNo, UnitCode);
        AssertSuccess(Preview(CustomerContract."No."));
    end;

    local procedure EmptyUnitOtherItemCheck(SharedUnit: Boolean)
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        InvoicingItemNo: Code[20];
        NextStep: Text;
    begin
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        InvoicingItemNo := UseOtherInvoicingItem(SubscriptionHeader."No.", SharedUnit);
        SetUnit(SubscriptionHeader."No.", '');
        if SharedUnit then
            NextStep := FillInText(SubscriptionHeader."No.", InvoicingItemNo)
        else
            NextStep := Pick(
                StrSubstNo(AddSourceUnitEnuTxt, SubscriptionHeader."Source No.", InvoicingItemNo, SubscriptionHeader."No."),
                StrSubstNo(AddSourceUnitIslTxt, SubscriptionHeader."Source No.", InvoicingItemNo, SubscriptionHeader."No."));
        AssertUnitRefusal(Preview(CustomerContract."No."), 'contractNo', NoUnitText(SubscriptionHeader."No.", InvoicingItemNo), NextStep);
    end;

    local procedure TwoFaultySubscriptionsCheck()
    var
        CustomerContract: Record "Customer Subscription Contract";
        Item: Record Item;
        FirstHeader: Record "Subscription Header";
        SecondHeader: Record "Subscription Header";
        FirstLine: Record "Subscription Line";
        SecondLine: Record "Subscription Line";
    begin
        // The Subscription with the lower number gets the later line, so the order is by Subscription No.
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreateSubscription(FirstHeader, Item."No.", '');
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SecondHeader, 0D);
        FirstHeader.SetHideValidationDialog(true);
        FirstHeader.Validate("End-User Customer No.", CustomerContract."Sell-to Customer No.");
        FirstHeader.Modify(true);
        AddCustomerLines(FirstHeader, CustomerContract, false);
        FindLine(FirstLine, FirstHeader."No.");
        FindLine(SecondLine, SecondHeader."No.");
        Assert.IsTrue((FirstHeader."No." < SecondHeader."No.") and (FirstLine."Entry No." > SecondLine."Entry No."), 'The fixture order must differ.');
        SetUnit(FirstHeader."No.", '');
        SetUnit(SecondHeader."No.", '');
        AssertUnitRefusal(Preview(CustomerContract."No."), 'contractNo',
            NoUnitText(FirstHeader."No.", Item."No.") + ' ' + Pick('Number of other Subscriptions with the same fault: 1.', 'Fjöldi annarra áskrifta með sömu villu: 1.'),
            FillInText(FirstHeader."No.", Item."No."));
    end;

    local procedure OneSubscriptionTwoLinesCheck()
    var
        CustomerContract: Record "Customer Subscription Contract";
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
    begin
        TestLibrary.CreateBillableCustomerContract(CustomerContract, SubscriptionHeader, 0D);
        AddCustomerLines(SubscriptionHeader, CustomerContract, false);
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionHeader."No.");
        Assert.AreEqual(2, SubscriptionLine.Count(), 'The fixture Subscription must have two lines.');
        SetUnit(SubscriptionHeader."No.", '');
        // The whole text is compared, so a count of other Subscriptions would fail.
        AssertNoUnit(Preview(CustomerContract."No."), 'contractNo', SubscriptionHeader."No.", SubscriptionHeader."Source No.");
    end;

    local procedure OwnPendingLineCheck()
    var
        CustomerContract: Record "Customer Subscription Contract";
        DueHeader: Record "Subscription Header";
        PendingHeader: Record "Subscription Header";
        Before: Text;
    begin
        // The contract's own pending line is billed with the due line, so its unit is checked.
        TestLibrary.CreateBillableCustomerContract(CustomerContract, DueHeader, 0D);
        AddCustomerSubscription(PendingHeader, CustomerContract, false);
        ProposePendingLine(PendingHeader."No.");
        SetUnit(PendingHeader."No.", '');
        Before := State(PendingHeader."No.") + State(DueHeader."No.");
        AssertNoUnit(Preview(CustomerContract."No."), 'contractNo', PendingHeader."No.", PendingHeader."Source No.");
        AssertNoUnit(Call(Enum::"Message Type ori"::"Subscription.Contract.CreateInvoice", ContractRequest(CustomerContract."No.")), 'contractNo', PendingHeader."No.", PendingHeader."Source No.");
        Assert.AreEqual(Before, State(PendingHeader."No.") + State(DueHeader."No."), 'A refused call must not add or change a billing line or document.');
    end;

    local procedure Start(LanguageId: Integer)
    var
        BillingLine: Record "Billing Line";
    begin
        PreviousLanguage := GlobalLanguage();
        Language := LanguageId;
        GlobalLanguage(LanguageId);
        // A pending line of an earlier test would refuse this one. Test isolation restores the company.
        BillingLine.SetRange("Billing Template Code", '');
        BillingLine.SetRange("Document Type", Enum::"Rec. Billing Document Type"::None);
        BillingLine.DeleteAll(false);
    end;

    local procedure Stop()
    begin
        GlobalLanguage(PreviousLanguage);
    end;

    /// <summary>Dispatches in the test's language with a commit, so a refusal comes back as an answer. Test isolation removes the data.</summary>
    local procedure Call(MessageType: Enum "Message Type ori"; Request: JsonObject): JsonObject
    begin
        Commit();
        exit(TestSubLib.Invoke(MessageType, '', Request.Clone().AsObject(), false, Language));
    end;

    local procedure Preview(ContractNo: Code[20]): JsonObject
    begin
        exit(Call(Enum::"Message Type ori"::"Subscription.Contract.PreviewInvoice", ContractRequest(ContractNo)));
    end;

    local procedure ContractRequest(ContractNo: Code[20]) Request: JsonObject
    begin
        Request.Add('contractNo', ContractNo);
        Request.Add('billingDate', Format(WorkDate(), 0, 9));
    end;

    local procedure InvoiceRequest(InvoiceNo: Code[20]) Request: JsonObject
    begin
        Request.Add('purchaseInvoiceNo', InvoiceNo);
    end;

    local procedure CreatePurchaseInvoice(VendorNo: Code[20]): Code[20]
    var
        PurchaseHeader: Record "Purchase Header";
    begin
        PurchaseHeader.Init();
        PurchaseHeader."Document Type" := PurchaseHeader."Document Type"::Invoice;
        PurchaseHeader.Insert(true);
        PurchaseHeader.Validate("Buy-from Vendor No.", VendorNo);
        PurchaseHeader.Modify(true);
        exit(PurchaseHeader."No.");
    end;

    local procedure AddCustomerSubscription(var SubscriptionHeader: Record "Subscription Header"; CustomerContract: Record "Customer Subscription Contract"; UsageBased: Boolean)
    var
        Item: Record Item;
    begin
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", CustomerContract."Sell-to Customer No.");
        AddCustomerLines(SubscriptionHeader, CustomerContract, UsageBased);
    end;

    local procedure AddCustomerLines(SubscriptionHeader: Record "Subscription Header"; CustomerContract: Record "Customer Subscription Contract"; UsageBased: Boolean)
    var
        Customer: Record Customer;
        Item: Record Item;
        SubscriptionPackage: Record "Subscription Package";
    begin
        Item.Get(SubscriptionHeader."Source No.");
        TestLibrary.CreatePackage(SubscriptionPackage, not UsageBased, false, false);
        if UsageBased then
            TestLibrary.AddUsageBasedCustomerLine(SubscriptionPackage.Code);
        TestLibrary.AssignPackageToItem(Item."No.", SubscriptionPackage.Code, false);
        Customer.Get(CustomerContract."Sell-to Customer No.");
        TestLibrary.SetContractAccounts(Customer."Gen. Bus. Posting Group", Item."Gen. Prod. Posting Group");
        TestLibrary.RunLineCreate(SubscriptionHeader."No.", SubscriptionPackage.Code, WorkDate(), 0D);
        TestLibrary.RunGetLines(Enum::"Message Type ori"::"Subscription.Contract.GetLines", CustomerContract."No.");
    end;

    local procedure AddVendorSubscription(var SubscriptionHeader: Record "Subscription Header"; VendorContract: Record "Vendor Subscription Contract")
    var
        Vendor: Record Vendor;
        Item: Record Item;
        SubscriptionPackage: Record "Subscription Package";
    begin
        TestLibrary.CreateSubscriptionItem(Item);
        TestLibrary.CreatePackage(SubscriptionPackage, false, true, false);
        TestLibrary.AssignPackageToItem(Item."No.", SubscriptionPackage.Code, false);
        Vendor.Get(VendorContract."Buy-from Vendor No.");
        TestLibrary.SetContractAccounts(Vendor."Gen. Bus. Posting Group", Item."Gen. Prod. Posting Group");
        TestLibrary.CreateSubscription(SubscriptionHeader, Item."No.", '');
        TestLibrary.RunLineCreate(SubscriptionHeader."No.", SubscriptionPackage.Code, WorkDate(), 0D);
        TestLibrary.RunGetLines(Enum::"Message Type ori"::"Subscription.VendorContract.GetLines", VendorContract."No.");
    end;

    /// <summary>Gives the Subscription's line another invoicing item, which shares the source item's base unit or no unit at all.</summary>
    local procedure UseOtherInvoicingItem(SubscriptionNo: Code[20]; SharedUnit: Boolean): Code[20]
    var
        Item: Record Item;
        SubscriptionHeader: Record "Subscription Header";
        SubscriptionLine: Record "Subscription Line";
        ItemUnitOfMeasure: Record "Item Unit of Measure";
    begin
        TestLibrary.CreateSubscriptionItem(Item);
        ItemUnitOfMeasure.SetRange("Item No.", Item."No.");
        ItemUnitOfMeasure.DeleteAll(false);
        AddItemUnit(Item."No.", '');
        SubscriptionHeader.Get(SubscriptionNo);
        if SharedUnit then
            AddItemUnit(Item."No.", SubscriptionHeader."Unit of Measure");
        FindLine(SubscriptionLine, SubscriptionNo);
        SubscriptionLine."Invoicing Item No." := Item."No.";
        SubscriptionLine.Modify(false);
        exit(Item."No.");
    end;

    /// <summary>Adds a unit to the item; an empty code makes a new unit that no other item has.</summary>
    local procedure AddItemUnit(ItemNo: Code[20]; UnitCode: Code[10]): Code[10]
    var
        UnitOfMeasure: Record "Unit of Measure";
        ItemUnitOfMeasure: Record "Item Unit of Measure";
    begin
        if UnitCode = '' then begin
            UnitCode := CopyStr(NewCode(), 1, MaxStrLen(UnitCode));
            UnitOfMeasure.Init();
            UnitOfMeasure.Code := UnitCode;
            UnitOfMeasure.Insert(false);
        end;
        ItemUnitOfMeasure.Init();
        ItemUnitOfMeasure."Item No." := ItemNo;
        ItemUnitOfMeasure.Code := UnitCode;
        ItemUnitOfMeasure."Qty. per Unit of Measure" := 1;
        ItemUnitOfMeasure.Insert(false);
        exit(UnitCode);
    end;

    local procedure ProposePendingLine(SubscriptionNo: Code[20])
    var
        SubscriptionLine: Record "Subscription Line";
        TempSubscriptionLine: Record "Subscription Line" temporary;
        BillingProposal: Codeunit "Billing Proposal";
    begin
        FindLine(SubscriptionLine, SubscriptionNo);
        TempSubscriptionLine := SubscriptionLine;
        TempSubscriptionLine.Insert(false);
        BillingProposal.CreateBillingProposalForPurchaseHeader(SubscriptionLine.Partner, TempSubscriptionLine, WorkDate(), 0D);
        AssertBillingLines(SubscriptionLine."Entry No.", 1);
    end;

    local procedure FindLine(var SubscriptionLine: Record "Subscription Line"; SubscriptionNo: Code[20])
    begin
        SubscriptionLine.Reset();
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionNo);
        SubscriptionLine.FindFirst();
    end;

    local procedure SetUnit(SubscriptionNo: Code[20]; UnitCode: Code[10])
    var
        SubscriptionHeader: Record "Subscription Header";
    begin
        SubscriptionHeader.Get(SubscriptionNo);
        SubscriptionHeader."Unit of Measure" := UnitCode;
        SubscriptionHeader.Modify(false);
    end;

    /// <summary>The billing lines and Next Billing Dates of the Subscription, and the number of unposted documents and their lines.</summary>
    local procedure State(SubscriptionNo: Code[20]) Result: Text
    var
        BillingLine: Record "Billing Line";
        SubscriptionLine: Record "Subscription Line";
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        PurchaseHeader: Record "Purchase Header";
        PurchaseLine: Record "Purchase Line";
        StateTok: Label '%1/%2/%3/%4/%5;', Locked = true;
    begin
        Result := StrSubstNo(StateTok, BillingLine.Count(), SalesHeader.Count(), SalesLine.Count(), PurchaseHeader.Count(), PurchaseLine.Count());
        SubscriptionLine.SetRange("Subscription Header No.", SubscriptionNo);
        if SubscriptionLine.FindSet() then
            repeat
                Result += StrSubstNo(StateTok, SubscriptionLine."Entry No.", SubscriptionLine."Next Billing Date", SubscriptionLine.SystemModifiedAt, '', '');
            until SubscriptionLine.Next() = 0;
        BillingLine.SetRange("Subscription Header No.", SubscriptionNo);
        if BillingLine.FindSet() then
            repeat
                Result += StrSubstNo(StateTok, BillingLine."Entry No.", BillingLine."Document No.", BillingLine.Amount, BillingLine."Billing to", BillingLine.SystemModifiedAt);
            until BillingLine.Next() = 0;
    end;

    local procedure NewCode(): Code[20]
    begin
        exit(CopyStr('X' + DelChr(Format(CreateGuid(), 0, 4), '=', '{}-'), 1, 10));
    end;

    local procedure Pick(English: Text; Icelandic: Text): Text
    begin
        if Language = 1039 then
            exit(Icelandic);
        exit(English);
    end;

    local procedure NoUnitText(SubscriptionNo: Code[20]; ItemNo: Code[20]): Text
    begin
        exit(Pick(
            StrSubstNo(NoUnitEnuTxt, SubscriptionNo, ItemNo),
            StrSubstNo(NoUnitIslTxt, SubscriptionNo, ItemNo)));
    end;

    local procedure UnitNotOnItemText(SubscriptionNo: Code[20]; UnitCode: Code[10]; ItemNo: Code[20]): Text
    begin
        exit(Pick(
            StrSubstNo(ItemLacksUnitEnuTxt, SubscriptionNo, UnitCode, ItemNo),
            StrSubstNo(ItemLacksUnitIslTxt, SubscriptionNo, UnitCode, ItemNo)));
    end;

    local procedure FillInText(SubscriptionNo: Code[20]; ItemNo: Code[20]): Text
    begin
        exit(Pick(
            StrSubstNo(FillUnitEnuTxt, SubscriptionNo, ItemNo),
            StrSubstNo(FillUnitIslTxt, SubscriptionNo, ItemNo)));
    end;

    local procedure AssertNoUnit(Response: JsonObject; Parameter: Text; SubscriptionNo: Code[20]; ItemNo: Code[20])
    begin
        AssertUnitRefusal(Response, Parameter, NoUnitText(SubscriptionNo, ItemNo), FillInText(SubscriptionNo, ItemNo));
    end;

    local procedure AssertUnitRefusal(Response: JsonObject; Parameter: Text; ErrorText: Text; NextStep: Text)
    begin
        Assert.AreEqual('Error', TestLibrary.ReadText(Response, 'status'), TestLibrary.AsText(Response));
        Assert.AreEqual('PreconditionFailed', TestLibrary.ReadText(Response, 'code'), TestLibrary.AsText(Response));
        Assert.AreEqual(Parameter, TestLibrary.ReadText(Response, 'parameter'), TestLibrary.AsText(Response));
        Assert.AreEqual(ErrorText, TestLibrary.ReadText(Response, 'error'), TestLibrary.AsText(Response));
        Assert.AreEqual(NextStep, TestLibrary.ReadText(Response, 'nextStep'), TestLibrary.AsText(Response));
    end;

    local procedure AssertSuccess(Response: JsonObject)
    begin
        Assert.AreEqual('Success', TestLibrary.ReadText(Response, 'status'), TestLibrary.AsText(Response));
    end;

    local procedure AssertBillingLines(SubscriptionLineEntryNo: Integer; Expected: Integer)
    var
        BillingLine: Record "Billing Line";
    begin
        BillingLine.SetRange("Subscription Line Entry No.", SubscriptionLineEntryNo);
        Assert.AreEqual(Expected, BillingLine.Count(), StrSubstNo(BillingLinesOfLineTxt, SubscriptionLineEntryNo));
    end;
}
