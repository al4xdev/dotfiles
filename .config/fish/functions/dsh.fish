function dsh --description "DSH TUI com descoberta opcional do modelo local"
    set -l data_home "$HOME/.local/share"
    if set -q XDG_DATA_HOME; and test -n "$XDG_DATA_HOME"
        set data_home "$XDG_DATA_HOME"
    end
    set -l cli_dir "$data_home/dsh-cli"
    # bin/node links to the Node the runtime was built on (node-pty is compiled for it),
    # so an nvm default change cannot move the TUI to another Node.
    set -lx PATH "$cli_dir/bin" "$cli_dir/node_modules/.bin" $PATH
    set -lx STRATA_API_KEY local
    set -lx NODE_ENV production
    set -lx DSH_TUI_LANG en

    # A reinstalação do runtime apaga plugins copiados à mão (o Vertex);
    # recopia antes de abrir. Sem a origem (no lab), não faz nada.
    functions -q dsh-sync-vertex; and dsh-sync-vertex --if-missing

    # Onde estão os modelos locais, por máquina (universal, fish_variables fica fora do dotfiles):
    #   set -U dsh_local lab    servidor no PC do lab ($dsh_lab_url, padrão 192.168.0.100:8080)
    #   set -U dsh_local local  servidor nesta máquina (127.0.0.1:8080, o próprio PC do lab)
    #   set -U dsh_local fora   sem modelos locais: nem descoberta nem provider strata-local
    #   set -U dsh_local auto   (padrão) testa local, depois lab; nenhum no ar = fora
    # DSH_LOCAL_URL exportado à mão tem precedência sobre tudo isso.
    set -l lab_url http://192.168.0.100:8080/v1
    set -q dsh_lab_url; and set lab_url $dsh_lab_url
    set -l local_url http://127.0.0.1:8080/v1
    set -l site auto
    set -q dsh_local; and set site $dsh_local

    if not set -q DSH_LOCAL_URL
        switch $site
            case lab
                set -fx DSH_LOCAL_URL $lab_url
            case local
                set -fx DSH_LOCAL_URL $local_url
            case fora
            case auto
                # Teste curto (o launcher espera 5 s por servidor); 1 s basta na LAN.
                for url in $local_url $lab_url
                    if curl -fsS -m 1 -o /dev/null "$url/models" 2>/dev/null
                        set -fx DSH_LOCAL_URL $url
                        break
                    end
                end
                set -q DSH_LOCAL_URL; or set site fora
            case '*'
                echo "dsh: dsh_local='$site' inválido (lab|local|fora|auto)" >&2
                return 2
        end
    end

    if test "$site" = fora; and not set -q DSH_LOCAL_URL; and not set -q DSH_DEFAULT_MODEL
        # Sem o launcher o strata-local nem é registrado: os modelos locais somem da TUI.
        # Com DSH_DEFAULT_MODEL o launcher ainda é preciso para fixar o modelo.
        command dsh --profile dsh-tui $argv
        return $status
    end
    command node "$cli_dir/local-model-launch.mjs" $argv
end
