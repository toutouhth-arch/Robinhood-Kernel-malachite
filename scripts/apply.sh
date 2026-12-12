#!/usr/bin/env bash
# Robinhood Kernel - apply Robinhood changes to a GKI workspace.
#
# Usage: scripts/apply.sh <gki_common_dir> <kernel_name>
set -euo pipefail

COMMON="$1"
NAME="$2"

DEFCONFIG="$COMMON/arch/arm64/configs/gki_defconfig"

echo "==> Robinhood: defconfig"
sed -i -e '/^CONFIG_LOCALVERSION=/d' -e '/CONFIG_LOCALVERSION_AUTO/d' \
	-e '/CONFIG_MODULE_SIG_PROTECT/d' "$DEFCONFIG"
{
	echo ""
	echo "# Robinhood Kernel"
	echo "CONFIG_LOCALVERSION=\"$NAME\""
	echo "# CONFIG_LOCALVERSION_AUTO is not set"
	# Stock GKI modules on the phone are signed with Google's key, not ours.
	echo "# CONFIG_MODULE_SIG_PROTECT is not set"
} >> "$DEFCONFIG"
grep -n -E 'LOCALVERSION|MODULE_SIG_PROTECT' "$DEFCONFIG"

echo "==> Robinhood: clean version string (no -dirty)"
sed -i 's/-dirty//g' "$COMMON/scripts/setlocalversion" || true
sed -i 's/check_defconfig//' "$COMMON/build.config.gki" || true

# Short uname: "6.1.157-Robinhood-v1.0" instead of
# "6.1.157-android14-11-g<sha>-Robinhood-v1.0".
SLV="$COMMON/scripts/setlocalversion"
if [ -n "$NAME" ] && [ ! -f "$SLV.orig" ]; then
	mv "$SLV" "$SLV.orig"
	cat > "$SLV" <<EOF
#!/bin/sh
out=\$("\$(dirname "\$0")/setlocalversion.orig" "\$@") || exit \$?
name='$NAME'
case "\$out" in
*"\$name"*) echo "\${out%%-*}\${name}\${out#*"\$name"}" ;;
*) echo "\$out" ;;
esac
EOF
	chmod +x "$SLV" "$SLV.orig"
fi

echo "==> Robinhood: done"
