#!/usr/bin/env bash
set -euo pipefail
python -m pip install --upgrade pip
if [ ! -d upstream_core/src ]; then
  git clone --depth 1 https://github.com/np4abdou1/ani-cli-arabic.git upstream_core
fi
python -m pip install -r upstream_core/requirements.txt
python -m pip install "fastapi>=0.115,<1" "uvicorn>=0.30,<1" "httpx>=0.27,<1"
PYTHONPATH=upstream_core python -c 'from src.providers.manager import ProviderManager; print("Providers:", ProviderManager.get_provider_choices())'
