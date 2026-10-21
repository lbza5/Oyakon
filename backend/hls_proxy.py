"""Short-lived, signed HLS relay for providers that require a Referer header.

Only URLs discovered by the backend stream endpoint receive signed links. This
relay does not support DRM, protected accounts or arbitrary user-supplied URLs.
It is designed for HLS playlists and their small segments, not large downloads.
"""
import base64
import asyncio
import hashlib
import hmac
import ipaddress
import json
import logging
import os
import re
import secrets
import socket
import time
from urllib.parse import urljoin, urlsplit

import httpx
from fastapi import APIRouter, HTTPException, Request
from fastapi.responses import Response

router = APIRouter()
_SECRET = (os.getenv("ANILANDAR_HLS_SECRET") or secrets.token_urlsafe(48)).encode("utf-8")
_MAX_BYTES = 24 * 1024 * 1024
_MAX_PLAYLIST_BYTES = 2 * 1024 * 1024
_EXPIRES_IN = 2 * 60 * 60


def _valid_public_url(url: str) -> bool:
    try:
        parsed = urlsplit(url)
        if parsed.scheme != "https" or not parsed.hostname or parsed.username or parsed.password:
            return False
        hostname = parsed.hostname
        if hostname.lower() == "localhost" or hostname.lower().endswith(".local"):
            return False
        addresses = socket.getaddrinfo(hostname, 443, type=socket.SOCK_STREAM)
        if not addresses:
            return False
        return all(ipaddress.ip_address(record[4][0]).is_global for record in addresses)
    except (ValueError, OSError):
        return False


def _clean_headers(headers: dict) -> dict:
    allowed = {"referer", "origin", "user-agent"}
    clean = {}
    for key, value in (headers or {}).items():
        if str(key).lower() in allowed and isinstance(value, str) and len(value) < 512:
            clean[str(key)] = value
    clean.setdefault("User-Agent", "Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X)")
    return clean


def _encode(url: str, headers: dict, expires_at: int) -> str:
    data = json.dumps(
        {"u": url, "h": _clean_headers(headers), "e": expires_at},
        sort_keys=True, separators=(",", ":")
    ).encode("utf-8")
    encoded = base64.urlsafe_b64encode(data).decode("ascii").rstrip("=")
    digest = hmac.new(_SECRET, encoded.encode("ascii"), hashlib.sha256).hexdigest()
    return encoded + "." + digest


def _decode(token: str) -> tuple[str, dict, int]:
    try:
        encoded, signature = token.rsplit(".", 1)
        expected = hmac.new(_SECRET, encoded.encode("ascii"), hashlib.sha256).hexdigest()
        if not hmac.compare_digest(expected, signature):
            raise ValueError("Bad signature")
        data = json.loads(base64.urlsafe_b64decode(encoded + "=" * (-len(encoded) % 4)))
        expires_at = int(data["e"])
        if expires_at < time.time():
            raise HTTPException(410, "انتهت صلاحية رابط التشغيل. أعد فتح الحلقة.")
        url = data["u"]
        if not _valid_public_url(url):
            raise HTTPException(403, "رابط فيديو غير مسموح به.")
        return url, _clean_headers(data.get("h") or {}), expires_at
    except HTTPException:
        raise
    except (ValueError, TypeError, KeyError, UnicodeDecodeError) as exc:
        raise HTTPException(403, "رابط التشغيل غير صالح.") from exc


def _public_route(url: str) -> str:
    path = urlsplit(url).path.lower()
    if path.endswith(".m3u8"):
        return "/hls/playlist.m3u8"
    if path.endswith(".ts"):
        return "/hls/segment.ts"
    if path.endswith(".m4s"):
        return "/hls/segment.m4s"
    if path.endswith(".mp4"):
        return "/hls/fragment.mp4"
    return "/hls/resource.bin"


def playback_url(source_url: str, headers: dict) -> str | None:
    """Mint a playable URL. Source must be public HTTPS HLS."""
    if not _valid_public_url(source_url):
        return None
    token = _encode(source_url, headers, int(time.time()) + _EXPIRES_IN)
    # This service is intentionally configured for one known HTTPS origin.
    origin = os.getenv("PUBLIC_API_ORIGIN", "https://ani-arabic-api.onrender.com").rstrip("/")
    return origin + _public_route(source_url) + "?token=" + token


