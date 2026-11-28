"use strict";

/* ---------- Page chrome ---------- */
const header = document.getElementById("site-header");
const onScroll = () => header.classList.toggle("is-scrolled", window.scrollY > 8);
onScroll();
window.addEventListener("scroll", onScroll, {passive: true});

const reveals = document.querySelectorAll("[data-reveal]");
if ("IntersectionObserver" in window) {
  const io = new IntersectionObserver((entries) => {
    entries.forEach((entry) => {
      if (!entry.isIntersecting) return;
      entry.target.classList.add("is-in");
      io.unobserve(entry.target);
    });
  }, {rootMargin: "0px 0px -8% 0px", threshold: 0.08});
  reveals.forEach((el) => {
    const siblings = [...el.parentElement.children].filter((c) => c.hasAttribute("data-reveal"));
    el.style.setProperty("--d", Math.min(siblings.indexOf(el), 6) * 0.07 + "s");
    io.observe(el);
  });
} else {
  reveals.forEach((el) => el.classList.add("is-in"));
}

/* ---------- Terminal install command ---------- */
const commandText = document.getElementById("install-command-text");
const copyButton = document.getElementById("copy-install");
if (commandText && /^https?:$/.test(window.location.protocol)) {
  const origin = window.location.origin;
  commandText.textContent = `curl -fsSL ${origin}/install.sh | bash -s ${origin}`;
}
if (copyButton && commandText) {
  const label = copyButton.querySelector("span");
  const glyph = copyButton.querySelector("use");
  let resetTimer = 0;
  copyButton.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(commandText.textContent);
      label.textContent = "Copied";
    } catch {
      const range = document.createRange();
      range.selectNodeContents(commandText);
      const selection = window.getSelection();
      selection.removeAllRanges();
      selection.addRange(range);
      label.textContent = "Press ⌘C";
    }
    copyButton.classList.add("is-done");
    glyph.setAttribute("href", "#i-check-line");
    window.clearTimeout(resetTimer);
    resetTimer = window.setTimeout(() => {
      label.textContent = "Copy";
      copyButton.classList.remove("is-done");
      glyph.setAttribute("href", "#i-copy");
    }, 2000);
  });
}

if (window.location.protocol === "file:") {
  document.querySelectorAll("[data-local-note]").forEach((note) => { note.hidden = false; });
}

/* ---------- Demo helpers ---------- */
const $ = (sel, root = document) => root.querySelector(sel);
const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({"&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;"})[c]);
const icon = (id, cls = "") => `<svg class="ic ${cls}" aria-hidden="true"><use href="#i-${id}"/></svg>`;
const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

const IMG = {w: 1536, h: 1024, px: 0.5, py: 0.58};
const NOW = 9 * 60 + 41;
const today = new Date();
today.setHours(0, 0, 0, 0);

const keyOf = (d) => `${d.getFullYear()}-${d.getMonth() + 1}-${d.getDate()}`;
const addDays = (d, n) => { const x = new Date(d); x.setDate(x.getDate() + n); return x; };
const mondayOf = (d) => addDays(d, -((d.getDay() + 6) % 7));
const sameDay = (a, b) => keyOf(a) === keyOf(b);
const fmt = (d, opts) => d.toLocaleDateString("en-US", opts);
const hm = (m) => {
  const h = Math.floor(m / 60) % 24;
  const mm = m % 60;
  return `${((h + 11) % 12) + 1}:${String(mm).padStart(2, "0")} ${h < 12 ? "AM" : "PM"}`;
};
const clock = (ms) => {
  const s = Math.ceil(ms / 1000);
  return `${String(Math.floor(s / 60)).padStart(2, "0")}:${String(s % 60).padStart(2, "0")}`;
};

const CATS = {
  work: {name: "Work", icon: "briefcase"},
  study: {name: "Study", icon: "book"},
  personal: {name: "Personal", icon: "person"},
  break: {name: "Break", icon: "cup"},
};
const STATUSES = {
  todo: {name: "To Do", icon: "circle"},
  progress: {name: "In Progress", icon: "half"},
  done: {name: "Done", icon: "check"},
};
const REPEATS = {never: "Never", daily: "Every day", weekly: "Every week"};
const LEADS = [[0, "At start"], [5, "5 minutes before"], [10, "10 minutes before"], [15, "15 minutes before"]];
const CROPS = {
  review: {x: 250, y: 520, w: 520, h: 340},
  paste: {x: 980, y: 420, w: 420, h: 280},
  choose: {x: 120, y: 0, w: 760, h: 380},
};

