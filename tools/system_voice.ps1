# Offline Windows fallback. Never interpolate book text into a command.
param([string]$Folder)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Speech
$voice = New-Object System.Speech.Synthesis.SpeechSynthesizer
$request = Join-Path $Folder 'request'
$tmp = Join-Path $Folder 'audio.tmp'
$end = [DateTime]::UtcNow.AddSeconds(120)
try {
    while (([IO.Directory]::Exists($Folder)) -and [DateTime]::UtcNow -lt $end) {
        if (![IO.File]::Exists($request)) { Start-Sleep -Milliseconds 50; continue }
        $data = [IO.File]::ReadAllText($request) | ConvertFrom-Json
        [IO.File]::Delete($request)
        $name = $voice.GetInstalledVoices() | Where-Object {
            $_.Enabled -and $_.VoiceInfo.Culture.TwoLetterISOLanguageName -eq $data.lang
        } | Select-Object -First 1
        if (!$name) { throw 'Missing local voice' }
        $voice.SelectVoice($name.VoiceInfo.Name)
        $voice.Volume = 68
        $voice.Rate = [int][Math]::Round(([double]$data.speed-1.0)*8)
        $voice.SetOutputToWaveFile($tmp)
        $voice.Speak([string]$data.text)
        $voice.SetOutputToNull()
        [IO.File]::Move($tmp,(Join-Path $Folder 'speech.wav'))
        $end = [DateTime]::UtcNow.AddSeconds(120)
    }
} finally { $voice.Dispose() }
