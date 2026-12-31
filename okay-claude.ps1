# okay-claude.ps1: say "Okay Claude" or "Hey Claude" and a Claude voice call starts, carried by Norton, the cat on your screen.
# How he looks, what he does and what he says is in norton.html, his design system. This file is how it works.
# Speech is recognised on this PC by Windows' own offline recogniser. No audio is saved or sent by this script;
# the log holds times, scores and results only, never words.
#   -Start  run hidden      -Stop  end it      -Status  is it running?
#   -Demo   play every animation state, no call     -Test  self-check with synthesized speech, no microphone (-Voice *Zira* for one voice)
#   -Snapshot <folder>  save a PNG of each state
param([switch]$Start, [switch]$Stop, [switch]$Status, [switch]$Demo, [switch]$Test, [string]$Snapshot,
      [string]$Voice = "*", [double]$MinConfidence = 0)   # 0 = the one in norton.html ("How sure he must be")

$LogFile = Join-Path $env:TEMP 'okay-claude.log'
# Near misses the recogniser may choose instead, so they don't get squeezed into a wake phrase.
$Decoys = 'okay google', 'hey google', 'okay cloud', 'the cloud', 'okay', 'hey', 'claude', 'asked claude', 'okay so', 'okay let us', 'clawed', 'okay close',
          'okay call', 'okay call me', 'hey call', 'hey claudia', 'okay claudia', 'okay clear', 'okay clearly', 'okay clean', 'hey clouds', 'okay clouds'

. (Join-Path $PSScriptRoot 'agents.ps1')      # other AI apps: how they tell him what they are doing
$PidFile = Join-Path $NortonHome 'okay-claude.pid'; [void](New-Item -ItemType Directory -Force $NortonHome)      # not in %TEMP%: when this file goes, he goes, and cleaners empty that folder

function Get-Listener {
    if (-not (Test-Path $PidFile)) { return }
    $id = "$(Get-Content $PidFile -TotalCount 1)".Trim()
    if ($id -notmatch '^\d+$') { return }
    Get-CimInstance Win32_Process -Filter "ProcessId=$id" | Where-Object { $_.CommandLine -match 'okay-claude\.ps1' }
}
function Write-Log([string]$text) {
    if ($text.Length -gt 400) { $text = $text.Substring(0, 400) + '...' }      # a mistake in norton.html comes with the whole file in its message
    if ((Test-Path $LogFile) -and (Get-Item $LogFile).Length -gt 256KB) { Clear-Content $LogFile }
    Add-Content $LogFile ("{0:yyyy-MM-dd HH:mm:ss}  {1}" -f (Get-Date), $text)
}

