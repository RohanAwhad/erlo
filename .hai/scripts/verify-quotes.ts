import { execFileSync } from "node:child_process";
import { readdirSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import { parse } from "yaml";
import { readTextFile } from "./state-file";

/**
 * Checks that every `quote` in a state doc appears verbatim in the DSH session
 * log it was captured from. Evidence is only trustworthy if the quotes are
 * literal, and hand-copied long quotes are exactly where that breaks.
 *
 * usage: verify-quotes.ts <state.yaml> --session <session-id>
 */

interface LogRecord {
  data?: {
    content?: Array<{ text?: string }>;
    message?: { content?: Array<{ text?: string }> };
  };
}

function sessionsRoot(): string {
  return process.env.DSH_SESSIONS ?? join(homedir(), ".dsh", "sessions");
}

function transcriptPath(sessionId: string): string {
  const root = sessionsRoot();
  for (const projectDir of readdirSync(root)) {
    const candidate = join(root, projectDir, sessionId, "session.v4.jsonl.zstd");
    if (statSync(candidate, { throwIfNoEntry: false })?.isFile() === true) {
      return candidate;
    }
  }
  throw new Error(`no DSH transcript found for session ${sessionId}`);
}

function transcriptText(file: string): string {
  const jsonl = execFileSync("zstd", ["-dc", file], {
    encoding: "utf8",
    maxBuffer: 512 * 1024 * 1024,
  });
  const parts: string[] = [];
  for (const line of jsonl.split("\n")) {
    if (line.trim() === "") {
      continue;
    }
    const record = JSON.parse(line) as LogRecord;
    for (const part of record.data?.content ?? []) {
      if (part.text !== undefined) parts.push(part.text);
    }
    for (const part of record.data?.message?.content ?? []) {
      if (part.text !== undefined) parts.push(part.text);
    }
  }
  return parts.join("\n\u0000\n");
}

function runCli(): void {
  const argv = process.argv.slice(2);
  const statePath = argv.find((arg) => !arg.startsWith("-") && arg.endsWith(".yaml"));
  const sessionIndex = argv.indexOf("--session");
  const sessionId = sessionIndex === -1 ? undefined : argv[sessionIndex + 1];

  if (statePath === undefined || sessionId === undefined) {
    console.error("usage: verify-quotes.ts <state.yaml> --session <session-id>");
    process.exitCode = 1;
    return;
  }

  const haystack = transcriptText(transcriptPath(sessionId));
  const state = parse(readTextFile(statePath)) as {
    evidence?: { [id: string]: { quote?: string } };
  };

  let checked = 0;
  let failures = 0;
  for (const [id, evidence] of Object.entries(state.evidence ?? {})) {
    const quote = (evidence as { quote?: string }).quote;
    if (quote === undefined) {
      continue;
    }
    checked += 1;
    if (haystack.includes(quote)) {
      continue;
    }
    failures += 1;
    console.error(`${id}: quote not found verbatim -> ${JSON.stringify(quote.slice(0, 120))}`);
  }

  console.log(`${checked} quotes checked, ${failures} not verbatim`);
  process.exitCode = failures === 0 ? 0 : 1;
}

runCli();
