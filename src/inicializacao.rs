//! Início automático com o Windows (somente para o usuário atual).
//!
//! A cópia do instalador usa a chave `Run`; a da Microsoft Store, a tarefa de `loja/AppxManifest.xml`,
//! porque o que um pacote escreve no Registro só ele vê.

use crate::atualizacao::da_loja;
use windows::ApplicationModel::Activation::ActivationKind;
use windows::ApplicationModel::{AppInstance, StartupTask, StartupTaskState};
use windows::Win32::Foundation::E_ACCESSDENIED;
use windows::core::{Error, HSTRING};
use windows_registry::{CURRENT_USER, Result};

const CHAVE: &str = r"Software\Microsoft\Windows\CurrentVersion\Run";
const VALOR: &str = "SharkMenu";

pub fn ativa() -> bool {
    if da_loja() {
        return na_tarefa(|tarefa| tarefa.State()).is_ok_and(ligada);
    }
    CURRENT_USER
        .open(CHAVE)
        .and_then(|chave| chave.get_string(VALOR))
        .is_ok()
}

/// Troca o valor gravado com outro nome pelo atual, que aponta para este executável.
pub fn trazer_de(nome: &str) -> Result<()> {
    if da_loja() {
        return Ok(()); // é da cópia do instalador
    }
    let chave = CURRENT_USER.create(CHAVE)?;
    if chave.get_string(nome).is_err() {
        return Ok(());
    }
    definir(true)?;
    chave.remove_value(nome)
}

pub fn definir(ativar: bool) -> Result<()> {
    if da_loja() {
        return definir_na_tarefa(ativar);
    }
    let chave = CURRENT_USER.create(CHAVE)?;
    if ativar {
        let executavel = std::env::current_exe().unwrap_or_default();
        chave.set_string(VALOR, format!("\"{}\" --bandeja", executavel.display()))
    } else if ativa() {
        chave.remove_value(VALOR)
    } else {
        Ok(())
    }
}

/// Se foi a tarefa da loja que abriu o programa. Ela não passa argumentos.
pub fn pelo_windows() -> bool {
    da_loja()
        && AppInstance::GetActivatedEventArgs()
            .and_then(|motivo| motivo.Kind())
            .is_ok_and(|tipo| tipo == ActivationKind::StartupTask)
}

fn definir_na_tarefa(ativar: bool) -> Result<()> {
    if !ativar {
        return na_tarefa(|tarefa| tarefa.Disable());
    }
    if ligada(na_tarefa(|tarefa| tarefa.RequestEnableAsync()?.join())?) {
        return Ok(());
    }
    // Quem desligou pelo Windows só religa por lá.
    Err(Error::new(
        E_ACCESSDENIED,
        "O Windows está impedindo. Ligue o SharkMenu em Configurações › Aplicativos › Inicialização.",
    ))
}

fn ligada(estado: StartupTaskState) -> bool {
    estado == StartupTaskState::Enabled || estado == StartupTaskState::EnabledByPolicy
}

/// Em outra thread: esperar a resposta na da interface poderia travá-la.
fn na_tarefa<T: Send + 'static>(
    fazer: impl FnOnce(StartupTask) -> Result<T> + Send + 'static,
) -> Result<T> {
    std::thread::spawn(move || fazer(StartupTask::GetAsync(&HSTRING::from(VALOR))?.join()?))
        .join()
        .unwrap_or_else(|_| Err(Error::from(E_ACCESSDENIED)))
}
