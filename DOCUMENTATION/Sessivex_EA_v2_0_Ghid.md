# Sessivex EA 2.0 Ghid de utilizare

Acest ghid explică instalarea și verificarea EA înaintea oricărei utilizări pe un cont real. Robotul testează dacă prețul inversează mișcarea măsurată de la redeschiderea sesiunii brokerului sau de la deschiderea New York. Lotul poate fi fix sau proporțional cu balanța, fără SL/TP.

## Alegerea reperului

BROKER_SESSION_OPEN folosește open-ul primei bare M1 disponibile în ziua brokerului. Pentru un instrument care se redeschide la 01:00, măsurarea începe la 01:00. Nu se compară cu ultimul preț din ziua precedentă și nu se cere o bară la 00:00.

NEW_YORK_OPEN folosește prima bară M1 disponibilă la sau după 09:30 New York. Implicit se acceptă o întârziere a barei de maximum 300 secunde. Dacă intrarea este programată înainte de NY open sau lipsesc datele corecte, ziua este omisă.

În ambele variante, Bid mai mare decât reperul înseamnă SELL; Bid mai mic înseamnă BUY. Bid egal înseamnă SKIP. Timeframe-ul graficului nu schimbă măsurarea M1.

## Instalare

1. Deschide MT5 și alege File > Open Data Folder.
2. În MQL5 > Experts creează un folder Sessivex.
3. Copiază Sessivex_EA_v2_0.mq5 și Sessivex_Clock.mqh împreună în acel folder.
4. Deschide fișierul mq5 în MetaEditor și apasă F7. Rezultatul necesar este zero erori; verifică și avertismentele. Alternativ poți folosi binarul ex5 livrat.
5. În MT5 reîmprospătează Navigator > Expert Advisors.
6. Selectează în Strategy Tester simbolul exact al brokerului, de exemplu USTEC sau US100, fără a presupune că toate denumirile sunt identice.

Nu atașa aceeași identitate simbol/magic în mai multe terminale. Pe netting, rezervă simbolul exclusiv pentru această strategie.

## Configurație inițială

Setările de bază sunt EntryHour 22, EntryMinute 49, EntrySecond 0, HoldSeconds 720, VolumeMode BALANCE_SCALED, LotsPer1000Balance 1.0, ReferenceMode BROKER_SESSION_OPEN și intrări de luni până vineri. EntrySecond permite alegerea separată a secundei între 0 și 59. Ora intrării este întotdeauna ora serverului, nu ora calculatorului sau a României. Setul compatibil este SETS/USTEC/Sessivex_v2_0_USTEC_2249_Hold720_Balance.set; încarcă-l din Inputs > Load. Setul v1 original conține alte nume de inputs și nu este compatibil direct.

HoldSeconds 720 înseamnă minimum 12 minute de la primul fill, nu de la apăsarea unui buton sau ora programată. O intrare la 22:49:02.500 ajunge la termen la 23:01:02.500; verificarea cu ceas de o secundă va putea încerca închiderea de la 23:01:03.

MaxEntryDelaySeconds 30 acceptă un tick până la 22:49:30 inclusiv. Un prim tick la 22:49:31 nu mai permite intrarea în acea zi. Ordinele respinse sau cu rezultat incert nu sunt retrimise în aceeași zi.

LotsPer1000Balance 1.0 înseamnă 1 lot la balanță 1000, 2 la 2000 și 0.50 la 500, înaintea constrângerilor simbolului. Se folosește moneda contului. Lotul este rotunjit în jos la pasul brokerului; rezultatele sub minim, peste maxim sau fără marjă suficientă produc SKIP. Balanța se citește înaintea fiecărei intrări. Această scalare nu limitează pierderea unei tranzacții.

Pentru volum constant, alege VolumeMode FIXED_LOTS și setează FixedLots (implicit 0.10). Valoarea trebuie să respecte exact pasul simbolului și nu este modificată automat. În modul BALANCE_SCALED, FixedLots nu este utilizat; în FIXED_LOTS, LotsPer1000Balance nu este utilizat. Alegerea unui mod nu schimbă semnalul sau durata poziției.

TradeComment și MagicNumber se află la sfârșitul întregii liste de inputs, după zile. Nu schimba MagicNumber cât timp există poziții deschise pe care EA trebuie să le gestioneze.

## Configurarea fusului orar

Implicit este BROKER_DST_US cu offseturi +2 și +3. Informațiile publicate de IC Markets și Tickmill susțin această configurație, dar ea trebuie verificată pe serverul concret. Pentru MEX Atlantic sau Infinox nu presupune regula numai din numele brokerului.

1. Verifică în MT5 ora serverului și programul simbolului din Market Watch > Specification.
2. Pentru reperul NY, verifică pe grafic unde apare bara corespunzătoare orei 09:30 New York în ianuarie, iulie și în săptămânile diferenței DST SUA versus Europa.
3. Dacă serverul urmărește DST SUA cu +2 și +3, NY open ar trebui să corespundă orei 16:30 a serverului. Un server care schimbă după calendarul european poate afișa 15:30 în săptămânile de decalaj.
4. Dacă există discrepanțe, verifică anunțurile brokerului înainte să alegi BROKER_DST_EU sau BROKER_DST_FIXED. Nu modifica offseturile ca să îmbunătățești artificial un backtest.
5. Nu testa date anterioare anului 2007. Dacă brokerul și-a schimbat politica în perioada testată, separă perioadele și configurează-le distinct.

