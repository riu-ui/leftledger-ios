/** Port of Leftledger Swift services: import, categorise, dedup, recurring, forecast, reports. */

export const CATEGORIES = [
  { id: "groceries", income: false },
  { id: "dining", income: false },
  { id: "transport", income: false },
  { id: "housing", income: false },
  { id: "utilities", income: false },
  { id: "entertainment", income: false },
  { id: "shopping", income: false },
  { id: "health", income: false },
  { id: "subscriptions", income: false },
  { id: "salary", income: true },
  { id: "otherIncome", income: true },
  { id: "transfer", income: false },
  { id: "uncategorized", income: false },
];

export const CATEGORY_IDS = CATEGORIES.map((c) => c.id);

export function isIncomeCategory(id) {
  return id === "salary" || id === "otherIncome";
}

const RULES = [
  [["whole foods", "trader joe", "safeway", "kroger", "walmart grocery", "aldi", "grocery", "supermarket", "costco", "target grocery"], "groceries"],
  [["starbucks", "blue bottle", "chipotle", "doordash", "ubereats", "uber eats", "restaurant", "cafe", "coffee", "mcdonald", "sweetgreen", "tst*"], "dining"],
  [["uber", "lyft", "shell", "chevron", "exxon", "parking", "metro", "transit", "airline", "delta", "united air", "gas station"], "transport"],
  [["landlord", "rent", "mortgage", "apartment", "zillow rent"], "housing"],
  [["electric", "water bill", "comcast", "xfinity", "verizon", "at&t", "t-mobile", "internet", "utility"], "utilities"],
  [["netflix", "spotify", "apple.com/bill", "hulu", "disney+", "youtube premium", "prime video", "cinema", "amc"], "subscriptions"],
  [["amc", "steam", "playstation", "xbox", "concert", "ticketmaster", "spotify"], "entertainment"],
  [["amazon", "target", "ikea", "apple store", "best buy", "zara", "h&m", "nike"], "shopping"],
  [["cvs", "walgreens", "pharmacy", "hospital", "clinic", "dentist", "gym", "fitness"], "health"],
  [["payroll", "salary", "employer", "direct dep"], "salary"],
  [["interest", "dividend", "refund", "venmo received", "zelle received"], "otherIncome"],
  [["venmo", "zelle", "transfer", "wire"], "transfer"],
];

