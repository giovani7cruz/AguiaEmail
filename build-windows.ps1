param(
  [string]$Lazarus = 'C:\lazarus',
  [string]$ACBr = (Join-Path $PSScriptRoot '..\..\Delphi\Componentes\ACBr'),
  [string]$CaBundle = 'C:\Program Files\Git\mingw64\etc\ssl\certs\ca-bundle.crt',
  [string]$FbClient,
  [ValidateSet('Win32','Win64')][string]$Arquitetura = 'Win64'
)
# Win64 em bin\, Win32 em bin\win32\ (o instalador do servidor pega dessas pastas).
# fbclient: Win64 usa o do Firebird 5 instalado; Win32, o x32 do AguiaEmpresarial.
$ErrorActionPreference = 'Stop'
$bin = Join-Path $PSScriptRoot 'bin'
$lib = Join-Path $PSScriptRoot 'lib'
$cpu = 'x86_64'; $os = 'win64'; $dllCpu = 'x64'
if ($Arquitetura -eq 'Win32') { $cpu = 'i386'; $os = 'win32'; $dllCpu = 'x86'; $bin = Join-Path $bin 'win32' }
if (-not $FbClient) {
  if ($Arquitetura -eq 'Win32') { $FbClient = Join-Path $PSScriptRoot '..\..\Delphi\AguiaEmpresarial\DLLs\x32\fbclient.DLL' }
  else { $FbClient = 'C:\Program Files\Firebird\Firebird_5_0\fbclient.dll' }
}
New-Item -ItemType Directory -Force $bin, $lib | Out-Null
$project = Join-Path $PSScriptRoot 'source\AguiaEmail.lpi'
[xml]$options = Get-Content -LiteralPath $project
$baseUri = [Uri]((Split-Path $project).TrimEnd('\')+'\')
$synapseUri = [Uri](Resolve-Path (Join-Path $ACBr 'Fontes\Terceiros\synalist')).Path
$synapsePath = [Uri]::UnescapeDataString($baseUri.MakeRelativeUri($synapseUri).ToString())
# So regrava o .lpi quando o caminho do Synapse muda (evita diff a cada build).
if ($options.CONFIG.CompilerOptions.SearchPaths.OtherUnitFiles.Value -ne $synapsePath) {
  $options.CONFIG.CompilerOptions.SearchPaths.OtherUnitFiles.Value = $synapsePath
  $options.Save($project)
}
$log = Join-Path $lib ('build-'+$os+'.log')
& (Join-Path $Lazarus 'lazbuild.exe') --pcp="$(Join-Path $PSScriptRoot '.lazcfg')" --ws=nogui --cpu=$cpu --os=$os --opt="-o$(Join-Path $bin 'AguiaEmail.exe')" $project *> $log
if ($LASTEXITCODE -ne 0) { Get-Content $log -Tail 30; throw 'Falha ao compilar AguiaEmail.' }
Copy-Item (Join-Path $ACBr "DLLs\OpenSSL\3.1.3\$dllCpu\*.dll") $bin -Force
if (-not (Test-Path -LiteralPath $FbClient)) { throw "Informe -FbClient com a biblioteca Firebird $Arquitetura." }
Copy-Item -LiteralPath $FbClient -Destination (Join-Path $bin 'fbclient.dll') -Force
if (-not (Test-Path -LiteralPath $CaBundle)) { throw 'Informe -CaBundle com um pacote PEM confiavel de autoridades certificadoras.' }
Copy-Item -LiteralPath $CaBundle -Destination (Join-Path $bin 'cacert.pem') -Force
Get-Item (Join-Path $bin 'AguiaEmail.exe') | Select-Object Name,Length,LastWriteTime
