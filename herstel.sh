#!/usr/bin/env bash
# Installeer Autodarts Headless en herstel Autodarts Play op een Ubuntu NUC.
set -Eeuo pipefail

fail() { printf 'FOUT: %s\n' "$*" >&2; exit 1; }
say() { printf '\n==> %s\n' "$*"; }

if [[ ${EUID} -ne 0 ]]; then
  exec sudo /usr/bin/bash "$0" "$@"
fi
[[ -n ${SUDO_USER:-} && ${SUDO_USER} != root ]] || fail 'Start vanuit de normale Autodarts-gebruiker met sudo.'
[[ $(dpkg --print-architecture) == amd64 ]] || fail 'Dit herstel is alleen bedoeld voor Ubuntu op een x86-64 NUC.'
[[ -f /etc/os-release ]] || fail 'Ubuntu is niet herkend.'
. /etc/os-release
[[ ${ID:-} == ubuntu ]] || fail 'Dit herstel is alleen getest voor Ubuntu.'

target_user=$SUDO_USER
target_home=$(getent passwd "$target_user" | cut -d: -f6)
[[ -n $target_home && -d $target_home ]] || fail 'De thuismap van de gebruiker ontbreekt.'
[[ -x /usr/bin/apt-get ]] || fail 'apt-get ontbreekt.'
stamp=$(date +%Y%m%d-%H%M%S)
backup_dir="$target_home/autodarts-kiosk-backup-$stamp"
install -d -m 700 -o "$target_user" -g "$(id -gn "$target_user")" "$backup_dir"

say 'Google Chrome downloaden en installeren'
tmpdir=$(mktemp -d)
trap 'rm -rf -- "$tmpdir"' EXIT
apt-get update -qq
apt-get install -y curl ca-certificates wmctrl
curl --fail --location --show-error --silent --retry 3 \
  https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb \
  -o "$tmpdir/google-chrome-stable.deb"
[[ $(dpkg-deb -f "$tmpdir/google-chrome-stable.deb" Package) == google-chrome-stable ]] || fail 'Het gedownloade pakket is geen Google Chrome Stable.'
[[ $(dpkg-deb -f "$tmpdir/google-chrome-stable.deb" Architecture) == amd64 ]] || fail 'Verkeerde pakketarchitectuur.'
apt-get install -y "$tmpdir/google-chrome-stable.deb"
command -v google-chrome-stable >/dev/null || fail 'Google Chrome is niet ge�nstalleerd.'

say 'Autodarts Headless installeren'
headless_installer="$tmpdir/autodarts-headless-install.sh"
curl --fail --location --show-error --silent --retry 3 \
  https://autodarts.sh -o "$headless_installer"
[[ -s $headless_installer ]] || fail 'De officiele headless installer kon niet worden gedownload.'
chmod 755 "$tmpdir"
chmod 644 "$headless_installer"

# De oude systeemservice mag niet tegelijk met de nieuwe gebruikersservice draaien.
legacy_unit=/etc/systemd/system/autodarts.service
legacy_updater=/etc/systemd/system/autodartsupdater.service
if [[ -f $legacy_unit ]]; then
  systemctl disable --now autodarts.service || true
  cp -a "$legacy_unit" "$backup_dir/autodarts-legacy.service"
  rm -f -- "$legacy_unit"
fi
if [[ -f $legacy_updater ]]; then
  systemctl disable --now autodartsupdater.service || true
  cp -a "$legacy_updater" "$backup_dir/autodartsupdater-legacy.service"
  rm -f -- "$legacy_updater"
fi
systemctl daemon-reload

target_uid=$(id -u "$target_user")
loginctl enable-linger "$target_user"
systemctl start "user@${target_uid}.service"
as_user() {
  runuser -u "$target_user" -- env HOME="$target_home" \
    XDG_RUNTIME_DIR="/run/user/$target_uid" "$@"
}
as_user /usr/bin/bash "$headless_installer" --headless
[[ -x $target_home/.local/bin/ad ]] || fail 'Autodarts Headless is niet geinstalleerd.'

