import test from "node:test";
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtemp, mkdir, writeFile, readFile, copyFile, rm, symlink } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import { captureReview, prepareReview, recordReview } from "./review-dispatch.mjs";

async function fixture(t) {
    const root = await mkdtemp(join(tmpdir(), "review-dispatch-test-"));
    t.after(() => rm(root, { recursive: true, force: true }));
    const repository = join(root, "project");
    const workbenchRoot = join(root, "workbench");
    const agentDirectory = join(root, "agents");
    const artifactsDirectory = join(root, "artifacts");
    for (const path of [repository, agentDirectory, artifactsDirectory,
        join(workbenchRoot, "scripts"), join(workbenchRoot, "config")]) {
        await mkdir(path, { recursive: true });
    }
    const git = (...args) => execFileSync("git", [
        "-c", "core.hooksPath=" + join(root, "no-hooks"),
        "-c", "user.name=Review fixture", "-c", "user.email=fixture@example.invalid",
        ...args,
    ], { cwd: repository, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] }).trim();
    git("init", "-q");
    git("config", "core.autocrlf", "false");
    for (const [path, content] of Object.entries({
        "calculator.js": "export const value = 1;\n",
        "AGENTS.md": "Project instructions: assess changes without modifying files.\n",
        "standards.md": "Review standard: report meaningful correctness problems.\n",
        "spec.md": "Requirement: the exported value must be two.\n",
    })) await writeFile(join(repository, path), content);
    git("add", ".");
    git("commit", "-qm", "Base");
    const base = git("rev-parse", "HEAD");
    await writeFile(join(repository, "calculator.js"), "export const value = 2;\n");
    git("commit", "-qam", "Change value");
    const profiles = ["review", "deep-reasoning"].map(key => ({
        key, model: "fixture-model", effort: "xhigh",
        context: key === "review" ? "default" : "long_context",
    }));
    await writeFile(join(workbenchRoot, "task-profiles.json"), JSON.stringify(profiles));
    await writeFile(join(workbenchRoot, "config", "model-capabilities.json"), JSON.stringify({
        models: { "fixture-model": {
            effortMode: "supported", supportedEfforts: ["xhigh"],
            supportedContexts: ["default", "long_context"],
        } },
    }));
    await copyFile(new URL("./model-launch-args.ps1", import.meta.url),
        join(workbenchRoot, "scripts", "model-launch-args.ps1"));
    for (const profile of profiles) {
        const settings = { model: profile.model, reasoning_effort: profile.effort, context_tier: profile.context };
        await writeFile(join(agentDirectory, `${profile.key}.agent.md`),
            `---\nname: '${profile.key}'\nmodel: '${profile.model}'\ntools: ['read', 'search']\n---\n` +
            `Required task tool arguments (caller responsibility): ${JSON.stringify(settings)}\nRead-only reviewer.\n`);
    }
    return {
        root, repository, git,
        options: { workbenchRoot, agentDirectory, artifactsDirectory },
        request: {
            repository, base, head: "HEAD", comparison: "direct", profile: "review",
            scope: { owned: ["calculator.js"], excluded: [], ambiguous: [] },
            instructions: [join(repository, "AGENTS.md")],
            standards: [join(repository, "standards.md")],
            spec: { mode: "local-spec", paths: [join(repository, "spec.md")] },
            axis: "Correctness", prompt: "Assess the selected task changes against the supplied requirement.",
        },
    };
}

function nativeReport(prepared, overrides = {}) {
    return {
        handoffId: prepared.handoff.id, execution: "completed",
        findings: "Offline fixture result for the supplied Correctness axis.",
        coverage: "complete", coverageGaps: [],
        invocation: { agent_type: "review", ...prepared.handoff.requestedSettings },
        ...overrides,
    };
}

function trackerFixture(fx) {
    const repository = { id: 41, node_id: "repository-41", full_name: "example/project",
        url: "https://api.github.com/repos/example/project", html_url: "https://github.com/example/project" };
    const issue = { id: 1050, node_id: "issue-1050", number: 105,
        body: "Authoritative issue requirement.", repository_url: repository.url,
        url: `${repository.url}/issues/105`, html_url: `${repository.html_url}/issues/105`,
        labels: [{ name: "INCIDENTAL_LABEL" }], state: "open" };
    const comment = { id: 501, node_id: "comment-501", body: "Selected amendment requirement.",
        issue_url: issue.url, url: `${repository.url}/issues/comments/501`,
        html_url: `${issue.html_url}#issuecomment-501` };
    const github = {
        getRepository: async () => structuredClone(repository),
        getIssue: async () => structuredClone(issue),
        getComment: async () => structuredClone(comment),
    };
    return { repository, issue, comment, github,
        request: { ...fx.request, spec: { mode: "tracker-backed", tracker: "github",
            host: "github.com", repository: "example/project", issue: 105, comments: [501] } },
        options: { ...fx.options, github },
    };
}

