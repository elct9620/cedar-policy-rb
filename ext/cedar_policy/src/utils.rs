use magnus::{Class, IntoValue, Object, RClass, RObject, Ruby, Value};

/// Builds a diagnostic the binding returns rather than raises: a plain object whose
/// readers expose the given instance variables.
pub fn new_diagnostic(ruby: &Ruby, class: RClass, ivars: &[(&str, String)]) -> Value {
    let object = RObject::from_value(class.new_instance(()).unwrap()).unwrap();
    for (name, value) in ivars {
        object.ivar_set(*name, value.as_str()).unwrap();
    }
    object.into_value_with(ruby)
}
