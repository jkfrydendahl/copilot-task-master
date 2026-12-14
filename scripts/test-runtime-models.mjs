import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { createRequire } from "node:module";
import { createServer } from "node:net";
import { CopilotClient, RuntimeConnection } from "@microsoft/copilot-sdk";
import { collectRuntimeCatalog, getRuntimeClientOptions } from "./get-runtime-models.mjs";

function guardedRuntimeFixture({ diagnose = async () => ({ available: true }), patch = { success: true, pluginHookCount: 0 },
    plugins = { plugins: [], warnings: [] }, sessionPlugins = plugins } = {}) {
    const policy = { account: "PRIVATE_CANARY", resolved: { source: "none", failClosed: false, deviceManaged: false,
        serverManaged: false, bypassPermissionsDisabled: false, managedKeys: [] },
        layers: [{ source: "device" }, { source: "server" }], diagnostics: [] };
    const models = [{ id: "new-model", name: "New model", provider: { id: "copilot" } }];
    const calls = [];
    let options;
    const client = {
        start: async () => {},
        forceStop: async () => { calls.push("stop"); },
        listSessions: async () => options ? [{ sessionId: options.sessionId }] : [],
        deleteSession: async id => { assert.equal(id, options.sessionId); calls.push("delete"); },
        getAuthStatus: async () => ({ isAuthenticated: true, login: "PRIVATE_CANARY" }),
        getStatus: async () => ({ version: "1.2.3" }),
        rpc: {
            models: { list: async () => ({ models }) },
            plugins: { builtin: { set: async () => ({}) }, list: async () => plugins },
            managedSettings: { resolve: async () => policy },
            hooks: { discover: async () => ({ hooks: [], warnings: [], errors: [] }) },
            mcp: { discover: async () => ({ servers: [{ name: "private-mcp", enabled: true, source: "builtin" }], diagnostics: [] }) },
        },
        createSession: async value => {
            options = value;
            calls.push("create");
            return { sessionId: value.sessionId, permissionModeResult: { success: true, mode: "manual" }, rpc: {
                options: { update: async () => patch }, permissions: { getMode: async () => ({ mode: "manual" }) },
                gitHubAuth: { getStatus: async () => ({ isAuthenticated: true, hasGitHubToken: true, login: "PRIVATE_CANARY" }) },
                managedSettings: { get: async () => policy.resolved }, plugins: { list: async () => sessionPlugins },
                mcp: { listConfigured: async () => ({ servers: [{ name: "private-mcp", enabled: false, live: { status: "disabled" } }] }) },
                model: { list: async () => ({ list: models }) },
                providers: { models: { diagnose: async pair => { calls.push("diagnose"); return diagnose(pair); } } },
            } };
        },
    };
    return { client, calls, get options() { return options; }, models, policy };
}

test("Opted-in discovery records provider-qualified cached selectability and cleans up without inference", async () => {
    const fixture = guardedRuntimeFixture({ diagnose: async pair => {
        assert.deepEqual(pair, { selectionId: "new-model", providerId: "copilot" });
        return { available: true, account: "PRIVATE_CANARY", transcript: "PRIVATE_CANARY" };
    } });
    const result = await collectRuntimeCatalog(fixture.client, { verifySelectability: true, sdkVersion: "2.0.5" });
    assert.equal(result.models[0].selectability?.state, "selectable");
    assert.equal(result.models[0].policyState, undefined);
    assert.equal(result.models[0].selectability.runtimeVersion, "1.2.3");
    assert.equal(result.models[0].selectability.sdkVersion, "2.0.5");
    assert.deepEqual(fixture.calls, ["create", "diagnose", "delete", "stop"]);
    assert.equal(fixture.options.execution.maxToolTurns, 0);
    assert.deepEqual(fixture.options.tools.availableTools, []);
    assert.deepEqual(fixture.options.mcp.disabledServers, ["private-mcp"]);
    assert.equal(fixture.options.skills.enabled, false);
    assert.equal(fixture.options.hooks.enableHostHooks, false);
    assert.equal(JSON.stringify(result).includes("PRIVATE_CANARY"), false);
    assert.equal(JSON.stringify(result).includes("private-mcp"), false);
});

