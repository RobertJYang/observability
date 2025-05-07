import subprocess


#定制化脚本，由manifest构建时调用
class Customization():
    def __init__(self, board_name, rootfs_path):
        self.board_name = board_name
        self.rootfs_path = rootfs_path

    def __post_image_observability(self):
        subprocess.run(['/usr/bin/sudo', '/usr/bin/mv',
                        f'{self.rootfs_path}/lib/libyaml-0.so.2', f'{self.rootfs_path}/usr/lib64/libyaml-0.so.2'],
                        check=True)
        subprocess.run(['/usr/bin/sudo', '/usr/bin/mv',
                        f'{self.rootfs_path}/lib/libyaml-0.so.2.0.9', f'{self.rootfs_path}/usr/lib64/libyaml-0.so.2.0.9'],
                        check=True)
        subprocess.run(['/usr/bin/sudo', '/usr/bin/mv',
                        f'{self.rootfs_path}/lib/libyaml.la', f'{self.rootfs_path}/usr/lib64/libyaml.la'],
                        check=True)
        subprocess.run(['/usr/bin/sudo', '/usr/bin/mv',
                        f'{self.rootfs_path}/lib/libyaml.so', f'{self.rootfs_path}/usr/lib64/libyaml.so'],
                        check=True)
        subprocess.run(['/usr/bin/sudo', '/usr/bin/mv',
                        f'{self.rootfs_path}/lib/pkgconfig', f'{self.rootfs_path}/usr/lib64/pkgconfig'],
                        check=True)
        subprocess.run(['/usr/bin/sudo', '/usr/bin/ln', '-sf',
                        '/data/trust/etc/fluent-bit.conf', f'{self.rootfs_path}/etc/fluent-bit/fluent-bit.conf'],
                        check=True)

    def post_image(self):
        self.__post_image_observability()