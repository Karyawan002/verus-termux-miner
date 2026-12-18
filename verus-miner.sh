#!/data/data/com.termux/files/usr/bin/sh
# Verus Termux Miner + local monitoring (no pool website needed)
# Miner engine: Primo ARM Miner (VerusHash 2.3), installed from primolab.dev
set -u

APP_DIR="$HOME/.verus-miner"
CONFIG="$APP_DIR/config.env"
LOG="$APP_DIR/miner.log"
PIDFILE="$APP_DIR/miner.pid"
WATCH_PIDFILE="$APP_DIR/watchdog.pid"
STARTED_FILE="$APP_DIR/started_at"
mkdir -p "$APP_DIR"

# Defaults (overridden by config.env)
WALLET=""
WORKER="oppo"
POOL="stratum+tcp://ap.luckpool.net:3956"
THREADS=4
MAX_TEMP=45
MIN_BATTERY=20
AUTO_RESTART=1

load_config() {
  [ -f "$CONFIG" ] && . "$CONFIG"
}
save_config() {
  umask 077
  cat > "$CONFIG" <<EOF
WALLET='$WALLET'
WORKER='$WORKER'
POOL='$POOL'
THREADS=$THREADS
MAX_TEMP=$MAX_TEMP
MIN_BATTERY=$MIN_BATTERY
AUTO_RESTART=$AUTO_RESTART
EOF
  chmod 600 "$CONFIG"
}

miner_bin() {
  if command -v primo-arm-miner >/dev/null 2>&1; then command -v primo-arm-miner;
  elif [ -x "$HOME/.local/bin/primo-arm-miner" ]; then echo "$HOME/.local/bin/primo-arm-miner";
  elif [ -x "$PREFIX/bin/primo-arm-miner" ]; then echo "$PREFIX/bin/primo-arm-miner";
  else echo ""; fi
}

is_running() {
  [ -f "$PIDFILE" ] || return 1
  pid=$(cat "$PIDFILE" 2>/dev/null || echo "")
  [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null
}

battery_json() {
  command -v termux-battery-status >/dev/null 2>&1 && termux-battery-status 2>/dev/null || echo ""
}
battery_temp() {
  battery_json | sed -n 's/.*"temperature": *\([0-9.]*\).*/\1/p' | head -1
}
battery_pct() {
  battery_json | sed -n 's/.*"percentage": *\([0-9]*\).*/\1/p' | head -1
}
battery_status() {
  battery_json | sed -n 's/.*"status": *"\([^"]*\)".*/\1/p' | head -1
}

setup() {
  load_config
  echo "=== Setup Verus Miner ==="
  echo "Butuh alamat wallet Verus (VRSC) awalan R. Jangan pakai alamat exchange."
  printf "Alamat wallet VRSC [%s]: " "$WALLET"; read -r v; [ -n "$v" ] && WALLET="$v"
  case "$WALLET" in
    R?????????????????????????????????) ;;
    *) echo "Alamat tidak valid: harus 34 karakter dan diawali R."; exit 1 ;;
  esac
  printf "Nama worker [%s]: " "$WORKER"; read -r v; [ -n "$v" ] && WORKER=$(echo "$v" | tr -cd 'A-Za-z0-9_-')
  echo "Pilih pool:"
  echo " 1) Luckpool Asia-Pacific ap.luckpool.net:3956 (default)"
  echo " 2) Luckpool Asia-Pacific SSL ap.luckpool.net:3958"
  echo " 3) Verus Pool pool.verus.io:9998"
  echo " 4) Custom stratum URL"
  printf "Pilihan [1]: "; read -r c
  case "${c:-1}" in
    1) POOL="stratum+tcp://ap.luckpool.net:3956" ;;
    2) POOL="stratum+ssl://ap.luckpool.net:3958" ;;
    3) POOL="stratum+tcp://pool.verus.io:9998" ;;
    4) printf "Stratum URL: "; read -r POOL ;;
    *) echo "Pilihan tidak dikenal, pakai default."; POOL="stratum+tcp://ap.luckpool.net:3956" ;;
  esac
  cores=$(nproc 2>/dev/null || echo 4)
  echo "CPU terdeteksi: $cores core. Untuk HP utama disarankan 4 thread agar tidak terlalu panas."
  printf "Thread mining [%s]: " "$THREADS"; read -r v; [ -n "$v" ] && THREADS="$v"
  printf "Berhenti otomatis jika suhu baterai >= derajat C [%s]: " "$MAX_TEMP"; read -r v; [ -n "$v" ] && MAX_TEMP="$v"
  printf "Berhenti jika baterai <= persen dan tidak charging [%s]: " "$MIN_BATTERY"; read -r v; [ -n "$v" ] && MIN_BATTERY="$v"
  save_config
  echo "Config tersimpan di $CONFIG"
}

install_miner() {
  if [ -n "$(miner_bin)" ]; then echo "Miner sudah terpasang: $(miner_bin)"; return 0; fi
  echo "Memasang Primo ARM Miner dari primolab.dev (installer resmi, verifikasi SHA-256)..."
  pkg install -y curl termux-api >/dev/null 2>&1 || true
  curl -fsSL https://primolab.dev/install.sh | sh
  [ -n "$(miner_bin)" ] || { echo "Miner gagal terpasang."; exit 1; }
}

