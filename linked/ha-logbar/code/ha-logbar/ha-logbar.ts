// ha-logbar: Home Assistant system_log feed for a status bar + desktop toasts.
// stdout: one JSON object per line ({ text, tooltip, class, url }) — nothing else.
// stderr: debug output.
// Run with Node >= 22.18 (type stripping): node ha-logbar.ts
// Change the Home Assistant address: node ha-logbar.ts --set-url http://192.168.1.10:8123

import { readFileSync, appendFileSync, mkdirSync, writeFileSync, renameSync, existsSync } from "node:fs";
import { spawn } from "node:child_process";
import { homedir } from "node:os";
import { join, dirname } from "node:path";

type Config = {
  url: string;
  token: string;
  minToastLevel: string;
  ignore: string[];
  tooltipLines: number;
};

type LogData = {
  name?: string;
  message?: string[] | string;
  level?: string;
  source?: [string, number];
  timestamp?: number;
  exception?: string;
  count?: number;
  first_occurred?: number;
};

const CONFIG_PATH = join(homedir(), ".config", "ha-logbar", "config.json");
const CACHE_DIR = join(homedir(), ".cache", "ha-logbar");
const LOG_PATH = join(CACHE_DIR, "ha.log");
const ICON = "\u{F07D0}"; // 󰟐 nf-md-home_assistant
const PLACEHOLDER = "PASTE_LONG_LIVED_ACCESS_TOKEN_HERE";
const LEVELS: Record<string, number> = { DEBUG: 10, INFO: 20, WARNING: 30, ERROR: 40, CRITICAL: 50, FATAL: 50 };

const debug = (...a: unknown[]) => console.error("[ha-logbar]", ...a);
const levelNum = (l: string | undefined) => LEVELS[(l ?? "").toUpperCase()] ?? 0;

// ---------- state ----------
let connected = false;
let status = "starting";
let unseen = 0;
let worst = 0; // numeric level of worst unseen entry
let worstName = "";
const recent: string[] = []; // newest first
let cfg: Config | null = null;

// ---------- config ----------
function loadConfig(): Config | null {
  try {
    const raw = JSON.parse(readFileSync(CONFIG_PATH, "utf8"));
    if (!raw.url || !raw.token) throw new Error("url and token are required");
    return {
      url: String(raw.url),
      token: String(raw.token),
      minToastLevel: String(raw.minToastLevel ?? "WARNING").toUpperCase(),
      ignore: Array.isArray(raw.ignore) ? raw.ignore.map(String) : [],
      tooltipLines: Number(raw.tooltipLines ?? 10) || 10,
    };
  } catch (e) {
    status = `config error: ${(e as Error).message}`;
    debug(status);
    return null;
  }
}

