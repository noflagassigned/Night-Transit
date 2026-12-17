$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath $PSScriptRoot
if (!(Test-Path -LiteralPath 'NightTransit.exe')) {
    throw 'Run Play Night Transit.cmd once, close the game, then try pairing.'
}
$addresses = @(Get-NetIPAddress -AddressFamily IPv4 | Where-Object {
    $_.IPAddress -match '^(10\.|192\.168\.|172\.(1[6-9]|2[0-9]|3[01])\.)' -and $_.AddressState -eq 'Preferred'
})
if (!$addresses.Count) { throw 'No private IPv4 address found. Connect to your own Wi-Fi.' }
$addresses | Format-Table IPAddress, InterfaceAlias -AutoSize
if ($addresses.Count -eq 1) {
    $ip = $addresses[0].IPAddress
    Write-Host "Using $ip ($($addresses[0].InterfaceAlias))"
} else {
    $ip = Read-Host 'Enter your Wi-Fi or Ethernet IPv4 address (not VPN)'
    if ($ip -notin $addresses.IPAddress) { throw 'Select an address from the list.' }
}
$env:NIGHT_PHONE_BIND = $ip
$env:NIGHT_PHONE_TOKEN = [Guid]::NewGuid().ToString('N')
$link = ('http://{0}:8737/pair/{1}' -f $ip, $env:NIGHT_PHONE_TOKEN)
Write-Host 'Use trusted private Wi-Fi only. Allow Private networks only if Firewall asks.'
Write-Host $link -ForegroundColor Yellow
Write-Host 'In Parallel Reading, click R3 or tap Share phone. Keep the pairing link private.'
$png = Join-Path ([System.IO.Path]::GetTempPath()) ('night-pair-' + [Guid]::NewGuid().ToString('N') + '.png')
$form = $null
$picture = $null
try {
    $qrReady = $false
    try {
        $link | & '.\Translator\python.exe' -B -S '.\pairing_qr.py' $png
        $qrReady = ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $png))
    } catch { Write-Warning 'QR generator unavailable; use the link printed above.' }
    $game = Start-Process -FilePath (Join-Path $PSScriptRoot 'NightTransit.exe') -WorkingDirectory $PSScriptRoot -PassThru
    if ($qrReady) {
        try {
            Add-Type -AssemblyName System.Windows.Forms
            Add-Type -AssemblyName System.Drawing
            $form = New-Object Windows.Forms.Form
            $form.Text = 'Night Transit | Pair iPhone'
            $form.ClientSize = New-Object Drawing.Size(480,540)
            $form.StartPosition = 'CenterScreen'
            $form.TopMost = $true
            $form.BackColor = [Drawing.Color]::FromArgb(12,18,20)
            $form.FormBorderStyle = 'FixedDialog'
            $form.MaximizeBox = $false
            $title = New-Object Windows.Forms.Label
            $title.Text = 'Scan with the iPhone camera (same Wi-Fi)'
            $title.ForeColor = [Drawing.Color]::White
            $title.TextAlign = 'MiddleCenter'
            $title.SetBounds(10,8,460,28)
            $form.Controls.Add($title)
            $picture = New-Object Windows.Forms.PictureBox
            $picture.Image = [Drawing.Image]::FromFile($png)
            $picture.SizeMode = 'CenterImage'
            $picture.SetBounds(35,40,410,410)
            $form.Controls.Add($picture)
            $copy = New-Object Windows.Forms.Button
            $copy.Text = 'Copy link'
            $copy.SetBounds(35,468,190,48)
            $copy.Add_Click({ [Windows.Forms.Clipboard]::SetText($link) })
            $form.Controls.Add($copy)
            $done = New-Object Windows.Forms.Button
            $done.Text = 'Continue to game'
            $done.SetBounds(255,468,190,48)
            $done.Add_Click({ $form.Close() })
            $form.Controls.Add($done)
            $form.Add_Shown({ $form.Activate() })
            [void]$form.ShowDialog()
        } catch { Write-Warning 'QR window could not open; use the link printed above.' }
    } else { Write-Warning 'QR unavailable; use the link printed above.' }
    $game.WaitForExit()
} finally {
    if ($picture -and $picture.Image) { $picture.Image.Dispose() }
    if ($form) { $form.Dispose() }
    Remove-Item -LiteralPath $png -Force -ErrorAction SilentlyContinue
    Remove-Item Env:NIGHT_PHONE_TOKEN -ErrorAction SilentlyContinue
    Remove-Item Env:NIGHT_PHONE_BIND -ErrorAction SilentlyContinue
}
