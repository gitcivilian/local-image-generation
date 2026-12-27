$ErrorActionPreference = 'Stop'
$culture = [Globalization.CultureInfo]::InvariantCulture

function Read-Setting($Label, $Default, [scriptblock]$Validate, $Hint) {
    while ($true) {
        $value = (Read-Host "$Label [$Default]").Trim()
        if ($value -eq '') { return $Default }
        if (& $Validate $value) { return $value }
        Write-Host $Hint -ForegroundColor Yellow
    }
}

$backend = if ($env:SD_DEFAULT_BACKEND -eq 'cpu') { 'cpu' } else { 'Vulkan0' }
$width = 512
$height = 512
$steps = 8
$cfg = '1'
$sampler = 'euler_a'
$scheduler = 'karras'
$seed = -1
$tiling = 'on'

Write-Host 'SD Turbo - local image generation'
$mode = Read-Setting 'Mode: 1 = Quick, 2 = Advanced' '1' { $args[0] -in '1', '2' } 'Enter 1 or 2.'
if ($mode -eq '2') {
    Write-Host 'Press Enter to keep any default. SD Turbo is tuned for 512x512 and low step counts.'
    $validDimension = { $args[0] -match '^\d{3}$' -and [int]$args[0] -ge 256 -and [int]$args[0] -le 768 -and ([int]$args[0] % 64) -eq 0 }
    $width = Read-Setting 'Width' $width $validDimension 'Enter a multiple of 64 from 256 to 768.'
    $height = Read-Setting 'Height' $height $validDimension 'Enter a multiple of 64 from 256 to 768.'
    $steps = Read-Setting 'Steps' $steps { $args[0] -match '^\d{1,2}$' -and [int]$args[0] -in (1..30) } 'Enter a whole number from 1 to 30.'
    $cfg = Read-Setting 'CFG (prompt guidance)' $cfg {
        $n = 0.0
        [double]::TryParse($args[0], [Globalization.NumberStyles]::AllowDecimalPoint, $culture, [ref]$n) -and $n -ge 1 -and $n -le 15
    } 'Enter a number from 1 to 15, using a period for decimals.'
    $sampler = Read-Setting 'Sampler' $sampler { $args[0] -cin 'euler_a', 'euler', 'heun', 'dpm++2m', 'ddim_trailing' } 'Choose euler_a, euler, heun, dpm++2m, or ddim_trailing.'
    $scheduler = Read-Setting 'Scheduler' $scheduler { $args[0] -cin 'karras', 'discrete', 'exponential', 'sgm_uniform' } 'Choose karras, discrete, exponential, or sgm_uniform.'
    $seed = Read-Setting 'Seed (-1 for random)' $seed {
        $n = 0
        [int]::TryParse($args[0], [ref]$n) -and $n -ge -1
    } 'Enter -1 or a whole number from 0 to 2147483647.'
    $backend = Read-Setting 'Device (Vulkan0 or cpu)' $backend { $args[0] -in 'Vulkan0', 'cpu' } 'Choose Vulkan0 (Radeon graphics) or cpu.'
    $backend = if ($backend -ieq 'cpu') { 'cpu' } else { 'Vulkan0' }
    $tiling = Read-Setting 'Low-memory decoding (on/off)' $tiling { $args[0] -in 'on', 'off' } 'Enter on or off.'
}

$promptText = Read-Host 'Describe your image'
if ([string]::IsNullOrWhiteSpace($promptText)) { Write-Host 'No prompt entered.'; exit 0 }

$exe = Join-Path $PSScriptRoot 'runtime\sd-cli.exe'
$model = Join-Path $PSScriptRoot 'models\sd_turbo-f16-q8_0.gguf'
$dir = [IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot 'outputs')).FullName
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$output = Join-Path $dir ($stamp + '.png')
$promptFile = [IO.Path]::GetTempFileName()
try {
    [IO.File]::WriteAllText($promptFile, $promptText)
    $cliArgs = @('--backend', $backend, '--mmap', '-m', $model, '--prompt-file', $promptFile,
        '-W', $width, '-H', $height, '--steps', $steps, '--cfg-scale', $cfg,
        '--sampling-method', $sampler, '--scheduler', $scheduler, '-s', $seed, '-o', $output)
    if ($tiling -eq 'on') { $cliArgs += '--vae-tiling' }
    Write-Host "Generating ${width}x${height}, $steps steps, CFG $cfg, $sampler/$scheduler, on $backend..."
    & $exe @cliArgs
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $output -PathType Leaf)) { exit 1 }
    Write-Host "Saved to $output"
} finally {
    [IO.File]::Delete($promptFile)
}