// Writes a new url into the config and keeps every other key (the token too).
// Accepts "192.168.1.10:8123" as well as a full http(s) URL.
function setUrl(input: string): void {
  const fail = (why: string) => {
    console.error(why);
    process.exit(1);
  };
  let text = input.trim();
  if (!text) fail("No address given.");
  if (!/^[a-z][a-z0-9+.-]*:\/\//i.test(text)) text = `http://${text}`;
  let u: URL;
  try {
    u = new URL(text);
  } catch {
    return fail(`"${input.trim()}" is not a valid address.`);
  }
  if (u.protocol !== "http:" && u.protocol !== "https:") fail("The address must start with http:// or https://.");
  if (u.username || u.password || u.search || u.hash) fail("Give just the address, like http://192.168.1.10:8123.");
  const url = `${u.protocol}//${u.host}${u.pathname.replace(/\/+$/, "")}`;

  let raw: Record<string, unknown> = {};
  if (existsSync(CONFIG_PATH)) {
    try {
      raw = JSON.parse(readFileSync(CONFIG_PATH, "utf8"));
    } catch (e) {
      return fail(`${CONFIG_PATH} is not valid JSON, fix it by hand: ${(e as Error).message}`);
    }
  } else {
    raw = { token: PLACEHOLDER, minToastLevel: "WARNING", ignore: [], tooltipLines: 10 };
  }
  raw.url = url;
  mkdirSync(dirname(CONFIG_PATH), { recursive: true });
  const tmp = `${CONFIG_PATH}.tmp`;
  writeFileSync(tmp, JSON.stringify(raw, null, 2) + "\n", { mode: 0o600 });
  renameSync(tmp, CONFIG_PATH);
  console.log(url);
}

function wsUrl(base: string): string {
  const u = base.replace(/\/+$/, "").replace(/^http(s?):\/\//i, (_m, s) => `ws${s}://`);
  return `${u}/api/websocket`;
}

// ---------- output ----------
const pango = (s: string) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");

function render(): void {
  const text = unseen > 0 ? `${ICON} ${unseen}` : ICON;
  const cls = !connected ? "offline" : unseen > 0 ? worstName.toLowerCase() : "ok";
  const header = connected ? `Home Assistant: connected, ${unseen} unseen` : `Home Assistant: ${status}`;
  const body = recent.length ? recent.slice(0, cfg?.tooltipLines ?? 10).join("\n") : "(no log entries yet)";
  const tooltip = pango(`${header}\n\n${body}`);
  try {
    process.stdout.write(JSON.stringify({ text, tooltip, class: cls, url: cfg?.url ?? "" }) + "\n");
  } catch {
    process.exit(0);
  }
}

process.stdout.on("error", (e: NodeJS.ErrnoException) => {
  if (e.code === "EPIPE") process.exit(0);
});

function toast(urgency: "low" | "normal" | "critical", summary: string, body: string): void {
  try {
    const p = spawn("notify-send", ["-a", "Home Assistant", "-u", urgency, summary, body], {
      detached: true,
      stdio: "ignore",
    });
    p.on("error", (e) => debug("notify-send failed:", e.message));
    p.unref();
  } catch (e) {
    debug("notify-send failed:", (e as Error).message);
  }
}

// ---------- log handling ----------
function hhmmss(ts?: number): string {
  const d = ts ? new Date(ts * 1000) : new Date();
  return d.toTimeString().slice(0, 8);
}

function handleEntry(d: LogData): void {
  if (!cfg) return;
  const logger = d.name ?? "unknown";
  const msgs = Array.isArray(d.message) ? d.message : d.message ? [String(d.message)] : [];
  const message = msgs.join("\n");
  const level = (d.level ?? "INFO").toUpperCase();

  if (cfg.ignore.some((s) => logger.includes(s) || message.includes(s))) return;

  const line = `${hhmmss(d.timestamp)} ${level} [${logger}] ${message}`;
  try {
    mkdirSync(CACHE_DIR, { recursive: true });
    appendFileSync(LOG_PATH, line + "\n" + (d.exception ? d.exception.replace(/\n?$/, "\n") : ""));
  } catch (e) {
    debug("log write failed:", (e as Error).message);
  }

  const flat = line.replace(/\s*\n\s*/g, " ⏎ ");
  recent.unshift(flat.length > 160 ? flat.slice(0, 159) + "…" : flat);
  recent.length = Math.min(recent.length, Math.max(cfg.tooltipLines, 1));

  const n = levelNum(level);
  unseen++;
  if (n >= worst) {
    worst = n;
    worstName = level;
  }
  render();

  if (n >= levelNum(cfg.minToastLevel)) {
    const short = logger.replace(/^homeassistant\.components\./, "");
    const body = message.length > 300 ? message.slice(0, 299) + "…" : message;
    toast(n >= LEVELS.ERROR ? "critical" : "normal", `HA ${level}: ${short}`, body);
  }
}

process.on("SIGUSR1", () => {
  unseen = 0;
  worst = 0;
  worstName = "";
  render();
});

// ---------- websocket ----------
let backoff = 1000;
let authRejectedToasted = false;

function scheduleReconnect(): void {
  const wait = backoff;
  backoff = Math.min(backoff * 2, 30_000);
  debug(`reconnecting in ${wait / 1000}s`);
  setTimeout(connect, wait);
}

function connect(): void {
  cfg = loadConfig();
  if (!cfg) {
    render();
    return scheduleReconnect();
  }
  if (cfg.token === PLACEHOLDER) {
    status = `no token: edit ${CONFIG_PATH}`;
    debug(status);
    render();
    return scheduleReconnect();
  }

  let nextId = 1;
  let pingTimer: ReturnType<typeof setInterval> | undefined;
  let awaitingPong = false;
  const url = wsUrl(cfg.url);
  const token = cfg.token;
  debug("connecting to", url);
  status = "connecting";

  let ws: WebSocket;
  try {
    ws = new WebSocket(url);
  } catch (e) {
    status = `bad url: ${(e as Error).message}`;
    debug(status);
    render();
    return scheduleReconnect();
  }

  const send = (o: object) => ws.send(JSON.stringify(o));

  ws.addEventListener("message", (ev) => {
    let msg: any;
    try {
      msg = JSON.parse(String(ev.data));
    } catch {
      return;
    }
    switch (msg.type) {
      case "auth_required":
        send({ type: "auth", access_token: token });
        break;
      case "auth_ok":
        debug("authenticated, HA", msg.ha_version);
        connected = true;
        status = "connected";
        backoff = 1000;
        authRejectedToasted = false;
        send({ id: nextId++, type: "subscribe_events", event_type: "system_log_event" });
        // Heartbeat: detect half-open connections.
        pingTimer = setInterval(() => {
          if (awaitingPong) {
            debug("pong timeout, closing");
            ws.close();
            return;
          }
          awaitingPong = true;
          send({ id: nextId++, type: "ping" });
        }, 30_000);
        render();
        break;
      case "auth_invalid":
        status = "token rejected";
        debug("auth_invalid:", msg.message);
        if (!authRejectedToasted) {
          authRejectedToasted = true;
          toast("critical", "HA logbar: token rejected", `Home Assistant rejected the access token in ${CONFIG_PATH}`);
        }
        render();
        break;
      case "pong":
        awaitingPong = false;
        break;
      case "result":
        if (!msg.success) debug("command failed:", JSON.stringify(msg.error));
        break;
      case "event":
        if (msg.event?.event_type === "system_log_event") handleEntry(msg.event.data ?? {});
        break;
    }
  });

  ws.addEventListener("error", (ev: any) => {
    debug("websocket error:", ev?.message ?? ev?.error?.message ?? "unknown");
  });

  ws.addEventListener("close", (ev) => {
    if (pingTimer) clearInterval(pingTimer);
    connected = false;
    if (status !== "token rejected") status = `disconnected (${ev.code || "no connection"})`;
    debug("closed", ev.code, ev.reason);
    render();
    scheduleReconnect();
  });
}

if (process.argv[2] === "--set-url") {
  setUrl(process.argv[3] ?? "");
} else {
  render(); // offline state immediately
  connect();
}
