.PHONY: all install
all:

install:
	install -D -m 755 src/bin/sprout "$(DESTDIR)/usr/bin/sprout"
	ln -sf sprout "$(DESTDIR)/usr/bin/update-sprout"
	install -D -m 644 src/share/sprout/boot.cmd "$(DESTDIR)/usr/share/sprout/boot.cmd"
	install -D -m 644 src/share/sprout/boot.its "$(DESTDIR)/usr/share/sprout/boot.its"
	install -D -m 644 src/share/sprout/dispatch.cmd "$(DESTDIR)/usr/share/sprout/dispatch.cmd"
	install -m 644 src/share/sprout/initramfs.cmd src/share/sprout/overlays.cmd "$(DESTDIR)/usr/share/sprout/"
	install -d "$(DESTDIR)/usr/share/sprout/boards.d"
	install -m 644 src/share/sprout/boards.d/*.cmd "$(DESTDIR)/usr/share/sprout/boards.d/"
	install -D -m 644 src/etc/sprout.conf "$(DESTDIR)/etc/sprout.conf"
	install -D -m 755 src/etc/kernel/sprout-hook "$(DESTDIR)/etc/kernel/postinst.d/sprout"
	install -D -m 755 src/etc/kernel/sprout-hook "$(DESTDIR)/etc/kernel/postrm.d/sprout"
	install -D -m 755 src/etc/kernel/sprout-hook "$(DESTDIR)/etc/initramfs/post-update.d/sprout"
