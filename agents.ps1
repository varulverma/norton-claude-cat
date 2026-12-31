# agents.ps1: lets AI agents tell Norton what they are doing, so he can say "Codex needs you" or "Codex is done".
# Every agent here can run a small command of yours when it starts, waits or finishes (they call these hooks). This file adds that command
# to the agent's own settings, and takes it out again. Nothing an agent or you wrote is read or kept: the command writes one word to a file.
#   powershell -ExecutionPolicy Bypass -File agents.ps1                     which agents are on this PC, and which are connected
#   powershell -ExecutionPolicy Bypass -File agents.ps1 -Connect codex      (or -Remove codex; or all)
# Any other agent: let it run   "%LOCALAPPDATA%\NortonCat\agent.cmd" its-name work     (or ask, done, gone)
param([string]$Connect, [string]$Remove)

$NortonHome = Join-Path $env:LOCALAPPDATA 'NortonCat'; $Ours = 'NortonCat\\+agent\.cmd'; $NewsFolder = Join-Path $NortonHome 'news'; $Teller = Join-Path $NortonHome 'agent.cmd'
$UserHome = $env:USERPROFILE; $Cmd = "$env:SystemRoot\System32\cmd.exe"      # by its full name, or a folder you work in could bring a cmd.exe of its own
# found: a folder or command that says it is here. file: where its hooks live. app: its window, if it has one. note: what you still have to do.
$Agents = [ordered]@{
    claude      = @{ name = 'Claude'; found = "$UserHome\.claude"; file = "$UserHome\.claude\settings.json"; app = 'claude'; note = 'New sessions tell him. Open ones after a restart.' }
    codex       = @{ name = 'Codex'; found = "$UserHome\.codex"; file = "$UserHome\.codex\hooks.json"; app = 'ChatGPT', 'Codex'; note = 'Codex asks you to trust the new hooks once: type /hooks in Codex.' }
    antigravity = @{ name = 'Antigravity'; found = "$UserHome\.gemini\antigravity", "$UserHome\.gemini\antigravity-cli", "$UserHome\.gemini\antigravity-ide"; file = "$UserHome\.gemini\config\hooks.json"; app = 'Antigravity'; note = 'Works for the app, the CLI and the IDE. Restart it once.' }
    cursor      = @{ name = 'Cursor'; found = "$UserHome\.cursor"; file = "$UserHome\.cursor\hooks.json"; app = 'Cursor'; note = 'Cursor can say when it starts and stops, not when it waits for you. Restart it once.' }
    gemini      = @{ name = 'Gemini'; found = "$UserHome\.gemini\settings.json"; file = "$UserHome\.gemini\settings.json"; app = @(); note = 'New sessions tell him.' }
    copilot     = @{ name = 'Copilot'; found = "$UserHome\.copilot"; file = "$UserHome\.copilot\hooks\norton.json"; own = $true; app = @(); note = 'New Copilot CLI sessions tell him.' }
    opencode    = @{ name = 'OpenCode'; found = "$UserHome\.config\opencode"; file = "$UserHome\.config\opencode\plugins\norton.js"; own = $true; app = 'OpenCode'; note = 'For OpenCode 1. Restart it once.' }
}
function Test-Found([string]$id) { [bool](@($Agents[$id].found) | Where-Object { Test-Path $_ }) }
function Test-Connected([string]$id) { $f = $Agents[$id].file; (Test-Path $f) -and ($Agents[$id].own -or [IO.File]::ReadAllText($f) -match $Ours) }

