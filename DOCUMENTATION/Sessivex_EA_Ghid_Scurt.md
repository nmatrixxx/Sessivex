# Sessivex EA 2.0 Ghid scurt al strategiei

Sessivex EA testează o ipoteză simplă: la o oră aleasă, deschide o poziție contra deplasării nete a prețului față de un reper anterior și încearcă să o închidă după o durată fixă. Dacă prețul este peste reper, vinde; dacă este sub reper, cumpără. Robotul anticipează o inversare, fără să aștepte confirmarea ei.

[English version](Sessivex_EA_Ghid_Scurt_EN.md)

## Ce preț folosește ca reper

Reperul este întotdeauna **Open**, adică prețul de deschidere al barei M1 selectate din istoricul brokerului. M1 înseamnă o bară de un minut. Nu se folosesc maximul High, minimul Low, închiderea Close sau o medie a prețurilor barei. Forma și culoarea primei bare nu influențează semnalul.

Prin ReferenceMode alegi una dintre două variante:

- **BROKER_SESSION_OPEN**, implicit: Open-ul primei bare M1 disponibile în ziua calendaristică a serverului, până la intrare. Dacă USTEC se redeschide la 01:00 și aceea este prima bară, reperul este Open-ul barei de la 01:00. Ora 00:00 delimitează ziua de căutare; nu obligă instrumentul să fie deschis atunci. Nu se folosește o bară din ziua precedentă.
- **NEW_YORK_OPEN**: Open-ul primei bare M1 disponibile la sau după 09:30 New York, convertită în ora brokerului pentru data respectivă. Implicit se acceptă o întârziere de maximum 300 secunde a barei față de acest reper. Dacă intrarea este programată înainte de ora NY sau lipsesc datele valide, nu se deschide ordinul.

Prima bară disponibilă nu garantează că istoricul este complet. Dacă lipsesc bare de la începutul sesiunii, reperul poate fi deplasat. Verifică datele în Visual Mode.

## Cum alege BUY sau SELL

La ora intrării, robotul citește Bid-ul curent din tickul disponibil și îl compară cu Open-ul de referință. Bid este prețul curent de vânzare cotat de broker. Timeframe-ul graficului nu schimbă calculul: reperul este citit întotdeauna din M1.

**Diferență = Bid la intrare − Open de referință.**

Exemple ipotetice cu reperul la 25.000:

- Bid 25.200: diferență pozitivă, deci **SELL**.
- Bid 24.800: diferență negativă, deci **BUY**.
- Bid 25.000: diferență zero, deci **SKIP**, fără ordin.

Contează numai cele două prețuri, indiferent de traseul dintre ele. Dacă instrumentul pornește de la 25.000, urcă la 25.500 și ajunge la 25.100 înaintea intrării, semnalul rămâne SELL: prețul este încă peste reper, deși a coborât de la maxim.

EA nu folosește pentru semnal maximele și minimele zilei, numărul de lumânări verzi sau roșii, volumul, indicatori ori direcția ultimelor minute. Nu există un prag minim de mișcare: orice diferență strict pozitivă sau negativă poate genera semnalul. Prețul efectiv de execuție poate diferi de Bid-ul folosit la calcul, din cauza spreadului și a condițiilor de execuție.

## Când intră și când iese

Implicit, ora intrării este **22:49:00 în timpul serverului brokerului**, configurată prin EntryHour, EntryMinute și EntrySecond. EA încearcă intrarea pe primul tick disponibil în fereastra permisă de MaxEntryDelaySeconds, implicit 30 secunde. O intrare ratată nu este recuperată după această fereastră.

Sunt permise maximum o trimitere de intrare pe zi de server, simbol și MagicNumber. Dacă ordinul este respins sau rezultatul este incert, nu este retrimis în acea zi. Intrarea necesită și zi activată, reper valid, volum și marjă suficiente, permisiuni de tranzacționare și absența unei poziții sau a unui ordin care blochează intrarea.

