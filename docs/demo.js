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

// Printable keys from the macOS U.S., Georgian QWERTY, and Russian layouts.
// A space in the Georgian Shift row marks a key with no assigned character.
const keyCodes = [
  "Backquote", ...Array.from("1234567890", (digit) => "Digit" + digit), "Minus", "Equal",
  ...Array.from("QWERTYUIOP", (letter) => "Key" + letter), "BracketLeft", "BracketRight", "Backslash",
  ...Array.from("ASDFGHJKL", (letter) => "Key" + letter), "Semicolon", "Quote",
  ...Array.from("ZXCVBNM", (letter) => "Key" + letter), "Comma", "Period", "Slash", "IntlBackslash",
];
const layoutCharacters = {
  EN: [
    "\u00601234567890-=" + "qwertyuiop[]\\" + "asdfghjkl;'" + "zxcvbnm,./§",
    "~!@#$%^&*()_+" + "QWERTYUIOP{}|" + 'ASDFGHJKL:"' + "ZXCVBNM<>?±",
  ],
  GE: [
    "„1234567890-=" + "ქწერტყუიოპ[]\\" + "ასდფგჰჯკლ;'" + "ზხცვბნმ,./§",
    "“!@#$%^&*()_+" + " ჭ ღთ   \u0060~{}|" + ' შ    ჟ  :"' + "ძ ჩ    <>?±",
  ],
  RU: [
    "]1234567890-=" + "йцукенгшщзхъё" + "фывапролджэ" + "ячсмитьбю/>",
    '[!"№%:,.;()_+' + "ЙЦУКЕНГШЩЗХЪЁ" + "ФЫВАПРОЛДЖЭ" + "ЯЧСМИТЬБЮ?<",
  ],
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
let insertingLayoutText = false;

function layoutCharacter(layout, position, shifted, capsLock = false) {
  const character = layoutCharacters[layout][Number(shifted)][position].trim();
  return capsLock && layout !== "GE" ? character.toUpperCase() : character;
}

function mapTypedText(text) {
  const layout = chats[chatButtons[activeChat].dataset.chat].code;
  return Array.from(text, (character) => {
    // Without a physical key code, map only letters from the three demo
    // alphabets. A virtual keyboard's punctuation is already literal.
    const sourceLayout = /^[a-z]$/i.test(character) ? "EN"
      : /^[а-яё]$/i.test(character) ? "RU"
      : /^[ა-ჰ]$/.test(character) ? "GE"
      : null;
    if (!sourceLayout || sourceLayout === layout) return character;

    const [plain, shifted] = layoutCharacters[sourceLayout];
    const plainPosition = plain.indexOf(character);
    if (plainPosition !== -1) return layoutCharacter(layout, plainPosition, false);
    return layoutCharacter(layout, shifted.indexOf(character), true);
  }).join("");
}

function insertLayoutText(text) {
  if (!text) return;

  insertingLayoutText = true;
  try {
    // Use a browser edit when available so mapped typing joins the native undo history.
    if (!document.execCommand("insertText", false, text)) {
      messageDraft.setRangeText(text, messageDraft.selectionStart, messageDraft.selectionEnd, "end");
      messageDraft.dispatchEvent(new InputEvent("input", { bubbles: true, inputType: "insertText", data: text }));
    }
  } finally {
    insertingLayoutText = false;
  }
}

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
  messageDraft.lang = chat.language;
  if (announce) announcement.textContent = chat.name + " · " + chat.layout;
}

function typeSampleReply() {
  if (userDrafts.has(activeChat)) return;

  const chat = chats[chatButtons[activeChat].dataset.chat];
  const letters = Array.from(chat.reply);
  let index = 0;
  function typeLetter() {
    if (mode !== "auto" || document.activeElement === messageDraft) return;
    messageDraft.value += letters[index++];
    if (index < letters.length) typingTimer = setTimeout(typeLetter, typingDelay);
  }

  typingTimer = setTimeout(typeLetter, 450);
}

function advanceChat() {
  if (document.activeElement === messageDraft) {
    takeControl();
    return;
  }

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
    button.focus({ preventScroll: true });
    takeControl();
    showChat(index, true);
  });
});

messageDraft.addEventListener("keydown", (event) => {
  if (event.isComposing || event.ctrlKey || event.metaKey || event.altKey || event.key.length !== 1) return;

  const position = keyCodes.indexOf(event.code);
  if (position === -1) return;

  const layout = chats[chatButtons[activeChat].dataset.chat].code;
  const text = layoutCharacter(layout, position, event.shiftKey, event.getModifierState("CapsLock"));
  if (layout === "EN" && text === event.key) return;

  event.preventDefault();
  insertLayoutText(text);
});

messageDraft.addEventListener("beforeinput", (event) => {
  // Virtual keyboards may send a character with no physical key code.
  if (insertingLayoutText || !event.cancelable || event.isComposing || event.inputType !== "insertText" || !event.data) return;

  const text = mapTypedText(event.data);
  if (text === event.data) return;

  event.preventDefault();
  insertLayoutText(text);
});

messageDraft.addEventListener("input", (event) => {
  takeControl();
  // Some browser edits are only observable once the text has been inserted.
  if (!insertingLayoutText && !event.isComposing && event.inputType === "insertText" && event.data) {
    const end = messageDraft.selectionStart;
    const start = end - event.data.length;
    const text = mapTypedText(event.data);
    if (text !== event.data && start >= 0 && messageDraft.value.slice(start, end) === event.data) {
      messageDraft.setRangeText(text, start, end, "end");
    }
  }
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
  playback.focus({ preventScroll: true });
  if (mode === "auto") takeControl();
  else startAutoplay(true);
});

document.querySelectorAll("[data-context-demo]").forEach((example) => {
  const choices = example.querySelectorAll("button");
  const activeContext = example.querySelector("[data-active-context]");
  const activeLayout = example.querySelector("[data-active-layout]");
  example.querySelector('[role="group"]').hidden = false;

  choices.forEach((choice) => {
    choice.addEventListener("click", () => {
      if (choice.getAttribute("aria-pressed") === "true") return;

      example.querySelector('[aria-pressed="true"]').setAttribute("aria-pressed", "false");
      choice.setAttribute("aria-pressed", "true");
      activeContext.textContent = choice.dataset.context;
      activeLayout.dataset.layout = choice.dataset.code;
      activeLayout.textContent = choice.dataset.layoutName;
    });
  });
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
