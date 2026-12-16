IBBC | Semana 3 | David Rodrigues | 57537

Objetivo
Partir dos dois FASTQ de cada amostra de peixe, verificar a qualidade, limpar os reads e montar o mitogenoma. O resumo final dá o comprimento de cada sequência candidata. Os scripts trabalham uma amostra de cada vez, pela mesma ordem, mesmo quando há mais de 100 pares.

0. Preparar o software (opcional)
Se os programas já estiverem disponíveis, passar ao 01. Para preparar uma conta Linux nova, rever e executar separadamente:
    bash extra_setup_conda.sh
O extra procura o Conda. Se faltar, descarrega e instala o Miniconda na home em Linux x86_64. Requer wget e internet nesse caso. Cria os ambientes tools_qc e organelle se faltarem. Mantém os que já existem e testa as versões de FastQC, fastp, GetOrganelle e SPAdes. Se faltar um programa num ambiente existente, corrigir esse ambiente. O extra não configura a base animal_mt nem fornece a seed.
O extra cria logs/ antes do 01 para registar a preparação. Se o Conda tiver sido instalado agora, carregar no terminal:
    source "$HOME/miniconda3/etc/profile.d/conda.sh"
Se o Conda estiver noutro local, adaptar esse caminho. O script de preparação não muda o ambiente do terminal que o lançou.

Ativação automática
Os scripts 02 e 03 tentam ativar os ambientes apenas durante a execução. Não instalam programas.
Procuram o Conda através de CONDA_EXE ou em ~/miniconda3, ~/miniforge3 e ~/anaconda3.
Se a ativação falhar, procuram os programas em ~/.local/share/ibbc/bin e no PATH do terminal.
Confirmam que os programas estão disponíveis antes de continuar. Os scripts 01 e 05 não precisam do Conda.

1. Preparar a pasta
Num terminal Bash, abrir a pasta que contém os scripts e executar:
    bash 01_folders.sh
O projeto fica em ~/Project_ibbc_David_Rodrigues. Para usar outra área, correr a linha seguinte ANTES de 01 e manter o mesmo valor no terminal. Usar um caminho absoluto. Exemplo para um ensaio separado:
    export PROJECT_ROOT="$HOME/ensaio_IBBC"

Se o 01 foi iniciado fora do projeto, copiar os cinco ficheiros .sh e o readme.txt para scripts/ dentro do projeto. Antes de continuar, abrir essa pasta no terminal.

2. Preparar as entradas
Colocar os FASTQ em raw_data/ dentro do projeto. Nomes aceites:
    SCw13_R1.fastq.gz e SCw13_R2.fastq.gz
    ou SCw13_1.fastq.gz e SCw13_2.fastq.gz
Usar um identificador único por amostra e uma só convenção para cada par. Só são procurados ficheiros diretamente em raw_data/. Se houver ficheiros .md5, os nomes que contêm devem ser relativos a raw_data/. Quando faltam reads ou falha uma ferramenta, consultar o log antes de repetir.

Cópia opcional no início do 02
Se raw_data estiver vazia, podes indicar a pasta de origem no próprio comando do 02.
Escolhe apenas um exemplo, com FastQC e fastp disponíveis e depois de executar o 01.

    RAW_SOURCE=/mnt/g bash 02_fastqc_fastp.sh base SCw13
    RAW_SOURCE="$HOME/aula_tp5" bash 02_fastqc_fastp.sh base SCw13

base é o nome da limpeza. SCw13 é a amostra. Sem SCw13 copia todos os *.fastq.gz da pasta indicada.
O script mantém os originais e aproveita as linhas de samples.md5 da aula relativas aos ficheiros copiados.
Se já houver FASTQ em raw_data, usa esses ficheiros e ignora a origem. Para outra origem usa um projeto vazio.
O 02 já executa a limpeza ao copiar. Continua no passo 4 depois de terminar.
Na pen, se a seed estiver na raiz da unidade G montada no WSL, antes do 03 usa
    export SEED_DB=/mnt/g/SardinaMH329246.fasta

3. Verificar e limpar
O 02 tenta ativar tools_qc e verifica se encontra FastQC e fastp.
    bash 02_fastqc_fastp.sh base
FastQC guarda um HTML de cada mate em fastqc_reports/base/antes e depois em fastqc_reports/base/depois. fastp guarda os dois FASTQ limpos em clean_data/base e os relatórios HTML e JSON em fastp_reports/base. A opção --detect_adapter_for_pe procura adaptadores nos pares. --length_required define o comprimento mínimo após a limpeza (15 por defeito).

