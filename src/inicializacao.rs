//! Início automático com o Windows (somente para o usuário atual).

use windows_registry::{CURRENT_USER, Result};

const CHAVE: &str = r"Software\Microsoft\Windows\CurrentVersion\Run";
const VALOR: &str = "SharkLauncher";

pub fn ativa() -> bool {
    CURRENT_USER
        .open(CHAVE)
        .and_then(|chave| chave.get_string(VALOR))
        .is_ok()
}

/// Troca o valor gravado com outro nome pelo atual, que aponta para este executável.
pub fn trazer_de(nome: &str) -> Result<()> {
    let chave = CURRENT_USER.create(CHAVE)?;
    if chave.get_string(nome).is_err() {
        return Ok(());
    }
    definir(true)?;
    chave.remove_value(nome)
}

pub fn definir(ativar: bool) -> Result<()> {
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
