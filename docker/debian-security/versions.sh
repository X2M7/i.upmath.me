# Inputs for independently tested, source-only Debian rebuilds.
case "$1" in
  x11) src=libx11; ver=2:1.8.12-1; folder=libx11-1.8.12; packages="libx11-6 libx11-data" ;;
  acl) src=acl; ver=2.4.0-1; folder=acl-2.4.0; packages="libacl1" ;;
  util-linux) src=util-linux; ver=2.42.4-1; folder=util-linux-2.42.4; packages="bsdutils libblkid1 liblastlog2-2 libmount1 libsmartcols1 libuuid1 login util-linux" ;;
  *) echo "Unsupported source rebuild: $1" >&2; exit 2 ;;
esac
