// assets/js/includes.js
(function () {

  async function loadInto(id, url) {
    const el = document.getElementById(id);
    if (!el) return false;

    try {
      const res = await fetch(url, { cache: "no-store" });
      if (!res.ok) throw new Error(url + " " + res.status);
      el.innerHTML = await res.text();
      return true;
    } catch (e) {
      console.error("Include failed:", e.message);
      return false;
    }
  }

  // Scripts inside HTML inserted with innerHTML never run, so the footer
  // year is set here, after the footer has been injected.
  function setFooterYear() {
    const year = document.getElementById("footerYear");
    if (year) year.textContent = new Date().getFullYear();
  }

  // Root-relative: works with or without <base href="/">.
  function loadIncludes() {
    loadInto("siteHeader", "/includes/header.html");
    loadInto("siteFooter", "/includes/footer.html").then(ok => {
      if (ok) setFooterYear();
    });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", loadIncludes);
  } else {
    loadIncludes();
  }

  // ===============================
  // ACTIVE NAV HIGHLIGHT
  // ===============================
  const path = (location.pathname || "").toLowerCase();

  let key = "home";
  if (path.includes("/analyzers.html")) key = "kb";
  else if (path.includes("/learn/")) key = "learn";
  else if (path.includes("/community/")) key = "community";
  else if (path.includes("/blog/")) key = "blog";
  else if (path.includes("/contact")) key = "contact";
  else if (path.includes("/disclaimer")) key = "disclaimer";

  document.querySelectorAll(".site-nav a[data-nav]").forEach(a => {
    a.classList.toggle("active", a.getAttribute("data-nav") === key);
  });

  // ===============================
  // LIVE CHAT (TAWK.TO) — CLICK TO LOAD
  // Nothing is requested from Tawk.to until the visitor presses
  // "Start chat". If the service cannot load, the visitor is sent to
  // the existing contact page instead.
  // ===============================
  // Live chat is switched off until a real-browser check of Tawk.to has
  // been done and the owner approves reactivation (AH-G1R3). While false,
  // no chat control is created and nothing is requested from Tawk.to.
  // The consent flow below is kept unchanged for reactivation.
  const CHAT_ENABLED = false;
  const TAWK_SRC = "https://embed.tawk.to/696fcb3342ecbe197dd05907/1jfeb3gfu";
  const CONTACT_URL = "/contact.html";
  const CHAT_LOAD_TIMEOUT_MS = 12000;

  // A page-level Content-Security-Policy that does not allow Tawk.to
  // would block the chat script, so the chat control is not offered
  // there. The policy is never relaxed to make chat work.
  function cspAllowsChat() {
    const meta = document.querySelector('meta[http-equiv="Content-Security-Policy" i]');
    if (!meta) return true;
    return /tawk\.to/i.test(meta.getAttribute("content") || "");
  }

  function buildChatControl() {
    if (!CHAT_ENABLED) return;
    if (document.getElementById("chatLauncher")) return;
    if (!cspAllowsChat()) return;

    const launcher = document.createElement("button");
    launcher.type = "button";
    launcher.id = "chatLauncher";
    launcher.className = "btn btn-primary";
    launcher.textContent = "Live chat";
    launcher.setAttribute("aria-expanded", "false");
    launcher.setAttribute("aria-controls", "chatConsent");
    launcher.style.cssText =
      "position:fixed;right:16px;bottom:16px;z-index:9998;cursor:pointer;";

    const panel = document.createElement("div");
    panel.id = "chatConsent";
    panel.className = "panel";
    panel.hidden = true;
    panel.setAttribute("role", "dialog");
    panel.setAttribute("aria-labelledby", "chatConsentTitle");
    panel.style.cssText =
      "position:fixed;right:16px;bottom:72px;z-index:9999;max-width:320px;margin:0;";
    panel.innerHTML = `
      <h3 id="chatConsentTitle" style="margin:0;color:#0b3c5d;">Live chat</h3>
      <p class="muted" id="chatConsentText" style="margin:8px 0 0;">
        Live chat is provided by Tawk.to, an external service.
        Starting the chat connects your browser to Tawk.to.
        Nothing is loaded until you choose to start it.
      </p>
      <div class="action-row" id="chatConsentActions">
        <button type="button" class="btn btn-primary" id="chatStart">Start chat</button>
        <button type="button" class="btn btn-ghost" id="chatCancel">Not now</button>
      </div>
      <p class="muted" style="margin:8px 0 0;font-size:.85rem;">
        Prefer not to use chat? <a href="${CONTACT_URL}">Use the contact form</a>.
      </p>`;

    document.body.appendChild(panel);
    document.body.appendChild(launcher);

    const text = panel.querySelector("#chatConsentText");
    const actions = panel.querySelector("#chatConsentActions");
    const start = panel.querySelector("#chatStart");

    function openPanel() {
      panel.hidden = false;
      launcher.setAttribute("aria-expanded", "true");
      start.focus();
    }

    function closePanel() {
      panel.hidden = true;
      launcher.setAttribute("aria-expanded", "false");
      launcher.focus();
    }

    function showFallback() {
      text.textContent =
        "Live chat could not be loaded. Please use the contact form instead.";
      actions.innerHTML = `<a class="btn btn-primary" href="${CONTACT_URL}">Open contact form</a>`;
      panel.hidden = false;
      launcher.hidden = false;
      launcher.setAttribute("aria-expanded", "true");
    }

    function startChat() {
      start.disabled = true;
      text.textContent = "Connecting to Tawk.to…";

      let loaded = false;
      const timer = setTimeout(() => {
        if (!loaded) showFallback();
      }, CHAT_LOAD_TIMEOUT_MS);

      window.Tawk_API = window.Tawk_API || {};
      window.Tawk_LoadStart = new Date();
      window.Tawk_API.onLoad = function () {
        loaded = true;
        clearTimeout(timer);
        panel.hidden = true;
        launcher.hidden = true;
        if (typeof window.Tawk_API.maximize === "function") {
          window.Tawk_API.maximize();
        }
      };

      const s1 = document.createElement("script");
      s1.async = true;
      s1.src = TAWK_SRC;
      s1.charset = "UTF-8";
      s1.setAttribute("crossorigin", "*");
      s1.onerror = function () {
        clearTimeout(timer);
        showFallback();
      };
      document.head.appendChild(s1);
    }

    launcher.addEventListener("click", () => {
      if (panel.hidden) openPanel();
      else closePanel();
    });
    panel.querySelector("#chatCancel").addEventListener("click", closePanel);
    start.addEventListener("click", startChat);
    panel.addEventListener("keydown", e => {
      if (e.key === "Escape") closePanel();
    });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", buildChatControl);
  } else {
    buildChatControl();
  }

  /* =====================================================
     GLOBAL SVG CLICK-TO-ZOOM (AUTO APPLY)
     - Does NOT affect pages without SVGs
     - Applies to all <svg> inside .card
     - Fully additive, safe
  ===================================================== */
  function ensureSvgModal() {
    if (document.getElementById("svgModal")) return;

    const modal = document.createElement("div");
    modal.id = "svgModal";
    modal.className = "svg-modal";
    modal.innerHTML = `
      <div class="svg-modal-close">✕</div>
      <div class="svg-modal-content" id="svgModalContent"></div>
    `;
    modal.addEventListener("click", closeSvgModal);
    document.body.appendChild(modal);

    document.addEventListener("keydown", e => {
      if (e.key === "Escape") closeSvgModal();
    });
  }

  function openSvgModal(svg) {
    ensureSvgModal();
    const modal = document.getElementById("svgModal");
    const content = document.getElementById("svgModalContent");
    content.innerHTML = "";
    content.appendChild(svg.cloneNode(true));
    modal.classList.add("active");
  }

  function closeSvgModal() {
    const modal = document.getElementById("svgModal");
    if (modal) modal.classList.remove("active");
  }

  function autoWrapSvgs() {
    document.querySelectorAll(".card svg").forEach(svg => {
      if (svg.closest(".svg-zoom-wrap")) return;

      const wrap = document.createElement("div");
      wrap.className = "svg-zoom-wrap";
      wrap.style.cursor = "zoom-in";

      svg.parentNode.insertBefore(wrap, svg);
      wrap.appendChild(svg);

      wrap.addEventListener("click", e => {
        e.stopPropagation();
        openSvgModal(svg);
      });
    });
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", autoWrapSvgs);
  } else {
    autoWrapSvgs();
  }

})();
