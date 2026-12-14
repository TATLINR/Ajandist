import * as THREE from "three";
import { RoomEnvironment } from "three/addons/environments/RoomEnvironment.js";

const REPO = "TATLINR/Ajandist";
const LATEST_RELEASE_URL = `https://github.com/${REPO}/releases/latest`;
const LATEST_API_URL = `https://api.github.com/repos/${REPO}/releases/latest`;

/* ============================================================================
 * 1. BILINGUAL TEXT (TR / EN)
 * ========================================================================== */
const I18N = {
  tr: {
    "nav.download": "İndir",
    "hero.title": "Masaüstün için gerçek bir defter.",
    "hero.sub":
      "Tarihlere göre ayrılan sayfalar, gömülü el yazısı stilleri, serbest çizim, vektör çıkartmalar ve düz JSON verisi.",
    "hero.otherOs": "Windows · Arch · Debian · Fedora",
    "dock.cover": "Kapak",
    "dock.inner": "İç Kapak",
    "dock.spread": "Çift Sayfa",
    "dock.dark": "Koyu Kâğıt",
    "dock.month": "Ay Sayfası",
    "wb.title": "Sayfa senin masan.",
    "wb.sub":
      "Çıkartmaları ve not kartını tutup sayfada istediğin yere sürükle — tıpkı Ajandist’in içindeki gibi.",
    "wb.hand":
      "Fotoğraf, çıkartma ya da not kartı eklediğinde sayfa canlı kalır.<br />Yazı stilleri uygulamanın içinde gömülü gelir — internete gerek yok.",
    "native.title": "Bulut yok. Hesap yok. Düz JSON.",
    "native.body":
      "C++ ve Qt6 ile yerel derlenir; Electron yükü taşımaz. Bütün defterlerin, çizimlerin ve hatırlatıcıların bilgisayarında düz JSON dosyaları olarak saklanır, tek tıkla <code>.zip</code> olarak yedeklenir.",
    "native.f1": "Omarchy temasını ve dilini canlı takip eder",
    "native.f2": "Yıllık Log, Alışkanlık Takibi ve masaüstü bildirimleri",
    "native.f3": "Komut satırından JSON dışa aktarım ve çıkartma kesimi",
    "dl.title": "İndir",
    "dl.all": "Tüm sürümler ↗",
    "dl.winHint": "64-bit kurulum, Qt6 çalışma zamanı dahil",
    "dl.btn": "İndir",
    "dl.copy": "Kopyala",
  },
  en: {
    "nav.download": "Download",
    "hero.title": "A real notebook for your desktop.",
    "hero.sub":
      "Dated pages, bundled handwriting fonts, freehand drawing, vector stickers, and plain JSON files.",
    "hero.otherOs": "Windows · Arch · Debian · Fedora",
    "dock.cover": "Cover",
    "dock.inner": "Inside",
    "dock.spread": "Spread",
    "dock.dark": "Dark Paper",
    "dock.month": "Month",
    "wb.title": "Your page, your desk.",
    "wb.sub":
      "Grab the stickers or pinned note card and drag them anywhere on the sheet — just like inside Ajandist.",
    "wb.hand":
      "Drop photos, stickers, or note cards right onto the page.<br />All 8 writing fonts travel inside the binary — completely offline.",
    "native.title": "No cloud. No account. Plain JSON.",
    "native.body":
      "Compiled natively in C++ and Qt6 with zero Electron bloat. Every notebook, drawing, and reminder lives on your disk as readable JSON and backs up as a single <code>.zip</code>.",
    "native.f1": "Follows Omarchy theme and language live",
    "native.f2": "Yearly Log, Habit Tracker, and desktop notifications",
    "native.f3": "Headless CLI for JSON export and sticker-sheet slicing",
    "dl.title": "Download",
    "dl.all": "All releases ↗",
    "dl.winHint": "64-bit installer with bundled Qt6 runtime",
    "dl.btn": "Download",
    "dl.copy": "Copy",
  },
};

let currentLang = "tr";

function applyLanguage(lang) {
  currentLang = lang;
  document.documentElement.lang = lang;
  const dict = I18N[lang];
  document.querySelectorAll("[data-i18n]").forEach((el) => {
    const key = el.getAttribute("data-i18n");
    if (!dict[key]) return;
    if (dict[key].includes("<")) el.innerHTML = dict[key];
    else el.textContent = dict[key];
  });
  const btn = document.getElementById("lang-toggle");
  if (btn) btn.textContent = lang === "tr" ? "EN" : "TR";
}

