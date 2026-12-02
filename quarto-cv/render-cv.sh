#!/usr/bin/env bash
# Render both versions of the CV from CV.qmd:
#   CV.pdf         the full CV
#   CV-nodates.pdf no work or education dates, publications from the last
#                  five years only (params: no_dates: true)
set -euo pipefail
cd "$(dirname "$0")"

# No-dates first: `-o` renders to CV.pdf and then renames it, so running it
# second would remove the full CV.pdf.
quarto render CV.qmd -P no_dates:true -o CV-nodates.pdf
quarto render CV.qmd