test("Disabled plugin inventories use the published global and session contracts", async () => {
    for (const restrictions of [{}, { required: false, managed: false, managedDesiredEnabled: false }]) {
        const plugins = [
            { name: "PLUGIN_PRIVATE_CANARY", marketplace: "", enabled: false, ...restrictions },
            { name: "disabled-fixture", marketplace: "", enabled: false, ...restrictions },
        ];
        const fixture = guardedRuntimeFixture({ plugins: { plugins, warnings: [] }, sessionPlugins: { plugins } });
        const result = await collectRuntimeCatalog(fixture.client, { verifySelectability: true, sdkVersion: "2.0.5" });
        assert.equal(result.models[0].selectability?.state, "selectable");
        assert.equal(JSON.stringify(result).includes("PLUGIN_PRIVATE_CANARY"), false);
    }
});

test("Active, restricted, malformed or warned plugin inventories fail before diagnostics", async () => {
    const plugin = { name: "disabled-fixture", marketplace: "", enabled: false };
    const inventories = [
        { plugins: [{ ...plugin, enabled: true }], warnings: [] },
        { plugins: [{ ...plugin, enabled: "false" }], warnings: [] },
        ...["required", "managed", "managedDesiredEnabled"].flatMap(key => [true, "false", null]
            .map(value => ({ plugins: [{ ...plugin, [key]: value }], warnings: [] }))),
        { plugins: [null], warnings: [] },
        { plugins: null, warnings: [] },
        { plugins: [], warnings: ["PLUGIN_PRIVATE_CANARY"] },
        { plugins: [], warnings: null },
        { plugins: [], warnings: undefined },
    ];
    for (const inventory of inventories) {
        for (const stage of ["global", "session"]) {
            const fixture = guardedRuntimeFixture(stage === "global" ? { plugins: inventory } : { sessionPlugins: inventory });
            await assert.rejects(collectRuntimeCatalog(fixture.client, { verifySelectability: true, sdkVersion: "2.0.5" }),
                error => /plugin sources|session plugins/.test(error.message) && !error.message.includes("PLUGIN_PRIVATE_CANARY"));
            assert.equal(fixture.calls.includes("diagnose"), false);
        }
    }
    const missingWarnings = guardedRuntimeFixture({ plugins: { plugins: [] } });
    await assert.rejects(collectRuntimeCatalog(missingWarnings.client, { verifySelectability: true, sdkVersion: "2.0.5" }),
        /plugin sources/);
    assert.equal(missingWarnings.calls.includes("diagnose"), false);
});

test("Cached diagnostic problems stay model-scoped while guard and transport failures prevent publication", async () => {
    for (const [result, expected, reason] of [
        [{ available: false }, "unavailable", "diagnostic_unavailable"],
        [{}, "unknown", "diagnostic_missing_availability"],
        [{ available: "true" }, "unknown", "diagnostic_malformed"],
        [null, "unknown", "diagnostic_malformed"],
        [Object.assign(new Error("PRIVATE_CANARY"), { code: -32601 }), "unknown", "diagnostic_unsupported"],
    ]) {
        const fixture = guardedRuntimeFixture({ diagnose: async pair => {
            if (pair.selectionId === "other-model") return { available: true };
            if (result instanceof Error) throw result;
            return result;
        } });
        fixture.models.push({ id: "other-model", provider: { id: "copilot" } });
        const catalog = await collectRuntimeCatalog(fixture.client, { verifySelectability: true, sdkVersion: "2.0.5" });
        assert.equal(catalog.models[0].selectability.state, expected);
        assert.equal(catalog.models[0].selectability.reasonCode, reason);
        assert.equal(catalog.models[1].selectability.state, "selectable");
        assert.deepEqual(fixture.calls, ["create", "diagnose", "diagnose", "delete", "stop"]);
        assert.equal(JSON.stringify(catalog).includes("PRIVATE_CANARY"), false);
    }
    for (const patch of [{ success: false }, { success: true }, { success: true, pluginHookCount: 1 }]) {
        const fixture = guardedRuntimeFixture({ patch });
        await assert.rejects(collectRuntimeCatalog(fixture.client, { verifySelectability: true, sdkVersion: "2.0.5" }),
            /post-create guards/);
        assert.deepEqual(fixture.calls, ["create", "delete", "stop"]);
    }
    const fixture = guardedRuntimeFixture({ diagnose: async () => { throw new Error("PRIVATE_CANARY"); } });
    await assert.rejects(collectRuntimeCatalog(fixture.client, { verifySelectability: true, sdkVersion: "2.0.5" }),
        /diagnostic transport failed/);
    assert.deepEqual(fixture.calls, ["create", "diagnose", "delete", "stop"]);
});

