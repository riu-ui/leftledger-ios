import {
  CATEGORY_IDS, applyImport, answerLocally, asDate, buildDemoData, categorize, csvExport,
  detectRecurring, fingerprint, forecast, importCSV, importPDFText, importXLSX, insights,
  isoDay, monthlyCost, monthlyReport, normalizeKey, recordCorrection, startOfMonth,
} from "./engine.js";
import { clearAll, loadAll, loadSettings, put, putMany, remove, saveSettings } from "./db.js";
import { translate } from "./i18n.js";

const state = {
  tab: "home",
  more: null,
  lang: "en",
  onboarded: false,
  splash: true,
  search: "",
  filter: null,
  monthOffset: 0,
  cardIndex: 0,
  flipped: {},
  sheet: null,
  message: "",
  chat: [],
  ask: "",
  importMsg: "",
  data: { transactions: [], accounts: [], budgets: [], subscriptions: [], rules: [] },
};

const $app = document.getElementById("app");

function t(key, vars) { return translate(state.lang, key, vars); }
function money(n, code = "IDR") {
  const v = Number(n) || 0;
  try {
    return new Intl.NumberFormat("id-ID", {
      style: "currency", currency: code, maximumFractionDigits: code === "IDR" ? 0 : 2,
    }).format(v);
  } catch {
    return `${code} ${Math.round(v)}`;
  }
}
function esc(s) {
  return String(s ?? "").replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
}
function monthLabel(d) {
  return asDate(d).toLocaleDateString(state.lang === "id" ? "id-ID" : "en-US", { month: "long", year: "numeric" });
}
function shortDate(d) {
  return asDate(d).toLocaleDateString(state.lang === "id" ? "id-ID" : "en-US", { day: "numeric", month: "short", year: "numeric" });
}
function sameMonth(date, ref) {
  const a = asDate(date), b = asDate(ref);
  return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth();
}
function nowMonth() {
  const d = new Date();
  d.setMonth(d.getMonth() + state.monthOffset);
  return d;
}
function initials(name) {
  const letters = String(name).split(/\s+/).slice(0, 2).map((w) => w[0] || "").join("");
  return (letters || "?").toUpperCase();
}
function txDate(tx) { return asDate(tx.date); }

async function refresh() {
  state.data = await loadAll();
  state.data.transactions.sort((a, b) => String(b.date).localeCompare(String(a.date)));
  state.data.accounts.sort(compareAccounts);
  render();
}

function persistSettings() {
  saveSettings({ lang: state.lang, onboarded: state.onboarded });
}

function demoLoaded() {
  const d = state.data;
  return d.transactions.some((x) => x.source === "Demo Data") || d.accounts.some((a) => a.isDemo) || d.budgets.some((b) => b.isDemo) || d.subscriptions.some((s) => s.isDemo);
}

function balance() { return state.data.accounts.reduce((s, a) => s + (Number(a.balance) || 0), 0); }
function monthTx(month = new Date()) { return state.data.transactions.filter((tx) => sameMonth(tx.date, month)); }
function monthIncome(month = new Date()) { return monthTx(month).filter((t) => t.kind === "income").reduce((s, t) => s + t.amount, 0); }
function monthSpent(month = new Date()) { return monthTx(month).filter((t) => t.kind === "expense").reduce((s, t) => s + t.amount, 0); }

function currentBudgets() {
  return state.data.budgets.filter((b) => sameMonth(b.monthStart, new Date()));
}

function spentFor(category, month = new Date()) {
  return monthTx(month).filter((t) => t.kind === "expense" && t.category === category).reduce((s, t) => s + t.amount, 0);
}

