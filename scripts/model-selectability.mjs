import { randomUUID } from "node:crypto";
import { homedir } from "node:os";
import { join } from "node:path";

const object = value => value !== null && typeof value === "object" && !Array.isArray(value);
const source = "copilot-sdk session.providers.models.diagnose";
const inactive = status => ["disabled", "stopped", "not_configured"].includes(status);
const executionEvents = new Set(["assistant.turn_start", "assistant.usage", "assistant.message", "assistant.reasoning",
    "assistant.reasoning_delta", "assistant.tool_call_delta", "assistant.streaming_delta", "assistant.message_start",
    "assistant.message_delta", "model.call_finished", "model.call_failure", "tool.execution_start",
    "tool.execution_progress", "tool.execution_complete", "skill.invoked", "hook.start", "hook.end", "hook.progress",
    "subagent.started", "sampling.requested", "sampling.completed", "mcp.oauth_required",
    "mcp.headers_refresh_required", "session.mcp_server_tools_loaded"]);

class GuardedDiscoveryError extends Error {}

function requireGuard(condition, message) {
    if (!condition) throw new GuardedDiscoveryError(`Guarded selectability: ${message}`);
}

async function bounded(action, milliseconds, message) {
    let timer;
    try {
        return await Promise.race([Promise.resolve().then(action), new Promise((_, reject) => {
            timer = setTimeout(() => reject(new GuardedDiscoveryError(message)), Math.max(1, milliseconds));
        })]);
    } finally {
        clearTimeout(timer);
    }
}

function policyClear(value, sessionOnly = false) {
    const resolved = sessionOnly ? value : value?.resolved;
    if (!object(resolved) || resolved.source !== "none" || !["failClosed", "deviceManaged", "serverManaged",
        "bypassPermissionsDisabled"].every(key => resolved[key] === false) || !Array.isArray(resolved.managedKeys)
        || resolved.managedKeys.length || (Object.hasOwn(resolved, "settings")
            && (!object(resolved.settings) || Object.keys(resolved.settings).length))
        || ["clientManaged", "policyHelperManaged", "sandboxEnabledByUndeterminedPolicy", "permissionsAllowIntersected"]
            .some(key => Object.hasOwn(resolved, key) && resolved[key] !== false)
        || Object.hasOwn(resolved, "policyHelperFailure")) return false;
    if (!sessionOnly && (typeof value.account !== "string" || !value.account || !Array.isArray(value.diagnostics)
        || value.diagnostics.length || !Array.isArray(value.layers) || value.layers.length !== 2
        || value.layers.filter(row => row?.source === "device").length !== 1
        || value.layers.filter(row => row?.source === "server").length !== 1
        || ["values", "meta"].some(key => Object.hasOwn(value, key)
            && (!object(value[key]) || Object.keys(value[key]).length))
        || value.layers.some(row => !object(row) || (Object.hasOwn(row, "settings")
            && (!object(row.settings) || Object.keys(row.settings).length))))) return false;
    return (sessionOnly ? [resolved] : [resolved, value]).every(row => !Object.hasOwn(row, "permissionsContext")
        || (object(row.permissionsContext) && row.permissionsContext.failClosed === false
            && !Object.hasOwn(row.permissionsContext, "permissions")));
}

function pluginsClear(value, requireWarnings = true) {
    return Array.isArray(value?.plugins) && value.plugins.every(row => object(row) && row.enabled === false
        && ["required", "managed", "managedDesiredEnabled"].every(key => !Object.hasOwn(row, key) || row[key] === false))
        && ((!requireWarnings && !Object.hasOwn(value, "warnings"))
            || (Array.isArray(value.warnings) && value.warnings.length === 0));
}

function mcpNames(value) {
    requireGuard(Array.isArray(value?.servers) && Array.isArray(value.diagnostics) && value.diagnostics.length === 0
        && value.servers.every(row => object(row) && typeof row.name === "string" && row.name.length > 0
            && typeof row.enabled === "boolean" && ["user", "workspace", "plugin", "builtin"].includes(row.source)),
    "MCP discovery is incomplete.");
    return [...new Set(value.servers.map(row => row.name))];
}

