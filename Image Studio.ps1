$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()

$outputDir = [IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot 'outputs')).FullName
$runtime = Join-Path $PSScriptRoot 'runtime\sd-cli.exe'
$model = Join-Path $PSScriptRoot 'models\sd_turbo-f16-q8_0.gguf'

$form = New-Object Windows.Forms.Form
$form.Text = 'Local Image Studio - SD Turbo'
$form.ClientSize = [Drawing.Size]::new(660, 660)
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.StartPosition = 'CenterScreen'
$form.Font = [Drawing.Font]::new('Segoe UI', 10)

function Add-Control($Type, $Text, $X, $Y, $Width, $Height) {
    $control = New-Object "Windows.Forms.$Type"
    $control.Text = $Text
    $control.SetBounds($X, $Y, $Width, $Height)
    if ($Type -eq 'ComboBox') { $control.DropDownStyle = 'DropDownList' }
    $form.Controls.Add($control)
    return $control
}

$title = Add-Control Label 'Local Image Studio' 20 14 620 30
$title.Font = [Drawing.Font]::new('Segoe UI', 16, [Drawing.FontStyle]::Bold)
$null = Add-Control Label 'SD Turbo runs on your laptop. No internet needed.' 22 46 616 24
$null = Add-Control Label 'Describe your image' 22 78 616 23
$prompt = Add-Control TextBox '' 22 102 616 63
$prompt.Multiline = $true
$prompt.ScrollBars = 'Vertical'

$null = Add-Control Label 'Image size' 22 176 145 22
$size = Add-Control ComboBox '' 22 200 145 30
$size.Items.AddRange(@('512 x 512', '512 x 384', '384 x 512', '640 x 512', '512 x 640', '256 x 256'))
$size.SelectedIndex = 0
$null = Add-Control Label 'Steps' 181 176 90 22
$steps = Add-Control NumericUpDown '' 181 200 90 30
$steps.Minimum = 1
$steps.Maximum = 30
$steps.Value = 8
$null = Add-Control Label 'Seed (optional)' 285 176 140 22
$seed = Add-Control TextBox '' 285 200 140 30
$seed.MaxLength = 10
$null = Add-Control Label 'Device' 439 176 199 22
$device = Add-Control ComboBox '' 439 200 199 30
$device.Items.AddRange(@('Radeon GPU', 'CPU'))
$device.SelectedIndex = 0

$generate = Add-Control Button 'Generate image' 22 242 156 34
$openFolder = Add-Control Button 'Open outputs folder' 192 242 174 34
$status = Add-Control Label 'Ready' 22 287 616 26
$status.AutoEllipsis = $true
$preview = Add-Control PictureBox '' 22 319 616 319
$preview.BorderStyle = 'FixedSingle'
$preview.BackColor = [Drawing.Color]::FromArgb(27, 30, 35)
$preview.SizeMode = 'Zoom'

$state = @{ Job = $null; Output = $null; Prompt = $null; Stdout = $null; Stderr = $null }
$timer = New-Object Windows.Forms.Timer
$timer.Interval = 300

function Clear-PromptFile {
    if ($state.Prompt) { Remove-Item -LiteralPath $state.Prompt -ErrorAction SilentlyContinue }
}

function Show-Output($Path) {
    $image = [Drawing.Image]::FromFile($Path)
    try { $bitmap = [Drawing.Bitmap]::new($image) } finally { $image.Dispose() }
    if ($preview.Image) { $preview.Image.Dispose() }
    $preview.Image = $bitmap
}

$openFolder.Add_Click({ Start-Process explorer.exe -ArgumentList ('"' + $outputDir + '"') })
$generate.Add_Click({
    if ($state.Job) { return }
    if ([string]::IsNullOrWhiteSpace($prompt.Text)) {
        $status.Text = 'Enter a description first.'
        $prompt.Focus() | Out-Null
        return
    }
    $seedNumber = -1
    if ($seed.Text.Trim() -ne '' -and (-not [int]::TryParse($seed.Text.Trim(), [ref]$seedNumber) -or $seedNumber -lt 0)) {
        $status.Text = 'Use a seed from 0 to 2147483647, or leave it blank for random.'
        $seed.Focus() | Out-Null
        return
    }

    try {
        $width, $height = ([string]$size.SelectedItem) -split ' x '
        $backend = if ($device.SelectedIndex -eq 0) { 'Vulkan0' } else { 'cpu' }
        $state.Output = Join-Path $outputDir ('studio-' + (Get-Date -Format 'yyyyMMdd-HHmmss-fff') + '.png')
        $state.Prompt = [IO.Path]::GetTempFileName()
        [IO.File]::WriteAllText($state.Prompt, $prompt.Text.Trim())
        $arguments = '--backend {0} --mmap --vae-tiling -m "{1}" --prompt-file "{2}" -W {3} -H {4} --steps {5} --cfg-scale 1 --sampling-method euler_a --scheduler karras -s {6} -o "{7}"' -f $backend, $model, $state.Prompt, $width, $height, [int]$steps.Value, $seedNumber, $state.Output
        $start = [Diagnostics.ProcessStartInfo]::new($runtime, $arguments)
        $start.WorkingDirectory = $PSScriptRoot
        $start.UseShellExecute = $false
        $start.CreateNoWindow = $true
        $start.RedirectStandardOutput = $true
        $start.RedirectStandardError = $true
        $state.Job = [Diagnostics.Process]::Start($start)
        $state.Stdout = $state.Job.StandardOutput.ReadToEndAsync()
        $state.Stderr = $state.Job.StandardError.ReadToEndAsync()
        $generate.Enabled = $false
        $status.Text = "Generating ${width}x${height} on $($device.SelectedItem)..."
        $timer.Start()
    } catch {
        Clear-PromptFile
        $status.Text = 'Could not start: ' + $_.Exception.Message
    }
})

$timer.Add_Tick({
    if (-not $state.Job.HasExited) { return }
    $timer.Stop()
    try {
        $state.Job.WaitForExit()
        if ($state.Job.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $state.Output -PathType Leaf)) {
            $logPath = [IO.Path]::ChangeExtension($state.Output, '.log')
            @($state.Stdout.Result, $state.Stderr.Result) | Set-Content -LiteralPath $logPath
            throw "Generation failed. See $([IO.Path]::GetFileName($logPath)) in outputs."
        }
        Show-Output $state.Output
        $status.Text = 'Saved: ' + [IO.Path]::GetFileName($state.Output)
    } catch {
        $status.Text = $_.Exception.Message
    } finally {
        Clear-PromptFile
        $state.Job.Dispose()
        $state.Job = $null
        $generate.Enabled = $true
    }
})

$form.Add_FormClosing({
    param($sender, $eventArgs)
    if ($state.Job) {
        $eventArgs.Cancel = $true
        $status.Text = 'Please wait for the current image to finish before closing.'
    }
})
$form.Add_Shown({ $prompt.Focus() | Out-Null })
try { $null = $form.ShowDialog() } finally {
    $timer.Dispose()
    if ($preview.Image) { $preview.Image.Dispose() }
    $form.Dispose()
}
