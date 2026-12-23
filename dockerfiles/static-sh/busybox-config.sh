#!/bin/sh
# Produces the BusyBox .config for ../Dockerfile.
#
# allnoconfig plus WANT, so no digest, TLS or crypt(3) applet is ever switched
# on. Check an applet does no crypto before adding it here.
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

# oldconfig silently drops an unmet or misspelled symbol; that built an nc
# with no -z once.
rc=0
for s in $WANT; do
    grep -q "^CONFIG_$s=y\$" .config || { echo "config symbol did not stick: CONFIG_$s"; rc=1; }
done
[ "$rc" = 0 ] || exit 1

echo "busybox config: $(echo $WANT | wc -w) symbols set"
