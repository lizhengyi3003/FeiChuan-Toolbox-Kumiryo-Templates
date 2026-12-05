param([string]$PrivateKeyPath = (Join-Path $env:LOCALAPPDATA 'FeiChuanToolbox\keys\kumiryo-template-catalog-private.pem'))
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$keyPath = [IO.Path]::GetFullPath($PrivateKeyPath)
if (-not (Test-Path -LiteralPath $keyPath -PathType Leaf)) { throw 'Template catalog signing key was not found.' }
if ($keyPath.StartsWith($root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Keep the private signing key outside the repository.'
}
$catalog = Join-Path $root 'catalog.json'
$signaturePath = Join-Path $root 'catalog.json.sig'
& (Join-Path $PSScriptRoot 'Test-TemplateCatalog.ps1') -SkipSignature
if (-not $?) { throw 'Unsigned catalog structure and asset validation failed.' }
$bytes = [IO.File]::ReadAllBytes($catalog)
$key = [Security.Cryptography.ECDsa]::Create()
try {
    $key.ImportFromPem([IO.File]::ReadAllText($keyPath, [Text.Encoding]::UTF8))
    $signature = $key.SignData($bytes, [Security.Cryptography.HashAlgorithmName]::SHA256)
}
finally { $key.Dispose() }
$temporary = $signaturePath + '.tmp'
[IO.File]::WriteAllText($temporary, [Convert]::ToBase64String($signature) + [Environment]::NewLine, [Text.UTF8Encoding]::new($false))
[IO.File]::Move($temporary, $signaturePath, $true)
& (Join-Path $PSScriptRoot 'Test-TemplateCatalog.ps1')
if (-not $?) { throw 'Signed catalog verification failed.' }