test("A native handoff contains the complete selected evidence and records caller-reported results", async t => {
    const fx = await fixture(t);
    const captured = await captureReview(fx.request, fx.options);
    const prepared = await prepareReview(captured.packetPath);
    const result = await recordReview(prepared.handoffPath, nativeReport(prepared), {
        github: { getRepository: () => { throw new Error("Local specs must not read tracker sources."); } },
    });
    assert.equal(result.execution, "completed");
    assert.equal(result.freshness, "current");
    assert.equal(result.axis, "Correctness");
    assert.match(prepared.prompt, /-export const value = 1;/);
    assert.match(prepared.prompt, /\+export const value = 2;/);
    assert.match(prepared.prompt, /Requirement: the exported value must be two/);
    assert.equal(await readFile(prepared.handoff.promptPath, "utf8"), prepared.prompt);
    const report = JSON.parse(await readFile(result.resultPath, "utf8"));
    assert.equal(report.invocation.model, "fixture-model");
    assert.equal(report.reviewCoverage, "reported-complete");
    assert.equal(report.effectiveConfiguration, null);
    assert.equal(report.effectiveTools, null);
});

test("Tracker-backed handoffs bind selected identities and accept unchanged requirements despite incidental updates", async t => {
    const fx = await fixture(t);
    const tracker = trackerFixture(fx);
    const captured = await captureReview(tracker.request, tracker.options);
    const prepared = await prepareReview(captured.packetPath, { github: tracker.github });
    const sources = captured.packet.evidence.inputs.filter(input => input.kind === "spec");
    assert.deepEqual(sources.map(input => input.content),
        ["Authoritative issue requirement.", "Selected amendment requirement."]);
    assert.deepEqual(sources.map(input => input.label),
        ["github.com/example/project#105", "github.com/example/project#105 (comment 501)"]);
    assert.equal(sources[0].source.repositoryId, 41);
    assert.equal(sources[0].source.issueId, 1050);
    assert.equal(sources[1].source.commentId, 501);
    assert.equal(sources[1].source.issueUrl, "https://api.github.com/repos/example/project/issues/105");
    assert.ok(sources.every(input => !input.path && input.observedAtUtc));
    assert.match(prepared.prompt, /Selected amendment requirement/);
    assert.doesNotMatch(prepared.prompt, /INCIDENTAL_LABEL|Requirement: the exported value must be two/);
    tracker.issue.labels = [{ name: "Unrelated label change" }];
    tracker.issue.state = "closed";
    tracker.issue.comments = 42;
    tracker.issue.updated_at = "2030-01-01T00:00:00Z";
    tracker.comment.updated_at = "2030-01-01T00:00:00Z";
    const result = await recordReview(prepared.handoffPath, nativeReport(prepared), { github: tracker.github });
    assert.equal(result.freshness, "current");
    assert.deepEqual(result.errors, []);
    assert.equal(result.specProvenance, "tracker-backed");
    assert.equal(result.trackerFreshness, "current-at-acceptance");
});

