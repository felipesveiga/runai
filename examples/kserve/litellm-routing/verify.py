from collections import Counter
import json
import os
import secrets
import subprocess
import time
from urllib.error import URLError
from urllib.request import Request, urlopen


def wait_for_proxy(proxy, base_url, headers):
    for _ in range(45):
        if proxy.poll() is not None:
            raise RuntimeError("LiteLLM exited before it was ready")
        try:
            request = Request(f"{base_url}/health/readiness", headers=headers)
            with urlopen(request, timeout=2):
                return
        except URLError:
            time.sleep(2)
    raise TimeoutError("LiteLLM did not become ready")


def verify_routing(base_url, headers):
    body = json.dumps({
        "model": "code-model",
        "messages": [{"role": "user", "content": "What is 2 + 2? Reply with just the number."}],
        "temperature": 0,
        "max_tokens": 16,
    }).encode()
    expected_backends = {"qwen-original", "qwen-replica"}
    counts = Counter()

    for attempt in range(1, 21):
        request = Request(
            f"{base_url}/v1/chat/completions",
            data=body,
            headers={**headers, "Content-Type": "application/json"},
        )
        with urlopen(request, timeout=30) as response:
            deployment = response.headers.get("x-litellm-model-id")
            answer = json.load(response)["choices"][0]["message"]["content"]
        if deployment not in expected_backends or not answer or not answer.strip():
            raise RuntimeError(f"Unexpected completion from deployment {deployment!r}")
        counts[deployment] += 1
        print(f"Request {attempt}: {deployment}, answer={answer.strip()!r}", flush=True)
        if attempt >= 12 and counts.keys() == expected_backends:
            break

    if counts.keys() != expected_backends:
        raise RuntimeError(f"Expected both deployments, observed {dict(counts)}")
    print(f"Routing verified: {dict(counts)}", flush=True)


if __name__ == "__main__":
    key = f"sk-{secrets.token_hex(32)}"
    headers = {"Authorization": f"Bearer {key}"}
    proxy = subprocess.Popen([
        "litellm", "--config", "/test/config.yaml", "--host", "127.0.0.1", "--port", "4000",
    ], env={**os.environ, "LITELLM_MASTER_KEY": key})
    try:
        wait_for_proxy(proxy, "http://127.0.0.1:4000", headers)
        verify_routing("http://127.0.0.1:4000", headers)
    finally:
        proxy.terminate()
        try:
            proxy.wait(timeout=10)
        except subprocess.TimeoutExpired:
            proxy.kill()
            proxy.wait()
