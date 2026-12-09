ARG SOURCE_DATE_EPOCH=1785542400

FROM ubuntu:24.04@sha256:561618e2c15bf2397621dd04f96926663a3b5616c189cf7e38db7e82f5c538ea AS archive-base

FROM archive-base AS archive-index

# Fetch and authenticate the official Ubuntu 24.04 indexes once for both stages.
RUN apt-get -o Acquire::Retries=3 -o Acquire::http::Timeout=20 \
        -o Acquire::https::Timeout=20 -o APT::Update::Error-Mode=any update

FROM archive-base AS pam-builder

RUN --mount=from=archive-index,source=/var/lib/apt/lists,target=/var/lib/apt/lists,rw \
    DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=3 \
        -o Acquire::http::Timeout=20 -o Acquire::https::Timeout=20 \
        install --yes --no-install-recommends \
        gcc \
        libc6-dev \
        libpam0g-dev

COPY pam_ianvs_otp.c /src/pam_ianvs_otp.c

RUN gcc -std=c17 -Wall -Wextra -Werror -fPIC -shared \
        -Wl,-z,relro,-z,now \
        -o /pam_ianvs_otp.so /src/pam_ianvs_otp.c -lpam

FROM archive-base

ARG SOURCE_DATE_EPOCH

RUN --mount=from=archive-index,source=/var/lib/apt/lists,target=/var/lib/apt/lists,rw \
    DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::Retries=3 \
        -o Acquire::http::Timeout=20 -o Acquire::https::Timeout=20 \
        install --yes --no-install-recommends \
        ca-certificates \
        openssh-server \
        socat \
        xauth \
    && rm -f /etc/ssh/ssh_host_* /var/cache/ldconfig/aux-cache /var/log/dpkg.log /var/log/apt/* \
    && mkdir -p /run/sshd /fixture \
    && find /etc /run /usr /var \
        ! -path /etc/hosts \
        ! -path /etc/hostname \
        ! -path /etc/resolv.conf \
        -newermt "@${SOURCE_DATE_EPOCH}" \
        -exec touch -h -d "@${SOURCE_DATE_EPOCH}" {} +

COPY --chmod=0755 entrypoint.sh /usr/local/bin/ianvs-ssh-e2e-entrypoint
COPY --from=pam-builder /pam_ianvs_otp.so /usr/lib/security/pam_ianvs_otp.so

EXPOSE 22

ENTRYPOINT ["/usr/local/bin/ianvs-ssh-e2e-entrypoint"]
