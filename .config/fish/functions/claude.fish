function _claude_local_profile --description "Query active local NInfer server for model_id and auto-compact window"
    set -l url "$argv[1]/v1/models"
    python3 -c '
import json, sys, urllib.request
try:
    with urllib.request.urlopen(sys.argv[1], timeout=0.5) as resp:
        data = json.loads(resp.read().decode("utf-8"))
except Exception:
    sys.exit(1)
models = data.get("data") or []
if not models:
    sys.exit(1)
m = models[0]
model_id = m.get("id")
ctx = m.get("context_window") or m.get("max_model_len") or m.get("context_length")
if not model_id or not isinstance(ctx, (int, float)) or ctx <= 0:
    sys.exit(1)
print(model_id)
print(int(ctx * 0.75))
' "$url"
end

function _claude_start_router --description "Start inline Anthropic router (local NInfer + DeepSeek opus/web_search)"
    set -l port_file $argv[1]
    set -l local_url $argv[2]
    set -l deepseek_url $argv[3]
    set -l deepseek_model $argv[4]
    set -l deepseek_small $argv[5]

    set -l router_py '
import http.client, json, os, signal, sys, urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

port_file, local_raw, ds_raw, ds_model, ds_small = sys.argv[1:6]
local_url = urllib.parse.urlsplit(local_raw)
ds_url = urllib.parse.urlsplit(ds_raw)
ds_key = os.environ.get("DEEPSEEK_API_KEY", "").strip()
skip_req = {"connection", "keep-alive", "proxy-authenticate", "proxy-authorization", "te", "trailers", "transfer-encoding", "upgrade", "host", "content-length", "accept-encoding", "authorization", "x-api-key"}
skip_resp = {"connection", "keep-alive", "proxy-authenticate", "proxy-authorization", "te", "trailers", "transfer-encoding", "upgrade", "content-length"}

def join_path(base, path):
    b = base.rstrip("/")
    return (b + path) if b else path

class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, fmt, *args):
        return
    def _forward(self):
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(length) if length > 0 else b""
        use_ds = False
        data = None
        if body:
            try:
                data = json.loads(body)
            except (ValueError, UnicodeDecodeError):
                data = None
            if isinstance(data, dict):
                model = str(data.get("model") or "")
                low = model.lower()
                tools = data.get("tools")
                is_web_search = (
                    isinstance(tools, list)
                    and len(tools) > 0
                    and all(isinstance(t, dict) and str(t.get("type") or "").startswith("web_search") for t in tools)
                )
                if ds_key and (low.startswith("deepseek") or "opus" in low or is_web_search):
                    use_ds = True
                    if is_web_search and ds_small:
                        data["model"] = ds_small
                        body = json.dumps(data).encode("utf-8")
                    elif ds_model and low.startswith("deepseek") and model != ds_model:
                        data["model"] = ds_model
                        body = json.dumps(data).encode("utf-8")
                elif isinstance(tools, list):
                    kept = [t for t in tools if not (isinstance(t, dict) and str(t.get("type") or "custom") != "custom")]
                    if len(kept) != len(tools):
                        data["tools"] = kept
                        body = json.dumps(data).encode("utf-8")
        target = ds_url if use_ds else local_url
        headers = {k: v for k, v in self.headers.items() if k.lower() not in skip_req}
        headers["Authorization"] = f"Bearer {ds_key}" if use_ds else "Bearer local"
        if body:
            headers["Content-Length"] = str(len(body))
        headers["Connection"] = "close"
        port = target.port or (443 if target.scheme == "https" else 80)
        cls = http.client.HTTPSConnection if target.scheme == "https" else http.client.HTTPConnection
        conn = cls(target.hostname, port, timeout=600)
        try:
            conn.request(self.command, join_path(target.path, self.path), body=body if body else None, headers=headers)
            resp = conn.getresponse()
            self.send_response(resp.status, resp.reason)
            for k, v in resp.getheaders():
                if k.lower() not in skip_resp:
                    self.send_header(k, v)
            self.send_header("Connection", "close")
            self.end_headers()
            self.close_connection = True
            while True:
                chunk = resp.read1(4096)
                if not chunk:
                    break
                self.wfile.write(chunk)
                self.wfile.flush()
        except (BrokenPipeError, ConnectionResetError):
            return
        except OSError as exc:
            msg = json.dumps({"type": "error", "error": {"type": "api_error", "message": f"router upstream error: {exc}"}}).encode("utf-8")
            try:
                self.send_response(502)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(msg)))
                self.send_header("Connection", "close")
                self.end_headers()
                self.wfile.write(msg)
            except OSError:
                pass
            self.close_connection = True
        finally:
            conn.close()
    do_GET = _forward
    do_POST = _forward
    do_PUT = _forward
    do_DELETE = _forward
    do_HEAD = _forward

server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
server.daemon_threads = True
tmp = port_file + ".tmp"
with open(tmp, "w", encoding="utf-8") as fh:
    fh.write(f"{server.server_address[1]}\n")
os.replace(tmp, port_file)

def _stop(_sig, _frm):
    raise KeyboardInterrupt

signal.signal(signal.SIGTERM, _stop)
signal.signal(signal.SIGINT, _stop)
try:
    server.serve_forever()
except KeyboardInterrupt:
    pass
finally:
    server.server_close()
