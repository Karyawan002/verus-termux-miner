#!/data/data/com.termux/files/usr/bin/sh
# One-line installer for Termux
set -e
cd "$HOME"
pkg update -y
pkg install -y curl git termux-api
if [ -d "$HOME/verus-termux-miner/.git" ]; then
  cd "$HOME/verus-termux-miner" && git pull
else
  git clone https://github.com/Karyawan002/verus-termux-miner.git "$HOME/verus-termux-miner"
fi
chmod +x "$HOME/verus-termux-miner/verus-miner.sh"
ln -sf "$HOME/verus-termux-miner/verus-miner.sh" "$PREFIX/bin/verus-miner"
# Install miner engine (Primo ARM Miner, VerusHash 2.3)
curl -fsSL https://primolab.dev/install.sh | sh
echo
echo "Selesai. Langkah berikutnya:"
echo "  verus-miner setup"
echo "  verus-miner start"
echo "  verus-miner monitor"
