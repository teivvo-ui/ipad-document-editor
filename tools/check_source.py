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
# Prevent the ARMv7 -Werror,-Wsign-compare regression seen in the first formatting build.
# NSArray.count is NSUInteger; loops comparing directly against it must use an
# unsigned index (or an explicit cast at the comparison site).
for filename in ['EditorController.m', 'LibraryController.m', 'DOCXExporter.m',
                 'DocumentStore.m', 'ExportController.m', 'PDFExporter.m', 'ZIPWriter.m']:
    contents = (root / filename).read_text(encoding='utf-8')
    pattern = r'for\s*\(\s*NSInteger\s+\w+\s*=[^;]+;[^;]*<\s*\w+\.count'
    assert not re.search(pattern, contents), f'Signed loop index compared with NSArray.count in {filename}'

# The iOS 9 experimental overlay once reserved space but did not show tools.
# Aa must use a real, anchored UIKit action sheet; never resurrect the empty bar.
editor = (root / 'EditorController.m').read_text(encoding='utf-8')
assert 'action:@selector(toggleFormat)' in editor
assert 'Formato · 0.2.2' in editor
assert 'self.formatBar.hidden=YES;' in editor
assert 'self.formatBar.hidden=!(self.formatExpanded' not in editor
assert 'preferredStyle:UIAlertControllerStyleActionSheet' in editor
assert 'p.sourceView=self.view;' in editor
assert 'p.sourceView=self.formatBar;' not in editor
for selector in ('chooseTextTools', 'chooseParagraph', 'chooseStyles', 'chooseMore'):
    assert f'@selector({selector})' in editor, selector

assert (root / 'tools/check_ios9_sdk.py').is_file()
print('Manual workflow, ARMv7 app target and source files verified.')
