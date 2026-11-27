# Sessivex EA 2.1 — ghid scurt

[English](Short_Guide_EN_v2_1.md)

Robotul testează o ipoteză contrarian: la ora aleasă, deschide contra deplasării nete a prețului de la începutul sesiunii, apoi încearcă să închidă după o durată fixă. Nu așteaptă confirmarea unei inversări.

## Ce analizează înainte de intrare

Reperul este **Open-ul unei bare M1**, prețul de deschidere al minutului. Nu este High, Low, Close sau o medie. Prin ReferenceMode alegi:

- **BROKER_SESSION_OPEN**: prima bară M1 disponibilă în ziua serverului, până la intrare. Dacă instrumentul se redeschide la 01:00, se folosește Open-ul de la 01:00. Piața închisă de la miezul nopții nu generează un reper fictiv.
- **NEW_YORK_OPEN**: prima bară M1 de la 09:30 New York, convertită pentru data respectivă, în limita MaxReferenceDelaySeconds, implicit 300 secunde. Dacă intrarea precede reperul sau lipsesc datele valide, intrarea este omisă.

La intrare compară Bid-ul curent cu acest Open:

| Exemplu: reper 25.000 | Decizie |
| --- | --- |
| Bid 25.200 | SELL |
| Bid 24.800 | BUY |
| Bid 25.000 | SKIP |

Nu analizează traseul dintre cele două prețuri, maximele/minimele zilei, culoarea primei bare, indicatori, volum sau confirmări. Orice diferență strict pozitivă/negativă poate genera semnal. Timeframe-ul graficului nu schimbă reperul M1. Istoricul incomplet poate muta prima bară disponibilă: verifică datele.

## Ora, durata și lotul

EntryHour, EntryMinute și EntrySecond sunt **ora serverului brokerului**. Implicit 22:49:00; se acceptă primul tick din fereastra MaxEntryDelaySeconds, implicit 30 secunde. O intrare ratată nu se recuperează ulterior. Există maximum o trimitere/zi/simbol/magic; respingerea sau rezultatul incert consumă încercarea zilei.

HoldSeconds se măsoară de la primul fill real. Implicit 720 secunde: fill la 22:49:03 → termen 23:01:03. Setul tău USTEC copiat pentru 2.1 are **420 secunde**, deci șapte minute, și vineri dezactivat; încărcarea setului înlocuiește valorile implicite. Închiderea are retry la minimum CloseRetrySeconds, implicit cinci secunde. Conexiunea, piața și execuția pot întârzia ieșirea.

VolumeMode permite **FIXED_LOTS**, exact FixedLots, sau **BALANCE_SCALED**, balanță / 1000 × LotsPer1000Balance, rotunjit în jos la pasul brokerului. La rată 1.0: balanță 1000 → 1 lot; 2000 → 2 loturi; 500 → 0.50 loturi, dacă simbolul permite. Se folosește balanța, nu equity. Volumul invalid sau marja insuficientă produc SKIP; nu se forțează minimul și nu se micșorează lotul ca să încapă în marjă.

**1.0 nu înseamnă risc de 1%.** Nu există Stop Loss, Take Profit sau pierdere maximă definită.

## Panoul Compact

Panoul este în engleză. **NEW YORK TIME** arată ora NY cu EST/EDT. **ATTACHED SINCE** arată începutul urmăririi acestei identități cont/server/simbol/magic, în ora brokerului. Data și totalurile sunt păstrate după restart/reatașare; schimbarea magic-ului sau simbolului începe o altă evidență.

**TOTAL PROFIT** adună rezultatele nete pozitive ale pozițiilor complet închise ale acestei instanțe. **TOTAL LOSS** adună modulul rezultatelor nete negative. Profitul nu se scade din loss. Exemplu: +100, -40, +20 → profit 120, loss 40. Fiecare rezultat include costurile de intrare/ieșire, comisioanele, swapul și fee-urile asociate poziției.

**Închiderile făcute de tine manual sunt incluse**, inclusiv când dealul de ieșire are magic zero sau alt comentariu. Contează originea poziției. O închidere parțială intră în totaluri abia după închiderea integrală. Profitul flotant nu este inclus. `--` indică istoric indisponibil, nu profit zero confirmat.

## Butoanele de închidere

CLOSEALLUS30, CLOSEALLUS100, CLOSEALLUS500 și CLOSEALLUS2000 solicită închiderea pozițiilor Sessivex din grupa respectivă. US100 include USTEC. **CLOSEALLINDEXORDERS** acoperă toate cele patru grupe recunoscute.

