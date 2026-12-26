// Builds the 1024px source images for `npx @capacitor/assets generate` from the website's icons.
// Run from mobile/: node scripts/prepare-assets.mjs ..   (argument = folder holding icon-512.png)
import fs from "node:fs";
import path from "node:path";
import sharp from "sharp";

const src = process.argv[2] || "..";
const out = "assets";
fs.mkdirSync(out, { recursive: true });
const cream = { r: 255, g: 246, b: 214, alpha: 1 };
const dark = { r: 22, g: 20, b: 15, alpha: 1 };
const icon = path.join(src, "icon-512.png");
const mask = path.join(src, "maskable-512.png");

const up = (f, size) => sharp(f).resize(size, size, { kernel: "lanczos3" }).flatten({ background: cream }).png();
await up(icon, 1024).toFile(`${out}/icon-only.png`);
await up(mask, 1024).toFile(`${out}/icon-foreground.png`);
await sharp({ create: { width: 1024, height: 1024, channels: 4, background: cream } }).png().toFile(`${out}/icon-background.png`);

// splash: bee (from the maskable icon's centre) on cream / dark
const bee = await sharp(mask).extract({ left: 128, top: 128, width: 256, height: 256 }).resize(800, 800, { kernel: "lanczos3" }).png().toBuffer();
for (const [name, bg] of [["splash.png", cream], ["splash-dark.png", dark]]) {
  await sharp({ create: { width: 2732, height: 2732, channels: 4, background: bg } })
    .composite([{ input: bee, gravity: "centre" }]).png().toFile(`${out}/${name}`);
}
console.log("assets ready in", out);