/* ============================================================================
 * 2. STUDIO PBR 3D AJANDIST NOTEBOOK (Three.js + RoomEnvironment + Real App Spreads)
 * ========================================================================== */
function init3DStudio() {
  const canvas = document.getElementById("planner-canvas");
  if (!canvas) return;

  const renderer = new THREE.WebGLRenderer({
    canvas,
    antialias: true,
    alpha: true,
    powerPreference: "high-performance",
  });
  renderer.setPixelRatio(Math.min(window.devicePixelRatio || 1, 2));
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.05;

  const scene = new THREE.Scene();

  // Real studio IBL reflections so brass spiral rings & cloth foil look physical
  const pmrem = new THREE.PMREMGenerator(renderer);
  scene.environment = pmrem.fromScene(new RoomEnvironment(), 0.04).texture;
  scene.environmentIntensity = 0.65;

  const camera = new THREE.PerspectiveCamera(30, 2, 0.1, 100);
  camera.position.set(0, 0.45, 7.6);
  camera.lookAt(0, -0.05, 0);

  // Soft studio lights
  const key = new THREE.DirectionalLight(0xfff3df, 1.55);
  key.position.set(4, 6, 6);
  scene.add(key);

  const fill = new THREE.DirectionalLight(0xb8c6e8, 0.55);
  fill.position.set(-5, 2, 4);
  scene.add(fill);

  // Helper: rounded-corner ExtrudeGeometry for physical hardcover boards
  function makeRoundedBoard(w, h, depth, radius) {
    const shape = new THREE.Shape();
    const x = -w / 2;
    const y = -h / 2;
    shape.moveTo(x + radius, y);
    shape.lineTo(x + w - radius, y);
    shape.quadraticCurveTo(x + w, y, x + w, y + radius);
    shape.lineTo(x + w, y + h - radius);
    shape.quadraticCurveTo(x + w, y + h, x + w - radius, y + h);
    shape.lineTo(x + radius, y + h);
    shape.quadraticCurveTo(x, y + h, x, y + h - radius);
    shape.lineTo(x, y + radius);
    shape.quadraticCurveTo(x, y, x + radius, y);

    const geo = new THREE.ExtrudeGeometry(shape, {
      depth,
      bevelEnabled: true,
      bevelSegments: 4,
      steps: 1,
      bevelSize: 0.018,
      bevelThickness: 0.018,
    });
    geo.center();
    return geo;
  }

  // Soft baked radial contact shadow (never jagged!)
  function makeSoftShadowTexture() {
    const c = document.createElement("canvas");
    c.width = 512;
    c.height = 512;
    const ctx = c.getContext("2d");
    const g = ctx.createRadialGradient(256, 256, 20, 256, 256, 245);
    g.addColorStop(0, "rgba(0, 0, 0, 0.62)");
    g.addColorStop(0.55, "rgba(0, 0, 0, 0.28)");
    g.addColorStop(1, "rgba(0, 0, 0, 0)");
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, 512, 512);
    return new THREE.CanvasTexture(c);
  }

  // Cloth-bound front cover canvas texture (uses real emblem.png)
  function makeCoverTexture(emblemImg) {
    const c = document.createElement("canvas");
    c.width = 1024;
    c.height = 1360;
    const ctx = c.getContext("2d");

    const bg = ctx.createLinearGradient(0, 0, c.width, c.height);
    bg.addColorStop(0, "#631e30");
    bg.addColorStop(0.5, "#521726");
    bg.addColorStop(1, "#3b0f1b");
    ctx.fillStyle = bg;
    ctx.fillRect(0, 0, c.width, c.height);

    // Woven cloth grain
    ctx.strokeStyle = "rgba(255, 236, 215, 0.035)";
    ctx.lineWidth = 1;
    for (let y = 0; y < c.height; y += 3) {
      ctx.beginPath();
      ctx.moveTo(0, y);
      ctx.lineTo(c.width, y);
      ctx.stroke();
    }
    ctx.strokeStyle = "rgba(8, 2, 5, 0.065)";
    for (let x = 0; x < c.width; x += 4) {
      ctx.beginPath();
      ctx.moveTo(x, 0);
      ctx.lineTo(x, c.height);
      ctx.stroke();
    }

    // Gold foil frame
    const foil = ctx.createLinearGradient(120, 120, 900, 1240);
    foil.addColorStop(0, "#f5dfa9");
    foil.addColorStop(0.5, "#cfa25c");
    foil.addColorStop(1, "#a57938");
    ctx.strokeStyle = foil;
    ctx.lineWidth = 3;
    ctx.strokeRect(86, 86, c.width - 172, c.height - 172);
    ctx.lineWidth = 1.2;
    ctx.strokeRect(102, 102, c.width - 204, c.height - 204);

    if (emblemImg) {
      const s = 270;
      ctx.drawImage(emblemImg, (c.width - s) / 2, 285, s, s);
    }

    ctx.fillStyle = foil;
    ctx.textAlign = "center";
    ctx.font = '600 88px "Playfair Display", Georgia, serif';
    ctx.fillText("Ajandist", c.width / 2, 690);
    ctx.font = '500 46px "Playfair Display", Georgia, serif';
    ctx.fillText("2026", c.width / 2, 775);

    const tex = new THREE.CanvasTexture(c);
    tex.colorSpace = THREE.SRGBColorSpace;
    tex.anisotropy = 8;
    return tex;
  }

  // Crop real Ajandist app screenshots cleanly onto left & right 3D pages!
  // In the real 1320x840 screenshots:
  //   Left sidebar is ~0..20.5%, topbar ~0..12.5%
  //   Left page is ~21.5%..59.2%, Right page is ~60.5%..98.2%, Y is ~12.8%..97.5%
  function loadRealSpreadTextures(url) {
    return new Promise((resolve) => {
      const img = new Image();
      img.src = url;
      img.onload = () => {
        const iw = img.naturalWidth;
        const ih = img.naturalHeight;

        const crop = (x0, y0, x1, y1) => {
          const c = document.createElement("canvas");
          c.width = 768;
          c.height = 1024;
          const ctx = c.getContext("2d");
          ctx.drawImage(
            img,
            iw * x0,
            ih * y0,
            iw * (x1 - x0),
            ih * (y1 - y0),
            0,
            0,
            c.width,
            c.height
          );
          const t = new THREE.CanvasTexture(c);
          t.colorSpace = THREE.SRGBColorSpace;
          t.anisotropy = 8;
          return t;
        };

        resolve({
          left: crop(0.218, 0.132, 0.592, 0.975),
          right: crop(0.606, 0.132, 0.980, 0.975),
        });
      };
    });
  }

  // Preload real app spreads
  const spreadCache = {};
  const spreadSources = {
    inner: "assets/preview-cover.png",
    spread: "assets/preview-spread.png",
    dark: "assets/preview-dark.png",
    month: "assets/preview-month.png",
  };

  // Book Assembly
  const rig = new THREE.Group();
  scene.add(rig);

  const W = 2.45;
  const H = 3.25;
  const boardDepth = 0.045;
  const stackDepth = 0.16;

  // Soft floor shadow
  const shadowMesh = new THREE.Mesh(
    new THREE.PlaneGeometry(7.2, 5.2),
    new THREE.MeshBasicMaterial({
      map: makeSoftShadowTexture(),
      transparent: true,
      depthWrite: false,
      opacity: 0.72,
    })
  );
  shadowMesh.position.set(0, -0.35, -0.55);
  rig.add(shadowMesh);

  const book = new THREE.Group();
  rig.add(book);

  const clothMat = new THREE.MeshStandardMaterial({
    color: 0x4c1625,
    roughness: 0.72,
    metalness: 0.08,
  });

  const paperSideMat = new THREE.MeshStandardMaterial({
    color: 0xe6decb,
    roughness: 0.9,
    metalness: 0.0,
  });

  // Right side (base) hardcover + paper stack
  const rightBoard = new THREE.Mesh(makeRoundedBoard(W, H, boardDepth, 0.09), clothMat);
  rightBoard.position.set(W / 2 + 0.04, 0, -stackDepth / 2 - boardDepth);
  book.add(rightBoard);

  const rightStack = new THREE.Mesh(
    new THREE.BoxGeometry(W - 0.12, H - 0.12, stackDepth),
    paperSideMat
  );
  rightStack.position.set(W / 2 + 0.03, 0, -stackDepth / 2);
  book.add(rightStack);

  const rightPageMat = new THREE.MeshStandardMaterial({
    color: 0xf7f2e7,
    roughness: 0.82,
    metalness: 0.02,
  });
  const rightPageMesh = new THREE.Mesh(new THREE.PlaneGeometry(W - 0.13, H - 0.13), rightPageMat);
  rightPageMesh.position.set(W / 2 + 0.03, 0, 0.004);
  book.add(rightPageMesh);

  // Twin-wire metallic spiral rings at spine (X = 0)
  const ringMat = new THREE.MeshStandardMaterial({
    color: 0xd6b576,
    metalness: 0.95,
    roughness: 0.18,
  });
  const ringGeo = new THREE.TorusGeometry(0.155, 0.015, 14, 32);
  const ringCount = 13;
  for (let i = 0; i < ringCount; i++) {
    const y = -H / 2 + 0.28 + (i / (ringCount - 1)) * (H - 0.56);
    for (const dy of [-0.022, 0.022]) {
      const r = new THREE.Mesh(ringGeo, ringMat);
      r.position.set(0, y + dy, -0.02);
      r.rotation.y = Math.PI / 2;
      book.add(r);
    }
  }

  // Left Hinged Cover Pivot (X = 0)
  const coverPivot = new THREE.Group();
  coverPivot.position.set(0, 0, 0.01);
  book.add(coverPivot);

  const frontBoard = new THREE.Mesh(makeRoundedBoard(W, H, boardDepth, 0.09), clothMat);
  frontBoard.position.set(W / 2 + 0.04, 0, 0.02);
  coverPivot.add(frontBoard);

  const coverFaceMat = new THREE.MeshStandardMaterial({
    map: makeCoverTexture(null),
    roughness: 0.58,
    metalness: 0.15,
  });
  const coverFace = new THREE.Mesh(new THREE.PlaneGeometry(W - 0.06, H - 0.06), coverFaceMat);
  coverFace.position.set(W / 2 + 0.04, 0, 0.02 + boardDepth / 2 + 0.02);
  coverPivot.add(coverFace);

  // Load real emblem into cover texture
  const emblemImg = new Image();
  emblemImg.src = "assets/emblem.png";
  emblemImg.onload = () => {
    const t = makeCoverTexture(emblemImg);
    coverFaceMat.map.dispose();
    coverFaceMat.map = t;
    coverFaceMat.needsUpdate = true;
  };

  // Inner left page (mounted just outside the back face of frontBoard so it is cleanly visible when open!)
  const leftPageMat = new THREE.MeshStandardMaterial({
    color: 0xf7f2e7,
    roughness: 0.82,
    metalness: 0.02,
  });
  const leftPageMesh = new THREE.Mesh(new THREE.PlaneGeometry(W - 0.13, H - 0.13), leftPageMat);
  leftPageMesh.position.set(W / 2 + 0.03, 0, -0.026);
  leftPageMesh.rotation.y = Math.PI;
  coverPivot.add(leftPageMesh);

  // Elastic strap on closed cover
  const strapMat = new THREE.MeshStandardMaterial({
    color: 0x240910,
    roughness: 0.88,
    transparent: true,
    opacity: 0.95,
  });
  const strap = new THREE.Mesh(new THREE.BoxGeometry(0.12, H + 0.03, boardDepth + 0.05), strapMat);
  strap.position.set(W - 0.28, 0, 0.02);
  coverPivot.add(strap);

  // 3D Curling Turning Page
  const pW = W - 0.13;
  const pH = H - 0.13;
  const turnGeo = new THREE.PlaneGeometry(pW, pH, 28, 1);
  turnGeo.translate(pW / 2, 0, 0);
  const basePos = Float32Array.from(turnGeo.attributes.position.array);
  const turnMat = new THREE.MeshStandardMaterial({
    color: 0xf7f2e7,
    roughness: 0.82,
    side: THREE.DoubleSide,
  });
  const turningPage = new THREE.Mesh(turnGeo, turnMat);
  turningPage.position.set(0.03, 0, 0.015);
  turningPage.visible = false;
  book.add(turningPage);

  // Load real spread textures in background
  Promise.all(
    Object.entries(spreadSources).map(async ([k, url]) => {
      spreadCache[k] = await loadRealSpreadTextures(url);
    })
  ).then(() => {
    if (spreadCache.spread) {
      leftPageMat.map = spreadCache.spread.left;
      rightPageMat.map = spreadCache.spread.right;
      leftPageMat.needsUpdate = true;
      rightPageMat.needsUpdate = true;
    }
  });

  // View State Machine
  let activeView = "cover";
  let targetCoverAngle = 0; // 0 = closed, -Math.PI * 0.92 = open flat
  let coverAngle = 0;
  let targetShiftX = -W / 2; // centered when closed, 0 when open (spine centered!)
  let shiftX = -W / 2;
  let targetCamZ = 6.8;
  let camZ = 6.8;
  let targetRotY = -0.32;
  let targetRotX = 0.14;
  let rotY = -0.32;
  let rotX = 0.14;
  let flipProgress = -1;

  const dockBtns = document.querySelectorAll(".dock-item");

  function setView(viewName) {
    const wasOpen = activeView !== "cover";
    activeView = viewName;

    dockBtns.forEach((b) => b.classList.toggle("is-active", b.dataset.view === viewName));

    if (viewName === "cover") {
      targetCoverAngle = 0;
      targetShiftX = -W / 2;
      targetCamZ = 6.8;
      targetRotY = -0.32;
      targetRotX = 0.14;
      return;
    }

    targetCoverAngle = -Math.PI * 0.93;
    targetShiftX = 0;
    targetCamZ = window.innerWidth < 680 ? 11.2 : 8.1;
    targetRotY = 0;
    targetRotX = 0.16;

    const applySpread = () => {
      const tex = spreadCache[viewName];
      if (!tex) return;
      if (wasOpen && flipProgress < 0) {
        turnMat.map = rightPageMat.map;
        turnMat.needsUpdate = true;
        turningPage.visible = true;
        flipProgress = 0;
      }
      leftPageMat.map = tex.left;
      rightPageMat.map = tex.right;
      leftPageMat.needsUpdate = true;
      rightPageMat.needsUpdate = true;
    };

    if (spreadCache[viewName]) {
      applySpread();
    } else {
      loadRealSpreadTextures(spreadSources[viewName]).then((tex) => {
        spreadCache[viewName] = tex;
        applySpread();
      });
    }
  }

  dockBtns.forEach((b) => b.addEventListener("click", () => setView(b.dataset.view)));

  // Smooth orbit drag + click to open/cycle
  let dragging = false;
  let lastX = 0;
  let lastY = 0;
  let moved = 0;
  let pointerParallaxX = 0;
  let pointerParallaxY = 0;

  canvas.addEventListener("pointerdown", (e) => {
    dragging = true;
    lastX = e.clientX;
    lastY = e.clientY;
    moved = 0;
    canvas.setPointerCapture(e.pointerId);
  });

  canvas.addEventListener("pointermove", (e) => {
    const r = canvas.getBoundingClientRect();
    pointerParallaxX = ((e.clientX - r.left) / r.width - 0.5) * 0.18;
    pointerParallaxY = ((e.clientY - r.top) / r.height - 0.5) * 0.12;

    if (!dragging) return;
    const dx = e.clientX - lastX;
    const dy = e.clientY - lastY;
    lastX = e.clientX;
    lastY = e.clientY;
    moved += Math.hypot(dx, dy);
    targetRotY = THREE.MathUtils.clamp(targetRotY + dx * 0.008, -0.95, 0.95);
    targetRotX = THREE.MathUtils.clamp(targetRotX + dy * 0.006, -0.45, 0.55);
  });

  canvas.addEventListener("pointerup", (e) => {
    if (!dragging) return;
    dragging = false;
    canvas.releasePointerCapture(e.pointerId);
    if (moved < 6) {
      const order = ["cover", "inner", "spread", "dark", "month"];
      const next = order[(order.indexOf(activeView) + 1) % order.length];
      setView(next);
    }
  });

  function resize() {
    const rect = canvas.getBoundingClientRect();
    const w = Math.max(1, Math.floor(rect.width));
    const h = Math.max(1, Math.floor(rect.height));
    renderer.setSize(w, h, false);
    camera.aspect = w / h;
    if (activeView !== "cover") {
      targetCamZ = window.innerWidth < 680 ? 11.2 : 8.1;
    }
    camera.updateProjectionMatrix();
  }
  resize();
  window.addEventListener("resize", resize);

  const clock = new THREE.Clock();
  function animate() {
    requestAnimationFrame(animate);
    const dt = Math.min(clock.getDelta(), 0.05);
    const t = clock.elapsedTime;

    rotY += (targetRotY + pointerParallaxX - rotY) * Math.min(1, dt * 6);
    rotX += (targetRotX + pointerParallaxY - rotX) * Math.min(1, dt * 6);
    coverAngle += (targetCoverAngle - coverAngle) * Math.min(1, dt * 6.5);
    shiftX += (targetShiftX - shiftX) * Math.min(1, dt * 6);
    camZ += (targetCamZ - camZ) * Math.min(1, dt * 5.5);

    camera.position.z = camZ;
    book.position.x = shiftX;
    book.position.y = Math.sin(t * 1.1) * 0.04;
    rig.rotation.y = rotY;
    rig.rotation.x = rotX;

    coverPivot.rotation.y = coverAngle;
    strapMat.opacity = THREE.MathUtils.clamp(1 - Math.abs(coverAngle) * 2.5, 0, 0.95);
    strap.visible = strapMat.opacity > 0.02;

    // 3D Page curl
    if (flipProgress >= 0) {
      flipProgress += dt * 2.0;
      const p = Math.min(flipProgress, 1);
      const eased = p < 0.5 ? 2 * p * p : 1 - Math.pow(-2 * p + 2, 2) / 2;
      turningPage.rotation.y = -eased * Math.PI * 0.92;

      const pos = turnGeo.attributes.position;
      const amp = Math.sin(p * Math.PI) * 0.32;
      for (let i = 0; i < pos.count; i++) {
        const bx = basePos[i * 3];
        pos.setZ(i, Math.sin((bx / pW) * Math.PI) * amp);
      }
      pos.needsUpdate = true;
      turnGeo.computeVertexNormals();

      if (p >= 1) {
        flipProgress = -1;
        turningPage.visible = false;
      }
    }

    renderer.render(scene, camera);
  }
  animate();
}

