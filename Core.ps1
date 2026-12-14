$ErrorActionPreference = 'Stop'
$Plans = [ordered]@{
    'Manter plano atual' = ''
    'Equilibrado' = '381b4222-f694-41f0-9685-ff5bb260df2e'
    'Alto desempenho' = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
    'Desempenho Máximo' = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
}
$RegistryOptions = @{
    GameMode = @('HKCU:\Software\Microsoft\GameBar','AutoGameModeEnabled')
    Capture = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR','AppCaptureEnabled')
    Animations = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced','TaskbarAnimations')
    Transparency = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize','EnableTransparency')
    WidgetsButton = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced','TaskbarDa')
    RecentDocs = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced','Start_TrackDocs')
    SearchWeb = @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search','ConnectedSearchUseWeb')
    FastStartup = @('HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power','HiberbootEnabled')
    HideFileExt = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced','HideFileExt')
    ShowHidden = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced','Hidden')
    EndTask = @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings','TaskbarEndTask')
    AutoUpdateEnabled = @('HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU','NoAutoUpdate')
}

function Get-Recommendation($Use, [bool]$Notebook, [int]$Ram) {
    $game = $Use -in 'Jogos','Uso misto'
    @{
        Plan = if ($game -and !$Notebook) {'Alto desempenho'} else {'Equilibrado'}
        Screen = if ($game) {20} else {10}
        Sleep = if ($game) {60} else {30}
        BatteryScreen = 5
        BatterySleep = 15
        Game = if ($game) {'ligar'} else {'manter o padrão'}
        Visual = if ($Ram -gt 0 -and $Ram -le 8) {'Você tem até 8 GB. Teste reduzir efeitos se a interface estiver lenta.'} else {'Escolha pelo visual. O impacto nos jogos tende a ser pequeno.'}
    }
}

function Call-Power([string[]]$Arguments) {
    $result = & "$env:SystemRoot\System32\powercfg.exe" @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) { throw ($result -join ' ') }
    $result -join ' '
}

function Get-ActivePlan {
    $m = [regex]::Match((Call-Power @('/getactivescheme')), '[a-fA-F0-9]{8}(?:-[a-fA-F0-9]{4}){3}-[a-fA-F0-9]{12}')
    if (!$m.Success) { throw 'Não foi possível identificar o plano ativo.' }
    $m.Value
}

function Read-Undo {
    if (!(Test-Path -LiteralPath $script:Journal)) { return }
    try {
        $json=[IO.File]::ReadAllText($script:Journal).Trim()
        if($json -notmatch '^[\[{]'){throw 'Formato inesperado.'}
        $entries=ConvertFrom-Json -InputObject $json
        foreach($entry in $entries){
            if($null -eq $entry -or $entry -isnot [pscustomobject]){throw 'Entrada inválida.'}
        }
    } catch {
        throw "Não foi possível ler o histórico em $script:Journal. Preserve esse arquivo e a cópia .previous, se existir. $($_.Exception.Message)"
    }
    $entries
}

function Save-Undo([object[]]$Entries) {
    $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $script:Journal))
    $tmp = $script:Journal + '.' + [guid]::NewGuid().ToString() + '.tmp'
    try {
        [IO.File]::WriteAllText($tmp, (ConvertTo-Json -InputObject $Entries -Depth 6))
        if ([IO.File]::Exists($script:Journal)) { [IO.File]::Replace($tmp, $script:Journal, ($script:Journal + ".previous")) }
        else { [IO.File]::Move($tmp, $script:Journal) }
    } finally {
        Remove-Item -LiteralPath $tmp -ErrorAction SilentlyContinue
    }
}

function Get-Preference($Key,[switch]$ForUndo) {
    $path,$name = $RegistryOptions[$Key]
    if(!$path -or !$name){throw 'Preferência desconhecida.'}
    try {$item=Get-Item -LiteralPath $path -ErrorAction Stop}
    catch [System.Management.Automation.ItemNotFoundException] {return $null}
    if ($item.GetValueNames() -contains $name) {
        if ($item.GetValueKind($name) -ne 'DWord') {
            if($ForUndo){Stop-LauncherUndoConflict "$name está com outro tipo de valor e foi preservado."}
            throw "Tipo inesperado para $name."
        }
        return $item.GetValue($name)
    }
    $null
}

function Set-Preference($Key, [int]$Value) {
    $old = Get-Preference $Key
    if ($null -ne $old -and $old -eq $Value) { return }
    Save-Undo (@(Read-Undo) + @{Type='Preference'; Key=$Key; Old=$old; New=$Value})
    $path,$name = $RegistryOptions[$Key]
    if (!(Test-Path -LiteralPath $path)) { $null = New-Item -Path $path -Force }
    $null = New-ItemProperty -LiteralPath $path -Name $name -Value $Value -PropertyType DWord -Force
    if ((Get-Preference $Key) -ne $Value) { throw "Não foi possível verificar $name." }
}

