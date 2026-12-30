fn main() -> std::io::Result<()> {
    for path in std::env::args_os().skip(1) {
        let mut file = std::fs::File::open(path)?;
        std::io::copy(&mut file, &mut std::io::stdout())?;
    }
    Ok(())
}
