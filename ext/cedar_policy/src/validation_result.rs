use cedar_policy::{ValidationError, ValidationResult, ValidationWarning};
use magnus::{
    method, value::Lazy, Attr, Error, IntoValue, Module, RArray, RClass, RModule, Ruby, Value,
};

use crate::{utils::new_diagnostic, CEDAR_POLICY};

/// A policy the validator rejects; the validation still completes and fails.
static VALIDATION_ERROR: Lazy<RClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .define_class("ValidationError", ruby.class_object())
        .unwrap()
});

/// A policy the validator flags without failing the validation.
static VALIDATION_WARNING: Lazy<RClass> = Lazy::new(|ruby| {
    ruby.get_inner(&CEDAR_POLICY)
        .define_class("ValidationWarning", ruby.class_object())
        .unwrap()
});

#[magnus::wrap(class = "CedarPolicy::ValidationResult")]
pub struct RValidationResult(ValidationResult);

impl RValidationResult {
    fn is_passed(&self) -> bool {
        self.0.validation_passed()
    }

    fn errors(ruby: &Ruby, rb_self: &Self) -> RArray {
        ruby.ary_from_iter(
            rb_self
                .0
                .validation_errors()
                .cloned()
                .map(ValidationErrorWrapper),
        )
    }

    fn warnings(ruby: &Ruby, rb_self: &Self) -> RArray {
        ruby.ary_from_iter(
            rb_self
                .0
                .validation_warnings()
                .cloned()
                .map(ValidationWarningWrapper),
        )
    }
}

impl From<ValidationResult> for RValidationResult {
    fn from(result: ValidationResult) -> Self {
        RValidationResult(result)
    }
}

struct ValidationErrorWrapper(ValidationError);

impl IntoValue for ValidationErrorWrapper {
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

struct ValidationWarningWrapper(ValidationWarning);

impl IntoValue for ValidationWarningWrapper {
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

    for diagnostic in [&VALIDATION_ERROR, &VALIDATION_WARNING] {
        let diagnostic = ruby.get_inner(diagnostic);
        diagnostic.define_attr("policy_id", Attr::Read)?;
        diagnostic.define_attr("message", Attr::Read)?;
    }

    Ok(())
}
