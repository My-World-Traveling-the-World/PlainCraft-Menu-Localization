param(
    [string]$Version = '0.1.6-local',
    [string]$PreferredResourcePack = 'D:\minecraft\Plain Craft Launcher 2\.minecraft\versions\【云游四海】WAYFARING\resourcepacks\CHS.zip'
)

$ErrorActionPreference = 'Stop'
$projectDirectory = Split-Path -Parent $MyInvocation.MyCommand.Path
$resourcesDirectory = Join-Path $projectDirectory 'src\main\resources'
$sourcesDirectory = Join-Path $projectDirectory 'src\main\java'
$buildDirectory = Join-Path $projectDirectory 'build'
$classesDirectory = Join-Path $buildDirectory 'classes'
$stagingResourcesDirectory = Join-Path $buildDirectory 'staging-resources'
$outputName = "[菜单汉化]plaincraft-menu-localization-$Version.jar"
$outputPath = Join-Path $buildDirectory $outputName
$languagePath = Join-Path $resourcesDirectory 'assets\zzzz_plaincraft_menu_localization\lang\zh_cn.json'
$stagedLanguagePath = Join-Path $stagingResourcesDirectory 'assets\zzzz_plaincraft_menu_localization\lang\zh_cn.json'
$fabricModPath = Join-Path $resourcesDirectory 'fabric.mod.json'

New-Item -ItemType Directory -Force -Path $buildDirectory | Out-Null

$null = Get-Content -LiteralPath $fabricModPath -Raw -Encoding UTF8 | ConvertFrom-Json
$language = Get-Content -LiteralPath $languagePath -Raw -Encoding UTF8 | ConvertFrom-Json
$sourceTranslationKeyCount = @($language.PSObject.Properties).Count
if ($sourceTranslationKeyCount -eq 0) {
    throw 'zh_cn.json is empty. Run tools\generate_menu_localization.ps1 first.'
}
if (-not (Test-Path -LiteralPath $PreferredResourcePack -PathType Leaf)) {
    throw "Preferred resource pack was not found: $PreferredResourcePack"
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
$preferredKeys = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
$preferredArchive = [System.IO.Compression.ZipFile]::OpenRead($PreferredResourcePack)
try {
    foreach ($entry in $preferredArchive.Entries | Where-Object {
            $_.FullName -match '^assets/[^/]+/lang/zh_cn\.json$'
        }) {
        $stream = $entry.Open()
        try {
            $reader = New-Object System.IO.StreamReader($stream, [Text.UTF8Encoding]::new($false))
            try {
                $preferredLanguageJson = $reader.ReadToEnd()
                try {
                    $preferredLanguage = $preferredLanguageJson | ConvertFrom-Json
                } catch {
                    $jsonWithoutLineComments = ($preferredLanguageJson -split "`r?`n" |
                        Where-Object { $_ -notmatch '^\s*//' }) -join "`n"
                    $preferredLanguage = $jsonWithoutLineComments | ConvertFrom-Json
                }
            } catch {
                Write-Warning "Skipped invalid preferred language file: $($entry.FullName)"
                continue
            } finally {
                $reader.Dispose()
            }
        } finally {
            $stream.Dispose()
        }
        foreach ($property in $preferredLanguage.PSObject.Properties) {
            [void]$preferredKeys.Add([string]$property.Name)
        }
    }
} finally {
    $preferredArchive.Dispose()
}

$packagedLanguage = [ordered]@{}
$suppressedConflictCount = 0
foreach ($property in $language.PSObject.Properties) {
    if ($preferredKeys.Contains([string]$property.Name)) {
        ++$suppressedConflictCount
        continue
    }
    $packagedLanguage[[string]$property.Name] = [string]$property.Value
}
$translationKeyCount = $packagedLanguage.Count
if ($translationKeyCount -eq 0 -or $suppressedConflictCount -eq 0) {
    throw "Preferred-pack filtering produced an unexpected result: packaged=$translationKeyCount suppressed=$suppressedConflictCount"
}

if (Test-Path -LiteralPath $stagingResourcesDirectory) {
    Remove-Item -LiteralPath $stagingResourcesDirectory -Recurse -Force
}
New-Item -ItemType Directory -Force -Path $stagingResourcesDirectory | Out-Null
Copy-Item -Path (Join-Path $resourcesDirectory '*') -Destination $stagingResourcesDirectory -Recurse -Force
$packagedJson = $packagedLanguage | ConvertTo-Json -Depth 5
[IO.File]::WriteAllText($stagedLanguagePath, $packagedJson + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))

