import { randomBytes } from "node:crypto";
import { writeFileSync, readFileSync } from "node:fs";
const sample = readFileSync(".env.example", "utf8");
const config = sample
  .replace(
    "ADMIN_PASSWORD=",
    "ADMIN_PASSWORD=" + randomBytes(18).toString("hex"),
  )
  .replace("APP_SECRET=", "APP_SECRET=" + randomBytes(36).toString("hex"));
try {
  writeFileSync(".env", config, { flag: "wx", mode: 0o600 });
  console.log(
    "Created backend/.env. Keep it private. See ADMIN_PASSWORD for the first Studio sign-in.",
  );
} catch (e) {
  if (e.code !== "EEXIST") throw e;
  console.log("Existing configuration preserved.");
}
