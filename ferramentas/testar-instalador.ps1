# Instala, abre e desinstala o SharkMenu de verdade, conferindo cada etapa.
#
# Feito para uma máquina descartável: no fim, o programa fica desinstalado.

param([Parameter(Mandatory)] [string] $Pacotes)

$ErrorActionPreference = 'Stop'
if (-not $env:CI) { throw 'Este teste desinstala o SharkMenu. Para rodá-lo mesmo assim, defina CI=true.' }

$app = "$env:LOCALAPPDATA\Programs\SharkMenu"
$dados = "$env:LOCALAPPDATA\SharkMenu"
$executavel = "$app\sharkmenu.exe"
$programas = "$env:APPDATA\Microsoft\Windows\Start Menu\Programs"
$atalho = "$programas\SharkApps\SharkMenu.lnk"
$solto = "$programas\SharkMenu.lnk" # onde ficava até a 0.5.0
$silencioso = '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART'

function Conferir([string] $oque, $resultado) {
    if (-not $resultado) { throw "FALHOU: $oque" }
    Write-Host "ok: $oque"
}

function Esperar([int] $segundos, [scriptblock] $condicao) {
    $relogio = [Diagnostics.Stopwatch]::StartNew()
    while ($relogio.Elapsed.TotalSeconds -lt $segundos) {
        if (& $condicao) { return $true }
        Start-Sleep -Milliseconds 100
    }
    $false
}

function InicioAutomatico {
    (Get-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run').GetValue('SharkMenu')
}

function Runtime {
    Get-ChildItem 'HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\Repository\Packages' -ErrorAction SilentlyContinue |
        Where-Object PSChildName -like 'Microsoft.WindowsAppRuntime.2_*_x64__*' | ForEach-Object PSChildName
}

$instalador = (Get-Item "$Pacotes\sharkmenu-*-instalador.exe").FullName
$zip = (Get-Item "$Pacotes\sharkmenu-*-x64.zip").FullName
$temporaria = Join-Path ([IO.Path]::GetTempPath()) "sharkmenu-teste-$PID"
Expand-Archive $zip $temporaria
Write-Host "Windows App Runtime antes: $((Runtime) ?? 'ausente')"

# O que as instalações antigas, com os nomes FinLauncher e SharkLauncher, deixam para a nova trocar.
$antigos = 'FinLauncher', 'SharkLauncher'
$run = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run'
if (-not (Test-Path $run)) { New-Item $run | Out-Null }
foreach ($nome in $antigos) {
    Set-ItemProperty $run $nome "`"C:\antigo\$nome.exe`" --bandeja"
    New-Item -ItemType File -Force "$programas\$nome.lnk" | Out-Null
}

New-Item -ItemType File -Force $solto | Out-Null
$registro = "$temporaria\instalacao.log"
$processo = Start-Process $instalador -ArgumentList ($silencioso + '/TASKS=iniciar' + "/LOG=`"$registro`"") -PassThru -Wait
if ($processo.ExitCode) { Get-Content $registro | Select-Object -Last 40 }
Conferir "instalação terminou com código $($processo.ExitCode)" ($processo.ExitCode -eq 0)
Conferir 'o executável é o de 64 bits do pacote' ((Get-FileHash $executavel).Hash -eq (Get-FileHash "$temporaria\sharkmenu.exe").Hash)
Conferir 'licenças instaladas' ((Test-Path "$app\LICENSE.md") -and (Test-Path "$app\LICENCAS-DE-TERCEIROS.txt"))
Conferir 'atalho no Menu Iniciar, na pasta SharkApps' (Test-Path $atalho)
Conferir 'o atalho antigo saiu' (-not (Test-Path $solto))
Conferir 'início com o Windows' ((InicioAutomatico) -eq "`"$executavel`" --bandeja")
foreach ($nome in $antigos) {
    $sobrou = (Test-Path "$programas\$nome.lnk") -or (Get-Item $run).GetValue($nome)
    Conferir "nada ficou com o nome $nome" (-not $sobrou)
}
Conferir "Windows App Runtime: $(Runtime)" (Runtime)

# A janela só aparece se o executável encontrar o runtime.
$env:SHARKMENU_DADOS = "$temporaria\dados"
$janela = Start-Process $executavel -ArgumentList '--ui=biblioteca' -PassThru
$env:SHARKMENU_DADOS = $null
$apareceu = Esperar 60 { $janela.Refresh(); $janela.HasExited -or $janela.MainWindowHandle -ne 0 }
Conferir 'a biblioteca abriu' ($apareceu -and -not $janela.HasExited)

# O que "Atualizar agora" faz: instala por cima com o app aberto e o abre de novo.
# Sem -Wait, que esperaria também o app reaberto, e ele não fecha.
$processo = Start-Process $instalador -ArgumentList '/SILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/ABRIR=1' -PassThru
$null = $processo.Handle # sem isto, o código de saída se perde
Conferir 'a atualização terminou' ($processo.WaitForExit(180000))
Conferir "atualização terminou com código $($processo.ExitCode)" ($processo.ExitCode -eq 0)
Conferir 'a versão antiga foi fechada' (Esperar 10 { $janela.HasExited })
$aberto = { Get-Process sharkmenu -ErrorAction SilentlyContinue | Where-Object MainWindowHandle -ne 0 | Select-Object -First 1 }
Conferir 'o app abriu de novo sozinho' (Esperar 60 { & $aberto })

# A que entra sozinha deixa só o residente, como estava.
$processo = Start-Process $instalador -ArgumentList ($silencioso + '/ABRIR=bandeja') -PassThru
$null = $processo.Handle
Conferir 'a atualização sozinha terminou' ($processo.WaitForExit(180000))
Conferir "atualização sozinha terminou com código $($processo.ExitCode)" ($processo.ExitCode -eq 0)
Conferir 'o app voltou' (Esperar 30 { Get-Process sharkmenu -ErrorAction SilentlyContinue })
Start-Sleep -Seconds 8
Conferir 'e ficou perto do relógio, sem janela' ((Get-Process sharkmenu -ErrorAction SilentlyContinue) -and -not (& $aberto))
Conferir 'o aviso da troca saiu' (-not (Test-Path "$dados\atualizacao\instalando"))
$janela = Get-Process sharkmenu | Select-Object -First 1

# Continua aberta de propósito: o desinstalador precisa fechá-la.
$criada = -not (Test-Path $dados)
New-Item -ItemType Directory -Force $dados | Out-Null
# O que a atualização baixou não conta: sai junto com o programa.
$contar = { @(Get-ChildItem $dados -Recurse -File | Where-Object FullName -NotLike "$dados\atualizacao\*").Count }
$antes = & $contar
$processo = Start-Process "$app\unins000.exe" -ArgumentList $silencioso -PassThru -Wait
Conferir "desinstalação terminou com código $($processo.ExitCode)" ($processo.ExitCode -eq 0)
Conferir 'o programa foi fechado e removido' (Esperar 30 { $janela.HasExited -and -not (Test-Path $executavel) })
Conferir 'atalho e pasta removidos' (Esperar 10 { -not (Test-Path (Split-Path $atalho)) })
Conferir 'início com o Windows removido' (-not (InicioAutomatico))
Conferir 'as preferências ficaram' ((Test-Path $dados) -and (& $contar) -ge $antes)
Conferir 'o instalador baixado saiu' (-not (Test-Path "$dados\atualizacao"))

if ($criada) { Remove-Item $dados -Recurse -Force }
Remove-Item $temporaria -Recurse -Force
Write-Host 'instalador aprovado'
