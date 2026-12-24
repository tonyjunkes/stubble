import assert from "node:assert/strict";
import { it } from "node:test";

const base = process.env.STUBBLE_URL || "http://127.0.0.1:8637";

async function check(path, expected) {
    const response = await fetch(new URL(path, base), { redirect: "error" });
    assert.equal(response.status, 200);
    const body = Buffer.from(await response.arrayBuffer());
    assert.deepEqual(body, Buffer.from(expected));
}

it("escapes a standalone greeting", async () => {
    await check("/standalone/index.cfm", "Hello Ada &amp; Co!\n");
});

it("reuses compiled syntax with fresh data and partials", async () => {
    await check("/standalone/reuse.cfm", "Hello Ada!\nWelcome Grace!\n");
});

it("renders query rows through a file partial and overrides the parent heading", async () => {
    await check("/standalone/report.cfm", "Contributors\n- Ada &amp; Co\n- Grace\n");
});

it("expands interpolation and raw-body section lambdas", async () => {
    await check("/standalone/lambdas.cfm", "Hello Ada!\n[Hello Ada]\n");
});

it("renders with both WireBox injection and the ColdBox view helper", async () => {
    await check("/index.cfm?event=examples.index", "Handler: Ada &amp; Co\nView: Ada &amp; Co\n");
});
