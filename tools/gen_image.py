#!/usr/bin/env python3
"""로컬 ComfyUI(Z-Image Turbo)로 디자인 시안 이미지를 만든다.

필요한 것: 실행 중인 Comfy Desktop(기본 127.0.0.1:8188)과
~/ComfyUI-Shared/models 아래의 세 파일
  diffusion_models/z_image_turbo_bf16.safetensors
  text_encoders/qwen_3_4b.safetensors
  vae/ae.safetensors

예:
  python3 tools/gen_image.py "flat vector app icon ..." --name icon --count 4
결과는 docs/design/item-art/source/candidates/<name>_<seed>.png 이고, 같은 이름의 .json에
프롬프트와 설정을 남겨 같은 시드로 다시 만들 수 있게 한다.

밑그림(img2img):
  python3 tools/gen_image.py "..." --init-image sketch.png --denoise 0.6
밑그림을 ComfyUI input 폴더로 올리고(/upload/image) LoadImage → ImageScale(--width·--height에 맞춰
가운데 자르기) → VAEEncode 를 빈 잠재 이미지 대신 KSampler에 넣는다. denoise가 낮을수록 밑그림을 더 따른다.
--init-image가 없으면 예전과 같은 워크플로(빈 잠재 이미지, denoise 1.0)다.
"""

import argparse
import hashlib
import json
import random
import sys
import time
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_OUT = ROOT / "docs" / "design" / "item-art" / "source" / "candidates"


def workflow(prompt: str, seed: int, width: int, height: int, steps: int, shift: float,
             init_image: str | None = None, denoise: float = 1.0) -> dict:
    """init_image는 ComfyUI input 폴더에 올라간 파일 이름(upload_image의 반환값)."""
    # Apple GPU(MPS)는 fp8을 지원하지 않으므로 weight_dtype은 default(bf16)로 둔다.
    wf = {
        "1": {"class_type": "UNETLoader",
              "inputs": {"unet_name": "z_image_turbo_bf16.safetensors", "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader",
              "inputs": {"clip_name": "qwen_3_4b.safetensors", "type": "lumina2"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "ae.safetensors"}},
        "4": {"class_type": "ModelSamplingAuraFlow", "inputs": {"model": ["1", 0], "shift": shift}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": prompt}},
        "6": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["5", 0]}},
        "7": {"class_type": "EmptySD3LatentImage",
              "inputs": {"width": width, "height": height, "batch_size": 1}},
        "8": {"class_type": "KSampler",
              "inputs": {"model": ["4", 0], "positive": ["5", 0], "negative": ["6", 0],
                         "latent_image": ["7", 0], "seed": seed, "steps": steps, "cfg": 1.0,
                         "sampler_name": "res_multistep", "scheduler": "simple", "denoise": 1.0}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["3", 0]}},
        "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0], "filename_prefix": "kanatrip"}},
    }
    if init_image is not None:
        del wf["7"]
        wf["11"] = {"class_type": "LoadImage", "inputs": {"image": init_image}}
        wf["12"] = {"class_type": "ImageScale",
                    "inputs": {"image": ["11", 0], "upscale_method": "lanczos",
                               "width": width, "height": height, "crop": "center"}}
        wf["13"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["12", 0], "vae": ["3", 0]}}
        wf["8"]["inputs"]["latent_image"] = ["13", 0]
        wf["8"]["inputs"]["denoise"] = denoise
    return wf


def upload_image(host: str, path: Path) -> str:
    """밑그림을 ComfyUI input 폴더로 올리고 LoadImage에 넣을 이름을 돌려준다.

    다른 세션과 input 폴더를 같이 쓰므로 내용 해시를 이름에 넣어 남의 파일을 덮어쓰지 않는다."""
    data = path.read_bytes()
    name = f"kanatrip_init_{hashlib.sha256(data).hexdigest()[:12]}{path.suffix.lower() or '.png'}"
    boundary = uuid.uuid4().hex
    body = b"".join([
        f"--{boundary}\r\n".encode(),
        f'Content-Disposition: form-data; name="image"; filename="{name}"\r\n'.encode(),
        b"Content-Type: application/octet-stream\r\n\r\n", data, b"\r\n",
        f"--{boundary}\r\n".encode(),
        b'Content-Disposition: form-data; name="type"\r\n\r\ninput\r\n',
        f"--{boundary}\r\n".encode(),
        b'Content-Disposition: form-data; name="overwrite"\r\n\r\ntrue\r\n',
        f"--{boundary}--\r\n".encode(),
    ])
    req = urllib.request.Request(f"http://{host}/upload/image", data=body,
                                 headers={"Content-Type": f"multipart/form-data; boundary={boundary}"})
    with urllib.request.urlopen(req, timeout=60) as r:
        res = json.loads(r.read())
    return f"{res['subfolder']}/{res['name']}" if res.get("subfolder") else res["name"]