let uid = 0;
const T = (h, m = 0) => h * 60 + m;
const mk = (title, start, end, cat, extra = {}) => ({
  id: ++uid, title, notes: "", start, end, cat, status: "todo", repeat: "never", crop: null, ...extra,
});

const PATTERN = [
  () => [mk("Weekly planning", T(9), T(9, 30), "work", {repeat: "weekly"}), mk("Gym", T(18), T(19), "personal")],
  () => [mk("Read a chapter", T(10), T(10, 45), "study")],
  () => [],
  () => [mk("Prepare notes", T(14), T(15), "work"), mk("Coffee break", T(15, 30), T(15, 45), "break")],
  () => [mk("Ship the release", T(10), T(12), "work")],
  () => [mk("Walk the coast", T(10), T(11), "personal")],
  () => [],
];
const TODAY_TASKS = () => [
  mk("Plan the day", T(9), T(9, 30), "work", {status: "done", repeat: "daily"}),
  mk("Project review", T(9, 30), T(11), "work", {status: "progress", repeat: "weekly", crop: CROPS.review, notes: "Walk through the new onboarding screens."}),
  mk("Go for a walk", T(11), T(11, 30), "personal"),
  mk("Study session", T(14), T(15, 30), "study"),
];

const days = new Map();
function tasksFor(date) {
  const key = keyOf(date);
  if (!days.has(key)) {
    let list;
    if (sameDay(date, today)) list = TODAY_TASKS();
    else {
      list = PATTERN[(date.getDay() + 6) % 7]();
      if (date < today) list.forEach((t) => { t.status = "done"; });
    }
    days.set(key, list);
  }
  return days.get(key);
}

/* ---------- State ---------- */
const state = {
  open: true,
  page: "home",
  selected: new Date(today),
  filter: null,
  enabled: true,
  planner: true,
  focusOn: true,
  reminders: false,
  login: true,
  lead: 5,
  draft: null,
  focus: {minutes: 25, status: "idle", remaining: 25 * 60000, deadline: 0},
};

const desktop = $("#desktop");
const pop = $("#pop");
const body = $("#pop-body");
const mbItem = $("#mb-dayline");
const mbIcon = $("#mb-icon use");
const mbText = $("#mb-text");
const hint = $("#pop-hint");
const note = $("#mac-note");
let menu = null;

$("#mac-clock").textContent = `${fmt(today, {weekday: "short", month: "short", day: "numeric"})}  9:41 AM`;

/* ---------- Views ---------- */
function homeView() {
  const s = state;
  let html = `<div class="p-toolbar"><img class="p-logo" src="assets/favicon.svg" alt="" width="32" height="32"><strong>Dayline</strong><span class="spacer"></span>
    <button type="button" class="g-btn" data-act="modules" data-k="modules" title="Modules (⌘,)">${icon("grid")}Modules</button></div>`;

  if (!s.enabled) {
    return html + `<div class="p-card glass-panel">${icon("pause-circle")}<strong>Dayline is paused</strong>
      <button type="button" class="g-btn tint" data-act="resume" data-k="resume">Resume Dayline</button></div>`;
  }
  if (s.planner) html += dateNav() + taskSection();
  if (s.focusOn) html += focusCard();
  if (!s.planner && !s.focusOn) {
    html += `<div class="p-card glass-panel">${icon("grid")}<strong>Planner and Focus are off</strong>
      <button type="button" class="g-btn" data-act="modules" data-k="manage">Manage Modules</button></div>`;
  }
  return html;
}

