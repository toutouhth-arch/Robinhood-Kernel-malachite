#!/usr/bin/env bash
# Robinhood Kernel - apply Robinhood changes to a GKI workspace.
#
# Usage: scripts/apply.sh <robinhood_repo_dir> <gki_common_dir> <kernel_name> <oplus_compat:y|n> <oplus_project> <power_profile:y|n>
set -euo pipefail

RH="$1"
COMMON="$2"
NAME="$3"
OPLUS="${4:-y}"
OPLUS_PROJECT="${5:-0}"
POWER="${6:-y}"

DEFCONFIG="$COMMON/arch/arm64/configs/gki_defconfig"

echo "==> Robinhood: copying drivers and headers"
mkdir -p "$COMMON/drivers/robinhood" "$COMMON/include/soc/oplus/boot"
cp -v "$RH"/drivers/robinhood/* "$COMMON/drivers/robinhood/"
cp -v "$RH"/include/soc/oplus/boot/* "$COMMON/include/soc/oplus/boot/"

echo "==> Robinhood: hooking Kconfig and Makefile"
if ! grep -q 'drivers/robinhood/Kconfig' "$COMMON/drivers/Kconfig"; then
	tac "$COMMON/drivers/Kconfig" \
		| sed '0,/^endmenu/s//endmenu\nsource "drivers\/robinhood\/Kconfig"\n/' \
		| tac > "$COMMON/drivers/Kconfig.new"
	mv "$COMMON/drivers/Kconfig.new" "$COMMON/drivers/Kconfig"
fi
grep -q 'robinhood/' "$COMMON/drivers/Makefile" || echo 'obj-y += robinhood/' >> "$COMMON/drivers/Makefile"
tail -n 4 "$COMMON/drivers/Kconfig"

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
	if [ "$OPLUS" = "y" ]; then
		echo "CONFIG_ROBINHOOD_OPLUS_COMPAT=y"
		echo "CONFIG_ROBINHOOD_OPLUS_PROJECT=$OPLUS_PROJECT"
	fi
} >> "$DEFCONFIG"
grep -n -E 'LOCALVERSION|ROBINHOOD|MODULE_SIG_PROTECT' "$DEFCONFIG"

if [ "$POWER" = "y" ]; then
	echo "==> Robinhood: power profile (less heat, longer battery)"
	sed -i -e '/CONFIG_RCU_LAZY_DEFAULT_OFF/d' -e '/CONFIG_WQ_POWER_EFFICIENT_DEFAULT/d' \
		-e '/CONFIG_DEFAULT_BBR/d' -e '/CONFIG_DEFAULT_CUBIC/d' "$DEFCONFIG"
	{
		echo ""
		echo "# Robinhood power profile"
		grep -q 'config RCU_LAZY_DEFAULT_OFF' "$COMMON/kernel/rcu/Kconfig" && \
			echo "# CONFIG_RCU_LAZY_DEFAULT_OFF is not set"
		echo "CONFIG_WQ_POWER_EFFICIENT_DEFAULT=y"
		grep -q '^CONFIG_TCP_CONG_BBR=y' "$DEFCONFIG" && echo "CONFIG_DEFAULT_BBR=y"
	} >> "$DEFCONFIG"

	WB="$COMMON/mm/page-writeback.c"
	sed -i 's|^unsigned int dirty_writeback_interval = 5 \* 100;|unsigned int dirty_writeback_interval = 15 * 100;|' "$WB"
	grep -n '^unsigned int dirty_writeback_interval' "$WB"
	grep -q 'dirty_writeback_interval = 15 \* 100' "$WB"
fi

echo "==> Robinhood: clean version string (no -dirty)"
sed -i 's/-dirty//g' "$COMMON/scripts/setlocalversion" || true
sed -i 's/check_defconfig//' "$COMMON/build.config.gki" || true

# Short uname: "6.1.157-Robinhood-v1.1" instead of
# "6.1.157-android14-11-g<sha>-Robinhood-v1.1".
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
