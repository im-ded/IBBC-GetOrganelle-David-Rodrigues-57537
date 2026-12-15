# IBBC · Montagem de um mitogenoma com GetOrganelle

**David Rodrigues · 57537**  
Introdução à Bioinformática e Biologia Computacional · Semana 3 · 2026/2027

Estes scripts em Bash usam pares de ficheiros FASTQ de peixe para verificar a qualidade das leituras, limpar os dados e montar o genoma mitocondrial. O último script calcula o comprimento de cada sequência obtida.

## Scripts

| Ficheiro | Função |
| --- | --- |
| [extra_setup_conda.sh](scripts/extra_setup_conda.sh) | Preparação opcional do Conda e dos ambientes de trabalho. |
| [01_folders.sh](scripts/01_folders.sh) | Cria as pastas do projeto. |
| [02_fastqc_fastp.sh](scripts/02_fastqc_fastp.sh) | Corre o FastQC antes e depois da limpeza com o fastp. |
| [03_getorganelle.sh](scripts/03_getorganelle.sh) | Usa os pares de leituras limpas para montar o mitogenoma com o GetOrganelle. |
| [05_summary_final.sh](scripts/05_summary_final.sh) | Lê os ficheiros FASTA e escreve uma tabela TSV com o comprimento de cada sequência. |

## Utilização

O [readme.txt](scripts/readme.txt) explica como preparar os ambientes, organizar os ficheiros R1 e R2 e executar cada script. Também inclui exemplos para repetir a análise de uma amostra com parâmetros diferentes.

No Thor, os dados, os resultados e os registos de execução ficam em `~/Project_ibbc_David_Rodrigues/`.
