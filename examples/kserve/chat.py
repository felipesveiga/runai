import argparse
from collections import Counter
from getpass import getpass
import json
import os
import ssl
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen


def main():
    parser = argparse.ArgumentParser(description="Send chat requests through LiteLLM and show the selected Qwen backend.")
    parser.add_argument("prompt", nargs="?", default="What is 2 + 2? Answer with just the number.")
    parser.add_argument("--url", default="http://127.0.0.1:4000", help="LiteLLM or gateway base URL")
    parser.add_argument("--requests", type=int, default=1, help="number of requests to send")
    parser.add_argument("--ca-cert", help="PEM file for a gateway using a local CA")
    args = parser.parse_args()
    if args.requests < 1:
        parser.error("--requests must be at least 1")

    api_key = os.environ.get("LITELLM_API_KEY") or getpass("API key: ")
    if not api_key:
        parser.error("supply an API key")

    base_url = args.url.rstrip("/")
    if not base_url.endswith("/v1"):
        base_url += "/v1"
    if args.ca_cert and not base_url.startswith("https://"):
        parser.error("--ca-cert requires an HTTPS URL")
    tls_context = None
    if args.ca_cert:
        try:
            tls_context = ssl.create_default_context(cafile=args.ca_cert)
        except OSError as error:
            parser.error(f"could not load the CA certificate: {error}")
    endpoint = f"{base_url}/chat/completions"
    payload = json.dumps({
        "model": "code-model",
        "messages": [{"role": "user", "content": args.prompt}],
        "temperature": 0,
        "max_tokens": 128,
    }).encode()
    headers = {"Authorization": f"Bearer {api_key}", "Content-Type": "application/json"}
    counts = Counter()

    for index in range(1, args.requests + 1):
        try:
            request = Request(endpoint, data=payload, headers=headers)
            with urlopen(request, timeout=45, context=tls_context) as response:
                backend = response.headers.get("x-litellm-model-id") or "not reported"
                answer = json.load(response)["choices"][0]["message"]["content"]
        except HTTPError as error:
            raise SystemExit(f"Request {index} failed (HTTP {error.code}): {error.read(1024).decode(errors='replace')}")
        except (URLError, TimeoutError) as error:
            raise SystemExit(f"Request {index} could not reach {endpoint}: {error}")
        except (KeyError, IndexError, TypeError, ValueError):
            raise SystemExit(f"Request {index} returned an unexpected chat response from {endpoint}.")

        counts[backend] += 1
        print(f"[{index}/{args.requests}] {backend}\n{answer}")

    if args.requests > 1:
        print("\nRequests by backend:")
        for backend, count in counts.items():
            print(f"  {backend}: {count}")


if __name__ == "__main__":
    main()
