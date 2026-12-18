function dsh-sync-vertex --description "Copia o plugin Vertex (repo corporativo) para o runtime do dsh"
    # Mesma lógica do .scripts/sync-plugins.sh do repo de origem, mas para o runtime global:
    # copiar, não linkar, porque o Node resolve imports pelo caminho real e só dentro
    # do node_modules os irmãos (@deepseek-ai/dsh-llm, dsh-plugin-lib) são achados.
    # A origem (repo corporativo) fica numa variável universal desta máquina, fora do
    # dotfiles: set -U dsh_vertex_src <repo>/plugins. Sem ela, não há o que sincronizar.
    if not set -q dsh_vertex_src
        contains -- --if-missing $argv; and return 0
        echo "dsh-sync-vertex: defina antes: set -U dsh_vertex_src <repo>/plugins" >&2
        return 1
    end
    set -l src $dsh_vertex_src
    set -l data_home "$HOME/.local/share"
    if set -q XDG_DATA_HOME; and test -n "$XDG_DATA_HOME"
        set data_home "$XDG_DATA_HOME"
    end
    set -l nm "$data_home/dsh-cli/node_modules"

    if contains -- --if-missing $argv
        test -d "$nm/dsh-plugin-llm-vertex"; and test -d "$nm/dsh-plugin-lib"; and return 0
        # Máquina sem o repo de origem (o lab): nada a fazer, em silêncio.
        test -d "$src/llm-vertex"; or return 0
    end
    if not test -d "$src/llm-vertex"; or not test -d "$nm"
        echo "dsh-sync-vertex: origem '$src' ou runtime '$nm' ausente" >&2
        return 1
    end
    for pkg in lib llm-vertex
        set -l name (jq -r .name "$src/$pkg/package.json"); or return 1
        set -l dest "$nm/$name"
        rm -rf "$dest"; and mkdir -p "$dest"; or return 1
        cp "$src/$pkg/package.json" "$src/$pkg"/*.js "$dest/"; or return 1
    end
    echo "dsh-sync-vertex: plugin Vertex copiado para $nm" >&2
end
