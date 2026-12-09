<#
.SYNOPSIS
    Executa os casos A/B da Fase 2 diretamente contra o pacote do jogo (sem ser sobrescrito pelo `Get-ChildItem env:LARP_*` do launch.ps1).

.EXAMPLE
    .\tools\ab-fase2.ps1 -PackageDir "F:\GTA VI Ports\larp-1.x-DEV" -Case report
    .\tools\ab-fase2.ps1 -PackageDir "F:\GTA VI Ports\larp-1.x-DEV" -Case 2a-boost
    .\tools\ab-fase2.ps1 -PackageDir "F:\GTA VI Ports\larp-1.x-DEV" -Case 2b-prime
    .\tools\ab-fase2.ps1 -PackageDir "F:\GTA VI Ports\larp-1.x-DEV" -Case 2b-joinwake
    .\tools\ab-fase2.ps1 -PackageDir "F:\GTA VI Ports\larp-1.x-DEV" -Case 2c-recprio-above
    .\tools\ab-fase2.ps1 -PackageDir "F:\GTA VI Ports\larp-1.x-DEV" -Case 2d-recprio-high
    .\tools\ab-fase2.ps1 -PackageDir "F:\GTA VI Ports\larp-1.x-DEV" -Case 2d-xma-high
#>
[CmdletBinding()]
param(
    [string]$PackageDir = "F:\GTA VI Ports\larp-1.x-DEV",

    [Parameter(Mandatory = $true)]
    [ValidateSet("base", "report", "2a-boost", "2b-prime", "2b-joinwake", "2c-recprio-above", "2d-recprio-high", "2d-xma-high", "3a-off", "3a-const", "3a-deny", "3a-full", "3b-off", "3b-shared", "3b-dred")]
    [string]$Case,

    [switch]$WithoutBoost,
    [switch]$Intro,
    [switch]$SeriesS
)

$ErrorActionPreference = 'Stop'

$here = (Resolve-Path $PackageDir).Path
$bin = Join-Path $here 'bin'
$larpExe = Join-Path $bin 'larp.exe'
if (-not (Test-Path $larpExe)) { throw "larp.exe nao encontrado em $larpExe" }

$gameFile = Join-Path $here 'game-dir.txt'
if (-not (Test-Path $gameFile)) { throw "game-dir.txt nao encontrado em $here" }
$gameDir = (Get-Content $gameFile -TotalCount 1).Trim()
$title = Join-Path $gameDir 'game_scarlett_master.exe'
if (-not (Test-Path $title)) { throw "Executavel do jogo nao encontrado em $title" }

$ini = Join-Path $here 'options.ini'
$opt = @{ frame_rate = '60'; stream_budget = 'default'; fsr_fg_version = 'default' }
if (Test-Path $ini) {
    foreach ($line in Get-Content $ini) {
        $t = ($line -replace '[;#].*$', '').Trim()
        if (-not $t) { continue }
        $k, $v = $t -split '=', 2 | ForEach-Object { $_.Trim().ToLowerInvariant() }
        if ($null -eq $v -or -not $opt.ContainsKey($k)) { continue }
        $opt[$k] = $v
    }
}

# Limpa todas as LARP_* do shell e configura o ambiente base identico ao launch.ps1
Get-ChildItem env:LARP_* | ForEach-Object { Remove-Item "env:$($_.Name)" }
$env:LARP_CACHE_DIR = Join-Path $here 'cache'
$env:LARP_DATA_DIR = Join-Path $here 'data'
$env:LARP_FRAME_RATE = $opt['frame_rate']
$env:LARP_DLSS_PATH = Join-Path $bin 'dlss'
$env:LARP_FSR_PATH = Join-Path $bin 'fsr'
$env:LARP_DS_TRIGGERS = '1'
$env:LARP_PROMPTS = 'auto'
$env:LARP_TRAINER = '1'
$env:LARP_CPU_REPORT = '1'
$env:LARP_WORLD_MENU = '1'
if ($opt['fsr_fg_version'] -ne 'default') { $env:LARP_FSR_FG_VERSION = $opt['fsr_fg_version'] }

