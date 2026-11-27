# Reversal Time EA 2.0 Raport de validare MT5

Au fost executate patru teste în Visual Mode pe USTEC, server ICMarketsSC-MT5-2, cu model Every tick based on real ticks, depozit simulat 1000 USD, levier 1:100 și execuție fără întârziere artificială. Fiecare test acoperă două zile: 9 și 10 noiembrie 2026 pentru ora de iarnă, respectiv 6 și 7 iulie 2026 pentru ora de vară. În fiecare perioadă au fost testate ambele repere. Rapoartele HTML și jurnalele sunt în același dosar.

## Rezultate funcționale

Au trecut verificările automate pe jurnale pentru toate cele opt tranzacții: un singur ordin de intrare zilnic, reper din sesiunea așteptată, comparație contrarian corectă, intrare în fereastra 22:49 plus maximum 30 secunde, lot proporțional cu balanța și rotunjit în jos la pasul simbolului, închidere integrală după minimum 720 secunde. Nicio poziție nu a fost închisă forțat la sfârșitul testelor acceptate. Verificările reperului folosesc și o citire M1 independentă de funcția Reference a EA. Pentru ICM, 09:30 NY corespunde orei 16:30 a serverului în ambele perioade testate.

| Test | Zi server | Reper | Sens | Balanță USD | Lot | Durată efectivă secunde |
| --- | --- | --- | --- | --- | --- | --- |
| session_november | 2026-11-09 | 01:00:00 | SELL | 1000.00 | 1.00000000 | 720.865 |
| session_november | 2026-11-10 | 01:00:00 | BUY | 1102.00 | 1.10000000 | 720.817 |
| ny_november | 2026-11-09 | 16:30:00 | SELL | 1000.00 | 1.00000000 | 720.865 |
| ny_november | 2026-11-10 | 16:30:00 | SELL | 1102.00 | 1.10000000 | 720.817 |
| session_july | 2026-07-06 | 01:00:00 | SELL | 1000.00 | 1.00000000 | 720.871 |
| session_july | 2026-07-07 | 01:00:00 | BUY | 1078.00 | 1.00000000 | 720.826 |
| ny_july | 2026-07-06 | 16:30:00 | SELL | 1000.00 | 1.00000000 | 720.871 |
| ny_july | 2026-07-07 | 16:30:00 | BUY | 1078.00 | 1.00000000 | 720.826 |

## Aspectul graficului

Testele au rulat în fereastra Strategy Tester Visualization. Citirea proprietăților graficului confirmă CHART_BARS, autoscroll activ, shift activ și grid oprit. Pentru toate cele 16 markere de intrare/ieșire, API-ul graficului a confirmat existența obiectului și corespondența timpului, prețului, culorii și tipului săgeții cu dealul efectiv. Acestea sunt verificări ale obiectelor reale din grafic, nu numai ale parametrilor cererii.

Inspecția vizuală directă a imaginilor nu a putut fi finalizată: captura Windows a eșuat cu timeout. O încercare de export ChartScreenShot a returnat succes, fără să creeze PNG-uri, și a fost eliminată din wrapperul final. Graficele PNG care însoțesc rapoartele HTML sunt grafice statistice ale raportului și nu reprezintă capturi ale graficului cu bare și markere. Nu sunt prezentate drept dovadă a verificării vizuale.

## Eroarea descoperită și corecția verificată

O rulare inițială din ianuarie a arătat că GetTickCount64, fiind timp real, bloca temporar verificările de închidere ale zilelor ulterioare în simularea accelerată. ManageExits folosește acum timpul simulat în tester și ceasul monoton în live. Toate cele patru teste acceptate au fost executate după corecție și au închis corect pozițiile ambelor zile.

Rularea inițială nu este inclusă în rezultate: serverul raportează disponibilitatea tickurilor reale USTEC începând cu 23 martie 2026, iar ianuarie a folosit tickuri generate. Nici rezultatele versiunii dinaintea corecției nu sunt folosite ca validare a binarului final.

## Limite

Acestea sunt teste funcționale scurte, nu validare a profitabilității. Nu acoperă restartul cu poziție deschisă, respingeri, lipsa conexiunii, amestecarea pozițiilor în netting sau săptămânile schimbării DST. Scenariile respective rămân în checklist. Contul simulat și execuția fără latență nu reproduc toate condițiile live. Nu s-a atașat EA la un grafic live și nu s-au trimis ordine reale.

Pentru inspecția manuală a markerelor, rulează wrapperul Reversal_Visual_Check în Strategy Tester cu setul USTEC v2. Linia Aqua adăugată de wrapper indică reperul, iar markerele de intrare și ieșire provin din codul de producție.

## Reproducere

Configurațiile INI din acest dosar indică Visual 1 și Model 4. Wrapperul TESTS/Reversal_Visual_Check.mq5 include codul EA și refuză inițializarea în afara testerului. Scriptul TESTS/analyze_mt5.py verifică jurnalele salvate fără a folosi funcțiile de semnal sau volum ale EA. Testele numerice separate sunt în test_clock.ps1 și test_volume.ps1.

SHA256 sursă EA verificată: `c0447ea6d1909a32d6da0b9e2a3261c00874057bee2fa9682dfb36af82ebafae`.
