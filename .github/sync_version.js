// CI 专用：把 version.json 的 version / minVersionCode 同步成 pubspec 的版本。
// 只在 commit message 以 release: 开头的构建里被调用（见 build.yml）。
const fs = require('fs');

const pub = fs.readFileSync('pubspec.yaml', 'utf8');
const m = /^version:\s*([0-9.]+)\+(\d+)/m.exec(pub);
if (!m) {
  console.error('pubspec.yaml 里没找到 version: x.y.z+N');
  process.exit(1);
}
const ver = m[1];
const code = Number(m[2]);

const p = 'version.json';
const d = JSON.parse(fs.readFileSync(p, 'utf8'));
if (d.version === ver && d.minVersionCode === code) {
  console.log('version.json 已是最新，跳过');
  process.exit(0);
}
d.version = ver;
d.minVersionCode = code;
d.updated = new Date().toISOString().slice(0, 10);
fs.writeFileSync(p, JSON.stringify(d, null, 2) + '\n');
console.log('version.json 已同步 →', ver, code);
