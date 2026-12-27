fn main() {
    println!("cargo:rerun-if-changed=assets/sharklauncher.ico");
    winresource::WindowsResource::new()
        .set_icon_with_id("assets/sharklauncher.ico", "1")
        .set("ProductName", "SharkLauncher")
        .set("FileDescription", "SharkLauncher")
        .compile()
        .expect("não foi possível compilar os recursos do executável");
}
