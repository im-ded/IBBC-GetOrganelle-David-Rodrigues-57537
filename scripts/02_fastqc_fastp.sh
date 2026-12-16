#!/usr/bin/env bash
# Qualidade antes e depois da limpeza dos pares R1 e R2.
# Com -e o script para se um comando falhar fora de um teste. -u deteta variáveis por definir.
# pipefail permite detetar erros nos comandos ligados por um pipe.
set -euo pipefail

# RAW_SOURCE é opcional. Converto a origem num caminho completo antes de mudar de pasta.
ORIGEM=${RAW_SOURCE:-}
if [[ -n "$ORIGEM" ]]; then
    ORIGEM=$(realpath -e -- "$ORIGEM") || { echo "Confirma o caminho de RAW_SOURCE"; exit 1; }
fi

# Entro na pasta definida em PROJECT_ROOT. Se estiver vazia ou não existir, uso a pasta do projeto na minha home.
cd "${PROJECT_ROOT:-$HOME/Project_ibbc_David_Rodrigues}" || { echo "Corre primeiro bash 01_folders.sh"; exit 1; }
# O primeiro argumento ($1) dá o nome à limpeza, por exemplo base. Se faltar, o script para.
if [[ -z "${1:-}" ]]; then
    echo "Indica um nome novo para a limpeza."
    echo "Exemplo: bash 02_fastqc_fastp.sh base"
    exit 1
fi
RUN=$1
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
if command -v conda >/dev/null && conda activate tools_qc; then
    echo "Ambiente ativo: tools_qc"
elif [[ -d "$HOME/.local/share/ibbc/bin" ]]; then
    export PATH="$HOME/.local/share/ibbc/bin:$PATH"
    echo "Uso os programas locais de IBBC"
fi
for PROGRAMA in fastqc fastp; do
    command -v "$PROGRAMA" >/dev/null || { echo "Falta $PROGRAMA. Verifica o ambiente tools_qc ou o extra_setup_conda.sh."; exit 1; }
done

set -x  # Regista os comandos e os parâmetros efetivamente usados.
# Com nullglob, a lista fica vazia se não houver ficheiros R1.
shopt -s nullglob
# Se já tenho dados, reutilizo-os. Não misturo duas origens.
ATUAIS=(raw_data/*.fastq.gz)
if [[ ${#ATUAIS[@]} -gt 0 ]]; then
    echo "Vou usar os FASTQ que já estão em raw_data. Não vou copiar outros."
elif [[ -n "$ORIGEM" ]]; then
    # Sem indicar uma amostra, copio todos os FASTQ. Caso contrário, escolho só esse par.
    ENTRADAS=("$ORIGEM"/*.fastq.gz)
    if [[ -n "$SAMPLE" ]]; then
        [[ "$SAMPLE" != */* ]] || { echo "Indica o nome da amostra sem caminho"; exit 1; }
        ENTRADAS=("$ORIGEM/${SAMPLE}_R1.fastq.gz" "$ORIGEM/${SAMPLE}_R2.fastq.gz")
        if [[ -f "$ORIGEM/${SAMPLE}_1.fastq.gz" && ! -f "${ENTRADAS[0]}" ]]; then
            ENTRADAS=("$ORIGEM/${SAMPLE}_1.fastq.gz" "$ORIGEM/${SAMPLE}_2.fastq.gz")
        fi
    fi
    [[ ${#ENTRADAS[@]} -gt 0 ]] || { echo "Não há FASTQ em $ORIGEM"; exit 1; }
    for F in "${ENTRADAS[@]}"; do
        [[ -s "$F" ]] || { echo "Ficheiro em falta ou vazio: $F"; exit 1; }
    done
    # A pasta temporária evita deixar cópias incompletas em raw_data se a cópia falhar.
    TEMP=$(mktemp -d raw_data/.copia.XXXXXX)
    trap 'rm -rf -- "$TEMP"' EXIT
    # -v mostra cada ficheiro copiado. Os originais ficam na origem.
    cp -v -- "${ENTRADAS[@]}" "$TEMP/"
    # O samples.md5 da aula pode ter outras amostras. Guardo apenas as linhas dos ficheiros copiados.
    if [[ -f "$ORIGEM/samples.md5" && ! -e raw_data/samples.md5 ]]; then
        while read -r SOMA NOME || [[ -n "$NOME" ]]; do
            if [[ "$NOME" != */* && -f "$TEMP/$NOME" ]]; then
                echo "$SOMA  $NOME"
            fi
        done < "$ORIGEM/samples.md5" > "$TEMP/samples.md5"
        [[ -s "$TEMP/samples.md5" ]] || { echo "Confirma os nomes em samples.md5"; exit 1; }
    fi
    mv -n "$TEMP"/* raw_data/
    rmdir "$TEMP"
    trap - EXIT
fi

FICHEIROS=(raw_data/*_R1.fastq.gz raw_data/*_1.fastq.gz)
if [[ ${#FICHEIROS[@]} -eq 0 ]]; then
    echo "Falta o R1 em $PWD/raw_data. Coloca lá o par ou indica RAW_SOURCE antes do comando."
    exit 1
fi
# No Thor uso o ambiente tools_qc. Registo as versões e confirmo que os dois programas respondem.
fastqc --version || { echo "FastQC indisponível. Verifica o ambiente tools_qc."; exit 1; }
fastp --version || { echo "fastp indisponível. Verifica o ambiente tools_qc."; exit 1; }
# Para cada ficheiro .md5, comparo os dados com os valores esperados.
for MD5 in raw_data/*.md5; do
    # Os parênteses fazem com que a mudança para raw_data só valha para esta verificação.
    (cd raw_data && md5sum -c "$(basename "$MD5")")
done

# Aqui uso mkdir sem -p. Se já existir uma limpeza com este nome, paro para não a substituir.
mkdir "clean_data/$RUN" || { echo "Não consegui criar clean_data/$RUN. Se já existe, escolhe outro nome para a limpeza."; exit 1; }
# Separo os relatórios de qualidade anteriores e posteriores à limpeza.
mkdir -p "fastqc_reports/$RUN/antes" "fastqc_reports/$RUN/depois" "fastp_reports/$RUN"

# Começo com zero amostras processadas.
COUNT=0
# O ciclo procura um R1 de cada vez. Aceita nomes terminados em _R1.fastq.gz ou _1.fastq.gz.
for R1 in "${FICHEIROS[@]}"; do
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
    [[ -s "$R2" ]] || { echo "R2 em falta ou vazio: $R2"; exit 1; }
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
[[ "$COUNT" -gt 0 ]] || { echo "Não encontrei o R1 da amostra pedida em raw_data. Confirma o nome."; exit 1; }

# touch cria o ficheiro .concluido que o script 03 procura antes de começar.
touch "clean_data/$RUN/.concluido"
echo "Amostras limpas: $COUNT"
