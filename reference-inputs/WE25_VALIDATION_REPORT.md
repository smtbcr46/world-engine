# WE-02.5 v2.5.1 — Temiz oturum doğrulama sonucu

**Durum: VALIDATION CHECKPOINT / NOT FINAL.**

Bağımlılık engeli bu oturumda aşıldı: normal izinlerle `npm ci --prefer-offline --no-audit --no-fund --fetch-timeout=15000 --fetch-retries=0` başarıyla 43 paket kurdu. İzin mekanizması değiştirilmedi veya atlatılmadı. Node v24.22.1, npm 11.9.0.

## Doğrulananlar

- Girdi ZIP SHA-256 değerleri önceki kurtarma raporuyla aynı; iki ZIP CRC kontrolü başarılı.
- Checkpoint B 1.330/1.330, WE-02.4 1.593/1.593 manifest kaydı eşleşti.
- Ayrı çalışma kopyasına temel paketten yalnız eksik 298 dosya eklendi. Checkpoint B dosyaları birleştirme sırasında ezilmedi.
- Kilit dosyası v3; package.json kök bağımlılıklarıyla uyumlu. SHA-256: `8a861721287251d822694065a552fbf9d9a2c515e7354aac9168364fb760a966`.
- TypeScript kontrolü başarılı; son production build başarılı. Büyük JS chunk uyarısı var; derleme hatası değil.
- Önceki 413 testin tamamı geçti. Üç yeni mimari entegrasyon testiyle son toplu sonuç 416/416.
- Python/NumPy model testleri 7/7 başarılı. Dosyaları yeniden üreten sekizinci test bilinçli olarak çalıştırılmadı.
- İki yeni GLB bağımsız Python yapısal/geometrik doğrulayıcıdan geçti: gerçek farklı üç LOD, sınırlar, normal/tangent/UV, PBR ve gömülü görüntüler. Bu Khronos doğrulaması değildir.
- Yeni aileler için gerçek kaynak fonksiyonlarıyla parsel footprint, giriş koridoru/asfalt/komşu çakışması, bahçe/çit sınırları, deterministik yerleşim adayları ve JSON roundtrip kontrolleri geçti. Bunlar CPU testleridir; GLTFLoader/browser görüntülemesi değildir.

## Kapsamlı olmayan düzeltmeler

1. `tests/streetscape240.test.ts`: WE-02.3 karşılaştırıcısına veri eski sahne şemasıyla doğrulanarak verilir. Yeni AssetId birleşimi eski derleme tipine zorla dönüştürülmez.
2. `tests/architecture230.test.ts`: üç varyant bekleyen eski aile testi yalnız özgün üç bina ailesini sınar. Yeni iki ailenin tek mimari varyantı ve üç LOD'u ayrı model testlerindedir.
3. `tests/architecture250.test.ts`: üç yeni kaynak entegrasyon testi eklendi. İlk yeni testte bina aileleri sayılırken ağaçlar da sayılmıştı; bina türü filtresi eklendi. İlk başarısız kayıtlar silinmedi.

Checkpoint manifestindeki 1.328 dosya çalışma kopyasında hâlâ aynı; değişen iki dosya yalnız yukarıdaki testlerdir. Uygulama src kodu, tüm GLB'ler, Python üretim hattı, metadata, Windows başlatıcıları ve lock dosyası değiştirilmedi. Orijinal ZIP'ler değiştirilmedi.

## Kritik engel ve yapılmayan kontroller

`npx playwright install chromium` normal yolla çağrıldı. Kurucunun kendi indirme denemeleri geçersiz/eksik ZIP hatasıyla bitti: `End of central directory record signature not found`. Yeni kurulum çağrısıyla döngüye girilmedi. Son denetimde Chromium yürütülebilir dosyası yok; gerçek launch başarısız. Bu oturumda önceki otomatik izin incelemesi zaman aşımı tekrarlanmadı; yeni engel tarayıcı indirmesidir.

Bu nedenle gerçek GLTFLoader yükleme/görüntüleme, tarayıcıda atomik yerleştirme ve Undo, UI kayıt/yükleme, GPU kaynak paylaşımı, gerçek LOD geçişleri, eski/yeni şehir görselleri, yakın plan ekran görüntüleri, draw call/üçgen/geometri/materyal ölçümleri doğrulanmadı. Khronos paketi kurulu değil, çalıştırılmadı. FPS veya RTX 4050 garantisi yok. Eski ekran görüntüleri ve raporlar yeni doğrulama kanıtı sayılmadı. Windows başlatıcıları Windows'ta çalıştırılmadı.

**Talimat gereği FINAL ZIP, FINAL_SOURCE veya final RELEASE_MANIFEST oluşturulmadı.** Bu teslimatın manifesti yalnız kurtarma kanıt paketinin hash envanteridir. Tam geliştirme kaynakları, yeni iki GLB ve ilk Checkpoint B manifesti korunur. Paket, eksik eski büyük varlıklar için SHA-256 doğrulanmış WE-02.4 temel ZIP'ine ihtiyaç duyar. Çalışma kopyasında eski build dosyaları temel paketten gelmiş olabilir; bu küçük kaynak paketindeki eski tarihsel dist, güncel build teslimatı olarak sunulmaz. Yeni build başarı kaydı kanıt klasöründedir.

## Devam koşulu

Normal izinli çalışan Chromium sağlandığında yeni production/QA build üzerinde gerçek uygulama ve görsel testleri tamamlanmalı; yalnız başarılı olursa final sürüm oluşturulmalı. Kullanıcıdan manuel test talep edilmez. Yeni GLB veya üçüncü aile üretmeyin.
