"""Disposable password-auth SSH PTY fixture. Only the fixed probe is supported."""
import asyncio
import os
import secrets
import sys

import asyncssh

PASSWORD = secrets.token_hex(16)
PROBE = b"printf 'TRAIL_%s' PONG"
verified = False


class Fixture(asyncssh.SSHServer):
    def begin_auth(self, username):
        return True

    def password_auth_supported(self):
        return True

    def validate_password(self, username, password):
        ok = username == 'trail-fixture' and password == PASSWORD
        print("Fixture SSH password accepted:", ok, flush=True)
        return ok


async def interact(session):
    global verified
    if not session.term_type:
        session.exit(1)
        return
    print("SSH PTY:", session.term_type, flush=True)
    session.stdout.write(b'TRAIL_READY\r\n$ ')
    data = b''
    while True:
        try:
            chunk = await session.stdin.read(4096)
        except asyncssh.TerminalSizeChanged:
            continue
        if not chunk:
            return
        data = (data + chunk)[-8192:]
        if PROBE + b'\r' in data or PROBE + b'\n' in data:
            child = await asyncio.create_subprocess_exec(
                '/usr/bin/printf', 'TRAIL_%s', 'PONG', stdout=asyncio.subprocess.PIPE)
            response, _ = await child.communicate()
            assert child.returncode == 0 and response == b'TRAIL_PONG'
            session.stdout.write(b'\r\n' + response + b'\r\n$ ')
            data = b''
            verified = True
            print("Fixed printf request received and answered", flush=True)


async def main():
    async with await asyncssh.create_server(
        Fixture, '127.0.0.1', 0, server_host_keys=[asyncssh.generate_private_key('ssh-ed25519')],
        process_factory=interact, encoding=None, line_editor=False
    ) as server:
        child = await asyncio.create_subprocess_exec(
            'flutter', 'test', '-d', sys.argv[1], '--reporter=expanded',
            f'--dart-define=FIXTURE_PORT={server.get_port()}',
            f'--dart-define=FIXTURE_PASSWORD={PASSWORD}',
            'integration_test/ios_local_first_startup_acceptance_test.dart', stdout=asyncio.subprocess.PIPE, limit=1048576)
        async for line in child.stdout:
            print(line.decode(errors='replace').rstrip().replace(PASSWORD,'***'), flush=True)
            if b'CAPTURE_SIM_WELCOME' in line or b'CAPTURE_SIM_TERMINAL' in line:
                filename = 'sim-terminal.png' if b'TERMINAL' in line else 'sim-welcome.png'
                shot = await asyncio.create_subprocess_exec(
                    'xcrun','simctl','io',sys.argv[1],'screenshot',
                    os.path.join(os.environ['TMPDIR'], filename))
                assert await shot.wait() == 0
        result = await child.wait()
        assert result == 0 and verified, (result, verified)


if __name__ == '__main__':
    asyncio.run(main())