test("Guarded discovery stops at its deadline and cleans up rather than publishing partial success", async () => {
    const fixture = guardedRuntimeFixture({ diagnose: async () => new Promise(() => {}) });
    await assert.rejects(collectRuntimeCatalog(fixture.client, { verifySelectability: true, sdkVersion: "2.0.5", timeoutMs: 25 }),
        /discovery deadline exceeded/);
    assert.deepEqual(fixture.calls, ["create", "diagnose", "delete", "stop"]);
});

test("Deadline cleanup waits for late session creation and never resumes cleanup after unexpected activity", async () => {
    for (const unexpected of [false, true]) {
        const fixture = guardedRuntimeFixture();
        const create = fixture.client.createSession;
        fixture.client.createSession = async options => {
            await new Promise(resolve => setTimeout(resolve, 75));
            const session = await create(options);
            if (unexpected) options.events.onEvent({ type: "assistant.turn_start", data: {} });
            return session;
        };
        await assert.rejects(collectRuntimeCatalog(fixture.client, {
            verifySelectability: true, sdkVersion: "2.0.5", timeoutMs: 25,
        }), /discovery deadline exceeded|unexpected execution/);
        assert.equal(fixture.calls.includes("diagnose"), false);
        if (unexpected) {
            assert.equal(fixture.calls.includes("delete"), false);
            assert.equal(fixture.calls.at(-1), "stop");
        } else {
            assert.deepEqual(fixture.calls, ["create", "delete", "stop"]);
        }
    }
});

test("Guarded catalog failures never forward private remote messages", async () => {
    const fixture = guardedRuntimeFixture();
    fixture.client.rpc.models.list = async () => { throw new Error("Guarded selectability: PRIVATE_CANARY"); };
    await assert.rejects(collectRuntimeCatalog(fixture.client, { verifySelectability: true, sdkVersion: "2.0.5" }),
        error => !error.message.includes("PRIVATE_CANARY") && /runtime metadata/.test(error.message));
    assert.deepEqual(fixture.calls, ["stop"]);
});

test("Global guard and session-catalog failures cannot become publishable unknown diagnostics", async () => {
    for (const kind of ["policy-rpc", "catalog-rpc", "catalog-envelope"]) {
        const fixture = guardedRuntimeFixture();
        if (kind === "policy-rpc") {
            fixture.client.rpc.managedSettings.resolve = async () => {
                throw Object.assign(new Error("PRIVATE_CANARY"), { code: -32602 });
            };
        } else {
            const create = fixture.client.createSession;
            fixture.client.createSession = async options => {
                const session = await create(options);
                session.rpc.model.list = async () => {
                    if (kind === "catalog-rpc") throw Object.assign(new Error("PRIVATE_CANARY"), { code: -32601 });
                    return { models: fixture.models };
                };
                return session;
            };
        }
        await assert.rejects(collectRuntimeCatalog(fixture.client, { verifySelectability: true, sdkVersion: "2.0.5" }),
            error => !error.message.includes("PRIVATE_CANARY") && /metadata preflight|session model catalog/.test(error.message));
        assert.equal(fixture.calls.includes("diagnose"), false);
        assert.equal(fixture.calls.at(-1), "stop");
    }
});

test("Unexpected activity cannot leave emergency client shutdown unbounded", { timeout: 15000 }, async () => {
    const fixture = guardedRuntimeFixture();
    const create = fixture.client.createSession;
    fixture.client.createSession = async options => {
        const session = await create(options);
        options.events.onEvent({ type: "assistant.turn_start", data: {} });
        return session;
    };
    fixture.client.forceStop = async () => { fixture.calls.push("stop"); return new Promise(() => {}); };
    await assert.rejects(collectRuntimeCatalog(fixture.client, { verifySelectability: true, sdkVersion: "2.0.5", timeoutMs: 25 }),
        /runtime cleanup failed|runtime stop failure/);
    assert.equal(fixture.calls.includes("diagnose"), false);
});

