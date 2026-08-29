#!/usr/bin/env bash
# Build aero-com into output/<kernel>-<arch>/
#   darwin-arm64, darwin-x86_64, linux-aarch64, linux-x86_64
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT}"

PRODUCT="aero-com"
CONFIG="${AEROCOM_CONFIG:-release}"
OUTPUT_ROOT="${ROOT}/output"

usage() {
    cat <<EOF
Usage: $(basename "$0") [targets...]

Targets (kernel-arch):
  darwin-arm64     macOS Apple Silicon
  darwin-x86_64    macOS Intel
  linux-aarch64    Linux ARM64
  linux-x86_64     Linux x86_64
  host             this machine only (default)
  all              every target this host can produce

Env:
  AEROCOM_CONFIG   debug|release (default: release)
  SWIFT_LINUX_IMAGE  Docker image for Linux builds
                     (default: swift:6.2)
EOF
}

kernel_from_uname() {
    local os
    os="$(uname -s | tr '[:upper:]' '[:lower:]')"
    case "${os}" in
        darwin|linux) echo "${os}" ;;
        *) echo "${os}" ;;
    esac
}

arch_from_uname() {
    local kernel="$1"
    local machine
    machine="$(uname -m)"
    case "${kernel}" in
        darwin)
            case "${machine}" in
                arm64|aarch64) echo "arm64" ;;
                x86_64|amd64) echo "x86_64" ;;
                *) echo "${machine}" ;;
            esac
            ;;
        linux)
            case "${machine}" in
                aarch64|arm64) echo "aarch64" ;;
                x86_64|amd64) echo "x86_64" ;;
                *) echo "${machine}" ;;
            esac
            ;;
        *)
            echo "${machine}"
            ;;
    esac
}

host_target() {
    local kernel
    kernel="$(kernel_from_uname)"
    echo "${kernel}-$(arch_from_uname "${kernel}")"
}

normalize_target() {
    local raw="$1"
    case "${raw}" in
        host) host_target ;;
        darwin-arm64|darwin-aarch64|macos-arm64) echo "darwin-arm64" ;;
        darwin-x86_64|darwin-amd64|macos-x86_64) echo "darwin-x86_64" ;;
        linux-aarch64|linux-arm64) echo "linux-aarch64" ;;
        linux-x86_64|linux-amd64) echo "linux-x86_64" ;;
        *)
            echo "unsupported target: ${raw}" >&2
            exit 2
            ;;
    esac
}

swift_arch_for_darwin() {
    case "$1" in
        darwin-arm64) echo "arm64" ;;
        darwin-x86_64) echo "x86_64" ;;
        *) echo "" ;;
    esac
}

linux_docker_platform() {
    case "$1" in
        linux-aarch64) echo "linux/arm64" ;;
        linux-x86_64) echo "linux/amd64" ;;
        *) echo "" ;;
    esac
}

copy_binary() {
    local src="$1"
    local dest_dir="$2"
    mkdir -p "${dest_dir}"
    install -m 755 "${src}" "${dest_dir}/${PRODUCT}"
    if command -v strip >/dev/null 2>&1; then
        strip -x "${dest_dir}/${PRODUCT}" 2>/dev/null || strip "${dest_dir}/${PRODUCT}" 2>/dev/null || true
    fi
    if command -v file >/dev/null 2>&1; then
        file "${dest_dir}/${PRODUCT}"
    fi
    echo "-> ${dest_dir}/${PRODUCT}"
}

build_darwin() {
    local target="$1"
    local arch
    arch="$(swift_arch_for_darwin "${target}")"
    echo "==> ${target}  (swift --arch ${arch})"
    swift build -c "${CONFIG}" --product "${PRODUCT}" --arch "${arch}"
    local bin_dir
    bin_dir="$(swift build -c "${CONFIG}" --product "${PRODUCT}" --arch "${arch}" --show-bin-path)"
    copy_binary "${bin_dir}/${PRODUCT}" "${OUTPUT_ROOT}/${target}"
}

docker_ready() {
    command -v docker >/dev/null 2>&1 && docker info >/dev/null 2>&1
}

try_start_docker() {
    docker_ready && return 0
    if command -v orb >/dev/null 2>&1; then
        echo "starting OrbStack..."
        orb start >/dev/null 2>&1 || true
        local i
        for i in 1 2 3 4 5 6 7 8 9 10; do
            if docker_ready; then
                return 0
            fi
            sleep 1
        done
    fi
    if [[ "$(uname -s)" == "Darwin" ]]; then
        open -a OrbStack >/dev/null 2>&1 || open -a Docker >/dev/null 2>&1 || true
        local i
        for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15; do
            if docker_ready; then
                return 0
            fi
            sleep 1
        done
    fi
    docker_ready
}