test("Acceptance rejects changed tracker requirements while retaining findings and provenance", async t => {
    const fx = await fixture(t);
    const tracker = trackerFixture(fx);
    const amendment = { ...tracker.comment, id: 502, node_id: "comment-502",
        body: "Second selected amendment requirement.",
        url: `${tracker.repository.url}/issues/comments/502`,
        html_url: `${tracker.issue.html_url}#issuecomment-502` };
    tracker.request.spec.comments.push(502);
    tracker.github.getComment = async (_host, _repository, id) => {
        const comment = [tracker.comment, amendment].find(comment => comment.id === id);
        if (!comment) throw new Error("An unselected comment must not be fetched.");
        return structuredClone(comment);
    };
    const captured = await captureReview(tracker.request, tracker.options);
    const prepared = await prepareReview(captured.packetPath, { github: tracker.github });
    for (const [object, field, value, code] of [
        [tracker.issue, "body", "Changed authoritative requirement after the review.", "STALE_SOURCE"],
        [tracker.comment, "body", "Changed first selected amendment.", "STALE_SOURCE"],
        [amendment, "body", "Changed second selected amendment.", "STALE_SOURCE"],
        [tracker.issue, "body", null, "STALE_SOURCE"],
        [tracker.repository, "id", 42, "STALE_SOURCE"],
        [tracker.issue, "node_id", "replacement-issue", "STALE_SOURCE"],
        [amendment, "node_id", "replacement-comment", "STALE_SOURCE"],
        [amendment, "issue_url", "https://api.github.com/repos/example/project/issues/106", "TRACKER_IDENTITY"],
        [amendment, "body", undefined, "TRACKER_CONTENT"],
    ]) {
        const original = object[field];
        object[field] = value;
        const result = await recordReview(prepared.handoffPath, nativeReport(prepared, {
            findings: "Findings about the original requirements.",
        }), { github: tracker.github });
        assert.equal(result.execution, "completed");
        assert.equal(result.freshness, "stale");
        assert.equal(result.reviewCoverage, "incomplete-stale");
        assert.equal(result.specProvenance, "tracker-backed");
        assert.equal(result.trackerFreshness, "unverified-at-acceptance");
        assert.deepEqual(result.errors.map(error => error.code), [code]);
        assert.match(result.errors[0].message, /recapture/i);
        const recorded = JSON.parse(await readFile(result.resultPath, "utf8"));
        assert.equal(recorded.freshness, "stale");
        assert.equal(recorded.findings, "Findings about the original requirements.");
        object[field] = original;
    }
});

test("Acceptance rejects deleted or unavailable tracker sources without fallback or promotion of rejected results", async t => {
    const fx = await fixture(t);
    const tracker = trackerFixture(fx);
    const captured = await captureReview(tracker.request, tracker.options);
    const prepared = await prepareReview(captured.packetPath, { github: tracker.github });
    const rejected = [];
    for (const [method, message] of [
        ["getIssue", "HTTP 404: deleted issue"],
        ["getComment", "HTTP 404: deleted amendment"],
        ["getRepository", "HTTP 403: access denied"],
        ["getIssue", "Network unavailable; Bearer fixture-secret"],
    ]) {
        const original = tracker.github[method];
        tracker.github[method] = async () => { throw new Error(message); };
        const result = await recordReview(prepared.handoffPath, nativeReport(prepared, {
            findings: "Retained findings from before the access failure.",
        }), { github: tracker.github });
        assert.equal(result.freshness, "stale");
        assert.equal(result.reviewCoverage, "incomplete-stale");
        assert.equal(result.specProvenance, "tracker-backed");
        assert.equal(result.trackerFreshness, "unverified-at-acceptance");
        assert.deepEqual(result.errors.map(error => error.code), ["TRACKER_READ_FAILED"]);
        assert.match(result.errors[0].message, /Restore access and recapture; no local fallback/);
        assert.doesNotMatch(result.errors[0].message, /fixture-secret/);
        rejected.push(result.resultPath);
        tracker.github[method] = original;
    }
    const recaptured = await captureReview(tracker.request, tracker.options);
    const newReview = await prepareReview(recaptured.packetPath, { github: tracker.github });
    const current = await recordReview(newReview.handoffPath, nativeReport(newReview), { github: tracker.github });
    assert.equal(current.freshness, "current");
    for (const path of rejected) {
        const recorded = JSON.parse(await readFile(path, "utf8"));
        assert.equal(recorded.freshness, "stale");
        assert.equal(recorded.trackerFreshness, "unverified-at-acceptance");
        assert.equal(recorded.findings, "Retained findings from before the access failure.");
    }
});

test("Acceptance rejects local evidence changed while authoritative tracker sources are read", async t => {
    const fx = await fixture(t);
    const tracker = trackerFixture(fx);
    const captured = await captureReview(tracker.request, tracker.options);
    const prepared = await prepareReview(captured.packetPath, { github: tracker.github });
    const getIssue = tracker.github.getIssue;
    tracker.github.getIssue = async (...args) => {
        await writeFile(join(fx.repository, "calculator.js"), "export const value = 99;\n");
        return getIssue(...args);
    };
    const result = await recordReview(prepared.handoffPath, nativeReport(prepared), { github: tracker.github });
    assert.equal(result.freshness, "stale");
    assert.equal(result.reviewCoverage, "incomplete-stale");
    assert.equal(result.trackerFreshness, "unverified-at-acceptance");
    assert.deepEqual(result.errors.map(error => error.code), ["STALE_PACKET"]);
});

