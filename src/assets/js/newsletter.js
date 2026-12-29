(function () {
  const EMAIL_RE = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;
  const TURNSTILE_SRC =
    "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit";
  const TOKEN_WAIT_MS = 8000;
  const MESSAGES = {
    sending: "Sending...",
    sent: "Check your inbox and click the link to confirm.",
    invalid: "Enter a valid email address.",
    rate_limited: "Too many sign-ups from here. Try again in an hour.",
    unavailable: "Sign-up is unavailable right now. Try again later.",
    error: "Could not sign you up right now. Try again later.",
  };

  const widgets = new WeakMap();
  let scriptPromise = null;
  let themeObserver = null;

  function currentTheme() {
    return document.documentElement.classList.contains("dark") ? "dark" : "light";
  }

  function currentLanguage() {
    const lang = String(document.documentElement.lang || "en")
      .trim()
      .toLowerCase()
      .slice(0, 2);
    return lang || "en";
  }

  function loadTurnstile() {
    if (window.turnstile) return Promise.resolve(window.turnstile);
    if (scriptPromise) return scriptPromise;
    scriptPromise = new Promise((resolve, reject) => {
      const script = document.createElement("script");
      script.src = TURNSTILE_SRC;
      script.async = true;
      script.onload = () => {
        if (window.turnstile) resolve(window.turnstile);
        else reject(new Error("turnstile_missing"));
      };
      script.onerror = () => reject(new Error("turnstile_load_failed"));
      document.head.appendChild(script);
    });
    return scriptPromise;
  }

  function renderWidget(form) {
    const sitekey = form.dataset.turnstileSitekey;
    const slot = form.querySelector("[data-turnstile]");
    if (!sitekey || !slot || !window.turnstile) return;
    const previous = widgets.get(form);
    if (previous != null) {
      try {
        window.turnstile.remove(previous);
      } catch {
        slot.replaceChildren();
      }
    }
    const widgetId = window.turnstile.render(slot, {
      sitekey,
      theme: currentTheme(),
      language: currentLanguage(),
      size: "flexible",
      appearance: "interaction-only",
    });
    widgets.set(form, widgetId);
  }

  function resetWidget(form) {
    const widgetId = widgets.get(form);
    if (widgetId == null || !window.turnstile) return;
    try {
      window.turnstile.reset(widgetId);
    } catch {
      renderWidget(form);
    }
  }

  function readToken(form) {
    const widgetId = widgets.get(form);
    if (widgetId == null || !window.turnstile) return "";
    try {
      return String(window.turnstile.getResponse(widgetId) || "");
    } catch {
      return "";
    }
  }

  function waitForToken(form) {
    const current = readToken(form);
    if (current) return Promise.resolve(current);
    return new Promise((resolve) => {
      const started = Date.now();
      const timer = window.setInterval(() => {
        const token = readToken(form);
        if (token || Date.now() - started >= TOKEN_WAIT_MS) {
          window.clearInterval(timer);
          resolve(token);
        }
      }, 100);
    });
  }

  function watchTheme(forms) {
    if (themeObserver) return;
    themeObserver = new MutationObserver(() => {
      forms.forEach((form) => {
        if (form.dataset.turnstileSitekey) renderWidget(form);
      });
    });
    themeObserver.observe(document.documentElement, {
      attributes: true,
      attributeFilter: ["class"],
    });
  }

  function setup(form) {
    const input = form.querySelector('input[name="email"]');
    const firstName = form.querySelector('input[name="first_name"]');
    const honeypot = form.querySelector('input[name="website"]');
    const button = form.querySelector('button[type="submit"]');
    const status = form.querySelector('[role="status"]');
    const turnstileOn = Boolean(form.dataset.turnstileSitekey);

    function show(key) {
      const failed = key !== "sending" && key !== "sent";
      status.textContent = MESSAGES[key];
      status.classList.toggle("text-muted-foreground", key === "sending");
      status.classList.toggle("text-foreground", key === "sent");
      status.classList.toggle("text-red-600", failed);
      status.classList.toggle("dark:text-red-400", failed);
      input.setAttribute("aria-invalid", key === "invalid" ? "true" : "false");
    }

    form.addEventListener("submit", async (event) => {
      event.preventDefault();
      if (button.disabled) return;
      const email = input.value.trim();
      if (!EMAIL_RE.test(email)) {
        show("invalid");
        input.focus();
        return;
      }
      const metadata = {};
      form.querySelectorAll("[data-meta]").forEach((field) => {
        const value = field.value.trim().slice(0, 2000);
        if (value) metadata[field.dataset.meta] = value;
      });
      button.disabled = true;
      show("sending");
      try {
        let turnstileToken = "";
        if (turnstileOn) {
          try {
            await loadTurnstile();
            if (widgets.get(form) == null) renderWidget(form);
            turnstileToken = await waitForToken(form);
          } catch {
            show("unavailable");
            return;
          }
          if (!turnstileToken) {
            show("error");
            resetWidget(form);
            return;
          }
        }
        const response = await fetch(form.action, {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            email,
            website: honeypot ? honeypot.value : "",
            ...(firstName && firstName.value.trim()
              ? { first_name: firstName.value.trim() }
              : {}),
            ...(Object.keys(metadata).length ? { metadata } : {}),
            ...(turnstileToken ? { turnstile_token: turnstileToken } : {}),
          }),
          credentials: "omit",
        });
        if (response.status === 202) {
          show("sent");
          form.reset();
          resetWidget(form);
          return;
        }
        const body = await response.json().catch(() => ({}));
        if (response.status === 429 || body.error_code === "rate_limited") {
          show("rate_limited");
        } else if (body.error_code === "validation_failed") show("invalid");
        else if (
          body.error_code === "newsletter_unavailable" ||
          body.error_code === "turnstile_unavailable"
        ) {
          show("unavailable");
        } else show("error");
        resetWidget(form);
      } catch {
        show("error");
        resetWidget(form);
      } finally {
        button.disabled = false;
      }
    });
  }

  const forms = [...document.querySelectorAll("form.newsletter-form")];
  forms.forEach(setup);

  const protectedForms = forms.filter((form) => form.dataset.turnstileSitekey);
  if (!protectedForms.length) return;

  loadTurnstile()
    .then(() => {
      protectedForms.forEach(renderWidget);
      watchTheme(protectedForms);
    })
    .catch(() => {
      // Submit still tries to load the script and shows the form error state.
    });
})();
