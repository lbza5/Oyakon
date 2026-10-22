"""AniArabic API: anime discovery, episodes and playable stream metadata."""
from dataclasses import asdict
from functools import lru_cache
from html import unescape
from decimal import Decimal, InvalidOperation
from urllib.parse import quote, urljoin, urlparse, urlsplit
import re
import logging

from bs4 import BeautifulSoup
from fastapi import FastAPI, HTTPException, Query
from src.providers.manager import ProviderManager
from backend.hls_proxy import router as hls_router, playback_url

app = FastAPI(title="OYAKON API", version="0.5.0")
app.include_router(hls_router)
ALLOWED = {"anime3rb", "anime_slayer", "hianime", "animeify"}


@app.get("/health")
def health():
    return {"status": "ok", "service": "AniArabic API"}


def provider_for(name):
    if name not in ALLOWED:
        raise HTTPException(status_code=400, detail="مصدر الأنمي غير معروف.")
    return ProviderManager.get_provider(name)


@lru_cache(maxsize=64)
def _hianime_posters(page_url: str):
    """Best-effort extraction of image URLs from the same HiAnime pages."""
    provider = provider_for("hianime")
    response = provider._get(page_url)
    if response is None or response.status_code != 200:
        return {}
    soup = BeautifulSoup(response.text, "html.parser")
    posters = {}
    for card in soup.select(".flw-item"):
        link = card.select_one("h3.film-name a[href]")
        img = card.select_one("img")
        if link is None or img is None:
            continue
        slug = urlparse(urljoin(provider.BASE_URL, link.get("href", ""))).path.strip("/").split("/")[-1]
        image = (img.get("data-src") or img.get("data-original")
                 or img.get("data-lazy-src") or img.get("src") or "")
        image = unescape(str(image).strip())
        if slug and image and not image.startswith("data:"):
            posters[slug] = urljoin(provider.BASE_URL, image)
    return posters


def _enrich(provider_name: str, items: list, page_url: str):
    if provider_name != "hianime" or not items:
        return items
    try:
        posters = _hianime_posters(page_url)
    except Exception:
        posters = {}
    for item in items:
        if not item.get("thumbnail"):
            item["thumbnail"] = posters.get(item.get("id", ""), "")
    return items


@app.get("/search")
def search(provider: str, q: str = Query(min_length=1, max_length=150)):
    source = provider_for(provider)
    result = [asdict(a) for a in (source.search_anime(q.strip()) or [])]
    if provider == "hianime":
        url = f"{source.BASE_URL}/search?keyword={quote(q.strip())}"
        result = _enrich(provider, result, url)
    return result


@app.get("/discover")
def discover(provider: str = "hianime", limit: int = Query(default=16, ge=1, le=30)):
    source = provider_for(provider)
    try:
        items = source.get_trending_anime(0, limit) or []
    except Exception:
        items = []
    result = [asdict(a) for a in items[:limit]]
    if provider == "hianime":
        result = _enrich(provider, result, f"{source.BASE_URL}/home")
    return result



GENRE_SLUGS = {"action", "adventure", "comedy", "drama", "fantasy", "romance", "sci-fi", "mystery", "sports", "horror"}

@app.get("/genres")
def genre_list():
    return [{"slug": key, "name_ar": label} for key, label in [
        ("action", "أكشن"), ("adventure", "مغامرات"),
        ("comedy", "كوميديا"), ("drama", "دراما"),
        ("fantasy", "فانتازيا"), ("romance", "رومانسي"),
        ("sci-fi", "خيال علمي"), ("mystery", "غموض"),
        ("sports", "رياضة"), ("horror", "رعب")
    ]]

