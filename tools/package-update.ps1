<#
.SYNOPSIS
    Lays out the UPDATE package from a release build: bin\larp.exe,
    bin\shader-replace\, the redlarp.cmd launcher, BUILD.txt and
    SHA256SUMS.txt; with -Zip, zips it too.

.DESCRIPTION
    Used by the Release and Dev build workflows, and by hand after
    `cargo build --release -p larp`. The package is extracted over a working
    $Base Larp\ folder.

.EXAMPLE
    .\tools\package-update.ps1 -Title "RedLarp local" -Zip out\redlarp-local-windows-amd-UPDATE.zip
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Title,

    [string]$Base = "larp v1.3.0",

    [string]$Out = "out/package",

    [string]$Zip = "",

    [string]$Exe = "target/release/larp.exe"
)

$ErrorActionPreference = "Stop"
Push-Location (git rev-parse --show-toplevel)
try {
    foreach ($need in $Exe, "target/shader-replace") {
        if (-not (Test-Path $need)) { throw "no ${need}: build first (cargo build --release -p larp)" }
    }
    if (Test-Path $Out) { Remove-Item -Recurse -Force $Out }
    New-Item -ItemType Directory -Force "$Out/bin" | Out-Null
    Copy-Item $Exe "$Out/bin/larp.exe"
    Copy-Item -Recurse target/shader-replace "$Out/bin/shader-replace"
    Copy-Item tools/redlarp-launch/redlarp.cmd "$Out/redlarp.cmd"
    Copy-Item tools/redlarp-launch/redlarp.ps1 "$Out/bin/redlarp.ps1"

    $rev = git rev-parse --short=12 HEAD
    @(
        "$Title ($rev) - Windows, AMD Radeon - UPDATE"
        "Extract over a $Base Larp\ folder and start redlarp.cmd."
        "What changed: CHANGELOG.md in the source at $rev."
    ) | Set-Content -Encoding ascii "$Out/BUILD.txt"

    $full = (Resolve-Path $Out).Path
    Get-ChildItem -Recurse $Out -File | Where-Object Name -ne "SHA256SUMS.txt" | ForEach-Object {
        "{0}  {1}" -f (Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLower(), $_.FullName.Substring($full.Length + 1)
    } | Set-Content -Encoding ascii "$Out/SHA256SUMS.txt"

    if ($Zip) {
        # .NET's ZipFile rather than Compress-Archive, whose Windows PowerShell
        # 5.1 version writes "\" into entry names (unzip on Linux keeps them).
        Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
        $zipPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Zip)
        New-Item -ItemType Directory -Force (Split-Path $zipPath) | Out-Null
        if (Test-Path $zipPath) { Remove-Item $zipPath }
        $archive = [IO.Compression.ZipFile]::Open($zipPath, [IO.Compression.ZipArchiveMode]::Create)
        try {
            Get-ChildItem -Recurse $Out -File | ForEach-Object {
                $entry = $_.FullName.Substring($full.Length + 1).Replace('\', '/')
                [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, $_.FullName, $entry, [IO.Compression.CompressionLevel]::Optimal)
            }
        }
        finally {
            $archive.Dispose()
        }
        "{0}  {1}" -f (Get-FileHash $zipPath -Algorithm SHA256).Hash.ToLower(), (Split-Path $zipPath -Leaf)
    }
}
finally {
    Pop-Location
}
