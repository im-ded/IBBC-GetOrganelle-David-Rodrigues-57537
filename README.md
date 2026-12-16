# IBBC · Do par de FASTQ ao mitogenoma de um peixe

**David Rodrigues · 57537 · Semana 3 · 2026/2027**  
Introdução à Bioinformática e Biologia Computacional

O projeto automatiza o controlo de qualidade, a limpeza e a montagem de leituras *paired-end*. A pergunta que orienta a análise é simples. Se mudar um parâmetro, consigo identificar os dados usados, comparar os relatórios e recuperar o resultado anterior?

Para isso, cada limpeza e cada montagem recebem um nome. Uma limpeza pode servir de entrada para várias montagens. Os originais ficam separados dos resultados.

```text
SCw13_R1.fastq.gz + SCw13_R2.fastq.gz
       │
       ├── 02   FastQC → fastp → FastQC  ── relatórios antes e depois
       │                   │
       │             clean_data/base/
       │                   │
       ├── 03         GetOrganelle       ── grafo e FASTA candidato
       │                   │
       └── 05              awk           ── tabela de comprimentos (.tsv)
```

## Organização do trabalho

| Ficheiro | Responsabilidade | Como verificar |
| --- | --- | --- |
| [01_folders.sh](scripts/01_folders.sh) | Cria a estrutura na área do utilizador. | Lista as pastas criadas e mantém os dados existentes. |
| [02_fastqc_fastp.sh](scripts/02_fastqc_fastp.sh) | Importa os pares se necessário, verifica os MD5 disponíveis e compara a qualidade antes e depois da limpeza. | Relatórios FastQC e fastp, pares limpos e marcador `.concluido`. |
| [03_getorganelle.sh](scripts/03_getorganelle.sh) | Usa os pares de uma limpeza concluída para montar o DNA mitocondrial. | Pasta por amostra, registo do GetOrganelle e ficheiros `*.path_sequence.fasta` quando obtidos. |
| [05_summary_final.sh](scripts/05_summary_final.sh) | Script livre. Conta as bases de cada sequência candidata, mesmo quando ocupa várias linhas. | Uma tabela TSV por montagem. |
| [extra_setup_conda.sh](scripts/extra_setup_conda.sh) | Preparação opcional do software. | Confirma as versões dos programas. |

O processamento está dividido entre 02 e 03 para poder repetir uma montagem sem voltar a limpar as leituras. O número 05 identifica o script livre. Não existe um passo 04 necessário à execução.

## 1. Antes de começar

- Linux com Bash, ferramentas GNU habituais, `awk` e espaço para os dados, relatórios e ficheiros intermédios.
- Um par de FASTQ comprimidos por amostra. Por exemplo, `SCw13_R1.fastq.gz` e `SCw13_R2.fastq.gz`. Também são aceites os sufixos `_1.fastq.gz` e `_2.fastq.gz`. Usar um único padrão por amostra.
- FastQC e fastp para o 02. GetOrganelle, SPAdes, Bowtie2 e BLAST+ para o 03. É necessário ter a base `animal_mt` configurada e uma sequência de partida adequada.
- Neste trabalho usei a seed `$HOME/.GetOrganelle/SeedDatabase/SardinaMH329246.fasta`. Os dados, a seed e as bases de dados são externos ao repositório.

**Se os programas já estiverem disponíveis, começar pelo 01.** O 02 tenta ativar `tools_qc` e o 03 tenta ativar `organelle`. Se a ativação falhar, procuram executáveis locais ou no PATH. A alteração do ambiente só dura durante o script.

<details>
<summary>Preparação opcional numa conta nova</summary>

Rever primeiro o script. Pode descarregar e instalar o Miniconda na pasta pessoal em Linux x86_64, com acesso à Internet e wget.

```bash
bash extra_setup_conda.sh
```

O extra cria os ambientes em falta e testa versões. Não repara automaticamente um ambiente incompleto nem instala a base animal_mt ou a seed. Os pacotes não têm versões fixadas. Para comparar execuções, consultar as versões nos logs.

</details>

## 2. Exemplo de execução no Thor

O exemplo pressupõe os scripts em `~/Project_ibbc_David_Rodrigues/scripts`, os FASTQ em `~/aula_tp5` e nomes de tentativa livres. Numa cópia nova do GitHub, abrir a pasta `scripts` do repositório. O 01 cria a estrutura do projeto, mas não copia o próprio código.

Executar uma linha de cada vez e confirmar que o passo anterior terminou sem erro.

```bash
cd ~/Project_ibbc_David_Rodrigues/scripts
bash 01_folders.sh
RAW_SOURCE="$HOME/aula_tp5" bash 02_fastqc_fastp.sh base SCw13
THREADS=3 bash 03_getorganelle.sh base montagem1
bash 05_summary_final.sh montagem1
```

**Como ler estes nomes**