Butoanele includ toate instanțele Sessivex 2.1 recunoscute pe cont, cu magic-uri și comentarii diferite. Nu includ poziții manuale sau ale altor roboți și nu anulează ordine în așteptare. Nu dezactivează intrările programate: o instanță care încă nu a tranzacționat azi poate intra mai târziu la ora sa.

Cererile sunt trimise imediat când tranzacționarea este disponibilă. La deconectare, respingere sau închidere parțială, rămân în coadă pentru retry, inclusiv după restart. Închiderea nu este garantată instantaneu. Verifică statusul și Experts Journal dacă poziția rămâne deschisă.

Ordinele noi primesc comentariul fix `SXEA:` plus primele 26 de caractere din TradeComment. Registrul intern reține dealul de origine. Pozițiile vechi 2.0 cu comentarii arbitrare nu sunt adoptate automat de butoanele familiei noi. Actualizează după închiderea lor.

## Utilizare și limite

TradeComment și MagicNumber sunt ultimele inputs. Folosește magic-uri distincte pentru instanțe diferite pe același simbol. Nu rula 2.0 și 2.1 simultan pe aceeași identitate. Nu partaja simbolul cu alte strategii în netting: adăugările străine/reversările blochează închiderea expunerii amestecate. Reducerile manuale sunt permise.

Graficul folosește bare, autoscroll, spațiu la dreapta și grilă oprită, fără săgeți de intrare/ieșire și fără niveluri de tranzacționare. Setările sunt fixate în cod. Panoul este singurul element grafic creat de 2.1.

Păstrează Algo Trading permis și terminalul activ pentru închideri. Un EA oprit nu execută cereri. Implicit, conversia serverului este DST SUA, UTC+2 iarna și UTC+3 vara; verifică serverul concret, mai ales când schimbi brokerul. Conversiile istorice sunt pentru 2007 încoace.

Testează întâi în Strategy Tester cu Every tick based on real ticks și Visual Mode, apoi pe demo. Verifică reperul și Bid-ul în jurnal, direcția, lotul și durata. Verifică separat totalurile panoului pe un grafic normal/demo. Testele funcționale nu demonstrează profitabilitatea. [Instalare și detalii tehnice](Specificatie_v2_1.md).

## Corecție aprobată — 18 noiembrie 2026

Versiunea rămâne **2.1**, conform aprobării utilizatorului. `ShowPanel=true/false` este în grupul `06 Panel`, înaintea ultimelor două inputs TradeComment și MagicNumber. Implicit este true.

Pe un grafic normal, true afișează panoul, false îl ascunde. Ascunderea nu resetează data de început sau totalurile: acestea sunt reconstruite din istoric când panoul este reactivat. Registrul familiei și cererile de închidere deja trimise rămân gestionate și cu panoul ascuns.

În orice backtest, inclusiv Visual Mode și forward, și în optimizare, panoul este **întotdeauna oprit**, indiferent de ShowPanel. Nu se creează obiecte, nu se calculează totaluri, nu se actualizează ceasul, nu se citesc butoane și nu se creează fișierele auxiliare .since/.owner/.close ale panoului. Nici paleta, grila sau celelalte opțiuni ale graficului nu sunt schimbate de EA în tester.

Diagnosticele suplimentare SIGNAL, VOLUME, VOLUME_MODE, ENTRY_RESULT, CLOSE, FILL, SKIP și bannerul de pornire nu sunt emise de producție în tester. CTrade păstrează numai erorile în backtest și dezactivează mesajele proprii în optimizare. Jurnalul nativ al motorului MT5 rămâne gestionat de platformă. Erorile de inițializare și avertismentele necesare în backtest sunt păstrate; avertismentele repetitive sunt limitate, iar în optimizare sunt suprimate.

Timerul de o secundă, verificarea istoricului pentru prima execuție, durata poziției, retry-ul, verificările de proprietate, lock-ul instanței și intenția zilnică persistentă rămân active: sunt necesare execuției corecte, nu debug. Nu este promisă o accelerare procentuală; rezultatul depinde de modelul testerului și de date.

Panoul se verifică pe un grafic normal/demo, nu în Strategy Tester. Pentru probele acestei corecții consultă `TESTS/PanelToggle/Rezultate.md`. Verificările și capturile din 17 noiembrie sunt istorice și descriu starea dinaintea corecției; nu reprezintă aspectul sau politica curentă în tester.
