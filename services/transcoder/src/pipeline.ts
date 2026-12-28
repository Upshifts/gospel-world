// Quarantine → published pipeline.
// 1. Read the uploaded original from the quarantine bucket.
// 2. Refuse it if it is too large, not audio, has video, or is too long.
// 3. Measure loudness and transcode each variant.
// 4. Store the variants in the published bucket with their SHA-256 hashes.
// The original master is never written to the published bucket.

import { mkdtemp, readFile, rm, writeFile } from "node:fs/promises";
import { createHash } from "node:crypto";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { GetObjectCommand, PutObjectCommand, type S3Client } from "@aws-sdk/client-s3";
import { measureLoudness, probeAudio, UploadRejected } from "./probe.js";
import { transcodeVariant, VARIANTS } from "./transcode.js";

export interface ProcessOptions {
  s3: S3Client;
  quarantineBucket: string;
  publishedBucket: string;
  quarantineKey: string;
  songId: string;
  maxBytes: number;
  maxDurationMs: number;
}

export interface VariantResult {
  variant: string;
  key: string;
  bitrate_kbps: number;
  sha256: string;
  bytes: number;
}

export interface ProcessResult {
  originalSha256: string;
  codec: string;
  durationMs: number;
  loudnessLufs: number;
  variants: VariantResult[];
}

const sha256Hex = (data: Uint8Array): string =>
  createHash("sha256").update(data).digest("hex");

export async function processUpload(options: ProcessOptions): Promise<ProcessResult> {
  const dir = await mkdtemp(join(tmpdir(), "gw-transcode-"));
  try {
    const got = await options.s3.send(
      new GetObjectCommand({ Bucket: options.quarantineBucket, Key: options.quarantineKey }),
    );
    const body = await got.Body?.transformToByteArray();
    if (!body || body.byteLength === 0) {
      throw new UploadRejected("the upload is empty");
    }
    if (body.byteLength > options.maxBytes) {
      throw new UploadRejected("the file is larger than the upload limit");
    }

    const source = join(dir, "source.bin");
    await writeFile(source, body);
    const originalSha256 = sha256Hex(body);

    const probe = await probeAudio(source);
    if (probe.durationMs > options.maxDurationMs) {
      throw new UploadRejected("the recording is longer than the allowed maximum");
    }
    const loudnessLufs = await measureLoudness(source);

    const variants: VariantResult[] = [];
    for (const variant of VARIANTS) {
      const output = join(dir, `${variant.name}.m4a`);
      await transcodeVariant(source, output, variant.bitrateKbps);
      const data = await readFile(output);
      const key = `songs/${options.songId}/${variant.name}.m4a`;
      await options.s3.send(
        new PutObjectCommand({
          Bucket: options.publishedBucket,
          Key: key,
          Body: data,
          ContentType: "audio/mp4",
        }),
      );
      variants.push({
        variant: variant.name,
        key,
        bitrate_kbps: variant.bitrateKbps,
        sha256: sha256Hex(data),
        bytes: data.byteLength,
      });
    }

    return {
      originalSha256,
      codec: probe.codec,
      durationMs: probe.durationMs,
      loudnessLufs,
      variants,
    };
  } finally {
    await rm(dir, { recursive: true, force: true });
  }
}
