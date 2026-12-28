"use strict";

const { test } = require("node:test");
const assert = require("node:assert/strict");
const { parseSampleExpenses } = require("./csv.js");

test("parses exact paise and quoted descriptions with CRLF and BOM", () => {
  const result = parseSampleExpenses('\uFEFFdate,description,amount\r\n2024-02-29,"Cafe, ""Example""",12.05\r\n');
  assert.deepEqual(result, { rows: [{ date: "2024-02-29", merchant: 'Cafe, "Example"', amountPaise: 1205 }], errors: [] });
});

test("reports invalid dates, amounts and columns without losing line numbers", () => {
  const result = parseSampleExpenses("date,description,amount\n2025-02-29,A,1\n2025-01-01,B,0\n2025-01-01,C,1.234\n2025-01-01,D\n2025-01-01,E,0.10");
  assert.equal(result.errors.length, 4);
  assert.match(result.errors[0], /Line 2/);
  assert.match(result.errors[3], /Line 5/);
  assert.equal(result.rows[0].amountPaise, 10);
});

test("rejects malformed or unsupported CSV and excessive rows", () => {
  assert.match(parseSampleExpenses('date,description,amount\n2025-01-01,"broken,1').errors[0], /unterminated/);
  assert.match(parseSampleExpenses("wrong,header\nx,y").errors[0], /Header/);
  assert.match(parseSampleExpenses("date,description,amount\n" + "2025-01-01,A,1\n".repeat(1001)).errors[0], /1000/);
});

test("supports newlines inside quoted fields and points to following record", () => {
  const result = parseSampleExpenses('date,description,amount\n2025-01-01,"A\nB",1\ninvalid,C,2');
  assert.equal(result.rows[0].merchant, "A\nB");
  assert.match(result.errors[0], /Line 4/);
});