test("Unknown provider identities and unsupported initialization never trigger guessed diagnostics", async () => {
    const fixture = guardedRuntimeFixture();
    fixture.models[0].provider.id = "";
    const catalog = await collectRuntimeCatalog(fixture.client, { verifySelectability: true, sdkVersion: "2.0.5" });
    assert.equal(catalog.models[0].selectability.reasonCode, "model_provider_identity_unresolved");
    assert.deepEqual(fixture.calls, ["create", "delete", "stop"]);
    const unsupported = guardedRuntimeFixture();
    unsupported.client.createSession = async () => {
        unsupported.calls.push("create");
        throw Object.assign(new Error("PRIVATE_CANARY"), { code: -32602 });
    };
    const unknown = await collectRuntimeCatalog(unsupported.client, { verifySelectability: true, sdkVersion: "2.0.5" });
    assert.equal(unknown.models[0].selectability.state, "unknown");
    assert.equal(unknown.models[0].selectability.reasonCode, "guarded_session_unsupported");
    assert.deepEqual(unsupported.calls, ["create", "stop"]);
    assert.equal(JSON.stringify(unknown).includes("PRIVATE_CANARY"), false);
});

test("Published model, sampling and MCP-auth execution events stop discovery before diagnostics", async () => {
    for (const type of ["model.call_finished", "model.call_failure", "sampling.requested", "mcp.headers_refresh_required", "tool.execution_complete"]) {
        const fixture = guardedRuntimeFixture();
        const create = fixture.client.createSession;
        fixture.client.createSession = async options => {
            const session = await create(options);
            options.events.onEvent({ type, data: {} });
            return session;
        };
        await assert.rejects(collectRuntimeCatalog(fixture.client, { verifySelectability: true, sdkVersion: "2.0.5" }),
            /unexpected execution/);
        assert.equal(fixture.calls.includes("diagnose"), false);
        assert.equal(fixture.calls.includes("delete"), false);
    }
});

test("Malformed effective MCP activity cannot masquerade as an inactive guarded server", async () => {
    const fixture = guardedRuntimeFixture();
    const create = fixture.client.createSession;
    fixture.client.createSession = async options => {
        const session = await create(options);
        session.rpc.mcp.listConfigured = async () => ({ servers: [{
            name: "private-mcp", enabled: false, live: { status: "disabled", toolsLoaded: "true" },
        }] });
        return session;
    };
    await assert.rejects(collectRuntimeCatalog(fixture.client, { verifySelectability: true, sdkVersion: "2.0.5" }),
        /effective MCP activity/);
    assert.deepEqual(fixture.calls, ["create", "delete", "stop"]);
});

test("Policy preflight and early execution prevent diagnostics; partial creation and deletion failures are explicit", async () => {
    const restricted = guardedRuntimeFixture();
    restricted.policy.resolved.deviceManaged = true;
    await assert.rejects(collectRuntimeCatalog(restricted.client, { verifySelectability: true, sdkVersion: "2.0.5" }),
        /policy is not qualified/);
    assert.deepEqual(restricted.calls, ["stop"]);
    const early = guardedRuntimeFixture();
    const create = early.client.createSession;
    early.client.createSession = async options => {
        const session = await create(options);
        options.events.onEvent({ type: "assistant.turn_start", data: {} });
        return session;
    };
    await assert.rejects(collectRuntimeCatalog(early.client, { verifySelectability: true, sdkVersion: "2.0.5" }),
        /unexpected execution/);
    assert.equal(early.calls.includes("diagnose"), false);
    assert.equal(early.calls.includes("delete"), false);
    const partial = guardedRuntimeFixture();
    let allocated;
    partial.client.listSessions = async () => allocated ? [{ sessionId: allocated }] : [];
    partial.client.createSession = async options => {
        allocated = options.sessionId;
        throw Object.assign(new Error("PRIVATE_CANARY"), { code: -32602 });
    };
    partial.client.deleteSession = async id => { assert.equal(id, allocated); partial.calls.push("delete"); };
    await collectRuntimeCatalog(partial.client, { verifySelectability: true, sdkVersion: "2.0.5" });
    assert.deepEqual(partial.calls, ["delete", "stop"]);
    const failed = guardedRuntimeFixture();
    failed.client.deleteSession = async () => { throw new Error("PRIVATE_CANARY"); };
    await assert.rejects(collectRuntimeCatalog(failed.client, { verifySelectability: true, sdkVersion: "2.0.5" }),
        /owned session cleanup failed/);
    assert.equal(failed.calls.at(-1), "stop");
});

