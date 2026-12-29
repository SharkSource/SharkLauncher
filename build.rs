fn main() {
    println!("cargo:rerun-if-changed=assets/sharkmenu.ico");
    println!("cargo:rerun-if-env-changed=SHARKMENU_LOJA");
    // O pacote da Microsoft Store leva o Windows App Runtime junto; veja `ferramentas/loja.ps1`.
    if std::env::var_os("SHARKMENU_LOJA").is_some() {
        windows_reactor_setup::as_self_contained();
    }
    // O windows-reactor usa esta biblioteca, que só existe no Windows 11, para achar o App Runtime
    // instalado. Carregada só na hora do uso, ela não impede o app de abrir no 10.
    println!("cargo:rustc-link-arg-bins=/DELAYLOAD:api-ms-win-appmodel-runtime-l1-1-5.dll");
    println!("cargo:rustc-link-arg-bins=delayimp.lib");
    winresource::WindowsResource::new()
        .set_icon_with_id("assets/sharkmenu.ico", "1")
        .set("ProductName", "SharkMenu")
        .set("FileDescription", "SharkMenu")
        .compile()
        .expect("não foi possível compilar os recursos do executável");
}