# The second line of the PID file is what it is really doing, written by the running listener.
function Get-State { if (Get-Listener) { "$(Get-Content $PidFile | Select-Object -Skip 1 -First 1)" } else { 'Okay Claude: off' } }
if ($Status) { Get-State; return }
if ($Stop) {
    Remove-Item (Join-Path $env:TEMP 'okay-claude.pid') -ErrorAction SilentlyContinue      # where he kept it before 2027: this also stops an older Norton
    $l = Get-Listener
    if (-not $l) { 'NOT RUNNING'; return }
    Remove-Item $PidFile -ErrorAction SilentlyContinue      # it sees this and closes itself, taking its icon with it
    foreach ($i in 1..16) { Start-Sleep -Milliseconds 250; if (-not (Get-Process -Id $l.ProcessId -ErrorAction SilentlyContinue)) { 'STOPPED'; return } }
    Stop-Process -Id $l.ProcessId -Force; 'STOPPED (forced)'
    return
}
if ($Start) {
    # The very first start opens his page, which begins with a walkthrough. After that it's in his menu.
    $met = Join-Path $NortonHome 'met.txt'; if (-not (Test-Path $met)) { Set-Content $met "He opened his page for you on $(Get-Date -Format 'yyyy-MM-dd HH:mm'). Delete this file and he does it again."; Start-Process (Join-Path $PSScriptRoot 'norton.html') }
    if (Get-Listener) { 'ALREADY RUNNING'; return }
    Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`""
    foreach ($i in 1..60) { Start-Sleep -Milliseconds 400; if ((Get-State) -match 'listening for|live|no microphone|calls are off') { Get-State; return } }
    "NOT LISTENING YET, see $LogFile"; return
}

# ---------------------------------------------------------------- the design system: how he looks, what he does and every word he says live in norton.html
$DesignFile = Join-Path $PSScriptRoot 'norton.html'; $LastGood = Join-Path $NortonHome 'okay-claude-last-good.json'
function Read-Design([string]$json) {      # throws when something the app needs is missing or wrong
    $d = ConvertFrom-Json $json
    if (-not $d.built.sheet) { throw 'open norton.html and press Save to the app once' }
    foreach ($c in @($d.color.PSObject.Properties.Value)) { if ($c -notmatch '^#[0-9a-fA-F]{6}$') { throw "not a colour: $c" } }
    foreach ($g in 'motion', 'size') { foreach ($p in $d.$g.PSObject.Properties) { if ($p.Value -isnot [ValueType] -or $p.Value -lt 0) { throw "$($p.Name) needs a number" } } }
    foreach ($n in @($d.button.PSObject.Properties.Name)) { if ($n -notmatch '^[a-zA-Z]+\z') { throw "a button can only have letters in its id: $n" } }      # someone else's norton.html may only ever be data, so what goes into the window's code is checked here
    foreach ($t in $d.type.PSObject.Properties) { if ($t.Name -eq 'family') { if ($t.Value -notmatch '^[a-zA-Z0-9 ,-]+\z') { throw 'a font can only have letters, numbers, spaces and commas in its name' } } elseif ($t.Value -isnot [ValueType] -or $t.Value -lt 1) { throw "$($t.Name) needs a number" } }
    if ($d.look.size -lt 1 -or $d.look.size -gt 8) { throw 'his size has to be 1 to 8' }
    foreach ($p in 'sit', 'walk', 'run', 'jump', 'play', 'lick', 'wash', 'nap', 'stretch', 'scare', 'fall', 'rise', 'turn', 'swivel', 'mount', 'climb', 'cling', 'pull', 'over', 'ceil', 'hang', 'drop') { if ($null -eq $d.built.at.$p -or -not $d.built.pin.$p -or -not ($d.pose.$p.frames -ge 1)) { throw "the pose $p is missing" } }
    foreach ($s in 'idle', 'deaf', 'starting', 'listening', 'talking', 'muted', 'mutedTalking', 'folded', 'foldedMuted', 'failed') { if (-not $d.state.$s.line) { throw "the words for $s are missing" } }
    if ($d.does.phrases -notmatch "^[a-zA-Z' ,]*[a-zA-Z][a-zA-Z' ,]*$") { throw 'wake phrases can only use letters' }
    $d
}
function Get-DesignText { $m = [regex]::Match([IO.File]::ReadAllText($DesignFile), '(?s)<script type="application/json" id="norton-data">\s*(.*?)\s*</script>'); if (-not $m.Success) { throw 'norton.html has no norton-data block' }; $m.Groups[1].Value }
try { $text = Get-DesignText; $D = Read-Design $text; $good = $text }
catch { Write-Log "norton.html can't be used: $($_.Exception.Message)"; if (-not (Test-Path $LastGood)) { throw }; $D = Read-Design ([IO.File]::ReadAllText($LastGood)) }
$DesignTime = (Get-Item -LiteralPath $DesignFile).LastWriteTimeUtc
$Phrases = @($D.does.phrases.ToLower() -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
if (-not $MinConfidence) { $MinConfidence = $D.does.sensitivity }
# The app he starts calls in. He finds its buttons by the names a screen reader would say, so an update that renames them means a change here.
# Claude's are read from the app itself. The other two come from their makers' help pages and have not been tried on a real call yet.
$VoiceApps = @{      # spoken: the app writes what it says aloud in its chat, and he reads it there. icon and color: its logo on the button that opens it. An app without a drawing gets the plain one.
    claude      = @{ name = 'Claude'; icon = 'claude'; color = '#D97757'; process = , 'claude'; start = 'Talk to Claude', 'Use voice mode'; end = 'End call', 'End voice mode'; live = 'End call', 'End voice mode'; mute = 'Turn off microphone', 'Turn on microphone'; audio = , 'Audio settings'; url = 'claude://code/continue?session=last'; spoken = 'Claude responded' }
    codex       = @{ name = 'Codex'; icon = 'open'; color = '#1C0B1B'; process = 'ChatGPT', 'Codex'; start = 'Start voice chat', 'Start new voice chat'; end = , 'Stop voice chat'; live = , 'Stop voice chat'; mute = @(); audio = @(); url = 'codex://threads/new' }
    antigravity = @{ name = 'Antigravity'; icon = 'open'; color = '#1C0B1B'; process = , 'Antigravity'; start = 'Start Voice mode', 'Start voice'; end = 'End voice mode', 'End'; live = 'End voice mode', 'Mute mic', 'Unmute mic'; mute = 'Mute mic', 'Unmute mic'; audio = @(); url = 'antigravity://' }
}
$App = $VoiceApps["$($D.does.voice)"]; if (-not $App) { $App = $VoiceApps.claude }
function Get-Words([string]$s) { $s.Replace('{name}', $D.look.name).Replace('{app}', $App.name).Replace('{phrase}', (Get-Culture).TextInfo.ToTitleCase($Phrases[0])) }

Add-Type -AssemblyName System.Speech

function New-WakeEngine {
    $e = New-Object System.Speech.Recognition.SpeechRecognitionEngine ([Globalization.CultureInfo]'en-US')
    foreach ($set in @(@('wake', $Phrases), @('decoy', @($Decoys | Where-Object { $Phrases -notcontains $_ })))) {
        $b = New-Object System.Speech.Recognition.GrammarBuilder (New-Object System.Speech.Recognition.Choices (, [string[]]$set[1]))
        $b.Culture = $e.RecognizerInfo.Culture
        $g = New-Object System.Speech.Recognition.Grammar $b
        $g.Name = $set[0]; $e.LoadGrammar($g)
    }
    $e
}
function Test-Wake($result) { $result -and $result.Grammar.Name -eq 'wake' -and $result.Confidence -ge [math]::Max([double]$MinConfidence, $(if ((Get-Date) -lt $script:meowing) { 0.8 } else { 0.0 })) }      # while he meows it has to be surer: one of his meows sounds a bit like "asked claude"

if ($Test) {
    $yes = @($Phrases); if ($Phrases -contains 'okay claude') { $yes += 'Okay, Claude, are you there' }
    $no = 'Okay Google', 'Hey Google', 'Okay cloud', 'Hey Chloe', 'Okay, close the door', 'The cloud is okay today', 'I asked Claude to make a page',
          'Hey, could you look at this', 'Okay, let us start the meeting now', 'A clawed animal ran past', 'Okay so what do we do about the loader',
          'Claude is working on the tree', 'Okay, call me back later', 'Hey, close that window', 'Okay, I will upload it to the cloud', 'Hey Claudia, how are you', 'They applaud every time',
          'Okay, clearly that is wrong', 'Hey, call the office', 'Okay, clean the kitchen', 'Okay, cloudy weather again', 'Hey, clouds are coming in', 'Okay, clock out at six', 'Okay, all good'
    $say = New-Object System.Speech.Synthesis.SpeechSynthesizer
    $fail = 0; $wav = Join-Path $env:TEMP "okay-claude-test-$PID.wav"
    foreach ($v in $say.GetInstalledVoices().VoiceInfo.Name -like $Voice) {
        $say.SelectVoice($v)
        foreach ($s in $yes + $no) {
            $say.SetOutputToWaveFile($wav); $say.Speak($s); $say.SetOutputToNull()
            $e = New-WakeEngine; $e.SetInputToWaveFile($wav); $r = $e.Recognize(); $e.Dispose()
            $ok = [bool](Test-Wake $r) -eq ($yes -contains $s); if (-not $ok) { $fail++ }
            '{0}  {1,-24} {2,-40} {3} {4:n2}' -f $(if ($ok) { 'ok  ' } else { 'FAIL' }), $v, $s, $r.Text, [double]$r.Confidence
        }
    }
    Remove-Item $wav -ErrorAction SilentlyContinue
    if ($fail) { "$fail FAILED"; exit 1 } else { 'ALL PASSED'; exit 0 }
}

# ---------------------------------------------------------------- the cat who lives on the screen and carries the call
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Xaml, System.Windows.Forms, System.Drawing
Add-Type -Path (Join-Path $PSScriptRoot 'desk.cs')                                                                                              # window edges, loudness
$Calm = -not [System.Windows.SystemParameters]::ClientAreaAnimation   # Windows' "Animation effects" switch is off: he sits still

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Norton" WindowStyle="None" AllowsTransparency="True" Background="Transparent" Topmost="True" SizeToContent="WidthAndHeight"
        ShowInTaskbar="False" ShowActivated="False" ResizeMode="NoResize">
  <Button x:Name="Cat" Cursor="Hand"><Button.Template><ControlTemplate TargetType="Button"><ContentPresenter/></ControlTemplate></Button.Template><Canvas x:Name="Room" RenderTransformOrigin="0.5,0.5"><Canvas.RenderTransform><ScaleTransform x:Name="Turn"/></Canvas.RenderTransform><Image x:Name="Picture" Stretch="Fill" SnapsToDevicePixels="True" RenderOptions.BitmapScalingMode="NearestNeighbor"/></Canvas></Button>
</Window>
'@
$catWin = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))

$g = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $Scale = $g.DpiX / 96; $g.Dispose()
# How big everything is, from his menu: he, his words, his buttons and the fish together. 100 is what norton.html says.
# One of his pixels is always a whole number of screen pixels. In between there is only blur, so there are no sizes in between.
function Get-Whole([double]$n) { [int][math]::Max(1.0, [math]::Round($n, [MidpointRounding]::AwayFromZero)) }
function Get-Sizes([int]$full, [double]$least = 0.5, [double]$most = 3) {      # the sizes in his menu, in screen pixels for each of his: at most eight, and always the normal one
    $low = [int][math]::Max(1.0, [math]::Ceiling($full * $least)); $high = [int][math]::Floor($full * $most); $step = [int][math]::Ceiling(($high - $low + 1) / 8); $low..$high | Where-Object { ($_ - $full) % $step -eq 0 } }
$Base = [double]$D.look.size; $FullPx = Get-Whole ($Base * $Scale)      # screen pixels for each of his at 100%
$ZoomFile = Join-Path $env:LOCALAPPDATA 'NortonCat\size.txt'; $Zoom = 1.0; try { $Zoom = [math]::Max(0.5, [math]::Min(3.0, [double]"$(Get-Content $ZoomFile -ErrorAction Stop)" / 100)) } catch {}
foreach ($k in 'button', 'iconPixel', 'icon', 'gap', 'row', 'wordsWidth') { if ($null -ne $D.size.$k) { $D.size.$k = $D.size.$k / $Base } }; foreach ($k in 'title', 'words') { $D.type.$k = $D.type.$k / $Base }      # the cloud is laid out in his own pixels, and Set-Sizes makes it as big as it has to be
# His letters are in norton.html too. Windows only takes a font from a file, so each version gets its own folder.
$letters = [regex]::Matches([regex]::Match([IO.File]::ReadAllText($DesignFile), '(?s)<style id="norton-font">(.*?)</style>').Value, 'font-weight:(\d+)[^}]*?base64,([^)]+)\)'); $FontUri = ''
if ($letters.Count) {
    $md5 = [Security.Cryptography.MD5]::Create(); $all = [Text.Encoding]::ASCII.GetBytes(-join ($letters | ForEach-Object { $_.Groups[2].Value }))
    $dir = Join-Path $env:TEMP ('okay-claude-font-' + [BitConverter]::ToString($md5.ComputeHash($all), 0, 4).Replace('-', '')); $null = New-Item -ItemType Directory -Force $dir; $FontUri = ([Uri]"$dir\").AbsoluteUri
    foreach ($m in $letters) { $f = Join-Path $dir "$($m.Groups[1].Value).ttf"; if (-not (Test-Path $f)) { [IO.File]::WriteAllBytes($f, [Convert]::FromBase64String($m.Groups[2].Value)) } }
}
function New-Pixels([string[]]$rows, [hashtable]$fills) { $(foreach ($k in $fills.Keys) { $d = -join $(for ($y = 0; $y -lt $rows.Count; $y++) { foreach ($m in [regex]::Matches($rows[$y], "$k+")) { "M $($m.Index),$y h $($m.Length) v 1 h -$($m.Length) Z " } }); if ($d) { '<Path Fill="{0}" Data="{1}"/>' -f $fills[$k], $d } }) -join '' }      # rows of letters, one colour for each letter



# The cloud over his head. {{size.gap}} and the like are filled in from the design system.
$ButtonIds = @($D.button.PSObject.Properties.Name)
$IconPx = $(if ($D.size.iconPixel) { $D.size.iconPixel } else { 2 / $Base }); $Wide = [math]::Max(9, [math]::Round($D.size.button))      # one pixel of a drawing. A button is this many of his own pixels wide.
function Test-Disc([int]$x, [int]$y, [double]$n) { $c = ($n - 1) / 2; [math]::Pow([math]::Abs($x - $c), 3.2) + [math]::Pow([math]::Abs($y - $c), 3.2) -le [math]::Pow($c + 0.3, 3.2) }
$discRows = @(for ($y = 0; $y -lt $Wide; $y++) { -join $(for ($x = 0; $x -lt $Wide; $x++) { if (-not (Test-Disc $x $y $Wide)) { '.' } elseif ((Test-Disc ($x - 1) $y $Wide) -and (Test-Disc ($x + 1) $y $Wide) -and (Test-Disc $x ($y - 1) $Wide) -and (Test-Disc $x ($y + 1) $Wide)) { 'F' } else { 'B' } }) })
$scaled = '<Canvas Width="{0}" Height="{1}" HorizontalAlignment="Center" VerticalAlignment="Center"><Canvas.LayoutTransform><ScaleTransform ScaleX="{2}" ScaleY="{2}"/></Canvas.LayoutTransform>{3}</Canvas>'; $inv = [Globalization.CultureInfo]::InvariantCulture
$buttons = foreach ($id in $ButtonIds) {
    $b = $D.button.$id; $c = $D.color; $colours = switch ($b.kind) { 'action' { $c.action, $c.onAction } 'danger' { $c.danger, $c.text } 'on' { $c.on, $c.text } 'off' { $c.off, $c.cloud } 'app' { $App.color, '#FFFFFF' } default { $c.button, $c.text } }
    $rows = @($D.icon.$(if ($b.icon -eq 'app') { $App.icon } else { $b.icon })); if (-not $rows.Count) { $rows = @($D.icon.open) }
    $level = $(if ($b.kind -eq 'on') { ($scaled -f $Wide, $Wide, 1, (New-Pixels $discRows @{ F = $c.hears })).Replace('<Canvas Width', '<Canvas x:Name="Level" Width') })      # the part of the microphone that fills when it hears you
    '<Button x:Name="{0}" AutomationProperties.Name="{1}" Tag="{1}"><Grid>{2}{3}{4}</Grid></Button>' -f $id, ((Get-Words $b.label) -replace '^(?=\{)', '{}' | ForEach-Object { [Security.SecurityElement]::Escape($_) }), ($scaled -f $Wide, $Wide, 1, (New-Pixels $discRows @{ B = $c.border; F = $colours[0] })), $level, ($scaled -f $rows[0].Length, $rows.Count, $IconPx.ToString($inv), (New-Pixels $rows @{ '#' = $colours[1] }))
}
$text = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Norton's buttons" WindowStyle="None" AllowsTransparency="True" Background="Transparent" Topmost="True" SizeToContent="WidthAndHeight"
        ShowInTaskbar="False" ShowActivated="False" ResizeMode="NoResize" FontFamily="{{type.family}}" FontSize="{{type.title}}" TextOptions.TextFormattingMode="Ideal" TextOptions.TextRenderingMode="Aliased" UseLayoutRounding="{{ROUND}}" RenderOptions.EdgeMode="Aliased">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/><Setter Property="Margin" Value="0,0,{{size.gap}},0"/><Setter Property="RenderTransformOrigin" Value="0.5,0.5"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Grid Background="Transparent" MinWidth="{{HIT}}" MinHeight="{{TALL}}"><ContentPresenter x:Name="Face" HorizontalAlignment="Center" VerticalAlignment="Center"><ContentPresenter.RenderTransform><TranslateTransform/></ContentPresenter.RenderTransform></ContentPresenter></Grid>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Face" Property="RenderTransform"><Setter.Value><TranslateTransform Y="-{{PIXEL}}"/></Setter.Value></Setter></Trigger>
          <Trigger Property="IsPressed" Value="True"><Setter TargetName="Face" Property="RenderTransform"><Setter.Value><TranslateTransform Y="{{PIXEL}}"/></Setter.Value></Setter></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
    <ControlTemplate x:Key="Rim" TargetType="Control"><Grid Visibility="{Binding Visibility}">RIM</Grid></ControlTemplate>
  </Window.Resources>
  <Grid><Grid x:Name="Big"><StackPanel x:Name="Stage" RenderOptions.EdgeMode="Aliased" Margin="{{AROUND}}" MinWidth="{{STAGE}}">
    <Grid HorizontalAlignment="Center"><Control DataContext="{Binding ElementName=Line}" Template="{StaticResource Rim}"/><TextBlock x:Name="Line" Foreground="{{color.cloud}}" FontSize="{{type.title}}" AutomationProperties.LiveSetting="Assertive"/></Grid>
    <Grid HorizontalAlignment="Center"><Control DataContext="{Binding ElementName=Words}" Template="{StaticResource Rim}"/><TextBlock x:Name="Words" Foreground="{{color.cloud}}" FontSize="{{type.words}}" FontWeight="Bold" Padding="0,{{ABOVE}},0,0" Width="{{size.wordsWidth}}" LineHeight="{{LINE}}" TextWrapping="Wrap" TextAlignment="Center"/></Grid>
    <StackPanel x:Name="Row" Orientation="Horizontal" Margin="0,{{size.row}},-{{size.gap}},0" HorizontalAlignment="Center">BUTTONS</StackPanel>
  </StackPanel></Grid></Grid>
</Window>
'@
$text = [regex]::Replace($text, '\{\{(\w+)\.(\w+)\}\}', { param($m) $v = $D.($m.Groups[1].Value).($m.Groups[2].Value); if ($m.Groups[1].Value -eq 'type') { $v = "$v".Replace('Norton Pixel', "$FontUri#Norton Pixel") }; [Security.SecurityElement]::Escape([Convert]::ToString($v, [Globalization.CultureInfo]::InvariantCulture)) })
# His words have no box behind them. The same words in the dark, up to two pixels out on every side, close the gaps between the letters, so they stay readable on top of a page full of text.
$rim = foreach ($x in -2..2) { foreach ($y in -2..2) { if (($x -or $y) -and [math]::Abs($x * $y) -lt 4) { '<TextBlock Text="{{Binding Text}}" FontSize="{{Binding FontSize}}" FontWeight="{{Binding FontWeight}}" Padding="{{Binding Padding}}" Width="{{Binding Width}}" LineHeight="{{Binding LineHeight}}" TextWrapping="{{Binding TextWrapping}}" TextAlignment="{{Binding TextAlignment}}" Foreground="{0}"><TextBlock.RenderTransform><TranslateTransform X="{1}" Y="{2}"/></TextBlock.RenderTransform></TextBlock>' -f $D.color.border, ($x * $IconPx).ToString($inv), ($y * $IconPx).ToString($inv) } } }
foreach ($q in @{ TALL = 44; HIT = 44; STAGE = 230; LINE = 28; ABOVE = 8 }.GetEnumerator()) { $text = $text.Replace("{{$($q.Key)}}", ($q.Value / $Base).ToString($inv)) }; $text = $text.Replace('{{AROUND}}', ((6, 6, 6, 9 | ForEach-Object { ($_ / $Base).ToString($inv) }) -join ',')).Replace('{{ROUND}}', "$($Scale -eq [math]::Floor($Scale))")      # a button can always be hit: 44 at 100%, and the cloud never gets smaller than that
[xml]$xaml = $text.Replace('BUTTONS', $buttons -join '').Replace('RIM', $rim -join '').Replace('{{PIXEL}}', '1')
$cloud = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml)); if ($cloud -and $good) { [IO.File]::WriteAllText($LastGood, $good) }      # it can be read and drawn: this is the look he keeps when a later one is broken
$ui = @{ Turn = $catWin.FindName('Turn'); Cat = $catWin.FindName('Cat'); Picture = $catWin.FindName('Picture'); Room = $catWin.FindName('Room') }
foreach ($n in @('Big', 'Stage', 'Line', 'Words', 'Row', 'Level') + $ButtonIds) { $ui[$n] = $cloud.FindName($n) }
foreach ($id in $ButtonIds) {      # no words on the buttons: point at one, or reach it with the Tab key, and the status says what it does
    $ui[$id].Add_MouseEnter({ param($s, $a) $ui.Line.Text = $s.Tag; $script:told = $s }); $ui[$id].Add_GotKeyboardFocus({ param($s, $a) $ui.Line.Text = $s.Tag; $script:told = $s })
    $ui[$id].Add_MouseLeave({ $script:told = $null; Update-Cloud }); $ui[$id].Add_LostKeyboardFocus({ $script:told = $null; Update-Cloud })
}
$script:told = $null; $script:heardYou = -1
function Set-Heard([double]$loud) {      # how loud you are now -> how full the microphone is. In steps of one pixel.
    if (-not $ui.Level) { return }; $n = $(if ($loud -lt 0.008) { 0 } else { [int][math]::Min($Wide - 2, [math]::Ceiling(($Wide - 2) * [math]::Min(1.0, ([math]::Log10($loud) + 2.1) / 1.8))) }); if ($n -eq $script:heardYou) { return }
    $script:heardYou = $n; $ui.Level.Clip = New-Object System.Windows.Media.RectangleGeometry (New-Object System.Windows.Rect 0, ($Wide - 1 - $n), $Wide, ($n + 1))
}
Set-Heard 0
foreach ($w in $catWin, $cloud) { $w.Add_SourceInitialized({ param($s, $a) [Desk]::SetKind((New-Object System.Windows.Interop.WindowInteropHelper $s).Handle, 0x08000080) }) }   # clickable, but a click never takes focus from what you're doing

# His drawings: one picture with every frame of every pose, made by norton.html.
$Built = $D.built; $sheetBytes = [Convert]::FromBase64String($Built.sheet)
$Sheet = New-Object System.Windows.Media.Imaging.BitmapImage; $Sheet.BeginInit(); $Sheet.CacheOption = 'OnLoad'; $Sheet.StreamSource = New-Object IO.MemoryStream (, $sheetBytes); $Sheet.EndInit(); $Sheet.Freeze()
$Frames = @{}; $Inks = @{}; $EyeSheets = @(foreach ($e in @($Built.eyes)) { if ($e) { $b = New-Object System.Windows.Media.Imaging.BitmapImage; $b.BeginInit(); $b.CacheOption = 'OnLoad'; $b.StreamSource = New-Object IO.MemoryStream (, [Convert]::FromBase64String($e)); $b.EndInit(); $b.Freeze(); $b } })      # only his pupils, half open and wide, laid out like the big picture
$Glances = $Built.gaze; $GazeSheet = $(if ($Glances.sheet) { $b = New-Object System.Windows.Media.Imaging.BitmapImage; $b.BeginInit(); $b.CacheOption = 'OnLoad'; $b.StreamSource = New-Object IO.MemoryStream (, [Convert]::FromBase64String($Glances.sheet)); $b.EndInit(); $b.Freeze(); $b })      # his eyes looking eight ways: nine pairs side by side, a row for each width of pupil. An older norton.html has none: he looks straight ahead
# His costumes. Each has its own drawings and a film of how he comes back in it, in a block of its own in norton.html. Only the one he wears is loaded.
$WearFile = Join-Path $NortonHome 'costume.txt'; $script:Wear = 'none'; $Built | Add-Member up @(0, 0) -Force; $Plain = @{ built = $Built; sheet = $Sheet; eyes = $EyeSheets; glances = $Glances }
$Costumes = [ordered]@{}; foreach ($p in @($D.costume.PSObject.Properties)) { if ($p.Name -match '^[a-z][a-z0-9]{0,23}\z' -and $p.Name -ne 'none' -and "$($p.Value.name)".Trim()) { $Costumes[$p.Name] = "$($p.Value.name)".Trim() } }
$ReadWear = {      # its block: a line of numbers, the film, the drawings. 'none' has only a film. It can run on a second thread, so he never stutters.
    param($file, $id); Add-Type -AssemblyName PresentationCore, WindowsBase; $all = [IO.File]::ReadAllText($file); $i = $all.IndexOf("id=`"norton-wear-$id`"", [StringComparison]::Ordinal); if ($i -lt 0) { throw "norton.html has no drawings for $id. Open it and press Save to the app" }
    $l = $all.Substring($i, $all.IndexOf('</script>', $i, [StringComparison]::Ordinal) - $i).Replace("`r", '').Split("`n")
    $png = foreach ($t in $l[2], $l[3]) { if ($t) { $b = New-Object System.Windows.Media.Imaging.BitmapImage; $b.BeginInit(); $b.CacheOption = 'OnLoad'; $b.StreamSource = New-Object IO.MemoryStream (, [Convert]::FromBase64String($t)); $b.EndInit(); $b.Freeze(); $b } }
    @{ info = (ConvertFrom-Json $l[1]); film = @($png)[0]; sheet = @($png)[1] }
}
function Set-Wear([string]$id, $block = $null) {      # into it at once, on the spot. What can't be read leaves him as he is.
    if ($id -ne 'none') {
        if (-not $block) { $block = & $ReadWear $DesignFile $id }; $n = $block.info; foreach ($p in $D.pose.PSObject.Properties.Name -ne 'hero') { if ($null -eq $n.at.$p -or -not $n.pin.$p) { throw "the costume $id has no drawings for $p. Open norton.html and press Save to the app" } }
        $script:Built = $n; $script:Sheet = $block.sheet; $script:EyeSheets = @(); $script:Glances = @{ w = $Plain.glances.w; h = $Plain.glances.h; at = $n.eyes }
    } else { $script:Built = $Plain.built; $script:Sheet = $Plain.sheet; $script:EyeSheets = $Plain.eyes; $script:Glances = $Plain.glances }
    if (-not $Built.up) { $Built | Add-Member up @(0, 0) -Force }; $script:Wear = $id; $Frames.Clear(); $script:Inks = @{}; foreach ($p in $D.pose.PSObject.Properties.Name) { $Pins[$p] = @($Built.pin.$p) }; Set-Room; $cat.pic = ''; $cat.pin = @(-1, -1); if ($cat.pose) { Show-Frame $cat.pose $cat.pose 0 }
}
function Get-Frame([int]$i, [int]$wide = 0, [int]$gaze = 0, $eyes = $null) {      # wide: 0 = his pupils as drawn, 1 and 2 = opened. gaze: 1 to 9, where he looks, and eyes: where they are in this drawing
    $key = $i + 100000 * $wide + 1000000 * $gaze; if ($Frames.Count -gt 700) { $Frames.Clear() }
    if (-not $Frames.ContainsKey($key)) { $cut = New-Object System.Windows.Int32Rect (($i % $Built.across) * $Built.w), ([math]::Floor($i / $Built.across) * $Built.h), $Built.w, $Built.h; $f = New-Object System.Windows.Media.Imaging.CroppedBitmap $Sheet, $cut; $f.Freeze()
        if ($wide -and $EyeSheets.Count) { $v = New-Object System.Windows.Media.DrawingVisual; [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($v, 'NearestNeighbor'); $x = $v.RenderOpen(); foreach ($one in $f, (New-Object System.Windows.Media.Imaging.CroppedBitmap $EyeSheets[$wide - 1], $cut)) { $x.DrawImage($one, (New-Object System.Windows.Rect 0, 0, $Built.w, $Built.h)) }; $x.Close(); $f = New-Object System.Windows.Media.Imaging.RenderTargetBitmap $Built.w, $Built.h, 96, 96, ([System.Windows.Media.PixelFormats]::Pbgra32); $f.Render($v); $f.Freeze() }
        if ($gaze) { $v = New-Object System.Windows.Media.DrawingVisual; [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($v, 'NearestNeighbor'); $x = $v.RenderOpen(); $x.DrawImage($f, (New-Object System.Windows.Rect 0, 0, $Built.w, $Built.h)); foreach ($e in 0, 1) { $x.DrawImage((New-Object System.Windows.Media.Imaging.CroppedBitmap $GazeSheet, (New-Object System.Windows.Int32Rect ((($gaze - 1) * 2 + $e) * $Glances.w), ($wide * $Glances.h), $Glances.w, $Glances.h)), (New-Object System.Windows.Rect $eyes[$e], $eyes[2], $Glances.w, $Glances.h)) }; $x.Close(); $f = New-Object System.Windows.Media.Imaging.RenderTargetBitmap $Built.w, $Built.h, 96, 96, ([System.Windows.Media.PixelFormats]::Pbgra32); $f.Render($v); $f.Freeze() }
        $Frames[$key] = $f }
    $Frames[$key]
}
$CatHwnd = (New-Object System.Windows.Interop.WindowInteropHelper $catWin).EnsureHandle(); $CloudHwnd = (New-Object System.Windows.Interop.WindowInteropHelper $cloud).EnsureHandle(); $HasHeld = $null -ne $Built.at.held
function Set-Room {      # his window: the drawing sits in it by the point that touches the ledge, so he can lean, climb and hang. A costume needs more room.
    $script:CatW = $Built.w * $Size; $script:CatH = $Built.h * $Size; $ui.Picture.Width = $CatW; $ui.Picture.Height = $CatH; $script:Half = $(if ($Wear -eq 'none') { 48 } else { 58 }) * $Size; $ui.Room.Width = $ui.Room.Height = 2 * $Half; $catWin.UpdateLayout()
}
function Set-Sizes([int]$px) {      # everything that depends on how big he is, in one place. px: screen pixels for each of his
    $script:Px = $px; $script:Size = $px / $Scale; $script:Zoom = $px / $FullPx
    Set-Room
    $script:Mid = 23 * $Size; $script:Reach = 26 * $Size; $script:Turn = 33 * $Size      # from his feet to his middle. How far from a corner he goes round it. From his feet to his feet when he turns over.
    $script:Body = 40 * $Size; $script:Tall = 46 * $Size; $script:Edge = $Body * 0.6; $script:Rim = 36 * $Size      # how much of the frame is cat. Edge: how near he walks to the end of a ledge. Rim: how near his middle comes to the end of the screen, so that nothing he wears is ever cut off
    $script:Scruff = $(if ($HasHeld) { 46 } else { 25 }) * $Size; $script:Neck = 25 * $Size; $script:HeldMid = 12 * $Size      # Scruff: from your hand down to his feet as he hangs. Neck: the same when he stands. HeldMid: from your hand to the middle of his window.
    $k = [math]::Max($px, $FullPx) / $Scale; $ui.Big.LayoutTransform = New-Object System.Windows.Media.ScaleTransform $k, $k      # a small cat still has words you can read and buttons you can hit
    if ($fishWin) { Set-FishSize }; if ($slingWin) { Stop-Game $true; Set-ToySize }
}
Set-Sizes (Get-Whole ($FullPx * $Zoom))
$Cycle = @{}; $Pins = @{}      # for each pose: how long one round takes, and the point of each drawing that touches what he is on
foreach ($p in $D.pose.PSObject.Properties) { $Cycle[$p.Name] = $(if ($p.Value.stride) { 600 } else { $p.Value.ms }); $Pins[$p.Name] = @($Built.pin.($p.Name)) }
$Stance = @{ sit = $false; call = $false; muted = $false; play = $false; wash = $false; nap = $false; purr = $false; stalk = $true; eat = $true; walk = $true; run = $true; lick = $true; stretch = $true; scare = $true }      # poses he sits in, and poses he stands in
$D.pose | Add-Member hero ([pscustomobject]@{ frames = 14; ms = 620 }); $Cycle.hero = 620; $Stance.hero = $false      # he shows off a costume. Only costumes have drawings for it
$Does = $D.does; $Go = $D.motion
$HasGear = $null -ne $Built.at.call

# ---- the screens. Each one is a room with its own floor (taskbar), ceiling and walls. Where two screens touch there is no wall: he goes through.
function Get-Screens { [Desk]::Screens([bool]$Does.hideFullScreen) }
function Read-Rooms { @(Get-Screens | Where-Object { $_.Main -or $Does.roam -ne $false } | ForEach-Object { $q = $_.Work | ForEach-Object { $_ / $Scale }; [pscustomobject]@{ Id = $_.Id; Main = $_.Main; Full = $_.Full; Left = $q[0]; Top = $q[1]; Right = $q[2]; Bottom = $q[3]; Width = $q[2] - $q[0]; Height = $q[3] - $q[1]; All = @($_.All | ForEach-Object { $_ / $Scale }) } }) }
function Get-RoomAt([double]$x, [double]$y) {      # the screen at this place, or the nearest one
    $best = $null; $least = [double]::MaxValue; foreach ($r in $script:Rooms) { $q = $r.All; $dx = [math]::Max(0.0, [math]::Max($q[0] - $x, $x - $q[2])); $dy = [math]::Max(0.0, [math]::Max($q[1] - $y, $y - $q[3])); $d = $dx * $dx + $dy * $dy; if ($d -lt $least) { $least = $d; $best = $r } }; $best }
function Get-Area { if ($script:Rooms.Count -eq 1) { return $script:Rooms[0] }; Get-RoomAt ($cat.x + $cat.lx) ($cat.y + $cat.ly) }      # the screen he is on
function Test-Open($a, $b) {      # how screen b lies against screen a: 1 right, -1 left, 2 below, -2 above, 0 not touching. Loose, because screens with different scales leave small gaps.
    $p = $a.All; $q = $b.All; $wide = [math]::Min($p[2], $q[2]) - [math]::Max($p[0], $q[0]); $high = [math]::Min($p[3], $q[3]) - [math]::Max($p[1], $q[1])
    if ($high -gt $Tall -and [math]::Abs($wide) -lt 0.3 * [math]::Min($a.Width, $b.Width)) { return $(if ($p[0] + $p[2] -lt $q[0] + $q[2]) { 1 } else { -1 }) }
    if ($wide -gt 2 * $Body -and [math]::Abs($high) -lt 0.3 * [math]::Min($a.Height, $b.Height)) { return $(if ($p[1] + $p[3] -lt $q[1] + $q[3]) { 2 } else { -2 }) }
    0 }
function Get-Open($r) { @(foreach ($q in $script:Rooms) { if ($q.Id -ne $r.Id) { Test-Open $r $q } }) }
function Get-Walls($r) { $open = Get-Open $r; @(1, -1 | Where-Object { $open -notcontains $_ }) }      # the sides of this screen where the world ends
function Get-Others { $here = (Get-Area).Id; @($script:Rooms | Where-Object { $_.Id -ne $here -and -not $_.Full }) }
function Get-Floor($r) {      # how far he can walk without a step: on over every next screen whose floor is as high
    $l = $r.Left; $t = $r.Right; $on = $true; $seen = @($r.Id)
    while ($on) { $on = $false; foreach ($q in $script:Rooms) { if ($seen -notcontains $q.Id -and -not $q.Full -and [math]::Abs($q.Bottom - $r.Bottom) -lt 2 -and ([math]::Abs($q.Left - $t) -lt 2 -or [math]::Abs($q.Right - $l) -lt 2)) { $l = [math]::Min($l, $q.Left); $t = [math]::Max($t, $q.Right); $seen += $q.Id; $on = $true } } }; @($l, $t) }
function Get-Ground($r) { $f = Get-Floor $r; $in = $Rim - $Edge * 0.6; @(($f[0] + $in), ($f[1] - $in)) }      # the part of it where all of him stays on the screen
function Get-Ends($p) {      # the same for the top of a window that reaches the end of the screen
    $r = Get-Area; $w = @(Get-Walls $r); $in = $Rim - $Edge * 0.6; $l = $p.Left / $Scale; $t = $p.Right / $Scale; if ($w -contains -1) { $l = [math]::Max($l, $r.Left + $in) }; if ($w -contains 1) { $t = [math]::Min($t, $r.Right - $in) }; if ($t -lt $l) { $l = $t = ($l + $t) / 2 }; @($l, $t) }
$Ticker = [Diagnostics.Stopwatch]::StartNew(); $TickerFrom = Get-Date; function Get-Now { $TickerFrom.AddTicks($Ticker.Elapsed.Ticks) }      # Windows' own clock moves in steps of up to 16 ms, too rough to move by
$Pull = 2600      # gravity, px a second a second: a big leap takes about a second
function Get-Mouse { $p = [System.Windows.Forms.Cursor]::Position; @(($p.X / $Scale), ($p.Y / $Scale)) }
function Test-Luck([double]$percent) { $Dice.NextDouble() * 100 -lt $percent }
$Dice = New-Object Random; $script:Rooms = @(Read-Rooms); $a = $script:Rooms | Where-Object { $_.Main } | Select-Object -First 1; $f = Get-Ground $a
# x, y: where he touches what he is on. side: '' standing, 'wall' on a wall, 'top' under the ceiling; wall: 1 when the wall is to his right, -1 to his left. lx, ly: from there to his middle.
# on: the window he stands on (0 = the taskbar), and win: its left, top, right. plan: what he is going to do, one step at a time.
$cat = @{ x = $a.Right - $CatW; y = $a.Bottom; on = [IntPtr]::Zero; from = $f[0]; to = $f[1]; win = $null; tour = $null; plan = New-Object Collections.ArrayList; act = $null; until = (Get-Now).AddSeconds(6); nap = $false
          flip = $false; pose = ''; poseAt = Get-Now; pin = @(0, 0); side = ''; wall = 1; lx = 0; ly = -$Mid; up = $false; riseAt = $null; turnAt = $null; turnTo = $false; paces = 0; busy = $false; through = $false; drag = $null; still = $false; follow = $false; aim = $null; aimAt = [datetime]::MinValue; swing = 0.0; spin = 0.0; gear = 0.0; mic = 0.0; hidden = $false; covered = $false; mood = 'idle'; phrase = $true; talking = $false; mouth = 0; heardAt = [datetime]::MinValue; open = $false; closeAt = $null; pic = ''
          last = Get-Now; mouse = @(0, 0); mouseAt = [datetime]::MinValue; mouseSpeed = 0; wide = 0; wideUntil = [datetime]::MinValue; playAfter = (Get-Now).AddSeconds(3); zoomUntil = [datetime]::MinValue; tired = $false; zoomAt = (Get-Now).AddMinutes($Go.zoomEvery * (0.5 + $Dice.NextDouble())); lookAt = [datetime]::MinValue; scaredAt = [datetime]::MinValue; corner = $false
          away = $false; awake = 0; was = @(0, 0); typed = 0; keyAt = [datetime]::MinValue; pounceAt = (Get-Now).AddSeconds(20); treat = $null; petAt = [datetime]::MinValue; strokes = 0; strokeX = 0.0; strokeW = 0
          dressing = $null; load = $null; watch = $false; farAt = $null; look = @(0, 0); game = $null }      # dressing: the costume he is about to put on. watch: he has seen your cursor. farAt: since when it is too far away. look: where his eyes point. game: play mode, with its slingshot and ball. away: you left, he sleeps. awake: how long the mouse has been moving again. keyAt: your last key press. treat: the fish

# ---- his voice: short WAV files in the folder sounds. A file named meow-3.wav is one more meow, so your own recordings go in the same way.
$SoundFolder = Join-Path $PSScriptRoot 'sounds'; $VolumeFile = Join-Path $env:LOCALAPPDATA 'NortonCat\volume.txt'; $Player = New-Object System.Media.SoundPlayer; $script:Sounds = @{}; $script:lastSound = @{}; $script:soundAt = $script:soundEnd = [datetime]::MinValue; $script:playing = ''
$script:Volume = $(if ($null -eq $Does.volume) { 0.0 } else { [double]$Does.volume })
try { $v = @((Get-Content $VolumeFile -ErrorAction Stop) -split ' '); if ([double]$v[1] -eq $script:Volume) { $script:Volume = [math]::Max(0.0, [math]::Min(100.0, [double]$v[0])) } } catch {}      # what you picked in his menu, until norton.html says something new
# ---- voice calls, on or off in his menu and remembered. Off: no microphone, no call buttons, and he doesn't look at the app. News from AI apps has its own switch.
$CallsFile = Join-Path $NortonHome 'calls.txt'; $script:calls = $Demo -or $Snapshot -or "$(Get-Content $CallsFile -TotalCount 1 -ErrorAction SilentlyContinue)".Trim() -ne 'off'
function Read-Sounds {
    $script:Sounds = @{}; if ($script:Volume -le 0) { return }
    foreach ($f in @(Get-ChildItem -LiteralPath $SoundFolder -Filter *.wav -ErrorAction SilentlyContinue)) { try { $k = $f.BaseName -replace '-\d+$'; $b = [Desk]::Softer([IO.File]::ReadAllBytes($f.FullName), $script:Volume / 100); $script:Sounds[$k] = @($script:Sounds[$k] | Where-Object { $_ }) + @{ data = $b; long = ($b.Length - 44) / [BitConverter]::ToInt32($b, 28) } } catch { Write-Log "sound $($f.Name) left out: $($_.Exception.Message)" } }
}
function Play-Sound([string]$kind, [string]$how = '') {      # gives how long it lasts, 0 when he stays quiet: on a call, while you can't see him, or with the volume off. Only one sound plays at a time. 'now': over whatever plays. 'soft': only when nothing does
    $all = @($script:Sounds[$kind] | Where-Object { $_ }); $now = Get-Now; if (-not $all.Count -or $cat.mood -ne 'idle' -or -not $catWin.IsVisible -or ($how -ne 'now' -and $now -lt $script:soundAt) -or ($how -eq 'soft' -and $now -lt $script:soundEnd)) { return 0 }
    $n = $Dice.Next($all.Count); if ($all.Count -gt 1 -and $n -eq $script:lastSound[$kind]) { $n = ($n + 1) % $all.Count }; $script:lastSound[$kind] = $n; $one = $all[$n]; try { $Player.Stream = New-Object IO.MemoryStream (, $one.data); $Player.Play() } catch { Write-Log "no sound: $($_.Exception.Message)"; return 0 }
    $script:playing = $kind; $script:soundEnd = $now.AddSeconds($one.long); $script:soundAt = $now.AddSeconds([math]::Min(0.6, $one.long)); if ($kind -eq 'meow') { $script:meowing = (Get-Date).AddSeconds($one.long + 1.2) }; $one.long }
function Stop-Sound([string]$like = '*') { if ((Get-Now) -lt $script:soundEnd -and $script:playing -like $like) { $Player.Stop(); $script:soundAt = $script:soundEnd = [datetime]::MinValue } }
# ---- the sounds of his costumes, made by sounds\make-costumes.py. They go by what he wears and not by its name, so a costume you make yourself has them too.
function Get-Kit { if ($Wear -eq 'none') { return '' }; $c = $D.costume.$Wear; if ($c.ride -eq 'ship') { 'ship' } elseif ($c.back -eq 'tanks') { 'jet' } elseif ($c.head -eq 'space' -or $c.body -eq 'suit') { 'space' } elseif ($c.body -eq 'plate' -or $c.head -eq 'helm') { 'metal' } elseif ($c.body -eq 'lamellar' -or $c.head -eq 'kabuto') { 'plates' } elseif ($c.back -eq 'cape') { 'cape' } else { '' } }
function Get-ShowSound { $c = $D.costume.$Wear; if ($c.ride -ne 'ship' -and $c.hand -in 'sword', 'katana') { "$($c.hand)-show" } else { $k = "$(Get-Kit)-show"; if ($script:Sounds[$k]) { $k } else { 'star-show' } } }
function Get-ComeSound([string]$id) { $c = $(if ($id -ne 'none') { $D.costume.$id }); 'come-' + $(if ($c.ride -eq 'ship') { 'ship' } elseif ($c.enter -eq 'leap' -and $c.hand -ne 'sword') { 'hop' } elseif ($c.enter -in 'loop', 'float', 'leap', 'mist') { $c.enter } else { 'walk' }) }      # the same choice as film() in norton.html
function Set-Volume([double]$to) { $script:Volume = $to; Read-Sounds; try { $null = New-Item -ItemType Directory -Force (Split-Path $VolumeFile); Set-Content $VolumeFile "$to $(if ($null -eq $Does.volume) { 0 } else { $Does.volume })" } catch { Write-Log "volume not kept: $($_.Exception.Message)" }; if ($to -le 0) { $Player.Stop() } else { Start-Meow } }
function Start-Meow { if ($cat.mood -ne 'idle') { return }; if ($Calm -or $cat.side -or $cat.drag -or (Test-Busy)) { [void](Play-Sound 'meow') } else { Set-Plan @(@{ do = 'meow' }) } }      # with his mouth open, when he sits or stands somewhere
function Get-MeowTime { (Get-Now).AddMinutes($(switch ("$($Does.meows)") { 'rarely' { 20 } 'some' { 6 } default { 1.5 } }) * (0.5 + $Dice.NextDouble())) }
Read-Sounds; $script:meowAt = Get-MeowTime
function Show-Frame([string]$pose, [string]$key, [double]$part) {      # part: 0 to 1, how far through the pose he is
    if ($null -eq $Built.at.$key) { $pose = $key = 'sit' }      # the ship has no drawings of him showing off
    $n = $D.pose.$pose.frames; $f = [int][math]::Floor([math]::Max(0.0, [math]::Min(0.999, $part)) * $n); $i = $Built.at.$key + $f; $see = $(if ($key -in 'sit', 'sit-o', 'play') { $cat.look } else { 0, 0 }); $eyes = $(if ($GazeSheet -and $key -notlike '*-s*' -and ($see[0] -or $see[1] -or ($cat.wide -and $Wear -ne 'none'))) { $of = $Glances.at.$pose; if ($of) { $of[$f] } }); $g = $(if (@($eyes).Count -eq 3) { ($see[1] + 1) * 3 + $see[0] * $(if ($cat.flip) { -1 } else { 1 }) + 2 } else { 0 })
    $pic = "$i $($cat.flip) $($cat.wide) $g"; if ($pic -eq $cat.pic) { return }
    $cat.pic = $pic; $cat.pose = $pose; $ui.Picture.Source = Get-Frame $i $cat.wide $g $eyes; $ui.Turn.ScaleX = $(if ($cat.flip) { -1 } else { 1 })
    if (-not $Inks[$i]) { $dots = New-Object int[] ($Built.w * $Built.h); (Get-Frame $i).CopyPixels($dots, $Built.w * 4, 0); $Inks[$i] = [Desk]::Ink($dots, $Built.w) }; $moved = -not [object]::ReferenceEquals($cat.ink, $Inks[$i]); $cat.ink = $Inks[$i]
    $all = $Pins[$pose]; $pin = $(if ($all.Count -gt 1) { $all[$f] } else { $all[0] }); if ($moved -or $pin[0] -ne $cat.pin[0] -or $pin[1] -ne $cat.pin[1]) { $cat.pin = $pin; Move-Windows }
}
function Set-Picture([string]$pose, [bool]$shut = $false, [bool]$mouth = $false, [double]$part = -1) {      # without a part it goes round and round, and he sits down or gets up first when he has to
    $now = Get-Now;
    if ($part -lt 0 -and $Stance.ContainsKey($pose) -and $Stance[$pose] -ne $cat.up) {
        if (-not $cat.riseAt) { $cat.riseAt = $now }; $p = ($now - $cat.riseAt).TotalMilliseconds / $Cycle.rise
        if ($p -lt 1 -and $pose -ne 'scare' -and -not $Calm) { Set-Beat 16; Show-Frame 'rise' 'rise' $(if ($Stance[$pose]) { $p } else { 1 - $p }); return }
        $cat.up = $Stance[$pose]
    }
    $cat.riseAt = $null; if ($pose -ne $cat.pose) { $cat.poseAt = $now }
    $key = $pose; if ($pose -in 'sit', 'call', 'muted' -and ($shut -or $mouth)) { $key = "$pose-" + $(if ($shut) { 's' }) + $(if ($mouth) { 'o' }) }
    Show-Frame $pose $key $(if ($Calm) { 0 } elseif ($part -ge 0) { $part } else { ($now - $cat.poseAt).TotalMilliseconds / $Cycle[$pose] % 1 })
}
function Step-Gear([double]$dt) {      # his headphones: on for a call, off after it. The microphone goes up when you mute and comes down when you unmute. $true while one of them moves.
    $on = $cat.mood -in 'starting', 'live', 'muted'; $up = [int]($cat.mood -eq 'muted'); if (-not $HasGear -or (-not $on -and $cat.gear -le 0)) { return $false }
    if ($Calm) { $cat.gear = [int]$on; $cat.mic = $up; return $false }
    if ($cat.up) { Set-Picture 'sit'; return $true }      # first he sits down
    if (($cat.gear -ge 1 -or $cat.mic -gt 0) -and $cat.mic -ne $up) { $cat.mic = [math]::Max(0.0, [math]::Min(1.0, $cat.mic + $(if ($up) { 1 } else { -1 }) * $dt * 1000 / $Cycle.mic)); Set-Beat 16; Show-Frame 'mic' 'mic' $cat.mic; return $true }
    if ($cat.gear -ne [int]$on) { $cat.gear = [math]::Max(0.0, [math]::Min(1.0, $cat.gear + $(if ($on) { 1 } else { -1.5 }) * $dt * 1000 / $Cycle.phones)); Set-Beat 16; Show-Frame 'phones' 'phones' $cat.gear; return $true }
    $false
}
function Get-Seat([string]$plain) { if ($cat.gear -lt 1) { $plain } elseif ($plain -eq 'held') { $(if ($cat.mood -eq 'muted') { 'heldmuted' } else { 'heldcall' }) } else { $(if ($cat.mood -eq 'muted') { 'muted' } else { 'call' }) } }      # the same pose, with his headphones on
function Get-Up { if (-not $cat.up) { Set-Picture 'walk' }; $cat.up }      # $true once he stands
function Set-Facing([bool]$left) {      # $true once he faces that way. He turns round, he doesn't flip over like a card.
    if ($Calm) { $cat.flip = $left; return $true }
    if (-not $cat.turnAt) { if ($cat.flip -eq $left) { return $true }; $cat.turnAt = Get-Now; $cat.turnTo = $left }
    $pose = $(if ($cat.up) { 'turn' } else { 'swivel' }); $p = ((Get-Now) - $cat.turnAt).TotalMilliseconds / $Cycle[$pose]; Set-Beat 16
    if ($p -ge 1) { $cat.flip = $cat.turnTo }; if ($p -ge 2) { $cat.turnAt = $null; return ($cat.flip -eq $left) }
    Show-Frame $pose $pose $(if ($p -lt 1) { $p } else { 2 - $p }); $false
}
function Step-Paces([string]$pose, [double]$far) { $cat.paces += $far / ($D.pose.$pose.stride * $Size); $cat.paces -= [math]::Floor($cat.paces); Set-Picture $pose $false $false $cat.paces }      # his feet follow the ground he covers, so they never slide
function Get-Speed($s, [double]$top, [double]$left, [double]$dt) { [double]$a = $top / 0.22; [double]$end = [math]::Sqrt(2 * $a * [math]::Max(0.0, $left)); [double]$v = $s.v + $a * $dt; $s.v = [math]::Min([math]::Min($v, $top), [math]::Max($top * 0.2, $end)); $s.v }      # he gathers speed, and slows down before he stops
function Get-Pace([string]$pose) { [math]::Max(16.0, [math]::Min(200.0, $Cycle[$pose] / $D.pose.$pose.frames)) }      # how often he needs a new drawing
function Set-Beat([int]$ms) { if ($cat.game -and $cat.game.fast) { $ms = 16 }      # 16: drawn with every refresh of the screen, while he moves. Longer: a slow timer, so a resting cat costs almost nothing.
    if (($ms -le 16) -ne $script:quick) { $script:quick = $ms -le 16; if ($script:quick) { [System.Windows.Media.CompositionTarget]::add_Rendering($onFrame) } else { [System.Windows.Media.CompositionTarget]::remove_Rendering($onFrame) } }
    if ($ms -le 16) { $ms = 500 }; if ($beat.Interval.TotalMilliseconds -ne $ms) { $beat.Interval = [TimeSpan]::FromMilliseconds($ms) } }
function Set-Through([bool]$on) { if ($on -ne $cat.through) { $cat.through = $on; [Desk]::SetThrough($CatHwnd, $on) } }      # clicks fall through him to the button he is licking
function Move-Windows {
    $px = [math]::Round($cat.x * $Scale); $py = [math]::Round($cat.y * $Scale); $mx = [math]::Round(($cat.x + $cat.lx) * $Scale); $my = [math]::Round(($cat.y + $cat.ly) * $Scale); $hp = [math]::Round($Half * $Scale)
    if ($cat.ink -and -not ($cat.act -and $cat.act.to)) {      # whatever he does and wears, all of him stays on the screen: a drawing that would cross its edge moves in. Not while he leaps to another screen, or on a side where one touches this one
        $k = $Size * $Scale; $l, $t, $e, $b = $cat.ink; $r = Get-Area; $x0 = $px + $(if ($cat.flip) { $cat.pin[0] - $e } else { $l - $cat.pin[0] }) * $k; $x1 = $x0 + ($e - $l) * $k; $y0 = $py + ($t - $cat.pin[1]) * $k; $y1 = $py + ($b - $cat.pin[1] - 2) * $k      # 2: his paws may stand on the edge of the taskbar
        $sx = [math]::Max(0, $r.Left * $Scale - $x0) - [math]::Max(0, $x1 - $r.Right * $Scale); $sy = [math]::Max(0, $r.Top * $Scale - $y0) - [math]::Max(0, $y1 - $r.Bottom * $Scale)
        if ($sx -or $sy) { $open = Get-Open $r; if ($open -notcontains $(if ($sx -gt 0) { -1 } else { 1 })) { $sx = [math]::Round($sx); $px += $sx; $mx += $sx }; if ($open -notcontains $(if ($sy -gt 0) { -2 } else { 2 })) { $sy = [math]::Round($sy); $py += $sy; $my += $sy } } }
    [Desk]::Move($CatHwnd, $mx - $hp, $my - $hp)      # the window follows his middle, and the drawing hangs in it by the point he touches
    $dx = ($px - $mx) / $Scale; if ($cat.flip) { $dx = -$dx }
    [System.Windows.Controls.Canvas]::SetLeft($ui.Picture, $Half + $dx - [math]::Round($cat.pin[0] * $Size * $Scale) / $Scale); [System.Windows.Controls.Canvas]::SetTop($ui.Picture, $Half + ($py - $my) / $Scale - [math]::Round($cat.pin[1] * $Size * $Scale) / $Scale)
    if (-not $cloud.IsVisible) { return }
    $area = Get-Area; $w = $cloud.ActualWidth; $h = $cloud.ActualHeight; $top = $cat.y - $(if ($cat.drag -and $HasHeld) { (17 + $Built.up[1]) * $Size } else { $Tall + $Built.up[0] * $Size }) - $h - 6 * $Size
    $beside = $top -lt $area.Top                   # no room over his head (he is up near the top): the cloud goes next to him
    $x = $cat.x + $cat.lx; $left = $(if (-not $beside) { $x - $w / 2 } elseif ($x + $Body * 0.7 + $w -lt $area.Right) { $x + $Body * 0.7 } else { $x - $Body * 0.7 - $w })
    $left = [math]::Max($area.Left, [math]::Min($area.Right - $w, $left))
    [Desk]::Move($CloudHwnd, [math]::Round($left * $Scale), [math]::Round([math]::Max($area.Top, $top) * $Scale))
}
$cloud.Add_SizeChanged({ Move-Windows })

function Set-Cloud([bool]$open, [int]$seconds = 0) {
    if (-not $open -and $cat.mood -eq 'failed') { $cat.mood = 'idle'; $cat.until = (Get-Now).AddSeconds(8) }      # you have seen it: back to normal
    if (-not $open) { $cat.news = $null }
    $cat.open = $open; $cat.closeAt = $(if ($seconds) { (Get-Now).AddSeconds($seconds) } else { $null })
    Update-Cloud
    if ($open -and -not $Calm -and $Go.fade -and -not $cloud.IsVisible) {
        $f = New-Object System.Windows.Media.Animation.DoubleAnimation 0, 1, ([System.Windows.Duration][TimeSpan]::FromMilliseconds($Go.fade))
        $ui.Stage.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $f)
    }
    if (($open -or $cat.mood -in 'live', 'muted') -and -not $cloud.IsVisible) { $cloud.Show() } elseif (-not $open -and $cat.mood -notin 'live', 'muted') { $cloud.Hide() }
    Move-Windows
}
function Get-StateKey {
    switch ($cat.mood) {
        'live' { if (-not $cat.open) { 'folded' } elseif ($cat.talking) { 'talking' } else { 'listening' } }
        'muted' { if (-not $cat.open) { 'foldedMuted' } elseif ($cat.talking) { 'mutedTalking' } else { 'muted' } }
        'idle' { $n = Get-News; if ($n) { $n.state } elseif ($cat.treat -and $D.state.treat) { 'treat' } elseif ($cat.game -and -not $cat.game.over) { 'playing' } elseif ($cat.follow -and $D.state.following) { 'following' } elseif ($cat.phrase -or -not $script:calls) { 'idle' } else { 'deaf' } }
        default { $cat.mood }
    }
}
function Update-Cloud {
    $s = $D.state.(Get-StateKey); $who = $(if ($cat.mood -eq 'idle') { "$((Get-News).name)" }); $line = (Get-Words $s.line).Replace('{agent}', $who)
    $see = { param($yes) if ($yes) { 'Visible' } else { 'Collapsed' } }
    $ui.Words.Visibility = & $see ($s.live -and $cat.open -and $ui.Words.Text)
    $show = @($s.buttons | Where-Object { ($_ -ne 'see' -or ($cat.news -and $cat.news.app)) -and ($_ -ne 'follow' -or -not $Calm) -and ($_ -ne 'treat' -or $HasTreat) -and ($_ -ne 'play' -or $HasGame) -and ($_ -notin 'mute', 'unmute' -or $App.mute.Count) -and ($_ -notin 'talk', 'retry' -or $script:calls) }); $ui.Row.Visibility = & $see $show.Count
    foreach ($id in $ButtonIds) { $ui[$id].Visibility = & $see ($show -contains $id) }
    if ($script:told -and -not $script:told.IsVisible) { $script:told = $null }; if ($ui.Line.Text -ne $line -and -not $script:told) {
        $ui.Line.Text = $line
        $peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($ui.Line); if ($peer) { $peer.RaiseAutomationEvent('LiveRegionChanged') }
    }
    [System.Windows.Automation.AutomationProperties]::SetName($ui.Cat, "$($D.look.name). $line. " + $(if ($cat.open) { 'Hide his buttons' } else { 'Show his buttons' }))
}
function Set-Words([string]$words) {      # Claude's words, the newest end of them
    if ($words.Length -gt 170) { $words = $words.Substring($words.Length - 170); $words = '...' + $words.Substring([math]::Max(0.0, $words.IndexOf(' '))) }
    if ($ui.Words.Text -ne $words) { $ui.Words.Text = $words; Update-Cloud }
}
function Split-Words([string]$text) {      # pieces short enough to read over his head, cut after a sentence where that works
    $piece = ''; foreach ($word in $text -split ' ') { if ($piece -and ($piece.Length + $word.Length -gt 100 -or ($piece.Length -ge 40 -and $piece -match '[.?!\u0964]$'))) { $piece; $piece = '' }; $piece = "$piece $word".Trim() }; if ($piece) { $piece }
}
$script:saidId = ''; $script:saidAt = Get-Date
function Step-Said([datetime]$now) {      # Claude's sentences, piece by piece, about as fast as they are said. The last piece stays until he has been quiet for a while.
    $said = $box.said; if (-not $said) { return }; if ($said.id -ne $script:saidId) { $script:saidId = $said.id; $script:saidAt = $now }
    if ($cat.talking) { $script:quietAt = $now.AddSeconds(8) }
    $at = ($now - $script:saidAt).TotalSeconds * 14; $pieces = @(Split-Words $said.text); $n = 0; foreach ($p in $pieces) { if ($at -lt $p.Length -or $n -eq $pieces.Count - 1) { break }; $at -= $p.Length; $n++ }
    if ($n -eq $pieces.Count - 1 -and $at -gt $pieces[$n].Length + 112 -and $now -gt $script:quietAt) { Set-Words '' } else { Set-Words $pieces[$n] }
}
$script:quietAt = Get-Date
function Set-Mood([string]$mood) {      # idle | starting | live | muted | failed
    if ($mood -eq $cat.mood) { return }
    $was = $cat.mood; $cat.mood = $mood; $cat.news = $null; if ($mood -ne 'idle') { $Player.Stop(); $cat.away = $false; Remove-Treat; Stop-Game $true }; $cat.talking = $false; $cat.mouth = 0; Stop-Plan 8
    if ($mood -eq 'idle') { $ui.Words.Text = ''; Set-Cloud $false }
    elseif ($mood -eq 'failed') { Set-Cloud $true 12 }
    elseif ($mood -eq 'starting') { Set-Cloud $true }
    elseif ($was -in 'idle', 'failed', 'starting') { Set-Cloud ([bool]$Does.openOnCall) }      # a call opens the cloud by itself, unless you turned that off; tapping him folds it
    else { Set-Cloud $cat.open }
    Show-Cat
}
function Show-Cat {      # hidden by you, or a full-screen film: he goes away. During a call he always shows.
    $show = $cat.mood -ne 'idle' -or -not ($cat.hidden -or $cat.covered)
    if ($show -and -not $catWin.IsVisible) { $catWin.Show(); Move-Windows } elseif (-not $show -and $catWin.IsVisible) { Stop-Sound; Remove-Treat; Stop-Game $true; Set-Cloud $false; $catWin.Hide() }
}

# ---- news from other AI apps. Each writes one word, work, ask, done or gone, to a file of its own (see agents.ps1). He looks twice a second.
# ponytail: one file for each app, so two sessions of the same app share one state. A file for each session would tell them apart.
$script:doing = @{}; $script:newsFrom = [DateTime]::UtcNow; $Tells = $Does.news -ne $false -and $D.state.agentAsk
function Get-AgentName([string]$id) { if ($Agents.Contains($id)) { $Agents[$id].name } else { (Get-Culture).TextInfo.ToTitleCase($id) } }
function Get-News {      # what he has to say about them: the news he is telling, or, when you tap him, who waits for you and who is working
    if ($cat.news) { return $cat.news }
    if (-not $Tells) { return }
    foreach ($w in 'ask', 'work') { $ids = @($script:doing.Keys | Where-Object { $a = $script:doing[$_]; $a.what -eq $w -and ([DateTime]::UtcNow - $a.at).TotalMinutes -lt $(if ($w -eq 'ask') { 10 } else { 120 }) } | Sort-Object); if ($ids.Count) { return @{ state = $(if ($w -eq 'ask') { 'agentAsk' } else { 'agentWork' }); name = (@($ids | ForEach-Object { Get-AgentName $_ }) -join ', ') } } }
}
function Read-News {
    foreach ($f in @(Get-ChildItem -LiteralPath $NewsFolder -Filter *.txt -File -ErrorAction SilentlyContinue)) {
        $id = $f.BaseName.ToLower(); $a = $script:doing[$id]; $at = $f.LastWriteTimeUtc
        if ($at -le $script:newsFrom -or ($a -and $a.at -eq $at) -or $id -notmatch '^[a-z0-9 ._-]{1,24}$') { continue }
        try { $what = "$([IO.File]::ReadAllText($f.FullName))".Trim() } catch { continue }      # being written right now: next time
        if ($what -notin 'work', 'ask', 'done', 'gone') { continue }
        if (-not $a) { $a = $script:doing[$id] = @{ what = ''; since = $at } }
        $long = $a.what -eq 'ask' -or ($a.what -eq 'work' -and ($at - $a.since).TotalSeconds -ge $Go.newsAfter)      # a quick answer you were waiting for is not news
        if ($what -eq 'work' -and $a.what -notin 'work', 'ask') { $a.since = $at }
        $a.what = $what; $a.at = $at; $a.tell = $what -eq 'ask' -or ($what -eq 'done' -and $long)
        if ($cat.news -and $cat.news.id -eq $id -and -not $a.tell) { Set-Cloud $false }      # you answered it
    }
}
function Test-Watching([string]$id) { $p = [Desk]::Front(); [bool]($p -and $Agents.Contains($id) -and @($Agents[$id].app) -contains $p) }      # its window is in front: you can see it yourself
function Show-News {      # never during a call, never over a film, never while you hold him
    if ($cat.news -and $cat.news.state -eq 'agentAsk' -and (Test-Watching $cat.news.id)) { $script:doing[$cat.news.id].what = 'work'; Set-Cloud $false }      # you went to its window: you have seen it (most apps don't say when you answer)
    if ($cat.mood -ne 'idle' -or $cat.drag -or $cat.dressing -or -not $catWin.IsVisible -or ($cat.open -and $cloud.IsMouseOver)) { return }
    foreach ($id in @($script:doing.Keys)) {
        $a = $script:doing[$id]; if (-not $a.tell) { continue }; $a.tell = $false
        if (($a.what -eq 'done' -and ([DateTime]::UtcNow - $a.at).TotalSeconds -gt 90) -or (Test-Watching $id)) { continue }
        $win = $(if ($Agents.Contains($id) -and @($Agents[$id].app).Count) { Get-Process @($Agents[$id].app) -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 })
        $cat.news = @{ id = $id; name = (Get-AgentName $id); state = $(if ($a.what -eq 'ask') { 'agentAsk' } else { 'agentDone' }); app = $win.MainWindowHandle }
        if (-not (Test-Busy)) { $up = [bool]$cat.side; Stop-Plan 8; if (-not $Calm) { Set-Plan $(if ($up) { @{ do = 'let' }, @{ do = 'pose'; pose = 'play'; s = 1.6 } } else { , @{ do = 'pose'; pose = 'play'; s = 1.6 } }) } }      # he waves a paw at you
        Set-Cloud $true $(if ($a.what -eq 'ask') { 600 } else { $Go.closeAfter + 4 }); return
    }
}

# ---- what he does. A plan is a list of steps: go (along his ledge), hop (to another), fall, pose (hold one), corner and play.
function Get-Drop { if ($Wear -eq 'none' -or $Calm) { return '' }; $c = $D.costume.$Wear; if ($c.ride -eq 'ship' -or $c.back -eq 'tanks') { 'hover' } elseif ($c.head -eq 'space' -or $c.body -eq 'suit') { 'float' } else { '' } }      # with an engine he comes down slowly and brakes. In a space suit he floats
function Test-Busy { [bool]($cat.act -and $cat.act.do -in 'hop', 'fall', 'let', 'bend') }      # in the air or half-way round a corner: he has to finish that first
function Stop-Plan([double]$rest = 4) { $cat.plan.Clear(); if (-not (Test-Busy)) { $cat.act = $null; $cat.turnAt = $null }; $cat.corner = $false; $cat.nap = $false; $cat.zoomUntil = [datetime]::MinValue; Set-Through $false; $cat.until = (Get-Now).AddSeconds($rest) }
function Set-Plan([object[]]$steps) { Stop-Plan; foreach ($s in $steps) { [void]$cat.plan.Add($s) } }
function Get-Perches { @([Desk]::Perches($PID, 220 * $Scale, $Tall * $Scale, 60 * $Scale, ($Does.roam -ne $false))) }
function Get-Here { $r = Get-Area; Get-Perches | Where-Object { $t = $_.Top / $Scale; $t -ge $r.Top -and $t -le $r.Bottom -and [math]::Min($_.Right / $Scale, $r.Right) - [math]::Max($_.Left / $Scale, $r.Left) -gt 2 * $Edge } }      # the ones on his own screen
function Set-Lean([double]$x, [double]$y) { $cat.lx = $x; $cat.ly = $y }
function Set-Feet { $cat.x += $cat.lx; $cat.y += $cat.ly + $Mid; $cat.side = ''; Set-Lean 0 (-$Mid) }      # the same place, but as if he stood there
function Stand-On($perch) {      # $null = the taskbar
    $cat.side = ''; Set-Lean 0 (-$Mid)
    $area = Get-Area; $w = $(if ($perch) { [Desk]::TopOf($perch.Window) })
    if ($w) { $cat.on = $perch.Window; $cat.win = $w; $cat.from, $cat.to = Get-Ends $perch; $cat.y = $w[1] / $Scale }
    else { $f = Get-Ground $area; $cat.on = [IntPtr]::Zero; $cat.win = $null; $cat.from = $f[0]; $cat.to = $f[1]; $cat.y = $area.Bottom }
    $cat.x = [math]::Max($cat.from + $Edge * 0.6, [math]::Min($cat.to - $Edge * 0.6, $cat.x)); Move-Windows
}
function Get-Below {      # the first edge under his feet, or $null for the taskbar
    Get-Here | Where-Object { $_.Top / $Scale -ge $cat.y - 4 -and $cat.x -gt $_.Left / $Scale + 20 -and $cat.x -lt $_.Right / $Scale - 20 -and $_.Window -ne $cat.on } | Sort-Object Top | Select-Object -First 1
}
function New-Hop($perch) { @{ do = 'hop'; perch = $perch } }
function Test-Side($h, [double]$x, [int]$wall, [double[]]$at) { foreach ($y in $at) { if ([Desk]::At([int](($x + $wall * 8) * $Scale), [int]($y * $Scale)) -ne $h) { return $false } }; $true }      # is this side of the window in sight, at these heights?
function Get-Sides($p) {      # the sides of a window he can climb: in sight, tall enough, and with room for him beside it
    $w = [Desk]::TopOf($p.Window); if (-not $w) { return }; $area = Get-Area; $top = $w[1] / $Scale; $low = [math]::Min($w[3] / $Scale, $area.Bottom) - $Reach; if ($low - $top -lt 2.4 * $Reach) { return }
    foreach ($wall in 1, -1) { $x = $(if ($wall -gt 0) { $w[0] } else { $w[2] }) / $Scale; $seen = $(if ($wall -gt 0) { $p.Left -le $w[0] + 2 } else { $p.Right -ge $w[2] - 2 })
        if ($seen -and $x - $wall * 1.6 * $Reach -gt $area.Left -and $x - $wall * 1.6 * $Reach -lt $area.Right -and (Test-Side $p.Window $x $wall @(($top + $Reach), (($top + $low) / 2), ($low - 4)))) { @{ window = $p.Window; perch = $p; x = $x; wall = $wall; top = $top; low = $low } } }
}
function Start-Wall([bool]$asked = $false) {      # up a wall: the side of a window, or the side of the screen and sometimes on along the ceiling. $false when there is none. Asked from the menu: all the way, on the side away from your cursor.
    if ($Calm -or $cat.side) { return $false }
    $area = Get-Area; $walls = @(Get-Walls $area); $rest = @{ do = 'pose'; pose = 'cling'; s = 1.6 + 2 * $Dice.NextDouble() }
    if ($cat.win) {      # he backs over the end of his window and down its side, then climbs up again or lets go
        $here = Get-Perches | Where-Object { $_.Window -eq $cat.on -and $cat.x -ge $_.Left / $Scale -and $cat.x -le $_.Right / $Scale } | Select-Object -First 1; $all = @(if ($here) { Get-Sides $here }); if (-not $all.Count) { return $false }
        $w = $all[$Dice.Next($all.Count)]; $down = $w.top + $Reach + $Dice.Next(20, [math]::Max(21.0, [math]::Min(280.0, $w.low - $w.top - $Reach)))
        Set-Plan (@(@{ do = 'go'; x = $w.x + $w.wall * $Reach; free = $true }, @{ do = 'bend'; pose = 'pull'; back = $true; x = $w.x; y = $w.top; wall = $w.wall }, @{ do = 'climb'; y = $down }, $rest) + $(if (Test-Luck 65) { @{ do = 'climb'; y = $w.top + $Reach }, @{ do = 'bend'; pose = 'pull'; x = $w.x; y = $w.top; wall = $w.wall } } else { @{ do = 'let' } }))
        return $true
    }
    $all = @(if (-not $asked) { Get-Here | ForEach-Object { Get-Sides $_ } })
    if ($all.Count -and $Dice.Next(2)) {      # a leap at the side of a window, then up and over its edge
        $w = $all[$Dice.Next($all.Count)]; $from = [math]::Max($area.Left + $Edge, [math]::Min($area.Right - $Edge, $w.x - $w.wall * ($Reach + 40 * $Size))); $grab = [math]::Max($w.top + $Reach + 10, [math]::Min($w.low, $area.Bottom - 4 * $Reach))
        Set-Plan @(@{ do = 'go'; x = $from; free = $true; run = [math]::Abs($from - $cat.x) -gt 420 }, @{ do = 'hop'; perch = $w.perch; grab = $w.wall; x1 = $w.x; y1 = $grab }, $rest, @{ do = 'climb'; y = $w.top + $Reach }, @{ do = 'bend'; pose = 'pull'; x = $w.x; y = $w.top; wall = $w.wall })
        return $true
    }
    if (-not $walls.Count) {      # screens on both sides: only when you asked does he go all the way to the last one
        if (-not $asked) { return $false }; $to = Get-Others | Where-Object { @(Get-Walls $_).Count } | Select-Object -First 1; $way = @(if ($to) { Get-Way $to }); if (-not $way.Count) { return $false }; Set-Plan ($way + @{ do = 'wall' }); return $true
    }
    $wall = $(if ($walls.Count -eq 1) { $walls[0] } elseif ($asked) { if ($cat.mouse[0] -gt ($area.Left + $area.Right) / 2) { -1 } else { 1 } } elseif ($Dice.Next(4)) { if ($cat.x -gt ($area.Left + $area.Right) / 2) { 1 } else { -1 } } else { 1 - 2 * $Dice.Next(2) }); $x = $(if ($wall -gt 0) { $area.Right } else { $area.Left }); $top = $area.Top + $Reach
    $steps = @(@{ do = 'go'; x = $x - $wall * $Reach; free = $true; run = [math]::Abs($x - $cat.x) -gt 420 }, @{ do = 'bend'; pose = 'mount'; x = $x; y = $area.Bottom; wall = $wall; through = $true })
    if ($Does.ceiling -and (Get-Open $area) -notcontains -2 -and ($asked -or (Test-Luck 60))) {
        $steps += @{ do = 'climb'; y = $top + 24 * $Size }, $rest, @{ do = 'climb'; y = $top }, @{ do = 'bend'; pose = 'over'; x = $x; y = $area.Top; wall = $wall; through = $true }, @{ do = 'go'; by = -$wall * $Dice.Next(200, [int][math]::Max(201.0, [math]::Min(760.0, $area.Width * 0.6))); free = $true }, @{ do = 'pose'; pose = 'hang'; s = 2.5 + 2 * $Dice.NextDouble() }, @{ do = 'let' }
    } else {
        $steps += @{ do = 'climb'; y = $area.Bottom - $Reach - $Dice.Next(120, [int][math]::Max(121.0, [math]::Min(620.0, $area.Height * 0.6))) }, $rest
        $steps += $(if ($Dice.Next(2)) { @{ do = 'climb'; y = $area.Bottom - $Reach }, @{ do = 'bend'; pose = 'mount'; back = $true; x = $x; y = $area.Bottom; wall = $wall; through = $true } } else { @{ do = 'let' } })
    }
    Set-Plan $steps; $true
}
function Get-RunAway { $area = Get-Area; $far = 260 + $Dice.Next(260); if ($cat.x + $far -gt $area.Right - $Edge -or ($cat.x - $far -gt $area.Left + $Edge -and $Dice.Next(2))) { $far = -$far }; @{ do = 'go'; by = $far; run = $true } }
function Start-Scare([bool]$gone) { if ($gone -or $Dice.Next(3) -eq 0) { [void](Play-Sound 'hiss') }      # his window went away: jump out of his skin and run. It only moved: puff up and hang on.
    $cat.scaredAt = Get-Now
    if ($gone) { Set-Plan $(if ($Does.scare) { @{ do = 'pose'; pose = 'scare'; s = 0.4 }, @{ do = 'fall' }, (Get-RunAway), @{ do = 'pose'; pose = 'scare'; s = 0.7 } } else { , @{ do = 'fall' } }) }
    elseif ($cat.corner -and $Does.fall -and (Test-Luck $Go.fallChance)) { Start-Slip }
    elseif ($Does.scare) { Set-Plan @(@{ do = 'pose'; pose = 'scare'; s = 0.8 }) }
}
function Start-Slip { $out = $(if ($cat.x -gt ($cat.from + $cat.to) / 2) { 1 } else { -1 }); Set-Plan @(@{ do = 'pose'; pose = 'scare'; s = 0.25 }, @{ do = 'fall'; out = $out }, @{ do = 'pose'; pose = 'sit'; shut = $true; s = 1.2 }) }
function Start-Zoomies { if ($Calm -or $cat.mood -ne 'idle') { return }; $cat.follow = $false; Stop-Game; Set-Cloud $false; Set-Plan @(@{ do = 'pose'; pose = 'scare'; s = 0.3 }); $cat.zoomUntil = (Get-Now).AddSeconds($Go.zoomFor); $cat.until = $cat.zoomUntil.AddSeconds(2); $cat.tired = $true; $cat.zoomAt = (Get-Now).AddMinutes($Go.zoomEvery * (0.5 + $Dice.NextDouble())) }
# ---- from screen to screen
function Get-Way($to, [bool]$run = $false) {      # the steps from here to the floor of another screen, over the screens in between. Nothing when a film blocks the way.
    $here = Get-Area; $from = @{ $here.Id = $null }; $next = New-Object Collections.Queue; $next.Enqueue($here)
    while ($next.Count -and -not $from.ContainsKey($to.Id)) { $r = $next.Dequeue(); foreach ($q in $script:Rooms) { if (-not $q.Full -and -not $from.ContainsKey($q.Id) -and (Test-Open $r $q)) { $from[$q.Id] = $r; $next.Enqueue($q) } } }
    if (-not $from.ContainsKey($to.Id)) { if ($to.Full -or @($script:Rooms | Where-Object { $_.Full }).Count) { return }; $from[$to.Id] = $here }
    $path = @(); $r = $to; while ($r -and $r.Id -ne $here.Id) { $path = @($r) + $path; $r = $from[$r.Id] }
    if ($cat.win) { New-Hop $null }; $x = $cat.x; $pace = $(if ($run) { 0 } else { 2.4 * $Go.walkSpeed })
    foreach ($q in $path) {
        $f = Get-Floor $here; $side = Test-Open $here $q
        if ($q.Left -ge $f[0] - 2 -and $q.Right -le $f[1] + 2 -and [math]::Abs($q.Bottom - $here.Bottom) -lt 2) { $here = $q; continue }      # the same floor: just walk on
        if ([math]::Abs($side) -eq 1) {      # a step up or down. He leaves the ground where he will be over the higher floor as he passes the edge.
            $rise = [math]::Abs($here.Bottom - $q.Bottom); $up = [math]::Sqrt($rise + 34); $k = ($up - [math]::Sqrt(34)) / ($up + [math]::Sqrt(34)); $k = [math]::Max(0.5, $k); if ($q.Bottom -gt $here.Bottom) { $k = 1 - $k }; $jump = 2.6 * $Reach
            $x = $(if ($side -gt 0) { $here.Right } else { $here.Left }) - $side * $jump * $k; $x1 = $(if ($side -gt 0) { $q.Left } else { $q.Right }) + $side * $jump * (1 - $k)
        } else { $x = $x1 = [math]::Max([math]::Max($here.Left, $q.Left) + $Edge, [math]::Min([math]::Min($here.Right, $q.Right) - $Edge, $x)) }      # one above the other: a drop, or a big leap
        @{ do = 'go'; x = $x; free = $true; run = $run; pace = $pace }; @{ do = 'hop'; to = $q.Id; x1 = $x1 }; $x = $x1; $here = $q
    }
    $in = [math]::Min(0.4 * $to.Width, 200 + $Dice.Next(500)); @{ do = 'go'; x = $(if ($x -gt ($to.Left + $to.Right) / 2) { $to.Right - $in } else { $to.Left + $in }); free = $true; run = $run; pace = $pace }
}
function Get-Look { $l = [bool]$Dice.Next(2); @{ do = 'pose'; pose = 'sit'; s = 1.1; left = $l }, @{ do = 'pose'; pose = 'sit'; s = 1.1; left = -not $l } }      # one way, then the other
function Start-Tour {      # a new screen: in, a look round, to the far end, up the wall and over the ceiling, onto a window, then zoomies over all the screens. $false when it is done.
    $t = $cat.tour; $r = $script:Rooms | Where-Object { $_.Id -eq $t.id -and -not $_.Full } | Select-Object -First 1
    while ($r -and $t.next.Count) {
        $do = $t.next[0]; if ($do -ne 'zoom' -and (Get-Area).Id -ne $r.Id) {
            $way = @(Get-Way $r $true); if (-not $way.Count) { break }; if ($do -eq 'in') { $t.next.RemoveAt(0) }; Set-Plan ($way + (Get-Look)); return $true }
        $t.next.RemoveAt(0); $down = @(if ($cat.win) { New-Hop $null })
        switch ($do) {
            'far' { Set-Plan ($down + @{ do = 'go'; x = $(if ($cat.x -gt ($r.Left + $r.Right) / 2) { $r.Left + 2 * $Edge } else { $r.Right - 2 * $Edge }); free = $true; pace = 2.4 * $Go.walkSpeed } + (Get-Look)); return $true }
            'wall' { if ($Does.walls -and @(Get-Walls $r).Count) { if ($cat.win) { Set-Plan @((New-Hop $null), @{ do = 'wall' }); return $true } elseif (Start-Wall $true) { return $true } } }
            'window' { if ($Does.climb -and @(Get-Here).Count) { Set-Plan (@(@{ do = 'leap' }) + (Get-Look)); return $true } }
            'zoom' { if ($Does.zoomies) { Start-Zoomies; $cat.zoomUntil = (Get-Now).AddSeconds([math]::Max(12.0, $Go.zoomFor)); $cat.until = $cat.zoomUntil.AddSeconds(2); return $true } }
        }
    }
    $cat.tour = $null; $false
}
# ---- a costume. He runs off at the nearest corner where the screens end, changes, and a film shows how he comes back. Whatever interrupts him, he ends up in it.
[xml]$xaml = '<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="Norton comes back" WindowStyle="None" AllowsTransparency="True" Background="Transparent" Topmost="True" SizeToContent="WidthAndHeight" ShowInTaskbar="False" ShowActivated="False" ResizeMode="NoResize"><Image x:Name="Film" Stretch="Fill" SnapsToDevicePixels="True" RenderOptions.BitmapScalingMode="NearestNeighbor" RenderTransformOrigin="0.5,0.5"><Image.RenderTransform><ScaleTransform x:Name="Way"/></Image.RenderTransform></Image></Window>'
$filmWin = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml)); $Film = $filmWin.FindName('Film'); $FilmWay = $filmWin.FindName('Way'); $FilmHwnd = (New-Object System.Windows.Interop.WindowInteropHelper $filmWin).EnsureHandle(); [Desk]::SetKind($FilmHwnd, 0x080000A0); $filmWin.Show(); $filmWin.Hide()      # opened once, empty, so that the first show starts without a wait. Clicks fall through it
$script:Loads = New-Object Collections.ArrayList
function Get-Load {      # what the second thread has read, or nothing when it isn't ready. Either way it is cleaned up, now or at the next change.
    $l = $cat.load; $cat.load = $null; if ($l) { [void]$script:Loads.Add($l) }; try { if ($l -and $l.wait.IsCompleted) { @($l.ps.EndInvoke($l.wait))[0] } } finally { foreach ($o in @($script:Loads)) { if ($o.wait.IsCompleted) { $o.ps.Dispose(); $script:Loads.Remove($o) } } }
}
function Show-NoCostume([string]$why) { Write-Log "costume: $why"; if ($tray) { $tray.ShowBalloonTip(8000, $D.look.name, $Say.noCostume, 'Warning') } }
function Start-Costume([string]$id) {      # from his menu
    if ($cat.mood -ne 'idle' -or $cat.drag -or ($id -ne 'none' -and -not $Costumes.Contains($id))) { return }; Stop-Costume; $cat.late = $null; try { [void](Get-Load) } catch {}
    try { Set-Content $WearFile $id } catch { Write-Log "costume not kept: $($_.Exception.Message)" }; if ($id -eq $Wear) { return }; $cat.dressing = $id
    $ps = [PowerShell]::Create(); [void]$ps.AddScript($ReadWear.ToString()).AddArgument($DesignFile).AddArgument($id); $cat.load = @{ ps = $ps; wait = $ps.BeginInvoke(); id = $id }; if ($Calm -or -not $catWin.IsVisible) { Stop-Costume; return }      # it is read while he runs
    Stop-Game $true; Remove-Treat; Set-Cloud $false; [void](Play-Sound 'chirp'); $cat.wideUntil = (Get-Now).AddSeconds(1.4); $first = $(if ($cat.side) { , @{ do = 'let' } } else { , @{ do = 'pose'; pose = 'sit'; s = 0.45 } }); if (Test-Busy) { [void]$cat.plan.Clear(); [void]$cat.plan.Add(@{ do = 'exit' }) } else { Set-Plan (@($first) + @(@{ do = 'exit' })) }
}
function Stop-Costume([bool]$done = $false) {      # the end of the show, or the short way to it. Done: the last picture stays in front of him until he is on the screen himself
    if (-not $cat.dressing) { return }; $id = $cat.dressing; $cat.dressing = $null; $b = $cat.block; $cat.block = $null; $ui.Picture.Visibility = 'Visible'; if (-not $done) { $Film.Source = $null; Stop-Sound 'come-*' }; $cat.curtain = 6
    if ($cat.act -and $cat.act.do -eq 'dress') { $cat.act = $null; $cat.until = (Get-Now).AddSeconds(5); $cat.playAfter = (Get-Now).AddSeconds(3) }; Set-Through $false
    if ($id -ne $Wear) { if ($b -or -not $cat.load) { try { Set-Wear $id $b } catch { Show-NoCostume $_.Exception.Message } } else { $cat.late = $id; Step-Late } }
    if (-not $cat.side -and -not $cat.win -and -not $cat.drag -and -not (Test-Busy)) { $r = Get-Area; $cat.x = [math]::Max($r.Left + $Rim, [math]::Min($r.Right - $Rim, $cat.x)); $cat.up = $false }; Move-Windows
}
function Step-Curtain { $cat.curtain--; if ($cat.curtain -eq 3) { $Film.Source = $null } elseif ($cat.curtain -le 0) { $filmWin.Hide() } }      # emptied first and hidden a moment later: a window comes back with whatever it showed last
function Step-Late { if ($cat.late -and $cat.load.wait.IsCompleted) { $id = $cat.late; $cat.late = $null; try { Set-Wear $id (Get-Load) } catch { Show-NoCostume $_.Exception.Message }; Move-Windows } }      # you stopped the show before the costume was read: he goes on, and wears it a moment later
function Add-Exit($s) {      # the way there: down to the floor, to a screen that has an outer wall, and into its nearest corner
    $r = Get-Area; $walls = @(Get-Walls $r); if (++$s.tries -gt 6) { return @() }
    if ($cat.win) { return @((New-Hop $null), $s) }
    if (-not $walls.Count) { $to = Get-Others | Where-Object { @(Get-Walls $_).Count } | Sort-Object { [math]::Abs(($_.Left + $_.Right) / 2 - $cat.x) } | Select-Object -First 1; $way = @(if ($to) { Get-Way $to $true }); if ($way.Count) { return $way + $s } else { return @() } }
    $w = $walls | Sort-Object { [math]::Abs($(if ($_ -gt 0) { $r.Right } else { $r.Left }) - $cat.x) } | Select-Object -First 1; $x = $(if ($w -gt 0) { $r.Right } else { $r.Left })
    @{ do = 'go'; x = $x - $w * 44 * $Size; free = $true; run = $true }, @{ do = 'dress'; w = $w; x = $x; room = $r }
}
function Start-Film($s) {      # a cloud closes round him. In it he changes, and the film goes on with how he comes back. All of it stays inside the screen.
    $s.opening = $true; $cat.curtain = 0; $cat.block = $b = Get-Load; $s.clip = $b.info.clip; $s.reel = $b.film; $s.shown = -1; $c = $s.clip; $wide = $c.w * $Size; Set-Through $true
    $Film.Width = $wide; $Film.Height = $c.h * $Size; $FilmWay.ScaleX = $s.w; Show-Film $s 0; $filmWin.Show(); $filmWin.UpdateLayout(); [Desk]::Move($FilmHwnd, [math]::Round($(if ($s.w -gt 0) { $s.x - $wide } else { $s.x }) * $Scale), [math]::Round(($s.room.Bottom - $c.ground * $Size) * $Scale)); $s.at = $cat.last = Get-Now; $s.opening = $false; [void](Play-Sound (Get-ComeSound $cat.dressing) 'now')
}
function Switch-Wear($s) {      # hidden three pictures ago, so his window is empty by now and can move without a flash
    $s.worn = $true; Set-Wear $cat.dressing $cat.block; $cat.x = $s.x - $s.w * $s.clip.end * $Size; Stand-On $null; $cat.flip = $s.w -gt 0; $cat.up = $false; $cat.turnAt = $cat.riseAt = $null; Set-Picture 'sit' $false $false 0
}
function Show-Film($s, [int]$f) { if ($f -ne $s.shown) { $s.shown = $f; $c = $s.clip; $p = New-Object System.Windows.Media.Imaging.CroppedBitmap $s.reel, (New-Object System.Windows.Int32Rect (($f % $c.across) * $c.w), ([math]::Floor($f / $c.across) * $c.h), $c.w, $c.h); $p.Freeze(); $Film.Source = $p } }
function Move-To($r) {      # straight onto another screen, just inside its edge: his own is gone, or a film started there
    $cat.plan.Clear(); $cat.act = $null; $cat.turnAt = $null; Stop-Plan 3; $cat.on = [IntPtr]::Zero; $cat.win = $null; $cat.up = $true
    $cat.x = [math]::Max($r.Left + $Rim, [math]::Min($r.Right - $Rim, $cat.x)); $cat.y = $r.Bottom; Stand-On $null
}
function Update-Rooms {      # looks now and then: a screen was plugged in or taken away, moved, or filled by a film
    if ($cat.drag) { return }; $was = $script:Rooms; $now = @(Read-Rooms); if (-not $now.Count) { return }; $script:Rooms = $now; $sign = { param($q) ($q | ForEach-Object { $_.Id + ' ' + $_.Full + ' ' + ($_.All -join ' ') + ' ' + $_.Bottom }) -join '|' }
    if ((& $sign $was) -eq (& $sign $now)) { return }
    $new = @($now | Where-Object { $r = $_; -not ($was | Where-Object { $_.Id -eq $r.Id -or ($_.All -join ' ') -eq ($r.All -join ' ') }) })
    if ($now.Count -ne $was.Count) { Write-Log "screens: $($now.Count)" }
    if ($now.Count -gt $was.Count -and $new.Count -and $Does.explore -ne $false) { $cat.tour = @{ id = $new[0].Id; next = [Collections.ArrayList]@('in', 'far', 'wall', 'window', 'zoom') }; $soon = (Get-Now).AddSeconds(2); if ($cat.until -gt $soon) { $cat.until = $soon } }
    if ($cat.tour -and -not ($now | Where-Object { $_.Id -eq $cat.tour.id })) { $cat.tour = $null }
    $mx = $cat.x + $cat.lx; $my = $cat.y + $cat.ly; $r = Get-RoomAt $mx $my; $q = $r.All; $w = $(if ($cat.win) { [Desk]::TopOf($cat.on) })
    if (-not $w -and ($mx -lt $q[0] - 2 -or $mx -gt $q[2] + 2 -or $my -lt $q[1] - 2 -or $my -gt $q[3] + 2)) {      # his screen is gone: he drops in at the top of the nearest one
        Move-To $r; $cat.y = $r.Top + $Tall; Move-Windows; Set-Plan $(if ($Does.scare) { @{ do = 'fall' }, @{ do = 'pose'; pose = 'scare'; s = 0.8 } } else { , @{ do = 'fall' } })
    } elseif ($cat.side -and -not $cat.win) { if (-not (Test-Busy)) { Stop-Plan 2 }      # the wall or ceiling he is on may have moved: down first
    } elseif (-not $cat.win) { $f = Get-Ground $r; $cat.from = $f[0]; $cat.to = $f[1]; if (-not (Test-Busy) -and $cat.mood -eq 'idle') { Stop-Plan 2 } }
}
function Choose-Next {
    if (-not $Calm -and -not $cat.nap -and $script:Volume -gt 0 -and (Get-Now) -ge $script:meowAt) { $script:meowAt = Get-MeowTime; Start-Meow; return }
    $now = Get-Now; $rest = $Go.restMin + ($Go.restMax - $Go.restMin) * $Dice.NextDouble(); $cat.until = $now.AddSeconds($rest)
    if ($Calm) { return }
    if ($cat.nap) { $cat.nap = $false; Set-Plan @(@{ do = 'pose'; pose = 'stretch'; s = $D.pose.stretch.ms / 1000; once = $true }); $cat.until = $now.AddSeconds($rest); return }
    if ($cat.tour -and -not $cat.still) { if (Start-Tour) { return } }
    if ($cat.tired) { $cat.tired = $false; if ($Does.nap) { $cat.nap = $true; $cat.until = $now.AddSeconds($Go.napMin); return } }      # after zoomies he drops
    if ($Does.zoomies -and -not $cat.still -and $now -ge $cat.zoomAt) { Start-Zoomies; return }
    $can = @(); if ($Does.nap) { $can += 'nap' }; if ($Does.wash) { $can += 'wash', 'wash' }
    if (-not $cat.still) {
        if ($Does.walk) { $can += 'walk', 'walk', 'walk'; if (@(Get-Others).Count) { $can += 'roam', 'roam', 'roam' } }
        if ($Does.climb) { $can += 'climb', 'climb' }; if ($Does.walls) { $can += 'wall', 'wall', 'wall' }
        if ($cat.win) { $end = $cat.win[2] / $Scale; if ($Does.lick -and $cat.to -ge $end - 1) { $can += 'lick', 'lick' }; if ($Does.corner) { $can += 'corner', 'corner' } }
    }
    if (-not $can.Count) { return }
    switch ($can[$Dice.Next($can.Count)]) {
        'nap' { $cat.nap = $true; $cat.until = $now.AddSeconds($Go.napMin + ($Go.napMax - $Go.napMin) * $Dice.NextDouble()) }
        'wash' { Set-Plan @(@{ do = 'pose'; pose = 'wash'; s = 4 * $D.pose.wash.ms / 1000 }); $cat.until = $now.AddSeconds($rest + 4) }
        'walk' { $far = $Dice.Next(120, 520); if ($Dice.Next(2)) { $far = -$far }; Set-Plan @(@{ do = 'go'; by = $far }); $cat.until = $now.AddSeconds($rest) }
        'climb' {
            $all = @(Get-Here | Where-Object { $_.Window -ne $cat.on }); $to = $null
            if ($all.Count -and ($cat.on -eq [IntPtr]::Zero -or $Dice.Next(2))) { $to = $all[$Dice.Next($all.Count)] } elseif ($cat.on -eq [IntPtr]::Zero) { return }
            Set-Plan @((New-Hop $to)); $cat.until = $now.AddSeconds([math]::Min($rest, 8))
        }
        'roam' { $to = @(Get-Others); $way = @(Get-Way $to[$Dice.Next($to.Count)]); if ($way.Count) { if ($Does.climb -and $Dice.Next(2)) { $way += @{ do = 'leap' } }; Set-Plan $way; $cat.until = $now.AddSeconds($rest) } }      # over to another screen
        'wall' { [void](Start-Wall) }
        'lick' { Start-Lick }
        'corner' { Start-Corner }
    }
}
function Start-Lick {      # Windows' own buttons are 46 wide: close is the last, minimise the third from the end. His tongue is a little right of his middle.
    $button = $(if ($Dice.Next(2)) { 23 } else { 115 }); Set-Plan @(@{ do = 'go'; x = $cat.win[2] / $Scale - $button - $Plain.built.tongue * $Size; free = $true }, @{ do = 'pose'; pose = 'lick'; s = 5; through = $true }, @{ do = 'go'; by = -90 })
}
function Start-Corner { $right = [bool]$Dice.Next(2); Set-Plan @(@{ do = 'go'; x = $(if ($right) { $cat.to - $Edge * 0.6 } else { $cat.from + $Edge * 0.6 }); free = $true }, @{ do = 'corner'; right = $right; s = 6 }) }