test("Ordinary discovery remains catalog-only and opt-in startup controls are child-local", async () => {
    const fixture = guardedRuntimeFixture();
    const catalog = await collectRuntimeCatalog(fixture.client);
    assert.deepEqual(fixture.calls, []);
    assert.equal(catalog.models[0].selectability, undefined);
    const env = { COPILOT_PLUGIN_DIR_ONLY: "false", OTHER: "preserved" };
    const options = getRuntimeClientOptions(["--cli-path", "C:\\Copilot\\copilot.exe", "--verify-selectability"], env);
    assert.equal(options.runtime.env.COPILOT_PLUGIN_DIR_ONLY, "true");
    assert.equal(env.COPILOT_PLUGIN_DIR_ONLY, "false");
    assert.throws(() => getRuntimeClientOptions(["--cli-path", "C:\\Copilot\\copilot.exe", "--other"]));
});

test("The installed public SDK serializes guarded discovery and requires an explicit post-create acknowledgement", async () => {
    const sdkPackage = new URL("../node_modules/@microsoft/copilot-sdk/package.json", import.meta.url);
    const sdkVersion = JSON.parse(readFileSync(sdkPackage, "utf8")).version;
    const require = createRequire(sdkPackage);
    const { createMessageConnection, StreamMessageReader, StreamMessageWriter } = require("vscode-jsonrpc/node");
    const plugins = [{ name: "disabled-fixture", marketplace: "", enabled: false }];
    const fixture = guardedRuntimeFixture({ plugins: { plugins, warnings: [] } });
    const packets = [];
    const sockets = new Set();
    const connections = [];
    let allocated;
    let updates = 0;
    let early = false;
    const handlers = {
        connect: () => ({ protocolVersion: 4 }),
        "auth.getStatus": fixture.client.getAuthStatus,
        "status.get": fixture.client.getStatus,
        "models.list": fixture.client.rpc.models.list,
        "managedSettings.resolve": fixture.client.rpc.managedSettings.resolve,
        "plugins.builtin.set": () => ({}),
        "plugins.list": fixture.client.rpc.plugins.list,
        "hooks.discover": fixture.client.rpc.hooks.discover,
        "mcp.discover": fixture.client.rpc.mcp.discover,
        "session.list": () => ({ sessions: allocated ? [{ sessionId: allocated }] : [] }),
        "session.create": async (params, connection) => {
            allocated = params.sessionId;
            if (early) await connection.sendNotification("session.event", { sessionId: allocated, event: {
                type: "assistant.turn_start", id: "controlled-event", timestamp: new Date().toISOString(),
                parentId: null, data: { turnId: "controlled-turn" },
            } });
            return { sessionId: allocated, capabilities: {}, permissionModeResult: { success: true, mode: "manual" } };
        },
        "session.options.update": () => ++updates === 1 ? { success: false } : { success: true, pluginHookCount: 0 },
        "session.eventLog.registerInterest": () => ({}),
        "session.permissions.getMode": () => ({ mode: "manual" }),
        "session.gitHubAuth.getStatus": () => ({ isAuthenticated: true, hasGitHubToken: true, login: "PRIVATE_CANARY" }),
        "session.managedSettings.get": () => fixture.policy.resolved,
        "session.plugins.list": () => ({ plugins }),
        "session.mcp.listConfigured": () => ({ servers: [{ name: "private-mcp", enabled: false, live: { status: "disabled" } }] }),
        "session.model.list": () => ({ list: fixture.models }),
        "session.providers.models.diagnose": params => {
            assert.deepEqual(params, { sessionId: allocated, selectionId: "new-model", providerId: "copilot" });
            return { available: true, token: "PRIVATE_CANARY" };
        },
        "session.delete": params => {
            assert.equal(params.sessionId, allocated);
            allocated = undefined;
            return { success: true };
        },
    };
    const server = createServer(socket => {
        sockets.add(socket);
        socket.on("close", () => sockets.delete(socket));
        const connection = createMessageConnection(new StreamMessageReader(socket), new StreamMessageWriter(socket));
        connections.push(connection);
        connection.onRequest((method, params) => {
            packets.push({ method, params });
            assert.ok(Object.hasOwn(handlers, method), `Unexpected request: ${method}`);
            return handlers[method](params, connection);
        });
        connection.listen();
    });
    await new Promise((resolve, reject) => { server.once("error", reject); server.listen(0, "127.0.0.1", resolve); });
    const client = new CopilotClient({ mode: "coding-agent",
        runtime: RuntimeConnection.forTcp("127.0.0.1", server.address().port) });
    try {
        const result = await collectRuntimeCatalog(client, { verifySelectability: true, sdkVersion, timeoutMs: 5000 });
        assert.equal(result.models[0].selectability.state, "selectable");
        const packet = packets.find(row => row.method === "session.create").params;
        assert.equal(packet.enableConfigDiscovery, false);
        assert.equal(packet.execution.maxToolTurns, 0);
        assert.deepEqual(packet.tools.availableTools, []);
        assert.deepEqual(packet.tools.definitions, []);
        assert.equal(packet.skills.enabled, false);
        assert.deepEqual(packet.plugins.directories, []);
        assert.equal(packet.hooks.enableRepositoryHooks, false);
        assert.equal(packet.hooks.enableHostHooks, false);
        assert.deepEqual(packet.extensionSources, { user: false, project: false, plugins: false, session: false });
        assert.equal(packet.extensions.enabled, false);
        assert.equal(packet.permissions.mode, "manual");
        assert.equal(packet.permissions.request, true);
        assert.deepEqual(packet.mcp.disabledServers, ["private-mcp"]);
        assert.deepEqual(packet.mcp.servers, {});
        assert.equal(packet.state.memory.enabled, false);
        assert.equal(packet.state.infiniteSessions.enabled, false);
        assert.equal(packet.state.enableCrossSessionStore, false);
        assert.equal(packet.state.skipEmbeddingRetrieval, true);
        assert.equal(packet.state.embeddingCacheStorage, "in-memory");
        assert.equal(Object.hasOwn(packet, "model"), false);
        assert.equal(Object.hasOwn(packet.github, "token"), false);
        const patches = packets.filter(row => row.method === "session.options.update");
        assert.equal(patches.length, 2);
        assert.deepEqual(patches[1].params.plugins.installed, []);
        assert.equal(patches[1].params.instructions.skipCustomInstructions, true);
        assert.equal(packets.filter(row => row.method === "session.providers.models.diagnose").length, 1);
        assert.equal(allocated, undefined);
        assert.equal(JSON.stringify(result).includes("PRIVATE_CANARY"), false);
        assert.equal(JSON.stringify(result).includes("private-mcp"), false);
        early = true;
        updates = 0;
        const before = packets.length;
        const second = new CopilotClient({ mode: "coding-agent",
            runtime: RuntimeConnection.forTcp("127.0.0.1", server.address().port) });
        try {
            await assert.rejects(collectRuntimeCatalog(second, { verifySelectability: true, sdkVersion, timeoutMs: 5000 }),
                /unexpected execution/);
            assert.equal(packets.slice(before).some(row => row.method === "session.providers.models.diagnose"), false);
            assert.equal(packets.slice(before).some(row => row.method === "session.delete"), false);
            assert.equal(connections.length, 2, "Emergency cleanup reconnected the stopped SDK.");
        } finally { await second.forceStop(); }
    } finally {
        await client.forceStop();
        for (const connection of connections) connection.dispose();
        for (const socket of sockets) socket.destroy();
        await new Promise(resolve => server.close(resolve));
    }
});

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
