# Sessivex EA 2.1 — specificație și instalare

## Schimbări aprobate

Panou Compact în engleză, cu ora New York și eticheta EST/EDT, TOTAL PROFIT, TOTAL LOSS, ATTACHED SINCE în ora serverului, simbol și magic, cinci butoane de închidere și stare operațională. Panoul folosește obiecte native MT5, fundal închis, profit verde, pierdere roșie și butoane roșii în două coloane; ultimul buton ocupă ambele coloane. Nu există alte desene de semnal sau reper.

Grila, istoricul grafic de tranzacționare și nivelurile pozițiilor sunt ascunse. La inițializare sunt eliminate numai săgețile vechi cu prefixul intern REV20_. Desenele utilizatorului cu alte nume sunt păstrate. Inputul ShowPanel controlează vizibilitatea pe grafice normale; TradeComment și MagicNumber rămân ultimele două. În tester panoul este întotdeauna oprit.

## Contabilizare

Totalurile se referă la această instanță: cont/server/simbol/magic. O altă instanță pe același simbol trebuie să aibă alt magic. Data de început este prima inițializare 2.1 a acestei identități, persistentă în `Terminal/Common/Files/Sessivex` împreună cu registrul familiei. Eliminarea și reatașarea EA sau restartul nu resetează totalurile. Un alt magic sau simbol are propriul început. Nu există reset în inputs.

Pozițiile proprii închise complet după începutul urmăririi sunt reconstruite din istoric. Se însumează profitul, comisioanele, swapul și fee-urile asociate identificatorului poziției, pentru toate fill-urile intrării și ieșirii. Rezultatul net pozitiv al fiecărei poziții se adaugă la TOTAL PROFIT. Modulul rezultatului negativ se adaugă la TOTAL LOSS. Zero nu modifică niciun total. De exemplu +100, -40, +20 înseamnă profit 120 și loss 40.

Închiderile manuale, mobile/web și cele trimise de altă instanță Sessivex sunt incluse: magic-ul dealului de ieșire nu trebuie să coincidă cu cel de intrare. Pozițiile parțial închise și cele încă deschise nu contribuie până la închiderea integrală. Nu se afișează profit flotant. Depunerile, retragerile și costurile agregate de broker fără identificator de poziție nu sunt atribuite artificial unei poziții.

Istoricul complet este necesar. La indisponibilitate totalurile arată `--` și starea indică problema; datele incomplete nu devin zero confirmat. Verificarea se repetă după evenimente de tranzacționare și periodic, la cinci secunde. Schimbările fusului orar care produc timestampuri ambigue nu afectează calculul orei NY live, care folosește UTC al calculatorului; în tester se folosește conversia istorică a serverului.

## Identificarea familiei și butoane

Ordinele noi primesc un prefix fix `SXEA:` urmat de cel mult primele 26 de caractere din TradeComment. Prefixul nu este un input și nu dispare când se schimbă comentariul personalizat. Se înregistrează persistent identificatorul poziției și dealul original de intrare. Registrul poate fi recuperat din dealul original după un restart sau un eveniment ratat. Identificarea nu depinde de comentariul curent al poziției sau de magic-ul instanței care apasă butonul. Prefixul este rezervat Sessivex; nu îl folosi la alt EA.

| Buton | Poziții eligibile |
| --- | --- |
| CLOSEALLUS30 | US30 și aliasuri, de exemplu DJ30/WS30 |
| CLOSEALLUS100 | US100 și aliasuri, inclusiv USTEC/NAS100 |
| CLOSEALLUS500 | US500/SP500/SPX500 |
| CLOSEALLUS2000 | US2000/RUS2000/US2K |
| CLOSEALLINDEXORDERS | Toate cele patru grupe recunoscute |

Se recunosc prefixe/sufixe de broker și, dacă numele este opac, descrierea simbolului. Nume ambigue sau indici necunoscuți sunt excluși. Nu sunt închise pozițiile manuale sau ale altor roboți. Nu sunt anulate ordine în așteptare. Acțiunea acoperă pozițiile existente la apăsare, fără să blocheze viitoarele intrări programate. Ea nu constituie un buton de oprire a strategiei.

Cererile sunt înregistrate înainte de trimitere și procesate imediat dacă există permisiuni. Respingerea, umplerea parțială sau deconectarea păstrează cererea pentru retry la minimum CloseRetrySeconds. Solicitările persistă după restart. Un lock per poziție serializează cererile instanțelor din același calculator. Se așteaptă finalizarea unui ordin activ asociat poziției înaintea unei noi cereri. Închiderea nu este atomică și nu este garantată instantaneu; starea și Experts Journal arată încercările. Un terminal trebuie să rămână activ cu cel puțin o instanță 2.1 pentru procesare.

