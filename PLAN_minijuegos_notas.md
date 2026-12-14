# Plan — Minijuegos de notas musicales (2 por bosque, dificultad gradual)

**Fecha:** 2026-12-14 · **Estado:** propuesta (pendiente de aprobación)

## 1. Objetivo

Reorganizar los minijuegos de **notas** (tipo ESCALA/INTERVALO, no de ritmo) en
**2 por cada bosque** (6 bosques = 12 minijuegos), con **dificultad gradual** que
crece dentro de cada bosque y entre bosques. La dificultad NO es de interpretación
ritmica, sino de **las notas**: tonalidades, arpegios ascendentes/descendentes,
cantidad de notas y amplitud de intervalos.

## 2. Estado actual

- 20 retos: **9 ESCALA + 1 INTERVALO + 10 RITMO**. Los de notas (10) están
  repartidos de forma irregular entre los 6 bosques.
- NoteData ya soporta nombres ("Do4"), semitonos e intervalos; el controlador
  evalúa secuencias de notas por semitono. Todo el andamiaje existe.
- Los 10 RITMO son los minijuegos procedurales/ritmicos (se quedan intactos).

## 3. Ejes de dificultad (de más fácil a más difícil)

| Eje | Fácil → Difícil |
|---|---|
| **Cantidad de notas** | arpegio 3–4 → escala 8 → ida y vuelta 9–16 |
| **Tonalidad** | Do mayor (0 alter.) → Sol/Fa (1 alter.) → Re (2) → menores |
| **Dirección del arpegio** | ascendente → descendente → ida y vuelta |
| **Amplitud** | intervalos simples (Do-Mi-Sol) → más amplios |

## 4. Los 12 minijuegos (2 por bosque)

| # | Bosque | Minijuego | Notas | Dificultad |
|---|---|---|---|---|
| 1 | Valle Adormecido | Arpegio ascendente de Do | Do-Mi-Sol | ★ |
| 2 | Valle Adormecido | Escala de Do mayor | Do-Re-Mi-Fa-Sol-La-Si-Do | ★★ |
| 3 | Bosque Susurrante | Arpegio descendente de Do | Sol-Mi-Do | ★★ |
| 4 | Bosque Susurrante | Escala de Sol mayor | Sol-La-Si-Do-Re-Mi-Fa#-Sol | ★★★ |
| 5 | Notas Danzantes | Arpegio ascendente de Sol | Sol-Si-Re | ★★★ |
| 6 | Notas Danzantes | Escala de Do mayor ida y vuelta | Do…Sol…Do (9) | ★★★★ |
| 7 | Ruinas del Sol | Arpegio descendente de Sol | Re-Si-Sol | ★★★★ |
| 8 | Ruinas del Sol | Escala de Fa mayor | Fa-Sol-La-Sib-Do-Re-Mi-Fa | ★★★★ |
| 9 | Santuario Espiral | Escala de La menor | La-Si-Do-Re-Mi-Fa-Sol-La | ★★★★★ |
| 10 | Santuario Espiral | Escala de Re mayor | Re-Mi-Fa#-Sol-La-Si-Do#-Re | ★★★★★ |
| 11 | Jardines Flotantes | Escala de Re menor | Re-Mi-Fa-Sol-La-Sib-Do-Re | ★★★★★★ |
| 12 | Jardines Flotantes | Arpegio de Do ida y vuelta | Do-Mi-Sol-Do-Sol-Mi-Do (7) | ★★★★★★★ |

**Por qué esta curva:** arpegios cortos y tonalidades sin alteración al inicio;
después arpegios descendentes y nuevas tonalidades; al final menores e "ida y
vuelta" (lo más exigente). Dentro de cada bosque el 2.º es algo más difícil que
el 1.º.

## 5. Implementación

1. **Reutilizar** retos existentes que encajan: `arpegio_do` (#1), `escala_do_mayor`
   (#2), `escala_sol_mayor` (#4), `sube_y_baja` (#6), `escala_fa_mayor` (#8),
   `escala_re_mayor` (#10), `arpegio_do_sol` (#12).
2. **Crear** los que faltan como `.tres` nuevos (ESCALA): arpegio Do descendente
   (#3), arpegio Sol ascendente (#5), arpegio Sol descendente (#7), escala La menor
   (#9), escala Re menor (#11).
3. **Asignar** 2 por bosque editando `challenge_ids` de cada `.tres` de zona
   (los slots procedurales de ritmo se mantienen).
4. `max_errors` acorde a la dificultad (1 en los fáciles, 2 en los difíciles).

## 6. Verificación

- `--import` limpio.
- Smoke nuevo `notas_smoke`: valida los 12 retos (tipo, secuencia válida, 2 por
  zona) y que la curva de dificultad crece.
- Suite completa PASS.
- Export + PROGRESO (Ronda 57) + commit + build.