function guardedOptions(id, work, home, names, unexpected) {
    return {
        sessionId: id, workingDirectory: work, configDirectory: home, enableConfigDiscovery: false,
        tools: { availableTools: [], definitions: [], manageScheduleEnabled: false },
        skills: { enabled: false, directories: [], includedBuiltinSkills: [] }, plugins: { directories: [] },
        hooks: { enableRepositoryHooks: false, enableHostHooks: false, directories: [] },
        instructions: { skipCustomInstructions: true, onDemandDiscovery: false, directories: [] },
        agents: { includedBuiltinAgents: [], directories: [], localDiscoveryOnly: true },
        extensions: { enabled: false }, extensionPaths: [],
        extensionSources: { user: false, project: false, plugins: false, session: false },
        git: { enableHostGitOperations: false, coauthorEnabled: false }, github: { telemetryEnabled: false },
        mcp: { servers: {}, disabledServers: names, oauthTokenStorage: "in-memory",
            onAuthRequest: async () => { unexpected(); return { kind: "cancelled" }; } },
        permissions: { mode: "manual", onRequest: async () => {
            unexpected(); return { kind: "denied-no-approval-rule-and-could-not-request-from-user" };
        } },
        execution: { maxToolTurns: 0 },
        state: { infiniteSessions: { enabled: false }, memory: { enabled: false }, skipEmbeddingRetrieval: true,
            embeddingCacheStorage: "in-memory", enableCrossSessionStore: false },
        events: { streaming: false, includeSubAgentStreamingEvents: false, onEvent: event => {
            if (executionEvents.has(event.type)
                || (event.type === "session.mcp_server_status_changed" && !inactive(event.data?.status))
                || (event.type === "session.mcp_servers_loaded" && (!Array.isArray(event.data?.servers)
                    || event.data.servers.some(row => !inactive(row?.status))))) unexpected();
        } },
    };
}

