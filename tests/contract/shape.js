// The JavaScript twin of OcuRush.Test.Shape: it applies the keywords of tests/contract/state-shape.json
// rule for rule (type, required, properties, items, enum; $schema, $id, $comment, title and description are
// notes), reports any other keyword as a fault, and has no additionalProperties rule.
import fs from 'node:fs';
import path from 'node:path';

const KEYWORDS = ['$schema', '$id', '$comment', 'title', 'description', 'type', 'required', 'properties', 'items', 'enum'];

export function loadStateShape() {
  return JSON.parse(fs.readFileSync(path.join(import.meta.dirname, 'state-shape.json'), 'utf8'));
}

function typeOf(value) {
  if (value === null) return 'null';
  if (Array.isArray(value)) return 'array';
  return typeof value;
}

function fits(value, type, name) {
  if (name === 'integer') return type === 'number' && Number.isInteger(value);
  return type === name;
}

function schemaFaults(schema, where, faults) {
  for (const key of Object.keys(schema)) {
    if (!KEYWORDS.includes(key)) faults.push(`The schema at ${where} uses the keyword '${key}', which the checker does not apply.`);
  }
  if (schema.properties && typeof schema.properties === 'object') {
    for (const [key, sub] of Object.entries(schema.properties)) {
      if (sub && typeof sub === 'object') schemaFaults(sub, `${where}.properties.${key}`, faults);
    }
  }
  if (schema.items && typeof schema.items === 'object') schemaFaults(schema.items, `${where}.items`, faults);
}

function walk(value, type, schema, where, faults) {
  if (schema.type !== undefined) {
    const names = Array.isArray(schema.type) ? schema.type : [schema.type];
    if (!names.some((name) => fits(value, type, name))) {
      faults.push(`${where}: expected ${names.join(' or ')}, found ${type}.`);
      return;
    }
  }
  if (Array.isArray(schema.enum)) {
    const found = schema.enum.some((allowed) => typeOf(allowed) === type && (type === 'null' || allowed === value));
    if (!found) {
      faults.push(`${where}: the value is not one of the listed values.`);
      return;
    }
  }
  if (type === 'object' && Array.isArray(schema.required)) {
    for (const key of schema.required) {
      if (!Object.hasOwn(value, key)) faults.push(`${where}: the key '${key}' is missing.`);
    }
  }
  if (type === 'object' && schema.properties && typeof schema.properties === 'object') {
    for (const [key, sub] of Object.entries(schema.properties)) {
      if (Object.hasOwn(value, key)) walk(value[key], typeOf(value[key]), sub, `${where}.${key}`, faults);
    }
  }
  if (type === 'array' && schema.items && typeof schema.items === 'object') {
    value.forEach((item, i) => walk(item, typeOf(item), schema.items, `${where}[${i}]`, faults));
  }
}

// The faults of <value> against <schema>: schema faults first, then the value's. An empty list means it fits.
export function check(value, schema) {
  const faults = [];
  schemaFaults(schema, '$', faults);
  walk(value, typeOf(value), schema, '$', faults);
  return faults;
}

// The JSON paths of the faults (the text before the first colon), safe to print.
export function faultPaths(faults) {
  return faults.map((f) => f.split(':')[0]);
}
