import json
from pathlib import Path
import subprocess
import sys
import unittest


class MetadataTest(unittest.TestCase):
    def test_addon_metadata_without_lua(self):
        script = Path(__file__).resolve().parents[1] / "check.py"
        completed = subprocess.run(
            [sys.executable, "-I", str(script), "--metadata"], capture_output=True, check=True,
        )
        data = json.loads(completed.stdout)
        self.assertTrue(data["ok"])
        self.assertFalse(data["lua_checked"])
        self.assertEqual(data["addon"]["interface"], "16001")
        self.assertEqual(data["addon"]["files"], len(data["addon"]["load_order"]))
        self.assertIn("RummageDB", data["addon"]["saved_variables"])
        self.assertNotIn(b"tests/run.py", completed.stderr)


if __name__ == "__main__":
    unittest.main()
