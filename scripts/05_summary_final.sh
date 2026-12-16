#!/usr/bin/env bash
# Script livre. Resume cada sequência FASTA numa linha.
# Com -e o script para se um comando falhar fora de um teste. -u deteta variáveis por definir.
# pipefail permite detetar erros nos comandos ligados por um pipe.
set -euo pipefail

# Entro na pasta definida em PROJECT_ROOT. Se estiver vazia ou não existir, uso a pasta do projeto na minha home.
cd "${PROJECT_ROOT:-$HOME/Project_ibbc_David_Rodrigues}" || { echo "Corre primeiro bash 01_folders.sh"; exit 1; }
# Indico a montagem a resumir, por exemplo montagem1.
if [[ -z "${1:-}" ]]; then
    echo "Indica o nome da montagem que queres resumir."
    echo "Exemplo: bash 05_summary_final.sh montagem1"
    exit 1
fi
RUN=$1
# O nome tem de começar por uma letra ou um número. Depois também aceita _ e -.
# Por exemplo, base e teste_2 são válidos. Um nome com espaços ou / faz o script parar.
[[ "$RUN" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || { echo "Nome inválido"; exit 1; }

# tee mostra as mensagens no terminal e guarda uma cópia no log.
# A data, a hora e o número do processo ($$) distinguem cada execução. 2>&1 inclui os erros.
exec > >(tee "logs/05_${RUN}_$(date +%Y%m%d_%H%M%S)_$$.log") 2>&1
# Com nullglob, se nenhum ficheiro corresponder ao padrão com *, a lista fica vazia.
shopt -s nullglob
# Guardo numa lista as pastas de amostras que começam por mtDNA_.
DIRS=("getorganelle_results/$RUN"/mtDNA_*/)
# Se a lista estiver vazia, não há amostras para resumir.
[[ ${#DIRS[@]} -gt 0 ]] || { echo "Não encontrei amostras na montagem $RUN. Confirma o nome usado no 03."; exit 1; }

# Cada montagem tem a sua tabela. Por exemplo, montagem1.tsv.
OUT="summary_final/$RUN.tsv"
# Escrevo primeiro num ficheiro temporário para preservar a tabela anterior se ocorrer um erro.
TMP=$(mktemp "summary_final/.resumo.XXXXXX")
# Ao sair do script, removo o temporário se ainda existir.
trap 'rm -f "$TMP"' EXIT
# O cabeçalho tem quatro colunas. \t separa as colunas e \n muda de linha.
printf 'sample\tfasta\tsequence\tlength_bp\n' > "$TMP"

# Percorro as pastas uma a uma.
for DIR in "${DIRS[@]}"; do
    # basename deixa o nome da pasta e # retira o início mtDNA_. Fica, por exemplo, SCw13.
    ID=$(basename "$DIR")
    ID=${ID#mtDNA_}
    # Procuro todos os FASTA candidatos da amostra.
    FASTAS=("$DIR"*.path_sequence.fasta)
    # Se não encontrar nenhum, registo a amostra com NA nas restantes colunas.
    if [[ ${#FASTAS[@]} -eq 0 ]]; then
        printf '%s\tNA\tNA\tNA\n' "$ID" >> "$TMP"
    fi

    # Leio cada ficheiro encontrado e paro se algum tiver zero bytes.
    for FASTA in "${FASTAS[@]}"; do
        [[ -s "$FASTA" ]] || { echo "FASTA vazio: $FASTA"; exit 1; }

        # O awk lê o FASTA linha a linha. Com -v passo o nome da amostra e o nome do ficheiro.
        # BEGIN define a tabulação como separador das colunas.
        # Quando uma linha começa por >, escrevo o resultado da sequência anterior, se existir.
        # substr guarda o novo nome sem o >. Reinicio a contagem e next salta o cabeçalho.
        # gsub retira espaços e length conta as letras de cada linha de sequência.
        # END escreve a última sequência, porque já não há outro cabeçalho para fechar a contagem.
        # O sinal >> acrescenta as linhas à tabela temporária sem apagar as anteriores.
        awk -v id="$ID" -v file="$(basename "$FASTA")" '
            BEGIN { OFS="\t" }
            /^>/ { if (name != "") print id, file, name, size
                   name=substr($0,2); size=0; next }
            { gsub(/[[:space:]]/, ""); size+=length($0) }
            END { if (name != "") print id, file, name, size }
        ' "$FASTA" >> "$TMP"
    done
done

# Só substituo a tabela final depois de ler todas as amostras. cat mostra o resultado.
mv "$TMP" "$OUT"
cat "$OUT"
