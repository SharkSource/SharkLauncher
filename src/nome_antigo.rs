//! O programa se chamava FinLauncher até a versão 0.3.0 e SharkLauncher até a 0.4.0. Aqui se
//! aproveita o que eles deixaram.

use crate::{dados, inicializacao};
use windows::Win32::UI::WindowsAndMessaging::{FindWindowW, SendMessageW, WM_CLOSE};
use windows::core::{PCWSTR, w};

/// Cada nome com a classe da janela do residente, do mais novo para o mais antigo: se houver dados
/// dos dois, valem os mais novos.
const NOMES: [(&str, PCWSTR); 2] = [
    ("SharkLauncher", w!("SharkLauncher.Residente")),
    ("FinLauncher", w!("FinLauncher.Residente")),
];

/// Chamado pelo residente antes de ler os dados e registrar o atalho global.
pub fn migrar() {
    // Com os dados em outra pasta, a instalação do usuário não é assunto deste processo.
    if dados::em_pasta_alternativa() {
        return;
    }
    for (nome, classe) in NOMES {
        // Os dois residentes disputariam o atalho global.
        if let Ok(janela) = unsafe { FindWindowW(classe, None) } {
            unsafe { SendMessageW(janela, WM_CLOSE, None, None) };
        }
        dados::trazer_de(nome);
        if let Err(erro) = inicializacao::trazer_de(nome) {
            eprintln!("não foi possível manter o início com o Windows: {erro}");
        }
    }
}
