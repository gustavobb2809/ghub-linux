use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::time::Duration;

use hidpp::device::{Device, DEFAULT_TIMEOUT};
use hidpp::features::{device_info, device_name};
use hidpp::hidraw::HidrawTransport;
use hidpp::transport::Transport;

use crate::battery_sysfs::{find_batteries, read_battery, BatteryInfo};
use crate::mouse::{HidppMouse, Mouse};
use crate::topology::{top_level_nodes, HidNode};

/// Tempo máximo esperando a resposta de um slot do receptor durante a varredura.
const PROBE_TIMEOUT: Duration = Duration::from_millis(300);
/// Slots de dispositivo de um receptor Lightspeed/Unifying.
const SLOTS: std::ops::RangeInclusive<u8> = 1..=6;
/// Índices de um mouse ligado direto por USB: o usual e o alternativo.
const DIRECT_INDICES: [u8; 2] = [0xFF, 0x00];

pub struct Found {
    pub id: String,
    pub name: String,
    /// Número da unidade do mouse: igual pelo receptor e pelo cabo. `None` se não foi lido.
    pub unit: Option<String>,
    /// Ligado direto por USB (cabo), não por um receptor.
    pub wired: bool,
    pub mouse: Box<dyn Mouse>,
}

/// Fonte de dispositivos e de bateria. A implementação real usa sysfs e hidraw.
pub trait Backend: Send {
    /// Abre todos os mouses que respondem agora, sem tocar nos ids de `skip`
    /// (dispositivos já online, que têm o próprio descritor aberto).
    fn scan(&mut self, skip: &[String]) -> Vec<Found>;
    fn battery(&mut self, id: &str) -> Option<BatteryInfo>;
}

/// Ids que concorrem pela bateria de um nó: os encontrados nesta varredura e os pulados
/// (online) cujo id começa com o prefixo `{vid:04x}{pid:04x}-` do nó.
pub fn battery_candidates(found_ids: &[String], skip: &[String], node_prefix: &str) -> Vec<String> {
    let mut ids = found_ids.to_vec();
    for id in skip {
        if id.starts_with(node_prefix) && !ids.contains(id) {
            ids.push(id.clone());
        }
    }
    ids
}

/// Associa a única bateria de um receptor ao único dispositivo encontrado nele.
pub fn pairing(found_ids: &[String], batteries: &[PathBuf]) -> Option<(String, PathBuf)> {
    match (found_ids, batteries) {
        ([id], [path]) => Some((id.clone(), path.clone())),
        _ => None,
    }
}

pub struct SysBackend {
    sysfs: PathBuf,
    dev: PathBuf,
    batteries: HashMap<String, PathBuf>,
    /// Diretório HID dos mouses no cabo: o kernel pode criar a bateria só depois da varredura.
    wired_dirs: HashMap<String, PathBuf>,
}

impl SysBackend {
    pub fn new() -> Self {
        Self::with_roots(Path::new("/sys"), Path::new("/dev"))
    }

    pub fn with_roots(sysfs: &Path, dev: &Path) -> Self {
        SysBackend {
            sysfs: sysfs.to_path_buf(),
            dev: dev.to_path_buf(),
            batteries: HashMap::new(),
            wired_dirs: HashMap::new(),
        }
    }
}

impl Default for SysBackend {
    fn default() -> Self {
        Self::new()
    }
}

/// Só mouses com DPI e taxa de polling ajustáveis (ou as versões estendidas, do G Pro X2)
/// são gerenciados; teclados e afins não.
pub fn is_supported_mouse<T: Transport>(dev: &Device<T>) -> bool {
    let has = |id: u16| dev.feature_index(id).is_ok();
    (has(0x2201) || has(0x2202)) && (has(0x8060) || has(0x8061))
}

fn node_prefix(node: &HidNode) -> String {
    format!("{:04x}{:04x}-", node.vendor_id, node.product_id)
}

/// Os receptores da Logitech usam a faixa de produtos `C5xx`; o resto é ligado direto.
fn is_receiver(node: &HidNode) -> bool {
    node.product_id >> 8 == 0xC5 || node.name.contains("Receiver")
}

/// Índices a sondar no nó, com o id que cada um teria. Exclui os que já estão online: um ping
/// aqui deixaria a resposta na fila do descritor deles.
fn targets(node: &HidNode, skip: &[String]) -> Vec<(u8, String)> {
    let prefix = node_prefix(node);
    let all: Vec<(u8, String)> = if is_receiver(node) {
        SLOTS.map(|slot| (slot, format!("{prefix}{slot}"))).collect()
    } else {
        DIRECT_INDICES.map(|index| (index, format!("{prefix}usb"))).to_vec()
    };
    all.into_iter().filter(|(_, id)| !skip.contains(id)).collect()
}

