#!/usr/bin/env bash
# Script livre. Resume cada sequência FASTA numa linha.
set -euo pipefail
cd "${PROJECT_ROOT:-$HOME/Project_ibbc_David_Rodrigues}"
RUN=${1:?Indica a tentativa de montagem a resumir}
[[ "$RUN" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || { echo "Nome inválido"; exit 1; }
exec > >(tee "logs/05_${RUN}_$(date +%Y%m%d_%H%M%S)_$$.log") 2>&1
shopt -s nullglob
DIRS=("getorganelle_results/$RUN"/mtDNA_*/)
[[ ${#DIRS[@]} -gt 0 ]] || { echo "Não encontrei pastas de amostras"; exit 1; }
OUT="summary_final/$RUN.tsv"
TMP=$(mktemp "summary_final/.resumo.XXXXXX")
trap 'rm -f "$TMP"' EXIT
printf 'sample\tfasta\tsequence\tlength_bp\n' > "$TMP"
for DIR in "${DIRS[@]}"; do
    ID=$(basename "$DIR")
    ID=${ID#mtDNA_}
    FASTAS=("$DIR"*.path_sequence.fasta)
    if [[ ${#FASTAS[@]} -eq 0 ]]; then
        printf '%s\tNA\tNA\tNA\n' "$ID" >> "$TMP"
    fi
    for FASTA in "${FASTAS[@]}"; do
        [[ -s "$FASTA" ]] || { echo "FASTA vazio: $FASTA"; exit 1; }
        # Um cabeçalho começa por >. Somamos as bases até ao cabeçalho seguinte.
        awk -v id="$ID" -v file="$(basename "$FASTA")" '
            BEGIN { OFS="\t" }
            /^>/ { if (name != "") print id, file, name, size
                   name=substr($0,2); size=0; next }
            { gsub(/[[:space:]]/, ""); size+=length($0) }
            END { if (name != "") print id, file, name, size }
        ' "$FASTA" >> "$TMP"
    done
done
mv "$TMP" "$OUT"
cat "$OUT"
