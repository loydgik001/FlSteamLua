pub mod engine;
mod identity;
pub mod metrics;
pub mod model;
pub mod plan;
mod receive;
mod runtime;
mod transport;
mod wire;

pub const ENGINE_PROTOCOL: &str = "flsteamlua-engine/2";
pub const LAN_PROTOCOL: &str = "localsend/2.2+flsteamlua/1";
pub const DEFAULT_PORT: u16 = 47821;
pub const DISCOVERY_PORT: u16 = 53317;
pub const MULTICAST_ADDRESS: &str = "224.0.0.167";
