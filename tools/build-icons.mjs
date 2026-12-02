// Builds GatherMarker's marker glyphs from game-icons.net SVGs.
//
//   npm install          (once, in this folder)
//   npm run fetch        download the SVGs listed in icons.json into icons-src/, then build
//   npm run build        rebuild the PNGs from icons-src/
//
// Output: ../reframework/images/GatherMarker/<name>_<size>.png, CREDITS.txt next to
// them, and out/contact-sheet.png for a quick look at the whole set.
//
// Per icon and size it writes:
//   <name>_<size>.png           parchment-to-gold glyph with a thin dark outline
//   tint/<name>_o_<size>.png    the dark outline on its own (drawn under the fills)
//   tint/<name>_<c>_<size>.png  flat fill in one of 8 pure colours (k r g b c m y w)
// reframework-d2d can only change an image's opacity, not its colour, so the mod
// tints a glyph to any picked colour by layering up to four of the pure fills.

import { Resvg } from "@resvg/resvg-js";
import { mkdirSync, readFileSync, writeFileSync, existsSync } from "node:fs";
import { dirname, join } from "node:path";
import { fileURLToPath } from "node:url";

const here = dirname(fileURLToPath(import.meta.url));
const manifest = JSON.parse(readFileSync(join(here, "icons.json"), "utf8"));
const srcDir = join(here, "icons-src");
const outDir = join(here, "..", "reframework", "images", "GatherMarker");
const sheetDir = join(here, "out");

const STYLES = {
    // parchment fading to muted gold, dark warm outline
    glyph: { top: "#F2E9D0", bottom: "#C7B07A", stroke: "#17110C", strokeWidth: 26 },
    // Seeker's Tokens: brighter, so they stand out from everything else
    token: { top: "#FFFBE6", bottom: "#F2CF6A", stroke: "#2A1B05", strokeWidth: 26 },
};
const TINTS = { k: "#000000", r: "#FF0000", g: "#00FF00", b: "#0000FF",
    c: "#00FFFF", m: "#FF00FF", y: "#FFFF00", w: "#FFFFFF" };
const OUTLINE = { color: "#120D09", width: 46, overlap: 16 }; // overlap: how far it tucks under the fill
const GLYPH_SCALE = 0.84; // leaves room for the outline inside the 512 box

const srcPath = (icon) => join(srcDir, icon.author, icon.slug + ".svg");

async function fetchSources() {
    for (const icon of manifest.icons) {
        const url = `https://raw.githubusercontent.com/game-icons/icons/${manifest.commit}/${icon.author}/${icon.slug}.svg`;
        const res = await fetch(url);
        if (!res.ok) throw new Error(`${url}: HTTP ${res.status}`);
        mkdirSync(dirname(srcPath(icon)), { recursive: true });
        writeFileSync(srcPath(icon), await res.text());
        console.log("fetched", icon.author + "/" + icon.slug);
    }
}

// game-icons SVGs are a black 512x512 background path followed by the white glyph path(s).
function glyphPaths(svg) {
    const paths = [...svg.matchAll(/<path\b[^>]*\bd="([^"]+)"[^>]*>/g)].map((m) => m[1]);
    const glyph = paths.filter((d) => !/^M0 0h512v512H0z$/i.test(d.trim()));
    if (glyph.length === 0) throw new Error("no glyph path found");
    return glyph;
}

function themedSvg(icon) {
    const style = STYLES[icon.style || "glyph"];
    const scale = GLYPH_SCALE * (icon.scale || 1);
    const offset = (512 - 512 * scale) / 2;
    const d = glyphPaths(readFileSync(srcPath(icon), "utf8")).join(" ");
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">
  <defs>
    <linearGradient id="g" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="${style.top}"/>
      <stop offset="1" stop-color="${style.bottom}"/>
    </linearGradient>
  </defs>
  <g transform="translate(${offset} ${offset}) scale(${scale})">
    <path d="${d}" fill="url(#g)" stroke="${style.stroke}" stroke-width="${style.strokeWidth}"
          stroke-linejoin="round" paint-order="stroke"/>
  </g>
</svg>`;
}

function glyphGroup(icon, inner, defs = "") {
    const scale = GLYPH_SCALE * (icon.scale || 1);
    const offset = (512 - 512 * scale) / 2;
    return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">
  <defs>${defs}</defs>
  <g transform="translate(${offset} ${offset}) scale(${scale})">${inner}</g>
</svg>`;
}

