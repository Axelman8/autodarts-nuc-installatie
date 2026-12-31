#!/usr/bin/env bash
# Installeer Autodarts Headless, Autodarts Play en 180 Hitters op Ubuntu Desktop.
set -Eeuo pipefail

fail() { printf 'FOUT: %s\n' "$*" >&2; exit 1; }
say() { printf '\n==> %s\n' "$*"; }

if [[ ${EUID} -ne 0 ]]; then
  exec sudo /usr/bin/bash "$0" "$@"
fi
[[ -n ${SUDO_USER:-} && ${SUDO_USER} != root ]] || fail 'Start vanuit de normale Autodarts-gebruiker met sudo.'
[[ $(dpkg --print-architecture) == amd64 ]] || fail 'Deze versie ondersteunt Ubuntu Desktop op 64-bit Intel/AMD (amd64). Voor ARM is een afzonderlijk 180 Hitters-pakket nodig.'
[[ -f /etc/os-release ]] || fail 'Ubuntu is niet herkend.'
. /etc/os-release
[[ ${ID:-} == ubuntu ]] || fail 'Dit herstel is alleen getest voor Ubuntu.'
[[ ${VERSION_ID:-} == 22.04 || ${VERSION_ID:-} == 24.04 ]] || fail 'Deze versie is getest op Ubuntu Desktop 22.04 en 24.04.'
[[ -d /usr/share/xsessions || -d /usr/share/wayland-sessions ]] || fail 'Een grafische Ubuntu Desktop-sessie is nodig voor Autodarts Play en 180 Hitters.'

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

# Gebruik het officiele Linux-pakket van 180 Hitters als er nog geen aparte
# broninstallatie voor deze gebruiker bestaat. Die broninstallatie heeft een
# eigen server op dezelfde poort en mag niet dubbel gestart worden.
if [[ -f $target_home/.local/share/oche-darts/server.py ]] &&
   as_user systemctl --user is-active --quiet oche-darts.service; then
  say 'Bestaande 180 Hitters broninstallatie behouden'