function dateNav() {
  const sel = state.selected;
  const isToday = sameDay(sel, today);
  const start = mondayOf(sel);
  const cells = Array.from({length: 7}, (_, i) => {
    const d = addDays(start, i);
    const on = sameDay(d, sel);
    const has = tasksFor(d).length > 0;
    return `<button type="button" class="p-cell" data-act="day" data-day="${i}" data-k="day${i}" aria-pressed="${on}"
      aria-label="${fmt(d, {weekday: "long", month: "long", day: "numeric"})}">
      <span>${fmt(d, {weekday: "short"})}</span><strong>${d.getDate()}</strong><i class="${has ? "on" : ""}"></i></button>`;
  }).join("");
  return `<div><div class="p-datehead"><div>
      <h3 class="p-day">${isToday ? "Today" : fmt(sel, {weekday: "long"})}</h3>
      <p class="p-date sec">${fmt(sel, {month: "long", day: "numeric", year: "numeric"})}</p></div>
      <span class="spacer"></span>
      ${isToday ? "" : `<button type="button" class="g-btn sm" data-act="today" data-k="today">Today</button>`}
      <span class="g-seg"><button type="button" data-act="week" data-dir="-1" data-k="prev" aria-label="Previous week" title="Previous week (⌥←)">${icon("chev-l")}</button><button type="button" data-act="week" data-dir="1" data-k="next" aria-label="Next week" title="Next week (⌥→)">${icon("chev-r")}</button></span>
    </div><div class="p-week glass-panel">${cells}</div></div>`;
}

function taskSection() {
  const list = tasksFor(state.selected).slice().sort((a, b) => a.start - b.start);
  const done = list.filter((t) => t.status === "done").length;
  const visible = list.filter((t) => !state.filter || t.status === state.filter);
  const isToday = sameDay(state.selected, today);
  const rows = visible.map((t) => {
    const active = isToday && t.status !== "done" && t.start <= NOW && NOW < t.end;
    const st = STATUSES[t.status];
    return `<li class="p-row${active ? " is-active" : ""}${t.status === "done" ? " is-done" : ""}">
      <button type="button" class="p-row-main" data-act="edit" data-id="${t.id}" data-k="edit${t.id}" title="Edit task">
        ${t.crop ? `<span class="p-thumb" data-crop="${t.id}" role="img" aria-label="Image attachment"></span>` : `<span class="p-cat c-${t.cat}">${icon(CATS[t.cat].icon)}</span>`}
        <span class="p-row-text"><span class="p-row-title"><span>${esc(t.title)}</span>${t.repeat !== "never" ? icon("repeat") : ""}</span>
        <small>${hm(t.start)} – ${hm(t.end)}</small></span>
      </button>
      <button type="button" class="p-status s-${t.status}" data-act="status" data-id="${t.id}" data-k="st${t.id}" aria-haspopup="menu"
        aria-label="Status for ${esc(t.title)}: ${st.name}">${icon(st.icon)}${st.name}</button>
    </li>`;
  }).join("");

  return `<div class="p-taskhead">
      <div><h4>Tasks</h4>${list.length ? `<small class="sec">${done} of ${list.length} done</small>` : ""}</div>
      <span class="spacer"></span>
      ${list.length ? `<button type="button" class="icon-btn" data-act="filter" data-k="filter" aria-haspopup="menu" aria-label="Filter tasks${state.filter ? ", " + STATUSES[state.filter].name : ""}" title="${state.filter ? STATUSES[state.filter].name : "Filter tasks"}">${icon(state.filter ? "filter-fill" : "filter")}</button>` : ""}
      <button type="button" class="g-btn round" data-act="capture" data-k="capture" aria-label="Capture screenshot as a task" title="Capture screenshot as a task (⌥⌘S)">${icon("viewfinder")}</button>
      <button type="button" class="g-btn tint" data-act="new" data-k="new" title="New Task (⌘N)">${icon("plus")}New Task</button>
    </div>
    ${list.length ? `<div class="p-progress" aria-hidden="true"><i style="width:${(done / list.length) * 100}%"></i></div>` : ""}
    ${visible.length ? `<ul class="p-tasks">${rows}</ul>`
      : `<div class="p-empty glass-panel">${icon("tray")}${list.length ? "No matching tasks" : "No tasks scheduled"}</div>`}`;
}

