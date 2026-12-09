use magnus::{value::Lazy, Error, RModule, Ruby};

mod authorizer;
mod context;
mod decision;
mod diagnostics;
mod entities;
mod entity_uid;
mod error;
mod json;
mod policy;
mod policy_set;
mod request;
mod response;
mod schema;
mod stack;
mod template;
mod utils;
mod validation_result;
mod validator;

static CEDAR_POLICY: Lazy<RModule> = Lazy::new(|ruby| ruby.define_module("CedarPolicy").unwrap());

#[magnus::init]
fn init(ruby: &Ruby) -> Result<(), Error> {
    let module = ruby.get_inner(&CEDAR_POLICY);

    error::init(ruby)?;
    entity_uid::init(ruby)?;
    entities::init(ruby)?;
    decision::init(ruby)?;
    diagnostics::init(ruby)?;
    context::init(ruby)?;
    authorizer::init(ruby, &module)?;
    request::init(ruby, &module)?;
    response::init(ruby)?;
    policy::init(ruby)?;
    policy_set::init(ruby, &module)?;
    template::init(ruby)?;
    schema::init(ruby, &module)?;
    validation_result::init(ruby, &module)?;
    validator::init(ruby, &module)?;

    Ok(())
}