build_linux() {
    local target="$1"
    local platform
    platform="$(linux_docker_platform "${target}")"
    local image="${SWIFT_LINUX_IMAGE:-swift:6.2}"

    if ! try_start_docker; then
        echo "linux builds need Docker (OrbStack / Docker Desktop) with a running daemon." >&2
        echo "start it, then re-run: $0 ${target}" >&2
        return 1
    fi

    echo "==> ${target}  (docker ${platform} ${image})"
    docker run --rm \
        --platform "${platform}" \
        -v "${ROOT}:/src" \
        -w /src \
        "${image}" \
        swift build -c "${CONFIG}" --product "${PRODUCT}" --static-swift-stdlib

    local bin_dir
    bin_dir="$(docker run --rm \
        --platform "${platform}" \
        -v "${ROOT}:/src" \
        -w /src \
        "${image}" \
        swift build -c "${CONFIG}" --product "${PRODUCT}" --show-bin-path)"
    copy_binary "${ROOT}/${bin_dir#/src/}/${PRODUCT}" "${OUTPUT_ROOT}/${target}"
    docker run --rm \
        --platform "${platform}" \
        -v "${OUTPUT_ROOT}/${target}:/out" \
        "${image}" \
        strip "/out/${PRODUCT}"
    if command -v file >/dev/null 2>&1; then
        file "${OUTPUT_ROOT}/${target}/${PRODUCT}"
    fi
}

can_build() {
    local target="$1"
    local host
    host="$(host_target)"
    case "${target}" in
        darwin-*)
            [[ "$(kernel_from_uname)" == "darwin" ]]
            ;;
        linux-*)
            if [[ "${host}" == "${target}" ]]; then
                return 0
            fi
            try_start_docker
            ;;
        *)
            return 1
            ;;
    esac
}

build_one() {
    local target="$1"
    case "${target}" in
        darwin-*)
            if [[ "$(kernel_from_uname)" != "darwin" ]]; then
                echo "skip ${target}: not on macOS" >&2
                return 1
            fi
            build_darwin "${target}"
            ;;
        linux-*)
            if [[ "$(host_target)" == "${target}" ]]; then
                echo "==> ${target}  (native swift)"
                swift build -c "${CONFIG}" --product "${PRODUCT}"
                local bin_dir
                bin_dir="$(swift build -c "${CONFIG}" --product "${PRODUCT}" --show-bin-path)"
                copy_binary "${bin_dir}/${PRODUCT}" "${OUTPUT_ROOT}/${target}"
            else
                build_linux "${target}"
            fi
            ;;
    esac
}

TARGETS=()
if [[ $# -eq 0 ]]; then
    TARGETS+=("$(host_target)")
else
    for arg in "$@"; do
        case "${arg}" in
            -h|--help)
                usage
                exit 0
                ;;
            all)
                if [[ "$(kernel_from_uname)" == "darwin" ]]; then
                    TARGETS+=("darwin-arm64" "darwin-x86_64" "linux-aarch64" "linux-x86_64")
                else
                    TARGETS+=("$(host_target)")
                fi
                ;;
            *)
                TARGETS+=("$(normalize_target "${arg}")")
                ;;
        esac
    done
fi

# Deduplicate while keeping order.
UNIQUE=()
for t in "${TARGETS[@]}"; do
    skip=0
    for u in "${UNIQUE[@]+"${UNIQUE[@]}"}"; do
        if [[ "${u}" == "${t}" ]]; then
            skip=1
            break
        fi
    done
    if [[ "${skip}" -eq 0 ]]; then
        UNIQUE+=("${t}")
    fi
done

mkdir -p "${OUTPUT_ROOT}"
FAILED=()
for target in "${UNIQUE[@]}"; do
    if ! build_one "${target}"; then
        FAILED+=("${target}")
    fi
done

echo
echo "output/"
if command -v find >/dev/null 2>&1; then
    find "${OUTPUT_ROOT}" -type f -name "${PRODUCT}" -print | sort
fi

if [[ ${#FAILED[@]} -gt 0 ]]; then
    echo "failed: ${FAILED[*]}" >&2
    exit 1
fi
