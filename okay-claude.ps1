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

. (Join-Path $PSScriptRoot 'agents.ps1')      # other AI apps: how they tell him what they are doing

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
    # The very first start opens his page, which begins with a walkthrough. After that it's in his menu.
    $met = Join-Path $NortonHome 'met.txt'; if (-not (Test-Path $met)) { [void](New-Item -ItemType Directory -Force $NortonHome); Set-Content $met "He opened his page for you on $(Get-Date -Format 'yyyy-MM-dd HH:mm'). Delete this file and he does it again."; Start-Process (Join-Path $PSScriptRoot 'norton.html') }
    if (Get-Listener) { 'ALREADY RUNNING'; return }
    Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`""
    foreach ($i in 1..60) { Start-Sleep -Milliseconds 400; if ((Get-State) -match 'listening for|live|no microphone') { Get-State; return } }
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
    foreach ($p in 'sit', 'walk', 'run', 'jump', 'play', 'lick', 'wash', 'nap', 'stretch', 'scare', 'fall', 'rise', 'turn', 'swivel', 'mount', 'climb', 'cling', 'pull', 'over', 'ceil', 'hang', 'drop') { if ($null -eq $d.built.at.$p -or -not $d.built.pin.$p -or -not ($d.pose.$p.frames -ge 1)) { throw "the pose $p is missing" } }
    foreach ($s in 'idle', 'deaf', 'starting', 'listening', 'talking', 'muted', 'mutedTalking', 'folded', 'foldedMuted', 'failed') { if (-not $d.state.$s.line) { throw "the words for $s are missing" } }
    if ($d.does.phrases -notmatch "^[a-zA-Z' ,]*[a-zA-Z][a-zA-Z' ,]*$") { throw 'wake phrases can only use letters' }
    $d
}
function Get-DesignText { $m = [regex]::Match([IO.File]::ReadAllText($DesignFile), '(?s)<script type="application/json" id="norton-data">\s*(.*?)\s*</script>'); if (-not $m.Success) { throw 'norton.html has no norton-data block' }; $m.Groups[1].Value }
try { $text = Get-DesignText; $D = Read-Design $text; [IO.File]::WriteAllText($LastGood, $text) }
catch { Write-Log "norton.html can't be used: $($_.Exception.Message)"; if (-not (Test-Path $LastGood)) { throw }; $D = Read-Design ([IO.File]::ReadAllText($LastGood)) }
$DesignTime = (Get-Item $DesignFile).LastWriteTimeUtc
$Phrases = @($D.does.phrases.ToLower() -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
if (-not $MinConfidence) { $MinConfidence = $D.does.sensitivity }
# The app he starts calls in. He finds its buttons by the names a screen reader would say, so an update that renames them means a change here.
# Claude's are read from the app itself. The other two come from their makers' help pages and have not been tried on a real call yet.
$VoiceApps = @{
    claude      = @{ name = 'Claude'; process = , 'claude'; start = 'Talk to Claude', 'Use voice mode'; end = 'End call', 'End voice mode'; live = 'End call', 'End voice mode'; mute = 'Turn off microphone', 'Turn on microphone'; audio = , 'Audio settings'; url = 'claude://code/continue?session=last' }
    codex       = @{ name = 'Codex'; process = 'ChatGPT', 'Codex'; start = 'Start voice chat', 'Start new voice chat'; end = , 'Stop voice chat'; live = , 'Stop voice chat'; mute = @(); audio = @(); url = 'codex://threads/new' }
    antigravity = @{ name = 'Antigravity'; process = , 'Antigravity'; start = 'Start Voice mode', 'Start voice'; end = 'End voice mode', 'End'; live = 'End voice mode', 'Mute mic', 'Unmute mic'; mute = 'Mute mic', 'Unmute mic'; audio = @(); url = 'antigravity://' }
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
  <Button x:Name="Cat" Cursor="Hand"><Button.Template><ControlTemplate TargetType="Button"><ContentPresenter/></ControlTemplate></Button.Template><Canvas x:Name="Room" RenderTransformOrigin="0.5,0.5"><Canvas.RenderTransform><ScaleTransform x:Name="Turn"/></Canvas.RenderTransform><Image x:Name="Picture" Stretch="Fill" SnapsToDevicePixels="True" RenderOptions.BitmapScalingMode="NearestNeighbor"/></Canvas></Button>
</Window>
'@
$catWin = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))

$g = [System.Drawing.Graphics]::FromHwnd([IntPtr]::Zero); $Scale = $g.DpiX / 96; $g.Dispose()
$Size = [math]::Max(1.0, [math]::Round($D.look.size * $Scale)) / $Scale      # one of his pixels is a whole number of screen pixels, so he and his cloud stay crisp
# His letters are in norton.html too. Windows only takes a font from a file, so each version gets its own folder.
$letters = [regex]::Matches([regex]::Match([IO.File]::ReadAllText($DesignFile), '(?s)<style id="norton-font">(.*?)</style>').Value, 'font-weight:(\d+)[^}]*?base64,([^)]+)\)'); $FontUri = ''
if ($letters.Count) {
    $md5 = [Security.Cryptography.MD5]::Create(); $all = [Text.Encoding]::ASCII.GetBytes(-join ($letters | ForEach-Object { $_.Groups[2].Value }))
    $dir = Join-Path $env:TEMP ('okay-claude-font-' + [BitConverter]::ToString($md5.ComputeHash($all), 0, 4).Replace('-', '')); $null = New-Item -ItemType Directory -Force $dir; $FontUri = ([Uri]"$dir\").AbsoluteUri
    foreach ($m in $letters) { $f = Join-Path $dir "$($m.Groups[1].Value).ttf"; if (-not (Test-Path $f)) { [IO.File]::WriteAllBytes($f, [Convert]::FromBase64String($m.Groups[2].Value)) } }
}
# Corners climb in steps the size of his pixels, the same steps as on the page.
function Get-Steps([double]$w, [double]$h, [double]$r) {
    $n = [math]::Floor($r / $Size + 0.5); $a = @(for ($i = 0; $i -lt $n; $i++) { $v = $n - [math]::Floor([math]::Sqrt($n * $n - ($n - $i - 0.5) * ($n - $i - 0.5)) + 0.5); , @(($v * $Size), ($i * $Size)); , @(($v * $Size), (($i + 1) * $Size)) })
    if (-not $a.Count) { $a = @(, @(0, 0)) }; $b = $a.Clone(); [array]::Reverse($b)
    $all = @($b | ForEach-Object { , @($_[0], $_[1]) }) + @($a | ForEach-Object { , @(($w - $_[0]), $_[1]) }) + @($b | ForEach-Object { , @(($w - $_[0]), ($h - $_[1])) }) + @($a | ForEach-Object { , @($_[0], ($h - $_[1])) })
    [System.Windows.Media.Geometry]::Parse('M ' + (($all | ForEach-Object { '{0},{1}' -f $_[0].ToString([Globalization.CultureInfo]::InvariantCulture), $_[1].ToString([Globalization.CultureInfo]::InvariantCulture) }) -join ' L ') + ' Z')
}
function Add-Steps($el, [double]$r) { $el.Tag = $r; $el.Add_SizeChanged({ param($s, $a) $s.Clip = Get-Steps $s.ActualWidth $s.ActualHeight $s.Tag }) }
$tailRows = 'BFFFFFB', '.BFFFFB', '..BFFFB', '...BFFB', '....BBB'
$tailXaml = foreach ($k in 'B', 'F') { '<Path Fill="{0}" Data="{1}"/>' -f $(if ($k -eq 'B') { $D.color.border } else { $D.color.cloud }), (-join $(for ($y = 0; $y -lt 5; $y++) { for ($x = 0; $x -lt 7; $x++) { if ($tailRows[$y][$x] -eq $k) { "M $x,$y h 1 v 1 h -1 Z " } } })) }

# The cloud over his head. {{size.gap}} and the like are filled in from the design system.
$ButtonIds = @($D.button.PSObject.Properties.Name)
$buttons = foreach ($id in $ButtonIds) {
    $b = $D.button.$id; $colours = switch ($b.kind) { 'action' { $D.color.action, $D.color.onAction } 'danger' { $D.color.danger, $D.color.text } default { $D.color.button, $D.color.text } }
    '<Button x:Name="{0}" Tag="&#x{1};" Content="{2}" Background="{3}" Foreground="{4}"/>' -f $id, $(if ($b.icon -match '^[0-9A-Fa-f]{4}$') { $b.icon } else { '0020' }), [Security.SecurityElement]::Escape((Get-Words $b.label)), $colours[0], $colours[1]
}
$text = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Norton's cloud" WindowStyle="None" AllowsTransparency="True" Background="Transparent" Topmost="True" SizeToContent="WidthAndHeight"
        ShowInTaskbar="False" ShowActivated="False" ResizeMode="NoResize" FontFamily="{{type.family}}" FontSize="{{type.button}}" TextOptions.TextFormattingMode="Display" TextOptions.TextRenderingMode="Aliased" UseLayoutRounding="True">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Height" Value="{{size.button}}"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Padding" Value="{{size.buttonPad}},0"/><Setter Property="Margin" Value="0,0,{{size.gap}},0"/>
      <Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button">
        <Grid><Border x:Name="Rim" Background="{{color.border}}"/><Border x:Name="Face" Background="{TemplateBinding Background}" Margin="{{PIXEL}}"/><Border x:Name="Over" Background="{{color.text}}" Opacity="0" Margin="{{PIXEL}}"/>
          <StackPanel Orientation="Horizontal" Margin="{TemplateBinding Padding}" HorizontalAlignment="Center">
            <TextBlock Text="{TemplateBinding Tag}" FontFamily="{{type.icons}}" FontSize="{{size.icon}}" VerticalAlignment="Center" Margin="0,0,7,0"/>
            <ContentPresenter VerticalAlignment="Center"/></StackPanel></Grid>
        <ControlTemplate.Triggers>
          <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Over" Property="Opacity" Value="0.1"/></Trigger>
          <Trigger Property="IsPressed" Value="True"><Setter TargetName="Over" Property="Opacity" Value="0.2"/></Trigger>
        </ControlTemplate.Triggers>
      </ControlTemplate></Setter.Value></Setter>
    </Style>
  </Window.Resources>
  <StackPanel x:Name="Stage" Margin="6,6,6,0">
    <Grid><Border x:Name="Rim" Background="{{color.border}}"/><Border x:Name="Face" Background="{{color.cloud}}" Margin="{{PIXEL}}"/>
      <StackPanel Margin="{{size.cloudX}},{{size.cloudY}}">
        <StackPanel Orientation="Horizontal">
          <Rectangle x:Name="Dot" Width="{{size.dot}}" Height="{{size.dot}}" Fill="{{color.live}}" Margin="0,2,8,0" VerticalAlignment="Center"/>
          <TextBlock x:Name="Line" Foreground="{{color.text}}" FontSize="{{type.title}}" FontWeight="Bold" AutomationProperties.LiveSetting="Assertive"/>
        </StackPanel>
        <TextBlock x:Name="Sub" Foreground="{{color.quiet}}" FontSize="{{type.small}}" Margin="0,2,0,0" MaxWidth="{{size.wordsWidth}}" TextWrapping="Wrap" HorizontalAlignment="Left"/>
        <TextBlock x:Name="Words" Foreground="{{color.text}}" FontSize="{{type.words}}" Margin="0,8,0,0" Width="{{size.wordsWidth}}" TextWrapping="Wrap" HorizontalAlignment="Left"/>
        <StackPanel x:Name="Row" Orientation="Horizontal" Margin="0,{{size.row}},-{{size.gap}},0">BUTTONS</StackPanel>
      </StackPanel>
    </Grid>
    <Grid x:Name="Tail" HorizontalAlignment="Left"><Grid.LayoutTransform><ScaleTransform ScaleX="{{PIXEL}}" ScaleY="{{PIXEL}}"/></Grid.LayoutTransform>TAIL</Grid>
  </StackPanel>
</Window>
'@
$text = [regex]::Replace($text, '\{\{(\w+)\.(\w+)\}\}', { param($m) $v = $D.($m.Groups[1].Value).($m.Groups[2].Value); if ($m.Groups[1].Value -eq 'type') { $v = "$v".Replace('Norton Pixel', "$FontUri#Norton Pixel") }; [Security.SecurityElement]::Escape([Convert]::ToString($v, [Globalization.CultureInfo]::InvariantCulture)) })
[xml]$xaml = $text.Replace('BUTTONS', $buttons -join '').Replace('TAIL', $tailXaml -join '').Replace('{{PIXEL}}', $Size.ToString([Globalization.CultureInfo]::InvariantCulture))
$cloud = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
$ui = @{ Turn = $catWin.FindName('Turn'); Cat = $catWin.FindName('Cat'); Picture = $catWin.FindName('Picture'); Room = $catWin.FindName('Room') }
foreach ($n in @('Stage', 'Dot', 'Line', 'Sub', 'Words', 'Row', 'Tail') + $ButtonIds) { $ui[$n] = $cloud.FindName($n) }
Add-Steps $cloud.FindName('Rim') $D.size.cloudRadius; Add-Steps $cloud.FindName('Face') ($D.size.cloudRadius - $Size); Add-Steps $ui.Dot $Size
foreach ($id in $ButtonIds) { $b = $ui[$id]; $null = $b.ApplyTemplate(); Add-Steps $b.Template.FindName('Rim', $b) $D.size.buttonRadius; foreach ($n in 'Face', 'Over') { Add-Steps $b.Template.FindName($n, $b) ($D.size.buttonRadius - $Size) } }
foreach ($w in $catWin, $cloud) { $w.Add_SourceInitialized({ param($s, $a) [Desk]::SetKind((New-Object System.Windows.Interop.WindowInteropHelper $s).Handle, 0x08000080) }) }   # clickable, but a click never takes focus from what you're doing

# His drawings: one picture with every frame of every pose, made by norton.html.
$Built = $D.built; $sheetBytes = [Convert]::FromBase64String($Built.sheet)
$Sheet = New-Object System.Windows.Media.Imaging.BitmapImage; $Sheet.BeginInit(); $Sheet.CacheOption = 'OnLoad'; $Sheet.StreamSource = New-Object IO.MemoryStream (, $sheetBytes); $Sheet.EndInit(); $Sheet.Freeze()
$Frames = @{}
function Get-Frame([int]$i) {
    if (-not $Frames.ContainsKey($i)) { $f = New-Object System.Windows.Media.Imaging.CroppedBitmap $Sheet, (New-Object System.Windows.Int32Rect (($i % $Built.across) * $Built.w), ([math]::Floor($i / $Built.across) * $Built.h), $Built.w, $Built.h); $f.Freeze(); $Frames[$i] = $f }
    $Frames[$i]
}
$CatW = $Built.w * $Size; $CatH = $Built.h * $Size; $ui.Picture.Width = $CatW; $ui.Picture.Height = $CatH
$Half = 48 * $Size; $ui.Room.Width = $ui.Room.Height = 2 * $Half; $CatHwnd = (New-Object System.Windows.Interop.WindowInteropHelper $catWin).EnsureHandle()      # his window: the drawing sits in it by the point that touches the ledge, so he can lean, climb and hang
$Mid = 23 * $Size; $Reach = 26 * $Size; $Turn = 33 * $Size      # from his feet to his middle. How far from a corner he goes round it. From his feet to his feet when he turns over.
$Body = 40 * $Size; $Tall = 46 * $Size; $Edge = $Body * 0.6      # how much of the frame is cat. Edge: how near he walks to the end of a ledge
$Cycle = @{}; $Pins = @{}      # for each pose: how long one round takes, and the point of each drawing that touches what he is on
foreach ($p in $D.pose.PSObject.Properties) { $Cycle[$p.Name] = $(if ($p.Value.stride) { 600 } else { $p.Value.ms }); $Pins[$p.Name] = @($Built.pin.($p.Name)) }
$Stance = @{ sit = $false; play = $false; wash = $false; nap = $false; walk = $true; run = $true; lick = $true; stretch = $true; scare = $true }      # poses he sits in, and poses he stands in
$Does = $D.does; $Go = $D.motion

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
$Ticker = [Diagnostics.Stopwatch]::StartNew(); $TickerFrom = Get-Date; function Get-Now { $TickerFrom.AddTicks($Ticker.Elapsed.Ticks) }      # Windows' own clock moves in steps of up to 16 ms, too rough to move by
$Pull = 2600      # gravity, px a second a second: a big leap takes about a second
function Get-Mouse { $p = [System.Windows.Forms.Cursor]::Position; @(($p.X / $Scale), ($p.Y / $Scale)) }
function Test-Luck([double]$percent) { $Dice.NextDouble() * 100 -lt $percent }
$Dice = New-Object Random; $script:Rooms = @(Read-Rooms); $a = $script:Rooms | Where-Object { $_.Main } | Select-Object -First 1; $f = Get-Floor $a
# x, y: where he touches what he is on. side: '' standing, 'wall' on a wall, 'top' under the ceiling; wall: 1 when the wall is to his right, -1 to his left. lx, ly: from there to his middle.
# on: the window he stands on (0 = the taskbar), and win: its left, top, right. plan: what he is going to do, one step at a time.
$cat = @{ x = $a.Right - $CatW; y = $a.Bottom; on = [IntPtr]::Zero; from = $f[0]; to = $f[1]; win = $null; tour = $null; plan = New-Object Collections.ArrayList; act = $null; until = (Get-Now).AddSeconds(6); nap = $false
          flip = $false; pose = ''; poseAt = Get-Now; pin = @(0, 0); side = ''; wall = 1; lx = 0; ly = -$Mid; up = $false; riseAt = $null; turnAt = $null; turnTo = $false; paces = 0; busy = $false; through = $false; drag = $null; still = $false; hidden = $false; covered = $false; mood = 'idle'; phrase = $true; talking = $false; mouth = 0; heardAt = [datetime]::MinValue; open = $false; closeAt = $null; pic = ''
          last = Get-Now; mouse = @(0, 0); mouseAt = [datetime]::MinValue; mouseSpeed = 0; playAfter = (Get-Now).AddSeconds(3); zoomUntil = [datetime]::MinValue; tired = $false; zoomAt = (Get-Now).AddMinutes($Go.zoomEvery * (0.5 + $Dice.NextDouble())); lookAt = [datetime]::MinValue; scaredAt = [datetime]::MinValue; corner = $false }

function Show-Frame([string]$pose, [string]$key, [double]$part) {      # part: 0 to 1, how far through the pose he is
    $n = $D.pose.$pose.frames; $f = [int][math]::Floor([math]::Max(0.0, [math]::Min(0.999, $part)) * $n); $i = $Built.at.$key + $f; if ("$i$($cat.flip)" -eq $cat.pic) { return }
    $cat.pic = "$i$($cat.flip)"; $cat.pose = $pose; $ui.Picture.Source = Get-Frame $i; $ui.Turn.ScaleX = $(if ($cat.flip) { -1 } else { 1 })
    $all = $Pins[$pose]; $pin = $(if ($all.Count -gt 1) { $all[$f] } else { $all[0] }); if ($pin[0] -ne $cat.pin[0] -or $pin[1] -ne $cat.pin[1]) { $cat.pin = $pin; Move-Windows }
}
function Set-Picture([string]$pose, [bool]$shut = $false, [bool]$mouth = $false, [double]$part = -1) {      # without a part it goes round and round, and he sits down or gets up first when he has to
    $now = Get-Now;
    if ($part -lt 0 -and $Stance.ContainsKey($pose) -and $Stance[$pose] -ne $cat.up) {
        if (-not $cat.riseAt) { $cat.riseAt = $now }; $p = ($now - $cat.riseAt).TotalMilliseconds / $Cycle.rise
        if ($p -lt 1 -and $pose -ne 'scare' -and -not $Calm) { Set-Beat 16; Show-Frame 'rise' 'rise' $(if ($Stance[$pose]) { $p } else { 1 - $p }); return }
        $cat.up = $Stance[$pose]
    }
    $cat.riseAt = $null; if ($pose -ne $cat.pose) { $cat.poseAt = $now }
    $key = $pose; if ($pose -eq 'sit' -and ($shut -or $mouth)) { $key = 'sit-' + $(if ($shut) { 's' }) + $(if ($mouth) { 'o' }) }
    Show-Frame $pose $key $(if ($Calm) { 0 } elseif ($part -ge 0) { $part } else { ($now - $cat.poseAt).TotalMilliseconds / $Cycle[$pose] % 1 })
}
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
function Set-Beat([int]$ms) {      # 16: drawn with every refresh of the screen, while he moves. Longer: a slow timer, so a resting cat costs almost nothing.
    if (($ms -le 16) -ne $script:quick) { $script:quick = $ms -le 16; if ($script:quick) { [System.Windows.Media.CompositionTarget]::add_Rendering($onFrame) } else { [System.Windows.Media.CompositionTarget]::remove_Rendering($onFrame) } }
    if ($ms -le 16) { $ms = 500 }; if ($beat.Interval.TotalMilliseconds -ne $ms) { $beat.Interval = [TimeSpan]::FromMilliseconds($ms) } }
function Set-Through([bool]$on) { if ($on -ne $cat.through) { $cat.through = $on; [Desk]::SetThrough($CatHwnd, $on) } }      # clicks fall through him to the button he is licking
function Move-Windows {
    $px = [math]::Round($cat.x * $Scale); $py = [math]::Round($cat.y * $Scale); $mx = [math]::Round(($cat.x + $cat.lx) * $Scale); $my = [math]::Round(($cat.y + $cat.ly) * $Scale); $hp = [math]::Round($Half * $Scale)
    [Desk]::Move($CatHwnd, $mx - $hp, $my - $hp)      # the window follows his middle, and the drawing hangs in it by the point he touches
    $dx = ($px - $mx) / $Scale; if ($cat.flip) { $dx = -$dx }
    [System.Windows.Controls.Canvas]::SetLeft($ui.Picture, $Half + $dx - $cat.pin[0] * $Size); [System.Windows.Controls.Canvas]::SetTop($ui.Picture, $Half + ($py - $my) / $Scale - $cat.pin[1] * $Size)
    if (-not $cloud.IsVisible) { return }
    $area = Get-Area; $w = $cloud.ActualWidth; $h = $cloud.ActualHeight; $top = $cat.y - $Tall - $h - 6
    $beside = $top -lt $area.Top                   # no room over his head (he is up near the top): the cloud goes next to him
    $left = $(if (-not $beside) { $cat.x - $w * 0.62 } elseif ($cat.x + $Body * 0.7 + $w -lt $area.Right) { $cat.x + $Body * 0.7 } else { $cat.x - $Body * 0.7 - $w })
    $left = [math]::Max($area.Left, [math]::Min($area.Right - $w, $left))
    $ui.Tail.Opacity = [int](-not $beside); $ui.Tail.Margin = "$([math]::Round([math]::Max(24.0, [math]::Min($w - 60, $cat.x - $left - 24)))),$(-$Size),0,0"
    $cloud.Left = [math]::Round($left); $cloud.Top = [math]::Round([math]::Max($area.Top, $top))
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
        'idle' { $n = Get-News; if ($n) { $n.state } elseif ($cat.phrase) { 'idle' } else { 'deaf' } }
        default { $cat.mood }
    }
}
function Update-Cloud {
    $s = $D.state.(Get-StateKey); $who = $(if ($cat.mood -eq 'idle') { "$((Get-News).name)" }); $line = (Get-Words $s.line).Replace('{agent}', $who); $sub = (Get-Words "$($s.sub)").Replace('{agent}', $who)
    $see = { param($yes) if ($yes) { 'Visible' } else { 'Collapsed' } }
    $ui.Dot.Visibility = & $see $s.live
    $ui.Sub.Text = $sub; $ui.Sub.Visibility = & $see $sub
    $ui.Words.Visibility = & $see ($s.live -and $cat.open -and $ui.Words.Text)
    $show = @($s.buttons | Where-Object { ($_ -ne 'see' -or ($cat.news -and $cat.news.app)) -and ($_ -notin 'mute', 'unmute' -or $App.mute.Count) }); $ui.Row.Visibility = & $see $show.Count
    foreach ($id in $ButtonIds) { $ui[$id].Visibility = & $see ($show -contains $id) }
    if ($ui.Line.Text -ne $line) {
        $ui.Line.Text = $line
        $peer = [System.Windows.Automation.Peers.UIElementAutomationPeer]::CreatePeerForElement($ui.Line); if ($peer) { $peer.RaiseAutomationEvent('LiveRegionChanged') }
    }
    [System.Windows.Automation.AutomationProperties]::SetName($ui.Cat, "$($D.look.name). $line. " + $(if ($cat.open) { 'Close his cloud' } else { 'Open his cloud' }))
}
function Set-Words([string]$words) {      # Claude's words, the newest end of them
    if ($words.Length -gt 170) { $words = $words.Substring($words.Length - 170); $words = '...' + $words.Substring([math]::Max(0.0, $words.IndexOf(' '))) }
    if ($ui.Words.Text -ne $words) { $ui.Words.Text = $words; Update-Cloud }
}
function Set-Mood([string]$mood) {      # idle | starting | live | muted | failed
    if ($mood -eq $cat.mood) { return }
    $was = $cat.mood; $cat.mood = $mood; $cat.news = $null; $cat.talking = $false; $cat.mouth = 0; Stop-Plan 8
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
    foreach ($f in @(Get-ChildItem $NewsFolder -Filter *.txt -File -ErrorAction SilentlyContinue)) {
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
    if ($cat.mood -ne 'idle' -or $cat.drag -or -not $catWin.IsVisible -or ($cat.open -and $cloud.IsMouseOver)) { return }
    foreach ($id in @($script:doing.Keys)) {
        $a = $script:doing[$id]; if (-not $a.tell) { continue }; $a.tell = $false
        if (($a.what -eq 'done' -and ([DateTime]::UtcNow - $a.at).TotalSeconds -gt 90) -or (Test-Watching $id)) { continue }
        $win = $(if ($Agents.Contains($id)) { Get-Process @($Agents[$id].app) -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1 })
        $cat.news = @{ id = $id; name = (Get-AgentName $id); state = $(if ($a.what -eq 'ask') { 'agentAsk' } else { 'agentDone' }); app = $win.MainWindowHandle }
        if (-not (Test-Busy)) { $up = [bool]$cat.side; Stop-Plan 8; if (-not $Calm) { Set-Plan $(if ($up) { @{ do = 'let' }, @{ do = 'pose'; pose = 'play'; s = 1.6 } } else { , @{ do = 'pose'; pose = 'play'; s = 1.6 } }) } }      # he waves a paw at you
        Set-Cloud $true $(if ($a.what -eq 'ask') { 600 } else { $Go.closeAfter + 4 }); return
    }
}

# ---- what he does. A plan is a list of steps: go (along his ledge), hop (to another), fall, pose (hold one), corner and play.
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
    if ($w) { $cat.on = $perch.Window; $cat.win = $w; $cat.from = $perch.Left / $Scale; $cat.to = $perch.Right / $Scale; $cat.y = $w[1] / $Scale }
    else { $f = Get-Floor $area; $cat.on = [IntPtr]::Zero; $cat.win = $null; $cat.from = $f[0]; $cat.to = $f[1]; $cat.y = $area.Bottom }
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
function Start-Scare([bool]$gone) {      # his window went away: jump out of his skin and run. It only moved: puff up and hang on.
    $cat.scaredAt = Get-Now
    if ($gone) { Set-Plan $(if ($Does.scare) { @{ do = 'pose'; pose = 'scare'; s = 0.4 }, @{ do = 'fall' }, (Get-RunAway), @{ do = 'pose'; pose = 'scare'; s = 0.7 } } else { , @{ do = 'fall' } }) }
    elseif ($cat.corner -and $Does.fall -and (Test-Luck $Go.fallChance)) { Start-Slip }
    elseif ($Does.scare) { Set-Plan @(@{ do = 'pose'; pose = 'scare'; s = 0.8 }) }
}
function Start-Slip { $out = $(if ($cat.x -gt ($cat.from + $cat.to) / 2) { 1 } else { -1 }); Set-Plan @(@{ do = 'pose'; pose = 'scare'; s = 0.25 }, @{ do = 'fall'; out = $out }, @{ do = 'pose'; pose = 'sit'; shut = $true; s = 1.2 }) }
function Start-Zoomies { if ($Calm -or $cat.mood -ne 'idle') { return }; Set-Cloud $false; Set-Plan @(@{ do = 'pose'; pose = 'scare'; s = 0.3 }); $cat.zoomUntil = (Get-Now).AddSeconds($Go.zoomFor); $cat.until = $cat.zoomUntil.AddSeconds(2); $cat.tired = $true; $cat.zoomAt = (Get-Now).AddMinutes($Go.zoomEvery * (0.5 + $Dice.NextDouble())) }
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
function Move-To($r) {      # straight onto another screen, just inside its edge: his own is gone, or a film started there
    $cat.plan.Clear(); $cat.act = $null; $cat.turnAt = $null; Stop-Plan 3; $cat.on = [IntPtr]::Zero; $cat.win = $null; $cat.up = $true
    $cat.x = [math]::Max($r.Left + $Edge, [math]::Min($r.Right - $Edge, $cat.x)); $cat.y = $r.Bottom; Stand-On $null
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
    } elseif (-not $cat.win) { $f = Get-Floor $r; $cat.from = $f[0]; $cat.to = $f[1]; if (-not (Test-Busy) -and $cat.mood -eq 'idle') { Stop-Plan 2 } }
}
function Choose-Next {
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
    $button = $(if ($Dice.Next(2)) { 23 } else { 115 }); Set-Plan @(@{ do = 'go'; x = $cat.win[2] / $Scale - $button - $Built.tongue * $Size; free = $true }, @{ do = 'pose'; pose = 'lick'; s = 5; through = $true }, @{ do = 'go'; by = -90 })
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
        $s = $cat.act = $cat.plan[0]; $cat.plan.RemoveAt(0); $s.at = $now; $s.v = 0.0; $cat.busy = $true; $cat.corner = $s.do -eq 'corner'; Set-Through ($s.do -ne 'let' -and ([bool]$s.through -or ($cat.side -and -not $cat.win)))      # on the screen's own edges he is never in the way of a click
        if ($s.do -eq 'go') {
            if ($null -ne $s.by) { $s.x = $cat.x + $s.by; if ($s.x -gt $cat.to - $Edge -or $s.x -lt $cat.from + $Edge) { $s.x = $cat.x - $s.by } }
            if (-not $s.free) { $s.x = [math]::Max($cat.from + $Edge, [math]::Min($cat.to - $Edge, $s.x)) }
        } elseif ($s.do -eq 'wall') { $cat.act = $null; return (Start-Wall $true)
        } elseif ($s.do -eq 'leap') { $cat.act = $null; $all = @(Get-Here | Where-Object { $_.Window -ne $cat.on }); if ($all.Count) { $cat.plan.Insert(0, (New-Hop $all[$Dice.Next($all.Count)])) }; return $true
        } elseif ($s.do -in 'hop', 'fall', 'let') {      # through the air: a crouch, real gravity, a soft landing
            if ($s.do -eq 'let') {      # off a wall or the ceiling. From here on his place is where his feet will be.
                $s.was = $cat.side; $s.wall = $cat.wall; $s.edge = $cat.x; $s.up = $cat.up; $cat.turnAt = $null; if ($s.was -eq 'top') { $cat.y += $Turn } else { $cat.x -= $cat.wall * $Reach; $cat.y += $Reach }; $cat.side = ''; $cat.up = $true
            }
            $s.x0 = $cat.x; $s.y0 = $cat.y
            $to = $(if ($s.to) { $script:Rooms | Where-Object { $_.Id -eq $s.to } }); $area = Get-Area; $f = Get-Floor $area
            if ($s.grab) { $s.edge = $s.x1; $s.x1 -= $s.grab * $Reach; $s.y1 += $Reach } elseif ($to) { $s.y1 = $to.Bottom } else {
                $s.x1 = [math]::Max($f[0] + $Edge * 0.6, [math]::Min($f[1] - $Edge * 0.6, $cat.x))
                if ($s.out) { $s.x1 = [math]::Max($f[0] + $Edge, [math]::Min($f[1] - $Edge, $cat.x + $s.out * $Body * 1.1)); $cat.x = $s.x1; $s.perch = Get-Below; $cat.x = $s.x0 } elseif ($s.do -ne 'hop') { $s.perch = Get-Below }
                if ($s.perch) { $s.x1 = [math]::Max($s.perch.Left / $Scale + $Edge, [math]::Min($s.perch.Right / $Scale - $Edge, $s.x1)); $s.y1 = $s.perch.Top / $Scale } else { $s.y1 = $area.Bottom }
            }
            $high = [math]::Min($s.y0, $s.y1) - $(if ($s.do -ne 'hop') { if ($s.out) { 14 } else { 0 } } elseif ($s.y1 -ge $s.y0) { 26 } else { 34 }); $s.v0 = -[math]::Sqrt(2 * $Pull * ($s.y0 - $high)); $s.air = [math]::Max(0.05, -$s.v0 / $Pull + [math]::Sqrt(2 * [math]::Max(0.0, $s.y1 - $high) / $Pull))
            $s.pre = $(if ($s.do -eq 'hop') { 0.24 } else { 0 }); $s.land = $(if ($s.grab) { 0.3 } else { 0.28 }); if ($now -lt $cat.zoomUntil) { $s.pre *= 0.55; $s.land *= 0.6 }; if ($Calm) { $s.pre = $s.land = 0; $s.air = 0.001 }
        }
    }
    $s = $cat.act; $since = ($now - $s.at).TotalSeconds
    switch ($s.do) {
        'go' {
            if (-not $s.run -and -not $cat.side -and (Test-Touch)) { Set-Beat 60; Set-Picture 'sit'; $s.at = $now; $s.v = 0.0; return $true }      # you are reaching for him: he waits
            Set-Beat 16; $left = $s.x - $cat.x; if (-not $cat.side -and -not (Get-Up)) { $s.at = $now; return $true }
            if ([math]::Abs($left) -gt 1 -and -not $cat.side -and -not (Set-Facing ($left -lt 0))) { $s.at = $now; $s.v = 0.0; return $true }
            $far = [math]::Abs($left); $step = $dt * (Get-Speed $s $(if ($s.run) { $Go.runSpeed } elseif ($s.pace) { $s.pace } else { $Go.walkSpeed }) $far $dt)
            if ($far -le [math]::Max($step, 1) -or $since -gt $(if ($s.pace) { 90 } else { 30 }) -or ($s.dash -and $now -gt $cat.zoomUntil)) { if ($far -le $step + 1) { $cat.x = $s.x }; $cat.act = $null } else { $cat.x += [math]::Sign($left) * $step; Step-Paces $(if ($cat.side) { 'ceil' } elseif ($s.run) { 'run' } else { 'walk' }) $step }
            Move-Windows
        }
        'climb' {      # up a wall, or backing down it. On a window he waits when you reach for him.
            Set-Beat 16; if ($cat.side -ne 'wall') { $cat.act = $null; return $true }
            if ($cat.win -and (Test-Touch)) { Set-Picture 'cling'; $s.at = $now; $s.v = 0.0; return $true }
            $left = $s.y - $cat.y; $far = [math]::Abs($left); $step = $dt * (Get-Speed $s ($Go.climbSpeed * $(if ($now -lt $cat.zoomUntil) { 3.5 } else { 1 })) $far $dt)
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
                if ($s.pose -eq 'over') { $cat.side = 'top'; $cat.flip = -not $cat.flip; Set-Lean 0 $Mid; $pose = 'hang' } elseif (($s.pose -eq 'mount') -eq [bool]$s.back) { $cat.side = ''; Set-Lean 0 (-$Mid); $pose = 'walk' } else { $cat.side = 'wall'; Set-Lean (-$w * $Mid) 0; $pose = 'climb'; $cat.paces = 0 }
                $cat.x = $mx - $cat.lx; $cat.y = $my - $cat.ly; Set-Picture $pose $false $false 0
            }
            Move-Windows
        }
        { $_ -in 'hop', 'fall', 'let' } {
            Set-Beat 16; if ($s.do -eq 'hop' -and -not $s.go) { if (-not (Get-Up) -or ([math]::Abs($s.x1 - $s.x0) -gt 4 -and -not (Set-Facing ($s.x1 -lt $s.x0)))) { $s.at = $now; return $true }; $s.go = $true; $s.at = $now; $since = 0 }
            $a = $since - $s.pre
            if ($a -lt 0) { Set-Picture 'jump' $false $false (0.3 * $since / $s.pre); return $true }
            if ($a -lt $s.air) {
                $cat.x = $s.x0 + ($s.x1 - $s.x0) * $a / $s.air; $cat.y = $s.y0 + $s.v0 * $a + $Pull / 2 * $a * $a; $speed = $s.v0 + $Pull * $a; $q = $a * 1000 / $Cycle.drop; Set-Lean 0 (-$Mid)
                if ($s.do -eq 'fall') { Set-Picture 'fall' }
                elseif ($s.was -eq 'top' -and $q -lt 1) { Set-Lean 0 (($Mid - $Turn) * (1 - $q) - $Mid * $q); Set-Picture 'drop' $false $false $q }      # he turns over
                elseif ($s.was -eq 'wall' -and $q -lt 0.6) { $q /= 0.6; $cat.x = $s.edge; Set-Lean (-$s.wall * ($Mid + ($Reach - $Mid) * $q)) (-$Reach + ($Reach - $Mid) * $q); Set-Picture 'mount' $false $false (1 - $q) }      # he pushes off
                else { Set-Picture 'jump' $false $false (0.5 + 0.199 * [math]::Max(-1.0, [math]::Min(1.0, $speed / 800))) }
                Move-Windows; return $true
            }
            if (-not $s.down) {      # there. Unless the window has gone from under him.
                $s.down = $true; $cat.up = $true; $cat.x = $s.x1; $cat.y = $s.y1; $w = $(if ($s.perch) { [Desk]::TopOf($s.perch.Window) })
                if ($s.perch -and (-not $w -or [math]::Abs($w[1] - $s.perch.Top) -gt 40 * $Scale)) { $cat.on = [IntPtr]::Zero; $cat.win = $null; $cat.act = $null; $cat.plan.Clear(); [void]$cat.plan.Add(@{ do = 'fall' }); return $true }
                if ($s.grab) { $cat.on = $s.perch.Window; $cat.win = $w; $cat.from = $s.perch.Left / $Scale; $cat.to = $s.perch.Right / $Scale; $cat.side = 'wall'; $cat.wall = $s.grab; $cat.x = $s.edge } else { Stand-On $s.perch }
            }
            $l = [math]::Min(1.0, ($a - $s.air) / [math]::Max(0.001, $s.land))
            if ($s.grab) { Set-Lean (-$s.grab * ($Reach + ($Mid - $Reach) * $l)) (-$Mid + ($Mid - $Reach) * $l); Set-Picture 'mount' $false $false (0.4 + 0.6 * $l) } else { Set-Picture 'jump' $false $false (0.7 + 0.3 * $l) }
            if ($l -ge 1) { $cat.act = $null; if ($s.grab) { $cat.y -= $Reach; Set-Lean (-$s.grab * $Mid) 0; $cat.paces = 0; Set-Picture 'climb' $false $false 0 } }
            Move-Windows
        }
        'pose' { Set-Beat (Get-Pace $s.pose); if ($s.pose -eq 'lick' -and (-not (Get-Up) -or -not (Set-Facing $false))) { $s.at = $now; return $true }; if ($null -ne $s.left -and -not (Set-Facing $s.left)) { $s.at = $now; return $true }; Set-Picture $s.pose ([bool]$s.shut) $false $(if ($s.once) { $since / $s.s } else { -1 }); if ($s.pose -eq 'lick') { if (Test-Touch) { Stop-Plan 3; Set-Picture 'sit'; return $true } }; if ($since -ge $s.s) { $cat.act = $null; Set-Through $false } }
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
            if ($since -ge $Go.playFor -or ($now - $cat.mouseAt).TotalSeconds -gt 2 -or -not (Test-Near 1.6)) { $cat.act = $null; $cat.playAfter = $now.AddSeconds($Go.playPause) }
        }
    }
    $true
}
function Test-Touch { $wide = $(if ($cat.side) { 0.5 } else { 0.42 }); [math]::Abs($cat.mouse[0] - $cat.x - $cat.lx) -lt $Body * $wide -and [math]::Abs($cat.mouse[1] - $cat.y - $cat.ly) -lt $Tall / 2 + 8 }
function Test-Near([double]$by = 1) { [math]::Sqrt([math]::Pow($cat.mouse[0] - $cat.x - $cat.lx, 2) + [math]::Pow($cat.mouse[1] - $cat.y - $cat.ly, 2)) -lt $Go.playReach * $by }

function Step-Cat {
    $now = Get-Now; $dt = [math]::Min(0.05, [math]::Max(0.001, ($now - $cat.last).TotalSeconds)); $gap = ($now - $cat.last).TotalSeconds; $cat.last = $now
    if ($cat.closeAt -and $now -ge $cat.closeAt) { if ($cloud.IsMouseOver) { $cat.closeAt = $now.AddSeconds(3) } else { Set-Cloud $false } }
    $slow = $now -ge $cat.lookAt; if ($slow) { $cat.lookAt = $now.AddMilliseconds(600); Update-Rooms; $full = (Get-Area).Full; if ($full -and -not $cat.drag) { $to = Get-Others | Select-Object -First 1; if ($to) { Move-To $to; if ($cat.mood -eq 'idle') { Set-Plan @(@{ do = 'go'; by = 160 }) }; $full = $false } }; if ($full -ne $cat.covered) { $cat.covered = $full; Show-Cat } }      # a film on his screen: over to another one, or away
    if (-not $catWin.IsVisible) { Set-Beat 250; return }
    if ($cat.drag) { Set-Beat 33; $cat.up = $true; Set-Picture 'fall'; return }
    $m = Get-Mouse; $moved = [math]::Sqrt([math]::Pow($m[0] - $cat.mouse[0], 2) + [math]::Pow($m[1] - $cat.mouse[1], 2)); $cat.mouse = $m; $cat.mouseSpeed = $moved / [math]::Max(0.01, $gap); if ($moved -gt 2) { $cat.mouseAt = $now }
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
            if (-not $w -or $w[1] / $Scale -lt $area.Top + $Tall * 0.8 -or $w[1] / $Scale -gt $area.Bottom - 30) { $cat.win = $null; $cat.on = [IntPtr]::Zero; $f = Get-Floor $area; $cat.from = $f[0]; $cat.to = $f[1]; Start-Scare $true }
            elseif ($w[0] -ne $was[0] -or $w[1] -ne $was[1] -or $w[2] -ne $was[2]) {
                $dx = ($w[0] - $was[0]) / $Scale; $cat.win = $w; $cat.x += $dx; $cat.from += $dx; $cat.to += $dx + (($w[2] - $w[0]) - ($was[2] - $was[0])) / $Scale; $cat.y = $w[1] / $Scale
                $cat.x = [math]::Max($cat.from + $Edge * 0.6, [math]::Min($cat.to - $Edge * 0.6, $cat.x)); foreach ($q in @($cat.act) + @($cat.plan)) { if ($q) { if ($null -ne $q.x) { $q.x += $dx }; if ($null -ne $q.y) { $q.y += ($w[1] - $was[1]) / $Scale } } }; Move-Windows
                if ($cat.mood -eq 'idle' -and ($now - $cat.scaredAt).TotalSeconds -gt 3) { Start-Scare $false }
            } elseif ($slow) {      # is something in front of him now?
                $p = Get-Perches | Where-Object { $_.Window -eq $cat.on -and $cat.x -ge $_.Left / $Scale -and $cat.x -le $_.Right / $Scale } | Select-Object -First 1
                if ($p) { $cat.from = $p.Left / $Scale; $cat.to = $p.Right / $Scale } else { Set-Plan @(@{ do = 'fall' }) }
            }
        } elseif ($cat.y -ne (Get-Area).Bottom -and -not $cat.act -and -not $cat.plan.Count) { if ($cat.y -lt (Get-Area).Bottom - 8) { [void]$cat.plan.Add(@{ do = 'fall' }) } else { Stand-On $null } }      # the taskbar moved
    }
    if ($cat.side -and -not (Test-Busy) -and (($cat.act -or $cat.plan.Count) -and -not $cat.win -and $moved -gt 0 -and (Test-Touch))) { Stop-Plan }      # you came to the edge of the screen he is on: out of your way
    if ($cat.side -and -not $cat.act -and -not $cat.plan.Count) { [void]$cat.plan.Add(@{ do = 'let' }) }      # nothing keeps him up there: a call, a tap or a change of plan brings him down
    if ($cat.busy -and -not $cat.act -and -not $cat.plan.Count -and $now -ge $cat.zoomUntil) { $cat.busy = $false; Set-Through $false; $rest = $now.AddSeconds($Go.restMin * (0.4 + 0.6 * $Dice.NextDouble())); if (-not $cat.tired -and $cat.until -lt $rest) { $cat.until = $rest } }      # done: a moment's rest
    $blink = $Does.blink -and -not $Calm -and ([DateTime]::UtcNow.Ticks / 10000) % ($Go.blinkEvery * 1000) -lt 200
    if ($cat.mood -ne 'idle') {
        if ($cat.act -or $cat.plan.Count) { if (Step-Act $now $dt) { return } }
        Set-Beat (Get-Pace 'sit'); if (-not (Set-Facing $false)) { return }; Set-Picture 'sit' $blink ([bool]$cat.mouth); return
    }
    if ($cat.act -or $cat.plan.Count -or $now -lt $cat.zoomUntil) { if (Step-Act $now $dt) { return } }
    Set-Beat (Get-Pace 'sit')
    if ($cat.open) { Set-Picture 'sit' $blink; return }
    if ($Does.play -and -not $Calm -and -not $cat.still -and $now -ge $cat.playAfter -and $moved -gt 6 -and (Test-Near) -and -not (Test-Touch)) { Set-Plan @(@{ do = 'play' }); return }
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
$beat = New-Object System.Windows.Threading.DispatcherTimer; $beat.Interval = [TimeSpan]::FromMilliseconds(100)
$script:quick = $false; $script:shown = [TimeSpan]::Zero      # while he moves, one step for each picture the screen shows
$onFrame = [EventHandler]{ param($q, $e) try { $t = ([System.Windows.Media.RenderingEventArgs]$e).RenderingTime; if ($t -ne $script:shown) { $script:shown = $t; Step-Cat } } catch { Write-Log "cat error: $($_.Exception.Message) line $($_.InvocationInfo.ScriptLineNumber)" } }
$beat.Add_Tick({ if ($script:quick) { return }; try { Step-Cat } catch { Write-Log "cat error: $($_.Exception.Message) line $($_.InvocationInfo.ScriptLineNumber)" } })

# A tap opens or folds the cloud. A drag picks him up; he lands on whatever is under him when you let go.
$ui.Cat.Add_PreviewMouseLeftButtonDown({ $p = [System.Windows.Forms.Cursor]::Position; $cat.press = @{ x = $p.X; y = $p.Y; cx = $cat.x; cy = $cat.y }; $cat.dragged = $false })
$ui.Cat.Add_PreviewMouseMove({ param($s, $e)
    if ($e.LeftButton -ne 'Pressed' -or -not $cat.press) { return }
    $p = [System.Windows.Forms.Cursor]::Position; $dx = $p.X - $cat.press.x; $dy = $p.Y - $cat.press.y
    if (-not $cat.drag -and [math]::Abs($dx) + [math]::Abs($dy) -lt 7) { return }
    if (-not $cat.drag) { $cat.plan.Clear(); $cat.act = $null; Stop-Plan; Set-Feet; $cat.press = @{ x = $p.X; y = $p.Y; cx = $cat.x; cy = $cat.y }; $dx = $dy = 0; $cat.drag = $true; $cat.dragged = $true }; $area = Get-RoomAt ($p.X / $Scale) ($p.Y / $Scale)      # whichever screen you take him to
    $cat.x = [math]::Max($area.Left + $Edge, [math]::Min($area.Right - $Edge, $cat.press.cx + $dx / $Scale)); $cat.y = [math]::Max($area.Top + $Tall, [math]::Min($area.Bottom, $cat.press.cy + $dy / $Scale)); Move-Windows })
$letGo = { $cat.press = $null; if ($cat.drag) { $cat.drag = $null; $cat.on = [IntPtr]::Zero; $cat.win = $null; Set-Plan @(@{ do = 'fall' }); $cat.playAfter = (Get-Now).AddSeconds(5) } }
$ui.Cat.Add_PreviewMouseLeftButtonUp($letGo); $ui.Cat.Add_LostMouseCapture($letGo)
$ui.Cat.Add_Click({ if ($cat.dragged) { $cat.dragged = $false; return }
    $slip = $cat.corner -and $Does.fall -and (Test-Luck $Go.fallChance); if ($slip) { Start-Slip } elseif (-not (Test-Busy)) { Stop-Plan 8 }      # at a corner a tap can knock him off; the cloud opens all the same
    $cat.playAfter = (Get-Now).AddSeconds($Go.playPause); Set-Cloud (-not $cat.open) $(if (-not $cat.open -and $cat.mood -eq 'idle') { $Go.closeAfter } else { 0 }) })
function Set-Still([bool]$still) { $cat.still = $still; Stop-Plan $(if ($still) { 30 } else { 2 }) }

if ($Demo -or $Snapshot) {
    if ($Snapshot) { New-Item -ItemType Directory -Force $Snapshot | Out-Null }
    function Save-Shot([string]$name, [string]$back = '#CFD9DC') {      # both windows as they sit together, on a plain ground
        if (-not $Snapshot) { return }
        $il = $l = $catWin.Left + [System.Windows.Controls.Canvas]::GetLeft($ui.Picture); $it = $t = $catWin.Top + [System.Windows.Controls.Canvas]::GetTop($ui.Picture); $r = $l + $CatW; $b = $t + $CatH
        if ($cloud.IsVisible) { $l = [math]::Min($l, $cloud.Left); $t = [math]::Min($t, $cloud.Top); $r = [math]::Max($r, $cloud.Left + $cloud.ActualWidth); $b = [math]::Max($b, $cloud.Top + $cloud.ActualHeight) }
        $v = New-Object System.Windows.Media.DrawingVisual; [System.Windows.Media.RenderOptions]::SetBitmapScalingMode($v, 'NearestNeighbor'); $c = $v.RenderOpen()
        $c.DrawRectangle((New-Object System.Windows.Media.BrushConverter).ConvertFromString($back), $null, (New-Object System.Windows.Rect 0, 0, ($r - $l + 24), ($b - $t + 24)))
        $c.DrawImage($ui.Picture.Source, (New-Object System.Windows.Rect ($il - $l + 12), ($it - $t + 12), $CatW, $CatH))
        if ($cloud.IsVisible) { $c.DrawRectangle((New-Object System.Windows.Media.VisualBrush $cloud.Content -Property @{ Stretch = 'None'; AlignmentX = 'Left'; AlignmentY = 'Top' }), $null, (New-Object System.Windows.Rect ($cloud.Left - $l + 18), ($cloud.Top - $t + 18), ($cloud.ActualWidth), ($cloud.ActualHeight))) }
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
        @(10700, { Set-Mood 'failed' }), @(11200, { Save-Shot 'i-failed' }), @(11400, { Set-Cloud $false }), @(11700, { if ($cat.mood -ne 'idle') { throw 'stuck after a failed call' }; 'every state played, back to normal after a failed call' }),
        @(11800, { $cat.news = @{ id = 'codex'; name = 'Codex'; state = 'agentAsk'; app = 1 }; Set-Cloud $true }), @(12200, { Save-Shot 'j-agent-asks' }), @(12300, { $cat.news = @{ id = 'claude'; name = 'Claude'; state = 'agentDone'; app = 1 }; Set-Cloud $true }), @(12700, { Save-Shot 'k-agent-done' }),
        @(12800, { Set-Cloud $false; $script:doing = @{ codex = @{ what = 'work'; at = [DateTime]::UtcNow }; cursor = @{ what = 'work'; at = [DateTime]::UtcNow } }; Set-Cloud $true }), @(13200, { Save-Shot 'l-agents-work' }),
        @(13500, { $t.Stop(); $beat.Stop(); [System.Windows.Threading.Dispatcher]::ExitAllFrames() }))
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
# how loud the Claude app is (one number, no sound) and, only if you turned captions on, the text in Windows' Live Captions window.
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
            if ($box.live) { try { $box.voices = [Loudness]::Find([int[]]@(Get-Process $App.process -ErrorAction SilentlyContinue).Id) } catch { $box.deaf = "$($_.Exception.Message)" } }
        } catch { $box.why = "$($_.Exception.Message)"; if ($cmd -eq 'call') { $box.result = 'failed' } }
        for ($i = 0; $i -lt 25 -and -not $box.cmd -and -not $box.quit; $i++) {
            Start-Sleep -Milliseconds 100
            if ($box.live) { try { $box.level = [Loudness]::Now(); if ($i % 3 -eq 0 -and $box.captions) { $box.words = Read-Captions } } catch { $box.level = 0.0; $box.deaf = "$($_.Exception.Message)" } } else { $box.level = 0.0 }
        }
    }
}
$box = [hashtable]::Synchronized(@{ app = $App; cmd = $null; result = $null; why = ''; live = $false; muted = $false; audio = $false; looked = $false; quit = $false; level = 0.0; words = ''; captions = $false; deaf = ''; voices = 0; loudest = 0.0 })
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
if ($ui['see']) { $ui['see'].Add_Click({ $h = $cat.news.app; Set-Cloud $false; if ($h) { [Desk]::Show([IntPtr]$h) } }) }      # the AI app that asked, to the front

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
$Say = @{ agents = 'Tell me about other AI apps'; none = 'None found on this PC'; boot = 'Start with Windows' }; foreach ($p in $D.menu.PSObject.Properties) { $Say[$p.Name] = Get-Words $p.Value }
$miCall = $menu.Items.Add($Say.talk); $miMute = $menu.Items.Add($Say.mute); $miAudio = $menu.Items.Add($Say.audio); [void]$menu.Items.Add('-')
$miZoom = $menu.Items.Add($Say.zoomies); $miClimb = $menu.Items.Add($Say.climb); $miStill = $menu.Items.Add($Say.stay); $miHide = $menu.Items.Add($Say.hide); $miEdit = $menu.Items.Add($Say.edit); [void]$menu.Items.Add('-')
$miToggle = $menu.Items.Add($Say.deafen); $miWords = $menu.Items.Add($Say.words); $miAgents = $menu.Items.Add($Say.agents); $miBoot = $menu.Items.Add($Say.boot); $miQuit = $menu.Items.Add($Say.quit)
$tray.ContextMenuStrip = $menu
$script:trayLook = ''
function Update-Look {
    $kind = $(if ($box.live) { 'live' } elseif ($script:on -and $script:engine) { 'listening' } else { 'off' })
    $text = $(if ($box.live) { if ($box.muted) { "$($App.name) call is live, microphone off" } else { "$($App.name) call is live" } } elseif (-not $script:on) { 'Okay Claude: not listening' }
        elseif ($script:noMic) { 'Okay Claude: no microphone found' } elseif ($script:engine) { 'Okay Claude: listening for the phrase' } else { 'Okay Claude: starting' })
    $cat.phrase = [bool]$script:engine -or $script:starting -or $box.live
    Set-Mood $(if ($script:starting) { 'starting' } elseif ($box.live) { if ($box.muted) { 'muted' } else { 'live' } } elseif ($cat.mood -eq 'failed') { 'failed' } else { 'idle' })
    $miStill.Text = $(if ($cat.still) { $Say.walk } else { $Say.stay }); $miAudio.Visible = $box.live -and $box.audio; $miZoom.Visible = $miClimb.Visible = -not $box.live -and -not $Calm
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
$miClimb.Add_Click({ if ($cat.mood -eq 'idle' -and -not $cat.side -and -not (Test-Busy)) { Set-Cloud $false; if ($cat.win -and -not (Start-Wall)) { Set-Plan @((New-Hop $null), @{ do = 'wall' }) } elseif (-not $cat.win) { [void](Start-Wall $true) } } })
$miEdit.Add_Click({ Start-Process $DesignFile })
$miToggle.Add_Click({ $script:on = -not $script:on; if ($script:on) { $script:retryAt = Get-Date } else { Stop-Ears } })
$miStill.Add_Click({ Set-Still (-not $cat.still) })
$miHide.Add_Click({ $cat.hidden = -not $cat.hidden; $miHide.Text = $(if ($cat.hidden) { $Say.show } else { $Say.hide }); Show-Cat })
function Switch-Captions {      # Windows shows its own set-up the first time, and its own caption bar
    $box.captions = -not $box.captions; $miWords.Checked = $box.captions; $box.words = ''; Set-Words ''
    if ($box.captions -and -not (Get-Process LiveCaptions -ErrorAction SilentlyContinue)) { try { Start-Process LiveCaptions.exe } catch { $box.captions = $miWords.Checked = $false; Write-Log "no Live Captions: $($_.Exception.Message)" } }
}
$miWords.Add_Click({ Switch-Captions })
if ($Does.captions) { Switch-Captions }
# Other AI apps: the ones on this PC, ticked when they tell him what they do. A click connects one (it adds a line to that app's own settings) or takes it out.
$miAgents.DropDown.Items.Add('...') | Out-Null
$miAgents.Add_DropDownOpening({
    $miAgents.DropDown.Items.Clear(); $ids = @($Agents.Keys | Where-Object { Test-Found $_ })
    if (-not $ids.Count) { $miAgents.DropDown.Items.Add($Say.none).Enabled = $false }
    foreach ($id in $ids) { $i = $miAgents.DropDown.Items.Add($Agents[$id].name); $i.Tag = $id; $i.Checked = Test-Connected $id
        $i.Add_Click({ param($s, $a) $id = $s.Tag; $on = -not $s.Checked; try { Set-Agent $id $on; Write-Log "$id $(if ($on) { 'connected' } else { 'disconnected' })"; $tray.ShowBalloonTip(9000, "$($Agents[$id].name) $(if ($on) { 'is connected' } else { 'is disconnected' })", $(if ($on) { $Agents[$id].note } else { 'Its settings are as they were.' }), 'Info') } catch { Write-Log "$id not connected: $_"; $tray.ShowBalloonTip(9000, "$($Agents[$id].name) is not connected", "$_", 'Warning') } }) }
})
$Boot = Join-Path ([Environment]::GetFolderPath('Startup')) 'Okay Claude.lnk'; $miBoot.Checked = Test-Path $Boot
$miBoot.Add_Click({ if (Test-Path $Boot) { Remove-Item $Boot } else { $l = (New-Object -ComObject WScript.Shell).CreateShortcut($Boot); $l.TargetPath = (Get-Command powershell).Source; $l.Arguments = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Start"; $l.WorkingDirectory = $PSScriptRoot; $l.WindowStyle = 7; $l.Save() }; $miBoot.Checked = Test-Path $Boot })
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
        $want = $script:on -and $box.looked -and -not $box.live -and -not $script:starting
        if ($script:engine -and -not $want) { Stop-Ears; $script:retryAt = $now.AddSeconds(1) }
        elseif ($want -and -not $script:engine -and $now -ge $script:retryAt) { Start-Ears }
        Update-Look
        if ($Tells -and $now -ge $script:newsAt) { $script:newsAt = $now.AddMilliseconds(500); Read-News; Show-News }
        Set-Voice $box.level
        if ($now -ge $script:fileAt) {      # norton.html was saved: come back with the new design. Never in the middle of a call, never with a broken file.
            $script:fileAt = $now.AddSeconds(2); $time = (Get-Item $DesignFile -ErrorAction SilentlyContinue).LastWriteTimeUtc
            if ($time -and $time -ne $DesignTime -and $cat.mood -eq 'idle') {
                try { [void](Read-Design (Get-DesignText)); $script:again = $true; $tick.Stop(); [System.Windows.Threading.Dispatcher]::ExitAllFrames(); return }
                catch { $script:DesignTime = $time; Write-Log "norton.html was saved with a mistake, keeping the old design: $($_.Exception.Message)" }
            }
        }
        if ($box.live) { $box.loudest = [math]::Max($box.loudest, $box.level) }      # one line per call, so a silent mouth can be explained afterwards
        elseif ($script:wasLive) { Write-Log ('call over: the app had {0} entries in the mixer, loudest {1:n3}; loudest other app {2:n3} {3} {4}' -f $box.voices, $box.loudest, [Loudness]::OtherTop, $(try { (Get-Process -Id ([Loudness]::OtherId) -ErrorAction Stop).ProcessName } catch { '' }), $box.deaf); [Loudness]::OtherTop = 0; $box.loudest = 0.0; $box.deaf = '' }
        $script:wasLive = $box.live
        if ($cat.talking -and $box.captions -and $box.words) { Set-Words $box.words }      # captions hear every app, so they are only shown while Claude is the one talking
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
