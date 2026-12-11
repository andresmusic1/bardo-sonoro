# -*- coding: utf-8 -*-
# Hornea las notas del Bardo Sonoro como WAV limpios (misma logica del
# sintetizador del juego, pero offline, con seno exacto y fades en ambos bordes)
import math, wave, os, array

SR = 44100
OUT = r"D:\PROYECTOS IA\JUEGOS\RPG\assets\audio\notes"

PROFILES = {
    "lira": {"attack": 0.006, "decay": 1.8, "dur": 2.0,
             "harmonics": [(2.0, 0.34, 3.4), (3.0, 0.14, 5.5)]},
    "flauta": {"attack": 0.035, "decay": 3.6, "dur": 1.6,
               "harmonics": [(2.0, 0.07, 7.0)]},
    "campana": {"attack": 0.003, "decay": 0.5, "dur": 2.6,
                "harmonics": [(2.02, 0.30, 1.0), (3.06, 0.17, 1.3), (4.21, 0.08, 1.7)]},
    # Arpa pulsada para los retos de oido (arpegio_do): armonicos suaves y
    # cola corta; a 84 bpm (0.714 s) la cola de la nota previa queda ~0.10.
    "arpa": {"attack": 0.004, "decay": 3.2, "dur": 1.15,
             "harmonics": [(2.0, 0.18, 4.5), (3.0, 0.08, 6.0)]},
}

NOTES = {60:"Do4",61:"Do#4",62:"Re4",63:"Re#4",64:"Mi4",65:"Fa4",66:"Fa#4",
         67:"Sol4",68:"Sol#4",69:"La4",70:"La#4",71:"Si4",72:"Do5",73:"Do#5",74:"Re5",
         # Agudos de las escalas del Bosque de las Notas Danzantes (Sol y Mi mayores):
         75:"Re#5",76:"Mi5",77:"Fa5",78:"Fa#5",79:"Sol5",
         # Agudos de la escala del Bosque del Santuario Espiral (La mayor):
         80:"Sol#5",81:"La5"}

def hz(midi): return 440.0 * 2.0 ** ((midi - 69) / 12.0)

def bake_note(freq, p):
    n = int(p["dur"] * SR)
    atk, dec = p["attack"], p["decay"]
    norm = 1.0 / (1.0 + sum(h[1] for h in p["harmonics"]))
    samples = []
    fade_start = n - int(0.12 * SR)
    for i in range(n):
        t = i / SR
        if t < atk:
            env = t / atk
        else:
            env = math.exp(-(t - atk) * dec)
        if i >= fade_start:
            env *= max(0.0, (n - i) / float(n - fade_start))
        ph = 2.0 * math.pi * freq * t
        body = math.sin(ph)
        tail = max(t - atk, 0.0)
        for ratio, amp, hdec in p["harmonics"]:
            body += math.sin(ph * ratio) * amp * math.exp(-tail * hdec)
        samples.append(body * env * norm)
    peak = max(abs(s) for s in samples) or 1.0
    scale = 0.50 / peak  # pico objetivo 0.5: Godot aplica el volumen despues
    return [s * scale for s in samples]

def write_wav(path, samples):
    data = array.array("h", (max(-32767, min(32767, int(round(s * 32767)))) for s in samples))
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(data.tobytes())

def metrics(samples):
    peak = max(abs(s) for s in samples)
    jump = max(abs(samples[i] - samples[i-1]) for i in range(1, len(samples)))
    d2 = sum(abs(samples[i] - 2*samples[i-1] + samples[i-2]) for i in range(2, len(samples))) / (len(samples)-2)
    end = max(abs(samples[-1]), abs(samples[-2]))
    return peak, jump, d2, end

os.makedirs(OUT, exist_ok=True)
report = []
for timbre, p in PROFILES.items():
    tdir = os.path.join(OUT, timbre)
    os.makedirs(tdir, exist_ok=True)
    for midi, name in NOTES.items():
        s = bake_note(hz(midi), p)
        write_wav(os.path.join(tdir, name + ".wav"), s)
        pk, jm, d2, endv = metrics(s)
        report.append((timbre, name, pk, jm, d2, endv))

# clean sample count = pure sine 440 reference for d2 scale
ref = [math.sin(2*math.pi*440*i/SR) * 0.5 for i in range(4000)]
_, _, ref_d2, _ = metrics(ref)

worst_pk = max(r[2] for r in report)
worst_j = max(r[3] for r in report)
worst_d2 = max(r[4] for r in report)
worst_end = max(r[5] for r in report)
print(f"archivos horneados: {len(report)}")
print(f"pico maximo global: {worst_pk:.4f}  (objetivo 0.5)")
print(f"salto maximo entre muestras (cualquier nota/timbre): {worst_j:.5f}")
print(f"rugosidad media |2a diff| max: {worst_d2:.6f}  (seno puro 440 ref: {ref_d2:.6f})")
print(f"valor maximo de la ultima muestra: {worst_end:.6f}  (cero = sin click final)")