function Get-LauncherTimer([string]$Plan,[string]$Key) {
    if(!('LauncherWindows.PowerTimers' -as [type])){Add-Type -Path (Join-Path $PSScriptRoot 'PowerTimers.cs')}
    $mode,$group,$setting=$Key -split ':'
    $ids=@{
        SUB_VIDEO='7516b95f-f776-4464-8c53-06167f40cc99'
        VIDEOIDLE='3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e'
        SUB_SLEEP='238c9fa8-0aad-41ed-83f4-97be242c8f20'
        STANDBYIDLE='29f6c1db-86da-48c5-9fdb-f2b67b1f44da'
    }
    [LauncherWindows.PowerTimers]::Read([guid]$Plan,[guid]$ids[$group],[guid]$ids[$setting],($mode -eq 'dc'))
}
function Set-LauncherTimer([string]$Plan,[string]$Key,[long]$Seconds) {
    $mode,$group,$setting=$Key -split ':'
    $null=Call-Power @(('/set'+$mode+'valueindex'),$Plan,$group,$setting,$Seconds.ToString())
}
function Update-LauncherTimers([string]$Plan,[hashtable]$Timers,[string]$PreviousActive=$Plan) {
    $previous=[ordered]@{}
    foreach($key in $Timers.Keys){
        $value=Get-LauncherTimer $Plan $key
        if($value -ne ([long]$Timers[$key]*60)){$previous[$key]=$value}
    }
    if(!$previous.Count -and $Plan -eq $PreviousActive){return}
    $written=New-Object 'System.Collections.Generic.List[string]'
    try{
        foreach($key in $previous.Keys){
            $written.Add($key)
            Set-LauncherTimer $Plan $key ([long]$Timers[$key]*60)
        }
        $null=Call-Power @('/setactive',$Plan)
        if((Get-ActivePlan) -ne $Plan){throw 'O plano de energia não ficou ativo.'}
    }catch{
        $original=$_.Exception.Message
        $rollbackIssues=@(foreach($key in $written){
            try{
                if((Get-LauncherTimer $Plan $key) -ne $previous[$key]){
                    Set-LauncherTimer $Plan $key $previous[$key]
                }
            }catch{$_.Exception.Message}
        })
        try{$null=Call-Power @('/setactive',$PreviousActive)}
        catch{$rollbackIssues+=$_.Exception.Message}
        if($rollbackIssues.Count){throw "$original A reversão do plano ficou pendente. $($rollbackIssues -join ' ')"}
        throw $original
    }
}
function Set-LauncherPlan($Plan, [hashtable]$Timers) {
    $old = Get-ActivePlan
    $source = if ($Plan -eq 'Manter plano atual') { $old } else { $Plans[$Plan] }
    if (!$source) { throw 'Plano inválido.' }
    $undoBefore=@(Read-Undo)
    $ownerIndex=-1
    for($i=$undoBefore.Count-1;$i -ge 0;$i--){
        if($undoBefore[$i].Type -eq 'Power' -and $undoBefore[$i].New -eq $old){$ownerIndex=$i;break}
    }
    if($ownerIndex -ge 0){
        $owner=$undoBefore[$ownerIndex]
        if($Plan -eq 'Manter plano atual' -or $owner.Base -eq $source){
            Update-LauncherTimers $old $Timers
            return
        }
    }elseif($source -eq $old){
        $differs=$false
        foreach($key in $Timers.Keys){
            if((Get-LauncherTimer $old $key) -ne ([long]$Timers[$key]*60)){$differs=$true;break}
        }
        if(!$differs){return}
    }
    if($ownerIndex -lt 0 -and $Plan -ne 'Manter plano atual'){
        $available=Call-Power @('/list')
        for($i=$undoBefore.Count-1;$i -ge 0;$i--){
            $candidate=$undoBefore[$i]
            if($candidate.Type -ne 'Power' -or $candidate.Base -ne $source -or !$candidate.New -or
                $available -notmatch [regex]::Escape($candidate.New)){continue}
            $originalFallback=$candidate.Old
            $candidate.Old=$old
            Save-Undo $undoBefore
            try{Update-LauncherTimers $candidate.New $Timers $old}
            catch{
                if((Get-ActivePlan) -eq $old){$candidate.Old=$originalFallback;Save-Undo $undoBefore}
                throw
            }
            return
        }
    }

    $new = [guid]::NewGuid().ToString()
    $undoEntry=@{Type='Power';Old=$old;New=$new;Base=$source}
    Save-Undo ($undoBefore+$undoEntry)
    try {
        $null=Call-Power @('/duplicatescheme',$source,$new)
        $null=Call-Power @('/changename',$new,'Launcher Windows - ajustes')
        foreach($key in $Timers.Keys){Set-LauncherTimer $new $key ([long]$Timers[$key]*60)}
        $null=Call-Power @('/setactive',$new)
        if((Get-ActivePlan) -ne $new){throw 'O plano de energia não ficou ativo.'}
        if($ownerIndex -ge 0){
            $undoEntry.Old=$owner.Old
            $undoEntry.Superseded=@($owner.Superseded | Where-Object {$_}) + @($old)
            $compacted=@(for($i=0;$i -lt $undoBefore.Count;$i++){if($i -ne $ownerIndex){$undoBefore[$i]}})
            Save-Undo ($compacted+$undoEntry)
        }
    }catch{
        $original=$_.Exception.Message
        try{Restore-LauncherPlan @{New=$new;Old=$old};Save-Undo $undoBefore}
        catch{throw "$original Reversão automática pendente: $($_.Exception.Message)"}
        throw $original
    }
    if($ownerIndex -ge 0){
        try{Remove-LauncherSchemes $undoEntry.Superseded}
        catch{Write-Warning 'O plano novo está ativo. Uma cópia antiga ainda pode ser removida por Desfazer ajustes.'}
    }
}

