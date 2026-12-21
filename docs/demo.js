const chats = {
  studio: {
    name: "Studio", code: "EN", layout: "U.S. English", language: "en",
    messages: ["Are we still meeting at ten?", "Yes! I’ll bring the notes."],
    reply: "I’ll share the agenda, too.",
  },
  family: {
    name: "Family", code: "GE", layout: "Georgian – QWERTY", language: "ka",
    messages: ["კვირას მოხვალ?", "კი, შუადღისთვის მოვალ."],
    reply: "წამოსვლამდე მოგწერ.",
  },
  weekend: {
    name: "Weekend", code: "RU", layout: "Russian", language: "ru",
    messages: ["Встретимся в парке в субботу?", "Да, буду там к трём!"],
    reply: "Захвачу кофе для нас.",
  },
};

const demo = document.querySelector(".chat-demo");
const chatList = demo.querySelector(".chat-list");
const chatButtons = [...chatList.querySelectorAll("button")];
const chatName = demo.querySelector("#chat-name");
const messages = demo.querySelector("#messages");
const layoutName = demo.querySelector("#layout-name");
const composer = demo.querySelector(".composer");
const messageDraft = demo.querySelector("#message-draft");
const playback = demo.querySelector("#playback-button");
const playbackState = demo.querySelector("#playback-state");
const announcement = demo.querySelector("#demo-announcement");

const switchDelay = 4800;
const idleDelay = 30000;
const typingDelay = 75;
const userDrafts = new Map();
let activeChat = 0;
let timer;
let typingTimer;
let mode;

function showChat(index, announce = false) {
  if (index !== activeChat) messageDraft.value = userDrafts.get(index) ?? "";
  activeChat = index;
  const chat = chats[chatButtons[index].dataset.chat];
  chatButtons.forEach((button, position) => {
    button.setAttribute("aria-pressed", String(position === index));
  });
  chatName.textContent = chat.name;
  messages.lang = chat.language;
  messages.querySelector(".incoming").textContent = chat.messages[0];
  messages.querySelector(".outgoing").textContent = chat.messages[1];
  layoutName.dataset.layout = chat.code;
  layoutName.textContent = chat.layout;
  if (announce) announcement.textContent = chat.name + " · " + chat.layout;
}

function typeSampleReply() {
  if (userDrafts.has(activeChat)) return;

  const chat = chats[chatButtons[activeChat].dataset.chat];
  const letters = Array.from(chat.reply);
  let index = 0;
  function typeLetter() {
    messageDraft.value += letters[index++];
    if (index < letters.length) typingTimer = setTimeout(typeLetter, typingDelay);
  }

  typingTimer = setTimeout(typeLetter, 450);
}

function advanceChat() {
  showChat((activeChat + 1) % chatButtons.length);
  typeSampleReply();
  timer = setTimeout(advanceChat, switchDelay);
}

function startAutoplay(advanceNow = false) {
  clearTimeout(timer);
  clearTimeout(typingTimer);
  mode = "auto";
  playbackState.textContent = "Autoplay";
  playback.textContent = "Pause for 30s";
  if (advanceNow) {
    advanceChat();
  } else {
    typeSampleReply();
    timer = setTimeout(advanceChat, switchDelay);
  }
}

function takeControl() {
  if (mode === "reduced-motion") return;

  clearTimeout(timer);
  clearTimeout(typingTimer);
  mode = "manual";
  playbackState.textContent = "Your turn";
  playback.textContent = "Resume autoplay";
  if (document.activeElement !== messageDraft) {
    timer = setTimeout(() => startAutoplay(true), idleDelay);
  }
}

chatList.hidden = false;
composer.hidden = false;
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

messageDraft.addEventListener("input", () => {
  takeControl();
  userDrafts.set(activeChat, messageDraft.value);
});
messageDraft.addEventListener("blur", () => {
  if (mode === "manual") takeControl();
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
