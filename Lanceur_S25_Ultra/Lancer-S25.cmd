@echo off
setlocal DisableDelayedExpansion
title RevTrack - S25 Ultra
rem Demarre le S25 virtuel si necessaire puis affiche sa fenetre sur le Bureau.
rem N'installe rien et ne change aucun parametre de Windows ni de l'AVD.
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoLogo -NoProfile -NonInteractive -Command ^
  "$ErrorActionPreference = 'Stop';" ^
  "try {" ^
  "  $exe = Join-Path $env:LOCALAPPDATA 'Android\Sdk\emulator\emulator.exe';" ^
  "  if (!(Test-Path -LiteralPath $exe -PathType Leaf)) { throw ('Emulateur introuvable dans ' + $exe) };" ^
  "  $liste = @(& $exe -list-avds);" ^
  "  if ($LASTEXITCODE -ne 0) { throw 'Impossible de lister les telephones virtuels.' };" ^
  "  $noms = @($liste | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '\A[a-zA-Z0-9._ -]+$' -and $_ -match 's[ _.-]?25' });" ^
  "  $exact = @($noms | Where-Object { ($_ -replace '[ _.-]', '') -eq 'S25Ultrasimu' });" ^
  "  if ($exact.Count -eq 1) { $noms = $exact };" ^
  "  if ($noms.Count -ne 1) { Write-Host ($liste -join ', '); throw 'Aucun S25 unique. Verifie le nom dans Device Manager. Aucun lancement.' };" ^
  "  $nom = $noms[0];" ^
  "  $motif = '(?<![a-z0-9_])' + [regex]::Escape($nom) + '(?![a-z0-9_])';" ^
  "  $session = (Get-Process -Id $PID).SessionId;" ^
  "  function Get-S25Process {" ^
  "    $processus = @(Get-Process -Name 'qemu-system-x86_64','emulator' -ErrorAction SilentlyContinue);" ^
  "    foreach ($p in $processus) {" ^
  "      if ($p.SessionId -ne $session) { continue };" ^
  "      if ($p.MainWindowTitle -match $motif) { $p; continue };" ^
  "      $info = Get-CimInstance -ClassName Win32_Process -Filter ('ProcessId = ' + $p.Id);" ^
  "      if ($info.CommandLine -match $motif) { $p };" ^
  "    };" ^
  "  };" ^
  "  $q = [char]34;" ^
  "  $dll = '[System.Runtime.InteropServices.DllImport(' + $q + 'user32.dll' + $q + ')] ';" ^
  "  $api = $dll + 'public static extern bool ShowWindow(IntPtr h, int cmd); ';" ^
  "  $api += $dll + 'public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int w, int height, uint flags);';" ^
  "  Add-Type -Namespace RevTrack -Name FenetreS25 -MemberDefinition $api;" ^
  "  if (@(Get-S25Process).Count -eq 0) {" ^
  "    Write-Host ('Demarrage de ' + $nom + ' ...');" ^
  "    Start-Process -FilePath $exe -ArgumentList ('-avd ' + $q + $nom + $q) -WorkingDirectory (Split-Path -Parent $exe);" ^
  "  } else { Write-Host ($nom + ' est deja en cours.'); };" ^
  "  Write-Host 'Recherche de la fenetre du S25 ...';" ^
  "  $chrono = [Diagnostics.Stopwatch]::StartNew();" ^
  "  $trouve = $false;" ^
  "  while ($chrono.Elapsed.TotalSeconds -lt 90) {" ^
  "    $fenetre = Get-S25Process | Where-Object { $_.MainWindowHandle -ne [IntPtr]::Zero -and $_.MainWindowTitle -match 'Android|S25' } | Select-Object -First 1;" ^
  "    if ($fenetre) {" ^
  "      $h = $fenetre.MainWindowHandle;" ^
  "      [void][RevTrack.FenetreS25]::ShowWindow($h, 9);" ^
  "      if ([RevTrack.FenetreS25]::SetWindowPos($h, [IntPtr]::Zero, 80, 60, 0, 0, 0x41)) {" ^
  "        if ($trouve) { exit 0 };" ^
  "        $trouve = $true;" ^
  "      };" ^
  "    };" ^
  "    Start-Sleep -Milliseconds 900;" ^
  "  };" ^
  "  if ($trouve) { exit 0 };" ^
  "  throw 'Pas de fenetre autonome apres 90 s. Verifie Running Devices dans Android Studio.';" ^
  "} catch {" ^
  "  Write-Host $_.Exception.Message -ForegroundColor Red;" ^
  "  exit 1;" ^
  "}"
if errorlevel 1 (
  echo.
  echo Garde le message ci-dessus pour le diagnostic.
  pause
  exit /b 1
)
exit /b 0
