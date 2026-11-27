# Sessivex EA 2.0 Verificări

Verificările de mai jos separă dovezile obținute de testele care trebuie încă executate în MT5. Compilarea nu demonstrează că ordinele sunt executate corect sau că strategia este profitabilă.

## Verificări executate

- MetaEditor64 instalat la D:/Programs/MT5ICM a recompilat Sessivex EA 2.0 cu biblioteca standard a terminalului IC Markets. Rezultat: zero erori și zero avertismente. Dovada completă este EA/compile_sessivex_v2_0.log. Redenumirea păstrează regulile strategiei, MagicNumber și prefixul de persistență; rapoartele MT5 anterioare păstrează numele și hash-urile istorice.
- TESTS/test_clock.ps1 a executat 42377 de aserțiuni cu succes. Raportul este TESTS/clock_test_result.txt.
- TESTS/test_volume.ps1 a executat 200016 aserțiuni cu succes pentru funcția de producție BalanceLots prin adaptor C#. Include balanțe în creștere/scădere, pași fracționari, rotunjire în jos și valori invalide. Raportul este TESTS/volume_test_result.txt.
- După adăugarea EntrySecond și VolumeMode, două teste suplimentare în Visual Mode cu tickuri reale au validat patru tranzacții USTEC la 22:49:17, lot fix 0.50 versus scalare cu balanța. Parametrii modului inactiv au fost ignorați, iar ordinea finală TradeComment și MagicNumber a fost confirmată în jurnal. Dovezile sunt în MT5/Raport_secunde_moduri_volum.md și check_seconds_modes.py.
- Nouă scenarii controlate de recuperare au trecut în MT5, cu reinițializare prin ștergerea stării din memorie, respingeri native și defecte de conexiune/istoric injectate. Opt poziții s-au închis integral, fără reintrări și fără închidere forțată la final. Dovezile și limitele sunt în MT5/Recovery/Raport_recuperare.md; verificarea independentă este check_recovery.py.
- Testele folosesc calculele din include-ul MQL5 printr-un adaptor sintactic C#, cu primitive de dată echivalente. Nu execută bytecode MQL5.
- Pentru fiecare zi din 2007 până în 2035 inclusiv au fost comparate ora NY și conversiile brokerului pentru offset fix, DST SUA și DST Europa cu fusurile Eastern Standard Time și GTB Standard Time din baza Windows.
- Au fost verificate suplimentar limitele schimbărilor DST, inversarea orei de iarnă, orele inexistente sau repetate, intervalele UTC ambigue, respingerea unei sesiuni din altă zi a serverului și limita anului 2007.

## Corespondența cerințelor

1. Un singur semnal contrarian: implementat în TryEntry prin comparația Bid cu open-ul reperului.
2. Două repere: implementate în Reference, cu BROKER_SESSION_OPEN conform clarificării utilizatorului și NEW_YORK_OPEN. Reperul sesiunii nu mai presupune o bară în apropiere de 00:00.
3. Intrare la ora serverului și durată de la fill: implementate în TryEntry, PositionEntry și ManageExits. Nu există o oră separată configurabilă de ieșire.
4. VolumeMode selectează lot fix exact prin FixedLots sau lot proporțional cu balanța prin LotsPer1000Balance 1.0, cu rotunjire în jos numai în modul scalat. SKIP în afara min/max/pas sau fără marjă. Parametrul modului inactiv nu afectează validarea. Buy și Sell primesc zero pentru SL/TP. Nu există risc maxim procentual pe tranzacție.
5. Identitate și maximum o intrare zilnică: implementate prin simbol/magic, istoric, intenție persistentă înainte de cerere și fișier exclusiv pentru instanță. Limita livrată este mai strictă: maximum o trimitere pe zi.
6. Zile separate; conform cerinței ulterioare, grupul final este acum identificarea tranzacțiilor, cu TradeComment și MagicNumber. Ieșirile nu consultă restricțiile zilelor.
7. Paleta completă și markere: implementate în SetColors și Marker. Verificarea vizuală în MT5 rămâne de făcut.
8. Execuție și persistență: implementate verificări de volum, marjă, filling, permisiuni, retcode, fereastră, active orders, restart și retry de închidere.
9. Netting: intrarea este refuzată pe simbol ocupat; istoricul poziției este auditat înaintea închiderii pentru a refuza expunerea amestecată.
10. Livrabile: sursă MQ5 și include MQH, binar EX5, README, specificație, prompt actualizat, ghid și checklist. Exportul CSV opțional nu este implementat. Documentația curentă este Markdown; DOCX nu este livrat fără verificare vizuală.
11. Setul USTEC v2 este convertit din valorile efective ale setului v1: intrare 22:49, durată 720 secunde, LotsPer1000Balance 1.0. Setul original este păstrat, fără a perpetua denumirea eronată de două minute în noul set.
12. EntrySecond 0–59 completează ora programată și jurnalul; implicit 0. TradeComment și MagicNumber sunt ultimele două inputs.

Această corespondență este o revizie a codului și a documentelor, nu dovada executării scenariilor următoare.

## Scenarii de executat în MT5

