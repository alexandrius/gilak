const options = document.querySelector(".demo-options");
const output = document.querySelector(".demo-output");
const demoCode = document.querySelector("#demo-code");
const demoLayout = document.querySelector("#demo-layout");
const demoContext = document.querySelector("#demo-context");

options.hidden = false;
options.addEventListener("click", (event) => {
  const choice = event.target.closest("button");
  if (!choice || choice.getAttribute("aria-pressed") === "true") return;

  options.querySelector('[aria-pressed="true"]').setAttribute("aria-pressed", "false");
  choice.setAttribute("aria-pressed", "true");
  const { code, layout, context } = choice.dataset;
  output.dataset.code = code;
  demoCode.textContent = code;
  demoLayout.textContent = layout;
  demoContext.textContent = context;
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
