// Copyright © 2026 Devin B. Royal. All Rights Reserved.
import fs from "node:fs";

const app = fs.readFileSync(new URL("./App.jsx", import.meta.url), "utf8");
if (!app.includes("Royal Admin Console")) {
  throw new Error("admin console smoke test failed");
}
console.log("admin console smoke test passed");
// Copyright © 2026 Devin B. Royal. All Rights Reserved.
