# WE-02.5 GitHub Actions CI kurulumu — v2.5.4

**CI dosyaları özel GitHub deposuna kuruldu; GitHub Actions henüz çalıştırılmadı.** Gerçek Chromium sonucu, ekran görüntüsü veya FINAL sürüm bu teslimatta yoktur. Yerel doğrulamalar yalnız CI araçlarına aittir. Uygulama kaynakları, GLB'ler ve lock dosyası değiştirilmedi.

## Kurulum

1. Özel bir GitHub deposu açın veya yalnız bu doğrulama için ayrılmış mevcut özel depoyu kullanın. ZIP içeriğini depo köküne ekleyin; `.github/workflows/we25-final.yml` ve `ci/` aynı kökte olmalıdır. ZIP'i yalnız tek dosya olarak depoya koymak workflow'u kurmaz. Dosyalar GitHub deposuna eklendi, ancak workflow henüz tetiklenmedi.
2. Aynı özel depoda `we25-ci-inputs` etiketli GitHub Release zaten oluşturuldu. Yalnız aşağıdaki iki büyük ZIP Release asset olarak gereklidir:

   - `WORLD-ENGINE_WE-02.4_STREETSCAPE-RENDER-OPTIMIZATION_v2.4.0.zip`
   - `WORLD-ENGINE_WE-02.5_VALIDATION-CHECKPOINT_NOT-FINAL.zip`

   İki küçük rapor `reference-inputs/` içinde zaten GitHub kod deposundadır; Release'e yüklenmeleri gerekmez. Workflow bunları bu klasörden alır; `ci/merge.py` bütün dört girdinin SHA-256 ve boyutlarını kontrol eder. Büyük ZIP'ler küçük CI paketine dahil değildir; önceki doğrulanmış teslimatları kullanın. Adında `(1)` bulunan bir kopya aynı baytları içeriyorsa yalnız dosya adını yukarıdaki asıl ada çevirin; yeniden ZIP'lemeyin. Beklenen boyut ve SHA-256 değerleri `ci/inputs.json` içinde sabittir. Hash uyuşmazlığında pipeline durur; doğrulamayı geçmek için hash listesini rastgele değiştirmeyin.
3. Actions kullanımını ve resmî `actions/checkout` / `actions/upload-artifact` eylemlerini depo/kurum ayarlarında etkinleştirin. Workflow yalnız `contents: read` ister. Aynı depodaki özel Release'i indirmek için otomatik `GITHUB_TOKEN` kullanılır; PAT veya ek secret gerekmez. Token yalnız host indirme adımlarına verilir, Docker'a aktarılmaz. Kaynakları başka depoya koyarsanız bu paketin erişim modeli geçerli değildir; varsayılan akış aynı özel depodur.
4. Actions → **WE-02.5 Final validation** → **Run workflow** → `source_release_tag=we25-ci-inputs` seçin. Bu bir altyapı başlatma adımıdır; kullanıcıdan manuel yazılım testi veya görsel onay istenmez. Uygulama kabul testleri otomatik koşar.

## Üçüncü CI çalışması (40937774014) ve Chromium sandbox düzeltmesi

Üçüncü çalışmada kaynak/hash, Docker imajı, npm ci, TypeScript, 416/416 Node testi, production/QA build, bağımsız GLB ve expected kontrolleri başarılı oldu. Chromium daha sayfa açamadan `sys_chroot("/proc/self/fdinfo/") == 0` kontrolünde durdu; görsel doğrulama ve FINAL yapılmadı.

Resmî Playwright seccomp profili `chroot` sistem çağrısına yalnız `CAP_SYS_CHROOT` etkinse izin verir. Önceki `--cap-drop=ALL` yapılandırması bu tek gerekli capability'yi de kaldırmıştı. CI artık `--cap-drop=ALL --cap-add=SYS_CHROOT` kullanır. `chromiumSandbox:true`, resmî seccomp profili, `no-new-privileges`, non-root kullanıcı, `--pids-limit`, diğer capability'lerin bırakılması ve `SYS_ADMIN` yasağı korunmuştur. Bu, Chromium sandbox'unu kapatmaz; yalnız ona gerekli dar yetkiyi sağlar. Yeni yapılandırma henüz GitHub'da çalıştırılıp doğrulanmadı.

## Dördüncü CI çalışması (40939151382) — Görüntü yakalama tanılaması

Dördüncü çalışmada 416/416 uygulama testi, TypeScript, production/QA build, GLB yapısal kontrolleri ve Chromium smoke testinin tamamı geçti. Chromium ve gerçek production sahnesi açıldı ancak ilk eski şehir ekran görüntüsü `page.screenshot: Timeout 90000ms exceeded` hatasıyla tamamlanamadı. Bu, renderın görsel olarak doğrulandığı anlamına gelmez; FINAL üretilmedi.

