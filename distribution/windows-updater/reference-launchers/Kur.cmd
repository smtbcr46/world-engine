@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "WE30_RESULT=1"
set "WE30_PUSHED=0"
title WORLD ENGINE WE-03.0
pushd "%~dp0"
if errorlevel 1 goto folder_error
set "WE30_PUSHED=1"
if not exist "package.json" goto project_missing
if not exist "WE30_NodeCheck.cjs" goto helper_missing
where.exe node.exe >nul 2>nul
if errorlevel 1 goto node_missing
where.exe npm.cmd >nul 2>nul
if errorlevel 1 goto npm_missing
node.exe "WE30_NodeCheck.cjs"
set "WE30_RESULT=%errorlevel%"
if not "%WE30_RESULT%"=="0" goto failed
if not exist "package-lock.json" goto lock_missing
if not exist "dist\WE30_LOCAL_BUILD.marker" goto install
del /q "dist\WE30_LOCAL_BUILD.marker"
if exist "dist\WE30_LOCAL_BUILD.marker" goto marker_error
:install
echo Bagimliliklar kuruluyor. Ilk kurulum internet baglantisi gerektirir.
call npm.cmd ci
set "WE30_RESULT=%errorlevel%"
if not "%WE30_RESULT%"=="0" goto failed
echo Uygulama derleniyor.
call npm.cmd run build
set "WE30_RESULT=%errorlevel%"
if not "%WE30_RESULT%"=="0" goto failed
if not exist "dist\index.html" goto build_missing
>"dist\WE30_LOCAL_BUILD.marker" echo WE-03.0 local source build - browser visual QA deferred
set "WE30_RESULT=%errorlevel%"
if not "%WE30_RESULT%"=="0" goto failed
echo Kurulum tamamlandi. Simdi Baslat.cmd dosyasini acin.
goto completed
:folder_error
set "WE30_RESULT=10"
echo HATA: Baslaticinin proje klasorune girilemedi.
goto failed
:project_missing
set "WE30_RESULT=11"
echo HATA: package.json bulunamadi. Baslaticilari proje klasorune cikarin.
goto failed
:helper_missing
set "WE30_RESULT=12"
echo HATA: WE30_NodeCheck.cjs eksik. Hotfix paketindeki uc dosyayi birlikte cikarin.
goto failed
:node_missing
set "WE30_RESULT=13"
echo HATA: Node.js bulunamadi. Node.js 24 LTS kurun; sonra bu dosyayi yeniden acin.
goto failed
:npm_missing
set "WE30_RESULT=14"
echo HATA: npm bulunamadi. Node.js kurulumunu npm ve PATH secenekleriyle onarin.
goto failed
:lock_missing
set "WE30_RESULT=15"
echo HATA: package-lock.json eksik. Kurulum durduruldu.
goto failed
:marker_error
set "WE30_RESULT=16"
echo HATA: Eski build isareti temizlenemedi. Dosya yazma izinlerini kontrol edin.
goto failed
:build_missing
set "WE30_RESULT=17"
echo HATA: WE-03.0 build veya build isareti eksik. Kur.cmd dosyasini calistirin.
goto failed
:setup_missing
set "WE30_RESULT=18"
echo HATA: Bagimliliklar eksik. Once Kur.cmd dosyasini calistirin.
goto failed
:failed
echo.
echo Islem basarisiz. Hata kodu: %WE30_RESULT%
echo Yukaridaki asil hata mesaji korunmustur. Bu pencerenin goruntusunu kaydedebilirsiniz.
goto finish
:completed
set "WE30_RESULT=0"
echo.
echo Islem tamamlandi.
:finish
if "%WE30_PUSHED%"=="1" popd
echo.
echo Pencereyi kapatmak icin bir tusa basin.
pause >nul
exit /b %WE30_RESULT%