function focusCard() {
  const f = state.focus;
  const live = f.status === "running" || f.status === "paused";
  const title = f.status === "done" ? "Focus complete" : f.title || "Focus";
  const remaining = f.status === "done" ? 0 : f.status === "idle" ? f.minutes * 60000 : currentRemaining();
  const actions = live
    ? `<button type="button" class="icon-btn" data-act="focus-end" data-k="fend" aria-label="End focus session" title="End focus session">${icon("x")}</button>
       <button type="button" class="g-btn tint" data-act="focus-toggle" data-k="ftoggle">${f.status === "paused" ? icon("play") + "Resume" : icon("pause") + "Pause"}</button>`
    : `<button type="button" class="link-btn" data-act="focus-min" data-k="fmin" aria-haspopup="menu" aria-label="Focus duration, ${f.minutes} minutes">${f.minutes} min</button>
       <button type="button" class="g-btn tint" data-act="focus-start" data-k="fstart">${icon("play")}Start</button>`;
  return `<div class="p-focus glass-panel${f.status === "running" ? " is-running" : ""}">
    <span class="p-focus-ic">${icon("timer")}</span>
    <div class="p-focus-text"><small>${esc(title)}</small><strong id="focus-time" aria-live="off">${clock(remaining)}</strong></div>
    <span class="spacer"></span>${actions}</div>`;
}

function modulesView() {
  const s = state;
  const row = (key, ic, title, sub) => `<label class="p-mod">${icon(ic)}<span><b>${title}</b><small>${sub}</small></span>
    <input type="checkbox" class="sw" role="switch" data-mod="${key}" data-k="m-${key}" ${s[key] ? "checked" : ""}></label>`;
  return `<div class="p-page-head"><button type="button" class="g-btn round" data-act="back" data-k="back" aria-label="Back" title="Back (esc)">${icon("chev-l")}</button><h3>Modules</h3></div>
    <label class="p-power glass-panel"><span class="p-power-ic">${icon("power")}</span><strong>Dayline</strong>
      <input type="checkbox" class="sw" role="switch" data-mod="enabled" data-k="m-enabled" ${s.enabled ? "checked" : ""}></label>
    <div class="p-mods">
      ${row("planner", "calendar", "Planner", "Weekly view and tasks")}
      ${row("focusOn", "timer", "Focus", "Countdown in the menu bar")}
      ${row("reminders", "bell", "Reminders", "Time block and focus alerts")}
      ${s.reminders ? `<label class="p-lead">Remind me<select class="p-select" data-lead data-k="lead" ${s.planner ? "" : "disabled"}>
        ${LEADS.map(([v, n]) => `<option value="${v}" ${v === s.lead ? "selected" : ""}>${n}</option>`).join("")}</select></label>` : ""}
    </div>
    <div class="p-divider"></div>
    <label class="p-plain">Open at login<input type="checkbox" class="sw" role="switch" data-mod="login" data-k="m-login" ${s.login ? "checked" : ""}></label>
    <button type="button" class="p-quit" data-act="quit" data-k="quit">Quit Dayline</button>`;
}

function timeOptions(selected, from, to) {
  let out = "";
  for (let m = from; m <= to; m += 15) out += `<option value="${m}" ${m === selected ? "selected" : ""}>${hm(m)}</option>`;
  return out;
}

