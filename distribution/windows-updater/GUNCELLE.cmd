@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "WE_UPDATER_PACKAGE=%~dp0"
set "WE_UPDATER_ENGINE=%~dp0WorldEngine.Updater.ps1"
where.exe powershell.exe >nul 2>nul
if errorlevel 1 goto no_powershell
powershell.exe -NoProfile -STA -Command "$ErrorActionPreference='Stop'; try { [AppContext]::SetSwitch('Switch.System.IO.UseLegacyPathHandling',$false); [AppContext]::SetSwitch('Switch.System.IO.BlockLongPaths',$false); $p=$env:WE_UPDATER_ENGINE; $n=if($p.StartsWith('\\')){'\\?\UNC\'+$p.Substring(2)}else{'\\?\'+$p}; $b=[IO.File]::ReadAllBytes($n); $s=[Security.Cryptography.SHA256]::Create(); try { $h=([BitConverter]::ToString($s.ComputeHash($b))).Replace('-','').ToLowerInvariant() } finally { $s.Dispose() }; if($h -ne 'd057d9993b7ae6d66180ee40c72edebc78ef6aab0faca43d67f92236f4fc428e'){throw 'E10: Motor butunluk kontrolu basarisiz'}; & ([scriptblock]::Create([Text.Encoding]::UTF8.GetString($b).TrimStart([char]0xFEFF))); exit 0 } catch { Write-Host ('E10 BOOTSTRAP: '+$_.Exception.Message) -ForegroundColor Red; exit 10 }"
set "WE_UPDATER_EXIT=%errorlevel%"
echo.
echo WORLD ENGINE guncelleyici cikis kodu: %WE_UPDATER_EXIT%
if "%WE_UPDATER_NONINTERACTIVE%"=="1" goto done
pause
:done
exit /b %WE_UPDATER_EXIT%
:no_powershell
echo E10 BOOTSTRAP: Windows PowerShell bulunamadi. Islem baslatilmadi.
if "%WE_UPDATER_NONINTERACTIVE%"=="1" exit /b 10
pause
exit /b 10