function Step-Act([datetime]$now, [double]$dt) {      # one moment of the step he is on. $true while there is one.
    if (-not $cat.act) {
        if (-not $cat.plan.Count -and $now -lt $cat.zoomUntil) {      # zoomies: another dash or another leap
            $all = @(Get-Here | Where-Object { $_.Window -ne $cat.on }); $area = Get-Area; $w = $(if ($cat.x -gt ($area.Left + $area.Right) / 2) { 1 } else { -1 }); $to = @(Get-Others)
            if ($to.Count -and $Dice.Next(3) -eq 0) { foreach ($q in @(Get-Way $to[$Dice.Next($to.Count)] $true)) { [void]$cat.plan.Add($q) } }
            elseif ($Does.walls -and -not $cat.win -and $Dice.Next(6) -eq 0 -and (Get-Walls $area) -contains $w) { $x = $(if ($w -gt 0) { $area.Right } else { $area.Left }); foreach ($q in @{ do = 'go'; x = $x - $w * $Reach; free = $true; run = $true }, @{ do = 'bend'; pose = 'mount'; x = $x; y = $area.Bottom; wall = $w; through = $true }, @{ do = 'climb'; y = $area.Bottom - $Reach - $Dice.Next(120, 380) }, @{ do = 'let' }) { [void]$cat.plan.Add($q) } }
            elseif ($Does.climb -and $Dice.Next(5) -lt 2 -and ($all.Count -or $cat.on -ne [IntPtr]::Zero)) { [void]$cat.plan.Add((New-Hop $(if ($all.Count -and $Dice.Next(3)) { $all[$Dice.Next($all.Count)] } else { $null }))) }
            else { $far = 260 + $Dice.Next(380); if ($cat.x -gt ($cat.from + $cat.to) / 2) { $far = -$far }; [void]$cat.plan.Add(@{ do = 'go'; by = $far; run = $true; dash = $true }) }
        }
        if (-not $cat.plan.Count) { return $false }
        $s = $cat.act = $cat.plan[0]; $cat.plan.RemoveAt(0); $s.at = $now; $s.v = [double]$s.v; $cat.busy = $true; $cat.corner = $s.do -eq 'corner'; Set-Through ($s.do -ne 'let' -and ([bool]$s.through -or ($cat.side -and -not $cat.win)))      # on the screen's own edges he is never in the way of a click
        if ($s.do -eq 'go') {
            if ($null -ne $s.by) { $s.x = $cat.x + $s.by; if ($s.x -gt $cat.to - $Edge -or $s.x -lt $cat.from + $Edge) { $s.x = $cat.x - $s.by } }
            if (-not $s.free) { $s.x = [math]::Max($cat.from + $Edge, [math]::Min($cat.to - $Edge, $s.x)) }
        } elseif ($s.do -eq 'wall') { $cat.act = $null; return (Start-Wall $true)
        } elseif ($s.do -eq 'exit') { $cat.act = $null; $n = 0; foreach ($q in @(Add-Exit $s)) { $cat.plan.Insert($n, $q); $n++ }; return $true
        } elseif ($s.do -eq 'leap') { $cat.act = $null; $all = @(Get-Here | Where-Object { $_.Window -ne $cat.on }); if ($all.Count) { $cat.plan.Insert(0, (New-Hop $all[$Dice.Next($all.Count)])) }; return $true
        } elseif ($s.do -in 'hop', 'fall', 'let') {      # through the air: a crouch, real gravity, a soft landing
            if ($s.do -eq 'let') {      # off a wall or the ceiling. From here on his place is where his feet will be.
                $s.was = $cat.side; $s.wall = $cat.wall; $s.edge = $cat.x; $s.up = $cat.up; $cat.turnAt = $null; if ($s.was -eq 'top') { $cat.y += $Turn } else { $cat.x -= $cat.wall * $Reach; $cat.y += $Reach }; $cat.side = ''; $cat.up = $true
            }
            $s.x0 = $cat.x; $s.y0 = $cat.y
            $to = $(if ($s.to) { $script:Rooms | Where-Object { $_.Id -eq $s.to } }); $area = Get-Area; $f = Get-Ground $area
            if ($s.leap) { $s.x1 = [math]::Max($cat.from + $Edge * 0.6, [math]::Min($cat.to - $Edge * 0.6, $s.m[0] - $s.w * 27 * $Size)); $s.y1 = $cat.y } elseif ($s.grab) { $s.edge = $s.x1; $s.x1 -= $s.grab * $Reach; $s.y1 += $Reach } elseif ($to) { $s.y1 = $to.Bottom } else {
                $s.x1 = [math]::Max($f[0] + $Edge * 0.6, [math]::Min($f[1] - $Edge * 0.6, $cat.x))
                if ($s.out) { $s.x1 = [math]::Max($f[0] + $Edge, [math]::Min($f[1] - $Edge, $cat.x + $s.out * $Body * 1.1)); $cat.x = $s.x1; $s.perch = Get-Below; $cat.x = $s.x0 } elseif ($s.do -ne 'hop') { $s.perch = Get-Below }
                if ($s.perch) { $e = Get-Ends $s.perch; $s.x1 = [math]::Max($e[0] + $Edge * 0.6, [math]::Min($e[1] - $Edge * 0.6, $s.x1)); $s.y1 = $s.perch.Top / $Scale } else { $s.y1 = $area.Bottom }
            }
            $s.high = $high = [math]::Min($s.y0, $s.y1) - $(if ($s.leap) { [math]::Max(26.0, [math]::Min(150.0, $cat.y - $s.m[1] - $Mid)) } elseif ($s.do -ne 'hop') { if ($s.out) { 14 } else { 0 } } elseif ($s.y1 -ge $s.y0) { 26 } else { 34 }); $s.v0 = -[math]::Sqrt(2 * $Pull * ($s.y0 - $high)); $s.air = [math]::Max(0.05, -$s.v0 / $Pull + [math]::Sqrt(2 * [math]::Max(0.0, $s.y1 - $high) / $Pull))
            $s.soft = $(if ($s.do -eq 'fall') { Get-Drop }); if ($s.soft) { $s.air = [math]::Max(0.3, [math]::Min($(if ($s.soft -eq 'float') { 2.6 } else { 1.9 }), 0.25 + ($s.y1 - $s.y0) / $(if ($s.soft -eq 'float') { 260 } else { 420 }))); if ($s.air -gt 0.5) { [void](Play-Sound "$(Get-Kit)-fall" 'now') } }
            $s.pre = $(if ($s.do -eq 'hop') { 0.24 } else { 0 }); $s.land = $(if ($s.grab) { 0.3 } else { 0.28 }); if ($now -lt $cat.zoomUntil) { $s.pre *= 0.55; $s.land *= 0.6 }; if ($Calm) { $s.pre = $s.land = 0; $s.air = 0.001 }
        }
    }
    $s = $cat.act; $since = ($now - $s.at).TotalSeconds
    switch ($s.do) {
        'go' {
            if (-not $s.run -and -not $cat.side -and -not $cat.treat -and (Test-Touch)) { Set-Beat 60; Set-Picture 'sit'; $s.at = $now; $s.v = 0.0; return $true }      # you are reaching for him: he waits. Not with a treat: your hand is on him because you gave it to him
            Set-Beat 16; $left = $s.x - $cat.x; if (-not $cat.side -and -not (Get-Up)) { $s.at = $now; return $true }
            if ([math]::Abs($left) -gt 1 -and -not $cat.side -and -not (Set-Facing ($left -lt 0))) { $s.at = $now; $s.v = 0.0; return $true }
            $far = [math]::Abs($left); $step = $dt * (Get-Speed $s $(if ($s.run) { $Go.runSpeed } elseif ($s.pace) { $s.pace } else { $Go.walkSpeed }) $far $dt)
            if ($far -le [math]::Max($step, 1) -or $since -gt $(if ($s.pace) { 90 } else { 30 }) -or ($s.dash -and $now -gt $cat.zoomUntil)) { if ($far -le $step + 1) { $cat.x = $s.x }; $cat.act = $null } else { $cat.x += [math]::Sign($left) * $step; Step-Paces $(if ($cat.side) { 'ceil' } elseif ($s.run) { 'run' } else { 'walk' }) $step }
            Move-Windows
        }
        'climb' {      # up a wall, or backing down it. On a window he waits when you reach for him.
            Set-Beat 16; if ($cat.side -ne 'wall') { $cat.act = $null; return $true }
            if ($cat.win -and -not $s.fast -and -not $cat.treat -and (Test-Touch)) { Set-Picture 'cling'; $s.at = $now; $s.v = 0.0; return $true }
            $left = $s.y - $cat.y; $far = [math]::Abs($left); $step = $dt * (Get-Speed $s ($Go.climbSpeed * $(if ($now -lt $cat.zoomUntil) { 3.5 } elseif ($s.fast) { 3 } else { 1 })) $far $dt)
            if ($far -le [math]::Max($step, 1) -or $since -gt 40) { $cat.y = $s.y; $cat.act = $null } else { $cat.y += [math]::Sign($left) * $step; Step-Paces 'climb' (-[math]::Sign($left) * $step) }
            Move-Windows
        }
        'bend' {      # round a corner: floor to wall (mount), wall to ceiling (over), a window's side to its top (pull). Backwards for the way down.
            Set-Beat 16; $w = $s.wall
            if (-not $s.on) {
                if (-not $cat.side) { if (-not (Get-Up) -or -not (Set-Facing ($w -lt 0))) { $s.at = $now; return $true } }
                $s.on = $true; $s.at = $now; $since = 0; $cat.wall = $w; $cat.x = $s.x; $cat.y = $s.y; if (-not $cat.side) { $cat.side = 'wall' }
                $s.a, $s.b = switch ($s.pose) { 'mount' { @((-$w * $Reach), (-$Mid)), @((-$w * $Mid), (-$Reach)) } 'over' { @((-$w * $Mid), $Reach), @((-$w * $Reach), $Mid) } default { @((-$w * $Mid), $Reach), @(($w * $Reach), (-$Mid)) } }; if ($s.back) { $s.a, $s.b = $s.b, $s.a }
            }
            $p = [math]::Min(1.0, $since * 1000 / ($Cycle[$s.pose] * $(if ($now -lt $cat.zoomUntil) { 0.6 } else { 1 }))); $e = $p * $p * (3 - 2 * $p); Set-Lean ($s.a[0] + ($s.b[0] - $s.a[0]) * $e) ($s.a[1] + ($s.b[1] - $s.a[1]) * $e)
            Set-Picture $s.pose $false $false $(if ($s.back) { 1 - $p } else { $p })
            if ($p -ge 1) {      # his middle is where it should be: now say what he is on
                $mx = $cat.x + $cat.lx; $my = $cat.y + $cat.ly; $cat.act = $null; $cat.up = $true
                if ($s.pose -eq 'over') { $cat.side = 'top'; $cat.flip = -not $cat.flip; Set-Lean 0 $Mid; $pose = 'hang' } elseif (($s.pose -eq 'mount') -eq [bool]$s.back) { $cat.side = ''; Set-Lean 0 (-$Mid); $pose = 'walk'; if ($s.through) { $cat.plan.Insert(0, @{ do = 'go'; x = $s.x - $w * $Rim; free = $true }) } } else { $cat.side = 'wall'; Set-Lean (-$w * $Mid) 0; $pose = 'climb'; $cat.paces = 0 }
                $cat.x = $mx - $cat.lx; $cat.y = $my - $cat.ly; Set-Picture $pose $false $false 0
            }
            Move-Windows
        }
        { $_ -in 'hop', 'fall', 'let' } {
            Set-Beat 16; if ($s.do -eq 'hop' -and -not $s.go) { if (-not (Get-Up) -or ([math]::Abs($s.x1 - $s.x0) -gt 4 -and -not (Set-Facing ($s.x1 -lt $s.x0)))) { $s.at = $now; return $true }; $s.go = $true; $s.at = $now; $since = 0 }
            $a = $since - $s.pre
            if ($a -lt 0) { Set-Picture 'jump' $false $false (0.3 * $since / $s.pre); return $true }
            if ($a -lt $s.air) {
                if ($s.do -eq 'hop' -and -not $s.off) { $s.off = $true; [void](Play-Sound "$(Get-Kit)-jump" 'soft') }
                $cat.x = $s.x0 + ($s.x1 - $s.x0) * $a / $s.air; $cat.y = $s.y0 + $s.v0 * $a + $Pull / 2 * $a * $a; $speed = $s.v0 + $Pull * $a; $q = $a * 1000 / $Cycle.drop
                if ($s.soft) { $p = $a / $s.air; $e = $(if ($s.soft -eq 'float') { 1.35 * $p - 0.35 * $p * $p } else { $p * $p * (3 - 2 * $p) }); $cat.y = $s.y0 + ($s.y1 - $s.y0) * $e; if ($s.soft -eq 'float') { $cat.x += [math]::Sin($a * 3.2) * 5 * $Size * 4 * $p * (1 - $p) } } Set-Lean 0 (-$Mid)
                if ($s.do -eq 'fall') { Set-Picture 'fall' }
                elseif ($s.was -eq 'top' -and $q -lt 1) { Set-Lean 0 (($Mid - $Turn) * (1 - $q) - $Mid * $q); Set-Picture 'drop' $false $false $q }      # he turns over
                elseif ($s.was -eq 'wall' -and $q -lt 0.6) { $q /= 0.6; $cat.x = $s.edge; Set-Lean (-$s.wall * ($Mid + ($Reach - $Mid) * $q)) (-$Reach + ($Reach - $Mid) * $q); Set-Picture 'mount' $false $false (1 - $q) }      # he pushes off
                else { Set-Picture 'jump' $false $false (0.5 + 0.199 * [math]::Max(-1.0, [math]::Min(1.0, $speed / 800))) }
                Move-Windows; return $true
            }
            if (-not $s.down) {      # there. Unless the window has gone from under him.
                $s.down = $true; $cat.up = $true; $cat.x = $s.x1; $cat.y = $s.y1; $w = $(if ($s.perch) { [Desk]::TopOf($s.perch.Window) })
                if ($s.perch -and (-not $w -or [math]::Abs($w[1] - $s.perch.Top) -gt 40 * $Scale)) { $cat.on = [IntPtr]::Zero; $cat.win = $null; $cat.act = $null; $cat.plan.Clear(); [void]$cat.plan.Add(@{ do = 'fall' }); return $true }
                if ($s.soft) { [void](Play-Sound "$(Get-Kit)-land" 'now') } elseif ($s.y1 - [math]::Min($s.y0, $s.high) -gt 220) { if (-not (Play-Sound "$(Get-Kit)-land")) { [void](Play-Sound 'thud') } }
                if ($s.grab) { $cat.on = $s.perch.Window; $cat.win = $w; $cat.from = $s.perch.Left / $Scale; $cat.to = $s.perch.Right / $Scale; $cat.side = 'wall'; $cat.wall = $s.grab; $cat.x = $s.edge } elseif (-not $s.leap) { Stand-On $s.perch }
            }
            $l = [math]::Min(1.0, ($a - $s.air) / [math]::Max(0.001, $s.land))
            if ($s.grab) { Set-Lean (-$s.grab * ($Reach + ($Mid - $Reach) * $l)) (-$Mid + ($Mid - $Reach) * $l); Set-Picture 'mount' $false $false (0.4 + 0.6 * $l) } else { Set-Picture 'jump' $false $false (0.7 + 0.3 * $l) }
            if ($l -ge 1) { $cat.act = $null; if ($s.grab) { $cat.y -= $Reach; Set-Lean (-$s.grab * $Mid) 0; $cat.paces = 0; Set-Picture 'climb' $false $false 0 } }
            Move-Windows
        }
        'pose' { Set-Beat (Get-Pace $s.pose); if ($s.show) { $s.show = $false; [void](Play-Sound (Get-ShowSound) 'now') }; if ($s.pose -eq 'lick' -and (-not (Get-Up) -or -not (Set-Facing $false))) { $s.at = $now; return $true }; if ($null -ne $s.left -and -not (Set-Facing $s.left)) { $s.at = $now; return $true }; Set-Picture $s.pose ([bool]$s.shut) $false $(if ($s.once) { $since / $s.s } else { -1 }); if ($s.pose -eq 'lick') { if (Test-Touch) { Stop-Plan 3; Set-Picture 'sit'; return $true } }; if ($since -ge $s.s) { $cat.act = $null; Set-Through $false } }
        'meow' { if (-not $s.on) { if ($cat.up) { Set-Picture 'sit'; $s.at = $now; return $true }; $s.on = $true; $s.at = $now; $since = 0; $s.s = [math]::Max(0.5, (Play-Sound 'meow')) }; Set-Beat 60; Set-Picture 'sit' $false ($since -lt $s.s * 0.85); if ($since -ge $s.s + 0.2) { $cat.act = $null } }
        'stalk' {      # low on his front paws, his back end wiggling. Move the cursor away and he lets it be.
            if (-not (Get-Up) -or -not (Set-Facing $s.left)) { $s.at = $now; return $true }; if (-not $s.on) { $s.on = $true; [void](Play-Sound 'chirp') }
            if ([math]::Abs($cat.mouse[0] - $s.m[0]) + [math]::Abs($cat.mouse[1] - $s.m[1]) -gt 50) { Stop-Plan 2; return $true }
            Set-Beat 33; Set-Picture 'stalk' $false $false ([math]::Min(0.999, $since * 1000 / $Cycle.stalk)); if ($since * 1000 -ge $Cycle.stalk) { $cat.act = $null } }
        'eat' {      # bite by bite, from the side he stands on
            if (-not (Get-Up) -or -not (Set-Facing $s.left)) { $s.at = $now; return $true }; if (-not $cat.treat) { $cat.act = $null; return $true }
            if (-not $s.on) { $s.on = $true; $cat.treat.is = 'eaten'; $s.next = 0.0 }; if ($since -ge $s.next) { $s.next += 1.3; [void](Play-Sound 'crunch') }
            $n = $FishRows[0].Length + 2; $gone = [math]::Floor($n * [math]::Min(1.0, $since / $s.s)); $FishArt.Clip = New-Object System.Windows.Media.RectangleGeometry (New-Object System.Windows.Rect $(if ($s.left) { 0 } else { $gone }), 0, ($n - $gone), 40)
            Set-Beat 33; Set-Picture 'eat'; if ($since -ge $s.s) { Remove-Treat; $cat.act = $null } }
        'purr' { if ($cat.up) { Set-Picture 'sit'; $s.at = $now; return $true }; if ($s.pet -and ($now - $cat.petAt).TotalSeconds -lt 1.4) { $s.s = $since + 0.8 }; if ($since -ge $s.next) { $s.next = $since + [math]::Max(1.0, (Play-Sound 'purr') - 0.4) }; Set-Beat (Get-Pace 'purr'); Set-Picture 'purr'; if ($since -ge $s.s) { $cat.act = $null; $cat.until = $now.AddSeconds(6) } }
        'sound' { [void](Play-Sound $s.sound); $cat.act = $null }
        'dress' { Set-Beat 16; if ($s.opening) { return $true }      # a window that opens lets the clock tick in between
            if (-not $s.clip) { Set-Picture 'sit'; if (-not $cat.up -and $cat.load.wait.IsCompleted) { try { Start-Film $s } catch { $cat.dressing = $null; $cat.act = $null; Show-NoCostume $_.Exception.Message; $filmWin.Hide(); Set-Through $false } }; return $true }
            $f = [int][math]::Floor($since * $s.clip.fps); if ($f -ge $s.clip.cover -and -not $s.gone) { $s.gone = $f; $ui.Picture.Visibility = 'Hidden' } elseif ($s.gone -and -not $s.worn -and $f -ge $s.gone + 3) { Switch-Wear $s }; if ($f -lt $s.clip.frames) { Show-Film $s $f } else { Stop-Costume $true; [void](Play-Sound 'meow') } }
        'stay' {      # beside your cursor. He looks at it, bats when it moves close by, and curls up when it rests for long.
            $quiet = ($now - $cat.mouseAt).TotalSeconds; $off = $cat.mouse[0] - $cat.x
            if ($cat.side -eq 'wall') { Set-Beat (Get-Pace 'cling'); Set-Picture 'cling' } elseif ($cat.side) { Set-Beat (Get-Pace 'hang'); Set-Picture 'hang' }
            elseif ($quiet -gt 25 -and $Does.nap) { Set-Beat (Get-Pace 'nap'); Set-Picture 'nap' }
            elseif (-not (Test-Touch) -and [math]::Abs($off) -gt 12 -and -not (Set-Facing ($off -lt 0))) { }
            elseif ($quiet -lt 0.7 -and $Does.play -and -not (Test-Touch) -and (Test-Near 0.7)) { Set-Beat 33; Set-Picture 'play' }
            else { Set-Beat ([math]::Min(100, (Get-Pace 'sit'))); Set-Picture 'sit' ($Does.blink -and ([DateTime]::UtcNow.Ticks / 10000) % ($Go.blinkEvery * 1000) -lt 200) }
        }
        'corner' {      # batting at the corner. Brush past him fast, or knock the window, and he may slip.
            Set-Beat 33; if ($cat.flip -eq [bool]$s.right -and -not (Set-Facing (-not $s.right))) { return $true }; Set-Picture $(if ($since % 3 -lt 2.2) { 'play' } else { 'sit' })
            if (-not $s.poked -and $cat.mouseSpeed -gt 1100 -and (Test-Touch)) { $s.poked = $true; if ($Does.fall -and (Test-Luck $Go.fallChance)) { Start-Slip; return $true } }
            if ($since -ge $s.s) { $cat.act = $null; $cat.corner = $false }
        }
        'play' {      # after the cursor, along his own ledge, until his paw reaches it. Under the cursor he holds still, so a tap always lands.
            Set-Beat 16; $off = $cat.mouse[0] - $cat.x; $paw = 27 * $Size
            if (Test-Touch) { $s.v = 0.0; Set-Picture 'sit' }
            elseif (($off -lt 0) -ne $cat.flip -and -not (Set-Facing ($off -lt 0))) { $s.v = 0.0 }
            elseif ([math]::Abs($off) -gt $paw + 8) {
                $to = [math]::Max($cat.from + $Edge, [math]::Min($cat.to - $Edge, $cat.x + [math]::Sign($off) * [math]::Min($dt * (Get-Speed $s ($Go.runSpeed * 0.5) ([math]::Abs($off) - $paw) $dt), [math]::Abs($off) - $paw)))
                if ([math]::Abs($to - $cat.x) -gt 0.2) { if (Get-Up) { $step = [math]::Abs($to - $cat.x); $cat.x = $to; Step-Paces 'run' $step; Move-Windows } } else { $s.v = 0.0; Set-Picture 'play' }
            } else { $s.v = 0.0; Set-Picture 'play' }
            if ($since -ge $Go.playFor -or ($now - $cat.mouseAt).TotalSeconds -gt 2 -or -not $cat.watch) { $cat.act = $null; $cat.playAfter = $now.AddSeconds($(if ($cat.game) { 0.3 } else { $Go.playPause })) }
        }
    }
    $true
}
function Test-Touch { $wide = $(if ($cat.side) { 0.5 } else { 0.42 }); [math]::Abs($cat.mouse[0] - $cat.x - $cat.lx) -lt $Body * $wide -and [math]::Abs($cat.mouse[1] - $cat.y - $cat.ly) -lt $Tall / 2 + 8 }
function Test-Near([double]$by = 1) { [math]::Sqrt([math]::Pow($cat.mouse[0] - $cat.x - $cat.lx, 2) + [math]::Pow($cat.mouse[1] - $cat.y - $cat.ly, 2)) -lt $Go.playReach * $by }

