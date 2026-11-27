# Sessivex EA 2.1

Versiune nouă, cu panoul Compact aprobat. Versiunea 2.0, seturile, documentația și probele ei sunt păstrate fără modificări.

- Sursa: `EA/Sessivex_EA_v2_1.mq5`; binar: `EA/Sessivex_EA_v2_1.ex5`.
- Include-uri proprii, înghețate pentru 2.1: `Sessivex_Clock_v2_1.mqh`, `Sessivex_Book_v2_1.mqh`, `Sessivex_Panel_v2_1.mqh`.
- [Ghid scurt în română](DOCUMENTATION/Ghid_Scurt_RO_v2_1.md) și [English guide](DOCUMENTATION/Short_Guide_EN_v2_1.md).
- [Specificație, instalare și schimbări](DOCUMENTATION/Specificatie_v2_1.md).
- Seturile din `SETS` copiază toate valorile și intervalele de optimizare existente, inclusiv magic și comentariu. Numele includ v2_1. USTEC rămâne 22:49:00 / 420 secunde / vineri dezactivat, conform setului actual; valorile implicite ale codului rămân 22:49:00 / 720 secunde / luni–vineri.
- [Rezultatele verificărilor](TESTS/Rezultate_v2_1.md).

Nu rula 2.0 și 2.1 simultan cu aceeași combinație cont/simbol/magic. Pentru actualizare, închide întâi pozițiile vechii versiuni și înlocuiește EA pe grafic. Butoanele familiei noi nu adoptă automat poziții 2.0 cu comentarii arbitrare.

O versiune nouă se creează numai cu aprobarea explicită a utilizatorului. Nu se recompilă un fișier al versiunii vechi pentru a livra funcții noi.

## Corecție aprobată — 18 noiembrie 2026

Versiunea rămâne **2.1**, conform aprobării utilizatorului. `ShowPanel=true/false` este în grupul `06 Panel`, înaintea ultimelor două inputs TradeComment și MagicNumber. Implicit este true.

Pe un grafic normal, true afișează panoul, false îl ascunde. Ascunderea nu resetează data de început sau totalurile: acestea sunt reconstruite din istoric când panoul este reactivat. Registrul familiei și cererile de închidere deja trimise rămân gestionate și cu panoul ascuns.

În orice backtest, inclusiv Visual Mode și forward, și în optimizare, panoul este **întotdeauna oprit**, indiferent de ShowPanel. Nu se creează obiecte, nu se calculează totaluri, nu se actualizează ceasul, nu se citesc butoane și nu se creează fișierele auxiliare .since/.owner/.close ale panoului. Nici paleta, grila sau celelalte opțiuni ale graficului nu sunt schimbate de EA în tester.

Diagnosticele suplimentare SIGNAL, VOLUME, VOLUME_MODE, ENTRY_RESULT, CLOSE, FILL, SKIP și bannerul de pornire nu sunt emise de producție în tester. CTrade păstrează numai erorile în backtest și dezactivează mesajele proprii în optimizare. Jurnalul nativ al motorului MT5 rămâne gestionat de platformă. Erorile de inițializare și avertismentele necesare în backtest sunt păstrate; avertismentele repetitive sunt limitate, iar în optimizare sunt suprimate.

Timerul de o secundă, verificarea istoricului pentru prima execuție, durata poziției, retry-ul, verificările de proprietate, lock-ul instanței și intenția zilnică persistentă rămân active: sunt necesare execuției corecte, nu debug. Nu este promisă o accelerare procentuală; rezultatul depinde de modelul testerului și de date.

Panoul se verifică pe un grafic normal/demo, nu în Strategy Tester. Pentru probele acestei corecții consultă `TESTS/PanelToggle/Rezultate.md`. Verificările și capturile din 17 noiembrie sunt istorice și descriu starea dinaintea corecției; nu reprezintă aspectul sau politica curentă în tester.
