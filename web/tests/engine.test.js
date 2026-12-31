import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";
import {
  applyImport, buildDemoData, categorize, detectRecurring, importCSV, importPDFText, monthlyReport, parseAmount, parseDate,
} from "../js/engine.js";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");

test("Indonesian amounts: dots, comma decimals, DB/CR, parentheses", () => {
  assert.equal(parseAmount("8.500.000"), 8500000);
  assert.equal(parseAmount("Rp 45.000"), 45000);
  assert.equal(parseAmount("-45.000"), -45000);
  assert.equal(parseAmount("(286.000,50)"), -286000.5);
  assert.equal(parseAmount("286.000 DB"), -286000);
  assert.equal(parseAmount("1.250.000,50"), 1250000.5);
});

test("day-first dates and Indonesian months", () => {
  const d = parseDate("01/12/2026");
  assert.equal(d.getFullYear(), 2026);
  assert.equal(d.getMonth(), 11);
  assert.equal(d.getDate(), 1);
  const id = parseDate("03 Des 2026");
  assert.equal(id.getMonth(), 11);
  assert.equal(id.getDate(), 3);
});

test("sample statement: 11 rows, 1 income, 10 expenses", () => {
  const text = readFileSync(join(root, "samples/sample-statement.csv"), "utf8");
  const parsed = importCSV(text);
  assert.equal(parsed.errors.length, 0);
  assert.equal(parsed.rows.length, 11);
  assert.equal(parsed.rows.filter((r) => r.kind === "income").length, 1);
  assert.equal(parsed.rows.filter((r) => r.kind === "expense").length, 10);
  assert.equal(parsed.rows[0].amount, 8500000);
});

test("Indonesian semicolon fixture", () => {
  const text = readFileSync(join(root, "samples/indonesian-semicolon.csv"), "utf8");
  const parsed = importCSV(text);
  assert.equal(parsed.rows.length, 3);
  assert.equal(parsed.rows[0].kind, "expense");
  assert.equal(parsed.rows[0].amount, 45000);
  assert.equal(parsed.rows[1].kind, "income");
  assert.equal(parsed.rows[1].amount, 8500000);
  assert.equal(parsed.rows[2].kind, "expense");
  assert.equal(parsed.rows[2].amount, 286000.5);
});

test("re-import skips duplicates", () => {
  const text = readFileSync(join(root, "samples/sample-statement.csv"), "utf8");
  const parsed = importCSV(text);
  const first = applyImport(parsed, "CSV Import", "Primary", [], []);
  assert.equal(first.inserted, 11);
  const second = applyImport(parsed, "CSV Import", "Primary", first.created, []);
  assert.equal(second.inserted, 0);
  assert.equal(second.duplicates, 11);
});

test("categorization keywords", () => {
  assert.equal(categorize("Demo Coffee Shop", "Demo Coffee Shop", [], "expense").category, "dining");
  assert.equal(categorize("Demo Salary", "Demo Salary", [], "income").category, "salary");
});

test("PDF text lines fixture", () => {
  const text = `03 Des 2026 Demo Coffee Shop Rp45.000
04/12/2026 Demo Streaming -65.000
05.12.2026 Demo Grocery Store 286.000 DB`;
  const parsed = importPDFText(text);
  assert.equal(parsed.rows.length, 3);
  assert.deepEqual(parsed.rows.map((r) => r.amount), [45000, 65000, 286000]);
});

test("month filters treat YYYY-MM-DD as a local calendar day", () => {
  const report = monthlyReport("2026-12-15", [
    { date: "2026-12-01", kind: "income", amount: 8500000, category: "salary", merchant: "Demo Salary" },
    { date: "2026-12-01", kind: "expense", amount: 2500000, category: "housing", merchant: "Demo Rent" },
  ]);
  assert.equal(report.income, 8500000);
  assert.equal(report.expenses, 2500000);
});

test("demo transactions belong to the demo checking account", () => {
  const demo = buildDemoData(new Date(2026, 11, 31));
  const checking = demo.accounts.find((account) => account.type === "checking");
  assert.equal(checking.name, "Demo Account");
  assert.equal(checking.balance, 12450000);
  assert.ok(demo.transactions.every((tx) => tx.accountName === checking.name));
  const spent = demo.transactions
    .filter((tx) => tx.kind === "expense" && tx.date.startsWith("2026-12"))
    .reduce((sum, tx) => sum + tx.amount, 0);
  assert.equal(spent, 3933000);
});

test("recurring detection needs 3 monthly charges", () => {
  const txs = [0, 1, 2].map((m) => ({
    merchant: "Demo Streaming",
    amount: 65000,
    kind: "expense",
    category: "subscriptions",
    date: `2026-${String(10 + m).padStart(2, "0")}-04`,
  }));
  const found = detectRecurring(txs);
  assert.equal(found.length, 1);
  assert.equal(found[0].interval, "monthly");
});
