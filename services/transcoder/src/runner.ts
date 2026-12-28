// One transcode job: take an upload from quarantine, process it, and record the
// result. The recording step is injected, so the same job runs against the
// database in production and against a stand-in in tests.

import type { S3Client } from "@aws-sdk/client-s3";
import { UploadRejected } from "./probe.js";
import { processUpload, type ProcessResult } from "./pipeline.js";

export interface TranscodeJob {
  songId: string;
  quarantineKey: string;
}

export interface RecordResult {
  songId: string;
  quarantineKey: string;
  originalSha256: string;
  codec: string;
  loudnessLufs: number;
  variants: ProcessResult["variants"];
}

export interface RunnerDeps {
  s3: S3Client;
  quarantineBucket: string;
  publishedBucket: string;
  maxBytes: number;
  maxDurationMs: number;
  record: (result: RecordResult) => Promise<void>;
}

export type JobOutcome =
  | { status: "accepted"; result: ProcessResult }
  | { status: "rejected"; reason: string };

export async function runTranscodeJob(job: TranscodeJob, deps: RunnerDeps): Promise<JobOutcome> {
  let result: ProcessResult;
  try {
    result = await processUpload({
      s3: deps.s3,
      quarantineBucket: deps.quarantineBucket,
      publishedBucket: deps.publishedBucket,
      quarantineKey: job.quarantineKey,
      songId: job.songId,
      maxBytes: deps.maxBytes,
      maxDurationMs: deps.maxDurationMs,
    });
  } catch (err) {
    if (err instanceof UploadRejected) {
      return { status: "rejected", reason: err.reason };
    }
    throw err;
  }

  await deps.record({
    songId: job.songId,
    quarantineKey: job.quarantineKey,
    originalSha256: result.originalSha256,
    codec: result.codec,
    loudnessLufs: result.loudnessLufs,
    variants: result.variants,
  });

  return { status: "accepted", result };
}