$jarCommand = Get-Command jar.exe -ErrorAction SilentlyContinue
$javacCommand = Get-Command javac.exe -ErrorAction SilentlyContinue
$bundledJavaBin = 'D:\minecraft\Plain Craft Launcher 2\.minecraft\versions\【云游四海】WAYFARING\java25\java-runtime-epsilon\bin'
if ($null -eq $jarCommand) {
    $bundledJar = Join-Path $bundledJavaBin 'jar.exe'
    if (-not (Test-Path -LiteralPath $bundledJar)) {
        throw 'jar.exe was not found.'
    }
    $jarExecutable = $bundledJar
} else {
    $jarExecutable = $jarCommand.Source
}

if ($null -eq $javacCommand) {
    $bundledJavac = Join-Path $bundledJavaBin 'javac.exe'
    if (-not (Test-Path -LiteralPath $bundledJavac)) {
        throw 'javac.exe was not found.'
    }
    $javacExecutable = $bundledJavac
} else {
    $javacExecutable = $javacCommand.Source
}

$javaSources = @(Get-ChildItem -LiteralPath $sourcesDirectory -Recurse -File -Filter '*.java' -ErrorAction SilentlyContinue)
if ($javaSources.Count -gt 0) {
    if (Test-Path -LiteralPath $classesDirectory) {
        Remove-Item -LiteralPath $classesDirectory -Recurse -Force
    }
    New-Item -ItemType Directory -Force -Path $classesDirectory | Out-Null

    $mixinLibrary = Get-ChildItem -Path 'D:\minecraft\Plain Craft Launcher 2\.minecraft\libraries\net\fabricmc\sponge-mixin' -Recurse -File -Filter 'sponge-mixin-*.jar' |
        Sort-Object FullName -Descending |
        Select-Object -First 1
    if ($null -eq $mixinLibrary) {
        throw 'Sponge Mixin library was not found.'
    }

    $sourcePaths = @($javaSources | ForEach-Object { $_.FullName })
    & $javacExecutable --release 21 -proc:none -encoding UTF-8 -classpath $mixinLibrary.FullName -d $classesDirectory @sourcePaths
    if ($LASTEXITCODE -ne 0) {
        throw "javac.exe failed with exit code $LASTEXITCODE"
    }
}

if (Test-Path -LiteralPath $outputPath) {
    Remove-Item -LiteralPath $outputPath -Force
}

$jarArguments = @('--create', '--file', $outputPath, '-C', $stagingResourcesDirectory, '.')
if (Test-Path -LiteralPath $classesDirectory) {
    $jarArguments += @('-C', $classesDirectory, '.')
}
& $jarExecutable @jarArguments
if ($LASTEXITCODE -ne 0) {
    throw "jar.exe failed with exit code $LASTEXITCODE"
}

$hash = (Get-FileHash -LiteralPath $outputPath -Algorithm SHA256).Hash
$entryCount = (& $jarExecutable --list --file $outputPath | Measure-Object).Count
$manifest = [ordered]@{
    version = $Version
    file = $outputName
    sha256 = $hash
    entries = $entryCount
    sourceTranslationKeys = $sourceTranslationKeyCount
    translationKeys = $translationKeyCount
    preferredResourcePack = $PreferredResourcePack
    preferredResourcePackSha256 = (Get-FileHash -LiteralPath $PreferredResourcePack -Algorithm SHA256).Hash
    preferredPackKeys = $preferredKeys.Count
    suppressedConflicts = $suppressedConflictCount
    builtAt = (Get-Date).ToString('yyyy-MM-ddTHH:mm:ssK')
}
$manifestPath = Join-Path $buildDirectory "build-$Version.json"
$manifestJson = $manifest | ConvertTo-Json -Depth 5
[IO.File]::WriteAllText($manifestPath, $manifestJson + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))

Write-Host "Built: $outputPath"
Write-Host "SHA-256: $hash"
Write-Host "Source translation keys: $sourceTranslationKeyCount"
Write-Host "Protected by CHS.zip: $suppressedConflictCount"
Write-Host "Packaged fallback keys: $translationKeyCount"
