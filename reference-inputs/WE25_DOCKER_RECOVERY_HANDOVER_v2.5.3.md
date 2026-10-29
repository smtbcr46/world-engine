# WE-02.5 — Docker ortam kontrolü ve CI aktarım handover'ı

29 Ekim 2026 — BLOCKED / NOT FINAL

## Bu oturumun sonucu

- `command -v docker` ve `command -v podman`: yürütülebilir bulunamadı.
- `/var/run/docker.sock` ve `/run/docker.sock`: bulunamadı.
- `docker version` ve `docker image inspect mcr.microsoft.com/playwright:v1.64.1-noble`: `docker: command not found`, çıkış 127.
- Docker daemon ve yerel imaj önbelleği sorgulanamadı. Pull veya konteyner başlatma denenmedi. İmaj etiketinin registry'de mevcut olduğu bu ortamda doğrulanmadı.
- Playwright/Chromium indirmesi, npm ci, model üretimi, build veya test tekrarı yapılmadı. Uygulama kaynaklarına, GLB'lere, package-lock.json ve mevcut PROJECT_HANDOVER.md dosyalarına yazılmadı.

## Koruma kanıtı

Mevcut node_modules ve production dist dizinleri yerinde. 416/416 uygulama, 7/7 Python, typecheck ve production build başarıları önceki evidence kayıtlarına aittir; yeni test sonucu değildir.

Kurtarma ZIP'i SHA-256: `d24c9edc0daf164f837a01243921702b4683395d51787f41056b0045857e556a` — önceki değerle aynı.

package-lock.json SHA-256: `8a861721287251d822694065a552fbf9d9a2c515e7354aac9168364fb760a966` — önceki değerle aynı.

Kurtarma ZIP'i ile 65 src dosyası ve lock dosyası (toplam 66) birebir eşleşti. Sekiz aktif GLB önceki model-hashes.json ile eşleşti. Production build'in tüm dosyaları v2.5.2 preservation.json envanteriyle eşleşti. Önceki checkpoint ve kanıt ZIP'leri korundu.

## Yetkili CI ortamında devam

Bu bölüm uygulanabilir aktarım talimatıdır; aşağıdaki Docker komutları bu ortamda çalıştırılmış değildir. Kullanıcıdan manuel yazılım testi istenmez; işlemler yetkili CI ajanı tarafından yürütülmelidir.

1. Öncelikle mevcut çalışma ağacını node_modules, dist, public/assets, kaynaklar, testler ve evidence ile birlikte aktarın. Yalnız küçük kaynak ZIP'i yeterli değildir: eski büyük aktif varlıklar doğrulanmış WE-02.4 paketinden tamamlanmalıdır; mevcut dosyaların üzerine eski kaynakları yazmayın. Kurtarma ZIP'i ve hash kaydını da saklayın. node_modules aktarımı Linux x64/uyumlu Node ortamı içindir; platform uyumsuzluğunda mevcut ağacı değiştirmeden ayrı CI kopyasında lock'a bağlı kurulum değerlendirilmelidir.
2. Docker CLI/daemon erişimini denetleyin. `docker image inspect mcr.microsoft.com/playwright:v1.64.1-noble` başarılıysa mevcut imajı kullanın. Yoksa `docker pull mcr.microsoft.com/playwright:v1.64.1-noble` komutunu bir kez deneyin. Resmî etiket kullanılamıyorsa sürümü sessizce değiştirmeyin; durup engeli kaydedin. İmaj ID/digest, platform ve araç sürümlerini rapora yazın.
3. Kaynağı salt okunur, yalnız CI çıktı dizinini yazılabilir bağlayın. Root olmayan kullanıcı, normal izolasyon, özel shm alanı kullanın; privileged, host network, host IPC veya Docker socket bağlantısı kullanmayın. Örnek (INPUT ve OUTPUT mutlak yolları CI tarafından atanır):

```bash
docker run --rm --init --user "$(id -u):$(id -g)" \
  --cap-drop=ALL --security-opt=no-new-privileges --shm-size=1g \
  --mount "type=bind,src=$INPUT,dst=/input,readonly" \
  --mount "type=bind,src=$OUTPUT,dst=/output" \
  --workdir /output \
  mcr.microsoft.com/playwright:v1.64.1-noble bash
```

