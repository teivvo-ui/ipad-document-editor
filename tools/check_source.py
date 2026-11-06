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
               'LibraryController.m', 'MWFormatPanel.m', 'ExportController.m', 'DOCXExporter.m', 'PDFExporter.m', 'ZIPWriter.m']:
    assert (root / source).is_file(), source
# Prevent the ARMv7 -Werror,-Wsign-compare regression seen in the first formatting build.
# NSArray.count is NSUInteger; loops comparing directly against it must use an
# unsigned index (or an explicit cast at the comparison site).
for filename in ['EditorController.m', 'LibraryController.m', 'DOCXExporter.m',
                 'DocumentStore.m', 'MWFormatPanel.m', 'ExportController.m', 'PDFExporter.m', 'ZIPWriter.m']:
    contents = (root / filename).read_text(encoding='utf-8')
    pattern = r'for\s*\(\s*NSInteger\s+\w+\s*=[^;]+;[^;]*<\s*\w+\.count'
    assert not re.search(pattern, contents), f'Signed loop index compared with NSArray.count in {filename}'

# Three layouts must share one editing engine, storage and export path.
editor = (root / 'EditorController.m').read_text(encoding='utf-8')
library = (root / 'LibraryController.m').read_text(encoding='utf-8')
panel = (root / 'MWFormatPanel.m').read_text(encoding='utf-8')
delegate = (root / 'AppDelegate.m').read_text(encoding='utf-8')
header = (root / 'MWFormatPanel.h').read_text(encoding='utf-8')
assert 'MWFormatPanel.m' in make
assert 'action:@selector(toggleFormat)' in editor
assert '[[MWFormatPanel alloc] initWithDelegate:self]' in editor
assert 'didChooseAction:(NSString *)action' in editor
assert 'self.formatPanel.frame=' in editor
assert 'MWEditorLayoutSidebar' in editor
assert 'MWEditorLayoutSidebar' in delegate and 'registerDefaults:' in delegate
assert 'MWEditorLayoutPreference' in library and 'setInteger:indexPath.row' in library
assert 'openSettings' in library and 'Apariencia del editor' in library
assert 'MWEditorLayoutPreference' in header
for method in ('renderRibbon','renderBottom','renderSidebar'):
    assert f'- (void){method}' in panel, method
for action in ('toggleBold','chooseFont','chooseSize','chooseLineSpacing',
               'chooseParagraphSpacing','increaseIndent','decreaseIndent',
               'styleNormal','styleHeading1','styleHeading2','chooseTextColor',
               'chooseHighlight','bulletList','numberedList','replaceText'):
    assert action in panel and action in editor, action
assert 'Formato · 0.2.2' not in editor

assert (root / 'tools/check_ios9_sdk.py').is_file()
print('Manual workflow, ARMv7 app target and source files verified.')
