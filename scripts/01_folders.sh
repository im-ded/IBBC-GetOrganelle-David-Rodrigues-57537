#!/usr/bin/env bash
# Cria a estrutura na home. mkdir -p mantém o que já existe.
# Com -e o script para se um comando falhar fora de um teste. -u deteta variáveis por definir.
# pipefail permite detetar erros nos comandos ligados por um pipe.
set -euo pipefail

# PROJECT_ROOT guarda o caminho do projeto. $HOME é a minha pasta pessoal no servidor.
# Se já defini outro caminho, uso esse valor.
PROJECT_ROOT="${PROJECT_ROOT:-$HOME/Project_ibbc_David_Rodrigues}"
# Crio primeiro a pasta dos logs. O -p cria as pastas em falta e mantém as que já existem.
mkdir -p "$PROJECT_ROOT/logs"
# tee mostra as mensagens no terminal e guarda uma cópia no log.
# A data, a hora e o número do processo ($$) distinguem cada execução. 2>&1 inclui os erros.
exec > >(tee "$PROJECT_ROOT/logs/01_$(date +%Y%m%d_%H%M%S)_$$.log") 2>&1

# cd muda a pasta de trabalho. A partir daqui os caminhos são relativos ao projeto.
cd "$PROJECT_ROOT"
# raw_data recebe os dados originais e clean_data os dados limpos.
# Separo os relatórios, as montagens e os resumos. A pasta scripts fica pronta para receber os ficheiros.
mkdir -p raw_data clean_data fastqc_reports fastp_reports getorganelle_results summary_final scripts
# $PWD mostra a pasta onde estou. O ls com -d lista as subpastas sem mostrar o conteúdo.
echo "Projeto preparado em $PWD"
ls -d -- */
