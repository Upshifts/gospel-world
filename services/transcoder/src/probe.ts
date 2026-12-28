// Media checks with ffprobe and loudness measurement with FFmpeg's ebur128 filter.
// Anything that is not a readable audio file is refused before it is transcoded.

import { execFile } from "node:child_process";
import { promisify } from "node:util";

const run = promisify(execFile);
const MAX_OUTPUT = 16 * 1024 * 1024;

/** Raised when an upload fails a check. The reason is safe to show the uploader. */
export class UploadRejected extends Error {
  readonly reason: string;
  constructor(reason: string) {
    super(reason);
    this.name = "UploadRejected";
    this.reason = reason;
  }
}

interface FfprobeStream {
  codec_type?: string;
  codec_name?: string;
  sample_rate?: string;
  channels?: number;
  bit_rate?: string;
  duration?: string;
  disposition?: { attached_pic?: number };
}

interface FfprobeOutput {
  streams?: FfprobeStream[];
  format?: { duration?: string; bit_rate?: string };
}

export interface ProbeResult {
  codec: string;
  durationMs: number;
  sampleRate: number;
  channels: number;
  bitrateKbps: number | null;
}

export async function probeAudio(path: string): Promise<ProbeResult> {
  let stdout: string;
  try {
    ({ stdout } = await run(
      "ffprobe",
      ["-v", "error", "-print_format", "json", "-show_format", "-show_streams", path],
      { maxBuffer: MAX_OUTPUT },
    ));
  } catch {
    throw new UploadRejected("the file is not a readable media file");
  }

  const data = JSON.parse(stdout) as FfprobeOutput;
  const streams = data.streams ?? [];
  const audio = streams.find((s) => s.codec_type === "audio");
  if (!audio) {
    throw new UploadRejected("no audio stream was found in the file");
  }

  // Cover art can appear as an attached picture stream; anything else with video is refused.
  const video = streams.filter(
    (s) => s.codec_type === "video" && s.disposition?.attached_pic !== 1,
  );
  if (video.length > 0) {
    throw new UploadRejected("video streams are not accepted; upload audio only");
  }

  const seconds = Number(data.format?.duration ?? audio.duration);
  if (!Number.isFinite(seconds) || seconds <= 0) {
    throw new UploadRejected("the duration of the recording could not be read");
  }

  const bitRate = Number(audio.bit_rate ?? data.format?.bit_rate);
  return {
    codec: audio.codec_name ?? "unknown",
    durationMs: Math.round(seconds * 1000),
    sampleRate: Number(audio.sample_rate ?? 0),
    channels: audio.channels ?? 0,
    bitrateKbps: Number.isFinite(bitRate) && bitRate > 0 ? Math.round(bitRate / 1000) : null,
  };
}

/** Integrated loudness in LUFS, measured with EBU R128. */
export async function measureLoudness(path: string): Promise<number> {
  let stderr: string;
  try {
    ({ stderr } = await run(
      "ffmpeg",
      ["-hide_banner", "-nostats", "-i", path, "-af", "ebur128", "-f", "null", "-"],
      { maxBuffer: MAX_OUTPUT },
    ));
  } catch (err) {
    throw new UploadRejected("the audio could not be decoded");
  }

  const match = stderr.match(/Integrated loudness:[\s\S]*?I:\s+(-?\d+(?:\.\d+)?) LUFS/);
  if (!match || match[1] === undefined) {
    throw new UploadRejected("the loudness of the recording could not be measured");
  }
  return Number(match[1]);
}
