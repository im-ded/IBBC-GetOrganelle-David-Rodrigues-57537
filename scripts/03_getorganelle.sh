#!/usr/bin/env bash
# Monta o DNA mitocondrial de peixe a partir dos pares limpos.
set -euo pipefail
cd "${PROJECT_ROOT:-$HOME/Project_ibbc_David_Rodrigues}"
QC=${1:?Indica a tentativa de limpeza}
RUN=${2:?Indica um nome novo para a montagem}
SAMPLE=${3:-}
SEED_DB="${SEED_DB:-$HOME/.GetOrganelle/SeedDatabase/SardinaMH329246.fasta}"
ROUNDS=${ROUNDS:-10}
THREADS=${THREADS:-6}

for LABEL in "$QC" "$RUN"; do
    [[ "$LABEL" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || { echo "Nome inválido"; exit 1; }
done
exec > >(tee "logs/03_${RUN}_$(date +%Y%m%d_%H%M%S)_$$.log") 2>&1
set -x
[[ -f "clean_data/$QC/.concluido" ]] || { echo "Verifica a limpeza $QC"; exit 1; }
[[ -s "$SEED_DB" ]] || { echo "Falta o FASTA da sardinha em $SEED_DB"; exit 1; }
get_organelle_from_reads.py --version
spades.py --version
mkdir "getorganelle_results/$RUN"

shopt -s nullglob
COUNT=0
SEM_FASTA=0
for R1 in "clean_data/$QC"/*_clean_R1.fastq.gz; do
    NAME=$(basename "$R1")
    ID=${NAME%_clean_R1.fastq.gz}
    if [[ -n "$SAMPLE" && "$ID" != "$SAMPLE" ]]; then continue; fi
    R2="clean_data/$QC/${ID}_clean_R2.fastq.gz"
    [[ -s "$R1" ]] || { echo "R1 limpo vazio: $R1"; exit 1; }
    [[ -s "$R2" ]] || { echo "Falta o R2 limpo de $ID"; exit 1; }
    # -F seleciona mitocôndria animal. -s fornece a sequência inicial.
    # -R limita as rondas de extensão. -k define os tamanhos de k-mer.
    get_organelle_from_reads.py -1 "$R1" -2 "$R2" \
        -F animal_mt -s "$SEED_DB" -R "$ROUNDS" -k 21,45,65,85,105 \
        -t "$THREADS" -o "getorganelle_results/$RUN/mtDNA_$ID"
    # O programa pode terminar sem erro e ainda assim não produzir um FASTA.
    FASTAS=("getorganelle_results/$RUN/mtDNA_$ID/"*.path_sequence.fasta)
    if [[ ${#FASTAS[@]} -eq 0 ]]; then
        echo "Sem FASTA para $ID. Consulta o get_org.log.txt desta amostra."
        SEM_FASTA=$((SEM_FASTA + 1))
    fi
    COUNT=$((COUNT + 1))
done
[[ "$COUNT" -gt 0 ]] || { echo "Nenhum par limpo corresponde ao pedido"; exit 1; }
echo "Montagens executadas: $COUNT. Consulta os FASTA e os logs."
[[ "$SEM_FASTA" -eq 0 ]] || { echo "Amostras sem FASTA: $SEM_FASTA"; exit 1; }
