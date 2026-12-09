ARG SOURCE_DATE_EPOCH=1785542400

FROM ubuntu:24.04@sha256:561618e2c15bf2397621dd04f96926663a3b5616c189cf7e38db7e82f5c538ea

ARG SOURCE_DATE_EPOCH

# Use the official GPG-authenticated Ubuntu 24.04 (noble) archive configured in
# the pinned base image rather than snapshot.ubuntu.com, which frequently stalls
# or returns 502/503 in hosted CI.
RUN apt-get -o Acquire::Retries=3 -o Acquire::http::Timeout=20 \
        -o Acquire::https::Timeout=20 -o APT::Update::Error-Mode=any update \
    && DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=3 \
        -o Acquire::http::Timeout=20 -o Acquire::https::Timeout=20 \
        install --yes --no-install-recommends \
        ca-certificates \
        lrzsz \
        openssh-server \
    && rm -rf /var/lib/apt/lists/* \
    && rm -f /etc/ssh/ssh_host_* /var/cache/ldconfig/aux-cache /var/log/dpkg.log /var/log/apt/* \
    && mkdir -p /run/sshd /root/.ssh \
    && chmod 0700 /root/.ssh \
    && printf '%s\n' 'suite=noble;packages=lrzsz,openssh-server' > /etc/ianvs-zmodem-e2e-fixture \
    && printf '%s\n' \
        'PermitRootLogin prohibit-password' \
        'PasswordAuthentication no' \
        'KbdInteractiveAuthentication no' \
        'PubkeyAuthentication yes' \
        'UsePAM no' \
        > /etc/ssh/sshd_config.d/ianvs-zmodem.conf \
    && find /etc /root /run /usr /var \
        ! -path /etc/hosts \
        ! -path /etc/hostname \
        ! -path /etc/resolv.conf \
        -newermt "@${SOURCE_DATE_EPOCH}" \
        -exec touch -h -d "@${SOURCE_DATE_EPOCH}" {} +

CMD ["/bin/sh", "-c", "ssh-keygen -A >/dev/null 2>&1 && exec /usr/sbin/sshd -D -e"]
