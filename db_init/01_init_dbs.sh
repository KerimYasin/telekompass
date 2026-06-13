#!/bin/bash
set -e

echo ">>> HaberProjesiDB ve Kullanici ayarlamalari basliyor..."

# 1. Haber kullanıcısını şifresiyle oluştur (Şifreyi .env dosyasındaki HABER_DB_PASSWORD'den alır)
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "$POSTGRES_DB" <<-EOSQL
    DO \$\$
    BEGIN
      CREATE ROLE haber_scraper WITH LOGIN ENCRYPTED PASSWORD '$HABER_DB_PASSWORD';
      EXCEPTION WHEN DUPLICATE_OBJECT THEN
      RAISE NOTICE 'Role haber_scraper zaten var, atlanıyor.';
    END
    \$\$;
EOSQL

# 2. HaberProjesiDB'yi oluştur (Eğer yoksa)
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "postgres" <<-EOSQL
    SELECT 'CREATE DATABASE "HaberProjesiDB"'
    WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'HaberProjesiDB')\gexec
EOSQL

# 3. Postgres 15+ için zorunlu olan yetkileri HaberProjesiDB içine bağlanarak ver
psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname "HaberProjesiDB" <<-EOSQL
    GRANT ALL PRIVILEGES ON DATABASE "HaberProjesiDB" TO haber_scraper;
    GRANT ALL PRIVILEGES ON SCHEMA public TO haber_scraper;
EOSQL

echo ">>> HaberProjesiDB kurulumu basariyla tamamlandi!"