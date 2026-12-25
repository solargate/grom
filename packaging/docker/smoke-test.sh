#!/usr/bin/env bash
set -euo pipefail

image=${1:?image tag required}
version=${2:?release version required}
build_context=${3:?build context required}

test_dir=$(mktemp -d)
container_id=
volume=

cleanup() {
  local status=$?
  if [[ -n "$container_id" ]]; then
    if (( status != 0 )); then
      docker logs "$container_id" >&2 || true
    fi
    docker rm -f "$container_id" >/dev/null || true
  fi
  if [[ -n "$volume" ]]; then
    docker volume rm "$volume" >/dev/null || true
  fi
  rm -rf "$test_dir"
}
trap cleanup EXIT

cat > "$test_dir/config.yaml" <<'YAML'
server:
  name: Grom Docker smoke test
  port: 8080
  tls:
    mode: "off"
federation:
  enabled: false
auth:
  jwt_secret: docker-smoke-test-local-only
storage:
  driver: bbolt
  location: /var/lib/grom/data
  temp_dir: /tmp/grom
YAML
chmod 0644 "$test_dir/config.yaml"

start_container() {
  local platform=$1
  container_id=$(docker run --detach --init --pull=never --platform "$platform" \
    --publish 127.0.0.1::8080 \
    --mount "type=bind,src=$test_dir/config.yaml,dst=/etc/grom/config.yaml,readonly" \
    --mount "type=volume,src=$volume,dst=/var/lib/grom" \
    "$image")
  url="http://$(docker port "$container_id" 8080/tcp)"
}

read_server_info() {
  local attempt info
  for ((attempt = 0; attempt < 30; attempt++)); do
    if info=$(curl --fail --silent --max-time 2 "$url/api/v1/server-info"); then
      printf '%s\n' "$info"
      return
    fi
    sleep 1
  done
  echo "Grom did not respond at $url/api/v1/server-info" >&2
  return 1
}

stop_container() {
  docker stop "$container_id" >/dev/null
  docker rm "$container_id" >/dev/null
  container_id=
}

check_platform() {
  local arch=$1 expected_machine=$2
  local platform="linux/$arch" machine binary_version server_info vapid_key restored_key html
  echo "Testing $image for $platform"

  machine=$(LC_ALL=C readelf -h "$build_context/$arch/grom" | sed -n 's/^[[:space:]]*Machine:[[:space:]]*//p')
  if [[ "$machine" != "$expected_machine" ]]; then
    echo "Expected $expected_machine for $platform, got $machine" >&2
    return 1
  fi
  binary_version=$(docker run --rm --pull=never --platform "$platform" "$image" --version)
  if [[ "$binary_version" != "Grom $version" ]]; then
    echo "Expected Grom $version for $platform, got $binary_version" >&2
    return 1
  fi

  volume=$(docker volume create "grom-smoke-${test_dir##*/}-$arch")
  start_container "$platform"
  docker cp "$container_id:/usr/local/bin/grom" "$test_dir/grom"
  if ! cmp -s "$build_context/$arch/grom" "$test_dir/grom"; then
    echo "Container does not contain the release binary for $platform" >&2
    return 1
  fi
  server_info=$(read_server_info)
  vapid_key=$(jq -er 'select(.name == "Grom Docker smoke test") | .vapid_public_key | select(length > 0)' <<< "$server_info")
  html=$(curl --fail --silent --show-error --max-time 5 "$url/")
  if [[ "$html" != *'<title>grom</title>'* ]]; then
    echo "Embedded web UI is missing for $platform" >&2
    return 1
  fi
  stop_container

  start_container "$platform"
  server_info=$(read_server_info)
  restored_key=$(jq -er '.vapid_public_key | select(length > 0)' <<< "$server_info")
  if [[ "$restored_key" != "$vapid_key" ]]; then
    echo "VAPID key changed after recreating the container for $platform" >&2
    return 1
  fi
  stop_container
  docker volume rm "$volume" >/dev/null
  volume=
}

check_platform amd64 'Advanced Micro Devices X86-64'
check_platform arm64 'AArch64'
