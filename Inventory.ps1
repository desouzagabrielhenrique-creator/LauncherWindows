function Get-InstalledApps {
    [CmdletBinding()]
    param()
    if (![Environment]::Is64BitProcess -and [Environment]::Is64BitOperatingSystem) {
        throw 'Abra o launcher com o Windows PowerShell de 64 bits para listar as duas arquiteturas.'
    }

    $locations=@(
        @{Path='HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'; Scope='machine'},
        @{Path='HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'; Scope='machine'},
        @{Path='HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'; Scope='user'}
    )
    foreach($location in $locations) {
        foreach($key in (Get-ChildItem -LiteralPath $location.Path -ErrorAction SilentlyContinue)){
            $name=[string]$key.GetValue('DisplayName')
            if(!$name.Trim()){continue}
            $publisher=[string]$key.GetValue('Publisher')
            $hardBlock=$key.GetValue('NoRemove') -eq 1 -or
                (!$key.GetValue('UninstallString') -and !$key.GetValue('QuietUninstallString')) -or
                $name -match '(?i)Security Update|Windows Update|Microsoft Defender|Windows Security|Microsoft Edge WebView2'
            $caution=$key.GetValue('SystemComponent') -eq 1 -or [bool]$key.GetValue('ParentKeyName') -or
                $name -match '(?i)Microsoft Visual C\+\+|Windows Driver Package|Update for Microsoft'
            $validName=$name -notmatch '["\x00-\x1F]'
            $product=if($key.PSChildName -cmatch '\A\{[0-9A-Fa-f-]{36}\}\z' -and $key.GetValue('WindowsInstaller') -eq 1){$key.PSChildName}else{''}
            [pscustomobject]@{
                Name=$name; Publisher=$publisher; Version=[string]$key.GetValue('DisplayVersion')
                Origin='Desktop'; Scope=$location.Scope; Kind='WinGet'; Key=$name; Product=$product
                Identity=$key.Name
                CanRemove=(!$hardBlock -and !$caution -and $validName)
                AdvancedOnly=(!$hardBlock -and $caution -and $validName)
            }
        }
    }

    $friendly=@{}
    if(Get-Command Get-StartApps -ErrorAction SilentlyContinue){
        try{
            foreach($app in (Get-StartApps -ErrorAction Stop)){
                if($app.AppID -match '^([^!]+)!'){$friendly[$Matches[1]]=$app.Name}
            }
        }catch{Write-Warning 'Não foi possível obter os nomes do menu Iniciar.'}
    }
    try {
        $packages=@(Get-AppxPackage -PackageTypeFilter Main,Framework,Resource,Bundle -ErrorAction Stop)
    } catch {
        Write-Warning "A lista de apps do Windows ficou indisponível: $($_.Exception.Message)"
        return
    }
    foreach($package in $packages){
        $label=$friendly[$package.PackageFamilyName]
        if(!$label){$label=$package.Name}
        $origin=if($package.Name -match '^(Microsoft|Windows)\.'){'Windows / Microsoft'}else{'Microsoft Store / MSIX'}
        $location=[string]$package.InstallLocation
        $systemDirectory=Join-Path $env:SystemRoot 'SystemApps'
        $hardBlock=$package.NonRemovable -or $package.IsFramework -or $package.IsResourcePackage -or
            $package.IsBundle -or ($location -like "$systemDirectory\*") -or
            $package.Name -match '^Microsoft\.(WindowsStore|StorePurchaseApp|DesktopAppInstaller|SecHealthUI|GamingServices)$'
        [pscustomobject]@{
            Name=$label; Publisher=[string]$package.PublisherDisplayName; Version=[string]$package.Version
            Origin=$origin; Scope='user'; Kind='Appx'; Key=$package.PackageFullName; Product=''
            Identity=$package.PackageFullName
            CanRemove=(!$hardBlock -and $package.Name -notmatch '^Microsoft\.(Xbox|Windows\.Photos|ScreenSketch)' -and $package.PackageFullName -cmatch '\A[A-Za-z0-9._-]+\z')
            AdvancedOnly=(!$hardBlock -and $package.Name -match '^Microsoft\.(Xbox|Windows\.Photos|ScreenSketch)' -and $package.PackageFullName -cmatch '\A[A-Za-z0-9._-]+\z')
        }
    }
}

$SetupAppIds=@(
    'Microsoft.Microsoft3DViewer','Microsoft.BingSearch','Clipchamp.Clipchamp','Microsoft.Copilot',
    'Microsoft.Windows.Ai.Copilot.Provider','Microsoft.549981C3F5F10','Microsoft.Windows.DevHome',
    'MicrosoftCorporationII.MicrosoftFamily','Microsoft.WindowsFeedbackHub','Microsoft.Edge.GameAssist',
    'Microsoft.GetHelp','Microsoft.Getstarted','Microsoft.WindowsMaps','Microsoft.MixedReality.Portal',
    'Microsoft.BingNews','Microsoft.MicrosoftOfficeHub','Microsoft.Office.OneNote','Microsoft.OutlookForWindows',
    'Microsoft.MSPaint','Microsoft.People','Microsoft.PowerAutomateDesktop','MicrosoftCorporationII.QuickAssist',
    'Microsoft.SkypeApp','Microsoft.MicrosoftSolitaireCollection','Microsoft.MicrosoftStickyNotes','MicrosoftTeams',
    'MSTeams','Microsoft.Todos','Microsoft.Wallet','Microsoft.BingWeather','Microsoft.YourPhone','Microsoft.ZuneVideo'
)

function Test-SetupApp($App) {
    if($App.Kind -eq 'Appx'){
        return (($App.Key -split '_',2)[0] -in $SetupAppIds)
    }
    $App.Kind -eq 'WinGet' -and $App.Key -eq 'Microsoft OneDrive'
}

function Test-RemovalAllowed($App,[bool]$Advanced) {
    [bool]($App.CanRemove -or ($Advanced -and $App.AdvancedOnly))
}

function Get-UninstallJob($App,$Winget,[bool]$Advanced) {
    if(!(Test-RemovalAllowed $App $Advanced)){throw 'Esse aplicativo está bloqueado para remoção.'}
    if($App.Kind -eq 'Appx'){
        $package=[string]$App.Key
        if($package -cnotmatch '\A[A-Za-z0-9._-]+\z'){throw 'Identificador de pacote inválido.'}
        $command="try { Remove-AppxPackage -Package '$package' -ErrorAction Stop; exit 0 } catch { Write-Error -ErrorRecord " +
            '$' + '_ -ErrorAction Continue; exit 1 }'
        $encoded=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($command))
        return @{File="$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe"; Args=@('-NoProfile','-NonInteractive','-EncodedCommand',$encoded); Label=$App.Name}
    }
    if(!$Winget){throw 'WinGet indisponível. Use Apps instalados do Windows para programas desktop.'}
    if($App.Scope -notin 'user','machine'){throw 'Escopo de instalação inválido.'}
    if($App.Key -match '["\x00-\x1F]'){throw 'Nome não suportado pelo WinGet.'}
    $selector=if($App.Product -cmatch '\A\{[0-9A-Fa-f-]{36}\}\z') {@('--product-code',$App.Product)} else {@('--name',('"' + ($App.Key -replace '(\\+)$', '$1$1') + '"'))}
    @{File=$Winget; Args=@('uninstall') + $selector + @('--exact','--scope',$App.Scope); Label=$App.Name}
}

