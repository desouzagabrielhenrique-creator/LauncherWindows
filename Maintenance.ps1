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
    foreach($category in $Categories){
        $root=Get-CleanupRoot $category
        if(!(Test-CleanupDirectory $root)){continue}
        $cutoff=[DateTime]::UtcNow.AddDays(-$CleanupOptions[$category].Days)
        $queue=New-Object 'System.Collections.Generic.Queue[string]'
        $queue.Enqueue($root)
        while($queue.Count){
            $dir=$queue.Dequeue()
            if(!(Test-CleanupDirectory $dir)){continue}
            foreach($item in (Get-ChildItem -LiteralPath $dir -Force -ErrorAction SilentlyContinue)){
                if($item.Attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Offline)){continue}
                if($item.PSIsContainer){$queue.Enqueue($item.FullName);continue}
                if($item.LastWriteTimeUtc -ge $cutoff){continue}
                [pscustomobject]@{Category=$category;Path=$item.FullName;Bytes=$item.Length;Stamp=$item.LastWriteTimeUtc.Ticks}
            }
        }
    }
}

function Invoke-SelectedCleanup([object[]]$Preview) {
    $removed=0; $skipped=0; $bytes=[long]0
    foreach($entry in $Preview){
        try {
            $root=Get-CleanupRoot $entry.Category
            $path=[IO.Path]::GetFullPath($entry.Path)
            if(!$path.StartsWith(($root+'\'),[StringComparison]::OrdinalIgnoreCase)){throw 'Fora da pasta selecionada.'}
            $parent=[IO.Path]::GetDirectoryName($path)
            if(!(Test-CleanupDirectory $parent)){throw 'Pasta não disponível ou redirecionada.'}
            $file=Get-Item -LiteralPath $path -Force -ErrorAction Stop
            if($file.PSIsContainer -or ($file.Attributes -band ([IO.FileAttributes]::ReparsePoint -bor [IO.FileAttributes]::Offline)) -or
                $file.LastWriteTimeUtc.Ticks -ne $entry.Stamp -or $file.Length -ne $entry.Bytes){
                throw 'Arquivo alterado desde a prévia.'
            }
            Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
            $removed++; $bytes+=$entry.Bytes
        } catch {$skipped++}
    }
    [pscustomobject]@{Removed=$removed;Skipped=$skipped;Bytes=$bytes}
}

