import json
from datetime import date, timedelta
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

GATE = Path(__file__).resolve().parents[1]/'trivy_gate.py'
PKG = 'org.springframework:spring-webmvc'


def vuln(identifier, severity='HIGH'):
    return {'VulnerabilityID': identifier, 'PkgName': PKG, 'InstalledVersion': '6.2.19', 'Severity': severity, 'Title': 't'}


def misconf(identifier, target='Dockerfile', status='FAIL'):
    return {'AVDID': identifier, 'Severity': 'HIGH', 'Title': 't', 'Message': 'm', 'Status': status}


class TrivyGateTests(unittest.TestCase):
    def invoke(self, vulns=(), packages=1, misconfigs=(), reviewed=(), waivers=(), target='Dockerfile'):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            sbom = {'Results': [{'Target': 'bom.json', 'Packages': [{'Name': 'x'}] * packages,
                                 'Vulnerabilities': list(vulns)}]}
            config = {'Results': [{'Target': target, 'Misconfigurations': list(misconfigs)}]}
            osv = {'reviewedContextualFindings': [{'id': i, 'aliases': [], 'contextualReview': {'alias': a}} for i, a in reviewed]}
            (root/'sbom.json').write_text(json.dumps(sbom))
            (root/'config.json').write_text(json.dumps(config))
            (root/'osv.json').write_text(json.dumps(osv))
            (root/'waivers.json').write_text(json.dumps({'waivers': list(waivers)}))
            run = subprocess.run([sys.executable, str(GATE), '--sbom', str(root/'sbom.json'), '--config', str(root/'config.json'),
                                  '--osv-summary', str(root/'osv.json'), '--waivers', str(root/'waivers.json'),
                                  '--output', str(root/'out.json')], capture_output=True, text=True)
            out = json.loads((root/'out.json').read_text()) if (root/'out.json').exists() else None
            return run.returncode, out

    def test_clean_report_passes(self):
        code, out = self.invoke()
        self.assertEqual(0, code)
        self.assertEqual('PASS', out['status'])

    def test_unreviewed_vulnerability_blocks(self):
        code, out = self.invoke(vulns=[vuln('CVE-2099-1')])
        self.assertEqual(1, code)
        self.assertEqual(1, out['blockingFindingCount'])

    def test_vulnerability_reviewed_by_osv_is_kept_without_blocking(self):
        code, out = self.invoke(vulns=[vuln('CVE-2026-47884')], reviewed=[('GHSA-pc63-qcmh-9cmg', 'CVE-2026-47884')])
        self.assertEqual(0, code)
        self.assertEqual('PASS_WITH_DOCUMENTED_EXCEPTIONS', out['status'])
        self.assertEqual(1, len(out['reviewedVulnerabilities']))
        self.assertEqual([], out['suppressedFindings'])

    def test_empty_inventory_is_not_a_clean_scan(self):
        code, out = self.invoke(packages=0)
        self.assertNotEqual(0, code)
        self.assertIsNone(out)

    def test_misconfiguration_blocks_without_waiver(self):
        code, out = self.invoke(misconfigs=[misconf('AVD-DS-0002')])
        self.assertEqual(1, code)
        self.assertEqual(1, len(out['blockingMisconfigurations']))

    def test_valid_waiver_keeps_finding_visible(self):
        waiver = {'id': 'AVD-DS-0002', 'target': 'Dockerfile', 'reason': 'justificado', 'expires': (date.today() + timedelta(days=5)).isoformat()}
        code, out = self.invoke(misconfigs=[misconf('AVD-DS-0002')], waivers=[waiver])
        self.assertEqual(0, code)
        self.assertEqual(1, len(out['waivedMisconfigurations']))

    def test_expired_waiver_fails(self):
        waiver = {'id': 'AVD-DS-0002', 'target': 'Dockerfile', 'reason': 'justificado', 'expires': (date.today() - timedelta(days=1)).isoformat()}
        code, out = self.invoke(misconfigs=[misconf('AVD-DS-0002')], waivers=[waiver])
        self.assertNotEqual(0, code)

    def test_waiver_without_reason_fails(self):
        waiver = {'id': 'AVD-DS-0002', 'target': 'Dockerfile', 'expires': (date.today() + timedelta(days=5)).isoformat()}
        code, out = self.invoke(misconfigs=[misconf('AVD-DS-0002')], waivers=[waiver])
        self.assertNotEqual(0, code)


if __name__ == '__main__':
    unittest.main()
