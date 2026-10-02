import { execFileSync } from "node:child_process";
import { readdirSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { join, resolve } from "node:path";
import { pathToFileURL } from "node:url";
import { writeJsonFile } from "./state-file";

/**
 * DSH counterpart of `fetch-session.ts`. The opencode sqlite database has no
 * record of DSH sessions; DSH keeps one zstd-compressed JSONL per session under
 * `~/.dsh/sessions/<escaped-project-dir>/session-<uuid>/session.v4.jsonl.zstd`.
 *
 * Emits the same shape as `fetch-session.ts` so downstream consumers do not
 * care which harness produced the transcript. Human messages keep their real
 * uuid; assistant messages carry no id in the log, so they are addressed by
 * their record seq (`seq-<n>`), which is stable within a session file.
 */

interface LogRecord {
  type?: string;
  seq?: number;
  time?: number;
  id?: string;
  cwd?: string;
  createdAt?: number;
  data?: {
    id?: string;
    content?: Array<{ type?: string; text?: string }>;
    source?: { kind?: string };
    message?: { content?: Array<{ type?: string; text?: string }> };
  };
}

interface FetchedMessage {
  id: string;
  seq: number;
  record_seq: number;
  role: "user" | "assistant";
  created_ms: number | null;
  text: string;
}

interface SessionHeader {
  id: string;
  cwd: string;
  createdAt: number;
}

const HUMAN_SOURCE_KINDS = new Set(["user", "skill-invocation"]);

function sessionsRoot(): string {
  return process.env.DSH_SESSIONS ?? join(homedir(), ".dsh", "sessions");
}

function sessionFiles(): string[] {
  const root = sessionsRoot();
  return readdirSync(root).flatMap((projectDir) => {
    const dir = join(root, projectDir);
    if (!statSync(dir).isDirectory()) {
      return [];
    }
    return readdirSync(dir)
      .filter((entry) => entry.startsWith("session-"))
      .map((entry) => join(dir, entry, "session.v4.jsonl.zstd"))
      .filter((file) => statSync(file, { throwIfNoEntry: false })?.isFile() === true);
  });
}

function decompress(file: string): string {
  return execFileSync("zstd", ["-dc", file], {
    encoding: "utf8",
    maxBuffer: 512 * 1024 * 1024,
  });
}

function parseRecords(jsonl: string): LogRecord[] {
  return jsonl
    .split("\n")
    .filter((line) => line.trim() !== "")
    .map((line) => JSON.parse(line) as LogRecord);
}

function textOf(parts: Array<{ type?: string; text?: string }> | undefined): string {
  return (parts ?? [])
    .filter((part) => part.type === "text")
    .map((part) => part.text ?? "")
    .join("\n\n");
}

function toMessages(records: LogRecord[]): FetchedMessage[] {
  const messages: FetchedMessage[] = [];

  for (const record of records) {
    const data = record.data;
    if (data === undefined || record.seq === undefined) {
      continue;
    }

    if (record.type === "user/message") {
      const kind = data.source?.kind ?? "";
      if (!HUMAN_SOURCE_KINDS.has(kind)) {
        continue;
      }
      const text = textOf(data.content);
      if (text === "" || data.id === undefined) {
        continue;
      }
      messages.push({
        id: data.id,
        seq: 0,
        record_seq: record.seq,
        role: "user",
        created_ms: record.time ?? null,
        text,
      });
      continue;
    }

    if (record.type === "assistant/message") {
      const text = textOf(data.message?.content);
      if (text === "") {
        continue;
      }
      messages.push({
        id: `seq-${record.seq}`,
        seq: 0,
        record_seq: record.seq,
        role: "assistant",
        created_ms: record.time ?? null,
        text,
      });
    }
  }

  messages.sort((a, b) => a.record_seq - b.record_seq);
  messages.forEach((message, position) => {
    message.seq = position + 1;
  });
  return messages;
}

function latestTime(records: LogRecord[]): number {
  return records.reduce((latest, record) => Math.max(latest, record.time ?? 0), 0);
}

function usage(): void {
  console.error("usage: fetch-dsh-session.ts --project <dir> [--session <id>] [--out <path>]");
}

function runCli(): void {
  const argv = process.argv.slice(2);
  let projectDir: string | undefined;
  let sessionId: string | undefined;
  let outPath: string | undefined;

  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i];
    if (arg === "--project") {
      projectDir = argv[i + 1];
      i += 1;
    } else if (arg === "--session") {
      sessionId = argv[i + 1];
      i += 1;
    } else if (arg === "--out") {
      outPath = argv[i + 1];
      i += 1;
    }
  }

  if (projectDir === undefined) {
    usage();
    process.exitCode = 1;
    return;
  }

  const wanted = resolve(projectDir);
  const candidates = sessionFiles()
    .map((file) => {
      const records = parseRecords(decompress(file));
      const header = records.find((record) => record.type === "session");
      return { file, records, header };
    })
    .filter((candidate) => candidate.header?.cwd === wanted);

  const session =
    sessionId !== undefined
      ? candidates.find((candidate) => candidate.header?.id === sessionId)
      : candidates.sort((a, b) => latestTime(b.records) - latestTime(a.records))[0];

  if (session === undefined) {
    console.error(`no DSH session found for ${sessionId ?? `project ${wanted}`}`);
    for (const candidate of candidates) {
      console.error(`- ${candidate.header?.id} (${candidate.file})`);
    }
    process.exitCode = 1;
    return;
  }

  const transcript = {
    session: {
      id: session.header?.id ?? "",
      title: null,
      directory: session.header?.cwd ?? wanted,
      project_id: null,
      created_ms: session.header?.createdAt ?? null,
      updated_ms: latestTime(session.records),
      transcript_file: session.file,
      harness: "dsh",
    },
    messages: toMessages(session.records),
  };

  if (outPath !== undefined) {
    writeJsonFile(outPath, transcript);
  } else {
    console.log(JSON.stringify(transcript, null, 2));
  }
}

const isMain = process.argv[1] !== undefined && import.meta.url === pathToFileURL(process.argv[1]).href;
if (isMain) {
  runCli();
}
