// Builds the 1024px source images for `npx @capacitor/assets generate` from the website's icons.
// Run from mobile/: node scripts/prepare-assets.mjs ..   (argument = folder holding icon-512.png and logo.png)
import fs from "node:fs";
import path from "node:path";
import sharp from "sharp";

const src = process.argv[2] || "..";
const out = "assets";
fs.mkdirSync(out, { recursive: true });
let hex = "#0E1D29";
try { hex = fs.readFileSync(path.join(src, "brand", "background.txt"), "utf8").trim() || hex; } catch { /* default */ }
const bg = { r: parseInt(hex.slice(1, 3), 16), g: parseInt(hex.slice(3, 5), 16), b: parseInt(hex.slice(5, 7), 16), alpha: 1 };
const icon = path.join(src, "icon-512.png");
const mask = path.join(src, "maskable-512.png");
const logo = fs.existsSync(path.join(src, "logo.png")) ? path.join(src, "logo.png") : icon;

const up = (f, size) => sharp(f).resize(size, size, { kernel: "lanczos3" }).flatten({ background: bg }).png();
await up(icon, 1024).toFile(`${out}/icon-only.png`);
await up(mask, 1024).toFile(`${out}/icon-foreground.png`);
await sharp({ create: { width: 1024, height: 1024, channels: 4, background: bg } }).png().toFile(`${out}/icon-background.png`);

// splash: the full logo (emblem + name) centred on the logo's background colour
const art = await sharp(logo).resize(1100, 1100, { fit: "inside", kernel: "lanczos3" }).png().toBuffer();
for (const name of ["splash.png", "splash-dark.png"]) {
  await sharp({ create: { width: 2732, height: 2732, channels: 4, background: bg } })
    .composite([{ input: art, gravity: "centre" }]).png().toFile(`${out}/${name}`);
}
console.log("assets ready in", out, "background", hex);
