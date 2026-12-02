import test from "node:test";
import assert from "node:assert/strict";
import { collectRuntimeCatalog, getRuntimeClientOptions } from "./get-runtime-models.mjs";

test("Runtime path selection uses the explicit installation without changing the parent environment", () => {
    const env = { COPILOT_CLI_PATH: "old-runtime", OTHER: "preserved" };
    const options = getRuntimeClientOptions(["--cli-path", "C:\\Program Files\\Copilot\\copilot.exe"], env);
    assert.equal(options.runtime.path, "C:\\Program Files\\Copilot\\copilot.exe");
    assert.equal(options.runtime.env.OTHER, "preserved");
    assert.equal(options.mode, "coding-agent");
    assert.equal(env.COPILOT_CLI_PATH, "old-runtime");
    assert.throws(() => getRuntimeClientOptions([]), /installed Copilot CLI path/);
    assert.throws(() => getRuntimeClientOptions(["--cli-path"]), /Expected --cli-path/);
    assert.throws(() => getRuntimeClientOptions(["--cli-path", " "]), /Expected --cli-path/);
    assert.throws(() => getRuntimeClientOptions(["--other", "path"]), /Expected --cli-path/);
});

test("Unauthenticated discovery never queries or publishes a model catalog", async () => {
    const result = await collectRuntimeCatalog({
        start: async () => {},
        getAuthStatus: async () => ({ isAuthenticated: false }),
        listModels: async () => { throw new Error("Must not query models"); },
    });
    assert.equal(result.status, "unavailable");
    assert.deepEqual(result.models, []);
});

test("Only explicit, whitelisted metadata is captured; unknown facts stay absent", async () => {
    const result = await collectRuntimeCatalog({
        start: async () => {},
        getAuthStatus: async () => ({ isAuthenticated: true, login: "not-persisted" }),
        getStatus: async () => ({ version: "fixture" }),
        listModels: async () => { throw new Error("Normalized catalog must not manufacture facts"); },
        rpc: { models: { list: async () => ({ models: [{
            id: "new-model",
            name: "New model",
            capabilities: { supports: { vision: true, toolCalls: true }, limits: { max_context_window_tokens: 1000000 } },
            policy: { state: "enabled", terms: "not-persisted" },
            metadata: { private: "not-persisted" },
        }] }) } },
    });
    assert.equal(result.models[0].vision, true);
    assert.equal(result.models[0].toolCalls, true);
    assert.equal(result.models[0].supportedReasoningEfforts, undefined);
    assert.equal(result.models[0].supportedContextTiers, undefined);
    assert.equal(JSON.stringify(result).includes("not-persisted"), false);
});

test("Catalog errors propagate rather than manufacturing available models", async () => {
    await assert.rejects(collectRuntimeCatalog({
        start: async () => { throw new Error("fixture outage"); },
    }), /fixture outage/);
});

test("Installed-runtime tool metadata is retained only when explicit flags agree", async () => {
    for (const [supports, expected] of [
        [{ tool_calls: true }, true],
        [{ toolCalls: false, tool_calls: true }, undefined],
    ]) {
        const result = await collectRuntimeCatalog({
            start: async () => {},
            getAuthStatus: async () => ({ isAuthenticated: true }),
            getStatus: async () => ({ version: "1.0.116" }),
            rpc: { models: { list: async () => ({ models: [{ id: "model", capabilities: { supports } }] }) } },
        });

        assert.equal(result.models[0].toolCalls, expected);
    }
});

test("SDK amounts retain verified billing units and unknown units never become prices", async () => {
    for (const unit of ["nano_aiu", "unrecognized"]) {
        const result = await collectRuntimeCatalog({
            start: async () => {},
            getAuthStatus: async () => ({ isAuthenticated: true }),
            getStatus: async () => ({ version: "fixture" }),
            rpc: { models: {
                list: async () => ({ models: [{
                    id: "model", billing: { tokenPrices: { inputPrice: 42, longContext: { maxPromptTokens: 200000 } } },
                }] }),
                listTokenPriceUnits: async () => ({ units: [{ modelId: "model", unit }] }),
            } },
        });
        assert.equal(result.models[0].tokenPrices.inputPrice, unit === "nano_aiu" ? 42 : undefined);
        assert.equal(result.models[0].tokenPriceUnit, unit === "nano_aiu" ? unit : undefined);
        assert.equal(result.models[0].tokenPrices.longContext.maxPromptTokens, 200000);
        if (unit === "unrecognized") assert.match(result.metadataWarnings.join(" "), /units unknown/);
    }
});
