"""Draw film.json pictures with the Gemini picture tool inside Antigravity (the owner's own plan, no key needed).

usage: agy_draw.py OUT id [id ...]      one picture each, two at a time (four at once is over its per-minute limit)
"""
import concurrent.futures as cf, os, re, shutil, subprocess, sys
from run import film, ref, words

ASK = """Use your generate_image tool exactly once. Do not run any shell command and do not write any other file.
Input images for the tool, in this order: {refs}
Aspect ratio: {ratio}. Image name: {name}.
Prompt for the tool, word for word:
"{text}"
When it is done, answer with only the absolute path of the saved image, or with the exact error text of the tool."""


def draw(name):
    j, box = film["jobs"][name], os.path.abspath(f"{sys.argv[1]}/box_{name}")  # a folder of its own: it sees these pictures and nothing else
    os.makedirs(box, exist_ok=True)
    refs = [shutil.copy(ref(r), box) for r in j["refs"]]
    ask = ASK.format(refs=", ".join(refs), ratio=j.get("ratio", "9:16"), name=name, text=words(j))
    r = subprocess.run(["agy", "--mode", "accept-edits", "--model", "gemini-4-neon-low", "--print-timeout", "160s", "--settings", '{"permissions":{"allow":["generate_image"]}}', "-p", ask],
                       cwd=box, capture_output=True, text=True, timeout=200)
    got = [p for p in re.findall(r"/\S+?\.(?:jpg|jpeg|png|webp)", r.stdout) if "/brain/" in p and os.path.exists(p)]
    if not got:
        return f"FAIL {name}: {(r.stdout + r.stderr)[-400:]}"
    return "ok   " + shutil.copy(got[-1], f"{sys.argv[1]}/{name}{os.path.splitext(got[-1])[1]}")


if __name__ == "__main__":
    with cf.ThreadPoolExecutor(2) as ex:
        said = list(ex.map(draw, sys.argv[2:]))
    print("\n".join(said))
    sys.exit(any(s.startswith("FAIL") for s in said))
