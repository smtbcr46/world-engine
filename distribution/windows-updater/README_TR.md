# WORLD ENGINE Windows Updater Core v1.0

Bu paket ortak altyapı, kaynak kod, native Windows testleri, workflow, üretici ve raporlardır. Son kullanıcı GFX02 düzeltmesi için küçük WE-03.0.2_DELTA-UPDATER-HOTFIX.zip dosyasını mevcut Delta klasörüne çıkartır. Core ZIP tek başına GFX02 payload içermez; uygulama paketi değildir.

GUNCELLE.cmd ve WorldEngine.Updater.ps1 tüm yeni sürümlerde tekrar kullanılır. bindings/GFX02 içinde gerçek normalized manifest/envelope örneği vardır. README ve recovery guide kurulumu açıklar; geliştirici create_delta.py kullanır. Referans Kur/Baslat dosyaları belge/test fixture'ıdır, çalışan uygulamaya otomatik yazılmaz.

Gerçek Windows sonucu reports/WINDOWS_QA_STATUS.json ve raw CI logları ile kayıtlıdır. Motorun Windows kabulü uygulamanın görsel FINAL kabulü değildir.
