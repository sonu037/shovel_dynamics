// Turn the pictures that MATLAB exports of rope_rack_shovel.slx into clean SVG and PNG files for papers and slides.
// Presentation only. The faint small previews that Simulink draws inside subsystem blocks are taken out of the
// first two pictures; nothing else is changed.
// Usage: node convert_model_pictures.js <folder with the exported SVG files> <output folder>     (needs playwright)
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const pictures = [   // exported file, new name, take the previews out
  ['rope_rack_shovel', 'model_1_whole_model', true],
  ['rope_rack_shovel_Shovel_mechanics', 'model_2_shovel_mechanics', true],
  ['rope_rack_shovel_Shovel_mechanics_Hoist_rope', 'model_3_hoist_rope', false],
  ['rope_rack_shovel_Shovel_mechanics_Crowd_rack', 'model_4_crowd_rack', false],
  ['rope_rack_shovel_Shovel_mechanics_Handle_and_dipper', 'model_5_handle_and_dipper', false],
  ['rope_rack_shovel_Shovel_mechanics_Dipper_load', 'model_6_dipper_load', false],
  ['rope_rack_shovel_Hoist_drive', 'model_7_hoist_drive', false]];

// Previews are drawn at an odd scale that fits the block (such as 0.114917); block icons use round scales (such as 0.2).
function withoutPreviews(svg) {
  let removed = 0;
  const clean = svg.replace(/<g [^>]*>(?:(?!<g[ >])[\s\S])*?<\/g>/g, group => {
    const m = /^<g [^>]*transform="matrix\(([^,]+),([^,]+),/.exec(group);
    const scale = m ? Math.hypot(+m[1], +m[2]) : 1;
    if (scale >= 0.5 || Math.abs(scale - Math.round(scale * 100) / 100) < 1e-5) return group;
    removed += 1;
    return '';
  });
  return [clean, removed];
}

(async () => {
  const [source, target] = process.argv.slice(2);
  const browser = await chromium.launch();
  const page = await browser.newPage({ deviceScaleFactor: 3 });
  for (const [from, to, clear] of pictures) {
    let svg = fs.readFileSync(path.join(source, from + '.svg'), 'utf8'), removed = 0;
    if (clear) [svg, removed] = withoutPreviews(svg);
    fs.writeFileSync(path.join(target, to + '.svg'), svg);
    await page.setContent('<body style="margin:0;background:white">' + svg.slice(svg.indexOf('<svg')) + '</body>');
    const box = await page.locator('svg').boundingBox();
    await page.setViewportSize({ width: Math.ceil(box.width) + 4, height: Math.ceil(box.height) + 4 });
    await page.locator('svg').screenshot({ path: path.join(target, to + '.png') });
    console.log(to + ': ' + removed + ' preview parts taken out');
  }
  await browser.close();
})();
