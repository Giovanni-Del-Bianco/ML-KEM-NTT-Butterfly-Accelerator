"""
generate_vectors.py
Generatore automatico dei test vectors per ModelSim:
- basic.tv
- boundary.tv
- random.tv
"""

import os
import random
from montgomery import Q, ZETA, to_montgomery
from ntt_butterfly_model import ntt_butterfly_hw


def write_vector_file(filepath: str, vectors: list[tuple[int, int, int]]) -> None:
    """
    Data una lista di tuple (A, B, W_Mont), calcola (T, U, V) con il Golden Model
    e scrive il file .tv in formato esadecimale: A B W T U V
    """
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    with open(filepath, "w", encoding="utf-8") as f:
        for a, b, w_mont in vectors:
            t, u, v = ntt_butterfly_hw(a, b, w_mont)
            # A, B, T, U, V su 3 cifre hex (12 bit), W_Mont su 4 cifre hex (16 bit)
            f.write(f"{a:03x} {b:03x} {w_mont:04x} {t:03x} {u:03x} {v:03x}\n")
    print(f"Generato {filepath} con {len(vectors)} vettori di test.")


def generate_basic_vectors() -> list[tuple[int, int, int]]:
    """
    Categoria 1 (basic.tv):
    - Operandi nulli (A=0, B=0, W=0)
    - Moltiplicazione identità (W_std = 1 -> W_Mont = 2285 => T = B)
    - Radice primitiva (W_std = 17 -> W_Mont = 2226)
    """
    vectors = []
    w_zero = to_montgomery(0)      # 0
    w_one = to_montgomery(1)       # 2285
    w_zeta = to_montgomery(ZETA)   # 2226

    # 1. Casi con zero
    vectors.append((0, 0, w_zero))
    vectors.append((0, 123, w_zero))
    vectors.append((456, 0, w_one))
    vectors.append((789, 321, w_zero))
    vectors.append((0, 500, w_one))

    # 2. Moltiplicazione per l'identità (W_Mont = 2285 -> T deve essere uguale a B)
    for b_val in [1, 2, 10, 255, 1024, 2048, 3328]:
        vectors.append((0, b_val, w_one))
        vectors.append((100, b_val, w_one))

    # 3. Operazioni semplici con la radice primitiva zeta = 17 (W_Mont = 2226)
    for a_val, b_val in [(10, 1), (50, 2), (100, 10), (500, 100), (1000, 200)]:
        vectors.append((a_val, b_val, w_zeta))

    return vectors


def generate_boundary_vectors() -> list[tuple[int, int, int]]:
    """
    Categoria 2 (boundary.tv):
    - Valori al limite: 0, 1, q-2 (3327), q-1 (3328)
    - Overflow nell'addizione modulare (A + T >= 3329)
    - Underflow nella sottrazione modulare (A < T)
    - Casi limite per la riduzione di Montgomery (u >= 3329)
    """
    vectors = []
    boundary_vals = [0, 1, Q - 2, Q - 1]
    w_bounds = [to_montgomery(val) for val in boundary_vals] + [to_montgomery(ZETA)]

    # 1. Prodotto cartesiano di tutti i valori limite
    for a in boundary_vals:
        for b in boundary_vals:
            for w_m in w_bounds:
                vectors.append((a, b, w_m))

    # 2. Casi forzati di Addition Overflow (A + T >= Q) e Subtraction Underflow (A < T)
    w_one = to_montgomery(1)  # T = B
    # Con W_Mont = 2285, T = B. Scegliamo A e B tali che A + B >= 3329 e A < B
    forced_cases = [
        (3328, 1, w_one),      # A+T = 3329 (esattamente Q -> U=0)
        (1, 3328, w_one),      # A+T = 3329 (U=0) e A < T (1 - 3328 + 3329 = 2)
        (2000, 2000, w_one),   # A+T = 4000 >= Q, A == T (V = 0)
        (1665, 1665, w_one),   # A+T = 3330 (U = 1, V = 0)
        (0, 3328, w_one),      # Minimo A, Massimo T -> Underflow massimo
        (3327, 3328, w_one),   # Overflow massimo + Underflow di 1 (A - T = -1 -> V = 3328)
    ]
    vectors.extend(forced_cases)

    return vectors


def generate_random_vectors(num_vectors: int = 1000, seed: int = 42) -> list[tuple[int, int, int]]:
    """
    Categoria 3 (random.tv):
    - 1000 combinazioni casuali valide in [0, 3328] con seed fissato per riproducibilità.
    """
    rng = random.Random(seed)
    vectors = []
    for _ in range(num_vectors):
        a = rng.randint(0, Q - 1)
        b = rng.randint(0, Q - 1)
        w_mont = rng.randint(0, Q - 1)
        vectors.append((a, b, w_mont))
    return vectors


if __name__ == "__main__":
    # Percorso relativo verso la cartella modelsim/tv/
    script_dir = os.path.dirname(os.path.abspath(__file__))
    tv_dir = os.path.join(script_dir, "..", "modelsim", "tv")

    basic_vecs = generate_basic_vectors()
    boundary_vecs = generate_boundary_vectors()
    random_vecs = generate_random_vectors(num_vectors=1000, seed=2026)

    write_vector_file(os.path.join(tv_dir, "basic.tv"), basic_vecs)
    write_vector_file(os.path.join(tv_dir, "boundary.tv"), boundary_vecs)
    write_vector_file(os.path.join(tv_dir, "random.tv"), random_vecs)
    print("Tutti i file di test vector sono stati generati correttamente!")