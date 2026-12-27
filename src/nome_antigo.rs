//! Até a versão 0.3.0, o programa se chamava FinLauncher. Aqui se aproveita o que ele deixou.

use crate::{dados, inicializacao};
use windows::Win32::UI::WindowsAndMessaging::{FindWindowW, SendMessageW, WM_CLOSE};
use windows::core::w;

const NOME: &str = "FinLauncher";

/// Chamado pelo residente antes de ler os dados e registrar o atalho global.
pub fn migrar() {
    // Com os dados em outra pasta, a instalação do usuário não é assunto deste processo.
    if dados::em_pasta_alternativa() {
        return;
    }
    // Os dois residentes disputariam o atalho global.
    if let Ok(janela) = unsafe { FindWindowW(w!("FinLauncher.Residente"), None) } {
        unsafe { SendMessageW(janela, WM_CLOSE, None, None) };
    }
    dados::trazer_de(NOME);
    if let Err(erro) = inicializacao::trazer_de(NOME) {
        eprintln!("não foi possível manter o início com o Windows: {erro}");
    }
}
