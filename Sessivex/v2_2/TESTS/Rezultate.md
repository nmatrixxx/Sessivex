# Verificare Sessivex EA 2.2

Compilare în MetaEditor cu **0 erori și 0 avertismente**. Probele de tranzacționare au rulat pe USTEC M1, cu tickuri reale IC Markets din 2 noiembrie 2026, în Strategy Tester.

| Probă | Rezultat |
| --- | --- |
| Cinci ordine active, cu volume între 0,10 și 0,50 | Câte o intrare și o ieșire pentru fiecare ordin, până la patru poziții simultane, zero rămase deschise. Două ordine au intrat în aceeași secundă și fiecare a respectat propria durată. |
| Take Profit nativ | Order 3 a ieșit cu `DEAL_REASON_TP`, după aproximativ 15 secunde din cele 420 configurate. |
| Reinițializare cu două poziții deschise | Pozițiile și-au continuat durata și nu au reapărut intrări duplicate. |
| Totalurile panoului pentru cinci ordine | Profitul 3,87 și pierderea 6,93 au coincis cu totalurile calculate independent din tranzacțiile testului. |
| Regula netting | Cu modul netting simulat, ordinele programate în timpul primei poziții au fost omise. Un ordin ulterior a intrat după eliberarea simbolului. |
| Setări implicite | Zero intrări. Panoul și actualizarea statisticilor au rămas dezactivate în tester. |
| Grafic normal MT5 separat | Ambele opțiuni native erau active pe M1 și după schimbarea reală la M5. Săgeata personalizată de probă a fost eliminată, iar linia de probă a utilizatorului a rămas. |

Proba netting a forțat ramura de protecție în wrapper pe un mediu de test hedging. Proba pe grafic a citit opțiunile grafice ale MT5 cu tranzacționarea contului dezactivată. Tranzacțiile probei de strategie au existat exclusiv în tester.

Jurnalele `ordine.log` și `grafic.log` conțin rezultatele. Fișierele MQ5 din acest director sunt probe de verificare. Expertul distribuibil se află în directorul `EA`.
