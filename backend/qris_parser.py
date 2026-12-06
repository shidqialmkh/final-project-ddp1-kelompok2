"""
PINOT QRIS, Bank Transfer & Physical Receipt Parser.

Extracts merchant/store/recipient names, integer Rupiah nominals (handling
cashier Subtotal vs Grand Total vs Cash/Change), payment methods, and accurate
word-boundary category classifications from:
1. QRIS & e-wallet payment screenshots
2. Mobile banking transfer receipts (BCA, Mandiri/Livin', BRImo, BNI, Seabank, Jago)
3. Physical paper shopping/restaurant receipts (struk kasir minimarket, resto, SPBU)
"""

from __future__ import annotations

import re
from typing import Any

CATEGORY_KEYWORDS: dict[str, list[str]] = {
    "dining": [
        "kopi",
        "coffee",
        "cafe",
        "kafe",
        "fore",
        "tuku",
        "kenangan",
        "janji jiwa",
        "starbucks",
        "point coffee",
        "tomoro",
        "flash coffee",
        "djournal",
        "chatime",
        "mixue",
        "haus",
        "koi",
        "boost",
        "grabfood",
        "gofood",
        "shopeefood",
        "resto",
        "restoran",
        "restaurant",
        "warung",
        "warteg",
        "rumah makan",
        "padang",
        "sederhana",
        "pagi sore",
        "solaria",
        "hokben",
        "mcd",
        "mcdonald",
        "kfc",
        "burger king",
        "wendys",
        "pizza",
        "domino",
        "richeese",
        "wingstop",
        "marugame",
        "ramen",
        "sushi",
        "shaburi",
        "kintan",
        "gyukaku",
        "bakmi",
        "mie",
        "bakso",
        "soto",
        "sate",
        "ayam",
        "bebek",
        "nasi",
        "pecel",
        "geprek",
        "seblak",
        "martabak",
        "dimsum",
        "kantin",
        "canteen",
        "foodcourt",
        "bakery",
        "roti",
        "breadtalk",
        "rotio",
        "jco",
        "holland bakery",
        "pastry",
        "makan",
        "makanan",
        "minuman",
        "kuliner",
        "sarapan",
        "lunch",
        "dinner",
        "latte",
        "americano",
        "cappuccino",
        "matcha",
        "es teh",
    ],
    "transport": [
        "mrt",
        "transjakarta",
        "jaklingko",
        "krl",
        "commuter",
        "kai",
        "kereta",
        "lrt",
        "whoosh",
        "damri",
        "cititrans",
        "daytrans",
        "baraya",
        "shuttle",
        "travel",
        "garuda",
        "citilink",
        "lion air",
        "batik air",
        "pelita air",
        "airasia",
        "gojek",
        "goride",
        "gocar",
        "grab",
        "grabcar",
        "grabbike",
        "maxim",
        "indrive",
        "bluebird",
        "taksi",
        "taxi",
        "parkir",
        "parking",
        "secure parking",
        "centrepark",
        "e-toll",
        "etoll",
        "flazz",
        "e-money",
        "emoney",
        "brizzi",
        "tapcash",
        "jalan tol",
        "gerbang tol",
        "bensin",
        "bbm",
        "spbu",
        "pertamina",
        "pertalite",
        "pertamax",
        "dexlite",
        "shell",
        "vivo",
        "bengkel",
        "ganti oli",
        "ojol",
        "ongkos",
    ],
    "shopping": [
        "indomaret",
        "indomarco",
        "alfamart",
        "alfaria",
        "alfamidi",
        "lawson",
        "familymart",
        "circle k",
        "superindo",
        "hypermart",
        "transmart",
        "lotte",
        "ranch market",
        "farmers market",
        "grand lucky",
        "hari hari",
        "yogya",
        "minimarket",
        "supermarket",
        "swalayan",
        "gramedia",
        "mr diy",
        "mr.diy",
        "miniso",
        "kkv",
        "oh some",
        "daiso",
        "ikea",
        "ace hardware",
        "azko",
        "informa",
        "uniqlo",
        "matahari",
        "erigo",
        "tokopedia",
        "shopee",
        "tiktok shop",
        "lazada",
        "blibli",
        "zalora",
        "sociolla",
        "guardian",
        "watsons",
        "century",
        "kimia farma",
        "k-24",
        "k24",
        "apotek",
        "apotik",
        "farmasi",
        "belanja",
        "groceries",
        "sembako",
        "sabun",
        "sampo",
        "detergen",
        "tisu",
        "odol",
        "skincare",
        "kosmetik",
        "baju",
        "celana",
        "sepatu",
        "kantong plastik",
    ],
    "bills": [
        "pln",
        "listrik",
        "electricity",
        "token listrik",
        "wifi",
        "wi-fi",
        "indihome",
        "biznet",
        "myrepublic",
        "first media",
        "cbn",
        "oxygen",
        "internet",
        "pulsa",
        "paket data",
        "kuota",
        "telkomsel",
        "kartu halo",
        "by.u",
        "indosat",
        "im3",
        "xl axiata",
        "paket xl",
        "pulsa xl",
        "smartfren",
        "axis",
        "pdam",
        "tagihan air",
        "air pam",
        "laundry",
        "binatu",
        "kost",
        "kosan",
        "uang kos",
        "bayar kos",
        "kontrakan",
        "sewa kamar",
        "bpjs",
        "asuransi",
        "tagihan",
        "ukt",
        "spp",
        "uang kuliah",
        "cicilan",
        "paylater",
        "spaylater",
        "gopaylater",
        "kredivo",
        "kartu kredit",
        "iuran",
        "ipl",
    ],
    "entertainment": [
        "xxi",
        "cinema",
        "bioskop",
        "cgv",
        "cinepolis",
        "tix id",
        "spotify",
        "netflix",
        "youtube premium",
        "disney",
        "vidio",
        "viu",
        "apple music",
        "icloud",
        "google one",
        "chatgpt",
        "canva",
        "steam",
        "valorant",
        "mobile legends",
        "genshin",
        "playstation",
        "nintendo",
        "codashop",
        "unipin",
        "tiket konser",
        "konser",
        "karaoke",
        "inul vizta",
        "timezone",
        "amazone",
        "gym",
        "fitness",
        "padel",
        "futsal",
        "badminton",
        "bowling",
        "billiard",
        "salon",
        "barbershop",
        "spa",
        "hotel",
        "staycation",
        "traveloka",
        "tiket.com",
        "agoda",
        "airbnb",
    ],
    "transfer": [
        "bi-fast",
        "bifast",
        "transfer antar bank",
        "antar bank",
        "transfer ke",
        "kirim uang",
        "top up",
        "topup",
        "isi saldo",
        "virtual account",
        "flip",
        "patungan",
        "ganti uang",
        "bayar utang",
        "sedekah",
        "donasi",
        "infaq",
        "zakat",
        "kitabisa",
    ],
    "allowance": [
        "uang saku",
        "allowance",
        "kiriman orang tua",
        "uang bulanan",
        "gaji",
        "salary",
        "payroll",
        "beasiswa",
        "stipend",
    ],
    "freelance": [
        "freelance",
        "honor proyek",
        "fee project",
        "bonus",
        "komisi",
        "honorarium",
        "pembayaran klien",
    ],
}

