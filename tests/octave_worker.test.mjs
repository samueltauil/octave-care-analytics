import assert from "node:assert/strict";
import childProcess from "node:child_process";
import { EventEmitter } from "node:events";
import { existsSync, writeFileSync } from "node:fs";
import { syncBuiltinESMExports } from "node:module";
import path from "node:path";
import { PassThrough } from "node:stream";
import { afterEach, beforeEach, mock, test } from "node:test";

import { OctaveWorker, runOctave } from "../.github/extensions/octave-canvas/octave.mjs";

let originalBinary;
let worker;
let children;

beforeEach(() => {
    originalBinary = process.env.OCTAVE_BIN;
    process.env.OCTAVE_BIN = process.execPath;
    children = [];
    mock.method(childProcess, "spawn", (bin, args, options) => {
        const child = new EventEmitter();
        child.options = options;
        child.stdout = new PassThrough();
        child.stderr = new PassThrough();
        child.kill = mock.fn(() => true);
        children.push(child);
        return child;
    });
    syncBuiltinESMExports();
    mock.timers.enable({ apis: ["Date", "setTimeout"] });
    worker = new OctaveWorker();
});

afterEach(() => {
    worker.stop();
    mock.timers.reset();
    mock.restoreAll();
    syncBuiltinESMExports();
    if (originalBinary === undefined) delete process.env.OCTAVE_BIN;
    else process.env.OCTAVE_BIN = originalBinary;
});

test("a slow graphics warm-up can finish before the startup deadline", async () => {
    const startup = worker.start();
    mock.timers.tick(72_000);
    writeFileSync(path.join(worker.mailbox, "ready"), "");
    mock.timers.tick(40);

    assert.equal(await startup, null);
    assert.equal(worker.child, children[0]);
    assert.equal(children[0].kill.mock.callCount(), 0);
});

test("worker and one-shot renders disable interactive gnuplot startup", async () => {
    const originalTerminal = process.env.GNUTERM;
    process.env.GNUTERM = "qt";
    try {
        const startup = worker.start();
        assert.equal(children[0].options.env.GNUTERM, "dumb");
        writeFileSync(path.join(worker.mailbox, "ready"), "");
        mock.timers.tick(40);
        assert.equal(await startup, null);

        const render = runOctave({ scenario: "capacity", outdir: worker.mailbox });
        assert.equal(children[1].options.env.GNUTERM, "dumb");
        children[1].stdout.write('<<<OC_JSON>>>{"ok":true}<<<END>>>');
        children[1].emit("close", 0);
        assert.equal((await render).ok, true);
        assert.equal(process.env.GNUTERM, "qt");
    } finally {
        if (originalTerminal === undefined) delete process.env.GNUTERM;
        else process.env.GNUTERM = originalTerminal;
    }
});

test("a startup timeout stops the worker and allows the next request to retry", async () => {
    const startup = worker.start();
    children[0].stderr.write("graphics warm-up stalled\n");
    mock.timers.tick(121_000);

    const failure = await startup;
    assert.equal(failure.ok, false);
    assert.equal(failure.kind, "timeout");
    assert.match(failure.console, /graphics warm-up stalled/);
    assert.equal(children[0].kill.mock.callCount(), 1);
    assert.equal(worker.child, null);
    assert.equal(worker.ready, null);
    assert.equal(existsSync(worker.mailbox), false);

    const retry = worker.start();
    assert.equal(children.length, 2);
    writeFileSync(path.join(worker.mailbox, "ready"), "");
    mock.timers.tick(40);
    assert.equal(await retry, null);
    assert.equal(await worker.start(), null);
    assert.equal(children.length, 2);
});

test("late events from a stopped worker do not clear a replacement worker", async () => {
    const startup = worker.start();
    writeFileSync(path.join(worker.mailbox, "ready"), "");
    mock.timers.tick(40);
    assert.equal(await startup, null);
    worker.stop();

    const retry = worker.start();
    const replacement = children[1];
    const ready = worker.ready;
    replacement.stderr.write("current worker\n");
    children[0].stderr.write("stale worker\n");
    assert.equal(worker.stderr, "current worker\n");
    children[0].emit("close", null, "SIGTERM");
    assert.equal(worker.child, replacement);
    assert.equal(worker.ready, ready);

    writeFileSync(path.join(worker.mailbox, "ready"), "");
    mock.timers.tick(40);
    assert.equal(await retry, null);
    children[0].emit("error", new Error("late shutdown error"));
    assert.equal(worker.child, replacement);
    assert.equal(worker.ready, ready);
    assert.equal(await worker.start(), null);
    assert.equal(children.length, 2);
});
