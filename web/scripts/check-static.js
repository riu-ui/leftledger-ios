import { accessSync } from "node:fs";

const required = [
  "index.html",
  "manifest.webmanifest",
  "sw.js",
  "css/app.css",
  "js/app.js",
  "js/engine.js",
  "js/db.js",
  "js/i18n.js",
  "icons/apple-touch-icon.png",
  "icons/icon-192.png",
  "icons/icon-512.png",
];

for (const file of required) accessSync(file);
console.log("Leftledger web static files are present.");
