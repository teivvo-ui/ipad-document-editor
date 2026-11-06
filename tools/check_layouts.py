"""Source-only regression tests for MiniWriter's three optional formatting layouts.

This test does not replace ARMv7 compilation or on-device interaction tests.
"""
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
panel = (root / "MWFormatPanel.m").read_text(encoding="utf-8")
header = (root / "MWFormatPanel.h").read_text(encoding="utf-8")
editor = (root / "EditorController.m").read_text(encoding="utf-8")
library = (root / "LibraryController.m").read_text(encoding="utf-8")
delegate = (root / "AppDelegate.m").read_text(encoding="utf-8")

assert "MWEditorLayoutRibbon = 0" in header
assert "MWEditorLayoutBottomPanel = 1" in header
assert "MWEditorLayoutSidebar = 2" in header
assert "@(MWEditorLayoutSidebar)" in delegate
assert "setInteger:indexPath.row forKey:MWEditorLayoutPreference" in library
assert "action:@selector(openSettings)" in library
assert "initWithDelegate:self" in editor
assert "self.formatPanel.frame=" in editor
assert "MWEditorLayoutSidebar" in editor
for method in ("renderRibbon", "renderBottom", "renderSidebar"):
    assert f"- (void){method}" in panel, method

# All visible buttons must be wired to an existing editor action, with only the
# two expansion controls handled by the panel delegate separately.
array_actions = set(re.findall(r'@\[@"[^"]+",@"([A-Za-z][A-Za-z0-9]*)",@\d+\]', panel))
inline_actions = set(re.findall(r'action:@"([A-Za-z][A-Za-z0-9]*)"', panel))
actions = array_actions | inline_actions
assert len(actions) >= 22, sorted(actions)
for action in actions - {"expandPanel", "collapsePanel"}:
    assert re.search(r"-\s*\(void\)\s*" + re.escape(action) + r"\s*\{", editor), (
        "Missing editor method for layout control:", action
    )
    assert f'@"{action}"' in editor, ("Missing whitelisted panel action:", action)

# All three modes read the same DocumentStore, ExportController and UITextView,
# rather than duplicating documents or altering the persisted format.
assert '#import "DocumentStore.h"' in editor
assert '#import "ExportController.h"' in editor
assert "[self.textView.attributedText copy]" in editor
assert "[self.textView.attributedText" in editor
assert "MWEditorLayoutPreference" in header
assert "MWEditorLayoutPreference" in library
assert "MWEditorLayoutPreference" in delegate

print(f"Three layouts, sidebar default, saved preference and {len(actions)} mapped controls verified.")
