use std::str::FromStr;

use cedar_policy::{
    eval_expression, Context, Entities, EntityId, EntityTypeName, EntityUid, EvalResult,
    Expression, Request, RestrictedExpression,
};
use magnus::{method, Error, Module, RClass, RModule, Ruby, Value};

use crate::{
    error::{self, PARSE_ERROR},
    stack::with_cedar_stack,
};

/// The length Cedar reads in the text of a duration, such as "1h30m", in milliseconds. Cedar's
/// parser is private, so the text is read as Cedar reads a context value, and measured by
/// `toMilliseconds()`.
fn milliseconds(text: String) -> Result<i64, String> {
    let context = Context::from_pairs([(
        "duration".to_string(),
        RestrictedExpression::new_duration(text),
    )])
    .map_err(error::message)?;
    let uid = EntityUid::from_type_name_and_id(
        EntityTypeName::from_str("Duration").map_err(error::message)?,
        EntityId::new(""),
    );
    let request =
        Request::new(uid.clone(), uid.clone(), uid, context, None).map_err(error::message)?;
    let expression =
        Expression::from_str("context.duration.toMilliseconds()").map_err(error::message)?;
    match eval_expression(&request, &Entities::empty(), &expression) {
        Ok(EvalResult::Long(milliseconds)) => Ok(milliseconds),
        Ok(other) => Err(format!("a duration measured as {other}")),
        Err(e) => Err(error::message(e)),
    }
}

fn milliseconds_of(ruby: &Ruby, _rb_self: Value, text: String) -> Result<i64, Error> {
    with_cedar_stack(|| milliseconds(text))
        .map_err(|message| Error::new(ruby.get_inner(&PARSE_ERROR), message))
}

pub fn init(_ruby: &Ruby, module: &RModule) -> Result<(), Error> {
    let class: RClass = module.const_get("Duration")?;
    class.define_private_method("milliseconds_of", method!(milliseconds_of, 1))?;

    Ok(())
}