def _signed_child(uri: str, parent: str, headers: dict, expires_at: int) -> str:
    child = urljoin(parent, uri.strip())
    if not _valid_public_url(child):
        raise HTTPException(502, "المصدر رجّع رابط ملف غير مسموح به.")
    token = _encode(child, headers, expires_at)
    origin = os.getenv("PUBLIC_API_ORIGIN", "https://ani-arabic-api.onrender.com").rstrip("/")
    return origin + _public_route(child) + "?token=" + token


def _rewrite_m3u8(text: str, parent: str, headers: dict, expires_at: int) -> str:
    rewritten = []
    for line in text.splitlines():
        stripped = line.strip()
        if not stripped:
            rewritten.append(line)
        elif stripped.startswith("#"):
            # HLS tags can contain URL attributes for keys, media and init segments.
            def rewrite_uri(match: re.Match) -> str:
                return 'URI="' + _signed_child(match.group(1), parent, headers, expires_at) + '"'
            rewritten.append(re.sub(r'URI="([^"]+)"', rewrite_uri, line))
        else:
            rewritten.append(_signed_child(stripped, parent, headers, expires_at))
    return "\n".join(rewritten) + "\n"


@router.get("/hls")
@router.get("/hls/{filename}")
async def hls_proxy(token: str, request: Request, filename: str = ""):
    url, headers, expires_at = _decode(token)
    range_header = request.headers.get("range")
    if range_header and len(range_header) < 128:
        headers["Range"] = range_header
    try:
        async with httpx.AsyncClient(timeout=httpx.Timeout(22.0), follow_redirects=False) as client:
            current = url
            for _ in range(4):
                # CDN nodes can occasionally answer with a transient 5xx.
                for attempt in range(3):
                    try:
                        response = await client.get(current, headers=headers)
                    except (httpx.TimeoutException, httpx.ConnectError):
                        if attempt == 2:
                            raise
                        await asyncio.sleep(0.25 * (attempt + 1))
                        continue
                    if response.status_code in (429, 500, 502, 503, 504) and attempt < 2:
                        await asyncio.sleep(0.25 * (attempt + 1))
                        continue
                    break
                if response.status_code in (301, 302, 303, 307, 308):
                    target = urljoin(current, response.headers.get("location", ""))
                    if not _valid_public_url(target):
                        raise HTTPException(502, "تحويل الرابط لموقع غير مسموح به.")
                    current = target
                    continue
                break
            if response.status_code not in (200, 206):
                logging.warning("HLS upstream returned HTTP %s", response.status_code)
                raise HTTPException(502, "سيرفر الفيديو رفض الطلب.")
            if len(response.content) > _MAX_BYTES:
                raise HTTPException(413, "ملف الفيديو أكبر من الحد المسموح به.")
            content_type = response.headers.get("content-type", "").lower()
            is_playlist = (
                "mpegurl" in content_type
                or response.content[:16].lstrip().startswith(b"#EXTM3U")
            )
            if is_playlist:
                if len(response.content) > _MAX_PLAYLIST_BYTES:
                    raise HTTPException(413, "لائحة الفيديو كبيرة بزاف.")
                try:
                    playlist = response.content.decode("utf-8-sig")
                    rewritten = _rewrite_m3u8(playlist, current, headers, expires_at)
                except UnicodeDecodeError as exc:
                    raise HTTPException(502, "تعذّر قراءة بيانات الفيديو.") from exc
                return Response(rewritten, media_type="application/vnd.apple.mpegurl",
                                headers={"Cache-Control": "private, max-age=30"})
            media_type = response.headers.get("content-type", "application/octet-stream").split(";")[0]
            result_headers = {"Cache-Control": "private, max-age=60"}
            if "content-range" in response.headers:
                result_headers["Content-Range"] = response.headers["content-range"]
            return Response(
                response.content, status_code=response.status_code,
                media_type=media_type, headers=result_headers
            )
    except httpx.HTTPError as exc:
        logging.warning("HLS relay network error: %s", type(exc).__name__)
        raise HTTPException(502, "ما قدرناش نوصلو لسيرفر الفيديو.") from exc
