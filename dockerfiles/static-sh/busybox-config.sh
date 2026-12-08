#!/bin/sh
# Produces the BusyBox .config for ../Dockerfile.
#
# Starts from allnoconfig, so nothing is enabled unless listed in WANT: no
# digest, TLS or crypt(3) applet is ever switched on. Subtracting them from
# defconfig would give the same applet list but is harder to audit, and
# defconfig does not build against current kernel headers anyway
# (networking/tc.c still expects the CBQ qdisc, which Linux removed).
#
# Adding an applet here is deliberate. Check first whether it does crypto.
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

# oldconfig drops a symbol whose dependencies are unmet, and a misspelled name
# looks identical. Both happened here: -z comes from NC_EXTRA, not
# FEATURE_NC_EXTRA, and the misspelling built an nc that could not test a port.
rc=0
for s in $WANT; do
    grep -q "^CONFIG_$s=y\$" .config || { echo "config symbol did not stick: CONFIG_$s"; rc=1; }
done
[ "$rc" = 0 ] || exit 1

echo "busybox config: $(echo $WANT | wc -w) symbols set"
