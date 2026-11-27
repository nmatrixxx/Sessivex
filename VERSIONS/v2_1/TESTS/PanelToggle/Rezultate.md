# Corecție Sessivex EA 2.1 — ShowPanel și tester fără procesare auxiliară

Data: 18 noiembrie 2026. Versiunea rămâne 2.1 la cererea explicită a utilizatorului. Nu s-a creat 2.2.

## Comportament verificat

| Configurație | ShowPanel | Panou / obiecte | Statistici panou | Rezultat |
| --- | --- | --- | --- | --- |
| Backtest normal | true | Oprit / absente | Neinițializate | PASS |
| Backtest Visual Mode | false | Oprit / absente | Neinițializate | PASS |
| Backtest Visual Mode | true | Oprit / absente | Neinițializate | PASS |
| Ramură grafic normal, simulată în tester | true | Pornit / prezente | Inițializate | PASS |
| Ramură grafic normal, simulată în tester | false | Oprit / absente | Început păstrat | PASS |
| Optimizare nativă, două treceri | true | Oprit / absente | Neinițializate | PASS |

Wrapperul `Sessivex_Mode_Check.mq5` include sursa de producție. Pentru cele două cazuri de grafic normal înlocuiește numai verificările modului MQL cu valori live și redirecționează FileOpen în sandbox-ul agentului. Astfel exercită ramurile reale ale aplicației fără să atașeze EA la cont sau să modifice evidența din Common Files. Nu reprezintă o probă prin click fizic pe graficul utilizatorului. Testele backtest/Visual/optimizare folosesc modurile native reale.

În modurile tester se verifică și că apelarea defensivă CreatePanel, UpdatePanel și a handlerului de buton nu creează obiecte. Logul `mode-audit.log` păstrează modurile native și verdictele. Mesajele MODE_AUDIT sunt ale wrapperului de test; nu există în robotul instalat.

## Regresie de tranzacționare

MT5 build 6230, USTEC, date ICMarketsSC-MT5-2, Every tick based on real ticks, 2–12 noiembrie 2026. Cele nouă cazuri de recuperare au trecut: reinițializare înainte de termen și după termen, respingeri native la închidere/intrare, conexiune indisponibilă și erori 10031 injectate, istoric temporar indisponibil, protecție la reintrare cu și fără intenția persistentă.

Verdict: `FAULT FINAL passed=9 expected=9 open_positions=0`. Opt poziții închise complet, o intrare respinsă intenționat, 16 fill-uri auditate separat de wrapper. `check_quiet.py` verifică numărul de cereri, timpii, intervalele de retry și absența diagnosticelor suplimentare din producție. Nu există închideri forțate de sfârșitul testului.

Mesajele SIGNAL, VOLUME, VOLUME_MODE, ENTRY_RESULT, CLOSE, FILL și SKIP ale producției lipsesc din rulare. Auditul separat folosește AUDIT_FILL. Erorile necesare și jurnalul nativ MT5 rămân disponibile. Pentru optimizare CTrade are LOG_LEVEL_NO; pentru backtest LOG_LEVEL_ERRORS. Timerul de ieșire și protecțiile necesare sunt păstrate.

Testele de restart sunt reinițializări logice, iar problemele de conexiune sunt injectate. Nu s-a întrerupt fizic rețeaua și nu s-a oprit terminalul cu poziție reală deschisă. Nu s-au trimis ordine pe contul conectat; ordinele testelor sunt exclusiv în Strategy Tester. Terminalul folosit a fost izolat de graficele utilizatorului.

## Compilare și integritate

EA și cele două wrapper-e noi compilează cu **0 erori, 0 avertismente**. Cele patru seturi 2.1 primesc numai ShowPanel=true; celelalte valori și intervale de optimizare sunt comparate cu captura de dinaintea editării. Ultimele două inputs rămân TradeComment și MagicNumber.

`check_release_v2_1.py` verifică aceste probe și hash-urile celor 85 de fișiere existente în afara versiunii 2.1, capturate înainte de aplicarea corecției. Nu se folosesc hash-urile din sesiunea de 17 noiembrie pentru a restaura fișiere ulterior mutate/șterse de utilizator. Copia versiunii 2.1 de dinaintea editării este păstrată separat în BACKUPS la instalare.

Referințe: [limitările și funcționarea testerului](https://www.mql5.com/en/docs/runtime/testing), [CTrade LogLevel](https://www.mql5.com/en/docs/standardlibrary/tradeclasses/ctrade/ctradeloglevel).
