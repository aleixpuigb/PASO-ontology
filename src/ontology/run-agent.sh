#!/bin/sh
# Non-interactive wrapper around the ODK docker container, for AI agents / CI.
#
# `run.sh` runs `docker run -ti`, which fails outside a real terminal with
# "cannot attach stdin to a TTY-enabled container". Agents and scripts have no
# TTY, so they use this script instead. Same contract as run.sh:
#
#   sh run-agent.sh make normalize_src
#   sh run-agent.sh robot --version
#
# Run it from src/ontology. The whole repo is mounted at /work.
#
# Environment overrides:
#   ODK_IMAGE      docker image name          (default: obolibrary/odkfull)
#   ODK_TAG        image tag                  (default: v1.6.1, matches .github/workflows/qc.yml)
#   ODK_JAVA_OPTS  JVM options for ROBOT      (default: -Xmx8G, matches PASO-odk.yaml)

set -e

ODK_IMAGE=${ODK_IMAGE:-obolibrary/odkfull}
ODK_TAG=${ODK_TAG:-v1.6.1}
ODK_JAVA_OPTS=${ODK_JAVA_OPTS:--Xmx8G}

REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)

case "$REPO_ROOT" in
*\ *)
    echo "${0##*/}: error: repository path must not contain whitespace characters" >&2
    exit 1
    ;;
esac

exec docker run --rm \
    -v "$REPO_ROOT:/work" \
    -w /work/src/ontology \
    -e ROBOT_JAVA_ARGS="$ODK_JAVA_OPTS" \
    -e JAVA_OPTS="$ODK_JAVA_OPTS" \
    -e ODK_USER_ID="$(id -u)" \
    -e ODK_GROUP_ID="$(id -g)" \
    "$ODK_IMAGE:$ODK_TAG" "$@"