function Initialize-MouseApi {
    if('LauncherWindows.MouseSettings' -as [type]){return}
    Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
namespace LauncherWindows {
    public static class MouseSettings {
        [DllImport("user32.dll", SetLastError = true)]
        private static extern bool SystemParametersInfo(uint action, uint param, [In, Out] int[] values, uint flags);
        public static int[] Read() {
            int[] values = new int[3];
            if (!SystemParametersInfo(3, 0, values, 0)) { throw new Win32Exception(); }
            return values;
        }
        public static void Write(int[] values) {
            if (values == null || values.Length != 3) { throw new ArgumentException("Mouse settings require three values."); }
            if (!SystemParametersInfo(4, 0, values, 3)) { throw new Win32Exception(); }
        }
    }
}
'@
}

function Get-MouseSettings {
    Initialize-MouseApi
    [LauncherWindows.MouseSettings]::Read()
}

function Write-MouseSettings([int[]]$Values) {
    Initialize-MouseApi
    [LauncherWindows.MouseSettings]::Write($Values)
}

function Set-MouseAcceleration([bool]$Enabled) {
    $old=[int[]]@(Get-MouseSettings)
    if($old.Length -ne 3){throw 'A preferência atual do mouse não foi lida.'}
    if([bool]$old[2] -eq $Enabled){return}
    $new=[int[]]$old.Clone()
    $new[2]=[int]$Enabled
    Save-Undo (@(Read-Undo) + @{Type='Mouse'; Old=$old; New=$new})
    Write-MouseSettings $new
    if((@(Get-MouseSettings) -join ',') -ne ($new -join ',')){throw 'O Windows não confirmou o ajuste do ponteiro.'}
}

function Get-LauncherMemoryCompression {
    [bool](Get-MMAgent -ErrorAction Stop).MemoryCompression
}

function Write-LauncherMemoryCompression([bool]$Enabled) {
    if($Enabled){Enable-MMAgent -MemoryCompression -ErrorAction Stop}
    else{Disable-MMAgent -MemoryCompression -ErrorAction Stop}
}

function Set-LauncherMemoryCompression([bool]$Enabled) {
    $old=Get-LauncherMemoryCompression
    if($old -eq $Enabled){return}
    Save-Undo (@(Read-Undo) + @{Type='MemoryCompression'; Old=$old; New=$Enabled})
    Write-LauncherMemoryCompression $Enabled
    if((Get-LauncherMemoryCompression) -ne $Enabled){throw 'A alteração da compressão não foi confirmada.'}
}

