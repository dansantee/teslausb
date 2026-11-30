#!/bin/bash -eu
#
# Checks that a fresh install sets up this fork (dansantee/teslausb), not upstream, and that
# setup applies the Pi tuning. Runs anywhere with bash and grep, from a checkout of this repo:
#   tests/install-defaults-test.sh

here=$(cd "$(dirname "$0")/.." && pwd)
cd "$here"

failures=0
function check () {
  local what="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]
  then
    echo "ok   - $what"
  else
    echo "FAIL - $what: expected '$expected', got '$actual'"
    failures=$((failures + 1))
  fi
}

# Nothing fetches this repo's own files from upstream. (Other marcone repos, such as the
# prebuilt rsync and teslausb-webui downloads, are separate projects and stay.)
upstream=$(grep -rn 'githubusercontent.com/marcone/teslausb/' setup pi-gen-sources run || true)
check "no setup script fetches from marcone/teslausb" "" "$upstream"

# Every place that defaults REPO points at the fork.
defaults=$(grep -rhoE 'REPO=\$\{REPO:-[^}]*\}' setup pi-gen-sources run | sort -u)
check "REPO defaults to dansantee everywhere" 'REPO=${REPO:-dansantee}' "$defaults"
check "the sample config names the fork" "1" "$(grep -c '^# export REPO=dansantee$' pi-gen-sources/00-teslausb-tweaks/files/teslausb_setup_variables.conf.sample)"
check "diagnostics only warns about a repo other than the fork" "1" "$(grep -c '"$REPO" != "dansantee"' setup/pi/setup-teslausb)"

# install.sh fetches everything through $RAW, and every file it names exists in this repo.
install=setup/generic/install.sh
check "install.sh builds its URLs from REPO and BRANCH" "1" \
  "$(grep -c '^RAW="https://raw.githubusercontent.com/$REPO/teslausb/$BRANCH"$' "$install")"
missing=""
count=0
for path in $(grep -oE '\$RAW/[^ "]+' "$install" | sed 's@^\$RAW/@@' | sort -u)
do
  count=$((count + 1))
  [ -f "$path" ] || missing="$missing $path"
done
check "install.sh fetches 5 files" "5" "$count"
check "every file install.sh fetches exists" "" "$missing"
check "the resize re-run hook keeps REPO and BRANCH" "1" "$(grep -c 'REPO=\$REPO BRANCH=\$BRANCH bash' "$install")"

# Pi tuning: Wi-Fi power saving off, ModemManager off.
check "setup turns Wi-Fi power saving off" "1" \
  "$(grep -c "printf '\[connection\]\\\\nwifi.powersave = 2\\\\n' > /etc/NetworkManager/conf.d/99-wifi-powersave-off.conf" setup/pi/setup-teslausb)"
# Subcommands such as `setup-teslausb diagnose` and `upgrade` run on a read-only root, so the
# write must come after they've been dispatched, i.e. only in a full setup run.
dispatch=$(grep -n 'command=cmd_\$1' setup/pi/setup-teslausb | cut -d: -f1)
powersave=$(grep -n 'wifi.powersave = 2' setup/pi/setup-teslausb | cut -d: -f1)
check "the Wi-Fi write comes after subcommand dispatch" "yes" "$([ -n "$dispatch" ] && [ -n "$powersave" ] && [ "$powersave" -gt "$dispatch" ] && echo yes || echo "no ($powersave vs $dispatch)")"
check "setup masks ModemManager" "1" "$(grep -c '^systemctl mask ModemManager' setup/pi/make-root-fs-readonly.sh)"

# install.sh turns Wi-Fi power saving off itself, before its first reboot, so SSH is usable
# while setup runs. Runs the real function against a temp dir and a fake iw.
# Anchored to the start of the resize logic (rootpart=), since the shrink path can reboot through
# debian-resizefs.sh before install.sh's own `reboot` line.
check "install.sh turns Wi-Fi power saving off before any resize or reboot" "yes" \
  "$(call=$(grep -n '^disable_wifi_powersave$' "$install" | cut -d: -f1); start=$(grep -n '^rootpart=' "$install" | head -1 | cut -d: -f1); [ -n "$call" ] && [ -n "$start" ] && [ "$call" -lt "$start" ] && echo yes || echo "no ($call vs $start)")"