else
  say '180 Hitters downloaden en installeren of bijwerken'
  hitters_package="$tmpdir/DartsApp-Ubuntu-Debian-amd64.deb"
  hitters_checksum="$hitters_package.sha256"
  hitters_base=https://github.com/Axelman8/180-hitters/releases/latest/download
  curl --fail --location --show-error --silent --retry 3 \
    "$hitters_base/DartsApp-Ubuntu-Debian-amd64.deb" -o "$hitters_package"
  curl --fail --location --show-error --silent --retry 3 \
    "$hitters_base/DartsApp-Ubuntu-Debian-amd64.deb.sha256" -o "$hitters_checksum"
  (cd "$tmpdir" && sha256sum --check "$(basename "$hitters_checksum")") || fail 'De 180 Hitters download heeft niet de verwachte controlesom.'
  [[ $(dpkg-deb -f "$hitters_package" Package) == dartsapp ]] || fail 'Het gedownloade pakket is geen 180 Hitters.'
  [[ $(dpkg-deb -f "$hitters_package" Architecture) == amd64 ]] || fail 'Verkeerde architectuur voor 180 Hitters.'
  hitters_new_version=$(dpkg-deb -f "$hitters_package" Version)
  hitters_old_version=$(dpkg-query -W -f='${Version}' dartsapp 2>/dev/null || true)
  if [[ -z $hitters_old_version ]] || dpkg --compare-versions "$hitters_new_version" gt "$hitters_old_version"; then
    apt-get install -y --no-install-recommends "$hitters_package"
  else
    printf '180 Hitters %s is al bijgewerkt.\n' "$hitters_old_version"
  fi
  systemctl is-active --quiet dartsapp.service || fail 'De 180 Hitters service draait niet.'

  # 1.9.91 kan na een Detection-timeout of bouncer de camerabeurt verliezen.
  # Gebruik uitsluitend de geteste upstream-correctie op bekende pakketversies.
  hitters_installed_version=$(dpkg-query -W -f='${Version}' dartsapp 2>/dev/null || true)
  if [[ $hitters_installed_version == 1.9.91 ]]; then
    bridge=/usr/lib/dartsapp/autodarts_bridge.py
    bridge_original_sha=9579bed25d5ab8b141afd250d4fe77991eda74d184c6479f2413959f4e42f2f0
    bridge_previous_sha=ee4cedb39391d6e7a1584bed0dac9f981548a42e5ce2577c4c902c797cc6bc44
    bridge_fixed_sha=5b572c6ed7badba13d28042b7fd5b1684b8b13ec061fc464080c45649701d845
    bridge_current_sha=$(sha256sum "$bridge" | cut -d' ' -f1)
    if [[ $bridge_current_sha == "$bridge_original_sha" || $bridge_current_sha == "$bridge_previous_sha" ]]; then
      say '180 Hitters camera-correctie voor versie 1.9.91 installeren'
      bridge_download="$tmpdir/autodarts_bridge.py"
      curl --fail --location --show-error --silent --retry 3 \
        https://raw.githubusercontent.com/Axelman8/180-hitters/34f129b46c91b6ee6995fb5c6dc99713f92caf65/autodarts_bridge.py \
        -o "$bridge_download"
      printf '%s  %s\n' "$bridge_fixed_sha" "$bridge_download" | sha256sum --check - \
        || fail 'De 180 Hitters camera-correctie heeft niet de verwachte controlesom.'
      cp -a -- "$bridge" "$backup_dir/autodarts_bridge.before.py"
      install -m 644 "$bridge_download" "$bridge"
      systemctl restart dartsapp.service
    elif [[ $bridge_current_sha != "$bridge_fixed_sha" ]]; then
      say 'Aangepaste 180 Hitters-installatie gevonden; camera-correctie overgeslagen'
    fi

    # Het NUC-scherm moet tijdens bediening op de telefoon de partij tonen.
    # Werk alleen de ongewijzigde 1.9.91-schermbestanden bij.
    for screen_file in menu.js app.js; do
      case $screen_file in
        menu.js)
          screen_original_sha=0e76898f4a92f09a51840506280448d016103d48ebc924530fc08e7d6ea75a23
          screen_fixed_sha=d68d90b5bbedfaee78948f06c619887e09998556754eef625b4314dbea8431c6 ;;
        app.js)
          screen_original_sha=0247345f94a6a0bcf735eb678eaebf92efd5421b9628f0ac51b52baaf11a598d
          screen_fixed_sha=dc7cb4a8d6bbe980e9a5c5ebe6100387a16432caf8ea8ec92efd403031793836 ;;
      esac
      screen_target="/usr/lib/dartsapp/dist/$screen_file"
      screen_current_sha=$(sha256sum "$screen_target" | cut -d' ' -f1)
      if [[ $screen_current_sha == "$screen_original_sha" ]]; then
        say "180 Hitters NUC-scherm bijwerken: $screen_file"
        screen_download="$tmpdir/$screen_file"
        curl --fail --location --show-error --silent --retry 3 \
          "https://raw.githubusercontent.com/Axelman8/180-hitters/5789cb41f0dd905531d49d288ee5221b936d5b5b/dist/$screen_file" \
          -o "$screen_download"
        printf '%s  %s\n' "$screen_fixed_sha" "$screen_download" | sha256sum --check - \
          || fail "De 180 Hitters schermcorrectie voor $screen_file heeft niet de verwachte controlesom."
        cp -a -- "$screen_target" "$backup_dir/$screen_file.before"
        install -m 644 "$screen_download" "$screen_target"
      elif [[ $screen_current_sha != "$screen_fixed_sha" ]]; then
        say "Aangepast 180 Hitters schermbestand $screen_file gevonden; correctie overgeslagen"
      fi
    done
  fi

  hitters_ready=false
  for (( i=0; i<30; i++ )); do
    if curl --fail --silent --max-time 2 http://127.0.0.1:8765/api/state >/dev/null 2>&1; then
      hitters_ready=true
      break
    fi
    sleep 1
  done
  [[ $hitters_ready == true ]] || fail '180 Hitters reageert niet op poort 8765.'
