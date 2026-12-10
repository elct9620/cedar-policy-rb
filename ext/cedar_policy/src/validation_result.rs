use cedar_policy::{ValidationError, ValidationResult, ValidationWarning};
use magnus::{method, value::Lazy, Error, IntoValue, Module, RArray, RClass, RModule, Ruby, Value};

use crate::{utils::new_diagnostic, CEDAR_POLICY};

static VALIDATION_ERROR: Lazy<RClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .const_get("ValidationError")
        .unwrap()
});

static VALIDATION_WARNING: Lazy<RClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .const_get("ValidationWarning")
        .unwrap()
});

#[magnus::wrap(class = "CedarPolicy::ValidationResult")]
pub struct RValidationResult(ValidationResult);

impl RValidationResult {
    fn is_passed(&self) -> bool {
        self.0.validation_passed()
    }

    fn errors(ruby: &Ruby, rb_self: &Self) -> RArray {
        ruby.ary_from_iter(rb_self.0.validation_errors().map(ValidationErrorWrapper))
    }

    fn warnings(ruby: &Ruby, rb_self: &Self) -> RArray {
        ruby.ary_from_iter(
            rb_self
                .0
                .validation_warnings()
                .map(ValidationWarningWrapper),
        )
    }
}

impl From<ValidationResult> for RValidationResult {
    fn from(result: ValidationResult) -> Self {
        RValidationResult(result)
    }
}

struct ValidationErrorWrapper<'a>(&'a ValidationError);

impl IntoValue for ValidationErrorWrapper<'_> {
    fn into_value_with(self, handle: &Ruby) -> Value {
        new_diagnostic(
            handle,
            handle.get_inner(&VALIDATION_ERROR),
            &[
                ("@policy_id", self.0.policy_id().to_string()),
                ("@message", self.0.to_string()),
            ],
        )
    }
}

struct ValidationWarningWrapper<'a>(&'a ValidationWarning);

impl IntoValue for ValidationWarningWrapper<'_> {
    fn into_value_with(self, handle: &Ruby) -> Value {
        new_diagnostic(
            handle,
            handle.get_inner(&VALIDATION_WARNING),
            &[
                ("@policy_id", self.0.policy_id().to_string()),
                ("@message", self.0.to_string()),
            ],
        )
    }
}

pub fn init(ruby: &Ruby, module: &RModule) -> Result<(), Error> {
    let class = module.define_class("ValidationResult", ruby.class_object())?;
    class.define_method("passed?", method!(RValidationResult::is_passed, 0))?;
    class.define_method("errors", method!(RValidationResult::errors, 0))?;
    class.define_method("warnings", method!(RValidationResult::warnings, 0))?;

    Ok(())
}