PAYMENT_METHOD_HINTS: dict[str, list[str]] = {
    "QRIS": ["qris", "gopay qris", "ovo qris", "dana qris", "qris statis", "qris dinamis"],
    "Bank Transfer": [
        "m-transfer",
        "bi-fast",
        "bifast",
        "transfer",
        "bca",
        "mybca",
        "mandiri",
        "livin",
        "bni",
        "bri",
        "brimo",
        "bsi",
        "seabank",
        "bank jago",
        "permata",
        "cimb",
        "danamon",
        "virtual account",
    ],
    "E-Wallet": ["gopay", "ovo", "dana", "shopeepay", "linkaja", "e-wallet", "ewallet"],
    "Cash": ["tunai", "cash", "uang tunai", "kembalian"],
}

_NOTE_LABEL_REGEX = re.compile(
    r"(?:berita|catatan|keterangan|deskripsi|pesan|note|remarks|tujuan\s+transaksi)\s*[:\-]\s*(.+)",
    flags=re.IGNORECASE,
)

_NOISE_LINE_PATTERN = re.compile(
    r"^(?:"
    r"m-transfer|pembayaran(?:\s+qris)?(?:\s+berhasil)?|transaksi\s+berhasil|"
    r"transfer\s+berhasil|berhasil|sukses|success|rincian\s+transaksi|"
    r"detail\s+transaksi|bukti\s+transaksi|bukti\s+transfer|struk\s+pembayaran|"
    r"struk\s+belanja|sumber\s+dana|rekening\s+sumber|dari\s+rekening|biaya\s+admin|"
    r"admin\s+fee|no\.?\s*ref(?:erensi)?|id\s+transaksi|nomor\s+referensi|rrn|stan|"
    r"terminal|tanggal|waktu|jam|metode(?:\s+pembayaran)?|status|catatan|berita|"
    r"total(?:\s+bayar|\s+transaksi|\s+pembayaran|\s+belanja)?|subtotal|grand\s+total|"
    r"nominal|jumlah|tunai|cash|kembali|kembalian|ppn|pajak|bagikan|unduh|selesai|"
    r"terima\s+kasih|thank\s+you|selamat\s+datang|welcome|ok|kembali|home|"
    r"bca|mybca|livin|mandiri|brimo|bni|bri|bsi|gopay|ovo|dana|shopeepay|seabank|jago|qris"
    r")$",
    flags=re.IGNORECASE,
)

