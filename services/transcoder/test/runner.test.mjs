// GOSPEL WORLD · M3 · Transcode job runner tests
// The recording step is a stand-in here; it is wired to the database when
// Supabase storage keys are available.

import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { execFile } from "node:child_process";
import { promisify } from "node:util";
import { mkdtemp, readFile, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import { join } from "node:path";
import S3rver from "s3rver";
import { PutObjectCommand } from "@aws-sdk/client-s3";
import { createS3Client, runTranscodeJob } from "../dist/index.js";

const run = promisify(execFile);
const QUARANTINE = "gw-quarantine";
const PUBLISHED = "gw-published";
let server, s3, dir, wav;

before(async () => {
  dir = await mkdtemp(join(tmpdir(), "gw-runner-"));
  server = new S3rver({
    port: 0, address: "127.0.0.1", silent: true, directory: join(dir, "store"),
    configureBuckets: [{ name: QUARANTINE }, { name: PUBLISHED }],
  });
  const { port } = await new Promise((resolve, reject) =>
    server.run((err, info) => (err ? reject(err) : resolve(info))),
  );
  s3 = createS3Client({
    endpoint: `http://127.0.0.1:${port}`, region: "us-east-1",
    accessKeyId: "S3RVER", secretAccessKey: "S3RVER",
  });
  wav = join(dir, "tone.wav");
  await run("ffmpeg", ["-hide_banner", "-loglevel", "error", "-y",
    "-f", "lavfi", "-i", "sine=frequency=440:duration=2", "-ac", "2", "-ar", "44100", wav]);
});

after(async () => {
  s3?.destroy();
  await new Promise((resolve) => server?.close(resolve));
  await rm(dir, { recursive: true, force: true });
});

const deps = (recorded) => ({
  s3, quarantineBucket: QUARANTINE, publishedBucket: PUBLISHED,
  maxBytes: 50 * 1024 * 1024, maxDurationMs: 60 * 60 * 1000,
  record: async (r) => { recorded.push(r); },
});

test("an accepted upload is transcoded and its result is recorded", async () => {
  const body = await readFile(wav);
  const key = "songs/runner-song/tone.bin";
  await s3.send(new PutObjectCommand({ Bucket: QUARANTINE, Key: key, Body: body }));

  const recorded = [];
  const outcome = await runTranscodeJob({ songId: "runner-song", quarantineKey: key }, deps(recorded));

  assert.equal(outcome.status, "accepted");
  assert.equal(recorded.length, 1);
  assert.equal(recorded[0].songId, "runner-song");
  assert.equal(recorded[0].quarantineKey, key);
  assert.equal(recorded[0].variants.length, 2);
  assert.equal(recorded[0].originalSha256.length, 64);
});

test("a rejected upload is reported with its reason and nothing is recorded", async () => {
  const key = "songs/runner-song/notes.bin";
  await s3.send(new PutObjectCommand({ Bucket: QUARANTINE, Key: key, Body: Buffer.from("plain text") }));

  const recorded = [];
  const outcome = await runTranscodeJob({ songId: "runner-song", quarantineKey: key }, deps(recorded));

  assert.equal(outcome.status, "rejected");
  assert.match(outcome.reason, /not a readable media file/);
  assert.equal(recorded.length, 0);
});