function flatSvg(icon, color) {
    const d = glyphPaths(readFileSync(srcPath(icon), "utf8")).join(" ");
    return glyphGroup(icon, `<path d="${d}" fill="${color}"/>`);
}

// Outline only: the stroke with the glyph's interior masked out, except for a
// thin band that tucks under the fill so no background shows between the two.
function outlineSvg(icon) {
    const d = glyphPaths(readFileSync(srcPath(icon), "utf8")).join(" ");
    const mask = `<mask id="m" maskUnits="userSpaceOnUse" x="-64" y="-64" width="640" height="640">
      <rect x="-64" y="-64" width="640" height="640" fill="#fff"/>
      <path d="${d}" fill="#000"/>
      <path d="${d}" fill="none" stroke="#fff" stroke-width="${OUTLINE.overlap}" stroke-linejoin="round"/>
    </mask>`;
    return glyphGroup(icon, `<path d="${d}" fill="none" stroke="${OUTLINE.color}" stroke-width="${OUTLINE.width}"
      stroke-linejoin="round" mask="url(#m)"/>`, mask);
}

function render(svg, size) {
    return new Resvg(svg, { fitTo: { mode: "width", value: size } }).render().asPng();
}

function writeCredits() {
    const byAuthor = {};
    for (const icon of manifest.icons) (byAuthor[icon.author] ||= []).push(icon.title);
    const name = (a) => a[0].toUpperCase() + a.slice(1);
    const lines = [
        "GatherMarker marker icons",
        "",
        "Adapted (recoloured, outlined and resized) from icons made by " +
            Object.keys(byAuthor).map(name).join(" and ") + ",",
        "available on https://game-icons.net, licensed under CC BY 3.0",
        "(https://creativecommons.org/licenses/by/3.0/).",
        "",
        ...Object.entries(byAuthor).map(([a, titles]) => `${name(a)}: ${titles.join(", ")}.`),
        "",
    ];
    writeFileSync(join(outDir, "CREDITS.txt"), lines.join("\n"));
}

// Every glyph on a dark plate and on a mid-grey, at the largest and smallest size.
function writeContactSheet(pngs) {
    const cell = 112, cols = manifest.icons.length, rows = 4;
    const big = manifest.sizes[manifest.sizes.length - 1], small = manifest.sizes[0];
    let body = "";
    manifest.icons.forEach((icon, i) => {
        const x = i * cell;
        const img = (size, row) => {
            const pad = (cell - size) / 2;
            const href = "data:image/png;base64," + Buffer.from(pngs[icon.name][size]).toString("base64");
            return `<image x="${x + pad}" y="${row * cell + pad}" width="${size}" height="${size}" href="${href}"/>`;
        };
        body += `<circle cx="${x + cell / 2}" cy="${cell / 2}" r="${big * 0.56}" fill="#14100c"/>`;
        body += img(big, 0) + img(small, 1) + img(big, 2) + img(small, 3);
    });
    const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${cols * cell}" height="${rows * cell}">
  <rect width="100%" height="${2 * cell}" fill="#3a4a3a"/>
  <rect y="${2 * cell}" width="100%" height="${2 * cell}" fill="#9a9488"/>
  ${body}</svg>`;
    mkdirSync(sheetDir, { recursive: true });
    writeFileSync(join(sheetDir, "contact-sheet.png"), new Resvg(svg).render().asPng());
}

if (process.argv.includes("--fetch")) await fetchSources();

mkdirSync(join(outDir, "tint"), { recursive: true });
let count = 0;
const pngs = {};
for (const icon of manifest.icons) {
    if (!existsSync(srcPath(icon))) throw new Error(`missing ${srcPath(icon)} - run "npm run fetch"`);
    const svg = themedSvg(icon);
    pngs[icon.name] = {};
    for (const size of manifest.sizes) {
        const png = render(svg, size);
        pngs[icon.name][size] = png;
        count++;
        writeFileSync(join(outDir, `${icon.name}_${size}.png`), png);
    }
    const layers = { o: outlineSvg(icon) };
    for (const [key, color] of Object.entries(TINTS)) layers[key] = flatSvg(icon, color);
    for (const [key, layerSvg] of Object.entries(layers)) {
        for (const size of manifest.sizes) {
            writeFileSync(join(outDir, "tint", `${icon.name}_${key}_${size}.png`), render(layerSvg, size));
            count++;
        }
    }
}
writeCredits();
writeContactSheet(pngs);
console.log(`built ${count} PNGs into ${outDir}`);