/* ============================================================================
 * 3. DRAGGABLE PAPER WORKBENCH (Stickers + Pinned Note Card)
 * ========================================================================== */
function initWorkbench() {
  const area = document.getElementById("paper-playground");
  if (!area) return;

  let topZ = 10;
  area.querySelectorAll(".drag-item").forEach((el) => {
    const rot = el.dataset.rot || "0";
    el.style.transform = `rotate(${rot}deg)`;

    let active = false;
    let startX = 0;
    let startY = 0;
    let origLeft = 0;
    let origTop = 0;

    el.addEventListener("pointerdown", (e) => {
      active = true;
      topZ += 1;
      el.style.zIndex = String(topZ);
      const rect = el.getBoundingClientRect();
      const parentRect = area.getBoundingClientRect();
      origLeft = rect.left - parentRect.left;
      origTop = rect.top - parentRect.top;
      startX = e.clientX;
      startY = e.clientY;
      el.setPointerCapture(e.pointerId);
    });

    el.addEventListener("pointermove", (e) => {
      if (!active) return;
      const parentRect = area.getBoundingClientRect();
      const nx = Math.max(8, Math.min(parentRect.width - el.offsetWidth - 8, origLeft + (e.clientX - startX)));
      const ny = Math.max(8, Math.min(parentRect.height - el.offsetHeight - 8, origTop + (e.clientY - startY)));
      el.style.left = `${nx}px`;
      el.style.top = `${ny}px`;
    });

    el.addEventListener("pointerup", (e) => {
      if (!active) return;
      active = false;
      el.releasePointerCapture(e.pointerId);
    });
  });
}