_MERCHANT_LABEL_INLINE = re.compile(
    r"^(?:nama\s+merchant|merchant|nama\s+penerima|penerima|nama\s+tujuan|"
    r"rekening\s+tujuan|tujuan|bayar\s+ke|transfer\s+ke|kepada|outlet|toko|paid\s+to)"
    r"\s*[:\-]\s*(.+)$",
    flags=re.IGNORECASE,
)

_MERCHANT_LABEL_HEADER = re.compile(
    r"^(?:nama\s+merchant|merchant|nama\s+penerima|penerima|nama\s+tujuan|"
    r"tujuan|bayar\s+ke|transfer\s+ke|kepada|outlet|paid\s+to)\s*:?$",
    flags=re.IGNORECASE,
)

_CORPORATE_STORE_ALIASES: list[tuple[re.Pattern[str], str]] = [
    (re.compile(r"\bindomarco\s+prismatama\b", re.IGNORECASE), "Indomaret"),
    (re.compile(r"\bsumber\s+alfaria\s+trijaya\b", re.IGNORECASE), "Alfamart"),
    (re.compile(r"\bmidi\s+utama\s+indonesia\b", re.IGNORECASE), "Alfamidi"),
    (re.compile(r"\blion\s+super\s+indo\b", re.IGNORECASE), "Superindo"),
    (re.compile(r"\bfajar\s+mitra\s+indah\b", re.IGNORECASE), "FamilyMart"),
]


def _keyword_matches(text_lower: str, keyword: str) -> bool:
    """Match whole words/phrases so short keywords like 'mie' or 'pln' never match inside names."""
    kw = keyword.strip().lower()
    if not kw:
        return False
    pattern = rf"(?<![a-z0-9]){re.escape(kw)}(?![a-z0-9])"
    return re.search(pattern, text_lower) is not None


def _extract_transfer_notes(raw_text: str) -> str:
    """Extract user-written transfer remarks/notes (Berita / Catatan / Keterangan) if present."""
    notes: list[str] = []
    lines = [ln.strip() for ln in raw_text.splitlines() if ln.strip()]
    for idx, ln in enumerate(lines):
        m = _NOTE_LABEL_REGEX.search(ln)
        if m:
            val = m.group(1).strip(" -:")
            if val and val.lower() not in ("-", "tidak ada", "none", "null"):
                notes.append(val)
        elif re.match(
            r"^(?:berita|catatan|keterangan|deskripsi|pesan|remarks)\s*:?$",
            ln,
            flags=re.IGNORECASE,
        ) and idx + 1 < len(lines):
            nxt = lines[idx + 1].strip()
            if nxt and nxt.lower() not in ("-", "tidak ada", "none") and not _NOISE_LINE_PATTERN.match(nxt):
                notes.append(nxt)
    return " ".join(notes)


