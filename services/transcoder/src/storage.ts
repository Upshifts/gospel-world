// S3-compatible object storage. Cloudflare R2 speaks the same S3 API, so the
// same code runs against a free local server during development and against
// R2 later. Only the endpoint and credentials change.

import { S3Client } from "@aws-sdk/client-s3";

export interface StorageConfig {
  /** Omit for AWS. R2: https://<account_id>.r2.cloudflarestorage.com */
  endpoint?: string;
  region: string;
  accessKeyId: string;
  secretAccessKey: string;
}

export function createS3Client(config: StorageConfig): S3Client {
  return new S3Client({
    region: config.region,
    forcePathStyle: true,
    ...(config.endpoint ? { endpoint: config.endpoint } : {}),
    credentials: {
      accessKeyId: config.accessKeyId,
      secretAccessKey: config.secretAccessKey,
    },
  });
}

export function storageConfigFromEnv(env: NodeJS.ProcessEnv): StorageConfig {
  const accessKeyId = env.S3_ACCESS_KEY_ID;
  const secretAccessKey = env.S3_SECRET_ACCESS_KEY;
  if (!accessKeyId || !secretAccessKey) {
    throw new Error("S3_ACCESS_KEY_ID and S3_SECRET_ACCESS_KEY must be set");
  }
  return {
    ...(env.S3_ENDPOINT ? { endpoint: env.S3_ENDPOINT } : {}),
    region: env.S3_REGION ?? "us-east-1",
    accessKeyId,
    secretAccessKey,
  };
}

export interface BucketNames {
  quarantine: string;
  published: string;
}

/**
 * Bucket names come from the environment so the same code can use Backblaze B2
 * (one bucket for both) or local test servers (separate buckets).
 * Keys do not collide: quarantine objects end in .bin, published variants end in .m4a.
 */
export function bucketNamesFromEnv(env: NodeJS.ProcessEnv): BucketNames {
  return {
    quarantine: env.S3_QUARANTINE_BUCKET ?? "quarantine",
    published: env.S3_PUBLISHED_BUCKET ?? "published",
  };
}