function editorView() {
  const d = state.draft;
  const editing = d.id != null;
  const invalid = d.end <= d.start;
  const seg = (group, entries, current) => entries.map(([v, n]) =>
    `<button type="button" data-act="${group}" data-v="${v}" data-k="${group}-${v}" aria-pressed="${v === current}">${n}</button>`).join("");
  return `<div class="p-page-head"><button type="button" class="g-btn round" data-act="cancel" data-k="back" aria-label="Back" title="Back (esc)">${icon("chev-l")}</button>
      <h3>${editing ? "Edit Task" : "New Task"}</h3></div>
    ${d.crop
      ? `<div class="p-attach-img" data-crop="draft" role="img" aria-label="Task attachment"><button type="button" class="p-attach-x" data-act="remove-img" data-k="rmimg" aria-label="Remove attachment" title="Remove attachment">${icon("x")}</button></div>`
      : `<div class="p-attach-empty">
          <button type="button" class="g-btn" data-act="capture" data-k="cap2">${icon("viewfinder")}Capture Area</button>
          <button type="button" class="g-btn" data-act="paste" data-k="paste" title="Paste image (⇧⌘V)">${icon("clipboard")}Paste</button>
          <button type="button" class="g-btn" data-act="choose" data-k="choose" title="Choose an image file">${icon("folder")}Choose</button></div>`}
    <label class="p-field"><span>Title</span><input class="p-input" data-field="title" data-k="title" value="${esc(d.title)}" placeholder="What needs doing?" maxlength="60" autocomplete="off"></label>
    <label class="p-field"><span>Description</span><textarea class="p-textarea" data-field="notes" data-k="notes" rows="2" placeholder="Add details" maxlength="200">${esc(d.notes)}</textarea></label>
    <div class="p-field"><span>Schedule</span><div class="p-time">
      <select class="p-select" data-field="start" data-k="start" aria-label="Start time">${timeOptions(d.start, T(6), T(22))}</select><span class="sec">–</span>
      <select class="p-select" data-field="end" data-k="end" aria-label="End time">${timeOptions(d.end, T(6, 15), T(23))}</select>
      <select class="p-select" data-field="repeat" data-k="repeat" aria-label="Repeat">${Object.entries(REPEATS).map(([v, n]) => `<option value="${v}" ${v === d.repeat ? "selected" : ""}>${n}</option>`).join("")}</select>
    </div></div>
    <div class="p-field"><span>Category</span><div class="p-seg" role="group" aria-label="Category">${seg("cat", Object.entries(CATS).map(([k, v]) => [k, v.name]), d.cat)}</div></div>
    <div class="p-field"><span>Status</span><div class="p-seg" role="group" aria-label="Status">${seg("stat", Object.entries(STATUSES).map(([k, v]) => [k, v.name]), d.status)}</div></div>
    ${invalid ? `<p class="p-warn">End must be later than start on the selected date.</p>` : ""}
    <div class="p-actions">
      ${editing ? `<button type="button" class="p-danger" data-act="delete" data-k="delete">${icon("trash")}Delete</button>` : ""}
      <span class="spacer"></span>
      <button type="button" class="g-btn" data-act="cancel" data-k="cancel">Cancel</button>
      <button type="button" class="g-btn tint" data-act="save" data-k="save" ${invalid || !d.title.trim() ? "disabled" : ""}>${editing ? "Save" : "Add Task"}</button>
    </div>`;
}

/* ---------- Render ---------- */
function render() {
  closeMenu(false);
  const k = document.activeElement && pop.contains(document.activeElement) ? document.activeElement.dataset.k : null;
  body.innerHTML = state.page === "modules" ? modulesView() : state.page === "editor" ? editorView() : homeView();
  applyCrops();
  if (k) {
    const target = body.querySelector(`[data-k="${k}"]`);
    if (target) target.focus({preventScroll: true});
  }
  renderMenubar();
}

function applyCrops() {
  body.querySelectorAll("[data-crop]").forEach((el) => {
    const id = el.dataset.crop;
    const crop = id === "draft" ? state.draft && state.draft.crop : findTask(Number(id))?.crop;
    if (!crop) return;
    const W = el.clientWidth;
    const H = el.clientHeight;
    if (!W || !H) return;
    const k = Math.max(W / crop.w, H / crop.h);
    el.style.backgroundSize = `${IMG.w * k}px ${IMG.h * k}px`;
    el.style.backgroundPosition = `${-crop.x * k + (W - crop.w * k) / 2}px ${-crop.y * k + (H - crop.h * k) / 2}px`;
  });
}

function findTask(id) {
  for (const list of days.values()) {
    const t = list.find((x) => x.id === id);
    if (t) return t;
  }
  return null;
}

function renderMenubar() {
  const f = state.focus;
  const showTimer = state.enabled && state.focusOn && (f.status === "running" || f.status === "paused");
  mbIcon.setAttribute("href", !state.enabled ? "#i-pause-circle" : showTimer ? (f.status === "paused" ? "#i-pause-circle" : "#i-timer") : "#i-mark");
  mbText.hidden = !showTimer;
  if (showTimer) mbText.textContent = clock(currentRemaining());
  mbItem.setAttribute("aria-expanded", String(state.open));
  pop.classList.toggle("is-closed", !state.open);
  pop.toggleAttribute("inert", !state.open);
  hint.hidden = state.open;
  mbItem.classList.toggle("is-nudge", !state.open);
}