def classify_category(
    text: str,
    custom_keywords: dict[str, list[str]] | None = None,
    default_category: str = "transfer",
    merchant_title: str = "",
) -> tuple[str, float]:
    """
    Classify receipt/transfer text into a PINOT category ID and return (category_id, confidence).
    Prioritizes explicit transfer notes (Berita/Catatan) and merchant title over generic bank words.
    """
    lower_blob = text.lower()
    note_blob = _extract_transfer_notes(text).lower()
    title_blob = merchant_title.lower()

    merged: dict[str, list[str]] = {}
    for cid, words in CATEGORY_KEYWORDS.items():
        merged[cid] = list(words)
    if custom_keywords:
        for cid, words in custom_keywords.items():
            merged[cid] = list(merged.get(cid, [])) + [w.lower() for w in words]

    # Score specific merchant/item categories first (excluding generic 'transfer')
    specific_scores: dict[str, float] = {}
    for cat_id, keywords in merged.items():
        if cat_id == "transfer":
            continue
        score = 0.0
        for kw in keywords:
            if note_blob and _keyword_matches(note_blob, kw):
                score += 3.5  # Highest priority: explicit Berita / Catatan
            if title_blob and _keyword_matches(title_blob, kw):
                score += 2.5  # Second priority: Merchant / Store name
            elif _keyword_matches(lower_blob, kw):
                score += 1.0  # Item lines on physical receipt / full text
        if score > 0:
            specific_scores[cat_id] = score

    if specific_scores:
        best_cat = max(specific_scores, key=lambda k: specific_scores[k])
        best_score = specific_scores[best_cat]
        confidence = min(0.98, 0.58 + (0.12 * best_score))
        return best_cat, round(confidence, 2)

    # Check if explicitly a bank transfer / top-up / personal recipient
    transfer_hits = sum(
        1 for kw in merged.get("transfer", []) if _keyword_matches(lower_blob, kw)
    )
    if transfer_hits > 0 or detect_payment_method(text, fallback="") == "Bank Transfer":
        return "transfer", 0.55 if transfer_hits > 0 else 0.45

    return default_category, 0.35


def detect_payment_method(text: str, fallback: str = "QRIS") -> str:
    """Infer payment method from receipt or cashier text keywords."""
    lower_blob = text.lower()
    if _keyword_matches(lower_blob, "qris"):
        return "QRIS"
    # On physical paper receipts, check Cash ('tunai'/'kembalian') vs Debit/QRIS/Transfer
    for method in ("Bank Transfer", "E-Wallet", "Cash"):
        hints = PAYMENT_METHOD_HINTS.get(method, [])
        if any(_keyword_matches(lower_blob, h) for h in hints):
            return method
    return fallback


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


def _normalize_ocr_currency_text(text: str) -> str:
    """Fix common OCR confusions in Rupiah strings (e.g. Rpl75.000, Rp175 . 000, 175.OOO)."""
    # Fix 'Rp' followed by l/I/| mistaken for '1' (e.g. 'Rpl75.000' -> 'Rp175.000')
    out = re.sub(
        r"\b(rp\.?|idr)\s*([lI|])(\d)",
        lambda m: f"{m.group(1)} 1{m.group(3)}",
        text,
        flags=re.IGNORECASE,
    )
    # Fix spaces around thousand separators inside currency numbers (e.g. 'Rp 175 . 000' or 'Rp 175 000')
    out = re.sub(
        r"(\b(?:rp\.?|idr)\s*[:.]?\s*\d{1,3})(?:\s*[.,\s]\s*(\d{3}))+",
        lambda m: re.sub(r"\s+", "", m.group(0)),
        out,
        flags=re.IGNORECASE,
    )
    # Fix 'O'/'o' mistaken for '0' in thousand groups after Rp/IDR (e.g. 'Rp175.OOO')
    out = re.sub(
        r"(\b(?:rp\.?|idr)\s*[:.]?\s*[\d.,]+)[Oo]{2,3}\b",
        lambda m: m.group(0).replace("O", "0").replace("o", "0"),
        out,
        flags=re.IGNORECASE,
    )
    return out


