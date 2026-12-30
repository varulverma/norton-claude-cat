# okay-claude.ps1: say "Okay Claude" or "Hey Claude" and a Claude voice call starts, carried by Norton, the cat on your screen.
# How he looks, what he does and what he says is in norton.html, his design system. This file is how it works.
# Speech is recognised on this PC by Windows' own offline recogniser. No audio is saved or sent by this script;
# the log holds times, scores and results only, never words.
#   -Start  run hidden      -Stop  end it      -Status  is it running?
#   -Demo   play every animation state, no call     -Test  self-check with synthesized speech, no microphone (-Voice *Zira* for one voice)
#   -Snapshot <folder>  save a PNG of each state
param([switch]$Start, [switch]$Stop, [switch]$Status, [switch]$Demo, [switch]$Test, [string]$Snapshot,
      [string]$Voice = "*", [double]$MinConfidence = 0)   # 0 = the one in norton.html ("How sure he must be")

$PidFile = Join-Path $env:TEMP 'okay-claude.pid'
$LogFile = Join-Path $env:TEMP 'okay-claude.log'
# Near misses the recogniser may choose instead, so they don't get squeezed into a wake phrase.
$Decoys = 'okay google', 'hey google', 'okay cloud', 'the cloud', 'okay', 'hey', 'claude', 'asked claude', 'okay so', 'okay let us', 'clawed', 'okay close',
          'okay call', 'okay call me', 'hey call', 'hey claudia', 'okay claudia', 'okay clear', 'okay clearly', 'okay clean', 'hey clouds', 'okay clouds'

function Get-Listener {
    if (-not (Test-Path $PidFile)) { return }
    $id = "$(Get-Content $PidFile -TotalCount 1)".Trim()
    if ($id -notmatch '^\d+$') { return }
    Get-CimInstance Win32_Process -Filter "ProcessId=$id" | Where-Object { $_.CommandLine -match 'okay-claude\.ps1' }
}
function Write-Log([string]$text) {
    if ((Test-Path $LogFile) -and (Get-Item $LogFile).Length -gt 256KB) { Clear-Content $LogFile }
    Add-Content $LogFile ("{0:yyyy-MM-dd HH:mm:ss}  {1}" -f (Get-Date), $text)
}

