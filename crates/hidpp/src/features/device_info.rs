//! Identidade do dispositivo (feature `0x0003`, DeviceFwVersion).

use crate::device::Device;
use crate::error::Result;
use crate::transport::Transport;

pub const DEVICE_INFO: u16 = 0x0003;

/// Número da unidade (função 0, bytes 1 a 4), em hexadecimal. É do próprio mouse: o mesmo pelo
/// receptor e pelo cabo. `None` quando o firmware o deixa zerado.
pub fn unit_id<T: Transport>(dev: &mut Device<T>) -> Result<Option<String>> {
    let p = dev.call(DEVICE_INFO, 0, &[])?;
    let id = u32::from_be_bytes([p[1], p[2], p[3], p[4]]);
    Ok((id != 0).then(|| format!("{id:08x}")))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::transport::{fb, long_reply, FakeTransport};
    use std::collections::HashMap;

    fn read(params: &[u8]) -> Option<String> {
        let mut fake = FakeTransport::new();
        fake.push_incoming(long_reply(1, 2, fb(0), params));
        unit_id(&mut Device::with_features(fake, 1, HashMap::from([(DEVICE_INFO, 2u8)]))).unwrap()
    }

    #[test]
    fn reads_the_unit_id_after_the_entity_count() {
        assert_eq!(read(&[3, 0x3f, 0x4b, 0x01, 0xc0, 0, 6]), Some("3f4b01c0".to_string()));
    }

    #[test]
    fn zeroed_unit_id_is_unknown() {
        assert_eq!(read(&[3, 0, 0, 0, 0, 0, 6]), None);
    }
}