/* ---------- Focus timer ---------- */
let tick = 0;
function currentRemaining() {
  const f = state.focus;
  return f.status === "running" ? Math.max(0, f.deadline - Date.now()) : f.remaining;
}
function startTicker() {
  stopTicker();
  tick = window.setInterval(() => {
    const left = currentRemaining();
    const el = document.getElementById("focus-time");
    if (el) el.textContent = clock(left);
    renderMenubar();
    if (left <= 0) {
      stopTicker();
      state.focus.status = "done";
      state.focus.remaining = state.focus.minutes * 60000;
      if (state.reminders) showNote("Focus complete", state.focus.title || "Focus");
      render();
    }
  }, 250);
}
function stopTicker() { window.clearInterval(tick); }

/* ---------- Menus ---------- */
function openMenu(anchor, items, onPick) {
  closeMenu(false);
  menu = document.createElement("div");
  menu.className = "p-menu";
  menu.setAttribute("role", "menu");
  menu.innerHTML = items.map((it, i) => `<button type="button" role="menuitemradio" aria-checked="${!!it.on}" data-i="${i}">
    <span class="tick">${it.on ? "✓" : ""}</span>${it.icon ? icon(it.icon) : ""}${esc(it.label)}</button>`).join("");
  pop.append(menu);
  const a = anchor.getBoundingClientRect();
  const p = pop.getBoundingClientRect();
  const m = menu.getBoundingClientRect();
  let top = a.bottom - p.top + 4;
  if (a.bottom + m.height + 8 > p.bottom && a.top - m.height - 4 > p.top) top = a.top - p.top - m.height - 4;
  menu.style.top = `${top}px`;
  menu.style.right = `${Math.max(6, p.right - a.right)}px`;
  menu._anchor = anchor;
  menu.addEventListener("click", (e) => {
    const b = e.target.closest("button");
    if (!b) return;
    const anchorKey = anchor.dataset.k;
    closeMenu(false);
    onPick(items[Number(b.dataset.i)].value);
    const back = body.querySelector(`[data-k="${anchorKey}"]`);
    if (back) back.focus({preventScroll: true});
  });
  menu.addEventListener("keydown", (e) => {
    const buttons = [...menu.querySelectorAll("button")];
    const i = buttons.indexOf(document.activeElement);
    if (e.key === "ArrowDown") { e.preventDefault(); buttons[(i + 1) % buttons.length].focus(); }
    if (e.key === "ArrowUp") { e.preventDefault(); buttons[(i - 1 + buttons.length) % buttons.length].focus(); }
    if (e.key === "Tab") closeMenu(true);
  });
  (menu.querySelector('[aria-checked="true"]') || menu.querySelector("button")).focus({preventScroll: true});
}
function closeMenu(refocus) {
  if (!menu) return;
  const anchor = menu._anchor;
  menu.remove();
  menu = null;
  if (refocus && anchor && anchor.isConnected) anchor.focus({preventScroll: true});
}
document.addEventListener("pointerdown", (e) => {
  if (menu && !menu.contains(e.target) && e.target !== menu._anchor && !menu._anchor.contains(e.target)) closeMenu(false);
});

/* ---------- Notification ---------- */
let noteTimer = 0;
function showNote(title, text) {
  $("#note-title").textContent = title;
  $("#note-body").textContent = text;
  note.classList.add("is-in");
  window.clearTimeout(noteTimer);
  noteTimer = window.setTimeout(() => note.classList.remove("is-in"), 5200);
}
function previewReminder() {
  const next = tasksFor(today).filter((t) => t.start > NOW && t.status !== "done").sort((a, b) => a.start - b.start)[0];
  if (!next) return;
  window.setTimeout(() => {
    if (!state.reminders || !state.enabled) return;
    showNote(next.title, state.lead === 0 ? "Your scheduled time block has started." : `Your time block starts in ${state.lead} minutes.`);
  }, 700);
}

/* ---------- Editor ---------- */
function openEditor(task, crop = null) {
  const sel = state.selected;
  const isToday = sameDay(sel, today);
  const start = task ? task.start : isToday ? Math.ceil((NOW + 1) / 15) * 15 + 15 : T(10);
  state.draft = task
    ? {id: task.id, title: task.title, notes: task.notes, start: task.start, end: task.end, cat: task.cat, status: task.status, repeat: task.repeat, crop: task.crop}
    : {id: null, title: "", notes: "", start, end: Math.min(start + 30, T(23)), cat: "work", status: "todo", repeat: "never", crop};
  state.page = "editor";
  render();
  const title = body.querySelector('[data-field="title"]');
  if (title && !task) title.focus({preventScroll: true});
}