fn probe<T: Transport + Send + 'static>(transport: T, node: &HidNode, index: u8, id: String) -> Option<Found> {
    let mut dev = Device::new(transport, index);
    dev.set_timeout(PROBE_TIMEOUT);
    match dev.ping() {
        Ok((major, _)) if major >= 2 => {}
        _ => return None,
    }
    dev.set_timeout(DEFAULT_TIMEOUT);
    dev.discover().ok()?;
    if !is_supported_mouse(&dev) {
        return None;
    }
    let name = device_name::read(&mut dev).unwrap_or_else(|_| node.name.clone());
    // Sem a unidade o mouse não é reconhecido ao trocar de caminho: vale uma segunda tentativa.
    let unit = device_info::unit_id(&mut dev).or_else(|_| device_info::unit_id(&mut dev)).ok().flatten();
    Some(Found {
        id,
        name,
        unit,
        wired: !is_receiver(node),
        mouse: Box::new(HidppMouse::new(dev)),
    })
}

fn scan_node(node: &HidNode, skip: &[String]) -> Vec<Found> {
    let mut found: Vec<Found> = Vec::new();
    for (index, id) in targets(node, skip) {
        // No cabo os dois índices são o mesmo mouse: basta um responder.
        if found.iter().any(|f| f.id == id) {
            continue;
        }
        if let Ok(transport) = HidrawTransport::open(&node.devnode) {
            found.extend(probe(transport, node, index, id));
        }
    }
    found
}

impl Backend for SysBackend {
    fn scan(&mut self, skip: &[String]) -> Vec<Found> {
        let nodes = match top_level_nodes(&self.sysfs, &self.dev) {
            Ok(nodes) => nodes,
            Err(e) => {
                eprintln!("ghubd: não foi possível listar os nós hidraw: {e}");
                return Vec::new();
            }
        };
        let mut all = Vec::new();
        for node in nodes {
            if let Err(e) = HidrawTransport::open(&node.devnode) {
                eprintln!("ghubd: sem acesso a {} ({e}); veja docs/udev", node.devnode.display());
                continue;
            }
            let found = scan_node(&node, skip);
            for f in found.iter().filter(|f| f.wired) {
                self.wired_dirs.insert(f.id.clone(), node.hid_dir.clone());
            }
            let ids: Vec<String> = found.iter().map(|f| f.id.clone()).collect();
            // O mapeamento anterior é mantido; só é trocado quando o pareamento é inequívoco.
            let candidates = battery_candidates(&ids, skip, &node_prefix(&node));
            if let Some((id, path)) = pairing(&candidates, &find_batteries(&node.hid_dir)) {
                self.batteries.insert(id, path);
            }
            all.extend(found);
        }
        all
    }

