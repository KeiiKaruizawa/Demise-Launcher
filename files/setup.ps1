param([string]$Root)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$repo = "KeiiKaruizawa/demise"
$jarPath = Join-Path $Root "Demise.jar"
$versionFile = Join-Path $Root "files\demise.version"
$tempPath = Join-Path $Root "files\Demise.jar.download"

New-Item -ItemType Directory -Force -Path (Join-Path $Root "files") | Out-Null

Write-Host "Checking latest Demise release..."
$headers = @{ "User-Agent" = "Demise-Launcher"; "Accept" = "application/vnd.github+json" }
$release = Invoke-RestMethod -Uri "https://api.github.com/repos/$repo/releases/latest" -Headers $headers -UseBasicParsing

$latestTag = [string]$release.tag_name
$asset = $release.assets | Where-Object { $_.name -match "(?i)win" -and $_.name -match "(?i)\.jar$" } | Select-Object -First 1
if (-not $asset) {
    $asset = $release.assets | Where-Object { $_.name -match "(?i)demise" -and $_.name -match "(?i)\.jar$" } | Select-Object -First 1
}
if (-not $asset) {
    $asset = $release.assets | Where-Object { $_.name -match "(?i)\.jar$" } | Select-Object -First 1
}
if (-not $asset) {
    throw "Release $latestTag has no .jar asset."
}

$localTag = ""
if (Test-Path $versionFile) { $localTag = (Get-Content -Raw $versionFile).Trim() }

if ((Test-Path $jarPath) -and $localTag -eq $latestTag) {
    Write-Host "Demise.jar is up to date ($latestTag)."
} else {
    if (Test-Path $jarPath) {
        Write-Host "Updating Demise.jar: $localTag -> $latestTag"
    } else {
        Write-Host "Downloading Demise.jar ($latestTag)..."
    }
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $tempPath -Headers @{ "User-Agent" = "Demise-Launcher" } -UseBasicParsing
    Move-Item -Force $tempPath $jarPath
    Set-Content -Path $versionFile -Value $latestTag -Encoding ASCII
    Write-Host "Demise.jar is ready ($latestTag)."
}

$foundJava = $null
$hmclJavaRoots = @(
    (Join-Path $env:APPDATA ".hmcl\java"),
    "C:\Users\$env:USERNAME\Desktop\others\HMCL\.hmcl\java"
)
foreach ($jr in $hmclJavaRoots) {
    if (Test-Path $jr) {
        $candidates = Get-ChildItem -Path $jr -Recurse -Filter "java.exe" -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -match "\\bin\\java\.exe$" }
        foreach ($c in $candidates) {
            $verOut = & $c.FullName -version 2>&1 | Out-String
            if ($verOut -match '"(1\.)?(1[7-9]|2[0-9])') {
                $foundJava = $c.FullName
                break
            }
        }
    }
    if ($foundJava) { break }
}

if ($foundJava) {
    Write-Host "Using HMCL's own Java runtime: $foundJava"
    Set-Content -Path (Join-Path $Root "files\java_path.txt") -Value $foundJava -Encoding ASCII
} else {
    $jreDir = Join-Path $Root "files\jre17"
    if (-not (Test-Path (Join-Path $jreDir "bin\java.exe"))) {
        Write-Host "No HMCL-managed Java found, downloading Java 17 runtime..."
        $url = "https://api.adoptium.net/v3/binary/latest/17/ga/windows/x64/jre/hotspot/normal/eclipse"
        $zip = Join-Path $env:TEMP "demise-jre17.zip"
        Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing
        $extractTmp = Join-Path $env:TEMP "demise-jre17-extract"
        Remove-Item $extractTmp -Recurse -Force -ErrorAction SilentlyContinue
        Expand-Archive -Path $zip -DestinationPath $extractTmp -Force
        $inner = Get-ChildItem $extractTmp | Select-Object -First 1
        New-Item -ItemType Directory -Force -Path $jreDir | Out-Null
        Move-Item -Path (Join-Path $inner.FullName "*") -Destination $jreDir -Force
        Remove-Item $zip -Force -ErrorAction SilentlyContinue
        Remove-Item $extractTmp -Recurse -Force -ErrorAction SilentlyContinue
    }
    Set-Content -Path (Join-Path $Root "files\java_path.txt") -Value (Join-Path $jreDir "bin\java.exe") -Encoding ASCII
}

$libsDir = Join-Path $Root "libs"
New-Item -ItemType Directory -Force -Path $libsDir | Out-Null
$jnaJars = @(
    @{ name = "jna-3.4.0.jar"; url = "https://libraries.minecraft.net/net/java/dev/jna/jna/3.4.0/jna-3.4.0.jar" },
    @{ name = "platform-3.4.0.jar"; url = "https://libraries.minecraft.net/net/java/dev/jna/platform/3.4.0/platform-3.4.0.jar" }
)
foreach ($j in $jnaJars) {
    $dest = Join-Path $libsDir $j.name
    if (-not (Test-Path $dest)) {
        Write-Host "Downloading $($j.name) to fix Spotify widget JNA conflict..."
        Invoke-WebRequest -Uri $j.url -OutFile $dest -UseBasicParsing
    }
}

$assetsDir = Join-Path $env:APPDATA ".minecraft\assets"
if (-not (Test-Path (Join-Path $assetsDir "indexes"))) {
    Write-Host "Downloading Minecraft 1.8 assets, this only happens once..."
    New-Item -ItemType Directory -Force -Path (Join-Path $assetsDir "indexes") | Out-Null
    New-Item -ItemType Directory -Force -Path (Join-Path $assetsDir "objects") | Out-Null
    $indexUrl = "https://launchermeta.mojang.com/v1/packages/f6ad102bcaa53b1a58358f16e376d548d44933ec/1.8.json"
    $indexPath = Join-Path $assetsDir "indexes\1.8.json"
    Invoke-WebRequest -Uri $indexUrl -OutFile $indexPath -UseBasicParsing
    $json = Get-Content $indexPath -Raw
    $hashes = [System.Text.RegularExpressions.Regex]::Matches($json, '"hash":\s*"([0-9a-f]{40})"') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique
    $total = $hashes.Count
    $i = 0
    foreach ($h in $hashes) {
        $i++
        $sub = $h.Substring(0,2)
        $objDir = Join-Path $assetsDir "objects\$sub"
        $objPath = Join-Path $objDir $h
        if (-not (Test-Path $objPath)) {
            New-Item -ItemType Directory -Force -Path $objDir | Out-Null
            Invoke-WebRequest -Uri "https://resources.download.minecraft.net/$sub/$h" -OutFile $objPath -UseBasicParsing
        }
        Write-Progress -Activity "Downloading Demise assets" -Status "$i / $total" -PercentComplete (($i / $total) * 100)
    }
    Write-Progress -Activity "Downloading Demise assets" -Completed
}
