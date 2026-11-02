"""Check that the main APIs used by Mini Writer are declared by iOS 9.3 headers."""
import os
from pathlib import Path

sdk = Path(os.environ['IOS9_SDK']) if 'IOS9_SDK' in os.environ else Path(os.environ['THEOS']) / 'sdks/iPhoneOS9.3.sdk'
headers = sdk / 'System/Library/Frameworks/UIKit.framework/Headers'
required = {
    'NSAttributedString.h': ['NSRTFTextDocumentType', 'dataFromRange:', 'initWithData:'],
    'UITextView.h': ['allowsEditingTextAttributes', 'typingAttributes', 'textStorage'],
    'NSLayoutManager.h': ['ensureLayoutForTextContainer:', 'drawGlyphsForGlyphRange:'],
    'UIResponder.h': ['keyCommandWithInput:', 'keyCommands'],
    'UIActivityViewController.h': ['UIActivityViewController'],
    'UIGraphics.h': ['UIGraphicsBeginPDFContextToData'],
    'UIFont.h': ['systemFontOfSize:(CGFloat)fontSize weight:'],
    'UIPopoverPresentationController.h': ['sourceView', 'sourceRect'],
}
for filename, tokens in required.items():
    contents = (headers / filename).read_text()
    for token in tokens:
        assert token in contents, (filename, token)
print('Core editor, keyboard, export and share APIs found in iOS 9.3 headers.')