/* ============================================================================
 * 4. LIVE GITHUB LATEST RELEASE LOADER (TATLINR/Ajandist)
 * ========================================================================== */
function detectOS() {
  const ua = (navigator.userAgent || "").toLowerCase();
  const plat = (navigator.platform || "").toLowerCase();
  if (ua.includes("win") || plat.includes("win")) return "windows";
  if (ua.includes("arch") || ua.includes("manjaro") || ua.includes("endeavour")) return "arch";
  if (ua.includes("fedora") || ua.includes("rhel") || ua.includes("centos") || ua.includes("suse")) return "fedora";
  if (ua.includes("ubuntu") || ua.includes("debian") || ua.includes("mint") || ua.includes("pop")) return "debian";
  if (ua.includes("linux") || plat.includes("linux")) return "arch";
  return "windows";
}

function formatBytes(bytes) {
  if (!bytes || Number.isNaN(bytes)) return "";
  const mb = bytes / (1024 * 1024);
  return mb >= 10 ? `${mb.toFixed(1)} MB` : `${mb.toFixed(2)} MB`;
}

async function initLatestRelease() {
  const os = detectOS();
  document.querySelector(`.dl-item[data-os="${os}"]`)?.classList.add("is-recommended");

  const osLabels = {
    windows: "Windows için İndir",
    arch: "Arch Linux için İndir",
    debian: "Debian / Ubuntu için İndir",
    fedora: "Fedora için İndir",
  };

  const primaryBtn = document.getElementById("primary-download");
  const primaryLabel = document.getElementById("primary-download-label");
  if (primaryLabel && osLabels[os]) primaryLabel.textContent = osLabels[os];

  try {
    const res = await fetch(LATEST_API_URL, { headers: { Accept: "application/vnd.github+json" } });
    if (!res.ok) throw new Error(`HTTP ${res.status}`);
    const release = await res.json();

    const tag = release.tag_name || "v0.1.0";
    const assets = Array.isArray(release.assets) ? release.assets : [];

    document.getElementById("hero-version").textContent = tag;
    document.getElementById("release-version-text").textContent = tag;
    if (release.published_at) {
      document.getElementById("release-date-text").textContent = new Date(
        release.published_at
      ).toLocaleDateString("tr-TR", { year: "numeric", month: "long", day: "numeric" });
    }

    const found = {
      windows: assets.find((a) => (a.name || "").endsWith(".exe")),
      arch: assets.find((a) => (a.name || "").endsWith(".pkg.tar.zst")),
      debian: assets.find((a) => (a.name || "").endsWith(".deb")),
      fedora: assets.find((a) => (a.name || "").endsWith(".rpm")),
      sha: assets.find((a) => (a.name || "").toUpperCase().includes("SHA256")),
    };

    const bind = (key, dataKey, cmdPrefix) => {
      const a = found[key];
      if (!a) return;
      const link = document.querySelector(`[data-link-${dataKey}]`);
      const file = document.querySelector(`[data-file-${dataKey}]`);
      const size = document.querySelector(`[data-size-${dataKey}]`);
      const cmd = document.querySelector(`[data-cmd-${dataKey}]`);
      if (link) link.href = a.browser_download_url;
      if (file) file.textContent = a.name;
      if (size) size.textContent = formatBytes(a.size);
      if (cmd && cmdPrefix) cmd.textContent = `${cmdPrefix}${a.name}`;
    };

    bind("windows", "windows");
    bind("arch", "arch", "sudo pacman -U ");
    bind("debian", "deb", "sudo apt install ./");
    bind("fedora", "rpm", "sudo dnf install ./");

    if (found.sha) document.getElementById("sha-link").href = found.sha.browser_download_url;
    if (release.html_url) document.getElementById("all-releases-link").href = release.html_url;
    if (found[os] && primaryBtn) primaryBtn.href = found[os].browser_download_url;
  } catch {
    if (primaryBtn) primaryBtn.href = LATEST_RELEASE_URL;
  }
}

/* ============================================================================
 * 5. CONTROLS
 * ========================================================================== */
document.getElementById("lang-toggle")?.addEventListener("click", () => {
  applyLanguage(currentLang === "tr" ? "en" : "tr");
});

document.querySelectorAll(".copy-cmd").forEach((btn) => {
  btn.addEventListener("click", async () => {
    const code = document.querySelector(`[data-cmd-${btn.dataset.copyTarget}]`);
    if (!code) return;
    try {
      await navigator.clipboard.writeText(code.textContent.trim());
      const prev = btn.textContent;
      btn.textContent = "✓";
      setTimeout(() => {
        btn.textContent = prev;
      }, 1300);
    } catch {
      // ignore
    }
  });
});

init3DStudio();
initWorkbench();
initLatestRelease();
