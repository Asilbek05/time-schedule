"use strict";

const planner = document.querySelector("#planner-panel");
const focusPanel = document.querySelector("#focus-panel");
const moduleWindow = document.querySelector("#module-window");
const moduleButton = document.querySelector("#modules-button");
const powerSwitch = document.querySelector("#module-power");
const plannerSwitch = document.querySelector("#module-planner");
const focusSwitch = document.querySelector("#module-focus");
const reminderSwitch = document.querySelector("#module-reminders");
const lead = document.querySelector("#lead-row");
const paused = document.querySelector("#demo-paused");
const noModules = document.querySelector("#demo-no-modules");
const week = document.querySelector("#demo-week");
const title = document.querySelector("#demo-title");
const date = document.querySelector("#demo-date");
const tasks = document.querySelector("#demo-tasks");
const completed = document.querySelector("#demo-completed");
const empty = document.querySelector("#demo-empty-day");
const time = document.querySelector("#focus-time");
const focusButton = document.querySelector("#focus-button");
const focusText = focusButton.querySelector("span");

const today = 4;
const weekdays = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"];
const days = [
  [{title: "Weekly planning", time: "9:00–9:30 AM · Work · Weekly", done: true}],
  [{title: "Read a chapter", time: "10:00–10:45 AM · Study", done: true}],
  [],
  [{title: "Prepare notes", time: "2:00–3:00 PM · Work", done: true}],
  Array.from(tasks.children, (row) => ({
    title: row.querySelector("strong").textContent,
    time: row.querySelector("small").textContent,
    done: row.classList.contains("is-done"),
    current: row.classList.contains("is-current"),
    personal: row.querySelector(".task-stripe").classList.contains("personal"),
  })),
  [{title: "Walk the coast", time: "10:00–11:00 AM · Personal", personal: true}],
  [],
];

let selected = today;
const dateLabel = (index) => weekdays[index] + ", November " + (23 + index);

function updateProgress(day) {
  if (day.length === 0) {
    completed.textContent = "";
    return;
  }
  completed.textContent = day.filter((task) => task.done).length + " of " + day.length + " complete";
}

function renderDay() {
  const day = days[selected];
  title.textContent = selected === today ? "Today" : "Daily plan";
  date.textContent = dateLabel(selected);
  week.querySelectorAll("button").forEach((button, index) => {
    button.setAttribute("aria-pressed", String(selected === index));
  });
  tasks.replaceChildren(...day.map((task) => renderTask(task, day)));
  tasks.hidden = day.length === 0;
  empty.hidden = day.length !== 0;
  updateProgress(day);
}

function renderTask(task, day) {
  const row = document.createElement("li");
  row.className = "demo-task";
  const stripe = document.createElement("span");
  stripe.className = task.personal ? "task-stripe personal" : "task-stripe";
  const copy = document.createElement("span");
  copy.className = "task-copy";
  const taskTitle = document.createElement("strong");
  taskTitle.textContent = task.title;
  const detail = document.createElement("small");
  detail.textContent = task.time;
  copy.append(taskTitle, detail);
  const button = document.createElement("button");
  button.className = "task-toggle";
  button.type = "button";
  button.setAttribute("aria-label", "Mark " + task.title + " complete");
  const check = document.createElement("span");
  check.className = "task-check";
  check.setAttribute("aria-hidden", "true");
  button.append(check);
  function showState() {
    row.classList.toggle("is-done", Boolean(task.done));
    row.classList.toggle("is-current", Boolean(task.current) && !task.done);
    button.setAttribute("aria-pressed", String(Boolean(task.done)));
  }
  button.addEventListener("click", () => {
    task.done = !task.done;
    showState();
    updateProgress(day);
  });
  row.append(stripe, copy, button);
  showState();
  return row;
}

days.forEach((day, index) => {
  const button = document.createElement("button");
  button.type = "button";
  button.className = day.length ? "day-button has-blocks" : "day-button";
  button.setAttribute("aria-label", dateLabel(index));
  const name = document.createElement("span");
  name.textContent = weekdays[index].slice(0, 3);
  const number = document.createElement("strong");
  number.textContent = String(23 + index);
  const dot = document.createElement("i");
  dot.className = "day-dot";
  dot.setAttribute("aria-hidden", "true");
  button.append(name, number, dot);
  button.addEventListener("click", () => {
    selected = index;
    renderDay();
  });
  week.append(button);
});
renderDay();
week.hidden = false;

const duration = 25 * 60 * 1000;
let remaining = duration;
let deadline = null;
let interval;

function renderTimer() {
  if (deadline !== null) {
    remaining = Math.max(0, deadline - Date.now());
    if (remaining === 0) {
      deadline = null;
      window.clearInterval(interval);
    }
  }
  const seconds = Math.ceil(remaining / 1000);
  const minutesText = String(Math.floor(seconds / 60)).padStart(2, "0");
  const secondsText = String(seconds % 60).padStart(2, "0");
  time.textContent = minutesText + ":" + secondsText;
  focusButton.classList.toggle("is-running", deadline !== null);
  if (deadline !== null) focusText.textContent = "Pause";
  else if (remaining > 0 && remaining < duration) focusText.textContent = "Resume";
  else focusText.textContent = "Start";
}

function pauseTimer() {
  if (deadline === null) return;
  remaining = Math.max(0, deadline - Date.now());
  deadline = null;
  window.clearInterval(interval);
  renderTimer();
}

focusButton.addEventListener("click", () => {
  if (deadline !== null) {
    pauseTimer();
    return;
  }
  if (remaining === 0) remaining = duration;
  deadline = Date.now() + remaining;
  interval = window.setInterval(renderTimer, 250);
  renderTimer();
});
focusButton.hidden = false;

function updateModules() {
  planner.hidden = !powerSwitch.checked || !plannerSwitch.checked;
  focusPanel.hidden = !powerSwitch.checked || !focusSwitch.checked;
  paused.hidden = powerSwitch.checked;
  noModules.hidden = !powerSwitch.checked || !planner.hidden || !focusPanel.hidden;
  lead.hidden = !reminderSwitch.checked;
  lead.querySelector("select").disabled = !plannerSwitch.checked;
  if (focusPanel.hidden) pauseTimer();
}

[powerSwitch, plannerSwitch, focusSwitch, reminderSwitch].forEach((control) => {
  control.disabled = false;
  control.addEventListener("change", updateModules);
});
document.querySelector("#demo-resume").addEventListener("click", () => {
  powerSwitch.checked = true;
  updateModules();
  moduleButton.focus();
});

function showModules(show) {
  moduleWindow.hidden = !show;
  moduleButton.setAttribute("aria-expanded", String(show));
}
moduleButton.hidden = false;
moduleButton.addEventListener("click", () => showModules(moduleWindow.hidden));
showModules(!window.matchMedia("(max-width: 44rem)").matches);
updateModules();

if (window.location.protocol === "file:") {
  const hostedInstaller = "https://dayline-mac-planner.flaredcart16.chatgpt.site/Dayline.dmg";
  document.querySelectorAll("[data-download]").forEach((link) => {
    link.href = hostedInstaller;
    link.removeAttribute("download");
  });
  document.querySelector("[data-local-note]").hidden = false;
}