4. Montar
O 03 tenta ativar organelle no Thor. Noutro computador, confirmar o nome com conda env list. O ambiente precisa do GetOrganelle, das suas dependências (incluindo SPAdes, Bowtie2 e BLAST+) e da base animal_mt configurada. O FASTA de sardinha que serviu no projeto anterior chama-se SardinaMH329246.fasta. Se estiver noutro sítio, definir SEED_DB com o seu caminho completo.
Na execução com SCw13 no Thor usei três threads.
    THREADS=3 bash 03_getorganelle.sh base montagem1
Sem THREADS=3, o valor por defeito é 6. Para repetir, usar outro nome de montagem.
O primeiro nome escolhe a limpeza de entrada. O segundo cria uma pasta nova. Cada amostra tem o seu diretório em getorganelle_results/montagem1/. Procurar o get_org.log.txt, o grafo e o FASTA final. Uma tentativa pode produzir uma montagem parcial.

5. Resumir
    bash 05_summary_final.sh montagem1
Abrir summary_final/montagem1.tsv. Cada linha contém a amostra, o ficheiro, o cabeçalho da sequência e o comprimento em bases. Se a pasta da amostra existir mas não tiver um FASTA *.path_sequence.fasta, a linha apresenta NA. Se houver várias sequências, ficam em linhas distintas. O número 05 mantém a numeração anterior. A compressão de resultados do antigo 04 é opcional e ficou fora desta entrega.

6. Repetir só uma amostra
Por exemplo, testar um mínimo de 50 bases e comparar com a tentativa base:
    MIN_LENGTH=50 bash 02_fastqc_fastp.sh min50 SCw13
    bash 03_getorganelle.sh min50 montagem50 SCw13
    bash 05_summary_final.sh montagem50
Para alterar apenas a montagem e reutilizar os reads já limpos:
    ROUNDS=15 bash 03_getorganelle.sh base rondas15 SCw13
Os nomes de tentativa devem começar por uma letra ou número e podem incluir hífenes e underscores. Usar um novo nome após uma execução interrompida. Os scripts registam cada execução na pasta logs/. O marcador .concluido indica que o lote de limpeza chegou ao fim.

7. Organização da entrega
A pasta scripts do projeto contém os quatro scripts da análise, o extra_setup_conda.sh opcional e este readme.txt. O script 01 cria a estrutura, 02 e 03 dividem o processamento pedido em dois ambientes, e 05 é o script livre. No servidor, os dados, logs e resultados ficam dentro de Project_ibbc_David_Rodrigues. O enunciado da semana 3 indica que o docente recolhe essa pasta e pede o link do repositório GitHub com os scripts.


8. Requisitos e organização
Bash em Linux, utilitários GNU habituais (mkdir, basename, date, tee, md5sum, touch, mktemp, mv, rm, cat, ls) e awk. Os scripts usam Bash, incluindo arrays e redirecionamento para tee. Executar com bash, a partir de scripts/. Os nomes dos ambientes Conda são exemplos locais. Confirmar que os executáveis estão no PATH. O diretório scripts criado pelo 01 não recebe ficheiros automaticamente. Guardar os cinco .sh e readme.txt lá dentro.

Project_ibbc_David_Rodrigues/
  scripts/                    código e instruções
  raw_data/                   pares FASTQ comprimidos e .md5 opcionais
  clean_data/base/            pares limpos e marcador .concluido
  fastqc_reports/base/        antes/ e depois/
  fastp_reports/base/         HTML e JSON por amostra
  getorganelle_results/montagem1/mtDNA_SCw13/   exemplo de saída
  summary_final/              um TSV por montagem
  logs/                       registos por execução

9. Se algo falhar
Confirmar que o 01 correu no mesmo PROJECT_ROOT. Verificar que R1 e R2 têm conteúdo, os nomes coincidem e a seed está disponível. O ciclo parte dos R1 e não deteta um R2 isolado. Os testes -s verificam o tamanho do ficheiro em disco. Um FASTQ comprimido pode ter zero reads, por isso consultar o relatório fastp. O marcador assinala fim de execução. Consultar os logs para confirmar a montagem e a circularidade. Uma montagem sem FASTA pode deixar resultados parciais. O resumo 05 escreve NA quando falta um candidato numa pasta e interrompe se o candidato tiver zero bytes. Uma nova execução do 05 substitui o TSV da mesma tentativa depois de completar a leitura.
