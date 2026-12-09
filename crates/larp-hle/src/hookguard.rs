//! A panic in the Rust body of a hook placed in the title's code, caught
//! where it happens, named and counted, instead of running into the hook's
//! `extern` boundary (which ends the process). Reduced from GIMZZY larp V4's
//! `hookguard.rs` (GPL-3.0-or-later) to the one wrapper the task-graph hooks
//! (`crate::graphnodes`, `crate::joinwake`) use: our part is skipped and the
//! title's own behaviour goes on.

use std::any::Any;
use std::panic::AssertUnwindSafe;
use std::sync::atomic::{AtomicU64, Ordering::Relaxed};

static CAUGHT: AtomicU64 = AtomicU64::new(0);

/// Runs our part `f` of the hook `name`; on a panic, `R::default()` stands for it.
#[inline(always)]
pub fn guard<R: Default>(name: &'static str, f: impl FnOnce() -> R) -> R {
    match std::panic::catch_unwind(AssertUnwindSafe(f)) {
        Ok(r) => r,
        Err(p) => {
            caught(name, &*p);
            R::default()
        }
    }
}

#[cold]
#[inline(never)]
fn caught(name: &'static str, p: &(dyn Any + Send)) {
    let n = CAUGHT.fetch_add(1, Relaxed) + 1;
    let message = p
        .downcast_ref::<&str>()
        .map(|s| (*s).to_owned())
        .or_else(|| p.downcast_ref::<String>().cloned())
        .unwrap_or_else(|| "(not a text)".to_owned());
    if n <= 16 {
        let text = format!("hook guard: panic {n} in hook `{name}`: {message}; our part skipped, the title's own behaviour goes on");
        eprintln!("{text}");
        tracing::error!("{text}");
    }
}

#[cfg(test)]
mod tests {
    use super::guard;

    #[test]
    fn guard_returns_value_when_ok_and_default_on_panic() {
        assert_eq!(guard("ok", || 42u32), 42);
        assert_eq!(guard("panic", || -> u32 { panic!("boom") }), 0);
    }
}
