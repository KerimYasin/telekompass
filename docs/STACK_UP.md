# Telekompass + Haber yığını (yerel)

Bu doküman, **tek Telekompass API** üzerinden hem **tarifeler** (`/api/v1/plans`) hem **haberler** (`/api/v1/news`) görmek için servisleri hangi sırayla ayağa kaldıracağınızı özetler.

## Kim kiminle konuşuyor?

| Bileşen | Port (host) | Amaç |
|---------|-------------|------|
| **Telekompass FastAPI** (`telekompass/backend`, uvicorn) | **8000** | Flutter uygulamasının bağlandığı tek API: planlar, haberler, operatörler |
| **haber_proje Docker `db`** (`haber_postgres`) | **55432 → 5432** | İki Postgres veritabanı: `HaberProjesiDB` (ham haber tablosu), `telekompass` (operatör + plan tabloları) |
| **haber_proje Docker `redis`** (`haber_redis`) | **56379 → 6379** | Telekompass `.env`: `REDIS_HOST=localhost`, `REDIS_PORT=56379` (host’ta 6379 dolu olabilir) |
| **haber-scraper** (isteğe bağlı) | **8001** | Eski haber REST; Flutter **buna bağlanmaz** |

## Ortam dosyaları

- **`backend/.env`** (`.env.example` dosyasından kopyalayın)  
  - Ana DB: `POSTGRES_*` → `telekompass` veritabanı (tarifeler).  
  - Haber okuma: `HABER_DATABASE_URL` → `HaberProjesiDB` (`operator_haberleri`).  
  - Örnek: host `localhost`, Postgres port **5432** veya **55432** (kurulumunuza göre), kullanıcı/şifre `.env` içinde tanımlı olmalı.

- **`haber_proje/.env`**  
  - Scraper/migrate için `DB_PORT=55432` vb.; Docker içindeki uygulama `DB_SERVER=db` kullanır.

## Tek komut (önerilen)

PowerShell:

```powershell
cd ./scripts
.\stack_up.ps1
```

Bu script: Postgres + Redis’i kaldırır, haber tablosuna Telekompass’ın beklediği sütunları ekler, demo haberleri yükler, `telekompass` DB’de demo tarifeleri seed eder. Sonunda **uvicorn** komutunu ekrana yazar; onu ayrı terminalde çalıştırın.

## Backend’i elle başlatma

```powershell
cd ./backend
.\.venv\Scripts\Activate.ps1
python -m uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

## Flutter

- **Chrome**: `ApiConfig` → `http://localhost:8000/api/v1`  
- **Android emülatör**: `http://10.0.2.2:8000/api/v1`  
İstek URL’si `api_service` içinde `print('🚀 API İSTEĞİ GİDİYOR: ...')` ile konsolda görünür.

## Sık hata: Planlar 0, hata yok

- `telekompass` veritabanında satır yoksa: `python -m app.scripts.seed_demo_data` (`backend` klasöründen).  
- Yanlış porta istek: `8001` haber scraper’dır; tarife listesi **8000** Telekompass’tadır.

## Sık hata: Haberler boş veya 500

`/api/v1/news` doğrudan **`operator_haberleri`** okur. Eski şemada `kategori`, `orijinal_dil` vb. yoksa API SQL hata verebilir. `scripts/telekompass_operator_haberleri_sync.sql` bunları ekler; `stack_up.ps1` bunu uygular.