- `SCw13` identifica a amostra. R1 e R2 são leituras de pontas opostas do mesmo fragmento.
- `base` é o nome que o 02 dá à limpeza. O 03 recebe esse mesmo nome para saber onde ler os pares limpos.
- `montagem1` identifica a nova montagem. O 05 recebe esse nome para localizar os FASTA e escrever a tabela.
- `THREADS=3` aplica-se apenas àquele comando. Sem esta indicação, o 03 usa 6 por defeito.

### Uma amostra ou um lote?

Se `raw_data` ainda não tiver FASTQ, o 02 pode copiar os ficheiros da pasta indicada por `RAW_SOURCE`. Com o nome da amostra, importa apenas o par pedido. Sem esse nome, importa todos os `*.fastq.gz` diretamente nessa pasta. Se já existir algum FASTQ no destino, não importa mais. Um caminho fornecido em `RAW_SOURCE` é validado mesmo nesse caso.

Para um lote já colocado em `raw_data`, executar uma vez por etapa, sem indicar uma amostra.

```bash
bash 02_fastqc_fastp.sh lote
THREADS=3 bash 03_getorganelle.sh lote montagem_lote
bash 05_summary_final.sh montagem_lote
```

O ciclo percorre os R1 sequencialmente e deduz o nome do R2. Para 100 pares, há uma chamada ao 02 e duas chamadas ao FastQC por par, cada uma com os dois ficheiros. O tempo e o espaço necessários aumentam com o volume dos dados. Um R2 isolado não inicia uma iteração. A correspondência dos nomes, por si só, não valida a ordem das leituras dentro dos ficheiros.

## 3. Como o código funciona

### 01 · Criar as pastas e guardar os registos

`$HOME` é a pasta pessoal do utilizador. `PROJECT_ROOT` permite escolher outro destino. Para mudar de projeto, definir um caminho absoluto antes do 01 e mantê-lo nos passos seguintes.

`mkdir -p` cria apenas o que falta. Já no 02 e no 03, o `mkdir` da nova tentativa falha se a pasta existir, para evitar misturar resultados. O comando `tee` mostra as mensagens no terminal e escreve uma cópia no log. `2>&1` inclui os erros. A data, a hora e o identificador do processo distinguem os registos.

### 02 · Verificar e limpar

1. `$1` recebe o nome obrigatório da limpeza. `$2` pode restringir a execução a uma amostra. `realpath` resolve a origem antes de mudar de diretório.
2. Durante a importação, `mktemp -d` cria uma pasta temporária. `trap` permite limpá-la à saída. A cópia termina antes de os ficheiros passarem para o destino. Os originais ficam na origem.
3. Se existir `samples.md5` na origem, o script seleciona as entradas correspondentes aos ficheiros copiados. Verifica os ficheiros `.md5` presentes em `raw_data` com `md5sum -c`. Esta verificação deteta diferenças em relação às somas fornecidas. Sem somas, não há confirmação por MD5.
4. `nullglob` evita tratar um padrão sem correspondências como um nome real. `basename` retira o caminho. A expressão `${NAME%_R1.fastq.gz}` retira o sufixo e deixa o identificador usado para localizar R2.
5. O primeiro FastQC caracteriza os originais. No fastp, `-i` e `-I` recebem os dois ficheiros de entrada, `-o` e `-O` definem as saídas. `--detect_adapter_for_pe` pede a deteção de adaptadores e `--length_required` define o comprimento mínimo.
6. O segundo FastQC avalia os pares limpos. O marcador `.concluido` indica que o ciclo terminou com pelo menos uma amostra processada. Não garante que todos os indicadores de qualidade passaram.

### 03 · Montar o mitogenoma

O script verifica o marcador da limpeza e se a seed tem conteúdo. A seed ajuda a identificar leituras relevantes. O SPAdes constrói o grafo de montagem e o GetOrganelle procura uma sequência candidata. A sequência da seed não é automaticamente o resultado final.

| Opção | Significado no script |
| --- | --- |
| `-1`, `-2` | Par de leituras limpas. |
| `-F animal_mt` | Alvo mitocondrial animal. |
| `-s` | Caminho da seed, configurável com `SEED_DB`. |
| `-R` | Limite de rondas de extensão, definido por `ROUNDS` (10 por defeito). |
| `-k` | Comprimentos de k-mer definidos no código (21, 45, 65, 85 e 105). |
| `-t`, `-o` | Número de threads e diretório de saída por amostra. |

O 03 aceita ainda o nome da amostra como terceiro argumento. Sem esse argumento, percorre todos os pares da limpeza indicada.

### 05 · Resumir sem contar os cabeçalhos

Em FASTA, cada cabeçalho começa por `>`. O `awk` guarda o nome, remove espaços nas linhas de sequência e soma os comprimentos. Ao encontrar outro cabeçalho, escreve a contagem anterior e reinicia o contador. O bloco `END` escreve a última sequência. Contar linhas com `wc -l` daria resultados diferentes consoante a quebra das linhas.

