import { chromium } from "playwright";
import assert from "node:assert/strict";
const browser = await chromium.launch();
const link = "https://ripple-one-alpha.vercel.app/";
try {
  for (const [width, reduced] of [
    [390, true],
    [1440, true],
    [320, true],
    [768, true],
    [1024, true],
    [390, false],
    [1440, false],
  ]) {
    const phone = width <= 720;
    const page = await browser.newPage({
      viewport: { width, height: phone ? 844 : 960 },
      reducedMotion: reduced ? "reduce" : "no-preference",
    });
    page.setDefaultTimeout(7000);
    const errors = [];
    page.on("pageerror", (e) => errors.push(e.message));
    await page.addInitScript(() =>
      Object.defineProperty(navigator, "clipboard", {
        value: {
          writeText: async (value) => {
            window.testLink = value;
          },
        },
      }),
    );
    await page.goto("http://localhost:4382/", { waitUntil: "networkidle" });
    await page.evaluate(() => document.fonts.ready);
    if (!reduced) await page.waitForTimeout(900);
    const checkLayout = async () =>
      assert(
        await page.evaluate(
          () =>
            document.documentElement.scrollWidth <= innerWidth &&
            [...document.images].every((i) => i.naturalWidth > 0),
        ),
      );
    await checkLayout();
    const verifyContrast = async () => {
      const issues = await page.evaluate(async () =>
        (
          await window.axe.run(document, { runOnly: ["color-contrast"] })
        ).violations.map((v) => v.nodes.map((n) => n.failureSummary)),
      );
      assert.deepEqual(issues, []);
    };
    if (reduced && [390, 1440].includes(width)) {
      await page.addScriptTag({ path: "node_modules/axe-core/axe.min.js" });
      await verifyContrast();
    }
    if (reduced) {
      assert.equal(await page.locator(".rings canvas").count(), 0);
      assert.equal(
        await page.evaluate(() => document.getAnimations().length),
        0,
      );
    }
    const actions = page.getByRole("button", {
      name: phone ? "Copy link for your Mac" : "Download for Mac",
      exact: true,
    });
    assert.equal(await actions.count(), 2);
    const cta = actions.first();
    const install = page.getByRole("link", { name: /How to install/ });
    assert.equal(await install.count(), 2);
    assert.equal(
      await install.first().getAttribute("href"),
      "https://github.com/hxr4/ripple/blob/main/docs/guide.md",
    );
    assert(
      !(await page
        .locator(phone ? ".download:visible" : ".copy:visible")
        .count()),
    );
    for (
      let n = 0;
      n < 8 && !(await cta.evaluate((e) => e === document.activeElement));
      n++
    )
      await page.keyboard.press("Tab");
    assert(
      await cta.evaluate(
        (e) =>
          e === document.activeElement &&
          getComputedStyle(e).outlineStyle === "solid",
      ),
    );
    await page.keyboard.press("Enter");
    if (phone) {
      assert.equal(await page.evaluate(() => window.testLink), link);
      await page.evaluate(
        () =>
          (navigator.clipboard.writeText = async () => {
            throw new Error("denied");
          }),
      );
      await page.keyboard.press("Enter");
      assert.equal(
        await page.locator(".hero .copy-status input").inputValue(),
        link,
      );
    } else {
      assert(await page.locator("dialog").isVisible());
      const installer = page.locator('dialog a[href$=".pkg"]');
      await installer.hover();
      await installer.evaluate(async (e) =>
        Promise.all(e.getAnimations().map((a) => a.finished)),
      );
      assert.deepEqual(
        await installer.evaluate((e) => [
          getComputedStyle(e).color,
          getComputedStyle(e).backgroundColor,
        ]),
        ["rgb(8, 8, 8)", "rgb(255, 99, 22)"],
      );
      if (reduced && width === 1440) await verifyContrast();
      await page.keyboard.press("Escape");
      assert(await cta.evaluate((e) => e === document.activeElement));
    }
    await page.keyboard.press("Tab");
    assert(await install.first().evaluate((e) => e === document.activeElement));
    await page.keyboard.press("Tab");
    assert(
      await page.locator("#next").evaluate((e) => e === document.activeElement),
    );
    await page.keyboard.press("Enter");
    assert.equal(await page.textContent("#sample span"), "ripple-user@");
    await page.keyboard.press("Meta+v");
    assert.equal(
      await page.textContent("#sample span"),
      "ripple-user@stage.example.com",
    );
    await checkLayout();
    await page.keyboard.press("Space");
    assert.equal(await page.textContent("#sample span"), "");
    for (let i = 0; i < 4; i++) {
      await page.keyboard.press("Tab");
      await page.keyboard.press("Enter");
    }
    assert.equal(await page.locator("details[open]").count(), 4);
    await checkLayout();
    if (reduced && [390, 1440].includes(width)) await verifyContrast();
    await actions.last().click();
    if (phone) {
      assert.equal(
        await page.locator(".final-action .copy-status input").inputValue(),
        link,
      );
    } else {
      assert(await page.locator("dialog").isVisible());
      await page.keyboard.press("Escape");
    }
    assert.deepEqual(errors, []);
    console.log(width, reduced ? "reduced" : "motion", "passed");
    await page.close();
  }
} finally {
  await browser.close();
}
