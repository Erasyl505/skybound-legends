# Озвучка реплик из game/data/voice_lines.json голосами Windows (Microsoft Pavel / Irina, ru-RU).
# Запуск: powershell -ExecutionPolicy Bypass -File tools/audio/make_voice.ps1 <папка_проекта> <папка_сырых_wav>
# Затем: python tools/audio/post_voice.py <папка_сырых_wav> <проект>/game/audio/voice
param([string]$Project, [string]$OutDir)
$ErrorActionPreference = "Stop"
$null = [Windows.Media.SpeechSynthesis.SpeechSynthesizer, Windows.Media.SpeechSynthesis, ContentType = WindowsRuntime]
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
$asTask = $asTask.MakeGenericMethod([Windows.Media.SpeechSynthesis.SpeechSynthesisStream])
$all = [Windows.Media.SpeechSynthesis.SpeechSynthesizer]::AllVoices
$pavel = $all | Where-Object { $_.DisplayName -like "*Pavel*" } | Select-Object -First 1
$irina = $all | Where-Object { $_.DisplayName -like "*Irina*" } | Select-Object -First 1
if ($null -eq $pavel) { $pavel = $irina }
# голос -> [синтезатор, скорость, высота]
$voices = @{
    "narrator"  = @($pavel, "0.86", "-8%")
    "azrak"     = @($pavel, "0.80", "-15%")
    "giant"     = @($pavel, "0.78", "-18%")
    "male"      = @($pavel, "1.0", "+4%")
    "elder"     = @($pavel, "0.84", "-6%")
    "female"    = @($irina, "1.0", "+2%")
    "old_woman" = @($irina, "0.86", "-8%")
}
New-Item -ItemType Directory -Force $OutDir | Out-Null
$json = Get-Content -Raw -Encoding UTF8 (Join-Path $Project "game/data/voice_lines.json") | ConvertFrom-Json
$syn = New-Object Windows.Media.SpeechSynthesis.SpeechSynthesizer
$n = 0
foreach ($p in $json.lines.PSObject.Properties) {
    $id = $p.Name; $l = $p.Value
    $text = if ($l.say) { $l.say } else { $l.text }
    $text = $text.Replace("«", "").Replace("»", "").Replace("…", "...")
    $v = $voices[$l.voice]
    if ($null -eq $v) { $v = $voices["male"] }
    $syn.Voice = $v[0]
    $esc = [System.Security.SecurityElement]::Escape($text)
    $ssml = "<speak version='1.0' xmlns='http://www.w3.org/2001/10/synthesis' xml:lang='ru-RU'><prosody rate='$($v[1])' pitch='$($v[2])'>$esc</prosody></speak>"
    $t = $asTask.Invoke($null, @($syn.SynthesizeSsmlToStreamAsync($ssml)))
    $t.Wait()
    $rs = [System.IO.WindowsRuntimeStreamExtensions]::AsStreamForRead($t.Result)
    $fs = [IO.File]::Create((Join-Path $OutDir "$id.wav"))
    $rs.CopyTo($fs); $fs.Close(); $rs.Close()
    $n++
}
"voice lines: $n"