Test tarayıcısı, Playwright'ın resmî olarak desteklediği `channel: 'chromium'` yeni headless moduna geçirildi. Bu mod ayrı headless shell yerine gerçek Chromium tarayıcısını kullanır. `chromiumSandbox:true`, `CAP_SYS_CHROOT` ile sınırlı yetki, seccomp ve `no-new-privileges` korunur. Ekran görüntüsü doğrulaması, GLB kontrolleri ve FINAL engelleme kriterleri değiştirilmedi. Bu düzenlemenin etkisi henüz GitHub Actions üzerinde doğrulanmadı.

## Yürütme ve izolasyon

GitHub-hosted Ubuntu 22.04 runner Docker'ı çalıştırır. Yerel imaj varsa tekrar çekmez; yoksa yalnız `mcr.microsoft.com/playwright:v1.64.1-noble` imajını bir kez çeker. İmaj ID/digest'i kanıtlara yazılır. Etiket bulunamazsa başka sürüme geçmez. Playwright paket sürümü lock'ta ve çalışma zamanında tam 1.64.1 olmalıdır.

Chromium ve sistem bağımlılıkları resmî imajdan gelir. `PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD=1` ve `/ms-playwright` kullanılır; `playwright install` çağrısı yoktur. İmajdaki yürütülebilir dosya yoksa test başarısız olur. Node/npm bağımlılıkları ayrı CI çalışma kopyasında normal `npm ci` ile kurulur. Mevcut geliştirme ortamındaki node_modules'a dokunulmaz.

Tarayıcı root olmayan runner UID'siyle, `chromiumSandbox:true` ile başlar. Resmî Playwright deposunun aynı sürüm etiketindeki `utils/docker/seccomp_profile.json` profili kullanılır; indirilen profil hash'i kaydedilir. Bu, Playwright'ın sandbox için belgelediği namespace izinleri olan profildir. `--no-sandbox`, `seccomp=unconfined`, privileged, SYS_ADMIN, host IPC/network veya host Docker socket mount kullanılmaz. Yalnız Chromium'un `chroot` sandbox işlemi için `CAP_SYS_CHROOT` açıkça eklenir; diğer tüm Linux capability'ler kaldırılır. Host politikası namespace/sandbox kullanımını engellerse koşum açık hatayla durur; korumaları kapatan fallback yoktur. Profil indirilemezse de durur. MCR ve resmî profil erişiminin gerçek başarısı GitHub koşumunda belirlenir.

GPU'suz CI için `--use-angle=swiftshader` ve Chromium'un yazılımsal WebGL'e açık katılım bayrağı `--enable-unsafe-swiftshader` açıkça kullanılır. Bunlar browser sandbox'ını kapatmaz; `chromiumSandbox:true` korunur. Yalnız doğrulanmış yerel uygulama test edilir. İstenen ve ölçülen renderer raporda bulunur; bu koşum fiziksel GPU performans testi değildir.

Workflow yalnız elle başlatılır; PR/fork/pull_request_target tetikleyicisi ve repo yazma izni yoktur. FINAL ürününü public Release'e otomatik yayınlamaz; yalnız özel Actions artifact sunar. Actions artifact erişimi depo yetkilerine tabidir. Eylem sürümleri commit SHA ile sabittir; imaj tag'inin o koşumda çözülen digest'i kanıtta tutulur.

## Birleştirme

Dört girdinin SHA-256/boyutu doğrulanır. Her iki ZIP'in CRC'si ve güncel/baseline manifestleri kontrol edilir. Önce güncel WE-02.5 çıkarılır; WE-02.4 yalnız bulunmayan dosyaları tamamlar. Güncel dosyaların hash'leri tekrar karşılaştırılır. ZIP path traversal, symlink ve yinelenen/büyük-küçük harf çakışmaları reddedilir. Tarihsel dist/QA build ve kök RELEASE_MANIFEST yeni kanıt sayılmaz; ayrı CI kopyasında temizlenir ve yeniden build alınır.

Yerel gerçek girdi denemesinde güncel ZIP'teki 1.358 dosya korundu, temel paketten yalnız 298 eksik dosya tamamlandı. Bu işlem mevcut `work/` klasörü yerine ayrı deneme dizininde yapıldı.

## Kabul ve kanıtlar

