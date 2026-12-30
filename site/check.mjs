import { chromium } from "playwright";
import assert from "node:assert/strict";
const browser = await chromium.launch();
try {
  for (const width of [1440, 390, 320, 768, 1024]) {
    const page = await browser.newPage({
      viewport: { width, height: width > 1000 ? 960 : 844 },
      reducedMotion:
        width === 1440 || width === 390 ? "no-preference" : "reduce",
    });
    const errors = [];
    page.on("pageerror", (e) => errors.push(e.message));
    page.setDefaultTimeout(3000);
    await page.goto("http://localhost:4382/", { waitUntil: "networkidle" });
    await page.evaluate(() => document.fonts.ready);
    if (process.env.CAPTURE) await page.waitForTimeout(1100);
    if (process.env.CAPTURE)
      await page.screenshot({
        fullPage: true,
        path: "/tmp/ripple-" + width + ".png",
      });
    assert(
      await page.evaluate(
        () =>
          document.documentElement.scrollWidth <= innerWidth &&
          [...document.images].every((i) => i.naturalWidth > 0),
      ),
    );
    await page.locator(".download").first().click();
    assert(await page.locator("dialog").isVisible());
    assert.equal(await page.locator("dialog .links a").count(), 2);
    const installer = page.locator('dialog a[href$=".pkg"]');
    await installer.hover();
    await installer.evaluate(async (link) => {
      await Promise.all(
        link.getAnimations().map((animation) => animation.finished),
      );
    });
    const colors = await installer.evaluate((link) => {
      const style = getComputedStyle(link);
      return [style.color, style.backgroundColor];
    });
    assert.deepEqual(colors, ["rgb(8, 8, 8)", "rgb(255, 99, 22)"]);
    await page.keyboard.press("Escape");
    for (const item of await page.locator("summary").all()) await item.click();
    assert.equal(await page.locator("details[open]").count(), 6);
    for (const text of [
      "",
      "ripple-user@",
      "ripple-user@stage.example.com",
      "",
    ]) {
      await page.click("#next");
      assert.equal(await page.textContent("#sample span"), text);
    }
    await page.locator(".download").last().click();
    await page.click("dialog button");
    assert(!(await page.locator("dialog").isVisible()));
    assert.deepEqual(errors, []);
    console.log(width, "passed");
    await page.close();
  }
} finally {
  await browser.close();
}
