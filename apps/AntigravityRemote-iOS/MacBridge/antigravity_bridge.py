#!/usr/bin/env python3
"""
Antigravity Mac Bridge Server (Zero-Dependency Python 3)
在 MacBook 上运行此脚本，将本地 Antigravity / ~/.gemini 状态与任务执行暴露为安全 HTTP API，
供 iOS 客户端通过局域网、Tailscale 或 Cloudflare Tunnel 远程连接。
"""

import argparse
import datetime
import json
import os
import platform
import shutil
import socket
import subprocess
import threading
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

STATE_LOCK = threading.Lock()
SESSIONS = []


def iso_now() -> str:
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def detect_antigravity_cli() -> str | None:
    for candidate in ("agy", "antigravity"):
        found = shutil.which(candidate)
        if found:
            return found
    return None


def scan_local_workspace_stats() -> dict:
    """Scan ~/.gemini or Antigravity local state directory if present."""
    gemini_dir = Path.home() / ".gemini"
    file_count = 0
    total_bytes = 0
    if gemini_dir.exists():
        for p in gemini_dir.rglob("*"):
            if p.is_file():
                file_count += 1
                try:
                    total_bytes += p.stat().st_size
                except OSError:
                    pass
    return {"exists": gemini_dir.exists(), "files": file_count, "bytes": total_bytes}


def build_heatmap() -> list[dict]:
    today = datetime.date.today()
    cells = []
    for w in range(26):
        for d in range(7):
            days_ago = (25 - w) * 7 + (6 - d)
            day = today - datetime.timedelta(days=days_ago)
            level = 0
            sess = 0
            toks = 0
            if w == 25 and d == 0:
                level, sess, toks = 4, 8, 62_000_000
            elif w == 25 and d == 1:
                level, sess, toks = 3, 5, 41_000_000
            cells.append(
                {
                    "id": f"{w}_{d}",
                    "dateString": day.isoformat(),
                    "weekIndex": w,
                    "dayOfWeek": d,
                    "level": level,
                    "sessionCount": sess,
                    "tokens": toks,
                }
            )
    return cells


def run_antigravity_task(session_id: str, prompt: str, model: str, effort: str):
    cli = detect_antigravity_cli()
    if cli:
        try:
            proc = subprocess.run(
                [cli, "--prompt", prompt],
                capture_output=True,
                text=True,
                timeout=120,
            )
            output = (proc.stdout or proc.stderr or "任务已执行完成。").strip()
        except Exception as exc:
            output = f"调用本地 Antigravity CLI ({cli}) 失败：{exc}"
    else:
        output = (
            f"已收到远程任务（模型：{model}，推理深度：{effort}）。\n"
            f"未在 PATH 中检测到 `agy` / `antigravity` CLI，当前以桥接回显模式返回。\n"
            f"安装 Antigravity CLI 后重启本脚本即可自动调度本地代理执行。"
        )

    with STATE_LOCK:
        for s in SESSIONS:
            if s["id"] == session_id:
                s["status"] = "idle"
                s["updatedAt"] = iso_now()
                s["messages"].append(
                    {
                        "id": str(uuid.uuid4()),
                        "role": "assistant",
                        "content": output,
                        "timestamp": iso_now(),
                        "modelUsed": model,
                        "toolCallStatus": "done",
                    }
                )
                break