'

    python3 -c "$router_py" "$port_file" "$local_url" "$deepseek_url" "$deepseek_model" "$deepseek_small" >/dev/null 2>&1 &
    set -l router_pid $last_pid

    for i in (seq 1 100)
        if test -s "$port_file"
            echo $router_pid
            cat "$port_file"
            return 0
        end
        sleep 0.02
    end

    kill $router_pid 2>/dev/null
    return 1
end

function claude --description "claude CLI (bypass mode; auto-routes local NInfer and DeepSeek)"
    set -l env_args
    set -l cli_args --dangerously-skip-permissions --disallowedTools ScheduleWakeup,CronCreate,CronList,CronDelete,ReportFindings,PushNotification,NotebookEdit,McpTaskCheck
    set -l local_url http://127.0.0.1:8080
    set -l deepseek_url https://api.deepseek.com/anthropic
    set -l deepseek_model 'deepseek-flash[1m]'
    set -l deepseek_small deepseek-flash

    set -l has_deepseek 0
    if set -q DEEPSEEK_API_KEY; and test -n "$DEEPSEEK_API_KEY"
        set has_deepseek 1
    end

    set -l local_info (_claude_local_profile "$local_url")
    set -l has_local 0
    if test (count $local_info) -eq 2
        set has_local 1
    end

    set -l router_pid
    set -l port_file

    if test $has_local -eq 1; and test $has_deepseek -eq 1
        set port_file (mktemp /tmp/claude-router-XXXXXX.port)
        set -l started (_claude_start_router "$port_file" "$local_url" "$deepseek_url" "$deepseek_model" "$deepseek_small")
        if test (count $started) -eq 2
            set router_pid $started[1]
            set -l router_port $started[2]
            set -a env_args \
                ANTHROPIC_BASE_URL="http://127.0.0.1:$router_port" \
                ANTHROPIC_AUTH_TOKEN=router \
                ANTHROPIC_MODEL="$local_info[1]" \
                ANTHROPIC_DEFAULT_OPUS_MODEL="$deepseek_model" \
                ANTHROPIC_DEFAULT_SONNET_MODEL="$local_info[1]" \
                ANTHROPIC_DEFAULT_HAIKU_MODEL="$local_info[1]" \
                CLAUDE_CODE_SUBAGENT_MODEL="$local_info[1]" \
                CLAUDE_CODE_AUTO_COMPACT_WINDOW="$local_info[2]"
        else
            echo "claude: failed to start router, falling back to local only" >&2
            mv "$port_file" "/tmp/claude-router-failed-$fish_pid.port" 2>/dev/null
            set port_file
            set -a env_args \
                ANTHROPIC_BASE_URL="$local_url" \
                ANTHROPIC_AUTH_TOKEN=local \
                ANTHROPIC_MODEL="$local_info[1]" \
                ANTHROPIC_DEFAULT_OPUS_MODEL="$local_info[1]" \
                ANTHROPIC_DEFAULT_SONNET_MODEL="$local_info[1]" \
                ANTHROPIC_DEFAULT_HAIKU_MODEL="$local_info[1]" \
                CLAUDE_CODE_SUBAGENT_MODEL="$local_info[1]" \
                CLAUDE_CODE_AUTO_COMPACT_WINDOW="$local_info[2]"
        end
    else if test $has_local -eq 1
        set -a env_args \
            ANTHROPIC_BASE_URL="$local_url" \
            ANTHROPIC_AUTH_TOKEN=local \
            ANTHROPIC_MODEL="$local_info[1]" \
            ANTHROPIC_DEFAULT_OPUS_MODEL="$local_info[1]" \
            ANTHROPIC_DEFAULT_SONNET_MODEL="$local_info[1]" \
            ANTHROPIC_DEFAULT_HAIKU_MODEL="$local_info[1]" \
            CLAUDE_CODE_SUBAGENT_MODEL="$local_info[1]" \
            CLAUDE_CODE_AUTO_COMPACT_WINDOW="$local_info[2]"
    else if test $has_deepseek -eq 1
        set -a env_args \
            ANTHROPIC_BASE_URL="$deepseek_url" \
            ANTHROPIC_AUTH_TOKEN="$DEEPSEEK_API_KEY" \
            ANTHROPIC_MODEL="$deepseek_model" \
            ANTHROPIC_DEFAULT_OPUS_MODEL="$deepseek_model" \
            ANTHROPIC_DEFAULT_SONNET_MODEL="$deepseek_model" \
            ANTHROPIC_DEFAULT_HAIKU_MODEL="$deepseek_small" \
            CLAUDE_CODE_SUBAGENT_MODEL="$deepseek_small" \
            CLAUDE_CODE_AUTO_COMPACT_WINDOW=786432
    end

    set -l ANTHROPIC_BASE_URL
    set -l ANTHROPIC_AUTH_TOKEN
    set -l ANTHROPIC_MODEL
    set -l ANTHROPIC_DEFAULT_OPUS_MODEL
    set -l ANTHROPIC_DEFAULT_SONNET_MODEL
    set -l ANTHROPIC_DEFAULT_HAIKU_MODEL
    set -l CLAUDE_CODE_SUBAGENT_MODEL
    set -l CLAUDE_CODE_AUTO_COMPACT_WINDOW
    for entry in $env_args
        set -l kv (string split -m1 = -- "$entry")
        set -x $kv[1] $kv[2]
    end

    command claude $cli_args $argv
    set -l rc $status

    if test -n "$router_pid"
        kill $router_pid 2>/dev/null
    end
    if test -n "$port_file"; and test -e "$port_file"
        rm -f "$port_file"
    end

    return $rc
end
