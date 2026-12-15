#!/usr/bin/env bash
# Qualidade antes e depois da limpeza dos pares R1 e R2.
set -euo pipefail
cd "${PROJECT_ROOT:-$HOME/Project_ibbc_David_Rodrigues}"
RUN=${1:?Indica um nome para esta tentativa, por exemplo base}
SAMPLE=${2:-}
MIN_LENGTH=${MIN_LENGTH:-15}

# Um nome novo guarda os resultados de cada tentativa em separado.
[[ "$RUN" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || { echo "Nome de tentativa inválido"; exit 1; }
exec > >(tee "logs/02_${RUN}_$(date +%Y%m%d_%H%M%S)_$$.log") 2>&1
set -x  # Regista os comandos e os parâmetros efetivamente usados.
fastqc --version
fastp --version
# Se a aula fornecer checksums, verifica os FASTQ antes da limpeza.
shopt -s nullglob
for MD5 in raw_data/*.md5; do
    (cd raw_data && md5sum -c "$(basename "$MD5")")
done
mkdir "clean_data/$RUN"
mkdir -p "fastqc_reports/$RUN/antes" "fastqc_reports/$RUN/depois" "fastp_reports/$RUN"

# nullglob ignora um padrão sem correspondências. Aceitam-se dois estilos de nome.
COUNT=0
for R1 in raw_data/*_R1.fastq.gz raw_data/*_1.fastq.gz; do
    NAME=$(basename "$R1")
    if [[ "$NAME" == *_R1.fastq.gz ]]; then
        ID=${NAME%_R1.fastq.gz}
        R2="raw_data/${ID}_R2.fastq.gz"
    else
        ID=${NAME%_1.fastq.gz}
        R2="raw_data/${ID}_2.fastq.gz"
    fi
    if [[ -n "$SAMPLE" && "$ID" != "$SAMPLE" ]]; then continue; fi
    [[ -s "$R1" ]] || { echo "R1 vazio: $R1"; exit 1; }
    [[ -s "$R2" ]] || { echo "Falta o par de $R1"; exit 1; }
    OUT="clean_data/$RUN/${ID}_clean"
    [[ ! -e "${OUT}_R1.fastq.gz" ]] || { echo "Nome de amostra repetido: $ID"; exit 1; }

    fastqc --outdir "fastqc_reports/$RUN/antes" "$R1" "$R2"
    # As letras minúsculas são de R1 e as maiúsculas de R2.
    fastp -i "$R1" -I "$R2" -o "${OUT}_R1.fastq.gz" -O "${OUT}_R2.fastq.gz" \
        --detect_adapter_for_pe --length_required "$MIN_LENGTH" \
        --html "fastp_reports/$RUN/$ID.html" --json "fastp_reports/$RUN/$ID.json"
    fastqc --outdir "fastqc_reports/$RUN/depois" "${OUT}_R1.fastq.gz" "${OUT}_R2.fastq.gz"
    COUNT=$((COUNT + 1))
done
[[ "$COUNT" -gt 0 ]] || { echo "Nenhuma amostra corresponde ao pedido"; exit 1; }
# O script 03 só aceita uma limpeza que tenha chegado ao fim.
touch "clean_data/$RUN/.concluido"
echo "Amostras limpas: $COUNT"
