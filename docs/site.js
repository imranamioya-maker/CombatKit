const theme = document.querySelector("#theme");
const root = document.documentElement;
const systemTheme = matchMedia("(prefers-color-scheme: dark)");

try {
  root.dataset.theme = localStorage.getItem("combatkit-theme") ?? "";
} catch {
  // The system theme also works when storage is unavailable.
}

function updateLabel() {
  const dark = root.dataset.theme ? root.dataset.theme === "dark" : systemTheme.matches;
  theme.textContent = dark ? "Light theme" : "Dark theme";
}

theme.addEventListener("click", () => {
  const dark = root.dataset.theme ? root.dataset.theme === "dark" : systemTheme.matches;
  root.dataset.theme = dark ? "light" : "dark";
  try {
    localStorage.setItem("combatkit-theme", root.dataset.theme);
  } catch {
    // Keep the selection active for this page.
  }
  updateLabel();
});
systemTheme.addEventListener("change", updateLabel);
updateLabel();
theme.hidden = false;
