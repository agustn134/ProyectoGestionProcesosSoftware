#!/usr/bin/env python3
"""Evalua los reportes de Trivy sin ocultar hallazgos.

- Vulnerabilidades HIGH/CRITICAL del SBOM: bloquean salvo que OSV ya las haya revisado en contexto
  (security_gate.py comprueba fuente, prueba aprobada y vigencia antes de marcarlas como revisadas).
- Configuracion (Dockerfile/IaC) HIGH/CRITICAL: bloquea salvo excepcion vigente y justificada en trivy-waivers.json.
"""
import argparse
import json
from datetime import date
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument('--sbom')
parser.add_argument('--config')
parser.add_argument('--osv-summary')
parser.add_argument('--waivers')
parser.add_argument('--output', required=True)
parser.add_argument('--module')
args = parser.parse_args()


def load(path):
    return json.loads(Path(path).read_text(encoding='utf-8-sig'))


reviewed_ids = set()
if args.osv_summary and Path(args.osv_summary).exists():
    for item in load(args.osv_summary).get('reviewedContextualFindings', []):
        reviewed_ids.add(item.get('id'))
        reviewed_ids.update(item.get('aliases', []))
        alias = item.get('contextualReview', {}).get('alias')
        if alias:
            reviewed_ids.add(alias)

waivers = []
if args.waivers and Path(args.waivers).exists():
    waivers = load(args.waivers).get('waivers', [])
for waiver in waivers:
    if not waiver.get('reason'):
        raise SystemExit('ERROR: toda excepción de Trivy requiere una justificación.')
    if date.today() > date.fromisoformat(waiver['expires']):
        raise SystemExit('ERROR: excepción de Trivy vencida: ' + waiver['id'] + '; debe reevaluarse.')

packages = 0
vulnerabilities = []
reviewed = []
if args.sbom:
    for result in load(args.sbom).get('Results', []) or []:
        packages += len(result.get('Packages', []) or [])
        for v in result.get('Vulnerabilities', []) or []:
            entry = {'id': v.get('VulnerabilityID'), 'package': v.get('PkgName'), 'version': v.get('InstalledVersion'),
                     'fixedVersion': v.get('FixedVersion'), 'severity': v.get('Severity'), 'title': v.get('Title', '')}
            if entry['id'] in reviewed_ids:
                entry['disposition'] = 'REVISADA_EN_CONTEXTO_POR_OSV'
                reviewed.append(entry)
            else:
                vulnerabilities.append(entry)
    if packages == 0:
        raise SystemExit('ERROR: inventario vacío; no puede declararse un escaneo limpio.')

misconfigs = []
waived = []
if args.config:
    for result in load(args.config).get('Results', []) or []:
        for m in result.get('Misconfigurations', []) or []:
            if m.get('Status', 'FAIL') != 'FAIL':
                continue
            entry = {'id': m.get('AVDID') or m.get('ID'), 'severity': m.get('Severity'), 'title': m.get('Title', ''),
                     'target': result.get('Target'), 'message': m.get('Message', '')}
            waiver = next((w for w in waivers if w['id'] == entry['id'] and entry['target'].endswith(w['target'])), None)
            if waiver:
                entry['disposition'] = 'EXCEPCION_JUSTIFICADA'
                entry['reason'] = waiver['reason']
                waived.append(entry)
            else:
                misconfigs.append(entry)

blocking = len(vulnerabilities) + len(misconfigs)
result = {
    'tool': 'Trivy', 'module': args.module,
    'policy': 'Bloquean HIGH y CRITICAL sin revisión contextual (dependencias) o sin excepción vigente (configuración)',
    'packageCount': packages,
    'status': 'FAIL' if blocking else ('PASS_WITH_DOCUMENTED_EXCEPTIONS' if (reviewed or waived) else 'PASS'),
    'blockingFindingCount': blocking,
    'blockingVulnerabilities': vulnerabilities, 'blockingMisconfigurations': misconfigs,
    'reviewedVulnerabilities': reviewed, 'waivedMisconfigurations': waived, 'suppressedFindings': [],
}
Path(args.output).write_text(json.dumps(result, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
print(f"Trivy: {packages} componentes, {len(vulnerabilities)} vulnerabilidades bloqueantes, "
      f"{len(reviewed)} revisadas en contexto, {len(misconfigs)} configuraciones bloqueantes, "
      f"{len(waived)} con excepción; {result['status']}")
raise SystemExit(1 if blocking else 0)