# Flags especificas do caso A/B da Fase 2
switch ($Case) {
    'base' { }
    'report' {
        $env:LARP_JOIN_WAKE = 'report'
        $env:LARP_RECORD_PRIORITY = 'report'
    }
    '2a-boost' {
        $env:LARP_PRIORITY_BOOST = 'keep'
    }
    '2b-prime' {
        $env:LARP_JOIN_WAKE = '1'
    }
    '2b-joinwake' {
        $env:LARP_PRIORITY_BOOST = 'keep'
        $env:LARP_JOIN_WAKE = '1'
    }
    '2c-recprio-above' {
        if (-not $WithoutBoost) { $env:LARP_PRIORITY_BOOST = 'keep' }
        $env:LARP_JOIN_WAKE = '1'
        $env:LARP_RECORD_PRIORITY = 'above'
    }
    '2d-recprio-high' {
        if (-not $WithoutBoost) { $env:LARP_PRIORITY_BOOST = 'keep' }
        $env:LARP_JOIN_WAKE = '1'
        $env:LARP_RECORD_PRIORITY = '1'
        $env:LARP_XMA_PRIORITY = '1'
    }
    '2d-xma-high' {
        if (-not $WithoutBoost) { $env:LARP_PRIORITY_BOOST = 'keep' }
        $env:LARP_JOIN_WAKE = '1'
        $env:LARP_RECORD_PRIORITY = '1'
        $env:LARP_XMA_PRIORITY = '2'
    }
    '3a-off' {
        $env:LARP_ROOT_CONSTANTS_FIRST = '0'
        $env:LARP_ROOT_DENY_UNUSED = '0'
    }
    '3a-const' {
        $env:LARP_ROOT_CONSTANTS_FIRST = '1'
        $env:LARP_ROOT_DENY_UNUSED = '0'
    }
    '3a-deny' {
        $env:LARP_ROOT_CONSTANTS_FIRST = '0'
        $env:LARP_ROOT_DENY_UNUSED = '1'
    }
    '3a-full' {
        $env:LARP_ROOT_CONSTANTS_FIRST = '1'
        $env:LARP_ROOT_DENY_UNUSED = '1'
    }
    '3b-off' {
        $env:LARP_ROOT_CONSTANTS_FIRST = '1'
        $env:LARP_ROOT_DENY_UNUSED = '1'
        $env:LARP_SHARED_TABLES = '0'
    }
    '3b-shared' {
        $env:LARP_ROOT_CONSTANTS_FIRST = '1'
        $env:LARP_ROOT_DENY_UNUSED = '1'
        $env:LARP_SHARED_TABLES = '1'
    }
    '3b-dred' {
        $env:LARP_ROOT_CONSTANTS_FIRST = '1'
        $env:LARP_ROOT_DENY_UNUSED = '1'
        $env:LARP_SHARED_TABLES = '1'
        $env:LARP_D3D12_DRED = '1'
    }
}

$logs = Join-Path $here 'logs'
New-Item -ItemType Directory -Force $env:LARP_CACHE_DIR, $env:LARP_DATA_DIR, $logs | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$caseLog = Join-Path $logs "ab-fase2-$Case-$stamp.log"
$playLog = Join-Path $logs 'play.log'

Push-Location $here
try {
    $args_ = @('run', "`"$title`"", '--execute')
    if ($SeriesS) { $args_ += @('--console', 'series-s') }
    if ($opt['stream_budget'] -ne 'default') { $args_ += @('--stream-budget', $opt['stream_budget']) }
    $args_ += '--'
    if (-not $Intro) { $args_ += '-skipToIIS' }

    Write-Host "=== Fase 2 A/B: $Case ===" -ForegroundColor Cyan
    Write-Host "exe: $larpExe"
    Write-Host "log: $caseLog"
    Get-ChildItem env:LARP_* | Sort-Object Name | ForEach-Object {
        Write-Host ("  {0}={1}" -f $_.Name, $_.Value) -ForegroundColor DarkGray
    }

    $p = Start-Process -FilePath $larpExe -ArgumentList $args_ -NoNewWindow -PassThru `
        -RedirectStandardOutput $playLog -RedirectStandardError "$playLog.err"
    $null = $p.Handle
    $p.WaitForExit()
    if (Test-Path "$playLog.err") {
        Get-Content "$playLog.err" | Add-Content $playLog
        Remove-Item -LiteralPath "$playLog.err"
    }
    Copy-Item $playLog $caseLog -Force
    Write-Host "exit $($p.ExitCode) | log salvo em $caseLog" -ForegroundColor Green
    exit $p.ExitCode
}
finally {
    Pop-Location
}