function Step-Watch([datetime]$now) {      # your cursor comes close and he sees it: his eyes follow it, and he may play with it. Too far away for too long and he lets it go.
    if (Test-Near) { $cat.watch = $true; $cat.farAt = $null } elseif ($cat.watch) { if (Test-Near 1.6) { $cat.farAt = $null } elseif (-not $cat.farAt) { $cat.farAt = $now } elseif (($now - $cat.farAt).TotalSeconds -ge $(if ($Go.loseAfter) { $Go.loseAfter } else { 3 })) { $cat.watch = $false; $cat.farAt = $null } }
    $b = $(if ($cat.game -and $cat.game.ball.is -notin 'lies', 'in') { $cat.game.ball }); $cat.look = @(0, 0); if ($Calm -or $cat.mood -ne 'idle' -or $Does.gaze -eq $false -or -not ($b -or $cat.watch)) { return }
    $dx = $(if ($b) { $b.x } else { $cat.mouse[0] }) - $cat.x - $cat.lx; $dy = $(if ($b) { $b.y } else { $cat.mouse[1] }) - ($cat.y - 34 * $Size); $far = [math]::Sqrt($dx * $dx + $dy * $dy); if ($far -lt 9 * $Size) { return }
    $cat.look = @($dx, $dy | ForEach-Object { if ([math]::Abs($_) -gt 0.38 * $far) { [math]::Sign($_) } else { 0 } })
}
function Step-Away([datetime]$now) {      # you left: he sleeps until you are really back. A key press, or a mouse that keeps moving; one short nudge doesn't wake him.
    $idle = [Desk]::Idle(); if ($idle -lt 0.6 -and $cat.mouse[0] -eq $cat.was[0] -and $cat.mouse[1] -eq $cat.was[1]) { $cat.keyAt = $now; $cat.typed++ } else { $cat.typed = 0 }; $cat.was = $cat.mouse      # input, and the mouse is where it was: a key
    if (-not $cat.away) {
        if ($Does.napAway -eq $false -or -not $Does.nap -or $Calm -or $idle -lt $Go.awayAfter -or $Go.awayAfter -le 0 -or $cat.open -or $cat.treat -or (Test-Busy)) { return }
        Stop-Game; $cat.away = $true; $cat.awake = 0; Stop-Plan 1; $cat.nap = $true; return
    }
    if ($idle -lt 0.7) { $cat.awake += 0.6 } elseif ($idle -gt 6) { $cat.awake = 0 }
    if ($cat.awake -lt 4 -and $cat.typed -lt 2) { if (-not $cat.nap -and -not $cat.act -and -not $cat.plan.Count) { $cat.nap = $true }; return }
    $cat.away = $false; Set-Plan @(@{ do = 'pose'; pose = 'stretch'; s = $D.pose.stretch.ms / 1000; once = $true }, @{ do = 'meow' })
}
function Step-Pet([datetime]$now) {      # you stroke him: the cursor goes back and forth over him, no button pressed. He shuts his eyes and purrs for as long as you go on.
    $x = $cat.mouse[0]; $on = (Test-Touch) -and [System.Windows.Forms.Control]::MouseButtons -eq 'None'; if (-not $on) { if (($now - $cat.petAt).TotalSeconds -gt 0.8) { $cat.strokes = 0; $cat.strokeX = $x; $cat.strokeW = 0 }; return }
    $by = $x - $cat.strokeX; if ($by * $cat.strokeW -gt 0) { $cat.strokeX = $x } elseif ([math]::Abs($by) -gt 12) { $cat.strokes++; $cat.strokeW = [math]::Sign($by); $cat.strokeX = $x; $cat.petAt = $now }
    if (($now - $cat.petAt).TotalSeconds -gt 1.2) { $cat.strokes = 0; return }
    if ($cat.strokes -ge 3) { $cat.playAfter = $cat.pounceAt = $now.AddSeconds($(if ($cat.game) { 1.5 } else { 8 })); if ($cat.act.do -ne 'purr' -and $Built.at.purr -and -not $cat.side -and -not $cat.treat -and -not (Test-Busy)) { Set-Plan @(@{ do = 'purr'; s = 0.6; pet = $true }) } }
}
function Test-Pounce([datetime]$now) {      # your cursor lies still near him, on his level or a little over it, and you are not typing
    if ($Does.pounce -eq $false -or -not $Built.at.stalk -or $Calm -or $cat.still -or $cat.nap -or $cat.side -or $now -lt $cat.pounceAt -or ($now - $cat.keyAt).TotalSeconds -lt 12) { return $false }
    $quiet = ($now - $cat.mouseAt).TotalSeconds; $dx = [math]::Abs($cat.mouse[0] - $cat.x); $up = $cat.y - $cat.mouse[1]
    $quiet -gt 2.5 -and $quiet -lt 25 -and $dx -gt $Body -and $dx -lt $Go.playReach * 1.6 -and $up -gt -4 -and $up -lt 190 -and $cat.mouse[0] -gt $cat.from + $Edge -and $cat.mouse[0] -lt $cat.to - $Edge
}
function Start-Pounce { $m = @($cat.mouse); $cat.pounceAt = (Get-Now).AddSeconds($Go.pounceEvery * (0.6 + 0.8 * $Dice.NextDouble())); $far = [math]::Abs($m[0] - $cat.x); $w = $(if ($m[0] -gt $cat.x) { 1 } else { -1 })
    $steps = @(); if ($far -gt 170) { $steps += @{ do = 'go'; x = $m[0] - $w * 150; free = $true; pace = 1.6 * $Go.walkSpeed } }
    Set-Plan ($steps + @(@{ do = 'stalk'; m = $m; left = $w -lt 0 }, @{ do = 'hop'; leap = $true; m = $m; w = $w }, @{ do = 'pose'; pose = 'play'; s = 1.6 })) }

