#!/usr/bin/env bash
# Preparação opcional em Linux. Se os programas já estiverem disponíveis, posso começar pelo 01.
# Com -e o script para se um comando falhar fora de um teste. -u deteta variáveis por definir.
# pipefail permite detetar erros nos comandos ligados por um pipe.
set -euo pipefail

# Escolho a pasta do projeto e crio a pasta logs para guardar o registo da preparação.
ROOT="${PROJECT_ROOT:-$HOME/Project_ibbc_David_Rodrigues}"
mkdir -p "$ROOT/logs"
# tee mostra as mensagens no terminal e guarda uma cópia no log.
# A data, a hora e o número do processo ($$) distinguem cada execução. 2>&1 inclui os erros.
exec > >(tee "$ROOT/logs/setup_$(date +%Y%m%d_%H%M%S)_$$.log") 2>&1

# command -v procura o Conda no terminal. O ! faz entrar no bloco se a procura falhar.
if ! command -v conda >/dev/null; then
    # Procuro também nas três pastas de instalação mais comuns da minha conta.
    for DIR in "$HOME/miniconda3" "$HOME/anaconda3" "$HOME/miniforge3"; do
        # -x verifica se o ficheiro pode ser executado.
        if [[ -x "$DIR/bin/conda" ]]; then
            # Acrescento a pasta ao PATH deste script e paro a procura com break.
            export PATH="$DIR/bin:$PATH"
            break
        fi
    done
fi

# Se ainda não encontrar o Conda, verifico se posso instalar o Miniconda.
if ! command -v conda >/dev/null; then
    # uname -sm mostra o sistema e a arquitetura. Este instalador é para Linux x86_64.
    [[ "$(uname -sm)" == "Linux x86_64" ]] || { echo "Instalar Conda para este sistema"; exit 1; }
    # Não substituo uma pasta existente. Se miniconda3 já existir, paro para verificar o que lá está.
    [[ ! -e "$HOME/miniconda3" ]] || { echo "Verificar a pasta miniconda3"; exit 1; }
    echo "Vou instalar o Miniconda em $HOME/miniconda3"
    # mktemp cria um ficheiro temporário. trap apaga esse ficheiro ao sair do script.
    # O instalador do Miniconda exige um nome terminado em .sh.
    INSTALLER=$(mktemp --suffix=.sh)
    trap 'rm -f "$INSTALLER"' EXIT
    # wget descarrega o instalador. -O indica onde guardar o ficheiro.
    wget -O "$INSTALLER" https://repo.anaconda.com/miniconda/Miniconda3-latest-Linux-x86_64.sh
    # -b instala sem perguntas e -p indica a pasta de instalação.
    bash "$INSTALLER" -b -p "$HOME/miniconda3"
    # Acrescento a pasta dos programas ao PATH para poder usar o Conda neste script.
    export PATH="$HOME/miniconda3/bin:$PATH"
fi

# Confirmo que o Conda responde e mostro a versão.
conda --version

# Listo os ambientes. O awk guarda a primeira coluna, onde aparecem os nomes.
ENVS=$(conda env list | awk '{print $1}')
# grep -Fxq procura o nome exato numa linha inteira, sem imprimir a lista.
if grep -Fxq tools_qc <<< "$ENVS"; then
    echo "tools_qc ja existe"
else
    # Crio o ambiente de qualidade se faltar. -n dá o nome, -y aceita a instalação e -c indica os canais.
    conda create -y -n tools_qc --override-channels -c conda-forge -c bioconda fastqc fastp
fi

# Faço a mesma verificação para o ambiente de montagem, chamado organelle no Thor.
if grep -Fxq organelle <<< "$ENVS"; then
    echo "organelle ja existe"
else
    # Instalo o GetOrganelle e as ferramentas de que precisa num ambiente separado.
    conda create -y -n organelle --override-channels -c conda-forge -c bioconda getorganelle spades bowtie2 blast
fi

# conda run -n executa um comando no ambiente escolhido. Peço as versões para confirmar que os programas respondem.
conda run -n tools_qc fastqc --version
conda run -n tools_qc fastp --version
conda run -n organelle get_organelle_from_reads.py --version
conda run -n organelle spades.py --version
# O script 03 também precisa da base animal_mt e da seed. Este extra só prepara os programas.
echo "Verificar tambem a base animal_mt e o FASTA da sardinha antes do 03"