function saveDraft() {
  const d = state.draft;
  if (!d.title.trim() || d.end <= d.start) return;
  const values = {title: d.title.trim(), notes: d.notes, start: d.start, end: d.end, cat: d.cat, status: d.status, repeat: d.repeat, crop: d.crop};
  if (d.id != null) Object.assign(findTask(d.id), values);
  else tasksFor(state.selected).push(mk(values.title, values.start, values.end, values.cat, values));
  state.filter = null;
  state.draft = null;
  state.page = "home";
  render();
}

/* ---------- Capture ---------- */
const cap = $("#capture");
const capRect = $("#capture-rect");
const capSize = $("#capture-size");
const capCursor = $("#capture-cursor");
let capturing = false;

function capture(fromEditor) {
  if (capturing) return;
  capturing = true;
  const keepDraft = fromEditor ? state.draft : null;
  state.open = false;
  renderMenubar();

  const dw = desktop.clientWidth;
  const dh = desktop.clientHeight;
  const narrow = dw < 640;
  const r = narrow
    ? {x: dw * 0.12, y: dh * 0.3, w: dw * 0.76, h: dh * 0.3}
    : {x: dw * 0.07, y: dh * 0.38, w: dw * 0.36, h: dh * 0.36};

  cap.hidden = false;
  desktop.classList.add("is-capturing");
  const duration = reduceMotion ? 1 : 1100;
  const t0 = performance.now();
  const step = (now) => {
    const p = Math.min(1, (now - t0) / duration);
    const e = 1 - Math.pow(1 - p, 3);
    const w = r.w * e;
    const h = r.h * e;
    Object.assign(capRect.style, {left: `${r.x}px`, top: `${r.y}px`, width: `${w}px`, height: `${h}px`});
    capCursor.style.left = `${r.x + w}px`;
    capCursor.style.top = `${r.y + h}px`;
    capSize.textContent = `${Math.round(w * 2)} × ${Math.round(h * 2)}`;
    if (p < 1) requestAnimationFrame(step);
    else window.setTimeout(finish, reduceMotion ? 0 : 350);
  };
  requestAnimationFrame(step);

  function finish() {
    const flash = $("#capture-flash");
    flash.classList.remove("is-on");
    void flash.offsetWidth;
    flash.classList.add("is-on");
    const s = Math.max(dw / IMG.w, dh / IMG.h);
    const ox = (dw - IMG.w * s) * IMG.px;
    const oy = (dh - IMG.h * s) * IMG.py;
    const crop = {x: (r.x - ox) / s, y: (r.y - oy) / s, w: r.w / s, h: r.h / s};
    window.setTimeout(() => {
      cap.hidden = true;
      desktop.classList.remove("is-capturing");
      capturing = false;
      state.open = true;
      if (keepDraft) {
        state.draft = {...keepDraft, crop};
        state.page = "editor";
        render();
      } else {
        openEditor(null, crop);
      }
    }, reduceMotion ? 0 : 260);
  }
}

/* ---------- Events ---------- */
mbItem.addEventListener("click", () => {
  if (capturing) return;
  state.open = !state.open;
  renderMenubar();
  if (state.open) {
    applyCrops();
    const first = body.querySelector("button");
    if (first) first.focus({preventScroll: true});
  }
});