export async function collectGuardedSelectability(client, models, auth, runtimeVersion, options, call) {
    const candidates = models.filter(row => row.policy?.state !== "enabled" && row.policy?.state !== "disabled"
        && row.id !== "auto" && typeof row.id === "string"
        && models.filter(other => other.id === row.id).length === 1);
    const evidence = new Map();
    const record = (model, state, reasonCode, pair) => evidence.set(model.id, {
        schemaVersion: 1, state, selectionId: model.id, ...pair && { providerId: pair.providerId },
        source, observedAtUtc: new Date().toISOString(), runtimeVersion, sdkVersion: options.sdkVersion, reasonCode,
    });
    if (!candidates.length) return evidence;
    requireGuard(/^\d+\.\d+\.\d+$/.test(options.sdkVersion ?? "") && /^\d+\.\d+\.\d+$/.test(runtimeVersion),
        "SDK/runtime provenance is unavailable.");
    let owned = false;
    let attempted = false;
    let initializationUnsupported = false;
    let creation;
    let unexpectedActivity = false;
    let stopFailure;
    let emergencyStop;
    const id = randomUUID();
    const work = options.workingDirectory ?? process.cwd();
    const home = options.configDirectory ?? process.env.COPILOT_HOME ?? join(homedir(), ".copilot");
    const unexpected = () => {
        unexpectedActivity = true;
        emergencyStop ??= bounded(() => client.forceStop(), 5_000, "Guarded selectability: runtime stop timed out.")
            .catch(() => { stopFailure = true; });
    };
    const guardedCall = async action => {
        requireGuard(!unexpectedActivity, "unexpected execution activity.");
        const value = await call(action);
        requireGuard(!unexpectedActivity, "unexpected execution activity.");
        return value;
    };
    const cleanupCall = (action, message) => bounded(() => {
        requireGuard(!unexpectedActivity, `unexpected execution; stopped client cannot verify owned session cleanup (${id}).`);
        return action();
    }, 5_000, message);
    try {
        await guardedCall(() => client.rpc.plugins.builtin.set({ paths: [] }));
        const policy = await guardedCall(() => client.rpc.managedSettings.resolve({}));
        requireGuard(policyClear(policy), "account/device policy is not qualified.");
        requireGuard(typeof auth.login === "string" && auth.login.length > 0, "authentication identity is unavailable.");
        requireGuard(pluginsClear(await guardedCall(() => client.rpc.plugins.list({
            workingDirectory: work, pluginDirectories: [] }))), "plugin sources are not qualified.");
        const hooks = await guardedCall(() => client.rpc.hooks.discover({
            hookDirectories: [], projectPaths: [], excludeHostHooks: false }));
        requireGuard(Array.isArray(hooks?.hooks) && hooks.hooks.length === 0 && Array.isArray(hooks.warnings)
            && hooks.warnings.length === 0 && Array.isArray(hooks.errors) && hooks.errors.length === 0, "hook sources are not qualified.");
        const names = mcpNames(await guardedCall(() => client.rpc.mcp.discover({
            workingDirectory: work, pluginDirectories: [], includeConfiguration: true })));
        const existing = await guardedCall(() => client.listSessions());
        requireGuard(Array.isArray(existing) && existing.every(row => typeof row?.sessionId === "string")
            && !existing.some(row => row.sessionId === id), "new session ownership is not established.");
        attempted = true;
        const session = await guardedCall(async () => {
            let value;
            try {
                creation = client.createSession(guardedOptions(id, work, home, names, unexpected));
                value = await creation;
            } catch (error) {
                initializationUnsupported = [-32601, -32602].includes(error?.code);
                throw error;
            }
            if (value.sessionId === id) owned = true;
            return value;
        });
        requireGuard(session.sessionId === id, "returned session identity differs.");
        owned = true;
        requireGuard(session.permissionModeResult?.success === true && session.permissionModeResult.mode === "manual",
            "manual permissions were not applied.");
        const patch = await guardedCall(() => session.rpc.options.update({
            plugins: { installed: [] }, instructions: { skipCustomInstructions: true },
            skills: { includedBuiltinSkills: [] }, agents: { localDiscoveryOnly: true },
            git: { coauthorEnabled: false }, tools: { manageScheduleEnabled: false },
        }));
        requireGuard(patch?.success === true && patch.pluginHookCount === 0, "post-create guards were not acknowledged.");
        requireGuard((await guardedCall(() => session.rpc.permissions.getMode())).mode === "manual", "manual permissions changed.");
        const sessionAuth = await guardedCall(() => session.rpc.gitHubAuth.getStatus());
        requireGuard(sessionAuth?.isAuthenticated === true && sessionAuth.hasGitHubToken === true
            && sessionAuth.login === auth.login, "session authentication continuity is not qualified.");
        requireGuard(policyClear(await guardedCall(() => session.rpc.managedSettings.get()), true), "session policy is not qualified.");
        const currentPolicy = await guardedCall(() => client.rpc.managedSettings.resolve({}));
        requireGuard(policyClear(currentPolicy) && currentPolicy.account === policy.account, "account/policy continuity changed.");
        const mcp = await guardedCall(() => session.rpc.mcp.listConfigured());
        requireGuard(Array.isArray(mcp?.servers) && mcp.servers.every(row => object(row) && names.includes(row.name)
            && row.enabled === false && (!Object.hasOwn(row, "live") || (object(row.live)
                && inactive(row.live.status) && (!Object.hasOwn(row.live, "toolsLoaded")
                    || row.live.toolsLoaded === false)))), "effective MCP activity is not qualified.");
        requireGuard(pluginsClear(await guardedCall(() => session.rpc.plugins.list()), false), "session plugins are not qualified.");
        const catalog = await guardedCall(() => session.rpc.model.list({}));
        requireGuard(Array.isArray(catalog?.list), "session model catalog is not qualified.");
        for (const model of candidates) {
            const rows = catalog.list.filter(row => object(row) && row.id === model.id);
            if (rows.length !== 1 || typeof rows[0].provider?.id !== "string"
                || !/^[a-z0-9][a-z0-9._-]{0,199}$/.test(rows[0].provider.id)
                || (model.provider?.id !== undefined && model.provider.id !== rows[0].provider.id)) {
                record(model, "unknown", "model_provider_identity_unresolved");
                continue;
            }
            const pair = { selectionId: rows[0].id, providerId: rows[0].provider.id };
            let result;
            try {
                result = await guardedCall(() => session.rpc.providers.models.diagnose(pair));
            } catch (error) {
                if (error instanceof GuardedDiscoveryError) throw error;
                if (typeof error?.code !== "number") throw new Error("Guarded selectability: diagnostic transport failed.");
                record(model, "unknown", [-32601, -32602].includes(error.code) ? "diagnostic_unsupported" : "diagnostic_failed", pair);
                continue;
            }
            if (!object(result) || (Object.hasOwn(result, "available") && typeof result.available !== "boolean")) {
                record(model, "unknown", "diagnostic_malformed", pair);
            } else if (!Object.hasOwn(result, "available")) {
                record(model, "unknown", "diagnostic_missing_availability", pair);
            } else {
                record(model, result.available ? "selectable" : "unavailable",
                    result.available ? "diagnostic_available" : "diagnostic_unavailable", pair);
            }
        }
    } catch (error) {
        if (initializationUnsupported && [-32601, -32602].includes(error?.code)) {
            for (const model of candidates) record(model, "unknown", "guarded_session_unsupported");
        } else {
            if (error instanceof GuardedDiscoveryError) throw error;
            throw new GuardedDiscoveryError(unexpectedActivity ? "Guarded selectability: unexpected execution activity."
                : "Guarded selectability: metadata preflight or diagnostic transport failed.");
        }
    } finally {
        try {
            requireGuard(!unexpectedActivity, `unexpected execution; stopped client cannot verify owned session cleanup (${id}).`);
            // The discovery deadline does not cancel creation; settle it before checking ownership or deleting.
            if (creation) await bounded(() => Promise.allSettled([creation]), 5_000,
                "Guarded selectability: session creation cleanup timed out.");
            if (attempted && !owned) {
                const sessions = await cleanupCall(() => client.listSessions(), "Guarded selectability: ownership cleanup timed out.");
                requireGuard(Array.isArray(sessions), "cleanup ownership is unverifiable.");
                owned = sessions.some(row => row?.sessionId === id);
            }
            if (owned) await cleanupCall(() => client.deleteSession(id), "Guarded selectability: owned session deletion timed out.");
        } catch {
            throw new GuardedDiscoveryError(`Guarded selectability: owned session cleanup failed (${id}); discovery must not be published.`);
        } finally {
            if (emergencyStop) await emergencyStop;
            requireGuard(!unexpectedActivity && !stopFailure, `unexpected execution or runtime stop failure; owned session cleanup unverified (${id}).`);
        }
    }
    return evidence;
}

export async function withGuardedDeadline(client, options, action) {
    const timeout = options.timeoutMs ?? 45_000;
    requireGuard(Number.isInteger(timeout) && timeout > 0 && timeout <= 45_000, "invalid discovery deadline.");
    const deadline = Date.now() + timeout;
    const call = operation => {
        const remaining = deadline - Date.now();
        if (remaining <= 0) throw new GuardedDiscoveryError("Guarded selectability: discovery deadline exceeded.");
        return bounded(operation, remaining, "Guarded selectability: discovery deadline exceeded.");
    };
    let failure;
    try {
        const result = await action(call);
        requireGuard(Date.now() < deadline, "discovery deadline exceeded.");
        return result;
    } catch (error) {
        failure = error instanceof GuardedDiscoveryError ? error
            : new GuardedDiscoveryError("Guarded selectability: runtime metadata preflight or transport failed.");
        throw failure;
    } finally {
        try { await bounded(() => client.forceStop(), 5_000, "Guarded selectability: runtime stop timed out."); }
        catch { throw new GuardedDiscoveryError(`Guarded selectability: owned runtime cleanup failed; discovery must not be published.${failure ? ` ${failure.message}` : ""}`); }
    }
}
