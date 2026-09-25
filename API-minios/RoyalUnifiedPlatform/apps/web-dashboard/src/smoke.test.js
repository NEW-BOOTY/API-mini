// Copyright © 2026 Devin B. Royal. All Rights Reserved.
import fs from "node:fs";

const app = fs.readFileSync(new URL("./App.jsx", import.meta.url), "utf8");
if (!app.includes("Customer SaaS Dashboard")) {
  throw new Error("web dashboard smoke test failed");
}
console.log("web dashboard smoke test passed");
// Copyright © 2026 Devin B. Royal. All Rights Reserved.
