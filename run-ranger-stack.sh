#!/bin/bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" >/dev/null && pwd)"
compose_file="${script_dir}/ranger/docker-compose.yml"

docker_compose_cmd=""
if command -v docker >/dev/null 2>&1 && command -v docker compose >/dev/null 2>&1; then
  docker_compose_cmd="docker compose"
elif command -v docker-compose >/dev/null 2>&1; then
  docker_compose_cmd="docker-compose"
else
  echo "[ERROR] docker compose not found. Install Docker Compose first."
  exit 1
fi

action="${1:-start}"
shift || true

case "${action}" in
  start)
    ${docker_compose_cmd} -f "${compose_file}" up -d "$@"
    echo "[INFO] Stack started. Use '${0} logs' to follow logs."
    ;;
  stop)
    ${docker_compose_cmd} -f "${compose_file}" down "$@"
    echo "[INFO] Stack stopped."
    ;;
  restart)
    ${docker_compose_cmd} -f "${compose_file}" down "$@"
    ${docker_compose_cmd} -f "${compose_file}" up -d "$@"
    ;;
  status)
    ${docker_compose_cmd} -f "${compose_file}" ps -a
    ;;
  logs)
    ${docker_compose_cmd} -f "${compose_file}" logs -f "$@"
    ;;
  *)
    echo "Usage: $0 {start|stop|restart|status|logs} [compose-args...]"
    exit 1
    ;;
esac
