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
    Undo-LauncherChanges
    if(($script:MouseState -join ',') -ne '6,10,2'){throw 'Reversão do mouse.'}
    $sensor=$PolicyCatalog | Where-Object Id -EQ 'PolicySensors'
    if((Get-PolicyState $sensor 'Professional' 26200 $true) -ne 'Hidden'){throw 'Sensores visíveis no Notebook.'}
    if((Get-PolicyState $sensor 'Professional' 26200 $false) -ne 'Available'){throw 'Sensores ausentes no Desktop.'}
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
    if(!(Test-SetupApp ([pscustomobject]@{Kind='Appx';Key='Clipchamp.Clipchamp_2.0.0.0_x64__sample'})) -or
        (Test-SetupApp ([pscustomobject]@{Kind='Appx';Key='Microsoft.WindowsStore_1.0.0.0_x64__sample'}))){
        throw 'Filtro de aplicativos do autounattend incorreto.'
    }
    $script:Compression=$true
    function Get-LauncherMemoryCompression {$script:Compression}
    function Write-LauncherMemoryCompression([bool]$Enabled){$script:Compression=$Enabled}
    Set-LauncherMemoryCompression $false
    if($script:Compression){throw 'Compressão não foi alterada na simulação.'}
    Undo-LauncherChanges
    if(!$script:Compression){throw 'Compressão não foi revertida na simulação.'}
    $script:Active=[guid]::NewGuid().ToString()
    $previous=$script:Active
    $script:Known=@($previous)
    $script:Calls=New-Object 'System.Collections.Generic.List[object]'
    function Get-ActivePlan { $script:Active }
    function Call-Power([string[]]$Arguments) {
        $script:Calls.Add($Arguments)
        switch ($Arguments[0]) {
            '/duplicatescheme' { $script:Known+= $Arguments[2] }
            '/setactive' { $script:Active=$Arguments[1] }
            '/delete' { $script:Known=@($script:Known | Where-Object { $_ -ne $Arguments[1] }) }
            '/list' { $script:Known -join ' ' }
        }
    }
    Set-LauncherPlan 'Equilibrado' @{'ac:SUB_VIDEO:VIDEOIDLE'=20}
    $test=@($script:Calls | Where-Object { $_[0] -eq '/setacvalueindex' })
    if ($test.Count -ne 1 -or $test[0][4] -ne '1200') { throw 'Tempo do plano.' }
    Set-LauncherPlan 'Manter plano atual' @{'dc:SUB_SLEEP:STANDBYIDLE'=15}
    if (@(Read-Undo).Count -ne 2) { throw 'Registro de reversão.' }
    Undo-LauncherChanges
    if ($script:Active -ne $previous -or $script:Known.Count -ne 1 -or @(Read-Undo).Count) { throw 'Reversão de energia.' }
    $testDir=Join-Path $PSScriptRoot ('cleanup-test-' + [guid]::NewGuid())
    $null=[IO.Directory]::CreateDirectory($testDir)
    function Get-CleanupRoot([string]$Category){$testDir}
    $category='Temporários do usuário'
    $eligible=Join-Path $testDir 'antigo.tmp'
    $changed=Join-Path $testDir 'alterado.tmp'
    $newer=Join-Path $testDir 'novo.tmp'
    $decoy=Join-Path $PSScriptRoot ('cleanup-outside-' + [guid]::NewGuid() + '.tmp')
    try{
        foreach($p in @($eligible,$changed,$newer,$decoy)){[IO.File]::WriteAllText($p,'arquivo de teste')}
        foreach($p in @($eligible,$changed)){[IO.File]::SetLastWriteTimeUtc($p,[DateTime]::UtcNow.AddDays(-10))}
        $preview=@(Get-CleanupPreview @($category))
        if($preview.Count -ne 2){throw 'A filtragem por idade falhou.'}
        Add-Content -LiteralPath $changed -Value 'arquivo alterado depois da prévia'
        $preview+=[pscustomobject]@{Category=$category;Path=$decoy;Bytes=(Get-Item $decoy).Length;Stamp=(Get-Item $decoy).LastWriteTimeUtc.Ticks}
        $result=Invoke-SelectedCleanup $preview
        if($result.Removed -ne 1 -or $result.Skipped -ne 2 -or (Test-Path $eligible) -or !(Test-Path $changed) -or !(Test-Path $newer) -or !(Test-Path $decoy)){
            throw 'A limpeza não preservou os arquivos esperados.'
        }
    }finally{
        foreach($p in @($eligible,$changed,$newer,$decoy)){if(Test-Path -LiteralPath $p){Remove-Item -LiteralPath $p}}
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
        if((Get-OemDriverLink 'Dell Inc.') -ne 'https://www.dell.com/support/home/' -or (Get-OemDriverLink 'Desconhecido')){throw 'Roteamento de drivers incorreto.'}
    }finally{
        foreach($p in @($baselinePath,($baselinePath+'.previous'))){if(Test-Path -LiteralPath $p){Remove-Item -LiteralPath $p}}
    }
    'Perfis, inventário, reversão, limpeza, drivers e medição de RAM: OK.'
} finally {
    foreach($f in @($script:Journal,($script:Journal + ".previous"))){if(Test-Path -LiteralPath $f){Remove-Item -LiteralPath $f}}
}

