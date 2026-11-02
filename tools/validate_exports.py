"""Validate files exported by the *running iPad app* (not synthetic fixtures)."""
from pathlib import Path
import sys
import zipfile
import xml.etree.ElementTree as ET
import subprocess
import shutil
import re

root = Path(sys.argv[1]); stem = sys.argv[2]
files = {ext: root / f'{stem}.{ext}' for ext in ('docx', 'pdf', 'rtf', 'txt')}
for file in files.values():
    assert file.is_file() and file.stat().st_size, file
with zipfile.ZipFile(files['docx']) as z:
    assert z.testzip() is None
    required = {'[Content_Types].xml', '_rels/.rels', 'word/document.xml',
                'word/numbering.xml', 'word/styles.xml', 'word/_rels/document.xml.rels'}
    assert required <= set(z.namelist())
    for name in required: ET.fromstring(z.read(name))
    doc = z.read('word/document.xml').decode('utf-8')
    for char in 'áéíóúñ¿¡': assert char in doc, char
    assert '<w:b/>' in doc and '<w:i/>' in doc and '<w:numPr>' in doc
    assert 'w:w="11906"' in doc and 'w:h="16838"' in doc
assert files['pdf'].read_bytes().startswith(b'%PDF-')
assert files['rtf'].read_bytes().startswith(b'{\\rtf')
text = files['txt'].read_text(encoding='utf-8')
for char in 'áéíóúñ¿¡': assert char in text, char
if shutil.which('pdfinfo'):
    info = subprocess.check_output(['pdfinfo', str(files['pdf'])], text=True)
    assert re.search(r'Page size:\s+595(?:\.\d+)? x 84[12](?:\.\d+)? pts', info), info
if shutil.which('pdftotext'):
    extracted = subprocess.check_output(['pdftotext', str(files['pdf']), '-'], text=True)
    for char in 'áéíóúñ¿¡': assert char in extracted, char
print('Exported DOCX/RTF/TXT structure and PDF header validated. Inspect visual fidelity in Word/LibreOffice.')
