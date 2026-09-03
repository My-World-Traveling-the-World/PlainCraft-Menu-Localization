param(
    [Parameter(Mandatory = $true)]
    [string]$ModsDirectory,

    [string]$ProjectDirectory = '',

    [switch]$RefreshTranslations
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression.FileSystem

if ([string]::IsNullOrWhiteSpace($ProjectDirectory)) {
    $ProjectDirectory = Split-Path -Parent $PSScriptRoot
}

$menuKeyPattern = '(?i)(^|\.)(config|configuration|option|options|gui|screen|menu|button|tooltip|category|setting|settings|title|client|server|common|general|quality|advanced|control|controls|keybind|keybinding|widget|tab|page|preset)(\.|$)'
$technicalOnlyPattern = '(?i)^(api|cpu|gpu|fps|hud|gui|ram|vram|vbo|vao|taa|taau|fxaa|msaa|ssao|ssr|pbr|lod|fov|vsync|opencl|c2me|voxy|iris|sodium|vulkan|opengl|cuda|dlss|xess|fsr|off|on)$'
$outputPath = Join-Path $ProjectDirectory 'src\main\resources\assets\zzzz_plaincraft_menu_localization\lang\zh_cn.json'
$manualPath = Join-Path $ProjectDirectory 'overrides\manual_zh_cn.json'
$manualEnglishPath = Join-Path $ProjectDirectory 'overrides\manual_english.json'
$buildDirectory = Join-Path $ProjectDirectory 'build'
$cachePath = Join-Path $buildDirectory 'translation-cache.json'
$auditPath = Join-Path $buildDirectory 'menu-language-audit.csv'
$reportPath = Join-Path $buildDirectory 'menu-language-report.md'

New-Item -ItemType Directory -Force -Path $buildDirectory | Out-Null
New-Item -ItemType Directory -Force -Path (Split-Path -Parent $outputPath) | Out-Null

function Read-ZipJson {
    param(
        [System.IO.Compression.ZipArchive]$Archive,
        [string]$EntryName
    )

    $entry = $Archive.GetEntry($EntryName)
    if ($null -eq $entry) {
        return $null
    }

    $reader = [System.IO.StreamReader]::new($entry.Open())
    try {
        $text = $reader.ReadToEnd()
    } finally {
        $reader.Dispose()
    }

    try {
        return $text | ConvertFrom-Json
    } catch {
        return $null
    }
}

function Convert-ObjectToHashtable {
    param($Object)

    $table = @{}
    if ($null -eq $Object) {
        return $table
    }

    foreach ($property in $Object.PSObject.Properties) {
        $table[[string]$property.Name] = [string]$property.Value
    }
    return $table
}

function Get-FirstLanguageValue {
    param(
        [hashtable]$Values,
        [string[]]$Keys
    )

    foreach ($key in $Keys) {
        if ($Values.ContainsKey($key) -and -not [string]::IsNullOrWhiteSpace([string]$Values[$key])) {
            return [string]$Values[$key]
        }
    }
    return ''
}

function Get-ParticleFallbackName {
    param([string]$Path)

    $parts = $Path -split '_'
    $words = foreach ($part in $parts) {
        if ([string]::IsNullOrWhiteSpace($part)) {
            continue
        }
        if ($part.Length -eq 1) {
            $part.ToUpperInvariant()
        } else {
            $part.Substring(0, 1).ToUpperInvariant() + $part.Substring(1)
        }
    }
    return ($words -join ' ')
}

function Get-PlaceholderSignature {
    param([string]$Text)

    if ([string]::IsNullOrEmpty($Text)) {
        return ''
    }

    $pattern = '%%|%(?:\d+\$)?[-#+0,(]*\d*(?:\.\d+)?[A-Za-z]|\\[nrt]|§.|\{\d+(?:,[^}]*)?\}|\$\{[^}]+\}'
    $matches = [regex]::Matches($Text, $pattern) | ForEach-Object { $_.Value }
    return (($matches | Sort-Object) -join '|')
}

function Protect-TechnicalTerms {
    param([string]$Text)

    $terms = @(
        'Minecraft', 'PlainCraft', 'C2ME', 'OpenCL', 'Voxy', 'Iris', 'Sodium',
        'Chunky', 'GPU', 'CPU', 'FPS', 'HUD', 'GUI', 'RAM', 'VRAM', 'Vulkan',
        'OpenGL', 'CUDA', 'DLSS', 'XeSS', 'FSR', 'TAAU', 'TAA', 'FXAA', 'MSAA',
        'SSAO', 'SSR', 'PBR', 'LOD', 'FOV', 'VSync', 'Xaero', 'Photon', 'Bliss'
    )

    $protected = $Text
    $tokens = @{}
    $state = [pscustomobject]@{ Index = 0 }
    foreach ($term in $terms) {
        $pattern = '(?i)(?<![A-Za-z0-9_])' + [regex]::Escape($term) + '(?![A-Za-z0-9_])'
        $protected = [regex]::Replace($protected, $pattern, {
            param($match)
            $token = "PCPROTECTED$($state.Index)"
            $tokens[$token] = $match.Value
            $state.Index++
            return $token
        })
    }

    return [pscustomobject]@{
        Text = $protected
        Tokens = $tokens
    }
}

function Restore-TechnicalTerms {
    param(
        [string]$Text,
        [hashtable]$Tokens
    )

    $restored = $Text
    foreach ($token in $Tokens.Keys) {
        $restored = $restored.Replace($token, $Tokens[$token])
        $restored = $restored.Replace($token.ToLowerInvariant(), $Tokens[$token])
    }
    return $restored
}

function Normalize-Translation {
    param(
        [string]$Key,
        [string]$English,
        [string]$Chinese
    )

    $normalized = $Chinese
    $normalized = $normalized.Replace('生物群落', '生物群系')
    $normalized = $normalized.Replace('Nvidia', 'NVIDIA')
    $normalized = $normalized.Replace('nvidia', 'NVIDIA')
    $normalized = $normalized.Replace('voxy', 'Voxy')
    $normalized = $normalized.Replace('sodium', 'Sodium')
    $normalized = $normalized.Replace('iris', 'Iris')
    $normalized = $normalized.Replace('LoD', 'LOD')
    $normalized = $normalized.Replace('lod', 'LOD')

    if ($English -match '(?i)\bvanilla\b') {
        $normalized = $normalized.Replace('香草', '原版')
    }
    if ($English -match '(?i)\bauto(?:matic)?\b') {
        $normalized = $normalized.Replace('汽车', '自动')
    }
    if ($English -match '(?i)\bdisabled?\b') {
        $normalized = $normalized.Replace('残疾人', '禁用')
        $normalized = $normalized.Replace('残疾', '禁用')
    }
    if ($English -match '(?i)\bdiscord\b') {
        $normalized = $normalized.Replace('不和谐', 'Discord')
    }
    if ($English -match '(?i)\bmodrinth\b') {
        $normalized = [regex]::Replace($normalized, '莫德林斯\S*', 'Modrinth')
    }
    if ($English -match '(?i)\bparticles?\b') {
        $normalized = $normalized.Replace('颗粒', '粒子')
    }
    if ($English -match '(?i)\bchunks?\b' -and $English -notmatch '(?i)\bblocks?\b') {
        $normalized = $normalized.Replace('方块', '区块')
        $normalized = [regex]::Replace($normalized, '(?<!区)块', '区块')
    }
    if ($English -match '(?i)\bblocks?\b' -and $English -notmatch '(?i)\bchunks?\b') {
        $normalized = $normalized.Replace('积木', '方块')
        $normalized = $normalized.Replace('街区', '方块')
        $normalized = [regex]::Replace($normalized, '(?<!方|区)块', '方块')
    }

    return $normalized
}

function Invoke-GoogleTranslationBatch {
    param([object[]]$Items)

    $separatorPrefix = 'PCMENU_SEPARATOR_'
    $parts = [System.Collections.Generic.List[string]]::new()
    for ($index = 0; $index -lt $Items.Count; $index++) {
        if ($index -gt 0) {
            $parts.Add("<$separatorPrefix$index>")
        }
        $parts.Add([string]$Items[$index].ProtectedText)
    }

    $joined = $parts -join [Environment]::NewLine
    $url = 'https://translate.googleapis.com/translate_a/single?client=gtx&sl=en&tl=zh-CN&dt=t'
    $response = Invoke-RestMethod -Method Post -Uri $url -Body @{ q = $joined } -TimeoutSec 45
    $translated = ($response[0] | ForEach-Object { $_[0] }) -join ''
    $splitPattern = '(?:\r?\n)?<PCMENU_SEPARATOR_\d+>(?:\r?\n)?'
    $segments = [regex]::Split($translated, $splitPattern)
    if ($segments.Count -ne $Items.Count) {
        throw "Translation batch returned $($segments.Count) segments for $($Items.Count) inputs."
    }

    $result = [System.Collections.Generic.List[string]]::new()
    for ($index = 0; $index -lt $segments.Count; $index++) {
        $restored = Restore-TechnicalTerms -Text $segments[$index].Trim() -Tokens $Items[$index].Tokens
        $result.Add($restored)
    }
    return $result
}

function Invoke-LingvaTranslationBatch {
    param([object[]]$Items)

    $separatorPrefix = 'PCMENU_SEPARATOR_'
    $parts = [System.Collections.Generic.List[string]]::new()
    for ($index = 0; $index -lt $Items.Count; $index++) {
        if ($index -gt 0) {
            $parts.Add("<$separatorPrefix$index>")
        }
        $parts.Add([string]$Items[$index].ProtectedText)
    }

    $joined = $parts -join [Environment]::NewLine
    $url = 'https://lingva.ml/api/v1/en/zh/' + [uri]::EscapeDataString($joined)
    try {
        $response = Invoke-RestMethod -Uri $url -TimeoutSec 60
    } catch {
        if ($Items.Count -le 1) {
            throw
        }

        $splitAt = [Math]::Floor($Items.Count / 2)
        $left = @($Items[0..($splitAt - 1)])
        $right = @($Items[$splitAt..($Items.Count - 1)])
        return @(
            Invoke-LingvaTranslationBatch -Items $left
            Invoke-LingvaTranslationBatch -Items $right
        )
    }
    $splitPattern = '(?:\r?\n)?<PCMENU_SEPARATOR_\d+>(?:\r?\n)?'
    $segments = [regex]::Split([string]$response.translation, $splitPattern)
    if ($segments.Count -ne $Items.Count) {
        throw "Lingva returned $($segments.Count) segments for $($Items.Count) inputs."
    }

    $result = [System.Collections.Generic.List[string]]::new()
    for ($index = 0; $index -lt $segments.Count; $index++) {
        $restored = Restore-TechnicalTerms -Text $segments[$index].Trim() -Tokens $Items[$index].Tokens
        $result.Add($restored)
    }
    return $result
}

$script:MicrosoftTranslationToken = $null

function Get-MicrosoftTranslationToken {
    if ([string]::IsNullOrWhiteSpace($script:MicrosoftTranslationToken)) {
        $script:MicrosoftTranslationToken = Invoke-RestMethod -Uri 'https://edge.microsoft.com/translate/auth' -TimeoutSec 30
    }
    return $script:MicrosoftTranslationToken
}

function Invoke-MicrosoftTranslationBatch {
    param([object[]]$Items)

    $payload = [System.Collections.Generic.List[object]]::new()
    foreach ($item in $Items) {
        $payload.Add([pscustomobject]@{ Text = [string]$item.ProtectedText })
    }

    $body = ConvertTo-Json -InputObject @($payload) -Compress
    $url = 'https://api-edge.cognitive.microsofttranslator.com/translate?api-version=3.0&from=en&to=zh-Hans'
    $token = Get-MicrosoftTranslationToken
    $headers = @{ Authorization = "Bearer $token" }
    try {
        $response = Invoke-RestMethod -Method Post -Uri $url -Headers $headers -ContentType 'application/json; charset=UTF-8' -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 60
    } catch {
        $script:MicrosoftTranslationToken = $null
        $token = Get-MicrosoftTranslationToken
        $headers = @{ Authorization = "Bearer $token" }
        $response = Invoke-RestMethod -Method Post -Uri $url -Headers $headers -ContentType 'application/json; charset=UTF-8' -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 60
    }

    $responses = @($response)
    if ($responses.Count -ne $Items.Count) {
        throw "Microsoft Translator returned $($responses.Count) results for $($Items.Count) inputs."
    }

    $result = [System.Collections.Generic.List[string]]::new()
    for ($index = 0; $index -lt $responses.Count; $index++) {
        $translated = [string]$responses[$index].translations[0].text
        $restored = Restore-TechnicalTerms -Text $translated.Trim() -Tokens $Items[$index].Tokens
        $result.Add($restored)
    }
    return $result
}

$script:GoogleTranslationBlocked = $false
$script:MicrosoftTranslationBlocked = $false

function Invoke-TranslationBatch {
    param([object[]]$Items)

    if (-not $script:MicrosoftTranslationBlocked) {
        try {
            return Invoke-MicrosoftTranslationBatch -Items $Items
        } catch {
            $script:MicrosoftTranslationBlocked = $true
            Write-Warning 'Microsoft Translator is unavailable; switching to fallback providers.'
        }
    }

    if (-not $script:GoogleTranslationBlocked) {
        try {
            return Invoke-GoogleTranslationBatch -Items $Items
        } catch {
            $script:GoogleTranslationBlocked = $true
            Write-Warning 'Google Translate is rate-limited; switching to Lingva for this run.'
        }
    }

    return Invoke-LingvaTranslationBatch -Items $Items
}

function Invoke-Translation {
    param([object[]]$AuditRows)

    $cache = @{}
    if ((Test-Path -LiteralPath $cachePath) -and -not $RefreshTranslations) {
        try {
            $cacheObject = Get-Content -LiteralPath $cachePath -Raw -Encoding UTF8 | ConvertFrom-Json
            $cache = Convert-ObjectToHashtable -Object $cacheObject
        } catch {
            $cache = @{}
        }
    }

    $uniqueEnglish = $AuditRows |
        Select-Object -ExpandProperty English -Unique |
        Where-Object { -not [string]::IsNullOrWhiteSpace($_) }

    $pending = [System.Collections.Generic.List[object]]::new()
    foreach ($english in $uniqueEnglish) {
        if ($cache.ContainsKey($english)) {
            continue
        }
        if ($english -notmatch '[A-Za-z]' -or $english.Trim() -match $technicalOnlyPattern) {
            $cache[$english] = $english
            continue
        }

        $protected = Protect-TechnicalTerms -Text $english
        $pending.Add([pscustomobject]@{
            English = $english
            ProtectedText = $protected.Text
            Tokens = $protected.Tokens
        })
    }

    $batchSize = 50
    for ($offset = 0; $offset -lt $pending.Count; $offset += $batchSize) {
        $last = [Math]::Min($offset + $batchSize - 1, $pending.Count - 1)
        $batch = @($pending[$offset..$last])
        $translated = $null
        for ($attempt = 1; $attempt -le 3; $attempt++) {
            try {
                $translated = Invoke-TranslationBatch -Items $batch
                break
            } catch {
                if ($attempt -eq 3) {
                    throw
                }
                Start-Sleep -Milliseconds (500 * $attempt)
            }
        }

        for ($index = 0; $index -lt $batch.Count; $index++) {
            $english = [string]$batch[$index].English
            $chinese = [string]$translated[$index]
            if ((Get-PlaceholderSignature -Text $english) -ne (Get-PlaceholderSignature -Text $chinese)) {
                $chinese = $english
            }
            $cache[$english] = $chinese
        }

        if (($offset % 200) -eq 0 -or $last -eq ($pending.Count - 1)) {
            Write-Host ("Translated {0}/{1} unique menu strings" -f ($last + 1), $pending.Count)
            $cacheJson = $cache | ConvertTo-Json -Depth 5
            [IO.File]::WriteAllText($cachePath, $cacheJson + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
        }
        Start-Sleep -Milliseconds 120
    }

    return $cache
}

if (-not (Test-Path -LiteralPath $ModsDirectory)) {
    throw "Mods directory does not exist: $ModsDirectory"
}

$auditRows = [System.Collections.Generic.List[object]]::new()
$seenKeys = @{}
$allEnglishValues = @{}
$allChineseValues = @{}
$particleEntries = @{}
foreach ($jar in Get-ChildItem -LiteralPath $ModsDirectory -File -Filter '*.jar' | Sort-Object Name) {
    try {
        $archive = [System.IO.Compression.ZipFile]::OpenRead($jar.FullName)
    } catch {
        continue
    }

    try {
        foreach ($entry in $archive.Entries) {
            if ($entry.FullName -notmatch '^assets/([^/]+)/particles/(.+)\.json$') {
                continue
            }

            $particleNamespace = $matches[1]
            $particlePath = $matches[2]
            $particleLanguageKey = "options.particles.$particleNamespace.$particlePath"
            if (-not $particleEntries.ContainsKey($particleLanguageKey)) {
                $particleEntries[$particleLanguageKey] = [pscustomobject]@{
                    Key = $particleLanguageKey
                    Namespace = $particleNamespace
                    Path = $particlePath
                    SourceJar = $jar.Name
                }
            }
        }

        $namespaces = $archive.Entries |
            Where-Object { $_.FullName -match '^assets/([^/]+)/lang/en_us\.json$' } |
            ForEach-Object { if ($_.FullName -match '^assets/([^/]+)/lang/') { $matches[1] } } |
            Sort-Object -Unique

        foreach ($namespace in $namespaces) {
            $englishObject = Read-ZipJson -Archive $archive -EntryName "assets/$namespace/lang/en_us.json"
            if ($null -eq $englishObject) {
                continue
            }
            $chineseObject = Read-ZipJson -Archive $archive -EntryName "assets/$namespace/lang/zh_cn.json"
            $chinese = Convert-ObjectToHashtable -Object $chineseObject

            $englishProperties = @($englishObject.PSObject.Properties)
            foreach ($property in $englishProperties) {
                $key = [string]$property.Name
                if (-not $allEnglishValues.ContainsKey($key)) {
                    $allEnglishValues[$key] = [string]$property.Value
                }
            }
            foreach ($property in @($chineseObject.PSObject.Properties)) {
                $key = [string]$property.Name
                $value = [string]$property.Value
                if (-not $allChineseValues.ContainsKey($key) -and -not [string]::IsNullOrWhiteSpace($value)) {
                    $allChineseValues[$key] = $value
                }
            }

            $allEnglishKeys = @{}
            $eligibleKeys = @{}
            foreach ($property in $englishProperties) {
                $key = [string]$property.Name
                $allEnglishKeys[$key] = $true
                if ($key -match $menuKeyPattern) {
                    $eligibleKeys[$key] = $true
                }
            }
            foreach ($property in $englishProperties) {
                $key = [string]$property.Name
                if ($key.EndsWith('.tooltip', [StringComparison]::OrdinalIgnoreCase)) {
                    $baseKey = $key.Substring(0, $key.Length - '.tooltip'.Length)
                    if ($allEnglishKeys.ContainsKey($baseKey)) {
                        $eligibleKeys[$baseKey] = $true
                    }
                }
            }

            foreach ($property in $englishProperties) {
                $key = [string]$property.Name
                $english = [string]$property.Value
                if ([string]::IsNullOrWhiteSpace($english) -or -not $eligibleKeys.ContainsKey($key) -or $seenKeys.ContainsKey($key)) {
                    continue
                }

                $existingChinese = if ($chinese.ContainsKey($key)) { [string]$chinese[$key] } else { '' }
                $reason = $null
                if (-not $chinese.ContainsKey($key)) {
                    $reason = 'missing'
                } elseif ($existingChinese -eq $english -and $english -match '[A-Za-z]') {
                    $reason = 'same_as_english'
                } elseif ($existingChinese -match '[A-Za-z]{3,}' -and $existingChinese -notmatch '[\u4e00-\u9fff]') {
                    $reason = 'english_only'
                }

                if ($null -ne $reason) {
                    $seenKeys[$key] = $true
                    $auditRows.Add([pscustomobject]@{
                        Key = $key
                        English = $english
                        ExistingChinese = $existingChinese
                        Reason = $reason
                        Namespace = $namespace
                        SourceJar = $jar.Name
                    })
                }
            }
        }
    } finally {
        $archive.Dispose()
    }
}

$instanceDirectory = Split-Path -Parent (Resolve-Path -LiteralPath $ModsDirectory)
$sodiumExtraOptionsPath = Join-Path $instanceDirectory 'config\sodium-extra-options.json'
if (Test-Path -LiteralPath $sodiumExtraOptionsPath) {
    try {
        $sodiumExtraOptions = Get-Content -LiteralPath $sodiumExtraOptionsPath -Raw -Encoding UTF8 | ConvertFrom-Json
        foreach ($property in @($sodiumExtraOptions.particle_settings.other.PSObject.Properties)) {
            $particleId = [string]$property.Name
            if ($particleId -notmatch '^([^:]+):(.+)$') {
                continue
            }

            $particleNamespace = $matches[1]
            $particlePath = $matches[2]
            $particleLanguageKey = "options.particles.$particleNamespace.$particlePath"
            if (-not $particleEntries.ContainsKey($particleLanguageKey)) {
                $particleEntries[$particleLanguageKey] = [pscustomobject]@{
                    Key = $particleLanguageKey
                    Namespace = $particleNamespace
                    Path = $particlePath
                    SourceJar = 'sodium-extra-options.json'
                }
            }
        }
    } catch {
        Write-Warning "Unable to read Sodium Extra particle registry snapshot: $sodiumExtraOptionsPath"
    }
}

$dynamicParticleRows = 0
foreach ($particle in $particleEntries.Values | Sort-Object Key) {
    $key = [string]$particle.Key
    if ($seenKeys.ContainsKey($key)) {
        continue
    }

    $targetChinese = if ($allChineseValues.ContainsKey($key)) { [string]$allChineseValues[$key] } else { '' }
    if ($targetChinese -match '[\u4e00-\u9fff]') {
        continue
    }

    $namespace = [string]$particle.Namespace
    $path = [string]$particle.Path
    $dottedPath = $path.Replace('/', '.')
    $englishCandidates = @(
        $key,
        "particle.$namespace.$path",
        "particle.$namespace.$dottedPath",
        "$namespace.$path",
        "$namespace.$dottedPath"
    )
    $chineseCandidates = @(
        "particle.$namespace.$path",
        "particle.$namespace.$dottedPath",
        "$namespace.$path",
        "$namespace.$dottedPath"
    )

    $english = Get-FirstLanguageValue -Values $allEnglishValues -Keys $englishCandidates
    if ([string]::IsNullOrWhiteSpace($english)) {
        $english = Get-ParticleFallbackName -Path $path
    }
    $existingChinese = Get-FirstLanguageValue -Values $allChineseValues -Keys $chineseCandidates
    if ($existingChinese -notmatch '[\u4e00-\u9fff]') {
        $existingChinese = ''
    }

    $seenKeys[$key] = $true
    $dynamicParticleRows++
    $auditRows.Add([pscustomobject]@{
        Key = $key
        English = $english
        ExistingChinese = $existingChinese
        Reason = 'dynamic_particle'
        Namespace = $namespace
        SourceJar = [string]$particle.SourceJar
    })
}

$auditRows | Sort-Object SourceJar, Key | Export-Csv -LiteralPath $auditPath -NoTypeInformation -Encoding UTF8
$translationCache = Invoke-Translation -AuditRows $auditRows
$manual = @{}
if (Test-Path -LiteralPath $manualPath) {
    $manualObject = Get-Content -LiteralPath $manualPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $manual = Convert-ObjectToHashtable -Object $manualObject
}
$manualEnglish = @{}
if (Test-Path -LiteralPath $manualEnglishPath) {
    $manualEnglishObject = Get-Content -LiteralPath $manualEnglishPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $manualEnglish = Convert-ObjectToHashtable -Object $manualEnglishObject
}

$translations = [ordered]@{}
foreach ($row in $auditRows | Sort-Object Key) {
    $englishLookup = $row.English.Trim()
    if ($manual.ContainsKey($row.Key)) {
        $translation = $manual[$row.Key]
    } elseif ($manualEnglish.ContainsKey($englishLookup)) {
        $translation = $manualEnglish[$englishLookup]
    } elseif ($row.Reason -eq 'dynamic_particle' -and -not [string]::IsNullOrWhiteSpace([string]$row.ExistingChinese)) {
        $translation = [string]$row.ExistingChinese
    } elseif ($translationCache.ContainsKey($row.English)) {
        $translation = $translationCache[$row.English]
    } else {
        $translation = $row.English
    }
    $translations[$row.Key] = Normalize-Translation -Key $row.Key -English $row.English -Chinese $translation
}

$json = $translations | ConvertTo-Json -Depth 5
[IO.File]::WriteAllText($outputPath, $json + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))

$remainingEnglish = @($translations.GetEnumerator() | Where-Object {
    $_.Value -match '[A-Za-z]{3,}' -and $_.Value -notmatch '[\u4e00-\u9fff]' -and $_.Value.Trim() -notmatch $technicalOnlyPattern
})
$byJar = $auditRows | Group-Object SourceJar | Sort-Object Count -Descending
$report = [System.Collections.Generic.List[string]]::new()
$report.Add('# PlainCraft 菜单汉化扫描报告')
$report.Add('')
$report.Add("- 扫描 Mod：$((Get-ChildItem -LiteralPath $ModsDirectory -File -Filter '*.jar').Count)")
$report.Add("- 发现需补充的菜单语言键：$($auditRows.Count)")
$report.Add("- Sodium Extra 动态粒子名称：$dynamicParticleRows / $($particleEntries.Count)")
$report.Add("- 生成翻译：$($translations.Count)")
$report.Add("- 仍为纯英文的非技术项：$($remainingEnglish.Count)")
$report.Add('')
$report.Add('## 缺失最多的 Mod')
$report.Add('')
foreach ($group in $byJar | Select-Object -First 40) {
    $report.Add("- $($group.Name)：$($group.Count)")
}
$report.Add('')
$report.Add('## 说明')
$report.Add('')
$report.Add('- 除标准菜单语言键外，也扫描全部 Mod 的粒子资源，为 Sodium Extra 动态粒子页生成标准名称键。')
$report.Add('- 直接写死在 Java、原生库或图片中的英文需要单独做 Mixin 或资源适配。')
$report.Add('- 光影包设置使用独立语言文件，不包含在本 Fabric Mod 的扫描范围内。')
[IO.File]::WriteAllLines($reportPath, $report, [Text.UTF8Encoding]::new($false))

Write-Host "Audit: $auditPath"
Write-Host "Report: $reportPath"
Write-Host "Generated: $outputPath"
Write-Host "Translation keys: $($translations.Count)"
Write-Host "Remaining pure-English values: $($remainingEnglish.Count)"