_DATE_TIME_LINE_RE = re.compile(
    r"\b(?:jan|feb|mar|apr|mei|may|jun|jul|agu|aug|sep|okt|oct|nov|des|dec|"
    r"tanggal|waktu|date|time)\b|\b\d{1,2}:\d{2}\b|\b\d{1,2}[/-]\d{1,2}[/-]\d{2,4}\b",
    re.IGNORECASE,
)


def extract_rupiah_candidates(raw_text: str) -> list[int]:
    """
    Extract plausible integer Rupiah amounts from QRIS, Bank Transfer, or Physical Cashier Receipts.
    Avoids picking 'Tunai / Cash tendered', 'Kembalian / Change', 'Saldo', calendar years, or 'Subtotal' when Grand Total exists.
    """
    normalized_raw = _normalize_ocr_currency_text(raw_text)
    all_lines = [ln.strip() for ln in normalized_raw.splitlines() if ln.strip()]

    # Filter out balance, admin fee, change/kembalian, tax/PPN, discount, and cash-tendered lines
    non_tender_lines = [
        ln
        for ln in all_lines
        if not re.search(
            r"\b(?:saldo|biaya\s+admin|admin\s+fee|kembali|kembalian|change|"
            r"anda\s+hemat|hemat|diskon|discount|voucher|ppn|pajak|tax|dpp|"
            r"tunai|uang\s+tunai|cash)\b",
            ln,
            re.IGNORECASE,
        )
    ]
    filtered_blob = "\n".join(non_tender_lines) if non_tender_lines else normalized_raw

    # 1. Highest priority: Grand Total / Total Belanja / Total Bayar / Total Transaksi / Nominal / Sebesar
    # Uses (?<!sub) before 'total' so 'SUBTOTAL' is not mistaken for final 'TOTAL'!
    grand_total_matches = re.findall(
        r"(?:grand\s+total|total\s+belanja|total\s+bayar|total\s+transaksi|"
        r"total\s+pembayaran|total\s+tagihan|jumlah\s+transfer|nominal\s+transaksi|"
        r"harga\s+jual|(?<!sub)total|nominal|amount|sebesar|jumlah)"
        r"\s*[:.\-\n=]?\s*(?:rp\.?|idr)?\s*(\d[\d.,]*)",
        filtered_blob,
        flags=re.IGNORECASE,
    )
    grand_vals = _parse_rupiah_tokens(grand_total_matches)
    if grand_vals:
        # On physical receipts where items appear above TOTAL, the final grand total is typically last/largest
        return [grand_vals[-1]] if len(all_lines) >= 4 else grand_vals

    # 2. Explicit Rp / IDR currency prefixes on non-tender lines
    rp_matches = re.findall(
        r"(?:rp\.?|idr)\s*[:.]?\s*(\d[\d.,]*)",
        filtered_blob,
        flags=re.IGNORECASE,
    )
    rp_vals = _parse_rupiah_tokens(rp_matches)
    if rp_vals:
        return rp_vals

    # 3. Fallback: formatted thousand-separated numbers on non-tender lines (e.g. '45.500' on thermal receipts)
    non_date_lines = [ln for ln in non_tender_lines if not _DATE_TIME_LINE_RE.search(ln)]
    non_date_blob = "\n".join(non_date_lines)
    thousand_matches = re.findall(r"\b(\d{1,3}(?:[.,]\d{3})+)\b", non_date_blob or filtered_blob)
    thousand_vals = _parse_rupiah_tokens(thousand_matches)
    if thousand_vals:
        return thousand_vals

    # 4. General numeric fallback (strictly excluding date/time lines and standalone calendar years like 2026)
    fallback_matches = re.findall(r"\b(\d[\d.,]{2,})\b", non_date_blob)
    return [
        val
        for val in _parse_rupiah_tokens(fallback_matches)
        if not (1990 <= val <= 2099)
    ]


