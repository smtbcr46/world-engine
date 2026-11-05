# Windows güncelleyici — kök neden ve kanıt

İlk GFX-02 betiği bütün dosya hashlerini denetledikten sonra tek bir korumasız `Directory.Move(stage,target)` çağrısıyla yayınlıyordu. Rename başarısızlığında sürüm doğrulanmış olsa bile kurulum tamamlanamıyor; ortak recovery/commit protokolü ve aşama kodları bulunmuyordu. Bu, kaynakta kanıtlanan dağıtım mimarisi kusurudur.

Kullanıcının verdiği Access denied mesajı tek başına hangi Windows ACL/harici handle/Defender/CFA politikasının engellediğini belirlemez. Kaynak incelemesinde klasör yolunda File.Copy ve Get-FileHash senkron çağrıları belirgin açık handle kanıtı sunmaz; ZIP yolu arşivi Move öncesi kapatır. Bu nedenle Defender kök neden ilan edilmemiştir. Kullanıcının Windows oturumundan süreç/ACL izleme kanıtı yoktur; bireysel makinedeki kesin engel hâlâ bilinmiyor.

Yeni gerçek Windows testlerinde ayrı ayrı Win32=32 paylaşım/klasör kilidi, Win32=5 korumalı dizine erişim reddi ve Win32=17 diskler arası rename reddi oluşturuldu. Bunlar motorun bu durumları doğru yönettiğine kanıttır; kullanıcının ilk hatasının hangi nedenle oluştuğuna kanıt değildir. Yeni günlük, phase, exception, kaynak/hedef ve yerel Win32 kodunu korur.

İlk native CI koşusu ayrıca .NET Windows ZIP ayraçlarının ters slash olabildiğini ve kütüphane/test çağrısında değiştirilmiş CWD'nin göreli log yolunu bozabildiğini gösterdi. Kaynak ZIP girişleri güvenli kanonik `/` biçimine çevriliyor; traversal/çakışma/symlink denetimi korunuyor. Motor yayınlama sırasında CWD'yi staging dışına alıp çağıranın hâlâ var olan çalışma dizinini dönüşte geri yükler. Testin Node preflight fixture'ına gerekli package.json eklenmiştir; çalışan Kur/Baslat dosyaları değiştirilmemiştir.

Önceki 5777 baytlık hotfix sürüme bağlıydı ve Windows runtime testi yoktu. Bu teslim onun yerine ortak v1.0 motor ve manifest binding sağlar; önceki dosya sürümü geçmişte korunur. Orijinal 5,6MB Delta ve 270MB RC yeniden üretilmedi.

Resmî teknik referanslar: [MoveFileExW](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-movefileexw), [Windows uzun yol sınırları](https://learn.microsoft.com/en-us/windows/win32/fileio/maximum-file-path-limitation). Windows dosya sistemi izinleri native API kullanımıyla atlanmaz.
