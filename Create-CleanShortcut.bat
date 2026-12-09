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

Add-Type -AssemblyName System.Drawing
[Net.ServicePointManager]::ServerCertificateValidationCallback = {$true}
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# Optional: Set your own default domain here for quick subdomain shortcuts (leave empty for public use)
$DefaultDomain = ""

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

# Download app icon from GitHub and create a styled desktop shortcut for this tool if not present yet
$appIco = "$dir\clean_shortcut.ico"
if (!(Test-Path $appIco)) {
    try {
        $icoUrl = 'https://' + 'raw.' + 'githubusercontent.com/git3smurf/clean-desktop-shortcut/main/clean_shortcut.ico'
        (New-Object System.Net.WebClient).DownloadFile($icoUrl, $appIco)
    } catch {}
}
$deskPath = [Environment]::GetFolderPath('Desktop')
$selfLnk  = "$deskPath\Clean Desktop Shortcut.lnk"
if ((Test-Path $appIco) -and !(Test-Path $selfLnk)) {
    $wshInit = New-Object -ComObject WScript.Shell
    $scInit  = $wshInit.CreateShortcut($selfLnk)
    $scInit.TargetPath   = $BatPath
    $scInit.IconLocation = $appIco
    $scInit.Save()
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
        $url = $preUrl
    } else {
        $name = Read-Host "Shortcut name"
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
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add('User-Agent','Mozilla/5.0 (Windows NT 10.0; Win64; x64)')
        $html = $wc.DownloadString($url)

        $baseUrl = "$($uriObj.Scheme)://$($uriObj.Authority)"
        $candidates = @()
        $matches = [regex]::Matches($html, '<link[^>]+rel=["''][^"'']*icon[^"'']*["''][^>]*>', 'IgnoreCase')
        foreach ($m in $matches) {
            if ($m.Value -match 'href=["'']([^"'']+)["'']') {
                $href = $Matches[1]
                if ($href -match '^https?://') { $candidates += $href }
                elseif ($href.StartsWith('//')) { $candidates += "https:$href" }
                elseif ($href.StartsWith('/')) { $candidates += "$baseUrl$href" }
                else { $candidates += "$baseUrl/$href" }
            }
        }
        $candidates += "$baseUrl/favicon.ico"
        $candidates = $candidates | Select-Object -Unique

        $success = $false
        foreach ($c in $candidates) {
            try {
                Write-Host "      -> Found icon URL: $c" -ForegroundColor DarkCyan
                $raw = $wc.DownloadData($c)
                if ($raw.Length -lt 50) { continue }

                $isSvg = ($c -match '\.svg') -or ([System.Text.Encoding]::UTF8.GetString($raw, 0, [Math]::Min(200, $raw.Length)) -match '<svg')
                $pngFile = "$env:TEMP\icon_$stamp.png"

                if ($isSvg) {
                    if (-not $edgePath) { continue }
                    Write-Host "      -> SVG detected! Rendering crisp transparent PNG via headless Edge..." -ForegroundColor DarkCyan
                    $svgFile = "$env:TEMP\icon_$stamp.svg"
                    $htmlWrap = "$env:TEMP\wrap_$stamp.html"
                    [System.IO.File]::WriteAllBytes($svgFile, $raw)
                    Set-Content -Path $htmlWrap -Value "<html><body style='margin:0;background:transparent;overflow:hidden'><img src='file:///$($svgFile -replace '\\','/')' style='width:128px;height:128px'></body></html>"
                    Start-Process -FilePath $edgePath -ArgumentList "--headless","--disable-gpu","--default-background-color=00000000","--window-size=128,128","--screenshot=$pngFile","file:///$($htmlWrap -replace '\\','/')" -Wait -WindowStyle Hidden
                } else {
                    [System.IO.File]::WriteAllBytes($pngFile, $raw)
                }

                $bmp = [System.Drawing.Bitmap]::FromFile($pngFile)
                $res = New-Object System.Drawing.Bitmap(128, 128)
                $g = [System.Drawing.Graphics]::FromImage($res)
                $g.InterpolationMode = 'HighQualityBicubic'
                $g.DrawImage($bmp, 0, 0, 128, 128)
                $g.Dispose(); $bmp.Dispose()

                $msPng = New-Object System.IO.MemoryStream
                $res.Save($msPng, [System.Drawing.Imaging.ImageFormat]::Png)
                $pngBytes = $msPng.ToArray()
                $res.Dispose()

                $hdr = [byte[]](0,0, 1,0, 1,0, 128,128,0,0, 1,0, 32,0)
                $lenBytes = [BitConverter]::GetBytes([int]$pngBytes.Length)
                $offBytes = [BitConverter]::GetBytes([int]22)
                [System.IO.File]::WriteAllBytes($icoFile, ($hdr + $lenBytes + $offBytes + $pngBytes))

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
    $desk = [Environment]::GetFolderPath('Desktop')
    $lnk  = $wsh.CreateShortcut("$desk\$name.lnk")
    $lnk.TargetPath   = $exe
    $lnk.Arguments    = $url
    $lnk.IconLocation = $ico
    $lnk.Save()

    Write-Host "DONE! '$name' has been placed on your desktop." -ForegroundColor Green
    $again = Read-Host "Create another shortcut? (y = yes / Enter = exit)"
} while ($again -eq 'y')
