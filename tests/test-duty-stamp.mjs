import assert from "node:assert/strict";
import {inspectPngData,fitGraphic} from "../tamkeen-duty-stamp.mjs";
// Fictional single-pixel PNG. No institutional mark or personnel data.
const png="data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jR8sAAAAASUVORK5CYII=";
assert.deepEqual(inspectPngData(png),{width:1,height:1,byteLength:68});
assert.throws(()=>inspectPngData("data:image/png;base64,AAAA"));
assert.throws(()=>inspectPngData("data:image/svg+xml;base64,AAAA"));
const g=fitGraphic([50,600,120,60],100,100);
assert.equal(g.width,g.height);assert(g.x>=50&&g.y>=600&&g.x+g.width<=170&&g.y+g.height<=660);
assert.throws(()=>fitGraphic([0,0,0,20],500,300));console.log("PASS: fictional PNG validation, format rejection, proportional placement");
