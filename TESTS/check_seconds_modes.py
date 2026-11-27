"""Independent assertions for seconds scheduling and both volume modes in MT5 logs."""
from datetime import datetime, timedelta
from decimal import Decimal, ROUND_FLOOR
from pathlib import Path
import hashlib
import re

root = Path(__file__).resolve().parents[1]
folder = root / 'TESTS' / 'MT5'
rows = []
for mode in ['fixed', 'scaled']:
    text = (folder / f'seconds17_{mode}.log').read_text(encoding='utf-8-sig')
    assert 'real ticks begin from' in text and 'no real ticks' not in text
    assert 'thread finished' in text and 'position closed due end of test' not in text
    inputs = re.findall(r'\tTester\t  ([A-Za-z]\w*)=([^\r\n]*)', text)
    values = dict(inputs)
    assert [key for key, _ in inputs][-2:] == ['TradeComment', 'MagicNumber']
    assert values['EntrySecond'] == '17'
    assert values['VolumeMode'] == ('0' if mode == 'fixed' else '1')
    assert Decimal(values['LotsPer1000Balance']) == (Decimal('0') if mode == 'fixed' else Decimal('1'))
    assert Decimal(values['FixedLots']) == (Decimal('.5') if mode == 'fixed' else Decimal('0'))
    signals = re.findall(r'SIGNAL .*?lots=([\d.]+) scheduled=([\d.]+ [\d:]+) quote=([\d.]+ [\d:]+)', text)
    volumes = re.findall(r'VOLUME balance=([\d.]+) currency=USD lots_per_1000=([\d.]+) step=([\d.]+) lots=([\d.]+)', text)
    fills = re.findall(r'FILL deal=\d+ position=(\d+) entry=(\d+) time_msc=(\d+) price=[\d.]+ volume=([\d.]+)', text)
    assert len(signals) == len(volumes) == 2 and len(fills) == 4
    markers = re.findall(r'VALIDATION_MARKER deal=\d+ exists=(\d) time_ok=(\d) price_ok=(\d) color_ok=(\d) arrow_ok=(\d)', text)
    assert len(markers) == 4 and all(set(marker) == {'1'} for marker in markers)
    opened = {}
    durations = []
    entry_times = []
    for position, entry, msc, volume in fills:
        if entry == '0':
            opened[position] = (int(msc), Decimal(volume))
            entry_times.append(datetime(1970, 1, 1) + timedelta(milliseconds=int(msc)))
        else:
            entry_msc, entry_volume = opened.pop(position)
            assert entry_volume == Decimal(volume)
            elapsed = int(msc) - entry_msc
            assert 720000 <= elapsed < 725000
            durations.append(elapsed / 1000)
    assert not opened
    assert len({scheduled[:10] for _, scheduled, _ in signals}) == 2
    for i, ((lots, scheduled, quote), volume) in enumerate(zip(signals, volumes)):
        start = datetime.strptime(scheduled, '%Y.%m.%d %H:%M:%S')
        tick = datetime.strptime(quote, '%Y.%m.%d %H:%M:%S')
        assert (start.hour, start.minute, start.second) == (22, 49, 17)
        assert start <= tick <= start + timedelta(seconds=30)
        assert start <= entry_times[i] <= start + timedelta(seconds=31)
        balance, rate, step, actual = map(Decimal, volume)
        expected = Decimal('.5') if mode == 'fixed' else (balance / 1000 * rate / step).to_integral_value(rounding=ROUND_FLOOR) * step
        assert actual == expected == Decimal(lots)
        rows.append(f'| {mode} | {entry_times[i].isoformat(sep=" ", timespec="milliseconds")} | {balance} | {actual} | {durations[i]:.3f} |')

report = '''# Verificare MT5 secunde și moduri de volum

Pe USTEC ICMarketsSC-MT5-2 au fost executate două teste în Visual Mode cu tickuri reale, fiecare pe 9–10 noiembrie 2026, depozit simulat 1000 USD, levier 1:100, fără latență artificială. EntrySecond este 17, deci ora programată este 22:49:17. Durata rămâne 720 secunde de la fill.

Au trecut verificările pentru patru tranzacții complete: intrare în fereastra programată, fără intrare înaintea secundei 17, închideri după minimum 720 secunde, loturi conform modului ales și markere existente cu timpul, prețul, culoarea și săgeata corecte. Logul inputs confirmă că ultimele două câmpuri sunt TradeComment și MagicNumber.

În modul fix, FixedLots este 0.50 și LotsPer1000Balance este 0, pentru a verifica ignorarea parametrului inactiv. În modul scalat, LotsPer1000Balance este 1 și FixedLots este 0, pentru verificarea inversă. Ambele inițializări și ambele zile au funcționat. Setările de producție rămân BALANCE_SCALED, rată 1, FixedLots 0.10 și EntrySecond 0.

| Mod | Fill intrare server | Balanță USD | Lot | Durată efectivă secunde |
| --- | --- | --- | --- | --- |
'''
report += '\n'.join(rows)
report += '''

Acestea sunt verificări funcționale, nu dovezi de profitabilitate sau risc limitat. Scalarea cu balanța nu stabilește o pierdere maximă fără SL. Aspectul vizual al imaginilor nu a fost inspectat; obiectele markerelor au fost verificate prin API, conform limitării deja consemnate în raportul anterior. Rapoartele native REV20_seconds17_fixed.htm și REV20_seconds17_scaled.htm, jurnalele și configurațiile sunt în acest dosar.
'''
report += '\nSHA256 sursă EA verificată: `' + hashlib.sha256((root / 'EA' / 'Sessivex_EA_v2_0.mq5').read_bytes()).hexdigest() + '`.\n'
(folder / 'Raport_secunde_moduri_volum.md').write_text(report, encoding='utf-8')
print('PASS: 2 real-tick visual runs, 4 trades, EntrySecond=17, fixed/scaled modes, inactive parameters and final input order.')
