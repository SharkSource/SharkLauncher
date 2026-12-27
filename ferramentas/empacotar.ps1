# Gera os arquivos de uma versão em target\pacotes: zips de 64 e 32 bits, instalador e somas.
#
# O instalador exige o Inno Setup 6. Sem ele, só os zips são gerados.

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Set-Location (Split-Path $PSScriptRoot)

$versao = (cargo metadata --format-version 1 --no-deps --locked | ConvertFrom-Json).packages[0].version
$saida = Join-Path $PWD 'target\pacotes'
if (Test-Path $saida) { Remove-Item $saida -Recurse -Force }
New-Item -ItemType Directory $saida | Out-Null

# O Rust embute nos executáveis os caminhos de quem compila, inclusive o nome do usuário. Um arquivo
# de configuração se soma às opções do projeto; a variável RUSTFLAGS as substituiria.
$cargo = if ($env:CARGO_HOME) { $env:CARGO_HOME } else { Join-Path $HOME '.cargo' }
$trocas = [ordered]@{ $cargo = 'cargo'; "$PWD" = 'sharklauncher'; (rustc --print sysroot) = 'rust' }
$opcoes = $trocas.GetEnumerator() | ForEach-Object { "'--remap-path-prefix'"; "'$($_.Key)=$($_.Value)'" }
$config = Join-Path $saida 'caminhos.toml'
@"
[target.'cfg(all(windows, target_env = "msvc"))']
rustflags = [$($opcoes -join ', ')]
"@ | Set-Content $config

$licencas = Join-Path $saida 'LICENCAS-DE-TERCEIROS.txt'
python ferramentas/licencas.py $licencas

$alvos = [ordered]@{ x64 = 'x86_64-pc-windows-msvc'; x86 = 'i686-pc-windows-msvc' }
foreach ($arquitetura in $alvos.Keys) {
    $alvo = $alvos[$arquitetura]
    cargo build --release --locked --target $alvo --target-dir target/publicar --config $config

    $pasta = Join-Path $saida $arquitetura
    New-Item -ItemType Directory $pasta | Out-Null
    $executavel = Join-Path $pasta 'sharklauncher.exe'
    Copy-Item "target\publicar\$alvo\release\sharklauncher.exe" $executavel

    $texto = [Text.Encoding]::Latin1.GetString([IO.File]::ReadAllBytes($executavel))
    foreach ($proibido in ':\Users\', "$PWD\") {
        if ($texto.Contains($proibido, [StringComparison]::OrdinalIgnoreCase)) {
            throw "O executável $arquitetura contém um caminho da máquina que o compilou."
        }
    }

    Copy-Item LICENSE.md, $licencas $pasta
    Compress-Archive "$pasta\*" (Join-Path $saida "sharklauncher-$versao-$arquitetura.zip")
}

$inno = (Get-Command iscc -ErrorAction SilentlyContinue).Source
if (-not $inno) {
    $inno = "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe", "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe" |
        Where-Object { Test-Path $_ } | Select-Object -First 1
}
if ($inno) {
    & $inno /Qp "/DVersao=$versao" "/DPacotes=$saida" instalador\sharklauncher.iss
} elseif ($env:CI) {
    throw 'O Inno Setup não foi encontrado.'
} else {
    Write-Warning 'O Inno Setup não foi encontrado; o instalador não foi gerado.'
}

Get-ChildItem $saida -File | Where-Object Name -like "sharklauncher-$versao*" | Sort-Object Name |
    ForEach-Object { "$((Get-FileHash $_).Hash.ToLower())  $($_.Name)" } |
    Set-Content (Join-Path $saida 'SHA256SUMS.txt')
Get-Content (Join-Path $saida 'SHA256SUMS.txt')