test("Acceptance rejects handoff material changed while authoritative tracker sources are read", async t => {
    const fx = await fixture(t);
    const tracker = trackerFixture(fx);
    const captured = await captureReview(tracker.request, tracker.options);
    const prepared = await prepareReview(captured.packetPath, { github: tracker.github });
    const getIssue = tracker.github.getIssue;
    tracker.github.getIssue = async (...args) => {
        await writeFile(prepared.handoff.promptPath, "Replacement material after review.");
        return getIssue(...args);
    };
    const result = await recordReview(prepared.handoffPath, nativeReport(prepared), { github: tracker.github });
    assert.equal(result.freshness, "stale");
    assert.equal(result.reviewCoverage, "incomplete-stale");
    assert.equal(result.trackerFreshness, "unverified-at-acceptance");
    assert.deepEqual(result.errors.map(error => error.code), ["INVALID_HANDOFF"]);
});

test("Preparation rejects changed or unavailable bound sources without treating labels or state as requirements", async t => {
    const fx = await fixture(t);
    const tracker = trackerFixture(fx);
    const captured = await captureReview(tracker.request, tracker.options);
    for (const [object, field, value, code] of [
        [tracker.issue, "body", "Changed authoritative requirement.", "STALE_SOURCE"],
        [tracker.comment, "body", "Changed selected amendment.", "STALE_SOURCE"],
        [tracker.repository, "id", 42, "STALE_SOURCE"],
        [tracker.issue, "node_id", "replacement-issue", "STALE_SOURCE"],
        [tracker.comment, "node_id", "replacement-comment", "STALE_SOURCE"],
        [tracker.comment, "issue_url", "https://api.github.com/repos/example/project/issues/106", "TRACKER_IDENTITY"],
    ]) {
        const original = object[field];
        object[field] = value;
        await assert.rejects(prepareReview(captured.packetPath, { github: tracker.github }), { code });
        object[field] = original;
    }
    const getIssue = tracker.github.getIssue;
    tracker.github.getIssue = async () => { throw new Error("HTTP 403; Bearer fixture-secret"); };
    await assert.rejects(prepareReview(captured.packetPath, { github: tracker.github }), error =>
        error.code === "TRACKER_READ_FAILED" && !error.message.includes("fixture-secret"));
    tracker.github.getIssue = getIssue;
    tracker.issue.labels = [{ name: "Unrelated label change" }];
    tracker.issue.state = "closed";
    tracker.issue.updated_at = "2030-01-01T00:00:00Z";
    const prepared = await prepareReview(captured.packetPath, { github: tracker.github });
    assert.match(prepared.prompt, /Authoritative issue requirement/);
    assert.doesNotMatch(prepared.prompt, /Unrelated label change/);
});

test("Caller-labeled local artifacts and unsupported trackers cannot satisfy tracker-backed capture", async t => {
    const fx = await fixture(t);
    const tracker = trackerFixture(fx);
    for (const [spec, code] of [
        [[join(fx.repository, "spec.md")], "SPEC_MIGRATION_REQUIRED"],
        [{ mode: "local-spec", paths: fx.request.spec.paths, label: "GitHub issue #105" }, "INVALID_SOURCE"],
        [{ ...tracker.request.spec, paths: fx.request.spec.paths }, "INVALID_SOURCE"],
        [{ ...tracker.request.spec, tracker: "azure-boards" }, "UNSUPPORTED_TRACKER"],
        [{ ...tracker.request.spec, host: "enterprise.example" }, "UNSUPPORTED_TRACKER"],
        [{ ...tracker.request.spec, repository: "../project" }, "INVALID_SOURCE"],
        [{ ...tracker.request.spec, comments: [501, 501] }, "INVALID_SOURCE"],
        [{ ...tracker.request.spec, comments: ["501"] }, "INVALID_SOURCE"],
    ]) {
        await assert.rejects(captureReview({ ...tracker.request, spec }, tracker.options), { code });
    }
    tracker.github.getRepository = async () => { throw new Error("HTTP 404: not found"); };
    await assert.rejects(captureReview(tracker.request, tracker.options), { code: "TRACKER_READ_FAILED" });
});

