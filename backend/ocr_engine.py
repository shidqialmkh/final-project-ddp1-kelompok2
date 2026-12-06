"""
PINOT Receipt Image & PDF OCR Engine.

Extracts readable text lines from uploaded QRIS screenshots, m-banking transfer
receipts (.png, .jpg, .jpeg, .webp, .heic), and digital/scanned PDF receipts
without requiring paid external API keys.

Primary engine on macOS: Apple Vision (`VNRecognizeTextRequest`) + `PDFKit`
invoked via Apple's system-signed `swift` runtime (`backend/macos_ocr.swift`).
Cross-platform fallback: `tesseract` CLI + pure-Python PDF stream extraction.
"""

from __future__ import annotations

import base64
import os
from pathlib import Path
import platform
import re
import shutil
import subprocess
import tempfile

MAX_RECEIPT_BYTES = 15 * 1024 * 1024  # 15 MB
_MACOS_SWIFT_SCRIPT = Path(__file__).resolve().parent / "macos_ocr.swift"

_WINDOWS_OCR_PS = r"""
param([string]$ImagePath)
Add-Type -AssemblyName System.Runtime.WindowsRuntime
$null = [Windows.Storage.StorageFile, Windows.Storage, ContentType=WindowsRuntime]
$null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Graphics.Imaging, ContentType=WindowsRuntime]
$null = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType=WindowsRuntime]
$asTaskGeneric = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
    $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1'
})[0]
function Await($WinRtTask, $ResultType) {
    $asTask = $asTaskGeneric.MakeGenericMethod($ResultType)
    $netTask = $asTask.Invoke($null, @($WinRtTask))
    $netTask.Wait(-1) | Out-Null
    return $netTask.Result
}
$file = Await ([Windows.Storage.StorageFile]::GetFileFromPathAsync($ImagePath)) ([Windows.Storage.StorageFile])
$stream = Await ($file.OpenAsync([Windows.Storage.FileAccessMode]::Read)) ([Windows.Storage.Streams.IRandomAccessStream])
$decoder = Await ([Windows.Graphics.Imaging.BitmapDecoder]::CreateAsync($stream)) ([Windows.Graphics.Imaging.BitmapDecoder])
$bitmap = Await ($decoder.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap])
$engine = [Windows.Media.Ocr.OcrEngine]::TryCreateFromUserProfileLanguages()
if ($null -eq $engine) { exit 2 }
$result = Await ($engine.RecognizeAsync($bitmap)) ([Windows.Media.Ocr.OcrResult])
foreach ($line in $result.Lines) {
    Write-Output $line.Text
}
"""


def _find_tesseract_binary() -> str | None:
    found = shutil.which("tesseract")
    if found:
        return found
    if platform.system() == "Windows":
        candidates = [
            Path(r"C:\Program Files\Tesseract-OCR\tesseract.exe"),
            Path(r"C:\Program Files (x86)\Tesseract-OCR\tesseract.exe"),
            Path(os.environ.get("LOCALAPPDATA", "")) / "Programs" / "Tesseract-OCR" / "tesseract.exe",
        ]
        for candidate in candidates:
            if candidate.is_file():
                return str(candidate)
    return None


def _ensure_macos_ocr_binary() -> None:
    """No-op hook retained for server startup compatibility."""
    return None


def decode_base64_payload(data_or_b64: str) -> bytes:
    """Decode raw base64 or a `data:<mime>;base64,...` URL into bytes."""
    cleaned = data_or_b64.strip()
    if not cleaned:
        raise ValueError("Receipt file payload cannot be empty.")
    if "," in cleaned and cleaned.lower().startswith("data:"):
        cleaned = cleaned.split(",", 1)[1]
    cleaned = re.sub(r"\s+", "", cleaned)
    try:
        raw = base64.b64decode(cleaned, validate=False)
    except Exception as exc:
        raise ValueError("Invalid base64 image/PDF payload.") from exc
    if not raw:
        raise ValueError("Uploaded receipt file is empty.")
    if len(raw) > MAX_RECEIPT_BYTES:
        raise ValueError("Receipt file is too large (maximum 15 MB).")
    return raw


