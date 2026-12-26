namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Purchases.Document;
using Origo.Bifrost;
using Origo.Bifrost.SubscriptionBilling;
using System.Security.AccessControl;
using System.TestLibraries.Utilities;

/// <summary>Checks localized document captions in app-owned refusal text without posting a document.</summary>
codeunit 95727 "Sub Help Wording Tst ori"
{
    Subtype = Test;
    TestPermissions = Disabled;

    var
        Assert: Codeunit "Library Assert";
        TestLibrary: Codeunit "Sub Test Library ori";

    [Test]
    procedure Scenario_64AC06_RefusalCaptions_EN()
    begin
        AssertCaptions(1033, 'Invoice', 'Credit Memo');
    end;

    [Test]
    procedure Scenario_64AC06_RefusalCaptions_IS()
    begin
        AssertCaptions(1039, 'Reikningur', 'Kreditreikningur');
    end;

    [Test]
    procedure Scenario_64AC02_PreviewDescriptions_EN()
    begin
        AssertPreviewDescriptions(1033);
    end;

    [Test]
    procedure Scenario_64AC02_PreviewDescriptions_IS()
    begin
        AssertPreviewDescriptions(1039);
    end;

    local procedure AssertPreviewDescriptions(LanguageId: Integer)
    var
        CustomerPreview: Codeunit "Sub Con PrvInvoice Impl ori";
        VendorPreview: Codeunit "Sub Vend PrvInv Impl ori";
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        Assert.IsTrue((StrLen(CustomerPreview.GetDescription()) >= 20) and (StrLen(CustomerPreview.GetDescription()) <= 200), 'Customer preview description must be 20–200 characters.');
        Assert.IsTrue((StrLen(VendorPreview.GetDescription()) >= 20) and (StrLen(VendorPreview.GetDescription()) <= 200), 'Vendor preview description must be 20–200 characters.');
        GlobalLanguage(PreviousLanguage);
    end;

    [Test]
    procedure Scenario_64_ForceName_MatchesInstalledCaption()
    var
        PermissionSet: Record "Aggregate Permission Set";
        ContractMgt: Codeunit "Msg Contract Mgt ori";
        UpdateDates: Codeunit "Sub Con UpdDates Impl ori";
        Contract: JsonObject;
        ContractText: Text;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(1033);
        PermissionSet.SetRange(Scope, PermissionSet.Scope::System);
        PermissionSet.SetRange("Role ID", 'BIFROST FORCE ORI');
        PermissionSet.FindFirst();
        Assert.AreEqual('Force Field Access', PermissionSet.Name, 'The installed Foundation caption is unchanged.');
        ContractMgt.GetContract(Enum::"Message Type ori"::"Subscription.Contract.UpdateLineDates", Contract);
        Contract.WriteTo(ContractText);
        Assert.IsFalse(ContractText.Contains(PermissionSet.Name), 'Help must not name Force Field Access.');
        Assert.IsFalse(UpdateDates.GetDescription().Contains(PermissionSet.Name), 'Discovery must not name Force Field Access.');
        Assert.IsTrue(UpdateDates.GetDescription().Contains('An administrator grants the needed field access'), 'Discovery names the administrator route.');
        GlobalLanguage(1039);
        Assert.IsFalse(UpdateDates.GetDescription().Contains('Þvinga reitaaðgang'), 'The Icelandic discovery must not name the permission set.');
        Assert.IsTrue(UpdateDates.GetDescription().Contains('Kerfisstjóri veitir nauðsynlegan reitaaðgang'), 'The Icelandic discovery names the administrator.');
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure AssertCaptions(LanguageId: Integer; InvoiceCaption: Text; CreditMemoCaption: Text)
    var
        Response: JsonObject;
        PreviousLanguage: Integer;
    begin
        PreviousLanguage := GlobalLanguage();
        GlobalLanguage(LanguageId);
        // Open purchase documents no billing run created: only an existing document is "not created by Subscription Billing" (#217).
        InsertForeignDocument("Purchase Document Type"::Invoice);
        InsertForeignDocument("Purchase Document Type"::"Credit Memo");
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", ForeignRequest('Invoice'));
        TestLibrary.AssertRefusal(Response, 'PreconditionFailed', InvoiceCaption);
        Response := TestLibrary.Run(Enum::"Message Type ori"::"Subscription.Billing.PostDocuments", ForeignRequest('Credit Memo'));
        TestLibrary.AssertRefusal(Response, 'PreconditionFailed', CreditMemoCaption);
        if LanguageId = 1039 then
            TestLibrary.AssertRefusal(Response, 'PreconditionFailed', 'áskriftarreikningagerð');
        GlobalLanguage(PreviousLanguage);
    end;

    local procedure InsertForeignDocument(DocumentType: Enum "Purchase Document Type")
    var
        PurchaseHeader: Record "Purchase Header";
    begin
        if PurchaseHeader.Get(DocumentType, 'XS64-OWN-NONEXIST') then
            exit;
        PurchaseHeader.Init();
        PurchaseHeader."Document Type" := DocumentType;
        PurchaseHeader."No." := 'XS64-OWN-NONEXIST';
        PurchaseHeader.Insert(false);
    end;

    local procedure ForeignRequest(DocumentType: Text) Request: JsonObject
    var
        Entry: JsonObject;
        Documents: JsonArray;
    begin
        Entry.Add('partner', 'Vendor');
        Entry.Add('documentType', DocumentType);
        Entry.Add('documentNo', 'XS64-OWN-NONEXIST');
        Documents.Add(Entry);
        Request.Add('documents', Documents);
    end;
}
