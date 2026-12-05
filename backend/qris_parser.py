"""
PINOT QRIS Receipt & Notification Parser (Kelompok 2 — DDP 1)

Extracts merchant names, integer Rupiah nominals, payment methods, and
category classifications from raw QRIS / e-wallet receipt strings.
"""

from __future__ import annotations

import re
from typing import Any

CATEGORY_KEYWORDS: dict[str, list[str]] = {
    "dining": [
        "kopi",
        "coffee",
        "cafe",
        "fore",
        "tuku",
        "kenangan",
        "janji jiwa",
        "starbucks",
        "grabfood",
        "gofood",
        "shopeefood",
        "resto",
        "warung",
        "makan",
        "kantin",
        "canteen",
        "bakery",
        "roti",
        "tea",
        "chatime",
        "mixue",
        "hokben",
        "mcd",
        "kfc",
    ],
    "transport": [
        "mrt",
        "transjakarta",
        "tj",
        "krl",
        "commuter",
        "lrt",
        "whoosh",
        "gojek",
        "goride",
        "gocar",
        "grab",
        "grabcar",
        "grabbike",
        "bluebird",
        "parkir",
        "parking",
        "tol",
        "bensin",
        "pertamina",
        "shell",
        "vivo",
    ],
    "shopping": [
        "indomaret",
        "alfamart",
        "alfamidi",
        "superindo",
        "hypermart",
        "gramedia",
        "tokopedia",
        "shopee",
        "lazada",
        "blibli",
        "minimarket",
        "uniqlo",
        "miniso",
        "guardian",
        "watsons",
        "apotek",
    ],
    "bills": [
        "pln",
        "listrik",
        "electricity",
        "wifi",
        "indihome",
        "biznet",
        "internet",
        "pulsa",
        "telkomsel",
        "xl",
        "indosat",
        "by.u",
        "pdam",
        "air",
        "token",
        "laundry",
        "kost",
        "sewa",
        "bpjs",
    ],
    "entertainment": [
        "xxi",
        "cinema",
        "cgv",
        "cinepolis",
        "spotify",
        "netflix",
        "youtube",
        "disney",
        "game",
        "steam",
        "valorant",
        "tiket",
        "konser",
        "karaoke",
        "timezone",
    ],
    "allowance": [
        "uang saku",
        "allowance",
        "kiriman",
        "orang tua",
        "gaji",
        "salary",
        "beasiswa",
        "stipend",
    ],
    "freelance": [
        "freelance",
        "project",
        "proyek",
        "bonus",
        "komisi",
        "honor",
        "klien",
        "client",
    ],
}

PAYMENT_METHOD_HINTS: dict[str, list[str]] = {
    "QRIS": ["qris", "scan", "gopay qris", "ovo qris", "dana qris"],
    "Bank Transfer": ["transfer", "bca", "mandiri", "bni", "bri", "bsi", "seabank", "jago", "va"],
    "E-Wallet": ["gopay", "ovo", "dana", "shopeepay", "linkaja", "e-wallet", "ewallet"],
    "Cash": ["tunai", "cash"],
}


def classify_category(
    text: str,
    custom_keywords: dict[str, list[str]] | None = None,
    default_category: str = "dining",
) -> tuple[str, float]:
    """
    Classify receipt text into a PINOT category ID and return (category_id, confidence).
    """
    lower_blob = text.lower()
    merged = dict(CATEGORY_KEYWORDS)
    if custom_keywords:
        for cid, words in custom_keywords.items():
            merged[cid] = list(merged.get(cid, [])) + [w.lower() for w in words]

    best_cat = default_category
    best_hits = 0

    for cat_id, keywords in merged.items():
        hits = sum(1 for kw in keywords if kw in lower_blob)
        if hits > best_hits:
            best_hits = hits
            best_cat = cat_id

    confidence = min(0.98, 0.55 + (0.2 * best_hits)) if best_hits > 0 else 0.35
    return best_cat, round(confidence, 2)


def detect_payment_method(text: str, fallback: str = "QRIS") -> str:
    """Infer payment method from receipt text keywords."""
    lower_blob = text.lower()
    if "qris" in lower_blob:
        return "QRIS"
    for method, hints in PAYMENT_METHOD_HINTS.items():
        if any(h in lower_blob for h in hints):
            return method
    return fallback


