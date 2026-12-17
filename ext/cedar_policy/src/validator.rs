use cedar_policy::{Schema, ValidationMode, Validator};
use magnus::{
    function, method,
    scan_args::{get_kwargs, scan_args},
    Error, Module, Object, RHash, RModule, Ruby, Symbol, Value,
};

use crate::{
    policy_set::RPolicySet, schema::RSchema, stack::with_cedar_stack,
    validation_result::RValidationResult,
};

#[magnus::wrap(class = "CedarPolicy::Validator")]
pub struct RValidator(Validator);

impl RValidator {
    fn new(schema: &RSchema) -> Self {
        let schema: &Schema = schema.into();
        Self(Validator::new(schema.clone()))
    }

    fn validate(ruby: &Ruby, rb_self: &Self, args: &[Value]) -> Result<RValidationResult, Error> {
        let args = scan_args::<(&RPolicySet,), (), (), (), RHash, ()>(args)?;
        let (policy_set,) = args.required;
        let kwargs =
            get_kwargs::<_, (), (Option<Option<Symbol>>,), ()>(args.keywords, &[], &["mode"])?;
        let mode = match kwargs.optional.0.flatten() {
            Some(mode) => to_mode(ruby, mode)?,
            None => ValidationMode::Strict,
        };

        let policy_set = policy_set.borrow();
        Ok(with_cedar_stack(|| rb_self.0.validate(&policy_set, mode)).into())
    }
}

/// Permissive needs Cedar's experimental `permissive-validate` feature; Partial is not offered.
fn to_mode(ruby: &Ruby, mode: Symbol) -> Result<ValidationMode, Error> {
    match mode.name()?.as_ref() {
        "strict" => Ok(ValidationMode::Strict),
        "permissive" => Ok(ValidationMode::Permissive),
        name => Err(Error::new(
            ruby.exception_arg_error(),
            format!("unknown validation mode: :{name}"),
        )),
    }
}

pub fn init(ruby: &Ruby, module: &RModule) -> Result<(), Error> {
    let class = module.define_class("Validator", ruby.class_object())?;
    class.define_singleton_method("new", function!(RValidator::new, 1))?;
    class.define_method("validate", method!(RValidator::validate, -1))?;

    Ok(())
}
