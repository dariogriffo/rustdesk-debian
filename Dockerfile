FROM debian:bookworm

ARG rustdesk_VERSION
ARG BUILD_VERSION
ARG FULL_VERSION
ARG ARCH
ARG RUSTDESK_RELEASE
ARG RUSTDESK_DEPENDS

RUN mkdir -p /output/DEBIAN

# Upstream's .deb payload, extracted by build_debian.sh: the Flutter app in
# /usr/share/rustdesk, libdrmtap in /usr/lib/rustdesk, the .desktop files,
# icons and the systemd unit template in /usr/share/rustdesk/files/systemd
COPY ${RUSTDESK_RELEASE}/usr /output/usr/

# Upstream's postinst creates these two at install time (unowned by dpkg);
# here they are package files, same paths and contents. The unit's ExecStop
# gets the absolute pkill path, as upstream's postinst does with sed.
RUN mkdir -p /output/usr/bin /output/usr/lib/systemd/system \
    && ln -s /usr/share/rustdesk/rustdesk /output/usr/bin/rustdesk \
    && sed 's|^ExecStop=pkill |ExecStop=/usr/bin/pkill |' \
         /output/usr/share/rustdesk/files/systemd/rustdesk.service \
         > /output/usr/lib/systemd/system/rustdesk.service \
    && grep -q '^ExecStart=/usr/bin/rustdesk --service$' /output/usr/lib/systemd/system/rustdesk.service \
    && ! grep -q '^ExecStop=pkill' /output/usr/lib/systemd/system/rustdesk.service
RUN mkdir -p /output/usr/share/doc/rustdesk

COPY output/DEBIAN/control /output/DEBIAN/
COPY output/DEBIAN/postinst /output/DEBIAN/postinst
COPY output/DEBIAN/prerm /output/DEBIAN/prerm
COPY output/DEBIAN/postrm /output/DEBIAN/postrm
COPY output/copyright /output/usr/share/doc/rustdesk/
COPY output/changelog.Debian /output/usr/share/doc/rustdesk/
COPY output/README.md /output/usr/share/doc/rustdesk/

RUN sed -i "s/FULL_VERSION/$FULL_VERSION/" /output/usr/share/doc/rustdesk/changelog.Debian
RUN sed -i "s/rustdesk_VERSION/$rustdesk_VERSION/" /output/DEBIAN/control
RUN sed -i "s/BUILD_VERSION/$BUILD_VERSION/" /output/DEBIAN/control
RUN sed -i "s/SUPPORTED_ARCHITECTURES/$ARCH/" /output/DEBIAN/control
RUN sed -i "s/RUSTDESK_DEPENDS/$RUSTDESK_DEPENDS/" /output/DEBIAN/control

# COPY keeps the host's file modes (a 002 umask gives group-writable files)
RUN chmod -R u=rwX,go=rX /output \
    && chmod 755 /output/usr/share/rustdesk/rustdesk /output/usr/share/rustdesk/files/polkit \
                 /output/usr/lib/rustdesk/libdrmtap.so.0.* \
                 /output/DEBIAN/postinst /output/DEBIAN/prerm /output/DEBIAN/postrm

RUN dpkg-deb -Zxz --build /output /rustdesk_${FULL_VERSION}.deb
