# Sessivex EA 2.1 — verificări istorice din 17 noiembrie 2026

**Politica testerului a fost corectată la 18 noiembrie. Panoul este acum întotdeauna oprit în tester. Probe actuale: [PanelToggle/Rezultate.md](PanelToggle/Rezultate.md). Raportul de mai jos este istoric.**


Verificări executate la 17 noiembrie 2026. MT5 build 6230, istoric USTEC ICMarketsSC-MT5-2, cont de test hedging, Every tick based on real ticks. Terminal de test separat, fără atașarea robotului de producție la cont.

## Panou: 34 verificări trecute

Jurnalul izolat al ultimei rulări este `panel-test.log`. Wrapperul `Sessivex_Panel_Check_v2_1.mq5` include sursa 2.1 și refuză rularea în afara testerului. Rularea finală folosește Visual=1. Verdict: `PANEL_TEST FINAL passed=34 test_failed=0 positions=0`.

- Totalurile pozitive și negative rămân separate; loss este afișat ca modul.
- Închiderea simulată ca manuală are magic zero pe dealul real de ieșire și este inclusă în totalul instanței originale. Costurile sunt comparate cu o însumare independentă a istoricului nativ.
- Închiderea parțială și profitul flotant sunt excluse până la închiderea integrală.
- Reinițializarea cu ștergerea variabilelor de statistici recuperează data de început și totalurile din fișiere/istoric.
- Butonul US100 include USTEC; US30 nu selectează USTEC. Maparea aliasurilor și delimitarea numerică US30/US300 sunt verificate separat.
- Închiderea între instanțe funcționează cu magic-uri și comentarii diferite; poziția unui alt robot rămâne deschisă.
- CLOSEALLINDEXORDERS selectează familia proprie, păstrează ordinul în așteptare și nu modifică poziția străină.
- Deconectarea injectată păstrează solicitarea. Solicitarea supraviețuiește reinițializării. O eroare de trimitere 10031 este urmată de retry controlat.
- Un fill parțial al cererii din panou lasă poziția în coadă; retry-ul închide volumul rămas.
- Evenimentul butonului live este invocat controlat. Pentru Visual Mode este verificată separat citirea stării butonului; testerul nu generează OnChartEvent pentru interacțiunea utilizatorului.
- Săgețile vechi sunt eliminate, desenul independent al utilizatorului este păstrat; grila, istoricul grafic și nivelurile de tranzacționare sunt oprite.
- Toate pozițiile și ordinul în așteptare ale fixture-ului sunt curățate explicit, înainte de sfârșitul testului.

## Recuperare: 9 scenarii trecute

`Recovery/recovery.log` și `Recovery/Raport_recuperare.md` conțin regresia ieșirilor temporizate: reinițializare înainte/după termen, trei respingeri native la închidere, respingere la intrare, conexiune indisponibilă injectată, trei erori 10031 injectate, istoric temporar indisponibil și protecția la reintrare după restart.

Opt poziții au fost închise integral; o intrare a fost respinsă intenționat. Verdict: `FAULT FINAL passed=9 expected=9 open_positions=0`. Verificatorul Python controlează independent timpii, numărul de trimiteri, dealurile și intervalele de retry. Rularea este funcțională, nu o validare a profitabilității.

## Aspect real MT5

`panel-native.png` este o captură nativă MT5 a panoului Compact, verificată vizual: text lizibil, coloane și butoane aliniate, grilă și marcaje ascunse. Valorile profit/loss din această imagine sunt exemple, marcate explicit `UI TEST - SAMPLE VALUES - TRADING DISABLED`.

Captura este produsă de wrapperul separat `Sessivex_Panel_Preview_v2_1.mq5`, care nu apelează handler-ele de intrare/ieșire ale producției și are OnTick gol, pe graficul terminalului izolat cu AllowLiveTrading=0. Nu este o captură exportată din Strategy Tester; tentativa ChartScreenShot din tester nu a produs un fișier verificabil.

## Integritate și limite

Sursa EA și wrapper-ele native compilează cu **0 erori, 0 avertismente**. Logurile cu același nume ca sursele păstrează rezultatul compilării.

`check_release_v2_1.py` verifică hash-urile celor 85 de fișiere preexistente din proiect, lipsa modificărilor în toate cele patru copii de seturi (inclusiv intervalele de optimizare), verdictul panoului, compilarea și ordinea ultimelor inputs. `original-files.sha256.json` este inventarul de dinaintea lucrului. Binarul 2.0 instalat în MT5 este verificat separat la instalarea 2.1.

Rulările de recuperare simulează restartul logic și indisponibilitatea conexiunii; nu reprezintă oprirea fizică a terminalului cu poziție demo deschisă sau întreruperea reală a rețelei. Butoanele sunt verificate prin interfața nativă a obiectelor și apelarea handlerului, fără un click fizic automatizat. Concurența simultană a mai multor procese/terminale nu a fost testată; protecția prin lock per poziție se referă la aceeași locație comună de fișiere.

Nu au fost trimise ordine pe contul conectat. Ordinele suitei există exclusiv în Strategy Tester. Testarea funcțională pe hedging nu constituie o probă a partajării sigure a unui simbol netting cu alte strategii: acea utilizare este exclusă din instrucțiunile de operare.

Referință pentru limitările interacțiunii în tester: [MQL5](https://www.mql5.com/en/book/automation/tester/tester_limitations).