- `npm ci`, typecheck, tam **416 test / 416 pass / 0 fail / 0 skip**, production ve ayrı QA build.
- İki yeni GLB için bağımsız Python yapısal kontrol: gömülü görüntü/buffer, PBR referansları ve farklı üç LOD. **Khronos Validator değildir; Khronos bu akışta çalıştırılmıyor.** Önceki 7 Python testinin başarı kaydı korunur; bu paket onları yeniden çalıştırmış saymaz.
- Sandbox açık Chromium launch ve sayfa smoke testi; production'da gerçek UI pilot açma, 71 nesne, parsel çevresi düzenleme, Undo ve JSON indirme/yükleme. Production'a debug köprüsü eklenmez.
- QA'da gerçek uygulama AssetRegistry/GLTFLoader başarı/hata durumları ve HTTP GLB kayıtları, üç gerçek LOD'un render batch'inde seçilmesi ve üçgen sayıları, gerçek PBR texture image boyutları, kaynak bounds/ölçek/dönüşümler, parsel bağlantıları ve gerçek giriş yolu yüzey vertex'leri.
- Mevcut kaynak fonksiyonlarından gelen gerçek yerleşim adaylarıyla iki aileyi UI'dan taşıma ve tek Undo; ayrıca yalnız test sahnesinde boşaltılmış parsele iki aileyi gerçek ekleme düğmesiyle yeniden yerleştirme ve Undo. Geçersiz ölçeğin atomik reddi, JSON roundtrip ve aynı ailenin geometrilerinin paylaşımı.
- Yeni çeşitlilik pilotu, eski WE-02.4 mahallesi, eski şehir ve dört kollu kavşak; yakın plan, üç LOD ve giriş/bahçe ekran görüntüleri.
- Gerçek framebuffer renk çeşitliliğiyle boş render kontrolü; `renderer.info` draw call/üçgen/GPU geometri/doku sayıları ve scene+registry içindeki benzersiz materyal UUID sayısı. Materyal sayısı draw call sayısı değildir ve pasif LOD'ları da kapsar. WebGL vendor/renderer yazılımsal render tespitiyle kaydedilir. Fiziksel RTX 4050 FPS başarısı iddia edilmez.

Eski `assets.ready===6` veya WE-02.1 başlığı kabul kriteri değildir. Hazırlık, o anki gerçek sahnedeki bütün asset nesnelerinin ready olması ve hata bulunmamasıyla belirlenir. Görsel kontrol, gerçek ekran görüntüleri + framebuffer + geometrik/materyal assertions düzeyinde otomatiktir; insan tarafından estetik kalite onayı verilmiş gibi sunulmaz. CPU kontrolleri tek başına tarayıcı başarısı sayılmaz.

## Sonuçları alma

`WE25-evidence-RUNID-ATTEMPT` artifact'i hata durumunda da yüklenir: bootstrap/kurulum/test/build günlükleri, browser.json, GLB kayıtları, performance metrikleri, JSON sahneler ve gerçek ekran görüntüleri. İlk başarısız kayıtlar silinmez veya başarılı gibi işaretlenmez. Kurulum/başlatma başarısızsa görüntü üretilemeyebilir; bu durum status ve ham loglarda görünür. İptal edilmiş runner veya artifact servis kesintisinde `if: always()` teslimatı garanti edemez; Actions job logları da incelenebilir.

Yalnız bütün zorunlu kontroller, kaynak koruma hash'leri ve archive doğrulaması geçerse `WE25-final-RUNID-ATTEMPT` yüklenir:

- `WORLD-ENGINE_WE-02.5_ORIGINAL-ARCHITECTURAL-ASSETS_v2.5.0.zip`
- `WORLD-ENGINE_WE-02.5_FINAL_SOURCE.zip`
- Her ZIP için SHA-256, güncel handover, audit, performance ve RELEASE_MANIFEST.

Tam FINAL aktif eski/yeni varlıkları, production build'i, kaynakları, Windows başlatıcılarını, yeni test kayıtlarını ve gerçek ekranları içerir. Küçük FINAL_SOURCE eski büyük varlıkları dışarıda bırakır; `SOURCE_RESTORE_TR.md` içindeki doğrulanmış WE-02.4 bağımlılığıyla tamamlanır. Windows başlatıcılarının Windows üzerinde çalıştığı iddia edilmez. FINAL kapısı başarısızsa ürün artifact'i yayınlanmaz.

## Yerelde doğrulanan / doğrulanmayan

CI araçlarının 13 birim testi geçti: güvenli ZIP yolları, symlink/çakışma reddi, checkpoint önceliği ve eksik browser check/sandbox/test/source/screenshot durumlarının FINAL'i engellemesi. Gerçek ZIP hash/manifest birleştirmesi, iki GLB'nin yapısal kontrolü ve sekiz yeni-aile parsel örneği için expected.json üretimi sınandı. Python/Node sözdizimi, workflow YAML ve shell blokları kontrol edildi.

Docker, GitHub Actions ve gerçek Chromium bu ortamda çalıştırılmadı. Yerel birim testlerdeki sentetik veriler gerçek tarayıcı kanıtı değildir. Bu paketin teslimi WE-02.5 FINAL kabulü anlamına gelmez.

Resmî başvurular: https://playwright.dev/docs/docker ve https://cli.github.com/manual/gh_release_download .
