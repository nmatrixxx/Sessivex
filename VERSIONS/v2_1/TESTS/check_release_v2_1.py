"""Check native evidence, preset preservation and untouched pre-existing files."""
from pathlib import Path
import hashlib
import json
import re

root = Path(__file__).resolve().parents[1]
records = json.loads((root / 'TESTS/PanelToggle/previous_versions.sha256.json').read_text(encoding='utf-8-sig'))
for item in records:
    path = Path(item['Path'])
    actual = hashlib.sha256(path.read_bytes()).hexdigest().upper()
    assert actual == item['Hash'], f'Original changed: {path}'
print(f'PASS: {len(records)} pre-existing files unchanged (SHA-256).')

def parameters(path):
    raw = path.read_bytes()
    encoding = 'utf-16' if raw.startswith((b'\xff\xfe', b'\xfe\xff')) else 'utf-8-sig'
    return [s.strip() for s in raw.decode(encoding).splitlines()
            if s.strip() and not s.lstrip().startswith(';') and not s.startswith('ShowPanel=')]

count = 0
for record in json.loads((root / 'TESTS/PanelToggle/presets_before.json').read_text(encoding='utf-8-sig')):
    target = root / record['File']
    assert record['Parameters'] == parameters(target), f'Preset parameters changed: {target}'
    count += 1
print(f'PASS: all inputs and optimization ranges preserved in {count} new presets.')

import subprocess, sys
subprocess.run([sys.executable, str(root / 'TESTS/PanelToggle/check_quiet.py')], check=True)
mode_log=(root / 'TESTS/PanelToggle/mode-audit.log').read_text(encoding='utf-8-sig')
for marker in ('live=0 show=1 native_optimization=0 panel=0 object=0 statistics=0 pass=1',
               'live=0 show=0 native_optimization=0 panel=0 object=0 statistics=0 pass=1',
               'live=1 show=1 native_optimization=0 panel=1 object=1',
               'live=1 show=0 native_optimization=0 panel=0 object=0',
               'native_optimization=1 panel=0 object=0 statistics=0 pass=1'):
    assert marker in mode_log, marker
assert not re.search(r'MODE_AUDIT.*pass=0', mode_log)
for source in ('EA/Sessivex_EA_v2_1.mq5', 'TESTS/PanelToggle/Sessivex_Mode_Check.mq5',
               'TESTS/PanelToggle/Sessivex_Quiet_Recovery.mq5'):
    log=(root / Path(source).with_suffix('.log')).read_text(encoding='utf-16')
    assert '0 errors, 0 warnings' in log
print('PASS: quiet backtest, visual backtest, optimization and simulated-live panel switch.')

source = (root / 'EA/Sessivex_EA_v2_1.mq5').read_text(encoding='utf-8-sig')
assert '#property version "2.10"' in source
assert 'void Marker(' not in source and 'ShowTradeMarkers' not in source
assert re.findall(r'^input \w+ (\w+)', source, flags=re.M)[-2:] == ['TradeComment', 'MagicNumber']
print('PASS: version, marker removal and last input order.')

assert 'input bool ShowPanel=true;' in source
assert 'panel_enabled=ShowPanel && !tester_mode;' in source
