use magnus::{value::ReprValue, Error, Integer, IntoValue, KwArgs, Module, Ruby, Value};

use crate::CEDAR_POLICY;

const STACK_SIZE: usize = 8 * 1024 * 1024;

/// The expression depth a policy may reach when no `depth_limit:` is given.
pub const DEFAULT_DEPTH_LIMIT: usize = 100;
/// Half the depth at which Cedar's parser overflowed its `STACK_SIZE` stack: near 655 for
/// nested record and set literals, the deepest it recurses per level. A `depth_limit:` above
/// it warns. It bounds parsing only; evaluating runs on the caller's stack.
pub const SAFE_DEPTH_LIMIT: usize = 300;

/// Cedar fails closed ("recursion limit reached") when `stacker` reports less than 100 KiB of
/// stack left, but `stacker` measures against the thread's pthread stack: on musl the main thread
/// reports only its mapped part, and a Ruby Fiber runs on a stack of its own. Where the reported
/// room is short, `f` runs on a fresh stack whose limit `stacker` knows exactly. A Fiber whose
/// stack lies above its thread's looks to `stacker` as if it had room without end, so within
/// `CedarPolicy.with_fresh_stack` `f` always runs on a fresh stack.
///
/// `f` must not call into Ruby: the garbage collector does not scan the fresh stack.
pub fn with_cedar_stack<T>(f: impl FnOnce() -> T) -> T {
    const RED_ZONE: usize = 256 * 1024;
    if fresh_stack() {
        stacker::grow(STACK_SIZE, f)
    } else {
        stacker::maybe_grow(RED_ZONE, STACK_SIZE, f)
    }
}

fn fresh_stack() -> bool {
    Ruby::get()
        .ok()
        .and_then(|ruby| {
            ruby.get_inner(&CEDAR_POLICY)
                .funcall("fresh_stack?", ())
                .ok()
        })
        .unwrap_or(false)
}

/// Cedar's parser checks no stack at all, so `f` always runs on a fresh stack of
/// `STACK_SIZE`, whatever the caller's thread or Fiber has left; `SAFE_DEPTH_LIMIT` is
/// measured on that stack.
///
/// `f` must not call into Ruby: the garbage collector does not scan the fresh stack.
pub fn with_parser_stack<T>(f: impl FnOnce() -> T) -> T {
    stacker::grow(STACK_SIZE, f)
}

/// Reads the `depth_limit:` given to a parser: `nil` or absent means the default, a limit
/// cannot be turned off, and one above `SAFE_DEPTH_LIMIT` is the caller's to answer for.
pub fn depth_limit(ruby: &Ruby, value: Option<Value>) -> Result<usize, Error> {
    let Some(value) = value.filter(|value| !value.is_nil()) else {
        return Ok(DEFAULT_DEPTH_LIMIT);
    };
    let limit = Integer::from_value(value)
        .filter(|limit| {
            limit
                .funcall::<_, _, bool>("positive?", ())
                .unwrap_or(false)
        })
        .ok_or_else(|| {
            Error::new(
                ruby.exception_arg_error(),
                format!(
                    "depth_limit must be a positive Integer, not {}",
                    value.inspect()
                ),
            )
        })?
        .to_usize()
        .unwrap_or(usize::MAX);

    if limit > SAFE_DEPTH_LIMIT {
        let kwargs = ruby.hash_new();
        kwargs.aset(ruby.to_symbol("uplevel"), 1)?;
        ruby.module_kernel().funcall::<_, _, Value>(
            "warn",
            (
                format!(
                    "depth_limit {} is above {SAFE_DEPTH_LIMIT}; a policy that deep can overflow the stack and crash the process",
                    value.inspect()
                ),
                KwArgs(kwargs),
            ),
        )?;
    }

    Ok(limit)
}

pub fn init(ruby: &Ruby) -> Result<(), Error> {
    let module = ruby.get_inner(&CEDAR_POLICY);
    module.const_set(
        "DEFAULT_DEPTH_LIMIT",
        DEFAULT_DEPTH_LIMIT.into_value_with(ruby),
    )?;
    module.const_set("SAFE_DEPTH_LIMIT", SAFE_DEPTH_LIMIT.into_value_with(ruby))?;
    Ok(())
}
