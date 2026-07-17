# Hermes Agent v0.18.2 on Easypanel (ARM64/AMD64)

Deployment wrapper untuk [Hermes Agent v0.18.2](https://github.com/NousResearch/hermes-agent/releases/tag/v2026.7.7.2) di Easypanel. Image dasar dipin ke rilis resmi `v2026.7.7.2` dan manifest Docker Hub resminya menyediakan:

- `linux/arm64` - untuk server ARM64/AArch64
- `linux/amd64` - untuk server x86-64

Docker/BuildKit akan memilih arsitektur native server secara otomatis. Tidak perlu memasang QEMU ketika Easypanel berjalan langsung pada host ARM64.

## Perubahan penting dari konfigurasi lama

- Base image diperbarui dari `v2026.6.19` (Hermes v0.17.0) ke `v2026.7.7.2` (Hermes v0.18.2).
- Startup container sekarang menggunakan `gateway run`, sesuai wrapper resmi v0.18.2.
- Jangan memakai `sleep infinity` sebagai command deployment. Hermes sendiri akan menggunakan heartbeat `sleep` setelah gateway diserahkan ke s6-overlay.
- Dashboard v0.18.x memakai port **9119**, bukan port 3000.
- Dashboard diaktifkan dengan `HERMES_DASHBOARD=1`, bukan `DASHBOARD_ENABLED`.
- API server port 8642 bersifat opsional dan harus diaktifkan secara eksplisit.
- `/init` dari s6-overlay tetap menjadi PID 1 dan tidak boleh dioverride.

## Arsitektur container

Image ini mewarisi runtime resmi Hermes:

- s6-overlay `/init` sebagai PID 1
- gateway per-profile yang diawasi dan direstart oleh s6
- dashboard opsional yang diawasi oleh s6
- user runtime non-root `hermes` (default UID/GID 10000)
- seluruh data persisten di `/opt/data`

Dockerfile tambahan hanya memasang `vim`, `nano`, dan hook opsional untuk `gc-provider`.

## Deploy ke Easypanel

### 1. Buat App dari repository

1. Buat project dan service **App** di Easypanel.
2. Pilih source GitHub/repository ini dan branch `v0182`.
3. Gunakan `Dockerfile` pada root repository sebagai build method.
4. Jika Easypanel menyediakan pilihan platform, pilih `linux/arm64` untuk server ARM64. Pada builder ARM64 native, field ini boleh dibiarkan otomatis.
5. Jangan isi **Entrypoint Override**.
6. Biarkan **Command** kosong agar `CMD ["gateway", "run"]` dari Dockerfile digunakan. Jika Easypanel mewajibkan command, isi:

```text
gateway run
```

> Jangan mengisi command dengan `sleep infinity`. Pada v0.18.2, command `gateway run` diperlukan untuk mengaktifkan rekonsiliasi dan supervision gateway resmi.

### 2. Tambahkan persistent volume

Mount satu persistent volume Easypanel ke:

```text
/opt/data
```

Data setup, API key, konfigurasi, profile, session, memory, skill, dan log disimpan di lokasi tersebut. Upgrade/redeploy image tidak menghapus data selama volume yang sama tetap dipasang.

Jangan set Docker `user:` atau `--user`. Jika perlu menyamakan ownership bind mount, gunakan:

```env
HERMES_UID=10000
HERMES_GID=10000
```

Untuk Easypanel managed volume, nilai default 10000 biasanya cukup. Untuk bind mount/NAS, sesuaikan UID/GID dengan pemilik direktori host.

### 3. Environment minimum

```env
TZ=Asia/Jakarta
HERMES_UID=10000
HERMES_GID=10000
```

Hook `gc-provider` aktif secara default dan dipin ke `gc-provider@0.1.30`. Hook hanya mengunduh plugin jika belum ada di volume. Jika tidak dibutuhkan atau server tidak boleh mengakses npm saat instalasi pertama:

```env
GC_PROVIDER_ENABLED=0
```

Jika menggunakan provider GrowthCircle, tambahkan API key di Easypanel:

```env
GROWTHCIRCLE_API_KEY=GANTI_DENGAN_API_KEY_ANDA
```

Untuk memperbarui ulang plugin pada satu deployment, set `GC_PROVIDER_FORCE_INSTALL=1`, restart service, lalu kembalikan ke `0`. Batas waktu instalasi default adalah `180s` dan dapat diubah melalui `GC_PROVIDER_INSTALL_TIMEOUT`.

Hook ini non-fatal: kegagalan download plugin tidak menghentikan Hermes. Instalasi dijalankan sebagai user `hermes`, sehingga tidak membuat file root-owned di `/opt/data`.

### 4. Deploy dan jalankan setup pertama

Setelah container hidup, buka terminal service Easypanel dan jalankan:

```bash
hermes setup
```

Opsional, untuk login Nous Portal:

```bash
hermes setup --portal
```

Wizard akan menyimpan konfigurasi ke volume `/opt/data`. Setelah setup selesai, restart/redeploy service sekali agar gateway membaca konfigurasi terbaru.

Perintah pemeriksaan:

```bash
hermes version
hermes status
hermes --help
```

## Opsi A: gateway chat saja

Jika hanya menggunakan Telegram, Discord, Slack, WhatsApp, atau channel lain, Anda tidak wajib membuat domain/route HTTP. Biarkan dashboard dan API server nonaktif.

Konfigurasi channel dilakukan melalui `hermes setup` atau file konfigurasi di `/opt/data`.

## Opsi B: aktifkan dashboard Easypanel

Dashboard v0.18.2 berjalan pada port internal **9119**. Tambahkan environment berikut:

```env
HERMES_DASHBOARD=1
HERMES_DASHBOARD_HOST=0.0.0.0
HERMES_DASHBOARD_PORT=9119
HERMES_DASHBOARD_BASIC_AUTH_USERNAME=hermes
HERMES_DASHBOARD_BASIC_AUTH_PASSWORD=GANTI_DENGAN_PASSWORD_KUAT
HERMES_DASHBOARD_BASIC_AUTH_SECRET=GANTI_DENGAN_SECRET_ACAK_PANJANG
```

Buat secret acak, misalnya:

```bash
openssl rand -hex 32
```

Di Easypanel, buat domain/HTTPS route menuju port container `9119`.

Dashboard non-loopback pada v0.18.2 **fail closed** jika auth provider tidak dikonfigurasi. `HERMES_DASHBOARD_INSECURE` sudah deprecated/no-op dan tidak boleh dipakai sebagai bypass. Walaupun Easypanel memberi HTTPS, tetap aktifkan autentikasi dashboard.

## Opsi C: aktifkan OpenAI-compatible API

API server dan health endpoint menggunakan port internal **8642**. Aktifkan hanya jika dibutuhkan:

```env
API_SERVER_ENABLED=true
API_SERVER_HOST=0.0.0.0
API_SERVER_PORT=8642
API_SERVER_KEY=GANTI_DENGAN_API_KEY_ACAK_PANJANG
API_SERVER_CORS_ORIGINS=https://nama-domain-anda.example
```

`API_SERVER_KEY` minimal 8 karakter; gunakan nilai acak yang jauh lebih panjang. Di Easypanel, arahkan domain API ke port container `8642`. Jangan mengekspos port ini tanpa key.

Jika dashboard dan API memakai domain berbeda, buat dua route:

| Fitur | Port internal | Wajib |
|---|---:|---|
| Dashboard | `9119` | `HERMES_DASHBOARD=1` dan auth provider |
| API/health | `8642` | `API_SERVER_ENABLED=true`, host `0.0.0.0`, dan `API_SERVER_KEY` |

## Test dengan Docker Compose

File `docker-compose.yml` disediakan untuk validasi lokal. Dockerfile yang sama tetap memilih manifest sesuai platform host.

```bash
cp .env.example .env
# Edit .env jika ingin mengaktifkan dashboard/API.
docker compose build
docker compose up -d
docker compose logs -f
```

Untuk memaksa validasi image ARM64 dari mesin yang memiliki Buildx/QEMU:

```bash
docker buildx build --platform linux/arm64 -t hermes-agent-easypanel:v0.18.2 --load .
```

Compose sudah menyediakan `shm_size: 1gb` untuk Playwright/browser tools. Di Easypanel, naikkan shared memory jika browser tools mengalami crash; image resmi merekomendasikan `/dev/shm` sekitar 1 GB.

## Operasional dan troubleshooting

### Container hidup tetapi gateway tidak merespons

1. Pastikan command deployment adalah `gateway run`.
2. Jalankan `hermes setup` dan pastikan provider/channel sudah valid.
3. Periksa:

```bash
hermes status
```

4. Lihat log container Easypanel dan log persisten di `/opt/data/logs`.

### Dashboard tidak dapat dibuka

- Pastikan route menuju port `9119`, bukan `3000`.
- Pastikan `HERMES_DASHBOARD=1`.
- Pastikan username/password auth atau provider OAuth/OIDC sudah dikonfigurasi.
- Jangan memakai `HERMES_DASHBOARD_INSECURE`; variabel tersebut tidak lagi membuka akses.

### API port 8642 tidak listening

Port tidak aktif hanya karena dipublish. Pastikan seluruh variabel berikut ada:

```env
API_SERVER_ENABLED=true
API_SERVER_HOST=0.0.0.0
API_SERVER_KEY=nilai-rahasia-minimal-8-karakter
```

### Permission denied pada `/opt/data`

Jangan override container user. Gunakan `HERMES_UID`/`HERMES_GID` (atau alias `PUID`/`PGID` pada bind mount/NAS) agar hook startup resmi dapat meremap user dan memperbaiki ownership.

### Build salah arsitektur

Base image yang dipin memiliki manifest list multi-arch. Pada server ARM64, hasil normal adalah `linux/arm64`. Jika Easypanel memakai remote builder dengan arsitektur berbeda, set platform build/service ke `linux/arm64`; jangan menambahkan `FROM --platform=linux/amd64` ke Dockerfile.

## Upgrade berikutnya

Versi dasar dipin langsung pada instruksi `FROM` beserta digest manifest multi-arch. Untuk upgrade selanjutnya:

1. Tentukan release tag resmi baru.
2. Verifikasi tag Docker Hub memiliki `linux/arm64` dan `linux/amd64`.
3. Ganti tag dan digest pada `Dockerfile`, lalu perbarui referensi versi di `README.md` dan `docker-compose.yml`.
4. Build/redeploy dengan volume `/opt/data` yang sama.

## Referensi

- [Hermes Agent GitHub](https://github.com/NousResearch/hermes-agent)
- [Hermes Agent v0.18.2 release](https://github.com/NousResearch/hermes-agent/releases/tag/v2026.7.7.2)
- [Panduan Docker resmi Hermes](https://hermes.nousresearch.com/user-guide/docker)
- [Context7 Hermes Agent documentation](https://context7.com/nousresearch/hermes-agent/llms.txt?tokens=10000)
- [Easypanel documentation](https://easypanel.io/docs)
