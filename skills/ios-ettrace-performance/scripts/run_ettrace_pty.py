#!/usr/bin/env python3
"""Run an interactive CLI (such as `ettrace`) inside a real pseudo-terminal (PTY).

Antigravity's `run_command` connects non-TTY pipes by default, whereas tools like
`ettrace` require a real TTY and clean stdin forwarding (via `manage_task`
`send_input` or `--stop-after` timer) to flush traces properly on exit.
"""

from __future__ import annotations

import argparse
import os
import pty
import select
import signal
import sys
import time


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cwd", default=None, help="Working directory for the child process.")
    parser.add_argument(
        "--stop-after",
        type=float,
        default=None,
        help="Optional seconds after which SIGINT is sent automatically to stop capture cleanly.",
    )
    parser.add_argument("cmd", nargs=argparse.REMAINDER, help="Command and arguments (after `--`).")
    args = parser.parse_args()

    cmd = list(args.cmd)
    if cmd and cmd[0] == "--":
        cmd = cmd[1:]
    if not cmd:
        print("error: specify a command after `--`", file=sys.stderr)
        return 2

    env = os.environ.copy()
    env["PATH"] = f"/opt/homebrew/bin:/usr/local/bin:{env.get('PATH', '/usr/bin:/bin:/usr/sbin:/sbin')}"

    pid, master_fd = pty.fork()
    if pid == 0:
        if args.cwd:
            os.chdir(args.cwd)
        os.execvpe(cmd[0], cmd, env)

    start_time = time.monotonic()
    sent_auto_stop = False
    stdin_fd = sys.stdin.fileno()
    stdin_open = True

    def forward_signal(signum: int, _frame) -> None:
        try:
            os.kill(pid, signum)
        except ProcessLookupError:
            pass

    signal.signal(signal.SIGINT, forward_signal)
    signal.signal(signal.SIGTERM, forward_signal)

    try:
        while True:
            if args.stop_after is not None and not sent_auto_stop:
                if (time.monotonic() - start_time) >= args.stop_after:
                    sent_auto_stop = True
                    try:
                        os.write(master_fd, b"\x03")
                    except OSError:
                        pass

            watch_fds = [master_fd]
            if stdin_open:
                watch_fds.append(stdin_fd)

            ready, _, _ = select.select(watch_fds, [], [], 0.2)
            if master_fd in ready:
                try:
                    data = os.read(master_fd, 4096)
                except OSError:
                    data = b""
                if not data:
                    break
                sys.stdout.buffer.write(data)
                sys.stdout.buffer.flush()

            if stdin_open and stdin_fd in ready:
                try:
                    user_in = os.read(stdin_fd, 1024)
                except OSError:
                    user_in = b""
                if not user_in:
                    stdin_open = False
                else:
                    os.write(master_fd, user_in)

            waited_pid, status = os.waitpid(pid, os.WNOHANG)
            if waited_pid == pid:
                # Drain any remaining PTY output
                while True:
                    r, _, _ = select.select([master_fd], [], [], 0.05)
                    if not r:
                        break
                    try:
                        tail = os.read(master_fd, 4096)
                    except OSError:
                        break
                    if not tail:
                        break
                    sys.stdout.buffer.write(tail)
                    sys.stdout.buffer.flush()
                os.close(master_fd)
                return os.waitstatus_to_exitcode(status)
    finally:
        try:
            os.close(master_fd)
        except OSError:
            pass

    _, status = os.waitpid(pid, 0)
    return os.waitstatus_to_exitcode(status)


if __name__ == "__main__":
    raise SystemExit(main())
