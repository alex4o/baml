use baml_types::{EvaluationContext, StreamingMode};
use internal_baml_core::ir::IRHelper;
use napi_derive::napi;
use serde_json::Value as JsonValue;

fn err(e: impl std::fmt::Display) -> napi::Error {
    napi::Error::from_reason(e.to_string())
}

fn raw_to_json(value: jsonish::jsonish::Value) -> JsonValue {
    use jsonish::jsonish::Value;
    match value {
        Value::String(v, _) => JsonValue::String(v),
        Value::Number(v, _) => JsonValue::Number(v),
        Value::Boolean(v) => JsonValue::Bool(v),
        Value::Null => JsonValue::Null,
        Value::Object(items, _) => JsonValue::Object(items.into_iter().map(|(k, v)| (k, raw_to_json(v))).collect()),
        Value::Array(items, _) => JsonValue::Array(items.into_iter().map(raw_to_json).collect()),
        Value::Markdown(_, inner, _) | Value::FixedJson(inner, _) => raw_to_json(*inner),
        Value::AnyOf(mut items, _) => items.drain(..).next().map(raw_to_json).unwrap_or(JsonValue::Null),
    }
}

#[napi]
pub struct Baml225Parser;

#[napi]
impl Baml225Parser {
    #[napi(constructor)]
    pub fn new() -> Self { Self }

    /// Exact upstream raw JSONish extraction (not schema coercion).
    #[napi]
    pub fn parse_raw(&self, raw: String) -> napi::Result<JsonValue> {
        let value = jsonish::jsonish::parse(&raw, Default::default(), true).map_err(err)?;
        Ok(raw_to_json(value))
    }

    /// Exact upstream 0.225.0 JSONish parsing and schema-aligned coercion for a BAML function.
    #[napi]
    pub fn parse_function(&self, baml_source: String, function_name: String, raw: String) -> napi::Result<JsonValue> {
        let ir = jsonish::helpers::load_test_ir(&baml_source);
        let target = ir.find_function(&function_name).map_err(err)?.output().clone();
        let format = jsonish::helpers::render_output_format(
            &ir, &target, &EvaluationContext::default(), StreamingMode::NonStreaming,
        ).map_err(err)?;
        let parsed = jsonish::from_str(&format, &target, &raw, true).map_err(err)?;
        let response = jsonish::helpers::parsed_value_to_response(&ir, parsed, StreamingMode::NonStreaming).map_err(err)?;
        serde_json::to_value(response.serialize_final()).map_err(err)
    }

    /// Exact upstream output-format generator used by the same parser path.
    #[napi]
    pub fn output_format(&self, baml_source: String, function_name: String) -> napi::Result<String> {
        let ir = jsonish::helpers::load_test_ir(&baml_source);
        let target = ir.find_function(&function_name).map_err(err)?.output().clone();
        let format = jsonish::helpers::render_output_format(
            &ir, &target, &EvaluationContext::default(), StreamingMode::NonStreaming,
        ).map_err(err)?;
        format.render(Default::default()).map_err(err)?.ok_or_else(|| err("output format rendered empty"))
    }
}