DST înseamnă schimbarea sezonieră a orei. Afectează conversia NY și durata reală peste o schimbare de offset; nu mută manual prima bară a sesiunii brokerului, care vine direct din istoricul M1.

## Testul vizual

1. Alege Every tick based on real ticks și activează Visual Mode.
2. Începe cu câteva zile și un cont de tester cu marjă suficientă. Verifică lotul calculat din balanța simulată și rata LotsPer1000Balance.
3. Pentru BROKER_SESSION_OPEN identifică prima bară M1 din zi. Verifică în jurnal că reference_time și reference corespund barei.
4. Pentru NEW_YORK_OPEN verifică întâi conversia datei și a orei; apoi confirmă prima bară din fereastra de cinci minute.
5. Compară Bid din linia SIGNAL cu reperul. Confirmă sensul BUY sau SELL.
6. Compară FILL time_msc cu încercarea CLOSE. O cerere acceptată nu înseamnă neapărat că poziția s-a închis integral; verifică dealurile și volumul rămas.
7. Dezactivează o zi și confirmă SKIP. Testează o poziție care trece peste miezul nopții: ieșirea trebuie gestionată chiar dacă noua zi este dezactivată.
8. Rulează separat scenariile de restart, respingere și netting din checklist. Salvează rapoartele și jurnalul testerului.

Markerele sunt săgeți Lime pentru intrări BUY, Red pentru SELL și semne Gold pentru ieșirile proprii. Lipsa markerelor în optimizare fără mod vizual nu demonstrează lipsa tranzacțiilor; consultă raportul testerului.

La atașare, EA aplică afișarea fixată în cod: bare, derulare automată, spațiu la dreapta și grilă oprită, împreună cu paleta și markerele. Fostele opțiuni din grupul Display and trading nu mai apar în inputs.

## Optimizare

Optimizează separat reperul, ora, minutul și secunda intrării, durata și cele șapte zile. Pentru comparații cu lot constant selectează FIXED_LOTS și păstrează FixedLots identic. Pentru comparații cu scalare, păstrează aceeași rată LotsPer1000Balance și același depozit inițial. Deoarece balanța evoluează diferit, loturile ulterioare pot fi diferite; rezultatele includ efectul compunerii și nu izolează numai calitatea semnalului.

Compară pe ani, pe brokeri și pe perioade care nu au fost folosite pentru alegerea parametrilor. Include spreadul, comisioanele și swapul. Evită alegerea unei singure combinații profitabile din multe variante fără verificare pe date nefolosite. Un rezultat bun nu dovedește persistența avantajului.

## Operare și diagnostic

SKIP pentru fereastră expirată înseamnă că nu s-a primit la timp tickul necesar sau că pregătirea ordinului a depășit fereastra. SKIP pentru reper NY înseamnă lipsă de date în interval, intrare prea devreme ori o configurație temporală invalidă.

În modul sesiunii, verifică dacă prima bară a zilei este plauzibilă. Dacă lipsesc ore din istoric, EA poate interpreta prima bară rămasă ca începutul sesiunii. Acest lucru nu poate fi confirmat automat doar din M1.

EnableTrading este fixat la true în cod. Algo Trading oprit la nivel de terminal împiedică și închiderile. EA trebuie să rămână activ și conectat pentru a trimite ordine. După restart păstrează același magic, aceeași durată și aceeași configurație temporală.

Un avertisment de poziție netting amestecată necesită verificare manuală; EA nu va lichida automat expunerea care conține dealuri străine. Un ordin propriu încă activ blochează cereri concurente până când serverul îi stabilește starea.

## Testele de recuperare

Raportul TESTS/MT5/Recovery/Raport_recuperare.md consemnează nouă scenarii controlate pe USTEC, toate trecute. Reinițializarea păstrează poziția și istoricul, dar șterge memoria EA. Respingerea cu volum invalid este produsă de motorul testerului. Conexiunea indisponibilă, eroarea la trimitere și istoricul indisponibil sunt injectate de wrapper. Nu sunt defecte introduse în robotul de producție și nu întrerup contul conectat.

Proba fizică rămâne separată: într-un terminal cu cont demo, notează ticketul și ora fillului, închide complet terminalul înainte de termen, apoi redeschide-l după termen cu aceleași setări și verifică închiderea poziției recuperate. Pentru conexiune, folosește un mediu demo izolat, întrerupe rețeaua peste termen și verifică închiderea după reconectare și sincronizare. Păstrează jurnalele cu timpii întreruperii și revenirii. Aceste probe nu au fost efectuate în testele controlate și nu trebuie marcate drept trecute numai pe baza lor.

## Limite și risc

Nu există SL/TP sau protecție procentuală a contului. Închiderea după N secunde poate întârzia și nu limitează pierderea. În ora repetată de toamnă, ambiguitatea timestampurilor poate întârzia suplimentar închiderea. Testează în demo înainte de utilizare reală.
