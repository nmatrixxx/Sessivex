# Reversal Time EA 2.0 Teste de recuperare

Au trecut nouă scenarii controlate în Strategy Tester MT5, pe USTEC cu date ICMarketsSC-MT5-2, model Every tick based on real ticks, între 2 și 12 noiembrie 2026. Au fost executate opt intrări și opt închideri integrale; o cerere de intrare a fost respinsă intenționat. La final nu există poziții deschise și nici închideri forțate de sfârșitul testului. Codul de producție nu a necesitat corecții în urma acestor probe.

## Rezultate

| Caz | Scenariu | Durată până la închidere secunde | Rezultat |
| --- | --- | --- | --- |
| 1 | Reinițializare înainte de termen | 720.963 | PASS |
| 2 | EA suspendat peste termen și reinițializat restant | 781.197 | PASS |
| 3 | Trei respingeri native la închidere | 735.778 | PASS |
| 4 | Respingere nativă la intrare și reinițializare | Fără poziție executată | PASS |
| 5 | Conexiune indisponibilă simulată și reinițializare | 751.063 | PASS |
| 6 | Trei erori de conexiune injectate la trimitere | 736.016 | PASS |
| 7 | Reinițializare după închidere în fereastra de intrare | 720.857 | PASS |
| 8 | Reinițializare și istoric temporar indisponibil | 740.979 | PASS |
| 9 | Reinițializare fără intenția persistentă după închidere | 720.847 | PASS |

Reinițializarea înainte de termen nu a resetat cele 720 secunde de la fill. După suspendarea EA peste termen, poziția a fost închisă la prima cerere permisă după reinițializare. Cele trei respingeri de închidere au fost urmate de reîncercări la exact 5 secunde, apoi de închidere integrală. Aceeași temporizare a fost respectată pentru erorile de conexiune injectate la trimitere.

În timpul conexiunii declarate indisponibile, nu s-au trimis cereri de închidere; prima cerere a urmat revenirii permisiunii de conectare. Indisponibilitatea istoricului a amânat închiderea până când ora reală de intrare a putut fi recuperată. Poziția nu a fost abandonată.

După respingerea intrării nu a existat o a doua trimitere, nici după reinițializare. După o închidere urmată de reinițializare, EA nu a reintrat în aceeași zi. Un test a șters intenția persistentă pentru a verifica separat protecția bazată pe istoricul dealurilor; istoricul a blocat a doua intrare.

## Metodă și limite

Wrapperul TESTS/Reversal_Recovery_Check.mq5 include sursa EA și poate rula numai în Strategy Tester. Folosește clasa CTrade derivată pentru injectarea defectelor, fără modificarea funcțiilor de decizie din sursa de producție. Fișierele de configurare, setul, raportul nativ REV20_recovery.htm și jurnalul recovery.log sunt în acest dosar. Scriptul TESTS/check_recovery.py verifică independent timestampurile, dealurile, numărul de cereri, codurile de respingere și intervalele de retry; nu se bazează numai pe verdictul OnTester al wrapperului.

Reinițializarea este simulată prin apelarea rutinei de dezinițializare, ștergerea variabilelor globale mutable ale EA și a stării clientului CTrade, apoi apelarea inițializării. Pozițiile, dealurile și variabilele globale persistente ale mediului MT5 sunt păstrate. Nu s-a oprit procesul terminalului în timp ce o poziție demo/live era deschisă și nu s-a simulat o pană de curent sau o corupere a discului. Proba validează recuperarea logică din datele păstrate de platformă, nu durabilitatea terminalului după o oprire brutală.

Respingerea cu 10014 este produsă efectiv de motorul de tranzacționare al testerului, prin cereri deliberate cu volum sub minim, introduse după validările EA. Nu este o respingere primită de la serverul live IC Markets. Conexiunea indisponibilă și eroarea 10031 sunt injectate în interfața testului; rețeaua fizică și contul conectat nu au fost întrerupte. Latența reală, sincronizarea după reconectare și restartul complet cu poziție pe un cont demo separat rămân nevalidate.

Setul de test folosește FixedLots 0.10, HoldSeconds 720, CloseRetrySeconds 5 și o fereastră de intrare extinsă la 900 secunde exclusiv pentru a putea verifica reintrarea după o închidere și un restart. Setul de producție păstrează fereastra de 30 secunde. Scenariile sunt legate de datele fixe din noiembrie 2026; nu sunt un mod de tranzacționare al robotului.

Nu s-au trimis ordine reale. Aceste teste nu demonstrează profitabilitate, nu garantează execuția în condiții live și nu limitează pierderea unei poziții fără SL. Următoarea probă distinctă este restartul complet și întreruperea reală a conexiunii pe un cont demo separat.

## Identificarea surselor verificate

EA/Reversal_Time_EA_v2_0.mq5: `a051272cc0bfc523583da1c759e6b7d608d3ce6e5cf32a64cb57c26c862cd980`.

TESTS/Reversal_Recovery_Check.mq5: `2a07c9914b62f3f099f1e22d9559391bb5acd1f26644868b0d252ea977f96c34`.


Codurile 10014 și 10031 sunt documentate în [referința oficială MQL5](https://www.mql5.com/en/docs/constants/errorswarnings/enum_trade_return_codes). Limitările Strategy Tester sunt descrise în [documentația platformei](https://www.mql5.com/en/docs/runtime/testing).
