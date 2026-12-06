"""
PINOT Procedural Sound Synthesizer (Pure Python Standard Library)
Kelompok 2 — Dasar-Dasar Pemrograman 1 (DDP 1)

Synthesizes crisp, lightweight fintech UI sound effects (`tap`, `tick`, `swoosh`,
`income`, `expense`, `undo`, `delete`, `celebration`, `warning`, `critical`)
using only `math`, `struct`, and `wave` — zero external audio dependencies.
"""

from __future__ import annotations

import io
import math
from pathlib import Path
import struct
from typing import Iterable
import wave


DEFAULT_SAMPLE_RATE = 22_050

# Each preset is a list of (start_sec, duration_sec, freq_start_hz, freq_end_hz, amplitude)
SOUND_PRESETS: dict[str, list[tuple[float, float, float, float, float]]] = {
    "tap": [(0.0, 0.045, 520.0, 340.0, 0.25)],
    "tick": [(0.0, 0.032, 680.0, 540.0, 0.20)],
    "swoosh": [
        (0.0, 0.14, 240.0, 520.0, 0.25),
        (0.03, 0.11, 360.0, 660.0, 0.16),
    ],
    "income": [
        (0.0, 0.09, 659.25, 659.25, 0.35),
        (0.065, 0.10, 830.61, 830.61, 0.35),
        (0.13, 0.17, 987.77, 987.77, 0.38),
    ],
    "expense": [
        (0.0, 0.07, 460.0, 620.0, 0.32),
        (0.055, 0.09, 620.0, 620.0, 0.24),
    ],
    "delete": [(0.0, 0.09, 440.0, 280.0, 0.30)],
    "undo": [
        (0.0, 0.08, 392.0, 392.0, 0.28),
        (0.065, 0.11, 587.33, 587.33, 0.30),
    ],
    "celebration": [
        (0.0, 0.12, 523.25, 523.25, 0.35),
        (0.08, 0.13, 659.25, 659.25, 0.35),
        (0.16, 0.15, 783.99, 783.99, 0.38),
        (0.24, 0.28, 1046.50, 1046.50, 0.42),
    ],
    "blocked": [
        (0.0, 0.065, 215.0, 145.0, 0.36),
        (0.075, 0.085, 175.0, 118.0, 0.34),
    ],
    "error": [
        (0.0, 0.095, 310.0, 245.0, 0.36),
        (0.095, 0.14, 235.0, 155.0, 0.40),
    ],
    "warning": [
        (0.0, 0.12, 523.25, 523.25, 0.38),
        (0.12, 0.15, 440.0, 440.0, 0.34),
    ],
    "critical": [
        (0.0, 0.13, 659.25, 659.25, 0.44),
        (0.14, 0.18, 493.88, 493.88, 0.44),
    ],
}


def synthesize_pcm_samples(
    notes: Iterable[tuple[float, float, float, float, float]],
    *,
    sample_rate: int = DEFAULT_SAMPLE_RATE,
) -> list[int]:
    """Generate 16-bit mono PCM samples with smooth attack/decay envelopes."""
    note_list = list(notes)
    if not note_list:
        return []

    total_sec = max(start + dur for start, dur, _, _, _ in note_list) + 0.02
    total_samples = max(1, int(total_sec * sample_rate))
    mix = [0.0] * total_samples

    for start_s, dur_s, f0, f1, amp in note_list:
        start_idx = max(0, int(start_s * sample_rate))
        n_samples = max(1, int(dur_s * sample_rate))
        attack_n = max(1, int(min(0.014, dur_s * 0.25) * sample_rate))
        phase = 0.0

        for i in range(n_samples):
            idx = start_idx + i
            if idx >= total_samples:
                break
            frac = i / max(1, n_samples - 1)
            # Smooth exponential frequency glide
            freq = f0 * ((f1 / f0) ** frac) if f0 > 0 and f1 > 0 else f0
            phase += (2.0 * math.pi * freq) / sample_rate

            # Smooth attack + exponential release envelope
            if i < attack_n:
                env = i / attack_n
            else:
                decay_frac = (i - attack_n) / max(1, n_samples - attack_n)
                env = math.exp(-4.2 * decay_frac)

            mix[idx] += math.sin(phase) * amp * env

    return [
        max(-32767, min(32767, int(sample * 32767.0)))
        for sample in mix
    ]


def synthesize_wav_bytes(
    preset_name: str,
    *,
    sample_rate: int = DEFAULT_SAMPLE_RATE,
) -> bytes:
    """Return a valid RIFF/WAVE byte buffer for the requested PINOT sound preset."""
    notes = SOUND_PRESETS.get(preset_name, SOUND_PRESETS["income"])
    samples = synthesize_pcm_samples(notes, sample_rate=sample_rate)

    buf = io.BytesIO()
    with wave.open(buf, "wb") as wav:
        wav.setnchannels(1)
        wav.setsampwidth(2)
        wav.setframerate(sample_rate)
        wav.writeframes(struct.pack(f"<{len(samples)}h", *samples))
    return buf.getvalue()


def export_all_presets(output_dir: str | Path) -> list[Path]:
    """Write all synthesized PINOT sound presets as `.wav` files to `output_dir`."""
    out = Path(output_dir)
    out.mkdir(parents=True, exist_ok=True)
    written: list[Path] = []
    for name in sorted(SOUND_PRESETS):
        target = out / f"pinot_{name}.wav"
        target.write_bytes(synthesize_wav_bytes(name))
        written.append(target)
    return written