4. Konteynerde salt okunur girdiyi `/output/run` çalışma kopyasına alın. `node -v`, Playwright package sürümü (tam 1.64.1), PLAYWRIGHT_BROWSERS_PATH, chromium.executablePath ve executable varlığını kontrol edin. Tarayıcı indirmeyin. Önce küçük smoke testi çalıştırın; Chromium sandbox'ını koruyun. Sandbox/WebGL kısıtı çıkarsa korumaları kapatmak yerine CI ortamını düzeltin veya engeli raporlayın.

```bash
cp -a /input /output/run
cd /output/run
node --input-type=module <<'JS'
import {chromium} from 'playwright';
import {createRequire} from 'node:module';
import {existsSync} from 'node:fs';
const require=createRequire(import.meta.url);
if(require('playwright/package.json').version!=='1.64.1') throw Error('Playwright version mismatch');
if(!existsSync(chromium.executablePath())) throw Error('Preinstalled Chromium missing');
const browser=await chromium.launch({headless:true,chromiumSandbox:true});
try {
  console.log('Chromium:',browser.version());
  const page=await browser.newPage();
  await page.goto('data:text/html,<title>WE25 smoke</title>');
  if(await page.title()!=='WE25 smoke') throw Error('Page smoke failed');
} finally {await browser.close();}
JS
```

5. Smoke başarılıysa mevcut production build'i `node node_modules/vite/bin/vite.js preview --host 127.0.0.1 --port 4741 --strictPort` ile konteyner içinde açın. Production'da gerçek UI akışlarını test edin. Render iç ölçümleri için gerekirse yalnız ayrı CI kopyasında QA build oluşturun; production dist'i değiştirmeyin. QA köprüsü production'da yoktur.
6. `tests/browser240.cjs` ve `tests/production210.cjs` geçmiş sürümler için yazılmıştır. Doğrudan güncel kabul testi saymayın: browser240 sabit `assets.ready===6` bekler ve production210 eski WE-02.1 başlığını arar. CI test harness'inde güncel durumları kullanın; app kaynaklarını değiştirmeyin. Hazırlık koşulu ilgili tüm sahne nesnelerinin assetState=ready olması ve hata durumunun bulunmamasıdır. Eski testleri ve ilk hata kayıtlarını koruyun. Bu oturum yeni WE-02.5 tarayıcı harness'i oluşturmadı veya çalıştırmadı.
7. Gerçek uygulamada iki GLB'nin istek/GLTFLoader başarı ve hata kayıtlarını, LOD0/1/2 geometri ve görünürlük değişimini, PBR/doku görünümünü, ölçü/koordinatı, footprint, kapı-kaldırım, bahçe/çit, atomik parsel yerleşimi, tek Undo, JSON indirme/yükleme ve kaynak paylaşımını doğrulayın. Mimari Çeşitlilik, WE-02.4 mahallesi, 71 nesneli eski şehir ve dört kollu kavşağı açın. İki bina yakın planı ve mahalle ekranlarını gerçek Chromium'dan alın; görüntüleri inceleyin. Console/pageerror, istek hatası ve başarısız kontrolleri saklayın.
8. Kamera/çözünürlük/kalite/LOD ile draw call, üçgen, geometri, doku ve benzersiz materyal sayılarını kaydedin. renderer.info materyal sayısı sunmaz; materyalleri sahne ve paylaşılan batch kaynakları üzerinden kimlikleriyle sayıp yöntemi açıklayın. WebGL renderer/vendor kaydından yazılımsal render kullanımını belirtin. Fiziksel RTX 4050 ölçümü yapılmadan FPS başarısı iddia etmeyin. Khronos çalıştırılamazsa açıkça yazın; Python doğrulamasıyla eşitlemeyin.
9. Yalnız zorunlu kontroller ve görsel inceleme geçerse güncel production build, aktif eski/yeni varlıklar, kaynaklar, Windows başlatıcıları, test/GLB/performance raporları, gerçek ekranlar, güncel handover, RELEASE_MANIFEST ve SHA-256 ile istenen v2.5.0 FINAL ve küçük FINAL_SOURCE ZIP'lerini oluşturun. CRC ve manifest dosya hash'lerini doğrulayın. Bir kritik kontrol eksikse NOT FINAL durumunda kalın.

## Açık kalanlar

Bu oturum gerçek tarayıcı, GLTFLoader görüntüleme, LOD geçişi, UI etkileşimi, görsel inceleme veya GPU ölçümü gerçekleştirmedi. Yeni ekran görüntüsü, FINAL ZIP, FINAL_SOURCE veya final RELEASE_MANIFEST oluşturulmadı. Devam noktası kaynak geliştirme değil, çalışan ve önceden tarayıcı içeren yetkili CI ortamıdır.
