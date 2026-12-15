#!/usr/bin/env bash
# Qualidade antes e depois da limpeza dos pares R1 e R2.
# Com -e o script para se um comando falhar fora de um teste. -u deteta variáveis por definir.
# pipefail permite detetar erros nos comandos ligados por um pipe.
set -euo pipefail

# Entro na pasta definida em PROJECT_ROOT. Se estiver vazia ou não existir, uso a pasta do projeto na minha home.
cd "${PROJECT_ROOT:-$HOME/Project_ibbc_David_Rodrigues}"
# O primeiro argumento ($1) dá o nome à limpeza, por exemplo base. Se faltar, o script para.
RUN=${1:?Indica um nome para esta tentativa, por exemplo base}
# O segundo argumento é opcional. Se não indicar uma amostra, analiso todas as que encontrar.
SAMPLE=${2:-}
# Se não definir MIN_LENGTH, o fastp exige pelo menos 15 bases após a limpeza.
MIN_LENGTH=${MIN_LENGTH:-15}

# O nome tem de começar por uma letra ou um número. Depois também aceita _ e -.
# Por exemplo, base e teste_2 são válidos. Um nome com espaços ou / faz o script parar.
[[ "$RUN" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || { echo "Nome de tentativa inválido"; exit 1; }

# tee mostra as mensagens no terminal e guarda uma cópia no log.
# A data, a hora e o número do processo ($$) distinguem cada execução. 2>&1 inclui os erros.
exec > >(tee "logs/02_${RUN}_$(date +%Y%m%d_%H%M%S)_$$.log") 2>&1
set -x  # Regista os comandos e os parâmetros efetivamente usados.
# No Thor uso o ambiente tools_qc. Registo as versões e confirmo que os dois programas respondem.
fastqc --version
fastp --version
# Com nullglob, se nenhum ficheiro corresponder ao padrão com *, a lista fica vazia.
shopt -s nullglob
# Para cada ficheiro .md5, comparo os dados com os valores esperados.
for MD5 in raw_data/*.md5; do
    # Os parênteses fazem com que a mudança para raw_data só valha para esta verificação.
    (cd raw_data && md5sum -c "$(basename "$MD5")")
done

# Aqui uso mkdir sem -p. Se já existir uma limpeza com este nome, paro para não a substituir.
mkdir "clean_data/$RUN"
# Separo os relatórios de qualidade anteriores e posteriores à limpeza.
mkdir -p "fastqc_reports/$RUN/antes" "fastqc_reports/$RUN/depois" "fastp_reports/$RUN"

# Começo com zero amostras processadas.
COUNT=0
# O ciclo procura um R1 de cada vez. Aceita nomes terminados em _R1.fastq.gz ou _1.fastq.gz.
for R1 in raw_data/*_R1.fastq.gz raw_data/*_1.fastq.gz; do
    # basename retira o caminho da pasta e deixa só o nome do ficheiro.
    NAME=$(basename "$R1")
    if [[ "$NAME" == *_R1.fastq.gz ]]; then
        # O % retira o final do nome. De SCw13_R1.fastq.gz fica apenas SCw13.
        ID=${NAME%_R1.fastq.gz}
        # Uso o mesmo identificador para procurar SCw13_R2.fastq.gz.
        R2="raw_data/${ID}_R2.fastq.gz"
    else
        # Se o nome terminar em _1.fastq.gz, procuro o par terminado em _2.fastq.gz.
        ID=${NAME%_1.fastq.gz}
        R2="raw_data/${ID}_2.fastq.gz"
    fi

    # Se indiquei uma amostra e o nome é diferente, continue passa à próxima.
    if [[ -n "$SAMPLE" && "$ID" != "$SAMPLE" ]]; then continue; fi
    # -s verifica se o ficheiro existe e tem conteúdo em disco. Verifico os dois membros do par.
    [[ -s "$R1" ]] || { echo "R1 vazio: $R1"; exit 1; }
    [[ -s "$R2" ]] || { echo "Falta o par de $R1"; exit 1; }
    # Uso o mesmo início de nome para os dois ficheiros limpos.
    OUT="clean_data/$RUN/${ID}_clean"
    # Paro se já tiver escrito um R1 com este identificador na mesma tentativa.
    [[ ! -e "${OUT}_R1.fastq.gz" ]] || { echo "Nome de amostra repetido: $ID"; exit 1; }

    # O FastQC avalia as leituras originais. --outdir indica onde guardar os relatórios.
    fastqc --outdir "fastqc_reports/$RUN/antes" "$R1" "$R2"
    # O fastp lê R1 e R2 com -i e -I e escreve os ficheiros limpos com -o e -O.
    # Procura adaptadores nos pares e aplica o comprimento mínimo definido acima.
    # O HTML permite ver os gráficos e o JSON guarda os valores para consulta.
    fastp -i "$R1" -I "$R2" -o "${OUT}_R1.fastq.gz" -O "${OUT}_R2.fastq.gz" \
        --detect_adapter_for_pe --length_required "$MIN_LENGTH" \
        --html "fastp_reports/$RUN/$ID.html" --json "fastp_reports/$RUN/$ID.json"

    # Repito o FastQC nos ficheiros limpos para comparar os relatórios antes e depois.
    fastqc --outdir "fastqc_reports/$RUN/depois" "${OUT}_R1.fastq.gz" "${OUT}_R2.fastq.gz"
    # Somo uma amostra depois de terminar os dois ficheiros.
    COUNT=$((COUNT + 1))
done
# Se o contador continuar a zero, aviso e saio sem marcar a limpeza como concluída.
[[ "$COUNT" -gt 0 ]] || { echo "Nenhuma amostra corresponde ao pedido"; exit 1; }

# touch cria o ficheiro .concluido que o script 03 procura antes de começar.
touch "clean_data/$RUN/.concluido"
echo "Amostras limpas: $COUNT"
