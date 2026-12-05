param([switch]$SkipSignature)
$ErrorActionPreference = 'Stop'
$repositoryRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$catalogPath = Join-Path $repositoryRoot 'catalog.json'
$signaturePath = Join-Path $repositoryRoot 'catalog.json.sig'
$publicKeyPath = Join-Path $repositoryRoot 'catalog-public-key.pem'
$catalogBytes = [IO.File]::ReadAllBytes($catalogPath)
if ($catalogBytes.Length -gt 1024 * 1024) { throw 'Catalog exceeds the 1 MiB limit.' }
$catalog = [IO.File]::ReadAllText($catalogPath, [Text.Encoding]::UTF8) | ConvertFrom-Json
if ($catalog.catalogSchema -ne 1 -or $catalog.channel -ne 'stable' -or $catalog.sequence -lt 1) {
    throw 'Catalog metadata is invalid.'
}
if ($catalog.minimumToolboxVersion -notmatch '^\d+\.\d+\.\d+$') {
    throw 'Minimum toolbox version is invalid.'
}
$allowedVersions = @('0.2.4', '0.2.5', '0.2.6')
$entries = @($catalog.templates)
if ($entries.Count -ne $allowedVersions.Count) { throw 'Catalog must contain each supported client version once.' }
$seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($entry in $entries) {
    if ($entry.clientVersion -notin $allowedVersions -or -not $seen.Add([string]$entry.clientVersion)) {
        throw 'Catalog contains an unsupported or duplicate client version.'
    }
    if ($entry.file -notmatch '^templates/kumiryo/(0\.2\.[456])\.json$' -or
        $entry.sha256 -notmatch '^[a-f0-9]{64}$' -or $entry.templateSchema -ne 1) {
        throw 'Template asset metadata is invalid.'
    }
    $path = [IO.Path]::GetFullPath((Join-Path $repositoryRoot $entry.file.Replace('/', [IO.Path]::DirectorySeparatorChar)))
    if (-not $path.StartsWith($repositoryRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Template path escaped the repository.'
    }
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Template asset is missing: $($entry.file)" }
    $item = Get-Item -LiteralPath $path -Force
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Template asset cannot be a reparse point.' }
    if ($item.Length -gt 1024 * 1024) { throw 'Template asset exceeds the 1 MiB limit.' }
    $actualHash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualHash -ne $entry.sha256) { throw "Template hash mismatch: $($entry.file)" }
    $template = [IO.File]::ReadAllText($path, [Text.Encoding]::UTF8) | ConvertFrom-Json
    if ($template.schema -ne 1 -or $template.sourceVersion -ne $entry.clientVersion) {
        throw "Template schema or client version mismatch: $($entry.file)"
    }
    $requiredModules = @('overrideDns', 'globalAddedRules', 'appSettingProps', 'networkProps', 'vpnProps',
        'themeProps', 'proxiesStyleProps', 'windowProps', 'patchClashConfig')
    $actualModules = @($template.settings.PSObject.Properties.Name)
    if ($actualModules.Count -ne $requiredModules.Count -or
        @($requiredModules | Where-Object { $_ -notin $actualModules }).Count -gt 0) {
        throw "Template module set is invalid: $($entry.file)"
    }
    if (@($template.settings.globalAddedRules).Count -gt 5000) { throw 'Template rule count exceeds the limit.' }
    foreach ($rule in @($template.settings.globalAddedRules)) {
        if (-not ($rule.value -is [string]) -or $rule.value.Length -gt 4096 -or $rule.value.IndexOf([char]10) -ge 0) {
            throw 'Template contains an invalid routing rule.'
        }
    }
    $secretNames = [Collections.Generic.List[string]]::new()
    function Find-ForbiddenKey($node, [string]$parentPath) {
        if ($null -eq $node) { return }
        if ($node -is [System.Management.Automation.PSCustomObject]) {
            foreach ($property in $node.PSObject.Properties) {
                if (-not $parentPath.EndsWith('/nameserver-policy', [StringComparison]::Ordinal) -and
                    $property.Name -match '^(?i:password|secret|token|auth_token|auth_data|authorization|access_token|refresh_token|client_secret|private-key|private_key|uuid|cookie|credential|credentials|subscription|subscription-url|subscriptionUrl|proxies|proxy-providers|profiles|currentProfileId|script|scripts)$') {
                    $secretNames.Add($property.Name)
                }
                Find-ForbiddenKey $property.Value ($parentPath + '/' + $property.Name)
            }
        }
        elseif ($node -is [array]) {
            foreach ($child in $node) { Find-ForbiddenKey $child ($parentPath + '[]') }
        }
        elseif ($node -is [string] -and $node -match '^https?://') {
            $uri = [Uri]$node
            if ($uri.UserInfo.Length -gt 0 -or $uri.Query -match '(?i)(?:token|key|password|auth|secret)=') {
                $secretNames.Add('credential-bearing URL')
            }
        }
    }
    Find-ForbiddenKey $template.settings ''
    if ($secretNames.Count -gt 0) { throw 'Template contains a forbidden credential, subscription or script field.' }
}
if (-not $SkipSignature) {
    if (-not (Test-Path -LiteralPath $signaturePath -PathType Leaf)) { throw 'Catalog signature is missing.' }
    $signatureText = [IO.File]::ReadAllText($signaturePath, [Text.Encoding]::UTF8).Trim()
    $signature = [Convert]::FromBase64String($signatureText)
    $key = [Security.Cryptography.ECDsa]::Create()
    try {
        $key.ImportFromPem([IO.File]::ReadAllText($publicKeyPath, [Text.Encoding]::UTF8))
        if (-not $key.VerifyData($catalogBytes, $signature, [Security.Cryptography.HashAlgorithmName]::SHA256)) {
            throw 'Catalog ECDSA signature is invalid.'
        }
    }
    finally { $key.Dispose() }
}
[pscustomobject]@{ Success = $true; CatalogSchema = $catalog.catalogSchema; Sequence = $catalog.sequence; Templates = $entries.Count; SignatureVerified = (-not $SkipSignature) } | ConvertTo-Json -Compress
