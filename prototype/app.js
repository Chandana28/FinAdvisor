"use strict";

// All prototype state is fictional and kept in memory only.
const initialTransactions = [
  { merchant: "The Coffee House", category: "Food & dining", priority: "Want", amount: 420, date: "Today", icon: "☕" },
  { merchant: "Fresh Basket", category: "Groceries", priority: "Need", amount: 1840, date: "Yesterday", icon: "▣" },
  { merchant: "Metro ride", category: "Transport", priority: "Need", amount: 120, date: "28 Nov", icon: "↗" },
  { merchant: "Book Nook", category: "Shopping", priority: "Want", amount: 650, date: "26 Nov", icon: "▤" }
];
const sampleImport = [
  { merchant: "Green Market", category: "Groceries", priority: "Need", amount: 1250, date: "25 Nov", icon: "▣", duplicate: false },
  { merchant: "The Coffee House", category: "Food & dining", priority: "Want", amount: 420, date: "Today", icon: "☕", duplicate: true },
  { merchant: "City Transit", category: "Transport", priority: "Unclassified", amount: 180, date: "24 Nov", icon: "↗", duplicate: false }
];
let transactions = initialTransactions.map(item => ({ ...item }));
let currentPage = "overview";
let currentFilter = "All";
let profileDetails = null;
let editingProfile = false;
let reviewRows = sampleImport;
let reviewErrors = [];
let reviewSource = "Built-in example";
let importLoadToken = 0;
const app = document.querySelector("#app");
const dialog = document.querySelector("#entry-dialog");
const deleteDialog = document.querySelector("#delete-dialog");
const form = document.querySelector("#entry-form");
const money = amount => new Intl.NumberFormat("en-IN", { style: "currency", currency: "INR", maximumFractionDigits: 2 }).format(amount);
const escapeHtml = value => String(value).replace(/[&<>"']/g, character => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[character]);
const pageNames = { overview: "Overview", activity: "Transactions", plan: "Spending plan", profile: "Profile", import: "Import review" };
const extraExpenses = () => transactions.filter(item => item.addedInDemo).reduce((sum, item) => sum + Math.round(item.amount * 100), 0) / 100;

function profileFields(details) {
  return `<label for="profile-email">Email address</label><input id="profile-email" name="email" type="email" value="${escapeHtml(details.email)}" pattern="[^@\\s]+@example\\.com" required aria-describedby="email-hint"><small id="email-hint" class="field-hint">For this demo, use an address ending in @example.com.</small>
  <label for="profile-phone">Phone number</label><input id="profile-phone" name="phone" type="tel" value="${escapeHtml(details.phone)}" pattern="0000000000|1111111111" required aria-describedby="phone-hint"><small id="phone-hint" class="field-hint">Use only 0000000000 or 1111111111 in this demo.</small>`;
}

function registration() {
  return `<div class="onboarding-wrap"><div class="onboarding-brand"><span class="brand-icon" aria-hidden="true"><svg viewBox="0 0 32 32"><circle cx="16" cy="16" r="12" fill="none" stroke="white" stroke-width="1.5"/><path d="M16 5 21 19 16 16 11 19Z" fill="#c6e0a9"/><path d="m16 27 5-12-5 3-5-3Z" fill="white"/></svg></span><strong>TrueNorthSpend</strong></div>
  <section class="panel onboarding-panel"><p class="eyebrow">WELCOME TO FINADVISOR</p><h1>A little more clarity,<br>starting here.</h1><p class="onboarding-intro">Create a fictional profile to preview how getting started could feel.</p>
  <div class="info-box"><strong>Demo only: do not enter real information.</strong> Profile details are unverified and remain in browser memory until refresh. The real Android app and its security are not implemented.</div>
  <form id="register-form">${profileFields({ email: "alex@example.com", phone: "0000000000" })}
    <div class="registration-note"><strong>Your privacy comes first.</strong><p>The planned Android app will work locally, without email or SMS verification. With no backup, losing or resetting your device or uninstalling the app can permanently erase its data.</p></div>
    <button class="button primary wide-button" type="submit">Create demo profile &rarr;</button>
  </form></section><p class="onboarding-footer">Fictional data only &middot; No account is created online</p></div>`;
}

function transactionRows(items) {
  if (!items.length) return '<p class="empty-state">No demo transactions in this view.</p>';
  return items.map(item => `<div class="transaction-row"><span class="transaction-icon" aria-hidden="true">${escapeHtml(item.icon)}</span><div class="transaction-details"><strong>${escapeHtml(item.merchant)}</strong><small>${escapeHtml(item.category)} &middot; ${escapeHtml(item.date)}</small></div><div class="transaction-value">- ${money(item.amount)}<small>${escapeHtml(item.priority)}</small></div></div>`).join("");
}

function pageHeader(eyebrow, title, description, actions = "") {
  return `<div class="page-head"><div><p class="eyebrow">${eyebrow}</p><h1>${title}</h1><p>${description}</p></div>${actions ? `<div class="header-actions">${actions}</div>` : ""}</div>`;
}

function overview() {
  const spending = 28450 + extraExpenses();
  return `${pageHeader("YOUR FINANCIAL OVERVIEW", "Good morning, Alex <span aria-hidden=\"true\">&#10024;</span>", "A little clarity for your money, every day.", '<button class="button secondary" data-action="import">Import statement</button><button class="button primary" data-action="add"><span class="plus">+</span> Add expense</button>')}
  <section class="summary-grid" aria-label="Demo monthly summary">
    <article class="summary-card hero"><div class="card-label">Total spent this month</div><div class="card-value">${money(spending)}</div><div class="card-foot">December &middot; illustrative demo totals</div></article>
    <article class="summary-card"><span class="card-symbol" aria-hidden="true">↗</span><div class="card-label">Income</div><div class="card-value">${money(75000)}</div><div class="card-foot">This month</div></article>
    <article class="summary-card"><span class="card-symbol" aria-hidden="true">◉</span><div class="card-label">Left after spending</div><div class="card-value">${money(75000 - spending)}</div><div class="card-foot">Income minus expenses</div></article>
  </section>
  <div class="section-heading"><div><h2>Your spending at a glance</h2><p>A simple picture of where your money goes.</p></div><span class="period-chip">December 2026</span></div>
  <div class="overview-grid">
    <section class="panel"><div class="panel-heading"><div><h3>Spending over time</h3><p>Monthly expenses &middot; sample data</p></div><span class="period-chip">Last 6 months</span></div>
      <div class="chart" role="img" aria-label="Illustrative monthly spending chart from July to December"><div class="bar-wrap"><div class="bar" style="height:54%"></div></div><div class="bar-wrap"><div class="bar" style="height:70%"></div></div><div class="bar-wrap"><div class="bar" style="height:61%"></div></div><div class="bar-wrap"><div class="bar" style="height:78%"></div></div><div class="bar-wrap"><div class="bar" style="height:69%"></div></div><div class="bar-wrap"><div class="bar current" style="height:84%"></div></div></div><div class="chart-labels"><span>Jul</span><span>Aug</span><span>Sep</span><span>Oct</span><span>Nov</span><span>Dec</span></div><p class="chart-note">Chart is illustrative and does not change with demo entries.</p>
    </section>
    <section class="panel"><div class="panel-heading"><div><h3>Where it goes</h3><p>Sample category breakdown</p></div><button class="text-button" data-go="activity">View all &rarr;</button></div>
      <div class="category-list">${categoryRow("⌂", "Housing", "Home & rent", 12000, 100)}${categoryRow("▣", "Groceries", "Everyday essentials", 5840, 49)}${categoryRow("♧", "Food & dining", "Meals & coffee", 4210, 35)}${categoryRow("↗", "Transport", "Getting around", 2800, 23)}</div>
    </section>
  </div>
  <div class="section-heading"><div><h2>The little details</h2><p>Recent activity and a thought for the month.</p></div></div>
  <div class="lower-grid"><section class="panel"><div class="panel-heading"><div><h3>Recent transactions</h3><p>Your latest demo activity</p></div><button class="text-button" data-go="activity">View all &rarr;</button></div>${transactionRows(transactions.slice(0, 3))}</section>
    <section class="panel insight-panel"><span class="insight-tag">&#10023; A LITTLE INSIGHT</span><h3>Small changes can<br>add up beautifully.</h3><p>Try setting a spending plan for the things that matter to you. This is an example, not personalized advice.</p><button class="text-button" data-go="plan">Explore your plan &rarr;</button></section></div>`;
}

function categoryRow(icon, name, subtitle, amount, width) {
  return `<div class="category-line"><span class="category-icon" aria-hidden="true">${icon}</span><div><strong>${name}</strong><small>${subtitle}</small><div class="progress"><span style="width:${width}%"></span></div></div><span class="category-amount">${money(amount)}</span></div>`;
}

function activity() {
  const shown = currentFilter === "All" ? transactions : transactions.filter(item => item.priority === currentFilter);
  return `${pageHeader("THE DETAILS", "Your transactions", "A closer look at your demo activity.", '<button class="button primary" data-action="add"><span class="plus">+</span> Add expense</button>')}
  <div class="filters" aria-label="Filter transactions">${["All", "Need", "Want", "Unclassified"].map(filter => `<button class="filter ${currentFilter === filter ? "active" : ""}" data-filter="${filter}" aria-pressed="${currentFilter === filter}">${filter}</button>`).join("")}</div>
  <section class="panel list-panel"><div class="panel-heading"><div><h3>Demo activity</h3><p>Showing ${shown.length} ${shown.length === 1 ? "transaction" : "transactions"}</p></div><span class="period-chip">Sample data</span></div>${transactionRows(shown)}</section>`;
}

function importReview() {
  return `${pageHeader("IMPORT PREVIEW", "Review before adding", "Try a fictional example or a local sample CSV.")}
  <div class="info-box"><strong>Demo only: do not use real financial data.</strong> Only the documented sample CSV format is supported, not bank statements. Files are read in this page without a server; the prototype is not secure storage.</div>
  <section class="panel list-panel"><div class="panel-heading"><div><h3>${escapeHtml(reviewSource)}</h3><p>Choose rows and correct their classification before adding.</p></div><span class="period-chip">${reviewRows.length} valid rows</span></div>
  <div class="file-controls"><label class="button secondary file-label" for="csv-file">Choose sample CSV</label><input id="csv-file" type="file" accept=".csv,text/csv"><button type="button" class="text-button" data-action="reset-import">Use built-in example</button></div>
  <p class="prototype-hint">Required columns: date,description,amount. Dates use YYYY-MM-DD; amounts are positive INR expenses. Maximum 100 KB and 1,000 rows. See the prototype guide for an example.</p>
  ${reviewErrors.length ? `<div class="import-errors" role="alert"><strong>Fix the file before adding transactions:</strong><ul>${reviewErrors.map(error => `<li>${escapeHtml(error)}</li>`).join("")}</ul></div>` : ""}
  <form id="import-form"><div class="import-list">${reviewRows.map((item, index) => `<div class="import-row">
    <label class="import-include"><input type="checkbox" name="include" value="${index}" ${item.duplicate ? "" : "checked"}><span><strong>${escapeHtml(item.merchant)}</strong><small>${escapeHtml(item.date)} &middot; ${money(item.amount)}</small>${item.duplicate ? '<em>Possible duplicate &mdash; review before including</em>' : ""}</span></label>
    <div class="import-fields"><label>Category<select name="category-${index}">${["Unclassified", "Food & dining", "Groceries", "Transport", "Shopping", "Bills & utilities", "Other"].map(category => `<option${item.category === category ? " selected" : ""}>${category}</option>`).join("")}</select></label>
    <label>Priority<select name="priority-${index}">${["Need", "Want", "Unclassified"].map(priority => `<option${item.priority === priority ? " selected" : ""}>${priority}</option>`).join("")}</select></label></div></div>`).join("")}</div>
    <p id="import-error" class="form-error" role="alert" hidden>Select at least one sample transaction to add.</p>
    <div class="dialog-actions"><button type="button" class="button secondary" data-go="overview">Cancel</button><button type="submit" class="button primary" ${reviewErrors.length || !reviewRows.length ? "disabled" : ""}>Add selected transactions</button></div></form></section>`;
}

function plan() {
  return `${pageHeader("MAKE ROOM FOR WHAT MATTERS", "Your spending plan", "A gentle way to keep your goals in sight.")}
  <div class="info-box">These are fixed examples for design review. Budget editing and personalized insights are not implemented yet.</div>
  <div class="plan-grid">${budgetCard("Food & dining", 4210, 6000)}${budgetCard("Groceries", 5840, 8000)}${budgetCard("Transport", 2800, 4000)}${budgetCard("Shopping", 3600, 5000)}</div>`;
}

function budgetCard(category, spent, budget) {
  return `<section class="panel plan-card"><div class="panel-heading"><h3>${category}</h3><span class="period-chip">Monthly</span></div><div class="progress" aria-label="${Math.round(spent / budget * 100)}% of sample budget used"><span style="width:${Math.min(100, spent / budget * 100)}%"></span></div><div class="plan-numbers"><strong>${money(spent)} spent</strong><span>of ${money(budget)}</span></div></section>`;
}

function profile() {
  if (editingProfile) {
    return `${pageHeader("YOUR SPACE", "Edit demo profile", "Try updating the fictional details below.")}
    <div class="info-box">This is an in-memory UI demo, not secure account management. Use fictional information only; neither field is verified.</div>
    <section class="panel list-panel"><form id="profile-form">${profileFields(profileDetails)}<div class="dialog-actions"><button type="button" class="button secondary" data-action="cancel-edit">Cancel</button><button type="submit" class="button primary">Save changes</button></div></form></section>`;
  }
  return `${pageHeader("YOUR SPACE", "Your profile", "Your local profile, at a glance.")}
  <div class="info-box"><strong>Prototype only.</strong> Registration, editing and deletion are simulated in memory. Device authentication, encryption and secure deletion are not implemented. Do not enter real personal data.</div>
  <section class="panel list-panel"><div class="panel-heading"><div><h3>Demo profile</h3><p>Fictional, unverified details</p></div><span class="avatar">A</span></div>
  <dl class="profile-list"><div><dt>Email</dt><dd>${escapeHtml(profileDetails.email)}</dd></div><div><dt>Phone</dt><dd>${escapeHtml(profileDetails.phone)}</dd></div><div><dt>Verification</dt><dd>Not verified</dd></div><div><dt>Recovery</dt><dd>No portable backup planned</dd></div></dl>
  <p class="prototype-hint">The planned app will keep profile details on the device. Losing or resetting the device, or uninstalling the app, can mean permanent data loss.</p>
  <div class="profile-actions"><button class="button secondary" data-action="edit-profile">Edit demo profile</button><button class="button danger-outline" data-action="delete-profile">Delete demo profile</button></div></section>`;
}

function render() {
  const pages = { overview, activity, plan, profile, import: importReview };
  document.body.classList.toggle("is-onboarding", !profileDetails);
  if (!profileDetails) {
    app.innerHTML = registration();
    return;
  }
  app.innerHTML = pages[currentPage]();
  document.querySelector("#breadcrumb").textContent = pageNames[currentPage];
  document.querySelectorAll("[data-page]").forEach(button => {
    const active = button.dataset.page === currentPage;
    button.classList.toggle("active", active);
    if (active) button.setAttribute("aria-current", "page");
    else button.removeAttribute("aria-current");
  });
}

document.addEventListener("click", event => {
  const button = event.target.closest("button, a[data-go]");
  if (!button) return;
  if (button.dataset.page || button.dataset.go) {
    importLoadToken++;
    if (button.tagName === "A") event.preventDefault();
    currentPage = button.dataset.page || button.dataset.go;
    render();
  } else if (button.dataset.action === "add") {
    form.reset();
    dialog.showModal();
  } else if (button.dataset.action === "import") {
    importLoadToken++;
    reviewRows = sampleImport;
    reviewErrors = [];
    reviewSource = "Built-in example";
    currentPage = "import";
    render();
  } else if (button.dataset.action === "reset-import") {
    importLoadToken++;
    reviewRows = sampleImport;
    reviewErrors = [];
    reviewSource = "Built-in example";
    render();
  } else if (button.dataset.action === "edit-profile") {
    editingProfile = true;
    render();
  } else if (button.dataset.action === "cancel-edit") {
    editingProfile = false;
    render();
  } else if (button.dataset.action === "delete-profile") {
    document.querySelector("#delete-form").reset();
    deleteDialog.showModal();
  } else if (button.hasAttribute("data-close-delete")) {
    deleteDialog.close();
  } else if (button.hasAttribute("data-close-dialog")) {
    dialog.close();
  } else if (button.dataset.filter) {
    currentFilter = button.dataset.filter;
    render();
  }
});

app.addEventListener("change", async event => {
  if (event.target.id !== "csv-file" || !event.target.files.length) return;
  const token = ++importLoadToken;
  const file = event.target.files[0];
  reviewSource = "Local sample CSV";
  reviewRows = [];
  if (file.size > 100 * 1024) {
    reviewErrors = ["File exceeds the 100 KB limit."];
    render();
    return;
  }
  let text;
  try {
    text = await file.text();
  } catch (error) {
    if (token !== importLoadToken || currentPage !== "import") return;
    reviewErrors = ["The selected file could not be read. Choose it again."];
    render();
    return;
  }
  if (token !== importLoadToken || currentPage !== "import") return;
  const result = window.parseSampleExpenses(text);
  const seen = new Set(transactions.map(item => `${item.date}\u0000${item.merchant.toLowerCase()}\u0000${Math.round(item.amount * 100)}`));
  reviewRows = result.rows.map(item => {
    const key = `${item.date}\u0000${item.merchant.toLowerCase()}\u0000${item.amountPaise}`;
    const duplicate = seen.has(key);
    seen.add(key);
    return { ...item, amount: item.amountPaise / 100, category: "Unclassified", priority: "Unclassified", icon: "•", duplicate };
  });
  reviewErrors = result.errors;
  render();
});

app.addEventListener("submit", event => {
  if (event.target.id === "import-form") {
    event.preventDefault();
    const data = new FormData(event.target);
    const selected = data.getAll("include");
    if (!selected.length) {
      document.querySelector("#import-error").hidden = false;
      return;
    }
    const added = selected.map(index => {
      const item = reviewRows[Number(index)];
      return { ...item, category: data.get(`category-${index}`), priority: data.get(`priority-${index}`), addedInDemo: true };
    });
    transactions.unshift(...added);
    currentFilter = "All";
    currentPage = "activity";
    render();
    return;
  }
  if (event.target.id !== "register-form" && event.target.id !== "profile-form") return;
  event.preventDefault();
  const data = new FormData(event.target);
  profileDetails = { email: data.get("email").trim(), phone: data.get("phone").trim() };
  editingProfile = false;
  render();
});

document.querySelector("#delete-form").addEventListener("submit", event => {
  event.preventDefault();
  profileDetails = null;
  transactions = [];
  currentPage = "overview";
  currentFilter = "All";
  editingProfile = false;
  deleteDialog.close();
  render();
});

form.addEventListener("submit", event => {
  event.preventDefault();
  if (!form.reportValidity()) return;
  const data = new FormData(form);
  transactions.unshift({ merchant: data.get("merchant").trim(), amount: Number(data.get("amount")), category: data.get("category"), priority: data.get("priority"), date: "Demo entry", icon: "•", addedInDemo: true });
  dialog.close();
  render();
});

render();
