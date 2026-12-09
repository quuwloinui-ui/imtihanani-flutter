// يبني ملف _worker.js الجاهز للنشر من الملفات الصغيرة في src/
//   node build.mjs          → يكتب _worker.js
//   node build.mjs --check  → يفشل إن كان _worker.js لا يطابق src/ (يُستخدم في CI)
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const srcDir = path.join(here, "src");
const out = path.join(here, "_worker.js");

// الترتيب بالأرقام في أسماء الملفات: 0x أساسيات، 1x مسارات api()، 3x نهاية الملف
const files = fs.readdirSync(srcDir).filter((f) => f.endsWith(".part.js")).sort();
if (!files.length) throw new Error("لا توجد ملفات في src/");
const built = files.map((f) => fs.readFileSync(path.join(srcDir, f), "utf8")).join("");

if (process.argv.includes("--check")) {
  const cur = fs.existsSync(out) ? fs.readFileSync(out, "utf8") : "";
  if (cur !== built) {
    console.error("_worker.js لا يطابق src/ — شغّل: node build.mjs");
    process.exit(1);
  }
  console.log("OK: _worker.js مطابق لملفات src/ (" + files.length + " ملفاً)");
} else {
  fs.writeFileSync(out, built);
  console.log("تم بناء _worker.js من " + files.length + " ملفاً");
}