function download(name, text, type) {
  const blob = new Blob([text], { type });
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url; a.download = name; a.click();
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

function txRow(tx) {
  const sign = tx.kind === "income" ? "+" : "−";
  const note = tx.category === "uncategorized" ? t("needsReview") : tx.source === "Demo Data" ? t("demoBadge") : tx.source;
  return `<div class="tx" data-tx="${esc(tx.id)}">
    <div class="avatar">${esc(initials(tx.merchant))}</div>
    <div class="meta">
      <div class="name">${esc(tx.merchant)}</div>
      <div class="sub"><span class="chip">${esc(t("cat_" + tx.category))}</span><span>${esc(note)}</span></div>
    </div>
    <div class="amt ${tx.kind === "income" ? "in" : "out"}">${sign}${esc(money(tx.amount, tx.currencyCode))}</div>
  </div>`;
}

function calendarHtml(month) {
  const m = asDate(month);
  const start = startOfMonth(m);
  const days = new Date(m.getFullYear(), m.getMonth() + 1, 0).getDate();
  const offset = start.getDay();
  const spend = {};
  for (const tx of state.data.transactions) {
    if (tx.kind === "expense" && sameMonth(tx.date, m)) {
      const day = asDate(tx.date).getDate();
      spend[day] = (spend[day] || 0) + tx.amount;
    }
  }
  const max = Math.max(0, ...Object.values(spend));
  const heaviest = Object.entries(spend).sort((a, b) => b[1] - a[1])[0];
  const today = new Date();
  let cells = "";
  for (let i = 0; i < offset; i++) cells += `<div></div>`;
  for (let d = 1; d <= days; d++) {
    const amt = spend[d] || 0;
    const intensity = max > 0 ? amt / max : 0;
    const isToday = today.getFullYear() === m.getFullYear() && today.getMonth() === m.getMonth() && today.getDate() === d;
    const bg = amt > 0 ? `background: rgba(255,106,43,${0.18 + intensity * 0.72})` : "";
    cells += `<div class="d ${isToday ? "today" : ""} ${intensity > 0.55 ? "hot" : ""}" style="${bg}">${d}</div>`;
  }
  return `<div class="glass">
    <div class="list-row"><div class="section" style="margin:0">${esc(t("calendar"))}</div>
      ${heaviest ? `<div class="note">${esc(t("heaviest", { day: heaviest[0], amount: money(heaviest[1]) }))}</div>` : ""}</div>
    <div class="cal">${cells}</div>
    <div class="note" style="margin-top:8px">${esc(t("less"))} · ${esc(t("moreHeat"))} · ${esc(monthLabel(m))}</div>
  </div>`;
}

function compareAccounts(a, b) {
  const rank = (account) => (account.type === "checking" ? 0 : account.type === "cash" ? 1 : 2);
  return rank(a) - rank(b) || String(a.name).localeCompare(String(b.name));
}

function accountSpendKey(accountName) {
  return accountName === "Demo" ? "Demo Account" : accountName;
}

function cardsHtml() {
  const accounts = state.data.accounts;
  if (!accounts.length) {
    return `<div class="glass"><strong>${esc(t("noCards"))}</strong><p class="muted">${esc(t("noCardsBody"))}</p></div>`;
  }
  const spentBy = {};
  for (const tx of monthTx().filter((x) => x.kind === "expense")) {
    const key = accountSpendKey(tx.accountName);
    spentBy[key] = (spentBy[key] || 0) + tx.amount;
  }
  const cards = accounts.map((a, i) => {
    const last4 = (a.last4 && a.last4.length === 4) ? a.last4 : ((a.name.match(/\d/g) || []).slice(-4).join("") || "••••");
    const spent = spentBy[a.name] || 0;
    const flipped = !!state.flipped[a.id];
    const credit = a.type === "credit" && a.creditLimit > 0;
    const main = credit ? Math.max(a.creditLimit - spent, 0) : a.balance;
    if (flipped) {
      return `<div class="cardvis v${i % 3}" data-flip="${esc(a.id)}">
        <div class="list-row"><strong>${esc(a.name)}</strong><span style="color:var(--orange)">•••• ${esc(last4)}</span></div>
        <div style="height:34px;background:rgba(0,0,0,.55);margin:10px 0"></div>
        <div class="list-row"><span>${esc(t("spentMonth"))}<br><strong>${esc(money(spent))}</strong></span>
          <span>${esc(credit ? t("limitLeft") : t("balance"))}<br><strong>${esc(money(main))}</strong></span>
          ${a.dueDay ? `<span>${esc(t("dueDay"))}<br><strong>${a.dueDay}</strong></span>` : ""}</div>
        <div class="note">${esc(t("flipBack"))}</div>
      </div>`;
    }
    return `<div class="cardvis v${i % 3}" data-flip="${esc(a.id)}">
      <div class="list-row"><div><strong>${esc(a.institution || a.name)}</strong><div class="chip">${esc(a.type)}</div></div><span>◉</span></div>
      <div class="list-row" style="justify-content:flex-start;gap:12px"><div class="chipgold"></div><div class="cardnum">•••• •••• •••• ${esc(last4)}</div></div>
      <div class="list-row"><div><div class="note">${esc(credit ? t("limitLeft") : t("balance"))}</div><strong>${esc(money(main, a.currencyCode))}</strong></div>
        <div style="text-align:right"><div class="note">${esc(t("spentMonth"))}</div><strong>${esc(money(spent))}</strong></div></div>
    </div>`;
  }).join("");
  return `<div class="carousel">${cards}</div><div class="note">${esc(t("swipeHint"))}</div>`;
}

function homeScreen() {
  const bal = balance();
  const budgets = currentBudgets();
  const budgetLimit = budgets.reduce((s, b) => s + b.monthlyLimit, 0);
  const cats = new Set(budgets.map((b) => b.category));
  const budgetSpent = monthTx().filter((t) => t.kind === "expense" && cats.has(t.category)).reduce((s, t) => s + t.amount, 0);
  const left = budgetLimit > 0 ? Math.max(budgetLimit - budgetSpent, 0) : Math.max(bal, 0);
  const daysInMonth = new Date(new Date().getFullYear(), new Date().getMonth() + 1, 0).getDate();
  const daysLeft = Math.max(daysInMonth - new Date().getDate() + 1, 1);
  const f = forecast(state.data.transactions, bal);
  const safe = budgetLimit > 0 ? left / daysLeft : f.dailySafeSpend;
  const progress = budgetLimit > 0 ? budgetSpent / budgetLimit : 0;
  const dayFrac = new Date().getDate() / daysInMonth;
  const pace = budgetLimit > 0 ? (progress <= dayFrac ? t("onPace") : t("fasterPace")) : t("setBudgetPace");
  const income = monthIncome();
  const spent = monthSpent();
  const top = [...monthTx().filter((x) => x.kind === "expense").reduce((m, tx) => m.set(tx.category, (m.get(tx.category) || 0) + tx.amount), new Map()).entries()].sort((a, b) => b[1] - a[1])[0];
  const series = [];
  for (let i = 5; i >= 0; i--) {
    const d = new Date(); d.setMonth(d.getMonth() - i);
    series.push({ label: d.toLocaleDateString(state.lang === "id" ? "id-ID" : "en-US", { month: "short" }), spent: monthSpent(d) });
  }
  const maxS = Math.max(1, ...series.map((s) => s.spent));
  const recent = state.data.transactions.slice(0, 5);
  const upcoming = state.data.subscriptions.filter((s) => s.isActive).sort((a, b) => String(a.nextDate).localeCompare(String(b.nextDate)));
  const circ = 2 * Math.PI * 32;
  const dash = circ * Math.min(Math.max(progress, 0.02), 1);
  return `
    <div class="header-line">
      <div class="month">${esc(monthLabel(new Date()).toUpperCase())}</div>
      <div class="pill">🔒 ${esc(t("local"))}</div>
    </div>
    <div class="glass hero">
      <span class="hero-orb" aria-hidden="true"></span>
      <span class="hero-ring" aria-hidden="true"></span>
      <div class="hero-row">
        <div>
          <div class="kicker">${esc(budgetLimit > 0 ? t("leftToSpend") : t("totalBalance"))}</div>
          <div class="big">${esc(money(left))}</div>
          <div class="safe">${esc(daysLeft === 1 ? t("oneDayLeft") : t("safePerDay", { amount: money(safe), days: daysLeft }))}</div>
        </div>
        ${budgetLimit > 0 ? `<div class="ring"><svg width="84" height="84"><circle cx="42" cy="42" r="32" stroke="rgba(255,106,43,.14)" stroke-width="9" fill="none"/><circle cx="42" cy="42" r="32" stroke="#ff6a2b" stroke-width="9" fill="none" stroke-linecap="round" stroke-dasharray="${dash} ${circ}"/></svg><div class="lbl">${Math.round(Math.min(progress, 1) * 100)}%<small>${esc(t("used"))}</small></div></div>` : ""}
      </div>
      <p class="note">${esc(pace)}</p>
      ${budgetLimit === 0 ? `<button class="btn" data-go="budgets">${esc(t("setFirstBudget"))}</button>` : ""}
    </div>
    <div class="actions">
      <button class="hot" data-sheet="unavailable-scan"><span class="ico">▣</span>${esc(t("scan"))}</button>
      <button data-sheet="import"><span class="ico">⇩</span>${esc(t("import"))}</button>
      <button data-sheet="unavailable-auto"><span class="ico">⚡</span>${esc(t("automate"))}</button>
      <button data-go="activity"><span class="ico">☰</span>${esc(t("activity"))}</button>
    </div>
    <div class="section">${esc(t("yourCards"))}</div>
    ${cardsHtml()}
    ${calendarHtml(new Date())}
    <div class="stats">
      <div class="glass stat"><div class="lbl">${esc(t("income"))}</div><div class="val income">+${esc(money(income))}</div><div class="det">${esc(t("thisMonth"))}</div></div>
      <div class="glass stat"><div class="lbl">${esc(t("expenses"))}</div><div class="val expense">−${esc(money(spent))}</div><div class="det">${esc(t("thisMonth"))}</div></div>
      <div class="glass stat"><div class="lbl">${esc(t("net"))}</div><div class="val accent">${esc(money(income - spent))}</div><div class="det">${esc(income >= spent ? t("positiveCash") : t("spendAbove"))}</div></div>
      <div class="glass stat"><div class="lbl">${esc(t("topCategory"))}</div><div class="val">${top ? esc(money(top[1])) : "—"}</div><div class="det">${top ? esc(t("cat_" + top[0])) : esc(t("noSpending"))}</div></div>
    </div>
    <div class="glass">
      <div class="section">${esc(t("forecast"))}</div>
      <div class="stats">
        <div class="stat"><div class="lbl">${esc(t("projected"))}</div><div class="val">${esc(money(f.projectedMonthEndBalance))}</div></div>
        <div class="stat"><div class="lbl">${esc(t("runway"))}</div><div class="val">${f.runwayMonths >= 99 ? "—" : f.runwayMonths.toFixed(1) + " mo"}</div></div>
      </div>
      <p class="note">${esc(t("forecastHint"))}</p>
    </div>
    <div class="glass">
      <div class="list-row"><div class="section" style="margin:0">${esc(t("last6"))}</div><div class="note">${esc(money(spent))}</div></div>
      <div class="bars">${series.map((s) => `<div class="col"><div class="bar" style="height:${Math.max(4, (s.spent / maxS) * 110)}px"></div><div class="m">${esc(s.label)}</div></div>`).join("")}</div>
    </div>
    <div class="glass">
      <div class="list-row"><div class="section" style="margin:0">${esc(t("recent"))}</div><button class="icon-btn" data-go="activity" style="width:auto;padding:0 8px;font-size:12px">${esc(t("seeAll"))}</button></div>
      ${recent.length ? recent.map(txRow).join("") : `<p><strong>${esc(t("emptyStory"))}</strong></p><p class="muted">${esc(t("emptyStoryBody"))}</p><button class="btn" data-sheet="import">${esc(t("importStatement"))}</button>`}
    </div>
    ${upcoming.length ? `<div class="glass"><div class="list-row"><div class="section" style="margin:0">${esc(t("comingUp"))}</div><div class="note">${esc(t("perMonth", { amount: money(upcoming.reduce((s, x) => s + monthlyCost(x), 0)) }))}</div></div>
      ${upcoming.slice(0, 3).map((s) => `<div class="list-row"><div><strong>${esc(s.merchant)}</strong><div class="note">${esc(t("nextOn", { date: shortDate(s.nextDate), interval: s.interval }))}</div></div><strong>${esc(money(s.amount))}</strong></div>`).join("")}</div>` : ""}
  `;
}

function activityScreen() {
  const q = state.search.trim().toLowerCase();
  const filtered = state.data.transactions.filter((tx) => {
    if (state.filter && tx.category !== state.filter) return false;
    if (!q) return true;
    return tx.merchant.toLowerCase().includes(q) || tx.rawDescription.toLowerCase().includes(q);
  });
  const groups = [];
  const map = new Map();
  for (const tx of filtered) {
    const day = tx.date;
    if (!map.has(day)) { map.set(day, []); groups.push(day); }
    map.get(day).push(tx);
  }
  const today = isoDay(new Date());
  const y = new Date(); y.setDate(y.getDate() - 1);
  const yesterday = isoDay(y);
  const chips = [`<button class="${!state.filter ? "on" : ""}" data-filter="">${esc(t("all"))}</button>`]
    .concat(CATEGORY_IDS.map((id) => `<button class="${state.filter === id ? "on" : ""}" data-filter="${id}">${esc(t("cat_" + id))}</button>`)).join("");
  let body;
  if (!filtered.length) {
    body = `<div class="empty"><div style="font-size:32px;color:var(--orange)">▣</div><h3>${esc(state.data.transactions.length ? t("noMatch") : t("noTx"))}</h3>
      <p class="muted">${esc(state.data.transactions.length ? t("noMatchBody") : t("noTxBody"))}</p>
      ${state.data.transactions.length ? "" : `<button class="btn" data-sheet="import">${esc(t("importStatement"))}</button>`}</div>`;
  } else {
    body = groups.map((day) => {
      const items = map.get(day);
      const total = items.reduce((s, tx) => s + (tx.kind === "income" ? tx.amount : -tx.amount), 0);
      const label = day === today ? t("today") : day === yesterday ? t("yesterday") : shortDate(day);
      return `<div class="dayhead"><span>${esc(label)}</span><span>${esc(money(total))}</span></div>${items.map(txRow).join("")}`;
    }).join("");
  }
  return `<input class="search" id="search" placeholder="${esc(t("search"))}" value="${esc(state.search)}">
    <div class="chips">${chips}</div>
    <div class="row-btns equal" style="margin-bottom:10px"><button class="btn" data-sheet="import">${esc(t("import"))}</button><button class="btn ghost" data-sheet="add-tx">${esc(t("addTx"))}</button></div>
    ${body}`;
}

function analyticsScreen() {
  const month = nowMonth();
  const income = monthIncome(month);
  const expenses = monthSpent(month);
  const net = income - expenses;
  const byCat = [...monthTx(month).filter((x) => x.kind === "expense").reduce((m, tx) => m.set(tx.category, (m.get(tx.category) || 0) + tx.amount), new Map()).entries()].sort((a, b) => b[1] - a[1]);
  const palette = ["#ff6a2b", "#ff8a3d", "#b8a894", "#a79e92", "#6e675e", "#d9531c"];
  let acc = 0;
  const total = Math.max(expenses, 1);
  const stops = byCat.map(([, amt], i) => {
    const start = acc / total * 360;
    acc += amt;
    const end = acc / total * 360;
    return `${palette[i % palette.length]} ${start}deg ${end}deg`;
  }).join(", ");
  const daily = {};
  for (const tx of monthTx(month).filter((x) => x.kind === "expense")) {
    const d = asDate(tx.date).getDate();
    daily[d] = (daily[d] || 0) + tx.amount;
  }
  const days = Object.keys(daily).map(Number).sort((a, b) => a - b);
  const maxD = Math.max(1, ...days.map((d) => daily[d]));
  return `
    <div class="list-row">
      <button class="icon-btn" data-month="-1">‹</button>
      <strong>${esc(monthLabel(month))}</strong>
      <button class="icon-btn" data-month="1" ${state.monthOffset >= 0 ? "disabled" : ""}>›</button>
    </div>
    <div class="stats">
      <div class="glass stat"><div class="lbl">${esc(t("income"))}</div><div class="val income">${esc(money(income))}</div></div>
      <div class="glass stat"><div class="lbl">${esc(t("expenses"))}</div><div class="val expense">${esc(money(expenses))}</div></div>
    </div>
    <div class="glass stat"><div class="lbl">${esc(t("net"))}</div><div class="val ${net >= 0 ? "accent" : "expense"}">${esc(money(net))}</div></div>
    ${calendarHtml(month)}
    ${byCat.length ? `<div class="glass"><div class="section">${esc(t("byCategory"))}</div>
      <div class="donut-row">
        <div class="donut" style="background:conic-gradient(${stops || "#333 0 360deg"})"></div>
        <div class="legend">${byCat.map(([cat, amt], i) => `<div class="legend-row"><i style="background:${palette[i % palette.length]}"></i><span>${esc(t("cat_" + cat))}</span><strong>${Math.round(amt / total * 100)}%</strong></div>`).join("")}</div>
      </div>
      ${byCat.map(([cat, amt], i) => `<div class="cat-line"><div class="list-row"><span>${esc(t("cat_" + cat))}</span><strong>${esc(money(amt))}</strong></div><div class="progress"><span style="width:${Math.min(amt / total, 1) * 100}%;background:${palette[i % palette.length]}"></span></div></div>`).join("")}
    </div>
    <div class="glass"><div class="section">${esc(t("dailySpend"))}</div>
      <div class="bars">${days.map((d) => `<div class="col"><div class="bar" style="height:${Math.max(4, daily[d] / maxD * 110)}px"></div><div class="m">${d}</div></div>`).join("")}</div>
    </div>` : `<div class="glass muted">${esc(t("noSpendMonth", { month: monthLabel(month) }))}</div>`}
    <button class="btn ghost" data-sheet="report">${esc(t("monthlyReport", { month: monthLabel(month) }))}</button>
  `;
}

function budgetsScreen() {
  const dayFrac = new Date().getDate() / new Date(new Date().getFullYear(), new Date().getMonth() + 1, 0).getDate();
  const cards = state.data.budgets.map((b) => {
    const spent = spentFor(b.category);
    const pct = b.monthlyLimit > 0 ? spent / b.monthlyLimit : 0;
    const paceOK = pct <= dayFrac;
    const label = pct >= 1 ? t("overBudget") : paceOK ? t("onPace") : t("tooFast");
    return `<div class="glass">
      <div class="list-row"><strong>${esc(t("cat_" + b.category))}</strong><span class="muted">${esc(money(spent))} / ${esc(money(b.monthlyLimit))}</span></div>
      <div class="progress ${pct >= 1 ? "bad" : pct >= 0.8 ? "warn" : ""}"><span style="width:${Math.min(pct, 1) * 100}%"></span></div>
      <div class="list-row"><span class="chip">${esc(label)}</span><span class="note">${esc(t("usedLeft", { pct: Math.round(pct * 100), left: money(Math.max(b.monthlyLimit - spent, 0)) }))}</span>
        <button class="icon-btn" data-del-budget="${esc(b.id)}" style="width:auto;padding:0 8px;font-size:12px">${esc(t("delete"))}</button></div>
    </div>`;
  }).join("");
  return `${state.data.budgets.length ? cards : `<div class="glass"><strong>${esc(t("noBudgets"))}</strong><p class="muted">${esc(t("noBudgetsBody"))}</p></div>`}
    <button class="btn" data-sheet="add-budget">${esc(t("addBudget"))}</button>`;
}

function moreScreen() {
  if (state.more === "subs") return subsScreen();
  if (state.more === "insights") return insightsScreen();
  if (state.more === "cards") return cardsScreen();
  if (state.more === "settings") return settingsScreen();
  return `<div class="more-grid">
    <button data-more="subs">${esc(t("subscriptions"))}</button>
    <button data-more="insights">${esc(t("insights"))}</button>
    <button data-more="cards">${esc(t("cards"))}</button>
    <button data-more="settings">${esc(t("settings"))}</button>
  </div>
  <p class="note" style="margin-top:16px">${esc(t("installHint"))}</p>
  <p class="note">${esc(t("offlineReady"))}</p>`;
}

function subsScreen() {
  const detected = detectRecurring(state.data.transactions);
  const known = new Set(state.data.subscriptions.map((s) => normalizeKey(s.merchant)));
  const candidates = detected.filter((c) => !known.has(normalizeKey(c.merchant)));
  const active = state.data.subscriptions.filter((s) => s.isActive);
  const monthly = active.reduce((s, x) => s + monthlyCost(x), 0);
  return `<div class="glass"><div class="muted">${esc(t("recurring"))}</div><div class="hero-total">${esc(money(monthly))}</div>
      <div class="note">${esc(t("perMonthYear", { year: money(monthly * 12), n: active.length }))}</div></div>
    ${candidates.length ? `<div class="glass"><div class="section">${esc(t("detected"))}</div><p class="note">${esc(t("detectedHint"))}</p>
      ${candidates.map((c, i) => `<div class="list-row"><div><strong>${esc(c.merchant)}</strong><div class="note">${esc(t("charges", { n: c.occurrences, interval: c.interval, date: shortDate(c.nextExpected) }))}</div></div>
        <div><div>${esc(money(c.amount))}</div><button class="btn" style="padding:8px 10px;font-size:12px;margin-top:6px" data-track="${i}">${esc(t("track"))}</button></div></div>`).join("")}</div>` : ""}
    <div class="glass"><div class="section">${esc(t("activeSubs"))}</div>
      ${active.length ? active.map((s) => `<div class="list-row"><div><strong>${esc(s.merchant)}</strong><div class="note">${esc(shortDate(s.nextDate))} · ${esc(t("cat_" + s.category))}</div></div>
        <div>${esc(money(s.amount))} / ${esc(s.interval)} <button class="icon-btn" data-cancel-sub="${esc(s.id)}" style="width:auto;font-size:12px;padding:0 6px">${esc(t("cancel"))}</button></div></div>`).join("") : `<p class="muted">${esc(t("noSubs"))}</p>`}
    </div>
    <button class="btn" data-sheet="add-sub">${esc(t("addSub"))}</button>`;
}

function insightsScreen() {
  const list = insights(state.data.transactions, state.data.subscriptions, t, money);
  const prompts = [t("qSpend"), t("qSubs"), t("qBudgets"), t("qSave")];
  return `<div class="glass note">${esc(t("localInsights"))}</div>
    ${state.chat.length ? `<div class="chat">${state.chat.map((m) => `<div class="bubble ${m.me ? "me" : "bot"}">${esc(m.text)}${m.me ? "" : `<div class="note">${esc(t("answeredLocal"))}</div>`}</div>`).join("")}</div>`
      : `<div class="glass"><div class="section">${esc(t("insightsFrom"))}</div>${list.map((ins) => `<div class="insight ${ins.tone === "warning" ? "warning" : ""}"><strong>${esc(ins.title)}</strong><div class="muted">${esc(ins.body)}</div></div>`).join("")}</div>
        <div class="note">${esc(t("tryAsking"))}</div>${prompts.map((q) => `<button class="btn ghost" data-ask="${esc(q)}" style="margin-top:6px;text-align:left">${esc(q)}</button>`).join("")}`}
    <div class="askbar"><input class="search" id="ask" placeholder="${esc(t("askPlaceholder"))}" value="${esc(state.ask)}"><button class="icon-btn" data-send="1">↑</button></div>`;
}

function cardsScreen() {
  return `<div class="list-row"><div class="section" style="margin:0">${esc(t("cardsTitle"))}</div><button class="btn compact" data-sheet="add-card">${esc(t("addCard"))}</button></div>
    ${cardsHtml()}
    ${state.data.accounts.map((a) => `<div class="glass list-row"><div><strong>${esc(a.name)}</strong><div class="note">${esc(a.institution)}${a.last4 ? " •••• " + esc(a.last4) : ""}</div></div>
      <button class="icon-btn" data-edit-card="${esc(a.id)}" style="width:auto;padding:0 8px;font-size:12px">${esc(t("edit"))}</button></div>`).join("")}`;
}

function settingsScreen() {
  return `<div class="glass"><div class="section">${esc(t("privacy"))}</div><p class="muted">${esc(t("privacyBody"))}</p>
      <p class="note">${esc(t("installHint"))}</p></div>
    <div class="glass"><div class="section">${esc(t("language"))}</div>
      <div class="segmented">
        <button class="${state.lang === "en" ? "on" : ""}" data-lang="en">${esc(t("english"))}</button>
        <button class="${state.lang === "id" ? "on" : ""}" data-lang="id">${esc(t("indonesian"))}</button>
      </div>
      <p class="note" style="margin-top:8px">${esc(t("currency"))}: IDR</p></div>
    <div class="glass"><div class="section">${esc(t("webUnavailable"))}</div>
      <p class="note">${esc(t("faceId"))} ${esc(t("shortcuts"))}</p><p class="note">${esc(t("receipt"))} ${esc(t("notifications"))}</p></div>
    <div class="glass">
      <button class="btn" data-demo="load" ${demoLoaded() ? "disabled" : ""}>${esc(demoLoaded() ? t("demoLoaded") : t("loadDemo"))}</button>
      <button class="btn danger" data-demo="clear">${esc(t("deleteDemo"))}</button>
      <button class="btn ghost" data-export="all">${esc(t("exportAll"))}</button>
      <button class="btn danger" data-sheet="delete-all">${esc(t("deleteAll"))}</button>
      ${state.message ? `<p class="okbox">${esc(state.message)}</p>` : ""}
    </div>
    <div class="glass"><div class="section">${esc(t("about"))}</div>
      <div class="list-row"><span>${esc(t("version"))}</span><span>web 1.0</span></div>
      <div class="list-row"><span>${esc(t("storage"))}</span><span>${esc(t("storageVal"))}</span></div>
      <div class="list-row"><span>${esc(t("txCount"))}</span><span>${state.data.transactions.length}</span></div>
      <p class="note">${esc(t("aboutBody"))}</p></div>`;
}

function sheetHtml() {
  const s = state.sheet;
  if (!s) return "";
  if (s.type === "import") {
    return `<div class="sheet" data-close-sheet="1"><div class="panel" data-stop="1">
      <h3>${esc(t("importTitle"))}</h3>
      <p class="muted">${esc(t("importBody"))}</p>
      <p class="note">${esc(t("csvReliable"))}</p>
      <p class="note">${esc(t("xlsxNote"))}</p>
      <p class="note">${esc(t("pdfNote"))}</p>
      <p class="note">${esc(t("dupNote"))}</p>
      ${state.importMsg ? `<div class="okbox">${esc(state.importMsg)}</div>` : ""}
      <input id="file" type="file" accept=".csv,.txt,.xlsx,text/csv,application/vnd.openxmlformats-officedocument.spreadsheetml.sheet" hidden>
      <button class="btn" data-pick="1">${esc(t("chooseFile"))}</button>
      <button class="btn ghost" data-sample="sample-statement.csv">${esc(t("sampleCsv"))}</button>
      <button class="btn ghost" data-sample="indonesian-semicolon.csv">${esc(t("sampleId"))}</button>
      <div class="field" style="margin-top:12px"><label>${esc(t("pdfPaste"))}</label><textarea id="pdftext" rows="4"></textarea></div>
      <button class="btn ghost" data-parse-text="1">${esc(t("parseText"))}</button>
      <button class="btn ghost" data-close-sheet="1">${esc(t("done"))}</button>
    </div></div>`;
  }
  if (s.type === "tx") {
    const tx = state.data.transactions.find((x) => x.id === s.id);
    if (!tx) return "";
    return `<div class="sheet" data-close-sheet="1"><div class="panel" data-stop="1">
      <h3>${esc(t("details"))}</h3>
      <div class="list-row"><span>${esc(t("merchant"))}</span><strong>${esc(tx.merchant)}</strong></div>
      <div class="list-row"><span>${esc(t("description"))}</span><span>${esc(tx.rawDescription)}</span></div>
      <div class="list-row"><span>${esc(t("date"))}</span><span>${esc(shortDate(tx.date))}</span></div>
      <div class="list-row"><span>${esc(t("amount"))}</span><strong>${tx.kind === "income" ? "+" : "−"}${esc(money(tx.amount))}</strong></div>
      <div class="list-row"><span>${esc(t("account"))}</span><span>${esc(tx.accountName)}</span></div>
      <div class="list-row"><span>${esc(t("source"))}</span><span>${esc(tx.source)}</span></div>
      <div class="list-row"><span>${esc(t("sync"))}</span><span>${esc(tx.syncStatus)}</span></div>
      <div class="list-row"><span>${esc(t("fingerprint"))}</span><span class="note">${esc(String(tx.fingerprint).slice(0, 24))}…</span></div>
      <div class="field"><label>${esc(t("categoryLearn"))}</label>
        <select id="cat">${CATEGORY_IDS.map((id) => `<option value="${id}" ${tx.category === id ? "selected" : ""}>${esc(t("cat_" + id))}</option>`).join("")}</select>
        <div class="note">${esc(t("categoryHint", { merchant: tx.merchant }))}</div></div>
      <button class="btn" data-save-tx="${esc(tx.id)}">${esc(t("save"))}</button>
      <button class="btn danger" data-del-tx="${esc(tx.id)}">${esc(t("delete"))}</button>
      <button class="btn ghost" data-close-sheet="1">${esc(t("close"))}</button>
    </div></div>`;
  }
  if (s.type === "add-budget") {
    const opts = CATEGORY_IDS.filter((id) => !["salary", "otherIncome", "transfer", "uncategorized"].includes(id));
    return `<div class="sheet" data-close-sheet="1"><div class="panel" data-stop="1">
      <h3>${esc(t("newBudget"))}</h3>
      <div class="field"><label>${esc(t("cat_groceries").replace(/.*/, t("budgets")))}</label>
        <select id="bcat">${opts.map((id) => `<option value="${id}">${esc(t("cat_" + id))}</option>`).join("")}</select></div>
      <div class="field"><label>${esc(t("monthlyLimit"))}</label><input id="blimit" inputmode="decimal"></div>
      <p class="note">${esc(t("budgetApplies", { month: monthLabel(new Date()) }))}</p>
      <button class="btn" data-save-budget="1">${esc(t("save"))}</button>
      <button class="btn ghost" data-close-sheet="1">${esc(t("cancel"))}</button>
    </div></div>`;
  }
  if (s.type === "add-sub") {
    return `<div class="sheet" data-close-sheet="1"><div class="panel" data-stop="1">
      <h3>${esc(t("newSub"))}</h3>
      <div class="field"><label>${esc(t("merchant"))}</label><input id="smerchant"></div>
      <div class="field"><label>${esc(t("amount"))}</label><input id="samount" inputmode="decimal"></div>
      <div class="field"><label>${esc(t("subscriptions"))}</label><select id="sinterval"><option value="weekly">${esc(t("weekly"))}</option><option value="monthly" selected>${esc(t("monthly"))}</option><option value="yearly">${esc(t("yearly"))}</option></select></div>
      <div class="field"><label>${esc(t("nextCharge"))}</label><input id="snext" type="date" value="${isoDay(new Date())}"></div>
      <button class="btn" data-save-sub="1">${esc(t("save"))}</button>
      <button class="btn ghost" data-close-sheet="1">${esc(t("cancel"))}</button>
    </div></div>`;
  }
  if (s.type === "add-card" || s.type === "edit-card") {
    const a = s.id ? state.data.accounts.find((x) => x.id === s.id) : null;
    return `<div class="sheet" data-close-sheet="1"><div class="panel" data-stop="1">
      <h3>${esc(a ? t("edit") : t("addCard"))}</h3>
      <div class="field"><label>${esc(t("cardName"))}</label><input id="cname" value="${esc(a?.name || "")}"></div>
      <div class="field"><label>${esc(t("institution"))}</label><input id="cinst" value="${esc(a?.institution || "")}"></div>
      <div class="field"><label>${esc(t("type"))}</label><select id="ctype">
        ${["debit", "credit", "checking", "cash"].map((tp) => `<option value="${tp}" ${a?.type === tp ? "selected" : ""}>${esc(t(tp === "checking" ? "checking" : tp))}</option>`).join("")}
      </select></div>
      <div class="field"><label>${esc(t("last4"))}</label><input id="clast4" inputmode="numeric" maxlength="4" value="${esc(a?.last4 || "")}"></div>
      <p class="note">${esc(t("last4Hint"))}</p>
      <div class="field"><label>${esc(t("balance"))}</label><input id="cbal" inputmode="decimal" value="${a && a.type !== "credit" ? a.balance || "" : ""}"></div>
      <div class="field"><label>${esc(t("creditLimit"))}</label><input id="climit" inputmode="decimal" value="${a?.creditLimit || ""}"></div>
      <div class="field"><label>${esc(t("dueDayOpt"))}</label><input id="cdue" inputmode="numeric" value="${a?.dueDay || ""}"></div>
      <button class="btn" data-save-card="${esc(a?.id || "")}">${esc(t("save"))}</button>
      ${a ? `<button class="btn danger" data-del-card="${esc(a.id)}">${esc(t("deleteCard"))}</button>` : ""}
      <button class="btn ghost" data-close-sheet="1">${esc(t("cancel"))}</button>
    </div></div>`;
  }
  if (s.type === "add-tx") {
    return `<div class="sheet" data-close-sheet="1"><div class="panel" data-stop="1">
      <h3>${esc(t("addTx"))}</h3>
      <div class="field"><label>${esc(t("merchant"))}</label><input id="tmerchant"></div>
      <div class="field"><label>${esc(t("amount"))}</label><input id="tamount" inputmode="decimal"></div>
      <div class="field"><label>${esc(t("date"))}</label><input id="tdate" type="date" value="${isoDay(new Date())}"></div>
      <div class="field"><label>${esc(t("kind"))}</label><select id="tkind"><option value="expense">${esc(t("expense"))}</option><option value="income">${esc(t("income"))}</option></select></div>
      <button class="btn" data-save-manual="1">${esc(t("save"))}</button>
      <button class="btn ghost" data-close-sheet="1">${esc(t("cancel"))}</button>
    </div></div>`;
  }
  if (s.type === "report") {
    const month = nowMonth();
    const r = monthlyReport(month, state.data.transactions);
    return `<div class="sheet" data-close-sheet="1"><div class="panel" data-stop="1">
      <h3>${esc(t("report"))} · ${esc(monthLabel(month))}</h3>
      <div class="stats"><div class="glass stat"><div class="lbl">${esc(t("income"))}</div><div class="val income">${esc(money(r.income))}</div></div>
        <div class="glass stat"><div class="lbl">${esc(t("expenses"))}</div><div class="val expense">${esc(money(r.expenses))}</div></div></div>
      <div class="glass stat"><div class="lbl">${esc(t("net"))}</div><div class="val ${r.net >= 0 ? "accent" : "expense"}">${esc(money(r.net))}</div></div>
      <div class="glass"><div class="section">${esc(t("byCatN", { n: r.transactionCount }))}</div>
        ${r.byCategory.map(([c, a]) => `<div class="list-row"><span>${esc(t("cat_" + c))}</span><strong>${esc(money(a))}</strong></div>`).join("")}</div>
      <div class="glass"><div class="section">${esc(t("topMerchants"))}</div>
        ${r.topMerchants.map(([m, a]) => `<div class="list-row"><span>${esc(m)}</span><span>${esc(money(a))}</span></div>`).join("")}</div>
      <button class="btn" data-export="month">${esc(t("exportCsv"))}</button>
      <button class="btn ghost" data-print="1">${esc(t("exportPdf"))}</button>
      <button class="btn ghost" data-close-sheet="1">${esc(t("close"))}</button>
    </div></div>`;
  }
  if (s.type === "unavailable-scan" || s.type === "unavailable-auto") {
    return `<div class="sheet" data-close-sheet="1"><div class="panel" data-stop="1">
      <h3>${esc(t("webUnavailable"))}</h3>
      <p class="muted">${esc(s.type === "unavailable-scan" ? t("unavailableScan") : t("unavailableAuto"))}</p>
      <p class="note">${esc(s.type === "unavailable-scan" ? t("receipt") : t("shortcuts"))}</p>
      <button class="btn" data-sheet="import">${esc(t("importStatement"))}</button>
      <button class="btn ghost" data-close-sheet="1">${esc(t("close"))}</button>
    </div></div>`;
  }
  if (s.type === "delete-all") {
    return `<div class="sheet" data-close-sheet="1"><div class="panel" data-stop="1">
      <h3>${esc(t("deleteAll"))}</h3>
      <p class="muted">${esc(t("deleteAllConfirm"))}</p>
      <button class="btn danger" data-delete-all="1">${esc(t("deleteEverything"))}</button>
      <button class="btn ghost" data-close-sheet="1">${esc(t("cancel"))}</button>
    </div></div>`;
  }
  return "";
}

function titleFor() {
  if (state.tab === "home") return t("appName");
  if (state.tab === "activity") return t("activity");
  if (state.tab === "analytics") return t("analytics");
  if (state.tab === "budgets") return t("budgets");
  if (state.more === "subs") return t("subscriptions");
  if (state.more === "insights") return t("insights");
  if (state.more === "cards") return t("cards");
  if (state.more === "settings") return t("settings");
  return t("more");
}

function screenHtml() {
  if (state.tab === "home") return homeScreen();
  if (state.tab === "activity") return activityScreen();
  if (state.tab === "analytics") return analyticsScreen();
  if (state.tab === "budgets") return budgetsScreen();
  return moreScreen();
}

function render() {
  if (state.splash) {
    $app.innerHTML = `<div class="splash"><img src="icons/icon-512.png" alt="Leftledger"><h1>Leftledger</h1><p>${esc(t("splashSub"))}</p></div>`;
    return;
  }
  if (!state.onboarded) {
    $app.innerHTML = `<div class="onboard">
      <h1>${esc(t("welcome"))}</h1>
      <p class="muted">${esc(t("welcomeBody"))}</p>
      ${[["⇩", "obImport", "obImportBody"], ["📱", "obLocal", "obLocalBody"], ["✦", "obInsights", "obInsightsBody"], ["🔒", "obBank", "obBankBody"], ["⚡", "obNative", "obNativeBody"]]
        .map(([ico, a, b]) => `<div class="ob-item"><div class="ico">${ico}</div><div><strong>${esc(t(a))}</strong><div class="muted">${esc(t(b))}</div></div></div>`).join("")}
      <p class="note">${esc(t("installHint"))}</p>
      <button class="btn" data-onboard="1">${esc(t("getStarted"))}</button>
    </div>`;
    return;
  }
  const nested = state.tab === "more" && state.more;
  $app.innerHTML = `<div class="shell">
    <div class="topbar">
      ${nested ? `<button class="icon-btn back" data-more="" aria-label="${esc(t("more"))}">‹</button>` : `<span class="topbar-slot"></span>`}
      <h2>${esc(titleFor())}</h2>
      <button class="icon-btn" data-sheet="import" aria-label="Import">＋</button>
    </div>
    <div class="screen">${screenHtml()}</div>
    <nav class="tabbar">
      ${[["home", "⌂", "home"], ["activity", "☰", "activity"], ["analytics", "▤", "analytics"], ["budgets", "◉", "budgets"], ["more", "•••", "more"]]
        .map(([id, ico, key]) => `<button class="${state.tab === id ? "active" : ""}" data-tab="${id}"><span class="ico">${ico}</span>${esc(t(key))}</button>`).join("")}
    </nav>
  </div>${sheetHtml()}`;
  const search = document.getElementById("search");
  if (search) search.addEventListener("input", (e) => { state.search = e.target.value; render(); const el = document.getElementById("search"); if (el) { el.focus(); el.selectionStart = el.value.length; } });
  const ask = document.getElementById("ask");
  if (ask) ask.addEventListener("input", (e) => { state.ask = e.target.value; });
}

async function applyParsed(parsed, source) {
  const applied = applyImport(parsed, source, "Primary", state.data.transactions, state.data.rules);
  if (applied.created.length) await putMany("transactions", applied.created);
  let msg = t("importResult", { inserted: applied.inserted, duplicates: applied.duplicates });
  if (applied.needsReview) msg += t("importReview", { n: applied.needsReview });
  if (parsed.errors?.length) msg += "\n" + parsed.errors.slice(0, 3).join("\n");
  state.importMsg = msg;
  await refresh();
}

async function importFile(file) {
  const name = file.name.toLowerCase();
  if (file.size > 25_000_000) { state.importMsg = "File is over 25 MB."; render(); return; }
  if (name.endsWith(".pdf")) {
    state.importMsg = t("pdfNote");
    render();
    return;
  }
  if (name.endsWith(".xlsx")) {
    const parsed = await importXLSX(await file.arrayBuffer());
    await applyParsed(parsed, "XLSX Import");
    return;
  }
  const text = await file.text();
  await applyParsed(importCSV(text), "CSV Import");
}

async function sendAsk(q) {
  const text = (q || state.ask || "").trim();
  if (!text) return;
  state.chat.push({ me: true, text });
  const ans = answerLocally(text, state.data.transactions, state.data.subscriptions, state.data.budgets, t, money);
  state.chat.push({ me: false, text: ans || t("askFallback") });
  state.ask = "";
  render();
}

$app.addEventListener("click", async (e) => {
  const el = e.target.closest("[data-tab],[data-go],[data-sheet],[data-close-sheet],[data-tx],[data-filter],[data-more],[data-month],[data-flip],[data-onboard],[data-lang],[data-demo],[data-export],[data-pick],[data-sample],[data-parse-text],[data-save-tx],[data-del-tx],[data-save-budget],[data-del-budget],[data-track],[data-cancel-sub],[data-save-sub],[data-save-card],[data-edit-card],[data-del-card],[data-save-manual],[data-ask],[data-send],[data-print],[data-delete-all]");
  if (!el) {
    if (e.target.classList.contains("sheet") && e.target.dataset.closeSheet) { state.sheet = null; render(); }
    return;
  }
  if (el.dataset.stop) return;
  if (el.dataset.tab) { state.tab = el.dataset.tab; if (state.tab !== "more") state.more = null; render(); document.querySelector(".screen")?.scrollTo(0, 0); return; }
  if (el.dataset.go) { state.tab = el.dataset.go; render(); document.querySelector(".screen")?.scrollTo(0, 0); return; }
  if (el.dataset.more !== undefined) { state.more = el.dataset.more || null; render(); return; }
  if (el.dataset.sheet) { state.sheet = { type: el.dataset.sheet }; if (el.dataset.sheet === "import") state.importMsg = ""; render(); return; }
  if (el.dataset.closeSheet) { if (e.target.closest("[data-stop]") && !el.classList.contains("btn") && el.dataset.closeSheet && e.target !== el && !el.classList.contains("sheet")) { /* keep */ } state.sheet = null; render(); return; }
  if (el.dataset.tx) { state.sheet = { type: "tx", id: el.dataset.tx }; render(); return; }
  if (el.dataset.filter !== undefined) { state.filter = el.dataset.filter || null; render(); return; }
  if (el.dataset.month) { state.monthOffset = Math.min(0, state.monthOffset + Number(el.dataset.month)); render(); return; }
  if (el.dataset.flip) { state.flipped[el.dataset.flip] = !state.flipped[el.dataset.flip]; render(); return; }
  if (el.dataset.onboard) { state.onboarded = true; persistSettings(); render(); return; }
  if (el.dataset.lang) { state.lang = el.dataset.lang; persistSettings(); render(); return; }
  if (el.dataset.demo === "load") {
    if (state.data.transactions.length) { state.message = t("demoLoaded"); render(); return; }
    const demo = buildDemoData();
    await putMany("transactions", demo.transactions);
    await putMany("accounts", demo.accounts);
    await putMany("budgets", demo.budgets);
    await putMany("subscriptions", demo.subscriptions);
    state.message = t("demoLoadedMsg");
    await refresh();
    return;
  }
  if (el.dataset.demo === "clear") {
    for (const tx of state.data.transactions.filter((x) => x.source === "Demo Data")) await remove("transactions", tx.id);
    for (const a of state.data.accounts.filter((x) => x.isDemo)) await remove("accounts", a.id);
    for (const b of state.data.budgets.filter((x) => x.isDemo)) await remove("budgets", b.id);
    for (const s of state.data.subscriptions.filter((x) => x.isDemo)) await remove("subscriptions", s.id);
    state.message = t("demoDeleted");
    await refresh();
    return;
  }
  if (el.dataset.export === "all") { download("leftledger-export.csv", csvExport(state.data.transactions), "text/csv"); return; }
  if (el.dataset.export === "month") {
    const month = nowMonth();
    download("leftledger-month.csv", csvExport(state.data.transactions.filter((tx) => sameMonth(tx.date, month))), "text/csv");
    return;
  }
  if (el.dataset.print) { window.print(); return; }
  if (el.dataset.pick) { document.getElementById("file")?.click(); return; }
  if (el.dataset.sample) {
    const res = await fetch("samples/" + el.dataset.sample);
    const text = await res.text();
    await applyParsed(importCSV(text), "CSV Import");
    return;
  }
  if (el.dataset.parseText) {
    const text = document.getElementById("pdftext")?.value || "";
    await applyParsed(importPDFText(text), "PDF Import");
    return;
  }
  if (el.dataset.saveTx) {
    const tx = state.data.transactions.find((x) => x.id === el.dataset.saveTx);
    const cat = document.getElementById("cat")?.value;
    if (tx && cat && cat !== tx.category) {
      tx.category = cat;
      await put("transactions", tx);
      const rule = recordCorrection(tx.merchant, cat, state.data.rules);
      await put("rules", rule);
    }
    state.sheet = null;
    await refresh();
    return;
  }
  if (el.dataset.delTx) { await remove("transactions", el.dataset.delTx); state.sheet = null; await refresh(); return; }
  if (el.dataset.saveBudget) {
    const category = document.getElementById("bcat")?.value;
    const limit = Number(String(document.getElementById("blimit")?.value || "").replace(/[^\d.]/g, ""));
    if (category && limit > 0) {
      await put("budgets", { id: crypto.randomUUID(), category, monthlyLimit: limit, monthStart: isoDay(startOfMonth(new Date())), isDemo: false, createdAt: new Date().toISOString() });
    }
    state.sheet = null;
    await refresh();
    return;
  }
  if (el.dataset.delBudget) { await remove("budgets", el.dataset.delBudget); await refresh(); return; }
  if (el.dataset.track !== undefined) {
    const detected = detectRecurring(state.data.transactions);
    const known = new Set(state.data.subscriptions.map((s) => normalizeKey(s.merchant)));
    const candidates = detected.filter((c) => !known.has(normalizeKey(c.merchant)));
    const c = candidates[Number(el.dataset.track)];
    if (c) {
      await put("subscriptions", { id: crypto.randomUUID(), merchant: c.merchant, amount: c.amount, interval: c.interval, nextDate: c.nextExpected, category: c.category, isActive: true, isDemo: false, createdAt: new Date().toISOString() });
    }
    await refresh();
    return;
  }
  if (el.dataset.cancelSub) {
    const s = state.data.subscriptions.find((x) => x.id === el.dataset.cancelSub);
    if (s) { s.isActive = false; await put("subscriptions", s); }
    await refresh();
    return;
  }
  if (el.dataset.saveSub) {
    const merchant = document.getElementById("smerchant")?.value.trim();
    const amount = Number(document.getElementById("samount")?.value);
    const interval = document.getElementById("sinterval")?.value || "monthly";
    const nextDate = document.getElementById("snext")?.value || isoDay(new Date());
    if (merchant && amount > 0) await put("subscriptions", { id: crypto.randomUUID(), merchant, amount, interval, nextDate, category: "subscriptions", isActive: true, isDemo: false, createdAt: new Date().toISOString() });
    state.sheet = null;
    await refresh();
    return;
  }
  if (el.dataset.editCard) { state.sheet = { type: "edit-card", id: el.dataset.editCard }; render(); return; }
  if (el.dataset.saveCard !== undefined) {
    const name = document.getElementById("cname")?.value.trim();
    const institution = document.getElementById("cinst")?.value.trim();
    const type = document.getElementById("ctype")?.value || "debit";
    const last4 = String(document.getElementById("clast4")?.value || "").replace(/\D/g, "").slice(-4);
    const balanceN = Number(String(document.getElementById("cbal")?.value || "").replace(/[^\d.]/g, "")) || 0;
    const creditLimit = Number(String(document.getElementById("climit")?.value || "").replace(/[^\d.]/g, "")) || 0;
    const dueDay = Math.min(31, Math.max(0, Number(document.getElementById("cdue")?.value) || 0));
    if (name && (last4 === "" || last4.length === 4)) {
      const id = el.dataset.saveCard || crypto.randomUUID();
      await put("accounts", { id, name, institution: institution || name, type, balance: type === "credit" ? 0 : balanceN, currencyCode: "IDR", isDemo: false, last4, creditLimit: type === "credit" ? creditLimit : 0, dueDay: type === "credit" ? dueDay : 0 });
    }
    state.sheet = null;
    await refresh();
    return;
  }
  if (el.dataset.delCard) { await remove("accounts", el.dataset.delCard); state.sheet = null; await refresh(); return; }
  if (el.dataset.saveManual) {
    const merchant = document.getElementById("tmerchant")?.value.trim();
    const amount = Math.abs(Number(document.getElementById("tamount")?.value));
    const date = document.getElementById("tdate")?.value || isoDay(new Date());
    const kind = document.getElementById("tkind")?.value || "expense";
    if (merchant && amount > 0) {
      const { category } = categorize(merchant, merchant, state.data.rules, kind);
      await put("transactions", {
        id: crypto.randomUUID(), date, merchant, rawDescription: merchant, amount, kind, category,
        currencyCode: "IDR", source: "Manual", syncStatus: "Imported", accountName: "Primary", notes: "",
        fingerprint: fingerprint(date, amount, merchant, "Primary"), isRecurring: false, createdAt: new Date().toISOString(),
      });
    }
    state.sheet = null;
    await refresh();
    return;
  }
  if (el.dataset.ask) { await sendAsk(el.dataset.ask); return; }
  if (el.dataset.send) { await sendAsk(); return; }
  if (el.dataset.deleteAll) {
    await clearAll();
    state.message = t("allDeleted");
    state.sheet = null;
    await refresh();
  }
});

$app.addEventListener("change", async (e) => {
  if (e.target.id === "file" && e.target.files?.[0]) await importFile(e.target.files[0]);
});

async function boot() {
  const settings = loadSettings();
  state.lang = settings.lang === "id" ? "id" : "en";
  state.onboarded = !!settings.onboarded;
  render();
  try {
    state.data = await loadAll();
    state.data.transactions.sort((a, b) => String(b.date).localeCompare(String(a.date)));
    state.data.accounts.sort(compareAccounts);
  } catch { /* private mode */ }
  setTimeout(() => { state.splash = false; render(); }, 1100);
  if ("serviceWorker" in navigator) {
    navigator.serviceWorker.register("./sw.js").catch(() => {});
  }
}

boot();
