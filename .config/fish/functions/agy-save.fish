function agy-save --description "Save current agy keyring token under a profile name"
    set -l profile $argv[1]
    if test -z "$profile"
        echo "Uso: agy-save <perfil>" >&2
        return 1
    end

    set -l svc (set -q AGY_KEYRING_SERVICE; and echo $AGY_KEYRING_SERVICE; or echo "gemini")
    set -l usr (set -q AGY_KEYRING_USER; and echo $AGY_KEYRING_USER; or echo "antigravity")

    set -l token (secret-tool lookup service "$svc" username "$usr" 2>/dev/null)
    if test $status -ne 0 -o -z "$token"
        echo "Nenhum token ativo encontrado no keyring para service='$svc' username='$usr'." >&2
        echo "Rode 'show-keyring' para conferir o item do agy e ajuste AGY_KEYRING_SERVICE / AGY_KEYRING_USER se necessário." >&2
        return 1
    end

    printf '%s' "$token" | secret-tool store --label="agy-profile-$profile" service agy-profile username "$profile"
    or return 1

    set -l state_dir ~/.gemini/antigravity-cli
    mkdir -p "$state_dir"
    printf '%s\n' "$profile" > "$state_dir/.active-profile"
    echo "Token salvo no perfil '$profile'."
end
