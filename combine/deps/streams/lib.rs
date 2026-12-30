#![no_std]
use libquartz::END;
pub use libquartz::Launch;

pub fn copy(env: &Launch, role: &[u8]) {
    let Some(input) = env.lookup(role) else {
        (env.exit)(1)
    };
    let Some(out) = env.lookup(b"out") else {
        (env.exit)(2)
    };
    let mut buffer = [0; 1024];
    loop {
        match env.read(input.handle, &mut buffer) {
            END => return,
            n @ 1..=1024 if env.write(out.handle, &buffer[..n as usize]) == n => (),
            _ => (env.exit)(3),
        }
    }
}
