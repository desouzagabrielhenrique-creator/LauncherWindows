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
    if (Test-Path -LiteralPath $script:Journal) {
        foreach ($entry in (ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($script:Journal)))) { if ($null -ne $entry) { $entry } }
    }
}

function Save-Undo([object[]]$Entries) {
    $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $script:Journal))
    $tmp = $script:Journal + '.' + $PID + '.tmp'
    [IO.File]::WriteAllText($tmp, (ConvertTo-Json -InputObject $Entries -Depth 6))
    if ([IO.File]::Exists($script:Journal)) { [IO.File]::Replace($tmp, $script:Journal, ($script:Journal + ".previous")) }
    else { [IO.File]::Move($tmp, $script:Journal) }
}

function Get-Preference($Key) {
    $path,$name = $RegistryOptions[$Key]
    $item = Get-Item -LiteralPath $path -ErrorAction SilentlyContinue
    if ($item -and $item.GetValueNames() -contains $name) {
        if ($item.GetValueKind($name) -ne 'DWord') { throw "Tipo inesperado para $name." }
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

function Set-LauncherPlan($Plan, [hashtable]$Timers) {
    $old = Get-ActivePlan
    $source = if ($Plan -eq 'Manter plano atual') { $old } else { $Plans[$Plan] }
    if (!$source) { throw 'Plano inválido.' }
    $new = [guid]::NewGuid().ToString()
    Save-Undo (@(Read-Undo) + @{Type='Power'; Old=$old; New=$new})
    $null = Call-Power @('/duplicatescheme',$source,$new)
    $null = Call-Power @('/changename',$new,'Launcher Windows - ajustes')
    foreach ($key in $Timers.Keys) {
        $mode,$sub,$setting = $key -split ':'
        $seconds = ([int]$Timers[$key] * 60).ToString()
        $null = Call-Power @(('/set' + $mode + 'valueindex'), $new,$sub,$setting,$seconds)
    }
    $null = Call-Power @('/setactive',$new)
    if ((Get-ActivePlan) -ne $new) { throw 'O plano de energia não ficou ativo.' }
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

function Undo-LauncherChanges {
    $items = @(Read-Undo)
    for ($i=$items.Count-1; $i -ge 0; $i--) {
        $entry = $items[$i]
        if ($entry.Type -eq 'Preference' -and $RegistryOptions.ContainsKey($entry.Key)) {
            $current = Get-Preference $entry.Key
            $path,$name = $RegistryOptions[$entry.Key]
            if ($current -ne $entry.Old) {
                if ($current -ne $entry.New) { throw "$name foi alterado fora do launcher. Esse ajuste foi preservado." }
                if ($null -eq $entry.Old) { Remove-ItemProperty -LiteralPath $path -Name $name }
                else { Set-ItemProperty -LiteralPath $path -Name $name -Value ([int]$entry.Old) }
            }
        } elseif ($entry.Type -eq 'MemoryCompression') {
            $current=Get-LauncherMemoryCompression
            if($current -ne [bool]$entry.Old){Write-LauncherMemoryCompression ([bool]$entry.Old)}
        } elseif ($entry.Type -eq 'Mouse') {
            $current=@(Get-MouseSettings) -join ','
            if($current -ne ($entry.Old -join ',')){
                if($current -ne ($entry.New -join ',')){throw 'O ajuste do mouse foi modificado fora do launcher e foi preservado.'}
                Write-MouseSettings ([int[]]$entry.Old)
            }
        } elseif ($entry.Type -eq 'Power') {
            $new = ([guid]$entry.New).ToString()
            $previous = ([guid]$entry.Old).ToString()
            if ((Get-ActivePlan) -eq $new) { $null = Call-Power @('/setactive',$previous) }
            if ((Call-Power @('/list')) -match [regex]::Escape($new)) { $null = Call-Power @('/delete',$new) }
        } else { throw 'Entrada de reversão inválida.' }
        $remaining = if ($i -gt 0) { @($items[0..($i-1)]) } else { @() }
        Save-Undo -Entries $remaining
    }
}

function Test-PackageId([string]$Id) {
    $Id -cmatch '\A(?:[A-Za-z0-9][A-Za-z0-9._+-]{0,159}|\{[0-9A-Fa-f-]{36}\})\z'
}

