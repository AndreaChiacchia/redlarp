<#
.SYNOPSIS
    Compila (e opcionalmente empacota) o `larp.exe` no Windows usando MSVC + Cargo.

.EXAMPLE
    .\tools\release.ps1
    Compila `cargo build --release -p larp`.

.EXAMPLE
    .\tools\release.ps1 -Profile fast
    Compila `cargo build --profile fast -p larp` com `-C target-cpu=x86-64-v3`.

.EXAMPLE
    .\tools\release.ps1 -Profile fast -PackageName v1.3.0-amd-fase1
    Compila e empacota em `..\larp-amd-builds\v1.3.0-amd-fase1\` (`bin\larp.exe` + `bin\shader-replace\` + `.zip`).
#>
[CmdletBinding()]
param(
    [ValidateSet("release", "fast")]
    [string]$Profile = "release",

    [string]$TargetCpu = "",

    [string]$PackageName = "",

    [switch]$SkipBuild
)

$ErrorActionPreference = "Stop"

function Import-VcVars64 {
    if (Get-Command link.exe -ErrorAction SilentlyContinue) {
        return
    }

    $candidates = @()
    $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    if (Test-Path $vswhere) {
        $installPath = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath 2>$null
        if ($installPath) {
            $candidates += Join-Path $installPath "VC\Auxiliary\Build\vcvars64.bat"
        }
    }

    foreach ($ver in @("18", "2022", "2019")) {
        foreach ($ed in @("Community", "Professional", "Enterprise", "BuildTools")) {
            $candidates += "C:\Program Files\Microsoft Visual Studio\$ver\$ed\VC\Auxiliary\Build\vcvars64.bat"
            $candidates += "C:\Program Files (x86)\Microsoft Visual Studio\$ver\$ed\VC\Auxiliary\Build\vcvars64.bat"
        }
    }

    $vcvars = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $vcvars) {
        throw "vcvars64.bat nao encontrado. Instale o Visual Studio / Build Tools com C++."
    }

    Write-Host "Inicializando MSVC: $vcvars" -ForegroundColor Cyan
    $envLines = cmd /c "`"$vcvars`" >nul && set"
    foreach ($line in $envLines) {
        if ($line -match '^([^=]+)=(.*)$') {
            [System.Environment]::SetEnvironmentVariable($matches[1], $matches[2], "Process")
        }
    }
}

$root = (git rev-parse --show-toplevel).Trim()
if (-not $root) {
    throw "Nao foi possivel localizar a raiz do repositorio git."
}
Push-Location $root
try {
    Import-VcVars64

    if (-not $TargetCpu -and $Profile -eq "fast") {
        $TargetCpu = "x86-64-v3"
    }

    $prevRustFlags = $env:RUSTFLAGS
    if ($TargetCpu) {
        $cpuFlag = "-C target-cpu=$TargetCpu"
        if ($env:RUSTFLAGS) {
            if ($env:RUSTFLAGS -notmatch "target-cpu=") {
                $env:RUSTFLAGS = "$($env:RUSTFLAGS) $cpuFlag"
            }
        } else {
            $env:RUSTFLAGS = $cpuFlag
        }
        Write-Host "RUSTFLAGS = $($env:RUSTFLAGS)" -ForegroundColor DarkGray
    }

    if (-not $SkipBuild) {
        Write-Host "Executando: cargo build --profile $Profile -p larp" -ForegroundColor Green
        & cargo build --profile $Profile -p larp
        if ($LASTEXITCODE -ne 0) {
            throw "cargo build falhou com codigo $LASTEXITCODE"
        }
    }

    $exe = Join-Path $root "target\$Profile\larp.exe"
    if (-not (Test-Path $exe)) {
        throw "Binario nao encontrado em $exe"
    }

    $hash = (Get-FileHash $exe -Algorithm SHA256).Hash.ToLowerInvariant()
    $sizeMb = [math]::Round((Get-Item $exe).Length / 1MB, 2)
    Write-Host "OK: $exe ($sizeMb MB, sha256: $hash)" -ForegroundColor Green

    if ($PackageName) {
        $replace = Join-Path $root "target\shader-replace"
        if (-not (Test-Path $replace)) {
            throw "Pasta $replace nao encontrada."
        }

        $outDir = Join-Path (Split-Path $root -Parent) "larp-amd-builds\$PackageName"
        $stageBin = Join-Path $outDir "stage\bin"
        if (Test-Path $outDir) {
            Remove-Item $outDir -Recurse -Force
        }
        New-Item -ItemType Directory -Path $stageBin -Force | Out-Null

        Copy-Item $exe (Join-Path $stageBin "larp.exe") -Force
        Copy-Item $replace (Join-Path $stageBin "shader-replace") -Recurse -Force

        $zipPath = Join-Path $outDir "larp-$PackageName-windows-amd-UPDATE.zip"
        Compress-Archive -Path (Join-Path $outDir "stage\*") -DestinationPath $zipPath -Force
        Write-Host "Pacote gerado: $zipPath" -ForegroundColor Green
    }
}
finally {
    $env:RUSTFLAGS = $prevRustFlags
    Pop-Location
}
