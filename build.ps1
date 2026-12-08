<#
.SYNOPSIS
    Empacota o canal HypeTv (Roku) em um .zip pronto para sideload.

.DESCRIPTION
    Gera hypetv.zip na raiz do workspace contendo apenas:
      manifest, source/, components/, fonts/, images/
    Exclui docs (.md), .agents/, .git/, skills-lock.json e o próprio
    build.ps1. O manifest fica na raiz do .zip, como o Roku exige.
    Ao final, valida o conteúdo do .zip e exibe o tamanho em bytes.

.EXAMPLE
    .\build.ps1
    .\build.ps1 -OutputPath C:\temp\hypetv.zip
#>
[CmdletBinding()]
param(
    [string]$OutputPath = ""
)

$ErrorActionPreference = "Stop"

$root = $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($root)) { $root = (Get-Location).Path }
if ([string]::IsNullOrWhiteSpace($OutputPath)) { $OutputPath = Join-Path $root "hypetv.zip" }

$required = @("manifest", "source", "components", "fonts", "images")
foreach ($item in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $item))) {
        throw "Item obrigatorio ausente na raiz do canal: $item"
    }
}

# Area de staging limpa: so vai para dentro do .zip o que esta na lista.
$staging = Join-Path ([System.IO.Path]::GetTempPath()) ("hypetv-build-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Path $staging | Out-Null

try {
    Copy-Item -LiteralPath (Join-Path $root "manifest") -Destination $staging
    foreach ($dir in @("source", "components", "fonts", "images")) {
        Copy-Item -LiteralPath (Join-Path $root $dir) -Destination $staging -Recurse
    }

    if (Test-Path -LiteralPath $OutputPath) {
        Remove-Item -LiteralPath $OutputPath -Force
    }
    # ZipFile do .NET com separador '/' explicito nas entradas: o Roku
    # (Linux) espera caminhos com '/', nao o '\' do Compress-Archive.
    Add-Type -AssemblyName System.IO.Compression
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zipOut = [System.IO.Compression.ZipFile]::Open($OutputPath, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        $files = Get-ChildItem -LiteralPath $staging -Recurse -File
        foreach ($file in $files) {
            $entryName = $file.FullName.Substring($staging.Length).TrimStart('\', '/') -replace '\\', '/'
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zipOut, $file.FullName, $entryName) | Out-Null
        }
    }
    finally {
        $zipOut.Dispose()
    }

    # Validacao: manifest na raiz, nenhum .md/.agents/.git, contagem de entradas.
    $zip = [System.IO.Compression.ZipFile]::OpenRead($OutputPath)
    try {
        $names = @($zip.Entries | ForEach-Object { $_.FullName })
        if ($names -notcontains "manifest") {
            throw "Zip invalido: 'manifest' nao esta na raiz do pacote."
        }
        $bad = @($names | Where-Object { $_ -match '(^|/)(\.agents|\.git)(/|$)' -or $_ -like "*.md" -or $_ -eq "build.ps1" })
        if ($bad.Count -gt 0) {
            throw "Zip invalido: entradas fora do pacote do canal: $($bad -join ', ')"
        }
        $entryCount = $names.Count
    }
    finally {
        $zip.Dispose()
    }

    $size = (Get-Item -LiteralPath $OutputPath).Length
    Write-Host "Pacote gerado: $OutputPath"
    Write-Host "Entradas no zip: $entryCount"
    Write-Host "Tamanho final: $size bytes"
}
finally {
    if (Test-Path -LiteralPath $staging) {
        Remove-Item -LiteralPath $staging -Recurse -Force
    }
}
