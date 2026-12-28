// FFmpeg encoding for the streaming and offline variants. Output is AAC in an
// MP4 container with the index at the front, so playback can start before the
// whole file has been downloaded.

import { execFile } from "node:child_process";
import { promisify } from "node:util";

const run = promisify(execFile);
const MAX_OUTPUT = 16 * 1024 * 1024;

export interface VariantSpec {
  name: string;
  bitrateKbps: number;
}

export const VARIANTS: ReadonlyArray<VariantSpec> = [
  { name: "aac_256", bitrateKbps: 256 },
  { name: "aac_96", bitrateKbps: 96 },
];

export async function transcodeVariant(
  input: string,
  output: string,
  bitrateKbps: number,
): Promise<void> {
  await run(
    "ffmpeg",
    [
      "-hide_banner",
      "-loglevel",
      "error",
      "-y",
      "-i",
      input,
      "-map",
      "0:a:0",
      "-vn",
      "-c:a",
      "aac",
      "-b:a",
      `${bitrateKbps}k`,
      "-movflags",
      "+faststart",
      output,
    ],
    { maxBuffer: MAX_OUTPUT },
  );
}
