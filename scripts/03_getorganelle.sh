#!/usr/bin/env bash
# Monta o DNA mitocondrial de peixe a partir dos pares limpos.
# Com -e o script para se um comando falhar fora de um teste. -u deteta variáveis por definir.
# pipefail permite detetar erros nos comandos ligados por um pipe.
set -euo pipefail

# Entro na pasta definida em PROJECT_ROOT. Se estiver vazia ou não existir, uso a pasta do projeto na minha home.
cd "${PROJECT_ROOT:-$HOME/Project_ibbc_David_Rodrigues}" || { echo "Corre primeiro bash 01_folders.sh"; exit 1; }
# O primeiro argumento identifica a limpeza já feita (base). O segundo dá um nome à nova montagem (montagem1).
if [[ -z "${1:-}" || -z "${2:-}" ]]; then
    echo "Indica a limpeza já feita e um nome novo para a montagem."
    echo "Exemplo: bash 03_getorganelle.sh base montagem1"
    exit 1
fi
QC=$1
RUN=$2
# O terceiro argumento permite escolher uma amostra. Se ficar vazio, uso todas.
SAMPLE=${3:-}
# A seed é uma sequência de referência que ajuda a encontrar as primeiras leituras mitocondriais.
# Se não indicar outro caminho, uso o FASTA da sardinha.
SEED_DB="${SEED_DB:-$HOME/.GetOrganelle/SeedDatabase/SardinaMH329246.fasta}"
# Por defeito permito 10 rondas de extensão e 6 threads. No Thor usei THREADS=3.
ROUNDS=${ROUNDS:-10}
THREADS=${THREADS:-6}

# Verifico os dois nomes antes de os usar nos caminhos.
for LABEL in "$QC" "$RUN"; do
    # O nome tem de começar por uma letra ou um número. Depois também aceita _ e -.
    # Por exemplo, base e teste_2 são válidos. Um nome com espaços ou / faz o script parar.
    [[ "$LABEL" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || { echo "Nome inválido"; exit 1; }
done

# tee mostra as mensagens no terminal e guarda uma cópia no log.
# A data, a hora e o número do processo ($$) distinguem cada execução. 2>&1 inclui os erros.
exec > >(tee "logs/03_${RUN}_$(date +%Y%m%d_%H%M%S)_$$.log") 2>&1
# CONDA_EXE indica o executável quando o terminal já conhece o Conda.
CONDA_EXE=${CONDA_EXE:-}
# O Bash abre uma sessão nova. Procuro o Conda e carrego o comando de ativação.
for BASE in "${CONDA_EXE%/bin/conda}" "$HOME/miniconda3" "$HOME/miniforge3" "$HOME/anaconda3"; do
    if [[ -n "$BASE" && -f "$BASE/etc/profile.d/conda.sh" ]]; then
        source "$BASE/etc/profile.d/conda.sh"
        break
    fi
done
# Só ativo o ambiente neste script. Também aceito os programas instalados diretamente.
if command -v conda >/dev/null && conda activate organelle; then
    echo "Ambiente ativo: organelle"
elif [[ -d "$HOME/.local/share/ibbc/bin" ]]; then
    export PATH="$HOME/.local/share/ibbc/bin:$PATH"
    echo "Uso os programas locais de IBBC"
fi
for PROGRAMA in get_organelle_from_reads.py spades.py; do
    command -v "$PROGRAMA" >/dev/null || { echo "Falta $PROGRAMA. Verifica o ambiente organelle ou o extra_setup_conda.sh."; exit 1; }
done

# Com -x ficam registados os comandos e os valores usados.
set -x

# Confirmo que a limpeza terminou e que o ficheiro da seed existe e tem conteúdo.
[[ -f "clean_data/$QC/.concluido" ]] || { echo "A limpeza $QC não terminou ou não existe. Confirma o nome usado no 02 e consulta os logs."; exit 1; }
[[ -s "$SEED_DB" ]] || { echo "Falta o FASTA da sardinha em $SEED_DB"; exit 1; }
# Registo as versões dos programas de montagem disponíveis no ambiente organelle.
get_organelle_from_reads.py --version
spades.py --version
# Crio uma pasta nova. Se já existir, mkdir falha para preservar a montagem anterior.
mkdir "getorganelle_results/$RUN" || { echo "Não consegui criar a pasta da montagem. Se já existe, escolhe outro nome."; exit 1; }

# Com nullglob, se nenhum ficheiro corresponder ao padrão com *, a lista fica vazia.
shopt -s nullglob
# Conto as montagens executadas e, em separado, as que ficaram sem FASTA.
COUNT=0
SEM_FASTA=0
# Procuro os R1 limpos da tentativa escolhida.
for R1 in "clean_data/$QC"/*_clean_R1.fastq.gz; do
    # Retiro o caminho e o final _clean_R1.fastq.gz para obter o nome da amostra.
    NAME=$(basename "$R1")
    ID=${NAME%_clean_R1.fastq.gz}

    # Se indiquei uma amostra e o nome é diferente, continue passa à próxima.
    if [[ -n "$SAMPLE" && "$ID" != "$SAMPLE" ]]; then continue; fi
    # Construo o nome do R2 e verifico se ambos os ficheiros existem e têm conteúdo.
    R2="clean_data/$QC/${ID}_clean_R2.fastq.gz"
    [[ -s "$R1" ]] || { echo "R1 limpo vazio: $R1"; exit 1; }
    [[ -s "$R2" ]] || { echo "Falta o R2 limpo de $ID"; exit 1; }
    # -1 e -2 recebem o par de ficheiros limpos. -F animal_mt indica o DNA mitocondrial animal.
    # -s indica a seed e -R limita as rondas de extensão.
    # -k define os comprimentos das sequências curtas (k-mers) usadas na montagem.
    # -t define as threads e -o a pasta onde fica a montagem desta amostra.
    get_organelle_from_reads.py -1 "$R1" -2 "$R2" \
        -F animal_mt -s "$SEED_DB" -R "$ROUNDS" -k 21,45,65,85,105 \
        -t "$THREADS" -o "getorganelle_results/$RUN/mtDNA_$ID"
    # Guardo numa lista os FASTA candidatos. O programa pode terminar sem produzir nenhum.
    FASTAS=("getorganelle_results/$RUN/mtDNA_$ID/"*.path_sequence.fasta)
    # Se a lista tiver zero ficheiros, aviso e conto a amostra para consultar o log depois.
    if [[ ${#FASTAS[@]} -eq 0 ]]; then
        echo "Sem FASTA para $ID. Consulta o get_org.log.txt desta amostra."
        SEM_FASTA=$((SEM_FASTA + 1))
    fi
    # Conto a montagem executada mesmo que não tenha produzido um FASTA.
    COUNT=$((COUNT + 1))
done
# Preciso de pelo menos um par processado. Se faltarem FASTA, termino com um aviso e código de erro.
[[ "$COUNT" -gt 0 ]] || { echo "Nenhum par limpo corresponde ao pedido"; exit 1; }
echo "Montagens executadas: $COUNT. Consulta os FASTA e os logs."
[[ "$SEM_FASTA" -eq 0 ]] || { echo "Amostras sem FASTA: $SEM_FASTA"; exit 1; }