# ---- the treat: a fish you drag to him. Let go of it anywhere and he comes and gets it.
$FishRows = @($D.icon.fish); if ($FishRows.Count -and $Built.at.eat) {
    $fw = $FishRows[0].Length; $fh = $FishRows.Count
    $fishMask = @('.' * ($fw + 2)) + @($FishRows | ForEach-Object { ".$_." }) + @('.' * ($fw + 2)); $rows = @(for ($y = 0; $y -lt $fishMask.Count; $y++) { -join $(for ($x = 0; $x -lt $fw + 2; $x++) { if ($fishMask[$y][$x] -eq '#') { if ($y -lt ($fishMask.Count - 1) / 2) { '#' } else { 'w' } } elseif (($x -and $fishMask[$y][$x - 1] -eq '#') -or ($x -le $fw -and $fishMask[$y][$x + 1] -eq '#') -or ($y -and $fishMask[$y - 1][$x] -eq '#') -or ($y -lt $fishMask.Count - 1 -and $fishMask[$y + 1][$x] -eq '#')) { 'B' } else { '.' } }) })
    [xml]$xaml = '<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="A treat" WindowStyle="None" AllowsTransparency="True" Background="Transparent" Topmost="True" SizeToContent="WidthAndHeight" ShowInTaskbar="False" ShowActivated="False" ResizeMode="NoResize" UseLayoutRounding="True"><Button x:Name="Fish" Cursor="Hand" AutomationProperties.Name="A treat. Drag it to him"><Button.Template><ControlTemplate TargetType="Button"><ContentPresenter/></ControlTemplate></Button.Template><Grid x:Name="Box" Background="#01FFFFFF" RenderOptions.EdgeMode="Aliased">' + ($scaled -f ($fw + 2), $fishMask.Count, 1, (New-Pixels $rows @{ B = $D.color.border; '#' = $(if ($D.color.fish) { $D.color.fish } else { '#6FB7E8' }); w = $D.color.cloud })).Replace('<Canvas Width', '<Canvas x:Name="Art" Width').Replace('VerticalAlignment="Center"', 'VerticalAlignment="Bottom"') + '</Grid></Button></Window>'
    $fishWin = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml)); $FishArt = $fishWin.FindName('Art'); $FishBox = $fishWin.FindName('Box'); $FishBtn = $fishWin.FindName('Fish'); $FishHwnd = (New-Object System.Windows.Interop.WindowInteropHelper $fishWin).EnsureHandle(); [Desk]::SetKind($FishHwnd, 0x08000080)
    function Set-FishSize { $k = (Get-Whole (1.5 * $Px)) / $Scale; $FishArt.LayoutTransform = New-Object System.Windows.Media.ScaleTransform $k, $k; $FishBox.Width = [math]::Max(44.0, $FishArt.Width * $k); $FishBox.Height = [math]::Max(44.0, $FishArt.Height * $k); $fishWin.UpdateLayout() }      # big enough to pick up, and never smaller than the fish
    Set-FishSize
    $FishBtn.Add_PreviewMouseLeftButtonDown({ if ($cat.treat -and $cat.treat.is -ne 'eaten') { $cat.treat.is = 'held'; $cat.treat.at = Get-Now; $cat.treat.v = 0.0; Set-Cloud $false; if (-not (Test-Busy)) { Stop-Plan 4 } } })
    $FishBtn.Add_PreviewMouseMove({ param($s, $e) if ($e.LeftButton -eq 'Pressed' -and $cat.treat -and $cat.treat.is -eq 'held') { $p = [System.Windows.Forms.Cursor]::Position; Move-Fish ($p.X / $Scale) ($p.Y / $Scale + 14) } })
    $dropFish = { if ($cat.treat -and $cat.treat.is -eq 'held') { $cat.treat.is = 'falls'; $cat.treat.v = 0.0; $cat.treat.at = Get-Now } }; $FishBtn.Add_PreviewMouseLeftButtonUp($dropFish); $FishBtn.Add_LostMouseCapture($dropFish)
}
$HasTreat = $null -ne $fishWin
function Move-Fish([double]$x, [double]$y) { $r = Get-RoomAt $x $y; $f = $cat.treat; $f.x = [math]::Max($r.Left + $FishBox.Width / 2, [math]::Min($r.Right - $FishBox.Width / 2, $x)); $f.y = [math]::Max($r.Top + $FishBox.Height, [math]::Min($r.Bottom, $y)); [Desk]::Move($FishHwnd, [math]::Round(($f.x - [math]::Max($FishBox.Width, $fishWin.ActualWidth) / 2) * $Scale), [math]::Round(($f.y - $FishBox.Height) * $Scale)) }      # y: its underside. Windows makes every window at least 136 wide, and the fish hangs in the middle of it
function New-Treat {
    if (-not $HasTreat -or $cat.mood -ne 'idle' -or $cat.treat) { return }; $cat.away = $false; $cat.follow = $false; Stop-Game
    $x = $cat.x + $cat.lx; $r = Get-RoomAt $x ($cat.y + $cat.ly); $far = $Body / 2 + 55; $w = $(if ($x + $far + 55 -gt $r.Right) { -1 } else { 1 }); $cat.treat = @{ is = 'new'; at = Get-Now; ask = [datetime]::MinValue; v = 0.0; tries = 0; eaten = 0 }; $FishArt.Clip = $null
    if (-not (Test-Busy)) { Stop-Plan 60 }; Move-Fish ($x + $w * $far) ($cat.y + $cat.ly - 20); $fishWin.Show(); Move-Fish $cat.treat.x $cat.treat.y; Set-Cloud $true
}
function Remove-Treat { if ($cat.treat) { $cat.treat = $null; $fishWin.Hide() } }
function Get-Ledge([double]$x, [double]$y) {      # what lies under this place: a window's top edge, or the floor
    $r = Get-RoomAt $x $y; $p = Get-Perches | Where-Object { $t = $_.Top / $Scale; $t -ge $y - 6 -and $t -lt $r.Bottom - 30 -and $x -gt $_.Left / $Scale + 4 -and $x -lt $_.Right / $Scale - 4 } | Sort-Object Top | Select-Object -First 1
    @{ perch = $p; room = $r; y = $(if ($p) { $p.Top / $Scale } else { $r.Bottom }) }
}
function Set-RouteTo($p, $room, [double]$x, [double]$y) {      # the way to something that lies there: on the window p, or on the floor of that screen
    Set-Route @{ kind = $(if ($p) { 'top' } else { 'floor' }); key = $(if ($p) { "top $($p.Window) $([int]($p.Left / 40))" } else { "floor $($room.Id)" }); x = [math]::Max($(if ($p) { $p.Left / $Scale } else { $room.Left }) + $Edge, [math]::Min($(if ($p) { $p.Right / $Scale } else { $room.Right }) - $Edge, $x)); y = $y; perch = $p; room = $room; far = 0 }
    if ($cat.plan.Count) { $cat.plan.RemoveAt($cat.plan.Count - 1) }      # without the waiting at the end
}
function Step-Treat([datetime]$now, [double]$dt) {      # $true while he sits and looks at it. Otherwise he is on his way, or eating.
    $f = $cat.treat; $since = ($now - $f.at).TotalSeconds
    switch ($f.is) {
        'new' { if ($since -gt 8) { $f.is = 'falls'; $f.v = 0.0; $f.at = $now } }      # you didn't take it: he gets it himself
        'falls' {
            $l = Get-Ledge $f.x $f.y; if ([math]::Abs($f.x - $cat.x) -lt $Body * 0.8 -and $f.y -gt $cat.y - $Tall * 1.2 -and $f.y -le $cat.y + 24 -and -not $cat.side) { $l = @{ perch = $(if ($cat.win) { [pscustomobject]@{ Window = $cat.on; Left = $cat.from * $Scale; Right = $cat.to * $Scale; Top = $cat.y * $Scale } }); room = Get-Area; y = $cat.y }; $f.given = $true }      # on him: it lands at his feet
            $f.v += $Pull * $dt; $y = $f.y + $f.v * $dt; if ($y -ge $l.y -or $Calm) { $f.is = 'lies'; $f.at = $now; $f.ledge = $l; $f.tries = 0; Move-Fish $f.x $l.y; if ($cat.open) { Set-Cloud $false }; if (-not (Test-Busy)) { Stop-Plan 60 } } else { Move-Fish $f.x $y }; Set-Beat 16
        }
        'lies' {
            $p = $f.ledge.perch; if ($p) { $w = [Desk]::TopOf($p.Window); if (-not $w -or [math]::Abs($w[1] - $p.Top) -gt 2 -or $f.x -lt $w[0] / $Scale -or $f.x -gt $w[2] / $Scale) { $f.is = 'falls'; $f.at = $now; $f.v = 0.0; if (-not (Test-Busy)) { Stop-Plan 60 }; return $false } }      # its window moved or closed
            if ($since -gt 45) { Remove-Treat; Stop-Plan 4; Start-Meow; return $false }      # he can't get there
            if ($cat.act -or $cat.plan.Count) { return $false }
            $here = -not $cat.side -and [math]::Abs($cat.y - $f.y) -lt 3 -and $(if ($p) { $cat.on -eq $p.Window } else { $cat.on -eq [IntPtr]::Zero })
            if ($here) {      # he walks up until it lies under his mouth, then eats
                $w = $(if ($cat.x -gt $f.x) { -1 } else { 1 }); $reach = $Plain.built.bite * $Size; $x = $f.x - $w * $reach; if ($x -lt $cat.from + $Edge * 0.6 -or $x -gt $cat.to - $Edge * 0.6) { $w = -$w; $x = [math]::Max($cat.from + $Edge * 0.6, [math]::Min($cat.to - $Edge * 0.6, $f.x - $w * $reach)) }
                Set-Plan @(@{ do = 'go'; x = $x; free = $true; run = [math]::Abs($x - $cat.x) -gt 240; pace = 2 * $Go.walkSpeed }, @{ do = 'eat'; left = $w -lt 0; s = 2.6 }, @{ do = 'purr'; s = 5 }); return $false
            }
            if (++$f.tries -gt 6) { $f.at = $now.AddSeconds(-60); return $false }
            Set-RouteTo $p $f.ledge.room $f.x $f.y
            return $false
        }
        'held' { }      # in your hand: it goes where you go, and he watches it
        default { if ($cat.act.do -ne 'eat') { Remove-Treat }; return $false }
    }
    if ($f.is -eq 'lies' -or $cat.act -or $cat.plan.Count) { return $false }; if ($cat.side) { [void]$cat.plan.Add(@{ do = 'let' }); return $false }
    if ($f.is -ne 'falls') { Set-Beat 33 }; $off = $f.x - $cat.x; if ([math]::Abs($off) -gt 14 -and -not (Set-Facing ($off -lt 0))) { return $true }
    Set-Picture 'sit' $false ($f.is -eq 'held' -and $since % 2.4 -lt 0.4); if ($f.is -eq 'held' -and $now -ge $f.ask) { $f.ask = $now.AddSeconds(4); [void](Play-Sound 'meow') }; $true      # he asks for it
}
# ---- play mode: a slingshot comes up from the bottom of the screen, with a ball. On the slingshot: he gets ready. Shot: he races after it and leaps. Only dropped: he stalks it.
# ponytail: one ball, one slingshot, on the floor of the screen he is on when you start.
$HasGame = [bool]($D.toy.ball -and $D.toy.sling -and $D.state.playing -and $Built.at.stalk -and -not $Calm)
if ($HasGame) {
    function Get-Mix([string]$a, [string]$b, [double]$p) { '#' + -join (1, 3, 5 | ForEach-Object { $x = [Convert]::ToInt32($a.Substring($_, 2), 16); ([int]($x + ([Convert]::ToInt32($b.Substring($_, 2), 16) - $x) * $p)).ToString('X2') }) }
    $c = $D.color; $ink = @{ B = $c.border; R = $c.ball; D = (Get-Mix $c.ball $c.border 0.28); W = $c.cloud; T = $c.wood; S = (Get-Mix $c.wood $c.border 0.32) }      # the same table is in norton.html
    $open = '<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="{0}" WindowStyle="None" AllowsTransparency="True" Background="Transparent" Topmost="True" SizeToContent="WidthAndHeight" ShowInTaskbar="False" ShowActivated="False" ResizeMode="NoResize">'
    [xml]$xaml = ($open -f 'A slingshot') + "<Canvas x:Name=`"Art`" RenderOptions.EdgeMode=`"Aliased`" Width=`"133`" Height=`"106`" ClipToBounds=`"True`" HorizontalAlignment=`"Left`"><Canvas><Canvas.RenderTransform><TranslateTransform x:Name=`"Rise`" Y=`"48`"/></Canvas.RenderTransform><Canvas Canvas.Left=`"54`" Canvas.Top=`"60`">$(New-Pixels @($D.toy.sling) $ink)</Canvas><Path x:Name=`"Rim`" Fill=`"$($c.border)`"/><Path x:Name=`"Band`" Fill=`"$($c.ball)`"/></Canvas></Canvas></Window>"
    $slingWin = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml)); $SlingRise = $slingWin.FindName('Rise'); $SlingRim = $slingWin.FindName('Rim'); $SlingBand = $slingWin.FindName('Band'); $SlingHwnd = (New-Object System.Windows.Interop.WindowInteropHelper $slingWin).EnsureHandle(); [Desk]::SetKind($SlingHwnd, 0x080000A0)      # clicks fall through it: only the ball can be grabbed
    [xml]$xaml = ($open -f 'A ball') + "<Button x:Name=`"Ball`" Cursor=`"Hand`" AutomationProperties.Name=`"A ball. Drag it into the slingshot, pull and let go`"><Button.Template><ControlTemplate TargetType=`"Button`"><ContentPresenter/></ControlTemplate></Button.Template><Grid x:Name=`"Box`" Background=`"#01FFFFFF`" RenderOptions.EdgeMode=`"Aliased`"><Canvas x:Name=`"Art`" Width=`"15`" Height=`"15`" HorizontalAlignment=`"Center`" VerticalAlignment=`"Center`"><Canvas Width=`"15`" Height=`"15`"><Canvas.RenderTransform><RotateTransform x:Name=`"Spin`" CenterX=`"7.5`" CenterY=`"7.5`"/></Canvas.RenderTransform>$(New-Pixels @($D.toy.ball) $ink)</Canvas></Canvas></Grid></Button></Window>"
    $ballWin = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml)); $BallSpin = $ballWin.FindName('Spin'); $BallBtn = $ballWin.FindName('Ball'); $h = New-Object System.Windows.Interop.WindowInteropHelper $ballWin; $h.Owner = $SlingHwnd; $BallHwnd = $h.EnsureHandle(); [Desk]::SetKind($BallHwnd, 0x08000080)      # owned by the slingshot's window, so the ball is always in front of it
    function Set-ToySize {      # as big as he is. From Set-Sizes, when you pick another size
        $script:BallR = 7 * $Size; $script:Pouch = 40 * $Size; $script:PullMax = 52 * $Size; $script:BallBox = [math]::Max(44.0, 20 * $Size)      # the ball's radius, how high the slingshot holds it, how far it stretches, and how much of its window you can grab
        foreach ($w in $slingWin, $ballWin) { $w.FindName('Art').LayoutTransform = New-Object System.Windows.Media.ScaleTransform $Size, $Size }; $box = $ballWin.FindName('Box'); $box.Width = $box.Height = $BallBox; $slingWin.UpdateLayout(); $ballWin.UpdateLayout()
    }
    Set-ToySize
    $BallBtn.Add_PreviewMouseLeftButtonDown({ Grab-Ball }); $BallBtn.Add_PreviewMouseMove({ param($s, $e) if ($e.LeftButton -eq 'Pressed') { $m = Get-Mouse; Drag-Ball $m[0] $m[1] } })
    $BallBtn.Add_PreviewMouseLeftButtonUp({ Drop-Ball }); $BallBtn.Add_LostMouseCapture({ Drop-Ball })
}
function Move-Ball([double]$x, [double]$y) { $b = $cat.game.ball; $b.x = $x; $b.y = $y; [Desk]::Move($BallHwnd, [math]::Round(($x - [math]::Max($BallBox, $ballWin.ActualWidth) / 2) * $Scale), [math]::Round(($y - $BallBox / 2) * $Scale)) }      # x, y: its middle
function Move-Sling { $g = $cat.game; [Desk]::Move($SlingHwnd, [math]::Round(($g.x - 66.5 * $Size) * $Scale), [math]::Round(($g.floor - 106 * $Size) * $Scale)) }
function Set-Band([double]$x, [double]$y) {      # the rubber band, from both arms to here: x to the right of the slingshot, y over the floor, both in his own pixels. Drawn as pixels, like everything else.
    $key = "$([int]$x) $([int]$y)"; if ($key -eq $cat.game.bandAt) { return }; $cat.game.bandAt = $key; $rim = New-Object Text.StringBuilder 'F1 '; $band = New-Object Text.StringBuilder
    foreach ($w in -1, 1) { $x0 = 66 + $w * 9; $y0 = 64; $dx = [math]::Round(66 + $x) - $x0; $dy = [math]::Round(106 - $y) - $y0; $n = [math]::Max(1, [math]::Max([math]::Abs($dx), [math]::Abs($dy)))
        for ($i = 0; $i -le $n; $i++) { $px = [math]::Round($x0 + $dx * $i / $n); $py = [math]::Round($y0 + $dy * $i / $n); [void]$rim.Append("M$($px - 1) $($py - 1)h3v4h-3z"); [void]$band.Append("M$px ${py}h1v2h-1z") } }
    $SlingRim.Data = [System.Windows.Media.Geometry]::Parse("$rim"); $SlingBand.Data = [System.Windows.Media.Geometry]::Parse("F1 $band")
}
function Start-Game {
    if (-not $HasGame -or $cat.mood -ne 'idle' -or -not $catWin.IsVisible) { return }; if ($cat.game) { if (-not $cat.game.over) { return }; Stop-Game $true }
    $r = Get-Area; if ($r.Full) { return }; Remove-Treat; $cat.away = $cat.follow = $cat.still = $false; $cat.tour = $null; if (-not (Test-Busy)) { Stop-Plan 4 }
    $x = $cat.x + $cat.lx; $w = $(if ($x -gt ($r.Left + $r.Right) / 2) { -1 } else { 1 }); $now = Get-Now; $side = 67 * $Size
    $cat.game = @{ x = [math]::Max($r.Left + $side, [math]::Min($r.Right - $side, $x + $w * 125 * $Size)); floor = $r.Bottom; room = $r.Id; rise = 0.0; over = $false; fast = $true; touched = $now; shotAt = $now.AddSeconds(-9); bandAt = ''; toss = $w; ready = $null; bat = $null; knocked = $false; v = 0.0; leapAt = $now; route = ''; tries = 0; perches = @(); perchAt = $now
        ball = @{ is = 'in'; x = 0.0; y = 0.0; vx = 0.0; vy = 0.0; on = $null; shot = $false; hits = 99; turn = 0.0 } }      # ball.is: in (not out yet), held, loaded (on the slingshot), flies, lies. on: what it rolls on. hits: how often he has tapped it; at 4 he has had enough until you touch it again
    $SlingRise.Y = 48; Move-Sling; $slingWin.Show(); Move-Sling; Set-Band 0 37; $cat.playAfter = $now; Set-Cloud $true; $cat.closeAt = $now.AddSeconds(5)
}
function Stop-Game([bool]$atOnce = $false) {      # the ball goes and the slingshot sinks back. At once: a call, a film, or he is hidden.
    $g = $cat.game; if (-not $g) { return }; $ballWin.Hide(); if ($atOnce) { $slingWin.Hide(); $cat.game = $null } elseif (-not $g.over) { $g.over = $true; $g.ball.is = 'in'; Set-Band 0 37 }; if ($cat.open) { Update-Cloud }
}
function Grab-Ball { $g = $cat.game; if (-not $g -or $g.over) { return }; $b = $g.ball; $b.is = 'held'; $b.on = $null; $b.vx = $b.vy = 0.0; $b.shot = $false; $g.touched = Get-Now; $g.bat = $null; $g.route = ''; if ($cat.open) { Set-Cloud $false } }
function Drag-Ball([double]$x, [double]$y) {      # in your hand. Near the slingshot it snaps into the band, and from there you pull. Far beyond the band it comes out again.
    $g = $cat.game; if (-not $g -or $g.ball.is -notin 'held', 'loaded') { return }; $b = $g.ball; $dx = $x - $g.x; $dy = $y - ($g.floor - $Pouch); $far = [math]::Sqrt($dx * $dx + $dy * $dy); $g.touched = Get-Now
    if ($b.is -eq 'held' -and $far -lt 18 * $Size) { $b.is = 'loaded' } elseif ($b.is -eq 'loaded' -and $far -gt 2.4 * $PullMax) { $b.is = 'held'; $g.shotAt = Get-Now; $b.vx = $b.vy = 0.0 }
    $r = Get-RoomAt $x $y; if ($b.is -eq 'loaded') { $k = [math]::Min(1.0, $PullMax / [math]::Max(1.0, $far)); $x = $g.x + $dx * $k; $y = [math]::Min($g.floor - $BallR, $g.floor - $Pouch + $dy * $k); Set-Band (($x - $g.x) / $Size) (($g.floor - $y) / $Size) } else { Set-Band 0 37 }
    Move-Ball ([math]::Max($r.Left + $BallR, [math]::Min($r.Right - $BallR, $x))) ([math]::Max($r.Top + $BallR, [math]::Min($r.Bottom - $BallR, $y)))
}
function Drop-Ball {      # you let go. Pulled back: it flies the other way. Not pulled, or not on the slingshot at all: it just falls. Runs twice for one release, so the first one changes what it is.
    $g = $cat.game; if (-not $g -or $g.ball.is -notin 'held', 'loaded') { return }; $b = $g.ball; $now = Get-Now; $dx = $g.x - $b.x; $dy = $g.floor - $Pouch - $b.y; $far = [math]::Sqrt($dx * $dx + $dy * $dy)
    $b.shot = $b.is -eq 'loaded' -and $far -gt 10 * $Size; $b.is = 'flies'; $b.on = $null; $b.hits = 0; $b.landed = $false; $b.vx = $b.vy = 0.0; $g.touched = $now; $g.v = 0.0; $g.tries = 0; $g.route = ''; $g.fast = $true
    if ($b.shot) { $k = 1900 / $PullMax; $b.vx = $dx * $k; $b.vy = $dy * $k; $g.shotAt = $now; $g.from = @(($dx / $Size), ($dy / $Size)) }
}
function Step-Toys([datetime]$now, [double]$dt, [bool]$slow) {      # the slingshot and the ball by themselves: rising, flying, bouncing, rolling
    $g = $cat.game; $b = $g.ball; $to = [int](-not $g.over); $still = $g.rise -eq $to
    if (-not $still) { $g.rise = [math]::Max(0.0, [math]::Min(1.0, $g.rise + (2 * $to - 1) * $dt / 0.4)); $SlingRise.Y = [math]::Round(48 * [math]::Pow(1 - $g.rise, 3)) } elseif ($g.over) { Stop-Game $true; return }
    elseif ($b.is -eq 'in') { $b.is = 'flies'; $b.vx = $g.toss * 110.0; $b.vy = -420.0; Move-Ball $g.x ($g.floor - $Pouch); $ballWin.Show(); Move-Ball $b.x $b.y }      # the slingshot is up: out hops the ball
    if ($slow) { $r = $script:Rooms | Where-Object { $_.Id -eq $g.room }; if (-not $r -or $r.Full) { Stop-Game $true; return }; if ($r.Bottom -ne $g.floor) { $g.floor = $r.Bottom; Move-Sling }; if (-not $g.over -and -not $cat.watch -and $b.is -in 'lies', 'flies' -and ($now - $g.touched).TotalSeconds -gt $(if ($Go.ballAway) { $Go.ballAway } else { 90 })) { Stop-Game; return } }
    $t = ($now - $g.shotAt).TotalSeconds; if ($b.is -ne 'loaded') { if ($t -lt 0.6 -and $g.from) { $k = 0.5 * [math]::Exp(-7 * $t) * [math]::Cos(38 * $t); Set-Band (-$g.from[0] * $k) (38 + $g.from[1] * $k) } else { Set-Band 0 37 } }      # the band snaps back and shakes
    $g.fast = -not $still -or $b.is -in 'flies', 'loaded' -or $t -lt 0.6
    if ($b.is -eq 'lies') { if ($slow) { $w = $(if ($b.on.perch) { [Desk]::TopOf($b.on.perch.Window) } else { @(0, ((Get-RoomAt $b.x $b.y).Bottom * $Scale)) }); if (-not $w -or [math]::Abs($w[1] / $Scale - $b.on.y) -gt 2) { $b.is = 'flies'; $b.on = $null } }; return }      # its window moved or closed
    if ($b.is -ne 'flies') { return }
    if ($now -ge $g.perchAt) { $g.perchAt = $now.AddMilliseconds(250); $g.perches = @(Get-Perches | ForEach-Object { @{ perch = $_; l = $_.Left / $Scale; r = $_.Right / $Scale; y = $_.Top / $Scale } }) }
    if ($b.on) { $b.vx *= [math]::Exp(-1.8 * $dt) } else { $b.vy += $Pull * $dt }
    $x = $b.x + $b.vx * $dt; $y = $b.y + $b.vy * $dt; $r = Get-RoomAt $b.x $b.y; $w = [math]::Sign($b.vx); $end = $(if ($w -gt 0) { $r.Right } else { $r.Left })
    if ($w -and ($x + $w * $BallR - $end) * $w -gt 0) {      # the side of this screen: a wall, unless another screen goes on there
        $q = Get-RoomAt ($end + $w * 4) $y; if ($q.Id -eq $r.Id -or $q.Full -or $y -lt $q.All[1] -or $y + $BallR -gt $q.Bottom + 2) { $x = $end - $w * $BallR; $b.vx *= -0.75 } }
    $r = Get-RoomAt $x $y; if ($y - $BallR -lt $r.Top) { $y = $r.Top + $BallR; $b.vy = [math]::Abs($b.vy) * 0.5 }
    if ($b.on) { if ($b.on.perch) { $w = $(if ($slow) { [Desk]::TopOf($b.on.perch.Window) } else { @(0, ($b.on.y * $Scale)) }); if ($x -lt $b.on.l -or $x -gt $b.on.r -or -not $w -or [math]::Abs($w[1] / $Scale - $b.on.y) -gt 2) { $b.on = $null } } elseif ([math]::Abs($r.Bottom - $b.on.y) -gt 2) { $b.on = $null }; if ($b.on -and [math]::Abs($b.vx) -lt 14) { $b.vx = 0.0; $b.is = 'lies' } }      # over the edge, or lying still
    elseif ($b.vy -gt 0) {      # did it pass the top of a window, or the floor, on its way down?
        $l = @($g.perches | Where-Object { $x -gt $_.l -and $x -lt $_.r -and $b.y + $BallR -le $_.y + 3 -and $y + $BallR -ge $_.y }) + @(if ($y + $BallR -ge $r.Bottom) { @{ perch = $null; y = $r.Bottom } }) | Sort-Object { $_.y } | Select-Object -First 1
        if ($l) { $l.room = $r; $b.landed = $true; $y = $l.y - $BallR; $b.vy *= -[math]::Min(0.9, $(if ($Go.ballBounce) { $Go.ballBounce } else { 68 }) / 100); $b.vx *= 0.9; if ($b.vy -gt -130) { $b.vy = 0.0; $b.on = $l } }
    }
    $b.turn += $b.vx * $dt / $BallR * 57.3; $a = 90 * [math]::Round($b.turn / 90) % 360; if ($BallSpin.Angle -ne $a) { $BallSpin.Angle = $a }; Move-Ball $x $y
}
function Step-Game([datetime]$now, [double]$dt) {      # what he does about the ball. $true when he has done it; otherwise the rest of him goes on: your cursor, being petted, sitting.
    $g = $cat.game; $b = $g.ball; $off = $b.x - $cat.x; $far = [math]::Abs($off)
    if ($b.shot -and $cat.act -and $cat.act.leap -and $cat.act.go -and ($now - $g.shotAt).TotalSeconds -gt 0.2 -and [math]::Sqrt($off * $off + [math]::Pow($b.y - $cat.y + $Mid, 2)) -lt 30 * $Size) { $b.shot = $false; $b.is = 'flies'; $b.on = $null; $b.vx = 90.0 * [math]::Sign($off); $b.vy = -260.0; $b.hits = 1; $g.v = 0.0 }      # got it, in the air
    if ($b.is -ne 'loaded') { $g.ready = $null }; if ($g.over -or (Test-Busy) -or $b.is -in 'in', 'held' -or ($b.is -ne 'loaded' -and $b.hits -ge 4)) { return $false }
    if ($cat.act.do -eq 'purr' -and $b.is -ne 'loaded' -and -not $b.shot) { return $false }      # you are petting him: the ball can wait
    if ($cat.act -or $cat.plan.Count) { if ($g.route -and $b.is -ne 'loaded') { return $false }; Stop-Plan 4 }; $g.route = ''; $cat.nap = $false; if ($cat.side) { return $false }      # first he comes down
    if ($b.is -eq 'loaded') {      # on the slingshot: low on his front paws, his back end wiggling, until you let go
        $cat.wideUntil = $now.AddSeconds(0.4); if ((-not $g.ready -and $far -gt 6 -and -not (Set-Facing ($off -lt 0))) -or -not (Get-Up)) { return $true }; if (-not $g.ready) { $g.ready = $now; [void](Play-Sound 'chirp') }
        $t = ($now - $g.ready).TotalSeconds; Set-Beat 33; Set-Picture 'stalk' $false $false $(if ($t -lt 0.5) { 0.8 * $t } else { 0.4 + 0.275 * (1 - [math]::Cos(3 * ($t - 0.5))) }); return $true
    }
    if ($b.shot) { $cat.wideUntil = $now.AddSeconds(0.4) }
    if ($b.on -and -not $g.bat) {      # it lies or rolls on something else than he stands on: over there first
        $p = $b.on.perch; if (-not ($b.x -ge $cat.from - 4 -and $b.x -le $cat.to + 4 -and $(if ($p) { $cat.on -eq $p.Window } else { $cat.on -eq [IntPtr]::Zero }))) {
            if ([math]::Abs($b.vx) -gt 200) { Set-Picture 'sit'; return $true }; if (++$g.tries -gt 6) { $b.hits = 99; return $false }; $g.route = 'on his way'; Set-RouteTo $p $b.on.room $b.x $b.on.y; return $false } }
    if ($g.bat) {      # a tap with his paw: it rolls off, and he goes after it again
        Set-Beat 16; Set-Picture 'play'; if ($cat.pose -ne 'play') { $g.bat = $now; return $true }; $t = ($now - $g.bat).TotalMilliseconds / $Cycle.play
        if ($t -gt 0.45 -and -not $g.knocked) { $g.knocked = $true; if ($far -lt 48 * $Size) { $w = $(if ($cat.flip) { -1 } else { 1 }); $hard = $(if ($b.shot) { 2.4 } else { 1 }); $b.vx = $w * $hard * $Dice.Next(150, 260); $b.vy = -$hard * 190.0; $b.is = 'flies'; $b.on = $null; $b.shot = $false }; $b.hits++ }
        if ($t -ge 1) { $g.bat = $null }; return $true
    }
    if (-not $b.shot -and -not $b.landed) { if ($far -gt 14 -and -not (Set-Facing ($off -lt 0))) { return $true }; Set-Picture 'sit'; return $true }      # it falls: he watches it until it hits something
    $up = $cat.y - $b.y; $w = $(if ($off -lt 0) { -1 } else { 1 })
    if ($b.shot -and $now -ge $g.leapAt -and ($now - $g.shotAt).TotalSeconds -gt 0.25 -and $far -gt 34 * $Size -and $far -lt 105 * $Size -and $up -gt 0 -and $up -lt 110 * $Size) { $g.leapAt = $now.AddSeconds(1.1); $g.v = 0.0; $m = @(($b.x + $b.vx * 0.3), [math]::Min($cat.y - 20, $b.y)); Set-Plan @(@{ do = 'hop'; leap = $true; m = $m; w = $w }); return $false }
    if ($far -gt 14 -and -not (Set-Facing ($off -lt 0))) { $g.v = 0.0; return $true }
    $left = $far - 25 * $Size; $x = [math]::Max($cat.from + $Edge * 0.6, [math]::Min($cat.to - $Edge * 0.6, $cat.x + $w * [math]::Max(0.0, $left)))
    if ($left -gt 4 -and [math]::Abs($x - $cat.x) -gt 0.5) {
        Set-Beat 16; if (-not (Get-Up)) { $g.v = 0.0; return $true }
        $top = $(if ($b.shot) { 1.25 * $Go.runSpeed } else { $Go.walkSpeed * (0.5 + 4 * [math]::Min(1.0, $left / 170)) })      # a shot ball: as fast as he can. A dropped one: he storms off, and gets slower and slower the closer he is
        $g.v = [math]::Min($top, $g.v + $top / 0.2 * $dt); $step = [math]::Min([math]::Abs($x - $cat.x), $g.v * $dt); $cat.x += $w * $step; Step-Paces $(if ($b.shot) { 'run' } else { 'walk' }) $step; Move-Windows; return $true
    }
    $g.v = 0.0; if ($b.on) { $g.bat = $now; $g.knocked = $false } else { Set-Picture 'sit' }; $true
}
function Step-Cat {
    $now = Get-Now; $dt = [math]::Min(0.05, [math]::Max(0.001, ($now - $cat.last).TotalSeconds)); $gap = ($now - $cat.last).TotalSeconds; $cat.last = $now
    if ($cat.closeAt -and $now -ge $cat.closeAt) { if ($cloud.IsMouseOver) { $cat.closeAt = $now.AddSeconds(3) } else { Set-Cloud $false } }
    $slow = $now -ge $cat.lookAt; if ($slow) { $cat.lookAt = $now.AddMilliseconds(600); Update-Rooms; $full = (Get-Area).Full; if ($full -and -not $cat.drag) { $to = Get-Others | Select-Object -First 1; if ($to) { Move-To $to; if ($cat.mood -eq 'idle') { Set-Plan @(@{ do = 'go'; by = 160 }) }; $full = $false } }; if ($full -ne $cat.covered) { $cat.covered = $full; Show-Cat } }      # a film on his screen: over to another one, or away
    if ($cat.dressing -and ($cat.drag -or -not $catWin.IsVisible -or -not @(@($cat.act) + @($cat.plan) | Where-Object { $_ -and $_.do -in 'exit', 'dress' }).Count)) { Stop-Costume }      # something else came first: a call, a tap, your hand
    if ($cat.late) { Step-Late }; if ($cat.curtain) { Step-Curtain }; if (-not $catWin.IsVisible) { Set-Beat 250; return }
    if ($cat.game) { Step-Toys $now $dt $slow }
    if ($cat.drag) {      # you hold him by the scruff: he swings behind your hand like a pendulum
        Set-Beat 16; $cat.up = $true; if ($cat.grip -lt 1) { $cat.grip = [math]::Min(1.0, $cat.grip + $dt / 0.12); Move-Held }
        $pull = ($cat.x - $cat.heldX) / $dt; $cat.heldX = $cat.x; $cat.spin += (-60 * $cat.swing - 5 * $cat.spin - 0.09 * ($pull - $cat.pull)) * $dt; $cat.pull = $pull; $cat.swing = [math]::Max(-1.0, [math]::Min(1.0, $cat.swing + $cat.spin * $dt))
        if ([math]::Abs($cat.swing) -lt 0.2) { $cat.swung = $false } elseif ([math]::Abs($cat.swing) -gt 0.45 -and -not $cat.swung) { $cat.swung = $true; [void](Play-Sound "$(Get-Kit)-swing" 'soft') }
        if ($HasHeld) { Set-Picture (Get-Seat 'held') $false $false (0.5 + 0.499 * $(if ($cat.flip) { -$cat.swing } else { $cat.swing })) } else { Set-Picture 'fall' }; return
    }
    $m = Get-Mouse; $moved = [math]::Sqrt([math]::Pow($m[0] - $cat.mouse[0], 2) + [math]::Pow($m[1] - $cat.mouse[1], 2)); $cat.mouse = $m; $cat.mouseSpeed = $moved / [math]::Max(0.01, $gap); if ($moved -gt 2) { $cat.mouseAt = $now }
    if ($Plain.eyes.Count -eq 2 -and $Does.pupils -ne $false) {      # something fast: his pupils open, and close again a moment after it stops
        if ($cat.mouseSpeed -gt $Go.pupilSpeed -and $moved -gt 20) { $cat.wideUntil = $now.AddSeconds(1.2) }; $to = $(if ($now -lt $cat.wideUntil) { 2 } elseif ($cat.look[0] -or $cat.look[1]) { 1 } else { 0 }); $cat.wide += [math]::Sign($to - $cat.wide)      # half open while he watches something
    }
    Step-Watch $now
    $air = $cat.act -and $cat.act.do -in 'hop', 'fall', 'let'
    if (-not $air -and $cat.side -eq 'wall' -and $cat.win) {      # on the side of a window: he goes where it goes, and may lose his grip
        $w = [Desk]::TopOf($cat.on); $was = $cat.win; $e = $(if ($cat.wall -gt 0) { 0 } else { 2 })
        if (-not $w -or $cat.y -gt $w[3] / $Scale) { $cat.win = $null; $cat.on = [IntPtr]::Zero; if (-not (Test-Busy)) { Set-Plan $(if ($Does.scare) { @{ do = 'let' }, (Get-RunAway), @{ do = 'pose'; pose = 'scare'; s = 0.7 } } else { , @{ do = 'let' } }) } }
        elseif ($w[$e] -ne $was[$e] -or $w[1] -ne $was[1]) {
            $dx = ($w[$e] - $was[$e]) / $Scale; $dy = ($w[1] - $was[1]) / $Scale; $cat.win = $w; $cat.x += $dx; $cat.y += $dy; foreach ($q in @($cat.act) + @($cat.plan)) { if ($q) { if ($null -ne $q.x) { $q.x += $dx }; if ($null -ne $q.y) { $q.y += $dy } } }; Move-Windows
            if (($now - $cat.scaredAt).TotalSeconds -gt 3) { $cat.scaredAt = $now; if ($Does.fall -and (Test-Luck $Go.fallChance)) { Stop-Plan } }
        } elseif ($slow -and -not (Test-Busy) -and -not (Test-Side $cat.on $cat.x $cat.wall @($cat.y))) { Stop-Plan }      # something is in front of it now
    } elseif (-not $air -and -not $cat.side) {      # the ledge under him: he rides along when it moves, and notices when it changes
        if ($cat.win) {
            $w = [Desk]::TopOf($cat.on); $area = $(if ($w) { Get-RoomAt ($cat.x + ($w[0] - $cat.win[0]) / $Scale) ($w[1] / $Scale - $Mid) } else { Get-Area }); $was = $cat.win
            if (-not $w -or $w[1] / $Scale -lt $area.Top + $Tall * 0.8 -or $w[1] / $Scale -gt $area.Bottom - 30) { $cat.win = $null; $cat.on = [IntPtr]::Zero; $f = Get-Ground $area; $cat.from = $f[0]; $cat.to = $f[1]; Start-Scare $true }
            elseif ($w[0] -ne $was[0] -or $w[1] -ne $was[1] -or $w[2] -ne $was[2]) {
                $dx = ($w[0] - $was[0]) / $Scale; $cat.win = $w; $cat.x += $dx; $cat.from += $dx; $cat.to += $dx + (($w[2] - $w[0]) - ($was[2] - $was[0])) / $Scale; $cat.y = $w[1] / $Scale
                $cat.x = [math]::Max($cat.from + $Edge * 0.6, [math]::Min($cat.to - $Edge * 0.6, $cat.x)); foreach ($q in @($cat.act) + @($cat.plan)) { if ($q) { if ($null -ne $q.x) { $q.x += $dx }; if ($null -ne $q.y) { $q.y += ($w[1] - $was[1]) / $Scale } } }; Move-Windows
                if ($cat.mood -eq 'idle' -and ($now - $cat.scaredAt).TotalSeconds -gt 3) { Start-Scare $false }
            } elseif ($slow) {      # is something in front of him now?
                $p = Get-Perches | Where-Object { $_.Window -eq $cat.on -and $cat.x -ge $_.Left / $Scale -and $cat.x -le $_.Right / $Scale } | Select-Object -First 1
                if ($p) { $cat.from, $cat.to = Get-Ends $p } else { Set-Plan @(@{ do = 'fall' }) }
            }
        } elseif ($cat.y -ne (Get-Area).Bottom -and -not $cat.act -and -not $cat.plan.Count) { if ($cat.y -lt (Get-Area).Bottom - 8) { [void]$cat.plan.Add(@{ do = 'fall' }) } else { Stand-On $null } }      # the taskbar moved
    }
    if ($cat.side -and -not $cat.treat -and -not ($cat.follow -and $cat.mood -eq 'idle') -and -not (Test-Busy) -and (($cat.act -or $cat.plan.Count) -and -not $cat.win -and $moved -gt 0 -and (Test-Touch))) { Stop-Plan }      # you came to the edge of the screen he is on: out of your way
    if ($cat.side -and -not $cat.act -and -not $cat.plan.Count -and -not ($cat.follow -and $cat.mood -eq 'idle' -and -not $cat.open)) { [void]$cat.plan.Add(@{ do = 'let' }) }      # nothing keeps him up there: a call, a tap or a change of plan brings him down
    if ($cat.busy -and -not $cat.act -and -not $cat.plan.Count -and $now -ge $cat.zoomUntil) { $cat.busy = $false; Set-Through $false; $rest = $now.AddSeconds($Go.restMin * (0.4 + 0.6 * $Dice.NextDouble())); if (-not $cat.tired -and $cat.until -lt $rest) { $cat.until = $rest } }      # done: a moment's rest
    $blink = $Does.blink -and -not $Calm -and ([DateTime]::UtcNow.Ticks / 10000) % ($Go.blinkEvery * 1000) -lt 200
    if ($cat.mood -ne 'idle') {
        if ($cat.act -or $cat.plan.Count) { if (Step-Act $now $dt) { return } }
        Set-Beat (Get-Pace 'sit'); if (-not (Set-Facing $false)) { return }; if (Step-Gear $dt) { return }; Set-Picture (Get-Seat 'sit') $blink ([bool]$cat.mouth); return
    }
    if ($cat.gear -gt 0) { if ($cat.side -or $cat.act.do -in 'hop', 'fall', 'let') { $cat.gear = $cat.mic = 0.0 } elseif (Step-Gear $dt) { return } }      # the call is over: headphones off first
    if ($slow -and -not ($Demo -or $Snapshot)) { Step-Away $now }; if ($cat.away -and $cat.nap -and -not $cat.act -and -not $cat.plan.Count) { Set-Beat (Get-Pace 'nap'); Set-Picture 'nap'; return }
    if ($cat.treat -and (Step-Treat $now $dt)) { return }
    Step-Pet $now
    if ($cat.game -and (Step-Game $now $dt)) { return }
    if ($cat.follow -and -not $cat.treat) { Step-Follow $now }
    if ($cat.act -or $cat.plan.Count -or $now -lt $cat.zoomUntil) { if (Step-Act $now $dt) { return } }
    Set-Beat (Get-Pace 'sit')
    if ($cat.open) { Set-Picture 'sit' $blink; return }
    if ($cat.follow) { Set-Beat 100; Set-Picture 'sit' $blink; return }
    if ($Does.play -and -not $Calm -and -not $cat.still -and $now -ge $cat.playAfter -and $moved -gt 6 -and (Test-Near) -and -not (Test-Touch)) { Set-Plan @(@{ do = 'play' }); return }
    if (-not $cat.game -and (Test-Pounce $now)) { Start-Pounce; return }
    if ($cat.game) { $cat.until = $now.AddSeconds(4) }      # while you play he goes nowhere else
    if ($now -ge $cat.until -and -not $cat.nap -and (Test-Touch)) { $cat.until = $now.AddSeconds(1.5) }      # never off just as you go to tap him
    if ($now -ge $cat.until) { Choose-Next }
    if ($cat.act -or $cat.plan.Count) { return }
    if ($cat.nap) { Set-Picture 'nap' } else { Set-Picture 'sit' $blink }
}
function Set-Voice([double]$level) {      # how loud Claude is now -> his mouth. A short pause between words isn't the end of talking.
    $now = Get-Now; $cat.mouth = [int]($cat.mood -in 'live', 'muted' -and $level -ge 0.02)
    if ($cat.mouth) { $cat.heardAt = $now }
    $talking = $cat.mood -in 'live', 'muted' -and ($now - $cat.heardAt).TotalMilliseconds -lt 900
    if ($talking -ne $cat.talking) { $cat.talking = $talking; Update-Cloud }
}
$beat = New-Object System.Windows.Threading.DispatcherTimer ([System.Windows.Threading.DispatcherPriority]'Input'); $beat.Interval = [TimeSpan]::FromMilliseconds(100)
$script:quick = $false; $script:shown = [TimeSpan]::Zero      # while he moves, one step for each picture the screen shows
$onFrame = [EventHandler]{ param($q, $e) try { $t = ([System.Windows.Media.RenderingEventArgs]$e).RenderingTime; if ($t -ne $script:shown) { $script:shown = $t; Step-Cat } } catch { Write-Log "cat error: $($_.Exception.Message) line $($_.InvocationInfo.ScriptLineNumber)" } }
$beat.Add_Tick({ if ($script:quick) { return }; try { Step-Cat } catch { Write-Log "cat error: $($_.Exception.Message) line $($_.InvocationInfo.ScriptLineNumber)" } })

