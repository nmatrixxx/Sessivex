# Verificare MT5 secunde și moduri de volum

Pe USTEC ICMarketsSC-MT5-2 au fost executate două teste în Visual Mode cu tickuri reale, fiecare pe 9–10 noiembrie 2026, depozit simulat 1000 USD, levier 1:100, fără latență artificială. EntrySecond este 17, deci ora programată este 22:49:17. Durata rămâne 720 secunde de la fill.

Au trecut verificările pentru patru tranzacții complete: intrare în fereastra programată, fără intrare înaintea secundei 17, închideri după minimum 720 secunde, loturi conform modului ales și markere existente cu timpul, prețul, culoarea și săgeata corecte. Logul inputs confirmă că ultimele două câmpuri sunt TradeComment și MagicNumber.

În modul fix, FixedLots este 0.50 și LotsPer1000Balance este 0, pentru a verifica ignorarea parametrului inactiv. În modul scalat, LotsPer1000Balance este 1 și FixedLots este 0, pentru verificarea inversă. Ambele inițializări și ambele zile au funcționat. Setările de producție rămân BALANCE_SCALED, rată 1, FixedLots 0.10 și EntrySecond 0.

| Mod | Fill intrare server | Balanță USD | Lot | Durată efectivă secunde |
| --- | --- | --- | --- | --- |
| fixed | 2026-11-09 22:49:17.017 | 1000.00 | 0.50000000 | 720.983 |
| fixed | 2026-11-10 22:49:17.243 | 1048.35 | 0.50000000 | 720.757 |
| scaled | 2026-11-09 22:49:17.017 | 1000.00 | 1.00000000 | 720.983 |
| scaled | 2026-11-10 22:49:17.243 | 1096.70 | 1.00000000 | 720.757 |

Acestea sunt verificări funcționale, nu dovezi de profitabilitate sau risc limitat. Scalarea cu balanța nu stabilește o pierdere maximă fără SL. Aspectul vizual al imaginilor nu a fost inspectat; obiectele markerelor au fost verificate prin API, conform limitării deja consemnate în raportul anterior. Rapoartele native REV20_seconds17_fixed.htm și REV20_seconds17_scaled.htm, jurnalele și configurațiile sunt în acest dosar.

SHA256 sursă EA verificată: `d7922d80a73e3f20cb78eee8c68939de7c8b3538033c8d67db16ae11b8029716`.
