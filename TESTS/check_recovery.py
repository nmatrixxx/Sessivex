"""Independent verification of native MT5 recovery-test events and timestamps."""
from collections import defaultdict
from pathlib import Path
import hashlib
import re

root = Path(__file__).resolve().parents[1]
folder = root / 'TESTS' / 'MT5' / 'Recovery'
text = (folder / 'recovery.log').read_text(encoding='utf-8-sig')
assert 'real ticks begin from' in text and 'no real ticks' not in text
assert 'thread finished' in text and 'FAULT_FATAL' not in text
assert 'position closed due end of test' not in text
assert 'FAULT FINAL passed=9 expected=9 open_positions=0' in text

entry_requests = defaultdict(list)
close_requests = defaultdict(list)
for case, attempt, when in re.findall(r'FAULT ENTRY_REQUEST case=(\d+) attempt=(\d+) time=(\d+)', text):
    entry_requests[int(case)].append(int(when))
for case, attempt, when in re.findall(r'FAULT CLOSE_REQUEST case=(\d+) attempt=(\d+) time=(\d+)', text):
    close_requests[int(case)].append(int(when))
assert set(entry_requests) == set(range(1, 10))
assert all(len(requests) == 1 for requests in entry_requests.values())

exits = {}
for case, elapsed, entry, exit_ in re.findall(r'FAULT EXIT case=(\d+) elapsed_msc=(\d+) entry_msc=(\d+) exit_msc=(\d+)', text):
    case = int(case)
    assert case not in exits, f'Case {case}: duplicate exit'
    assert int(exit_) - int(entry) == int(elapsed)
    exits[case] = (int(elapsed), int(entry), int(exit_))
assert set(exits) == {1, 2, 3, 5, 6, 7, 8, 9}
minimum = {1: 720000, 2: 780000, 3: 735000, 5: 750000, 6: 735000, 7: 720000, 8: 740000, 9: 720000}
for case, (elapsed, _, _) in exits.items():
    assert minimum[case] <= elapsed < minimum[case] + 3000, (case, elapsed)
    assert len(close_requests[case]) == (4 if case in (3, 6) else 1)
    assert close_requests[case][0] >= exits[case][1] + (minimum[case] if case in (2, 5, 8) else 720000)
for case in (3, 6):
    requests = close_requests[case]
    assert all(b - a == 5000 for a, b in zip(requests, requests[1:])), f'Case {case}: retry interval'

native_rejections = re.findall(r'FAULT NATIVE_REJECT case=(\d+) sent=(\d+) retcode=(\d+) position=(\d+)', text)
assert len(native_rejections) == 4
assert sum(case == '3' for case, *_ in native_rejections) == 3
assert sum(case == '4' for case, *_ in native_rejections) == 1
assert all(sent == '0' and retcode == '10014' for _, sent, retcode, _ in native_rejections)
assert len(re.findall(r'FAULT SEND_CONNECTION case=6 retcode=10031', text)) == 3

restarts = {}
for case, result, positions, now, erased in re.findall(r'FAULT RESTART case=(\d+) result=(\d+) positions=(\d+) now=(\d+) erase_intent=(\d+)', text):
    case = int(case)
    assert result == '0' and case not in restarts
    restarts[case] = (int(now), int(positions), int(erased))
assert set(restarts) == {1, 2, 4, 5, 7, 8, 9}
for case in (1, 2, 5, 8):
    assert restarts[case][1] == 1
    assert restarts[case][0] < exits[case][2]
assert 60000 <= restarts[1][0] - exits[1][1] < 62000
assert 780000 <= restarts[2][0] - exits[2][1] < 782000
for case in (7, 9):
    assert restarts[case][1] == 0 and restarts[case][0] > exits[case][2]
    assert restarts[case][0] - entry_requests[case][0] < 900000
assert restarts[9][2] == 1
assert '2026.11.12 23:01:03   SKIP symbol=USTEC scheduled=2026.11.12 22:49:00 reason=entry deal already exists today' in text
assert '2026.11.05 22:49:01   SKIP symbol=USTEC scheduled=2026.11.05 22:49:00 reason=durable daily order intent already exists' in text
assert 'FAULT CONNECTION_FLAG down' in text and 'FAULT CONNECTION_FLAG restored' in text
assert 'FAULT HISTORY unavailable' in text and 'FAULT HISTORY restored' in text
assert not close_requests[4]

# Check the real deal ledger as logged by production, not just the fixture counters.
fills = re.findall(r'FILL deal=(\d+) position=(\d+) entry=(\d+) time_msc=(\d+) price=[\d.]+ volume=([\d.]+)', text)
assert len(fills) == 16
positions = {}
for deal, position, entry, msc, volume in fills:
    if entry == '0':
        assert position not in positions
        positions[position] = (int(msc), volume)
    else:
        opened, opening_volume = positions.pop(position)
        assert volume == opening_volume and int(msc) - opened >= 720000
assert not positions

