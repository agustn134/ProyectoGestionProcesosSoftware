import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

GATE = Path(__file__).resolve().parents[1]/'semgrep_gate.py'


class SemgrepGateTests(unittest.TestCase):
    def invoke(self, severities=(), scanned=('a.java',)):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            raw = {'version': '1.0', 'errors': [], 'paths': {'scanned': list(scanned)},
                   'results': [{'check_id': 'regla-%d' % i, 'path': 'a.java', 'start': {'line': i + 1},
                                'extra': {'severity': s, 'message': 'm'}} for i, s in enumerate(severities)]}
            (root/'semgrep.json').write_text(json.dumps(raw))
            run = subprocess.run([sys.executable, str(GATE), '--report', str(root/'semgrep.json'),
                                  '--output', str(root/'out.json')], capture_output=True, text=True)
            out = json.loads((root/'out.json').read_text()) if (root/'out.json').exists() else None
            return run.returncode, out

    def test_without_findings_passes(self):
        code, out = self.invoke()
        self.assertEqual(0, code)
        self.assertEqual('PASS', out['status'])

    def test_error_severity_blocks(self):
        code, out = self.invoke(['ERROR', 'WARNING'])
        self.assertEqual(1, code)
        self.assertEqual(1, out['blockingFindingCount'])
        self.assertEqual(2, out['findingCount'])

    def test_warning_is_kept_but_does_not_block(self):
        code, out = self.invoke(['WARNING', 'INFO'])
        self.assertEqual(0, code)
        self.assertEqual(2, out['findingCount'])

    def test_no_scanned_files_is_not_a_clean_scan(self):
        code, out = self.invoke(scanned=())
        self.assertNotEqual(0, code)
        self.assertIsNone(out)


if __name__ == '__main__':
    unittest.main()
