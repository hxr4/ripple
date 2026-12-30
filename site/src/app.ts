import { water } from "./water";
import { gsap } from "gsap";
const dialog = document.querySelector("dialog")!;
document
  .querySelectorAll(".download")
  .forEach((button) =>
    button.addEventListener("click", () => dialog.showModal()),
  );
dialog.addEventListener("click", (e) => {
  if (e.target !== dialog) return;
  const rect = dialog.getBoundingClientRect();
  if (
    e.clientX < rect.left ||
    e.clientX > rect.right ||
    e.clientY < rect.top ||
    e.clientY > rect.bottom
  )
    dialog.close();
});

const copy = document.querySelector<HTMLButtonElement>(".copy")!;
const status = document.querySelector<HTMLElement>("#copy-status")!;
copy.addEventListener("click", async () => {
  const url = "https://ripple-one-alpha.vercel.app/";
  try {
    await navigator.clipboard.writeText(url);
    status.textContent = "Link copied. Send it to your Mac.";
  } catch {
    const field = document.createElement("input");
    field.value = url;
    field.readOnly = true;
    field.setAttribute("aria-label", "Ripple website link");
    status.replaceChildren("Copy this link manually ", field);
    field.focus();
    field.select();
  }
});
const next = document.querySelector<HTMLButtonElement>("#next")!;
const sample = document.querySelector("#sample span")!;
const hint = document.querySelector("#hint")!;
const states = [
  [
    "",
    "Start with the server address on your clipboard.",
    "⌃1　Insert pin with Touch ID",
  ],
  [
    "ripple-user@",
    "The server address is still on your clipboard.",
    "⌘V　Paste address",
  ],
  [
    "ripple-user@stage.example.com",
    "Both values inserted. Clipboard unchanged.",
    "↺　Try again",
  ],
];
let index = 0;
const motion = matchMedia("(prefers-reduced-motion: no-preference)");
next.addEventListener("keydown", (event) => {
  if (
    index === 1 &&
    event.metaKey &&
    event.code === "KeyV" &&
    !event.shiftKey &&
    !event.altKey &&
    !event.repeat
  ) {
    event.preventDefault();
    next.click();
  }
});
next.addEventListener("click", () => {
  index = (index + 1) % states.length;
  const [value, message, label] = states[index];
  sample
    .getAnimations({ subtree: true })
    .forEach((animation) => animation.cancel());
  sample.textContent = value;
  hint.textContent = message;
  next.textContent = label;
  next.closest<HTMLElement>(".console")!.dataset.step = String(index);
  if (!motion.matches) return;
  gsap.fromTo(
    hint,
    { opacity: 0 },
    { opacity: 1, duration: 0.24, overwrite: true },
  );
  if (index === 1 || index === 2) {
    const source = document.querySelectorAll(".line code")[2 - index];
    // Only move the newly inserted fragment. Let narrow screens wrap naturally.
    const part = document.createElement("span");
    const prefix = states[index - 1][0];
    part.textContent = value.slice(prefix.length);
    sample.replaceChildren(prefix, part);
    if (part.getClientRects().length === 1) {
      const start = source.getBoundingClientRect();
      const end = part.getBoundingClientRect();
      part.style.display = "inline-block";
      part.style.transformOrigin = "top left";
      part.animate(
        [
          {
            transform: `translate(${start.x - end.x}px,${start.y - end.y}px) scale(${start.width / end.width})`,
            color: "#ff7125",
            opacity: 0,
          },
          { opacity: 1, offset: 0.16 },
          { transform: "none", color: "#faf8f4" },
        ],
        { duration: 490, easing: "cubic-bezier(.19,.85,.28,1)" },
      );
    }
    gsap.fromTo(
      source,
      { scale: 1.07, color: "#ff853e" },
      {
        scale: 1,
        color: "#ddd",
        clearProps: "color,transform",
        duration: 0.55,
        ease: "power2.out",
        overwrite: true,
      },
    );
    gsap.fromTo(
      sample,
      { color: "#ff893e" },
      { color: "#faf8f4", duration: 0.8, overwrite: true },
    );
  }
});

gsap.matchMedia().add(motion.media, () => {
  const stage = document.querySelector<HTMLElement>(".stage")!;
  const rings = document.querySelector(".rings")!;
  const disposeWater = water(rings, stage);
  const intro = gsap.timeline({ defaults: { ease: "power3.out" } });
  if (window.scrollY < 20) {
    intro
      .from("h1 span", {
        yPercent: 34,
        opacity: 0,
        duration: 0.68,
        stagger: 0.065,
      })
      .from(
        ".hero p,.actions,#notice",
        { opacity: 0, y: 14, stagger: 0.07, duration: 0.48 },
        0.14,
      )
      .from(
        ".search-bar",
        {
          opacity: 0,
          scale: 0.84,
          y: 20,
          duration: 0.62,
          ease: "back.out(1.45)",
        },
        0.25,
      )
      .from(
        ".picker",
        {
          scaleX: 0.92,
          scaleY: 0.72,
          opacity: 0,
          clipPath: "inset(0 0 95% round 32px)",
          duration: 0.66,
          ease: "power4.out",
        },
        0.39,
      );
  }
  const x = gsap.quickTo(rings, "xPercent", {
    duration: 0.95,
    ease: "power3.out",
  });
  const y = gsap.quickTo(rings, "yPercent", {
    duration: 0.95,
    ease: "power3.out",
  });
  const tilt = gsap.quickTo(".device", "rotationY", {
    duration: 0.78,
    ease: "power3.out",
  });
  const lift = gsap.quickTo(".device", "rotationX", {
    duration: 0.78,
    ease: "power3.out",
  });
  gsap.set(".device", { transformPerspective: 1100 });
  const events = new AbortController();
  const opts = { signal: events.signal };
  stage.addEventListener(
    "pointermove",
    (e) => {
      if (e.pointerType !== "mouse") return;
      const rect = stage.getBoundingClientRect();
      const u = (e.clientX - rect.left) / rect.width - 0.5;
      const v = (e.clientY - rect.top) / rect.height - 0.5;
      x(-u * 2);
      y(-v * 4);
      tilt(u * 6);
      lift(-v * 5);
    },
    opts,
  );
  stage.addEventListener(
    "pointerleave",
    () => {
      x(0);
      y(0);
      tilt(0);
      lift(0);
    },
    opts,
  );

  // Start reveals on intersection so anchors and restored scroll positions work.
  const reveals = new IntersectionObserver((entries) => {
    for (const entry of entries) {
      if (!entry.isIntersecting) continue;
      reveals.unobserve(entry.target);
      if (entry.boundingClientRect.top < 0) continue;
      const el = entry.target;
      el.animate(
        [
          { transform: "translateY(24px)", opacity: 0 },
          { transform: "none", opacity: 1 },
        ],
        { duration: 620, easing: "cubic-bezier(.18,.85,.24,1)" },
      );
    }
  });
  document
    .querySelectorAll(".highlights article,.split>div,details")
    .forEach((el) => reveals.observe(el));
  return () => {
    events.abort();
    disposeWater?.();
    reveals.disconnect();
  };
});
