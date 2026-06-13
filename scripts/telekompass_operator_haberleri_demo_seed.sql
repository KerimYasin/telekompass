-- Yerel demo haberleri (kaynak_link tekil). HaberProjesiDB.
-- Telekompass GET /api/v1/news bu satirlari doner.

INSERT INTO operator_haberleri (
  id, operator_adi, haber_basligi, haber_basligi_tr, ozet_metin, kaynak_link,
  gorsel_url, yayin_tarihi, haber_durumu, orijinal_dil, kategori, global_kaynak, ozet_ai
)
SELECT
  900001,
  'Turkcell',
  'Demo: Annual tariff update',
  'Demo: Yillik tarife guncellemesi',
  'Telekompass yerel ortaminda goruntulenen ornek haber.',
  'https://demo.telekompass.local/haber/turkcell/yillik-tarife',
  NULL,
  NOW() - INTERVAL '1 day',
  true,
  'tr',
  'Fiyat & Kampanya',
  false,
  false
WHERE NOT EXISTS (
  SELECT 1 FROM operator_haberleri WHERE kaynak_link = 'https://demo.telekompass.local/haber/turkcell/yillik-tarife'
);

INSERT INTO operator_haberleri (
  id, operator_adi, haber_basligi, haber_basligi_tr, ozet_metin, kaynak_link,
  gorsel_url, yayin_tarihi, haber_durumu, orijinal_dil, kategori, global_kaynak, ozet_ai
)
SELECT
  900002,
  'Vodafone',
  'Demo: 5G rollout note',
  'Demo: 5G altyapi notu',
  'Ikinci ornek haber kaydi; liste ve filtre testleri icin.',
  'https://demo.telekompass.local/haber/vodafone/5g-notu',
  NULL,
  NOW() - INTERVAL '2 days',
  true,
  'tr',
  'Altyapı & 5G',
  false,
  false
WHERE NOT EXISTS (
  SELECT 1 FROM operator_haberleri WHERE kaynak_link = 'https://demo.telekompass.local/haber/vodafone/5g-notu'
);

INSERT INTO operator_haberleri (
  id, operator_adi, haber_basligi, haber_basligi_tr, ozet_metin, kaynak_link,
  gorsel_url, yayin_tarihi, haber_durumu, orijinal_dil, kategori, global_kaynak, ozet_ai
)
SELECT
  900003,
  'Türk Telekom',
  'Demo: Campaign week',
  'Demo: Kampanya haftasi',
  'Ucuncu ornek; operator adi filtresi icin.',
  'https://demo.telekompass.local/haber/turk-telekom/kampanya',
  NULL,
  NOW() - INTERVAL '3 days',
  true,
  'tr',
  'Genel',
  false,
  false
WHERE NOT EXISTS (
  SELECT 1 FROM operator_haberleri WHERE kaynak_link = 'https://demo.telekompass.local/haber/turk-telekom/kampanya'
);