function Restore-LauncherPlan($Entry) {
    $new=([guid]$Entry.New).ToString()
    $previous=([guid]$Entry.Old).ToString()
    if($previous -eq $new){throw 'Identificadores de plano inconsistentes.'}
    if((Get-ActivePlan) -eq $new){
        if((Call-Power @('/list')) -notmatch [regex]::Escape($previous)){
            throw 'O plano anterior foi removido. Escolha outro plano nas Opções de Energia e tente Desfazer novamente.'
        }
        $null=Call-Power @('/setactive',$previous)
        if((Get-ActivePlan) -ne $previous){throw 'O plano anterior não ficou ativo.'}
    }
    Remove-LauncherSchemes (@($new)+@($Entry.Superseded | Where-Object {$_}))
}
function Remove-LauncherSchemes([string[]]$PlansToRemove) {
    $list=Call-Power @('/list')
    $active=Get-ActivePlan
    foreach($id in ($PlansToRemove | Select-Object -Unique)){
        $guid=([guid]$id).ToString()
        if($guid -ne $active -and $list -match [regex]::Escape($guid)){$null=Call-Power @('/delete',$guid)}
    }
}
function Stop-LauncherUndoConflict([string]$Message) {
    $error=[InvalidOperationException]::new($Message)
    $error.Data['LauncherUndoConflict']=$true
    throw $error
}
function Undo-LauncherEntry($entry,[bool]$OlderPending=$false) {
        if ($entry.Type -eq 'Preference' -and $RegistryOptions.ContainsKey($entry.Key)) {
            $current = Get-Preference $entry.Key -ForUndo
            $path,$name = $RegistryOptions[$entry.Key]
            if ($OlderPending -and $current -eq $entry.Old) {
                Stop-LauncherUndoConflict "$name já está no valor anterior. O valor atual foi preservado."
            }
            if ($current -ne $entry.Old) {
                if ($current -ne $entry.New) { Stop-LauncherUndoConflict "$name foi alterado fora do launcher e foi preservado." }
                if ($null -eq $entry.Old) { Remove-ItemProperty -LiteralPath $path -Name $name }
                else { Set-ItemProperty -LiteralPath $path -Name $name -Value ([int]$entry.Old) }
            }
        } elseif ($entry.Type -eq 'MemoryCompression') {
            $current=Get-LauncherMemoryCompression
            if($OlderPending -and $current -eq [bool]$entry.Old){
                Stop-LauncherUndoConflict 'A compressão de memória já está no valor anterior. O valor atual foi preservado.'
            }
            if($current -ne [bool]$entry.Old){Write-LauncherMemoryCompression ([bool]$entry.Old)}
        } elseif ($entry.Type -eq 'Mouse') {
            $current=@(Get-MouseSettings) -join ','
            if($OlderPending -and $current -eq ($entry.Old -join ',')){
                Stop-LauncherUndoConflict 'O mouse já está no valor anterior. O ajuste atual foi preservado.'
            }
            if($current -ne ($entry.Old -join ',')){
                if($current -ne ($entry.New -join ',')){Stop-LauncherUndoConflict 'O ajuste do mouse foi modificado fora do launcher e foi preservado.'}
                Write-MouseSettings ([int[]]$entry.Old)
            }
        } elseif ($entry.Type -eq 'Power') {
            Restore-LauncherPlan $entry
        }else{throw 'Entrada de reversão inválida.'}
}
function Get-UndoTarget($Entry) {
    if($Entry.Type -eq 'Preference'){return "Preference/$($Entry.Key)"}
    [string]$Entry.Type
}
function Undo-LauncherChanges {
    $entries=New-Object 'System.Collections.Generic.List[object]'
    foreach($entry in (Read-Undo)){$entries.Add($entry)}
    $blocked=@{}
    $reverted=@{}
    $issues=New-Object 'System.Collections.Generic.List[string]'
    $conflicts=New-Object 'System.Collections.Generic.List[string]'
    $restored=0
    for($i=$entries.Count-1;$i -ge 0;$i--){
        $entry=$entries[$i]
        $target=Get-UndoTarget $entry
        if($blocked.ContainsKey($target)){continue}
        $olderPending=$false
        if(!$reverted.ContainsKey($target)){
            for($j=$i-1;$j -ge 0;$j--){
                if((Get-UndoTarget $entries[$j]) -eq $target){$olderPending=$true;break}
            }
        }
        try{
            Undo-LauncherEntry $entry $olderPending
            $reverted[$target]=$true
            $restored++
        }
        catch{
            if(!$_.Exception.Data['LauncherUndoConflict']){
                $blocked[$target]=$true
                $issues.Add($_.Exception.Message)
                continue
            }
            $conflicts.Add($_.Exception.Message)
            # Remove the entire chain in one journal write.
            for($j=$i-1;$j -ge 0;$j--){
                if((Get-UndoTarget $entries[$j]) -eq $target){$entries.RemoveAt($j);$i--}
            }
        }
        $entries.RemoveAt($i)
        Save-Undo -Entries ($entries.ToArray())
    }
    [pscustomobject]@{Restored=$restored;Conflicts=$conflicts.ToArray();Errors=$issues.ToArray()}
}

function Test-PackageId([string]$Id) {
    $Id -cmatch '\A(?:[A-Za-z0-9][A-Za-z0-9._+-]{0,159}|\{[0-9A-Fa-f-]{36}\})\z'
}

