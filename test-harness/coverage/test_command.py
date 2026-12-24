"""Exercise the coverage CLI with the real standalone suites in a disposable project."""

from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as ET


class CoverageCommand(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        workspace = tempfile.TemporaryDirectory()
        cls.addClassCleanup(workspace.cleanup)
        cls.root = Path(workspace.name)
        for directory in ("models", "test-harness/tests", "test-harness/testbox", "test-harness/coverage"):
            shutil.copytree(directory, cls.root / directory)

    def run_command(self, expected_error="", edit=None):
        runner = Path("test-harness/coverage/Run.bx")
        source = runner.read_text()
        if edit:
            self.assertIn(edit[0], source)
            source = source.replace(*edit)
        (self.root / runner).write_text(source)
        result = subprocess.run(
            [shutil.which("boxlang"), "--bx-config", "test-harness/coverage/profile.json", str(runner)],
            cwd=self.root, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace",
        )
        if expected_error:
            self.assertNotEqual(result.returncode, 0)
            self.assertIn(expected_error, result.stdout, result.stdout[-2000:])
        else:
            self.assertEqual(result.returncode, 0, result.stdout[-2000:])

    def test_rejects_omitted_model(self):
        self.run_command("Missing coverage: models/Scanner.cfc",
                         ("enabled: true", 'enabled: true, blacklist: "/models/Scanner.cfc"'))

    def test_rejects_disabled_capture(self):
        self.run_command("Coverage disabled", ("enabled: true", "enabled: false"))

    def test_rejects_empty_integration_discovery(self):
        self.run_command("No passing tests in integration", (', "tests.specs.integration"', ""))

    def test_cannot_reuse_previous_report(self):
        self.run_command()
        output = self.root / ".artifacts/coverage"
        models = {p.relative_to(self.root).as_posix() for p in (self.root / "models").rglob("*.cfc")}
        xml = ET.parse(output / "cobertura.xml")
        self.assertEqual({c.get("filename") for c in xml.findall(".//class")}, models)
        records = (output / "lcov.info").read_text().splitlines()
        sources = {Path(s[3:]).relative_to(self.root).as_posix() for s in records if s.startswith("SF:")}
        self.assertEqual(sources, models)
        for key, field in [("LH:", "lines-covered"), ("LF:", "lines-valid")]:
            total = sum(int(s[3:]) for s in records if s.startswith(key))
            self.assertGreater(total, 0)
            self.assertEqual(str(total), xml.getroot().get(field))
        for model in models:
            self.assertIn(model, (output / "summary.md").read_text())
            self.assertTrue((output / "html" / (model + ".html")).stat().st_size)

        self.run_command("lcov.info", ("outputPath: output & \"/lcov.info\"", 'outputPath: ""'))

    def test_rejects_failing_example(self):
        spec = self.root / "test-harness/tests/specs/unit/FailureSpec.cfc"
        spec.write_text('''component extends="testbox.system.BaseSpec" {
            function run() {
                describe("coverage", function() {
                    it("fails", function() { expect(false).toBeTrue(); });
                });
            }
        }''')
        self.addCleanup(spec.unlink)
        self.run_command("Standalone tests failed")

    def test_rejects_uncompilable_model(self):
        model = self.root / "models/Broken.cfc"
        model.write_text("component { function broken(")
        self.addCleanup(model.unlink)
        self.run_command("Broken.cfc")


if __name__ == "__main__":
    unittest.main()
