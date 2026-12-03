# Raises an old APK's API level so Android 14+ will install it, then re-signs it.
# Old Kirikiroid2 builds declare only minSdkVersion=11 and no targetSdkVersion, so the
# target is 11. Android 14+ refuses installs that target below 23. Setting the minimum to
# 23 also makes the target 23, an in-place edit of one integer in the binary manifest.
#
# Usage: patch-apk-sdk.ps1 -In old.apk -Out patched.apk [-Sdk 23]
param([string]$In, [string]$Out, [int]$Sdk = 23)
$ErrorActionPreference = 'Stop'
Add-Type -A System.IO.Compression, System.IO.Compression.FileSystem

$jdk = Get-ChildItem 'C:\Program Files\Microsoft' -Directory -Filter 'jdk-17*' | Select-Object -First 1
if (-not $jdk) { throw 'OpenJDK 17 not found (winget install Microsoft.OpenJDK.17)' }
$keytool = Join-Path $jdk.FullName 'bin\keytool.exe'; $jarsigner = Join-Path $jdk.FullName 'bin\jarsigner.exe'

Copy-Item $In $Out -Force
$zip = [IO.Compression.ZipFile]::Open($Out, 'Update')
$entry = $zip.GetEntry('AndroidManifest.xml')
$ms = New-Object IO.MemoryStream; $s = $entry.Open(); $s.CopyTo($ms); $s.Close(); $b = $ms.ToArray()

# Walk the binary XML: resource-ID map (0x0180), then start-element chunks (0x0102).
$resIds = @(); $strings = @(); $patched = 0; $p = 8
while ($p -lt $b.Length) {
    $type = [BitConverter]::ToUInt16($b, $p); $size = [BitConverter]::ToUInt32($b, $p + 4)
    if ($type -eq 0x0001) {
        $count = [BitConverter]::ToUInt32($b, $p + 8); $utf8 = ([BitConverter]::ToUInt32($b, $p + 16) -band 0x100) -ne 0
        $start = [BitConverter]::ToUInt32($b, $p + 20)
        for ($i = 0; $i -lt $count; $i++) {
            $o = $p + $start + [BitConverter]::ToUInt32($b, $p + 28 + $i * 4)
            if ($utf8) { $o++; if ($b[$o - 1] -band 0x80) { $o++ }; $n = $b[$o]; $o++; if ($n -band 0x80) { $n = (($n -band 0x7f) -shl 8) -bor $b[$o]; $o++ }; $strings += [Text.Encoding]::UTF8.GetString($b, $o, $n) }
            else { $n = [BitConverter]::ToUInt16($b, $o); $strings += [Text.Encoding]::Unicode.GetString($b, $o + 2, $n * 2) }
        }
    } elseif ($type -eq 0x0180) {
        for ($o = $p + 8; $o -lt $p + $size; $o += 4) { $resIds += [BitConverter]::ToUInt32($b, $o) }
    } elseif ($type -eq 0x0102 -and $strings[[BitConverter]::ToUInt32($b, $p + 20)] -eq 'uses-sdk') {
        $aStart = [BitConverter]::ToUInt16($b, $p + 24); $aSize = [BitConverter]::ToUInt16($b, $p + 26); $aCount = [BitConverter]::ToUInt16($b, $p + 28)
        for ($i = 0; $i -lt $aCount; $i++) {
            $a = $p + 16 + $aStart + $i * $aSize; $ni = [BitConverter]::ToUInt32($b, $a + 4)
            $rid = if ($ni -lt $resIds.Count) { $resIds[$ni] } else { 0 }
            # 0x0101020C = minSdkVersion, 0x01010270 = targetSdkVersion
            if (($rid -eq 0x0101020C -or $rid -eq 0x01010270) -and $b[$a + 15] -eq 0x10) {
                $old = [BitConverter]::ToUInt32($b, $a + 16)
                if ($old -lt $Sdk) { [BitConverter]::GetBytes([uint32]$Sdk).CopyTo($b, $a + 16); "  {0}: {1} -> {2}" -f $strings[$ni], $old, $Sdk; $patched++ }
            }
        }
    }
    $p += $size
}
if ($patched -eq 0) { $zip.Dispose(); throw 'No SDK attribute below the requested level was found; nothing patched.' }

$entry.Delete()
$new = $zip.CreateEntry('AndroidManifest.xml'); $ws = $new.Open(); $ws.Write($b, 0, $b.Length); $ws.Close()
# Drop the old signature; it no longer matches the edited manifest.
$old = @($zip.Entries | Where-Object { $_.FullName -match '^META-INF/.*\.(SF|RSA|DSA|EC|MF)$' })
foreach ($o in $old) { $o.Delete() }
$zip.Dispose()

$ErrorActionPreference = 'Continue'   # keytool/jarsigner report progress on stderr
# Self-made signing key, kept next to this script so later rebuilds can update the installed app.
$ks = Join-Path $PSScriptRoot 'fata-android.keystore'
if (-not (Test-Path $ks)) {
    & $keytool -genkeypair -keystore $ks -storepass fatamorgana -keypass fatamorgana -alias fata `
        -keyalg RSA -keysize 2048 -validity 10000 -dname 'CN=Fata Morgana Android port' 2>$null | Out-Null
}
& $jarsigner -keystore $ks -storepass fatamorgana -keypass fatamorgana -sigalg SHA256withRSA -digestalg SHA-256 $Out fata | Out-Null
& $jarsigner -verify $Out | Select-Object -First 1
