# TELEKOMPASS - PROJE MİMARİSİ VE İŞ MANTIKLARI (LIVING DOCUMENT)

## 1. Proje Özeti
Telekompass; Turkcell, Vodafone ve Türk Telekom operatörlerinin tarifelerini toplayan, kullanıcıların demografik özelliklerine ve mevcut taahhüt durumlarına göre maliyet analizi yaparak "En Uygun Tarife" önerisi sunan akıllı bir karşılaştırma sistemidir. Backend Python/FastAPI, Frontend ise Flutter ile geliştirilmektedir.

## 2. Çözülmesi Gereken Temel İş Mantıkları (Business Logic)

### A. Veri Etiketleme (NLP ve Keyword Matching)
Operatörlerin sitelerindeki veriler karmaşıktır ve hedef kitle ayrımı yoktur.
- Backend, veriyi çekerken (scraping) veya kaydederken tarife başlığı ve açıklamasını analiz etmelidir.
- İçinde "genç, üniversiteli, freezone" vb. geçenler `target_audience = 'ogrenci'`, "engel tanımayan, destek" geçenler `target_audience = 'engelli'` olarak otomatik etiketlenmelidir. Eşleşmeyenler `standart` kabul edilmelidir.

### B. Dinamik Fiyatlandırma ve Kıdem
Tarifelerin tek bir sabit fiyatı yoktur. Fiyatlar, müşterinin sistemde kalma süresine (1. yıl / 2. yıl) ve yeni/eski müşteri olmasına göre değişir.
- Veritabanı şeması buna göre tasarlanmalıdır. Bir tarifenin birden fazla fiyat satırı (TariffPrice) olabilmelidir. `is_new_customer` (boolean) ve `contract_month_range` (örn: 1-12 ay, 13-24 ay) gibi sütunlarla fiyatlar yönetilmelidir.

### C. Akıllı Öneri Algoritması ve Cayma Bedeli Hesabı
Kullanıcıya tarife önerilirken sadece aylık fiyata bakılmaz.
- **Kullanıcı Verisi:** Kullanıcıdan "Mevcut Operatörü", "Hedef Kitlesi (Öğrenci vb.)", "Mevcut Faturası", "Taahhüt Bitimine Kalan Ay" ve "Tahmini Cayma Bedeli" bilgileri alınır.
- **Formül:** Yeni Tarifenin Toplam Maliyeti = (Yeni Tarife Fiyatı * Kalan Ay) + Cayma Bedeli.
- Eğer bu "Toplam Maliyet", kullanıcının mevcut tarifesinde kalarak ödeyeceği (Mevcut Fatura * Kalan Ay) tutardan DAHA DÜŞÜKSE, bu tarife "Avantajlı" olarak önerilir ve aradaki kazanç (tasarruf edilen miktar) kullanıcıya gösterilir.

## 3. Geliştirme Standartları
- Backend'de modüler bir yapı (routers, models, schemas, services) kullanılmalıdır.
- Frontend Flutter tarafında State Management kullanılarak temiz bir mimari kurulmalıdır.