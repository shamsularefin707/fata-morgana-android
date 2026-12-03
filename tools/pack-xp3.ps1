# Packs files into a plain (unencrypted, uncompressed) KiriKiri XP3 archive.
# Usage: pack-xp3.ps1 -Out data.xp3 -Files @{ 'startup.tjs' = 'C:\path\startup.tjs' }
param([string]$Out, [hashtable]$Files)

function Get-Adler32([byte[]]$d) {
    [uint32]$a = 1; [uint32]$b = 0
    foreach ($x in $d) { $a = ($a + $x) % 65521; $b = ($b + $a) % 65521 }
    return [uint32](($b -shl 16) -bor $a)
}

$fs = [IO.File]::Create($Out); $w = New-Object IO.BinaryWriter($fs)
$w.Write([byte[]](0x58,0x50,0x33,0x0D,0x0A,0x20,0x0A,0x1A,0x8B,0x67,0x01))
# Version-2 header, same as the game's own archives: pointer to 0x17, then the index-offset record.
$w.Write([uint64]0x17); $w.Write([uint32]1); $w.Write([byte]0x80); $w.Write([uint64]0)
$w.Write([uint64]0)                      # index offset at 0x20, patched at the end

$index = New-Object IO.MemoryStream; $iw = New-Object IO.BinaryWriter($index)
foreach ($name in $Files.Keys) {
    $data = [IO.File]::ReadAllBytes($Files[$name])
    $start = [uint64]$fs.Position; $w.Write($data)
    $nameBytes = [Text.Encoding]::Unicode.GetBytes($name)

    $info = New-Object IO.MemoryStream; $nw = New-Object IO.BinaryWriter($info)
    $nw.Write([uint32]0); $nw.Write([uint64]$data.Length); $nw.Write([uint64]$data.Length)
    $nw.Write([uint16]($nameBytes.Length / 2)); $nw.Write($nameBytes)
    $infoBytes = $info.ToArray()

    $fileChunkSize = (12 + $infoBytes.Length) + (12 + 28) + (12 + 4)
    $iw.Write([Text.Encoding]::ASCII.GetBytes('File')); $iw.Write([uint64]$fileChunkSize)
    $iw.Write([Text.Encoding]::ASCII.GetBytes('info')); $iw.Write([uint64]$infoBytes.Length); $iw.Write($infoBytes)
    $iw.Write([Text.Encoding]::ASCII.GetBytes('segm')); $iw.Write([uint64]28)
    $iw.Write([uint32]0); $iw.Write($start); $iw.Write([uint64]$data.Length); $iw.Write([uint64]$data.Length)
    $iw.Write([Text.Encoding]::ASCII.GetBytes('adlr')); $iw.Write([uint64]4); $iw.Write((Get-Adler32 $data))
}
$indexBytes = $index.ToArray()
$indexOffset = [uint64]$fs.Position
$w.Write([byte]0); $w.Write([uint64]$indexBytes.Length); $w.Write($indexBytes)
$fs.Position = 0x20; $w.Write($indexOffset)
$w.Close()
"Wrote $Out ($($Files.Count) file(s), $((Get-Item $Out).Length) bytes)"
