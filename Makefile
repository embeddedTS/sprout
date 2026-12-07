.PHONY: all install
all:

install:
	install -D -m 755 src/bin/sprout "$(DESTDIR)/usr/bin/sprout"
	install -D -m 755 src/etc/grub.d/42_sprout_no_initramfs "$(DESTDIR)/etc/grub.d/42_sprout_no_initramfs"
	install -D -m 644 src/share/boot.cmd "$(DESTDIR)/usr/share/sprout/boot.cmd"
	install -D -m 644 src/share/load.cmd "$(DESTDIR)/usr/share/sprout/load.cmd"
	install -D -m 755 src/etc/kernel/sprout-hook "$(DESTDIR)/etc/kernel/postinst.d/sprout"
	install -D -m 755 src/etc/kernel/sprout-hook "$(DESTDIR)/etc/kernel/postrm.d/sprout"
	install -D -m 755 src/etc/kernel/sprout-hook "$(DESTDIR)/etc/initramfs/post-update.d/sprout"