def call(host: str, path: str, data: dict | None = None):
    req = urllib.request.Request(
        f"http://{host}{path}",
        data=json.dumps(data).encode() if data is not None else None,
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=30) as r:
        return r.read()


def generate(host: str, wf: dict, timeout: float) -> bytes:
    res = json.loads(call(host, "/prompt", {"prompt": wf, "client_id": str(uuid.uuid4())}))
    if res.get("node_errors"):
        raise RuntimeError(json.dumps(res["node_errors"], ensure_ascii=False))
    pid = res["prompt_id"]
    deadline = time.time() + timeout
    while time.time() < deadline:
        hist = json.loads(call(host, f"/history/{pid}")).get(pid)
        if hist:
            status = hist.get("status", {})
            if status.get("status_str") == "error":
                raise RuntimeError(json.dumps(status.get("messages"), ensure_ascii=False)[:2000])
            for out in hist.get("outputs", {}).values():
                for img in out.get("images", []):
                    q = urllib.parse.urlencode(
                        {"filename": img["filename"], "subfolder": img["subfolder"], "type": img["type"]})
                    return call(host, f"/view?{q}")
        time.sleep(1)
    raise TimeoutError(f"{timeout}초 안에 끝나지 않음 (prompt_id={pid})")


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("prompt")
    p.add_argument("--name", default="draft", help="파일 이름 앞부분")
    p.add_argument("--count", type=int, default=1, help="시드를 바꿔 몇 장 만들지")
    p.add_argument("--seed", type=int, help="첫 시드 (없으면 무작위, 이후 +1씩)")
    p.add_argument("--width", type=int, default=1024)
    p.add_argument("--height", type=int, default=1024)
    p.add_argument("--steps", type=int, default=8)
    p.add_argument("--shift", type=float, default=3.0)
    p.add_argument("--out", type=Path, default=DEFAULT_OUT)
    p.add_argument("--host", default="127.0.0.1:8188")
    p.add_argument("--timeout", type=float, default=1800)
    p.add_argument("--init-image", type=Path, help="밑그림(사진·스케치). 주면 img2img")
    p.add_argument("--denoise", type=float, default=1.0,
                   help="0.0~1.0. 낮을수록 밑그림을 더 따른다. --init-image와 함께만 의미가 있다")
    a = p.parse_args()
    run(a.prompt, name=a.name, count=a.count, seed=a.seed, width=a.width, height=a.height,
        steps=a.steps, shift=a.shift, out=a.out, host=a.host, timeout=a.timeout,
        init_image=a.init_image, denoise=a.denoise)
    return 0


def run(prompt: str, *, name: str = "draft", count: int = 1, seed: int | None = None,
        width: int = 1024, height: int = 1024, steps: int = 8, shift: float = 3.0,
        out: Path = DEFAULT_OUT, host: str = "127.0.0.1:8188", timeout: float = 1800,
        init_image: Path | None = None, denoise: float = 1.0) -> list[Path]:
    """한 장씩 차례로 만든다. 다른 도구(make_backdrop_art.py generate)도 이 함수를 쓴다."""
    if not 0.0 <= denoise <= 1.0:
        sys.exit(f"--denoise는 0.0~1.0: {denoise}")
    if init_image is None and denoise != 1.0:
        sys.exit("--denoise는 --init-image와 함께 쓴다 (밑그림 없이 1.0보다 낮으면 흐린 잡음만 나온다)")
    uploaded = None
    if init_image is not None:
        if not init_image.is_file():
            sys.exit(f"밑그림이 없음: {init_image}")
        uploaded = upload_image(host, init_image)
    out.mkdir(parents=True, exist_ok=True)
    seed = seed if seed is not None else random.randint(0, 2**31 - 1)
    paths = []
    for i in range(count):
        s = seed + i
        t0 = time.time()
        png = generate(host, workflow(prompt, s, width, height, steps, shift, uploaded, denoise), timeout)
        path = out / f"{name}_{s}.png"
        path.write_bytes(png)
        meta = {"prompt": prompt, "seed": s, "width": width, "height": height,
                "steps": steps, "shift": shift, "model": "z_image_turbo_bf16"}
        if init_image is not None:
            src = init_image.resolve()
            meta["init_image"] = str(src.relative_to(ROOT) if src.is_relative_to(ROOT) else src)
            meta["denoise"] = denoise
        path.with_suffix(".json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n")
        print(f"{path.relative_to(ROOT) if path.is_relative_to(ROOT) else path}  ({time.time() - t0:.1f}s)",
              flush=True)
        paths.append(path)
    return paths


if __name__ == "__main__":
    sys.exit(main())
