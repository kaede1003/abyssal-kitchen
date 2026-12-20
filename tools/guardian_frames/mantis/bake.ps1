param(
    [switch]$Profile,
    [ValidateRange(1, 6)] [int]$SS = 4,
    [string]$Out = 'artifacts/keyframes/mantis/B003_sickles'
)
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
Add-Type -ReferencedAssemblies $refs -Path (Join-Path $PSScriptRoot 'Sickle.cs') -CompilerOptions '/optimize'
$previous = [Environment]::CurrentDirectory
try {
    [Environment]::CurrentDirectory = $root
    if ($Profile) {
        [Sickle]::Profile()
    } else {
        $path = [System.IO.Path]::GetFullPath($Out)
        [System.IO.Directory]::CreateDirectory([System.IO.Path]::GetDirectoryName($path)) | Out-Null
        [Sickle]::Bake($SS, $path)
        Get-FileHash -LiteralPath "$path.png"
    }
} finally {
    [Environment]::CurrentDirectory = $previous
}