body.addEventListener("click", (e) => {
  const b = e.target.closest("[data-act]");
  if (!b || b.disabled) return;
  const act = b.dataset.act;
  const id = Number(b.dataset.id);
  const s = state;

  switch (act) {
    case "modules": s.page = "modules"; render(); break;
    case "back": s.page = "home"; render(); break;
    case "resume": s.enabled = true; render(); break;
    case "quit": s.open = false; s.page = "home"; render(); mbItem.focus(); break;
    case "today": s.selected = new Date(today); render(); break;
    case "day": s.selected = addDays(mondayOf(s.selected), Number(b.dataset.day)); render(); break;
    case "week": s.selected = addDays(s.selected, 7 * Number(b.dataset.dir)); render(); break;
    case "new": openEditor(null); break;
    case "edit": openEditor(findTask(id)); break;
    case "capture": capture(s.page === "editor"); break;
    case "status": {
      const t = findTask(id);
      openMenu(b, Object.entries(STATUSES).map(([k, v]) => ({label: v.name, icon: v.icon, value: k, on: t.status === k})), (v) => {
        t.status = v;
        render();
      });
      break;
    }
    case "filter":
      openMenu(b, [{label: "All Tasks", value: null, on: !s.filter},
        ...Object.entries(STATUSES).map(([k, v]) => ({label: v.name, icon: v.icon, value: k, on: s.filter === k}))], (v) => {
        s.filter = v;
        render();
      });
      break;
    case "focus-min":
      openMenu(b, [15, 25, 45, 60].map((m) => ({label: `${m} min`, value: m, on: s.focus.minutes === m})), (v) => {
        s.focus.minutes = v;
        s.focus.remaining = v * 60000;
        if (s.focus.status === "done") s.focus.status = "idle";
        render();
      });
      break;
    case "focus-start": {
      const f = s.focus;
      const current = tasksFor(today).find((t) => t.status !== "done" && t.start <= NOW && NOW < t.end);
      f.title = current ? current.title : "Focus";
      f.remaining = f.minutes * 60000;
      f.deadline = Date.now() + f.remaining;
      f.status = "running";
      startTicker();
      render();
      break;
    }
    case "focus-toggle": {
      const f = s.focus;
      if (f.status === "running") {
        f.remaining = currentRemaining();
        f.status = "paused";
        stopTicker();
      } else {
        f.deadline = Date.now() + f.remaining;
        f.status = "running";
        startTicker();
      }
      render();
      break;
    }
    case "focus-end":
      stopTicker();
      Object.assign(s.focus, {status: "idle", remaining: s.focus.minutes * 60000, title: ""});
      render();
      break;
    case "cat": s.draft.cat = b.dataset.v; render(); break;
    case "stat": s.draft.status = b.dataset.v; render(); break;
    case "paste": s.draft.crop = CROPS.paste; render(); break;
    case "choose": s.draft.crop = CROPS.choose; render(); break;
    case "remove-img": s.draft.crop = null; render(); break;
    case "cancel": s.draft = null; s.page = "home"; render(); break;
    case "save": saveDraft(); break;
    case "delete": {
      const list = tasksFor(s.selected);
      const i = list.findIndex((t) => t.id === s.draft.id);
      if (i >= 0) list.splice(i, 1);
      s.draft = null;
      s.page = "home";
      render();
      break;
    }
  }
});

body.addEventListener("input", (e) => {
  const field = e.target.dataset.field;
  if (!field || !state.draft) return;
  if (field === "title" || field === "notes") {
    state.draft[field] = e.target.value;
    const save = body.querySelector('[data-act="save"]');
    if (save) save.disabled = !state.draft.title.trim() || state.draft.end <= state.draft.start;
  }
});

body.addEventListener("change", (e) => {
  const el = e.target;
  if (el.dataset.mod) {
    state[el.dataset.mod] = el.checked;
    if (el.dataset.mod === "reminders" && el.checked) previewReminder();
    render();
    return;
  }
  if (el.hasAttribute("data-lead")) {
    state.lead = Number(el.value);
    previewReminder();
    return;
  }
  const field = el.dataset.field;
  if (state.draft && (field === "start" || field === "end" || field === "repeat")) {
    state.draft[field] = field === "repeat" ? el.value : Number(el.value);
    if (field === "start" && state.draft.end <= state.draft.start) state.draft.end = Math.min(state.draft.start + 30, T(23));
    render();
  }
});

body.addEventListener("keydown", (e) => {
  if (e.key === "Enter" && e.target.dataset.field === "title") {
    e.preventDefault();
    saveDraft();
  }
});

pop.addEventListener("keydown", (e) => {
  if (e.key !== "Escape") return;
  if (menu) { closeMenu(true); return; }
  if (state.page === "editor") { state.draft = null; state.page = "home"; render(); }
  else if (state.page === "modules") { state.page = "home"; render(); }
  else { state.open = false; renderMenubar(); mbItem.focus(); }
  e.stopPropagation();
});

window.addEventListener("resize", () => { closeMenu(false); applyCrops(); });

render();
