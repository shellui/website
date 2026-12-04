(function () {
  const html = document.documentElement;
  const toggles = document.querySelectorAll(".theme-toggle");
  const embedded = window.parent !== window;

  function applyTheme(mode) {
    const isDark = mode === "dark";
    html.classList.toggle("dark", isDark);
    html.style.colorScheme = isDark ? "dark" : "light";
    const themeColor = document.querySelector('meta[name="theme-color"]');
    if (themeColor) {
      themeColor.setAttribute("content", isDark ? "#030712" : "#ffffff");
    }
    if (!embedded) {
      localStorage.setItem("theme", mode);
    }
    toggles.forEach((toggle) => {
      toggle.setAttribute(
        "aria-label",
        isDark ? "Switch to light mode" : "Switch to dark mode",
      );
    });
  }

  function getInitialTheme() {
    const stored = localStorage.getItem("theme");
    if (stored) return stored;
    return window.matchMedia("(prefers-color-scheme: dark)").matches
      ? "dark"
      : "light";
  }

  // Same resolution order as the SDK resolveParentTargetOrigin.
  function resolveParentTargetOrigin() {
    if (window.parent === window) return window.location.origin;
    try {
      const parentOrigin = window.parent.location.origin;
      if (
        typeof parentOrigin === "string" &&
        parentOrigin &&
        parentOrigin !== "null"
      ) {
        return parentOrigin;
      }
    } catch {
      // Cross-origin parent. Fall through to ancestorOrigins and referrer.
    }
    const ancestors = document.location.ancestorOrigins;
    const ancestorOrigin = ancestors?.[0];
    if (ancestorOrigin) return ancestorOrigin;
    if (document.referrer) {
      try {
        return new URL(document.referrer).origin;
      } catch {
        // Ignore a referrer that is not a URL.
      }
    }
    return null;
  }

  function isConcreteOrigin(origin) {
    return (
      typeof origin === "string" &&
      origin !== "" &&
      origin !== "*" &&
      origin !== "null"
    );
  }

  function sendColorSchemeToShell(colorScheme) {
    if (!embedded) return;
    const targetOrigin = resolveParentTargetOrigin();
    if (!isConcreteOrigin(targetOrigin)) return;
    parent.postMessage(
      {
        type: "SHELLUI_SETTINGS_UPDATED",
        payload: {
          settings: {
            appearance: { colorScheme },
          },
        },
      },
      targetOrigin,
    );
  }

  function setTheme(theme, event) {
    const prefersReducedMotion = window.matchMedia(
      "(prefers-reduced-motion: reduce)",
    ).matches;

    const apply = () => {
      applyTheme(theme);
      if (embedded) {
        sendColorSchemeToShell(theme);
      }
    };

    if (
      embedded ||
      !document.startViewTransition ||
      prefersReducedMotion
    ) {
      apply();
      return;
    }

    if (event) {
      html.style.setProperty("--x", `${event.clientX}px`);
      html.style.setProperty("--y", `${event.clientY}px`);
    }

    document.startViewTransition(apply);
  }

  function toggleTheme(event) {
    const next = html.classList.contains("dark") ? "light" : "dark";
    setTheme(next, event);
  }

  function initEmbeddedTheme() {
    const shell = window.shellui;
    if (!shell) return;

    const syncFromShell = (theme) => {
      if (theme?.mode) applyTheme(theme.mode);
    };

    shell.on("theme", syncFromShell);

    if (shell.initialized) {
      syncFromShell(shell.theme);
    } else {
      shell.ready.then(() => syncFromShell(shell.theme));
    }
  }

  if (embedded) {
    initEmbeddedTheme();
  } else {
    applyTheme(getInitialTheme());

    window
      .matchMedia("(prefers-color-scheme: dark)")
      .addEventListener("change", (event) => {
        if (!localStorage.getItem("theme")) {
          applyTheme(event.matches ? "dark" : "light");
        }
      });
  }

  toggles.forEach((toggle) => {
    toggle.addEventListener("click", toggleTheme);
  });
})();

const observer = new IntersectionObserver(
  (entries) => {
    entries.forEach((entry) => {
      if (entry.isIntersecting) {
        entry.target.classList.add("visible");
      }
    });
  },
  { threshold: 0.1, rootMargin: "0px 0px -50px 0px" },
);

document.querySelectorAll(".animate-on-scroll").forEach((el) => {
  observer.observe(el);
});

function copyText(text) {
  const write = async () => {
    if (navigator.clipboard?.writeText) {
      await navigator.clipboard.writeText(text);
      return;
    }
    throw new Error("clipboard unavailable");
  };
  return write().catch(() => {
    const field = document.createElement("textarea");
    field.value = text;
    field.setAttribute("readonly", "");
    field.style.position = "fixed";
    field.style.left = "-9999px";
    document.body.appendChild(field);
    field.select();
    try {
      document.execCommand("copy");
    } finally {
      document.body.removeChild(field);
    }
  });
}

function markCopied(button) {
  const label = button.querySelector("[data-copy-label]");
  const status = document.querySelector("[data-copy-status]");
  const idle = button.getAttribute("data-copy-idle") || label?.textContent || "Copy";
  button.setAttribute("data-copy-idle", idle);
  const idleAria = button.getAttribute("data-copy-aria") || button.getAttribute("aria-label") || "Copy agent prompt";
  button.setAttribute("data-copy-aria", idleAria);
  button.setAttribute("aria-label", "Copied to clipboard");
  if (label) label.textContent = "Copied";
  if (status) status.textContent = "Copied";
  button.setAttribute("data-copied", "");
  clearTimeout(Number(button.getAttribute("data-copy-timer") || 0));
  const timer = setTimeout(() => {
    button.setAttribute("aria-label", idleAria);
    if (label) label.textContent = idle;
    if (status) status.textContent = "";
    button.removeAttribute("data-copied");
  }, 2000);
  button.setAttribute("data-copy-timer", String(timer));
}

function copyButtonFromEvent(event) {
  let node = event.target;
  if (node && node.nodeType === 3) node = node.parentElement;
  if (!node || typeof node.closest !== "function") return null;
  return node.closest("[data-copy]");
}

function handleCopyButton(button) {
  if (!button) return;
  const text = button.getAttribute("data-copy") || "";
  if (!text) return;
  markCopied(button);
  copyText(text).catch(() => {});
}

window.shelluiCopyPrompt = function (button) {
  handleCopyButton(button);
};

document.addEventListener(
  "click",
  (event) => {
    handleCopyButton(copyButtonFromEvent(event));
  },
  true,
);

const frameworkPicker = document.querySelector("[data-framework-picker]");
if (frameworkPicker) {
  const commandNode = frameworkPicker.querySelector("[data-init-command]");
  frameworkPicker.addEventListener("change", (event) => {
    const input = event.target;
    if (!(input instanceof HTMLInputElement)) return;
    if (!commandNode) return;
    const command = input.getAttribute("data-command");
    if (command) commandNode.textContent = command;
  });
}

// Shuffle agent marks per page load so no agent gets a fixed first spot.
document.querySelectorAll("[data-shuffle]").forEach((list) => {
  const items = [...list.children];
  for (let i = items.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [items[i], items[j]] = [items[j], items[i]];
  }
  list.append(...items);
});