Familia poate fi recunoscută și pe alt calculator prin prefixul intrării, dar cozile de închidere și blocajele sunt locale calculatorului. Nu administra aceeași poziție simultan din terminale/calculatoare independente. Nu împărți simbolul cu alte strategii în cont netting: adăugările străine sau reversările invalidează proprietatea și închiderea din panou este refuzată. Reducerile manuale sunt permise.

## Instalare

1. Păstrează sursa și binarul 2.0. Copiază cele patru fișiere sursă 2.1 și binarul în `MQL5/Experts/Sessivex_v2_1` din dosarul de date MT5. Pentru recompilare folosește MetaEditor F7 pe MQ5, cu cele trei MQH alături.
2. În Navigator folosește Refresh. Selectează `Sessivex_EA_v2_1` în Strategy Tester, simbolul exact al brokerului, M1, Every tick based on real ticks. Încarcă setul 2.1 pentru indexul dorit.
3. Verifică aspectul pe un grafic normal/demo: ora NY, începutul, cele cinci butoane și absența săgeților. În Visual Mode panoul rămâne oprit. Graficul trebuie să fie suficient de înalt pentru panou; dimensiunea de bază este 510 × 472 pixeli.
4. Pentru cont demo, actualizează după închiderea pozițiilor 2.0, păstrând identificarea dorită. Nu atașa wrapperul din TESTS la cont: el refuză rularea în afara testerului.

## Strategie păstrată

Reper M1 Open al primei bare disponibile în ziua serverului sau de la 09:30 NY; Bid peste reper → SELL, sub reper → BUY, egal → SKIP. Intrarea are oră/minut/secundă, fereastră limitată și maximum o trimitere/zi/simbol/magic. Ieșirea temporizată rămâne de la primul fill real. Lot fix sau balanță/1000 × rată, fără SL/TP și fără risc procentual limitat.

Prefixul intern REV20 al intenției zilnice și lock-ului este păstrat pentru continuitatea protecției împotriva reintrării. Nu modifica variabilele globale în timpul operării. Parametrii seturilor existente sunt păstrați în copii noi, nu înlocuiți cu valorile implicite din cod.

Referințe tehnice: [dealuri și costuri](https://www.mql5.com/en/docs/constants/tradingconstants/dealproperties), [istoricul identificatorului poziției](https://www.mql5.com/en/docs/trading/historyselectbyposition), [opțiuni de afișare ale graficului](https://www.mql5.com/en/docs/constants/chartconstants/enum_chart_property).

## Corecție aprobată — 18 noiembrie 2026

Versiunea rămâne **2.1**, conform aprobării utilizatorului. `ShowPanel=true/false` este în grupul `06 Panel`, înaintea ultimelor două inputs TradeComment și MagicNumber. Implicit este true.

Pe un grafic normal, true afișează panoul, false îl ascunde. Ascunderea nu resetează data de început sau totalurile: acestea sunt reconstruite din istoric când panoul este reactivat. Registrul familiei și cererile de închidere deja trimise rămân gestionate și cu panoul ascuns.

În orice backtest, inclusiv Visual Mode și forward, și în optimizare, panoul este **întotdeauna oprit**, indiferent de ShowPanel. Nu se creează obiecte, nu se calculează totaluri, nu se actualizează ceasul, nu se citesc butoane și nu se creează fișierele auxiliare .since/.owner/.close ale panoului. Nici paleta, grila sau celelalte opțiuni ale graficului nu sunt schimbate de EA în tester.

Diagnosticele suplimentare SIGNAL, VOLUME, VOLUME_MODE, ENTRY_RESULT, CLOSE, FILL, SKIP și bannerul de pornire nu sunt emise de producție în tester. CTrade păstrează numai erorile în backtest și dezactivează mesajele proprii în optimizare. Jurnalul nativ al motorului MT5 rămâne gestionat de platformă. Erorile de inițializare și avertismentele necesare în backtest sunt păstrate; avertismentele repetitive sunt limitate, iar în optimizare sunt suprimate.

Timerul de o secundă, verificarea istoricului pentru prima execuție, durata poziției, retry-ul, verificările de proprietate, lock-ul instanței și intenția zilnică persistentă rămân active: sunt necesare execuției corecte, nu debug. Nu este promisă o accelerare procentuală; rezultatul depinde de modelul testerului și de date.

Panoul se verifică pe un grafic normal/demo, nu în Strategy Tester. Pentru probele acestei corecții consultă `TESTS/PanelToggle/Rezultate.md`. Verificările și capturile din 17 noiembrie sunt istorice și descriu starea dinaintea corecției; nu reprezintă aspectul sau politica curentă în tester.
