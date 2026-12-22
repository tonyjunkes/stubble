import assert from "node:assert/strict";
import { existsSync, readFileSync } from "node:fs";
import { it } from "node:test";

function read(path) {
    return readFileSync(new URL(path, import.meta.url), "utf8").replaceAll("\r\n", "\n");
}

it("shows the standalone migration exercised by the HTTP reuse example", () => {
    const [snippet] = snippets();
    assert.ok(read("standalone/reuse.cfm").includes(snippet));
});

function snippets() {
    return Array.from(read("../docs/migration.md").matchAll(/```cfml\n([\s\S]+?)\n```/g), match => match[1]);
}

it("uses the ColdBox configuration, handler and view exercised by the harness", () => {
    const [, settings, handler, view] = snippets();
    assert.ok(read("config/Coldbox.cfc").includes(settings));
    assert.ok(read("handlers/Examples.cfc").replace(/^[ \t]+/gm, "").includes(handler));
    assert.ok(read("views/example.cfm").includes(view));
});

it("keeps upgrade and contribution instructions reachable from the checkout", () => {
    const readme = read("../README.md");
    for (const path of ["docs/migration.md", "CONTRIBUTING.md"]) {
        assert.ok(readme.includes("](" + path + ")"), path);
    }
    for (const path of ["README.md", "CONTRIBUTING.md", "AGENTS.md", "docs/migration.md", "docs/standalone.md", "docs/coldbox.md"]) {
        const file = new URL("../" + path, import.meta.url);
        for (const [, href] of read("../" + path).matchAll(/\]\(([^)]+)\)/g)) {
            const link = new URL(href, file);
            if (link.protocol === "file:") assert.ok(existsSync(link), link.href);
        }
    }
});
