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
