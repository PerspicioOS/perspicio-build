# Funções comuns dos scripts do Perspicio Build
# shellcheck shell=bash

say() { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mAviso:\033[0m %s\n' "$*" >&2; }
die() { printf '\033[1;31mErro:\033[0m %s\n' "$*" >&2; exit 1; }
need_root() { [ "$(id -u)" -eq 0 ] || die "é preciso ser root (use sudo)."; }

# Impressão digital da chave principal de um chaveiro, sem usar o chaveiro da pessoa
key_fpr() {
    local home
    home=$(mktemp -d)
    gpg --homedir "$home" --batch --quiet --with-colons --show-keys "$1" 2>/dev/null | awk -F: '$1 == "fpr" { print $10; exit }'
    rm -rf -- "${home:?}"
}

# Confere uma chave pública: impressão digital esperada e nenhuma parte privada
check_key() {
    local file=$1 want=$2 home
    [ -f "$file" ] || die "chave não encontrada: $file"
    [ "$(key_fpr "$file")" = "$want" ] || die "a impressão digital de $file não confere com a esperada ($want)."
    home=$(mktemp -d)
    if gpg --homedir "$home" --batch --quiet --with-colons --show-keys "$file" 2>/dev/null | grep -qE '^(sec|ssb)'; then
        rm -rf -- "${home:?}"
        die "$file contém uma chave PRIVADA. Remova-a do projeto."
    fi
    rm -rf -- "${home:?}"
}

# Pastas de trabalho são criadas com este marcador; clean.sh só apaga o que o tiver
MARKER=.perspicio-build-work
make_workdir() { mkdir -p "$1"; : > "$1/$MARKER"; }

# Pontos de montagem ativos dentro de uma pasta, do mais fundo para o mais raso
mounts_under() { awk -v d="$1/" 'index($5 "/", d) == 1 { print $5 }' /proc/self/mountinfo | sort -r; }