    fn battery(&mut self, id: &str) -> Option<BatteryInfo> {
        if let Some(b) = self.batteries.get(id).and_then(|p| read_battery(p)) {
            return Some(b);
        }
        let paths = find_batteries(self.wired_dirs.get(id)?);
        let (id, path) = pairing(&[id.to_string()], &paths)?;
        let info = read_battery(&path);
        self.batteries.insert(id, path);
        info
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn pairs_only_when_exactly_one_device_and_one_battery() {
        let ids = vec!["046dc539-1".to_string()];
        let bat = vec![PathBuf::from("/sys/x/hidpp_battery_0")];
        assert_eq!(
            pairing(&ids, &bat),
            Some(("046dc539-1".to_string(), PathBuf::from("/sys/x/hidpp_battery_0")))
        );
        assert_eq!(pairing(&ids, &[]), None);
        assert_eq!(pairing(&[], &bat), None);
        let two_ids = vec!["a".to_string(), "b".to_string()];
        assert_eq!(pairing(&two_ids, &bat), None);
        let two_bats = vec![PathBuf::from("/a"), PathBuf::from("/b")];
        assert_eq!(pairing(&ids, &two_bats), None);
    }

    fn node(product_id: u16, name: &str) -> HidNode {
        HidNode {
            devnode: PathBuf::from("/dev/hidraw9"),
            hid_dir: PathBuf::from("/sys/x"),
            vendor_id: 0x046d,
            product_id,
            name: name.into(),
        }
    }

    #[test]
    fn receivers_are_probed_by_slot_and_cabled_mice_directly() {
        let receiver = node(0xc54d, "Logitech USB Receiver");
        let ids: Vec<u8> = targets(&receiver, &["046dc54d-1".into()]).into_iter().map(|t| t.0).collect();
        assert_eq!(ids, vec![2, 3, 4, 5, 6]);
        let cable = node(0xc09b, "Logitech PRO X 2");
        assert_eq!(targets(&cable, &[]), vec![(0xFF, "046dc09b-usb".into()), (0x00, "046dc09b-usb".into())]);
        assert!(targets(&cable, &["046dc09b-usb".into()]).is_empty(), "já online: nem um ping");
    }

    #[test]
    fn a_cabled_mouse_is_found_at_the_direct_index() {
        use hidpp::transport::{fb, long_reply, FakeTransport};
        let mut t = FakeTransport::new();
        let mut reply = |feature: u8, function: u8, params: &[u8]| {
            t.push_incoming(long_reply(0xFF, feature, fb(function), params));
        };
        reply(0, 1, &[4, 2, 0xA5]);
        reply(0, 0, &[1]); // IFeatureSet no índice 1
        reply(1, 0, &[5]);
        for id in [0x0001u16, 0x0003, 0x0005, 0x2202, 0x8061] {
            reply(1, 1, &id.to_be_bytes());
        }
        reply(3, 0, &[7]);
        reply(3, 1, b"PRO X 2");
        reply(2, 0, &[3, 0x3f, 0x4b, 0x01, 0xc0]);
        let f = probe(t, &node(0xc09b, "x"), 0xFF, "046dc09b-usb".into()).expect("mouse no cabo");
        assert_eq!(f.name, "PRO X 2");
        assert_eq!(f.unit.as_deref(), Some("3f4b01c0"));
        assert!(f.wired);
    }

    #[test]
    fn cabled_battery_created_after_the_scan_is_still_found() {
        let t = tempfile::tempdir().unwrap();
        let mut b = SysBackend::with_roots(t.path(), t.path());
        b.wired_dirs.insert("046dc09b-usb".into(), t.path().to_path_buf());
        assert_eq!(b.battery("046dc09b-usb"), None);
        let ps = t.path().join("power_supply/hidpp_battery_1");
        std::fs::create_dir_all(&ps).unwrap();
        for (f, v) in [("type", "Battery"), ("capacity", "39"), ("status", "Charging")] {
            std::fs::write(ps.join(f), v).unwrap();
        }
        let info = b.battery("046dc09b-usb").expect("bateria");
        assert_eq!((info.percent, info.status.as_str()), (39, "charging"));
    }

    #[test]
    fn only_devices_with_dpi_and_polling_are_supported() {
        use hidpp::transport::FakeTransport;
        let dev = |ids: &[u16]| {
            let map = ids.iter().enumerate().map(|(i, id)| (*id, i as u8 + 1)).collect();
            Device::with_features(FakeTransport::new(), 1, map)
        };
        assert!(is_supported_mouse(&dev(&[0x0001, 0x2201, 0x8060])));
        assert!(!is_supported_mouse(&dev(&[0x0001, 0x2201])));
        assert!(!is_supported_mouse(&dev(&[0x0001, 0x8060])));
        assert!(!is_supported_mouse(&dev(&[0x0001, 0x1b04, 0x4540])));
        // G Pro X2: DPI e polling estendidos.
        assert!(is_supported_mouse(&dev(&[0x0001, 0x2202, 0x8061])));
        assert!(!is_supported_mouse(&dev(&[0x0001, 0x2202])));
    }

    #[test]
    fn battery_candidates_include_skipped_ids_of_the_same_node() {
        let s = |v: &[&str]| v.iter().map(|x| x.to_string()).collect::<Vec<_>>();
        // Mouse online (pulado) no receptor: continua sendo o único candidato.
        assert_eq!(
            battery_candidates(&[], &s(&["046dc539-1"]), "046dc539-"),
            s(&["046dc539-1"])
        );
        // Pulados de outro nó não entram.
        assert_eq!(
            battery_candidates(&s(&["046dc539-2"]), &s(&["046dc547-1"]), "046dc539-"),
            s(&["046dc539-2"])
        );
        // Encontrado + pulado no mesmo nó: dois candidatos, sem pareamento.
        let both = battery_candidates(&s(&["046dc539-2"]), &s(&["046dc539-1"]), "046dc539-");
        assert_eq!(both.len(), 2);
        assert_eq!(pairing(&both, &[PathBuf::from("/b")]), None);
        assert!(battery_candidates(&[], &[], "046dc539-").is_empty());
    }
}
