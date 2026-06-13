-- Telekompass backend (/api/v1/news) HaberNews modeli ile uyum.
-- HaberProjesiDB içinde çalıştırın (docker: haber_postgres, DB: HaberProjesiDB).
--
-- db_init yalnizca bos HaberProjesiDB olusturur; tablo normalde haber-etl
-- (SQLAlchemy create_all) ile gelir. stack_up genelde ETL'den once calistigi
-- icin tabloyu burada idempotent olusturuyoruz.

CREATE TABLE IF NOT EXISTS operator_haberleri (
    id SERIAL PRIMARY KEY,
    operator_adi VARCHAR(50),
    haber_basligi VARCHAR(255),
    haber_basligi_tr VARCHAR(255),
    ozet_metin VARCHAR(1000),
    gorsel_url VARCHAR(2000),
    kaynak_link VARCHAR(2000) NOT NULL,
    yayin_tarihi TIMESTAMP WITHOUT TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    haber_durumu BOOLEAN DEFAULT TRUE,
    orijinal_dil VARCHAR(10) NOT NULL DEFAULT 'tr',
    kategori VARCHAR(100) NOT NULL DEFAULT 'Genel',
    global_kaynak BOOLEAN NOT NULL DEFAULT FALSE,
    ozet_ai BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT operator_haberleri_kaynak_link_key UNIQUE (kaynak_link)
);

GRANT ALL PRIVILEGES ON TABLE operator_haberleri TO haber_scraper;
GRANT USAGE, SELECT, UPDATE ON SEQUENCE operator_haberleri_id_seq TO haber_scraper;

ALTER TABLE operator_haberleri
  ADD COLUMN IF NOT EXISTS haber_basligi_tr VARCHAR(255);

ALTER TABLE operator_haberleri
  ADD COLUMN IF NOT EXISTS orijinal_dil VARCHAR(10) NOT NULL DEFAULT 'tr';

ALTER TABLE operator_haberleri
  ADD COLUMN IF NOT EXISTS kategori VARCHAR(100) NOT NULL DEFAULT 'Genel';

ALTER TABLE operator_haberleri
  ADD COLUMN IF NOT EXISTS global_kaynak BOOLEAN NOT NULL DEFAULT false;

ALTER TABLE operator_haberleri
  ADD COLUMN IF NOT EXISTS ozet_ai BOOLEAN NOT NULL DEFAULT false;

UPDATE operator_haberleri SET orijinal_dil = 'tr' WHERE orijinal_dil IS NULL;
UPDATE operator_haberleri SET kategori = 'Genel' WHERE kategori IS NULL;
UPDATE operator_haberleri SET global_kaynak = false WHERE global_kaynak IS NULL;
UPDATE operator_haberleri SET ozet_ai = false WHERE ozet_ai IS NULL;
