@echo off
@pushd "%~dp0"
cls
:: ============================================================================
:: Clean Desktop Shortcut Creator for Windows (No Chrome/Browser Badge)
:: Created by git3smurf (https://github.com/git3smurf)
:: ============================================================================
setlocal
set "PS1=%TEMP%\create_clean_shortcut.ps1"
more +14 "%~f0" > "%PS1%"
powershell -NoProfile -ExecutionPolicy Bypass -File "%PS1%" "%~f0" "%~1"
del "%PS1%" >nul 2>&1
@popd
exit /b

param([string]$BatPath, [string]$ArgUrl)

# Optional: Set your own default domain here for quick subdomain shortcuts (leave empty for public use)
$DefaultDomain = ""

function Get-AppContent($targetUrl, [switch]$AsBytes) {
    $tmp = "$env:TEMP\dl_$(Get-Random).tmp"
    & curl.exe -s -k -L -A "Mozilla/5.0 (Windows NT 10.0; Win64; x64)" --max-time 10 "$targetUrl" -o "$tmp"
    if (!(Test-Path $tmp) -or (Get-Item $tmp).Length -eq 0) {
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        throw "Could not connect to $targetUrl"
    }
    if ($AsBytes) {
        $bytes = [IO.File]::ReadAllBytes($tmp)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        return $bytes
    } else {
        $txt = [IO.File]::ReadAllText($tmp, [Text.Encoding]::UTF8)
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
        return @{ Content = $txt }
    }
}

$dir = "$env:LOCALAPPDATA\CleanShortcuts\Icons"
if (!(Test-Path $dir)) { New-Item -ItemType Directory -Path $dir | Out-Null }

# Register custom protocol handler (snelkoppeling://) for 1-click browser bookmarklet support (no admin required)
$regBase = "HKCU:\Software\Classes\snelkoppeling"
if (!(Test-Path $regBase)) { New-Item -Path $regBase -Force | Out-Null }
Set-ItemProperty -Path $regBase -Name "(Default)" -Value "URL:Clean Shortcut Protocol"
Set-ItemProperty -Path $regBase -Name "URL Protocol" -Value ""
$cmdKey = "$regBase\shell\open\command"
if (!(Test-Path $cmdKey)) { New-Item -Path $cmdKey -Force | Out-Null }
Set-ItemProperty -Path $cmdKey -Name "(Default)" -Value "`"$BatPath`" `"%1`""

# Download app icon from GitHub (or copy local) and create a styled desktop shortcut if not present yet
$appIco   = "$dir\clean_shortcut.ico"
$localIco = Join-Path (Split-Path $BatPath -Parent) "clean_shortcut.ico"
if (!(Test-Path $appIco)) {
    if (Test-Path $localIco) {
        Copy-Item $localIco $appIco -Force
    } else {
        try {
            $icoUrl = 'https://' + 'raw.githubusercontent' + '.com/git3smurf/clean-desktop-shortcut/main/clean_shortcut.ico'
            [IO.File]::WriteAllBytes($appIco, (Get-AppContent -targetUrl $icoUrl -AsBytes))
        } catch {}
    }
}
$deskPath = [Environment]::GetFolderPath('Desktop')
$selfLnk  = "$deskPath\Clean Desktop Shortcut.lnk"
if ((Test-Path $appIco) -and !(Test-Path $selfLnk)) {
    $wshInit = New-Object -ComObject WScript.Shell
    $scInit  = $wshInit.CreateShortcut($selfLnk)
    $scInit.TargetPath       = $BatPath
    $scInit.WorkingDirectory = Split-Path $BatPath -Parent
    $scInit.IconLocation     = "$appIco,0"
    $scInit.Save()
    Start-Process "ie4uinit.exe" -ArgumentList "-show" -WindowStyle Hidden
}

# Auto-detect installed browsers
$chromePath  = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
$firefoxPath = @("$env:ProgramFiles\Mozilla Firefox\firefox.exe", "${env:ProgramFiles(x86)}\Mozilla Firefox\firefox.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
$edgePath    = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
do {
    Write-Host "--------------------------------------------------" -ForegroundColor DarkGray
    $preUrl = ""
    $preName = ""

    if ($ArgUrl -match '^snelkoppeling://') {
        $rawPayload = [Uri]::UnescapeDataString(($ArgUrl -replace '^snelkoppeling://','').TrimEnd('/'))
        if ($rawPayload -match '\|') {
            $parts = $rawPayload.Split('|', 2)
            $preUrl = $parts[0]
            $preName = $parts[1]
        } else {
            $preUrl = $rawPayload
        }
        $ArgUrl = ""
    }

    if ($preUrl) {
        Write-Host "Received from browser: $preUrl" -ForegroundColor Magenta
        $nameInput = Read-Host "Shortcut name [Enter = $preName]"
        if ([string]::IsNullOrWhiteSpace($nameInput)) { $name = $preName } else { $name = $nameInput }
        $icoHint = (Read-Host "Icon search keyword (e.g. unifi, proxmox) [Enter = auto]").Trim()
        $url = $preUrl
    } else {
        $name = Read-Host "Shortcut name"
        $icoHint = (Read-Host "Icon search keyword (e.g. unifi, proxmox) [Enter = auto]").Trim()
        $promptText = if ($DefaultDomain) { "URL (e.g. github.com) OR subdomain (for .$DefaultDomain)" } else { "Website URL (e.g. github.com)" }
        $inputUrl = (Read-Host $promptText).Trim()

        if ($inputUrl -match '^https?://') {
            $url = $inputUrl.TrimEnd('/')
        } elseif ($inputUrl -match '\.' -or [string]::IsNullOrWhiteSpace($DefaultDomain)) {
            $url = "https://$($inputUrl.TrimEnd('/'))"
        } else {
            $url = "https://$inputUrl.$DefaultDomain"
        }
    }

    $name = ($name -replace '[\\/:*?"<>|]', '-').Trim()
    if ([string]::IsNullOrWhiteSpace($name)) { $name = "Web Shortcut" }

    $br = Read-Host "Browser: [Enter] = Chrome  |  f = Firefox  |  e = Edge"
    if ($br -eq 'f' -and $firefoxPath) {
        $exe = $firefoxPath; $bName = 'Firefox'
    } elseif ($br -eq 'e' -and $edgePath) {
        $exe = $edgePath; $bName = 'Edge'
    } elseif ($chromePath) {
        $exe = $chromePath; $bName = 'Chrome'
    } elseif ($edgePath) {
        $exe = $edgePath; $bName = 'Edge'
    } else {
        Write-Host "No supported browser found!" -ForegroundColor Red; break
    }

    Write-Host "[1/3] Target set: $url (opens in $bName)" -ForegroundColor Cyan

    $uriObj   = [Uri]$url
    $safeName = ($uriObj.Host -replace '[^a-zA-Z0-9_-]','_')
    $stamp    = Get-Date -Format 'HHmmss'
    $icoFile  = "$dir\${safeName}_$stamp.ico"
    $ico      = "$exe,0"

    Write-Host "[2/3] Fetching original website icon..." -ForegroundColor Cyan
    try {
        # Render page via headless Edge so JavaScript-injected favicons are captured too
        $renderedHtml = if ($edgePath) { & $edgePath --headless --disable-gpu --log-level=3 --ignore-certificate-errors --dump-dom "$url" 2>$null } else { $null }
        $html = if ($renderedHtml) { $renderedHtml -join "`n" } else { (Get-AppContent -targetUrl $url).Content }

        $baseUrl = "$($uriObj.Scheme)://$($uriObj.Authority)"
        $candidates = @()

        # 1. Standard favicons (<link rel="icon">) & common self-hosted UI paths
        foreach ($m in [regex]::Matches($html, '<link[^>]+rel=["''][^"'']*icon[^"'']*["''][^>]*>', 'IgnoreCase')) {
            if ($m.Value -match 'href=["'']([^"'']+)["'']') {
                $href = $Matches[1]
                if ($href -match 'safari-pinned-tab|mask-icon') { continue }
                if ($href -match '^https?://') { $candidates += $href }
                elseif ($href.StartsWith('//')) { $candidates += "https:$href" }
                elseif ($href.StartsWith('/')) { $candidates += "$baseUrl$href" }
                else { $candidates += "$baseUrl/$href" }
            }
        }
        $candidates += "$baseUrl/favicon.ico"
        $candidates += "$baseUrl/ui/assets/favicons/apple-touch-icon.png"
        $candidates += "$baseUrl/ui/favicon.ico"

        # 2. Fallback: in-page logo images (for IPMI / legacy login pages, ignoring alert icons)
        foreach ($m in [regex]::Matches($html, '<img[^>]+src=["'']([^"'']+(?:logo|brand|icon)[^"'']*)["'']', 'IgnoreCase')) {
            $src = $m.Groups[1].Value -replace '^\.\./', '/'
            if ($src -match 'alert|warning|error|close|spinner|loading') { continue }
            if ($src -match '^https?://') { $candidates += $src }
            elseif ($src.StartsWith('/')) { $candidates += "$baseUrl$src" }
            else { $candidates += "$baseUrl/$src" }
        }

        # 3. Last resort: homelab icon databases (manual keyword first, then shortcut name keywords)
        $db1 = "https://cdn.jsdelivr" + ".net/gh/selfhst/icons/png/"
        $db2 = "https://cdn.jsdelivr" + ".net/gh/homarr-labs/dashboard-icons/png/"
        $keywords = @()
        if ($icoHint) { $keywords += ($icoHint.ToLower() -replace '\s+','-') }
        $keywords += @($name.ToLower() -split '[^a-z0-9]+' | Where-Object { $_.Length -ge 3 })
        if ($keywords -contains 'ipmi' -or $keywords -contains 'ssm') { $keywords += 'supermicro' }
        if ($keywords -contains 'pve' -or $keywords -contains 'pbs')  { $keywords += 'proxmox' }
        foreach ($kw in ($keywords | Select-Object -Unique)) {
            $candidates += "$db1$kw.png"
            $candidates += "$db2$kw.png"
        }

        $success = $false
        foreach ($c in ($candidates | Select-Object -Unique)) {
            try {
                Write-Host "      -> Trying icon URL: $c" -ForegroundColor DarkCyan
                $raw = Get-AppContent -targetUrl $c -AsBytes
                if ($raw.Length -lt 50) { continue }
                $headStr = [Text.Encoding]::UTF8.GetString($raw, 0, [Math]::Min(100, $raw.Length))
                if ($headStr -match '<!DOCTYPE|<html') {
                    Write-Host "      -> Skipped (HTML page returned instead of image)" -ForegroundColor DarkGray
                    continue
                }

                if (-not $edgePath) { continue }
                $ext = ".ico"
                if ($c -match '\.(svg|webp|ico|jpg|jpeg|gif|png)(\?|$)') { $ext = ".$($Matches[1])" }
                elseif ($headStr -match '<svg') { $ext = ".svg" }

                $rawFile  = "$env:TEMP\raw_$stamp$ext"
                $htmlWrap = "$env:TEMP\wrap_$stamp.html"
                $pngFile  = "$env:TEMP\icon_$stamp.png"
                [IO.File]::WriteAllBytes($rawFile, $raw)

                Set-Content -Path $htmlWrap -Value "<html><body style='margin:0;background:transparent;overflow:hidden'><img src='file:///$($rawFile -replace '\\','/')' onerror='this.remove()' style='width:128px;height:128px;object-fit:contain'></body></html>"
                Start-Process -FilePath $edgePath -ArgumentList "--headless","--disable-gpu","--log-level=3","--default-background-color=00000000","--window-size=128,128","--screenshot=$pngFile","file:///$($htmlWrap -replace '\\','/')" -Wait -WindowStyle Hidden

                if (!(Test-Path $pngFile)) { continue }
                $pngBytes = [IO.File]::ReadAllBytes($pngFile)
                Remove-Item $rawFile, $htmlWrap, $pngFile -Force -ErrorAction SilentlyContinue

                if ($pngBytes.Length -lt 450) {
                    Write-Host "      -> Skipped (no visible icon rendered)" -ForegroundColor DarkGray
                    continue
                }

                [IO.File]::WriteAllBytes($icoFile, ([byte[]](0,0,1,0,1,0,128,128,0,0,1,0,32,0) + [BitConverter]::GetBytes([int]$pngBytes.Length) + [BitConverter]::GetBytes([int]22) + $pngBytes))

                $ico = $icoFile
                $success = $true
                Write-Host "      -> SUCCESS! Clean 32-bit ICO saved." -ForegroundColor Green
                break
            } catch {}
        }
        if (-not $success) { throw "No usable icon found on the target page." }
    } catch {
        Write-Host "      -> FAILED: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "      -> Falling back to default $bName icon." -ForegroundColor Yellow
    }

    Write-Host "[3/3] Creating desktop shortcut '$name'..." -ForegroundColor Cyan
    $wsh  = New-Object -ComObject WScript.Shell
    $lnk  = $wsh.CreateShortcut("$deskPath\$name.lnk")
    $lnk.TargetPath   = $exe
    $lnk.Arguments    = $url
    $lnk.IconLocation = $ico
    $lnk.Save()

    Write-Host "DONE! '$name' has been placed on your desktop." -ForegroundColor Green
    $again = Read-Host "Create another shortcut? (y = yes / Enter = exit)"
} while ($again -eq 'y')
