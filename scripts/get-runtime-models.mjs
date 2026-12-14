import { pathToFileURL } from "node:url";
import { readFileSync } from "node:fs";
import { CopilotClient, RuntimeConnection } from "@microsoft/copilot-sdk";
import { collectGuardedSelectability, withGuardedDeadline } from "./model-selectability.mjs";

export function getRuntimeClientOptions(args, env = process.env) {
    if ((args.length !== 2 && !(args.length === 3 && args[2] === "--verify-selectability"))
        || args[0] !== "--cli-path" || typeof args[1] !== "string" || !args[1].trim()) {
        throw new Error("Expected --cli-path followed by an installed Copilot CLI path.");
    }
    return {
        mode: "coding-agent",
        runtime: RuntimeConnection.forSpawnedStdio({ path: args[1], env: { ...env,
            ...args.includes("--verify-selectability") && { COPILOT_PLUGIN_DIR_ONLY: "true" } } }),
        observability: { logLevel: "none" },
        github: { useLoggedInUser: true },
    };
}

export function getRuntimeToolSupport(model) {
    const supports = model.capabilities?.supports ?? {};
    const values = ["toolCalls", "tool_calls"].filter(key => Object.hasOwn(supports, key)).map(key => supports[key]);
    return values.length && values.every(value => typeof value === "boolean" && value === values[0])
        ? values[0] : undefined;
}

export async function collectRuntimeCatalog(client, options = {}) {
    if (options.verifySelectability) {
        return withGuardedDeadline(client, options, call => collectCatalog(client, options, call));
    }
    return collectCatalog(client, options, action => action());
}

async function collectCatalog(client, options, call) {
    await call(() => client.start());
    const auth = await call(() => client.getAuthStatus());
    if (auth.isAuthenticated !== true) {
        return { status: "unavailable", authenticated: false, message: "Copilot runtime authentication is required.", models: [] };
    }
    const runtime = await call(() => client.getStatus());
    const { models } = await call(() => client.rpc.models.list({}));
    if (!Array.isArray(models)) throw new Error("Runtime catalog returned an invalid model list.");
    const metadataWarnings = [];
    let units = [];
    if (models.some(model => model.billing?.tokenPrices)) {
        try {
            const response = await call(() => client.rpc.models.listTokenPriceUnits({}));
            if (!Array.isArray(response.units)) throw new Error("Invalid price-unit envelope");
            units = response.units;
        } catch (error) {
            if (options.verifySelectability && typeof error?.code !== "number") throw error;
            metadataWarnings.push("Token-price units request failed; SDK amounts were not verified.");
        }
    }
    const selectability = options.verifySelectability
        ? await collectGuardedSelectability(client, models, auth, runtime.version, options, call) : new Map();
    for (const [id, record] of selectability) {
        if (record.state === "unknown") metadataWarnings.push(`${id}: selectability unknown (${record.reasonCode}); verify the selected CLI/SDK contract before retrying an explicit refresh.`);
    }
    return {
        status: "ok",
        authenticated: true,
        source: "copilot-sdk models.list",
        runtimeVersion: runtime.version,
        metadataWarnings,
        fetchedAtUtc: new Date().toISOString(),
        models: models.map(model => ({
            id: model.id,
            name: model.name,
            vision: model.capabilities?.supports?.vision,
            toolCalls: getRuntimeToolSupport(model),
            reasoningEffort: model.capabilities?.supports?.reasoningEffort,
            maxContextTokens: model.capabilities?.limits?.max_context_window_tokens,
            supportedReasoningEfforts: model.supportedReasoningEfforts,
            supportedContextTiers: model.supportedContextTiers,
            policyState: model.policy?.state,
            ...selectability.has(model.id) && { selectability: selectability.get(model.id) },
            ...normalizeRuntimePrices(model, units, metadataWarnings),
        })),
    };
}

function normalizeRuntimePrices(model, units, warnings) {
    const prices = model.billing?.tokenPrices;
    if (!prices) return {};
    const matched = units.filter(row => row.modelId === model.id);
    const unit = matched.length === 1 && ["ai_credits", "nano_aiu"].includes(matched[0].unit) ? matched[0].unit : undefined;
    if (!unit) warnings.push(`${model.id}: SDK token-price units unknown; amounts omitted.`);
    const clean = input => Object.fromEntries(
        (unit ? ["inputPrice", "outputPrice", "cacheReadPrice", "cacheWritePrice", "cacheWrite1hPrice", "batchSize", "maxPromptTokens"]
            : ["maxPromptTokens"])
            .filter(key => typeof input[key] === "number" && Number.isFinite(input[key]) && input[key] >= 0)
            .map(key => [key, input[key]]),
    );
    const tokenPrices = clean(prices);
    if (prices.longContext) tokenPrices.longContext = clean(prices.longContext);
    return { tokenPriceUnit: unit, tokenPrices };
}

async function main() {
    let client;
    let timer;
    let sdkVersion;
    const verifySelectability = process.argv.slice(2).includes("--verify-selectability");
    try {
        sdkVersion = JSON.parse(readFileSync(new URL("../node_modules/@microsoft/copilot-sdk/package.json", import.meta.url), "utf8")).version;
        client = new CopilotClient(getRuntimeClientOptions(process.argv.slice(2)));
        const collection = collectRuntimeCatalog(client, { verifySelectability, sdkVersion });
        const result = verifySelectability ? await collection : await Promise.race([
            collection,
            new Promise((_, reject) => {
                timer = setTimeout(() => reject(new Error("Runtime catalog request exceeded 45 seconds.")), 45000);
            }),
        ]);
        console.log(JSON.stringify({ ...result, sdkVersion }));
        if (result.status !== "ok") process.exitCode = 1;
    } catch (error) {
        let message = error instanceof Error ? error.message : "Runtime catalog request failed.";
        for (const key of ["COPILOT_GITHUB_TOKEN", "GH_TOKEN", "GITHUB_TOKEN"]) {
            if (process.env[key]) message = message.replaceAll(process.env[key], "[redacted]");
        }
        message = message.replace(/Bearer\s+\S+/gi, "Bearer [redacted]");
        console.log(JSON.stringify({ status: "error", authenticated: false, sdkVersion, message: `SDK ${sdkVersion ?? "unavailable"} discovery failed: ${message}`, models: [] }));
        process.exitCode = 1;
    } finally {
        clearTimeout(timer);
        if (client && !verifySelectability) await client.forceStop();
    }
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) await main();
