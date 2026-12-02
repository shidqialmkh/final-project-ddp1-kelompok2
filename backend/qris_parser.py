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


def extract_rupiah_candidates(raw_text: str) -> list[int]:
    """Extract plausible integer Rupiah amounts (Rp 500 .. Rp 500.000.000) from text."""
    rp_matches = re.findall(
        r"(?:rp|idr|total|bayar|nominal|amount|sebesar)\s*[:.]?\s*(\d[\d.,]*)",
        raw_text,
        flags=re.IGNORECASE,
    )
    candidates = rp_matches or re.findall(r"\b(\d[\d.,]{2,})\b", raw_text)

    parsed_amounts: list[int] = []
    for token in candidates:
        # Strip trailing decimal cents (,00 or .00) before removing thousand separators
        normalized = re.sub(r"[.,]\d{2}$", "", token) if re.search(r"[.,]\d{3}[.,]\d{2}$", token) else re.sub(r"[.,]00$", "", token)
        digits = re.sub(r"[^0-9]", "", normalized)
        if digits:
            val = int(digits)
            if 500 <= val <= 500_000_000:
                parsed_amounts.append(val)
    return parsed_amounts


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

    # Clean merchant title candidate
    title = re.sub(
        r"(?:rp|idr|total|bayar|nominal|amount|sebesar)\s*[:.]?\s*[\d.,]+",
        "",
        cleaned,
        flags=re.IGNORECASE,
    )
    title = re.sub(r"\b\d{6,}\b", "", title)  # remove long reference numbers
    title = re.sub(
        r"\b(qris|pembayaran|berhasil|sukses|transaksi|ref|no|tanggal|total|ke|di|paid|payment|success)\b",
        "",
        title,
        flags=re.IGNORECASE,
    )
    title = re.sub(r"\s+", " ", title).strip(" -·:,./|")
    if not title:
        title = "Scanned QRIS Merchant"
    title = title[:80]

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
    }
