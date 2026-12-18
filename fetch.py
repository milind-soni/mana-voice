"""Install pinned weights and apply Mana's encoder reuse patch locally."""
import concurrent.futures as cf
import hashlib
import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parent
MODELS = ROOT / "models"
UPSTREAM = "https://raw.githubusercontent.com/Guhujian/ProWhistress/57408020005ba764a70ed03f95574bd2a3782c81/ProWhistress-en/whistress/model/model.py"
QWEN = "https://huggingface.co/unsloth/Qwen3.5-0.8B-GGUF/resolve/6ab461498e2023f6e3c1baea90a8f0fe38ab64d0/Qwen3.5-0.8B-Q4_K_M.gguf"

def verify(path, digest):
    with path.open("rb") as reader:
        if len(digest) == 64:
            actual = hashlib.file_digest(reader, "sha256").hexdigest()
        else:
            actual = hashlib.sha1(b"blob " + str(path.stat().st_size).encode() + bytes(1) + reader.read()).hexdigest()
    if actual != digest:
        raise ValueError(f"Checksum mismatch for {path}. Move the file aside and retry.")

def install(job):
    path, url, digest = job
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(dir=path.parent) as temp:
            staged = Path(temp) / path.name
            subprocess.run(["curl", "-fsSL", "--retry", "3", "--max-time", "900", url, "-o", staged], check=True)
            verify(staged, digest)
            staged.replace(path)
    else:
        verify(path, digest)
    print("Verified", path.name, flush=True)

def patch_model():
    dest = ROOT / "prowhistress_model.py"
    expected = "5a6f90c1f4fc98ce067cc4fd6158cc31f3cf32ca6095d246146096afe14bf1c7"
    if not dest.exists():
        with tempfile.TemporaryDirectory(dir=ROOT) as temp:
            source = Path(temp) / "model.py"
            install((source, UPSTREAM, "2a394512a0eeeeb5d256663030ec362efff284edc7f6df596ff782478176fc41"))
            subprocess.run(["patch","-s",str(source),str(ROOT / "encoder.patch")],check=True)
            verify(source,expected)
            source.replace(dest)
    verify(dest,expected)

def jobs():
    yield MODELS / "qwen.gguf", QWEN, "bd258782e35f7f458f8aced1adc053e6e92e89bc735ba3be89d38a06121dc517"
    for manifest in sorted(MODELS.glob("*.json")):
        info = json.loads(manifest.read_text())
        for entry in info["siblings"]:
            name = entry["rfilename"]
            if name.endswith((".md",".json",".txt",".safetensors",".pt")):
                digest = entry["lfs"]["sha256"] if entry.get("lfs") else entry["blobId"]
                url = f"https://huggingface.co/{info['id']}/resolve/{info['sha']}/{name}"
                yield manifest.with_suffix("") / name, url, digest

if __name__ == "__main__":
    patch_model()
    with cf.ThreadPoolExecutor(4) as pool:
        list(pool.map(install, jobs()))
