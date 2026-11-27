# Sessivex EA 2.0 Specificație tehnică

Această specificație definește EA pentru testarea inversării mișcării unui instrument înaintea sfârșitului sesiunii. Semnalul compară Bid curent cu un reper M1. Documentul include deciziile utilizatorului care corectează sursele TXT: versiunea este 2.0, iar reperul implicit începe la redeschiderea pieței din ziua brokerului, nu la o cotă impusă la 00:00.

## Scopul strategiei

Autorul dorește să testeze dacă un instrument, inițial US100, inversează spre finalul sesiunii mișcarea anterioară a zilei. Sunt configurabile ora intrării, reperul, durata în secunde și zilele de tranzacționare. Strategia rămâne transparentă: fără indicatori, SL, TP sau calcul procentual al riscului. Un backtest favorabil nu demonstrează existența unui avantaj statistic.

## Semnalul și reperele

Există un singur semnal contrarian. Dacă Bid curent este mai mare decât reperul, se trimite SELL. Dacă este mai mic, se trimite BUY. Egalitatea produce SKIP. Simbolul este întotdeauna `_Symbol`, indiferent de timeframe-ul graficului.

### Redeschiderea sesiunii brokerului

`BROKER_SESSION_OPEN=0` este reperul implicit. Se ia open-ul primei bare M1 disponibile din ziua calendaristică a serverului, între 00:00 și momentul semnalului inclusiv. Miezul nopții este numai limita zilei de căutare; nu este considerat începutul efectiv al tranzacționării.

Dacă instrumentul se redeschide la 01:00, bara de la 01:00 este reperul. Dacă tranzacționează continuu și are o bară la 00:00, se folosește acea bară. Nu se folosește o bară din ziua precedentă. Dacă nu există date M1 în ziua curentă până la intrare, se face SKIP.

Nu se aplică un prag de 300 secunde față de 00:00. Intervalele în care piața este închisă nu invalidează reperul. Prima bară disponibilă poate fi afectată de lipsuri în istoric; datele M1 singure nu permit separarea sigură a unei pauze de piață de lipsa barelor. Programul săptămânal curent al simbolului nu este aplicat retroactiv ca presupus calendar istoric.

### Deschiderea New York

`NEW_YORK_OPEN=1` folosește 09:30 America/New_York în data sesiunii corespunzătoare intrării programate. Ora se convertește întâi în UTC și apoi în ora istorică a brokerului. Se folosește prima bară M1 la sau după deschidere, în cel mult `MaxReferenceDelaySeconds`, disponibilă până la semnal. Nu se folosește o bară anterioară deschiderii sau o sesiune care aparține altei zile a serverului.

Intrarea programată înainte de deschiderea NY produce SKIP chiar dacă fereastra de întârziere ar ajunge ulterior după deschidere. Lipsa barelor din fereastra reperului produce SKIP. Nu se folosește o bară viitoare.

## Fusul orar istoric

`BrokerDSTRule` selectează una dintre trei reguli:

- `BROKER_DST_FIXED=0`: se folosește `BrokerUTCOffsetWinter` tot anul.
- `BROKER_DST_US=1`: trecerea la vară în a doua duminică din martie la 07:00 UTC și revenirea în prima duminică din noiembrie la 06:00 UTC.
- `BROKER_DST_EU=2`: schimbări în ultima duminică din martie și octombrie, la 01:00 UTC.

Offseturile reprezintă ore întregi față de UTC. Implicit sunt +2 iarna și +3 vara, după calendarul SUA. Configurația nu se detectează din numele brokerului și nu se estimează din offsetul prezent. Regula trebuie validată pe serverul și perioada istorică testate. Modificările istorice ale politicii unui broker nu sunt detectate automat; separă testele pe perioade cu aceeași politică.

Sunt acceptate intrări din anul 2007 încoace. Datele anterioare produc SKIP deoarece regulile SUA anterioare nu sunt implementate. Conversia unui timestamp de server ambiguu sau inexistent la o schimbare DST invalidează reperul NY. Pentru ieșiri, ambiguitatea unei ore repetate este tratată conservator, astfel încât să nu se închidă înaintea duratei minime; poate rezulta o întârziere suplimentară cu diferența dintre offseturi.

## Parametrii de intrare

### Intrare și ieșire

- `EntryHour=22`: ora serverului, de la 0 la 23.
- `EntryMinute=49`: minutul, de la 0 la 59.
- `EntrySecond=0`: secunda, de la 0 la 59, optimizabilă separat. Ora programată este EntryHour:EntryMinute:EntrySecond.
- `HoldSeconds=720`: durată strict pozitivă de la primul fill real. Valorile setului v1 indică 22:49 până la 23:01, adică 12 minute, confirmate de utilizator. Nu se închide la o oră fixă: întârzierea fillului mută termenul.
- `ReferenceMode=BROKER_SESSION_OPEN`: reper selectabil și optimizabil 0 sau 1.
- `MaxEntryDelaySeconds=30`: întârzierea maximă acceptată a tickului de intrare, de la 0 la 86399 secunde. Fereastra efectivă se limitează la ziua serverului.
- `MaxReferenceDelaySeconds=300`: întârzierea maximă a barei față de 09:30 New York, de la 0 la 86399 secunde. Nu limitează pauza de dinaintea redeschiderii sesiunii brokerului.

