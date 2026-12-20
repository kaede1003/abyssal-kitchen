param([string]$Bind="artifacts/keyframes/bind",[string]$Out="game/art/keepers/frames",[string]$Table="game/world/warden_cels.gd")
$ErrorActionPreference='Stop'
$refs=@('System.Collections','System.Runtime','System.Runtime.InteropServices','System.Numerics.Vectors','System.Threading.Tasks.Parallel','System.Drawing.Primitives','System.Console','System.Linq','System.IO.FileSystem','System.Memory','System.Threading','System.ObjectModel','System.Runtime.Extensions','System.IO','System.Runtime.Numerics',(Join-Path $PSHOME 'System.Drawing.Common.dll'),(Join-Path $PSHOME 'System.Private.Windows.Core.dll'),(Join-Path $PSHOME 'System.Private.Windows.GdiPlus.dll'))
Add-Type -ReferencedAssemblies $refs -Path (Join-Path $PSScriptRoot 'ActionBake.cs') -CompilerOptions '/optimize'
[ActionBake]::Bake($Bind,$Out,$Table)
