#!/usr/bin/env bash
# Cria a estrutura na home. mkdir -p mantém o que já existe.
set -euo pipefail
PROJECT_ROOT="${PROJECT_ROOT:-$HOME/Project_ibbc_David_Rodrigues}"
mkdir -p "$PROJECT_ROOT/logs"
exec > >(tee "$PROJECT_ROOT/logs/01_$(date +%Y%m%d_%H%M%S)_$$.log") 2>&1
cd "$PROJECT_ROOT"
mkdir -p raw_data clean_data fastqc_reports fastp_reports getorganelle_results summary_final scripts
echo "Projeto preparado em $PWD"
ls -d -- */
