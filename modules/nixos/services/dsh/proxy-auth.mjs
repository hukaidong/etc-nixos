// DSH calls this provider for the page, API requests and WebSocket upgrades
// after its own Host/Origin checks. Only nginx knows the other copy of the key.
import { timingSafeEqual } from "node:crypto";
import { readFileSync } from "node:fs";

export const name = "dsh-nginx-auth";
export const inject = ["connection", "connection:authentication"];

export function apply(ctx, { keyFile }) {
  const key = readFileSync(keyFile, "utf8").trim();
  if (!/^[a-f0-9]{64}$/.test(key)) throw new Error("Invalid DSH proxy key");
  const expected = Buffer.from(key);

  // This single-user service has one owner, shared across browser tabs.
  const owner = ctx.connection.createPeer({ principal: { kind: "owner" } });
  ctx.connection.authentication.register({
    authenticate({ headers }) {
      const value = headers instanceof Headers
        ? headers.get("x-dsh-proxy-key")
        : headers["x-dsh-proxy-key"];
      if (typeof value !== "string" || Buffer.byteLength(value) !== expected.length) return;
      if (timingSafeEqual(Buffer.from(value), expected)) return owner;
    },
  });
}
