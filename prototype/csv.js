"use strict";

(function () {
  const MAX_ROWS = 1000;

  function parseCsv(text) {
    const records = [];
    let fields = [];
    let field = "";
    let quoted = false;
    let afterQuote = false;
    let line = 1;
    let recordLine = 1;

    text = text.replace(/^\uFEFF/, "");
    for (let i = 0; i < text.length; i++) {
      const character = text[i];
      if (quoted) {
        if (character === '"') {
          if (text[i + 1] === '"') {
            field += '"';
            i++;
          } else {
            quoted = false;
            afterQuote = true;
          }
        } else {
          field += character;
          if (character === "\n" || (character === "\r" && text[i + 1] !== "\n")) line++;
        }
      } else if (character === "," || character === "\n" || character === "\r") {
        fields.push(field);
        field = "";
        afterQuote = false;
        if (character !== ",") {
          records.push({ fields, line: recordLine });
          fields = [];
          if (character === "\r" && text[i + 1] === "\n") i++;
          line++;
          recordLine = line;
        }
      } else if (character === '"' && !field && !afterQuote) {
        quoted = true;
      } else if (character === '"' || afterQuote) {
        return { records: [], errors: [`Line ${line}: invalid quote placement.`] };
      } else {
        field += character;
      }
    }
    if (quoted) return { records: [], errors: [`Line ${recordLine}: unterminated quoted field.`] };
    if (field || fields.length || afterQuote) {
      fields.push(field);
      records.push({ fields, line: recordLine });
    }
    return { records, errors: [] };
  }

  function isValidDate(value) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
    const [year, month, day] = value.split("-").map(Number);
    if (year < 1 || month < 1 || month > 12 || day < 1) return false;
    const leap = year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0);
    const days = [31, leap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    return day <= days[month - 1];
  }

  function parseSampleExpenses(text) {
    const parsed = parseCsv(text);
    if (parsed.errors.length) return { rows: [], errors: parsed.errors };
    const records = parsed.records;
    if (!records.length || records[0].fields.join(",") !== "date,description,amount") {
      return { rows: [], errors: ["Header must be exactly: date,description,amount"] };
    }
    if (records.length - 1 > MAX_ROWS) {
      return { rows: [], errors: [`A file may contain at most ${MAX_ROWS} transactions.`] };
    }
    const rows = [];
    const errors = [];
    for (const record of records.slice(1)) {
      if (record.fields.length !== 3) {
        errors.push(`Line ${record.line}: expected exactly three fields.`);
        continue;
      }
      const [rawDate, rawDescription, rawAmount] = record.fields;
      const date = rawDate.trim();
      const merchant = rawDescription.trim();
      const amount = rawAmount.trim();
      if (!isValidDate(date)) {
        errors.push(`Line ${record.line}: date must be a valid YYYY-MM-DD date.`);
      } else if (!merchant || merchant.length > 100) {
        errors.push(`Line ${record.line}: description must contain 1–100 characters.`);
      } else if (!/^\d{1,7}(?:\.\d{1,2})?$/.test(amount)) {
        errors.push(`Line ${record.line}: amount must be a positive INR value with at most two decimal places.`);
      } else {
        const [rupees, fraction = ""] = amount.split(".");
        const paise = Number(rupees) * 100 + Number(fraction.padEnd(2, "0"));
        if (paise === 0 || paise > 100000000) {
          errors.push(`Line ${record.line}: amount must be greater than zero and at most 1000000.00.`);
        } else {
          rows.push({ date, merchant, amountPaise: paise });
        }
      }
    }
    if (records.length === 1) errors.push("The file contains no transactions.");
    return { rows, errors };
  }

  if (typeof module !== "undefined" && module.exports) module.exports = { parseSampleExpenses };
  else window.parseSampleExpenses = parseSampleExpenses;
})();
