function unsloth --description 'Unsloth CLI/Studio sem deixar cache na pasta de onde foi chamado'
    # O unsloth_zoo grava o código gerado em ./unsloth_compiled_cache (relativo ao cwd)
    # se UNSLOTH_COMPILE_LOCATION não estiver definido; foi assim que essas pastas
    # apareceram em repos como o sc_orq. Apontar para o cache do próprio Studio
    # (mesma instalação, mesma versão) mantém tudo dentro de ~/.unsloth.
    set -l studio_home ~/.unsloth/studio
    set -lx UNSLOTH_COMPILE_LOCATION $studio_home/compiled_cache

    # Sem argumentos, o CLI só reclama de "Missing command": abrir o Studio, que é o uso comum.
    test (count $argv) -eq 0; and set argv studio

    if test "$argv[1]" = studio
        set -l rest $argv[2..-1]
        # 8888 é a porta do h3; sem -p explícito o Studio sobe na 8889
        # (já liberada no firewall, caso use -H 0.0.0.0).
        if not string match -qr -- '^(-p|--port)(=.*)?$' $rest
            set rest -p 8889 $rest
        end
        # O Studio não recebe caminhos na linha de comando e partes dele usam o cwd
        # (sandbox, drafter, data recipes): rodar a partir do diretório dele.
        command env -C $studio_home unsloth studio $rest
    else
        # train/export/inference/chat recebem caminhos relativos: manter o cwd.
        # Saídas de treino (outputs/) continuam onde você rodar, de propósito.
        command unsloth $argv
    end
end
