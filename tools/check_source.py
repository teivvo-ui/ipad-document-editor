from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
workflow = (root / '.github/workflows/build.yml').read_text(encoding='utf-8')
assert re.search(r'(?m)^on:\s*\n\s+workflow_dispatch:\s*$', workflow)
assert not re.search(r'(?m)^\s+(push|pull_request|schedule|repository_dispatch|workflow_run):', workflow)
make = (root / 'Makefile').read_text(encoding='utf-8')
assert re.search(r'(?m)^ARCHS\s*:?=\s*armv7\s*$', make)
assert 'APPLICATION_NAME = MiniWriter' in make
for name in ['UIKit', 'Foundation', 'CoreGraphics']:
    assert name in make
for source in ['main.m', 'AppDelegate.m', 'DocumentStore.m', 'EditorController.m',
               'LibraryController.m', 'ExportController.m', 'DOCXExporter.m', 'PDFExporter.m', 'ZIPWriter.m']:
    assert (root / source).is_file(), source
assert (root / 'tools/check_ios9_sdk.py').is_file()
print('Manual workflow, ARMv7 app target and source files verified.')