function Format-Json([string]$s) {      # Windows' own layout of JSON is hard to read, and this is your settings file: two spaces a level
    $o = New-Object Text.StringBuilder; $in = $false; $esc = $false; $level = 0
    for ($i = 0; $i -lt $s.Length; $i++) {
        $c = $s[$i]
        if ($in) { [void]$o.Append($c); if ($esc) { $esc = $false } elseif ($c -eq '\') { $esc = $true } elseif ($c -eq '"') { $in = $false }; continue }
        switch ($c) {
            '"' { $in = $true; [void]$o.Append($c) }
            { $_ -in '{', '[' } { if ($s[$i + 1] -in '}', ']') { [void]$o.Append($c).Append($s[++$i]) } else { $level++; [void]$o.Append($c).Append("`n" + '  ' * $level) } }
            { $_ -in '}', ']' } { $level--; [void]$o.Append("`n" + '  ' * $level).Append($c) }
            ',' { [void]$o.Append(",`n" + '  ' * $level) }
            ':' { [void]$o.Append(': ') }
            default { [void]$o.Append($c) }
        }
    }
    [regex]::Replace($o.ToString(), '(?<!\\)((?:\\\\)*)\\u00(26|27|3c|3e)', { param($m) $m.Groups[1].Value + [char][Convert]::ToInt32($m.Groups[2].Value, 16) }) + "`n"
}
function Get-Line([string]$id, [string]$what) { "$Cmd /c call `"$Teller`" $id $what" }      # call: so a user folder with & or brackets in its name works too. The same line works in cmd and in PowerShell, whichever the agent uses
function Get-Hooks([string]$id) {      # event -> what goes in its list
    $one = { param($what) @{ type = 'command'; command = (Get-Line $id $what) } }
    $in = { param($h, $match) $g = [ordered]@{}; if ($match) { $g.matcher = $match }; $g.hooks = @($h); $g }
    switch ($id) {
        'claude' { $x = { param($what) [ordered]@{ type = 'command'; command = $Cmd; args = @('/d', '/c', 'call', $Teller, 'claude', $what); async = $true } }
            [ordered]@{ UserPromptSubmit = (& $in (& $x 'work')); Notification = (& $in (& $x 'ask') 'permission_prompt|elicitation_dialog'); Stop = (& $in (& $x 'done')); StopFailure = (& $in (& $x 'done')) } }
        'codex' { [ordered]@{ UserPromptSubmit = (& $in (& $one 'work')); PermissionRequest = (& $in (& $one 'ask')); Stop = (& $in (& $one 'done')); Interrupt = (& $in (& $one 'gone')) } }
        'antigravity' { [ordered]@{ PreInvocation = (& $one 'work'); PreToolUse = (& $in (& $one 'ask') 'ask_question'); Stop = (& $one 'done') } }
        'cursor' { [ordered]@{ beforeSubmitPrompt = @{ command = (Get-Line $id 'work') }; stop = @{ command = (Get-Line $id 'done') } } }
        'gemini' { [ordered]@{ BeforeAgent = (& $in (& $one 'work')); Notification = (& $in (& $one 'ask')); AfterAgent = (& $in (& $one 'done')) } }
    }
}
$OwnFiles = @{
    copilot  = { Format-Json (ConvertTo-Json -Compress -Depth 9 ([ordered]@{ version = 1; hooks = [ordered]@{
        userPromptSubmitted = @(@{ type = 'command'; exec = $Cmd; args = @('/d', '/c', 'call', $Teller, 'copilot', 'work') }); notification = @([ordered]@{ type = 'command'; matcher = 'permission_prompt|elicitation_dialog'; exec = $Cmd; args = @('/d', '/c', 'call', $Teller, 'copilot', 'ask') }); agentStop = @(@{ type = 'command'; exec = $Cmd; args = @('/d', '/c', 'call', $Teller, 'copilot', 'done') }) } })) }
    opencode = { @'
// Tells Norton, the cat on your screen, when OpenCode works, waits or is done. Made by agents.ps1; delete this file to disconnect.
import { mkdirSync, writeFileSync } from "node:fs"
const folder = FOLDER
const tell = what => { try { mkdirSync(folder, { recursive: true }); writeFileSync(folder + "/opencode.txt", what) } catch {} }
export const Norton = async () => ({
  event: async ({ event }) => {
    if (event.type === "session.status" && event.properties?.status?.type === "busy") tell("work")
    if (event.type === "permission.asked" || event.type === "permission.updated" || event.type === "question.asked") tell("ask")
    if (event.type === "session.idle") tell("done")
  },
})
'@.Replace('FOLDER', (ConvertTo-Json $NewsFolder)) }
}
function Save-Text([string]$file, [string]$text) {      # written beside it and swapped in, so an app that reads its settings at this moment never sees half a file
    [void](New-Item -ItemType Directory -Force (Split-Path $file)); $link = (Test-Path -LiteralPath $file) -and ((Get-Item -LiteralPath $file -Force).Attributes -band 'ReparsePoint'); $new = $(if ($link) { $file } else { "$file.norton-new" })
    [IO.File]::WriteAllText($new, $text.Replace("`r`n", "`n"), (New-Object Text.UTF8Encoding $false)); if ($link) { return }
    if (Test-Path -LiteralPath $file) { [IO.File]::Replace($new, $file, [NullString]::Value) } else { [IO.File]::Move($new, $file) }
}
function Set-Agent([string]$id, [bool]$on) {      # throws, and changes nothing, when it can't read the settings that are there
    $a = $Agents[$id]
    if ($on) {      # the command itself. In a folder of its own, so moving Norton's folder breaks nothing.
        Save-Text $Teller "@echo off`r`nrem An AI agent runs this to tell Norton what it is doing: agent.cmd codex work, ask, done or gone (stopped by you). It writes that one word, reads nothing, and answers `"nothing to add`".`r`nmd `"%~dp0news`" 2>nul`r`n>`"%~dp0news\%~1.txt`" echo %~2`r`necho {}`r`nexit /b 0`r`n"
        [IO.File]::WriteAllText($Teller, [IO.File]::ReadAllText($Teller).Replace("`n", "`r`n"), [Text.Encoding]::ASCII)
    }
    if ($a.own) { if ($on) { Save-Text $a.file (& $OwnFiles[$id]) } elseif (Test-Path $a.file) { Remove-Item $a.file }; return }
    $bak = "$($a.file).before-norton"; try { $was = $(if (Test-Path $a.file) { [IO.File]::ReadAllText($a.file, (New-Object Text.UTF8Encoding $false, $true)) } else { '' }) } catch { throw "$($a.name)'s settings are not saved as UTF-8, so nothing was changed: $($a.file)" }
    if (-not $on -and $was -notmatch $Ours) { return }      # he isn't in it
    try { $all = $(if ($was.Trim()) { ConvertFrom-Json $was } else { New-Object psobject }) } catch { throw "$($a.name)'s settings can't be read, so nothing was changed: $($a.file)" }
    if ($all -isnot [Management.Automation.PSCustomObject]) { throw "$($a.name)'s settings look different than expected, so nothing was changed: $($a.file)" }
    $set = { param($o, $k, $v) if ($o.PSObject.Properties[$k]) { $o.$k = $v } else { $o | Add-Member NoteProperty $k $v } }
    if ($id -eq 'antigravity') {      # there every hook has a name, so ours is one entry
        if ($all.PSObject.Properties['norton']) { $all.PSObject.Properties.Remove('norton') }
        if ($on) { $mine = [ordered]@{}; $h = Get-Hooks $id; foreach ($e in $h.Keys) { $mine[$e] = @($h[$e]) }; & $set $all 'norton' $mine }
    } else {
        if (-not $all.PSObject.Properties['hooks']) { & $set $all 'hooks' (New-Object psobject) }; $hooks = $all.hooks
        foreach ($e in @($hooks.PSObject.Properties.Name)) {      # ours out first, so connecting twice never adds it twice
            if ($hooks.$e -isnot [array]) { continue }; $keep = @(foreach ($g in $hooks.$e) { if ((ConvertTo-Json -Compress -Depth 20 $g) -notmatch $Ours) { $g } elseif ($g.hooks) { $yours = @($g.hooks | Where-Object { (ConvertTo-Json -Compress -Depth 20 $_) -notmatch $Ours }); if ($yours.Count) { $g.hooks = $yours; $g } } }); if ($keep.Count) { $hooks.$e = $keep } elseif ($hooks.$e.Count) { $hooks.PSObject.Properties.Remove($e) }
        }
        if ($on) { $h = Get-Hooks $id; foreach ($e in $h.Keys) { & $set $hooks $e @(@($hooks.$e | Where-Object { $_ }) + $h[$e]) }; if ($id -eq 'cursor' -and -not $all.PSObject.Properties['version']) { & $set $all 'version' 1 } }
        elseif (-not @($hooks.PSObject.Properties).Count) { $all.PSObject.Properties.Remove('hooks') }
    }
    $left = @($all.PSObject.Properties | Where-Object { $_.Name -ne 'version' }).Count
    if (-not $left -and -not (Test-Path $bak)) { Remove-Item $a.file; return }      # we made this file, and nothing else is in it
    if ($on -and $was -and $was -notmatch $Ours) { Copy-Item $a.file $bak -Force }
    $text = Format-Json (ConvertTo-Json -Compress -Depth 100 $all); [void](ConvertFrom-Json $text); Save-Text $a.file $text
    if (-not $on -and (Test-Path $bak)) { try { if ((ConvertTo-Json -Compress -Depth 100 (ConvertFrom-Json ([IO.File]::ReadAllText($bak)))) -ceq (ConvertTo-Json -Compress -Depth 100 (ConvertFrom-Json $text))) { Remove-Item $bak } } catch {} }      # it is as it was, so the copy can go
}

if ($MyInvocation.InvocationName -ne '.') {
    foreach ($job in @(@($Connect, $true), @($Remove, $false))) {
        if (-not $job[0]) { continue }
        $ids = $(if ($job[0] -eq 'all') { $Agents.Keys | Where-Object { Test-Found $_ } } else { $job[0].ToLower() })
        foreach ($id in $ids) { if (-not $Agents.Contains($id)) { "I don't know $id. I know: $($Agents.Keys -join ', ')"; continue }; try { Set-Agent $id $job[1]; "$($Agents[$id].name): $(if ($job[1]) { 'connected. ' + $Agents[$id].note } else { 'disconnected' })" } catch { "$_" } }
    }
    if (-not $Connect -and -not $Remove) { foreach ($id in $Agents.Keys) { '{0,-12} {1}' -f $id, $(if (Test-Connected $id) { 'connected' } elseif (Test-Found $id) { 'on this PC, not connected' } else { 'not found' }) } }
}