fi

if { dpkg-query -W -f='${Status}' dartsapp 2>/dev/null | grep -qx 'install ok installed'; } ||
   [[ -x /usr/bin/dartsapp || -f $target_home/.local/share/oche-darts/server.py ]]; then
  say 'Bestaande 180 Hitters als gemaximaliseerd venster instellen'
  hitters_launcher="$target_home/.local/bin/180-hitters-window"
  install -d -m 755 -o "$target_user" -g "$(id -gn "$target_user")" "$target_home/.local/bin"

  # Een al goed ingestelde starter kan extra schermrotatie of andere lokale
  # instellingen bevatten. Laat die daarom staan.
  if [[ ! -f $hitters_launcher ]] ||
     ! grep -q -- '--app=' "$hitters_launcher" ||
     ! grep -q 'maximized_vert,maximized_horz' "$hitters_launcher"; then
    if [[ -f $hitters_launcher ]]; then
      cp -a -- "$hitters_launcher" "$backup_dir/180-hitters-window"
    fi
    hitters_browser=/usr/bin/google-chrome-stable
    hitters_profile="$target_home/.local/share/180-hitters/browser-profile"
    if [[ -d $target_home/snap/chromium/common/180-hitters-profile && -x /usr/bin/chromium-browser ]]; then
      hitters_browser=/usr/bin/chromium-browser
      hitters_profile="$target_home/snap/chromium/common/180-hitters-profile"
    elif [[ -d $target_home/snap/chromium/common/oche-profile && -x /usr/bin/chromium-browser ]]; then
      hitters_browser=/usr/bin/chromium-browser
      hitters_profile="$target_home/snap/chromium/common/oche-profile"
    elif [[ -d /var/lib/dartsapp/kiosk-$target_uid/browser-profile ]]; then
      hitters_profile="/var/lib/dartsapp/kiosk-$target_uid/browser-profile"
    elif [[ -d $target_home/.local/share/oche-darts/browser-profile ]]; then
      hitters_profile="$target_home/.local/share/oche-darts/browser-profile"
    fi
    install -d -m 700 -o "$target_user" -g "$(id -gn "$target_user")" "$hitters_profile"
    {
      printf '#!/usr/bin/env bash\nset -u\n'
      printf 'browser=%q\nprofile=%q\n' "$hitters_browser" "$hitters_profile"
      cat <<'HITTERS_LAUNCHER'
url=http://127.0.0.1:8765
if [[ -f $HOME/.config/oche-display.sh ]]; then
  bash "$HOME/.config/oche-display.sh"
fi
for (( i=0; i<30; i++ )); do
  curl --fail --silent --max-time 2 "$url/api/state" >/dev/null 2>&1 && break
  sleep 1
done
"$browser" --app="$url" --start-maximized --no-first-run \
  --no-default-browser-check --password-store=basic \
  --disable-session-crashed-bubble --user-data-dir="$profile" &
browser_pid=$!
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
HITTERS_LAUNCHER
    } > "$hitters_launcher"
    chown "$target_user:$(id -gn "$target_user")" "$hitters_launcher"
    chmod 755 "$hitters_launcher"
  fi

  # Houd de venstermodus ook in de 180 Hitters bediening consistent.
  for mode_dir in "/var/lib/dartsapp/kiosk-$target_uid" "$target_home/.local/share/oche-darts"; do
    if [[ -d $mode_dir ]]; then
      touch "$mode_dir/.windowed-mode"
      chown "$target_user:$(id -gn "$target_user")" "$mode_dir/.windowed-mode"
    fi
  done

  rewrite_hitters_shortcut() {
    local entry=$1 temp_file
    cp -a -- "$entry" "$backup_dir/180-$(basename "$(dirname "$entry")")-$(basename "$entry")"
    temp_file=$(mktemp "$tmpdir/hitters-desktop.XXXXXX")
    awk -v launcher="$hitters_launcher" '
      { sub(/\r$/, "") }
      /^\[Desktop Entry\]$/ { main=1 }
      /^\[/ && $0 != "[Desktop Entry]" { main=0 }
      main && /^Exec=/ { print "Exec=\"" launcher "\""; next }
      { print }
    ' "$entry" > "$temp_file"
    cat "$temp_file" > "$entry"
    chown "$target_user:$(id -gn "$target_user")" "$entry"
  }

  # Verander alleen bestaande autostartbestanden. Een uitgeschakelde
  # 180 Hitters autostart blijft uit.
  for entry in "$autostart_dir/180-hitters.desktop" \
               "$autostart_dir/dartsapp.desktop" \
               "$autostart_dir/oche-darts.desktop"; do
    [[ ! -f $entry ]] || rewrite_hitters_shortcut "$entry"
  done

  hitters_desktop_found=false
  for entry in "$desktop_dir/180-hitters.desktop" \
               "$desktop_dir/180-Hitters.desktop" \
               "$desktop_dir/dartsapp.desktop"; do
    if [[ -f $entry ]]; then
      rewrite_hitters_shortcut "$entry"
      as_user gio set "$entry" metadata::trusted true || true
      hitters_desktop_found=true
    fi
  done
  if [[ $hitters_desktop_found == false ]]; then
    cat > "$desktop_dir/180-Hitters.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Name=180 Hitters
Exec="$hitters_launcher"
Icon=applications-games
Terminal=false
Categories=Game;
DESKTOP
    chown "$target_user:$(id -gn "$target_user")" "$desktop_dir/180-Hitters.desktop"
    chmod 755 "$desktop_dir/180-Hitters.desktop"
    as_user gio set "$desktop_dir/180-Hitters.desktop" metadata::trusted true || true
  fi

  hitters_menu_found=false
  applications_dir="$target_home/.local/share/applications"
  install -d -m 755 -o "$target_user" -g "$(id -gn "$target_user")" "$applications_dir"
  for entry in "$applications_dir/180-hitters.desktop" \
               "$applications_dir/dartsapp.desktop"; do
    if [[ -f $entry ]]; then
      rewrite_hitters_shortcut "$entry"
      hitters_menu_found=true
    fi
  done
  if [[ $hitters_menu_found == false ]]; then
    menu_name=180-hitters.desktop
    [[ ! -f /usr/share/applications/dartsapp.desktop ]] || menu_name=dartsapp.desktop
    cat > "$applications_dir/$menu_name" <<DESKTOP
[Desktop Entry]
Type=Application
Name=180 Hitters
Exec="$hitters_launcher"
Icon=applications-games
Terminal=false
Categories=Game;
DESKTOP
    chown "$target_user:$(id -gn "$target_user")" "$applications_dir/$menu_name"
    chmod 644 "$applications_dir/$menu_name"
  fi
else
  say '180 Hitters is niet geinstalleerd; bestaande Play-installatie blijft beschikbaar'
fi

say 'Klaar'
printf 'Chrome: %s\n' "$(google-chrome-stable --version)"
printf 'Autodarts Headless: %s\n' "$(as_user "$target_home/.local/bin/ad" --version)"
printf 'Back-up: %s\n' "$backup_dir"
printf 'Herstart de computer om Autodarts Play te controleren. De eerste keer kan aanmelden bij Autodarts Play nodig zijn.\n'
printf 'Bestaande camera-instellingen en browserprofielen blijven bewaard. Koppel elk klantbord met het eigen Autodarts-account.\n'