# Sommige oudere installers vervangen autodarts door Detection 1.x. Gebruik altijd
# de aparte headless-opdracht ad voor de service en de updater.
headless_binary="$target_home/.local/share/autodarts/autodarts"
[[ -x $headless_binary ]] || fail 'De headless executable ontbreekt.'
if [[ -e $target_home/.local/bin/autodarts || -L $target_home/.local/bin/autodarts ]]; then
  cp -a "$target_home/.local/bin/autodarts" "$backup_dir/autodarts-command-before"
  rm -f -- "$target_home/.local/bin/autodarts"
fi
ln -sfn ../share/autodarts/autodarts "$target_home/.local/bin/autodarts"
chown -h "$target_user:$(id -gn "$target_user")" "$target_home/.local/bin/autodarts"
service_dir="$target_home/.config/systemd/user"
install -d -m 755 -o "$target_user" -g "$(id -gn "$target_user")" "$service_dir"
if [[ -f $service_dir/autodarts.service ]]; then
  cp -a "$service_dir/autodarts.service" "$backup_dir/autodarts-user-before.service"
fi
cat > "$service_dir/autodarts.service" <<'SERVICE'
[Unit]
Description=Autodarts Headless
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=%h/.local/bin/ad run
Restart=on-failure
RestartSec=5

[Install]
WantedBy=default.target
SERVICE
chown "$target_user:$(id -gn "$target_user")" "$service_dir/autodarts.service"
as_user systemctl --user daemon-reload
as_user systemctl --user enable --now autodarts.service
as_user systemctl --user restart autodarts.service
[[ $(as_user systemctl --user is-active autodarts.service) == active ]] || fail 'Autodarts Headless draait niet.'
service_pid=$(as_user systemctl --user show autodarts.service -p MainPID --value)
[[ $service_pid =~ ^[1-9][0-9]*$ ]] || fail 'Autodarts Headless heeft geen proces.'
[[ $(readlink -f "/proc/$service_pid/exe") == "$headless_binary" ]] || fail 'De service gebruikt niet de headless versie.'

say 'Bestaande Autodarts-browserstart veilig bewaren'
autostart_dir="$target_home/.config/autostart"
install -d -m 755 -o "$target_user" -g "$(id -gn "$target_user")" "$autostart_dir"