**HoldSeconds=720 înseamnă 12 minute de la primul fill real**, adică executarea efectivă a intrării. Un fill la 22:49:03 are termenul de închidere la 23:01:03. Nu există o închidere fixă la 23:01:00. Verificarea cu precizie de o secundă poate amâna încercarea până la secunda următoare dacă fillul conține milisecunde.

Ieșirea este gestionată prin tickuri și un timer. Dacă închiderea eșuează, EA reîncearcă, implicit la minimum 5 secunde între cereri. Lipsa conexiunii, piața închisă sau lipsa lichidității pot întârzia închiderea. Durata setată nu garantează ora execuției și nu limitează pierderea.

## Cum se stabilește lotul

VolumeMode are două opțiuni, independente de sensul semnalului:

- **FIXED_LOTS**: folosește exact FixedLots, implicit 0.10, indiferent de balanță. Lotul trebuie să respecte pasul brokerului; nu este rotunjit automat.
- **BALANCE_SCALED**, implicit: lot brut = balanță / 1000 × LotsPer1000Balance. Valoarea implicită 1.0 înseamnă 1 lot la o balanță de 1000 de unități din moneda contului, 2 loturi la 2000 și 0.50 loturi la 500, înaintea constrângerilor simbolului. Lotul se recalculează înaintea intrării și scade și când scade balanța. Se folosește balanța, nu equity.

În modul scalat, lotul este rotunjit în jos la pasul brokerului. Dacă volumul rezultat nu respectă limitele simbolului sau nu există marjă suficientă, EA face SKIP. Nu forțează un lot minim și nu reduce suplimentar lotul ca să încapă în marjă. Parametrul modului inactiv nu este folosit.

**LotsPer1000Balance=1.0 nu înseamnă risc de 1%.** Strategia nu are Stop Loss sau Take Profit și nu definește o pierdere maximă pe tranzacție.

## Zile identificare și grafic

TradeMonday până la TradeSunday controlează separat zilele de intrare, după calendarul serverului. Implicit sunt active luni–vineri. Ieșirile rămân gestionate indiferent de zi, inclusiv după miezul nopții.

TradeComment și MagicNumber sunt ultimele două inputs. Păstrează același MagicNumber și aceleași setări de durată și fus orar cât timp EA gestionează o poziție. Pe un cont netting, rezervă simbolul acestei strategii; dacă expunerea ajunge amestecată cu dealuri străine, EA refuză închiderea automată și cere intervenție manuală.

Afișarea este fixată în cod: bare, autoscroll, spațiu la dreapta și grilă oprită. Intrările BUY sunt marcate Lime, SELL Red, iar ieșirile proprii Gold. Aceste setări nu apar în inputs. Algo Trading trebuie să rămână permis pentru a putea trimite și ordinele de închidere; dacă elimini EA sau închizi terminalul, robotul nu mai poate închide poziția cât timp este oprit.

## Fus orar și verificare

Ora intrării este ora brokerului, nu ora calculatorului. Configurația implicită este BrokerDSTRule BROKER_DST_US, UTC+2 iarna și UTC+3 vara. Verifică regula serverului și istoricul folosit, mai ales când schimbi brokerul. Conversiile istorice implementate sunt pentru 2007 încoace.

Testează întâi cu Every tick based on real ticks și Visual Mode: verifică Open-ul de referință, Bid-ul din jurnal, sensul ordinului, lotul și durata de la fill. Testele funcționale verifică respectarea regulilor; nu demonstrează profitabilitatea. Compară ulterior perioade ample și date nefolosite la alegerea parametrilor, incluzând spreadul, comisioanele și swapul. Fără SL, pierderea poate fi mare.

Pentru instalare și scenarii de test, consultă [ghidul tehnic](Sessivex_EA_v2_0_Ghid.md). Regulile complete sunt în [specificație](Sessivex_EA_v2_0_Spec.md).
