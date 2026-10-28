#!/usr/bin/python3
"""Integration tests using real ukify, fdtoverlay and EFI signing tools.
Run on Debian 13 with systemd-boot-efi:arm64, systemd-ukify,
device-tree-compiler, sbsigntool, openssl and python3-pefile installed.
"""
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
import pefile

HELPER = Path(__file__).resolve().parents[1] / 'src/libexec/sprout/uki'


def run(*args):
    return subprocess.run([str(a) for a in args], check=True, capture_output=True)


class UkiTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        r = self.root
        (r / 'kernel').write_bytes(Path('/usr/lib/systemd/boot/efi/linuxaa64.efi.stub').read_bytes())
        (r / 'initrd').write_bytes(b'test initrd payload')
        (r / 'cmdline').write_text('console=ttyAMA0')
        (r / 'os-release').write_text('ID=sprout-test\n')
        self.compile('base', '/dts-v1/; / { compatible = "sprout,test", "sprout,soc"; model = "base"; };')
        self.compile('other', '/dts-v1/; / { compatible = "sprout,other"; model = "wrong"; };')
        for name in ('first', 'second'):
            self.compile(name, '/dts-v1/; /plugin/; / { fragment@0 { target-path = "/"; __overlay__ { model = "' + name + '"; }; }; };')
        (r / 'dtbs').write_text(f'{r}/other.dtb\n{r}/base.dtb\n')
        (r / 'overlays').write_text(f'# ordered\n{r}/first.dtb\n{r}/second.dtb\n')
        run('openssl', 'req', '-new', '-x509', '-newkey', 'rsa:2048', '-nodes',
            '-subj', '/CN=Sprout test/', '-keyout', r / 'db.key', '-out', r / 'db.crt', '-days', '1')
        self.config = dict(mode='efi-uki', compatible='sprout,test', dtbs=str(r / 'dtbs'),
                           overlays=str(r / 'overlays'), cmdline=str(r / 'cmdline'),
                           os_release=str(r / 'os-release'), efi_mount=str(r / 'esp'),
                           private_key=str(r / 'db.key'), certificate=str(r / 'db.crt'))
        self.save_config()

    def compile(self, name, text):
        src = self.root / f'{name}.dts'
        src.write_text(text)
        run('dtc', '-@', '-I', 'dts', '-O', 'dtb', '-o', src.with_suffix('.dtb'), src)

    def save_config(self):
        (self.root / 'boot.conf').write_text('\n'.join(f'{k} = {json.dumps(v)}' for k, v in self.config.items()))

    def install(self, success=True):
        p = subprocess.run([str(HELPER), '--config', str(self.root / 'boot.conf'), '1.0',
                            str(self.root / 'kernel'), str(self.root / 'initrd')], capture_output=True)
        self.assertEqual(p.returncode == 0, success, p.stdout.decode() + p.stderr.decode())
        if success:
            return json.loads((self.root / 'esp/sprout/1.0.json').read_text())

    def state(self):
        return {str(p): hashlib.sha256(p.read_bytes()).hexdigest()
                for p in (self.root / 'esp').rglob('*') if p.is_file() and p.name != '.sprout.lock'}

    def test_order_and_base_reuse(self):
        first = self.install()
        image = self.root / 'esp/EFI/Linux' / first['image']
        self.assertEqual(len([s for s in pefile.PE(str(image)).sections if s.Name == b'.dtbauto']), 2)
        kernel_section = next(s for s in pefile.PE(str(image)).sections if s.Name.rstrip(b'\0') == b'.linux')
        signed_kernel = self.root / 'signed-kernel'
        signed_kernel.write_bytes(kernel_section.get_data()[:kernel_section.Misc_VirtualSize])
        run('sbverify', '--cert', self.root / 'db.crt', signed_kernel)
        addon = Path(str(image) + '.extra.d/50-sprout-dtb.addon.efi')
        dt = next(s.get_data() for s in pefile.PE(str(addon)).sections if s.Name == b'.dtbauto')
        (self.root / 'extracted.dtb').write_bytes(dt)
        self.assertEqual(run('fdtget', self.root / 'extracted.dtb', '/', 'model').stdout.strip(), b'second')
        run('sbverify', '--cert', self.root / 'db.crt', addon)
        (self.root / 'overlays').write_text(f'{self.root}/second.dtb\n{self.root}/first.dtb\n')
        second = self.install()
        self.assertEqual(first['image_sha256'], second['image_sha256'])
        self.assertNotEqual(first['addon_sha256'], second['addon_sha256'])
        self.compile('first', '/dts-v1/; /plugin/; / { fragment@0 { target-path = "/"; __overlay__ { model = "edited"; }; }; };')
        third = self.install()
        self.assertEqual(second['base_id'], third['base_id'])
        self.assertNotEqual(second['addon_sha256'], third['addon_sha256'])

    def test_changed_kernel_and_base_dtb(self):
        first = self.install()
        kernel = self.root / 'kernel'
        kernel.write_bytes(kernel.read_bytes() + b'updated kernel')
        second = self.install()
        self.assertNotEqual(first['base_id'], second['base_id'])
        self.compile('base', '/dts-v1/; / { compatible = "sprout,test"; revision = <2>; };')
        third = self.install()
        self.assertNotEqual(second['base_id'], third['base_id'])
        self.assertNotEqual(second['addon_sha256'], third['addon_sha256'])

    def test_failed_merge_preserves_previous(self):
        self.install()
        before = self.state()
        self.compile('second', '/dts-v1/; /plugin/; / { fragment@0 { target-path = "/nonexistent"; __overlay__ { broken; }; }; };')
        self.install(success=False)
        self.assertEqual(before, self.state())

    def test_failed_signing_preserves_previous(self):
        self.install()
        before = self.state()
        (self.root / 'db.key').write_text('invalid private key')
        self.install(success=False)
        self.assertEqual(before, self.state())

    def test_no_match_and_missing_key(self):
        self.config['compatible'] = 'sprout,missing'
        self.save_config()
        self.install(success=False)
        self.assertFalse((self.root / 'esp').exists())
        self.config['compatible'] = 'sprout,test'
        self.save_config()
        (self.root / 'db.key').unlink()
        self.install(success=False)
        self.assertFalse((self.root / 'esp').exists())

    def test_unmatched_firmware_compatible_without_overlays_uses_firmware_dtb(self):
        self.config['compatible'] = 'qemu,dynamic-board'
        # Some kernel packages contain duplicate first compatibles for board
        # DTBs. ukify includes these for systemd-stub to select at boot.
        dtbs = self.root / 'dtbs'
        dtbs.write_text(dtbs.read_text() + f'{self.root}/base.dtb\n')
        (self.root / 'overlays').write_text('')
        self.save_config()
        result = self.install()
        self.assertIsNone(result['addon_sha256'])
        self.assertTrue((self.root / 'esp/EFI/Linux' / result['image']).is_file())

        # Overlays still need a matching base DTB for the merged addon.
        (self.root / 'overlays').write_text('board.dtbo\n')
        self.install(success=False)

    def test_remove_overlays_leaves_no_stale_addon(self):
        first = self.install()
        (self.root / 'overlays').write_text('')
        second = self.install()
        self.assertEqual(first['image_sha256'], second['image_sha256'])
        self.assertIsNone(second['addon_sha256'])
        extra = self.root / 'esp/EFI/Linux' / (second['image'] + '.extra.d')
        self.assertEqual(list(extra.iterdir()), [])


if __name__ == '__main__':
    unittest.main()