# Schakel alleen autostartbestanden uit die duidelijk Autodarts Play openen.
shopt -s nullglob
for entry in "$autostart_dir"/*.desktop; do
  if grep -Eiq '^Name=.*autodarts|^Exec=.*(play\.autodarts\.(com|io)|start-autodarts-browser)' "$entry"; then
    mv -- "$entry" "$backup_dir/$(basename "$entry")"
  fi
done

# Verberg verouderde algemene menu-opties die nog Chromium of Detection 1.x starten.
if [[ -f /usr/share/applications/autodarts-browser.desktop ]]; then
  cp -a /usr/share/applications/autodarts-browser.desktop "$backup_dir/autodarts-browser.desktop"
  rm -f /usr/share/applications/autodarts-browser.desktop
fi

launcher=/usr/local/bin/start-autodarts-browser.sh
if [[ -e $launcher ]]; then
  cp -a -- "$launcher" "$backup_dir/start-autodarts-browser.sh"
fi

say 'Autodarts Play als verstelbaar venster instellen'
cat > "$launcher" <<'LAUNCHER'
#!/usr/bin/env bash
set -u
url=https://play.autodarts.com

# Geef het netwerk en de lokale Autodarts-service tijd om op te komen.
for (( i=0; i<60; i++ )); do
  if curl --fail --silent --show-error --head --max-time 5 "$url" >/dev/null 2>&1; then
    break
  fi
  sleep 2
done

/usr/bin/google-chrome-stable \
  --password-store=basic \
  --no-first-run \
  --no-default-browser-check \
  --disable-session-crashed-bubble \
  --app="$url" \
  --start-maximized &
browser_pid=$!
# Chrome kan een eerder bewaarde venstergrootte herstellen. Maximaliseer
# daarom ook het daadwerkelijke venster zodra het is aangemaakt.
for (( i=0; i<100; i++ )); do
  window_id=$(wmctrl -lp 2>/dev/null | awk -v pid="$browser_pid" '$3 == pid {print $1; exit}')
  if [[ -n $window_id ]]; then
    wmctrl -ir "$window_id" -b add,maximized_vert,maximized_horz
    break
  fi
  kill -0 "$browser_pid" 2>/dev/null || break
  sleep 0.2
done
wait "$browser_pid"
LAUNCHER
chmod 755 "$launcher"

cat > "$autostart_dir/autodarts-kiosk.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Name=Autodarts Play
Comment=Start Autodarts Play in een verstelbaar venster
Exec=/usr/local/bin/start-autodarts-browser.sh
Terminal=false
X-GNOME-Autostart-enabled=true
DESKTOP
chown "$target_user:$(id -gn "$target_user")" "$autostart_dir/autodarts-kiosk.desktop"
chmod 644 "$autostart_dir/autodarts-kiosk.desktop"

# Toon vensterknoppen ook bij een Ubuntu-bureaublad met touchscreen.
as_user env DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$target_uid/bus" \
  gsettings set org.gnome.desktop.wm.preferences button-layout \
  'appmenu:minimize,maximize,close'

say 'Headless updater op het bureaublad zetten'
for old_updater in \
  "$target_home/Desktop/autodarts-updater.desktop" \
  "$target_home/Desktop/Autodarts-Updater.desktop" \
  "$target_home/.local/share/applications/autodarts-updater.desktop" \
  "$target_home/.local/share/applications/Autodarts-Updater.desktop"; do
  if [[ -f $old_updater ]]; then
    cp -a "$old_updater" "$backup_dir/$(basename "$(dirname "$old_updater")")-$(basename "$old_updater")"
    rm -f -- "$old_updater"
  fi
done
updater="$target_home/.local/bin/update-autodarts-headless.sh"
cat > "$updater" <<'UPDATER'
#!/usr/bin/env bash
set -euo pipefail
finish() { printf '\nDruk op Enter om dit venster te sluiten...'; read -r _ || true; }
trap finish EXIT
printf 'Autodarts Headless updater\nHuidige versie: %s\n\n' "$("$HOME/.local/bin/ad" --version)"
"$HOME/.local/bin/ad" update
systemctl --user restart autodarts.service
systemctl --user is-active --quiet autodarts.service
printf '\nKlaar. Versie: %s\n' "$("$HOME/.local/bin/ad" --version)"
UPDATER
chown "$target_user:$(id -gn "$target_user")" "$updater"
chmod 755 "$updater"
desktop_dir="$target_home/Desktop"
install -d -m 755 -o "$target_user" -g "$(id -gn "$target_user")" "$desktop_dir"
cat > "$desktop_dir/Autodarts-Headless-Updater.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=Autodarts Headless Updater
Exec=/usr/bin/gnome-terminal -- $updater
Icon=system-software-update
Terminal=false
Categories=Utility;
DESKTOP
chown "$target_user:$(id -gn "$target_user")" "$desktop_dir/Autodarts-Headless-Updater.desktop"
chmod 755 "$desktop_dir/Autodarts-Headless-Updater.desktop"
as_user gio set "$desktop_dir/Autodarts-Headless-Updater.desktop" metadata::trusted true || true

say 'Klaar'
printf 'Chrome: %s\n' "$(google-chrome-stable --version)"
printf 'Autodarts Headless: %s\n' "$(as_user "$target_home/.local/bin/ad" --version)"
printf 'Back-up: %s\n' "$backup_dir"
printf 'Herstart de NUC om Autodarts Play te controleren. De eerste keer kan aanmelden bij Autodarts Play nodig zijn.\n'
printf 'Bestaande camera-instellingen en browserprofielen blijven bewaard. Koppel elk klantbord met het eigen Autodarts-account.\n'

