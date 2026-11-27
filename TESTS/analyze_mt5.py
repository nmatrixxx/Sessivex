"""Verify saved MT5 visual-test logs, independently of EA helper functions."""
from collections import Counter
from datetime import datetime, timedelta
from decimal import Decimal, ROUND_FLOOR
from pathlib import Path
import hashlib
import re

root = Path(__file__).resolve().parents[1]
folder = root / 'TESTS' / 'MT5'
runs = ['session_november', 'ny_november', 'session_july', 'ny_july']
rows = []
for name in runs:
    text = (folder / f'{name}.log').read_text(encoding='utf-8-sig')
    assert 'real ticks begin from' in text, f'{name}: real ticks not confirmed'
    assert 'no real ticks' not in text, f'{name}: generated fallback ticks'
    assert 'position closed due end of test' not in text, f'{name}: forced end close'
    assert 'VALIDATION_CHART bars=0 autoscroll=1 shift=1 grid=0' in text
    assert 'thread finished' in text, f'{name}: incomplete run'
    signals = re.findall(
        r'SIGNAL symbol=USTEC mode=(\w+) reference_time=([\d.]+ [\d:]+) '
        r'reference=([\d.]+) Bid=([\d.]+) side=(BUY|SELL) lots=([\d.]+) '
        r'scheduled=([\d.]+ [\d:]+) quote=([\d.]+ [\d:]+)', text)
    volumes = re.findall(r'VOLUME balance=([\d.]+) currency=USD lots_per_1000=([\d.]+) step=([\d.]+) lots=([\d.]+)', text)
    references = re.findall(r'VALIDATION_REFERENCE independent_time=([\d.]+ [\d:]+) price=([\d.]+)', text)
    fills = re.findall(r'FILL deal=(\d+) position=(\d+) entry=(\d+) time_msc=(\d+) price=([\d.]+) volume=([\d.]+)', text)
    assert len(signals) == len(volumes) == len(references) == 2, f'{name}: expected two daily entries'
    assert len(fills) == 4, f'{name}: expected two entry and two exit fills'
    markers = re.findall(r'VALIDATION_MARKER deal=\d+ exists=(\d) time_ok=(\d) price_ok=(\d) color_ok=(\d) arrow_ok=(\d)', text)
    assert len(markers) == 4 and all(all(value == '1' for value in marker) for marker in markers), f'{name}: incorrect chart markers'
    daily = Counter(s[6].split()[0] for s in signals)
    assert all(count == 1 for count in daily.values())
    opens = {}
    holds = []
    for deal, position, entry, msc, price, volume in fills:
        if entry == '0':
            opens[position] = (int(msc), Decimal(volume))
        else:
            opened, opening_volume = opens.pop(position)
            assert Decimal(volume) == opening_volume, f'{name}: partial/unmatched close'
            elapsed = int(msc) - opened
            assert 720000 <= elapsed < 725000, f'{name}: invalid hold {elapsed}'
            holds.append(elapsed)
    assert not opens, f'{name}: positions left open'
    for i, (signal, volume, reference) in enumerate(zip(signals, volumes, references)):
        mode, ref_time, ref_price, bid, side, lots, scheduled, quote = signal
        date = datetime.strptime(scheduled, '%Y.%m.%d %H:%M:%S')
        assert (date.hour, date.minute, date.second) == (22, 49, 0)
        quote_time = datetime.strptime(quote, '%Y.%m.%d %H:%M:%S')
        assert date <= quote_time <= date + timedelta(seconds=30)
        expected_ref = date.replace(hour=16, minute=30) if name.startswith('ny_') else date.replace(hour=1, minute=0)
        assert ref_time == expected_ref.strftime('%Y.%m.%d %H:%M:%S'), f'{name}: incorrect reference session'
        assert (ref_time, Decimal(ref_price)) == (reference[0], Decimal(reference[1]))
        assert side == ('SELL' if Decimal(bid) > Decimal(ref_price) else 'BUY')
        balance, rate, step, actual = map(Decimal, volume)
        expected_lots = ((balance / 1000 * rate / step).to_integral_value(rounding=ROUND_FLOOR)) * step
        assert actual == expected_lots == Decimal(lots)
        rows.append(f'| {name} | {date:%Y-%m-%d} | {ref_time[11:]} | {side} | {balance} | {actual} | {holds[i]/1000:.3f} |')

