fn main() {
    println!("cargo:rerun-if-changed=assets/sharkmenu.ico");
    winresource::WindowsResource::new()
        .set_icon_with_id("assets/sharkmenu.ico", "1")
        .set("ProductName", "SharkMenu")
        .set("FileDescription", "SharkMenu")
        .compile()
        .expect("não foi possível compilar os recursos do executável");
}