eval "$(sed -n '/^function disable_wifi_powersave/,/^}/p' "$install")"
ps_dir=$(mktemp -d)
mkdir "$ps_dir/conf.d" "$ps_dir/bin"
printf '#!/bin/bash\necho "$*" > "%s/iw-args"\n' "$ps_dir" > "$ps_dir/bin/iw"
chmod +x "$ps_dir/bin/iw"
(NM_CONF_DIR="$ps_dir/conf.d" PATH="$ps_dir/bin:$PATH" disable_wifi_powersave)
check "install.sh writes the same drop-in as setup" "$(printf '[connection]\nwifi.powersave = 2')" "$(cat "$ps_dir/conf.d/99-wifi-powersave-off.conf" 2> /dev/null)"
check "install.sh tells iw to stop power saving" "dev wlan0 set power_save off" "$(cat "$ps_dir/iw-args" 2> /dev/null)"
printf '#!/bin/bash\nexit 1\n' > "$ps_dir/bin/iw"
check "a failing iw and a missing NetworkManager don't stop install.sh" "0" \
  "$(set -e; NM_CONF_DIR="$ps_dir/none" PATH="$ps_dir/bin:$PATH" disable_wifi_powersave; echo $?)"
rm -rf "$ps_dir"

# The boot command line loads dwc2 only, not g_ether: a 2021 Model 3 failed to pick up the drive
# after the Pi swapped from the g_ether network device to it. Runs the real function on samples.
eval "$(sed -n '/^function fix_cmdline_txt_modules_load/,/^}/p' setup/pi/setup-teslausb)"
function setup_progress () { :; }
CMDLINE_PATH=$(mktemp)
trap 'rm -f "$CMDLINE_PATH"' EXIT
function cmdline_after () {
  printf '%s\n' "$1" > "$CMDLINE_PATH"
  fix_cmdline_txt_modules_load
  cat "$CMDLINE_PATH"
}
check "g_ether is removed from an upstream-style command line" "root=X rootwait modules-load=dwc2 fsck.mode=auto ro" \
  "$(cmdline_after 'root=X rootwait modules-load=dwc2,g_ether fsck.mode=auto ro')"
check "dwc2 is added when nothing is loaded" "root=X rootwait ro modules-load=dwc2" "$(cmdline_after 'root=X rootwait ro')"
check "a command line that only loads dwc2 is left alone" "root=X modules-load=dwc2 ro" "$(cmdline_after 'root=X modules-load=dwc2 ro')"

# SSH marks its packets like other traffic, so access points that starve Wi-Fi's background queue
# don't stall logins
check "setup turns off sshd's background-priority marking" "1" \
  "$(grep -c '^  echo "IPQoS none" > /etc/ssh/sshd_config.d/teslausb-ipqos.conf$' setup/pi/configure-ssh.sh)"

# archiveloop sources envsetup.sh, whose config check writes and runs /tmp/checksetupconf. The
# unit has DefaultDependencies=no, so without an explicit order it can start before /tmp is mounted
# or while systemd-tmpfiles-setup empties /tmp at boot (Debian's tmp.conf has "D /tmp"); either way
# the file vanishes and archiveloop exits once with "Error in ...conf" (seen on the Pi 2026-11-29).
teslausb_unit=$(sed -n '/^cat << EOF > \/lib\/systemd\/system\/teslausb.service$/,/^EOF$/p' setup/pi/configure.sh)
check "the archiveloop service starts after /tmp is mounted" "1" \
  "$(grep -cE '^After=(.* )?tmp\.mount( |$)' <<< "$teslausb_unit")"
check "the archiveloop service starts after the boot-time /tmp cleanup" "1" \
  "$(grep -cE '^After=(.* )?systemd-tmpfiles-setup\.service( |$)' <<< "$teslausb_unit")"

for f in "$install" setup/pi/setup-teslausb setup/pi/configure-ssh.sh setup/pi/envsetup.sh setup/pi/make-root-fs-readonly.sh pi-gen-sources/00-teslausb-tweaks/files/rc.local
do
  check "$f parses" "0" "$(bash -n "$f" > /dev/null 2>&1; echo $?)"
done

if [ "$failures" -ne 0 ]
then
  echo "$failures failed"
  exit 1
fi
echo "all passed"