start_miner() {
  load_config
  [ -n "$WALLET" ] || { echo "Belum setup. Jalankan: verus-miner setup"; exit 1; }
  install_miner
  if is_running; then echo "Miner sudah jalan (PID $(cat "$PIDFILE"))."; return 0; fi
  command -v termux-wake-lock >/dev/null 2>&1 && termux-wake-lock
  bin=$(miner_bin)
  echo "[$(date '+%F %T')] START pool=$POOL worker=$WORKER threads=$THREADS" >> "$LOG"
  nohup "$bin" -a verus -o "$POOL" -u "$WALLET.$WORKER" -p x -t "$THREADS" >> "$LOG" 2>&1 &
  echo $! > "$PIDFILE"
  date +%s > "$STARTED_FILE"
  echo "Mining jalan. PID $(cat "$PIDFILE")"
  echo "Monitor: verus-miner monitor   Log: verus-miner log"
  # watchdog: restart if crash, stop if too hot / low battery
  if [ "$AUTO_RESTART" = "1" ]; then
    nohup "$0" watchdog >/dev/null 2>&1 &
    echo $! > "$WATCH_PIDFILE"
  fi
}

stop_miner() {
  if [ -f "$WATCH_PIDFILE" ]; then kill "$(cat "$WATCH_PIDFILE")" 2>/dev/null; rm -f "$WATCH_PIDFILE"; fi
  if is_running; then kill "$(cat "$PIDFILE")" 2>/dev/null; sleep 2; kill -9 "$(cat "$PIDFILE")" 2>/dev/null; fi
  rm -f "$PIDFILE"
  command -v termux-wake-unlock >/dev/null 2>&1 && termux-wake-unlock
  echo "[$(date '+%F %T')] STOP" >> "$LOG"
  echo "Miner berhenti."
}

watchdog() {
  load_config
  while :; do
    sleep 60
    temp=$(battery_temp); pct=$(battery_pct); st=$(battery_status)
    if [ -n "$temp" ]; then
      hot=$(awk -v t="$temp" -v m="$MAX_TEMP" 'BEGIN{print (t>=m)?1:0}')
      if [ "$hot" = "1" ]; then
        echo "[$(date '+%F %T')] WATCHDOG STOP suhu baterai ${temp}C >= ${MAX_TEMP}C" >> "$LOG"
        stop_miner; exit 0
      fi
    fi
    if [ -n "$pct" ] && [ "$pct" -le "$MIN_BATTERY" ] && [ "$st" != "CHARGING" ] && [ "$st" != "FULL" ]; then
      echo "[$(date '+%F %T')] WATCHDOG STOP baterai ${pct}% status=$st" >> "$LOG"
      stop_miner; exit 0
    fi
    if ! is_running; then
      echo "[$(date '+%F %T')] WATCHDOG restart miner" >> "$LOG"
      bin=$(miner_bin)
      nohup "$bin" -a verus -o "$POOL" -u "$WALLET.$WORKER" -p x -t "$THREADS" >> "$LOG" 2>&1 &
      echo $! > "$PIDFILE"
    fi
  done
}

status() {
  load_config
  echo "=== Verus Miner Status ==="
  if is_running; then echo "Status      : JALAN (PID $(cat "$PIDFILE"))"; else echo "Status      : BERHENTI"; fi
  echo "Wallet      : ${WALLET:-belum setup}"
  echo "Worker      : $WORKER"
  echo "Pool        : $POOL"
  echo "Threads     : $THREADS"
  if [ -f "$STARTED_FILE" ] && is_running; then
    now=$(date +%s); start=$(cat "$STARTED_FILE"); up=$((now-start))
    printf "Uptime      : %02d:%02d:%02d\n" $((up/3600)) $(((up%3600)/60)) $((up%60))
  fi
  temp=$(battery_temp); pct=$(battery_pct); st=$(battery_status)
  [ -n "$temp" ] && echo "Suhu baterai: ${temp}C (batas ${MAX_TEMP}C)"
  [ -n "$pct" ] && echo "Baterai     : ${pct}% ($st)"
  if [ -f "$LOG" ]; then
    acc=$(grep -ciE 'accepted|yay|share.*ok' "$LOG" || true)
    rej=$(grep -ciE 'rejected|booo' "$LOG" || true)
    echo "Share log   : accepted~$acc rejected~$rej"
    echo "Baris terakhir:"
    tail -5 "$LOG" | sed 's/^/  /'
  fi
}

monitor() {
  # Local dashboard refreshed every 5s. Ctrl+C to exit (miner keeps running).
  while :; do
    clear
    status
    echo
    echo "Refresh 5 detik. Ctrl+C keluar monitor (miner tetap jalan)."
    sleep 5
  done
}

install_boot() {
  mkdir -p "$HOME/.termux/boot"
  cat > "$HOME/.termux/boot/verus-miner.sh" <<EOF
#!/data/data/com.termux/files/usr/bin/sh
termux-wake-lock
sleep 20
$HOME/verus-termux-miner/verus-miner.sh start
EOF
  chmod +x "$HOME/.termux/boot/verus-miner.sh"
  echo "Auto-start boot terpasang. Butuh aplikasi Termux:Boot dibuka sekali."
}

case "${1:-menu}" in
  setup) setup ;;
  install) install_miner ;;
  start) start_miner ;;
  stop) stop_miner ;;
  restart) stop_miner; sleep 2; start_miner ;;
  status) status ;;
  monitor) monitor ;;
  log) tail -f "$LOG" ;;
  boot) install_boot ;;
  watchdog) watchdog ;;
  menu)
    echo "Verus Termux Miner"
    echo " verus-miner setup    isi wallet/pool/thread"
    echo " verus-miner start    mulai mining + watchdog"
    echo " verus-miner monitor  dashboard lokal tanpa website pool"
    echo " verus-miner status   status sekali lihat"
    echo " verus-miner log      log langsung"
    echo " verus-miner stop     berhenti"
    echo " verus-miner boot     auto-start setelah reboot (Termux:Boot)"
    status ;;
  *) echo "Perintah: setup|install|start|stop|restart|status|monitor|log|boot"; exit 1 ;;
esac
