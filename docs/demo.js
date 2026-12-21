const chats = {
  studio: {
    name: "Studio", code: "EN", layout: "U.S. English", language: "en",
    messages: ["Are we still meeting at ten?", "Yes! I’ll bring the notes."],
    keys: ["qwertyuiop", "asdfghjkl", "zxcvbnm"],
  },
  family: {
    name: "Family", code: "GE", layout: "Georgian – QWERTY", language: "ka",
    messages: ["კვირას მოხვალ?", "კი, შუადღისთვის მოვალ."],
    keys: ["ქწერტყუიოპ", "ასდფგჰჯკლ", "ზხცვბნმ"],
  },
  weekend: {
    name: "Weekend", code: "RU", layout: "Russian", language: "ru",
    messages: ["Встретимся в парке в субботу?", "Да, буду там к трём!"],
    keys: ["йцукенгшщзхъ", "фывапролджэ", "ячсмитьбю"],
  },
};

const demo = document.querySelector(".chat-demo");
const chatList = demo.querySelector(".chat-list");
const chatButtons = [...chatList.querySelectorAll("button")];
const chatName = demo.querySelector("#chat-name");
const messages = demo.querySelector("#messages");
const layoutChip = demo.querySelector(".layout-chip");
const layoutCode = demo.querySelector("#layout-code");
const layoutName = demo.querySelector("#layout-name");
const keyboard = demo.querySelector("#keyboard-rows");
const playback = demo.querySelector("#playback-button");
const playbackState = demo.querySelector("#playback-state");
const announcement = demo.querySelector("#demo-announcement");

const switchDelay = 4000;
const idleDelay = 30000;
let activeChat = 0;
let timer;
let mode;

function showChat(index, announce = false) {
  activeChat = index;
  const chat = chats[chatButtons[index].dataset.chat];
  chatButtons.forEach((button, position) => {
    button.setAttribute("aria-pressed", String(position === index));
  });
  chatName.textContent = chat.name;
  messages.lang = chat.language;
  messages.querySelector(".incoming").textContent = chat.messages[0];
  messages.querySelector(".outgoing").textContent = chat.messages[1];
  layoutChip.dataset.layout = chat.code;
  layoutCode.textContent = chat.code;
  layoutName.textContent = chat.layout;

  keyboard.replaceChildren(...chat.keys.map((row) => {
    const keys = document.createElement("div");
    keys.className = "key-row";
    keys.append(...Array.from(row, (letter) => {
      const key = document.createElement("kbd");
      key.textContent = letter;
      return key;
    }));
    return keys;
  }));
  if (announce) announcement.textContent = chat.name + " · " + chat.layout;
}

function advanceChat() {
  showChat((activeChat + 1) % chatButtons.length);
  timer = setTimeout(advanceChat, switchDelay);
}

function startAutoplay(advanceNow = false) {
  clearTimeout(timer);
  mode = "auto";
  playbackState.textContent = "Autoplay";
  playback.textContent = "Pause for 30s";
  if (advanceNow) advanceChat();
  else timer = setTimeout(advanceChat, switchDelay);
}

function takeControl() {
  if (mode === "reduced-motion") return;

  clearTimeout(timer);
  mode = "manual";
  playbackState.textContent = "Your turn";
  playback.textContent = "Resume autoplay";
  timer = setTimeout(() => startAutoplay(true), idleDelay);
}

chatList.hidden = false;
playback.hidden = false;
playbackState.hidden = false;

if (matchMedia("(prefers-reduced-motion: reduce)").matches) {
  mode = "reduced-motion";
  playbackState.textContent = "Autoplay off";
  playback.textContent = "Start autoplay";
} else {
  startAutoplay();
}

chatButtons.forEach((button, index) => {
  button.addEventListener("click", () => {
    takeControl();
    showChat(index, true);
  });
});

for (const eventName of ["pointerdown", "keydown", "focusin"]) {
  demo.addEventListener(eventName, (event) => {
    if (event.target !== playback) takeControl();
  });
}
for (const eventName of ["pointermove", "wheel"]) {
  demo.addEventListener(eventName, () => {
    if (mode === "manual") takeControl();
  }, { passive: true });
}

playback.addEventListener("click", () => {
  if (mode === "auto") takeControl();
  else startAutoplay(true);
});

const screenshotImage = document.querySelector("#screenshot-image");
const screenshotTitle = document.querySelector("#screenshot-title");
const screenshotLinks = document.querySelectorAll("#screenshot-link, #screenshot-fullsize");
const screenshotOptions = document.querySelectorAll(".screenshot-options a");

screenshotOptions.forEach((option) => {
  option.addEventListener("click", (event) => {
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;

    event.preventDefault();
    screenshotOptions.forEach((link) => link.removeAttribute("aria-current"));
    option.setAttribute("aria-current", "true");
    screenshotImage.src = option.href;
    screenshotImage.alt = option.dataset.alt;
    screenshotTitle.textContent = "Gilak " + option.dataset.view;
    screenshotLinks.forEach((link) => { link.href = option.href; });
  });
});

const copy = document.querySelector("#copy");
const copyStatus = document.querySelector("#copy-status");
if (navigator.clipboard?.writeText) {
  copy.hidden = false;
  copy.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(document.querySelector("#install-commands").textContent);
      copy.textContent = "Copied";
      copyStatus.textContent = "Install commands copied.";
    } catch {
      copy.textContent = "Copy failed";
      copyStatus.textContent = "Select the install commands and copy them manually.";
    }
  });
}