test("Tracker capture verifies host, repository, issue and selected comment ownership instead of trusting response labels", async t => {
    const fx = await fixture(t);
    const tracker = trackerFixture(fx);
    for (const [object, field, value, code] of [
        [tracker.repository, "full_name", "other/project", "TRACKER_IDENTITY"],
        [tracker.repository, "url", "https://api.enterprise.example/repos/example/project", "TRACKER_IDENTITY"],
        [tracker.issue, "number", 106, "TRACKER_IDENTITY"],
        [tracker.issue, "repository_url", "https://api.github.com/repos/other/project", "TRACKER_IDENTITY"],
        [tracker.issue, "html_url", "https://github.com/other/project/issues/105", "TRACKER_IDENTITY"],
        [tracker.issue, "pull_request", {}, "TRACKER_IDENTITY"],
        [tracker.comment, "id", 502, "TRACKER_IDENTITY"],
        [tracker.comment, "issue_url", "https://api.github.com/repos/example/project/issues/106", "TRACKER_IDENTITY"],
        [tracker.comment, "body", undefined, "TRACKER_CONTENT"],
        [tracker.issue, "body", undefined, "TRACKER_CONTENT"],
    ]) {
        const existed = Object.hasOwn(object, field);
        const original = object[field];
        object[field] = value;
        await assert.rejects(captureReview(tracker.request, tracker.options), { code });
        if (existed) object[field] = original;
        else delete object[field];
    }
    tracker.issue.body = null;
    tracker.github.getComment = async () => { throw new Error("Unselected chatter must not be fetched"); };
    const captured = await captureReview({ ...tracker.request,
        spec: { ...tracker.request.spec, comments: [] } }, tracker.options);
    const sources = captured.packet.evidence.inputs.filter(input => input.kind === "spec");
    assert.equal(sources.length, 1);
    assert.equal(sources[0].content, "");
    assert.equal(sources[0].bodyNull, true);
});

test("Historical local packets and handoffs remain usable without being promoted to tracker-verified evidence", async t => {
    const fx = await fixture(t);
    const captured = await captureReview(fx.request, fx.options);
    const { id, ...historical } = captured.packet;
    historical.schemaVersion = 1;
    historical.request = { ...fx.request, spec: fx.request.spec.paths };
    delete historical.evidence.specSource;
    historical.id = createHash("sha256").update(JSON.stringify(historical)).digest("hex");
    await writeFile(captured.packetPath, JSON.stringify(historical));
    const prepared = await prepareReview(captured.packetPath);
    assert.equal(prepared.handoff.specProvenance, "historical-local-unverified");
    assert.doesNotMatch(prepared.prompt, /Requirement provenance: tracker-backed/);
    const { id: handoffId, specProvenance, ...oldHandoff } = prepared.handoff;
    oldHandoff.id = createHash("sha256").update(JSON.stringify(oldHandoff)).digest("hex");
    await writeFile(prepared.handoffPath, JSON.stringify(oldHandoff));
    const result = await recordReview(prepared.handoffPath, nativeReport({ handoff: oldHandoff }), {
        github: { getRepository: () => { throw new Error("Historical evidence must not acquire tracker provenance."); } },
    });
    assert.equal(result.freshness, "current");
    assert.equal(result.specProvenance, "historical-local-unverified");
    assert.equal(result.trackerFreshness, "historical-unverified");
    await assert.rejects(captureReview(historical.request, fx.options), { code: "SPEC_MIGRATION_REQUIRED" });
});

test("Changed evidence blocks native launch-material preparation", async t => {
    const fx = await fixture(t);
    const captured = await captureReview(fx.request, fx.options);
    await writeFile(join(fx.repository, "standards.md"), "A changed review standard.\n");
    await assert.rejects(prepareReview(captured.packetPath), { code: "STALE_PACKET" });
});

test("A different reported native invocation fails acceptance while retaining the findings", async t => {
    const fx = await fixture(t);
    const captured = await captureReview(fx.request, fx.options);
    const prepared = await prepareReview(captured.packetPath);
    const result = await recordReview(prepared.handoffPath, nativeReport(prepared, {
        invocation: { agent_type: "review", ...prepared.handoff.requestedSettings, model: "different-model" },
    }));
    assert.equal(result.execution, "failed");
    assert.equal(result.reviewCoverage, "incomplete");
    assert.equal(result.errors[0].code, "INVOCATION_MISMATCH");
    assert.match(result.findings, /Offline fixture result/);
});

