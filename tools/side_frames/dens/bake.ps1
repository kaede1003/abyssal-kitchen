param([switch]$Study,[string]$Out='artifacts/fullbody/dens')
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../../..')).Path
$refs = @(
    'System.Collections', 'System.Runtime', 'System.Runtime.InteropServices',
    'System.Numerics.Vectors', 'System.Threading.Tasks.Parallel', 'System.Drawing.Primitives',
    'System.Console', 'System.Linq', 'System.IO.FileSystem', 'System.Memory', 'System.Threading',
    'System.ObjectModel', 'System.Runtime.Extensions', 'System.IO', 'System.Runtime.Numerics',
    (Join-Path $PSHOME 'System.Drawing.Common.dll'),
    (Join-Path $PSHOME 'System.Private.Windows.Core.dll'),
    (Join-Path $PSHOME 'System.Private.Windows.GdiPlus.dll')
)
Add-Type -ReferencedAssemblies $refs -Path (Join-Path $PSScriptRoot 'Dens.cs') -CompilerOptions '/optimize'
$previous = [Environment]::CurrentDirectory
try {
    [Environment]::CurrentDirectory = $root
    $path = [System.IO.Path]::GetFullPath($Out)
    [System.IO.Directory]::CreateDirectory($path) | Out-Null
    [Dens]::Bake($Study, $path)
    foreach ($actor in 'ram','bell','moth') {
        $suffix = if ($Study) { '_study' } else { '' }
        Get-FileHash -LiteralPath (Join-Path $path ("den_" + $actor + $suffix + ".png"))
    }
} finally {
    [Environment]::CurrentDirectory = $previous
}