source_hash = hashlib.sha256((root / 'EA' / 'Sessivex_EA_v2_0.mq5').read_bytes()).hexdigest()
report = '''# Sessivex EA 2.0 Raport de validare MT5

Au fost executate patru teste în Visual Mode pe USTEC, server ICMarketsSC-MT5-2, cu model Every tick based on real ticks, depozit simulat 1000 USD, levier 1:100 și execuție fără întârziere artificială. Fiecare test acoperă două zile: 9 și 10 noiembrie 2026 pentru ora de iarnă, respectiv 6 și 7 iulie 2026 pentru ora de vară. În fiecare perioadă au fost testate ambele repere. Rapoartele HTML și jurnalele sunt în același dosar.

## Rezultate funcționale

Au trecut verificările automate pe jurnale pentru toate cele opt tranzacții: un singur ordin de intrare zilnic, reper din sesiunea așteptată, comparație contrarian corectă, intrare în fereastra 22:49 plus maximum 30 secunde, lot proporțional cu balanța și rotunjit în jos la pasul simbolului, închidere integrală după minimum 720 secunde. Nicio poziție nu a fost închisă forțat la sfârșitul testelor acceptate. Verificările reperului folosesc și o citire M1 independentă de funcția Reference a EA. Pentru ICM, 09:30 NY corespunde orei 16:30 a serverului în ambele perioade testate.

| Test | Zi server | Reper | Sens | Balanță USD | Lot | Durată efectivă secunde |
| --- | --- | --- | --- | --- | --- | --- |
'''
report += '\n'.join(rows)
report += '''

## Aspectul graficului

Testele au rulat în fereastra Strategy Tester Visualization. Citirea proprietăților graficului confirmă CHART_BARS, autoscroll activ, shift activ și grid oprit. Pentru toate cele 16 markere de intrare/ieșire, API-ul graficului a confirmat existența obiectului și corespondența timpului, prețului, culorii și tipului săgeții cu dealul efectiv. Acestea sunt verificări ale obiectelor reale din grafic, nu numai ale parametrilor cererii.

Inspecția vizuală directă a imaginilor nu a putut fi finalizată: captura Windows a eșuat cu timeout. O încercare de export ChartScreenShot a returnat succes, fără să creeze PNG-uri, și a fost eliminată din wrapperul final. Graficele PNG care însoțesc rapoartele HTML sunt grafice statistice ale raportului și nu reprezintă capturi ale graficului cu bare și markere. Nu sunt prezentate drept dovadă a verificării vizuale.

## Eroarea descoperită și corecția verificată

O rulare inițială din ianuarie a arătat că GetTickCount64, fiind timp real, bloca temporar verificările de închidere ale zilelor ulterioare în simularea accelerată. ManageExits folosește acum timpul simulat în tester și ceasul monoton în live. Toate cele patru teste acceptate au fost executate după corecție și au închis corect pozițiile ambelor zile.

Rularea inițială nu este inclusă în rezultate: serverul raportează disponibilitatea tickurilor reale USTEC începând cu 23 martie 2026, iar ianuarie a folosit tickuri generate. Nici rezultatele versiunii dinaintea corecției nu sunt folosite ca validare a binarului final.

## Limite

Acestea sunt teste funcționale scurte, nu validare a profitabilității. Nu acoperă restartul cu poziție deschisă, respingeri, lipsa conexiunii, amestecarea pozițiilor în netting sau săptămânile schimbării DST. Scenariile respective rămân în checklist. Contul simulat și execuția fără latență nu reproduc toate condițiile live. Nu s-a atașat EA la un grafic live și nu s-au trimis ordine reale.

Pentru inspecția manuală a markerelor, rulează wrapperul Sessivex_Visual_Check în Strategy Tester cu setul USTEC v2. Linia Aqua adăugată de wrapper indică reperul, iar markerele de intrare și ieșire provin din codul de producție.

## Reproducere

Configurațiile INI din acest dosar indică Visual 1 și Model 4. Wrapperul TESTS/Sessivex_Visual_Check.mq5 include codul EA și refuză inițializarea în afara testerului. Scriptul TESTS/analyze_mt5.py verifică jurnalele salvate fără a folosi funcțiile de semnal sau volum ale EA. Testele numerice separate sunt în test_clock.ps1 și test_volume.ps1.
'''
report += f'\nSHA256 sursă EA verificată: `{source_hash}`.\n'
(folder / 'Raport_validare_MT5.md').write_text(report, encoding='utf-8')
print(f'PASS: {len(runs)} MT5 visual-mode real-tick runs, {len(rows)} complete trades; chart image inspection remains unverified.')