### Volum

`VolumeMode` selectează `FIXED_LOTS=0` sau `BALANCE_SCALED=1`, implicit BALANCE_SCALED. În modul FIXED_LOTS se folosește exact `FixedLots=0.10`; valoarea trebuie să respecte limitele și pasul simbolului și nu este rotunjită automat. Balanța nu schimbă lotul fix.

În modul BALANCE_SCALED, `LotsPer1000Balance=1.0` calculează înaintea fiecărei intrări lotul brut ca ACCOUNT_BALANCE / 1000 × LotsPer1000Balance, în moneda contului. Nu se folosește equity. Lotul crește și scade proporțional cu balanța, inclusiv după depuneri sau retrageri. Parametrul de volum inactiv nu afectează calculul sau validarea parametrilor modului selectat.

Volumul scalat este rotunjit în jos la pasul simbolului, fără ridicare la minim sau limitare forțată la maxim. În ambele moduri, un rezultat zero, sub minim ori peste maxim produce SKIP. Marja insuficientă produce SKIP; EA nu micșorează suplimentar lotul pentru a încăpea în marjă. Parametrul de volum al modului selectat trebuie să fie finit și strict pozitiv.

Exemple pentru rată 1 și pas 0.01: balanță 1000 produce 1 lot; 2000 produce 2; 500 produce 0.50; 1234 produce 1.23. Acestea sunt exemple de calcul, nu recomandări de expunere. Fără SL nu există o pierdere maximă definită, deci această formulă nu reprezintă un risc procentual pe tranzacție. Cerința ulterioară a utilizatorului înlocuiește restricția inițială de lot fix.

### Fusul orar al brokerului

- `BrokerDSTRule=BROKER_DST_US`.
- `BrokerUTCOffsetWinter=2` și `BrokerUTCOffsetSummer=3`, fiecare între -12 și +14 ore întregi.

### Execuție

- `DeviationPoints=30`: abaterea solicitată în punctele simbolului; comportamentul depinde de modul de execuție al brokerului.
- `CloseRetrySeconds=5`: interval minim pozitiv între cereri de închidere, măsurat prin ceas monoton în live și prin timpul simulat în Strategy Tester. Timpul real al calculatorului nu trebuie să blocheze închiderile zilelor ulterioare într-un backtest accelerat.

### Zilele de tranzacționare

Fiecare boolean este optimizabil separat: `TradeMonday=true`, `TradeTuesday=true`, `TradeWednesday=true`, `TradeThursday=true`, `TradeFriday=true`, `TradeSaturday=false`, `TradeSunday=false`.

Ziua se stabilește după data serverului la intrarea programată. Restricția de zi nu afectează ieșirile. O poziție care trece în ziua următoare continuă să fie gestionată.

### Identificarea tranzacțiilor

Acesta este ultimul grup de inputs, după zilele de tranzacționare, conform cerinței ulterioare a utilizatorului. Ordinea finală este `TradeComment="Sessivex EA"`, apoi `MagicNumber=231150`. Comentariul poate fi limitat sau modificat de broker. MagicNumber trebuie să fie nenul și unic pentru această strategie pe simbol.

## Execuția intrării

Intrarea se evaluează numai în OnTick, pe primul tick disponibil în fereastra inclusivă de intrare. OnTimer nu deschide ordine din cotații vechi. EnableTrading este fixat la true în cod, fără input în interfață. Se verifică ziua, istoricul intrărilor, starea persistentă, pozițiile și ordinele active, permisiunile de tranzacționare, volumul, direcția permisă a simbolului, politica de filling și marja disponibilă.

Lipsa unei condiții necesare încheie evaluarea zilei cu SKIP în instanța curentă. Nu se urmărește recuperarea unei intrări ratate după fereastră. Înaintea trimiterii se verifică din nou timpul serverului, deoarece citirea istoricului poate dura.

Se persistă intenția zilnică înaintea trimiterii ordinului și se solicită salvarea pe disc. Există cel mult o trimitere de intrare pe zi, chiar dacă ordinul este respins sau rezultatul rămâne incert. Această regulă este mai conservatoare decât maximum o tranzacție executată pe zi și previne retrimiterea după timeout sau restart. Un fill parțial nu este completat printr-o nouă cerere de intrare.

Rezultatele DONE, DONE_PARTIAL și PLACED sunt diferențiate de respingeri. PLACED reprezintă acceptarea ordinului, nu confirmarea execuției. Confirmarea efectivă este dealul. O cerere trimisă în fereastră poate fi executată ulterior de server; EA nu poate garanta ora fillului.

