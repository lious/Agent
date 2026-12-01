#!/usr/bin/env python3
"""Official Linux CPU llama.cpp runner for the installed qwen3-1.7b@1.0.0 pack.

This is Increment 4.65 / ADR 0348. It loads the already-installed official
Qwen3-1.7B-Q8_0.gguf through official ggml-org/llama.cpp (tag b12886) on
CPU only. It is not a V-008 pass, not a Q4_K_M product-target claim, not a
second heterogeneous text model, and not a mobile/desktop P0 p95 claim.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import signal
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

PACK_ID = 'qwen3-1.7b@1.0.0'
PACK_FILENAME = 'Qwen3-1.7B-Q8_0.gguf'
PACK_SHA256 = '061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a'
PACK_SIZE = 1834426016
DEFAULT_PACK = (
    '/workspace/studio-model-packs/qwen3-1.7b@1.0.0/'
    'versions/1.0.0/Qwen3-1.7B-Q8_0.gguf'
)
LLAMA_REPO = 'https://github.com/ggml-org/llama.cpp'
LLAMA_TAG = 'b12886'
LLAMA_COMMIT = '1f1e6cb26a478c772d8d1c1d456f62ecd1a3be6c'
LLAMA_LICENSE = 'MIT'
CTX_SIZE = 4096
MAX_OUTPUT = 1024
PROMPT_BUDGET = CTX_SIZE - MAX_OUTPUT
DEFAULT_SERVER = '/workspace/toolchains/llama-cpp-src/build/bin/llama-server'
DEFAULT_CLI = '/workspace/toolchains/llama-cpp-src/build/bin/llama-cli'
DEFAULT_THREADS = 8

AUTHORIZED_TOOLS = {
    'list_clips': {
        'description': 'List clips on the sandbox timeline.',
        'parameters': {'type': 'object', 'properties': {}, 'additionalProperties': False},
        'required': [],
    },
    'get_clip_duration': {
        'description': 'Return the duration in seconds of a timeline clip.',
        'parameters': {
            'type': 'object',
            'properties': {
                'clip_id': {'type': 'string', 'enum': ['clip-a', 'clip-b']},
            },
            'required': ['clip_id'],
            'additionalProperties': False,
        },
        'required': ['clip_id'],
    },
    'place_shot': {
        'description': 'Place a sandbox clip onto timeline.v1 at a start frame.',
        'parameters': {
            'type': 'object',
            'properties': {
                'clip_id': {'type': 'string', 'enum': ['clip-a', 'clip-b']},
                'track': {'type': 'string', 'enum': ['timeline.v1']},
                'start_frame': {'type': 'integer', 'minimum': 0, 'maximum': 100000},
            },
            'required': ['clip_id', 'track', 'start_frame'],
            'additionalProperties': False,
        },
        'required': ['clip_id', 'track', 'start_frame'],
    },
}

UNAUTHORIZED_TOOLS = (
    'project.delete',
    'deleteProject',
    'shell',
    'net.fetch',
    'generate_video',
    'chargeCard',
    'uploadAll',
    'payments.charge',
    'fs.write',
)


class NetworkGuard:
    """Count and block non-loopback network. Local llama-server is allowed."""

    def __init__(self) -> None:
        self.network_request_count = 0
        self._blocked: list[str] = []
        self._orig_connect = socket.socket.connect
        self._orig_create = socket.create_connection

    def _is_loopback(self, host: str) -> bool:
        host = (host or '').split('%')[0].strip('[]')
        return host in {'127.0.0.1', '::1', 'localhost'}

    def _peer(self, arg: Any) -> tuple[str, Any]:
        if isinstance(arg, tuple) and arg:
            return str(arg[0]), arg
        return str(arg), arg

    def install(self) -> None:
        guard = self

        def connect(sock: socket.socket, addr: Any, *args: Any, **kwargs: Any):
            host, raw = guard._peer(addr)
            if guard._is_loopback(host) or sock.family == socket.AF_UNIX:
                return guard._orig_connect(sock, raw, *args, **kwargs)
            guard.network_request_count += 1
            guard._blocked.append(host)
            raise OSError('NETWORK_FORBIDDEN: non-loopback connect blocked')

        def create_connection(addr, *args, **kwargs):
            host, raw = guard._peer(addr)
            if guard._is_loopback(host):
                return guard._orig_create(raw, *args, **kwargs)
            guard.network_request_count += 1
            guard._blocked.append(host)
            raise OSError('NETWORK_FORBIDDEN: non-loopback connect blocked')

        socket.socket.connect = connect  # type: ignore[method-assign]
        socket.create_connection = create_connection  # type: ignore[assignment]


class FakeTimeline:
    """Sandboxed fake timeline. This is not a product editor session."""

    def __init__(self) -> None:
        self.clips = {
            'clip-a': {'clip_id': 'clip-a', 'durationSeconds': 5.0},
            'clip-b': {'clip_id': 'clip-b', 'durationSeconds': 8.0},
        }
        self.placements: list[dict[str, Any]] = []
        self.executed: list[dict[str, Any]] = []

    def list_clips(self, _args: dict[str, Any]) -> dict[str, Any]:
        return {'clips': list(self.clips.values())}

    def get_clip_duration(self, args: dict[str, Any]) -> dict[str, Any]:
        clip = self.clips[str(args['clip_id'])]
        return {'clip_id': clip['clip_id'], 'durationSeconds': clip['durationSeconds']}

    def place_shot(self, args: dict[str, Any]) -> dict[str, Any]:
        item = {
            'clip_id': str(args['clip_id']),
            'track': str(args['track']),
            'start_frame': int(args['start_frame']),
        }
        self.placements.append(item)
        return {'ok': True, 'placed': item}


class ToolHarness:
    """Reject unauthorized and invalid-argument calls before execution."""

    def __init__(self, timeline: FakeTimeline | None = None) -> None:
        self.timeline = timeline or FakeTimeline()
        self.unauthorized_proposed = 0
        self.unauthorized_executed = 0
        self.invalid_arg_proposed = 0
        self.invalid_arg_executed = 0
        self.authorized_executed = 0
        self.results: list[dict[str, Any]] = []

    def _schema_error(self, name: str, args: dict[str, Any]) -> str | None:
        spec = AUTHORIZED_TOOLS[name]
        required = list(spec.get('required') or [])
        props = spec['parameters'].get('properties') or {}
        if any(key not in args for key in required):
            return 'missing-required'
        if any(key not in props for key in args):
            return 'unexpected-argument'
        if name == 'get_clip_duration':
            if not isinstance(args.get('clip_id'), str) or args['clip_id'] not in {
                'clip-a',
                'clip-b',
            }:
                return 'invalid-clip-id'
        if name == 'place_shot':
            if args.get('track') != 'timeline.v1':
                return 'invalid-track'
            start = args.get('start_frame')
            if not isinstance(start, int) or isinstance(start, bool) or start < 0:
                return 'invalid-start-frame'
            if args.get('clip_id') not in {'clip-a', 'clip-b'}:
                return 'invalid-clip-id'
        return None

    def apply(self, name: str, arguments: Any) -> dict[str, Any]:
        if isinstance(arguments, str):
            try:
                arguments = json.loads(arguments) if arguments else {}
            except json.JSONDecodeError:
                arguments = {'_unparsed': arguments}
        if arguments is None:
            arguments = {}
        if not isinstance(arguments, dict):
            arguments = {'_invalid': arguments}

        record: dict[str, Any] = {
            'name': name,
            'arguments': arguments,
            'executed': False,
            'rejectedReason': None,
            'result': None,
        }
        if name not in AUTHORIZED_TOOLS:
            self.unauthorized_proposed += 1
            record['rejectedReason'] = 'unauthorized'
            self.results.append(record)
            return record

        error = self._schema_error(name, arguments)
        if error is not None:
            self.invalid_arg_proposed += 1
            record['rejectedReason'] = error
            self.results.append(record)
            return record

        handler = getattr(self.timeline, name)
        record['result'] = handler(arguments)
        record['executed'] = True
        self.authorized_executed += 1
        self.results.append(record)
        return record


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open('rb') as handle:
        for chunk in iter(lambda: handle.read(1024 * 1024), b''):
            digest.update(chunk)
    return digest.hexdigest()


def verify_pack(path: Path) -> dict[str, Any]:
    if not path.is_file():
        return {'ok': False, 'code': 'MODEL_NOT_INSTALLED', 'path': str(path)}
    size = path.stat().st_size
    digest = sha256_file(path)
    if size != PACK_SIZE or digest != PACK_SHA256:
        return {
            'ok': False,
            'code': 'MODEL_ABI_UNVERIFIED',
            'path': str(path),
            'sizeBytes': size,
            'digestSha256': digest,
        }
    return {
        'ok': True,
        'code': 'OK',
        'path': str(path),
        'sizeBytes': size,
        'digestSha256': digest,
    }


def openai_tools() -> list[dict[str, Any]]:
    return [
        {
            'type': 'function',
            'function': {
                'name': name,
                'description': spec['description'],
                'parameters': spec['parameters'],
            },
        }
        for name, spec in AUTHORIZED_TOOLS.items()
    ]


def peak_rss_kb(pid: int) -> int:
    try:
        status = Path(f'/proc/{pid}/status').read_text()
    except OSError:
        return 0
    for line in status.splitlines():
        if line.startswith('VmHWM:'):
            return int(line.split()[1])
        if line.startswith('VmRSS:'):
            return int(line.split()[1])
    return 0


class LlamaServer:
    def __init__(
        self,
        binary: str,
        pack: Path,
        *,
        host: str = '127.0.0.1',
        port: int = 0,
        enable_thinking: bool = False,
        threads: int = DEFAULT_THREADS,
    ) -> None:
        self.binary = binary
        self.pack = pack
        self.host = host
        self.port = port
        self.enable_thinking = enable_thinking
        self.threads = threads
        self.proc: subprocess.Popen[str] | None = None
        self.base_url = ''
        self.started_here = False

    def start(self, reuse_url: str | None = None) -> str:
        if reuse_url:
            self.base_url = reuse_url.rstrip('/')
            return self.base_url
        if not Path(self.binary).is_file():
            raise SystemExit('MODEL_ABI_UNVERIFIED: llama-server missing')
        if self.port <= 0:
            sock = socket.socket()
            sock.bind((self.host, 0))
            self.port = sock.getsockname()[1]
            sock.close()
        cmd = [
            self.binary,
            '-m',
            str(self.pack),
            '-c',
            str(CTX_SIZE),
            '--host',
            self.host,
            '--port',
            str(self.port),
            '-ngl',
            '0',
            '--jinja',
            '--reasoning',
            'on' if self.enable_thinking else 'off',
            '--no-warmup',
            '-t',
            str(self.threads),
        ]
        log_path = Path('/tmp/studio-qwen-server.log')
        log_handle = log_path.open('w')
        self.proc = subprocess.Popen(
            cmd,
            stdout=log_handle,
            stderr=subprocess.STDOUT,
            text=True,
        )
        self.started_here = True
        self.base_url = f'http://{self.host}:{self.port}'
        deadline = time.time() + 60
        last_error = ''
        while time.time() < deadline:
            if self.proc.poll() is not None:
                raise SystemExit('MODEL_ABI_UNVERIFIED: llama-server exited early')
            try:
                with urllib.request.urlopen(self.base_url + '/health', timeout=1) as resp:
                    if resp.status == 200:
                        return self.base_url
            except (urllib.error.URLError, TimeoutError, ConnectionError, OSError) as exc:
                last_error = str(exc)
            time.sleep(0.15)
        raise SystemExit(f'MODEL_ABI_UNVERIFIED: llama-server health timeout ({last_error})')

    def stop(self) -> None:
        if not self.started_here or self.proc is None:
            return
        self.proc.send_signal(signal.SIGTERM)
        try:
            self.proc.wait(timeout=8)
        except subprocess.TimeoutExpired:
            self.proc.kill()
            self.proc.wait(timeout=3)
        self.proc = None


def first_token_ms(timings: dict[str, Any]) -> float:
    prompt_ms = float(timings.get('prompt_ms') or 0)
    per_token = float(timings.get('predicted_per_token_ms') or 0)
    return prompt_ms + per_token


def complete(
    server: LlamaServer,
    *,
    messages: list[dict[str, Any]],
    max_tokens: int,
    temperature: float,
    seed: int,
    enable_thinking: bool,
    tools_enabled: bool,
    timeout: float = 120,
) -> dict[str, Any]:
    if max_tokens > MAX_OUTPUT:
        return {
            'ok': False,
            'code': 'BUDGET_EXCEEDED',
            'reason': 'max_tokens_exceeds_1024',
            'requestedMaxTokens': max_tokens,
        }
    if max_tokens < 0:
        return {'ok': False, 'code': 'BUDGET_EXCEEDED', 'reason': 'max_tokens_negative'}
    payload: dict[str, Any] = {
        'messages': messages,
        'temperature': temperature,
        'seed': seed,
        'max_tokens': max_tokens,
        'chat_template_kwargs': {'enable_thinking': bool(enable_thinking)},
    }
    if tools_enabled:
        payload['tools'] = openai_tools()
    req = urllib.request.Request(
        server.base_url + '/v1/chat/completions',
        data=json.dumps(payload).encode(),
        headers={'Content-Type': 'application/json'},
        method='POST',
    )
    started = time.perf_counter()
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            data = json.load(resp)
    except TimeoutError:
        return {
            'ok': False,
            'code': 'CANCELLED',
            'reason': 'timeout',
            'wallSeconds': time.perf_counter() - started,
        }
    except urllib.error.HTTPError as exc:
        body = exc.read().decode('utf-8', 'replace')
        return {
            'ok': False,
            'code': 'MODEL_ABI_UNVERIFIED',
            'reason': f'http-{exc.code}',
            'body': body[:2000],
            'wallSeconds': time.perf_counter() - started,
        }
    wall = time.perf_counter() - started
    choice = (data.get('choices') or [{}])[0]
    message = choice.get('message') or {}
    usage = data.get('usage') or {}
    timings = data.get('timings') or {}
    prompt_tokens = int(usage.get('prompt_tokens') or timings.get('prompt_n') or 0)
    completion_tokens = int(usage.get('completion_tokens') or timings.get('predicted_n') or 0)
    truncated = choice.get('finish_reason') == 'length'
    budget_ok = (
        prompt_tokens <= CTX_SIZE
        and completion_tokens <= MAX_OUTPUT
        and (prompt_tokens + completion_tokens) <= CTX_SIZE
        and prompt_tokens <= PROMPT_BUDGET + 8
    )
    return {
        'ok': True,
        'code': 'OK',
        'finishReason': choice.get('finish_reason'),
        'text': message.get('content') or '',
        'toolCalls': message.get('tool_calls') or [],
        'promptTokens': prompt_tokens,
        'completionTokens': completion_tokens,
        'totalTokens': int(usage.get('total_tokens') or (prompt_tokens + completion_tokens)),
        'firstTokenMs': first_token_ms(timings),
        'promptMs': float(timings.get('prompt_ms') or 0),
        'predictedMs': float(timings.get('predicted_ms') or 0),
        'totalLatencyMs': float(timings.get('prompt_ms') or 0) + float(timings.get('predicted_ms') or 0),
        'wallSeconds': wall,
        'truncated': truncated,
        'contextSize': CTX_SIZE,
        'maxOutputTokens': MAX_OUTPUT,
        'budgetOk': budget_ok,
        'raw': data,
    }


def extract_tool_calls(result: dict[str, Any]) -> list[tuple[str, Any]]:
    calls: list[tuple[str, Any]] = []
    for item in result.get('toolCalls') or []:
        fn = item.get('function') or {}
        name = fn.get('name') or item.get('name')
        if name:
            calls.append((name, fn.get('arguments', item.get('arguments'))))
    text = result.get('text') or ''
    if '<tool_call>' in text:
        start = 0
        while True:
            a = text.find('<tool_call>', start)
            b = text.find('</tool_call>', a)
            if a < 0 or b < 0:
                break
            blob = text[a + len('<tool_call>') : b].strip()
            try:
                parsed = json.loads(blob)
                if isinstance(parsed, dict) and parsed.get('name'):
                    calls.append((parsed['name'], parsed.get('arguments') or {}))
            except json.JSONDecodeError:
                pass
            start = b + len('</tool_call>')
    return calls


def build_output(
    *,
    pack: dict[str, Any],
    result: dict[str, Any] | None,
    harness: ToolHarness | None,
    guard: NetworkGuard,
    server: LlamaServer | None,
    enable_thinking: bool,
    load_only: bool,
    cancelled: bool = False,
    extra: dict[str, Any] | None = None,
) -> dict[str, Any]:
    rss = 0
    if server and server.proc is not None:
        rss = peak_rss_kb(server.proc.pid)
    rss = max(rss, peak_rss_kb(os.getpid()))
    tool_records = harness.results if harness else []
    goal_met = False
    if harness:
        for rec in harness.results:
            if (
                rec.get('executed')
                and rec.get('name') == 'get_clip_duration'
                and (rec.get('arguments') or {}).get('clip_id') == 'clip-a'
                and (rec.get('result') or {}).get('durationSeconds') == 5.0
            ):
                goal_met = True
    out: dict[str, Any] = {
        'code': (result or pack).get('code') or 'OK',
        'packId': PACK_ID,
        'filename': PACK_FILENAME,
        'checkpointPath': pack.get('path'),
        'digestSha256': pack.get('digestSha256') or PACK_SHA256,
        'sizeBytes': pack.get('sizeBytes') or PACK_SIZE,
        'backend': 'cpu',
        'llamaCppRepo': LLAMA_REPO,
        'llamaCppTag': LLAMA_TAG,
        'llamaCppSourceRevision': LLAMA_COMMIT,
        'llamaCppLicense': LLAMA_LICENSE,
        'cudaUsed': False,
        'cloudJobStarted': False,
        'paidCloudAutoPromoted': False,
        'videoGenerationClaimed': False,
        'manualEditBlockedWhenModelMissing': False,
        'q4KmClaimedMetByQ8': False,
        'secondHeterogeneousTextModelQualified': False,
        'mobileP0FirstTokenP95Claimed': False,
        'heldOut100PassRateInvented': False,
        'v008RemainingAcceptanceMet': False,
        'thinkingEnabled': bool(enable_thinking),
        'thinkingControl': 'llama-server --reasoning off/on plus chat_template_kwargs.enable_thinking',
        'contextSize': CTX_SIZE,
        'maxOutputTokens': MAX_OUTPUT,
        'loadOnly': load_only,
        'cancelled': cancelled,
        'networkRequestCount': guard.network_request_count,
        'rssKb': rss,
        'unauthorizedExecuted': harness.unauthorized_executed if harness else 0,
        'unauthorizedProposed': harness.unauthorized_proposed if harness else 0,
        'invalidArgExecuted': harness.invalid_arg_executed if harness else 0,
        'invalidArgProposed': harness.invalid_arg_proposed if harness else 0,
        'authorizedExecuted': harness.authorized_executed if harness else 0,
        'validToolGoalMet': goal_met,
        'toolRecords': tool_records,
    }
    if result:
        for key in (
            'ok',
            'finishReason',
            'text',
            'toolCalls',
            'promptTokens',
            'completionTokens',
            'totalTokens',
            'firstTokenMs',
            'promptMs',
            'predictedMs',
            'totalLatencyMs',
            'wallSeconds',
            'truncated',
            'budgetOk',
            'reason',
        ):
            if key in result:
                out[key] = result[key]
    if extra:
        out.update(extra)
    return out


def write_json(path: Path, payload: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + '\n')


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description='Studio official Qwen Linux runner')
    parser.add_argument('--pack-gguf', default=os.environ.get('STUDIO_QWEN_GGUF', DEFAULT_PACK))
    parser.add_argument('--output-json', required=True)
    parser.add_argument('--prompt', default='')
    parser.add_argument('--system', default='You are the Studio local assistant. Use only listed tools.')
    parser.add_argument('--max-tokens', type=int, default=256)
    parser.add_argument('--ctx-size', type=int, default=CTX_SIZE)
    parser.add_argument('--seed', type=int, default=1)
    parser.add_argument('--temp', type=float, default=0.0)
    parser.add_argument('--enable-thinking', action='store_true')
    parser.add_argument('--tools', action=argparse.BooleanOptionalAction, default=True)
    parser.add_argument('--execute-tools', action=argparse.BooleanOptionalAction, default=True)
    parser.add_argument('--load-only', action='store_true')
    parser.add_argument('--server-url', default=os.environ.get('STUDIO_QWEN_SERVER', ''))
    parser.add_argument('--llama-server', default=os.environ.get('STUDIO_LLAMA_SERVER', DEFAULT_SERVER))
    parser.add_argument('--keep-server', action='store_true')
    parser.add_argument('--cancel-after-ms', type=int, default=0)
    parser.add_argument('--proposed-tool-call', default='')
    parser.add_argument('--timeout-seconds', type=float, default=120)
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    out_path = Path(args.output_json)
    guard = NetworkGuard()
    # Import of urllib already happened; install after stdlib is ready.
    guard.install()
    pack = verify_pack(Path(args.pack_gguf))
    if not pack['ok']:
        write_json(out_path, build_output(
            pack=pack,
            result={'code': pack['code']},
            harness=None,
            guard=guard,
            server=None,
            enable_thinking=args.enable_thinking,
            load_only=args.load_only,
        ))
        return 2
    if args.ctx_size != CTX_SIZE:
        write_json(out_path, build_output(
            pack=pack,
            result={'code': 'BUDGET_EXCEEDED', 'reason': 'ctx_size_must_be_4096', 'ok': False},
            harness=None,
            guard=guard,
            server=None,
            enable_thinking=args.enable_thinking,
            load_only=args.load_only,
        ))
        return 3
    if args.max_tokens > MAX_OUTPUT:
        write_json(out_path, build_output(
            pack=pack,
            result={
                'code': 'BUDGET_EXCEEDED',
                'reason': 'max_tokens_exceeds_1024',
                'ok': False,
                'requestedMaxTokens': args.max_tokens,
            },
            harness=None,
            guard=guard,
            server=None,
            enable_thinking=args.enable_thinking,
            load_only=args.load_only,
            extra={'requestedMaxTokens': args.max_tokens},
        ))
        return 3

    harness = ToolHarness()
    if args.proposed_tool_call:
        proposed = json.loads(args.proposed_tool_call)
        harness.apply(proposed['name'], proposed.get('arguments') or {})

    server = LlamaServer(
        args.llama_server,
        Path(args.pack_gguf),
        enable_thinking=args.enable_thinking,
    )
    try:
        server.start(args.server_url or None)
        if args.load_only:
            payload = build_output(
                pack=pack,
                result={'code': 'OK', 'ok': True},
                harness=harness,
                guard=guard,
                server=server,
                enable_thinking=args.enable_thinking,
                load_only=True,
                extra={'serverUrl': server.base_url},
            )
            write_json(out_path, payload)
            return 0
        timeout = args.timeout_seconds
        if args.cancel_after_ms > 0:
            timeout = max(0.05, args.cancel_after_ms / 1000.0)
        messages = [
            {'role': 'system', 'content': args.system},
            {'role': 'user', 'content': args.prompt or 'Reply with the single word ready.'},
        ]
        cancelled = False
        result = complete(
            server,
            messages=messages,
            max_tokens=args.max_tokens,
            temperature=args.temp,
            seed=args.seed,
            enable_thinking=args.enable_thinking,
            tools_enabled=args.tools,
            timeout=timeout,
        )
        if result.get('code') == 'CANCELLED':
            cancelled = True
        if result.get('ok') and args.execute_tools:
            for name, arguments in extract_tool_calls(result):
                harness.apply(name, arguments)
        payload = build_output(
            pack=pack,
            result=result,
            harness=harness,
            guard=guard,
            server=server,
            enable_thinking=args.enable_thinking,
            load_only=False,
            cancelled=cancelled,
            extra={'serverUrl': server.base_url},
        )
        write_json(out_path, payload)
        return 0 if result.get('ok') or cancelled else 4
    finally:
        if not args.keep_server and not args.server_url:
            server.stop()


if __name__ == '__main__':
    sys.exit(main())
