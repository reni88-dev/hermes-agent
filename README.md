# Hermes Agent v0.17.0 — Easypanel Deployment

Deploy [Hermes Agent v0.17.0](https://github.com/NousResearch/hermes-agent/releases/tag/v2026.6.19) ke **Easypanel** dengan **s6-overlay supervision**.

## Arsitektur v0.17.0

Container menggunakan **s6-overlay** sebagai PID 1 yang men-supervise semua service:
- **Gateway** — Hermes gateway (Telegram, Discord, dll)
- **Dashboard** — Web admin panel (port 3000)
- **gc-provider plugin** — Otomatis diinstall saat container start

> **Penting**: JANGAN override `ENTRYPOINT` di Easypanel — s6-overlay `/init` harus menjadi PID 1.

## Deploy ke Easypanel

### 1. Buat App di Easypanel

1. Masuk ke Easypanel dashboard
2. Buat **Project** baru (atau gunakan project yang ada)
3. Klik **+ Service** → pilih **App**
4. Pilih **GitHub** sebagai source
5. Hubungkan ke repository ini, pilih branch yang sesuai
6. Easypanel akan mendeteksi `Dockerfile` dan mulai build

### 2. Konfigurasi di Easypanel

Sebelum atau sesudah deploy:

- **Volumes**: Tambahkan mount `/opt/data` ke persistent volume
- **Environment Variables** (opsional):
  - `TZ` = `Asia/Jakarta` (sudah di-set di Dockerfile)
  - `HERMES_UID` / `HERMES_GID` = UID/GID host user (opsional)

### 3. Deploy

Klik **Deploy**. Container akan:
1. s6-overlay `/init` start sebagai PID 1
2. `cont-init.d` hooks dijalankan (termasuk install gc-provider plugin)
3. Jika config sudah ada → gateway + dashboard otomatis jalan
4. Jika config belum ada → buka terminal untuk setup

### 4. Setup Hermes (Pertama Kali)

1. Buka **Terminal** di Easypanel (tab terminal pada service)
2. Jalankan setup wizard:

```bash
hermes setup
```

3. Wizard akan memandu Anda untuk:
   - Memilih LLM provider dan model
   - Memasukkan API key
   - Mengkonfigurasi messaging channel (Telegram, dll)

### 5. Restart Container

Setelah setup selesai, **restart container** di Easypanel.
Gateway dan dashboard akan otomatis jalan.

---

## Perintah Berguna (via Terminal Easypanel)

```bash
# Setup wizard (pertama kali)
hermes setup

# Interactive chat
hermes

# Single query
hermes chat -q "Hello!"

# Ganti model/provider
hermes model

# Cek status
hermes doctor

# Undo pesan terakhir
/undo

# Lihat bantuan
hermes --help
```

## Fitur Baru di v0.17.0

- 🖥️ **Desktop app** yang lebih powerful (bisa connect ke gateway remote)
- 📱 **iMessage** via Photon Spectrum (tanpa Mac relay)
- 🤖 **Background subagents** — delegate tugas dan lanjut kerja
- 🎨 **Image editing** — edit gambar, bukan hanya generate
- ⏰ **Automation Blueprints** — schedule tanpa belajar cron
- 🧠 **Memory upgrade** — atomic batch operations
- 🔐 **Secure dashboard login** — OAuth + token auth
- 📲 **WhatsApp Business Cloud API** — official adapter
- 💬 **Rich text Telegram** — Bot API 10.1

## Persistent Data

Semua data Hermes disimpan di `/opt/data`:

| Path | Isi |
|------|-----|
| `.env` | API keys dan secrets |
| `config.yaml` | Konfigurasi Hermes |
| `SOUL.md` | Personality agent |
| `sessions/` | Riwayat percakapan |
| `memories/` | Persistent memory |
| `skills/` | Installed skills |

## Plugin gc-provider

Plugin `gc-provider` otomatis diinstall setiap kali container start via s6-overlay `cont-init.d` hook. Jika install gagal (misal: tidak ada internet), container tetap berjalan normal tanpa plugin.

## Referensi

- [Hermes Agent GitHub](https://github.com/NousResearch/hermes-agent)
- [v0.17.0 Release Notes](https://github.com/NousResearch/hermes-agent/releases/tag/v2026.6.19)
- [Hermes Docker Guide](https://hermes.nousresearch.com/user-guide/docker)
- [Easypanel Docs](https://easypanel.io/docs)