def _infer_suffix(file_bytes: bytes, filename: str) -> str:
    ext = Path(filename or "receipt.png").suffix.lower()
    if file_bytes.startswith(b"%PDF"):
        return ".pdf"
    if file_bytes.startswith(b"\x89PNG"):
        return ".png"
    if file_bytes.startswith(b"\xff\xd8\xff"):
        return ".jpg"
    if ext in {".png", ".jpg", ".jpeg", ".webp", ".heic", ".bmp", ".tiff", ".pdf"}:
        return ext
    return ".png"


def _extract_pdf_text_fallback(file_bytes: bytes) -> str:
    """Lightweight pure-Python text fallback for simple uncompressed PDF streams."""
    chunks = re.findall(rb"\(([^()]{2,200})\)\s*Tj", file_bytes)
    if not chunks:
        return ""
    decoded = [c.decode("latin-1", errors="ignore") for c in chunks]
    return "\n".join(decoded).strip()


def extract_text_from_receipt_bytes(
    file_bytes: bytes,
    filename: str = "receipt.png",
) -> str:
    """
    Run local OCR / PDF extraction on receipt bytes and return extracted text.
    Raises ValueError if no text could be read.
    """
    if not file_bytes:
        raise ValueError("Receipt file cannot be empty.")
    if len(file_bytes) > MAX_RECEIPT_BYTES:
        raise ValueError("Receipt file is too large (maximum 15 MB).")

    suffix = _infer_suffix(file_bytes, filename)

    with tempfile.NamedTemporaryFile(suffix=suffix, delete=False) as tmp_file:
        tmp_path = Path(tmp_file.name)
        tmp_file.write(file_bytes)

    try:
        # 1. macOS Native Apple Vision + PDFKit via system-signed swift
        swift_bin = shutil.which("swift")
        if platform.system() == "Darwin" and swift_bin and _MACOS_SWIFT_SCRIPT.exists():
            try:
                proc = subprocess.run(
                    [swift_bin, str(_MACOS_SWIFT_SCRIPT), str(tmp_path)],
                    capture_output=True,
                    text=True,
                    timeout=20,
                    check=False,
                )
                if proc.returncode == 0 and proc.stdout.strip():
                    return proc.stdout.strip()
            except subprocess.TimeoutExpired as exc:
                raise ValueError(
                    "Waktu pembacaan gambar habis. Coba ulangi dengan gambar yang lebih kecil."
                ) from exc

        # 2. Cross-platform Tesseract CLI (with Windows default-install auto-discovery)
        tesseract_bin = _find_tesseract_binary()
        if tesseract_bin and suffix != ".pdf":
            try:
                proc = subprocess.run(
                    [tesseract_bin, str(tmp_path), "stdout"],
                    capture_output=True,
                    text=True,
                    timeout=20,
                    check=False,
                )
                if proc.returncode == 0 and proc.stdout.strip():
                    return proc.stdout.strip()
            except subprocess.TimeoutExpired:
                pass

        # 3. Windows 10/11 built-in native OCR via PowerShell (zero pip/install required)
        if platform.system() == "Windows" and suffix != ".pdf":
            ps_bin = shutil.which("powershell") or shutil.which("pwsh")
            if ps_bin:
                try:
                    proc = subprocess.run(
                        [
                            ps_bin,
                            "-NoProfile",
                            "-NonInteractive",
                            "-Command",
                            _WINDOWS_OCR_PS,
                            str(tmp_path),
                        ],
                        capture_output=True,
                        text=True,
                        timeout=25,
                        check=False,
                    )
                    if proc.returncode == 0 and proc.stdout.strip():
                        return proc.stdout.strip()
                except subprocess.TimeoutExpired:
                    pass

        # 4. Pure-Python PDF text stream fallback
        if suffix == ".pdf":
            pdf_text = _extract_pdf_text_fallback(file_bytes)
            if pdf_text:
                return pdf_text

        if platform.system() != "Darwin" and not tesseract_bin:
            raise ValueError(
                "Mesin OCR belum aktif di perangkat ini. Di Windows/Linux, pasang Tesseract OCR "
                "(winget install UB-Mannheim.TesseractOCR) atau gunakan Input Manual / Tempel Teks."
            )

        raise ValueError(
            "Tidak dapat menemukan teks yang terbaca pada gambar/file bukti transaksi."
        )
    finally:
        try:
            tmp_path.unlink(missing_ok=True)
        except OSError:
            pass