test("Missing and modified packets cannot produce native launch material", async t => {
    const fx = await fixture(t);
    await assert.rejects(prepareReview(join(fx.root, "missing.json")),
        { code: "INPUT_UNAVAILABLE" });
    const captured = await captureReview(fx.request, fx.options);
    const changed = JSON.parse(await readFile(captured.packetPath, "utf8"));
    changed.evidence.committed = "An incomplete replacement patch";
    await writeFile(captured.packetPath, JSON.stringify(changed));
    await assert.rejects(prepareReview(captured.packetPath), { code: "INVALID_PACKET" });
});

test("Unsupported scoped content and incomplete ownership never produce a packet", async t => {
    const fx = await fixture(t);
    await assert.rejects(captureReview({ ...fx.request, scope: {
        owned: ["not-the-change.js"], excluded: [], ambiguous: [],
    } }, fx.options), { code: "INCOMPLETE_SCOPE" });
    await writeFile(join(fx.repository, "calculator.js"), Buffer.from([0, 1, 2]));
    fx.git("commit", "-qam", "Binary change");
    await assert.rejects(captureReview(fx.request, fx.options), { code: "UNSUPPORTED_EVIDENCE" });
});

test("A staged deletion validates its actual checkout base even when a different review head is selected", async t => {
    const fx = await fixture(t);
    const head = fx.git("rev-parse", "HEAD");
    await writeFile(join(fx.repository, "calculator.js"), Buffer.from([0, 1, 2]));
    fx.git("commit", "-qam", "Binary checkout outside selected comparison");
    fx.git("rm", "calculator.js");
    await assert.rejects(captureReview({ ...fx.request, head }, fx.options), { code: "UNSUPPORTED_EVIDENCE" });
});

test("A scoped file behind a linked parent directory cannot read external evidence", async t => {
    const fx = await fixture(t);
    const nested = join(fx.repository, "nested");
    const external = join(fx.root, "external");
    await mkdir(nested);
    await mkdir(external);
    await writeFile(join(nested, "helper.js"), "export const helper = 1;\n");
    await writeFile(join(external, "helper.js"), "export const helper = 1;\n");
    fx.git("add", "nested");
    fx.git("commit", "-qm", "Add nested helper");
    await rm(nested, { recursive: true });
    await symlink(external, nested, "junction");
    const request = { ...fx.request, scope: { ...fx.request.scope,
        owned: ["calculator.js", "nested/helper.js"],
    } };
    await assert.rejects(captureReview(request, fx.options), { code: "UNSUPPORTED_WORKSPACE" });
});

test("A changed target after native handoff retains stale output without launching a replacement", async t => {
    const fx = await fixture(t);
    const captured = await captureReview(fx.request, fx.options);
    const prepared = await prepareReview(captured.packetPath);
    await writeFile(join(fx.repository, "calculator.js"), "export const value = 99;\n");
    const result = await recordReview(prepared.handoffPath, nativeReport(prepared, {
        findings: "Findings about the original packet.",
    }));
    assert.equal(result.freshness, "stale");
    assert.equal(result.reviewCoverage, "incomplete-stale");
    assert.equal(result.findings, "Findings about the original packet.");
});

test("Supported profiles preserve context and omit unsupported effort overrides", async t => {
    const fx = await fixture(t);
    let captured = await captureReview({ ...fx.request, profile: "deep-reasoning" }, fx.options);
    let prepared = await prepareReview(captured.packetPath);
    assert.equal(prepared.handoff.requestedSettings.context_tier, "long_context");
    const catalogPath = join(fx.options.workbenchRoot, "config", "model-capabilities.json");
    const catalog = JSON.parse(await readFile(catalogPath, "utf8"));
    catalog.models["fixture-model"].effortMode = "unsupported";
    catalog.models["fixture-model"].supportedEfforts = [];
    await writeFile(catalogPath, JSON.stringify(catalog));
    const agentPath = join(fx.options.agentDirectory, "review.agent.md");
    await writeFile(agentPath, (await readFile(agentPath, "utf8")).replace(',"reasoning_effort":"xhigh"', ""));
    captured = await captureReview(fx.request, fx.options);
    prepared = await prepareReview(captured.packetPath);
    const result = await recordReview(prepared.handoffPath, nativeReport(prepared));
    assert.equal(result.execution, "completed");
    assert.equal(Object.hasOwn(result.requestedSettings, "reasoning_effort"), false);
});

