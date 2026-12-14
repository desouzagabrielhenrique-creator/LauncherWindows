$CleanupOptions=[ordered]@{
    'Temporários do usuário'=@{Relative='Temp'; Days=7; Note='Arquivos sem alteração há pelo menos 7 dias.'}
    'Cache de shaders do DirectX'=@{Relative='D3DSCache';Days=1;Note='O primeiro carregamento pode demorar mais.'}
    'Cache de shaders da NVIDIA'=@{Relative='NVIDIA\DXCache';Days=1;Note='Pode provocar travadas temporárias na primeira execução de um jogo.'}
}

function Test-CleanupDirectory([string]$Path) {
    $directory=New-Object IO.DirectoryInfo([IO.Path]::GetFullPath($Path))
    while($directory){
        if(!$directory.Exists -or ($directory.Attributes -band [IO.FileAttributes]::ReparsePoint)){return $false}
        $directory=$directory.Parent
    }
    return $true
}

function Get-CleanupRoot([string]$Category) {
    $option=$CleanupOptions[$Category]
    if(!$option){throw 'Categoria de limpeza desconhecida.'}
    $local=[Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData)
    if(!$local){throw 'Não foi possível localizar o perfil do Windows.'}
    [IO.Path]::GetFullPath((Join-Path $local $option.Relative))
}

function Get-CleanupPreview([string[]]$Categories) {
    if(!('LauncherWindows.CleanupFile' -as [type])){
        Add-Type -Path (Join-Path $PSScriptRoot 'CleanupFile.cs')
    }
    foreach($category in ($Categories | Select-Object -Unique)){
        $root=Get-CleanupRoot $category
        if(!(Test-CleanupDirectory $root)){continue}
        $cutoff=[DateTime]::UtcNow.AddDays(-$CleanupOptions[$category].Days).ToFileTimeUtc()
        $queue=New-Object 'System.Collections.Generic.Queue[string]'
        $queue.Enqueue($root)
        while($queue.Count){
            $dir=$queue.Dequeue()
            if(!(Test-CleanupDirectory $dir)){continue}
            foreach($item in (Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue)){
                if($item.Attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Offline)){continue}
                if($item.PSIsContainer){$queue.Enqueue($item.FullName);continue}
                if($item.LastWriteTimeUtc.ToFileTimeUtc() -ge $cutoff){continue}
                $snapshot=[LauncherWindows.CleanupFile]::Inspect($item.FullName)
                if(!$snapshot -or $snapshot.Stamp -le 0 -or $snapshot.Stamp -ge $cutoff){continue}
                [pscustomobject]@{Category=$category;Path=$item.FullName;Bytes=$snapshot.Bytes;Snapshot=$snapshot}
            }
        }
    }
}

function Invoke-SelectedCleanup([object[]]$Preview) {
    $removed=0; $skipped=0; $bytes=[long]0
    if(!$Preview.Count){return [pscustomobject]@{Removed=0;Skipped=0;Bytes=[long]0}}
    if(!('LauncherWindows.CleanupFile' -as [type])){
        Add-Type -Path (Join-Path $PSScriptRoot 'CleanupFile.cs')
    }
    $roots=@{}
    foreach($entry in $Preview){
        try {
            if(!$roots.ContainsKey($entry.Category)){$roots[$entry.Category]=Get-CleanupRoot $entry.Category}
            $root=$roots[$entry.Category]
            $path=[IO.Path]::GetFullPath($entry.Path)
            if(!$path.StartsWith(($root+'\'),[StringComparison]::Ordinal)){throw 'Fora da pasta selecionada.'}
            $parent=[IO.Path]::GetDirectoryName($path)
            if(!(Test-CleanupDirectory $parent)){throw 'Pasta não disponível ou redirecionada.'}
            if([LauncherWindows.CleanupFile]::DeleteIfUnchanged($path,$entry.Snapshot)){
                $removed++;$bytes+=$entry.Snapshot.Bytes
            }else{$skipped++}
        } catch {$skipped++}
    }
    [pscustomobject]@{Removed=$removed;Skipped=$skipped;Bytes=$bytes}
}

