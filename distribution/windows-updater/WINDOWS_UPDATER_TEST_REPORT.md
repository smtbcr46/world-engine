# Gerçek Windows test raporu

**NATIVE WINDOWS UPDATER CORE QA PASSED**

Son workflow: [Windows updater CI](https://github.com/smtbcr46/world-engine/actions/runs/41977701850)

Son commit: edd94865acdc64cf64947a67b894115d01debd20

Test edilen ve teslim edilen motor SHA256: d057d9993b7ae6d66180ee40c72edebc78ef6aab0faca43d67f92236f4fc428e

| Ortam | Runtime | Sonuç |
|---|---|---|
| Windows Server 2022 x64 | Windows PowerShell 5.1 | 22/22 PASS |
| Windows Server 2025 x64 | Windows PowerShell 5.1 | 22/22 PASS |

Toplam44 native case,0fail,0skip. tests/Windows.Tests.ps1 üretim motorunu dot-source eder; aynı NativeIO/publish kodu çalışır. CMD senaryosu gerçek cmd.exe → powershell.exe zincirini çalıştırır. Fixture modelleri küçük test dosyalarıdır; uygulama GLB'si olarak sunulmaz. Çalışan Kur/Baslat/NodeCheck'nin gerçek korunmuş baytları kullanılır.

Kapsam: temiz klasör ve ZIP; doğru hotfix; eksik/yanlış kaynak; bozuk delta; mevcut hedef; reserved target adı; kaynak içine çıktı reddi; açık directory handle rename hatası ve verified copy; açık dosya paylaşım reddi; tam staging recovery; bozuk staging koruma; aktif session lock; staging içinden CWD; non-admin token ile gerçek update; korumalı System32 erişim reddi ve kullanıcı dizini fallback; gerçek C:–D: ayrımı; >260 Türkçe/boşluklu yol; gerçek CMD; Node eksik hata/exit; işlem FILE_APPLY sırasında gerçek child-process Kill ve yeniden deneme; kaynak değişmezliği ve tam hedef SHA denetimi.

İzin testlerinde runner yöneticiliği kabul kanıtı sayılmadı: test thread'i restricted token ile admin rolünden çıkarıldı, ACL değiştirilmedi. Klasör kilidi gerçek Windows handle'ıyla delete paylaşımı olmadan tutuldu. Cross-volume testi gerçek ikinci writable volume kullandı. Koşullar sağlanmasa test PASS vermez.

İlk koşu41976761841 başarısızdı; ZIP backslash, göreli test log yolu ve eksik package.json fixture sorunları düzeltildi. İkinci41977034576 (20/20×2) ve üçüncü41977305844 (21/21×2) geçti. Son41977701850 teslim edilen motorla22/22×2 geçti. Önceki hata günlüğü ve son raw native loglar reports/ içinde bulunur; hata gizlenmedi.

Yerel ek kontroller:8 release-builder unit testi PASS; eski Python policy suite13pass/1env-unavailable POSIX test (Windows kabulünün yerine geçmez). Gerçek GFX02 target manifest/payload mapping2407 dosya byte/hash PASS; model/launcher kaydı korunmuş. Tam270MB GFX02 asset paketi Windows runner'a yüklenmedi; onun birebir dosya doğrulaması yerelde, native Windows mekanizma kabulü gerçek fixture'larla yapıldı. Kullanıcının Windows10/11 makinesi ve Defender yapılandırması ayrı doğrulanmadı. Görsel QA/RTX FPS bu görevin kapsamı değildir ve başarılı ilan edilmez.

Repo default main ve eski19 blob birebir korunur; testler yeni codex/windows-updater-core-v1-20261105 dalındadır. CI yalnız contents:read yetkisi kullanır, checkout credentials tutulmaz; başarısız/başarılı kanıtlar Actions artifact olarak kaydedilir. Eski WE25 workflow değiştirilmedi.