- [x] BROKER_SESSION_OPEN cu prima bară la 01:00: reper confirmat în probele din iulie și noiembrie, fără SKIP pentru pauza de după miezul nopții.
- [ ] Simbol deschis la 00:00: prima bară a zilei este acceptată, fără bară din ziua precedentă.
- [ ] Zi fără bare M1 până la intrare: SKIP, fără ordin.
- [ ] NEW_YORK_OPEN în iarnă, vară și săptămânile de diferență SUA versus Europa: reperul trebuie să reprezinte 09:30 NY.
- [ ] NEW_YORK_OPEN cu intrare programată înainte de deschidere: SKIP.
- [ ] NY cu prima bară la +300 secunde: acceptare; prima bară la +360: SKIP pentru pragul implicit.
- [ ] Istoric lipsă de la începutul sesiunii: comparație manuală cu o sursă completă; confirmă limita documentată a reperului din prima bară disponibilă.
- [ ] Bid peste/sub/egal reper: SELL/BUY/SKIP.
- [ ] Tick la limita de +30 secunde și primul tick la +31: acceptare, respectiv SKIP.
- [ ] Delay în citirea istoricului care depășește fereastra: nicio cerere tardivă de intrare.
- [ ] Fiecare zi activată/dezactivată separat; sâmbătă și duminică pe un simbol care are cotații.
- [ ] Poziție trecută peste miezul nopții într-o zi dezactivată: închidere gestionată în continuare.
- [x] Durata de la fill cu milisecunde: nicio închidere înainte de HoldSeconds în probele executate.
- [x] Reinițializare controlată cu poziție activă, înainte și după termen: recuperarea primului fill și închiderea la termen sau după revenire.
- [x] Reinițializare controlată după închidere, în fereastra de intrare extinsă de test: fără a doua intrare, atât prin intenția persistentă, cât și separat prin istoricul dealurilor.
- [x] Respingere nativă a intrării și reinițializare controlată în fereastră: fără retrimitere în acea zi.
- [ ] Restart complet al procesului terminalului pe cont demo cu poziție deschisă; comportament după crash/pană de curent.
- [ ] Cerere de intrare cu rezultat incert/timeout și execuție întârziată pe server.
- [ ] Execuție parțială la intrare: fără completare printr-o a doua cerere; închidere a volumului efectiv.
- [x] Trei respingeri native ale închiderii, urmate de închidere: cereri la exact CloseRetrySeconds 5, poziția rămâne gestionată.
- [x] Conexiune declarată indisponibilă în test, cu reinițializare în timpul întreruperii: nicio cerere în perioada blocată, închidere după revenire.
- [x] Trei erori 10031 injectate la trimiterea închiderii: retry la 5 secunde, apoi închidere integrală.
- [x] Istoric al poziției temporar indisponibil după reinițializare: închidere amânată și recuperată după revenirea istoricului.
- [ ] Pierderea fizică a conexiunii unui terminal demo și sincronizarea reală după reconectare.
- [ ] Piață închisă, execuție parțială la ieșire și ordin de închidere încă activ: fără cereri concurente.
- [ ] Algo Trading dezactivat în terminal: avertisment și păstrarea gestionării pentru momentul revenirii permisiunilor.
- [ ] Balanțe diferite și evoluție după tranzacții: recalculare proporțională, rotunjire în jos la pas; sub minim, peste maxim sau marjă insuficientă produc SKIP, fără forțare în limite.
- [ ] Cont hedging cu poziții străine: acele tickets nu sunt închise de EA.
- [ ] Cont netting cu poziție sau ordin străin: intrare refuzată.
- [ ] Netting modificat de alt magic după intrarea EA: refuzul închiderii automate și avertisment de intervenție manuală.
- [ ] Două instanțe identice în același terminal: a doua inițializare refuzată. Același magic pe simboluri diferite: identități separate.
- [ ] Culorile, săgețile, prețurile și timpii din tooltip verificate în Visual Mode.
- [x] În Visual Mode, proprietățile obiectelor markerelor citite prin API: existență, timp, preț, culoare și tip de săgeată conforme dealurilor. Această verificare nu înlocuiește inspecția directă a imaginilor.
- [ ] La inițializare: bare, autoscroll true, shift true și grilă oprită. Opțiunile de afișare și EnableTrading sunt constante în cod, fără inputs.
- [ ] Perioadă peste o schimbare DST: durata măsurată în UTC; în ora repetată, întârzierea conservatoare trebuie consemnată.
- [ ] Sărbători, simboluri diferite, spreaduri și comisioane diferite: rezultate și motive SKIP consemnate.
- [ ] Teste anuale și out of sample, cu același lot pentru comparația semnalelor.

Au fost executate backtesturi funcționale în Visual Mode cu tickuri reale, ambele repere, pe 6–7 iulie și 9–10 noiembrie 2026. Rezultatele și limitările sunt în MT5/Raport_validare_MT5.md. Ele validează opt tranzacții complete și proprietățile markerelor prin API; nu reprezintă o inspecție directă a imaginilor sau o validare a profitabilității. S-a corectat folosirea timpului real în limitarea retry-ului din tester, apoi s-au repetat testele.

Scenariile de mai sus rămân lista completă de regresie; nu toate au fost executate. Nu s-a făcut test demo/live. Pentru tester au fost copiate binarele și seturile în folderul terminalului; nu s-au atașat EA pe grafice live și nu s-au trimis ordine reale.