test("A mixed workspace preserves committed, index, working-tree and untracked evidence without unrelated contents", async t => {
    const fx = await fixture(t);
    await writeFile(join(fx.repository, "calculator.js"), "export const value = 3;\n");
    fx.git("add", "calculator.js");
    await writeFile(join(fx.repository, "calculator.js"), "export const value = 4;\n");
    await writeFile(join(fx.repository, "new-note.txt"), "A task-owned untracked requirement.\n");
    await writeFile(join(fx.repository, "unrelated.txt"), "UNRELATED_CONTENT_MUST_NOT_BE_SENT\n");
    const request = { ...fx.request, scope: {
        owned: ["calculator.js", "new-note.txt"], excluded: ["unrelated.txt"], ambiguous: [],
    } };
    const captured = await captureReview(request, fx.options);
    const prepared = await prepareReview(captured.packetPath);
    const result = await recordReview(prepared.handoffPath, nativeReport(prepared));
    assert.equal(result.execution, "completed");
    const evidence = captured.packet.evidence;
    assert.match(evidence.committed, /\+export const value = 2/);
    assert.match(evidence.staged, /\+export const value = 3/);
    assert.match(evidence.unstaged, /-export const value = 3/);
    assert.match(evidence.unstaged, /\+export const value = 4/);
    assert.equal(evidence.untracked[0].content, "A task-owned untracked requirement.\n");
    assert.ok(evidence.inventory.some(entry => entry.path === "unrelated.txt"));
    assert.doesNotMatch(prepared.prompt, /UNRELATED_CONTENT_MUST_NOT_BE_SENT/);
});

test("Mixed ownership must be explicit and same-status unrelated edits invalidate the packet", async t => {
    const fx = await fixture(t);
    await writeFile(join(fx.repository, "unrelated.txt"), "First unrelated state\n");
    await assert.rejects(captureReview(fx.request, fx.options), { code: "INCOMPLETE_SCOPE" });
    await assert.rejects(captureReview({ ...fx.request, scope: {
        owned: ["calculator.js"], excluded: [], ambiguous: ["unrelated.txt"],
    } }, fx.options), { code: "AMBIGUOUS_SCOPE" });
    const captured = await captureReview({ ...fx.request, scope: {
        owned: ["calculator.js"], excluded: ["unrelated.txt"], ambiguous: [],
    } }, fx.options);
    await writeFile(join(fx.repository, "unrelated.txt"), "Second unrelated state\n");
    await assert.rejects(prepareReview(captured.packetPath), { code: "STALE_PACKET" });
});

test("Staged renames preserve both names and a replacement untracked original", async t => {
    const fx = await fixture(t);
    fx.git("mv", "calculator.js", "renamed.js");
    await writeFile(join(fx.repository, "calculator.js"), "A replacement at the original name\n");
    const captured = await captureReview({ ...fx.request, scope: {
        owned: ["calculator.js", "renamed.js"], excluded: [], ambiguous: [],
    } }, fx.options);
    assert.ok(captured.packet.evidence.inventory.some(entry =>
        entry.path === "renamed.js" && entry.originalPath === "calculator.js"));
    assert.match(captured.packet.evidence.staged, /renamed.js/);
    assert.equal(captured.packet.evidence.untracked[0].content, "A replacement at the original name\n");
});

test("Caller-selected direct and merge-base comparisons keep their distinct meaning", async t => {
    const fx = await fixture(t);
    const head = fx.git("rev-parse", "HEAD");
    fx.git("checkout", "-qb", "diverged", fx.request.base);
    await writeFile(join(fx.repository, "calculator.js"), "export const value = 10;\n");
    fx.git("commit", "-qam", "Diverged comparison base");
    const direct = await captureReview({ ...fx.request, base: "diverged", head }, fx.options);
    const merged = await captureReview({ ...fx.request, base: "diverged", head, comparison: "merge-base" }, fx.options);
    assert.match(direct.packet.evidence.committed, /-export const value = 10;/);
    assert.match(merged.packet.evidence.committed, /-export const value = 1;/);
    assert.equal(merged.packet.evidence.comparison.start, fx.request.base);
});

test("Modified native prompt material cannot be recorded as the original complete evidence", async t => {
    const fx = await fixture(t);
    const captured = await captureReview(fx.request, fx.options);
    const prepared = await prepareReview(captured.packetPath);
    await writeFile(prepared.handoff.promptPath, "Only a summary, not the complete evidence.");
    await assert.rejects(recordReview(prepared.handoffPath, nativeReport(prepared)), { code: "INVALID_HANDOFF" });
});