O 05 escreve primeiro uma tabela temporária e só depois substitui o TSV da tentativa. `cat` apresenta a tabela no terminal. Uma pasta de amostra sem FASTA candidato gera uma linha com `NA`. Um FASTA de zero bytes interrompe o resumo. A contagem inclui símbolos ambíguos como N.

## 4. Comparar duas tentativas

Para comparar com a limpeza inicial de 15 bases, mantenho a amostra e mudo apenas o comprimento mínimo para 30 bases. A limpeza parte de novo dos originais em `raw_data`.

```bash
MIN_LENGTH=30 bash 02_fastqc_fastp.sh min30 SCw13
```

Para comparar a limpeza, basta consultar os dois relatórios do fastp e os FastQC finais de R1 com R1 e de R2 com R2. Se também quiser comparar as montagens, uso a nova limpeza no 03.

```bash
THREADS=3 bash 03_getorganelle.sh min30 montagem30
bash 05_summary_final.sh montagem30
```

Se alterar apenas as rondas de extensão, reutilizo a limpeza inicial.

```bash
ROUNDS=8 THREADS=3 bash 03_getorganelle.sh base rondas8
bash 05_summary_final.sh rondas8
```

Estes são exemplos de comparação. Os resultados medidos abaixo correspondem a uma única execução de referência.

## 5. Resultados observados · SCw13

Execução local em Linux/WSL de 16 de dezembro de 2026. A limpeza chamou-se `fastqcp` e a montagem `montagem`. Os nomes dos exemplos anteriores são ilustrativos.

| Indicador | Antes | Depois |
| --- | ---: | ---: |
| Leituras individuais | 67 944 616 | 56 644 082 |
| Pares de leituras | 33 972 308 | 28 322 041 |
| Bases com qualidade ≥ Q30 | 87,55% | 92,58% |
| FastQC · Adapter Content em R1 e R2 | FAIL | PASS |
| FastQC · Per tile sequence quality em R1 | FAIL | FAIL |

O fastp reteve **83,37% das leituras**. A proporção de bases com qualidade pelo menos Q30 subiu **5,03 pontos percentuais**. Houve uma perda de leituras e permaneceu um alerta de qualidade por região da superfície de sequenciação em R1. Por isso, avalio a retenção em conjunto com a qualidade.

O 05 contou **17 568 bases** na sequência candidata de SCw13. O GetOrganelle indicou um genoma circular em `get_org.log.txt`. O comprimento vem do FASTA e a indicação de circularidade vem do programa de montagem. Nenhum destes dois indicadores, isoladamente, confirma a exatidão de todas as bases.

## 6. Onde procurar os ficheiros

```text
Project_ibbc_David_Rodrigues/
├── scripts/                           scripts e readme.txt
├── raw_data/                          FASTQ originais e MD5 disponíveis
├── clean_data/base/                   pares limpos e .concluido
├── fastqc_reports/base/antes/         FastQC original
├── fastqc_reports/base/depois/        FastQC após a limpeza
├── fastp_reports/base/                HTML e JSON por amostra
├── getorganelle_results/montagem1/
│   └── mtDNA_SCw13/                   grafo, log e FASTA candidato
├── summary_final/montagem1.tsv        sample, fasta, sequence, length_bp
└── logs/                              registos de execução
```

A partir da pasta `scripts` dentro do projeto, para consultar uma execução já feita, usar estes comandos.

```bash
ls -lt ../logs
tail -n 10 ../logs/03_montagem1_*.log
cat ../summary_final/montagem1.tsv
```

Os registos do 02 e do 03 incluem os comandos executados depois de `set -x`. As linhas com `+` mostram esses comandos. Algumas verificações iniciais ocorrem antes de abrir o log.

## 7. Quando algo falha

| Situação | O que confirmar |
| --- | --- |
| Falta o nome da tentativa | Indicar uma etiqueta depois do script. Usar letras e números, com hífen ou sublinhado apenas depois do primeiro carácter. |
| Falta R1 ou R2 | Verificar a pasta, o sufixo, maiúsculas e minúsculas e se ambos os ficheiros têm conteúdo. |
| MD5 falhou | Confirmar a origem e os nomes no ficheiro de somas antes de continuar. |
| A pasta da tentativa já existe | Consultar o registo anterior e escolher outro nome para repetir. |
| O 03 não encontra a limpeza | Confirmar o nome usado no 02 e procurar `.concluido` com `ls -a`. |
| Falta o programa ou a seed | Verificar o ambiente, o caminho da seed e a configuração da base de dados. |
| A montagem não produziu FASTA | Consultar o log da amostra e não interpretar ficheiros intermédios como uma sequência final. |

O repositório contém o código e a documentação. Os dados e os resultados são guardados no projeto do utilizador. As instruções em texto simples acompanham os scripts em [scripts/readme.txt](scripts/readme.txt).
