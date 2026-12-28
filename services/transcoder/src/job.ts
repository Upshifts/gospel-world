// Runs one transcode job from this workspace. Storage is reached only through
// short-lived links: the original comes from a signed read link issued by
// transcode-api, and results go to Backblaze through upload links issued by the
// playback Worker, which holds the Backblaze key. No storage key lives here.

import { GetObjectCommand, PutObjectCommand, type S3Client } from "@aws-sdk/client-s3";
import { processUpload, type VariantResult } from "./pipeline.js";
import { VARIANTS } from "./transcode.js";

export interface JobConfig {
  apiBase: string;      // https://<project>.supabase.co
  apiKey: string;       // publishable key
  workerBase: string;   // https://gospel-world-playback.<sub>.workers.dev
  email: string;
  password: string;
  songId: string;
}

async function signIn(cfg: JobConfig): Promise<string> {
  const r = await fetch(`${cfg.apiBase}/auth/v1/token?grant_type=password`, {
    method: "POST",
    headers: { apikey: cfg.apiKey, "Content-Type": "application/json" },
    body: JSON.stringify({ email: cfg.email, password: cfg.password }),
  });
  const data = (await r.json()) as { access_token?: string };
  if (!data.access_token) throw new Error("sign-in failed");
  return data.access_token;
}

async function api<T>(cfg: JobConfig, token: string, body: unknown): Promise<T> {
  const r = await fetch(`${cfg.apiBase}/functions/v1/transcode-api`, {
    method: "POST",
    headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });
  const data = (await r.json()) as T & { error?: string };
  if (!r.ok) throw new Error(`transcode-api: ${data.error ?? r.status}`);
  return data;
}

export async function runJob(cfg: JobConfig): Promise<{ variants: VariantResult[] }> {
  const token = await signIn(cfg);
  const source = await api<{ url: string; key: string }>(cfg, token, { action: "source", song_id: cfg.songId });

  const names = VARIANTS.map((v) => v.name);
  const linksRes = await fetch(`${cfg.workerBase}/job/links`, {
    method: "POST",
    headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
    body: JSON.stringify({ song_id: cfg.songId, variants: names }),
  });
  if (!linksRes.ok) throw new Error(`job links: ${linksRes.status}`);
  const { links } = (await linksRes.json()) as { links: Record<string, { key: string; upload_url: string }> };

  // Adapter: serve the two storage calls processUpload makes, using the links above.
  const storage = {
    send: async (command: unknown): Promise<unknown> => {
      if (command instanceof GetObjectCommand) {
        const r = await fetch(source.url);
        if (!r.ok) throw new Error(`read original: ${r.status}`);
        const bytes = new Uint8Array(await r.arrayBuffer());
        return { Body: { transformToByteArray: async () => bytes } };
      }
      if (command instanceof PutObjectCommand) {
        const key = command.input.Key ?? "";
        const link = Object.values(links).find((l) => l.key === key);
        if (!link) throw new Error(`no upload link for ${key}`);
        const body = command.input.Body as Uint8Array;
        const r = await fetch(link.upload_url, { method: "PUT", body, headers: { "Content-Type": "audio/mp4" } });
        if (!r.ok) throw new Error(`upload ${key}: ${r.status}`);
        return {};
      }
      throw new Error("unsupported storage call");
    },
  } as unknown as S3Client;

  const result = await processUpload({
    s3: storage,
    quarantineBucket: "quarantine",
    publishedBucket: "published",
    quarantineKey: source.key,
    songId: cfg.songId,
    maxBytes: 50 * 1024 * 1024,
    maxDurationMs: 20 * 60 * 1000,
  });

  await api(cfg, token, {
    action: "record",
    song_id: cfg.songId,
    quarantine_key: source.key,
    original_sha256: result.originalSha256,
    codec: result.codec,
    loudness_lufs: result.loudnessLufs,
    variants: result.variants,
  });

  return { variants: result.variants };
}
