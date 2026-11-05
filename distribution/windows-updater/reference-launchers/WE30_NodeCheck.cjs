"use strict";
function supported(version) {
  const match = /^(\d+)\.(\d+)\.(\d+)/.exec(version);
  if (!match) return false;
  const major = Number(match[1]), minor = Number(match[2]);
  return major > 22 || (major === 22 && minor >= 12);
}
module.exports = {supported};
if (require.main === module) {
  if (!supported(process.versions.node)) {
    console.error("HATA: Node.js " + process.version + " desteklenmiyor.");
    console.error("Node.js 24 LTS onerilir. Minimum surum 22.12 gereklidir.");
    process.exitCode = 2;
  } else {
    console.log("WORLD ENGINE WE-03.0 | Node.js " + process.version);
  }
}
