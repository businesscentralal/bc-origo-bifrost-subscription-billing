namespace Origo.Bifrost.SubscriptionBilling;

using Origo.Bifrost;

/// <summary>
/// Builds the contract chapters of the Subscription Billing message types: envelope, target,
/// parameters, response, errors, effect, related and workflow, per message type name, plus the
/// notes text several types share. What a single type alone says (overview, notes, examples)
/// lives on its own implementation codeunit.
/// </summary>
codeunit 10035075 "Sub Contract Parts ori"
{
    Access = Internal;

    var
        ContractMgt: Codeunit "Msg Contract Mgt ori";

    /// <summary>Builds the request envelope: how the subject is read and whether data is required.</summary>
    procedure GetEnvelope(MessageType: Text) Envelope: JsonObject
    var
        Subject: JsonObject;
        Forms: JsonArray;
        DataKey: Text;
        SubjectForm: Text;
    begin
        if GetSubjectKey(MessageType, DataKey, SubjectForm) then begin
            Subject.Add('use', 'optional');
            Forms.Add('string');
            Subject.Add('forms', Forms);
            if MessageType in ['Subscription.Usage.Process', 'Subscription.Usage.DeleteData'] then
                Subject.Add('description', 'The Usage Data Import entry number, written as a whole number. When set it is used instead of data.usageDataImportEntryNo; a subject that is not a whole number is refused.')
            else
                Subject.Add('description', 'The ' + SubjectForm.TrimEnd('.') + '. When set it is used instead of data.' + DataKey + ', and it may be at most 20 characters long.');
        end else begin
            Subject.Add('use', 'notUsed');
            Subject.Add('description', 'The subject is not read by this message type.');
        end;
        Envelope.Add('subject', Subject);
        Envelope.Add('dataRequired', MessageType in ['Subscription.Line.Create', 'Subscription.PriceUpdate.SetTemplateFilter', 'Subscription.Renewal.Extend', 'Subscription.Usage.ImportData', 'Subscription.Billing.SetTemplateFilter', 'Subscription.Contract.RemoveLine', 'Subscription.Package.RemoveItemAssignment', 'Subscription.Billing.PostDocuments', 'Subscription.Contract.MergeLines']);
        Envelope.Add('version', '1.0');
        Envelope.Add('contentType', 'text/json');
    end;

    /// <summary>Builds the record target, in resolution order, when the operation addresses one record.</summary>
    procedure GetTarget(MessageType: Text) Target: JsonArray
    var
        DataKey: Text;
        SubjectForm: Text;
    begin
        if not GetSubjectKey(MessageType, DataKey, SubjectForm) then
            exit;
        Target.Add(ContractMgt.TargetEntry('subject', SubjectForm, 'Used when the subject is set.'));
        Target.Add(ContractMgt.TargetEntry('data.' + DataKey, SubjectForm, 'Read when the subject is empty.'));
    end;

    /// <summary>The parameters of Subscription.Billing.ClearProposal.</summary>
    procedure ClearProposalParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('billingTemplateCode', 'string', false, 'The Billing Template whose proposal is cleared. May be supplied as the subject instead. Omit it to clear the billing lines without a Billing Template, which contractNo then has to narrow.'));
        Parameters.Add(ContractMgt.Parameter('contractNo', 'string', false, 'Clears only the proposal lines of this Customer or Vendor Subscription Contract. Required when billingTemplateCode is omitted.'));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Billing.ClearProposal')));
    end;

    /// <summary>The parameters of Subscription.Billing.DeleteDocuments.</summary>
    procedure DeleteDocumentsParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('billingTemplateCode', 'string', false, 'The Billing Template whose billing documents are deleted. May be supplied as the subject instead. Omit it for the documents made from billing lines without a Billing Template, which contractNo or documentNo then has to narrow.'));
        Parameters.Add(ContractMgt.Parameter('contractNo', 'string', false, 'Deletes only the documents of this Customer or Vendor Subscription Contract.'));
        Parameters.Add(ContractMgt.Parameter('documentNo', 'string', false, 'Deletes only this unposted invoice or credit memo. A posted document number is refused by name.'));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Billing.DeleteDocuments')));
    end;

    /// <summary>The parameters of Subscription.Billing.SetTemplateFilter.</summary>
    procedure BillingTemplateFilterParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('billingTemplateCode', 'string', true, 'The Billing Template to change. May be supplied as the subject instead.'));
        Parameters.Add(ContractMgt.Parameter('filter', 'string', true, 'A Business Central view, such as WHERE(Contract Type=FILTER(MONTHLY)), of Customer Subscription Contract (Partner Customer) or Vendor Subscription Contract (Partner Vendor). It is validated and normalised before it is stored; a view without filters clears the stored filter.'));
    end;

    /// <summary>The parameters of Subscription.Package.RemoveItemAssignment.</summary>
    procedure RemoveItemAssignmentParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('itemNo', 'string', true, 'The item. May be supplied as the subject instead.'));
        Parameters.Add(ContractMgt.Parameter('subscriptionPackageCode', 'string', true, 'The Subscription Package to remove from the item.'));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Package.RemoveItemAssignment')));
    end;

    /// <summary>The parameters of Subscription.Contract.RemoveLine.</summary>
    procedure RemoveLineParameters() Parameters: JsonArray
    var
        Entry: JsonObject;
    begin
        Parameters.Add(ContractMgt.Parameter('contractNo', 'string', true, 'The contract the line belongs to. May be supplied as the subject instead.'));
        Parameters.Add(ContractMgt.Parameter('lineNo', 'integer', true, 'Line No. of the contract line to remove.'));
        Entry := WithAllowed(ContractMgt.Parameter('partner', 'string', false, 'Customer for a Customer Subscription Contract, Vendor for a Vendor Subscription Contract. Any casing.'), 'Customer,Vendor');
        Entry.Add('default', 'Customer');
        Parameters.Add(Entry);
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Contract.RemoveLine')));
    end;

    /// <summary>The parameters of Subscription.Contract.UpdateLineDates.</summary>
    procedure UpdateLineDatesParameters() Parameters: JsonArray
    var
        Entry: JsonObject;
    begin
        Entry := WithAllowed(ContractMgt.Parameter('runMode', 'string', false, 'foreground runs the Job Queue Entry in this call and reports what it closed; background hands it to the job queue and returns at once. Any casing.'), 'foreground,background');
        Entry.Add('default', 'foreground');
        Parameters.Add(Entry);
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Contract.UpdateLineDates')));
    end;

    /// <summary>The parameters of Subscription.Contract.UpdateExchangeRates.</summary>
    procedure UpdateExchangeRatesParameters() Parameters: JsonArray
    var
        Entry: JsonObject;
    begin
        Parameters.Add(ContractMgt.Parameter('contractNo', 'string', true, 'The Subscription Contract to recalculate. May be supplied as the subject instead.'));
        Entry := WithAllowed(ContractMgt.Parameter('partner', 'string', false, 'Customer for a Customer Subscription Contract, Vendor for a Vendor Subscription Contract. Any casing.'), 'Customer,Vendor');
        Entry.Add('default', 'Customer');
        Parameters.Add(Entry);
        Parameters.Add(AsDate(ContractMgt.Parameter('currencyFactorDate', 'string', false, 'The key date of the exchange rate, stored as Currency Factor Date on the lines. Defaults to the work date.')));
        Parameters.Add(ContractMgt.Parameter('currencyFactor', 'number', false, 'The currency factor to store: foreign currency per unit of local currency. Omit it to use the exchange rate of currencyFactorDate, as the Exchange Rate Selection page proposes. Must be greater than zero.'));
    end;

    /// <summary>The parameters of Subscription.Usage.ConnectSubscriptions.</summary>
    procedure ConnectSubscriptionsParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('supplierNo', 'string', true, 'The Usage Data Supplier whose subscriptions are connected. May be supplied as the subject instead.'));
        Parameters.Add(ContractMgt.Parameter('entryNos', 'array', false, 'Connects only these Usage Data Supp. Subscription entries, written as whole numbers. Each must belong to the supplier, have a Connect to Subscription Method and not be connected yet. Omit it to connect every such entry of the supplier.'));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Usage.ConnectSubscriptions')));
    end;

    /// <summary>The parameters of Subscription.Usage.DeleteData.</summary>
    procedure DeleteUsageDataParameters() Parameters: JsonArray
    var
        Entry: JsonObject;
    begin
        Parameters.Add(ContractMgt.Parameter('usageDataImportEntryNo', 'integer', true, 'The Usage Data Import entry to undo. May be supplied as the subject instead.'));
        Entry := WithAllowed(ContractMgt.Parameter('mode', 'string', false, 'resetLines deletes the imported lines and usage billing and keeps the file, so the import can be processed again; deleteImport deletes the import with its file. Any casing.'), 'resetLines,deleteImport');
        Entry.Add('default', 'resetLines');
        Parameters.Add(Entry);
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Usage.DeleteData')));
    end;

    /// <summary>The parameters of Subscription.Usage.DisconnectSubscription.</summary>
    procedure DisconnectSubscriptionParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('subscriptionLineEntryNo', 'integer', false, 'Entry No. of the connected Subscription Line. One of subscriptionLineEntryNo and usageDataSubscriptionEntryNo is required; when both are sent this one is used.'));
        Parameters.Add(ContractMgt.Parameter('usageDataSubscriptionEntryNo', 'integer', false, 'Entry No. of the connected Usage Data Supp. Subscription, as an alternative to subscriptionLineEntryNo.'));
    end;

    /// <summary>The parameters of Subscription.VendorContract.AddLinesToInvoice.</summary>
    procedure AddLinesToInvoiceParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('purchaseInvoiceNo', 'string', true, 'The unposted purchase invoice to add lines to. May be supplied as the subject instead.'));
        Parameters.Add(ContractMgt.Parameter('subscriptionLineEntryNos', 'array', false, 'Adds only these Subscription Lines, written as whole numbers. Each must be an open vendor line of the invoice''s vendor, invoiced through a contract and without a pending billing line. Omit it to add every such line.'));
        Parameters.Add(ContractMgt.Parameter('contractNo', 'string', false, 'Without subscriptionLineEntryNos: adds only the lines of this Vendor Subscription Contract.'));
        Parameters.Add(AsDate(ContractMgt.Parameter('billingToDate', 'string', false, 'Bills each line up to this date. Omit it to bill each line up to the end of its next billing period, as the Get Vendor Contract Lines page proposes.')));
    end;

    /// <summary>The parameters of Subscription.Line.Create.</summary>
    procedure LineCreateParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('subscriptionHeaderNo', 'string', true, 'The Subscription Header to add lines to. May be supplied as the subject instead.'));
        Parameters.Add(ContractMgt.Parameter('subscriptionPackageCode', 'string', true, 'The Subscription Package to apply.'));
        Parameters.Add(AsDate(ContractMgt.Parameter('subscriptionLineStartDate', 'string', false, 'Start date for the new lines. Omit to let the package''s own date formula decide.')));
        Parameters.Add(AsDate(ContractMgt.Parameter('subscriptionLineEndDate', 'string', false, 'End date for the new lines. Omit to leave the lines open-ended.')));
        Parameters.Add(WithBooleanDefault(ContractMgt.Parameter('usageBasedBillingPackageLinesOnly', 'boolean', false, 'When true, only the usage-based lines of the package are created.'), false));
    end;

    /// <summary>The parameters of Subscription.Contract.GetLines and Subscription.VendorContract.GetLines.</summary>
    /// <param name="ContractName">The contract record name, Customer Subscription Contract or Vendor Subscription Contract.</param>
    procedure GetLinesParameters(ContractName: Text) Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('contractNo', 'string', true, 'The ' + ContractName + ' to attach lines to. May be supplied as the subject instead.'));
        Parameters.Add(ContractMgt.Parameter('subscriptionHeaderNo', 'string', false, 'Restricts the candidate lines to one Subscription Header.'));
        Parameters.Add(ContractMgt.Parameter('subscriptionLineEntryNos', 'array', false, 'Restricts the candidate lines to these Subscription Line entry numbers, written as whole numbers. A number that is not a candidate is ignored.'));
    end;

    /// <summary>The parameters of Subscription.Contract.MergeLines.</summary>
    procedure MergeLinesParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('contractNo', 'string', true, 'The Customer Subscription Contract whose lines are merged. May be supplied as the subject instead. Every line must belong to this contract.'));
        Parameters.Add(ContractMgt.Parameter('lines', 'array', true, 'The contract lines to merge, at least two. Each entry is an object with lineNo. contractNo on an entry is optional and must equal the contract being merged; a different contract is refused.'));
        Parameters.Add(ContractMgt.Parameter('referenceLineNo', 'integer', true, 'Line No. of the line whose Subscription is copied. It replaces the selection page and must be one of the lines.'));
    end;

    /// <summary>The parameters of the four contract invoice types.</summary>
    /// <param name="ContractName">The contract record name, Customer Subscription Contract or Vendor Subscription Contract.</param>
    /// <param name="WithDocumentDates">True for the CreateInvoice types, which read documentDate and postingDate.</param>
    /// <param name="WithVendorInvoiceNo">True for Subscription.VendorContract.CreateInvoice, which reads vendorInvoiceNo.</param>
    procedure InvoiceParameters(ContractName: Text; WithDocumentDates: Boolean; WithVendorInvoiceNo: Boolean) Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('contractNo', 'string', true, 'The ' + ContractName + ' to bill. May be supplied as the subject instead.'));
        Parameters.Add(AsDate(ContractMgt.Parameter('billingDate', 'string', false, 'Subscription Lines whose Next Billing Date is on or before this date are billed. Defaults to the work date.')));
        Parameters.Add(AsDate(ContractMgt.Parameter('billingToDate', 'string', false, 'Bills complete periods up to this date. Omit to bill each line by its own billing rhythm.')));
        if WithDocumentDates then begin
            Parameters.Add(AsDate(ContractMgt.Parameter('documentDate', 'string', false, 'Document date of the created document. Defaults to the work date.')));
            Parameters.Add(AsDate(ContractMgt.Parameter('postingDate', 'string', false, 'Posting date of the created document. Defaults to the work date.')));
        end;
        if WithVendorInvoiceNo then
            Parameters.Add(ContractMgt.Parameter('vendorInvoiceNo', 'string', false, 'Validated into Vendor Invoice No. on every document this call creates, so the vendor''s duplicate invoice number check applies. Text past 35 characters is cut off.'));
        if WithDocumentDates then
            if WithVendorInvoiceNo then
                Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.VendorContract.CreateInvoice')))
            else
                Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Contract.CreateInvoice')));
    end;

    /// <summary>The parameters of Subscription.Billing.CreateProposal.</summary>
    procedure BillingProposalParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('billingTemplateCode', 'string', true, 'The Billing Template to run. May be supplied as the subject instead.'));
        Parameters.Add(AsDate(ContractMgt.Parameter('billingDate', 'string', false, 'Subscription Lines due on or before this date are proposed. Defaults to the work date.')));
        Parameters.Add(AsDate(ContractMgt.Parameter('billingToDate', 'string', false, 'Bills complete periods up to this date. Omit to bill each line by its own billing rhythm.')));
        Parameters.Add(WithBooleanDefault(ContractMgt.Parameter('automatedBilling', 'boolean', false, 'Passed to Microsoft''s billing proposal as its automated billing flag. Leave it at the default for an unattended run.'), true));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Billing.CreateProposal')));
    end;

    /// <summary>The parameters of Subscription.Billing.CreateDocuments.</summary>
    procedure BillingDocumentsParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('billingTemplateCode', 'string', true, 'The Billing Template whose unbilled proposal lines are processed. May be supplied as the subject instead.'));
        Parameters.Add(AsDate(ContractMgt.Parameter('documentDate', 'string', false, 'Document date of the created documents. Defaults to the work date.')));
        Parameters.Add(AsDate(ContractMgt.Parameter('postingDate', 'string', false, 'Posting date of the created documents. Defaults to the work date.')));
        Parameters.Add(WithBooleanDefault(ContractMgt.Parameter('postDocuments', 'boolean', false, 'When true, the created sales documents are posted. Purchase documents are never posted; post them with Subscription.Billing.PostDocuments. True needs permission set Sub. Billing Posting.'), false));
        Parameters.Add(AsGroupBy(ContractMgt.Parameter('groupBy', 'string', false, 'Contract creates one document per contract; Customer creates one document per Bill-to Customer No. and needs customer proposal lines. Any casing.')));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Billing.CreateDocuments')));
    end;

    /// <summary>The parameters of Subscription.Billing.PostDocuments.</summary>
    procedure PostDocumentsParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('documents', 'array', true, 'The documents to post. Each entry is an object with partner (Customer or Vendor), documentType (Invoice or Credit Memo), documentNo and, for a Vendor document, vendorInvoiceNo: the vendor''s own invoice or credit memo number, at most 35 characters, validated into Vendor Invoice No. or Vendor Cr. Memo No. Every entry is checked before the first document is posted.'));
        Parameters.Add(ContractMgt.Parameter('vendorInvoiceNo', 'string', false, 'The vendor''s document number for the one purchase document in the request that has none and no vendorInvoiceNo on its entry. More than one such document is refused; send vendorInvoiceNo on each entry instead.'));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Billing.PostDocuments')));
    end;

    /// <summary>The parameters of Subscription.Billing.PreviewDocuments.</summary>
    procedure BillingPreviewParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('billingTemplateCode', 'string', true, 'The Billing Template to preview. May be supplied as the subject instead.'));
        Parameters.Add(AsGroupBy(ContractMgt.Parameter('groupBy', 'string', false, 'Contract groups per Subscription Contract No.; Customer groups per Partner No. and needs every pending line to belong to a customer contract. Any casing.')));
        Parameters.Add(WithIntegerDefault(ContractMgt.Parameter('skip', 'integer', false, 'Number of document groups to skip. Must be zero or greater.'), 0));
        Parameters.Add(WithIntegerDefault(ContractMgt.Parameter('take', 'integer', false, 'Maximum number of document groups to return. Zero means the default; a value above 1000 is clamped to 1000. Must be zero or greater.'), 100));
    end;

    /// <summary>The parameters of Subscription.PriceUpdate.SetTemplateFilter.</summary>
    procedure SetTemplateFilterParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('priceUpdateTemplateCode', 'string', true, 'The Price Update Template to change. May be supplied as the subject instead.'));
        Parameters.Add(ContractMgt.Parameter('filter', 'string', true, 'A Business Central view, such as WHERE(Subscription Contract No.=FILTER(CC000010)) or a full SORTING(...) WHERE(...) view, of the table the target names. It is normalised before it is stored; a view without filters clears the stored filter.'));
        Parameters.Add(WithAllowed(ContractMgt.Parameter('target', 'string', true, 'Which filter to write, in any casing: contract (Customer or Vendor Subscription Contract, following the template''s Partner), subscription (Subscription Header) or line (Subscription Line).'), 'contract,subscription,line'));
    end;

    /// <summary>The parameters of Subscription.PriceUpdate.CreateProposal.</summary>
    procedure PriceUpdateProposalParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('priceUpdateTemplateCode', 'string', true, 'The Price Update Template to run. May be supplied as the subject instead.'));
        Parameters.Add(AsDate(ContractMgt.Parameter('includeLinesUpToDate', 'string', false, 'Subscription Lines whose Next Price Update is empty or on or before this date are proposed. Defaults to the template''s Include Subscription Contract Lines up to Date Formula applied to the work date; required when the template has no such formula.')));
        Parameters.Add(AsDate(ContractMgt.Parameter('performUpdateOnDate', 'string', false, 'The date the new prices are to take effect. A line''s own Next Billing Date or Next Price Update wins when it is later. Defaults to the template''s Perform Update on Formula applied to the work date.')));
    end;

    /// <summary>The parameters of Subscription.PriceUpdate.Perform.</summary>
    procedure PriceUpdatePerformParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('priceUpdateTemplateCode', 'string', false, 'Performs only the lines of this Price Update Template. May be supplied as the subject instead. Omit it to perform every line of every template, as the Contract Price Update page does.'));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.PriceUpdate.Perform')));
    end;

    /// <summary>The parameters of Subscription.Renewal.Extend.</summary>
    procedure RenewalExtendParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('subscriptionHeaderNo', 'string', true, 'The existing Subscription to extend. May be supplied as the subject instead.'));
        Parameters.Add(ContractMgt.Parameter('customerContractNo', 'string', false, 'An existing Customer Subscription Contract to extend onto. At least one of customerContractNo and vendorContractNo is required.'));
        Parameters.Add(ContractMgt.Parameter('vendorContractNo', 'string', false, 'An existing Vendor Subscription Contract to extend onto. At least one of customerContractNo and vendorContractNo is required.'));
        Parameters.Add(ContractMgt.Parameter('subscriptionPackageCodes', 'array', false, 'Subscription Package codes to apply in addition to the item''s standard packages, which Microsoft always applies. Do not name one of the automatically applied standard packages: the request is refused.'));
        Parameters.Add(WithBooleanDefault(ContractMgt.Parameter('usageBasedBillingPackageLinesOnly', 'boolean', false, 'When true, only usage-based package lines are added.'), false));
        Parameters.Add(WithIntegerDefault(ContractMgt.Parameter('supplierReferenceEntryNo', 'integer', false, 'Entry No. of an existing Usage Data Supplier Reference, normally the one of the supplier subscription (type Subscription). 0 or left out means no link.'), 0));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Renewal.Extend')));
    end;

    /// <summary>The parameters of Subscription.Renewal.CreateQuote.</summary>
    procedure RenewalQuoteParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('contractNo', 'string', true, 'The Customer Subscription Contract to renew. May be supplied as the subject instead.'));
        Parameters.Add(ContractMgt.Parameter('contractLineNos', 'array', false, 'Renews only these contract lines, by their Line No., written as whole numbers. Every number must be a line of the contract. Omit it to renew every line with an end date.'));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Renewal.CreateQuote')));
    end;

    /// <summary>The parameters of Subscription.Usage.ImportData.</summary>
    procedure UsageImportParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('supplierNo', 'string', true, 'The Usage Data Supplier the file came from. May be supplied as the subject instead.'));
        Parameters.Add(WithTextDefault(ContractMgt.Parameter('fileName', 'string', false, 'File name recorded with the imported usage file.'), 'bifrost-usage.csv'));
        Parameters.Add(ContractMgt.Parameter('content', 'string', false, 'The file content as text, for example a CSV payload. Required unless contentBase64 is given.'));
        Parameters.Add(ContractMgt.Parameter('contentBase64', 'string', false, 'The file content, base64 encoded, for payloads that are not plain text. Required unless content is given; when both are given, contentBase64 is used.'));
        Parameters.Add(WithBooleanDefault(ContractMgt.Parameter('runProcessing', 'boolean', false, 'When true, the Process Imported Lines step runs right after the import.'), false));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Usage.ImportData')));
    end;

    /// <summary>The parameters of Subscription.Usage.Process.</summary>
    procedure UsageProcessParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('usageDataImportEntryNo', 'integer', true, 'The Usage Data Import entry to process. May be supplied as the subject instead.'));
        Parameters.Add(WithAllowed(ContractMgt.Parameter('steps', 'array', false, 'The processing steps to run, in the order given. Defaults to ProcessImportedLines, CreateUsageDataBilling, ProcessUsageDataBilling. CreateImportedLines parses the stored file again and is never run by default.'), 'CreateImportedLines,ProcessImportedLines,CreateUsageDataBilling,ProcessUsageDataBilling'));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Usage.Process')));
    end;

    /// <summary>The parameters of Subscription.Deferral.Release.</summary>
    procedure DeferralReleaseParameters() Parameters: JsonArray
    begin
        Parameters.Add(AsDate(ContractMgt.Parameter('postingDate', 'string', false, 'The date the caller expects the release to post under. Must equal the work date, the only date Business Central uses. Defaults to the work date.')));
        Parameters.Add(AsDate(ContractMgt.Parameter('postUntilDate', 'string', false, 'The latest deferral posting date the caller accepts to release. The call is refused when the release would go past it. Must not be later than postingDate; defaults to postingDate.')));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Deferral.Release')));
    end;

    /// <summary>The parameters of Subscription.Analysis.Recalculate.</summary>
    procedure AnalysisParameters() Parameters: JsonArray
    begin
        Parameters.Add(ContractMgt.Parameter('contractNo', 'string', false, 'Limits changes and counts to this existing customer or vendor subscription contract. Without it, all contracts are analysed.'));
    end;

    /// <summary>The parameters of Subscription.Import.CreateContracts.</summary>
    procedure ImportParameters() Parameters: JsonArray
    begin
        Parameters.Add(WithAllowed(ContractMgt.Parameter('stages', 'array', false, 'The import stages to run. Defaults to all four. They always run in the fixed order SubscriptionHeaders, CustomerContracts, SubscriptionLines, ContractLines, whatever order is given.'), 'SubscriptionHeaders,CustomerContracts,SubscriptionLines,ContractLines'));
        Parameters.Add(WithBooleanDefault(ContractMgt.Parameter('allowCommentLines', 'boolean', false, 'When true, staged lines whose contract line type is Comment become contract comment lines in the ContractLines stage. When false, such a row fails with the line type error, because Comment is also the value of a row whose line type was never set.'), false));
        Parameters.Add(ContractMgt.Parameter('expectedCount', 'integer', false, GetConfirmationHelp('Subscription.Import.CreateContracts')));
    end;

    /// <summary>Builds the fields of the Success answer.</summary>
    procedure GetResponse(MessageType: Text) Response: JsonObject
    var
        WriteWarningsTxt: Label 'An unused subject can produce a warning without changing status. An unknown data key is refused with UnknownParameter before execution, with or without strict.', Locked = true;
        Fields: JsonArray;
        Children: JsonArray;
        MoreChildren: JsonArray;
    begin
        Response.Add('contentType', 'text/json');
        Fields.Add(ContractMgt.ResponseField('status', 'string', 'Success when the operation completed.'));
        case MessageType of
            'Subscription.Line.Create':
                begin
                    Fields.Add(ContractMgt.ResponseField('subscriptionHeaderNo', 'string', 'The Subscription Header the lines were added to.'));
                    Fields.Add(ContractMgt.ResponseField('subscriptionPackageCode', 'string', 'The applied Subscription Package.'));
                    Fields.Add(ContractMgt.ResponseField('linesCreated', 'integer', 'Number of Subscription Lines the header gained. Zero is still a success, for example when usageBasedBillingPackageLinesOnly filtered out every package line.'));
                    Fields.Add(ContractMgt.ResponseField('createdLines', 'array', 'Entry No. of every Subscription Line this call added.'));
                end;
            'Subscription.Contract.GetLines', 'Subscription.VendorContract.GetLines':
                begin
                    Fields.Add(ContractMgt.ResponseField('contractNo', 'string', 'The contract the lines were attached to.'));
                    Fields.Add(ContractMgt.ResponseField('linesAttached', 'integer', 'Number of lines attached. Zero is still a success.'));
                    Children.Add(ContractMgt.ResponseField('subscriptionLineEntryNo', 'integer', 'Entry No. of the attached Subscription Line.'));
                    Children.Add(ContractMgt.ResponseField('contractLineNo', 'integer', 'Line No. of the contract line created for it.'));
                    Fields.Add(FieldWithChildren('attachedLines', 'array', 'One entry per attached line.', Children));
                    if MessageType = 'Subscription.Contract.GetLines' then
                        Fields.Add(ContractMgt.ResponseField('linesSkipped', 'integer', 'Candidate lines left unattached because their Subscription Header''s End-User Customer No. is not the contract''s Sell-to Customer No.'));
                end;
            'Subscription.Contract.MergeLines':
                begin
                    Fields.Add(ContractMgt.ResponseField('contractNo', 'string', 'The contract whose lines were merged.'));
                    Fields.Add(ContractMgt.ResponseField('referenceLineNo', 'integer', 'The line whose Subscription was copied.'));
                    Fields.Add(ContractMgt.ResponseField('closedLineCount', 'integer', 'Number of contract lines closed by the merge.'));
                    Fields.Add(ContractMgt.ResponseField('newLineNo', 'integer', 'Line No. of the open contract line created for the merged Subscription.'));
                    Fields.Add(ContractMgt.ResponseField('newSubscriptionHeaderNo', 'string', 'No. of the merged Subscription.'));
                    Fields.Add(ContractMgt.ResponseField('newSubscriptionLineEntryNo', 'integer', 'Entry No. of the merged Subscription Line.'));
                    Fields.Add(ContractMgt.ResponseField('merged', 'boolean', 'True.'));
                end;
            'Subscription.Contract.CreateInvoice', 'Subscription.VendorContract.CreateInvoice':
                begin
                    Fields.Add(ContractMgt.ResponseField('contractNo', 'string', 'The billed contract.'));
                    Fields.Add(ContractMgt.ResponseField('billingDate', 'string', 'The billing date used, as YYYY-MM-DD.'));
                    Children.Add(ContractMgt.ResponseField('documentType', 'string', 'Invoice or Credit Memo.'));
                    Children.Add(ContractMgt.ResponseField('documentNo', 'string', 'No. of the unposted document.'));
                    Fields.Add(FieldWithChildren('documents', 'array', 'The unposted documents this call created; empty when nothing was billed.', Children));
                    Fields.Add(ContractMgt.ResponseField('billingLineCount', 'integer', 'Number of billing lines this call created for the contract.'));
                    Fields.Add(ContractMgt.ResponseField('message', 'string', 'Present only when nothing was billed: either no Subscription Line was due, or the due lines already sit on a billing proposal or an unposted document.'));
                end;
            'Subscription.Contract.PreviewInvoice', 'Subscription.VendorContract.PreviewInvoice':
                begin
                    Fields.Add(ContractMgt.ResponseField('contractNo', 'string', 'The previewed contract.'));
                    Fields.Add(ContractMgt.ResponseField('billingDate', 'string', 'The billing date used, as YYYY-MM-DD.'));
                    Children.Add(ContractMgt.ResponseField('subscriptionLineEntryNo', 'integer', 'Entry No. of the Subscription Line that would be billed.'));
                    Children.Add(ContractMgt.ResponseField('billingFrom', 'string', 'Start of the billing period, as YYYY-MM-DD.'));
                    Children.Add(ContractMgt.ResponseField('billingTo', 'string', 'End of the billing period, as YYYY-MM-DD.'));
                    Children.Add(ContractMgt.ResponseField('unitPrice', 'string', 'Unit price as a culture-invariant decimal string.'));
                    Children.Add(ContractMgt.ResponseField('amount', 'string', 'Amount as a culture-invariant decimal string.'));
                    Fields.Add(FieldWithChildren('lines', 'array', 'The billing proposal lines the write call would bill.', Children));
                    Fields.Add(ContractMgt.ResponseField('wouldBillLineCount', 'integer', 'Number of entries in lines.'));
                    Fields.Add(ContractMgt.ResponseField('totalAmount', 'string', 'Sum of the line amounts as a culture-invariant decimal string.'));
                    Fields.Add(ContractMgt.ResponseField('message', 'string', 'Present only when nothing would be billed: no line was due, or the due lines are already on pending proposal lines.'));
                    Fields.Add(ContractMgt.ResponseField('preview', 'boolean', 'Always true.'));
                    Fields.Add(ContractMgt.ResponseField('rollback', 'boolean', 'Always true: the proposal lines built for the preview were deleted again.'));
                end;
            'Subscription.Billing.CreateProposal':
                begin
                    Fields.Add(ContractMgt.ResponseField('billingTemplateCode', 'string', 'The Billing Template that was run.'));
                    Fields.Add(ContractMgt.ResponseField('billingDate', 'string', 'The billing date used, as YYYY-MM-DD.'));
                    Fields.Add(ContractMgt.ResponseField('billingToDate', 'string', 'The billing-to date, as YYYY-MM-DD; empty when it was not given.'));
                    Fields.Add(ContractMgt.ResponseField('proposalLinesCreated', 'integer', 'Number of proposal lines this call added to the template. Zero is still a success.'));
                    Fields.Add(ContractMgt.ResponseField('proposalLineCount', 'integer', 'All proposal lines now standing for the template, including earlier ones.'));
                    Fields.Add(ContractMgt.ResponseField('contracts', 'array', 'Contract numbers of all proposal lines now standing for the template.'));
                end;
            'Subscription.Billing.CreateDocuments':
                begin
                    Fields.Add(ContractMgt.ResponseField('billingTemplateCode', 'string', 'The processed Billing Template.'));
                    Fields.Add(ContractMgt.ResponseField('billingLinesProcessed', 'integer', 'Number of unbilled proposal lines the run started with.'));
                    Fields.Add(ContractMgt.ResponseField('documentCount', 'integer', 'Number of distinct documents created.'));
                    Children.Add(ContractMgt.ResponseField('documentType', 'string', 'Invoice or Credit Memo.'));
                    Children.Add(ContractMgt.ResponseField('documentNo', 'string', 'No. of the document.'));
                    Children.Add(ContractMgt.ResponseField('contractNo', 'string', 'The contract the document bills.'));
                    Children.Add(ContractMgt.ResponseField('posted', 'boolean', 'Present and true only for a document that was posted.'));
                    Fields.Add(FieldWithChildren('documents', 'array', 'One entry per document and contract created by this run.', Children));
                    Fields.Add(ContractMgt.ResponseField('posted', 'boolean', 'Present and true only when postDocuments was true.'));
                    Fields.Add(ContractMgt.ResponseField('message', 'string', 'Present only when the template had no unbilled proposal lines; the counts are then zero and documents is empty.'));
                    Fields.Add(ContractMgt.ResponseField('rolledBack', 'boolean', 'Present only when the run failed. True when no document was created: documents is empty and the proposal is unchanged. False when the documents listed in documents still exist.'));
                    Fields.Add(ContractMgt.ResponseField('documentNo', 'string', 'Present only when the run failed after at least one document was created and the failing document is known: the No. of that document, the same value as received (parameter is then documentNo). Absent when no document was created. Not the same field as documents[].documentNo.'));
                end;
            'Subscription.Billing.PostDocuments':
                begin
                    Fields.Add(ContractMgt.ResponseField('postedCount', 'integer', 'Number of documents this call posted, also returned after a partial posting failure.'));
                    Fields.Add(ContractMgt.ResponseField('failedDocuments', 'array', 'On a posting error: the failed document identity and error.'));
                    Fields.Add(ContractMgt.ResponseField('notAttemptedDocuments', 'array', 'On a posting error: documents not attempted after the failure.'));
                    Children.Add(ContractMgt.ResponseField('partner', 'string', 'Customer or Vendor.'));
                    Children.Add(ContractMgt.ResponseField('documentType', 'string', 'Invoice or Credit Memo.'));
                    Children.Add(ContractMgt.ResponseField('documentNo', 'string', 'No. of the document that was posted.'));
                    Children.Add(ContractMgt.ResponseField('postedDocumentNo', 'string', 'No. of the posted sales or purchase document.'));
                    Children.Add(ContractMgt.ResponseField('posted', 'boolean', 'True.'));
                    Children.Add(ContractMgt.ResponseField('vendorInvoiceNo', 'string', 'Present for a vendor document: the vendor document number it was posted with (Vendor Invoice No., or Vendor Cr. Memo No. on a credit memo).'));
                    Fields.Add(FieldWithChildren('documents', 'array', 'One entry per document this call posted.', Children));
                end;
            'Subscription.Billing.PreviewDocuments':
                begin
                    Fields.Add(ContractMgt.ResponseField('billingTemplateCode', 'string', 'The previewed Billing Template.'));
                    Fields.Add(ContractMgt.ResponseField('skip', 'integer', 'The skip value used.'));
                    Fields.Add(ContractMgt.ResponseField('take', 'integer', 'The page size used, after defaulting and clamping.'));
                    Fields.Add(ContractMgt.ResponseField('billingLineCount', 'integer', 'Number of unbilled proposal lines under the template.'));
                    Fields.Add(ContractMgt.ResponseField('documentCount', 'integer', 'Number of document groups, not paged.'));
                    Children.Add(ContractMgt.ResponseField('contractNo', 'string', 'The contract of the group; empty when groupBy is Customer, because such a document can span several contracts.'));
                    Children.Add(ContractMgt.ResponseField('partnerNo', 'string', 'Partner No. of the group.'));
                    Children.Add(ContractMgt.ResponseField('lineCount', 'integer', 'Number of proposal lines in the group.'));
                    Children.Add(ContractMgt.ResponseField('totalAmount', 'string', 'Sum of the line amounts as a culture-invariant decimal string.'));
                    Fields.Add(FieldWithChildren('documents', 'array', 'The current page of document groups, in the order the proposal lines first name them.', Children));
                    Fields.Add(ContractMgt.ResponseField('hasMore', 'boolean', 'True when more groups follow this page.'));
                    MoreChildren.Add(ContractMgt.ResponseField('code', 'string', 'MixedPartners or UpdateRequired.'));
                    MoreChildren.Add(ContractMgt.ResponseField('message', 'string', 'What the condition means for a real run.'));
                    MoreChildren.Add(ContractMgt.ResponseField('customerLineCount', 'integer', 'MixedPartners only: pending customer lines.'));
                    MoreChildren.Add(ContractMgt.ResponseField('vendorLineCount', 'integer', 'MixedPartners only: pending vendor lines.'));
                    MoreChildren.Add(ContractMgt.ResponseField('lineCount', 'integer', 'UpdateRequired only: lines flagged Update Required.'));
                    Fields.Add(FieldWithChildren('warnings', 'array', 'Conditions that would stop or complicate Subscription.Billing.CreateDocuments.', MoreChildren));
                    Fields.Add(ContractMgt.ResponseField('message', 'string', 'Present only when the template has no unbilled proposal lines.'));
                    Fields.Add(ContractMgt.ResponseField('preview', 'boolean', 'Always true.'));
                    Fields.Add(ContractMgt.ResponseField('rollback', 'boolean', 'Always true; nothing was written.'));
                end;
            'Subscription.Billing.ClearProposal':
                begin
                    Fields.Add(ContractMgt.ResponseField('billingTemplateCode', 'string', 'The cleared Billing Template; empty for the billing lines without a template.'));
                    Fields.Add(ContractMgt.ResponseField('contractNo', 'string', 'The contract the call was narrowed to; empty when it was not.'));
                    Fields.Add(ContractMgt.ResponseField('billingLinesDeleted', 'integer', 'Number of billing proposal lines deleted. Zero is still a success.'));
                    Fields.Add(ContractMgt.ResponseField('subscriptionLinesReset', 'integer', 'Number of distinct Subscription Lines whose Next Billing Date was reset.'));
                    Fields.Add(ContractMgt.ResponseField('contracts', 'array', 'Contract numbers of the deleted lines.'));
                end;
            'Subscription.Billing.DeleteDocuments':
                begin
                    Fields.Add(ContractMgt.ResponseField('billingTemplateCode', 'string', 'The Billing Template; empty for the billing lines without a template.'));
                    Fields.Add(ContractMgt.ResponseField('documentsDeleted', 'integer', 'Number of unposted documents deleted. Zero is still a success.'));
                    Children.Add(ContractMgt.ResponseField('partner', 'string', 'Customer or Vendor.'));
                    Children.Add(ContractMgt.ResponseField('documentType', 'string', 'Invoice or Credit Memo.'));
                    Children.Add(ContractMgt.ResponseField('documentNo', 'string', 'No. of the deleted document.'));
                    Fields.Add(FieldWithChildren('documents', 'array', 'One entry per deleted document.', Children));
                    Fields.Add(ContractMgt.ResponseField('billingLinesReturnedToProposal', 'integer', 'Billing lines of the deleted documents that are back in the proposal, without a document.'));
                    Fields.Add(ContractMgt.ResponseField('billingLinesRemoved', 'integer', 'Billing lines of the deleted documents that Microsoft deleted, with their Subscription Line reset.'));
                end;
            'Subscription.PriceUpdate.SetTemplateFilter':
                begin
                    Fields.Add(ContractMgt.ResponseField('priceUpdateTemplateCode', 'string', 'The changed Price Update Template.'));
                    Fields.Add(ContractMgt.ResponseField('target', 'string', 'The written filter, in lower case: contract, subscription or line.'));
                    Fields.Add(ContractMgt.ResponseField('filter', 'string', 'The normalised view that was written.'));
                    Children.Add(ContractMgt.ResponseField('contract', 'string', 'The stored contract filter; empty when none is set.'));
                    Children.Add(ContractMgt.ResponseField('subscription', 'string', 'The stored subscription filter; empty when none is set.'));
                    Children.Add(ContractMgt.ResponseField('line', 'string', 'The stored line filter; empty when none is set.'));
                    Fields.Add(FieldWithChildren('filters', 'object', 'All three filters of the template after the write.', Children));
                end;
            'Subscription.PriceUpdate.CreateProposal':
                begin
                    Fields.Add(ContractMgt.ResponseField('priceUpdateTemplateCode', 'string', 'The Price Update Template that was run.'));
                    Fields.Add(ContractMgt.ResponseField('priceUpdateMethod', 'string', 'The template''s Price Update Method: Calculation Base by %, Price by % or Recent Item Prices.'));
                    Fields.Add(ContractMgt.ResponseField('includeLinesUpToDate', 'string', 'The include-up-to date used, as YYYY-MM-DD.'));
                    Fields.Add(ContractMgt.ResponseField('performUpdateOnDate', 'string', 'The perform date used, as YYYY-MM-DD.'));
                    Fields.Add(ContractMgt.ResponseField('linesCreated', 'integer', 'Contract Price Update Lines this call created. Zero is still a success.'));
                    Fields.Add(ContractMgt.ResponseField('linesNotCreated', 'integer', 'Matching Subscription Lines left out because their new calculation base would be zero or less.'));
                    Fields.Add(ContractMgt.ResponseField('proposalLineCount', 'integer', 'All Contract Price Update Lines now standing for the template, including earlier ones.'));
                    Children.Add(ContractMgt.ResponseField('entryNo', 'integer', 'Entry No. of the Contract Price Update Line.'));
                    Children.Add(ContractMgt.ResponseField('subscriptionLineEntryNo', 'integer', 'Entry No. of the Subscription Line it updates.'));
                    Children.Add(ContractMgt.ResponseField('subscriptionHeaderNo', 'string', 'The Subscription the line belongs to.'));
                    Children.Add(ContractMgt.ResponseField('contractNo', 'string', 'The Subscription Contract of the line.'));
                    Children.Add(ContractMgt.ResponseField('partnerNo', 'string', 'Sell-to Customer No. or Pay-to Vendor No. of the contract.'));
                    Children.Add(ContractMgt.ResponseField('oldPrice', 'string', 'Price before the update, as a culture-invariant decimal string; so are all the amounts that follow.'));
                    Children.Add(ContractMgt.ResponseField('newPrice', 'string', 'Price after the update.'));
                    Children.Add(ContractMgt.ResponseField('oldAmount', 'string', 'Amount before the update.'));
                    Children.Add(ContractMgt.ResponseField('newAmount', 'string', 'Amount after the update, net of the line discount.'));
                    Children.Add(ContractMgt.ResponseField('additionalAmount', 'string', 'newAmount minus oldAmount.'));
                    Children.Add(ContractMgt.ResponseField('oldCalculationBase', 'string', 'Calculation Base Amount before the update.'));
                    Children.Add(ContractMgt.ResponseField('newCalculationBase', 'string', 'Calculation Base Amount after the update.'));
                    Children.Add(ContractMgt.ResponseField('newCalculationBasePct', 'string', 'Calculation Base % after the update.'));
                    Children.Add(ContractMgt.ResponseField('discountPct', 'string', 'The line discount %, unchanged.'));
                    Children.Add(ContractMgt.ResponseField('discountAmount', 'string', 'The line discount amount on the new amount.'));
                    Children.Add(ContractMgt.ResponseField('performUpdateOn', 'string', 'The date the update takes effect, as YYYY-MM-DD.'));
                    Children.Add(ContractMgt.ResponseField('nextPriceUpdate', 'string', 'The Next Price Update the line will carry, as YYYY-MM-DD.'));
                    Fields.Add(FieldWithChildren('lines', 'array', 'The lines this call created, at most 1000.', Children));
                    Fields.Add(ContractMgt.ResponseField('hasMore', 'boolean', 'True when more than 1000 lines were created; the rest are in the contract price update proposal.'));
                    Fields.Add(ContractMgt.ResponseField('message', 'string', 'Present only when no line was created.'));
                end;
            'Subscription.PriceUpdate.Perform':
                begin
                    Fields.Add(ContractMgt.ResponseField('error', 'string', 'Present only when a line failed; status is then Error, although the other lines were performed and committed.'));
                    Fields.Add(ContractMgt.ResponseField('rolledBack', 'boolean', 'Present only when a line failed; always false.'));
                    Fields.Add(ContractMgt.ResponseField('priceUpdateTemplateCode', 'string', 'The template whose lines were performed; empty when every template''s lines were.'));
                    Fields.Add(ContractMgt.ResponseField('linesProcessed', 'integer', 'Contract Price Update Lines processed.'));
                    Fields.Add(ContractMgt.ResponseField('subscriptionLinesUpdated', 'integer', 'Lines whose Subscription Line got its new prices now.'));
                    Fields.Add(ContractMgt.ResponseField('plannedSubscriptionLinesCreated', 'integer', 'Lines that wrote a Planned Subscription Line instead.'));
                    Fields.Add(ContractMgt.ResponseField('linesSkipped', 'integer', 'Lines whose Subscription Line already had a Planned Subscription Line; nothing changed and the price update line was deleted.'));
                    Fields.Add(ContractMgt.ResponseField('linesFailed', 'integer', 'Lines that failed and are still in the proposal.'));
                    Children.Add(ContractMgt.ResponseField('entryNo', 'integer', 'Entry No. of the Contract Price Update Line.'));
                    Children.Add(ContractMgt.ResponseField('subscriptionLineEntryNo', 'integer', 'Entry No. of the Subscription Line.'));
                    Children.Add(ContractMgt.ResponseField('outcome', 'string', 'Updated, Planned, SkippedPlannedExists or Failed.'));
                    Children.Add(ContractMgt.ResponseField('error', 'string', 'Present only when outcome is Failed.'));
                    Fields.Add(FieldWithChildren('results', 'array', 'One entry per processed line, in entry number order.', Children));
                end;
            'Subscription.Renewal.Extend':
                begin
                    Fields.Add(ContractMgt.ResponseField('subscriptionHeaderNo', 'string', 'The extended Subscription.'));
                    Fields.Add(ContractMgt.ResponseField('customerContractNo', 'string', 'Present only when a customer contract was extended, as are the three custContractLine fields.'));
                    Fields.Add(ContractMgt.ResponseField('custContractLineCountBefore', 'integer', 'customer contract lines on the contract before the call.'));
                    Fields.Add(ContractMgt.ResponseField('custContractLineCountAfter', 'integer', 'customer contract lines on the contract after the call.'));
                    Fields.Add(ContractMgt.ResponseField('custContractLinesCreated', 'integer', 'The difference of the two counts.'));
                    Fields.Add(ContractMgt.ResponseField('vendorContractNo', 'string', 'Present only when a vendor contract was extended, as are the three vendContractLine fields.'));
                    Fields.Add(ContractMgt.ResponseField('vendContractLineCountBefore', 'integer', 'vendor contract lines on the contract before the call.'));
                    Fields.Add(ContractMgt.ResponseField('vendContractLineCountAfter', 'integer', 'vendor contract lines on the contract after the call.'));
                    Fields.Add(ContractMgt.ResponseField('vendContractLinesCreated', 'integer', 'The difference of the two counts.'));
                    Fields.Add(ContractMgt.ResponseField('newSubscriptionLineEntryNos', 'array', 'Entry No. of every Subscription Line the call added to the Subscription, whichever contract it went to.'));
                    Fields.Add(ContractMgt.ResponseField('newSubscriptionLineCount', 'integer', 'Number of entries in newSubscriptionLineEntryNos.'));
                end;
            'Subscription.VendorContract.AddLinesToInvoice':
                begin
                    Fields.Add(ContractMgt.ResponseField('purchaseInvoiceNo', 'string', 'The purchase invoice.'));
                    Fields.Add(ContractMgt.ResponseField('vendorNo', 'string', 'Its Buy-from Vendor No.'));
                    Fields.Add(ContractMgt.ResponseField('linesAdded', 'integer', 'Billing lines the invoice gained, excluding text lines. Zero is still a success.'));
                    Fields.Add(ContractMgt.ResponseField('subscriptionLineEntryNos', 'array', 'Entry No. of every Subscription Line that was proposed onto the invoice.'));
                end;
            'Subscription.Usage.DeleteData':
                begin
                    Fields.Add(ContractMgt.ResponseField('usageDataImportEntryNo', 'integer', 'The Usage Data Import entry.'));
                    Fields.Add(ContractMgt.ResponseField('mode', 'string', 'resetLines or deleteImport, as run.'));
                    Fields.Add(ContractMgt.ResponseField('usageDataBillingDeleted', 'integer', 'Usage Data Billing rows deleted.'));
                    Fields.Add(ContractMgt.ResponseField('importDeleted', 'boolean', 'True when the Usage Data Import itself was deleted.'));
                    Fields.Add(ContractMgt.ResponseField('processingStatus', 'string', 'resetLines only: the Processing Status after the reset, None.'));
                end;
            'Subscription.Billing.SetTemplateFilter':
                begin
                    Fields.Add(ContractMgt.ResponseField('billingTemplateCode', 'string', 'The changed Billing Template.'));
                    Fields.Add(ContractMgt.ResponseField('partner', 'string', 'Customer or Vendor: the contract table the filter applies to.'));
                    Fields.Add(ContractMgt.ResponseField('filter', 'string', 'The stored, normalised view; empty when the filter was cleared.'));
                end;
            'Subscription.Contract.RemoveLine':
                begin
                    Fields.Add(ContractMgt.ResponseField('contractNo', 'string', 'The contract.'));
                    Fields.Add(ContractMgt.ResponseField('partner', 'string', 'Customer or Vendor.'));
                    Fields.Add(ContractMgt.ResponseField('lineNo', 'integer', 'Line No. of the removed contract line.'));
                    Fields.Add(ContractMgt.ResponseField('subscriptionLineEntryNo', 'integer', 'The Subscription Line that is now unassigned; 0 for a comment line.'));
                end;
            'Subscription.Package.RemoveItemAssignment':
                begin
                    Fields.Add(ContractMgt.ResponseField('itemNo', 'string', 'The item.'));
                    Fields.Add(ContractMgt.ResponseField('subscriptionPackageCode', 'string', 'The package removed from the item.'));
                    Fields.Add(ContractMgt.ResponseField('wasStandard', 'boolean', 'True when it was a standard package of the item.'));
                end;
            'Subscription.Contract.UpdateExchangeRates':
                begin
                    Fields.Add(ContractMgt.ResponseField('contractNo', 'string', 'The recalculated contract.'));
                    Fields.Add(ContractMgt.ResponseField('partner', 'string', 'Customer or Vendor.'));
                    Fields.Add(ContractMgt.ResponseField('currencyCode', 'string', 'The contract''s Currency Code, now on every recalculated line.'));
                    Fields.Add(ContractMgt.ResponseField('currencyFactor', 'string', 'The currency factor used, as a culture-invariant decimal string.'));
                    Fields.Add(ContractMgt.ResponseField('currencyFactorDate', 'string', 'The key date used, as YYYY-MM-DD.'));
                    Fields.Add(ContractMgt.ResponseField('linesRecalculated', 'integer', 'Subscription Lines recalculated. Zero is still a success.'));
                    Fields.Add(ContractMgt.ResponseField('linesSkipped', 'integer', 'Subscription Lines left unchanged because their contract line is closed.'));
                end;
            'Subscription.Contract.UpdateLineDates':
                begin
                    Fields.Add(ContractMgt.ResponseField('runMode', 'string', 'foreground or background, as run.'));
                    Fields.Add(ContractMgt.ResponseField('alreadyQueued', 'boolean', 'True when a Job Queue Entry for the term date update was already Ready, Waiting or In Process; nothing new was created or run, and jobQueueEntryId and jobQueueStatus describe that entry.'));
                    Fields.Add(ContractMgt.ResponseField('jobQueueEntryId', 'string', 'ID of the Job Queue Entry, a GUID without braces.'));
                    Fields.Add(ContractMgt.ResponseField('jobQueueStatus', 'string', 'Status of the entry: Ready, Waiting, In Process, On Hold, Error or Finished. Finished means the entry was removed after its run.'));
                    Fields.Add(ContractMgt.ResponseField('result', 'string', 'Foreground only: Success or Error, from the Job Queue Log Entry of the run.'));
                    Fields.Add(ContractMgt.ResponseField('error', 'string', 'Foreground only: the error the run stopped on; empty when it succeeded.'));
                    Fields.Add(ContractMgt.ResponseField('subscriptionLinesClosed', 'integer', 'Foreground only: Subscription Lines closed during the call.'));
                    Fields.Add(ContractMgt.ResponseField('customerContractLinesClosed', 'integer', 'Foreground only: customer contract lines closed during the call.'));
                    Fields.Add(ContractMgt.ResponseField('vendorContractLinesClosed', 'integer', 'Foreground only: vendor contract lines closed during the call.'));
                end;
            'Subscription.Renewal.CreateQuote':
                begin
                    Fields.Add(ContractMgt.ResponseField('contractNo', 'string', 'The renewed contract.'));
                    Fields.Add(ContractMgt.ResponseField('renewalLinesCreated', 'integer', 'Number of renewal proposal lines built for the quote.'));
                    Fields.Add(ContractMgt.ResponseField('salesQuoteNo', 'string', 'No. of the created renewal sales quote.'));
                end;
            'Subscription.Usage.ImportData':
                begin
                    Fields.Add(ContractMgt.ResponseField('usageDataImportEntryNo', 'integer', 'Entry No. of the created import, also present on an error after its file was committed.'));
                    Fields.Add(ContractMgt.ResponseField('importRetained', 'boolean', 'On an error after a committed import: true. Remove the import with Subscription.Usage.DeleteData or fix its setup and retry Subscription.Usage.Process.'));
                    Fields.Add(ContractMgt.ResponseField('processingStatus', 'string', 'Processing Status of the import after the last step: None, Ok, Error or Closed. Error also when an imported or billing line of the import is in Error.'));
                    Fields.Add(ContractMgt.ResponseField('reason', 'string', 'Why processingStatus is Error: the import''s own reason, else that of the first failed imported line, else of the first failed billing line. Empty otherwise.'));
                    Fields.Add(ContractMgt.ResponseField('importedLineCount', 'integer', 'Usage Data Generic Import rows now standing for the import.'));
                end;
            'Subscription.Usage.Process':
                begin
                    Fields.Add(ContractMgt.ResponseField('usageDataImportEntryNo', 'integer', 'The processed Usage Data Import entry.'));
                    Children.Add(ContractMgt.ResponseField('step', 'string', 'The step name.'));
                    Children.Add(ContractMgt.ResponseField('status', 'string', 'Processing Status after the step: None, Ok, Error or Closed. Error also when the step failed or an imported or billing line of the entry is in Error.'));
                    Children.Add(ContractMgt.ResponseField('reason', 'string', 'Why status is Error: the import''s own reason, else that of the first failed imported line, else of the first failed billing line. Empty otherwise.'));
                    Fields.Add(FieldWithChildren('steps', 'array', 'One entry per step, in the order they ran.', Children));
                    Fields.Add(ContractMgt.ResponseField('processingStatus', 'string', 'Processing status after the last step, including Error when an imported or billing line of this entry is in Error.'));
                    Fields.Add(ContractMgt.ResponseField('usageDataBillingCount', 'integer', 'Usage Data Billing rows of the entry.'));
                    Fields.Add(ContractMgt.ResponseField('usageDataBillingErrorCount', 'integer', 'Usage Data Billing rows of the entry whose Processing Status is Error.'));
                end;
            'Subscription.Usage.ConnectSubscriptions':
                begin
                    Fields.Add(ContractMgt.ResponseField('supplierNo', 'string', 'The Usage Data Supplier.'));
                    Fields.Add(ContractMgt.ResponseField('connected', 'integer', 'Entries now connected to a Subscription Line. Zero is still a success.'));
                    Fields.Add(ContractMgt.ResponseField('skipped', 'integer', 'Entries whose connection did not succeed; see reason. Processing Status and Reason on such an entry are what Microsoft recorded and can be blank.'));
                    Children.Add(ContractMgt.ResponseField('entryNo', 'integer', 'Entry No. of the Usage Data Supp. Subscription.'));
                    Children.Add(ContractMgt.ResponseField('connected', 'boolean', 'True when the entry is now connected.'));
                    Children.Add(ContractMgt.ResponseField('subscriptionHeaderNo', 'string', 'The Subscription it is connected to; empty when skipped.'));
                    Children.Add(ContractMgt.ResponseField('subscriptionLineEntryNo', 'integer', 'The Subscription Line it is connected to; 0 when skipped.'));
                    Children.Add(ContractMgt.ResponseField('reason', 'string', 'What to check on a skipped entry, in the language of the call, with the text Microsoft stored with an Error, if any, quoted after it. Empty when the entry was connected.'));
                    Fields.Add(FieldWithChildren('entries', 'array', 'One entry per supplier subscription the call tried to connect.', Children));
                end;
            'Subscription.Usage.DisconnectSubscription':
                begin
                    Fields.Add(ContractMgt.ResponseField('subscriptionLineEntryNo', 'integer', 'The Subscription Line that was disconnected.'));
                    Fields.Add(ContractMgt.ResponseField('subscriptionHeaderNo', 'string', 'Its Subscription.'));
                    Fields.Add(ContractMgt.ResponseField('usageDataSubscriptionEntryNo', 'integer', 'The Usage Data Supp. Subscription that was disconnected.'));
                    Fields.Add(ContractMgt.ResponseField('supplierReferenceEntryNo', 'integer', 'The Supplier Reference Entry No. the link used.'));
                    Fields.Add(ContractMgt.ResponseField('linesDisconnected', 'integer', 'Lines of the Subscription whose Supplier Reference Entry No. was cleared.'));
                end;
            'Subscription.Deferral.Release':
                begin
                    Fields.Add(ContractMgt.ResponseField('postingDate', 'string', 'The posting date, as YYYY-MM-DD.'));
                    Fields.Add(ContractMgt.ResponseField('postUntilDate', 'string', 'The post-until date, as YYYY-MM-DD.'));
                    Fields.Add(ContractMgt.ResponseField('customerDeferralsReleased', 'integer', 'Customer deferrals released, counted over every unreleased deferral, not only those in the window.'));
                    Fields.Add(ContractMgt.ResponseField('vendorDeferralsReleased', 'integer', 'Vendor deferrals released, counted the same way.'));
                    Fields.Add(ContractMgt.ResponseField('totalDeferralsReleased', 'integer', 'The sum of the two. Zero is still a success.'));
                    Fields.Add(ContractMgt.ResponseField('releasedOutsideRequestedWindow', 'integer', 'Present only when deferrals posted after postUntilDate were released anyway.'));
                    Fields.Add(ContractMgt.ResponseField('warning', 'string', 'Present only together with releasedOutsideRequestedWindow.'));
                end;
            'Subscription.Analysis.Recalculate':
                begin
                    Fields.Add(ContractMgt.ResponseField('analysisDate', 'string', 'The system date the report analysed as of, as YYYY-MM-DD.'));
                    Fields.Add(ContractMgt.ResponseField('entriesCreated', 'integer', 'Analysis entries this call added, narrowed to contractNo when given. Zero when every line was already analysed this month.'));
                    Fields.Add(ContractMgt.ResponseField('totalEntries', 'integer', 'All analysis entries on file, narrowed to contractNo when given.'));
                end;
            'Subscription.Import.CreateContracts':
                begin
                    Children.Add(ContractMgt.ResponseField('stage', 'string', 'The stage name.'));
                    Children.Add(ContractMgt.ResponseField('processed', 'integer', 'Staging rows the stage acted on. Skipped rows are left out of this count.'));
                    Children.Add(ContractMgt.ResponseField('succeeded', 'integer', 'Rows that created their record.'));
                    Children.Add(ContractMgt.ResponseField('failed', 'integer', 'Rows that failed; their error text is stored on the staging row.'));
                    Children.Add(ContractMgt.ResponseField('skipped', 'integer', 'Rows the stage left alone: in SubscriptionLines the Comment rows of an allowCommentLines call, in ContractLines the rows the SubscriptionLines stage of the same call failed. Always 0 for the other stages.'));
                    Fields.Add(FieldWithChildren('stages', 'array', 'One entry per stage that ran.', Children));
                    MoreChildren.Add(ContractMgt.ResponseField('stage', 'string', 'The stage the row failed in.'));
                    MoreChildren.Add(ContractMgt.ResponseField('key', 'string', 'Entry No. of the staging row.'));
                    MoreChildren.Add(ContractMgt.ResponseField('error', 'string', 'The error text.'));
                    Fields.Add(FieldWithChildren('errors', 'array', 'Failed rows, at most the first 50 across all stages.', MoreChildren));
                    Fields.Add(ContractMgt.ResponseField('errorsNote', 'string', 'Present only when more than 50 rows failed.'));
                end;
        end;
        if MessageType <> 'Subscription.Billing.PreviewDocuments' then
            Fields.Add(ContractMgt.ResponseField('warnings', 'array', WriteWarningsTxt));
        Response.Add('fields', Fields);
    end;

    /// <summary>Builds the errors the implementation answers with.</summary>
    procedure GetErrors(MessageType: Text) Errors: JsonArray
    var
        UnknownWriteKeyTxt: Label 'An unknown data key is refused with UnknownParameter before execution, with or without strict. Nothing was executed.', Locked = true;
        UnknownReadKeyTxt: Label 'An unknown request key is warned about, or refused when the task envelope has strict true.', Locked = true;
        ConfirmationRequiredTxt: Label 'Confirmation is required before this irreversible operation runs. Nothing was executed.', Locked = true;
        ConfirmationMismatchTxt: Label 'The supplied expectedCount differs from the current count. Nothing was executed.', Locked = true;
        ConfirmationFixTxt: Label 'Read expected in the ConfirmationRequired response, review the scope, then resend the same request with that value in expectedCount.', Locked = true;
        UpdateDatesDeniedTxt: Label 'The caller cannot schedule this job queue work. Nothing is created or run.', Locked = true;
    begin
        case MessageType of
            'Subscription.Analysis.Recalculate':
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::AmbiguousRecord, 'The contract number identifies both a customer and a vendor contract. Nothing is changed.', 'Use a unique contract number, or omit contractNo to analyse every contract.'));
            'Subscription.Contract.UpdateLineDates':
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, UpdateDatesDeniedTxt, 'Ask a Business Central administrator to run or schedule the Subscription Line term-date update from the Job Queue Entries page in Business Central.'));
        end;

        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'A Business Central or Subscription Billing validation error prevented completion.', 'Correct the data or setup named by the error and retry.'));
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MultipleErrors, 'Several request values are invalid. The errors array names each problem; no business writes have run.', 'Correct every named request parameter, then resend.'));
        if MessageType = 'Subscription.Billing.PreviewDocuments' then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownReadKeyTxt, 'Use only declared parameter names.'))
        else
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::UnknownParameter, UnknownWriteKeyTxt, 'Use only declared parameter names.'));
        if MessageType in ['Subscription.Billing.CreateDocuments', 'Subscription.Billing.PostDocuments', 'Subscription.Deferral.Release'] then begin
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::ConfirmationRequired, ConfirmationRequiredTxt, ConfirmationFixTxt));
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::ConfirmationMismatch, ConfirmationMismatchTxt, ConfirmationFixTxt));
        end;
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameterFormat, 'A request value has an invalid JSON shape, number, date or encoding. Nothing is written.', 'Use the documented format for the named parameter.'));
        if not (MessageType in ['Subscription.Deferral.Release', 'Subscription.Usage.DisconnectSubscription']) then
            Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'A request identifier is too long or a value is outside its documented allowed set. Nothing is written.', 'Use a documented value for the named parameter.'));
        AddParameterErrors(MessageType, Errors);
        AddLookupErrors(MessageType, Errors);
        AddTypeErrors(MessageType, Errors);
    end;

    /// <summary>Builds the operation effect.</summary>
    procedure GetEffect(MessageType: Text) Effect: JsonObject
    var
        UpdateDatesAccessTxt: Label 'An administrator has granted the needed field access or a guard exception, or the change is made in Business Central. Setup Mode may be used. Checked before anything is read.', Locked = true;
        Preconditions: JsonArray;
    begin
        if MessageType = 'Subscription.Billing.PreviewDocuments' then
            Effect.Add('effect', 'read')
        else
            if MessageType in ['Subscription.Billing.CreateDocuments', 'Subscription.Billing.PostDocuments', 'Subscription.Deferral.Release'] then
                Effect.Add('effect', 'irreversible')
            else
                Effect.Add('effect', 'write');
        if GetCountUnit(MessageType) = '' then
            Effect.Add('changes', GetChanges(MessageType))
        else
            Effect.Add('changes', GetChanges(MessageType) + ' ' + GetConfirmationHelp(MessageType));
        Effect.Add('idempotent', MessageType in ['Subscription.Contract.PreviewInvoice', 'Subscription.VendorContract.PreviewInvoice', 'Subscription.Billing.PreviewDocuments', 'Subscription.Analysis.Recalculate']);
        if MessageType in ['Subscription.Billing.PostDocuments', 'Subscription.Deferral.Release'] then
            Effect.Add('permissionSet', 'Sub. Billing Posting')
        else
            Effect.Add('permissionSet', 'Bifrost Sub. Billing');
        Preconditions.Add('Microsoft Subscription Billing is installed and set up, and the caller has the permissions on its tables.');
        case MessageType of
            'Subscription.Line.Create':
                Preconditions.Add('The Subscription Header has a Source No.');
            'Subscription.Contract.CreateInvoice', 'Subscription.Contract.PreviewInvoice', 'Subscription.VendorContract.CreateInvoice', 'Subscription.VendorContract.PreviewInvoice':
                Preconditions.Add('No other contract has template-less billing proposal lines that are not on a document yet.');
            'Subscription.Billing.CreateDocuments':
                begin
                    Preconditions.Add('The template has unbilled proposal lines (Subscription.Billing.CreateProposal), all for customers or all for vendors.');
                    Preconditions.Add('When postDocuments is true, the caller also holds permission set Sub. Billing Posting.');
                end;
            'Subscription.Billing.PostDocuments':
                begin
                    Preconditions.Add('Each document was created by a Subscription Billing run, so it has current or archived billing lines.');
                    Preconditions.Add('The caller holds permission set Sub. Billing Posting.');
                end;
            'Subscription.Renewal.CreateQuote':
                Preconditions.Add('The contract has Subscription Lines with an end date.');
            'Subscription.Usage.Process':
                begin
                    Preconditions.Add('The Usage Data Import entry exists and is not Closed.');
                    Preconditions.Add('The supplier subscriptions in the file are connected to Subscriptions (Subscription.Usage.ConnectSubscriptions); Process Imported Lines fails on an unconnected one.');
                end;
            'Subscription.Usage.ConnectSubscriptions':
                Preconditions.Add('Each entry to connect has Connect to Sub. Header No. set, which sets its Connect to Subscription Method; the Subscription has usage based lines (Existing Subscription Lines) or its item has a usage based package (New Subscription Lines).');
            'Subscription.Usage.DisconnectSubscription':
                Preconditions.Add('The Subscription Line is connected: it has a Supplier Reference Entry No. that a supplier subscription carries.');
            'Subscription.Billing.ClearProposal':
                begin
                    Preconditions.Add('The selected proposal lines are not on a document yet.');
                    Preconditions.Add('When any Billing Template bills automatically, the user has Auto Contract Billing in User Setup.');
                end;
            'Subscription.Billing.DeleteDocuments':
                begin
                    Preconditions.Add('The documents are not posted.');
                    Preconditions.Add('When any Billing Template bills automatically, the user has Auto Contract Billing in User Setup.');
                end;
            'Subscription.VendorContract.AddLinesToInvoice':
                begin
                    Preconditions.Add('The purchase invoice is unposted.');
                    Preconditions.Add('No contract has billing proposal lines without a Billing Template that are not on a document.');
                end;
            'Subscription.Usage.DeleteData':
                Preconditions.Add('No Usage Data Billing row of the import is on a billing line or a document.');
            'Subscription.Contract.RemoveLine':
                Preconditions.Add('The contract line is open, on no billing line, never billed, and without unreleased deferrals.');
            'Subscription.Contract.UpdateExchangeRates':
                Preconditions.Add('The contract has a Currency Code, and an exchange rate exists for that currency on currencyFactorDate unless currencyFactor is sent.');
            'Subscription.Contract.UpdateLineDates':
                begin
                    Preconditions.Add(UpdateDatesAccessTxt);
                    Preconditions.Add('The caller may create and run Job Queue Entries: write permission on Job Queue Entry, Job Queue Log Entry, Error Message Register and Error Message.');
                end;
            'Subscription.Deferral.Release':
                begin
                    Preconditions.Add('postingDate is the session work date, and no unreleased deferral posts after postUntilDate up to the work date.');
                    Preconditions.Add('The caller holds permission set Sub. Billing Posting.');
                end;
            'Subscription.PriceUpdate.CreateProposal':
                Preconditions.Add('The Price Update Template exists, and includeLinesUpToDate is given or the template has an Include Subscription Contract Lines up to Date Formula.');
            'Subscription.PriceUpdate.Perform':
                Preconditions.Add('Contract Price Update Lines exist (Subscription.PriceUpdate.CreateProposal), for the named template when one is given. The run cannot be undone: the old prices survive only in the Subscription Line Archive.');
        end;
        AddSetupPreconditions(MessageType, Preconditions);
        Effect.Add('preconditions', Preconditions);
    end;

    /// <summary>Builds links to adjacent message types.</summary>
    procedure GetRelated(MessageType: Text) Related: JsonArray
    begin
        case MessageType of
            'Subscription.Line.Create':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Contract.GetLines', 'Attach the created lines to a customer contract.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Contract.CreateInvoice', 'Bill the contract once the lines are attached.'));
                end;
            'Subscription.Contract.GetLines':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Line.Create', 'Create Subscription Lines first when none exist.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Contract.CreateInvoice', 'Create an invoice after attaching lines.'));
                end;
            'Subscription.Contract.MergeLines':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Contract.GetLines', 'Attach lines to the customer contract before merging them.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Contract.CreateInvoice', 'Bill the contract after the lines are merged.'));
                end;
            'Subscription.Contract.CreateInvoice':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.DeleteDocuments', 'Undo: delete the unposted document (no billingTemplateCode, with contractNo or documentNo).'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Contract.PreviewInvoice', 'See what would be billed without creating a document.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Contract.GetLines', 'Attach eligible lines before billing.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.CreateProposal', 'Bill many contracts at once through a Billing Template.'));
                end;
            'Subscription.Contract.PreviewInvoice':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Contract.CreateInvoice', 'Create the invoice for real.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Contract.GetLines', 'Attach eligible lines before billing.'));
                end;
            'Subscription.Contract.UpdateLineDates':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Renewal.CreateQuote', 'Renew lines before their end date instead of letting them close.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Contract.CreateInvoice', 'Bill the last period first: a line closes only once it is fully invoiced.'));
                end;
            'Subscription.Contract.UpdateExchangeRates':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Contract.CreateInvoice', 'Create an invoice once exchange rates are current.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.VendorContract.CreateInvoice', 'Create a vendor invoice once exchange rates are current.'));
                end;
            'Subscription.VendorContract.GetLines':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.VendorContract.CreateInvoice', 'Create a vendor invoice after attaching lines.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.VendorContract.PreviewInvoice', 'See what would be billed after attaching lines.'));
                end;
            'Subscription.VendorContract.CreateInvoice':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.DeleteDocuments', 'Undo: delete the unposted document (no billingTemplateCode, with contractNo or documentNo).'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.VendorContract.PreviewInvoice', 'See what would be billed without creating a document.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.VendorContract.GetLines', 'Attach eligible lines before billing.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.CreateDocuments', 'Bill many contracts at once from a Billing Template''s proposal.'));
                end;
            'Subscription.VendorContract.PreviewInvoice':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.VendorContract.CreateInvoice', 'Create the purchase document for real.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.VendorContract.GetLines', 'Attach eligible lines before billing.'));
                end;
            'Subscription.Billing.CreateProposal':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.ClearProposal', 'Undo: delete the proposal and reset the Next Billing Dates.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.CreateDocuments', 'Create documents from the generated proposal.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.PreviewDocuments', 'See the documents the proposal would become.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Contract.CreateInvoice', 'Bill one customer contract without a Billing Template.'));
                end;
            'Subscription.Billing.CreateDocuments':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.DeleteDocuments', 'Undo: delete the unposted documents and return their lines to the proposal.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.PreviewDocuments', 'Preview the bulk run before writing documents.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.CreateProposal', 'Create the proposal lines this call consumes.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.PostDocuments', 'Post documents this call left unposted, including every purchase document.'));
                end;
            'Subscription.Billing.PostDocuments':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.CreateDocuments', 'Create the unposted documents, including every purchase document and any sales document left unposted.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.CreateProposal', 'Create the proposal a billing run turns into documents.'));
                end;
            'Subscription.Billing.PreviewDocuments':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.CreateDocuments', 'Create documents after reviewing the preview.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.CreateProposal', 'Create the proposal lines this call reads.'));
                end;
            'Subscription.VendorContract.AddLinesToInvoice':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.VendorContract.CreateInvoice', 'Create a new purchase invoice for a vendor contract instead.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.DeleteDocuments', 'Undo: delete the purchase invoice and reset the lines.'));
                end;
            'Subscription.Usage.DeleteData':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Usage.Process', 'Process the import again after resetLines.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.ClearProposal', 'Clear the billing proposal first when usage billing is on a billing line.'));
                end;
            'Subscription.Billing.SetTemplateFilter':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.CreateProposal', 'Create a proposal for the filtered contracts.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.PriceUpdate.SetTemplateFilter', 'The same validated write for Price Update Templates.'));
                end;
            'Subscription.Contract.RemoveLine':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Contract.GetLines', 'Attach the detached Subscription Line to a customer contract again.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.VendorContract.GetLines', 'Attach the detached Subscription Line to a vendor contract again.'));
                end;
            'Subscription.Package.RemoveItemAssignment':
                Related.Add(ContractMgt.RelatedEntry('Subscription.Line.Create', 'Apply a package to a Subscription directly.'));
            'Subscription.Billing.ClearProposal':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.DeleteDocuments', 'Delete the documents first when proposal lines are already on one.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.CreateProposal', 'Create the proposal again.'));
                end;
            'Subscription.Billing.DeleteDocuments':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.ClearProposal', 'Clear the proposal the documents were made from.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Billing.CreateDocuments', 'Create the documents again.'));
                end;
            'Subscription.PriceUpdate.SetTemplateFilter':
                Related.Add(ContractMgt.RelatedEntry('Subscription.PriceUpdate.CreateProposal', 'Create a proposal after setting filters.'));
            'Subscription.PriceUpdate.CreateProposal':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.PriceUpdate.SetTemplateFilter', 'Set the template''s filters before creating the proposal.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.PriceUpdate.Perform', 'Apply a price update proposal.'));
                end;
            'Subscription.PriceUpdate.Perform':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.PriceUpdate.SetTemplateFilter', 'Set the template filter before creating a proposal.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.PriceUpdate.CreateProposal', 'Create a proposal before applying it.'));
                end;
            'Subscription.Renewal.Extend':
                Related.Add(ContractMgt.RelatedEntry('Subscription.Renewal.CreateQuote', 'Create a renewal quote instead of extending directly.'));
            'Subscription.Renewal.CreateQuote':
                Related.Add(ContractMgt.RelatedEntry('Subscription.Renewal.Extend', 'Extend the contract directly instead of creating a quote.'));
            'Subscription.Deferral.Release':
                Related.Add(ContractMgt.RelatedEntry('Subscription.Analysis.Recalculate', 'Rebuild contract analysis entries.'));
            'Subscription.Analysis.Recalculate':
                Related.Add(ContractMgt.RelatedEntry('Subscription.Deferral.Release', 'Release deferred revenue or cost.'));
            'Subscription.Import.CreateContracts':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Line.Create', 'Create subscription lines without a staged import.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Contract.GetLines', 'Attach lines to a customer contract after import.'));
                end;
            'Subscription.Usage.ImportData':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Usage.Process', 'Process the imported usage entry.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Usage.ConnectSubscriptions', 'Connect new supplier subscriptions before processing.'));
                end;
            'Subscription.Usage.Process':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Usage.ConnectSubscriptions', 'Run first for new supplier subscriptions: processing fails on an unconnected one.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Usage.ImportData', 'Import usage data when no entry exists.'));
                end;
            'Subscription.Usage.ConnectSubscriptions':
                begin
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Usage.Process', 'Process the imported usage once the subscriptions are connected.'));
                    Related.Add(ContractMgt.RelatedEntry('Subscription.Usage.DisconnectSubscription', 'Remove a link again.'));
                end;
            'Subscription.Usage.DisconnectSubscription':
                Related.Add(ContractMgt.RelatedEntry('Subscription.Usage.ConnectSubscriptions', 'Connect the supplier subscription again, for example to another Subscription.'));
        end;
    end;

    /// <summary>Builds the typical workflow of the type's domain; empty when the type has none.</summary>
    procedure GetWorkflow(MessageType: Text) Workflow: JsonObject
    var
        UpdateDatesWorkflowTxt: Label 'An administrator grants the needed field access or a guard exception, or makes the change in Business Central. Setup Mode may be used. Covers every subscription in the company and commits its changes; it is not limited to a selected contract.', Locked = true;
        Steps: JsonArray;
    begin
        case MessageType of
            'Subscription.Line.Create', 'Subscription.Contract.GetLines', 'Subscription.Contract.PreviewInvoice', 'Subscription.Contract.CreateInvoice':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Line.Create', 'Create Subscription Lines on a Subscription Header from a package.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Contract.GetLines', 'Attach the unassigned lines to the customer contract.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Contract.PreviewInvoice', 'Check what the contract would bill.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Contract.CreateInvoice', 'Create the unposted sales invoice.'));
                    Workflow.Add('text', 'Bill one customer contract. The invoice is left unposted.');
                end;
            'Subscription.Contract.MergeLines':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Contract.GetLines', 'Attach the lines that should be merged.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Contract.MergeLines', 'Merge them into one Subscription. The selected lines are closed.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Contract.CreateInvoice', 'Bill the open line that the merge created.'));
                    Workflow.Add('text', 'Merge duplicate customer contract lines, then bill the contract. The invoice is left unposted.');
                end;
            'Subscription.VendorContract.GetLines', 'Subscription.VendorContract.PreviewInvoice', 'Subscription.VendorContract.CreateInvoice', 'Subscription.VendorContract.AddLinesToInvoice':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.VendorContract.GetLines', 'Attach the unassigned vendor lines to the vendor contract.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.VendorContract.PreviewInvoice', 'Check what the contract would bill.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.VendorContract.CreateInvoice', 'Create the unposted purchase document.'));
                    Workflow.Add('text', 'Bill one vendor contract. The purchase document is never posted here; post it separately after review. To add the due lines to a purchase invoice that already exists, use Subscription.VendorContract.AddLinesToInvoice instead of the last step.');
                end;
            'Subscription.Billing.SetTemplateFilter', 'Subscription.Billing.CreateProposal', 'Subscription.Billing.PreviewDocuments', 'Subscription.Billing.CreateDocuments', 'Subscription.Billing.ClearProposal', 'Subscription.Billing.DeleteDocuments', 'Subscription.Billing.PostDocuments':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Billing.SetTemplateFilter', 'Optional: narrow the contracts the Billing Template covers.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Billing.CreateProposal', 'Create the billing proposal lines for a Billing Template.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Billing.PreviewDocuments', 'Review the documents the proposal would become, and any warnings.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Billing.CreateDocuments', 'Turn the proposal lines into documents.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Billing.PostDocuments', 'Post the unposted documents the billing run created.'));
                    Workflow.Add('text', 'Bill every contract a Billing Template covers in one run, then post the documents that stay unposted.');
                end;
            'Subscription.PriceUpdate.SetTemplateFilter', 'Subscription.PriceUpdate.CreateProposal', 'Subscription.PriceUpdate.Perform':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.PriceUpdate.SetTemplateFilter', 'Narrow the Price Update Template to the contracts, subscriptions or lines to update.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.PriceUpdate.CreateProposal', 'Create the Contract Price Update Lines and review the new prices.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.PriceUpdate.Perform', 'Apply the proposal to the Subscription Lines.'));
                    Workflow.Add('text', 'Raise or index contract prices through a Price Update Template. Nothing is posted.');
                end;
            'Subscription.Usage.ImportData', 'Subscription.Usage.Process', 'Subscription.Usage.ConnectSubscriptions', 'Subscription.Usage.DisconnectSubscription', 'Subscription.Usage.DeleteData':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Usage.ImportData', 'Store the supplier''s usage file and parse it into imported lines.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Usage.ConnectSubscriptions', 'Connect new supplier subscriptions to Subscriptions; needed once per new subscription.'));
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Usage.Process', 'Process the imported lines into usage data billing and billing lines.'));
                    Workflow.Add('text', 'Bill usage-based Subscription Lines from a supplier''s usage file. To process an import again, reset it with Subscription.Usage.DeleteData (mode resetLines) and run Subscription.Usage.Process.');
                end;
            'Subscription.Contract.UpdateLineDates':
                begin
                    Steps.Add(ContractMgt.WorkflowStep(MessageType, 'Schedule the company-wide term-date update through the job queue; review its status and result.'));
                    Workflow.Add('text', UpdateDatesWorkflowTxt);
                end;
            'Subscription.Deferral.Release':
                begin
                    Steps.Add(ContractMgt.WorkflowStep('Subscription.Contract.CreateInvoice', 'Bill the contract and post the invoice to create its deferrals.'));
                    Steps.Add(ContractMgt.WorkflowStep(MessageType, 'Release due deferrals after reviewing the posting date and the release window.'));
                    Workflow.Add('text', 'Posts deferred revenue or cost to the ledger. Posting commits and cannot be rolled back through this call.');
                end;
            'Subscription.Renewal.Extend':
                begin
                    Steps.Add(ContractMgt.WorkflowStep(MessageType, 'Review the contract lines and renewal dates, then extend the selected subscriptions.'));
                    Workflow.Add('text', 'Extend the subscriptions directly, or use Subscription.Renewal.CreateQuote to prepare a quote for review instead.');
                end;
            'Subscription.Renewal.CreateQuote':
                begin
                    Steps.Add(ContractMgt.WorkflowStep(MessageType, 'Review the contract lines and renewal dates, then create a renewal sales quote.'));
                    Workflow.Add('text', 'Creates a renewal quote for review. This call does not renew the subscriptions and posts nothing. Dates inside the quote text follow the Business Central session''s regional settings.');
                end;
            'Subscription.Analysis.Recalculate':
                begin
                    Steps.Add(ContractMgt.WorkflowStep(MessageType, 'Refresh the current month''s contract analysis, then review the analysis entries.'));
                    Workflow.Add('text', 'Analysis entries are updated without posting revenue or releasing deferrals.');
                end;
            'Subscription.Import.CreateContracts':
                begin
                    Steps.Add(ContractMgt.WorkflowStep(MessageType, 'Review the staged subscription data and run the required import stages.'));
                    Workflow.Add('text', 'Import subscriptions, customer contracts and their lines before billing. Review the counts and any failed stages before retrying.');
                end;
            'Subscription.Contract.UpdateExchangeRates':
                begin
                    Steps.Add(ContractMgt.WorkflowStep(MessageType, 'Review the foreign-currency contract and the rate date, then update its line exchange rates.'));
                    Workflow.Add('text', 'Recalculates local-currency amounts without posting a document.');
                end;
            'Subscription.Contract.RemoveLine':
                begin
                    Steps.Add(ContractMgt.WorkflowStep(MessageType, 'Review the open contract line, then remove it from the contract.'));
                    Workflow.Add('text', 'Detaches the subscription line while preserving the subscription itself.');
                end;
            'Subscription.Package.RemoveItemAssignment':
                begin
                    Steps.Add(ContractMgt.WorkflowStep(MessageType, 'Review the item''s package assignment, then remove that assignment.'));
                    Workflow.Add('text', 'Changes future package selection for the item; existing subscription lines are preserved.');
                end;
            else
                exit;
        end;
        Workflow.Add('steps', Steps);
    end;

    /// <summary>The note on boolean parameters, shared by every type that reads one.</summary>
    procedure BooleanNote(): Text
    begin
        exit('Boolean parameters accept true and false, or the text true, false, 1 or 0 in any casing. Any other value is ignored and the default applies. ');
    end;

    /// <summary>The note on the isolated write, shared by the types that do not commit on their own.</summary>
    procedure IsolationNote(): Text
    begin
        exit('The write runs in its own transaction, so an error rolls back everything this call wrote and is answered with status Error. Under Omit Commit it runs inside the caller''s transaction instead. ');
    end;

    /// <summary>
    /// Adds the precondition on the Subscription Billing records a type reads but does not create.
    /// A caller prepares them with Foundation's generic writes, which the Bifrost Setup write guard
    /// blocks by default. The subject and pronoun agree: one record is "it", several are "them".
    /// </summary>
    local procedure AddSetupPreconditions(MessageType: Text; var Preconditions: JsonArray)
    var
        Subject: Text;
        Pronoun: Text;
    begin
        case MessageType of
            'Subscription.Line.Create':
                begin
                    Subject := 'The Subscription Header and the Subscription Package';
                    Pronoun := 'them';
                end;
            'Subscription.Contract.GetLines', 'Subscription.Contract.CreateInvoice', 'Subscription.Contract.PreviewInvoice', 'Subscription.Contract.MergeLines', 'Subscription.Renewal.CreateQuote':
                begin
                    Subject := 'The Customer Subscription Contract';
                    Pronoun := 'it';
                end;
            'Subscription.VendorContract.GetLines', 'Subscription.VendorContract.CreateInvoice', 'Subscription.VendorContract.PreviewInvoice':
                begin
                    Subject := 'The Vendor Subscription Contract';
                    Pronoun := 'it';
                end;
            'Subscription.Billing.CreateProposal', 'Subscription.Billing.CreateDocuments', 'Subscription.Billing.PreviewDocuments':
                begin
                    Subject := 'The Billing Template';
                    Pronoun := 'it';
                end;
            'Subscription.Renewal.Extend':
                begin
                    Subject := 'The Subscription and the customer or vendor contract';
                    Pronoun := 'them';
                end;
            'Subscription.Usage.ImportData':
                begin
                    Subject := 'The Usage Data Supplier and its Generic Import Settings';
                    Pronoun := 'them';
                end;
            'Subscription.Import.CreateContracts':
                begin
                    Subject := 'The staging rows in imported subscriptions, customer contracts and subscription lines';
                    Pronoun := 'them';
                end;
            else
                exit;
        end;
        Preconditions.Add(Subject + ' must already exist; this call does not create ' + Pronoun + '. Writing ' + Pronoun + ' with Data.Records.Set needs the Bifrost Setup write guard set to Open, or Change Log coverage on those Subscription Billing tables, because the guard is Blocked by default.');
    end;


    /// <summary>Names the exact confirmation unit and the side-effect-free preview protocol.</summary>
    /// <param name="MessageType">The audited message type.</param>
    /// <returns>The localized count definition and preview instructions.</returns>
    internal procedure GetConfirmationHelp(MessageType: Text): Text
    var
        IgnoredTxt: Label 'Optional compatibility parameter. Accepted and ignored; this write does not require confirmation.', Comment = 'is-IS=Valfrjáls færibreyta fyrir samhæfni. Samþykkt og hunsuð; þessi skrif þurfa ekki staðfestingu.';
        PreviewTxt: Label 'expectedCount: %1 With Require Confirmation for Irreversible Messages enabled in Bifrost Setup, send the same request without expectedCount and read expected in ConfirmationRequired; this preview changes no business data. A supplied expectedCount is always checked. In an Orchestrator step, "@preview" requires an author-set Max Count cap.', Comment = '%1 = count unit||is-IS=expectedCount: %1 Þegar staðfesting óafturkræfra skilaboða er virk í uppsetningu Bifrastar skal senda sömu beiðni án expectedCount og lesa expected í ConfirmationRequired; þessi forskoðun breytir engum viðskiptagögnum. Sent expectedCount er alltaf sannprófað. Í Orchestrator-skrefi þarf "@preview" hámarkið Max Count sem höfundur stillir.';
    begin
        if GetCountUnit(MessageType) = '' then
            exit(IgnoredTxt);
        exit(StrSubstNo(PreviewTxt, GetCountUnit(MessageType)));
    end;

    /// <summary>The short count unit a confirmation names; the help keeps the long definition.</summary>
    internal procedure GetConfirmSummary(MessageType: Text): Text
    var
        DeferralsTxt: Label 'unreleased deferral entries', Comment = 'is-IS=óútleystar frestunarfærslur';
        DocumentsTxt: Label 'billing documents to post', Comment = 'is-IS=reikningsskjöl til bókunar';
    begin
        case MessageType of
            'Subscription.Deferral.Release':
                exit(DeferralsTxt);
            'Subscription.Billing.PostDocuments':
                exit(DocumentsTxt);
        end;
        exit(GetConfirmationHelp(MessageType));
    end;

    local procedure GetCountUnit(MessageType: Text): Text
    var
        TemplateTxt: Label 'Counts the one named Billing Template, not the contracts or proposal lines selected by its filters.', Comment = 'is-IS=Telur eitt tilgreint reikningssniðmát, ekki samninga eða tillögulínur sem síur þess velja.';
        DeferralsTxt: Label 'Counts unreleased customer and vendor contract deferral entries with Posting Date up to the session work date, across every contract.', Comment = 'is-IS=Telur óútleystar frestunarfærslur samninga viðskiptamanna og lánardrottna með bókunardagsetningu fram að vinnudagsetningu setunnar, á öllum samningum.';
        PostingTxt: Label 'Counts entries in the documents array. Each entry requests one sales or purchase document posting; duplicate or invalid entries still have to pass the posting validation.', Comment = 'is-IS=Telur stök í documents-fylkinu. Hvert stak biður um bókun eins sölu- eða innkaupaskjals; tvítekin eða ógild stök þurfa samt að standast sannprófun bókunar.';
    begin
        case MessageType of
            'Subscription.Billing.CreateDocuments':
                exit(TemplateTxt);
            'Subscription.Deferral.Release':
                exit(DeferralsTxt);
            'Subscription.Billing.PostDocuments':
                exit(PostingTxt);
        end;
        exit('');
    end;

    local procedure GetChanges(MessageType: Text): Text
    begin
        case MessageType of
            'Subscription.Line.Create':
                exit('Inserts Subscription Lines under the Subscription Header through Microsoft''s package application. No contract is touched and nothing is billed.');
            'Subscription.Contract.GetLines', 'Subscription.VendorContract.GetLines':
                exit('Attaches existing, unassigned Subscription Lines to the contract: a contract line is inserted for each and the Subscription Line is stamped with the contract. No Subscription Line is created and nothing is billed.');
            'Subscription.Contract.MergeLines':
                exit('Closes the named customer contract lines and their Subscription Lines, copies the reference line''s Subscription with the summed quantity, and inserts one open contract line for that Subscription. Nothing is posted and nothing is committed. Vendor contract lines are not merged.');
            'Subscription.Contract.CreateInvoice':
                exit('Creates template-less billing proposal lines for the contract''s due Subscription Lines and an unposted sales invoice or credit memo from them. Nothing is posted and no page opens. Microsoft commits each document it creates.');
            'Subscription.VendorContract.CreateInvoice':
                exit('Creates template-less billing proposal lines for the contract''s due Subscription Lines and an unposted purchase invoice or credit memo from them, with vendorInvoiceNo validated onto each. Nothing is posted. Microsoft commits each document it creates.');
            'Subscription.Contract.PreviewInvoice', 'Subscription.VendorContract.PreviewInvoice':
                exit('Builds the real billing proposal lines for the contract, reads them back and deletes them again, also after a failed proposal. No document is created.');
            'Subscription.Billing.CreateProposal':
                exit('Creates billing proposal lines under the Billing Template for the due Subscription Lines that match the template''s filter. No document is created and nothing is posted. ' +
                    'Microsoft Subscription Billing commits the proposal lines every batch of 50 contracts, so a failure after such a commit does not roll back the lines already committed.');
            'Subscription.Billing.CreateDocuments':
                exit('Turns the template''s unbilled proposal lines into sales or purchase documents, and posts the sales documents when postDocuments is true, which needs permission set Sub. Billing Posting. Purchase documents are left unposted. When a run fails, Business Central may already have saved some documents; the documents list and rolledBack say what remains. Post what stays unposted with Subscription.Billing.PostDocuments.');
            'Subscription.Billing.PostDocuments':
                exit('Posts the named unposted sales or purchase documents through Business Central posting and always commits, including when Omit Commit is set. A vendorInvoiceNo sent for a purchase document is validated onto it before posting; a purchase document without a vendor document number is refused. Nothing is posted when a document is foreign or already posted.');
            'Subscription.Billing.PreviewDocuments':
                exit('Reads the template''s unbilled proposal lines. Nothing is written.');
            'Subscription.Billing.ClearProposal':
                exit('Deletes the selected billing proposal lines with their delete trigger, which resets the Next Billing Date of each Subscription Line, recalculates the harmonized billing fields of the customer contract and unlinks Usage Data Billing rows. No document is touched.');
            'Subscription.Billing.DeleteDocuments':
                exit('Deletes the selected unposted sales or purchase invoices and credit memos with their delete trigger. Microsoft then returns their billing lines to the proposal, or deletes billing lines without a Billing Template and resets their Subscription Lines. Posted documents are never touched.');
            'Subscription.PriceUpdate.SetTemplateFilter':
                exit('Writes one of the three view filters on the Price Update Template. Contracts, Subscriptions and Subscription Lines are not touched.');
            'Subscription.PriceUpdate.CreateProposal':
                exit('Inserts Contract Price Update Lines (the contract price update proposal) for the template''s matching Subscription Lines. Subscription Lines, contracts and prices are not changed, nothing is posted and nothing is committed.');
            'Subscription.PriceUpdate.Perform':
                exit('Writes Subscription Lines: changes their prices, Next Price Update and Price Binding Period and archives the old values in the Subscription Line Archive, or inserts Planned Subscription Lines. ' +
                    'Deletes each performed Contract Price Update Line and commits after each line. Nothing is posted.');
            'Subscription.Contract.UpdateExchangeRates':
                exit('Writes Currency Code, Currency Factor and Currency Factor Date on every Subscription Line of the contract whose contract line is open, converts its Calculation Base Amount again from the local currency amount, which recalculates price and amount, flags its billing lines Update Required and archives the previous amounts. The contract itself is not changed.');
            'Subscription.Contract.UpdateLineDates':
                exit('Creates a Job Queue Entry for Microsoft''s term date update. In foreground mode the entry runs at once: every Subscription in the company gets its ended, fully invoiced Subscription Lines and their customer and vendor contract lines closed and the term dates of its other lines rolled forward, with a commit after each Subscription; the entry is then deleted and its Job Queue Log Entry kept. In background mode the entry is handed to the job queue, which does the same later. Nothing is created when such an entry is already pending.');
            'Subscription.Renewal.Extend':
                exit('Runs Microsoft''s extend-contract logic without its dialog: inserts Subscription Lines on the Subscription and contract lines on the named customer and vendor contracts.');
            'Subscription.Renewal.CreateQuote':
                exit('Deletes the contract''s renewal proposal lines, builds new ones from its Subscription Lines that have an end date (only the contractLineNos lines when given), and creates a renewal sales quote from them. Nothing is posted.');
            'Subscription.Usage.ImportData':
                exit('Stores the usage import and its file and commits them, then runs the Create Imported Lines step, and Process Imported Lines when runProcessing is true, each after a commit. Nothing is posted.');
            'Subscription.Usage.Process':
                exit('Runs the requested processing steps on the Usage Data Import, committing before each, so a later failure does not undo an earlier step. Creates and processes Usage Data Billing rows; nothing is posted by this call.');
            'Subscription.VendorContract.AddLinesToInvoice':
                exit('Creates a template-less billing line for each selected Subscription Line, moves its Next Billing Date past the billed period, and turns the billing lines into lines of the existing purchase invoice through Microsoft''s billing document creation. Nothing is posted.');
            'Subscription.Usage.DeleteData':
                exit('resetLines: deletes the imported lines and the Usage Data Billing rows of the import and resets its Processing Status, Processing Step and reason; the stored file stays. deleteImport: deletes the Usage Data Import, which also deletes its file. Deleting a Usage Data Billing row reverts a rebilling Next Billing Date.');
            'Subscription.Billing.SetTemplateFilter':
                exit('Updates the saved filter of the Billing Template. Contracts, Subscriptions and billing lines are not touched; the next billing proposal from the template uses the new filter.');
            'Subscription.Contract.RemoveLine':
                exit('Deletes the contract line with its delete trigger, which detaches its Subscription Line from the contract (Subscription Contract No. cleared) and recalculates the harmonized billing fields of a customer contract. The Subscription Line is not deleted.');
            'Subscription.Package.RemoveItemAssignment':
                exit('Deletes the Item Subscription Package row. The Subscription Package and existing Subscription Lines are not touched.');
            'Subscription.Usage.ConnectSubscriptions':
                exit('Runs Microsoft''s Connect to Subscription for each selected supplier subscription. Existing Subscription Lines: the Subscription''s usage based lines get the Supplier Reference Entry No. and the supplier subscription gets the Subscription and line. New Subscription Lines: the current lines end the day before the connect date and the contracts are extended with new usage based lines. Disconnect does not undo the new lines. Imported usage rows of the supplier get the Subscription No.');
            'Subscription.Usage.DisconnectSubscription':
                exit('Clears the Supplier Reference Entry No. of the Subscription''s lines that carry it, and the Subscription No. and Subscription Line Entry No. of the supplier subscription. No line, contract or usage data is deleted.');
            'Subscription.Deferral.Release':
                exit('Runs Microsoft''s Contract Deferrals Release report, which releases every eligible customer and vendor deferral of every contract up to the work date and posts the release to the general ledger. Needs permission set Sub. Billing Posting.');
            'Subscription.Analysis.Recalculate':
                exit('Create Contract Analysis adds analysis entries for Subscription Lines with a contract and skips a line that already has an entry for the current month. A supplied contractNo is scoped to its customer or vendor partner; if both partners use the number, AmbiguousRecord refuses it before writes.');
            'Subscription.Import.CreateContracts':
                exit('Creates Subscription Headers, Customer Subscription Contracts, Subscription Lines and customer contract lines from the unprocessed staging rows, and contract comment lines when allowCommentLines is true. A failed row gets its error text on the staging row, committed at once.');
        end;
        exit('The operation invokes Microsoft Subscription Billing logic and changes the records described by the request.');
    end;

    /// <summary>Returns the published subject fallback key without reading any business record.</summary>
    internal procedure GetSubjectKey(MessageType: Text; var DataKey: Text; var SubjectForm: Text): Boolean
    begin
        case MessageType of
            'Subscription.Line.Create', 'Subscription.Renewal.Extend':
                SetSubjectKey(DataKey, SubjectForm, 'subscriptionHeaderNo', 'Subscription Header No.');
            'Subscription.Contract.GetLines', 'Subscription.Contract.CreateInvoice', 'Subscription.Contract.PreviewInvoice', 'Subscription.Contract.MergeLines', 'Subscription.Renewal.CreateQuote':
                SetSubjectKey(DataKey, SubjectForm, 'contractNo', 'Customer Subscription Contract No.');
            'Subscription.VendorContract.GetLines', 'Subscription.VendorContract.CreateInvoice', 'Subscription.VendorContract.PreviewInvoice':
                SetSubjectKey(DataKey, SubjectForm, 'contractNo', 'Vendor Subscription Contract No.');
            'Subscription.Contract.UpdateExchangeRates':
                SetSubjectKey(DataKey, SubjectForm, 'contractNo', 'Customer or Vendor Subscription Contract No., following partner');
            'Subscription.Billing.CreateProposal', 'Subscription.Billing.CreateDocuments', 'Subscription.Billing.PreviewDocuments', 'Subscription.Billing.ClearProposal', 'Subscription.Billing.DeleteDocuments':
                SetSubjectKey(DataKey, SubjectForm, 'billingTemplateCode', 'Billing Template Code');
            'Subscription.PriceUpdate.SetTemplateFilter', 'Subscription.PriceUpdate.CreateProposal', 'Subscription.PriceUpdate.Perform':
                SetSubjectKey(DataKey, SubjectForm, 'priceUpdateTemplateCode', 'Price Update Template Code');
            'Subscription.Usage.ImportData', 'Subscription.Usage.ConnectSubscriptions':
                SetSubjectKey(DataKey, SubjectForm, 'supplierNo', 'Usage Data Supplier No.');
            'Subscription.Usage.Process', 'Subscription.Usage.DeleteData':
                SetSubjectKey(DataKey, SubjectForm, 'usageDataImportEntryNo', 'Usage Data Import Entry No.');
            'Subscription.VendorContract.AddLinesToInvoice':
                SetSubjectKey(DataKey, SubjectForm, 'purchaseInvoiceNo', 'Purchase Invoice No.');
            'Subscription.Billing.SetTemplateFilter':
                SetSubjectKey(DataKey, SubjectForm, 'billingTemplateCode', 'Billing Template Code');
            'Subscription.Contract.RemoveLine':
                SetSubjectKey(DataKey, SubjectForm, 'contractNo', 'Customer or Vendor Subscription Contract No., following partner');
            'Subscription.Package.RemoveItemAssignment':
                SetSubjectKey(DataKey, SubjectForm, 'itemNo', 'Item No.');
            else
                exit(false);
        end;
        exit(true);
    end;

    local procedure SetSubjectKey(var DataKey: Text; var SubjectForm: Text; NewDataKey: Text; NewSubjectForm: Text)
    begin
        DataKey := NewDataKey;
        SubjectForm := NewSubjectForm;
    end;


    local procedure AddParameterErrors(MessageType: Text; var Errors: JsonArray)
    begin
        if not (MessageType in ['Subscription.Deferral.Release', 'Subscription.Analysis.Recalculate', 'Subscription.Import.CreateContracts', 'Subscription.Contract.UpdateLineDates', 'Subscription.Billing.ClearProposal', 'Subscription.Billing.DeleteDocuments', 'Subscription.Usage.DisconnectSubscription', 'Subscription.PriceUpdate.Perform']) then
            AddTypedError(Errors, "Bifrost Error Code ori"::MissingParameter, 'The request is missing the required parameter ''%1''.', 'A required parameter is missing, and the subject does not carry it either.', 'Send the parameter named in the error.');
        if not (MessageType in ['Subscription.Usage.Process', 'Subscription.Deferral.Release', 'Subscription.Import.CreateContracts', 'Subscription.Contract.UpdateLineDates', 'Subscription.Usage.DisconnectSubscription', 'Subscription.Usage.DeleteData']) then
            AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, 'The parameter ''%1'' is longer than the %2 characters allowed.', 'A record number or code, or the subject, is longer than 20 characters.', 'Send the number as it is stored in Business Central.');
        if MessageType in ['Subscription.Line.Create', 'Subscription.Contract.CreateInvoice', 'Subscription.Contract.PreviewInvoice', 'Subscription.VendorContract.CreateInvoice', 'Subscription.VendorContract.PreviewInvoice', 'Subscription.Billing.CreateProposal', 'Subscription.Billing.CreateDocuments', 'Subscription.Deferral.Release', 'Subscription.VendorContract.AddLinesToInvoice', 'Subscription.PriceUpdate.CreateProposal'] then
            AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, 'The parameter ''%1'' is not a valid date. Use the ISO format YYYY-MM-DD.', 'A date parameter is not a date in the ISO format.', 'Send the date as YYYY-MM-DD.');
        if MessageType in ['Subscription.Renewal.Extend', 'Subscription.Usage.Process', 'Subscription.Usage.DisconnectSubscription', 'Subscription.Usage.DeleteData', 'Subscription.Contract.RemoveLine', 'Subscription.Contract.MergeLines'] then
            AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, 'The parameter ''%1'' is not a valid whole number. Use digits only, for example 1234.', 'An integer parameter is not a whole number.', 'Send a whole number, for example 1234.');
        if MessageType in ['Subscription.Contract.GetLines', 'Subscription.VendorContract.GetLines', 'Subscription.Contract.MergeLines', 'Subscription.Renewal.Extend', 'Subscription.Usage.Process', 'Subscription.Import.CreateContracts', 'Subscription.Usage.ConnectSubscriptions', 'Subscription.Renewal.CreateQuote', 'Subscription.VendorContract.AddLinesToInvoice', 'Subscription.Billing.PostDocuments'] then
            AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, 'The parameter ''%1'' must be a JSON array.', 'An array parameter has a value that is not an array.', 'Send a JSON array, or leave the parameter out.');
        if MessageType in ['Subscription.Contract.GetLines', 'Subscription.VendorContract.GetLines', 'Subscription.Usage.ConnectSubscriptions', 'Subscription.Renewal.CreateQuote', 'Subscription.VendorContract.AddLinesToInvoice'] then
            AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, 'The parameter ''%1'' must be a JSON array of entry numbers, written as whole numbers.', 'An entry of ' + EntryNoArrayParameter(MessageType) + ' is not a whole number.', 'Send whole numbers only.');
    end;

    /// <summary>The name of the array parameter that carries entry or line numbers for the message type (#102).</summary>
    local procedure EntryNoArrayParameter(MessageType: Text): Text
    begin
        case MessageType of
            'Subscription.Renewal.CreateQuote':
                exit('contractLineNos');
            'Subscription.Usage.ConnectSubscriptions':
                exit('entryNos');
        end;
        exit('subscriptionLineEntryNos');
    end;

    local procedure AddLookupErrors(MessageType: Text; var Errors: JsonArray)
    begin
        case MessageType of
            'Subscription.Line.Create':
                begin
                    AddNotFoundError(Errors, 'The Subscription Header ''%1'' does not exist.', 'subscriptionHeaderNo or the subject names no Subscription Header.');
                    AddNotFoundError(Errors, 'The Subscription Package ''%1'' does not exist.', 'subscriptionPackageCode names no Subscription Package.');
                end;
            'Subscription.Contract.GetLines', 'Subscription.Contract.CreateInvoice', 'Subscription.Contract.PreviewInvoice', 'Subscription.Contract.MergeLines', 'Subscription.Renewal.CreateQuote':
                AddNotFoundError(Errors, 'The Customer Subscription Contract ''%1'' does not exist.', 'contractNo or the subject names no Customer Subscription Contract.');
            'Subscription.VendorContract.GetLines', 'Subscription.VendorContract.CreateInvoice', 'Subscription.VendorContract.PreviewInvoice':
                AddNotFoundError(Errors, 'The Vendor Subscription Contract ''%1'' does not exist.', 'contractNo or the subject names no Vendor Subscription Contract.');
            'Subscription.Billing.CreateProposal', 'Subscription.Billing.CreateDocuments', 'Subscription.Billing.PreviewDocuments', 'Subscription.Billing.ClearProposal', 'Subscription.Billing.DeleteDocuments':
                AddNotFoundError(Errors, 'The Billing Template ''%1'' does not exist.', 'billingTemplateCode or the subject names no Billing Template.');
            'Subscription.PriceUpdate.SetTemplateFilter', 'Subscription.PriceUpdate.CreateProposal', 'Subscription.PriceUpdate.Perform':
                AddNotFoundError(Errors, 'The Price Update Template ''%1'' does not exist.', 'priceUpdateTemplateCode or the subject names no Price Update Template.');
            'Subscription.Billing.SetTemplateFilter':
                AddNotFoundError(Errors, 'The Billing Template ''%1'' does not exist.', 'billingTemplateCode or the subject names no Billing Template.');
            'Subscription.Renewal.Extend':
                begin
                    AddNotFoundError(Errors, 'The Subscription ''%1'' does not exist.', 'subscriptionHeaderNo or the subject names no Subscription.');
                    AddNotFoundError(Errors, 'The Customer Subscription Contract ''%1'' does not exist.', 'customerContractNo names no Customer Subscription Contract.');
                    AddNotFoundError(Errors, 'The Vendor Subscription Contract ''%1'' does not exist.', 'vendorContractNo names no Vendor Subscription Contract.');
                    AddNotFoundError(Errors, 'The Subscription Package ''%1'' does not exist.', 'An entry of subscriptionPackageCodes names no Subscription Package.');
                    AddNotFoundError(Errors, 'The Usage Data Supplier Reference ''%1'' does not exist.', 'supplierReferenceEntryNo is not 0 and is not the Entry No. of a Usage Data Supplier Reference. Nothing is written.');
                end;
            'Subscription.Usage.Process':
                AddNotFoundError(Errors, 'The Usage Data Import entry %1 does not exist.', 'No Usage Data Import has that entry number.');
        end;
    end;

    local procedure AddTypeErrors(MessageType: Text; var Errors: JsonArray)
    begin
        case MessageType of
            'Subscription.Contract.MergeLines':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, 'Each entry of ''lines'' must be a JSON object with lineNo.', 'An entry of lines is not an object.', 'Send an object with lineNo.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, 'The parameter ''lineNo'' must be a whole number.', 'lineNo is not a whole number.', 'Send a whole number.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::ConflictingIdentifiers, 'The lines belong to more than one Customer Subscription Contract. Merge lines of one contract at a time.', 'An entry names a contract other than the one being merged.', 'Send lines of one contract.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::RecordNotFound, 'Customer contract line %1 does not exist on contract %2.', 'lineNo is not a line of that contract.', 'Send a line number from the contract.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::ConflictingIdentifiers, 'referenceLineNo %1 is not one of the lines to merge.', 'referenceLineNo is not among the lines.', 'Send the Line No. of one of the lines.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Contract line %1 of contract ''%2'' is closed, so it cannot be merged.', 'A listed line is closed. The answer names parameter lines.', 'Send only open contract lines.');
                    AddBusinessCentralError(Errors, 'Please select the lines you want to combine.', 'Fewer than two contract lines remain after the request is read. This is Microsoft''s message.', 'Send at least two lines.');
                    AddBusinessCentralError(Errors, 'Merging with text lines is not allowed.', 'One of the lines is a comment. This is Microsoft''s message.', 'Leave comment lines out of the merge.');
                    AddBusinessCentralError(Errors, 'Subscription Lines from Subscriptions with different Customer References cannot be merged.', 'The Subscriptions do not share a Customer Reference. This is Microsoft''s message.', 'Align the Customer Reference, or merge a different set.');
                    AddBusinessCentralError(Errors, 'Contract lines cannot be merged if Serial No. is entered into Subscription.', 'The Subscriptions do not share a Serial No. This is Microsoft''s message.', 'Clear or align the serial numbers.');
                    AddBusinessCentralError(Errors, 'There are different dimension values for the Contract Lines. Complete the dimensions before merging the Contract Lines.', 'The Subscription Lines do not share a dimension set. This is Microsoft''s message.', 'Give the lines the same dimensions.');
                    AddBusinessCentralError(Errors, 'Billing Lines for exists for at least one of the selected contract lines. Delete the Billing Lines before merging the Contract Lines.', 'A selected line still has billing lines. This is Microsoft''s message.', 'Delete those billing lines first.');
                    AddBusinessCentralError(Errors, 'There is a different Next Billing Date for the Contract Lines. The Contract Lines must be billed so that the Next Billing Date is the same before they can be combined.', 'The Subscription Lines do not share a Next Billing Date. This is Microsoft''s message.', 'Bill the lines until the dates match.');
                end;
            'Subscription.Line.Create':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Subscription ''%1'' has no customer in Source No., so no Subscription Line can be created on it.', 'The Subscription has no Source No.', 'Fill in the source on the Subscription and resend.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'The parameter ''subscriptionLineEndDate'' (%1) must not be before the resolved subscription line start date (%2).', 'The supplied end date is before the explicit start date or a default start date of an included package line. No lines are created.', 'Send subscriptionLineEndDate on or after every included line''s start date, or omit it for an open-ended line.');
                end;
            'Subscription.Contract.CreateInvoice', 'Subscription.Contract.PreviewInvoice':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Contract ''%1'' has %2 pending billing line(s) with no billing template assigned. This request would also include those lines.', 'Another contract (for AddLinesToInvoice: any contract) has template-less billing proposal lines that are not on a document yet. The first blocking contract is named with its own line count, followed by how many more contracts are blocked.', 'Clear the named contract''s proposal with Subscription.Billing.ClearProposal and contractNo (or create its documents), then resend the same request.');
                    AddUnitOfMeasureErrors(Errors);
                end;
            'Subscription.VendorContract.CreateInvoice':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Contract ''%1'' has %2 pending billing line(s) with no billing template assigned. This request would also include those lines.', 'Another contract (for AddLinesToInvoice: any contract) has template-less billing proposal lines that are not on a document yet. The first blocking contract is named with its own line count, followed by how many more contracts are blocked.', 'Clear the named contract''s proposal with Subscription.Billing.ClearProposal and contractNo (or create its documents), then resend the same request.');
                    AddUnitOfMeasureErrors(Errors);
                end;
            'Subscription.VendorContract.PreviewInvoice':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Contract ''%1'' has %2 pending billing line(s) with no billing template assigned. This request would also include those lines.', 'Another contract (for AddLinesToInvoice: any contract) has template-less billing proposal lines that are not on a document yet. The first blocking contract is named with its own line count, followed by how many more contracts are blocked.', 'Clear the named contract''s proposal with Subscription.Billing.ClearProposal and contractNo (or create its documents), then resend the same request.');
                    AddUnitOfMeasureErrors(Errors);
                end;
            'Subscription.Billing.CreateDocuments':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'You can create documents only for one type of partner at a time. Billing Template ''%1'' currently has both customer and vendor proposal lines pending.', 'The template''s unbilled proposal lines mix customers and vendors.', 'Clear the lines of one partner type, or split them over two templates.');
                    AddGroupByErrors(Errors);
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'Posting denied: missing ''BIFROST SubPost ori'' permission set.', 'postDocuments is true and the caller cannot write the subscription billing posting token. No document is created or posted.', 'Send postDocuments = false to create the documents without posting them, or assign Sub. Billing Posting.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'The billing run failed after Business Central had already created the documents listed in ''documents''. ... Underlying error: %1', 'Business Central failed part way and documents is not empty. The answer has status Error and also carries billingTemplateCode, billingLinesProcessed, documentCount, documents and rolledBack (false).', 'Review the listed documents, which still exist, before running the template again.'));
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, 'No document was created and the proposal is unchanged. Message from Microsoft: ''%1''', 'Business Central failed and documents is empty, for example because the customer or vendor is blocked. The answer has status Error, names parameter billingTemplateCode and also carries billingTemplateCode, billingLinesProcessed, documentCount (0), documents (empty) and rolledBack (true).', 'Follow nextStep: remove the block of the customer or vendor it names, or correct what the message from Microsoft names. Then send the same request again.'));
                end;
            'Subscription.Billing.PostDocuments':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::MissingParameter, 'The parameter ''documents'' must contain at least one document.', 'documents is an empty array. Nothing is posted.', 'Send at least one document.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, 'Each entry of ''documents'' must be a JSON object with partner, documentType and documentNo.', 'An entry of documents is not an object.', 'Send an object with partner, documentType and documentNo.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameter, 'The parameter ''partner'' must be either ''Customer'' or ''Vendor''.', 'partner is neither Customer nor Vendor.', 'Send Customer or Vendor.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameter, 'The parameter ''documentType'' must be either ''Invoice'' or ''Credit Memo''.', 'documentType is neither Invoice nor Credit Memo.', 'Send Invoice or Credit Memo.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::ConflictingIdentifiers, 'Document %1 is listed more than once. Nothing was posted.', 'The same document appears twice. Nothing is posted.', 'Send each document once.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Document %1 %2 was not created by Subscription Billing. Post it with Sales.Document.Post.', 'The customer document is absent from both current and archived billing lines.', 'Post an ordinary sales document with Sales.Document.Post.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Document %1 %2 was not created by Subscription Billing. Post it with Purchase.Document.Post.', 'The vendor document is absent from both current and archived billing lines.', 'Post an ordinary purchase document with Purchase.Document.Post.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Document %1 %2 is already posted.', 'The billing document has already been posted.', 'Remove it from documents and resend the request.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::RecordNotFound, 'Billing document %1 %2 does not exist.', 'No open document, posted document or billing line carries the number.', 'Check the number, for example with Subscription.Billing.PreviewDocuments, and resend.');
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::MissingParameter, 'Purchase %1 %2 has no vendor document number. Nothing was posted.', 'A Vendor document has neither Vendor Invoice No. (Vendor Cr. Memo No. on a credit memo) nor a vendorInvoiceNo in the request. The answer names parameter vendorInvoiceNo.', 'Send vendorInvoiceNo on the document entry with the number on the vendor''s invoice or credit memo, then call again.'));
                    AddTypedError(Errors, "Bifrost Error Code ori"::ConflictingIdentifiers, 'The top-level vendorInvoiceNo can be used for one purchase document only, and %1 purchase documents need it. Send vendorInvoiceNo on each document entry instead.', 'The top-level vendorInvoiceNo would be used for more than one purchase document. Nothing is posted.', 'Send vendorInvoiceNo on each document entry.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::ConflictingIdentifiers, 'vendorInvoiceNo is read for purchase documents only, and document %1 is a sales document.', 'A Customer entry carries vendorInvoiceNo. Nothing is posted.', 'Leave vendorInvoiceNo out of Customer entries.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::RecordNotFound, 'Billing document %1 %2 is not an open sales or purchase document.', 'The billing document is not open and is not a posted document.', 'Check the document number.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::BusinessCentralError, 'Posting document %1 failed. Documents this call already posted stay posted. Message from Microsoft: ''%2''', 'Business Central failed while posting one document. Earlier documents in this call stay posted.', 'Fix the cause named in the error and call again for the documents that are still open.');
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'Posting denied: missing ''BIFROST SubPost ori'' permission set.', 'The caller cannot write the subscription billing posting token. Nothing is posted.', 'Assign Sub. Billing Posting. Sales.Document.Post and Purchase.Document.Post do not cover this type.'));
                end;
            'Subscription.Billing.PreviewDocuments':
                begin
                    AddGroupByErrors(Errors);
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidParameter, 'skip or take is negative or not a whole number.', 'Send zero or a positive whole number.'));
                end;
            'Subscription.Billing.ClearProposal':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::MissingParameter, 'The request must name a Billing Template in ''billingTemplateCode'' or the subject, or, for the billing lines without a Billing Template, a contract in ''contractNo''.', 'Neither a Billing Template nor a contract was given.', 'Send billingTemplateCode, or contractNo for the lines without a template.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::RecordNotFound, 'Subscription contract ''%1'' does not exist.', 'contractNo matches no customer or vendor subscription contract and no billing line.', 'Correct contractNo and resend.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, '%1 billing line(s) of Billing Template ''%2'' are already on document %3. ...', 'A selected proposal line is already on an unposted document. Nothing is deleted.', 'Delete the documents first with Subscription.Billing.DeleteDocuments.');
                    AddAutomationError(Errors);
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Only last Billing Line for Subscription Line can be deleted or all Billing Lines. ...', 'A later billing line of the same Subscription Line sits under another Billing Template or contract. Nothing is deleted.', 'Clear that proposal first, or clear without contractNo.');
                end;
            'Subscription.Billing.DeleteDocuments':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::MissingParameter, 'The request must name a Billing Template in ''billingTemplateCode'' or the subject, or, for the billing lines without a Billing Template, a contract in ''contractNo'' or a document in ''documentNo''.', 'No Billing Template, contract or document was given.', 'Send billingTemplateCode, or contractNo or documentNo for the documents without a template.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::RecordNotFound, 'Subscription contract ''%1'' does not exist.', 'contractNo matches no customer or vendor subscription contract and no billing line.', 'Correct contractNo and resend.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Document %1 is posted and cannot be deleted. ...', 'documentNo names a posted invoice or credit memo.', 'Cancel or correct the posted document, for example with Sales.SalesInvoice.Cancel or Sales.SalesInvoice.Correct.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::RecordNotFound, 'No billing line of Billing Template ''%1'' is on document %2.', 'documentNo names no unposted document of the selected billing lines.', 'Use a document number the template''s billing lines carry.');
                    AddAutomationError(Errors);
                end;
            'Subscription.PriceUpdate.SetTemplateFilter':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidFilterField, 'The filter names an unknown or unreadable field, or is not a valid view.', 'Correct filter using readable field names of the selected table; no template filter is changed.'));
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameter, 'The parameter ''target'' must be one of ''contract'', ''subscription'' or ''line'', not ''%1''.', 'target is none of the three names.', 'Send contract, subscription or line.');
                    AddBusinessCentralError(Errors, 'The parameter ''filter'' is not a valid Business Central view for target ''%1''. ...', 'Business Central cannot parse filter as a view of the target''s table.', 'Send a view such as WHERE(Field=FILTER(Value)) with field names of that table.');
                end;
            'Subscription.VendorContract.AddLinesToInvoice':
                begin
                    AddNotFoundError(Errors, 'The purchase invoice ''%1'' does not exist.', 'purchaseInvoiceNo or the subject names no unposted purchase invoice.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'The purchase invoice ''%1'' is posted. ...', 'The number belongs to a posted purchase invoice.', 'Use an unposted purchase invoice of the vendor.');
                    AddNotFoundError(Errors, 'Subscription Line %1 does not exist.', 'An entry of subscriptionLineEntryNos names no Subscription Line.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::ConflictingIdentifiers, 'Subscription Line %1 belongs to a vendor contract of another vendor than ''%2'', ...', 'A listed line is on a contract of another vendor.', 'List only lines of the invoice''s vendor.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Subscription Line %1 cannot be added: ...', 'A listed line is not a vendor contract line, is closed, or is already on a billing line.', 'List only open vendor contract lines without a pending billing line.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Contract ''%1'' has %2 pending billing line(s) with no billing template assigned. This request would also include those lines.', 'Another contract (for AddLinesToInvoice: any contract) has template-less billing proposal lines that are not on a document yet. The first blocking contract is named with its own line count, followed by how many more contracts are blocked.', 'Clear the named contract''s proposal with Subscription.Billing.ClearProposal and contractNo (or create its documents), then resend the same request.');
                    AddUnitOfMeasureErrors(Errors);
                end;
            'Subscription.Usage.DeleteData':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, 'The subject ''%1'' is not a Usage Data Import entry number. ...', 'The subject is set but is not a whole number.', 'Send the entry number as the subject, or as usageDataImportEntryNo.');
                    AddNotFoundError(Errors, 'The Usage Data Import entry %1 does not exist.', 'No Usage Data Import has that entry number.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameter, 'The parameter ''mode'' must be either ''resetLines'' or ''deleteImport'', not ''%1''.', 'mode is neither resetLines nor deleteImport.', 'Send resetLines or deleteImport, or leave mode out.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Usage Data Import entry %1 has usage billing on document %2. ...', 'Usage billing of the import is on a document, posted or not.', 'Delete or cancel that document first; posted usage cannot be imported again.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Usage Data Import entry %1 has usage billing on billing line %2. ...', 'Usage billing of the import is on a billing proposal line.', 'Clear the proposal first with Subscription.Billing.ClearProposal.');
                end;
            'Subscription.Billing.SetTemplateFilter':
                Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::InvalidFilterField, 'Foundation''s view validation refused filter: a field the contract table does not have, a field the caller may not read, or a view that does not parse. Nothing is written.', 'Send a view such as WHERE(Field=FILTER(Value)) with field names of the template''s contract table.'));
            'Subscription.Contract.RemoveLine':
                begin
                    AddNotFoundError(Errors, 'Line %1 of Customer Subscription Contract ''%2'' does not exist.', 'partner is Customer (the default) and the contract has no such line.');
                    AddNotFoundError(Errors, 'Line %1 of Vendor Subscription Contract ''%2'' does not exist.', 'partner is Vendor and the contract has no such line.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameter, 'The parameter ''%1'' must be either ''Customer'' or ''Vendor''.', 'partner is neither Customer nor Vendor.', 'Send Customer or Vendor, or leave partner out.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Line %1 of contract ''%2'' is closed. ...', 'The contract line is closed.', 'Leave closed lines in place; they keep the history of ended Subscription Lines.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Line %1 of contract ''%2'' is on a billing line. ...', 'The line is on a billing proposal line or unposted document.', 'Clear the proposal or delete the document first (Subscription.Billing.ClearProposal, Subscription.Billing.DeleteDocuments).');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Line %1 of contract ''%2'' has already been billed, ...', 'The line has archived billing lines.', 'Close the Subscription Line instead, for example by giving it an end date.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Line %1 of contract ''%2'' has unreleased deferrals. ...', 'The line has deferrals that are not released.', 'Release the deferrals first.');
                end;
            'Subscription.Package.RemoveItemAssignment':
                AddNotFoundError(Errors, 'Subscription Package ''%1'' is not assigned to item ''%2''.', 'The item has no Item Subscription Package row for that package.');
            'Subscription.Contract.UpdateExchangeRates':
                begin
                    AddNotFoundError(Errors, 'The Customer Subscription Contract ''%1'' does not exist.', 'partner is Customer (the default) and contractNo or the subject names no Customer Subscription Contract.');
                    AddNotFoundError(Errors, 'The Vendor Subscription Contract ''%1'' does not exist.', 'partner is Vendor and contractNo or the subject names no Vendor Subscription Contract.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameter, 'The parameter ''%1'' must be either ''Customer'' or ''Vendor''.', 'partner is neither Customer nor Vendor.', 'Send Customer or Vendor, or leave partner out.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Subscription Contract ''%1'' has no Currency Code, so its Subscription Lines are in local currency ...', 'The contract is in local currency.', 'Set the Currency Code on the contract first; nothing needs recalculating in local currency.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'currencyFactor must be greater than zero. You sent %1.', 'currencyFactor is zero or negative. The answer names parameter currencyFactor.', 'Send a currencyFactor greater than zero, or leave it out.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'There is no exchange rate for currency ''%1'' on %2.', 'currencyFactor is omitted and no exchange rate exists for currencyFactorDate.', 'Use a date with an exchange rate, set one up, or send currencyFactor.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, 'The parameter ''%1'' is not a valid date. Use the ISO format YYYY-MM-DD.', 'currencyFactorDate is not a date in the ISO format.', 'Send the date as YYYY-MM-DD.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, 'The parameter ''%1'' is not a valid number. Use a decimal point, for example 1234.56.', 'currencyFactor is not a number.', 'Send a number with a decimal point.');
                end;
            'Subscription.Contract.UpdateLineDates':
                AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameter, 'The parameter ''runMode'' must be either ''foreground'' or ''background'', not ''%1''.', 'runMode is neither foreground nor background.', 'Send foreground or background, or leave runMode out.');
            'Subscription.PriceUpdate.CreateProposal':
                AddTypedError(Errors, "Bifrost Error Code ori"::MissingParameter, 'Price Update Template ''%1'' has no Include Contract Lines up to Date Formula, so the request must send includeLinesUpToDate.', 'includeLinesUpToDate is not given and the template has no formula.', 'Send includeLinesUpToDate, or set the formula on the template.');
            'Subscription.PriceUpdate.Perform':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'There are no Contract Price Update Lines to perform. Run Subscription.PriceUpdate.CreateProposal first.', 'No Contract Price Update Line exists. Nothing is written.', 'Create a proposal first.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'There are no Contract Price Update Lines for Price Update Template ''%1'' to perform. Run Subscription.PriceUpdate.CreateProposal first.', 'The named template has no Contract Price Update Line. Nothing is written.', 'Create a proposal for the template first, or leave the template out.');
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, '%1 of %2 Contract Price Update Lines could not be performed and were left in the proposal; see ''results''. ...', 'At least one line failed; the other lines were performed and committed. The answer has status Error and also carries the counts, results (with each failed line''s error) and rolledBack (false).', 'Fix the cause named in the failed results and call again; only the remaining lines are performed.'));
                end;
            'Subscription.Renewal.Extend':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::MissingParameter, 'The request must supply at least one of ''customerContractNo'' or ''vendorContractNo''.', 'Neither contract number was given.', 'Name the customer contract, the vendor contract, or both.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::ConflictingIdentifiers, 'Customer contract ''%1'' belongs to sell-to customer ''%2'', but Subscription ''%3'' belongs to customer ''%4''.', 'customerContractNo is a contract of another customer than the Subscription.', 'Use a customer contract of the Subscription''s customer.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameter, 'The Subscription Package ''%1'' is a standard package of item ''%2'' and is applied automatically.', 'An entry of subscriptionPackageCodes is a standard package that Extend applies by itself: the item''s standard packages of the Subscription''s Customer Price Group, if none those with a blank price group, if none all of them. Nothing is written, also for the other codes in the list.', 'Leave that code out of subscriptionPackageCodes and resend the request.');
                end;
            'Subscription.Renewal.CreateQuote':
                begin
                    AddBusinessCentralError(Errors, 'The Customer Subscription Contract ''%1'' has no Subscription Lines that can be renewed.', 'No Subscription Line of the contract has an end date that Microsoft accepts for renewal.', 'Check the end dates of the contract''s Subscription Lines.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::RecordNotFound, 'Line %1 of contractLineNos is not a line of Customer Subscription Contract ''%2''.', 'A listed contract line number does not exist on the contract.', 'Send Line No. values of the contract''s lines.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Sales document ''%1'' already renews contract ''%2''.', 'A selected contract line is already on a renewal sales quote or order.', 'Finish or delete that sales document, then resend.');
                    AddBusinessCentralError(Errors, 'Create Sub. Contract Renewal did not produce a sales quote for Customer Subscription Contract ''%1''.', 'Microsoft''s renewal logic finished without creating a quote.', 'Check the renewal setup and the contract''s lines in the Business Central client.');
                end;
            'Subscription.Usage.ImportData':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::MissingParameter, 'The request must supply either ''content'' (raw text) or ''contentBase64'' (base64 encoded) for the usage data file.', 'Neither content nor contentBase64 was given.', 'Send the file as content or contentBase64.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::RecordNotFound, 'The Usage Data Supplier ''%1'' does not exist.', 'supplierNo or the subject names no Usage Data Supplier. Nothing is written.', 'Send the No. of an existing Usage Data Supplier as supplierNo or the subject, then resend.');
                end;
            'Subscription.Usage.Process':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameterFormat, 'The subject ''%1'' is not a Usage Data Import entry number. ...', 'The subject is set but is not a whole number.', 'Send the entry number as the subject, or as usageDataImportEntryNo.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Usage Data Import entry %1 is already Closed and cannot be processed again.', 'The entry''s Processing Status is Closed.', 'Import the data again with Subscription.Usage.ImportData.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameter, '''%1'' is not a known processing step. ...', 'An entry of steps is not one of the four step names. The steps before it have already run and committed.', 'Use CreateImportedLines, ProcessImportedLines, CreateUsageDataBilling or ProcessUsageDataBilling.');
                end;
            'Subscription.Usage.ConnectSubscriptions':
                begin
                    AddNotFoundError(Errors, 'The Usage Data Supplier ''%1'' does not exist.', 'supplierNo or the subject names no Usage Data Supplier.');
                    AddNotFoundError(Errors, 'Usage Data Supp. Subscription entry %1 does not exist for supplier ''%2''.', 'An entry of entryNos does not exist or belongs to another supplier.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Usage Data Supp. Subscription entry %1 has no Connect to Subscription Method. ...', 'A listed entry has no method, because Connect to Sub. Header No. is not set.', 'Set Connect to Sub. Header No. on the entry first, for example with Data.Records.Set.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Usage Data Supp. Subscription entry %1 is already connected to Subscription Line %2. ...', 'A listed entry is connected already.', 'Disconnect it first with Subscription.Usage.DisconnectSubscription, or leave it out.');
                    AddBusinessCentralError(Errors, 'Usage Data Supp. Subscription entries %1 and %2 both connect to Subscription ''%3''. ...', 'Two selected entries name the same Subscription; Microsoft would ask for confirmation, which an unattended call cannot give.', 'Connect them in separate calls, after checking that this is intended.');
                end;
            'Subscription.Usage.DisconnectSubscription':
                begin
                    AddTypedError(Errors, "Bifrost Error Code ori"::MissingParameter, 'The request must supply ''subscriptionLineEntryNo'' or ''usageDataSubscriptionEntryNo''.', 'Neither parameter was sent.', 'Send one of the two entry numbers.');
                    AddNotFoundError(Errors, 'Subscription Line %1 does not exist.', 'subscriptionLineEntryNo names no Subscription Line.');
                    AddNotFoundError(Errors, 'Usage Data Supp. Subscription entry %1 does not exist.', 'usageDataSubscriptionEntryNo names no entry.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Usage Data Supp. Subscription entry %1 is not connected to a Subscription Line.', 'The supplier subscription has no Subscription Line.', 'Nothing to disconnect.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Subscription Line %1 is not connected to a usage data supplier''s subscription.', 'The line has no Supplier Reference Entry No., or no supplier subscription carries it.', 'Nothing to disconnect.');
                end;
            'Subscription.Deferral.Release':
                begin
                    Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::PermissionDenied, 'Posting denied: missing ''BIFROST SubPost ori'' permission set.', 'The caller cannot write the subscription billing posting token. No deferral is released and nothing is posted.', 'Assign Sub. Billing Posting.'));
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'The parameter ''postUntilDate'' (%1) must not be later than ''postingDate'' (%2).', 'postUntilDate is after postingDate.', 'Send a postUntilDate on or before postingDate.');
                    AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Business Central posts this release under the work date (%1) and offers no supported way to post it under a different one, so ''postingDate'' (%2) cannot be honoured. ...', 'postingDate is not the session work date.', 'Omit postingDate, or set the session work date to it before calling.');
                    AddBusinessCentralError(Errors, 'Refusing to run: Business Central would release %1 deferral(s) posted between ''postUntilDate'' (%2) and the work date (%3). ...', 'Unreleased deferrals post after postUntilDate and on or before the work date; the report would release them too.', 'Set the session work date to postUntilDate, or raise postUntilDate to the work date to accept releasing all of them.');
                end;
            'Subscription.Import.CreateContracts':
                AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameter, '''%1'' is not a known import stage. Use SubscriptionHeaders, CustomerContracts, SubscriptionLines or ContractLines.', 'An entry of stages is not a stage name. Nothing has run yet.', 'Use SubscriptionHeaders, CustomerContracts, SubscriptionLines or ContractLines.');
        end;
    end;

    local procedure AddAutomationError(var Errors: JsonArray)
    begin
        AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'You are not authorized to clear billing proposals or delete billing documents while a Billing Template bills automatically. ...', 'A Billing Template has Automation set and the user lacks Auto Contract Billing in User Setup.', 'Set Auto Contract Billing on the user in User Setup, as the client requires.');
    end;

    local procedure AddGroupByErrors(var Errors: JsonArray)
    begin
        AddTypedError(Errors, "Bifrost Error Code ori"::InvalidParameter, 'The parameter ''groupBy'' must be either ''Contract'' or ''Customer''.', 'groupBy is neither Contract nor Customer.', 'Send Contract or Customer, or leave groupBy out.');
        AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, '''groupBy'' = ''Customer'' only applies when the pending proposal lines belong to customer contracts.', 'groupBy is Customer and the template has pending vendor proposal lines.', 'Use groupBy Contract for vendor proposal lines.');
    end;

    local procedure AddNotFoundError(var Errors: JsonArray; ErrorText: Text; When: Text)
    begin
        AddTypedError(Errors, "Bifrost Error Code ori"::RecordNotFound, ErrorText, When, 'Use an existing number or code.');
    end;

    local procedure AddUnitOfMeasureErrors(var Errors: JsonArray)
    begin
        AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Subscription %1 has no Unit of Measure, so item %2 cannot be invoiced.', 'A line that would be billed belongs to an item Subscription with an empty Unit of Measure. The first Subscription is named, followed by how many others have the same fault. Nothing is written.', 'Fill in Unit of Measure on the Subscription with a unit that the invoicing item has, then send the same request again. When the items share no unit, nextStep says which item needs one.');
        AddTypedError(Errors, "Bifrost Error Code ori"::PreconditionFailed, 'Subscription %1 has Unit of Measure %2, which item %3 does not have, so the item cannot be invoiced.', 'The invoicing item of a line that would be billed (Invoicing Item No. of the Subscription Line, or else Source No. of the Subscription) does not have the unit. Nothing is written.', 'Add the unit to the item, or choose a unit on the Subscription that the item has, then send the same request again.');
    end;

    local procedure AddTypedError(var Errors: JsonArray; ErrorCode: Enum "Bifrost Error Code ori"; ErrorText: Text; When: Text; Fix: Text)
    begin
        Errors.Add(ContractMgt.ErrorEntry(ErrorCode, ErrorText, When, Fix));
    end;

    local procedure AddBusinessCentralError(var Errors: JsonArray; ErrorText: Text; When: Text; Fix: Text)
    begin
        Errors.Add(ContractMgt.ErrorEntry("Bifrost Error Code ori"::BusinessCentralError, ErrorText, When, Fix));
    end;

    local procedure AsDate(Entry: JsonObject): JsonObject
    begin
        Entry.Add('format', 'date');
        exit(Entry);
    end;

    local procedure WithBooleanDefault(Entry: JsonObject; DefaultValue: Boolean): JsonObject
    begin
        Entry.Add('default', DefaultValue);
        exit(Entry);
    end;

    local procedure WithIntegerDefault(Entry: JsonObject; DefaultValue: Integer): JsonObject
    begin
        Entry.Add('default', DefaultValue);
        exit(Entry);
    end;

    local procedure WithTextDefault(Entry: JsonObject; DefaultValue: Text): JsonObject
    begin
        Entry.Add('default', DefaultValue);
        exit(Entry);
    end;

    local procedure AsGroupBy(Entry: JsonObject): JsonObject
    begin
        Entry := WithAllowed(Entry, 'Contract,Customer');
        Entry.Add('default', 'Contract');
        exit(Entry);
    end;

    local procedure WithAllowed(Entry: JsonObject; AllowedValues: Text): JsonObject
    var
        Allowed: JsonArray;
        AllowedValue: Text;
    begin
        foreach AllowedValue in AllowedValues.Split(',') do
            Allowed.Add(AllowedValue);
        Entry.Add('allowed', Allowed);
        exit(Entry);
    end;

    local procedure FieldWithChildren(Name: Text; JsonType: Text; Description: Text; Children: JsonArray) Entry: JsonObject
    begin
        Entry := ContractMgt.ResponseField(Name, JsonType, Description);
        Entry.Add('children', Children);
    end;
}
