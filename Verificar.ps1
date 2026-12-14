$ErrorActionPreference='Stop'
. "$PSScriptRoot\Core.ps1"
. "$PSScriptRoot\Inventory.ps1"
. "$PSScriptRoot\Maintenance.ps1"
. "$PSScriptRoot\Diagnostics.ps1"
. "$PSScriptRoot\Policies.ps1"
$script:Journal=Join-Path $PSScriptRoot ("LauncherWindows.test." + [guid]::NewGuid() + ".json")
try {
    if ((Get-Recommendation 'Jogos' $false 16).Plan -ne 'Alto desempenho') { throw 'Perfil desktop.' }
    if ((Get-Recommendation 'Jogos' $true 8).Plan -ne 'Equilibrado') { throw 'Perfil notebook.' }
    if (!(Test-PackageId 'Valve.Steam') -or (Test-PackageId 'Valve.Steam --force')) { throw 'Validação de ID.' }
    $msix=[pscustomobject]@{CanRemove=$true; Kind='Appx'; Key='Microsoft.Sample_1.0.0.0_x64__abcdefghijklm'; Name='Exemplo'}
    $job=Get-UninstallJob $msix ''
    $decoded=[Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($job.Args[-1]))
    if($decoded -notmatch 'Remove-AppxPackage' -or $decoded -match '-AllUsers'){throw 'Remoção MSIX fora do perfil.'}
    $desktop=[pscustomobject]@{CanRemove=$true;Kind='WinGet'; Key='App de Exemplo'; Product=''; Scope='machine';Name='App de Exemplo'}
    $job=Get-UninstallJob $desktop 'winget.exe'
    if($job.Args -notcontains '"App de Exemplo"' -or $job.Args -notcontains '--exact'){throw 'Correspondência exata WinGet.'}
    $denied=$false
    $msix.CanRemove=$false
    try { $null=Get-UninstallJob $msix '' } catch { $denied=$true }
    if(!$denied){throw 'Pacote protegido aceito.'}
    $msix | Add-Member NoteProperty AdvancedOnly $true
    if((Test-RemovalAllowed $msix $false) -or !(Test-RemovalAllowed $msix $true)){throw 'Modo avançado não respeitado.'}
    $null=Get-UninstallJob $msix '' $true
    $msix.AdvancedOnly=$false
    if(Test-RemovalAllowed $msix $true){throw 'Modo avançado ignorou um bloqueio definitivo.'}
    $script:MouseState=[int[]]@(6,10,2)
    function Get-MouseSettings { $script:MouseState }
    function Write-MouseSettings([int[]]$Values) { $script:MouseState=[int[]]$Values.Clone() }
    Set-MouseAcceleration $false
    if(($script:MouseState -join ',') -ne '6,10,0'){throw 'Aceleração não foi desativada.'}
    $null=Undo-LauncherChanges
    if(($script:MouseState -join ',') -ne '6,10,2'){throw 'Reversão do mouse.'}
    $sensor=$PolicyCatalog | Where-Object Id -EQ 'PolicySensors'
    if((Get-PolicyState $sensor 'Professional' 26200 $true) -ne 'Hidden'){throw 'Sensores visíveis no Notebook.'}
    if((Get-PolicyState $sensor 'Professional' 26200 $false) -ne 'Available'){throw 'Sensores ausentes no Desktop.'}
    if((Get-PolicyState $sensor 'Core' 26200 $false) -ne 'Unsupported'){throw 'Uma política do Pro ficou disponível no Home.'}
    $explorer=$PolicyCatalog | Where-Object Id -EQ 'PolicyExplorerGraph'
    if((Get-PolicyState $explorer 'Enterprise' 22000 $false) -ne 'Unsupported' -or
        (Get-PolicyState $explorer 'Enterprise' 22621 $false) -ne 'Available'){
        throw 'O requisito de versão da política do Explorador não foi respeitado.'
    }
    $script:RecordedPolicy=$null
    function Set-Preference($Key,$Value){$script:RecordedPolicy="$Key=$Value"}
    $denied=$false
    try{Set-OptimizationPolicy 'PolicySensors' 'Professional' 26200 $true}catch{$denied=$true}
    if(!$denied -or $script:RecordedPolicy){throw 'A gravação da política de sensores escapou da proteção do perfil.'}
    Set-OptimizationPolicy 'PolicySensors' 'Professional' 26200 $false
    if($script:RecordedPolicy -ne 'PolicySensors=1'){throw 'A política de sensores não gera o valor esperado.'}
    $script:PolicyWriteList=@()
    function Set-Preference($Key,$Value){$script:PolicyWriteList+="$Key=$Value"}
    Set-OptimizationPolicy 'PolicyUpdateNotify' 'Professional' 26200 $false
    if(($script:PolicyWriteList -join ',') -ne 'PolicyUpdateNotify=2,AutoUpdateEnabled=0'){throw 'Windows Update deve continuar habilitado.'}
    $script:UpdateOptions=4
    & {
        function Set-Preference($Key,$Value){
            if($Key -eq 'AutoUpdateEnabled'){throw 'Falha simulada na segunda gravação.'}
            Save-Undo (@(Read-Undo)+@{Type='Preference';Key=$Key;Old=$script:UpdateOptions;New=$Value})
            $script:UpdateOptions=$Value
        }
        function Get-Preference($Key){$script:UpdateOptions}
        function Set-ItemProperty($LiteralPath,$Name,$Value){$script:UpdateOptions=$Value}
        $failure=$null
        try{Set-OptimizationPolicy 'PolicyUpdateNotify' 'Professional' 26200 $false}
        catch{$failure=$_.Exception.Message}
        if($failure -notmatch 'foram revertidas' -or $script:UpdateOptions -ne 4 -or @(Read-Undo).Count){
            throw "Falha no Windows Update deixou uma política parcialmente aplicada. Estado=$script:UpdateOptions. Erro=$failure"
        }
    }
    [IO.File]::WriteAllText($script:Journal,' ')
    $journalError=$null
    try{$null=Read-Undo}catch{$journalError=$_.Exception.Message}
    if($journalError -notmatch 'Não foi possível ler o histórico'){throw 'Histórico inválido foi tratado como vazio.'}
    Save-Undo @()
    if(!(Test-SetupApp ([pscustomobject]@{Kind='Appx';Key='Clipchamp.Clipchamp_2.0.0.0_x64__sample'})) -or
        (Test-SetupApp ([pscustomobject]@{Kind='Appx';Key='Microsoft.WindowsStore_1.0.0.0_x64__sample'}))){
        throw 'Filtro de aplicativos do autounattend incorreto.'
    }
    $script:Compression=$true
    function Get-LauncherMemoryCompression {$script:Compression}
    function Write-LauncherMemoryCompression([bool]$Enabled){$script:Compression=$Enabled}
    Set-LauncherMemoryCompression $false
    if($script:Compression){throw 'Compressão não foi alterada na simulação.'}
    $null=Undo-LauncherChanges
    if(!$script:Compression){throw 'Compressão não foi revertida na simulação.'}
    $script:Active=[guid]::NewGuid().ToString()
    $previous=$script:Active
    $unrelated=[guid]::NewGuid().ToString()
    $script:Known=@($previous,$unrelated)
    $script:TimerValues=@{}
    function Get-LauncherTimer($Plan,$Key){[long]$script:TimerValues["$Plan/$Key"]}
    $script:Calls=New-Object 'System.Collections.Generic.List[object]'
    $script:RejectPower=$false
    $script:FailAfterWrite=$null
    function Get-ActivePlan { $script:Active }
    function Call-Power([string[]]$Arguments) {
        $script:Calls.Add($Arguments)
        if($script:RejectPower -and $Arguments[0] -eq '/setacvalueindex'){throw 'Temporizador não suportado (simulação).'}
        if($Arguments[0] -in '/setacvalueindex','/setdcvalueindex'){
            $mode=if($Arguments[0] -eq '/setacvalueindex'){'ac'}else{'dc'}
            $key='{0}/{1}:{2}:{3}' -f $Arguments[1],$mode,$Arguments[2],$Arguments[3]
            $script:TimerValues[$key]=[long]$Arguments[4]
            if($Arguments[4] -eq $script:FailAfterWrite){throw 'Falha simulada depois de gravar.'}
        }
        switch ($Arguments[0]) {
            '/duplicatescheme' { $script:Known+= $Arguments[2] }
            '/setactive' { $script:Active=$Arguments[1] }
            '/delete' { $script:Known=@($script:Known | Where-Object { $_ -ne $Arguments[1] }) }
            '/list' { $script:Known -join ' ' }
        }
    }
    Set-LauncherPlan 'Manter plano atual' @{'ac:SUB_VIDEO:VIDEOIDLE'=0}
    if($script:Known.Count -ne 2 -or $script:Calls.Count -or @(Read-Undo).Count){
        throw 'Um temporizador que já tinha o valor solicitado gerou alterações.'
    }
    Set-LauncherPlan 'Equilibrado' @{'ac:SUB_VIDEO:VIDEOIDLE'=20}
    $test=@($script:Calls | Where-Object { $_[0] -eq '/setacvalueindex' })
    if ($test.Count -ne 1 -or $test[0][4] -ne '1200') { throw 'Tempo do plano.' }
    $managed=$script:Active
    for($i=0;$i -lt 5;$i++){Set-LauncherPlan 'Equilibrado' @{'ac:SUB_VIDEO:VIDEOIDLE'=20}}
    Set-LauncherPlan 'Manter plano atual' @{'dc:SUB_SLEEP:STANDBYIDLE'=15}
    $test=@($script:Calls | Where-Object { $_[0] -eq '/duplicatescheme' })
    if($test.Count -ne 1 -or $script:Active -ne $managed -or @(Read-Undo).Count -ne 1){throw 'Reaplicar energia duplicou um plano.'}
    if((Get-LauncherTimer $managed 'dc:SUB_SLEEP:STANDBYIDLE') -ne 900){throw 'Alterar temporizador não atualizou o plano existente.'}
    $script:FailAfterWrite='1800'
    $failure=$null
    try{Set-LauncherPlan 'Manter plano atual' @{'ac:SUB_VIDEO:VIDEOIDLE'=30}}
    catch{$failure=$_.Exception.Message}
    $script:FailAfterWrite=$null
    if($failure -notmatch 'Falha simulada' -or (Get-LauncherTimer $managed 'ac:SUB_VIDEO:VIDEOIDLE') -ne 1200){
        throw 'Uma falha depois da gravação deixou o temporizador alterado.'
    }
    $script:Active=$unrelated
    Set-LauncherPlan 'Equilibrado' @{'ac:SUB_VIDEO:VIDEOIDLE'=25}
    if($script:Active -ne $managed -or $script:Known.Count -ne 3 -or @(Read-Undo).Count -ne 1 -or
        (Get-LauncherTimer $managed 'ac:SUB_VIDEO:VIDEOIDLE') -ne 1500){
        throw 'Retomar um plano após troca manual criou cópia ou ignorou o temporizador.'
    }
    Set-LauncherPlan 'Alto desempenho' @{}
    if($script:Active -eq $managed -or $script:Known -contains $managed -or @(Read-Undo).Count -ne 1){
        throw 'Troca de plano deixou uma cópia antiga ou um registro duplicado.'
    }
    $report=Undo-LauncherChanges
    if ($report.Restored -ne 1 -or $script:Active -ne $unrelated -or $script:Known.Count -ne 2 -or $script:Known -notcontains $previous -or @(Read-Undo).Count) { throw 'Reversão de energia.' }
    $script:Active=$previous
    $script:RejectPower=$true
    $failure=$null
    try{Set-LauncherPlan 'Equilibrado' @{'ac:SUB_VIDEO:VIDEOIDLE'=20}}
    catch{$failure=$_.Exception.Message}
    if(!$failure -or $script:Known.Count -ne 2 -or $script:Active -ne $previous -or @(Read-Undo).Count){
        throw 'Falha de temporizador deixou plano inativo ou registro de reversão órfão.'
    }
    $script:RejectPower=$false
    $legacy=[guid]::NewGuid().ToString()
    $script:Known+=$legacy
    $script:Active=$legacy
    Save-Undo @(@{Type='Power';Old=$previous;New=$legacy})
    Set-LauncherPlan 'Manter plano atual' @{'ac:SUB_VIDEO:VIDEOIDLE'=25}
    if($script:Active -ne $legacy -or (Get-LauncherTimer $legacy 'ac:SUB_VIDEO:VIDEOIDLE') -ne 1500){
        throw 'O plano antigo não foi reaproveitado.'
    }
    $null=Undo-LauncherChanges
    if($script:Active -ne $previous -or $script:Known -contains $legacy){throw 'O plano antigo não foi revertido.'}

    $entryA=@{Type='Preference';Key='Transparency';Old=1;New=0}
    $entryB=@{Type='Preference';Key='Capture';Old=1;New=0}
    $entryC=@{Type='Preference';Key='Transparency';Old=0;New=1}
    $script:SimulatedPreferences=@{Transparency=$null;Capture=0}
    function Get-Preference($Key){$script:SimulatedPreferences[$Key]}
    function Set-ItemProperty($LiteralPath,$Name,$Value){
        if($Name -ne 'AppCaptureEnabled'){throw 'Outra preferência foi alterada.'}
        $script:SimulatedPreferences.Capture=$Value
    }
    Save-Undo @($entryA,$entryB,$entryC)
    $report=Undo-LauncherChanges
    if($report.Conflicts.Count -ne 1 -or $report.Errors.Count -or $report.Restored -ne 1 -or
        $null -ne $script:SimulatedPreferences.Transparency -or $script:SimulatedPreferences.Capture -ne 1 -or @(Read-Undo).Count){
        throw 'Uma alteração externa impediu a reversão de outra preferência ou ficou na fila.'
    }
    $report=Undo-LauncherChanges
    if($report.Conflicts.Count -or $report.Errors.Count -or $report.Restored){throw 'A fila de reversão deveria estar vazia.'}
    $script:SimulatedPreferences.Transparency=0
    Save-Undo @($entryA,$entryC)
    $report=Undo-LauncherChanges
    if($report.Conflicts.Count -ne 1 -or $script:SimulatedPreferences.Transparency -ne 0 -or @(Read-Undo).Count){
        throw 'Desfazer sobrescreveu um valor intermediário restaurado manualmente.'
    }
    Save-Undo @($entryA,$entryB,$entryC)
    $script:Attempts=@()
    function Undo-LauncherEntry($entry) {
        $script:Attempts+="$($entry.Key)=$($entry.New)"
        if($entry.Key -eq 'Transparency'){throw 'Falha ao gravar (simulação).'}
    }
    $report=Undo-LauncherChanges
    if($report.Conflicts.Count -or $report.Errors.Count -ne 1 -or $report.Restored -ne 1 -or
        ($script:Attempts -join ',') -ne 'Transparency=1,Capture=0' -or @(Read-Undo).Count -ne 2){
        throw 'Uma falha temporária foi descartada ou bloqueou ajustes independentes.'
    }
    Save-Undo @()
    $selected=[pscustomobject]@{Name='A';Key='A';Product='';Scope='machine';Kind='WinGet';Identity='A-32';Version='1.0';CanRemove=$true;AdvancedOnly=$false}
    $other=[pscustomobject]@{Name='A';Key='A';Product='';Scope='machine';Kind='WinGet';Identity='A-64';Version='2.0';CanRemove=$true;AdvancedOnly=$false}
    if(@(Resolve-UninstallTargets @($selected) @($selected) $false).Count -ne 1){throw 'App válido recusado.'}
    $denied=$false
    try{$null=Resolve-UninstallTargets @($selected) @($selected,$other) $false}catch{$denied=$true}
    if(!$denied){throw 'Seleção ambígua aceita.'}
    $other.Identity=$selected.Identity
    $denied=$false
    try{$null=Resolve-UninstallTargets @($selected) @($other) $false}catch{$denied=$true}
    if(!$denied){throw 'Seleção de versão desatualizada aceita.'}
    $testDir=Join-Path $PSScriptRoot ('cleanup-test-' + [guid]::NewGuid())
    $null=[IO.Directory]::CreateDirectory($testDir)
    function Get-CleanupRoot([string]$Category){$testDir}
    $category='Temporários do usuário'
    $eligible=Join-Path $testDir 'antigo.tmp'
    $changed=Join-Path $testDir 'alterado.tmp'
    $newer=Join-Path $testDir 'novo.tmp'
    $locked=Join-Path $testDir 'aberto.tmp'
    $replaced=Join-Path $testDir 'substituido.tmp'
    $movedOriginal=Join-Path $testDir 'original.tmp'
    $retimestamped=Join-Path $testDir 'data-restaurada.tmp'
    $decoy=Join-Path $PSScriptRoot ('cleanup-outside-' + [guid]::NewGuid() + '.tmp')
    try{
        foreach($p in @($eligible,$changed,$newer,$locked,$replaced,$retimestamped,$decoy)){[IO.File]::WriteAllText($p,'arquivo de teste')}
        foreach($p in @($eligible,$changed,$locked,$replaced,$retimestamped)){[IO.File]::SetLastWriteTimeUtc($p,[DateTime]::UtcNow.AddDays(-10))}
        $preview=@(Get-CleanupPreview @($category))
        if($preview.Count -ne 5){throw 'A filtragem por idade falhou.'}
        $originalSnapshot=($preview | Where-Object Path -EQ $retimestamped).Snapshot
        [IO.File]::WriteAllText($retimestamped,'xxxxxxxxxxxxxxxx')
        [IO.File]::SetLastWriteTimeUtc($retimestamped,[DateTime]::FromFileTimeUtc($originalSnapshot.Stamp))
        $oldFile=$preview | Where-Object Path -EQ $replaced
        [IO.File]::Move($replaced,$movedOriginal)
        [IO.File]::WriteAllText($replaced,'arquivo de teste')
        [IO.File]::SetCreationTimeUtc($replaced,[DateTime]::FromFileTimeUtc($oldFile.Snapshot.Created))
        [IO.File]::SetLastWriteTimeUtc($replaced,[DateTime]::FromFileTimeUtc($oldFile.Snapshot.Stamp))
        $replacement=[LauncherWindows.CleanupFile]::Inspect($replaced)
        if(!$replacement -or $replacement.Bytes -ne $oldFile.Bytes -or $replacement.Stamp -ne $oldFile.Snapshot.Stamp -or
            $replacement.Created -ne $oldFile.Snapshot.Created){
            throw 'O arquivo substituto do teste deveria ter os mesmos metadados do original.'
        }
        Add-Content -LiteralPath $changed -Value 'arquivo alterado depois da prévia'
        $preview+=[pscustomobject]@{Category=$category;Path=$decoy;Bytes=(Get-Item $decoy).Length;Stamp=(Get-Item $decoy).LastWriteTimeUtc.Ticks}
        $handle=[IO.File]::Open($locked,[IO.FileMode]::Open,[IO.FileAccess]::ReadWrite,[IO.FileShare]::ReadWrite)
        try{$result=Invoke-SelectedCleanup $preview}finally{$handle.Dispose()}
        if(!(Test-Path $locked) -or $result.Removed -ne 1 -or $result.Skipped -ne 5 -or !(Test-Path $retimestamped) -or !(Test-Path $replaced) -or !(Test-Path $movedOriginal) -or (Test-Path $eligible) -or !(Test-Path $changed) -or !(Test-Path $newer) -or !(Test-Path $decoy)){
            throw "Limpeza inesperada: removidos=$($result.Removed), ignorados=$($result.Skipped), antigo=$(Test-Path $eligible), alterado=$(Test-Path $changed)."
        }
    }finally{
        foreach($p in @($eligible,$changed,$newer,$locked,$replaced,$movedOriginal,$retimestamped,$decoy)){if(Test-Path -LiteralPath $p){Remove-Item -LiteralPath $p}}
        if(Test-Path -LiteralPath $testDir){Remove-Item -LiteralPath $testDir}
    }
    $baselinePath=$script:Journal+'.ram'
    try{
        $first=[pscustomobject]@{Time='2026-12-13T15:00:00Z';Boot='2026-12-13T14:40:00Z';UptimeMinutes=20;TotalKiB=16000000;UsedKiB=6400000;AvailableKiB=9600000}
        $second=[pscustomobject]@{Time='2026-12-13T15:04:00Z';Boot=$first.Boot;UptimeMinutes=24;TotalKiB=16000000;UsedKiB=6144000;AvailableKiB=9856000}
        Save-RamBaseline $first $baselinePath
        $result=Compare-RamSamples (Read-RamBaseline $baselinePath) $second
        if($result.DeltaMiB -ne -250 -or $result.BootGapMinutes -ne 4){throw 'Comparação de RAM incorreta.'}
        Save-RamBaseline $second $baselinePath
        if((Read-RamBaseline $baselinePath).UsedKiB -ne 6144000){throw 'A referência não foi substituída.'}
        [IO.File]::WriteAllText($baselinePath,'{"Time":"inválida"}')
        $ramError=$null
        try{$null=Read-RamBaseline $baselinePath}catch{$ramError=$_.Exception.Message}
        if($ramError -notmatch 'referência de RAM está inválida'){throw 'Referência de RAM inválida foi aceita.'}
        if((Get-OemDriverLink 'Dell Inc.') -ne 'https://www.dell.com/support/home/' -or (Get-OemDriverLink 'Desconhecido')){throw 'Roteamento de drivers incorreto.'}
    }finally{
        foreach($p in @($baselinePath,($baselinePath+'.previous'))){if(Test-Path -LiteralPath $p){Remove-Item -LiteralPath $p}}
    }
    'Perfis, planos de energia, reversão em conflito, remoção de apps, limpeza, drivers e RAM: OK.'
} finally {
    foreach($f in @($script:Journal,($script:Journal + ".previous"))){if(Test-Path -LiteralPath $f){Remove-Item -LiteralPath $f}}
}