# A tap opens or folds the cloud. A drag picks him up; he lands on whatever is under him when you let go.
$ui.Cat.Add_PreviewMouseLeftButtonDown({ param($s, $e) $cat.away = $false; $cat.twice = $e.ClickCount -eq 2; $p = [System.Windows.Forms.Cursor]::Position; $cat.press = @{ x = $p.X; y = $p.Y; cx = $cat.x; cy = $cat.y }; $cat.dragged = $false })
$ui.Cat.Add_PreviewMouseMove({ param($s, $e)
    if ($e.LeftButton -ne 'Pressed' -or -not $cat.press) { return }
    $p = [System.Windows.Forms.Cursor]::Position; $dx = $p.X - $cat.press.x; $dy = $p.Y - $cat.press.y
    if (-not $cat.drag -and [math]::Abs($dx) + [math]::Abs($dy) -lt 7) { return }
    if (-not $cat.drag) { $cat.plan.Clear(); $cat.act = $null; Stop-Plan; Set-Feet; $cat.turnAt = $null; $cat.riseAt = $null; $cat.from0 = @($cat.x, ($cat.y - $Neck)); $cat.y -= $Neck; $cat.grip = 0.0; $cat.swing = $cat.spin = $cat.pull = 0.0; $cat.heldX = $cat.x; $cat.drag = $true; $cat.dragged = $true; [void](Play-Sound 'meow'); if ($cat.mood -eq 'idle') { Set-Cloud $false } }
    $cat.hand = @(($p.X / $Scale), ($p.Y / $Scale)); Move-Held })
