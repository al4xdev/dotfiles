function agy-use --description "Switch agy Google account profile via keyring and launch agy"
    set -l target $argv[1]
    if test -z "$target"
        echo "Uso: agy-use <perfil> [args do agy...]" >&2
        return 1
    end
    set -l agy_args $argv[2..-1]

    set -l svc (set -q AGY_KEYRING_SERVICE; and echo $AGY_KEYRING_SERVICE; or echo "gemini")
    set -l usr (set -q AGY_KEYRING_USER; and echo $AGY_KEYRING_USER; or echo "antigravity")
    set -l state_file ~/.gemini/antigravity-cli/.active-profile

    set -l current ""
    if test -f "$state_file"
        set current (string trim < "$state_file")
    end

    if test -n "$current" -a "$current" != "$target"
        agy-save "$current" >/dev/null 2>&1
    end

    set -l token (secret-tool lookup service agy-profile username "$target" 2>/dev/null)
    if test $status -eq 0 -a -n "$token"
        printf '%s' "$token" | secret-tool store --label="$usr" service "$svc" username "$usr"
        or return 1
        mkdir -p (dirname "$state_file")
        printf '%s\n' "$target" > "$state_file"
        echo "Conta ativa: $target"
    else
        if test -z "$current"
            echo "Dica: se você já está logado em outra conta, rode 'agy-save 1' antes de trocar." >&2
        end
        secret-tool clear service "$svc" username "$usr" 2>/dev/null
        mkdir -p (dirname "$state_file")
        printf '%s\n' "$target" > "$state_file"
        echo "Perfil '$target' sem token salvo; abrindo agy para login..."
    end

    agy $agy_args
end