_NOISE_LINE_PATTERN = re.compile(
    r"^(?:"
    r"m-transfer|pembayaran(?:\s+qris)?(?:\s+berhasil)?|transaksi\s+berhasil|"
    r"transfer\s+berhasil|berhasil|sukses|success|rincian\s+transaksi|"
    r"detail\s+transaksi|bukti\s+transaksi|bukti\s+transfer|struk\s+pembayaran|"
    r"sumber\s+dana|rekening\s+sumber|dari\s+rekening|biaya\s+admin|admin\s+fee|"
    r"no\.?\s*ref(?:erensi)?|id\s+transaksi|nomor\s+referensi|rrn|stan|terminal|"
    r"tanggal|waktu|jam|metode(?:\s+pembayaran)?|status|catatan|berita|"
    r"total(?:\s+bayar|\s+transaksi|\s+pembayaran)?|nominal|jumlah|"
    r"bagikan|unduh|selesai|ok|kembali|home|bca|mybca|livin|mandiri|brimo|bni|"
    r"gopay|ovo|dana|shopeepay|seabank|jago|qris"
    r")$",
    flags=re.IGNORECASE,
)

_MERCHANT_LABEL_INLINE = re.compile(
    r"^(?:nama\s+merchant|merchant|nama\s+penerima|penerima|nama\s+tujuan|"
    r"rekening\s+tujuan|tujuan|bayar\s+ke|transfer\s+ke|kepada|ke|paid\s+to|to)"
    r"\s*[:\-]\s*(.+)$",
    flags=re.IGNORECASE,
)

_MERCHANT_LABEL_HEADER = re.compile(
    r"^(?:nama\s+merchant|merchant|nama\s+penerima|penerima|nama\s+tujuan|"
    r"tujuan|bayar\s+ke|transfer\s+ke|kepada|paid\s+to)\s*:?$",
    flags=re.IGNORECASE,
)


def _parse_rupiah_tokens(tokens: list[str]) -> list[int]:
    parsed_amounts: list[int] = []
    for token in tokens:
        cleaned_tok = token.strip()
        if re.search(r"[.,]\d{3}[.,]\d{2}$", cleaned_tok):
            normalized = re.sub(r"[.,]\d{2}$", "", cleaned_tok)
        else:
            normalized = re.sub(r"[.,]00$", "", cleaned_tok)
        digits = re.sub(r"[^0-9]", "", normalized)
        if digits:
            val = int(digits)
            if 500 <= val <= 500_000_000:
                parsed_amounts.append(val)
    return parsed_amounts


def extract_rupiah_candidates(raw_text: str) -> list[int]:
    """Extract plausible integer Rupiah amounts (Rp 500 .. Rp 500.000.000) from text."""
    lines = [
        ln.strip()
        for ln in raw_text.splitlines()
        if ln.strip()
        and not re.search(r"\b(?:saldo|biaya\s+admin|admin\s+fee)\b", ln, re.IGNORECASE)
    ]
    filtered_blob = "\n".join(lines) if lines else raw_text

    # 1. Explicit total/nominal labels (including next-line value in vertical mobile receipts)
    priority_matches = re.findall(
        r"(?:total\s+bayar|total\s+transaksi|total\s+pembayaran|nominal\s+transaksi|"
        r"jumlah\s+transfer|total|bayar|nominal|amount|sebesar|jumlah)"
        r"\s*[:.\-\n]?\s*(?:rp\.?|idr)?\s*(\d[\d.,]*)",
        filtered_blob,
        flags=re.IGNORECASE,
    )
    priority_vals = _parse_rupiah_tokens(priority_matches)
    if priority_vals:
        return priority_vals

    # 2. Explicit Rp / IDR currency prefixes
    rp_matches = re.findall(
        r"(?:rp\.?|idr)\s*[:.]?\s*(\d[\d.,]*)",
        filtered_blob,
        flags=re.IGNORECASE,
    )
    rp_vals = _parse_rupiah_tokens(rp_matches)
    if rp_vals:
        return rp_vals

    # 3. Fallback numeric tokens
    fallback_matches = re.findall(r"\b(\d[\d.,]{2,})\b", filtered_blob)
    return _parse_rupiah_tokens(fallback_matches)


