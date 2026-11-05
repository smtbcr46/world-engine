# Ortak güncelleme çekirdeği v1.0

Çalışan bileşenler: GUNCELLE.cmd → WorldEngine.Updater.ps1; updater-package.json motor/manifest hashlerini tanımlar, update-manifest.json kaynak ve hedef kuralları ile dosya SHA'larını taşır, payload/<sha256> yalnız gereken dosya bloblarıdır. Manifestte komut veya çalıştırılabilir script alanı yoktur. Motor ve launcher her sürümde byte-identical yeniden kullanılır; sürüm metadata/payload/envelope/rapor değişir. Motor değişirse yeni motor sürümü ve tam native kabul gereklidir.

## Sıralı kapılar

| Aşama | Davranış | Hata kodu |
|---|---|---:|
| BOOTSTRAP | Motor/envelope/manifest sürümü, SHA, güvenli yollar | 10 |
| BASE_VERIFY | Kurulu kaynak profilinin bütün dosyaları veya kanonik tam ZIP | 20 |
| DELTA_VERIFY | Bütün benzersiz payload boyutları ve SHA-256 | 21 |
| STAGING | Eski kaynağın dışındaki yeni, özel transaction; hedef yazma denetimi | 30 |
| FILE_APPLY | Yalnız hedef manifest envanteri yeni app/ içinde oluşturulur | 31 |
| HASH_VERIFY | Tam hedef envanteri, bütün boyutlar ve SHA-256 | 40 |
| PUBLISH | Güvenli rename veya ayrı doğrulamalı kopya | 50 |
| FINAL_VERIFY | Yayınlanan app yeniden doğrulanır, ardından receipt ve başarı | 51 |

Kaynak içine çıktı yazmak reddedilir. Eski klasöre yazma, yerinde patch/silme ve mevcut hedefle merge yoktur. Başlatıcılar uygulama dosyaları olarak korunur. Kişisel dosyalar ve node_modules eski kaynakta kalır, yeni manifestte yoksa taşınmaz.

## Native IO ve uzun yollar

Gömülü, kaynak kodu dahil C# adaptörü Unicode Win32 W API'leri ve extended-length namespace kullanır. Sistemin long-path registry/policy ayarı değiştirilmez. FileStream/SHA/ZipArchive/FindClose handle'ları try/finally veya using ile kapanır; hedef create-new açılır. Stream oluşturma başarısızlığı da kaynak handle'ını kapatır. Tarama iteratorü tamamlanmadan publish yapılmaz. Kod standart Windows izinleriyle çalışır; admin, ACL değişimi veya güvenlik devre dışı bırakma yoktur. Add-Type/PowerShell kurum politikasıyla yasaksa açık hata verir, politika aşılmaz. Yeni executable indirilmiyor.

## Transaction ve yayınlama

WE_UPDATER_INCOMPLETE_<guid>/transaction.json, journal.jsonl, session.lock ve app/ oluşturulur. Kilit ve günlük app/ dışındadır. Aynı volume rename için MoveFileExW flags=0 kullanılır: overwrite ve örtülü cross-volume copy yoktur. Diskler farklıysa yerel hata17; kilitte hata32/5 alınabilir. İzinler değiştirilmez, hata kaydedilir ve başka taze container'a verified copy yapılır. Yazma reddinde kullanıcı LocalAppData/WORLD-ENGINE/Versions denenebilir.

Copy yolu tek adımda atomik klasör rename iddiası taşımaz. RECOVERED_<guid>/app dosyaları önce tamamen kopyalanır ve iki kez doğrulanır; ancak FINAL_VERIFY ardından dış kontrol kaydı COMMITTED olur ve kullanıcıya çalışma yolu bildirilir. INCOMPLETE işareti doğrulamadan kaldırılmaz. Ortaya çıkan app/ envanteri manifestle birebir kalır; receipt uygulama dosyası değildir.

Rollback eski sürümü geri değiştirmek değildir: eski sürüm hiç değiştirilmez ve güncel sürüm pointer'ı otomatik güncellenmez. Hata durumunda yeni staging/çıktı ve günlük korunur, başarısız çıktı kurulum olarak raporlanmaz. İşlem sonrasında çalıştırılacak application yolu yalnız başarılı sonuçtan alınır.

SHA256 bozulma/bütünlük kontrolüdür, dijital yayıncı imzası değildir. Paketler güvenilir özel Release/artefact kaynağından teslim edilir. Token/şifre/personal key kaynaklara yazılmaz. Eski WE25 strict FINAL kapıları bu ayrı motor kabulünden etkilenmez.
