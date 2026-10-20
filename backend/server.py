"""Run from original ani-cli-arabic repository root after installing requirements and fastapi/uvicorn.
Only expose to networks you trust; providers may depend on third-party services.
"""
from dataclasses import asdict
from fastapi import FastAPI, HTTPException
from fastapi.responses import JSONResponse
from src.providers.manager import ProviderManager

app = FastAPI(title="Ani Arabic API")
ALLOWED = {"anime3rb", "anime_slayer", "hianime", "animeify"}

@app.get("/health")
def health():
    return {"status": "ok", "service": "AniArabic API"}

def provider_for(name):
    if name not in ALLOWED:
        raise HTTPException(400, "Unknown provider")
    return ProviderManager.get_provider(name)

@app.get('/search')
def search(provider: str, q: str):
    return [asdict(a) for a in provider_for(provider).search_anime(q[:150])]

@app.get('/episodes')
def episodes(provider: str, id: str):
    """Normalize provider episode models to the iOS API contract."""
    output = []
    for index, episode in enumerate(provider_for(provider).get_episodes(id), 1):
        row = asdict(episode)
        # Some providers (e.g. HiAnime) supply display_num as a string.
        # The Swift model expects an integer.
        raw = row.get("display_num")
        try:
            row["display_num"] = int(float(raw))
        except (ValueError, TypeError, OverflowError):
            row["display_num"] = index
        row["number"] = str(row.get("number") or index)
        output.append(row)
    return output

@app.get('/streams')
def streams(provider: str, id: str, episode: str, type: str = 'SERIES'):
    data = provider_for(provider).get_streaming_servers(id, episode, type) or {}
    current = data.get('CurrentEpisode') or {}
    output = []
    for q in data.get('Qualities') or []:
        url = getattr(q, 'direct_url', '') or current.get(getattr(q, 'server_key', ''), '')
        if isinstance(url, str) and url.startswith(('https://', 'http://')):
            output.append({'name': getattr(q, 'name', 'Auto'), 'url': url})
    return output

@app.get('/diagnostics')
def diagnostics():
    """Connectivity check only; does not validate the site's HTML parser."""
    from curl_cffi import requests as curl_requests
    sources = {"anime3rb": "https://anime3rb.com"}
    results = {}
    for name, url in sources.items():
        try:
            response = curl_requests.get(url, impersonate="chrome120", timeout=10)
            results[name] = {"http_status": response.status_code, "html_bytes": len(response.content)}
        except Exception as exc:
            results[name] = {"error_type": type(exc).__name__, "error": str(exc)[:160]}
    return results
