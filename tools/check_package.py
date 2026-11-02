from pathlib import Path
from struct import unpack_from
import subprocess
import sys
import tempfile
import plistlib
import shlex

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
    # Use a versioned LLVM tool from Ubuntu, not GNU nm (which cannot read Mach-O).
    audit = package_dir / 'symbol-audit.txt'
    command = ['/usr/bin/llvm-nm-14', '--undefined-only', '--format=posix', str(executable)]
    print('Symbol audit command:', shlex.join(command), flush=True)
    try:
        result = subprocess.run(command, capture_output=True, text=True)
    except OSError as exc:
        raise RuntimeError(f'Symbol audit could not start {shlex.join(command)}: {exc}') from exc
    print('Symbol audit exit code:', result.returncode, flush=True)
    if result.stderr:
        print('Symbol audit stderr:\n' + result.stderr, file=sys.stderr, flush=True)
    if result.returncode:
        raise RuntimeError(
            f'Symbol audit failed (exit {result.returncode}) for {shlex.join(command)}; '
            f'stdout={result.stdout!r}; stderr={result.stderr!r}'
        )
    symbols = result.stdout
    imports = set()
    for line in symbols.splitlines():
        fields = line.split()
        if len(fields) < 2 or fields[1] not in ('U', 'w'):
            raise RuntimeError(f'Unexpected llvm-nm undefined-symbol record: {line!r}')
        imports.add(fields[0])
    if not imports:
        raise RuntimeError(f'{shlex.join(command)} returned no undefined symbols; stdout={symbols!r}')
    if '_UIApplicationMain' not in imports:
        raise RuntimeError('Missing _UIApplicationMain in imported Mach-O symbols: ' + ', '.join(sorted(imports)))
    forbidden = ['_OBJC_CLASS_$_NSTextLayoutManager', '_OBJC_CLASS_$_UIContextMenuInteraction']
    found = sorted(set(forbidden) & imports)
    if found:
        raise RuntimeError('Found post-iOS-9 imported symbols: ' + ', '.join(found))
    with audit.open('w', encoding='utf-8') as handle:
        handle.write(subprocess.check_output(['file', str(executable)], text=True))
        handle.write('Command: ' + shlex.join(command) + '\n')
        handle.write('Exit code: ' + str(result.returncode) + '\n')
        handle.write(symbols)
    print('ARMv7 Mach-O, iOS minimum, application bundle and package metadata verified:', deb)
