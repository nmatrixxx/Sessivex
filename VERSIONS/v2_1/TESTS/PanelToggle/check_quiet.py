"""Independent verification of native MT5 recovery-test events and timestamps."""
from collections import defaultdict
from pathlib import Path
import hashlib
import re

root = Path(__file__).resolve().parents[2]
folder = root / 'TESTS' / 'PanelToggle'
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


assert "SKIP symbol=" not in text
assert not re.search(r"\s(?:SIGNAL symbol=|VOLUME balance=|VOLUME_MODE mode=|ENTRY_RESULT sent=|CLOSE ticket=|FILL deal=)", text)
print("PASS: 9 quiet recovery cases; 16 audited fills; no extra production diagnostics.")
