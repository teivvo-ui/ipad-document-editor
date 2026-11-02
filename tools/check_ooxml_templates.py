"""Validate static OOXML package parts and optionally write a schema-test fixture.

This cannot replace validation of a DOCX produced by the running iOS app.
"""
from pathlib import Path
from io import BytesIO
import ast
import re
import sys
import zipfile
import xml.etree.ElementTree as ET

source = (Path(__file__).resolve().parents[1] / 'DOCXExporter.m').read_text(encoding='utf-8')


def objc_literal(name):
    match = re.search(r'NSString \*' + name + r' = @"((?:\\.|[^"\\])*)";', source)
    assert match, name
    return ast.literal_eval('"' + match.group(1) + '"')


document_match = re.search(
    r'NSString \*document = \[NSString stringWithFormat:@"((?:\\.|[^"\\])*)",body\];',
    source,
)
assert document_match
document = ast.literal_eval('"' + document_match.group(1) + '"').replace(
    '%@',
    '<w:p><w:pPr><w:numPr><w:ilvl w:val="0"/><w:numId w:val="2"/></w:numPr>'
    '<w:jc w:val="left"/></w:pPr><w:r><w:rPr><w:rFonts w:ascii="Georgia" '
    'w:hAnsi="Georgia"/><w:b/><w:i/><w:sz w:val="24"/></w:rPr>'
    '<w:t>á é í ó ú ñ ¿ ¡</w:t></w:r></w:p>',
)
entries = {
    '[Content_Types].xml': objc_literal('types'),
    '_rels/.rels': objc_literal('rels'),
    'word/document.xml': document,
    'word/numbering.xml': objc_literal('numbering'),
    'word/styles.xml': objc_literal('styles'),
    'word/_rels/document.xml.rels': objc_literal('wordRels'),
}
buffer = BytesIO()
with zipfile.ZipFile(buffer, 'w', compression=zipfile.ZIP_STORED) as archive:
    for name, xml in entries.items():
        ET.fromstring(xml)
        archive.writestr(name, xml.encode('utf-8'))
with zipfile.ZipFile(BytesIO(buffer.getvalue())) as archive:
    assert archive.testzip() is None
    assert set(archive.namelist()) == set(entries)
if len(sys.argv) > 1:
    Path(sys.argv[1]).write_bytes(buffer.getvalue())
print('OOXML templates: XML and ZIP package structure valid (runtime exporter not tested).')
