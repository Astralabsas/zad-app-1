#!/usr/bin/env python3
"""mini-worker.py <worktree> <spec.md> <provider:model> [context files...]

Small-context worker for free tiers (Groq allows ~7k input tokens a minute; opencode
sends ~85k). Sends only the spec plus the named context files, asks for whole files
back, writes them under the worktree, then runs the spec's `Done means` commands.
Never commits, pushes or merges. Providers: groq, gemini (both OpenAI-compatible).
"""
import json, os, re, subprocess, sys, time, urllib.error, urllib.request

ENDPOINTS = {
    "groq": ("https://api.groq.com/openai/v1/chat/completions", "GROQ_API_KEY"),
    "gemini": ("https://generativelanguage.googleapis.com/v1beta/openai/chat/completions", "GEMINI_API_KEY"),
}
FILE_RE = re.compile(r"^=== FILE: (\S+) ===\n(.*?)^=== END ===", re.S | re.M)


DEFAULT_MODELS = {
    "groq": "llama-3.3-70b-versatile",
    "gemini": "gemini-3.8-flash",
}
MODEL_ALIASES = {
    "gemini-3.8-flash": "gemini-3.5-flash",  # fallback alias if 3.8 unavailable
}


def resolve_target(provider: str, model: str) -> tuple[str, str]:
    base = provider.rstrip("0123456789")
    if base not in ENDPOINTS:
        raise SystemExit(f"unknown provider: {provider}")
    model = (model or "").strip() or DEFAULT_MODELS[base]
    return base, model


def call(provider: str, model: str, prompt: str) -> str:
    base, model = resolve_target(provider, model)
    url, key_name = ENDPOINTS[base]
    if base != provider:
        key_name += "_" + provider[len(base):]
    payload = {"model": model, "temperature": 0.2, "messages": [{"role": "user", "content": prompt}]}
    if provider.startswith("groq"):  # qwen thinking ate the output budget (finish_reason=length)
        payload.update(reasoning_effort="none", max_tokens=6000)
    body = json.dumps(payload).encode()
    req = urllib.request.Request(url, body, {"Content-Type": "application/json",
                                             "Authorization": f"Bearer {os.environ[key_name]}",
                                             "User-Agent": "zad-mini-worker/1"})
    for attempt in range(4):  # free tiers: 429 per-minute limit, 503 overload
        try:
            with urllib.request.urlopen(req, timeout=300) as r:
                c = json.load(r)["choices"][0]
            break
        except urllib.error.HTTPError as e:
            if e.code == 404 and base == "gemini" and model != MODEL_ALIASES.get(model, model):
                model = MODEL_ALIASES[model]
                payload["model"] = model
                body = json.dumps(payload).encode()
                req = urllib.request.Request(url, body, {"Content-Type": "application/json",
                                             "Authorization": f"Bearer {os.environ[key_name]}",
                                             "User-Agent": "zad-mini-worker/1"})
                print(f"gemini model 404, retry with {model}")
                continue
            if e.code not in (429, 503) or attempt == 3: raise
            print(f"HTTP {e.code}, retry in 65s"); time.sleep(65)
    if c.get("finish_reason") != "stop":  # cut reply loses the last files silently
        print(f"warning: finish_reason={c.get('finish_reason')}")
    return c["message"]["content"]


def main() -> int:
    wt, spec_path, target, *ctx = sys.argv[1:]
    provider, model = (target.split(":", 1) + [""])[:2]
    spec = open(spec_path, encoding="utf-8").read()
    parts = [spec, "\n## Context files\n"]
    for rel in ctx:
        parts.append(f"=== FILE: {rel} ===\n{open(os.path.join(wt, rel), encoding='utf-8').read()}\n=== END ===\n")
    parts.append("\nReply ONLY with every file you create or change, each in full, as:\n"
                 "=== FILE: <repo-relative path> ===\n<content>\n=== END ===\nNo other text.")
    out = call(provider, model, "".join(parts))
    allowed = set(re.findall(r"`([\w./-]+\.\w+)`", spec))
    files = FILE_RE.findall(out)
    if not files:
        print("no files in reply:\n" + out[:800]); return 1
    for rel, content in files:
        if rel not in allowed or ".." in rel:  # only paths the spec names
            print(f"skipped {rel} (not named in spec)"); continue
        path = os.path.join(wt, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, "w", encoding="utf-8").write(content if content.endswith("\n") else content + "\n")
        print(f"wrote {rel}")
    done = spec.split("## Done means", 1)[-1]
    code = 0
    for cmd in re.findall(r"^(~?/?[\w.~/-]*deno [^\n]+)$", done, re.M):
        r = subprocess.run(cmd.replace("~", os.environ["HOME"], 1), shell=True, cwd=wt,
                           capture_output=True, text=True)
        print(f"$ {cmd}\nEXIT={r.returncode}\n{(r.stdout + r.stderr)[-600:]}")
        code = code or r.returncode
    return code


if __name__ == "__main__":
    sys.exit(main())
