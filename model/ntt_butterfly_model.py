"""
ntt_butterfly_model.py
Golden Model dell'acceleratore NTT Butterfly per ML-KEM (q = 3329).
"""

from montgomery import Q, to_montgomery, from_montgomery, montgomery_multiply


def modular_add(a: int, t: int) -> int:
    """
    Calcola U = (A + T) mod Q in modo deterministico:
    U = A + T - Q  se (A + T >= Q)
    U = A + T      se (A + T < Q)
    """
    s = a + t
    return (s - Q) if (s >= Q) else s


def modular_sub(a: int, t: int) -> int:
    """
    Calcola V = (A - T) mod Q in modo deterministico:
    V = A - T      se (A >= T)
    V = A - T + Q  se (A < T)
    """
    return (a - t) if (a >= t) else (a - t + Q)


def ntt_butterfly_hw(a: int, b: int, w_mont: int) -> tuple[int, int, int]:
    """
    Modello Golden Bit-Accurate dell'hardware NTT Butterfly.
    Riceve A [12-bit], B [12-bit] in formato standard e W_Mont [16-bit] in Montgomery.
    Restituisce la tupla (T, U, V).
    """
    if not (0 <= a < Q and 0 <= b < Q and 0 <= w_mont < Q):
        raise ValueError("Gli ingressi devono appartenere all'intervallo [0, 3328].")

    t = montgomery_multiply(b, w_mont)
    u = modular_add(a, t)
    v = modular_sub(a, t)

    assert 0 <= u < Q and 0 <= v < Q
    return t, u, v


def ntt_butterfly_math_ref(a: int, b: int, w_std: int) -> tuple[int, int, int]:
    """
    Modello matematico ideale nel dominio standard:
    T_ref = (B * W_std) mod 3329
    U_ref = (A + T_ref) mod 3329
    V_ref = (A - T_ref) mod 3329
    """
    t_ref = (b * w_std) % Q
    u_ref = (a + t_ref) % Q
    v_ref = (a - t_ref) % Q
    return t_ref, u_ref, v_ref


if __name__ == "__main__":
    # Verifica esaustiva su un campione di valori che il modello HW coincida col modello algebrico
    print("Verifica di equivalenza tra modello Hardware Montgomery e modello Algebrico...")
    for w_std in [0, 1, 2, 17, 1664, 3327, 3328]:
        w_mont = to_montgomery(w_std)
        for a in [0, 1, 1000, 2500, 3328]:
            for b in [0, 1, 555, 2222, 3328]:
                t_hw, u_hw, v_hw = ntt_butterfly_hw(a, b, w_mont)
                t_ref, u_ref, v_ref = ntt_butterfly_math_ref(a, b, w_std)
                assert (t_hw, u_hw, v_hw) == (t_ref, u_ref, v_ref), (
                    f"Mismatch per A={a}, B={b}, W_std={w_std}: "
                    f"HW=({t_hw},{u_hw},{v_hw}) vs REF=({t_ref},{u_ref},{v_ref})"
                )
    print("Equivalenza verificata al 100%!")