# The second line of the PID file is what it is really doing, written by the running listener.
function Get-State { if (Get-Listener) { "$(Get-Content $PidFile | Select-Object -Skip 1 -First 1)" } else { 'Okay Claude: off' } }
if ($Status) { Get-State; return }
if ($Stop) {
    $l = Get-Listener
    if (-not $l) { 'NOT RUNNING'; return }
    Remove-Item $PidFile -ErrorAction SilentlyContinue      # it sees this and closes itself, taking its icon with it
    foreach ($i in 1..16) { Start-Sleep -Milliseconds 250; if (-not (Get-Process -Id $l.ProcessId -ErrorAction SilentlyContinue)) { 'STOPPED'; return } }
    Stop-Process -Id $l.ProcessId -Force; 'STOPPED (forced)'
    return
}
if ($Start) {
    if (Get-Listener) { 'ALREADY RUNNING'; return }
    Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`""
    foreach ($i in 1..30) { Start-Sleep -Milliseconds 400; if ((Get-State) -match 'listening for|live|no microphone') { Get-State; return } }
    "NOT LISTENING YET, see $LogFile"; return
}

# ---------------------------------------------------------------- the design system: how he looks, what he does and every word he says live in norton.html
$DesignFile = Join-Path $PSScriptRoot 'norton.html'; $LastGood = Join-Path $env:TEMP 'okay-claude-last-good.json'
function Read-Design([string]$json) {      # throws when something the app needs is missing or wrong
    $d = ConvertFrom-Json $json
    if (-not $d.built.sheet) { throw 'open norton.html and press Save to the app once' }
    foreach ($c in @($d.color.PSObject.Properties.Value)) { if ($c -notmatch '^#[0-9a-fA-F]{6}$') { throw "not a colour: $c" } }
    foreach ($g in 'motion', 'size') { foreach ($p in $d.$g.PSObject.Properties) { if ($p.Value -isnot [ValueType] -or $p.Value -lt 0) { throw "$($p.Name) needs a number" } } }
    if ($d.look.size -lt 1 -or $d.look.size -gt 8) { throw 'his size has to be 1 to 8' }
    foreach ($p in 'sit', 'walk', 'run', 'jump', 'play', 'lick', 'wash', 'nap', 'stretch', 'scare', 'fall') { if ($null -eq $d.built.at.$p -or -not ($d.pose.$p.frames -ge 1)) { throw "the pose $p is missing" } }
    foreach ($s in 'idle', 'deaf', 'starting', 'listening', 'talking', 'muted', 'mutedTalking', 'folded', 'foldedMuted', 'failed') { if (-not $d.state.$s.line) { throw "the words for $s are missing" } }
    if ($d.does.phrases -notmatch "^[a-zA-Z' ,]*[a-zA-Z][a-zA-Z' ,]*$") { throw 'wake phrases can only use letters' }
    $d
}
function Get-DesignText { $m = [regex]::Match([IO.File]::ReadAllText($DesignFile), '(?s)<script type="application/json" id="norton-data">\s*(.*?)\s*</script>'); if (-not $m.Success) { throw 'norton.html has no norton-data block' }; $m.Groups[1].Value }
try { $text = Get-DesignText; $D = Read-Design $text; [IO.File]::WriteAllText($LastGood, $text) }
catch { Write-Log "norton.html can't be used: $($_.Exception.Message)"; if (-not (Test-Path $LastGood)) { throw }; $D = Read-Design ([IO.File]::ReadAllText($LastGood)) }
$DesignTime = (Get-Item $DesignFile).LastWriteTimeUtc
function Get-Words([string]$s) { $s.Replace('{name}', $D.look.name) }
$Phrases = @($D.does.phrases.ToLower() -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
if (-not $MinConfidence) { $MinConfidence = $D.does.sensitivity }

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
function Test-Wake($result) { $result -and $result.Grammar.Name -eq 'wake' -and $result.Confidence -ge $MinConfidence }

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
  <Button x:Name="Cat" Cursor="Hand"><Button.Template><ControlTemplate TargetType="Button"><ContentPresenter/></ControlTemplate></Button.Template><Image x:Name="Picture" Stretch="Fill" SnapsToDevicePixels="True" RenderOptions.BitmapScalingMode="NearestNeighbor" RenderTransformOrigin="0.5,0.5"><Image.RenderTransform><ScaleTransform x:Name="Turn"/></Image.RenderTransform></Image></Button>
</Window>
'@
$catWin = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))

# The cloud over his head. {{size.gap}} and the like are filled in from the design system.
$ButtonIds = @($D.button.PSObject.Properties.Name)
$buttons = foreach ($id in $ButtonIds) {
    $b = $D.button.$id; $colours = switch ($b.kind) { 'action' { $D.color.action, $D.color.onAction } 'danger' { $D.color.danger, $D.color.text } default { $D.color.button, $D.color.text } }
    '<Button x:Name="{0}" Tag="&#x{1};" Content="{2}" Background="{3}" Foreground="{4}"/>' -f $id, $(if ($b.icon -match '^[0-9A-Fa-f]{4}$') { $b.icon } else { '0020' }), [Security.SecurityElement]::Escape($b.label), $colours[0], $colours[1]
}
$text = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Norton's cloud" WindowStyle="None" AllowsTransparency="True" Background="Transparent" Topmost="True" SizeToContent="WidthAndHeight"
        ShowInTaskbar="False" ShowActivated="False" ResizeMode="NoResize" FontFamily="{{type.family}}" FontSize="{{type.button}}">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Height" Value="{{size.button}}"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Padding" Value="{{size.buttonPad}},0"/><Setter Property="Margin" Value="0,0,{{size.gap}},0"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Grid><Border Background="{TemplateBinding Background}" CornerRadius="{{size.buttonRadius}}"/><Border x:Name="Over" Background="{{color.text}}" Opacity="0" CornerRadius="{{size.buttonRadius}}"/>
          <StackPanel Orientation="Horizontal" Margin="{TemplateBinding Padding}" HorizontalAlignment="Center">
            <TextBlock Text="{TemplateBinding Tag}" FontFamily="{{type.icons}}" FontSize="{{size.icon}}" VerticalAlignment="Center" Margin="0,0,7,0"/>
            <ContentPresenter VerticalAlignment="Center"/></StackPanel></Grid>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Over" Property="Opacity" Value="0.14"/></Trigger>
          <Trigger Property="IsPressed" Value="True"><Setter TargetName="Over" Property="Opacity" Value="0.26"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
  </Window.Resources>
  <StackPanel x:Name="Stage" Margin="6,6,6,0">
    <Border Background="{{color.cloud}}" BorderBrush="{{color.border}}" BorderThickness="1" CornerRadius="{{size.cloudRadius}}" Padding="{{size.cloudX}},{{size.cloudY}}">
      <StackPanel>
        <StackPanel Orientation="Horizontal">
          <Ellipse x:Name="Dot" Width="{{size.dot}}" Height="{{size.dot}}" Fill="{{color.live}}" Margin="0,2,8,0" VerticalAlignment="Center"/>
          <TextBlock x:Name="Line" Foreground="{{color.text}}" FontSize="{{type.title}}" FontWeight="SemiBold" AutomationProperties.LiveSetting="Assertive"/>
        </StackPanel>
        <TextBlock x:Name="Sub" Foreground="{{color.quiet}}" FontSize="{{type.small}}" Margin="0,2,0,0" MaxWidth="{{size.wordsWidth}}" TextWrapping="Wrap" HorizontalAlignment="Left"/>
        <TextBlock x:Name="Words" Foreground="{{color.text}}" FontSize="{{type.words}}" Margin="0,8,0,0" Width="{{size.wordsWidth}}" TextWrapping="Wrap" HorizontalAlignment="Left"/>
        <StackPanel x:Name="Row" Orientation="Horizontal" Margin="0,{{size.row}},-{{size.gap}},0">BUTTONS</StackPanel>
      </StackPanel>
    </Border>
    <Path x:Name="Tail" Data="M 0,0 C 5,5 6,10 2,15 C 12,13 19,8 22,0 Z" Fill="{{color.cloud}}" HorizontalAlignment="Left" Margin="0,-1,0,0"/>
  </StackPanel>
</Window>
'@
$text = [regex]::Replace($text, '\{\{(\w+)\.(\w+)\}\}', { param($m) $v = $D.($m.Groups[1].Value).($m.Groups[2].Value); [Security.SecurityElement]::Escape([Convert]::ToString($v, [Globalization.CultureInfo]::InvariantCulture)) })
[xml]$xaml = $text.Replace('BUTTONS', $buttons -join '')
$cloud = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ui = @{ Turn = $catWin.FindName('Turn'); Cat = $catWin.FindName('Cat'); Picture = $catWin.FindName('Picture') }
foreach ($n in @('Stage', 'Dot', 'Line', 'Sub', 'Words', 'Row', 'Tail') + $ButtonIds) { $ui[$n] = $cloud.FindName($n) }
foreach ($w in $catWin, $cloud) { $w.Add_SourceInitialized({ param($s, $a) [Desk]::SetKind((New-Object System.Windows.Interop.WindowInteropHelper $s).Handle, 0x08000080) }) }   # clickable, but a click never takes focus from what you're doing

$g = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $Scale = $g.DpiX / 96; $g.Dispose()
# His drawings: one picture with every frame of every pose, made by norton.html. One of his pixels is a whole number of screen pixels, so he stays crisp.
$Built = $D.built; $Size = [math]::Max(1, [math]::Round($D.look.size * $Scale)) / $Scale; $sheetBytes = [Convert]::FromBase64String($Built.sheet)
$Sheet = New-Object System.Windows.Media.Imaging.BitmapImage; $Sheet.BeginInit(); $Sheet.CacheOption = 'OnLoad'; $Sheet.StreamSource = New-Object IO.MemoryStream (, $sheetBytes); $Sheet.EndInit(); $Sheet.Freeze()
$Frames = @{}
function Get-Frame([int]$i) {
    if (-not $Frames.ContainsKey($i)) { $f = New-Object System.Windows.Media.Imaging.CroppedBitmap $Sheet, (New-Object System.Windows.Int32Rect (($i % $Built.across) * $Built.w), ([math]::Floor($i / $Built.across) * $Built.h), $Built.w, $Built.h); $f.Freeze(); $Frames[$i] = $f }
    $Frames[$i]
}
$CatW = $Built.w * $Size; $CatH = $Built.h * $Size; $ui.Picture.Width = $CatW; $ui.Picture.Height = $CatH
$Body = 40 * $Size; $Tall = 46 * $Size; $Edge = $Body * 0.6      # how much of the frame is cat. Edge: how near he walks to the end of a ledge
$Sink = @{}; $Cycle = @{}      # for each pose: how far the frame hangs below his ledge, and how long one round takes. Steps are timed to the ground they cover, so his feet don't slide.
foreach ($p in $D.pose.PSObject.Properties) { $Sink[$p.Name] = $Built.drop.($p.Name) * $Size; $Cycle[$p.Name] = $(if ($p.Value.stride) { $p.Value.stride * $Size * 1000 / [math]::Max(1, $(if ($p.Name -eq 'run') { $D.motion.runSpeed } else { $D.motion.walkSpeed })) } else { $p.Value.ms }) }
$Does = $D.does; $Go = $D.motion

function Get-Area { [System.Windows.SystemParameters]::WorkArea }      # ponytail: main screen only; other screens need their own floor and edges
function Get-Mouse { $p = [System.Windows.Forms.Cursor]::Position; @(($p.X / $Scale), ($p.Y / $Scale)) }
function Test-Luck([double]$percent) { $Dice.NextDouble() * 100 -lt $percent }
$Dice = New-Object Random; $a = Get-Area
# x, y: where his feet are. on: the window he stands on (0 = the taskbar), and win: its left, top, right. plan: what he is going to do, one step at a time.
$cat = @{ x = $a.Right - $CatW; y = $a.Bottom; on = [IntPtr]::Zero; from = $a.Left; to = $a.Right; win = $null; plan = New-Object Collections.ArrayList; act = $null; until = (Get-Date).AddSeconds(6); nap = $false
          flip = $false; pose = ''; poseAt = Get-Date; sink = 0; through = $false; drag = $null; still = $false; hidden = $false; covered = $false; mood = 'idle'; phrase = $true; talking = $false; mouth = 0; heardAt = [datetime]::MinValue; open = $false; closeAt = $null; pic = ''
          last = Get-Date; mouse = @(0, 0); mouseAt = [datetime]::MinValue; mouseSpeed = 0; playAfter = (Get-Date).AddSeconds(3); zoomUntil = [datetime]::MinValue; tired = $false; zoomAt = (Get-Date).AddMinutes($Go.zoomEvery * (0.5 + $Dice.NextDouble())); lookAt = [datetime]::MinValue; scaredAt = [datetime]::MinValue; corner = $false }

function Set-Picture([string]$pose, [bool]$shut = $false, [bool]$mouth = $false, [double]$part = -1) {      # part: 0 to 1 for a pose that is played once, like a jump
    $now = Get-Date; $p = $D.pose.$pose; $n = $p.frames; if ($pose -ne $cat.pose) { $cat.pose = $pose; $cat.poseAt = $now }
    $f = $(if ($Calm) { 0 } elseif ($part -ge 0) { [int][math]::Floor([math]::Min(0.999, $part) * $n) } else { [int][math]::Floor((($now - $cat.poseAt).TotalMilliseconds / $Cycle[$pose] % 1) * $n) })
    $key = $pose; if ($pose -eq 'sit' -and ($shut -or $mouth)) { $key = 'sit-' + $(if ($shut) { 's' }) + $(if ($mouth) { 'o' }) }
    $i = $Built.at.$key + $f; if ("$i$($cat.flip)" -eq $cat.pic) { return }
    $cat.pic = "$i$($cat.flip)"; $ui.Picture.Source = Get-Frame $i; $ui.Turn.ScaleX = $(if ($cat.flip) { -1 } else { 1 })
    if ($cat.sink -ne $Sink[$pose]) { $cat.sink = $Sink[$pose]; Move-Windows }
}
function Get-Pace([string]$pose) { [math]::Max(16, [math]::Min(200, $Cycle[$pose] / $D.pose.$pose.frames)) }      # how often he needs a new drawing
function Set-Beat([int]$ms) { if ($beat.Interval.TotalMilliseconds -ne $ms) { $beat.Interval = [TimeSpan]::FromMilliseconds($ms) } }
function Set-Through([bool]$on) { if ($on -ne $cat.through) { $cat.through = $on; [Desk]::SetThrough((New-Object System.Windows.Interop.WindowInteropHelper $catWin).Handle, $on) } }      # clicks fall through him to the button he is licking
function Move-Windows {
    $catWin.Left = [math]::Round($cat.x - $CatW / 2); $catWin.Top = [math]::Round($cat.y - $CatH + $cat.sink)
    if (-not $cloud.IsVisible) { return }
    $area = Get-Area; $w = $cloud.ActualWidth; $h = $cloud.ActualHeight; $top = $cat.y - $Tall - $h - 6
    $beside = $top -lt $area.Top                   # no room over his head (he is up near the top): the cloud goes next to him
    $left = $(if (-not $beside) { $cat.x - $w * 0.62 } elseif ($cat.x + $Body * 0.7 + $w -lt $area.Right) { $cat.x + $Body * 0.7 } else { $cat.x - $Body * 0.7 - $w })
    $left = [math]::Max($area.Left, [math]::Min($area.Right - $w, $left))
    $ui.Tail.Opacity = [int](-not $beside); $ui.Tail.Margin = "$([math]::Round([math]::Max(24, [math]::Min($w - 60, $cat.x - $left - 24)))),-1,0,0"
    $cloud.Left = [math]::Round($left); $cloud.Top = [math]::Round([math]::Max($area.Top, $top))
}
$cloud.Add_SizeChanged({ Move-Windows })

function Set-Cloud([bool]$open, [int]$seconds = 0) {
    if (-not $open -and $cat.mood -eq 'failed') { $cat.mood = 'idle'; $cat.until = (Get-Date).AddSeconds(8) }      # you have seen it: back to normal
    $cat.open = $open; $cat.closeAt = $(if ($seconds) { (Get-Date).AddSeconds($seconds) } else { $null })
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
        'idle' { if ($cat.phrase) { 'idle' } else { 'deaf' } }
        default { $cat.mood }
    }
}
function Update-Cloud {
    $s = $D.state.(Get-StateKey); $line = Get-Words $s.line; $sub = Get-Words "$($s.sub)"
    $see = { param($yes) if ($yes) { 'Visible' } else { 'Collapsed' } }
    $ui.Dot.Visibility = & $see $s.live
    $ui.Sub.Text = $sub; $ui.Sub.Visibility = & $see $sub
    $ui.Words.Visibility = & $see ($s.live -and $cat.open -and $ui.Words.Text)
    $show = @($s.buttons); $ui.Row.Visibility = & $see $show.Count
    foreach ($id in $ButtonIds) { $ui[$id].Visibility = & $see ($show -contains $id) }
    if ($ui.Line.Text -ne $line) {
        $ui.Line.Text = $line
        $peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($ui.Line); if ($peer) { $peer.RaiseAutomationEvent('LiveRegionChanged') }
    }
    [System.Windows.Automation.AutomationProperties]::SetName($ui.Cat, "$($D.look.name). $line. " + $(if ($cat.open) { 'Close his cloud' } else { 'Open his cloud' }))
}
function Set-Words([string]$words) {      # Claude's words, the newest end of them
    if ($words.Length -gt 170) { $words = $words.Substring($words.Length - 170); $words = '...' + $words.Substring([math]::Max(0, $words.IndexOf(' '))) }
    if ($ui.Words.Text -ne $words) { $ui.Words.Text = $words; Update-Cloud }
}
function Set-Mood([string]$mood) {      # idle | starting | live | muted | failed
    if ($mood -eq $cat.mood) { return }
    $was = $cat.mood; $cat.mood = $mood; $cat.talking = $false; $cat.mouth = 0; Stop-Plan 8
    if ($mood -eq 'idle') { $ui.Words.Text = ''; Set-Cloud $false }
    elseif ($mood -eq 'failed') { Set-Cloud $true 12 }
    elseif ($mood -eq 'starting') { Set-Cloud $true }
    elseif ($was -in 'idle', 'failed', 'starting') { Set-Cloud ([bool]$Does.openOnCall) }      # a call opens the cloud by itself, unless you turned that off; tapping him folds it
    else { Set-Cloud $cat.open }
    Show-Cat
}
function Show-Cat {      # hidden by you, or a full-screen film: he goes away. During a call he always shows.
    $show = $cat.mood -ne 'idle' -or -not ($cat.hidden -or $cat.covered)
    if ($show -and -not $catWin.IsVisible) { $catWin.Show(); Move-Windows } elseif (-not $show -and $catWin.IsVisible) { Set-Cloud $false; $catWin.Hide() }
}

# ---- what he does. A plan is a list of steps: go (along his ledge), hop (to another), fall, pose (hold one), corner and play.
function Stop-Plan([double]$rest = 4) { if ($cat.act -and $cat.act.do -in 'hop', 'fall') { $cat.plan.Clear() } else { $cat.plan.Clear(); $cat.act = $null }; $cat.corner = $false; $cat.nap = $false; $cat.zoomUntil = [datetime]::MinValue; Set-Through $false; $cat.until = (Get-Date).AddSeconds($rest) }
function Set-Plan([object[]]$steps) { Stop-Plan; foreach ($s in $steps) { [void]$cat.plan.Add($s) } }
function Get-Perches { @([Desk]::Perches($PID, 220 * $Scale, ((Get-Area).Top + $Tall) * $Scale, ((Get-Area).Bottom - 60) * $Scale)) }
function Stand-On($perch) {      # $null = the taskbar
    $area = Get-Area; $w = $(if ($perch) { [Desk]::TopOf($perch.Window) })
    if ($w) { $cat.on = $perch.Window; $cat.win = $w; $cat.from = $perch.Left / $Scale; $cat.to = $perch.Right / $Scale; $cat.y = $w[1] / $Scale }
    else { $cat.on = [IntPtr]::Zero; $cat.win = $null; $cat.from = $area.Left; $cat.to = $area.Right; $cat.y = $area.Bottom }
    $cat.x = [math]::Max($cat.from + $Edge * 0.6, [math]::Min($cat.to - $Edge * 0.6, $cat.x)); Move-Windows
}
function Get-Below {      # the first edge under his feet, or $null for the taskbar
    Get-Perches | Where-Object { $_.Top / $Scale -ge $cat.y - 4 -and $cat.x -gt $_.Left / $Scale + 20 -and $cat.x -lt $_.Right / $Scale - 20 -and $_.Window -ne $cat.on } | Sort-Object Top | Select-Object -First 1
}
function New-Hop($perch) { @{ do = 'hop'; perch = $perch } }
function Get-RunAway { $area = Get-Area; $far = 260 + $Dice.Next(260); if ($cat.x + $far -gt $area.Right - $Edge -or ($cat.x - $far -gt $area.Left + $Edge -and $Dice.Next(2))) { $far = -$far }; @{ do = 'go'; by = $far; run = $true } }
function Start-Scare([bool]$gone) {      # his window went away: jump out of his skin and run. It only moved: puff up and hang on.
    $cat.scaredAt = Get-Date
    if ($gone) { Set-Plan $(if ($Does.scare) { @{ do = 'pose'; pose = 'scare'; s = 0.4 }, @{ do = 'fall' }, (Get-RunAway), @{ do = 'pose'; pose = 'scare'; s = 0.7 } } else { , @{ do = 'fall' } }) }
    elseif ($cat.corner -and $Does.fall -and (Test-Luck $Go.fallChance)) { Start-Slip }
    elseif ($Does.scare) { Set-Plan @(@{ do = 'pose'; pose = 'scare'; s = 0.8 }) }
}
function Start-Slip { $out = $(if ($cat.x -gt ($cat.from + $cat.to) / 2) { 1 } else { -1 }); Set-Plan @(@{ do = 'pose'; pose = 'scare'; s = 0.25 }, @{ do = 'fall'; out = $out }, @{ do = 'pose'; pose = 'sit'; shut = $true; s = 1.2 }) }
function Start-Zoomies { if ($Calm -or $cat.mood -ne 'idle') { return }; Set-Cloud $false; Set-Plan @(@{ do = 'pose'; pose = 'scare'; s = 0.3 }); $cat.zoomUntil = (Get-Date).AddSeconds($Go.zoomFor); $cat.until = $cat.zoomUntil.AddSeconds(2); $cat.tired = $true; $cat.zoomAt = (Get-Date).AddMinutes($Go.zoomEvery * (0.5 + $Dice.NextDouble())) }
function Choose-Next {
    $now = Get-Date; $rest = $Go.restMin + ($Go.restMax - $Go.restMin) * $Dice.NextDouble(); $cat.until = $now.AddSeconds($rest)
    if ($Calm) { return }
    if ($cat.nap) { $cat.nap = $false; Set-Plan @(@{ do = 'pose'; pose = 'stretch'; s = $D.pose.stretch.ms / 1000; once = $true }); $cat.until = $now.AddSeconds($rest); return }
    if ($cat.tired) { $cat.tired = $false; if ($Does.nap) { $cat.nap = $true; $cat.until = $now.AddSeconds($Go.napMin); return } }      # after zoomies he drops
    if ($Does.zoomies -and -not $cat.still -and $now -ge $cat.zoomAt) { Start-Zoomies; return }
    $can = @(); if ($Does.nap) { $can += 'nap' }; if ($Does.wash) { $can += 'wash', 'wash' }
    if (-not $cat.still) {
        if ($Does.walk) { $can += 'walk', 'walk', 'walk' }
        if ($Does.climb) { $can += 'climb', 'climb' }
        if ($cat.win) { $end = $cat.win[2] / $Scale; if ($Does.lick -and $cat.to -ge $end - 1) { $can += 'lick', 'lick' }; if ($Does.corner) { $can += 'corner', 'corner' } }
    }
    if (-not $can.Count) { return }
    switch ($can[$Dice.Next($can.Count)]) {
        'nap' { $cat.nap = $true; $cat.until = $now.AddSeconds($Go.napMin + ($Go.napMax - $Go.napMin) * $Dice.NextDouble()) }
        'wash' { Set-Plan @(@{ do = 'pose'; pose = 'wash'; s = 4 * $D.pose.wash.ms / 1000 }); $cat.until = $now.AddSeconds($rest + 4) }
        'walk' { $far = $Dice.Next(120, 520); if ($Dice.Next(2)) { $far = -$far }; Set-Plan @(@{ do = 'go'; by = $far }); $cat.until = $now.AddSeconds($rest) }
        'climb' {
            $all = @(Get-Perches | Where-Object { $_.Window -ne $cat.on }); $to = $null
            if ($all.Count -and ($cat.on -eq [IntPtr]::Zero -or $Dice.Next(2))) { $to = $all[$Dice.Next($all.Count)] } elseif ($cat.on -eq [IntPtr]::Zero) { return }
            Set-Plan @((New-Hop $to)); $cat.until = $now.AddSeconds([math]::Min($rest, 8))
        }
        'lick' { Start-Lick }
        'corner' { Start-Corner }
    }
}
function Start-Lick {      # Windows' own buttons are 46 wide: close is the last, minimise the third from the end. His tongue is a little right of his middle.
    $button = $(if ($Dice.Next(2)) { 23 } else { 115 }); Set-Plan @(@{ do = 'go'; x = $cat.win[2] / $Scale - $button - $Built.tongue * $Size; free = $true }, @{ do = 'pose'; pose = 'lick'; s = 5; through = $true }, @{ do = 'go'; by = -90 })
}
function Start-Corner { $right = [bool]$Dice.Next(2); Set-Plan @(@{ do = 'go'; x = $(if ($right) { $cat.to - $Edge * 0.6 } else { $cat.from + $Edge * 0.6 }); free = $true }, @{ do = 'corner'; right = $right; s = 6 }) }

function Step-Act([datetime]$now, [double]$dt) {      # one moment of the step he is on. $true while there is one.
    if (-not $cat.act) {
        if (-not $cat.plan.Count -and $now -lt $cat.zoomUntil) {      # zoomies: another dash or another leap
            $all = @(Get-Perches | Where-Object { $_.Window -ne $cat.on })
            if ($Does.climb -and $Dice.Next(5) -lt 2 -and ($all.Count -or $cat.on -ne [IntPtr]::Zero)) { [void]$cat.plan.Add((New-Hop $(if ($all.Count -and $Dice.Next(3)) { $all[$Dice.Next($all.Count)] } else { $null }))) }
            else { $far = 260 + $Dice.Next(380); if ($cat.x -gt ($cat.from + $cat.to) / 2) { $far = -$far }; [void]$cat.plan.Add(@{ do = 'go'; by = $far; run = $true; dash = $true }) }
        }
        if (-not $cat.plan.Count) { return $false }
        $s = $cat.act = $cat.plan[0]; $cat.plan.RemoveAt(0); $s.at = $now; $cat.corner = $s.do -eq 'corner'; Set-Through ([bool]$s.through)
        if ($s.do -eq 'go') {
            if ($null -ne $s.by) { $s.x = $cat.x + $s.by; if ($s.x -gt $cat.to - $Edge -or $s.x -lt $cat.from + $Edge) { $s.x = $cat.x - $s.by } }
            if (-not $s.free) { $s.x = [math]::Max($cat.from + $Edge, [math]::Min($cat.to - $Edge, $s.x)) }
        } elseif ($s.do -in 'hop', 'fall') {
            $s.x0 = $cat.x; $s.y0 = $cat.y; $s.x1 = $cat.x
            if ($s.out) { $s.x1 = [math]::Max((Get-Area).Left + $Edge, [math]::Min((Get-Area).Right - $Edge, $cat.x + $s.out * $Body * 1.1)); $cat.x = $s.x1; $s.perch = Get-Below; $cat.x = $s.x0 } elseif ($s.do -eq 'fall') { $s.perch = Get-Below }
            if ($s.perch) { $s.x1 = [math]::Max($s.perch.Left / $Scale + $Edge, [math]::Min($s.perch.Right / $Scale - $Edge, $s.x1)); $s.y1 = $s.perch.Top / $Scale } else { $s.y1 = (Get-Area).Bottom }
            $s.ms = [math]::Min(1000, 440 + [math]::Abs($s.y1 - $s.y0) * 0.6 + [math]::Abs($s.x1 - $s.x0) * 0.35); if ($now -lt $cat.zoomUntil) { $s.ms *= 0.8 }; if ($Calm) { $s.ms = 1 }
            if ([math]::Abs($s.x1 - $s.x0) -gt 4) { $cat.flip = $s.x1 -lt $s.x0 }
        }
    }
    $s = $cat.act; $since = ($now - $s.at).TotalSeconds
    switch ($s.do) {
        'go' {
            if (-not $s.run -and (Test-Touch)) { Set-Beat 60; Set-Picture 'sit'; $s.at = $now; return $true }      # you are reaching for him: he waits
            $step = $dt * $(if ($s.run) { $Go.runSpeed } else { $Go.walkSpeed }); $left = $s.x - $cat.x; Set-Beat 16
            if ([math]::Abs($left) -le [math]::Max($step, 1) -or $since -gt 30 -or ($s.dash -and $now -gt $cat.zoomUntil)) { if ([math]::Abs($left) -le $step + 1) { $cat.x = $s.x }; $cat.act = $null } else { $cat.flip = $left -lt 0; $cat.x += [math]::Sign($left) * $step; Set-Picture $(if ($s.run) { 'run' } else { 'walk' }) }
            Move-Windows
        }
        { $_ -in 'hop', 'fall' } {
            # a hop starts and ends with a crouch, so he only leaves the ground after the first bit of it
            Set-Beat 16; $all = [math]::Min(1, $since * 1000 / $s.ms); $t = $(if ($s.do -eq 'hop') { [math]::Max(0, [math]::Min(1, ($all - 0.13) / 0.74)) } else { $all }); $down = $s.y1 -ge $s.y0; $lift = $(if ($s.do -eq 'fall') { 0 } elseif ($down) { 16 } else { 46 })
            $cat.x = $s.x0 + ($s.x1 - $s.x0) * $t; $cat.y = $s.y0 + ($s.y1 - $s.y0) * $(if ($down) { $t * $t } else { 1 - (1 - $t) * (1 - $t) }) - $lift * [math]::Sin($t * [math]::PI)
            if ($s.do -eq 'fall') { Set-Picture 'fall' } else { Set-Picture 'jump' $false $false $all }
            if ($all -ge 1) { $cat.act = $null; Stand-On $s.perch } else { Move-Windows }
        }
        'pose' { Set-Beat (Get-Pace $s.pose); Set-Picture $s.pose ([bool]$s.shut) $false $(if ($s.once) { $since / $s.s } else { -1 }); if ($s.pose -eq 'lick') { $cat.flip = $false; if (Test-Touch) { Stop-Plan 3; Set-Picture 'sit'; return $true } }; if ($since -ge $s.s) { $cat.act = $null; Set-Through $false } }
        'corner' {      # batting at the corner. Brush past him fast, or knock the window, and he may slip.
            Set-Beat 33; $cat.flip = -not $s.right; Set-Picture $(if ($since % 3 -lt 2.2) { 'play' } else { 'sit' })
            if (-not $s.poked -and $cat.mouseSpeed -gt 1100 -and (Test-Touch)) { $s.poked = $true; if ($Does.fall -and (Test-Luck $Go.fallChance)) { Start-Slip; return $true } }
            if ($since -ge $s.s) { $cat.act = $null; $cat.corner = $false }
        }
        'play' {      # after the cursor, along his own ledge, until his paw reaches it. Under the cursor he holds still, so a tap always lands.
            Set-Beat 16; $d = $cat.mouse[0] - $cat.x; $reach = 27 * $Size
            if (Test-Touch) { Set-Picture 'sit' }
            elseif ([math]::Abs($d) -gt $reach + 8) {
                $to = [math]::Max($cat.from + $Edge, [math]::Min($cat.to - $Edge, $cat.x + [math]::Sign($d) * [math]::Min($dt * $Go.runSpeed * 0.5, [math]::Abs($d) - $reach))); $cat.flip = $d -lt 0
                if ([math]::Abs($to - $cat.x) -gt 0.5) { $cat.x = $to; Set-Picture 'run'; Move-Windows } else { Set-Picture 'play' }
            } else { $cat.flip = $d -lt 0; Set-Picture 'play' }
            if ($since -ge $Go.playFor -or ($now - $cat.mouseAt).TotalSeconds -gt 2 -or -not (Test-Near 1.6)) { $cat.act = $null; $cat.playAfter = $now.AddSeconds($Go.playPause) }
        }
    }
    $true
}
function Test-Touch { [math]::Abs($cat.mouse[0] - $cat.x) -lt $Body * 0.42 -and $cat.mouse[1] -gt $cat.y - $Tall -and $cat.mouse[1] -lt $cat.y + 16 }
function Test-Near([double]$by = 1) { [math]::Sqrt([math]::Pow($cat.mouse[0] - $cat.x, 2) + [math]::Pow($cat.mouse[1] - ($cat.y - $Tall / 2), 2)) -lt $Go.playReach * $by }

function Step-Cat {
    $now = Get-Date; $dt = [math]::Min(0.1, [math]::Max(0.001, ($now - $cat.last).TotalSeconds)); $gap = ($now - $cat.last).TotalSeconds; $cat.last = $now
    if ($cat.closeAt -and $now -ge $cat.closeAt) { if ($cloud.IsMouseOver) { $cat.closeAt = $now.AddSeconds(3) } else { Set-Cloud $false } }
    $slow = $now -ge $cat.lookAt; if ($slow) { $cat.lookAt = $now.AddMilliseconds(600); $full = $Does.hideFullScreen -and [Desk]::FullScreen(); if ($full -ne $cat.covered) { $cat.covered = $full; Show-Cat } }
    if (-not $catWin.IsVisible) { Set-Beat 250; return }
    if ($cat.drag) { Set-Beat 33; Set-Picture 'fall'; return }
    $m = Get-Mouse; $moved = [math]::Sqrt([math]::Pow($m[0] - $cat.mouse[0], 2) + [math]::Pow($m[1] - $cat.mouse[1], 2)); $cat.mouse = $m; $cat.mouseSpeed = $moved / [math]::Max(0.01, $gap); if ($moved -gt 2) { $cat.mouseAt = $now }
    $air = $cat.act -and $cat.act.do -in 'hop', 'fall'
    if (-not $air) {      # the ledge under him: he rides along when it moves, and notices when it changes
        if ($cat.win) {
            $w = [Desk]::TopOf($cat.on); $area = Get-Area; $was = $cat.win
            if (-not $w -or $w[1] / $Scale -lt $area.Top + $Tall * 0.8 -or $w[1] / $Scale -gt $area.Bottom - 30) { $cat.win = $null; $cat.on = [IntPtr]::Zero; $cat.from = $area.Left; $cat.to = $area.Right; Start-Scare $true }
            elseif ($w[0] -ne $was[0] -or $w[1] -ne $was[1] -or $w[2] -ne $was[2]) {
                $dx = ($w[0] - $was[0]) / $Scale; $cat.win = $w; $cat.x += $dx; $cat.from += $dx; $cat.to += $dx + (($w[2] - $w[0]) - ($was[2] - $was[0])) / $Scale; $cat.y = $w[1] / $Scale
                $cat.x = [math]::Max($cat.from + $Edge * 0.6, [math]::Min($cat.to - $Edge * 0.6, $cat.x)); if ($cat.act -and $null -ne $cat.act.x) { $cat.act.x += $dx }; Move-Windows
                if ($cat.mood -eq 'idle' -and ($now - $cat.scaredAt).TotalSeconds -gt 3) { Start-Scare $false }
            } elseif ($slow) {      # is something in front of him now?
                $p = Get-Perches | Where-Object { $_.Window -eq $cat.on -and $cat.x -ge $_.Left / $Scale -and $cat.x -le $_.Right / $Scale } | Select-Object -First 1
                if ($p) { $cat.from = $p.Left / $Scale; $cat.to = $p.Right / $Scale } else { Set-Plan @(@{ do = 'fall' }) }
            }
        } elseif ($cat.y -ne (Get-Area).Bottom -and -not $cat.act -and -not $cat.plan.Count) { Stand-On $null }      # the taskbar moved
    }
    $blink = $Does.blink -and -not $Calm -and ([DateTime]::UtcNow.Ticks / 10000) % ($Go.blinkEvery * 1000) -lt 200
    if ($cat.mood -ne 'idle') {
        if ($cat.act -or $cat.plan.Count) { if (Step-Act $now $dt) { return } }
        Set-Beat 80; $cat.flip = $false; Set-Picture 'sit' $blink ([bool]$cat.mouth); return
    }
    if ($cat.act -or $cat.plan.Count -or $now -lt $cat.zoomUntil) { if (Step-Act $now $dt) { return } }
    Set-Beat 110
    if ($cat.open) { Set-Picture 'sit' $blink; return }
    if ($Does.play -and -not $Calm -and -not $cat.still -and $now -ge $cat.playAfter -and $moved -gt 6 -and (Test-Near) -and -not (Test-Touch)) { Set-Plan @(@{ do = 'play' }); return }
    if ($now -ge $cat.until -and -not $cat.nap -and (Test-Touch)) { $cat.until = $now.AddSeconds(1.5) }      # never off just as you go to tap him
    if ($now -ge $cat.until) { Choose-Next }
    if ($cat.nap) { Set-Picture 'nap' } else { Set-Picture 'sit' $blink }
}
function Set-Voice([double]$level) {      # how loud Claude is now -> his mouth. A short pause between words isn't the end of talking.
    $now = Get-Date; $cat.mouth = [int]($cat.mood -in 'live', 'muted' -and $level -ge 0.02)
    if ($cat.mouth) { $cat.heardAt = $now }
    $talking = $cat.mood -in 'live', 'muted' -and ($now - $cat.heardAt).TotalMilliseconds -lt 900
    if ($talking -ne $cat.talking) { $cat.talking = $talking; Update-Cloud }
}
$beat = New-Object System.Windows.Threading.DispatcherTimer; $beat.Interval = [TimeSpan]::FromMilliseconds(100)
$beat.Add_Tick({ try { Step-Cat } catch { Write-Log "cat error: $($_.Exception.Message) line $($_.InvocationInfo.ScriptLineNumber)" } })

# A tap opens or folds the cloud. A drag picks him up; he lands on whatever is under him when you let go.
$ui.Cat.Add_PreviewMouseLeftButtonDown({ $p = [System.Windows.Forms.Cursor]::Position; $cat.press = @{ x = $p.X; y = $p.Y; cx = $cat.x; cy = $cat.y }; $cat.dragged = $false })
$ui.Cat.Add_PreviewMouseMove({ param($s, $e)
    if ($e.LeftButton -ne 'Pressed' -or -not $cat.press) { return }
    $p = [System.Windows.Forms.Cursor]::Position; $dx = $p.X - $cat.press.x; $dy = $p.Y - $cat.press.y
    if (-not $cat.drag -and [math]::Abs($dx) + [math]::Abs($dy) -lt 7) { return }
    if (-not $cat.drag) { Stop-Plan; $cat.act = $null; $cat.drag = $true; $cat.dragged = $true }; $area = Get-Area
    $cat.x = [math]::Max($area.Left + $Edge, [math]::Min($area.Right - $Edge, $cat.press.cx + $dx / $Scale)); $cat.y = [math]::Max($area.Top + $Tall, [math]::Min($area.Bottom, $cat.press.cy + $dy / $Scale)); Move-Windows })
$letGo = { $cat.press = $null; if ($cat.drag) { $cat.drag = $null; $cat.on = [IntPtr]::Zero; $cat.win = $null; Set-Plan @(@{ do = 'fall' }); $cat.playAfter = (Get-Date).AddSeconds(5) } }
$ui.Cat.Add_PreviewMouseLeftButtonUp($letGo); $ui.Cat.Add_LostMouseCapture($letGo)
$ui.Cat.Add_Click({ if ($cat.dragged) { $cat.dragged = $false; return }
    $slip = $cat.corner -and $Does.fall -and (Test-Luck $Go.fallChance); if ($slip) { Start-Slip } elseif (-not $cat.act -or $cat.act.do -notin 'hop', 'fall') { Stop-Plan 8 }      # at a corner a tap can knock him off; the cloud opens all the same
    $cat.playAfter = (Get-Date).AddSeconds($Go.playPause); Set-Cloud (-not $cat.open) $(if (-not $cat.open -and $cat.mood -eq 'idle') { $Go.closeAfter } else { 0 }) })
function Set-Still([bool]$still) { $cat.still = $still; Stop-Plan $(if ($still) { 30 } else { 2 }) }

if ($Demo -or $Snapshot) {
    if ($Snapshot) { New-Item -ItemType Directory -Force $Snapshot | Out-Null }
    function Save-Shot([string]$name, [string]$back = '#CFD9DC') {      # both windows as they sit together, on a plain ground
        if (-not $Snapshot) { return }
        $l = $catWin.Left; $t = $catWin.Top; $r = $l + $CatW; $b = $t + $CatH
        if ($cloud.IsVisible) { $l = [math]::Min($l, $cloud.Left); $t = [math]::Min($t, $cloud.Top); $r = [math]::Max($r, $cloud.Left + $cloud.ActualWidth); $b = [math]::Max($b, $cloud.Top + $cloud.ActualHeight) }
        $v = New-Object System.Windows.Media.DrawingVisual; [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($v, 'NearestNeighbor'); $c = $v.RenderOpen()
        $c.DrawRectangle((New-Object System.Windows.Media.BrushConverter).ConvertFromString($back), $null, (New-Object System.Windows.Rect 0, 0, ($r - $l + 24), ($b - $t + 24)))
        $c.DrawImage($ui.Picture.Source, (New-Object System.Windows.Rect ($catWin.Left - $l + 12), ($catWin.Top - $t + 12), $CatW, $CatH))
        if ($cloud.IsVisible) { $c.DrawRectangle((New-Object System.Windows.Media.VisualBrush $cloud.Content -Property @{ Stretch = 'None'; AlignmentX = 'Left'; AlignmentY = 'Top' }), $null, (New-Object System.Windows.Rect ($cloud.Left - $l + 18), ($cloud.Top - $t + 18), ($cloud.ActualWidth), ($cloud.ActualHeight))) }
        $c.Close()
        $bmp = New-Object System.Windows.Media.Imaging.RenderTargetBitmap ([int](($r - $l + 24) * 2)), ([int](($b - $t + 24) * 2)), 192, 192, ([System.Windows.Media.PixelFormats]::Pbgra32); $bmp.Render($v)
        $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder; $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($bmp))
        $fs = [IO.File]::Create((Join-Path $Snapshot "$name.png")); $enc.Save($fs); $fs.Close()
    }
    $say = "Here's the plan: I'll fix the loader first, then we can look at the colours together."; $Does.play = $false; $Go.restMin = $Go.restMax = 600
    function Hold([string]$pose) { Set-Plan @(@{ do = 'pose'; pose = $pose; s = 20 }) }
    $script:steps = @(@(0, { $cat.x = (Get-Area).Right - 500; $catWin.Show(); Move-Windows; Set-Plan @(@{ do = 'go'; by = 90 }) }), @(700, { Save-Shot 'a-walk' }))
    $at = 900; foreach ($p in 'nap', 'play', 'lick', 'wash', 'scare', 'fall') { $script:steps += , @($at, [scriptblock]::Create("Hold '$p'")); $script:steps += , @(($at + 400), [scriptblock]::Create("Save-Shot 'b-$p'")); $at += 700 }
    $script:steps += @(
        @(5300, { Stop-Plan 600; Set-Cloud $true }), @(5800, { Save-Shot 'c-tapped' }), @(6000, { Set-Mood 'starting' }), @(6400, { Save-Shot 'd-starting' }), @(6700, { Set-Mood 'live' }), @(7200, { Save-Shot 'e-listening' '#1E1E1E' }),
        @(7400, { $script:pretend = $true; Set-Words $say }), @(8200, { Save-Shot 'f-talking' }), @(8700, { Set-Mood 'muted' }), @(9200, { Save-Shot 'g-muted-talking' }), @(9400, { $script:pretend = $false; Set-Cloud $false }), @(10500, { Save-Shot 'h-folded-muted' }),
        @(10700, { Set-Mood 'failed' }), @(11200, { Save-Shot 'i-failed' }), @(11400, { Set-Cloud $false }), @(11700, { if ($cat.mood -ne 'idle') { throw 'stuck after a failed call' }; 'every state played, back to normal after a failed call' }),
        @(12000, { $t.Stop(); $beat.Stop(); [System.Windows.Threading.Dispatcher]::ExitAllFrames() }))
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

# ---------------------------------------------------------------- the link to Claude: a second thread, so the animation never stutters.
# It looks for the app's own call buttons every 2.5 s (about 40 ms a look) and presses them when asked. During a call it also reads
# how loud the Claude app is (one number, no sound) and, only if you turned captions on, the text in Windows' Live Captions window.
$Link = {
    param($box)
    Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes
    $A = [System.Windows.Automation.AutomationElement]
    # ponytail: the app's buttons are found by their English names; if an update renames them, change these lines.
    $StartNames = 'Talk to Claude', 'Use voice mode'
    $EndNames = 'End call', 'End voice mode'
    $MuteNames = 'Turn off microphone', 'Turn on microphone'
    $AudioNames = , 'Audio settings'
    $any = [System.Windows.Automation.Condition[]]@($StartNames + $EndNames + $MuteNames + $AudioNames | ForEach-Object { New-Object System.Windows.Automation.PropertyCondition ($A::NameProperty), $_ })
    $wanted = New-Object System.Windows.Automation.AndCondition (New-Object System.Windows.Automation.PropertyCondition ($A::ControlTypeProperty), ([System.Windows.Automation.ControlType]::Button)), (New-Object System.Windows.Automation.OrCondition $any)
    function Get-Window { Get-Process claude -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | ForEach-Object { try { $A::FromHandle($_.MainWindowHandle) } catch {} } }
    function Get-Buttons { foreach ($w in @(Get-Window)) { foreach ($b in $w.FindAll('Descendants', $wanted)) { try { if ($b.Current.IsEnabled) { @{ name = $b.Current.Name; el = $b } } } catch {} } } }
    function Look {
        $script:seen = @(Get-Buttons)
        $on = [bool]($script:seen | Where-Object { $EndNames -contains $_.name })
        if ($on) { $script:missed = 0 } else { $script:missed++ }
        $box.live = $on -or ($box.live -and $script:missed -lt 2)      # one missed look (the app redrawing) isn't the end of a call
        if ($on) {
            $box.muted = [bool]($script:seen | Where-Object { $_.name -eq 'Turn on microphone' })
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
            if ((Get-Date) -gt $until) { $box.why = 'no "Talk to Claude" button found'; return 'failed' }
            $tries++
            if ($tries -eq 2) { Show-Claude }
            if ($tries -eq 4) { Start-Process 'claude://code/continue?session=last' }      # not in a session, or Claude is closed
            Start-Sleep -Milliseconds 500; [void](Look)
        }
        $until = (Get-Date).AddSeconds(20)
        while ((Get-Date) -lt $until) { Start-Sleep -Milliseconds 300; if (Look) { return 'connected' } }
        $box.why = 'pressed the button, but no call appeared'; 'failed'
    }
    # Claude's words come from Windows' own Live Captions. The names of its window and text are Windows', so they may change with an update.
    function Read-Captions {
        if (-not $script:captions) {
            $w = $A::RootElement.FindFirst('Children', (New-Object System.Windows.Automation.PropertyCondition ($A::ClassNameProperty), 'LiveCaptionsDesktopWindow'))
            if ($w) { $script:captions = $w.FindFirst('Descendants', (New-Object System.Windows.Automation.PropertyCondition ($A::AutomationIdProperty), 'CaptionsTextBlock')) }
        }
        try { if ($script:captions) { return ($script:captions.Current.Name -replace '\s+', ' ').Trim() } } catch { $script:captions = $null }
        ''
    }
    $script:missed = 0; $script:seen = @(); $script:captions = $null
    while (-not $box.quit) {
        try {
            $cmd = $box.cmd; $box.cmd = $null
            switch ($cmd) {
                'call' { $box.why = ''; $box.result = Start-Call }
                'mute' { [void](Look); [void](Press $MuteNames); Start-Sleep -Milliseconds 250 }
                'end' { [void](Look); [void](Press $EndNames); Start-Sleep -Milliseconds 400 }
                'audio' { Show-Claude; [void](Look); [void](Press $AudioNames) }
                'show' { Show-Claude }
            }
            [void](Look); $box.looked = $true
            if ($box.live) { try { $box.voices = [Loudness]::Find([int[]]@(Get-Process claude -ErrorAction SilentlyContinue).Id) } catch { $box.deaf = "$($_.Exception.Message)" } }
        } catch { $box.why = "$($_.Exception.Message)"; if ($cmd -eq 'call') { $box.result = 'failed' } }
        for ($i = 0; $i -lt 25 -and -not $box.cmd -and -not $box.quit; $i++) {
            Start-Sleep -Milliseconds 100
            if ($box.live) { try { $box.level = [Loudness]::Now(); if ($i % 3 -eq 0 -and $box.captions) { $box.words = Read-Captions } } catch { $box.level = 0.0; $box.deaf = "$($_.Exception.Message)" } } else { $box.level = 0.0 }
        }
    }
}
$box = [hashtable]::Synchronized(@{ cmd = $null; result = $null; why = ''; live = $false; muted = $false; audio = $false; looked = $false; quit = $false; level = 0.0; words = ''; captions = $false; deaf = ''; voices = 0; loudest = 0.0 })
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
        if (-not $script:noMic) { Write-Log "no microphone: $($_.Exception.Message)" }
        $script:noMic = $true; $script:retryAt = (Get-Date).AddSeconds(10)
    }
}
function Start-CallNow([string]$how) {
    if ($script:starting -or $box.live) { return }
    Write-Log $how; $script:starting = $true; Stop-Ears
    Set-Mood 'starting'; $box.result = $null; $box.cmd = 'call'
}
foreach ($id in 'talk', 'retry') { $ui[$id].Add_Click({ Start-CallNow 'button pressed' }) }
foreach ($id in 'mute', 'unmute') { $ui[$id].Add_Click({ $box.cmd = 'mute' }) }
$ui['open'].Add_Click({ $box.cmd = 'show' })
$ui['end'].Add_Click({ $box.cmd = 'end' })

function New-Icon([string]$kind) {      # listening: his head. live: the head with a red dot. off: grey, with a line through. Never colour alone.
    $b = New-Object System.Drawing.Bitmap 32, 32; $g = [System.Drawing.Graphics]::FromImage($b); $g.InterpolationMode = 'NearestNeighbor'; $g.PixelOffsetMode = 'Half'
    $all = New-Object System.Drawing.Bitmap (New-Object IO.MemoryStream (, $sheetBytes)); $h = $Built.head; $look = New-Object System.Drawing.Imaging.ImageAttributes
    if ($kind -eq 'off') { $m = New-Object System.Drawing.Imaging.ColorMatrix; $m.Matrix00 = $m.Matrix01 = $m.Matrix02 = 0.3; $m.Matrix10 = $m.Matrix11 = $m.Matrix12 = 0.59; $m.Matrix20 = $m.Matrix21 = $m.Matrix22 = 0.11; $look.SetColorMatrix($m) }
    $g.DrawImage($all, (New-Object System.Drawing.Rectangle 0, 0, 32, 32), $h[0], $h[1], $h[2], $h[2], 'Pixel', $look); $g.SmoothingMode = 'AntiAlias'; $red = [System.Drawing.ColorTranslator]::FromHtml('#C0392B')
    if ($kind -eq 'off') { $g.DrawLine((New-Object System.Drawing.Pen ([System.Drawing.Color]::White), 7), 4, 28, 28, 4); $g.DrawLine((New-Object System.Drawing.Pen $red, 3.4), 4, 28, 28, 4) }
    if ($kind -eq 'live') { $g.FillEllipse([System.Drawing.Brushes]::White, 15, 15, 17, 17); $g.FillEllipse((New-Object System.Drawing.SolidBrush $red), 18, 18, 12, 12) }
    $g.Dispose(); $all.Dispose(); [System.Drawing.Icon]::FromHandle($b.GetHicon())
}
$Icons = @{}; foreach ($k in 'listening', 'live', 'off') { $Icons[$k] = New-Icon $k }
$tray = New-Object System.Windows.Forms.NotifyIcon
$menu = New-Object System.Windows.Forms.ContextMenuStrip
$Say = $D.menu
$miCall = $menu.Items.Add($Say.talk); $miMute = $menu.Items.Add($Say.mute); $miAudio = $menu.Items.Add($Say.audio); [void]$menu.Items.Add('-')
$miZoom = $menu.Items.Add($Say.zoomies); $miStill = $menu.Items.Add($Say.stay); $miHide = $menu.Items.Add((Get-Words $Say.hide)); $miEdit = $menu.Items.Add((Get-Words $Say.edit)); [void]$menu.Items.Add('-')
$miToggle = $menu.Items.Add($Say.deafen); $miWords = $menu.Items.Add($Say.words); $miQuit = $menu.Items.Add($Say.quit)
$tray.ContextMenuStrip = $menu
$script:trayLook = ''
function Update-Look {
    $kind = $(if ($box.live) { 'live' } elseif ($script:on -and $script:engine) { 'listening' } else { 'off' })
    $text = $(if ($box.live) { if ($box.muted) { 'Claude call is live, microphone off' } else { 'Claude call is live' } } elseif (-not $script:on) { 'Okay Claude: not listening' }
        elseif ($script:noMic) { 'Okay Claude: no microphone found' } elseif ($script:engine) { 'Okay Claude: listening for the phrase' } else { 'Okay Claude: starting' })
    $cat.phrase = [bool]$script:engine -or $script:starting -or $box.live
    Set-Mood $(if ($script:starting) { 'starting' } elseif ($box.live) { if ($box.muted) { 'muted' } else { 'live' } } elseif ($cat.mood -eq 'failed') { 'failed' } else { 'idle' })
    $miStill.Text = $(if ($cat.still) { $Say.walk } else { $Say.stay }); $miAudio.Visible = $box.live -and $box.audio; $miZoom.Visible = -not $box.live -and -not $Calm
    if ("$kind$text$($script:on)" -eq $script:trayLook) { return }
    $script:trayLook = "$kind$text$($script:on)"
    $tray.Icon = $Icons[$kind]; $tray.Text = $text; Set-Content $PidFile $PID, $text
    $miCall.Text = $(if ($box.live) { $Say.end } else { $Say.talk }); $miMute.Visible = [bool]$box.live
    $miMute.Text = $(if ($box.muted) { $Say.unmute } else { $Say.mute })
    $miToggle.Text = $(if ($script:on) { $Say.deafen } else { $Say.listen })
}
$miCall.Add_Click({ if ($box.live) { $box.cmd = 'end' } else { Start-CallNow 'menu used' } })
$tray.Add_MouseClick({ param($s, $a) if ($a.Button -eq 'Left') { if ($box.live) { $box.cmd = 'show' } else { Start-CallNow 'tray icon pressed' } } })
$miMute.Add_Click({ $box.cmd = 'mute' })
$miAudio.Add_Click({ $box.cmd = 'audio' })
$miZoom.Add_Click({ Start-Zoomies })
$miEdit.Add_Click({ Start-Process $DesignFile })
$miToggle.Add_Click({ $script:on = -not $script:on; if ($script:on) { $script:retryAt = Get-Date } else { Stop-Ears } })
$miStill.Add_Click({ Set-Still (-not $cat.still) })
$miHide.Add_Click({ $cat.hidden = -not $cat.hidden; $miHide.Text = Get-Words $(if ($cat.hidden) { $Say.show } else { $Say.hide }); Show-Cat })
function Switch-Captions {      # Windows shows its own set-up the first time, and its own caption bar
    $box.captions = -not $box.captions; $miWords.Checked = $box.captions; $box.words = ''; Set-Words ''
    if ($box.captions -and -not (Get-Process LiveCaptions -ErrorAction SilentlyContinue)) { try { Start-Process LiveCaptions.exe } catch { $box.captions = $miWords.Checked = $false; Write-Log "no Live Captions: $($_.Exception.Message)" } }
}
$miWords.Add_Click({ Switch-Captions })
if ($Does.captions) { Switch-Captions }
$miQuit.Add_Click({ [System.Windows.Threading.Dispatcher]::ExitAllFrames() })

$tick = New-Object System.Windows.Threading.DispatcherTimer; $tick.Interval = [TimeSpan]::FromMilliseconds(100)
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
        $want = $script:on -and $box.looked -and -not $box.live -and -not $script:starting
        if ($script:engine -and -not $want) { Stop-Ears; $script:retryAt = $now.AddSeconds(1) }
        elseif ($want -and -not $script:engine -and $now -ge $script:retryAt) { Start-Ears }
        Update-Look
        Set-Voice $box.level
        if ($now -ge $script:fileAt) {      # norton.html was saved: come back with the new design. Never in the middle of a call, never with a broken file.
            $script:fileAt = $now.AddSeconds(2); $time = (Get-Item $DesignFile -ErrorAction SilentlyContinue).LastWriteTimeUtc
            if ($time -and $time -ne $DesignTime -and $cat.mood -eq 'idle') {
                try { [void](Read-Design (Get-DesignText)); $script:again = $true; $tick.Stop(); [System.Windows.Threading.Dispatcher]::ExitAllFrames(); return }
                catch { $script:DesignTime = $time; Write-Log "norton.html was saved with a mistake, keeping the old design: $($_.Exception.Message)" }
            }
        }
        if ($box.live) { $box.loudest = [math]::Max($box.loudest, $box.level) }      # one line per call, so a silent mouth can be explained afterwards
        elseif ($script:wasLive) { Write-Log ('call over: Claude had {0} entries in the mixer, loudest {1:n3}; loudest other app {2:n3} {3} {4}' -f $box.voices, $box.loudest, [Loudness]::OtherTop, $(try { (Get-Process -Id ([Loudness]::OtherId) -ErrorAction Stop).ProcessName } catch { '' }), $box.deaf); [Loudness]::OtherTop = 0; $box.loudest = 0.0; $box.deaf = '' }
        $script:wasLive = $box.live
        if ($cat.talking -and $box.captions -and $box.words) { Set-Words $box.words }      # captions hear every app, so they are only shown while Claude is the one talking
    } catch { Write-Log "error: $($_.Exception.Message) line $($_.InvocationInfo.ScriptLineNumber)" }
})
$script:fileAt = Get-Date; $script:again = $false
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