Nu se setează SL sau TP. Nu există filtru explicit de spread. Nivelul spreadului, comisioanele și swapul trebuie evaluate în tester și demo.

## Ieșiri și recuperare după restart

Atât OnTick, cât și timerul de o secundă gestionează ieșirile. Pentru fiecare poziție proprie, istoricul identificat prin POSITION_IDENTIFIER furnizează primul DEAL_TIME_MSC de intrare. Durata nu se calculează de la trimiterea cererii sau de la pornirea EA.

Se încearcă închiderea când durata minimă a trecut. Precizia ceasului serverului utilizat este de o secundă, deci termenul cu fracțiune de secundă este rotunjit în sus. Respingerea sau execuția parțială păstrează gestionarea activă, cu retry la intervalul configurat. Un ordin propriu încă activ blochează cereri concurente de închidere până la rezolvarea sa.

Închiderea poate întârzia dacă piața este închisă, nu există conexiune sau lichiditate, permisiunile lipsesc ori serverul respinge cererea. TimeTradeServer este un ceas estimat de terminal și depinde de ceasul calculatorului; acesta trebuie menținut sincronizat. În tester, timpul este simulat.

După restart se recuperează ora intrării din istoric. Configurația curentă HoldSeconds și configurația de fus orar se aplică și pozițiilor recuperate; păstrează-le neschimbate până când pozițiile se închid. Nu există promisiunea unei închideri în timp ce EA sau terminalul sunt oprite.

## Izolarea pozițiilor

În hedging se lucrează pe ticket, numai pentru simbolul și magic-ul proprii. Pozițiile străine nu sunt închise. O poziție sau un ordin propriu activ blochează o nouă intrare.

În netting, orice poziție sau ordin activ pe simbol blochează intrarea. Înaintea închiderii unei poziții proprii se verifică istoricul dealurilor pentru participare cu alt magic. Dacă expunerea este amestecată, EA refuză închiderea automată și jurnalizează necesitatea intervenției manuale. Exclusivitatea simbolului între strategii trebuie păstrată; EA nu poate împiedica alte programe să trimită ordine după verificările sale.

Un fișier deschis exclusiv în sandbox-ul terminalului blochează o a doua instanță cu aceeași combinație cont, server, simbol și magic. Intenția zilnică este păstrată într-o variabilă globală cu prefixul REV20. Protecția nu coordonează terminale diferite; folosește aceeași identitate într-un singur terminal.

## Aspect și jurnalizare

Paleta graficului: background Black; foreground White; bar up Lime; bar down Red; bull candle Black; bear candle White; line Lime; volume LimeGreen; bid LightSlateGray; ask Red; grid LightSlateGray. Culorile nu sunt restaurate automat la eliminarea EA.

Setările fixate în cod sunt EnableTrading true, ApplyChartColors true, ShowTradeMarkers true, ApplyChartSettings true, ChartMode CHART_BARS, ChartAutoScroll true, ChartShift true și ShowGrid false. Aceste opt constante și fostul grup Display and trading nu apar în inputs. Afișarea se aplică la inițializare: bare, derulare automată, spațiu la dreapta și grilă oprită. Culoarea grid rămâne definită pentru cazul în care utilizatorul îl activează ulterior din grafic. Setările se aplică numai graficului curent și nu se restaurează la eliminarea EA. Butoanele de zoom și aranjare a ferestrelor nu sunt convertite în parametri ai strategiei.

Intrările BUY sunt marcate Lime, SELL Red, iar ieșirile proprii Gold. Markerul este ancorat în timpul și prețul dealului. Nu se reconstruiesc automat toate markerele istorice după atașare; obiectele deja create rămân pe grafic.

Jurnalul înregistrează simbolul, reperul și modul, prețul, Bid, direcția, lotul, balanța și moneda contului, rata de scalare, pasul de volum, ora programată, timpul efectiv în milisecunde al dealului, motivul SKIP, retcode și încercările de închidere cu întârzierea lor. Avertismentele repetitive sunt limitate la aproximativ unul pe minut de timp de server.

## Validare

Compilarea, calculele temporale și testarea de execuție sunt verificări separate. Folosește Every tick based on real ticks și Visual Mode pentru a verifica alegerea reperului, direcția, fillurile și ieșirile. Testează perioadele în care SUA și Europa schimbă ora la date diferite, sărbători, lipsuri de istoric, restart, respingeri și conturi netting sau hedging.

Checklistul și starea verificărilor sunt păstrate în TESTS/Checklist_v2_0.md. Exportul CSV cu MFE/MAE este opțional și nu face parte din implementarea 2.0.

## Risc

Fără SL/TP și fără dimensionare de risc, pierderile pot depăși mult nivelurile așteptate. Durata țintă în secunde nu limitează pierderea și nu garantează posibilitatea închiderii. Testele inițiale trebuie făcute în tester și demo. Profitabilitatea nu este demonstrată prin această implementare.
