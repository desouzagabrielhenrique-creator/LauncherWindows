# Converte a arte PNG em um ICO nativo com tamanhos para o Explorer e a barra de tarefas.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
$png=Join-Path $PSScriptRoot 'LauncherWindows.png'
$ico=Join-Path $PSScriptRoot 'LauncherWindows.ico'
$source=[Drawing.Bitmap]::FromFile($png)
$sizes=@(16,20,24,32,40,48,64,128,256)
try {
    $frames=foreach($size in $sizes){
        $surface=New-Object Drawing.Bitmap($size,$size,[Drawing.Imaging.PixelFormat]::Format32bppArgb)
        $graphics=[Drawing.Graphics]::FromImage($surface)
        $stream=[IO.MemoryStream]::new()
        try{
            $graphics.CompositingMode='SourceCopy'
            $graphics.InterpolationMode='HighQualityBicubic'
            $graphics.PixelOffsetMode='HighQuality'
            $graphics.DrawImage($source,0,0,$size,$size)
            $surface.Save($stream,[Drawing.Imaging.ImageFormat]::Png)
            [pscustomobject]@{Dimension=$size;Bytes=$stream.ToArray()}
        }finally{$stream.Dispose();$graphics.Dispose();$surface.Dispose()}
    }
    $buffer=[IO.MemoryStream]::new()
    $writer=[IO.BinaryWriter]::new($buffer)
    try{
        $writer.Write([uint16]0)
        $writer.Write([uint16]1)
        $writer.Write([uint16]$frames.Count)
        $offset=6+16*$frames.Count
        foreach($frame in $frames){
            $byteSize=[byte]($frame.Dimension % 256)
            $writer.Write($byteSize)
            $writer.Write($byteSize)
            $writer.Write([byte]0)
            $writer.Write([byte]0)
            $writer.Write([uint16]1)
            $writer.Write([uint16]32)
            $writer.Write([uint32]$frame.Bytes.Length)
            $writer.Write([uint32]$offset)
            $offset+=$frame.Bytes.Length
        }
        foreach($frame in $frames){$writer.Write([byte[]]$frame.Bytes)}
        $writer.Flush()
        [IO.File]::WriteAllBytes($ico,$buffer.ToArray())
    }finally{$writer.Dispose();$buffer.Dispose()}
}finally{$source.Dispose()}