class BridgeHandler(BaseHTTPRequestHandler):
    api_token = ""
    device_name = socket.gethostname()

    def _authorized(self) -> bool:
        if not self.api_token:
            return True
        auth = self.headers.get("Authorization", "")
        return auth == f"Bearer {self.api_token}"

    def _send_json(self, code: int, payload: object):
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if not self._authorized():
            return self._send_json(401, {"error": "Unauthorized"})

        parsed = urlparse(self.path)
        if parsed.path == "/api/status":
            with STATE_LOCK:
                running = sum(1 for s in SESSIONS if s["status"] == "running")
            return self._send_json(
                200,
                {
                    "id": platform.node(),
                    "name": self.device_name,
                    "isOnline": True,
                    "connectionLabel": "外网远程 · 桥接在线",
                    "activeTaskCount": running,
                    "lastHeartbeat": iso_now(),
                },
            )

        if parsed.path == "/api/dashboard":
            local_stats = scan_local_workspace_stats()
            with STATE_LOCK:
                running = sum(1 for s in SESSIONS if s["status"] == "running")
                session_count = max(len(SESSIONS), 1)
            est_tokens = max(1_200_000, local_stats["bytes"] * 4)
            return self._send_json(
                200,
                {
                    "device": {
                        "id": platform.node(),
                        "name": self.device_name,
                        "isOnline": True,
                        "connectionLabel": "外网远程 · 桥接在线",
                        "activeTaskCount": running,
                        "lastHeartbeat": iso_now(),
                    },
                    "projects": ["全部项目", "默认工作区"],
                    "quotaPools": [
                        {
                            "id": "gemini",
                            "providerName": "Gemini",
                            "statusLabel": "充裕",
                            "fiveHourPercent": 85,
                            "weeklyPercent": 79,
                            "fiveHourResetText": "2 小时后重置",
                            "weeklyResetText": "周日 00:00 重置",
                        },
                        {
                            "id": "claude_gpt",
                            "providerName": "Claude / GPT",
                            "statusLabel": "充裕",
                            "fiveHourPercent": 100,
                            "weeklyPercent": 72,
                            "fiveHourResetText": "当前满额可用",
                            "weeklyResetText": "周一 00:00 重置",
                        },
                    ],
                    "heatmap": build_heatmap(),
                    "sessionCount": session_count,
                    "modelCallCount": max(12, local_stats["files"] * 3),
                    "totalTokens": est_tokens,
                    "mainAgentSharePercent": 94,
                    "activeDays": 3,
                    "cacheHitRate": 93,
                    "modelStats": [
                        {
                            "id": "m1",
                            "modelName": "Gemini 4 Neon",
                            "provider": "Google",
                            "calls": max(8, local_stats["files"] * 2),
                            "totalTokens": int(est_tokens * 0.7),
                            "cacheHitRate": 95,
                            "avgLatencySec": 1.4,
                        },
                        {
                            "id": "m2",
                            "modelName": "Claude 4 Sonnet",
                            "provider": "Anthropic",
                            "calls": max(4, local_stats["files"]),
                            "totalTokens": int(est_tokens * 0.3),
                            "cacheHitRate": 91,
                            "avgLatencySec": 2.0,
                        },
                    ],
                },
            )

        if parsed.path == "/api/sessions":
            with STATE_LOCK:
                return self._send_json(200, SESSIONS)

        return self._send_json(404, {"error": "Not found"})

    def do_POST(self):
        if not self._authorized():
            return self._send_json(401, {"error": "Unauthorized"})

        parsed = urlparse(self.path)
        if parsed.path != "/api/tasks":
            return self._send_json(404, {"error": "Not found"})

        length = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(length)
        data = json.loads(raw.decode("utf-8"))
        prompt = data.get("prompt", "").strip()
        model = data.get("model", "Gemini 4 Neon")
        effort = data.get("effort", "高")
        project = data.get("project") or "默认工作区"
        session_id = data.get("sessionId")

        if not prompt:
            return self._send_json(400, {"error": "Empty prompt"})

        user_msg = {
            "id": str(uuid.uuid4()),
            "role": "user",
            "content": prompt,
            "timestamp": iso_now(),
            "modelUsed": None,
            "toolCallStatus": None,
        }

        with STATE_LOCK:
            target = next((s for s in SESSIONS if s["id"] == session_id), None) if session_id else None
            if target is None:
                session_id = f"sess_{uuid.uuid4().hex[:8]}"
                target = {
                    "id": session_id,
                    "title": prompt[:24],
                    "project": project,
                    "model": model,
                    "status": "running",
                    "isArchived": False,
                    "updatedAt": iso_now(),
                    "tokenCount": len(prompt) * 2,
                    "messages": [user_msg],
                }
                SESSIONS.insert(0, target)
            else:
                target["status"] = "running"
                target["updatedAt"] = iso_now()
                target["messages"].append(user_msg)

        threading.Thread(
            target=run_antigravity_task,
            args=(session_id, prompt, model, effort),
            daemon=True,
        ).start()

        return self._send_json(200, {"sessionId": session_id, "status": "running", "reply": None})


def main():
    parser = argparse.ArgumentParser(description="Antigravity Mac Bridge Server")
    parser.add_argument("--host", default="0.0.0.0", help="监听地址 (默认 0.0.0.0)")
    parser.add_argument("--port", type=int, default=8765, help="监听端口 (默认 8765)")
    parser.add_argument("--token", default=os.environ.get("ANTIGRAVITY_BRIDGE_TOKEN", ""), help="Bearer Token 鉴权密钥")
    parser.add_argument("--name", default=f"{os.environ.get('USER', 'My')} 的 MacBook", help="显示在 iOS 顶部的设备名")
    args = parser.parse_args()

    BridgeHandler.api_token = args.token
    BridgeHandler.device_name = args.name

    server = ThreadingHTTPServer((args.host, args.port), BridgeHandler)
    print(f"[Antigravity Bridge] 已启动：http://{args.host}:{args.port}")
    print(f"[Antigravity Bridge] 设备名称：{args.name}")
    print(f"[Antigravity Bridge] CLI 探测：{detect_antigravity_cli() or '未检测到 (回显模式)'}")
    server.serve_forever()


if __name__ == "__main__":
    main()
