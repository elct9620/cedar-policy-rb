/// Cedar fails closed ("recursion limit reached") when `stacker` reports less than 100 KiB of
/// stack left, but `stacker` measures against the thread's pthread stack: on musl the main thread
/// reports only its mapped part, and a Ruby Fiber runs on a stack of its own. Where the reported
/// room is short, `f` runs on a fresh stack whose limit `stacker` knows exactly.
///
/// `f` must not call into Ruby: the garbage collector does not scan the fresh stack.
pub fn with_cedar_stack<T>(f: impl FnOnce() -> T) -> T {
    const RED_ZONE: usize = 256 * 1024;
    const STACK_SIZE: usize = 8 * 1024 * 1024;
    stacker::maybe_grow(RED_ZONE, STACK_SIZE, f)
}