def _clean_single_title_candidate(line: str) -> str:
    for pat, replacement in _CORPORATE_STORE_ALIASES:
        if pat.search(line):
            return replacement
    cleaned = re.sub(
        r"(?:rp\.?|idr|grand\s+total|subtotal|total|bayar|nominal|amount|sebesar)\s*[:.]?\s*[\d.,]+",
        "",
        line,
        flags=re.IGNORECASE,
    )
    cleaned = re.sub(r"^(?:pt\.?|cv\.?|ud\.?|tbk)\s+", "", cleaned, flags=re.IGNORECASE)
    cleaned = re.sub(r"\b\d{5,}\b", "", cleaned)
    cleaned = re.sub(r"\s+", " ", cleaned).strip(" -·:,./|*=+#")
    return cleaned


def _extract_multiline_title(lines: list[str]) -> str | None:
    """Pick merchant, store header (on physical struk), or recipient name from multi-line OCR output."""
    non_empty = [ln.strip() for ln in lines if ln.strip()]

    # Check corporate aliases across header lines first (e.g. PT Indomarco Prismatama -> Indomaret)
    header_blob = "\n".join(non_empty[:6])
    for pat, alias in _CORPORATE_STORE_ALIASES:
        if pat.search(header_blob):
            return alias

    # Pass 1: Explicit inline or two-line label ("Merchant: ...", "Penerima\n...")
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

    # Pass 2: Best store header / recipient line (skips addresses, cashier metadata, dates, phone numbers)
    for ln in non_empty:
        if re.search(r"^\d{1,2}[:.]\d{2}\b", ln):
            continue
        if re.search(r"\b\d{1,2}[/\-]\d{1,2}[/\-]\d{2,4}\b", ln):
            continue
        if re.match(r"^(?:rp\.?|idr|\+|-)\s*[\d.,]+$", ln, flags=re.IGNORECASE):
            continue
        if re.search(
            r"\b(?:no\.?\s*ref|referensi|rrn|sumber\s+dana|biaya\s+admin|status|"
            r"berhasil|sukses|rincian|metode|tanggal|waktu|catatan|berita|"
            r"jl\.|jln\.|jalan|kec\.|kel\.|kota|kab\.|npwp|telp|telepon|kasir|cashier|"
            r"bon|struk|nota|receipt|subtotal|kembalian|terima\s+kasih)\b",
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
    """Extract merchant/store/recipient title, integer Rupiah amount, and category from receipt text."""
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
        single = re.sub(
            r"(?:rp\.?|idr|total|bayar|nominal|amount|sebesar)\s*[:.]?\s*[\d.,]+",
            "",
            cleaned,
            flags=re.IGNORECASE,
        )
        single = re.sub(r"\b\d{6,}\b", "", single)
        single = re.sub(
            r"\b(qris|pembayaran|berhasil|sukses|transaksi|ref|no|tanggal|total|ke|di|paid|payment|success)\b",
            "",
            single,
            flags=re.IGNORECASE,
        )
        single = re.sub(r"\s+", " ", single).strip(" -·:,./|")
        title = single[:80] if single else "Scanned Receipt"

    suggested_category, confidence = classify_category(
        cleaned,
        custom_keywords=custom_keywords,
        default_category="transfer",
        merchant_title=title,
    )
    payment_method = detect_payment_method(
        cleaned,
        fallback="Cash" if len(lines) >= 5 and "subtotal" in cleaned.lower() else "QRIS",
    )
    tx_type = "income" if suggested_category in ("allowance", "freelance") else "expense"
    extracted_note = _extract_transfer_notes(cleaned)

    return {
        "title": title,
        "amount_rp": amount_rp,
        "type": tx_type,
        "category_id": suggested_category,
        "payment_method": payment_method,
        "confidence": confidence,
        "note": extracted_note,
        "raw_text": cleaned,
    }