test("A rehashed handoff cannot change the captured review axis, provenance or profile tool declaration", async t => {
    const fx = await fixture(t);
    const captured = await captureReview(fx.request, fx.options);
    for (const change of [{ axis: "An unrelated axis" }, { specProvenance: "tracker-backed" },
        { profileDeclaredTools: "verified shell access" }]) {
        const prepared = await prepareReview(captured.packetPath);
        const { id, ...body } = { ...prepared.handoff, ...change };
        const modified = { ...body, id: createHash("sha256").update(JSON.stringify(body)).digest("hex") };
        await writeFile(prepared.handoffPath, JSON.stringify(modified));
        await assert.rejects(recordReview(prepared.handoffPath, nativeReport(prepared)), { code: "INVALID_HANDOFF" });
    }
});

test("Results must identify their handoff and cannot claim complete coverage with declared gaps", async t => {
    const fx = await fixture(t);
    const captured = await captureReview(fx.request, fx.options);
    const prepared = await prepareReview(captured.packetPath);
    await assert.rejects(recordReview(prepared.handoffPath, nativeReport(prepared, { handoffId: "different" })),
        { code: "INVALID_REPORT" });
    await assert.rejects(recordReview(prepared.handoffPath, nativeReport(prepared, { coverageGaps: ["Missing context"] })),
        { code: "INVALID_REPORT" });
    const result = await recordReview(prepared.handoffPath, nativeReport(prepared, {
        coverage: "incomplete", coverageGaps: ["Missing context"],
    }));
    assert.equal(result.execution, "completed");
    assert.equal(result.reviewCoverage, "incomplete");
    assert.deepEqual(result.coverageGaps, ["Missing context"]);
});

test("A stage may explicitly report no spec without inventing requirements", async t => {
    const fx = await fixture(t);
    await assert.rejects(captureReview({ ...fx.request, spec: { mode: "no-spec", reason: " " } }, fx.options),
        { code: "INVALID_SOURCE" });
    const captured = await captureReview({ ...fx.request,
        spec: { mode: "no-spec", reason: "No spec; Spec axis skipped." } }, fx.options);
    const prepared = await prepareReview(captured.packetPath);
    assert.match(prepared.prompt, /No spec; Spec axis skipped/);
    assert.equal(prepared.handoff.specProvenance, "no-spec");
    const result = await recordReview(prepared.handoffPath, nativeReport(prepared), {
        github: { getRepository: () => { throw new Error("No-spec must not read tracker sources."); } },
    });
    assert.equal(result.freshness, "current");
    assert.equal(result.specProvenance, "no-spec");
    assert.equal(result.trackerFreshness, "not-applicable");
});

test("Native cancellation and missing output remain incomplete and preserve partial findings safely", async t => {
    const fx = await fixture(t);
    const captured = await captureReview(fx.request, fx.options);
    const prepared = await prepareReview(captured.packetPath);
    const cancelled = await recordReview(prepared.handoffPath, nativeReport(prepared, {
        execution: "cancelled", findings: "Partial observation.", coverage: "incomplete",
        error: "Cancelled; Bearer fixture-secret",
    }));
    assert.equal(cancelled.execution, "cancelled");
    assert.equal(cancelled.reviewCoverage, "incomplete");
    assert.equal(cancelled.findings, "Partial observation.");
    assert.doesNotMatch(cancelled.errors[0].message, /fixture-secret/);
    const missing = await recordReview(prepared.handoffPath, nativeReport(prepared, { findings: "" }));
    assert.equal(missing.execution, "failed");
    assert.equal(missing.errors[0].code, "MISSING_OUTPUT");
});

test("The command-line helper prepares full launch material and records a native result", async t => {
    const fx = await fixture(t);
    const captured = await captureReview(fx.request, fx.options);
    const script = fileURLToPath(new URL("./review-dispatch.mjs", import.meta.url));
    const prepared = JSON.parse(execFileSync(process.execPath, [script, "prepare", "--packet", captured.packetPath], { encoding: "utf8" }));
    assert.match(await readFile(prepared.promptPath, "utf8"), /\+export const value = 2;/);
    const reportPath = join(fx.root, "native-report.json");
    await writeFile(reportPath, JSON.stringify(nativeReport({ handoff: prepared })));
    const result = JSON.parse(execFileSync(process.execPath, [script, "record", "--handoff", prepared.handoffPath,
        "--report", reportPath], { encoding: "utf8" }));
    assert.equal(result.freshness, "current");
    assert.equal(result.reviewCoverage, "reported-complete");
});
