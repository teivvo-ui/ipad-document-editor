from pathlib import Path
from struct import unpack_from
import subprocess
import sys
import tempfile
import plistlib
import os

package_dir = Path(sys.argv[1])
debs = list(package_dir.glob('*.deb'))
assert len(debs) == 1, debs
deb = debs[0]
def field(name):
    return subprocess.check_output(['dpkg-deb', '-f', str(deb), name], text=True).strip()
assert field('Package') == 'ui.teivvo.miniwriter'
assert field('Architecture') == 'iphoneos-arm'
with tempfile.TemporaryDirectory() as temp:
    subprocess.run(['dpkg-deb', '-x', str(deb), temp], check=True)
    control = Path(temp) / 'control-info'
    subprocess.run(['dpkg-deb', '-e', str(deb), str(control)], check=True)
    assert (control / 'postinst').is_file()
    app = Path(temp) / 'Applications/MiniWriter.app'
    executable = app / 'MiniWriter'
    info = plistlib.loads((app / 'Info.plist').read_bytes())
    assert info['CFBundleIdentifier'] == 'ui.teivvo.miniwriter'
    assert tuple(map(int, info['MinimumOSVersion'].split('.'))) <= (9, 3, 5)
    assert 2 in info['UIDeviceFamily']
    assert (app / 'Icon-76.png').is_file()
    raw = executable.read_bytes()
    assert raw[:4] == b'\xce\xfa\xed\xfe', 'Expected thin 32-bit Mach-O'
    cpu, subtype = unpack_from('<II', raw, 4)
    assert cpu == 12 and subtype & 0xFFFFFF == 9, (cpu, subtype)
    ncmds = unpack_from('<I', raw, 16)[0]
    offset, min_versions = 28, []
    for _ in range(ncmds):
        command, size = unpack_from('<II', raw, offset)
        assert size >= 8 and offset + size <= len(raw)
        if command == 0x25:  # LC_VERSION_MIN_IPHONEOS
            min_versions.append(unpack_from('<I', raw, offset + 8)[0])
        elif command == 0x32:  # LC_BUILD_VERSION
            platform, version = unpack_from('<II', raw, offset + 8)
            assert platform == 2
            min_versions.append(version)
        offset += size
    assert min_versions and max(min_versions) <= 0x00090300, min_versions
    # Preserve imported symbols for explicit iOS 9 runtime review.
    audit = package_dir / 'symbol-audit.txt'
    candidates = [Path(os.environ['THEOS']) / 'toolchain/linux/iphone/bin/llvm-nm', 'llvm-nm', 'nm']
    symbols = None
    for tool in candidates:
        try:
            symbols = subprocess.check_output([str(tool), '-u', str(executable)], text=True, stderr=subprocess.STDOUT)
            break
        except (FileNotFoundError, subprocess.CalledProcessError):
            continue
    assert symbols and '_UIApplicationMain' in symbols, 'Unable to audit imported symbols'
    forbidden = ['_OBJC_CLASS_$_NSTextLayoutManager', '_OBJC_CLASS_$_UIContextMenuInteraction']
    assert not any(name in symbols for name in forbidden), 'Found post-iOS-9 symbol'
    with audit.open('w', encoding='utf-8') as handle:
        handle.write(subprocess.check_output(['file', str(executable)], text=True))
        handle.write(symbols)
    print('ARMv7 Mach-O, iOS minimum, application bundle and package metadata verified:', deb)
