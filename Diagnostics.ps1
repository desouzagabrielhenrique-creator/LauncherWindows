function Get-OemDriverLink([string]$Manufacturer) {
    switch -Regex ($Manufacturer) {
        'Dell' {return 'https://www.dell.com/support/home/'}
        'Lenovo' {return 'https://pcsupport.lenovo.com/'}
        'ASUSTeK|ASUS' {return 'https://www.asus.com/support/'}
        'Hewlett|^HP\b' {return 'https://support.hp.com/drivers'}
        'Acer' {return 'https://www.acer.com/support/drivers-and-manuals'}
        'Micro-Star|^MSI\b' {return 'https://www.msi.com/support'}
        'Gigabyte' {return 'https://www.gigabyte.com/Support'}
        default {return $null}
    }
}

function Get-RamSample {
    $os=Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $total=[long]$os.TotalVisibleMemorySize
    $available=[long]$os.FreePhysicalMemory
    if($total -le 0 -or $available -lt 0 -or $available -gt $total){throw 'Leitura de RAM inválida.'}
    [pscustomobject]@{
        Time=[DateTime]::UtcNow.ToString('o')
        Boot=([DateTime]$os.LastBootUpTime).ToUniversalTime().ToString('o')
        UptimeMinutes=[int][Math]::Floor([Math]::Max(0,([DateTime]::Now-([DateTime]$os.LastBootUpTime)).TotalMinutes))
        TotalKiB=$total
        AvailableKiB=$available
        UsedKiB=$total-$available
    }
}

function Compare-RamSamples($Baseline,$Current) {
    if([long]$Baseline.TotalKiB -ne [long]$Current.TotalKiB){throw 'A quantidade de RAM utilizável mudou. Salve uma nova referência.'}
    $bootGap=[math]::Abs([long]$Baseline.UptimeMinutes-[long]$Current.UptimeMinutes)
    [pscustomobject]@{
        DeltaMiB=[math]::Round(([long]$Current.UsedKiB-[long]$Baseline.UsedKiB)/1024,0)
        BootGapMinutes=$bootGap
        SameBoot=($Baseline.Boot -eq $Current.Boot)
    }
}

function Save-RamBaseline($Sample,[string]$Path) {
    $null=[IO.Directory]::CreateDirectory((Split-Path -Parent $Path))
    $tmp="$Path.$PID.tmp"
    [IO.File]::WriteAllText($tmp,(ConvertTo-Json -InputObject $Sample))
    if([IO.File]::Exists($Path)){[IO.File]::Replace($tmp,$Path,($Path+'.previous'))}
    else {[IO.File]::Move($tmp,$Path)}
}

function Read-RamBaseline([string]$Path) {
    if(!(Test-Path -LiteralPath $Path)){return}
    try{
        $sample=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($Path))
        $time=[DateTimeOffset]::Parse([string]$sample.Time)
        $boot=[DateTimeOffset]::Parse([string]$sample.Boot)
        if($sample.TotalKiB -le 0 -or $null -eq $sample.AvailableKiB -or $null -eq $sample.UsedKiB -or
            $sample.AvailableKiB -lt 0 -or $sample.UsedKiB -lt 0 -or
            ([long]$sample.AvailableKiB + [long]$sample.UsedKiB) -ne [long]$sample.TotalKiB -or
            $null -eq $sample.UptimeMinutes -or $sample.UptimeMinutes -lt 0 -or $time -lt $boot){
            throw 'Medição inconsistente.'
        }
    }catch{throw 'A referência de RAM está inválida. Use Salvar referência para registrar outra.'}
    $sample
}

