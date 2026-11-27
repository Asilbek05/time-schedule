"use strict";

const days = [
  {
    title: "Kun rejasi",
    date: "Dushanba, 11-may",
    tasks: [
      { title: "Suhbatga tayyorgarlik", detail: "09:00 – 10:00 · Ish", done: true },
      { title: "Ingliz tili", detail: "13:00 – 13:45 · O‘qish", color: "blue", done: true },
      { title: "Mashg‘ulot", detail: "18:00 – 19:00 · Shaxsiy", color: "green", done: false },
    ],
  },
  {
    title: "Bugungi reja",
    date: "Seshanba, 12-may",
    tasks: [
      { title: "Kun rejasini tuzish", detail: "09:00 – 09:30 · Ish", done: true },
      { title: "Loyiha ustida ishlash", detail: "09:30 – 11:00 · Ish", current: true, done: false },
      { title: "Sayr va tanaffus", detail: "11:00 – 11:30 · Shaxsiy", color: "green", done: false },
    ],
  },
  {
    title: "Kun rejasi",
    date: "Chorshanba, 13-may",
    tasks: [
      { title: "Haftalik hisobot", detail: "09:00 – 10:30 · Ish", done: false },
      { title: "Tushlik", detail: "12:00 – 12:45 · Tanaffus", color: "orange", done: false },
      { title: "Kitob o‘qish", detail: "19:00 – 19:40 · O‘qish", color: "blue", done: false },
    ],
  },
];

const title = document.querySelector("#demo-title");
const date = document.querySelector("#demo-date");
const previousDay = document.querySelector("#day-prev");
const nextDay = document.querySelector("#day-next");
const list = document.querySelector("#demo-tasks");
const progress = document.querySelector("#demo-progress");
const count = document.querySelector("#demo-count");
let selectedDay = 1;

function updateProgress(tasks) {
  const completed = tasks.filter((task) => task.done).length;
  progress.max = tasks.length;
  progress.value = completed;
  count.textContent = `${completed} / ${tasks.length} bajarildi`;
}

function renderDay() {
  const day = days[selectedDay];
  title.textContent = day.title;
  date.textContent = day.date;
  previousDay.disabled = selectedDay === 0;
  nextDay.disabled = selectedDay === days.length - 1;

  const rows = day.tasks.map((task) => {
    const row = document.createElement("li");
    row.className = "demo-task";
    const stripe = document.createElement("span");
    stripe.className = "task-stripe";
    if (task.color) stripe.dataset.color = task.color;
    const copy = document.createElement("span");
    copy.className = "task-copy";
    const taskTitle = document.createElement("strong");
    taskTitle.textContent = task.title;
    const detail = document.createElement("small");
    detail.textContent = task.detail;
    copy.append(taskTitle, detail);

    const button = document.createElement("button");
    button.className = "task-toggle";
    button.type = "button";
    button.setAttribute("aria-label", `Bajarildi deb belgilash: ${task.title}`);
    const check = document.createElement("span");
    check.className = "task-check";
    check.setAttribute("aria-hidden", "true");
    button.append(check);

    function updateTask() {
      row.classList.toggle("is-done", task.done);
      row.classList.toggle("is-current", Boolean(task.current) && !task.done);
      button.setAttribute("aria-pressed", String(task.done));
    }

    button.addEventListener("click", () => {
      task.done = !task.done;
      updateTask();
      updateProgress(day.tasks);
    });
    row.append(stripe, copy, button);
    updateTask();
    return row;
  });

  list.replaceChildren(...rows);
  updateProgress(day.tasks);
}

previousDay.addEventListener("click", () => {
  if (selectedDay > 0) {
    selectedDay -= 1;
    renderDay();
  }
});
nextDay.addEventListener("click", () => {
  if (selectedDay < days.length - 1) {
    selectedDay += 1;
    renderDay();
  }
});

const duration = 25 * 60 * 1000;
const time = document.querySelector("#focus-time");
const focus = document.querySelector("#focus-button");
const focusText = focus.querySelector("span");
let remaining = duration;
let deadline = null;
let interval;

function updateTimer() {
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
  time.textContent = `${minutesText}:${secondsText}`;
  focus.classList.toggle("is-running", deadline !== null);
  focusText.textContent = deadline !== null ? "Pauza" : remaining === duration || remaining === 0 ? "Boshlash" : "Davom etish";
}

focus.addEventListener("click", () => {
  if (deadline === null) {
    if (remaining === 0) remaining = duration;
    deadline = Date.now() + remaining;
    interval = window.setInterval(updateTimer, 250);
  } else {
    remaining = Math.max(0, deadline - Date.now());
    deadline = null;
    window.clearInterval(interval);
  }
  updateTimer();
});

renderDay();
document.querySelectorAll("[data-demo-controls]").forEach((control) => { control.hidden = false; });
