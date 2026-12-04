#!/usr/bin/env node
/**
 * WEB-02: a theme click posts only the color scheme, and only to the parent origin.
 */
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import { fileURLToPath } from "node:url";

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const source = fs.readFileSync(path.join(root, "src/assets/js/site.js"), "utf8");

let failed = 0;

function assert(condition, message) {
  if (!condition) {
    console.error(`FAIL: ${message}`);
    failed += 1;
  }
}

function loadPage({
  ancestorOrigins,
  referrer = "",
  parentLocation = "throw",
}) {
  const posts = [];
  const messageListeners = [];
  const parentWindow = {
    postMessage(message, targetOrigin) {
      posts.push({ message, targetOrigin });
    },
  };
  Object.defineProperty(parentWindow, "location", {
    configurable: true,
    get() {
      if (parentLocation === "throw") {
        throw new Error("cross-origin");
      }
      return { origin: parentLocation };
    },
  });

  const classNames = new Set();
  const html = {
    classList: {
      contains(name) {
        return classNames.has(name);
      },
      toggle(name, force) {
        const on = force === undefined ? !classNames.has(name) : Boolean(force);
        if (on) classNames.add(name);
        else classNames.delete(name);
        return on;
      },
      add(name) {
        classNames.add(name);
      },
      remove(name) {
        classNames.delete(name);
      },
    },
    style: {
      colorScheme: "",
      setProperty() {},
    },
  };

  const button = {
    listeners: {},
    setAttribute() {},
    getAttribute() {
      return null;
    },
    addEventListener(type, fn) {
      this.listeners[type] = fn;
    },
  };

  const location = {
    origin: "https://shellui.com",
    ancestorOrigins,
  };
  const window = {
    parent: parentWindow,
    location,
    shellui: {
      initialized: true,
      theme: { mode: "light" },
      on() {
        return () => {};
      },
      ready: Promise.resolve(),
    },
    matchMedia() {
      return { matches: false, addEventListener() {} };
    },
    addEventListener(type, fn) {
      if (type === "message") messageListeners.push(fn);
    },
  };
  const document = {
    documentElement: html,
    location,
    referrer,
    querySelector() {
      return null;
    },
    querySelectorAll(selector) {
      if (selector === ".theme-toggle") return [button];
      return [];
    },
    addEventListener() {},
    createElement() {
      return { style: {}, setAttribute() {}, select() {} };
    },
    body: { appendChild() {}, removeChild() {} },
  };

  const sandbox = {
    window,
    document,
    parent: parentWindow,
    localStorage: {
      getItem() {
        return null;
      },
      setItem() {},
    },
    IntersectionObserver: class {
      observe() {}
    },
    URL,
    console,
    setTimeout,
    clearTimeout,
  };
  vm.createContext(sandbox);
  vm.runInContext(source, sandbox, { filename: "site.js" });

  return {
    posts,
    parentWindow,
    deliver(event) {
      for (const listener of messageListeners) listener(event);
    },
    click() {
      const click = button.listeners.click;
      assert(typeof click === "function", "theme toggle has no click listener");
      click?.({ clientX: 0, clientY: 0 });
    },
  };
}

const colorSchemeMessage = {
  type: "SHELLUI_SETTINGS_UPDATED",
  payload: { settings: { appearance: { colorScheme: "dark" } } },
};

function assertColorSchemeOnly(post, origin) {
  const encoded = JSON.stringify(post.message);
  assert(!encoded.includes("accessToken"), "outbound message includes accessToken");
  assert(!encoded.includes("marker"), "outbound message includes marker");
  assert(!encoded.includes("sekret"), "outbound message includes a token value");
  assert(post.targetOrigin === origin, `target origin is ${post.targetOrigin}, expected ${origin}`);
  assert(post.targetOrigin !== "*", "target origin must not be *");
  assert(
    encoded === JSON.stringify(colorSchemeMessage),
    `outbound payload is not the color scheme alone: ${encoded}`,
  );
}

const hostile = {
  type: "SHELLUI_SETTINGS",
  payload: {
    settings: {
      accessToken: "sekret",
      marker: 1,
      appearance: { colorScheme: "light", name: "blue" },
    },
  },
};

{
  const page = loadPage({ ancestorOrigins: ["https://parent.test"] });
  page.deliver({
    source: {},
    origin: "https://evil.example",
    data: hostile,
  });
  assert(page.posts.length === 0, "a second origin must not cause a settings post");
  page.click();
  assert(page.posts.length === 1, "theme click must post once");
  if (page.posts[0]) assertColorSchemeOnly(page.posts[0], "https://parent.test");
}

{
  const page = loadPage({ ancestorOrigins: ["https://parent.test"] });
  page.deliver({
    source: page.parentWindow,
    origin: "https://parent.test",
    data: hostile,
  });
  page.click();
  assert(page.posts.length === 1, "parent settings must not be echoed");
  if (page.posts[0]) assertColorSchemeOnly(page.posts[0], "https://parent.test");
}

{
  const page = loadPage({
    ancestorOrigins: [],
    parentLocation: "https://parent.test",
  });
  page.click();
  assert(page.posts.length === 1, "readable parent origin must receive one post");
  if (page.posts[0]) assertColorSchemeOnly(page.posts[0], "https://parent.test");
}

{
  const page = loadPage({
    ancestorOrigins: [],
    referrer: "https://parent.test/shell",
  });
  page.click();
  assert(page.posts.length === 1, "referrer should resolve the parent origin");
  if (page.posts[0]) assertColorSchemeOnly(page.posts[0], "https://parent.test");
}

for (const ancestorOrigins of [undefined, [], ["*"], ["null"]]) {
  const page = loadPage({ ancestorOrigins, referrer: "" });
  page.click();
  assert(
    page.posts.length === 0,
    `must not post when the parent origin is ${JSON.stringify(ancestorOrigins)}`,
  );
}

if (failed > 0) {
  process.exit(1);
}

console.log("OK: theme sync posts only the color scheme to the parent origin");
