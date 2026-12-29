# Gera o pacote da Microsoft Store em target\loja. Sai sem assinatura: quem assina é a loja.
#
# Ao contrário do instalador, leva o Windows App Runtime junto, e só existe em 64 bits.

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Set-Location (Split-Path $PSScriptRoot)

$app = 'SharkMenu'
$projeto = (cargo metadata --format-version 1 --no-deps --locked | ConvertFrom-Json).packages[0]
$versao = "$($projeto.version).0" # o quarto número é da loja

$saida = Join-Path $PWD 'target\loja'
if (Test-Path $saida) { Remove-Item $saida -Recurse -Force }
$pasta = Join-Path $saida 'x64'
New-Item -ItemType Directory $pasta | Out-Null

# Como em empacotar.ps1: os caminhos de quem compila não vão no executável.
$cargo = if ($env:CARGO_HOME) { $env:CARGO_HOME } else { Join-Path $HOME '.cargo' }
$trocas = [ordered]@{ $cargo = 'cargo'; "$PWD" = 'sharkmenu'; (rustc --print sysroot) = 'rust' }
$opcoes = $trocas.GetEnumerator() | ForEach-Object { "'--remap-path-prefix'"; "'$($_.Key)=$($_.Value)'" }
$config = Join-Path $saida 'caminhos.toml'
@"
[target.'cfg(all(windows, target_env = "msvc"))']
rustflags = [$($opcoes -join ', ')]
"@ | Set-Content $config

$alvo = 'x86_64-pc-windows-msvc'
$env:SHARKMENU_LOJA = '1'
try {
    cargo build --release --locked --target $alvo --target-dir target/publicar-loja --config $config
} finally {
    $env:SHARKMENU_LOJA = $null
}
$pronto = "target\publicar-loja\$alvo\release"
Copy-Item "$pronto\sharkmenu.exe" $pasta
Copy-Item "$pronto\*" $pasta -Include '*.dll', '*.pri'
foreach ($p in 'Microsoft.UI.Xaml', 'pt-BR', 'pt-PT', 'en-us') { Copy-Item "$pronto\$p" $pasta -Recurse }
$texto = [Text.Encoding]::Latin1.GetString([IO.File]::ReadAllBytes("$pasta\sharkmenu.exe"))
foreach ($proibido in ':\Users\', "$PWD\") {
    if ($texto.Contains($proibido, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'O executável contém um caminho da máquina que o compilou.'
    }
}
python ferramentas/licencas.py (Join-Path $pasta 'LICENCAS-DE-TERCEIROS.txt')
Copy-Item LICENSE.md $pasta
Copy-Item loja\imagens $pasta -Recurse
$manifesto = [IO.File]::ReadAllText("$PWD\loja\AppxManifest.xml")
if (-not $manifesto.Contains('Version="1.0.0.0"')) { throw 'O manifesto não tem o lugar da versão.' }

$kit = Get-ChildItem "${env:ProgramFiles(x86)}\Windows Kits\10\bin\10.*\x64\makeappx.exe" |
    Sort-Object { [version] $_.Directory.Parent.Name } | Select-Object -Last 1 -ExpandProperty DirectoryName
if (-not $kit) { throw 'O Windows SDK não foi encontrado.' }

# Dentro de um pacote, o Windows procura os componentes no manifesto do pacote, e não no que vai
# embutido no executável, usado pelo instalador: a lista sai dele.
$embutido = Join-Path $saida 'embutido.manifest'
& "$kit\mt.exe" -nologo "-inputresource:$pasta\$app.exe;#1" "-out:$embutido"
$componentes = foreach ($arquivo in ([xml](Get-Content $embutido)).SelectNodes('//*[local-name()="file"]')) {
    $nome = $arquivo.GetAttribute('name')
    $classes = $arquivo.SelectNodes('*[local-name()="activatableClass"]')
    if (-not $classes.Count -or -not (Test-Path "$pasta\$nome")) { continue }
    '    <Extension Category="windows.activatableClass.inProcessServer">'
    '      <InProcessServer>'
    "        <Path>$nome</Path>"
    foreach ($classe in $classes) {
        "        <ActivatableClass ActivatableClassId=`"$($classe.GetAttribute('name'))`" ThreadingModel=`"both`" />"
    }
    '      </InProcessServer>'
    '    </Extension>'
}
if (-not $componentes) { throw 'O executável não traz a lista de componentes do Windows App Runtime.' }
$manifesto = $manifesto.Replace('</Package>', "  <Extensions>`n$($componentes -join "`n")`n  </Extensions>`n</Package>")
[IO.File]::WriteAllText("$pasta\AppxManifest.xml", $manifesto.Replace('Version="1.0.0.0"', "Version=`"$versao`""))

# O índice de recursos junta as imagens de cada tamanho e os índices do Windows App Runtime. É feito
# à parte, só com eles: os arquivos que esses índices já citam entrariam duas vezes.
$fonte = Join-Path $saida 'indice'
New-Item -ItemType Directory $fonte | Out-Null
Copy-Item "$pasta\imagens", "$pasta\*.pri" $fonte -Recurse
$indice = Join-Path $saida 'priconfig.xml'
& "$kit\makepri.exe" createconfig /cf $indice /dq pt-BR /pv 10.0.0 /o | Out-Null
$xml = [xml](Get-Content $indice)
$xml.SelectNodes('//packaging') | ForEach-Object { [void] $_.ParentNode.RemoveChild($_) }
$xml.Save($indice)
& "$kit\makepri.exe" new /pr $fonte /cf $indice /mn "$pasta\AppxManifest.xml" /of "$saida\resources.pri" /o | Out-Null
Move-Item "$saida\resources.pri" $pasta -Force

$pacote = Join-Path $saida "$($app.ToLower())-$($projeto.version)-loja-x64.msix"
& "$kit\makeappx.exe" pack /d $pasta /p $pacote /o | Out-Null
"$pacote ($([math]::Round((Get-Item $pacote).Length / 1MB, 1)) MB), versão $versao"
