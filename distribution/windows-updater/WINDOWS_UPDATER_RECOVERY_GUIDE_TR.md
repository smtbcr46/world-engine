# Kurulum ve güvenli kurtarma

## Mevcut GFX-02

Küçük WE-03.0.2_DELTA-UPDATER-HOTFIX.zip dosyasını mevcut5,6MB Delta Update'in çıkartılmış klasörüne açın. GUNCELLE.cmd değişsin; WorldEngine.Updater.ps1, updater-package.json ve update-manifest.json aynı kökte bulunsun. Eski UPDATE_MANIFEST.json ve payload/ dizini aynen kalır. Yeni CMD eski GUNCELLE.ps1 dosyasını çağırmaz; o dosya kalmışsa etkisizdir.

GUNCELLE.cmd → Evet → çalışan WE-03.0.1 GFX01 klasörünü seçin. Normal kullanıcı hesabı yeterlidir. Kaynak kodu/GLB/JSON eski yerde kalır. Tam ZIP'i yeniden indirmeniz gerekmez. Hayır seçeneği hash-pinned orijinal GFX01 ZIP yoludur. Başarı sonrasında açılan doğrulanmış application klasöründeki mevcut Baslat.cmd kullanılabilir; önceki Node/npm şartları kaldırılmamıştır. Güncelleme motoru npm çalıştırmaz veya uygulamayı build etmez.

## Yarım kalmış kurulum

Eski kaynağın üst klasöründeki WE302_GFX02_UPDATE_INCOMPLETE_* tam klasörleri veya yeni WE_UPDATER_INCOMPLETE_* transactionları otomatik taranır. Başka manifest için olan, kilitli veya eksik/bozuk/ekstra dosyalı olanlar silinmez; neden logda açıkça görünür. Tam ve birebir target SHA'lı olan veri, kaynak korunarak yeni hedefe kopyalanabilir. Bozuk veri kurtarılmış sayılmaz; uygun doğrulanmış orijinal kaynak/payload mevcutsa yeni transaction ile güvenli yeniden deneme yapılır.

Normal tekrar deneme aynı GUNCELLE.cmd ile yapılır. Başka bir güncelleyici hâlâ çalışıyorsa session.lock nedeniyle o transaction kullanılmaz. Eski uygulama açık olsa da onun verileri yerinde değişmediğinden kullanılabilir; update source dosyası exclusive lock ile okunamıyorsa BASE_VERIFY durur. Hata penceresi kapanmaz.

İleri kullanım: WorldEngine.Updater.ps1 -BaseFolder <GFX01> -RecoveryFolder <tam app veya eski bare staging> -OutputParent <ayrı hedef> -PackagePath <Delta kökü>. Tüm hash denetimleri yine uygulanır. CLI örneği kullanıcıdan manuel yazılım testi istemek değildir; otomatik normal yol yukarıdaki CMD'dir.

## Sonuç nasıl anlaşılır?

BASARILI mesajı, çıkış kodu0 ve doğrulanmış app yolu birlikte oluşmalıdır. RECOVERED container altında çalışacak kök app/ dizinidir. COMMITTED.json kontrol kaydı app dışında tutulur. INCOMPLETE işareti olan veya hata verilmiş çıktıyı çalıştırmayın. Projeyi taşıyınca başlangıç dosyaları kendi klasörünü kullanır.

Günlük %TEMP%/WORLD_ENGINE_UPDATER_<guid>.jsonl ve transaction journal.jsonl içinde; aşama, exception,Win32 kodu,kaynak/hedef korunur. Log korunduğu sürece destek tanısı yapılabilir. Sistem izinlerini yükseltmeyin; antivirüsü kapatmayın; betik böyle bir şey yapmaz. Okunabilir ve yazılabilir normal bir kullanıcı klasörü gerekebilir. Desteklenmeyen reparse/junction/cloud placeholder dizinleri açık hata ile korunur; tam hydrate edilmiş düz dosya yolları tercih edilir. Windows shell/Explorer'ın başka uzun yol sınırları güncelleyicinin native dosya doğrulamasından ayrıdır.

Eski staging/RC klasörlerini otomatik temizlemiyoruz. İleride silme kararı ancak doğru COMMITTED yolu ve tam manifest yedeği doğrulandıktan sonra kullanıcıya aittir. Bu sürüm hiçbir eski projeyi kaldırmaz.
