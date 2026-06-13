# Telekompass

Türkiye'deki mobil operatör tarifelerini karşılaştıran, kişiselleştirilmiş tarife önerisi sunan ve operatör haberlerini gösteren full-stack uygulama.

## Proje yapısı

| Klasör | Açıklama |
|--------|----------|
| `backend/` | FastAPI REST API (tarifeler, haberler, kimlik doğrulama) |
| `mobile/telekompass_mobile/` | Flutter mobil / web istemcisi |
| `etl/` | Operatör tarife verisi toplama (scraping) |
| `haber_etl/` | RSS haber toplama ve işleme |
| `scripts/` | Yerel geliştirme yardımcı scriptleri |
| `docs/` | Dokümantasyon |

## Hızlı başlangıç (Docker)

```bash
# 1. Ortam dosyasını oluştur
cp .env.example .env
# .env içindeki POSTGRES_PASSWORD, JWT_SECRET_KEY, HABER_DB_PASSWORD vb. değerleri doldur

# 2. Servisleri başlat
docker compose up -d --build

# API: http://localhost:8000/docs
```

## Yerel geliştirme

### Backend

```bash
cd backend
cp .env.example .env   # değerleri düzenle
python -m venv .venv
# Windows: .venv\Scripts\activate
pip install -r requirements.txt
alembic upgrade head
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

### Flutter mobil uygulama

```bash
cd mobile/telekompass_mobile
cp .env.example .env   # API_BASE_URL ve GOOGLE_WEB_CLIENT_ID
flutter pub get
flutter run
```

Detaylı yerel kurulum: [docs/STACK_UP.md](docs/STACK_UP.md)

## Ortam değişkenleri

| Dosya | Amaç |
|-------|------|
| `.env.example` | Docker Compose (PostgreSQL, Redis, ETL) |
| `backend/.env.example` | Backend uvicorn geliştirme |
| `mobile/telekompass_mobile/.env.example` | Flutter istemci yapılandırması |

**Önemli:** `.env` dosyaları `.gitignore` içindedir. Şifre, JWT secret ve API anahtarlarını asla repoya eklemeyin.

## Teknolojiler

- **Backend:** Python, FastAPI, SQLAlchemy, Alembic, PostgreSQL, Redis
- **Mobil:** Flutter, Riverpod, Dio
- **ETL:** Web scraping, RSS, (isteğe bağlı) OpenAI

## Lisans

Bu proje eğitim amaçlı geliştirilmiştir. Kullanım koşulları için depo sahibiyle iletişime geçin.
