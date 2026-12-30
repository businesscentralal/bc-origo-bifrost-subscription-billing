namespace Origo.Bifrost.SubscriptionBilling.Test;

using Microsoft.Foundation.PaymentTerms;
using Microsoft.Sales.Document;
using Microsoft.Sales.Posting;
using Origo.Bifrost;

/// <summary>Listener of issue #210: notes what each event held when it arrived, and can be told to fail.</summary>
codeunit 95755 "Sub Event Listener ori"
{
    EventSubscriberInstance = Manual;
    InherentPermissions = X;
    InherentEntitlements = X;

    var
        Names: List of [Text];
        ValueTexts: List of [Text];
        DocumentNos: List of [Code[20]];
        LineCounts: List of [Integer];
        Amounts: List of [Decimal];
        MarkerCode: Code[10];
        Fails: Boolean;
        PostingFails: Boolean;

    procedure FailOnEveryEvent(NewMarkerCode: Code[10])
    begin
        Fails := true;
        MarkerCode := NewMarkerCode;
    end;

    procedure FailPosting()
    begin
        PostingFails := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Sales-Post", OnBeforePostSalesDoc, '', false, false)]
    local procedure FailSalesPosting()
    begin
        if PostingFails then
            Error('The posting failed.');
    end;

    procedure Count(EventName: Text) Result: Integer
    var
        Name: Text;
    begin
        foreach Name in Names do
            if Name = EventName then
                Result += 1;
    end;

    procedure Total(): Integer
    begin
        exit(Names.Count());
    end;

    /// <summary>The position of the nth occurrence of the event.</summary>
    local procedure IndexOf(EventName: Text; Occurrence: Integer): Integer
    var
        Index: Integer;
        Found: Integer;
    begin
        for Index := 1 to Names.Count() do
            if Names.Get(Index) = EventName then begin
                Found += 1;
                if Found = Occurrence then
                    exit(Index);
            end;
        Error('The event %1 did not arrive %2 time(s).', EventName, Occurrence);
    end;

    procedure ValuesOf(EventName: Text; Occurrence: Integer) Result: JsonObject
    begin
        Result.ReadFrom(ValueTexts.Get(IndexOf(EventName, Occurrence)));
    end;

    procedure DocumentNoOf(EventName: Text; Occurrence: Integer): Code[20]
    begin
        exit(DocumentNos.Get(IndexOf(EventName, Occurrence)));
    end;

    procedure LineCountOf(EventName: Text; Occurrence: Integer): Integer
    begin
        exit(LineCounts.Get(IndexOf(EventName, Occurrence)));
    end;

    procedure AmountOf(EventName: Text; Occurrence: Integer): Decimal
    begin
        exit(Amounts.Get(IndexOf(EventName, Occurrence)));
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Bifrost Events ori", OnBifrostEvent, '', false, false)]
    local procedure Observe(EventType: Enum "Bifrost Event Type ori"; MainRecord: RecordRef; Values: JsonObject; var Handled: Boolean)
    var
        SalesHeader: Record "Sales Header";
        SalesLine: Record "Sales Line";
        PaymentTerms: Record "Payment Terms";
        ValuesText: Text;
        DocumentNo: Code[20];
        LineCount: Integer;
        Amount: Decimal;
    begin
        if MainRecord.Number() = Database::"Sales Header" then begin
            MainRecord.SetTable(SalesHeader);
            DocumentNo := SalesHeader."No.";
            SalesLine.SetRange("Document Type", SalesHeader."Document Type");
            SalesLine.SetRange("Document No.", SalesHeader."No.");
            SalesLine.SetFilter(Quantity, '<>0');
            LineCount := SalesLine.Count();
            SalesHeader.CalcFields(Amount);
            Amount := SalesHeader.Amount;
        end;
        Values.WriteTo(ValuesText);
        Names.Add(EventType.Names().Get(EventType.Ordinals().IndexOf(EventType.AsInteger())));
        ValueTexts.Add(ValuesText);
        DocumentNos.Add(DocumentNo);
        LineCounts.Add(LineCount);
        Amounts.Add(Amount);
        Handled := true;
        if not Fails then
            exit;
        if MarkerCode <> '' then begin
            PaymentTerms.Init();
            PaymentTerms.Code := MarkerCode;
            PaymentTerms.Insert(false);
        end;
        Error('The listener failed.');
    end;
}
