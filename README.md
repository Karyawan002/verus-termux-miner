# Verus Termux Miner

Script mining **Verus (VRSC)** di Android lewat Termux, lengkap dengan monitoring lokal tanpa membuka website pool.

Miner engine memakai [Primo ARM Miner](https://github.com/PrimoLab/primo-arm-miner) karena mendukung **VerusHash 2.3** (wajib sejak 4 Desember 2026; miner lama VerusHash 2.2 share-nya ditolak). Dev fee miner 2% pada Verus.

## Syarat

- HP Android 64-bit ARM (ARMv8/aarch64) dengan instruksi AES + PMULL.
- Termux versi terbaru (F-Droid / GitHub, bukan Play Store lama).
- Alamat wallet Verus sendiri awalan `R` (jangan alamat exchange).
- HP dicolok charger, ruangan sejuk. Mining membuat HP panas dan mempercepat aus baterai.

## Install satu baris

```bash
curl -fsSL https://raw.githubusercontent.com/Karyawan002/verus-termux-miner/main/install.sh | sh
```

## Pakai

```bash
verus-miner setup     # isi wallet, worker, pool, thread
verus-miner start     # mulai mining + watchdog otomatis
verus-miner monitor   # dashboard lokal: hashrate log, share, suhu, baterai, uptime
verus-miner status    # status sekali lihat
verus-miner log       # log miner langsung
verus-miner stop      # berhenti
verus-miner boot      # auto-start setelah reboot (butuh Termux:Boot)
```

Pool default: Luckpool Asia-Pacific `stratum+tcp://ap.luckpool.net:3956`. Pilihan lain saat setup: Luckpool SSL 3958, Verus Pool `pool.verus.io:9998`, atau custom.

## Monitoring tanpa website pool

`verus-miner monitor` membaca log miner lokal: status jalan/berhenti, uptime, perkiraan share accepted/rejected, suhu baterai, persen baterai, dan baris log terakhir (termasuk hashrate yang dilaporkan miner). Saldo pool dan payout tetap hanya bisa dilihat dari pool/wallet, karena data itu ada di server pool.

## Keamanan otomatis

Watchdog memeriksa tiap 60 detik:

- Berhenti jika suhu baterai mencapai batas (default 45°C).
- Berhenti jika baterai <= 20% dan tidak charging.
- Restart miner jika proses crash.
- Wake-lock agar Termux tidak dimatikan Android (tetap matikan battery optimization untuk Termux).

Default 4 thread untuk HP utama. Naikkan thread hanya jika suhu aman.

## Peringatan

Hasil mining HP sangat kecil dan belum tentu menutup listrik/aus baterai. Script ini untuk belajar dan uji kecil tanpa modal. Jangan mining di perangkat orang lain tanpa izin.