function Move-Held {      # by the scruff of his neck, wherever your hand goes. On the first moment he slides from where you touched him to where you hold him.
    $area = Get-RoomAt $cat.hand[0] $cat.hand[1]; $x = [math]::Max($area.Left + $Rim, [math]::Min($area.Right - $Rim, $cat.hand[0])); $y = [math]::Max($area.Top + 22 * $Size, [math]::Min($area.Bottom - 51 * $Size, $cat.hand[1])); $g = $cat.grip
    $cat.x = $cat.from0[0] + ($x - $cat.from0[0]) * $g; $cat.y = $cat.from0[1] + ($y - $cat.from0[1]) * $g; if ($HasHeld) { Set-Lean 0 $HeldMid } else { Set-Lean 0 ($Scruff - $Mid) }; Move-Windows
}
$letGo = { $cat.press = $null; if ($cat.drag) {      # down he goes. From high up he lands, looks shocked, and washes as if nothing happened.
    $cat.drag = $null; $cat.y += $Neck; Set-Lean 0 (-$Mid); $cat.on = [IntPtr]::Zero; $cat.win = $null; $to = Get-Below; $land = $(if ($to) { $to.Top / $Scale } else { (Get-Area).Bottom }); $cat.y = [math]::Min($cat.y + $Scruff - $Neck, $land); $far = $land - $cat.y
    $proud = @(if ($Wear -ne 'none' -and $cat.mood -eq 'idle' -and -not $Calm) { if ($null -ne $Built.at.hero) { @{ do = 'pose'; pose = 'hero'; s = 1.5; once = $true; show = $true } } else { @{ do = 'pose'; pose = 'play'; s = 1.6; show = $true } } })      # in a costume he shows it off where you put him
    Set-Plan $(if ((Get-Drop) -or ($proud.Count -and $far -le 420)) { @(@{ do = 'fall' }) + $proud } elseif ($far -gt 420 -and $Does.scare) { @(@{ do = 'fall' }, @{ do = 'pose'; pose = 'scare'; s = 0.7 }) + $(if ($proud.Count) { $proud } else { @{ do = 'pose'; pose = 'wash'; s = 2 * $D.pose.wash.ms / 1000 } }) } else { , @{ do = 'fall' } }); $cat.playAfter = (Get-Now).AddSeconds(5) } }
$ui.Cat.Add_PreviewMouseLeftButtonUp($letGo); $ui.Cat.Add_LostMouseCapture($letGo)
$ui.Cat.Add_Click({ if ($cat.dragged) { $cat.dragged = $false; return }
    if ($cat.twice -and $cat.mood -eq 'idle' -and -not $Calm) { $cat.twice = $false; Set-Follow (-not $cat.follow); return }      # twice: follow me, or stop
    $slip = $cat.corner -and $Does.fall -and (Test-Luck $Go.fallChance); if ($slip) { Start-Slip } elseif (-not (Test-Busy)) { Stop-Plan 8 }      # at a corner a tap can knock him off; the cloud opens all the same
    $cat.playAfter = (Get-Now).AddSeconds($Go.playPause); Set-Cloud (-not $cat.open) $(if (-not $cat.open -and $cat.mood -eq 'idle') { $Go.closeAfter } else { 0 }); if ($cat.open -and $cat.mood -eq 'idle' -and -not $slip) { Start-Meow } })
# ---- following your cursor: he goes to whatever he can stand or hang on that is nearest to it, and waits beside it.
function Set-Follow([bool]$on) {
    if ($on -and $Calm) { return }; $cat.follow = $on; $cat.aim = $null; if ($on) { $cat.still = $false; $cat.tour = $null; Stop-Game }
    if (-not (Test-Busy)) { Stop-Plan 4 }; if ($cat.mood -eq 'idle') { if ($on) { Set-Cloud $true; $cat.closeAt = (Get-Now).AddSeconds(1.4) } else { Set-Cloud $false } }
}
function Get-Spots($m) {      # every place he could be, with how far your cursor is from it. Near a wall or the ceiling only when you are close to it.
    $gap = 0.85 * $Body; $room = Get-RoomAt $m[0] $m[1]; $side = $(if ($cat.x + $cat.lx -lt $m[0]) { -1 } else { 1 })
    $spot = { param($kind, $id, $l, $t, $y, $p) $x = $m[0] + $side * $gap; if ($x -lt $l + $Edge -or $x -gt $t - $Edge) { $x = $m[0] - $side * $gap }; $x = [math]::Max($l + $Edge, [math]::Min($t - $Edge, $x)); $dy = $m[1] - ($y - $Mid); $dx = [math]::Max(0.0, [math]::Max($l - $m[0], $m[0] - $t)); @{ kind = $kind; key = "$kind $id"; x = $x; y = $y; perch = $p; room = $room; far = [math]::Sqrt($dx * $dx + $dy * $dy) } }
    if (-not $room.Full) { & $spot 'floor' $room.Id $room.Left $room.Right $room.Bottom $null }
    foreach ($p in @(Get-Perches)) { $top = $p.Top / $Scale; $q = Get-RoomAt (($p.Left + $p.Right) / 2 / $Scale) $top; if ($q.Full) { continue }
        & $spot 'top' "$($p.Window) $([int]($p.Left / 40))" ($p.Left / $Scale) ($p.Right / $Scale) $top $p
        if ($Does.walls -and $m[1] -gt $top + $Reach) { foreach ($w in @(Get-Sides $p)) { $x = $w.x - $w.wall * $Mid; $y = [math]::Max($w.top + $Reach, [math]::Min($w.low, $m[1])); @{ kind = 'side'; key = "side $($p.Window) $($w.wall)"; x = $w.x; y = $y; wall = $w.wall; perch = $p; top = $w.top; low = $w.low; room = $room; far = [math]::Sqrt([math]::Pow($m[0] - $x, 2) + [math]::Pow($m[1] - $y, 2)) } } }
    }
    if ($room.Full -or -not $Does.walls) { return }
    foreach ($w in @(Get-Walls $room)) { $x = $(if ($w -gt 0) { $room.Right } else { $room.Left }); $y = [math]::Max($room.Top + $Reach, [math]::Min($room.Bottom - $Reach, $m[1])); $far = [math]::Abs($m[0] - $x); if ($far -lt 160) { @{ kind = 'wall'; key = "wall $($room.Id) $w"; x = $x; y = $(if ($far -lt $Tall) { [math]::Min($room.Bottom - $Reach, $y + $gap) } else { $y }); wall = $w; room = $room; far = $far } } }
    if ($Does.ceiling -and $m[1] - $room.Top -lt 110 -and (Get-Open $room) -notcontains -2 -and @(Get-Walls $room).Count) { $s = & $spot 'top' 'ceiling' $room.Left $room.Right $room.Top $null; $s.kind = 'ceiling'; $s.key = "ceiling $($room.Id)"; $s.far = $m[1] - $room.Top; $s }
}
function Get-Place {      # where he is now, in the same words
    if ($cat.side -eq 'top') { "ceiling $((Get-Area).Id)" } elseif ($cat.side) { if ($cat.win) { "side $($cat.on) $($cat.wall)" } else { "wall $((Get-Area).Id) $($cat.wall)" } } elseif ($cat.win) { "top $($cat.on)" } else { "floor $((Get-Area).Id)" } }
function Test-Place($to) { $here = Get-Place; $to.key -eq $here -or ($here -like 'top *' -and $to.key.StartsWith("$here ") -and $cat.x -ge $to.perch.Left / $Scale - 2 -and $cat.x -le $to.perch.Right / $Scale + 2) }
function Set-Route($to) {      # the steps from here to there. The last one goes on and on, until you move again.
    $at = Get-Place; $v = $(if ($cat.act -and $cat.act.do -in 'go', 'climb') { $cat.act.v } else { 0.0 }); $far = [math]::Abs($to.x - $cat.x); $dash = { param($x) @{ do = 'go'; x = $x; free = $true; run = $true; v = $v } }; $steps = @()
    if (Test-Place $to) { $steps = $(if ($to.kind -in 'side', 'wall') { , @{ do = 'climb'; y = $to.y; v = $v; fast = $true } } elseif ($far -lt 260) { , @{ do = 'go'; x = $to.x; free = $true; pace = 4 * $Go.walkSpeed; v = $v } } else { , (& $dash $to.x) }) }
    elseif ($to.kind -eq 'side' -and $at -eq "top $($to.perch.Window)") { $steps = (& $dash ($to.x + $to.wall * $Reach)), @{ do = 'bend'; pose = 'pull'; back = $true; x = $to.x; y = $to.top; wall = $to.wall }, @{ do = 'climb'; y = $to.y; fast = $true } }
    elseif ($to.kind -eq 'top' -and $at -like "side $($to.perch.Window) *") { $steps = @{ do = 'climb'; y = $cat.win[1] / $Scale + $Reach; fast = $true }, @{ do = 'bend'; pose = 'pull'; x = $cat.x; y = $cat.win[1] / $Scale; wall = $cat.wall }, (& $dash $to.x) }
    elseif ($to.kind -eq 'ceiling' -and $at -like 'wall *' -and $cat.side) { $steps = @{ do = 'climb'; y = $to.room.Top + $Reach; fast = $true }, @{ do = 'bend'; pose = 'over'; x = $cat.x; y = $to.room.Top; wall = $cat.wall; through = $true }, (& $dash $to.x) }
    elseif ($cat.side) { $steps = , @{ do = 'let' }; $cat.aim = $null }      # down first, then on from there
    else {
        $away = (Get-Area).Id -ne $to.room.Id
        switch ($to.kind) {
            'top' { $steps = (New-Hop $to.perch), (& $dash $to.x) }
            'side' { $steps = @(if ($away) { Get-Way $to.room $true } elseif ($cat.win) { New-Hop $null }) + (& $dash ($to.x - $to.wall * ($Reach + 40 * $Size))) + @{ do = 'hop'; perch = $to.perch; grab = $to.wall; x1 = $to.x; y1 = [math]::Max($to.top + $Reach + 10, [math]::Min($to.low, (Get-Area).Bottom - 4 * $Reach)) } + @{ do = 'climb'; y = $to.y; fast = $true } }
            'floor' { $steps = $(if ($away) { @(Get-Way $to.room $true) + (& $dash $to.x) } else { (New-Hop $null), (& $dash $to.x) }) }
            default {      # up the wall of the screen, and along the ceiling
                if ($away) { $steps = @(Get-Way $to.room $true) } else {
                    $walls = @(Get-Walls $to.room); $w = $(if ($to.wall) { $to.wall } elseif ($walls.Count -eq 1) { $walls[0] } elseif ($cat.mouse[0] -gt ($to.room.Left + $to.room.Right) / 2) { 1 } else { -1 }); $x = $(if ($w -gt 0) { $to.room.Right } else { $to.room.Left })
                    $steps = @(if ($cat.win) { New-Hop $null }) + (& $dash ($x - $w * $Reach)) + @{ do = 'bend'; pose = 'mount'; x = $x; y = $to.room.Bottom; wall = $w; through = $true } + @{ do = 'climb'; y = $(if ($to.wall) { $to.y } else { $to.room.Top + $Reach }); fast = $true }
                    if (-not $to.wall) { $steps = @($steps) + @{ do = 'bend'; pose = 'over'; x = $x; y = $to.room.Top; wall = $w; through = $true } + (& $dash $to.x) }
                }
            }
        }
    }
    $cat.plan.Clear(); $cat.act = $null; foreach ($s in @($steps)) { [void]$cat.plan.Add($s) }; [void]$cat.plan.Add(@{ do = 'stay' })
}
function Step-Follow([datetime]$now) { if ($cat.dressing) { return }      # five times a second: is another place nearer to your cursor, or has it moved along this one?
    if ((Test-Busy) -or ($cat.act -and $cat.act.do -eq 'pose') -or ($cat.plan.Count -and $cat.plan[0].do -in 'pose', 'fall', 'let') -or $now -lt $cat.aimAt -or $cat.open) { return }; $cat.aimAt = $now.AddMilliseconds(200); $m = $cat.mouse
    if ($cat.act -and $cat.aim -and $cat.aim.m[0] -eq $m[0] -and $cat.aim.m[1] -eq $m[1] -and ($now - $cat.aim.at).TotalSeconds -lt 2) { return }
    $all = @(Get-Spots $m); if (-not $all.Count) { return }
    $best = $all | Sort-Object { $_.far } | Select-Object -First 1; $keep = $(if ($cat.aim) { $cat.aim.key }); $same = $all | Where-Object { $(if ($keep) { $_.key -eq $keep } else { Test-Place $_ }) } | Select-Object -First 1
    if ($same -and $best.far -gt $same.far - 60) { $best = $same }      # a little nearer is no reason to jump
    elseif ($cat.mouseSpeed -gt 1500 -and $cat.act) { return }      # you are still on your way somewhere
    $old = $cat.aim; $best.m = $m; $best.at = $now; $here = Test-Place $best
    $gone = $(if ($best.kind -in 'side', 'wall') { [math]::Abs($cat.y - $best.y) -gt 14 } else { [math]::Abs($cat.mouse[0] - $cat.x) -gt 1.5 * $Body -or ($cat.side -and (Test-Touch)) })
    $cat.aim = $best; if ($here -and $cat.act -and $cat.act.do -eq 'stay' -and -not $gone) { return }
    if ($old -and $old.key -eq $best.key -and -not $here -and ($cat.act -or $cat.plan.Count)) {      # still going there: only the end of the way has moved
        $q = @(@($cat.act) + @($cat.plan) | Where-Object { $_ -and $_.do -in 'go', 'climb' }) | Select-Object -Last 1; if ($q) { if ($q.do -eq 'go' -and $best.kind -notin 'side', 'wall') { $q.x = $best.x } elseif ($q.do -eq 'climb' -and $best.kind -in 'side', 'wall') { $q.y = $best.y } }; return }
    Set-Route $best
}
function Set-Size([int]$px) {      # bigger or smaller on the spot: his feet stay where they are. From a wall, the ceiling or the air he drops to what is below.
    if ($px -eq $script:Px -or $cat.drag) { return }; $loose = $cat.side -or (Test-Busy); if ($loose) { Set-Feet }; $cat.act = $null; $cat.turnAt = $cat.riseAt = $cat.aim = $null
    Set-Sizes $px; Set-Lean 0 (-$Mid); Stop-Plan 4; $r = Get-Area
    if ($cat.win -and $cat.y - $Tall * 0.8 -lt $r.Top) { $loose = $true }      # too big now for the room over this window
    if ($loose) { $cat.on = [IntPtr]::Zero; $cat.win = $null; $f = Get-Ground $r; $cat.from = $f[0]; $cat.to = $f[1]; $cat.y = [math]::Max($r.Top + $Tall, [math]::Min($r.Bottom, $cat.y)); $cat.x = [math]::Max($r.Left + $Rim, [math]::Min($r.Right - $Rim, $cat.x)); Set-Plan @(@{ do = 'fall' }) }
    else { $cat.x = [math]::Max($cat.from + $Edge * 0.6, [math]::Min($cat.to - $Edge * 0.6, $cat.x)) }
    $catWin.UpdateLayout(); $cloud.UpdateLayout(); Move-Windows; if ($cat.treat) { Move-Fish $cat.treat.x $cat.treat.y }
}
function Set-Still([bool]$still) { $cat.still = $still; if ($still) { $cat.follow = $false; Stop-Game }; Stop-Plan $(if ($still) { 30 } else { 2 }) }

try { $id = "$(Get-Content $WearFile -TotalCount 1 -ErrorAction Stop)".Trim(); if ($Costumes.Contains($id)) { Set-Wear $id } } catch { if (Test-Path $WearFile) { Write-Log "costume: $($_.Exception.Message)" } }      # what he wore last time, without the show

if ($Demo -or $Snapshot) {
    if ($Snapshot) { New-Item -ItemType Directory -Force $Snapshot | Out-Null }
    function Save-Shot([string]$name, [string]$back = '#CFD9DC') {      # both windows as they sit together, on a plain ground
        if (-not $Snapshot) { return }
        $il = $l = $catWin.Left + [System.Windows.Controls.Canvas]::GetLeft($ui.Picture); $it = $t = $catWin.Top + [System.Windows.Controls.Canvas]::GetTop($ui.Picture); $r = $l + $CatW; $b = $t + $CatH
        if ($cloud.IsVisible) { $l = [math]::Min($l, $cloud.Left); $t = [math]::Min($t, $cloud.Top); $r = [math]::Max($r, $cloud.Left + $cloud.ActualWidth); $b = [math]::Max($b, $cloud.Top + $cloud.ActualHeight) }
        $v = New-Object System.Windows.Media.DrawingVisual; [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($v, 'NearestNeighbor'); $c = $v.RenderOpen()
        $c.DrawRectangle((New-Object System.Windows.Media.BrushConverter).ConvertFromString($back), $null, (New-Object System.Windows.Rect 0, 0, ($r - $l + 24), ($b - $t + 24)))
        $c.DrawImage($ui.Picture.Source, (New-Object System.Windows.Rect ($il - $l + 12), ($it - $t + 12), $CatW, $CatH))
        if ($cloud.IsVisible) { $q = [System.Windows.Media.VisualTreeHelper]::GetDescendantBounds($cloud.Content); $c.DrawRectangle((New-Object System.Windows.Media.VisualBrush $cloud.Content -Property @{ Stretch = 'None'; AlignmentX = 'Left'; AlignmentY = 'Top' }), $null, (New-Object System.Windows.Rect ($cloud.Left - $l + 12 + $q.X), ($cloud.Top - $t + 12 + $q.Y), $q.Width, $q.Height)) }
        $c.Close()
        $bmp = New-Object System.Windows.Media.Imaging.RenderTargetBitmap ([int](($r - $l + 24) * 2)), ([int](($b - $t + 24) * 2)), 192, 192, ([System.Windows.Media.PixelFormats]::Pbgra32); $bmp.Render($v)
        $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder; $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($bmp))
        $fs = [IO.File]::Create((Join-Path $Snapshot "$name.png")); $enc.Save($fs); $fs.Close()
    }
    $say = "Here's the plan: I'll fix the loader first, then we can look at the colours together."; $Does.play = $false; $Go.restMin = $Go.restMax = 600
    function Hold([string]$pose) { $cat.up = [bool]$Stance[$pose]; Set-Plan @(@{ do = 'pose'; pose = $pose; s = 20 }) }
    $script:steps = @(@(0, { $cat.x = (Get-Area).Right - 500; $catWin.Show(); Move-Windows; Set-Plan @(@{ do = 'go'; by = 90 }) }), @(700, { Save-Shot 'a-walk' }))
    $at = 900; foreach ($p in 'nap', 'play', 'lick', 'wash', 'scare', 'fall') { $script:steps += , @($at, [scriptblock]::Create("Hold '$p'")); $script:steps += , @(($at + 400), [scriptblock]::Create("Save-Shot 'b-$p'")); $at += 700 }
    $script:steps += @(
        @(5300, { Stop-Plan 600; $cat.up = $false; Set-Cloud $true }), @(5800, { Save-Shot 'c-tapped' }), @(6000, { Set-Mood 'starting' }), @(6400, { Save-Shot 'd-starting' }), @(6700, { Set-Mood 'live' }), @(7200, { Save-Shot 'e-listening' '#1E1E1E' }),
        @(7400, { $script:pretend = $true; Set-Words $say }), @(8200, { Save-Shot 'f-talking' }), @(8700, { Set-Mood 'muted' }), @(9200, { Save-Shot 'g-muted-talking' }), @(9400, { $script:pretend = $false; Set-Cloud $false }), @(10500, { Save-Shot 'h-folded-muted' }),
        @(10700, { Set-Mood 'failed' }), @(12100, { Save-Shot 'i-failed' }), @(12300, { Set-Cloud $false }), @(12600, { if ($cat.mood -ne 'idle') { throw 'stuck after a failed call' }; 'every state played, back to normal after a failed call' }),
        @(12700, { $cat.news = @{ id = 'codex'; name = 'Codex'; state = 'agentAsk'; app = 1 }; Set-Cloud $true }), @(13100, { Save-Shot 'j-agent-asks' }), @(13200, { $cat.news = @{ id = 'claude'; name = 'Claude'; state = 'agentDone'; app = 1 }; Set-Cloud $true }), @(13600, { Save-Shot 'k-agent-done' }),
        @(13700, { Set-Cloud $false; $script:doing = @{ codex = @{ what = 'work'; at = [DateTime]::UtcNow }; cursor = @{ what = 'work'; at = [DateTime]::UtcNow } }; Set-Cloud $true }), @(14100, { Save-Shot 'l-agents-work' }),
        @(14200, { Set-Cloud $false; $script:doing = @{}; Set-Cloud $true }))
    $at = 14400; foreach ($n in Get-Sizes $FullPx) {      # every size in his menu, on the spot: whole screen pixels, and his feet stay put
        $script:steps += , @($at, [scriptblock]::Create("`$was = `$cat.x, `$cat.y; Set-Size $n; if (`$Size * `$Scale -ne $n -or [math]::Abs(`$cat.x - `$was[0]) -gt 1 -or `$cat.y -ne `$was[1]) { throw 'he moved or blurred at size $n' }"))
        $script:steps += , @(($at + 300), [scriptblock]::Create("Save-Shot 'm-size-$n'")); $at += 400 }
    $script:steps += , @($at, { Set-Size $FullPx; Stop-Plan 600 }); $at += 300; foreach ($id in $Costumes.Keys) {      # every costume, put on at once
        $script:steps += , @($at, [scriptblock]::Create("Set-Wear '$id'; Stop-Plan 600; `$cat.up = `$false")); $script:steps += , @(($at + 500), [scriptblock]::Create("Save-Shot 'n-$id'")); $at += 700 }
    foreach ($id in @($Costumes.Keys | Select-Object -First 1) + 'none') {      # and one with the whole show, there and back
        $script:steps += , @($at, [scriptblock]::Create("Set-Wear '$(if ($id -eq 'none') { @($Costumes.Keys)[0] } else { 'none' })'; `$cat.mood = 'idle'; Start-Costume '$id'")); $at += 12000
        $script:steps += , @($at, [scriptblock]::Create("if (`$Wear -ne '$id' -or `$cat.dressing -or `$filmWin.IsVisible -or `$ui.Picture.Visibility -ne 'Visible') { throw 'the show of $id did not end well' }; 'the show of $id played to its end'")) }
    $script:steps += @(, @($at, { $t.Stop(); $beat.Stop(); [System.Windows.Threading.Dispatcher]::ExitAllFrames() }))
    $clock = [Diagnostics.Stopwatch]::StartNew(); $script:at = 0; $script:pretend = $false
    $t = New-Object System.Windows.Threading.DispatcherTimer; $t.Interval = [TimeSpan]::FromMilliseconds(100)
    $t.Add_Tick({
        Set-Voice $(if ($script:pretend) { [math]::Abs([math]::Sin($clock.ElapsedMilliseconds / 170)) * 0.25 } else { 0 })
        if ($script:at -lt $script:steps.Count -and $clock.ElapsedMilliseconds -ge $script:steps[$script:at][0]) { $script:at++; & $script:steps[$script:at - 1][1] }
    })
    $t.Start(); $beat.Start(); [System.Windows.Threading.Dispatcher]::Run()
    return
}

$created = $false
$mutex = New-Object System.Threading.Mutex($true, 'okay-claude-listener', [ref]$created)
if (-not $created) { return }