export function normalizeMerchant(raw) {
  let s = String(raw || "").toUpperCase();
  const prefixes = ["SQ *", "TST*", "AMZN MKTP US*", "PAYPAL *", "DD *", "ACH *"];
  for (const p of prefixes) {
    if (s.startsWith(p)) s = s.slice(p.length);
  }
  s = s.replace(/[^A-Z0-9 &']+/g, " ").trim();
  s = s.replace(/\s\d{3,}$/, "");
  const pretty = s
    .toLowerCase()
    .split(/\s+/)
    .filter(Boolean)
    .map((w) => w.charAt(0).toUpperCase() + w.slice(1))
    .join(" ");
  return pretty || String(raw || "").trim();
}

export function normalizeKey(raw) {
  return normalizeMerchant(raw)
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, " ")
    .trim();
}

export function categorize(merchant, rawDescription, learned, kind) {
  const key = normalizeKey(`${merchant} ${rawDescription}`);
  for (const rule of learned || []) {
    const rk = rule.normalizedMerchant;
    if (key.includes(rk) || rk.includes(key)) {
      return { category: rule.category, confidence: 0.98, learned: true };
    }
  }
  const haystack = `${merchant} ${rawDescription}`.toLowerCase();
  for (const [keywords, category] of RULES) {
    for (const kw of keywords) {
      if (haystack.includes(kw)) {
        if (kind === "income" && !isIncomeCategory(category) && category !== "transfer") continue;
        return { category, confidence: 0.82, learned: false };
      }
    }
  }
  if (kind === "income") return { category: "otherIncome", confidence: 0.55, learned: false };
  return { category: "uncategorized", confidence: 0.3, learned: false };
}

export function asDate(value) {
  if (value instanceof Date) return value;
  const s = String(value || "");
  const m = s.match(/^(\d{4})-(\d{2})-(\d{2})/);
  if (m) return new Date(+m[1], +m[2] - 1, +m[3]);
  return new Date(value);
}

export function startOfDay(date) {
  const d = asDate(date);
  return new Date(d.getFullYear(), d.getMonth(), d.getDate());
}

export function startOfMonth(date) {
  const d = asDate(date);
  return new Date(d.getFullYear(), d.getMonth(), 1);
}

export function isoDay(date) {
  const d = startOfDay(date);
  const y = d.getFullYear();
  const m = String(d.getMonth() + 1).padStart(2, "0");
  const day = String(d.getDate()).padStart(2, "0");
  return `${y}-${m}-${day}`;
}

export function fingerprint(date, amount, merchant, accountName) {
  const iso = `${isoDay(date)}T00:00:00Z`;
  const mag = Math.abs(amount).toFixed(2);
  return `${iso}|${mag}|${normalizeKey(merchant)}|${String(accountName || "").toLowerCase()}`;
}

export function isFuzzyDuplicate(candidateDate, candidateAmount, candidateMerchant, existing) {
  if (Math.abs(existing.amount - Math.abs(candidateAmount)) >= 0.01) return false;
  if (normalizeKey(existing.merchant) !== normalizeKey(candidateMerchant)) return false;
  const days = Math.abs(Math.round((startOfDay(existing.date) - startOfDay(candidateDate)) / 86400000));
  return days <= 3;
}

const ID_MONTHS = {
  januari: "Jan", februari: "Feb", maret: "Mar", april: "Apr",
  mei: "May", juni: "Jun", juli: "Jul", agustus: "Aug",
  september: "Sep", oktober: "Oct", november: "Nov", desember: "Dec",
  jan: "Jan", feb: "Feb", mar: "Mar", apr: "Apr", jun: "Jun",
  jul: "Jul", agu: "Aug", ags: "Aug", sep: "Sep", okt: "Oct",
  nov: "Nov", des: "Dec",
};

const MONTH_INDEX = {
  jan: 0, feb: 1, mar: 2, apr: 3, may: 4, jun: 5,
  jul: 6, aug: 7, sep: 8, oct: 9, nov: 10, dec: 11,
};

function utcDate(y, m, d) {
  if (m < 0 || m > 11 || d < 1 || d > 31) return null;
  const dt = new Date(Date.UTC(y, m, d));
  if (dt.getUTCFullYear() !== y || dt.getUTCMonth() !== m || dt.getUTCDate() !== d) return null;
  // Store as local calendar date so month filters match the statement day.
  return new Date(y, m, d);
}

export function parseDate(raw) {
  let t = String(raw || "").trim();
  if (!t) return null;
  const lower = t.toLowerCase();
  for (const [id, en] of Object.entries(ID_MONTHS)) {
    const re = new RegExp(id, "ig");
    if (re.test(lower)) t = t.replace(new RegExp(id, "ig"), en);
  }
  let m;
  if ((m = t.match(/^(\d{4})-(\d{2})-(\d{2})$/))) return utcDate(+m[1], +m[2] - 1, +m[3]);
  if ((m = t.match(/^(\d{1,2})\/(\d{1,2})\/(\d{4})$/))) return utcDate(+m[3], +m[2] - 1, +m[1]);
  if ((m = t.match(/^(\d{1,2})-(\d{1,2})-(\d{4})$/))) return utcDate(+m[3], +m[2] - 1, +m[1]);
  if ((m = t.match(/^(\d{1,2})\.(\d{1,2})\.(\d{4})$/))) return utcDate(+m[3], +m[2] - 1, +m[1]);
  if ((m = t.match(/^(\d{4})\/(\d{2})\/(\d{2})$/))) return utcDate(+m[1], +m[2] - 1, +m[3]);
  if ((m = t.match(/^(\d{1,2})\s+([A-Za-z]{3,9})\s+(\d{4})$/))) {
    const mi = MONTH_INDEX[m[2].slice(0, 3).toLowerCase()];
    if (mi == null) return null;
    return utcDate(+m[3], mi, +m[1]);
  }
  if ((m = t.match(/^([A-Za-z]{3,9})\s+(\d{1,2}),\s+(\d{4})$/))) {
    const mi = MONTH_INDEX[m[1].slice(0, 3).toLowerCase()];
    if (mi == null) return null;
    return utcDate(+m[3], mi, +m[2]);
  }
  if ((m = t.match(/^(\d{4})(\d{2})(\d{2})$/))) return utcDate(+m[1], +m[2] - 1, +m[3]);
  return null;
}

export function parseAmount(raw) {
  let t = String(raw || "").trim();
  if (!t) return null;
  let negative = false;
  const upper = t.toUpperCase();
  if (upper.endsWith("DB") || upper.endsWith("DR")) negative = true;
  if (t.startsWith("(") && t.endsWith(")")) {
    negative = true;
    t = t.slice(1, -1);
  }
  if (t.startsWith("-") || t.endsWith("-")) negative = true;
  t = t
    .replace(/Rp/gi, "")
    .replace(/IDR/gi, "")
    .replace(/\$/g, "")
    .replace(/DB/gi, "")
    .replace(/DR/gi, "")
    .replace(/CR/gi, "")
    .replace(/-/g, "")
    .replace(/\+/g, "")
    .trim();
  if (t.includes(".") && t.includes(",")) {
    t = t.replace(/\./g, "").replace(",", ".");
  } else if (t.includes(",")) {
    const parts = t.split(",");
    if (parts.length === 2 && parts[1].length <= 2) t = t.replace(",", ".");
    else t = t.replace(/,/g, "");
  } else if ((t.match(/\./g) || []).length > 1) {
    t = t.replace(/\./g, "");
  } else if (t.includes(".")) {
    const parts = t.split(".");
    if (parts.length === 2 && parts[1].length === 3 && parts[0].length <= 3) {
      t = t.replace(".", "");
    }
  }
  const v = Number(t);
  if (!Number.isFinite(v)) return null;
  return negative ? -v : v;
}

export function parseCSVRecords(text, delimiter = ",") {
  const records = [];
  let field = "";
  let record = [];
  let inQuotes = false;
  const src = String(text || "");
  for (let i = 0; i < src.length; i++) {
    const ch = src[i];
    if (inQuotes) {
      if (ch === '"') {
        if (src[i + 1] === '"') {
          field += '"';
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        field += ch;
      }
    } else if (ch === '"') {
      inQuotes = true;
    } else if (ch === delimiter) {
      record.push(field);
      field = "";
    } else if (ch === "\n" || ch === "\r") {
      if (ch === "\r") continue;
      record.push(field);
      field = "";
      if (!record.every((c) => !c.trim())) records.push(record);
      record = [];
    } else {
      field += ch;
    }
  }
  if (field || record.length) {
    record.push(field);
    records.push(record);
  }
  return records;
}

function colIndex(lower, names) {
  for (const n of names) {
    const i = lower.indexOf(n);
    if (i >= 0) return i;
  }
  return null;
}

export function importCSV(text) {
  const firstLine = String(text || "").split(/\r?\n/)[0] || "";
  const semi = (firstLine.match(/;/g) || []).length;
  const comma = (firstLine.match(/,/g) || []).length;
  const delimiter = semi > comma ? ";" : ",";
  const records = parseCSVRecords(text, delimiter);
  if (!records.length) return { rows: [], errors: ["Empty file."] };
  const header = records[0];
  const lower = header.map((h) => h.toLowerCase().trim());
  const dateCol = colIndex(lower, ["date", "tanggal", "tgl", "transaction date", "posted date", "trans date", "tanggal transaksi"]);
  const descCol = colIndex(lower, ["description", "keterangan", "deskripsi", "merchant", "payee", "name", "details", "uraian"]);
  const amountCol =
    colIndex(lower, ["amount", "jumlah", "nominal", "mutasi", "value", "total"]) ??
    colIndex(lower, ["debit", "debet", "withdrawal", "keluar", "pengeluaran"]) ??
    colIndex(lower, ["credit", "kredit", "deposit", "masuk", "pemasukan"]);
  if (dateCol == null || descCol == null || amountCol == null) {
    return { rows: [], errors: [`Could not find Date / Description / Amount columns. Headers found: ${header.join(", ")}`] };
  }
  const debitCol = colIndex(lower, ["debit", "debet", "withdrawal", "money out", "keluar", "pengeluaran"]);
  const creditCol = colIndex(lower, ["credit", "kredit", "deposit", "money in", "masuk", "pemasukan"]);
  const rows = [];
  const errors = [];
  records.slice(1).forEach((rec, i) => {
    const need = Math.max(dateCol, descCol, amountCol, debitCol ?? 0, creditCol ?? 0);
    if (rec.length <= need) return;
    const date = parseDate(rec[dateCol]);
    if (!date) {
      errors.push(`Row ${i + 2}: unrecognised date '${rec[dateCol]}'`);
      return;
    }
    const desc = rec[descCol].trim();
    if (!desc) return;
    let amount = null;
    let kind = "expense";
    if (debitCol != null && creditCol != null) {
      const dv = parseAmount(rec[debitCol]);
      const cv = parseAmount(rec[creditCol]);
      if (dv != null && dv !== 0) {
        amount = Math.abs(dv);
        kind = "expense";
      } else if (cv != null && cv !== 0) {
        amount = Math.abs(cv);
        kind = "income";
      }
    } else {
      const v = parseAmount(rec[amountCol]);
      if (v != null) {
        amount = Math.abs(v);
        kind = v < 0 ? "expense" : "income";
      }
    }
    if (amount == null) {
      errors.push(`Row ${i + 2}: unrecognised amount '${rec[amountCol]}'`);
      return;
    }
    rows.push({
      date,
      merchant: normalizeMerchant(desc),
      rawDescription: desc,
      amount,
      kind,
    });
  });
  return { rows, errors };
}

export function applyImport(result, source, accountName, existing, learned) {
  let inserted = 0;
  let duplicates = 0;
  let needsReview = 0;
  const seen = new Set(existing.map((t) => t.fingerprint));
  const working = existing.slice();
  const created = [];
  for (const row of result.rows) {
    const fp = fingerprint(row.date, row.amount, row.merchant, accountName);
    if (seen.has(fp)) {
      duplicates += 1;
      continue;
    }
    if (working.some((tx) => isFuzzyDuplicate(row.date, row.amount, row.merchant, tx))) {
      duplicates += 1;
      continue;
    }
    const { category, confidence } = categorize(row.merchant, row.rawDescription, learned, row.kind);
    if (confidence < 0.5) needsReview += 1;
    const tx = {
      id: crypto.randomUUID(),
      date: isoDay(row.date),
      merchant: row.merchant,
      rawDescription: row.rawDescription,
      amount: row.amount,
      kind: row.kind,
      category,
      currencyCode: "IDR",
      source,
      syncStatus: "Imported",
      accountName,
      notes: "",
      fingerprint: fp,
      isRecurring: false,
      createdAt: new Date().toISOString(),
    };
    created.push(tx);
    seen.add(fp);
    working.push({ ...tx, date: row.date });
    inserted += 1;
  }
  return { inserted, duplicates, needsReview, created };
}

export function recordCorrection(merchant, category, rules) {
  const key = normalizeKey(merchant);
  const existing = rules.find((r) => r.normalizedMerchant === key);
  if (existing) {
    existing.category = category;
    existing.correctionCount = (existing.correctionCount || 1) + 1;
    existing.updatedAt = new Date().toISOString();
    return existing;
  }
  return {
    normalizedMerchant: key,
    category,
    correctionCount: 1,
    updatedAt: new Date().toISOString(),
  };
}

function daysBetween(a, b) {
  return Math.round((startOfDay(b) - startOfDay(a)) / 86400000);
}

function addInterval(date, interval) {
  const d = asDate(date);
  if (interval === "weekly") d.setDate(d.getDate() + 7);
  else if (interval === "yearly") d.setFullYear(d.getFullYear() + 1);
  else d.setMonth(d.getMonth() + 1);
  return d;
}

export function detectRecurring(transactions) {
  const groups = new Map();
  for (const tx of transactions) {
    if (tx.kind !== "expense") continue;
    const key = normalizeKey(tx.merchant);
    if (!groups.has(key)) groups.set(key, []);
    groups.get(key).push(tx);
  }
  const out = [];
  for (const list of groups.values()) {
    const sorted = list.slice().sort((a, b) => asDate(a.date) - asDate(b.date));
    if (sorted.length < 3) continue;
    const amounts = sorted.map((t) => t.amount).sort((a, b) => a - b);
    const median = amounts[Math.floor(amounts.length / 2)];
    if (!(median > 0) || !sorted.every((t) => Math.abs(t.amount - median) / median < 0.05)) continue;
    const gaps = [];
    for (let i = 1; i < sorted.length; i++) gaps.push(daysBetween(sorted[i - 1].date, sorted[i].date));
    const avgGap = gaps.reduce((s, n) => s + n, 0) / Math.max(gaps.length, 1);
    let interval = null;
    if (avgGap >= 6 && avgGap <= 8) interval = "weekly";
    else if (avgGap >= 27 && avgGap <= 33) interval = "monthly";
    else if (avgGap >= 360 && avgGap <= 370) interval = "yearly";
    if (!interval) continue;
    const last = sorted[sorted.length - 1];
    out.push({
      merchant: last.merchant,
      amount: median,
      interval,
      occurrences: sorted.length,
      lastDate: last.date,
      nextExpected: isoDay(addInterval(last.date, interval)),
      category: last.category,
    });
  }
  return out.sort((a, b) => b.amount - a.amount);
}

export function monthlyCost(sub) {
  if (sub.interval === "weekly") return (sub.amount * 52) / 12;
  if (sub.interval === "yearly") return sub.amount / 12;
  return sub.amount;
}

export function forecast(transactions, currentBalance, asOf = new Date()) {
  const monthStart = startOfMonth(asOf);
  const threeMonthsAgo = new Date(monthStart);
  threeMonthsAgo.setMonth(threeMonthsAgo.getMonth() - 3);
  const recent = transactions.filter((tx) => {
    const d = asDate(tx.date);
    return d >= threeMonthsAgo && d <= asOf;
  });
  const months = Math.max(1, (asOf.getFullYear() - threeMonthsAgo.getFullYear()) * 12 + (asOf.getMonth() - threeMonthsAgo.getMonth()));
  const income = recent.filter((t) => t.kind === "income").reduce((s, t) => s + t.amount, 0) / months;
  const expenses = recent.filter((t) => t.kind === "expense").reduce((s, t) => s + t.amount, 0) / months;
  const daysInMonth = new Date(asOf.getFullYear(), asOf.getMonth() + 1, 0).getDate();
  const daysLeft = daysInMonth - asOf.getDate();
  const projected = currentBalance + income - expenses;
  const dailySafe = daysLeft > 0 ? Math.max(0, (currentBalance + income - expenses) / Math.max(daysLeft, 1)) : 0;
  const runway = expenses > 0 ? currentBalance / expenses : 99;
  let trendNote;
  if (recent.length < 10) trendNote = "low";
  else if (expenses > income) trendNote = "over";
  else trendNote = "ok";
  return {
    projectedMonthEndBalance: projected,
    expectedIncome: income,
    expectedExpenses: expenses,
    dailySafeSpend: dailySafe,
    runwayMonths: runway,
    trendNote,
    recentCount: recent.length,
  };
}

export function monthlyReport(month, transactions) {
  const m = asDate(month);
  const list = transactions.filter((tx) => {
    const d = asDate(tx.date);
    return d.getFullYear() === m.getFullYear() && d.getMonth() === m.getMonth();
  });
  const income = list.filter((t) => t.kind === "income").reduce((s, t) => s + t.amount, 0);
  const expenses = list.filter((t) => t.kind === "expense").reduce((s, t) => s + t.amount, 0);
  const byCatMap = new Map();
  const merchMap = new Map();
  for (const tx of list.filter((t) => t.kind === "expense")) {
    byCatMap.set(tx.category, (byCatMap.get(tx.category) || 0) + tx.amount);
    merchMap.set(tx.merchant, (merchMap.get(tx.merchant) || 0) + tx.amount);
  }
  const byCategory = [...byCatMap.entries()].sort((a, b) => b[1] - a[1]);
  const topMerchants = [...merchMap.entries()].sort((a, b) => b[1] - a[1]).slice(0, 5);
  return { month: m, income, expenses, net: income - expenses, byCategory, transactionCount: list.length, topMerchants };
}

export function csvExport(transactions) {
  const lines = ["Date,Merchant,Description,Category,Kind,Amount,Currency,Source,Sync Status,Account"];
  const esc = (s) => `"${String(s).replace(/"/g, '""')}"`;
  for (const tx of transactions.slice().sort((a, b) => String(a.date).localeCompare(String(b.date)))) {
    lines.push(
      [tx.date, esc(tx.merchant), esc(tx.rawDescription), tx.category, tx.kind, Number(tx.amount).toFixed(2), tx.currencyCode, tx.source, tx.syncStatus, esc(tx.accountName)].join(",")
    );
  }
  return lines.join("\n");
}

export function insights(transactions, subscriptions, t, money) {
  const now = new Date();
  const thisMonth = transactions.filter((tx) => {
    const d = asDate(tx.date);
    return d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth();
  });
  const spent = thisMonth.filter((x) => x.kind === "expense").reduce((s, x) => s + x.amount, 0);
  const earned = thisMonth.filter((x) => x.kind === "income").reduce((s, x) => s + x.amount, 0);
  const out = [
    {
      title: t("insightMonth"),
      body: t("insightMonthBody", { spent: money(spent), earned: money(earned), net: money(earned - spent) }),
      tone: earned >= spent ? "good" : "warning",
    },
  ];
  const byCat = new Map();
  for (const tx of thisMonth.filter((x) => x.kind === "expense")) {
    byCat.set(tx.category, (byCat.get(tx.category) || 0) + tx.amount);
  }
  const top = [...byCat.entries()].sort((a, b) => b[1] - a[1])[0];
  if (top) {
    out.push({
      title: t("insightTop", { cat: t("cat_" + top[0]) }),
      body: t("insightTopBody", { amount: money(top[1]), pct: Math.round((top[1] / Math.max(spent, 1)) * 100) }),
      tone: "neutral",
    });
  }
  const active = subscriptions.filter((s) => s.isActive);
  const monthlySubs = active.reduce((s, x) => s + monthlyCost(x), 0);
  if (active.length) {
    out.push({
      title: t("insightSubs", { n: active.length }),
      body: t("insightSubsBody", { amount: money(monthlySubs) }),
      tone: "neutral",
    });
  }
  const uncat = transactions.filter((x) => x.category === "uncategorized").length;
  if (uncat) {
    out.push({ title: t("insightUncat", { n: uncat }), body: t("insightUncatBody"), tone: "warning" });
  }
  const biggest = thisMonth.filter((x) => x.kind === "expense").sort((a, b) => b.amount - a.amount)[0];
  if (biggest) {
    out.push({
      title: t("insightLargest", { merchant: biggest.merchant }),
      body: t("insightLargestBody", { amount: money(biggest.amount), date: biggest.date }),
      tone: "neutral",
    });
  }
  return out;
}

export function answerLocally(question, transactions, subscriptions, budgets, t, money) {
  const q = question.toLowerCase();
  const now = new Date();
  const monthTotal = (kind, offset = 0) => {
    const m = new Date(now.getFullYear(), now.getMonth() + offset, 1);
    return transactions
      .filter((tx) => {
        const d = asDate(tx.date);
        return tx.kind === kind && d.getFullYear() === m.getFullYear() && d.getMonth() === m.getMonth();
      })
      .reduce((s, tx) => s + tx.amount, 0);
  };
  if (q.includes("how much did i spend") || q.includes("spending this month") || q.includes("spent this month") || q.includes("berapa pengeluaran") || q.includes("habis berapa")) {
    const spent = monthTotal("expense");
    const monthTx = transactions.filter((tx) => {
      const d = asDate(tx.date);
      return tx.kind === "expense" && d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth();
    });
    const byCat = new Map();
    for (const tx of monthTx) byCat.set(tx.category, (byCat.get(tx.category) || 0) + tx.amount);
    const top = [...byCat.entries()].sort((a, b) => b[1] - a[1])[0];
    return t("ansSpend", { amount: money(spent) }) + (top ? " " + t("ansSpendTop", { cat: t("cat_" + top[0]), amount: money(top[1]) }) : "");
  }
  if (q.includes("income") || q.includes("earn") || q.includes("pendapatan") || q.includes("gaji")) {
    return t("ansIncome", { now: money(monthTotal("income")), last: money(monthTotal("income", -1)) });
  }
  if (q.includes("subscription") || q.includes("langganan")) {
    const active = subscriptions.filter((s) => s.isActive);
    const total = active.reduce((s, x) => s + monthlyCost(x), 0);
    const list = active.map((s) => `${s.merchant} (${money(s.amount)}/${s.interval})`).join(", ");
    return active.length ? t("ansSubs", { n: active.length, total: money(total), list }) : t("ansSubsNone");
  }
  if (q.includes("budget") || q.includes("anggaran")) {
    if (!budgets.length) return t("ansBudgetNone");
    return budgets
      .map((b) => {
        const spent = transactions
          .filter((tx) => {
            const d = asDate(tx.date);
            return tx.category === b.category && tx.kind === "expense" && d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth();
          })
          .reduce((s, tx) => s + tx.amount, 0);
        return `${t("cat_" + b.category)}: ${money(spent)} / ${money(b.monthlyLimit)}`;
      })
      .join("\n");
  }
  if (q.includes("save") || q.includes("saving") || q.includes("cut") || q.includes("hemat") || q.includes("irit")) {
    const subs = subscriptions.filter((s) => s.isActive).sort((a, b) => monthlyCost(b) - monthlyCost(a));
    if (subs[0]) return t("ansSave", { merchant: subs[0].merchant, amount: money(subs[0].amount), interval: subs[0].interval, monthly: money(monthlyCost(subs[0])) });
    return t("ansSaveNone");
  }
  if (q.includes("forecast") || q.includes("end of month") || q.includes("project") || q.includes("perkiraan")) {
    const f = forecast(transactions, 0);
    const note = f.trendNote === "low" ? t("forecastLow") : f.trendNote === "over" ? t("forecastOver") : t("forecastOk");
    return t("ansForecast", { income: money(f.expectedIncome), expenses: money(f.expectedExpenses), note });
  }
  return null;
}

export function demoDate(monthsAgo, day, now = new Date()) {
  const d = new Date(now.getFullYear(), now.getMonth() - monthsAgo, 1);
  const last = new Date(d.getFullYear(), d.getMonth() + 1, 0).getDate();
  return isoDay(new Date(d.getFullYear(), d.getMonth(), Math.min(day, last)));
}

export function buildDemoData(now = new Date()) {
  const rows = [
    [demoDate(0, 1, now), "Demo Salary", 8500000, "income", "salary"],
    [demoDate(1, 1, now), "Demo Salary", 8500000, "income", "salary"],
    [demoDate(2, 1, now), "Demo Salary", 8500000, "income", "salary"],
    [demoDate(0, 2, now), "Demo Grocery Store", 286000, "expense", "groceries"],
    [demoDate(0, 5, now), "Demo Market", 154000, "expense", "groceries"],
    [demoDate(0, 3, now), "Demo Coffee Shop", 45000, "expense", "dining"],
    [demoDate(0, 7, now), "Demo Restaurant", 118000, "expense", "dining"],
    [demoDate(0, 4, now), "Demo Streaming", 65000, "expense", "subscriptions"],
    [demoDate(0, 4, now), "Demo Music", 49000, "expense", "subscriptions"],
    [demoDate(0, 6, now), "Demo Fuel", 200000, "expense", "transport"],
    [demoDate(0, 8, now), "Demo Ride", 38000, "expense", "transport"],
    [demoDate(0, 1, now), "Demo Rent", 2500000, "expense", "housing"],
    [demoDate(0, 10, now), "Demo Internet", 299000, "expense", "utilities"],
    [demoDate(0, 9, now), "Demo Online Store", 179000, "expense", "shopping"],
    [demoDate(1, 2, now), "Demo Grocery Store", 301000, "expense", "groceries"],
    [demoDate(1, 4, now), "Demo Streaming", 65000, "expense", "subscriptions"],
    [demoDate(1, 4, now), "Demo Music", 49000, "expense", "subscriptions"],
    [demoDate(1, 1, now), "Demo Rent", 2500000, "expense", "housing"],
    [demoDate(2, 4, now), "Demo Streaming", 65000, "expense", "subscriptions"],
    [demoDate(2, 1, now), "Demo Rent", 2500000, "expense", "housing"],
  ];
  const transactions = rows.map(([date, merchant, amount, kind, category]) => ({
    id: crypto.randomUUID(),
    date,
    merchant,
    rawDescription: merchant,
    amount,
    kind,
    category,
    currencyCode: "IDR",
    source: "Demo Data",
    syncStatus: "Imported",
    accountName: "Demo Account",
    notes: "",
    fingerprint: fingerprint(date, amount, merchant, "Demo Account"),
    isRecurring: false,
    createdAt: new Date().toISOString(),
  }));
  const accounts = [
    { id: crypto.randomUUID(), name: "Demo Account", institution: "Demo", type: "checking", balance: 12450000, currencyCode: "IDR", isDemo: true, last4: "", creditLimit: 0, dueDay: 0 },
    { id: crypto.randomUUID(), name: "Demo Card A •••• 1234", institution: "Demo", type: "card", balance: 0, currencyCode: "IDR", isDemo: true, last4: "1234", creditLimit: 0, dueDay: 0 },
    { id: crypto.randomUUID(), name: "Demo Card B •••• 5678", institution: "Demo", type: "card", balance: 0, currencyCode: "IDR", isDemo: true, last4: "5678", creditLimit: 0, dueDay: 0 },
    { id: crypto.randomUUID(), name: "Demo Card C •••• 9012", institution: "Demo", type: "card", balance: 0, currencyCode: "IDR", isDemo: true, last4: "9012", creditLimit: 0, dueDay: 0 },
  ];
  const monthStart = isoDay(startOfMonth(now));
  const budgets = [
    { id: crypto.randomUUID(), category: "groceries", monthlyLimit: 1500000, monthStart, isDemo: true, createdAt: new Date().toISOString() },
    { id: crypto.randomUUID(), category: "dining", monthlyLimit: 800000, monthStart, isDemo: true, createdAt: new Date().toISOString() },
  ];
  const next = new Date(now);
  next.setMonth(next.getMonth() + 1);
  const subscriptions = [
    { id: crypto.randomUUID(), merchant: "Demo Streaming", amount: 65000, interval: "monthly", nextDate: isoDay(next), category: "subscriptions", isActive: true, isDemo: true, createdAt: new Date().toISOString() },
    { id: crypto.randomUUID(), merchant: "Demo Music", amount: 49000, interval: "monthly", nextDate: isoDay(next), category: "subscriptions", isActive: true, isDemo: true, createdAt: new Date().toISOString() },
  ];
  return { transactions, accounts, budgets, subscriptions };
}

/** Minimal ZIP reader for .xlsx (stored + deflate). */
async function inflateRaw(bytes) {
  if (typeof DecompressionStream === "undefined") throw new Error("deflate");
  const ds = new DecompressionStream("deflate-raw");
  const stream = new Blob([bytes]).stream().pipeThrough(ds);
  const buf = await new Response(stream).arrayBuffer();
  return new Uint8Array(buf);
}

function u16(view, i) {
  return view[i] | (view[i + 1] << 8);
}
function u32(view, i) {
  return (view[i] | (view[i + 1] << 8) | (view[i + 2] << 16) | (view[i + 3] << 24)) >>> 0;
}

export async function importXLSX(arrayBuffer) {
  const data = new Uint8Array(arrayBuffer);
  if (data.length < 4 || data[0] !== 0x50 || data[1] !== 0x4b) {
    return { rows: [], errors: ["Not a valid .xlsx (ZIP) file."] };
  }
  const entries = [];
  for (let i = 0; i + 46 <= data.length; i++) {
    if (data[i] === 0x50 && data[i + 1] === 0x4b && data[i + 2] === 0x01 && data[i + 3] === 0x02) {
      const method = u16(data, i + 10);
      const compSize = u32(data, i + 20);
      const nameLen = u16(data, i + 28);
      const extraLen = u16(data, i + 30);
      const commentLen = u16(data, i + 32);
      const offset = u32(data, i + 42);
      const name = new TextDecoder().decode(data.slice(i + 46, i + 46 + nameLen));
      entries.push({ name, method, compSize, offset });
      i = i + 46 + nameLen + extraLen + commentLen - 1;
    }
  }
  async function read(name) {
    const e = entries.find((x) => x.name === name);
    if (!e) throw new Error("missing " + name);
    const nameLen = u16(data, e.offset + 26);
    const extraLen = u16(data, e.offset + 28);
    const start = e.offset + 30 + nameLen + extraLen;
    const payload = data.slice(start, start + e.compSize);
    if (e.method === 0) return payload;
    if (e.method === 8) return inflateRaw(payload);
    throw new Error("compression");
  }
  try {
    const sharedXml = new TextDecoder().decode(await read("xl/sharedStrings.xml"));
    const sheetXml = new TextDecoder().decode(await read("xl/worksheets/sheet1.xml"));
    const strings = [...sharedXml.matchAll(/<si\b[^>]*>([\s\S]*?)<\/si>/g)].map((m) =>
      [...m[1].matchAll(/<t\b[^>]*>([\s\S]*?)<\/t>/g)].map((t) => decodeXml(t[1])).join("")
    );
    const rows = [];
    for (const rowMatch of sheetXml.matchAll(/<row\b[^>]*>([\s\S]*?)<\/row>/g)) {
      const cells = [];
      for (const c of rowMatch[1].matchAll(/<c\b([^>]*)>([\s\S]*?)<\/c>/g)) {
        const attrs = c[1];
        const inner = c[2];
        const v = (inner.match(/<v\b[^>]*>([\s\S]*?)<\/v>/) || [])[1] || "";
        if (/\bt="s"/.test(attrs)) cells.push(strings[Number(v)] || "");
        else cells.push(decodeXml(v));
      }
      rows.push(cells);
    }
    if (!rows.length) return { rows: [], errors: ["No rows found in first sheet."] };
    const csv = rows.map((r) => r.map((c) => `"${String(c).replace(/"/g, '""')}"`).join(",")).join("\n");
    return importCSV(csv);
  } catch (err) {
    return { rows: [], errors: ["Could not read this workbook. Export the statement as CSV instead."] };
  }
}

function decodeXml(s) {
  return String(s)
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&quot;/g, '"')
    .replace(/&apos;/g, "'")
    .replace(/&amp;/g, "&");
}

export function importPDFText(text) {
  const pattern =
    /(\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}|\d{4}-\d{2}-\d{2}|\d{1,2}\s+[A-Za-z]{3,9}\s+\d{4})\s+(.+?)\s+(\(?(?:Rp|IDR|\$)?\s*-?[\d.,]+\)?(?:\s*(?:DB|DR|CR))?)\s*$/i;
  const rows = [];
  const errors = [];
  for (const line of String(text || "").split(/\r?\n/)) {
    const m = line.match(pattern);
    if (!m) continue;
    const date = parseDate(m[1]);
    const signed = parseAmount(m[3]);
    const desc = m[2].trim();
    if (!date || signed == null || !desc || signed === 0) continue;
    rows.push({
      date,
      merchant: normalizeMerchant(desc),
      rawDescription: desc,
      amount: Math.abs(signed),
      kind: signed < 0 ? "expense" : "income",
    });
  }
  if (!rows.length) errors.push("No transaction lines recognised. PDF layout varies by bank — CSV export from your bank is the most reliable format.");
  return { rows, errors };
}
