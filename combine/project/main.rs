#![no_std]
#![no_main]

#[unsafe(no_mangle)]
#[unsafe(link_section = ".entry")]
pub extern "C" fn start(env: &streams::Launch) -> ! {
    streams::copy(env, b"left");
    streams::copy(env, b"right");
    (env.exit)(0)
}

#[panic_handler]
fn panic(_: &core::panic::PanicInfo) -> ! {
    loop {
        core::hint::spin_loop()
    }
}
