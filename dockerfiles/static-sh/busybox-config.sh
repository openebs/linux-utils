#!/bin/sh
# Produces the BusyBox .config this image is built with.
#
# It starts from `allnoconfig`, so nothing is enabled unless it is named in
# WANT below. That is what keeps the image free of cryptography: no digest
# (md5sum, sha*sum), no TLS (ssl_client, wget --https) and no crypt(3) applet
# (passwd, cryptpw, chpasswd, login, su) is ever switched on, so none of that
# code is compiled in. Subtracting them from `defconfig` would leave the same
# applet list but is far harder to audit, and `defconfig` additionally fails to
# build against current kernel headers (networking/tc.c still expects the CBQ
# qdisc, which Linux removed).
#
# Adding an applet here is a deliberate act. Check first whether it performs
# cryptography -- the verification step in the Dockerfile will fail the build
# if it does, but it only knows the applet names listed there.
set -eu

WANT="STATIC BUSYBOX FEATURE_SH_MATH
SHELL_ASH ASH ASH_OPTIMIZE_FOR_SIZE ASH_INTERNAL_GLOB ASH_ECHO ASH_PRINTF ASH_TEST ASH_CMDCMD
NC NC_EXTRA NC_110_COMPAT
DATE SLEEP TIMEOUT CHOWN CHMOD MKDIR CAT LS TEST TEST1 PRINTF ECHO"

make allnoconfig >/dev/null

for s in $WANT; do
    if grep -q "^# CONFIG_$s is not set\$" .config; then
        sed -i "s|^# CONFIG_$s is not set\$|CONFIG_$s=y|" .config
    else
        echo "CONFIG_$s=y" >> .config
    fi
done

yes "" | make oldconfig >/dev/null 2>&1

# `make oldconfig` silently drops any symbol whose dependencies are unmet, and
# a misspelled symbol name looks exactly the same as one that was dropped. Both
# have happened here: the option that gives `nc` its -z flag is NC_EXTRA, not
# FEATURE_NC_EXTRA, and the misspelling produced an image whose probes could
# not test a port at all. Fail the build rather than ship that.
rc=0
for s in $WANT; do
    grep -q "^CONFIG_$s=y\$" .config || { echo "config symbol did not stick: CONFIG_$s"; rc=1; }
done
[ "$rc" = 0 ] || exit 1

echo "busybox config: $(echo $WANT | wc -w) symbols set"
