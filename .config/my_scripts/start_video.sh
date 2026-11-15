#!/bin/bash
# ComfyUI e seus nodes gravam arquivos com caminho relativo; sempre rodar da raiz do ComfyUI
# para nada cair na pasta de onde o gen foi chamado ($HOME, repos...).
cd "$HOME/comfyui" || exit 1
source $HOME/comfyui/.venv/bin/activate
export PYTHONUNBUFFERED=1


export PYTORCH_CUDA_ALLOC_CONF="expandable_segments:True"
	# --gpu-only \
	# --cuda-malloc
    # --highvram \

python $HOME/comfyui/main.py \
    --listen 0.0.0.0 \
    --port 8001 \
    --use-sage-attention \
    --disable-xformers \
	--cuda-malloc
