#!/bin/bash
set -e

# Phase 1 (root): the container starts as root, because the image has no sudo.
# Fix what needs privileges, then re-run this script as $USER (phase 2).
if [ "$(id -u)" -eq 0 ]; then
    # Docker socket access (optional: projects without the socket skip this).
    if [ -S /var/run/docker.sock ]; then
        DOCKER_GID=$(stat -c '%g' /var/run/docker.sock)

        # The socket's GID may already belong to another group (e.g. the user's own group, or
        # "root" when GID is 0, as with Docker Desktop). Adding the user to that group is
        # acceptable: access to the socket is root-equivalent on the host anyway.
        SOCK_GROUP=$(getent group "${DOCKER_GID}" | cut -d: -f1 || true)
        if [ -n "${SOCK_GROUP}" ]; then
            usermod -aG "${SOCK_GROUP}" "$USER"
        else
            if ! getent group docker >/dev/null; then
                groupadd -g "${DOCKER_GID}" docker
            else
                groupmod -g "${DOCKER_GID}" docker
            fi
            usermod -aG docker "$USER"
        fi
    fi

    # uncomment if you have node modules in a volume that is owned by root
    # chown "$USER:$USER" "/home/$USER/develop/node_modules"

    # Drop privileges. --init-groups re-reads /etc/group, so the new group applies.
    exec setpriv --reuid="$(id -u "$USER")" --regid="$(id -g "$USER")" --init-groups \
        env HOME="/home/$USER" /usr/local/bin/docker-entrypoint.sh "$@"
fi

# Phase 2 (unprivileged user)
# Add anything that needs to run as the unprivileged user here. The container is now running as $USER.

exec "$@"