labels = {
    1: 'Reinițializare înainte de termen',
    2: 'EA suspendat peste termen și reinițializat restant',
    3: 'Trei respingeri native la închidere',
    4: 'Respingere nativă la intrare și reinițializare',
    5: 'Conexiune indisponibilă simulată și reinițializare',
    6: 'Trei erori de conexiune injectate la trimitere',
    7: 'Reinițializare după închidere în fereastra de intrare',
    8: 'Reinițializare și istoric temporar indisponibil',
    9: 'Reinițializare fără intenția persistentă după închidere',
}
report = '''# Sessivex EA 2.0 Teste de recuperare

Au trecut nouă scenarii controlate în Strategy Tester MT5, pe USTEC cu date ICMarketsSC-MT5-2, model Every tick based on real ticks, între 2 și 12 noiembrie 2026. Au fost executate opt intrări și opt închideri integrale; o cerere de intrare a fost respinsă intenționat. La final nu există poziții deschise și nici închideri forțate de sfârșitul testului. Codul de producție nu a necesitat corecții în urma acestor probe.

## Rezultate

| Caz | Scenariu | Durată până la închidere secunde | Rezultat |
| --- | --- | --- | --- |
'''
for case in range(1, 10):
    duration = f'{exits[case][0] / 1000:.3f}' if case in exits else 'Fără poziție executată'
    report += f'| {case} | {labels[case]} | {duration} | PASS |\n'
report += '''
Reinițializarea înainte de termen nu a resetat cele 720 secunde de la fill. După suspendarea EA peste termen, poziția a fost închisă la prima cerere permisă după reinițializare. Cele trei respingeri de închidere au fost urmate de reîncercări la exact 5 secunde, apoi de închidere integrală. Aceeași temporizare a fost respectată pentru erorile de conexiune injectate la trimitere.

În timpul conexiunii declarate indisponibile, nu s-au trimis cereri de închidere; prima cerere a urmat revenirii permisiunii de conectare. Indisponibilitatea istoricului a amânat închiderea până când ora reală de intrare a putut fi recuperată. Poziția nu a fost abandonată.

După respingerea intrării nu a existat o a doua trimitere, nici după reinițializare. După o închidere urmată de reinițializare, EA nu a reintrat în aceeași zi. Un test a șters intenția persistentă pentru a verifica separat protecția bazată pe istoricul dealurilor; istoricul a blocat a doua intrare.

## Metodă și limite

Wrapperul TESTS/Sessivex_Recovery_Check.mq5 include sursa EA și poate rula numai în Strategy Tester. Folosește clasa CTrade derivată pentru injectarea defectelor, fără modificarea funcțiilor de decizie din sursa de producție. Fișierele de configurare, setul, raportul nativ REV20_recovery.htm și jurnalul recovery.log sunt în acest dosar. Scriptul TESTS/check_recovery.py verifică independent timestampurile, dealurile, numărul de cereri, codurile de respingere și intervalele de retry; nu se bazează numai pe verdictul OnTester al wrapperului.

Reinițializarea este simulată prin apelarea rutinei de dezinițializare, ștergerea variabilelor globale mutable ale EA și a stării clientului CTrade, apoi apelarea inițializării. Pozițiile, dealurile și variabilele globale persistente ale mediului MT5 sunt păstrate. Nu s-a oprit procesul terminalului în timp ce o poziție demo/live era deschisă și nu s-a simulat o pană de curent sau o corupere a discului. Proba validează recuperarea logică din datele păstrate de platformă, nu durabilitatea terminalului după o oprire brutală.

Respingerea cu 10014 este produsă efectiv de motorul de tranzacționare al testerului, prin cereri deliberate cu volum sub minim, introduse după validările EA. Nu este o respingere primită de la serverul live IC Markets. Conexiunea indisponibilă și eroarea 10031 sunt injectate în interfața testului; rețeaua fizică și contul conectat nu au fost întrerupte. Latența reală, sincronizarea după reconectare și restartul complet cu poziție pe un cont demo separat rămân nevalidate.

Setul de test folosește FixedLots 0.10, HoldSeconds 720, CloseRetrySeconds 5 și o fereastră de intrare extinsă la 900 secunde exclusiv pentru a putea verifica reintrarea după o închidere și un restart. Setul de producție păstrează fereastra de 30 secunde. Scenariile sunt legate de datele fixe din noiembrie 2026; nu sunt un mod de tranzacționare al robotului.

Nu s-au trimis ordine reale. Aceste teste nu demonstrează profitabilitate, nu garantează execuția în condiții live și nu limitează pierderea unei poziții fără SL. Următoarea probă distinctă este restartul complet și întreruperea reală a conexiunii pe un cont demo separat.

## Identificarea surselor verificate
'''
for relative in ['EA/Sessivex_EA_v2_0.mq5', 'TESTS/Sessivex_Recovery_Check.mq5']:
    digest = hashlib.sha256((root / relative).read_bytes()).hexdigest()
    report += f'\n{relative}: `{digest}`.\n'
report += '''

Codurile 10014 și 10031 sunt documentate în [referința oficială MQL5](https://www.mql5.com/en/docs/constants/errorswarnings/enum_trade_return_codes). Limitările Strategy Tester sunt descrise în [documentația platformei](https://www.mql5.com/en/docs/runtime/testing).
'''
(folder / 'Raport_recuperare.md').write_text(report, encoding='utf-8')
print('PASS: 9 controlled recovery cases, 8 complete positions, 4 native rejections, 3 injected connection errors, zero positions left open.')
