function agy-profile --description "Manage agy Google account profiles in keyring (save, use, status, help)"
    set -l cmd $argv[1]
    set -l svc (set -q AGY_KEYRING_SERVICE; and echo $AGY_KEYRING_SERVICE; or echo "gemini")
    set -l usr (set -q AGY_KEYRING_USER; and echo $AGY_KEYRING_USER; or echo "antigravity")
    set -l state_file ~/.gemini/antigravity-cli/.active-profile

    switch "$cmd"
        case save
            set -l profile $argv[2]
            if test -z "$profile"
                echo "Usage: agy-profile save <profile>" >&2
                return 1
            end

            set -l token (secret-tool lookup service "$svc" username "$usr" 2>/dev/null)
            if test $status -ne 0 -o -z "$token"
                echo "No active token found in keyring for service='$svc' username='$usr'." >&2
                return 1
            end

            printf '%s' "$token" | secret-tool store --label="agy-profile-$profile" service agy-profile username "$profile"
            or return 1

            mkdir -p (dirname "$state_file")
            printf '%s\n' "$profile" > "$state_file"
            echo "Saved active token to profile '$profile'."

        case use
            set -l target $argv[2]
            if test -z "$target"
                echo "Usage: agy-profile use <profile> [agy args...]" >&2
                return 1
            end
            set -l agy_args $argv[3..-1]

            set -l current ""
            if test -f "$state_file"
                set current (string trim < "$state_file")
            end

            if test -n "$current" -a "$current" != "$target"
                agy-profile save "$current" >/dev/null 2>&1
            end

            set -l token (secret-tool lookup service agy-profile username "$target" 2>/dev/null)
            if test $status -eq 0 -a -n "$token"
                printf '%s' "$token" | secret-tool store --label="$usr" service "$svc" username "$usr"
                or return 1
                mkdir -p (dirname "$state_file")
                printf '%s\n' "$target" > "$state_file"
                echo "Active account: $target"
            else
                secret-tool clear service "$svc" username "$usr" 2>/dev/null
                mkdir -p (dirname "$state_file")
                printf '%s\n' "$target" > "$state_file"
                echo "Profile '$target' has no saved token; launching agy to sign in..."
            end

            agy $agy_args

        case status
            if test -f "$state_file"
                echo "Active account: "(string trim < "$state_file")
            else
                echo "Active account: (not set)"
            end

        case help -h --help ''
            echo "Usage: agy-profile <command> [args]"
            echo ""
            echo "Commands:"
            echo "  save <profile>             Save the current keyring token to a profile"
            echo "  use <profile> [args...]    Switch to a profile and launch agy"
            echo "  status                     Show the currently active profile"
            echo "  help                       Show this help message"
            echo ""
            echo "Shortcuts:"
            echo "  agy1 [args...]             Same as: agy-profile use 1 [args...]"
            echo "  agy2 [args...]             Same as: agy-profile use 2 [args...]"
            echo ""
            echo "Examples:"
            echo "  agy-profile save 1         Save your currently signed-in account as profile 1"
            echo "  agy2                       Switch to profile 2 (or sign in on first use)"
            echo "  agy1 -c                    Switch back to profile 1 and continue last chat"
            echo "  agy-profile status         Check which profile is currently active"
            echo ""
            echo "Optional env vars:"
            echo "  AGY_KEYRING_SERVICE        Keyring service name (default: gemini)"
            echo "  AGY_KEYRING_USER           Keyring username (default: antigravity)"

        case '*'
            echo "Unknown command: '$cmd'. Run 'agy-profile help' for usage." >&2
            return 1
    end
end
