#!/usr/bin/env python3
"""Falla si Semgrep reporta hallazgos de severidad ERROR o si no analizo ningun archivo.
Los hallazgos WARNING e INFO se conservan en el resumen pero no bloquean."""
import argparse
import json
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument('--report', required=True)
parser.add_argument('--output', required=True)
parser.add_argument('--module')
args = parser.parse_args()

data = json.loads(Path(args.report).read_text(encoding='utf-8-sig'))
scanned = data.get('paths', {}).get('scanned', [])
if not scanned:
    raise SystemExit('ERROR: Semgrep no analizó ningún archivo; no puede declararse un escaneo limpio.')

findings = []
for item in data.get('results', []):
    extra = item.get('extra', {})
    findings.append({
        'rule': item.get('check_id'),
        'severity': extra.get('severity', 'INFO'),
        'path': item.get('path'),
        'line': item.get('start', {}).get('line'),
        'message': extra.get('message', ''),
        'cwe': extra.get('metadata', {}).get('cwe', []),
    })
counts = {'ERROR': 0, 'WARNING': 0, 'INFO': 0}
for finding in findings:
    counts[finding['severity']] = counts.get(finding['severity'], 0) + 1
blocking = counts.get('ERROR', 0)
result = {
    'tool': 'Semgrep',
    'version': data.get('version'),
    'rules': ['p/java', 'p/owasp-top-ten'],
    'filesScanned': len(scanned),
    'analysisErrors': len(data.get('errors', [])),
    'findingCount': len(findings),
    'countsBySeverity': counts,
    'policy': 'Bloquean los hallazgos ERROR; WARNING e INFO se conservan sin ocultarse',
    'status': 'FAIL' if blocking else 'PASS',
    'blockingFindingCount': blocking,
    'findings': sorted(findings, key=lambda f: (f['severity'], f['path'] or '', f['line'] or 0)),
}
Path(args.output).write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f"Semgrep: {len(scanned)} archivos, {len(findings)} hallazgos "
      f"(ERROR {counts.get('ERROR', 0)}, WARNING {counts.get('WARNING', 0)}, INFO {counts.get('INFO', 0)}); {result['status']}")
raise SystemExit(1 if blocking else 0)
