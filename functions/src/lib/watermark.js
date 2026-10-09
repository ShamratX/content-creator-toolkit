const sharp = require("sharp");

/**
 * Composites a small semi-transparent wordmark bottom-right (§9: watermark
 * is always applied server-side for free-tier output, never left to the
 * client, since a modified APK could otherwise strip a client-only mark).
 * Swap the SVG text for a real logo asset once brand art exists.
 */
async function applyWatermark(buffer) {
  const image = sharp(buffer);
  const { width = 1024, height = 1024 } = await image.metadata();
  const fontSize = Math.max(14, Math.round(width * 0.03));
  const padding = Math.round(width * 0.02);

  const svg = `
    <svg width="${width}" height="${height}">
      <style>
        .wm { fill: #ffffff; fill-opacity: 0.65; font-family: sans-serif; font-size: ${fontSize}px; font-weight: 600; }
        .wm-shadow { fill: #000000; fill-opacity: 0.35; font-family: sans-serif; font-size: ${fontSize}px; font-weight: 600; }
      </style>
      <text x="${width - padding + 1}" y="${height - padding + 1}" text-anchor="end" class="wm-shadow">Content Creator Toolkit</text>
      <text x="${width - padding}" y="${height - padding}" text-anchor="end" class="wm">Content Creator Toolkit</text>
    </svg>`;

  return image.composite([{ input: Buffer.from(svg), top: 0, left: 0 }]).toBuffer();
}

module.exports = { applyWatermark };
