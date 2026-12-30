---
title: Setja upp Bifröst áskriftareikningagerð
---

Opnaðu **Leiðsögn um uppsetningu** og veldu **Setja upp Bifröst áskriftareikningagerð**. Leiðsögnin kynnir áskriftarsamninga og línur, reikningagerð, notkun, verðuppfærslur, endurnýjanir, frestanir, greiningu og flutning. Hún notar heimildir innskráðs notanda.

1. Veldu **Sýna aðgerðir** til að opna lista yfir uppsettar skilaboðategundir Bifröst. **Skjölun** opnar skjölun áskriftareikningagerðar.
2. Farðu yfir aðgang. `BIFROST SubBil ori` leyfir aðgerðir innan núverandi aðgangs notandans að viðskiptagögnum. Úthlutaðu `BIFROST SubPost ori` sérstaklega fyrir bókun: að bóka reikningsskjöl, stofna reikningsskjöl með bókun og losa frestanir. Notendur þurfa einnig viðeigandi heimildir Foundation. **Opna notendur** og **Opna heimildasamstæður** opna stöðluðu síðurnar; leiðsögnin úthlutar engum heimildum.

   `BIFROST Read ori` veitir ekki heimild til að keyra skilaboðategundirnar sem breyta gögnum, en lokar ekki heldur á þær. Notandi sem hefur einnig heimildasamstæðu sem veitir keyrsluheimild á allar kóðaeiningar (D365-samstæður Microsoft, til dæmis `D365 BUS FULL ACCESS`, eða `BIFROST API ori`) getur keyrt þær á gögnum sem hann hefur heimild til að breyta í Business Central. Bókun með `Subscription.Billing.PostDocuments`, `Subscription.Billing.CreateDocuments` með `postDocuments` = true og `Subscription.Deferral.Release` krefst áfram `BIFROST SubPost ori`.

   Til að loka á notanda bætir kerfisstjóri skilaboðategundunum við **Óvirkar skilaboðategundir** í Bifröst-hópi notandans. Notandi án hóps fylgir sjálfgefna hópnum. Hópur notandans erfir ekki lista sjálfgefna hópsins yfir óvirkar skilaboðategundir og því þarf einnig að bæta þeim við þann hóp.
3. Farðu yfir samantektina og veldu **Ljúka** til að merkja uppsetningunni lokið. Ef leiðsögninni er lokað fyrr helst fyrri lokastaða óbreytt. Hægt er að keyra hana aftur síðar. Áskriftareikningagerð sendir engar HTTP-beiðnir út á við. Uppsetningarleiðsögn Foundation sýnir því **Ekki þörf** við forritið og það þarf enga HTTP-stillingu.

Aðgerðalistinn sýnir skilaboðategundir áskriftareikningagerðar í þessu fyrirtæki aðeins þegar **uppsetning áskriftarsamninga** hefur að minnsta kosti eina númeraröð: **Subscription Nos.** (Subscription Header No.), **Customer Subscription Contract Nos.** eða **Vendor Subscription Contract Nos.**. Uppsetningarfærsla sem verður til við uppsetningu, með þessum þremur auðum, sýnir ekki aðgerðirnar. Ef síðasta númeraröðin er hreinsuð hverfa þær við næsta kall, án þess að endurræsa Business Central. `Subscription.Billing.PostDocuments` krefst einnig heimildasamstæðunnar `BIFROST SubPost ori`.

Aðgerðalistinn sýnir uppsettar skilaboðategundir og lýsingar þeirra. Lestu hjálp skilaboðategundar áður en þú kallar á hana. Engin viðskiptaaðgerð er framkvæmd þegar listinn er opnaður.

## Atburðir fyrir verkferla

Þegar reikningakeyrslu viðskiptamannasamninga lýkur tilkynnir kerfið tvo atburði til þeirra sem hlusta í gegnum Bifröst Foundation, til dæmis Bifröst Orchestrator. Ekki skiptir máli hvernig keyrslan var ræst: af síðum Microsoft, af sjálfvirka verkinu eða með skilaboðategund. Ef enginn hlustar breytist ekkert.

| Atburður | Hvenær | Aðalfærsla | Gildi |
|---|---|---|---|
| Samningsreikningur stofnaður | Einu sinni fyrir hvern óbókaðan sölureikning eða kreditreikning sem keyrslan stofnaði | Sales Header | `contractNo` (autt þegar fleiri en einn samningur er á skjalinu), `contractNos`, `documentType` |
| Reikningagerð samninga lokið | Einu sinni fyrir hverja keyrslu sem stofnaði að minnsta kosti eitt söluskjal | engin | `invoices`, `creditMemos`, `documentNos` (mest 100), `documentNosTruncated`, `postDocuments` |

- Notaðu **Samningsreikningur stofnaður** til að vinna með eitt skjal, til dæmis með afmörkun á einn viðskiptamann í **Selt-til viðskiptamanni**. Notaðu **Reikningagerð samninga lokið** til að afgreiða alla keyrsluna í einu, svo keyrsla með hundruðum reikninga ræsi ekki hundruð verkferla.
- Keyrsla sem bókar skjölin tilkynnir ekki Samningsreikningur stofnaður. Hún tilkynnir Reikningagerð samninga lokið einu sinni, fyrir bókunina, með `postDocuments` = true. Atburðurinn segir að skjöl hafi verið stofnuð, ekki að þau hafi verið bókuð: þegar verkferill hefst getur skjal verið óbókað, í bókun eða bókað. Leitaðu fyrst að söluskjalinu og síðan að bókaða skjalinu eftir **Fyrirframúthlutuðu nr.**
- Forskoðun, keyrsla sem stofnar ekkert, keyrsla sem mistekst á meðan hún stofnar skjöl og reikningakeyrsla lánardrottnasamninga tilkynna engan atburð. Skjöl sem slík misheppnuð keyrsla skildi eftir eru ekki tilkynnt síðar.
- Hlustandi sem bilar stöðvar ekki keyrsluna þegar engin gagnagrunnsfærsla er opin við tilkynninguna, sem á við um keyrslu án bókunar í Business Central 28.4 og nýrri. Í keyrslu sem bókar, og í 28.2 og 28.3, fær notandinn villuna og keyrslan er afturkölluð, svo hlustandi þarf sjálfur að grípa sínar villur.