def _clean_single_title_candidate(line: str) -> str:
    cleaned = re.sub(
        r"(?:rp\.?|idr|total|bayar|nominal|amount|sebesar)\s*[:.]?\s*[\d.,]+",
        "",
        line,
        flags=re.IGNORECASE,
    )
    cleaned = re.sub(r"\b\d{5,}\b", "", cleaned)
    cleaned = re.sub(r"\s+", " ", cleaned).strip(" -·:,./|*")
    return cleaned


def _extract_multiline_title(lines: list[str]) -> str | None:
    """Pick the most likely merchant or recipient name from multi-line OCR output."""
    non_empty = [ln.strip() for ln in lines if ln.strip()]

    # Pass 1: Explicit inline label ("Merchant: KOPI KENANGAN" or "Penerima: Budi Santoso")
    for idx, ln in enumerate(non_empty):
        inline = _MERCHANT_LABEL_INLINE.match(ln)
        if inline:
            candidate = _clean_single_title_candidate(inline.group(1))
            if len(candidate) >= 2 and not _NOISE_LINE_PATTERN.match(candidate):
                return candidate[:80]
        if _MERCHANT_LABEL_HEADER.match(ln) and idx + 1 < len(non_empty):
            next_candidate = _clean_single_title_candidate(non_empty[idx + 1])
            if len(next_candidate) >= 2 and not _NOISE_LINE_PATTERN.match(next_candidate):
                return next_candidate[:80]

    # Pass 2: Best non-noise line containing letters
    for ln in non_empty:
        # Skip status bars, timestamps, dates, pure amounts, and account masks
        if re.search(r"^\d{1,2}[:.]\d{2}\b", ln):
            continue
        if re.search(r"\b\d{1,2}[/\-]\d{1,2}[/\-]\d{2,4}\b", ln):
            continue
        if re.match(r"^(?:rp\.?|idr|\+|-)\s*[\d.,]+$", ln, flags=re.IGNORECASE):
            continue
        if re.search(
            r"\b(?:no\.?\s*ref|referensi|rrn|sumber\s+dana|biaya\s+admin|status|"
            r"berhasil|sukses|rincian|metode|tanggal|waktu|catatan)\b",
            ln,
            flags=re.IGNORECASE,
        ):
            continue
        candidate = _clean_single_title_candidate(ln)
        if (
            len(candidate) >= 3
            and re.search(r"[A-Za-z]{2,}", candidate)
            and not _NOISE_LINE_PATTERN.match(candidate)
        ):
            return candidate[:80]

    return None


def parse_qris_receipt_text(
    raw_text: str,
    custom_keywords: dict[str, list[str]] | None = None,
) -> dict[str, Any]:
    """Extract merchant title, integer Rupiah amount, and suggested category from receipt text."""
    cleaned = raw_text.strip()
    if not cleaned:
        raise ValueError("Receipt text cannot be empty.")

    parsed_amounts = extract_rupiah_candidates(cleaned)
    amount_rp = max(parsed_amounts) if parsed_amounts else 25_000

    lines = [ln.strip() for ln in cleaned.splitlines() if ln.strip()]
    title: str | None = None
    if len(lines) >= 2:
        title = _extract_multiline_title(lines)

    if not title:
        # Single-line notification / pasted text cleanup
        single = re.sub(
            r"(?:rp\.?|idr|total|bayar|nominal|amount|sebesar)\s*[:.]?\s*[\d.,]+",
            "",
            cleaned,
            flags=re.IGNORECASE,
        )
        single = re.sub(r"\b\d{6,}\b", "", single)  # remove long reference numbers
        single = re.sub(
            r"\b(qris|pembayaran|berhasil|sukses|transaksi|ref|no|tanggal|total|ke|di|paid|payment|success)\b",
            "",
            single,
            flags=re.IGNORECASE,
        )
        single = re.sub(r"\s+", " ", single).strip(" -·:,./|")
        title = single[:80] if single else "Scanned QRIS Merchant"

    suggested_category, confidence = classify_category(
        cleaned,
        custom_keywords=custom_keywords,
        default_category="dining",
    )
    payment_method = detect_payment_method(cleaned, fallback="QRIS")
    tx_type = "income" if suggested_category in ("allowance", "freelance") else "expense"

    return {
        "title": title,
        "amount_rp": amount_rp,
        "type": tx_type,
        "category_id": suggested_category,
        "payment_method": payment_method,
        "confidence": confidence,
        "raw_text": cleaned,
    }