# ---------------------------------------------------------------- the link to Claude (or the voice app you chose): a second thread, so the animation never stutters.
# It looks for the app's own call buttons every 2.5 s (about 40 ms a look) and presses them when asked. During a call it also reads
# how loud the Claude app is (one number, no sound) and, unless you turned its words off, the sentences Claude writes in the chat as it says them.
# An app that doesn't write them (Codex, Antigravity) needs Windows' Live Captions for that.
$Link = {
    param($box)
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    $A = [System.Windows.Automation.AutomationElement]
    # ponytail: the app's buttons are found by their English names, see $VoiceApps.
    $App = $box.app; $StartNames = @($App.start); $EndNames = @($App.end); $LiveNames = @($App.live); $MuteNames = @($App.mute); $AudioNames = @($App.audio)
    $any = [System.Windows.Automation.Condition[]]@($StartNames + $EndNames + $LiveNames + $MuteNames + $AudioNames | Select-Object -Unique | ForEach-Object { New-Object System.Windows.Automation.PropertyCondition ($A::NameProperty), $_, ([System.Windows.Automation.PropertyConditionFlags]::IgnoreCase) })
    $wanted = New-Object System.Windows.Automation.AndCondition (New-Object System.Windows.Automation.PropertyCondition ($A::ControlTypeProperty), ([System.Windows.Automation.ControlType]::Button)), (New-Object System.Windows.Automation.OrCondition $any)
    function Get-Window { Get-Process $App.process -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | ForEach-Object { try { $A::FromHandle($_.MainWindowHandle) } catch {} } }
    function Get-Buttons { foreach ($w in @(Get-Window)) { foreach ($b in $w.FindAll('Descendants', $wanted)) { try { if ($b.Current.IsEnabled) { @{ name = $b.Current.Name; el = $b } } } catch {} } } }
    function Look {
        $script:seen = @(Get-Buttons)
        $on = [bool]($script:seen | Where-Object { $LiveNames -contains $_.name })
        if ($on) { $script:missed = 0 } else { $script:missed++ }
        $box.live = $on -or ($box.live -and $script:missed -lt 2)      # one missed look (the app redrawing) isn't the end of a call
        if ($on) {
            $box.muted = [bool]($script:seen | Where-Object { $_.name -in 'Turn on microphone', 'Unmute mic' })
            $box.audio = [bool]($script:seen | Where-Object { $AudioNames -contains $_.name })
        }
        $on
    }
    function Press([string[]]$names) {
        $b = $script:seen | Where-Object { $names -contains $_.name } | Select-Object -First 1
        if (-not $b) { return $false }
        $b.el.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); $true
    }
    function Show-Claude {
        foreach ($w in @(Get-Window) | Select-Object -First 1) {
            $p = $w.GetCurrentPattern([System.Windows.Automation.WindowPattern]::Pattern)
            if ($p.Current.WindowVisualState -eq 'Minimized') { $p.SetWindowVisualState('Normal') }
            try { $w.SetFocus() } catch {}
        }
    }
    function Start-Call {
        if (Look) { return 'connected' }
        $until = (Get-Date).AddSeconds(30); $tries = 0
        while (-not (Press $StartNames)) {
            if ((Get-Date) -gt $until) { $box.why = "no `"$($StartNames[0])`" button found in $($App.name)"; return 'failed' }
            $tries++
            if ($tries -eq 2) { Show-Claude }
            if ($tries -eq 4) { try { Start-Process $App.url } catch { $box.why = "$($App.name) is not installed"; return 'failed' } }      # not in a session, or the app is closed
            Start-Sleep -Milliseconds 500; [void](Look)
        }
        $until = (Get-Date).AddSeconds(20)
        while ((Get-Date) -lt $until) { Start-Sleep -Milliseconds 300; if (Look) { return 'connected' } }
        $box.why = 'pressed the button, but no call appeared'; 'failed'
    }
    # What Claude says aloud stands in its chat, in rows with "_spoken:" and an id in their name. The id starts with the time it was made, so words from before this call are left alone.
    # ponytail: the names are the app's own and may change with an update. Then he shows no words, and the rest of the call still works.
    function Read-Spoken {
        foreach ($w in @(Get-Window)) {
            $feed = $w.FindFirst('Descendants', (New-Object System.Windows.Automation.PropertyCondition ($A::NameProperty), 'Chat messages')); if (-not $feed) { continue }
            $ask = New-Object System.Windows.Automation.CacheRequest; $ask.Add($A::AutomationIdProperty); $ask.Add($A::NameProperty); $use = $ask.Activate()
            try {
                $rows = @($feed.FindAll('Descendants', (New-Object System.Windows.Automation.PropertyCondition ($A::ControlTypeProperty), ([System.Windows.Automation.ControlType]::Group))) | Where-Object { $_.Cached.AutomationId -match '_spoken:([0-9a-f]{8})-([0-9a-f]{4})-' -and [Convert]::ToInt64($Matches[1] + $Matches[2], 16) -ge $script:since })
                for ($n = $rows.Count - 1; $n -ge 0; $n--) {
                    $t = @($rows[$n].FindAll('Descendants', (New-Object System.Windows.Automation.PropertyCondition ($A::ControlTypeProperty), ([System.Windows.Automation.ControlType]::Text))) | ForEach-Object { $_.Cached.Name })
                    if ($t.Count -gt 1 -and $t[0] -like "$($App.spoken)*") { return @{ id = $rows[$n].Cached.AutomationId; text = (($t[1..($t.Count - 1)] -join ' ') -replace '\s+', ' ').Trim() } }
                }
            } finally { $use.Dispose() }
        }
    }
    # Any other app's words come from Windows' own Live Captions. The names of its window and text are Windows', so they may change with an update.
    function Read-Captions {
        if (-not $script:captions) {
            $w = $A::RootElement.FindFirst('Children', (New-Object System.Windows.Automation.PropertyCondition ($A::ClassNameProperty), 'LiveCaptionsDesktopWindow'))
            if ($w) { $script:captions = $w.FindFirst('Descendants', (New-Object System.Windows.Automation.PropertyCondition ($A::AutomationIdProperty), 'CaptionsTextBlock')) }
        }
        try { if ($script:captions) { return ($script:captions.Current.Name -replace '\s+', ' ').Trim() } } catch { $script:captions = $null }
        ''
    }
    $script:missed = 0; $script:seen = @(); $script:captions = $null; $script:since = 0
    while (-not $box.quit) {
        if ($box.off) { $box.live = $box.looked = $false; $box.cmd = $null; Start-Sleep -Milliseconds 200; continue }
        try {
            $cmd = $box.cmd; $box.cmd = $null
            switch ($cmd) {
                'call' { $box.why = ''; $box.result = Start-Call }
                'mute' { [void](Look); [void](Press $MuteNames); Start-Sleep -Milliseconds 250 }
                'end' { [void](Look); [void](Press $EndNames); Start-Sleep -Milliseconds 400 }
                'audio' { Show-Claude; [void](Look); [void](Press $AudioNames) }
                'show' { Show-Claude }
            }
            $was = $box.live; [void](Look); $box.looked = $true; if ($box.live -and -not $was) { $script:since = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() - 4000; $box.said = $null }
            if ($box.live) { try { $box.voices = [Loudness]::Find([int[]]@(Get-Process $App.process -ErrorAction SilentlyContinue).Id) } catch { $box.deaf = "$($_.Exception.Message)" } }
        } catch { $box.why = "$($_.Exception.Message)"; if ($cmd -eq 'call') { $box.result = 'failed' } }
        for ($i = 0; $i -lt 25 -and -not $box.cmd -and -not $box.quit; $i++) {
            Start-Sleep -Milliseconds 100
            if ($box.live) { try { $box.level = [Loudness]::Now(); $box.you = [Loudness]::You(); if ($box.captions) { if ($App.spoken) { if ($i % 8 -eq 0) { $said = Read-Spoken; if ($said) { $box.said = $said } } } elseif ($i % 3 -eq 0) { $box.words = Read-Captions } } } catch { $box.level = 0.0; $box.deaf = "$($_.Exception.Message)" } } else { $box.level = $box.you = 0.0 }
        }
    }
}
$box = [hashtable]::Synchronized(@{ app = $App; cmd = $null; result = $null; why = ''; live = $false; muted = $false; audio = $false; looked = $false; off = -not $script:calls; quit = $false; level = 0.0; you = 0.0; words = ''; said = $null; captions = $false; deaf = ''; voices = 0; loudest = 0.0 })
$linkRunner = [PowerShell]::Create(); [void]$linkRunner.AddScript($Link.ToString()).AddArgument($box)

# ---------------------------------------------------------------- the listener
[System.Threading.SynchronizationContext]::SetSynchronizationContext((New-Object System.Windows.Threading.DispatcherSynchronizationContext))
$script:on = $true; $script:starting = $false; $script:engine = $null; $script:noMic = $false; $script:retryAt = Get-Date; $script:heard = $null
function Stop-Ears { if ($script:engine) { $e = $script:engine; $script:engine = $null; try { $e.RecognizeAsyncCancel(); $e.Dispose() } catch {} } }
function Start-Ears {
    try {
        $e = New-WakeEngine
        $e.SetInputToDefaultAudioDevice()
        $e.Add_SpeechRecognized({ param($s, $a) if (Test-Wake $a.Result) { $script:heard = $a.Result.Confidence } elseif ($a.Result.Grammar.Name -eq 'wake') { Write-Log ('close, but under the cut-off ({0:n2})' -f $a.Result.Confidence) } })
        $e.Add_RecognizeCompleted({ param($s, $a) if ($script:engine -eq $s) { $script:retryAt = (Get-Date).AddSeconds(2); Stop-Ears } })   # microphone unplugged or changed
        $e.RecognizeAsync('Multiple'); $script:engine = $e; $script:noMic = $false; Write-Log 'listening'
    } catch {
        if ($e) { $e.Dispose() }
        if (-not $script:noMic) { Write-Log "no microphone: $($_.Exception.Message)" }
        $script:noMic = $true; $script:retryAt = (Get-Date).AddSeconds(10)
    }
}
function Start-CallNow([string]$how) {
    if (-not $script:calls -or $script:starting -or $box.live) { return }
    Write-Log $how; $script:starting = $true; Stop-Ears
    Set-Mood 'starting'; $box.result = $null; $box.cmd = 'call'
}
foreach ($id in 'talk', 'retry') { $ui[$id].Add_Click({ Start-CallNow 'button pressed' }) }
foreach ($id in 'mute', 'unmute') { $ui[$id].Add_Click({ $box.cmd = 'mute' }) }
$ui['open'].Add_Click({ $box.cmd = 'show' })
if ($ui['follow']) { $ui['follow'].Add_Click({ Set-Follow $true }) }; if ($ui['unfollow']) { $ui['unfollow'].Add_Click({ Set-Follow $false }) }
if ($ui['treat']) { $ui['treat'].Add_Click({ New-Treat }) }
if ($ui['play']) { $ui['play'].Add_Click({ Start-Game }) }; if ($ui['unplay']) { $ui['unplay'].Add_Click({ Stop-Game; Set-Cloud $false }) }
$ui['end'].Add_Click({ $box.cmd = 'end' })
if ($ui['see']) { $ui['see'].Add_Click({ $h = $cat.news.app; Set-Cloud $false; if ($h) { [Desk]::Show([IntPtr]$h) } }) }      # the AI app that asked, to the front

function New-Icon([string]$kind) {      # listening: his head. live: the head with a red dot. off: grey, with a line through. Never colour alone.
    $b = New-Object System.Drawing.Bitmap 32, 32; $g = [System.Drawing.Graphics]::FromImage($b); $g.InterpolationMode = 'NearestNeighbor'; $g.PixelOffsetMode = 'Half'
    $all = New-Object System.Drawing.Bitmap (New-Object IO.MemoryStream (, $sheetBytes)); $h = $Plain.built.head; $look = New-Object System.Drawing.Imaging.ImageAttributes
    if ($kind -eq 'off') { $m = New-Object System.Drawing.Imaging.ColorMatrix; $m.Matrix00 = $m.Matrix01 = $m.Matrix02 = 0.3; $m.Matrix10 = $m.Matrix11 = $m.Matrix12 = 0.59; $m.Matrix20 = $m.Matrix21 = $m.Matrix22 = 0.11; $look.SetColorMatrix($m) }
    $g.DrawImage($all, (New-Object System.Drawing.Rectangle 0, 0, 32, 32), $h[0], $h[1], $h[2], $h[2], 'Pixel', $look); $g.SmoothingMode = 'AntiAlias'; $red = [System.Drawing.ColorTranslator]::FromHtml('#C0392B')
    if ($kind -eq 'off') { $g.DrawLine((New-Object System.Drawing.Pen ([System.Drawing.Color]::White), 7), 4, 28, 28, 4); $g.DrawLine((New-Object System.Drawing.Pen $red, 3.4), 4, 28, 28, 4) }
    if ($kind -eq 'live') { $g.FillEllipse([System.Drawing.Brushes]::White, 15, 15, 17, 17); $g.FillEllipse((New-Object System.Drawing.SolidBrush $red), 18, 18, 12, 12) }
    $g.Dispose(); $all.Dispose(); [System.Drawing.Icon]::FromHandle($b.GetHicon())
}
$Icons = @{}; foreach ($k in 'listening', 'live', 'off') { $Icons[$k] = New-Icon $k }
$tray = New-Object System.Windows.Forms.NotifyIcon
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$Say = @{ calls = "Voice calls with $($App.name)"; agents = 'Tell me about other AI apps'; none = 'None found on this PC'; boot = 'Start with Windows'; follow = 'Follow my cursor'; treat = 'Give him a treat'; play = 'Play with him'; volume = 'Volume'; silent = 'Off'; size = 'Size'; costume = 'Costume'; plain = 'None'; more = 'Make a costume...'; noCostume = "That costume can't be put on. Open his page from this menu and press Save to the app." }; foreach ($p in $D.menu.PSObject.Properties) { $Say[$p.Name] = Get-Words $p.Value }
$miCall = $menu.Items.Add($Say.talk); $miMute = $menu.Items.Add($Say.mute); $miAudio = $menu.Items.Add($Say.audio); $miLine = $menu.Items.Add('-')
$miZoom = $menu.Items.Add($Say.zoomies); $miClimb = $menu.Items.Add($Say.climb); $miTreat = $menu.Items.Add($Say.treat); $miPlay = $menu.Items.Add($Say.play); $miWear = $menu.Items.Add($Say.costume); $miFollow = $menu.Items.Add($Say.follow); $miStill = $menu.Items.Add($Say.stay); $miHide = $menu.Items.Add($Say.hide); $miVolume = $menu.Items.Add($Say.volume); $miSize = $menu.Items.Add($Say.size); $miEdit = $menu.Items.Add($Say.edit); [void]$menu.Items.Add('-')
$miCalls = $menu.Items.Add($Say.calls); $miToggle = $menu.Items.Add($Say.deafen); $miWords = $menu.Items.Add($Say.words); $miAgents = $menu.Items.Add($Say.agents); $miBoot = $menu.Items.Add($Say.boot); $miQuit = $menu.Items.Add($Say.quit)
$tray.ContextMenuStrip = $menu
$ShowMenu = [System.Windows.Forms.NotifyIcon].GetMethod('ShowContextMenu', [Reflection.BindingFlags]'Instance, NonPublic')      # the icon's own way to open its menu, so it also closes when you click somewhere else
$ui.Cat.Add_PreviewMouseRightButtonUp({ param($s, $e) $e.Handled = $true; if ($ShowMenu) { [void]$ShowMenu.Invoke($tray, $null) } })
$script:trayLook = ''
function Update-Look {
    $kind = $(if ($box.live) { 'live' } elseif ($script:on -and $script:engine) { 'listening' } else { 'off' })
    $text = $(if ($box.live) { if ($box.muted) { "$($App.name) call is live, microphone off" } else { "$($App.name) call is live" } } elseif (-not $script:calls) { 'Okay Claude: voice calls are off' } elseif (-not $script:on) { 'Okay Claude: not listening' }
        elseif ($script:noMic) { 'Okay Claude: no microphone found' } elseif ($script:engine) { 'Okay Claude: listening for the phrase' } else { 'Okay Claude: starting' })
    $cat.phrase = [bool]$script:engine -or $script:starting -or $box.live
    Set-Mood $(if ($script:starting) { 'starting' } elseif ($box.live) { if ($box.muted) { 'muted' } else { 'live' } } elseif ($cat.mood -eq 'failed') { 'failed' } else { 'idle' })
    $miStill.Text = $(if ($cat.still) { $Say.walk } else { $Say.stay }); $miFollow.Checked = $cat.follow; $miFollow.Visible = -not $Calm; $miTreat.Visible = $HasTreat -and -not $box.live; $miPlay.Visible = $HasGame -and -not $box.live; $miPlay.Checked = $cat.game -and -not $cat.game.over; $miWear.Visible = $Costumes.Count -gt 0; $miWear.Enabled = $cat.mood -eq 'idle' -and $catWin.IsVisible; $miAudio.Visible = $box.live -and $box.audio; $miZoom.Visible = $miClimb.Visible = -not $box.live -and -not $Calm
    $miCall.Visible = $miLine.Visible = $miToggle.Visible = $miWords.Visible = $script:calls -or $box.live; $miCalls.Checked = $script:calls; $miCalls.Enabled = -not $box.live -and -not $script:starting      # end the call first
    if ("$kind$text$($script:on)" -eq $script:trayLook) { return }
    $script:trayLook = "$kind$text$($script:on)"
    $tray.Icon = $Icons[$kind]; $tray.Text = $text; Set-Content $PidFile $PID, $text
    $miCall.Text = $(if ($box.live) { $Say.end } else { $Say.talk }); $miMute.Visible = [bool]$box.live
    $miMute.Text = $(if ($box.muted) { $Say.unmute } else { $Say.mute })
    $miToggle.Text = $(if ($script:on) { $Say.deafen } else { $Say.listen })
}
$miCall.Add_Click({ if ($box.live) { $box.cmd = 'end' } else { Start-CallNow 'menu used' } })
$tray.Add_MouseClick({ param($s, $a) if ($a.Button -eq 'Left') { if ($box.live) { $box.cmd = 'show' } elseif ($script:calls) { Start-CallNow 'tray icon pressed' } elseif ($ShowMenu) { [void]$ShowMenu.Invoke($tray, $null) } } })
$miMute.Add_Click({ $box.cmd = 'mute' })
$miAudio.Add_Click({ $box.cmd = 'audio' })
$miZoom.Add_Click({ Start-Zoomies })
$miTreat.Add_Click({ New-Treat })
$miPlay.Add_Click({ if ($cat.game -and -not $cat.game.over) { Stop-Game } else { Start-Game } })
foreach ($v in 0, 5, 10, 15, 20, 30, 50, 100) { $i = $miVolume.DropDown.Items.Add($(if ($v) { "$v%" } else { $Say.silent })); $i.Tag = $v; $i.Add_Click({ param($s, $a) Set-Volume $s.Tag }) }
foreach ($v in Get-Sizes $FullPx) { $i = $miSize.DropDown.Items.Add("$([math]::Round(100 * $v / $FullPx))%"); $i.Tag = $v; $i.Add_Click({ param($s, $a) Set-Size $s.Tag; try { $null = New-Item -ItemType Directory -Force (Split-Path $ZoomFile); Set-Content $ZoomFile ([math]::Round(100 * $s.Tag / $FullPx)) } catch { Write-Log "size not kept: $($_.Exception.Message)" } }) }
foreach ($id in @('none') + @($Costumes.Keys)) { $i = $miWear.DropDown.Items.Add($(if ($id -eq 'none') { $Say.plain } else { $Costumes[$id].Replace('&', '&&') })); $i.Tag = $id; $i.Add_Click({ param($s, $a) Start-Costume $s.Tag }) }
[void]$miWear.DropDown.Items.Add('-'); $i = $miWear.DropDown.Items.Add($Say.more); $i.Add_Click({ Start-Process (Join-Path $PSScriptRoot 'costumes\index.html') })      # that page goes on to the costumes in norton.html
$miWear.Add_DropDownOpening({ $now = $(if ($cat.dressing) { $cat.dressing } else { $Wear }); foreach ($i in $miWear.DropDown.Items) { if ($i.Tag) { $i.Checked = $i.Tag -eq $now } } })
$miSize.Add_DropDownOpening({ foreach ($i in $miSize.DropDown.Items) { $i.Checked = $i.Tag -eq $script:Px } })
$miVolume.Add_DropDownOpening({ foreach ($i in $miVolume.DropDown.Items) { $i.Checked = $i.Tag -eq $script:Volume } })
$miClimb.Add_Click({ Stop-Game; if ($cat.mood -eq 'idle' -and -not $cat.side -and -not (Test-Busy)) { Set-Cloud $false; if ($cat.win -and -not (Start-Wall)) { Set-Plan @((New-Hop $null), @{ do = 'wall' }) } elseif (-not $cat.win) { [void](Start-Wall $true) } } })
$miEdit.Add_Click({ Start-Process $DesignFile })
$miToggle.Add_Click({ $script:on = -not $script:on; if ($script:on) { $script:retryAt = Get-Date } else { Stop-Ears } })
function Set-Calls([bool]$to) {
    if ($box.live -or $script:starting) { return }
    $script:calls = $to; $box.off = -not $to; $script:heard = $null; if ($to) { $script:retryAt = Get-Date } else { Stop-Ears }; Set-Cloud $false; Write-Log "voice calls $(if ($to) { 'on' } else { 'off' })"
    try { Set-Content $CallsFile $(if ($to) { 'on' } else { 'off' }) -ErrorAction Stop } catch { Write-Log "voice calls choice not kept: $($_.Exception.Message)" }
}
$miCalls.Add_Click({ Set-Calls (-not $script:calls) })
$miFollow.Add_Click({ Set-Follow (-not $cat.follow) })
$miStill.Add_Click({ Set-Still (-not $cat.still) })
$miHide.Add_Click({ $cat.hidden = -not $cat.hidden; $miHide.Text = $(if ($cat.hidden) { $Say.show } else { $Say.hide }); Show-Cat })
function Switch-Captions {      # only for an app that doesn't write its words: then Windows shows its own set-up the first time, and its own caption bar
    $box.captions = -not $box.captions; $miWords.Checked = $box.captions; $box.words = ''; Set-Words ''
    if ($box.captions -and -not $App.spoken -and -not (Get-Process LiveCaptions -ErrorAction SilentlyContinue)) { try { Start-Process LiveCaptions.exe } catch { $box.captions = $miWords.Checked = $false; Write-Log "no Live Captions: $($_.Exception.Message)" } }
}
$miWords.Add_Click({ Switch-Captions })
if ($Does.captions -and $App.spoken) { Switch-Captions }
# Other AI apps: the ones on this PC, ticked when they tell him what they do. A click connects one (it adds a line to that app's own settings) or takes it out.
$miAgents.DropDown.Items.Add('...') | Out-Null
$miAgents.Add_DropDownOpening({
    $miAgents.DropDown.Items.Clear(); $ids = @($Agents.Keys | Where-Object { Test-Found $_ })
    if (-not $ids.Count) { $miAgents.DropDown.Items.Add($Say.none).Enabled = $false }
    foreach ($id in $ids) { $i = $miAgents.DropDown.Items.Add($Agents[$id].name); $i.Tag = $id; $i.Checked = Test-Connected $id
        $i.Add_Click({ param($s, $a) $id = $s.Tag; $on = -not $s.Checked; try { Set-Agent $id $on; Write-Log "$id $(if ($on) { 'connected' } else { 'disconnected' })"; $tray.ShowBalloonTip(9000, "$($Agents[$id].name) $(if ($on) { 'is connected' } else { 'is disconnected' })", $(if ($on) { $Agents[$id].note } else { 'Its settings are as they were.' }), 'Info') } catch { Write-Log "$id not connected: $_"; $tray.ShowBalloonTip(9000, "$($Agents[$id].name) is not connected", "$_", 'Warning') } }) }
})
$Boot = Join-Path ([Environment]::GetFolderPath('Startup')) 'Okay Claude.lnk'
function Test-Boot { (Test-Path $Boot) -and (New-Object -ComObject WScript.Shell).CreateShortcut($Boot).Arguments.Contains("`"$PSCommandPath`"") }      # a shortcut to an older folder of his doesn't count: a click points it here
$miBoot.Checked = Test-Boot
$miBoot.Add_Click({ if (Test-Boot) { Remove-Item $Boot } else { $l = (New-Object -ComObject WScript.Shell).CreateShortcut($Boot); $l.TargetPath = (Get-Command powershell).Source; $l.Arguments = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Start"; $l.WorkingDirectory = $PSScriptRoot; $l.WindowStyle = 7; $l.Save() }; $miBoot.Checked = Test-Boot })
$miQuit.Add_Click({ [System.Windows.Threading.Dispatcher]::ExitAllFrames() })

$tick = New-Object System.Windows.Threading.DispatcherTimer ([System.Windows.Threading.DispatcherPriority]'Normal'); $tick.Interval = [TimeSpan]::FromMilliseconds(100)      # Normal: otherwise it waits up to 2 s while he moves, and your phrase with it
$tick.Add_Tick({
    try {
        $now = Get-Date
        if (-not (Test-Path $PidFile)) { $tick.Stop(); [System.Windows.Threading.Dispatcher]::ExitAllFrames(); return }      # -Stop asked it to close
        if ($null -ne $script:heard) { $score = $script:heard; $script:heard = $null; if ($script:on) { Start-CallNow ('heard the phrase ({0:n2})' -f $score) } }
        if ($script:starting -and $box.result) {
            $r = $box.result; $box.result = $null; $script:starting = $false
            Write-Log "call: $r $($box.why)"; if ($r -eq 'failed') { Set-Mood 'failed' }
        }
        # During a call the microphone is let go, so your own "okay Claude" in the conversation does nothing. After it, listen again.
        $want = $script:calls -and $script:on -and $box.looked -and -not $box.live -and -not $script:starting
        if ($script:engine -and -not $want) { Stop-Ears; $script:retryAt = $now.AddSeconds(1) }
        elseif ($want -and -not $script:engine -and $now -ge $script:retryAt) { Start-Ears }
        Update-Look
        if ($Tells -and $now -ge $script:newsAt) { $script:newsAt = $now.AddMilliseconds(500); Read-News; Show-News }
        Set-Voice $box.level; Set-Heard $box.you
        if ($now -ge $script:fileAt) {      # norton.html was saved: come back with the new design. Never in the middle of a call, never with a broken file.
            $script:fileAt = $now.AddSeconds(2); $time = (Get-Item -LiteralPath $DesignFile -ErrorAction SilentlyContinue).LastWriteTimeUtc
            if ($time -and $time -ne $DesignTime -and $cat.mood -eq 'idle') {
                try { [void](Read-Design (Get-DesignText)); $script:again = $true; $tick.Stop(); [System.Windows.Threading.Dispatcher]::ExitAllFrames(); return }
                catch { $script:DesignTime = $time; Write-Log "norton.html was saved with a mistake, keeping the old design: $($_.Exception.Message)" }
            }
        }
        if ($box.live) { $box.loudest = [math]::Max($box.loudest, $box.level) }      # one line per call, so a silent mouth can be explained afterwards
        elseif ($script:wasLive) { Write-Log ('call over: the app had {0} entries in the mixer, loudest {1:n3}; loudest other app {2:n3} {3}' -f $box.voices, $box.loudest, [Loudness]::OtherTop, $box.deaf); [Loudness]::OtherTop = 0; $box.loudest = 0.0; $box.deaf = '' }
        $script:wasLive = $box.live
        if ($box.captions -and $App.spoken -and $box.live) { Step-Said $now }
        elseif ($cat.talking -and $box.captions -and $box.words) { Set-Words $box.words }      # captions hear every app, so they are only shown while Claude is the one talking
    } catch { Write-Log "error: $($_.Exception.Message) line $($_.InvocationInfo.ScriptLineNumber)" }
})
$script:fileAt = $script:newsAt = Get-Date; $script:again = $false
try {
    Set-Content $PidFile $PID
    [void]$linkRunner.BeginInvoke()
    Update-Look; $tray.Visible = $true; Show-Cat
    $beat.Start(); $tick.Start(); Write-Log "started, cut-off $MinConfidence"
    [System.Windows.Threading.Dispatcher]::Run()
} catch { Write-Log "stopped by an error: $($_.Exception.Message)" }
finally {
    $box.quit = $true; Stop-Ears; $tray.Visible = $false; $tray.Dispose()
    Remove-Item $PidFile -ErrorAction SilentlyContinue; Write-Log 'stopped'; $mutex.ReleaseMutex(); $mutex.Dispose()
    if ($script:again) { Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"" }
}