@app.get("/browse")
def browse(provider: str = "hianime",
           genre: str = Query(default="action", min_length=2, max_length=25),
           limit: int = Query(default=24, ge=1, le=50)):
    if provider != "hianime":
        raise HTTPException(400, "التصنيفات حالياً متوفرة لمصدر HiAnime فقط.")
    if genre not in GENRE_SLUGS:
        raise HTTPException(400, "تصنيف غير معروف.")
    source = provider_for(provider)
    url = f"{source.BASE_URL}/genres/{genre}"
    response = source._get(url)
    if response is None or response.status_code != 200:
        raise HTTPException(502, "ما قدرناش نجيبو هاد التصنيف دابا.")
    found = source._parse_list(response.text.split('id="main-sidebar"')[0])
    return _enrich(provider, [asdict(a) for a in found[:limit]], url)


def episode_display_label(raw, index: int) -> str:
    """Preserve fractional/special episode labels instead of truncating 12.5 -> 12."""
    if raw is None:
        return str(index)
    value = str(raw).strip()
    if not value:
        return str(index)
    try:
        parsed = Decimal(value)
        if parsed.is_finite():
            return format(parsed.normalize(), "f")
    except (InvalidOperation, ValueError):
        pass
    # Labels such as 'SP1', 'OVA 2' are valid episode identifiers.
    return value[:32]


@app.get("/episodes")
def episodes(provider: str, id: str):
    output = []
    for index, ep in enumerate(provider_for(provider).get_episodes(id) or [], 1):
        row = asdict(ep)
        raw = row.get("display_num")
        row["display_label"] = episode_display_label(raw, index)
        try:
            row["display_num"] = int(Decimal(str(raw)))
        except (InvalidOperation, ValueError, TypeError, OverflowError):
            row["display_num"] = index
        row["number"] = str(row.get("number") or index)
        title = str(row.get("title") or "").strip()
        row["title"] = unescape(re.sub(r"<[^>]*>", "", title))[:200] or None
        duration = row.get("duration")
        row["duration"] = str(duration).strip()[:40] if duration is not None else None
        thumbnail = row.get("thumbnail")
        row["thumbnail"] = str(thumbnail).strip() if isinstance(thumbnail, str) and thumbnail.startswith(("https://", "http://")) else None
        output.append(row)
    return output


@app.get("/streams")
def streams(provider: str, id: str, episode: str, media_type: str = Query(default="SERIES", alias="type")):
    try:
        data = provider_for(provider).get_streaming_servers(id, episode, media_type) or {}
    except Exception as exc:
        logging.exception("Stream extraction failed provider=%s anime=%s episode=%s", provider, id[:80], episode[:20])
        raise HTTPException(status_code=502,
                            detail="وقع مشكل في استخراج رابط الفيديو من المصدر (" + type(exc).__name__ + ").") from exc
    current = data.get("CurrentEpisode") or {}
    qualities = data.get("Qualities") or []
    output = []
    seen = set()

    for quality in qualities:
        url = (getattr(quality, "direct_url", None)
               or current.get(getattr(quality, "server_key", ""), ""))
        if not isinstance(url, str) or not url.startswith(("https://", "http://")):
            continue
        if url in seen:
            continue
        seen.add(url)
        headers = getattr(quality, "headers", {}) or {}
        safe_headers = {str(k): str(v) for k, v in headers.items()}
        proxied = None
        if safe_headers and urlsplit(url).path.lower().endswith(".m3u8"):
            proxied = playback_url(url, safe_headers)
        output.append({
            "name": str(getattr(quality, "name", "Auto")),
            "url": url,
            "headers": safe_headers,
            "playback_url": proxied,
        })

    if not output:
        # Return a useful error rather than a silent empty array in the app.
        raise HTTPException(
            status_code=404,
            detail="المصدر ما رجّع حتى رابط فيديو لهذه الحلقة. جرّب حلقة أو مصدر آخر.",
        )
    return output


@app.get("/diagnostics")
def diagnostics():
    """Connectivity checks. Does not prove that streams are playable."""
    from curl_cffi import requests as curl_requests
    results = {}
    try:
        response = curl_requests.get("https://anime3rb.com", impersonate="chrome120", timeout=8)
        results["anime3rb"] = {"http_status": response.status_code, "html_bytes": len(response.content)}
    except Exception as exc:
        results["anime3rb"] = {"error_type": type(exc).__name__, "error": str(exc)[:160]}
    return results
