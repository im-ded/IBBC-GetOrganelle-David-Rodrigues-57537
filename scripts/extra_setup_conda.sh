#!/usr/bin/env bash
# Preparacao opcional para Linux. Correr apenas se for preciso preparar o computador.
set -euo pipefail

ROOT="${PROJECT_ROOT:-$HOME/Project_ibbc_David_Rodrigues}"
mkdir -p "$ROOT/logs"
exec > >(tee "$ROOT/logs/setup_$(date +%Y%m%d_%H%M%S)_$$.log") 2>&1

# Procura uma instalacao existente antes de descarregar o Miniconda.
if ! command -v conda >/dev/null; then
    for DIR in "$HOME/miniconda3" "$HOME/anaconda3" "$HOME/miniforge3"; do
        if [[ -x "$DIR/bin/conda" ]]; then
            export PATH="$DIR/bin:$PATH"
            break
        fi
    done
fi

# O instalador e para Linux x86_64. Nunca substitui uma pasta existente.
if ! command -v conda >/dev/null; then
    [[ "$(uname -sm)" == "Linux x86_64" ]] || { echo "Instalar Conda para este sistema"; exit 1; }
    [[ ! -e "$HOME/miniconda3" ]] || { echo "Verificar a pasta miniconda3"; exit 1; }
    echo "Vou instalar o Miniconda em $HOME/miniconda3"
    INSTALLER=$(mktemp)
    trap 'rm -f "$INSTALLER"' EXIT
    wget -O "$INSTALLER" https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh
    bash "$INSTALLER" -b -p "$HOME/miniconda3"
    export PATH="$HOME/miniconda3/bin:$PATH"
fi
conda --version

# A primeira coluna da lista contem os nomes dos ambientes.
ENVS=$(conda env list | awk '{print $1}')
if grep -Fxq tools_qc <<< "$ENVS"; then
    echo "tools_qc ja existe"
else
    conda create -y -n tools_qc --override-channels -c conda-forge -c bioconda fastqc fastp
fi

# Para a montagem uso o mesmo nome de ambiente que no Thor.
if grep -Fxq organelle <<< "$ENVS"; then
    echo "organelle ja existe"
else
    conda create -y -n organelle --override-channels -c conda-forge -c bioconda getorganelle spades bowtie2 blast
fi

# Confirma que os programas respondem mesmo se os ambientes ja existiam.
conda run -n tools_qc fastqc --version
conda run -n tools_qc fastp --version
conda run -n organelle get_organelle_from_reads.py --version
conda run -n organelle spades.py --version
echo "Verificar tambem a base animal_mt e o FASTA da sardinha antes do 03"
