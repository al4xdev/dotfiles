function agy-profile --description "Manage agy Google account profiles in keyring (save, use, status, help)"
    set -l cmd $argv[1]
    set -l svc (set -q AGY_KEYRING_SERVICE; and echo $AGY_KEYRING_SERVICE; or echo "gemini")
    set -l default_usr (set -q AGY_KEYRING_USER; and echo $AGY_KEYRING_USER; or echo "antigravity-unified")
    set -l candidate_usrs $default_usr
    if not set -q AGY_KEYRING_USER
        set candidate_usrs antigravity-unified antigravity
    end
    set -l state_dir ~/.gemini/antigravity-cli
    set -l state_file "$state_dir/.active-profile"

    switch "$cmd"
        case save
            set -l profile $argv[2]
            if test -z "$profile"
                echo "Usage: agy-profile save <profile>" >&2
                return 1
            end

            set -l token ""
            set -l found_usr ""
            for u in $candidate_usrs
                set token (secret-tool lookup service "$svc" username "$u" 2>/dev/null)
                if test $status -eq 0 -a -n "$token"
                    set found_usr "$u"
                    break
                end
            end

            if test -z "$found_usr"
                echo "No active token found in keyring for service='$svc' (tried: "(string join ", " $candidate_usrs)")." >&2
                return 1
            end

            printf '%s' "$token" | secret-tool store --label="agy-profile-$profile" service agy-profile username "$profile"
            or return 1

            mkdir -p "$state_dir"
            printf '%s\n' "$found_usr" > "$state_dir/.profile-$profile.key"
            printf '%s\n' "$profile" > "$state_file"
            echo "Saved active token ($found_usr) to profile '$profile'."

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

            for u in $candidate_usrs
                secret-tool clear service "$svc" username "$u" 2>/dev/null
            end

            set -l token (secret-tool lookup service agy-profile username "$target" 2>/dev/null)
            if test $status -eq 0 -a -n "$token"
                set -l target_usr "$default_usr"
                set -l key_file "$state_dir/.profile-$target.key"
                if not set -q AGY_KEYRING_USER; and test -f "$key_file"
                    set -l saved_usr (string trim < "$key_file")
                    if test -n "$saved_usr"
                        set target_usr "$saved_usr"
                    end
                end

                printf '%s' "$token" | secret-tool store --label="$target_usr" service "$svc" username "$target_usr"
                or return 1
                mkdir -p "$state_dir"
                printf '%s\n' "$target" > "$state_file"
                echo "Active account: $target ($target_usr)"
            else
                mkdir -p "$state_dir"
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
            echo "  AGY_KEYRING_USER           Force a single keyring username (default: auto antigravity-unified/antigravity)"

        case '*'
            echo "Unknown command: '$cmd'. Run 'agy-profile help' for usage." >&2
            return 1
    end
end
