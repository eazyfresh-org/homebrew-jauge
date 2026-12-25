// Jauge Conso: copy buttons, bar animation and latest version from GitHub (nothing else is loaded).
document.addEventListener("DOMContentLoaded", () => {
  const body = document.body;
  requestAnimationFrame(() => requestAnimationFrame(() => body.classList.add("ready")));

  for (const button of document.querySelectorAll("[data-copy]")) {
    const label = button.textContent;
    button.addEventListener("click", async () => {
      const code = button.parentElement.querySelector("code");
      try {
        await navigator.clipboard.writeText(code.textContent.trim());
        button.textContent = body.dataset.copied;
      } catch {
        const range = document.createRange();
        range.selectNodeContents(code);
        getSelection().removeAllRanges();
        getSelection().addRange(range);
      }
      setTimeout(() => { button.textContent = label; }, 1600);
    });
  }

  const target = document.querySelector("[data-version]");
  if (!target) return;
  fetch("https://api.github.com/repos/eazyfresh-org/homebrew-jauge/releases/latest", { headers: { Accept: "application/vnd.github+json" } })
    .then((r) => (r.ok ? r.json() : null))
    .then((release) => {
      const tag = release && typeof release.tag_name === "string" ? release.tag_name.replace(/^v/, "") : "";
      if (/^\d+\.\d+\.\d+$/.test(tag)) target.textContent = body.dataset.versionLabel.replace("{v}", tag);
    })
    .catch(() => {});
});
